import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/agenda.dart';
import '../models/catalogos.dart';
import '../state/agenda_store.dart';
import '../state/finanzas_store.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/repeticion.dart';
import '../widgets/campos.dart';
import '../widgets/comunes.dart';

Future<void> abrirGastosFijos(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const GastosFijosPage()));

/// Gastos que se repiten: renta, internet, sueldos…
class GastosFijosPage extends StatelessWidget {
  const GastosFijosPage({super.key});

  static double _alMes(GastoFijo g) => switch (g.cada) {
    Repetir.dia => g.monto * 365 / 12,
    Repetir.semana => g.monto * 52 / 12,
    Repetir.quincena => g.monto * 2,
    Repetir.anio => g.monto / 12,
    _ => g.monto,
  };

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AgendaStore>();
    final total = a.fijos
        .where((g) => g.activo)
        .fold<double>(0, (s, g) => s + _alMes(g));
    return Scaffold(
      appBar: AppBar(title: const Text('Gastos fijos')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('nuevo-fijo'),
        backgroundColor: Marea.acento,
        foregroundColor: Marea.enAcento,
        onPressed: () => _abrirEditor(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Agregar',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
            children: [
              if (a.fijos.isEmpty)
                const VacioAmable(
                  icono: Icons.event_repeat_rounded,
                  titulo: 'Anótalos una sola vez',
                  texto: 'Renta, internet, sueldos, suscripciones… La app los registra sola cuando toca y te avisa un día antes.',
                )
              else ...[
                Tarjeta(
                  color: Marea.bruma,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tus gastos fijos suman, al mes',
                        style: TextStyle(color: Marea.gris),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        dinero(total),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 26,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (final g in a.fijos) ...[
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(16, 6, 10, 6),
                      leading: Icon(
                        iconoCategoria(g.categoria),
                        color: g.activo ? Marea.gasto : Marea.gris,
                      ),
                      title: Text(
                        '${g.concepto} · ${dinero(g.monto)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: g.activo ? Marea.tinta : Marea.gris,
                        ),
                      ),
                      subtitle: Text(
                        g.activo
                            ? '${g.cada.etiqueta} · próximo: ${fechaCorta(g.proximo)}'
                            : '${g.cada.etiqueta} · en pausa',
                      ),
                      trailing: Switch(
                        value: g.activo,
                        onChanged: (v) => a.pausarFijo(g, v),
                      ),
                      onTap: () => _abrirEditor(context, g),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> _abrirEditor(BuildContext context, [GastoFijo? g]) =>
      Navigator.of(context).push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => _EditorFijo(existente: g),
        ),
      );
}

class _EditorFijo extends StatefulWidget {
  const _EditorFijo({this.existente});
  final GastoFijo? existente;
  @override
  State<_EditorFijo> createState() => _EditorFijoState();
}

class _EditorFijoState extends State<_EditorFijo> {
  late final _e = widget.existente;
  late final _concepto = TextEditingController(text: _e?.concepto ?? '');
  late final _monto = TextEditingController(
    text: _e == null ? '' : montoEditable(_e.monto),
  );
  late final _proveedor = TextEditingController(text: _e?.proveedor ?? '');
  late String? _categoria = _e?.categoria;
  late String _metodo = _e?.metodo ?? '';
  late Repetir _cada = _e?.cada ?? Repetir.mes;
  late DateTime _proximo = _e?.proximo ?? DateTime.now();
  late bool _pagado = _e?.yaPagado ?? false;
  late bool _avisar = _e?.avisar ?? true;
  String? _err;

  @override
  void dispose() {
    for (final c in [_concepto, _monto, _proveedor]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    final monto = leerMonto(_monto.text);
    if (_concepto.text.trim().isEmpty || monto == null || monto <= 0) {
      setState(() => _err = 'Escribe qué es y cuánto pagas');
      return;
    }
    final a = context.read<AgendaStore>();
    final cats = context.read<FinanzasStore>().cat.gastos;
    final nav = Navigator.of(context);
    final fecha = DateTime(_proximo.year, _proximo.month, _proximo.day);
    final e = _e;
    final mismaFecha =
        e != null &&
        DateTime(e.proximo.year, e.proximo.month, e.proximo.day) == fecha;
    final messenger = ScaffoldMessenger.of(context);
    await a.guardarFijo(
      GastoFijo(
        id: e?.id ?? a.nuevoId('gf'),
        concepto: _concepto.text.trim(),
        categoria: _categoria ?? cats.lastOrNull ?? 'Otros gastos',
        metodo: _metodo,
        proveedor: _proveedor.text.trim(),
        monto: monto,
        cada: _cada,
        proximo: fecha,
        dia: mismaFecha ? e.dia : fecha.day,
        yaPagado: _pagado,
        avisar: _avisar,
        activo: e?.activo ?? true,
      ),
    );
    nav.pop();
    if (_avisar) await avisarSinPermiso(messenger, a);
  }

  Future<void> _borrar() async {
    final a = context.read<AgendaStore>();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    await a.borrarFijo(_e!);
    messenger.showSnackBar(
      SnackBar(
        content: const Text(
          'Gasto fijo borrado. Lo ya registrado se queda en Movimientos.',
        ),
        action: SnackBarAction(
          label: 'Deshacer',
          textColor: Marea.turquesa,
          onPressed: () => a.guardarFijo(_e),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cat = context.watch<FinanzasStore>().cat;
    final h = DateTime.now();
    Widget etiqueta(String t) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Text(
        t,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
      ),
    );
    Widget opcion(String t, bool sel, VoidCallback f) => ChoiceChip(
      label: Text(t),
      selected: sel,
      showCheckmark: false,
      labelStyle: TextStyle(color: sel ? Colors.white : Marea.tinta),
      onSelected: (_) => setState(f),
    );
    final toca = !DateTime(
      _proximo.year,
      _proximo.month,
      _proximo.day,
    ).isAfter(h);
    return Scaffold(
      appBar: AppBar(
        title: Text(_e == null ? 'Nuevo gasto fijo' : 'Editar gasto fijo'),
        actions: [
          if (_e != null)
            IconButton(
              tooltip: 'Borrar',
              onPressed: _borrar,
              icon: Icon(Icons.delete_outline_rounded, color: Marea.gasto),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              TextField(
                key: const Key('concepto-fijo'),
                controller: _concepto,
                autofocus: _e == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: '¿Qué pagas?',
                  hintText: 'Ej. renta del local',
                ),
              ),
              const SizedBox(height: 12),
              CampoMonto(
                key: const Key('monto-fijo'),
                controller: _monto,
                etiqueta: '¿Cuánto?',
              ),
              etiqueta('¿Cada cuándo?'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in Repetir.values.where(
                    (r) => r != Repetir.nunca && r != Repetir.dia,
                  ))
                    opcion(r.etiqueta, _cada == r, () => _cada = r),
                ],
              ),
              const SizedBox(height: 14),
              Card(
                child: ListTile(
                  leading: Icon(
                    Icons.calendar_month_rounded,
                    color: Marea.marca,
                  ),
                  title: const Text(
                    'Próximo pago',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    toca
                        ? '${fechaLarga(_proximo)} · se registra al guardar'
                        : fechaLarga(_proximo),
                  ),
                  trailing: const Icon(Icons.edit_rounded, size: 20),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _proximo,
                      firstDate: DateTime(h.year - 1, h.month, h.day),
                      lastDate: DateTime(h.year + 2),
                      locale: const Locale('es', 'MX'),
                    );
                    if (d != null) setState(() => _proximo = d);
                  },
                ),
              ),
              etiqueta('Cuando llegue la fecha, registrarlo como'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  opcion('Por pagar', !_pagado, () => _pagado = false),
                  opcion('Ya pagado', _pagado, () => _pagado = true),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _pagado
                    ? 'Úsalo si se cobra solo (domiciliado): se resta de inmediato.'
                    : 'Aparecerá en “Debes” hasta que lo marques como pagado.',
                style: TextStyle(color: Marea.gris, fontSize: 12.5),
              ),
              etiqueta('Categoría'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in cat.gastos)
                    opcion(c, _categoria == c, () => _categoria = c),
                ],
              ),
              etiqueta('Forma de pago'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in cat.metodos)
                    opcion(
                      m,
                      _metodo == m,
                      () => _metodo = _metodo == m ? '' : m,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _proveedor,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'A quién le pagas (opcional)',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _avisar,
                onChanged: (v) => setState(() => _avisar = v),
                title: const Text(
                  'Avisarme',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Un día antes y el mismo día, a las 9:00'),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: BarraGuardar(
        error: _err,
        texto: 'Guardar gasto fijo',
        onGuardar: _guardar,
      ),
    );
  }
}
