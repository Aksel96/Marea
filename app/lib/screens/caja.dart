import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/caja_store.dart';
import '../theme.dart';
import '../utils/cuentas.dart';
import '../utils/format.dart';
import '../widgets/campos.dart';
import '../widgets/comunes.dart';
import 'editor.dart';

Future<void> abrirCaja(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const CajaPage()));

/// Corte de caja: con cuánto efectivo abriste, cuánto entró y salió en
/// efectivo, cuánto debería haber y cuánto contaste.
class CajaPage extends StatelessWidget {
  const CajaPage({super.key});

  @override
  Widget build(BuildContext context) {
    final caja = context.watch<CajaStore>();
    final abierta = caja.abierta;
    final cerrados = caja.cerrados;
    return Scaffold(
      appBar: AppBar(title: const Text('Corte de caja')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              if (abierta == null) const _Abrir() else _Abierta(c: abierta),
              if (cerrados.isNotEmpty) ...[
                const SizedBox(height: 22),
                const TituloSeccion('Cortes anteriores'),
                for (final c in cerrados) _FilaCorte(c: c),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Abrir extends StatefulWidget {
  const _Abrir();
  @override
  State<_Abrir> createState() => _AbrirState();
}

class _AbrirState extends State<_Abrir> {
  late final _fondo = TextEditingController(
    text: context.read<CajaStore>().fondoSugerido == null
        ? ''
        : montoEditable(context.read<CajaStore>().fondoSugerido!),
  );

  @override
  void dispose() {
    _fondo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Tarjeta(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.point_of_sale_rounded, color: Marea.marca, size: 36),
        const SizedBox(height: 8),
        const Text(
          'Abre la caja',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        const SizedBox(height: 4),
        Text(
          'Escribe con cuánto efectivo empiezas (el cambio). Al final del día cuentas el dinero '
          'y MARÉA te dice si cuadra con lo que vendiste y gastaste en efectivo.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Marea.gris),
        ),
        const SizedBox(height: 16),
        CampoMonto(
          key: const Key('fondo-caja'),
          controller: _fondo,
          etiqueta: 'Efectivo al abrir',
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          key: const Key('abrir-caja'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
          onPressed: () =>
              context.read<CajaStore>().abrir(leerMonto(_fondo.text) ?? 0),
          icon: const Icon(Icons.lock_open_rounded),
          label: const Text('Abrir caja'),
        ),
      ],
    ),
  );
}

class _Abierta extends StatelessWidget {
  const _Abierta({required this.c});
  final Corte c;

  Future<void> _cancelar(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Quitar la caja abierta?'),
        content: const Text(
          'Úsalo si la abriste por error. No se borra ninguna venta ni gasto.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<CajaStore>().cancelar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.watch<CajaStore>().cuenta(c);
    Widget fila(String a, String b, {bool fuerte = false, Color? color}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  a,
                  style: TextStyle(
                    fontWeight: fuerte ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ),
              Text(
                b,
                style: TextStyle(
                  fontWeight: fuerte ? FontWeight.w800 : FontWeight.w600,
                  fontSize: fuerte ? 20 : 15,
                  color: color,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Tarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.circle, size: 10, color: Marea.ingreso),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Caja abierta · ${fechaHora(c.abierta)}',
                      style: TextStyle(
                        color: Marea.gris,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Quitar caja abierta',
                    onPressed: () => _cancelar(context),
                    icon: Icon(Icons.more_horiz_rounded, color: Marea.gris),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              fila('Efectivo al abrir', dinero(c.fondo)),
              fila(
                '+ Entró en efectivo',
                dinero(k.entradas),
                color: Marea.ingreso,
              ),
              fila(
                '− Salió en efectivo',
                dinero(k.salidas),
                color: Marea.gasto,
              ),
              Divider(height: 20, color: Marea.linea),
              fila('Debe haber', dinero(k.esperado), fuerte: true),
              const SizedBox(height: 14),
              FilledButton.icon(
                key: const Key('hacer-corte'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: () =>
                    abrirHoja<void>(context, _HojaCorte(esperado: k.esperado)),
                icon: const Icon(Icons.calculate_rounded),
                label: const Text('Contar y hacer corte'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        TituloSeccion(
          'Movimientos en efectivo',
          subtitulo: k.movimientos.isEmpty
              ? 'Aún no hay. Cuentan las ventas y gastos cobrados o pagados en efectivo.'
              : 'Toca uno para corregirlo',
        ),
        for (final m in k.movimientos)
          FilaMovimiento(
            m: m,
            onTap: () => abrirEditor(context, existente: m),
          ),
      ],
    );
  }
}

class _HojaCorte extends StatefulWidget {
  const _HojaCorte({required this.esperado});
  final double esperado;
  @override
  State<_HojaCorte> createState() => _HojaCorteState();
}

class _HojaCorteState extends State<_HojaCorte> {
  final _contado = TextEditingController();
  final _dejas = TextEditingController();
  final _notas = TextEditingController();
  Corte? _hecho;

  @override
  void dispose() {
    _contado.dispose();
    _dejas.dispose();
    _notas.dispose();
    super.dispose();
  }

  Future<void> _cerrar() async {
    final v = leerMonto(_contado.text);
    if (v == null) return;
    final c = await context.read<CajaStore>().cerrar(
      contado: v,
      dejado: leerMonto(_dejas.text),
      notas: _notas.text,
    );
    if (mounted) setState(() => _hecho = c);
  }

  @override
  Widget build(BuildContext context) {
    final contado = leerMonto(_contado.text);
    final dif = contado == null ? null : centavos(contado - widget.esperado);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _hecho == null ? 'Cuenta el efectivo' : 'Corte guardado',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Debe haber ${dinero(widget.esperado)}',
            style: TextStyle(color: Marea.gris),
          ),
          const SizedBox(height: 16),
          if (_hecho == null) ...[
            TextField(
              key: const Key('contado-caja'),
              controller: _contado,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              decoration: const InputDecoration(
                prefixText: r'$ ',
                labelText: '¿Cuánto contaste?',
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_hecho != null)
            _Diferencia(dif: _hecho!.diferencia)
          else if (dif != null)
            _Diferencia(dif: dif),
          if (_hecho == null) ...[
            const SizedBox(height: 12),
            CampoMonto(
              controller: _dejas,
              etiqueta: 'Dejas para mañana (opcional)',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notas,
              decoration: const InputDecoration(
                labelText: 'Nota (opcional)',
                hintText: 'p. ej. pagué la comida con la caja',
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              key: const Key('cerrar-caja'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
              onPressed: contado == null ? null : _cerrar,
              icon: const Icon(Icons.lock_rounded),
              label: const Text('Cerrar caja'),
            ),
          ] else ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Listo'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Diferencia extends StatelessWidget {
  const _Diferencia({required this.dif});
  final double dif;
  @override
  Widget build(BuildContext context) {
    final cuadra = dif.abs() < 0.005;
    final color = cuadra
        ? Marea.ingreso
        : (dif > 0 ? Marea.pendiente : Marea.gasto);
    return Container(
      key: const Key('diferencia-caja'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            cuadra ? Icons.check_circle_rounded : Icons.error_rounded,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              cuadra
                  ? 'Cuadra exacto'
                  : (dif > 0
                        ? 'Sobran ${dinero(dif)}'
                        : 'Faltan ${dinero(-dif)}'),
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilaCorte extends StatelessWidget {
  const _FilaCorte({required this.c});
  final Corte c;

  Future<void> _borrar(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Borrar este corte?'),
        content: const Text(
          'Sólo se borra el registro del corte; tus ventas y gastos no cambian.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<CajaStore>().borrar(c);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cuadra = c.diferencia.abs() < 0.005;
    final color = cuadra
        ? Marea.ingreso
        : (c.diferencia > 0 ? Marea.pendiente : Marea.gasto);
    return ExpansionTile(
      tilePadding: const EdgeInsets.symmetric(horizontal: 4),
      shape: const Border(),
      title: Text(
        fechaLarga(c.cerrada!),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text('Contaste ${dinero(c.contado)} de ${dinero(c.esperado)}'),
      trailing: Text(
        cuadra
            ? 'Cuadra'
            : (c.diferencia > 0
                  ? '+${dinero(c.diferencia)}'
                  : '−${dinero(-c.diferencia)}'),
        style: TextStyle(color: color, fontWeight: FontWeight.w800),
      ),
      childrenPadding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Abriste con ${dinero(c.fondo)} · entró ${dinero(c.entradas)} · salió ${dinero(c.salidas)}',
          style: TextStyle(color: Marea.gris),
        ),
        Text(
          'De ${fechaHora(c.abierta)} a ${fechaHora(c.cerrada!)}',
          style: TextStyle(color: Marea.gris),
        ),
        if (c.dejado != null)
          Text(
            'Dejaste ${dinero(c.dejado!)} para el siguiente día',
            style: TextStyle(color: Marea.gris),
          ),
        if (c.notas.isNotEmpty) Text(c.notas),
        TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: Marea.gasto,
            padding: EdgeInsets.zero,
          ),
          onPressed: () => _borrar(context),
          icon: const Icon(Icons.delete_outline_rounded, size: 18),
          label: const Text('Borrar corte'),
        ),
      ],
    );
  }
}
