import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/movimiento.dart';
import '../models/producto.dart';
import '../state/finanzas_store.dart';
import '../state/inventario_store.dart';
import '../theme.dart';
import '../utils/cuentas.dart';
import '../utils/format.dart';
import '../widgets/campos.dart';

/// Devolución de una venta: regresa piezas al inventario y el dinero al cliente.
/// Si la venta no se había cobrado, sólo baja lo que te deben.
Future<void> abrirDevolucion(BuildContext context, Movimiento venta) =>
    abrirHoja<void>(context, HojaDevolucion(venta: venta));

class HojaDevolucion extends StatefulWidget {
  const HojaDevolucion({super.key, required this.venta});
  final Movimiento venta;
  @override
  State<HojaDevolucion> createState() => _HojaDevolucionState();
}

class _HojaDevolucionState extends State<HojaDevolucion> {
  Movimiento get m => widget.venta;
  late final ({Producto producto, VentaProducto venta})? _inv = context
      .read<InventarioStore>()
      .ventaDe(m.id);
  late int _piezas = _inv?.venta.cantidad ?? 0;
  bool _regresar = true;
  // Con inventario, por pieza: así una segunda devolución no repite el total.
  late final _monto = TextEditingController(
    text: montoEditable(
      _inv == null
          ? m.monto
          : centavos(_inv.venta.precioUnitario * _inv.venta.cantidad),
    ),
  );
  late String _metodo = m.metodo.isNotEmpty
      ? m.metodo
      : (context.read<FinanzasStore>().cat.metodos.firstOrNull ?? '');
  String? _err;
  bool _guardando = false;

  @override
  void dispose() {
    _monto.dispose();
    super.dispose();
  }

  void _cambiarPiezas(int n) {
    final v = _inv!.venta;
    setState(() {
      _piezas = n.clamp(1, v.cantidad);
      // Lo que se cobró por pieza (ya con descuento, si lo hubo).
      _monto.text = montoEditable(centavos(v.precioUnitario * _piezas));
    });
  }

  Future<void> _guardar() async {
    final monto = leerMonto(_monto.text) ?? 0;
    final regresa = _inv != null && _regresar && _piezas > 0;
    if (monto < 0 || monto > m.monto + 0.004) {
      return setState(() => _err = 'Puede ser de \$0 hasta ${dinero(m.monto)}');
    }
    if (monto <= 0 && !regresa) {
      return setState(() => _err = 'Escribe cuánto devuelves');
    }
    if (_guardando) return;
    setState(() => _guardando = true);

    final s = context.read<FinanzasStore>();
    final inv = context.read<InventarioStore>();
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final hoy = DateTime.now();
    final detalle = [
      'Devolución',
      if (regresa) '$_piezas pza${_piezas == 1 ? '' : 's'}',
      if (monto > 0) dinero(monto),
      'el ${hoy.day}/${hoy.month}/${hoy.year}',
    ].join(' · ');
    final notas = m.notas.isEmpty ? detalle : '${m.notas}\n$detalle';

    if (regresa) await inv.regresarPiezas(_inv.producto, _inv.venta, _piezas);
    Movimiento? gasto;
    var borrada = false;
    if (m.pendiente) {
      // No se había cobrado: sólo se debe menos.
      final resta = centavos(m.monto - monto);
      if (resta <= 0) {
        await s.eliminar(m.id);
        borrada = true;
      } else {
        await s.guardarMovimiento(m.copyWith(monto: resta, notas: notas));
      }
    } else {
      if (monto > 0) {
        gasto = Movimiento(
          id: s.nuevoId(),
          fecha: hoy,
          tipo: TipoMov.gasto,
          concepto: 'Devolución: ${m.concepto}',
          categoria: await s.asegurarCategoriaGasto('Devoluciones'),
          contraparte: m.contraparte,
          metodo: _metodo,
          monto: centavos(monto),
          notas: 'Venta del ${m.fecha.day}/${m.fecha.month}/${m.fecha.year}',
        );
      }
      await s.guardarVarios([m.copyWith(notas: notas), ?gasto]);
    }

    nav.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          borrada
              ? 'Venta cancelada'
              : m.pendiente
              ? 'Ahora te deben ${dinero(centavos(m.monto - monto))}'
              : 'Devolución registrada${monto > 0 ? ': ${dinero(monto)}' : ''}',
        ),
        action: SnackBarAction(
          label: 'Deshacer',
          textColor: Marea.turquesa,
          onPressed: () async {
            await s.guardarVarios([m], borrar: [?gasto?.id]);
            if (regresa) await inv.reponerVenta(_inv.producto, _inv.venta);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final metodos = context.watch<FinanzasStore>().cat.metodos;
    final v = _inv?.venta;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Devolución',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            '${m.concepto} · ${dinero(m.monto)}${m.pendiente ? ' · aún no la pagan' : ''}',
            style: TextStyle(color: Marea.gris),
          ),
          if (v != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Piezas que regresan',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  tooltip: 'Una menos',
                  onPressed: _piezas > 1
                      ? () => _cambiarPiezas(_piezas - 1)
                      : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                Text(
                  '$_piezas',
                  key: const Key('piezas-devolucion'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                IconButton(
                  tooltip: 'Una más',
                  onPressed: _piezas < v.cantidad
                      ? () => _cambiarPiezas(_piezas + 1)
                      : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _regresar,
              onChanged: (x) => setState(() => _regresar = x),
              title: const Text('Regresan al inventario'),
              subtitle: const Text(
                'Apágalo si vienen dañadas y no se pueden volver a vender',
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            key: const Key('monto-devolucion'),
            controller: _monto,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() => _err = null),
            decoration: InputDecoration(
              prefixText: r'$ ',
              labelText: m.pendiente
                  ? '¿Cuánto se descuenta de lo que debe?'
                  : '¿Cuánto dinero devuelves?',
              helperText: m.pendiente || _inv == null
                  ? null
                  : 'Pon 0 si es un cambio por otra prenda',
              errorText: _err,
            ),
          ),
          if (!m.pendiente) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final x in metodos)
                  ChoiceChip(
                    label: Text(x),
                    selected: _metodo == x,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      color: _metodo == x ? Colors.white : Marea.tinta,
                    ),
                    onSelected: (_) => setState(() => _metodo = x),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Se registra como gasto en la categoría “Devoluciones”, con fecha de hoy.',
              style: TextStyle(color: Marea.gris, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 18),
          FilledButton.icon(
            key: const Key('confirmar-devolucion'),
            style: FilledButton.styleFrom(
              backgroundColor: Marea.gasto,
              foregroundColor: Marea.sobre(Marea.gasto),
              minimumSize: const Size(0, 54),
            ),
            onPressed: _guardando ? null : _guardar,
            icon: const Icon(Icons.undo_rounded),
            label: const Text('Registrar devolución'),
          ),
        ],
      ),
    );
  }
}
