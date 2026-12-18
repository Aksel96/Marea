import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/movimiento.dart';
import '../screens/comprobante.dart';
import '../state/finanzas_store.dart';
import '../theme.dart';
import '../utils/cuentas.dart';
import '../utils/format.dart';
import 'campos.dart';

/// Registra un pago completo o un abono sobre uno o varios pendientes
/// (del más antiguo al más reciente).
Future<void> registrarPago(
  BuildContext context,
  List<Movimiento> pendientes, {
  String nombre = '',
}) =>
    abrirHoja<void>(context, HojaPago(pendientes: pendientes, nombre: nombre));

class HojaPago extends StatefulWidget {
  const HojaPago({super.key, required this.pendientes, this.nombre = ''});
  final List<Movimiento> pendientes;
  final String nombre;
  @override
  State<HojaPago> createState() => _HojaPagoState();
}

class _HojaPagoState extends State<HojaPago> {
  late final double _deuda = centavos(
    widget.pendientes.fold(0, (a, m) => a + m.monto),
  );
  late final bool _ingreso = widget.pendientes.first.esIngreso;
  late final _monto = TextEditingController(text: montoEditable(_deuda));
  late String _metodo = widget.pendientes
      .map((m) => m.metodo)
      .firstWhere(
        (m) => m.isNotEmpty,
        orElse: () =>
            context.read<FinanzasStore>().cat.metodos.firstOrNull ?? '',
      );
  String? _err;
  bool _guardando = false;
  ({PlanPago plan, Future<void> Function() deshacer})? _hecho;

  String get _quien => widget.nombre.isNotEmpty
      ? widget.nombre
      : widget.pendientes.first.contraparte;

  @override
  void dispose() {
    _monto.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final v = leerMonto(_monto.text);
    if (v == null || v <= 0) {
      return setState(
        () => _err = 'Escribe cuánto ${_ingreso ? 'te pagó' : 'pagaste'}',
      );
    }
    if (v > _deuda + 0.004) {
      return setState(
        () => _err = 'Es más de lo pendiente (${dinero(_deuda)})',
      );
    }
    if (_guardando) return;
    setState(() => _guardando = true);
    final r = await context.read<FinanzasStore>().registrarPago(
      widget.pendientes,
      v,
      metodo: _metodo,
    );
    if (mounted) setState(() => _hecho = r);
  }

  /// Lo que la persona sigue debiendo en total, no sólo de estos pendientes.
  double _saldoTotal(FinanzasStore s) {
    final k = claveNombre(_quien);
    if (k.isEmpty) return _hecho!.plan.resta;
    return centavos(
      s.movimientos
          .where(
            (m) =>
                m.pendiente &&
                m.esIngreso == _ingreso &&
                claveNombre(m.contraparte) == k,
          )
          .fold(0, (a, m) => a + m.monto),
    );
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: _hecho == null ? _formulario(context) : _listo(context),
  );

  Widget _formulario(BuildContext context) {
    final metodos = context.watch<FinanzasStore>().cat.metodos;
    final v = leerMonto(_monto.text) ?? 0;
    final parcial = v > 0 && v < _deuda - 0.004;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _ingreso ? 'Registrar pago recibido' : 'Registrar lo que pagaste',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          '${_quien.isEmpty ? (_ingreso ? 'Te deben' : 'Debes') : (_ingreso ? '$_quien te debe' : 'Le debes a $_quien')} ${dinero(_deuda)}',
          style: TextStyle(color: Marea.gris),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('monto-pago'),
          controller: _monto,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() => _err = null),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          decoration: InputDecoration(
            prefixText: r'$ ',
            labelText: _ingreso ? '¿Cuánto te pagó?' : '¿Cuánto pagaste?',
            errorText: _err,
            helperText: parcial
                ? 'Es un abono: quedan ${dinero(centavos(_deuda - v))} pendientes'
                : 'Si es menos, el resto sigue pendiente',
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final m in metodos)
              ChoiceChip(
                label: Text(m),
                selected: _metodo == m,
                showCheckmark: false,
                labelStyle: TextStyle(
                  color: _metodo == m ? Colors.white : Marea.tinta,
                ),
                onSelected: (_) => setState(() => _metodo = m),
              ),
          ],
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          key: const Key('confirmar-pago'),
          style: FilledButton.styleFrom(
            backgroundColor: Marea.ingreso,
            foregroundColor: Marea.sobre(Marea.ingreso),
            minimumSize: const Size(0, 54),
          ),
          onPressed: _guardando ? null : _guardar,
          icon: const Icon(Icons.check_rounded),
          label: Text(
            parcial
                ? 'Registrar abono'
                : (_ingreso ? 'Ya me pagó todo' : 'Ya lo pagué todo'),
          ),
        ),
      ],
    );
  }

  Widget _listo(BuildContext context) {
    final s = context.watch<FinanzasStore>();
    final h = _hecho!;
    final saldo = _saldoTotal(s);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.check_circle_rounded, color: Marea.ingreso, size: 48),
        const SizedBox(height: 8),
        Text(
          'Registraste ${dinero(h.plan.aplicado)}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          saldo > 0 ? 'Quedan ${dinero(saldo)} pendientes' : 'Quedó saldado',
          key: const Key('saldo-pago'),
          textAlign: TextAlign.center,
          style: TextStyle(color: Marea.gris),
        ),
        const SizedBox(height: 18),
        if (_ingreso)
          FilledButton.icon(
            key: const Key('comprobante-pago'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
            onPressed: () {
              final d = DatosComprobante.dePago(
                negocio: s.negocio,
                cliente: _quien,
                plan: h.plan,
                metodo: _metodo,
                saldo: saldo,
              );
              final nav = Navigator.of(context);
              nav.pop();
              nav.push(
                MaterialPageRoute(builder: (_) => ComprobantePage(datos: d)),
              );
            },
            icon: const Icon(Icons.receipt_long_rounded),
            label: const Text('Enviar comprobante'),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextButton(
                onPressed: () async {
                  final nav = Navigator.of(context);
                  await h.deshacer();
                  nav.pop();
                },
                child: const Text('Deshacer'),
              ),
            ),
            Expanded(
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Listo'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
