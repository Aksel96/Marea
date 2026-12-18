import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/agenda.dart';
import '../state/agenda_store.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/repeticion.dart';
import '../widgets/campos.dart';
import '../widgets/comunes.dart';

enum _Filtro { porHacer, pedidos, recordatorios, notas, hechas }

(IconData, Color, Color) estiloNota(TipoNota t) => switch (t) {
  TipoNota.nota => (Icons.sticky_note_2_rounded, Marea.bruma, Marea.marca),
  TipoNota.pedido => (
    Icons.shopping_bag_rounded,
    Marea.ingresoSuave,
    Marea.ingreso,
  ),
  TipoNota.recordatorio => (
    Icons.alarm_rounded,
    Marea.pendienteSuave,
    Marea.pendiente,
  ),
};

/// Notas, pedidos de clientes y recordatorios.
class NotasPage extends StatefulWidget {
  const NotasPage({super.key});
  @override
  State<NotasPage> createState() => _NotasPageState();
}

class _NotasPageState extends State<NotasPage> {
  _Filtro _f = _Filtro.porHacer;
  String _q = '';

  bool _pasa(Nota n) {
    final ok = switch (_f) {
      _Filtro.porHacer => !n.hecha,
      _Filtro.pedidos => !n.hecha && n.tipo == TipoNota.pedido,
      _Filtro.recordatorios => !n.hecha && n.tipo == TipoNota.recordatorio,
      _Filtro.notas => !n.hecha && n.tipo == TipoNota.nota,
      _Filtro.hechas => n.hecha,
    };
    if (!ok || _q.isEmpty) return ok;
    final q = _q.toLowerCase();
    return [
      n.titulo,
      n.texto,
      n.cliente,
      ...n.lista.map((r) => r.texto),
    ].any((t) => t.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AgendaStore>();
    final lista = a.notas.where(_pasa).toList();
    final pad = MediaQuery.sizeOf(context).width < 600 ? 16.0 : 28.0;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: ListView(
          padding: EdgeInsets.fromLTRB(pad, 8, pad, 120),
          children: [
            Text(
              'Notas y pedidos',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final (t, texto) in [
                  (TipoNota.pedido, 'Pedido'),
                  (TipoNota.recordatorio, 'Recordar'),
                  (TipoNota.nota, 'Nota'),
                ]) ...[
                  if (t != TipoNota.pedido) const SizedBox(width: 10),
                  Expanded(
                    child: _BotonNuevo(tipo: t, texto: texto),
                  ),
                ],
              ],
            ),
            if (a.notas.isNotEmpty) ...[
              const SizedBox(height: 14),
              TextField(
                onChanged: (v) => setState(() => _q = v.trim()),
                decoration: const InputDecoration(
                  hintText: 'Buscar por texto o cliente…',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (f, t) in [
                      (_Filtro.porHacer, 'Por hacer'),
                      (_Filtro.pedidos, 'Pedidos'),
                      (_Filtro.recordatorios, 'Recordatorios'),
                      (_Filtro.notas, 'Notas'),
                      (_Filtro.hechas, 'Terminados'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(t),
                          selected: _f == f,
                          showCheckmark: false,
                          labelStyle: TextStyle(
                            color: _f == f ? Colors.white : Marea.tinta,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) => setState(() => _f = f),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            if (lista.isEmpty)
              VacioAmable(
                icono: Icons.edit_note_rounded,
                titulo: a.notas.isEmpty
                    ? 'Apunta lo que no quieres olvidar'
                    : 'Nada por aquí',
                texto: a.notas.isEmpty
                    ? 'Anota los pedidos de tus clientes, listas de pendientes y recordatorios con fecha y hora.'
                    : 'Prueba con otro filtro o búsqueda.',
              ),
            for (final n in lista) ...[
              TarjetaNota(n: n, key: ValueKey(n.id)),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _BotonNuevo extends StatelessWidget {
  const _BotonNuevo({required this.tipo, required this.texto});
  final TipoNota tipo;
  final String texto;
  @override
  Widget build(BuildContext context) {
    final (icono, fondo, color) = estiloNota(tipo);
    return Material(
      color: fondo,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: Key('nueva-${tipo.name}'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => abrirEditorNota(context, tipo: tipo),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(
            children: [
              Icon(icono, color: color),
              const SizedBox(height: 6),
              Text(
                texto,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Marca una nota como hecha; en un pedido con total, ofrece registrar la venta.
Future<void> terminarNota(BuildContext context, Nota n) async {
  final a = context.read<AgendaStore>();
  final messenger = ScaffoldMessenger.of(context);
  if (n.hecha) return a.marcar(n, false);
  if (n.tipo != TipoNota.pedido || n.total <= 0 || n.movimientoId != null) {
    final repite = n.recordar != null && n.repetir != Repetir.nunca;
    await a.marcar(n, true);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          repite
              ? 'Listo. Te lo recordamos de nuevo: ${fechaHora(n.recordar!)}'
              : 'Marcado como terminado',
        ),
        action: repite
            ? null
            : SnackBarAction(
                label: 'Deshacer',
                textColor: Marea.turquesa,
                onPressed: () => a.marcar(n, false),
              ),
      ),
    );
    return;
  }
  var yaAnotado = false;
  final r = await showDialog<String>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: const Text('¿Registramos la venta?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pedido de ${dinero(n.total)}'
              '${n.anticipo > 0 ? ', con anticipo de ${dinero(n.anticipo)}. Restan ${dinero(n.resta)}.' : '.'}',
            ),
            if (n.anticipo > 0)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: yaAnotado,
                onChanged: (v) => set(() => yaAnotado = v!),
                title: const Text(
                  'El anticipo ya lo había registrado',
                  style: TextStyle(fontSize: 14),
                ),
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('pedido-cobrado'),
                onPressed: () => Navigator.pop(c, 'cobrado'),
                child: const Text('Sí, ya me pagaron todo'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                key: const Key('pedido-deben'),
                onPressed: () => Navigator.pop(c, 'debe'),
                child: Text(
                  n.anticipo > 0 ? 'Sí, me deben el resto' : 'Sí, me lo deben',
                ),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(c, 'no'),
                child: const Text('Entregar sin registrar'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  if (r == null) return;
  await a.entregar(
    n,
    registrar: r != 'no',
    debe: r == 'debe',
    anticipoRegistrado: yaAnotado,
  );
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        r == 'no' ? 'Pedido entregado' : 'Pedido entregado y venta registrada',
      ),
    ),
  );
}

class TarjetaNota extends StatelessWidget {
  const TarjetaNota({super.key, required this.n});
  final Nota n;

  @override
  Widget build(BuildContext context) {
    final a = context.read<AgendaStore>();
    final (icono, fondo, color) = estiloNota(n.tipo);
    final ahora = DateTime.now();
    final vencida =
        !n.hecha && n.recordar != null && n.recordar!.isBefore(ahora);
    final entregaTarde =
        !n.hecha &&
        n.entrega != null &&
        n.entrega!.isBefore(DateTime(ahora.year, ahora.month, ahora.day));
    Widget dato(IconData i, String t, {bool alerta = false}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(i, size: 15, color: alerta ? Marea.gasto : Marea.gris),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            t,
            style: TextStyle(
              fontSize: 12.5,
              color: alerta ? Marea.gasto : Marea.gris,
              fontWeight: alerta ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => abrirEditorNota(context, existente: n),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: fondo,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icono, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n.nombre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: n.hecha ? Marea.gris : Marea.tinta,
                        decoration: n.hecha ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if (n.texto.isNotEmpty && n.texto != n.nombre)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          n.texto,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Marea.gris,
                            fontSize: 13.5,
                            height: 1.35,
                          ),
                        ),
                      ),
                    for (final r in n.lista.take(6))
                      InkWell(
                        onTap: () => a.marcarRenglon(r, !r.listo),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Icon(
                                r.listo
                                    ? Icons.check_box_rounded
                                    : Icons.check_box_outline_blank_rounded,
                                size: 20,
                                color: r.listo ? Marea.ingreso : Marea.gris,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  r.texto,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: r.listo ? Marea.gris : Marea.tinta,
                                    decoration: r.listo
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (n.lista.length > 6)
                      Text(
                        'y ${n.lista.length - 6} más…',
                        style: TextStyle(color: Marea.gris, fontSize: 12.5),
                      ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        if (n.cliente.isNotEmpty)
                          dato(Icons.person_outline_rounded, n.cliente),
                        if (n.total > 0)
                          dato(
                            Icons.payments_outlined,
                            '${dinero(n.total)}${n.anticipo > 0 ? ' · resta ${dinero(n.resta)}' : ''}',
                          ),
                        if (n.entrega != null)
                          dato(
                            Icons.local_shipping_outlined,
                            'Entrega: ${fechaLarga(n.entrega!)}',
                            alerta: entregaTarde,
                          ),
                        if (n.recordar != null)
                          dato(
                            Icons.alarm_rounded,
                            '${fechaHora(n.recordar!)}${n.repetir == Repetir.nunca ? '' : ' · ${n.repetir.etiqueta.toLowerCase()}'}',
                            alerta: vencida,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                key: Key('terminar-${n.id}'),
                tooltip: n.hecha
                    ? 'Volver a pendientes'
                    : (n.tipo == TipoNota.pedido ? 'Entregado' : 'Terminado'),
                onPressed: () => terminarNota(context, n),
                icon: Icon(
                  n.hecha
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: n.hecha ? Marea.ingreso : Marea.gris,
                  size: 28,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- editor

Future<void> abrirEditorNota(
  BuildContext context, {
  Nota? existente,
  TipoNota tipo = TipoNota.nota,
}) => Navigator.of(context).push(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) =>
        EditorNota(existente: existente, tipo: existente?.tipo ?? tipo),
  ),
);

class EditorNota extends StatefulWidget {
  const EditorNota({super.key, this.existente, required this.tipo});
  final Nota? existente;
  final TipoNota tipo;
  @override
  State<EditorNota> createState() => _EditorNotaState();
}

class _EditorNotaState extends State<EditorNota> {
  // Se edita una copia: cerrar sin guardar no cambia nada.
  late final Nota _n = widget.existente == null
      ? Nota(id: context.read<AgendaStore>().nuevoId('nt'), tipo: widget.tipo)
      : Nota.fromJson(widget.existente!.toJson());
  late final _titulo = TextEditingController(text: _n.titulo);
  late final _texto = TextEditingController(text: _n.texto);
  late final _cliente = TextEditingController(text: _n.cliente);
  late final _tel = TextEditingController(text: _n.telefono);
  late final _total = TextEditingController(
    text: _n.total == 0 ? '' : montoEditable(_n.total),
  );
  late final _anticipo = TextEditingController(
    text: _n.anticipo == 0 ? '' : montoEditable(_n.anticipo),
  );
  final _renglon = TextEditingController();
  final _focoRenglon = FocusNode();
  String? _err;

  bool get _pedido => _n.tipo == TipoNota.pedido;

  @override
  void dispose() {
    for (final c in [
      _titulo,
      _texto,
      _cliente,
      _tel,
      _total,
      _anticipo,
      _renglon,
    ]) {
      c.dispose();
    }
    _focoRenglon.dispose();
    super.dispose();
  }

  void _agregarRenglon() {
    final t = _renglon.text.trim();
    if (t.isEmpty) return;
    setState(() => _n.lista.add(Renglon(t)));
    _renglon.clear();
    _focoRenglon.requestFocus();
  }

  Future<void> _elegirRecordatorio() async {
    final d = await pedirFechaHora(context, inicial: _n.recordar);
    if (d == null || !mounted) return;
    setState(() {
      _n.recordar = d;
      _err = null;
    });
  }

  Future<void> _elegirEntrega() async {
    final h = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _n.entrega ?? h,
      firstDate: DateTime(h.year - 1),
      lastDate: DateTime(h.year + 3),
      locale: const Locale('es', 'MX'),
      helpText: '¿Cuándo lo entregas?',
    );
    if (d == null) return;
    setState(() {
      _n.entrega = d;
      // Aviso sugerido: un día antes a las 9, si todavía alcanza.
      final antes = DateTime(d.year, d.month, d.day - 1, 9);
      if (_n.recordar == null && antes.isAfter(DateTime.now())) {
        _n.recordar = antes;
      }
    });
  }

  Future<void> _guardar() async {
    _agregarRenglon();
    _n
      ..titulo = _titulo.text.trim()
      ..texto = _texto.text.trim()
      ..cliente = _cliente.text.trim()
      ..telefono = _tel.text.trim()
      ..total = leerMonto(_total.text) ?? 0
      ..anticipo = leerMonto(_anticipo.text) ?? 0;
    String? err;
    if (_n.titulo.isEmpty &&
        _n.texto.isEmpty &&
        _n.lista.isEmpty &&
        _n.cliente.isEmpty) {
      err = 'Escribe algo para guardar';
    } else if (_n.tipo == TipoNota.recordatorio && _n.recordar == null) {
      err = 'Elige cuándo te lo recordamos';
    } else if (_n.anticipo > _n.total) {
      err = 'El anticipo no puede ser mayor que el total';
    }
    if (err != null) {
      setState(() => _err = err);
      return;
    }
    if (_n.recordar == null) _n.repetir = Repetir.nunca;
    final a = context.read<AgendaStore>();
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await a.guardarNota(_n);
    nav.pop();
    if (_n.recordar != null) await avisarSinPermiso(messenger, a);
  }

  Future<void> _borrar() async {
    final a = context.read<AgendaStore>();
    final messenger = ScaffoldMessenger.of(context);
    final n = widget.existente!;
    Navigator.of(context).pop();
    await a.borrarNota(n);
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Se borró'),
        action: SnackBarAction(
          label: 'Deshacer',
          textColor: Marea.turquesa,
          onPressed: () => a.guardarNota(n),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nueva = widget.existente == null;
    final nombre = switch (_n.tipo) {
      TipoNota.nota => 'nota',
      TipoNota.pedido => 'pedido',
      TipoNota.recordatorio => 'recordatorio',
    };
    final titulo = nueva
        ? (_n.tipo == TipoNota.nota ? 'Nueva nota' : 'Nuevo $nombre')
        : 'Editar $nombre';
    return Scaffold(
      appBar: AppBar(
        title: Text(titulo),
        actions: [
          if (!nueva)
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
                key: const Key('titulo-nota'),
                controller: _titulo,
                autofocus: nueva,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: switch (_n.tipo) {
                    TipoNota.nota => 'Título (opcional)',
                    TipoNota.pedido => '¿Qué te pidieron?',
                    TipoNota.recordatorio => '¿Qué te recordamos?',
                  },
                  hintText: switch (_n.tipo) {
                    TipoNota.nota => null,
                    TipoNota.pedido => 'Ej. pastel de chocolate para 20',
                    TipoNota.recordatorio =>
                      'Ej. pagar la luz, llamar al proveedor',
                  },
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('texto-nota'),
                controller: _texto,
                minLines: _n.tipo == TipoNota.nota ? 5 : 2,
                maxLines: 12,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: _pedido
                      ? 'Detalles (talla, color, dirección…)'
                      : 'Escribe aquí',
                  alignLabelWithHint: true,
                ),
              ),
              if (_pedido) ...[
                const SizedBox(height: 12),
                TextField(
                  key: const Key('cliente-nota'),
                  controller: _cliente,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Cliente',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _tel,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'WhatsApp del cliente (opcional)',
                    prefixIcon: Icon(Icons.phone_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: CampoMonto(
                        key: const Key('total-nota'),
                        controller: _total,
                        etiqueta: 'Total',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CampoMonto(
                        key: const Key('anticipo-nota'),
                        controller: _anticipo,
                        etiqueta: 'Anticipo',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _FilaFecha(
                  icono: Icons.local_shipping_outlined,
                  titulo: 'Entrega',
                  valor: _n.entrega == null ? null : fechaLarga(_n.entrega!),
                  onTap: _elegirEntrega,
                  onQuitar: () => setState(() => _n.entrega = null),
                ),
              ],
              const SizedBox(height: 14),
              _FilaFecha(
                icono: Icons.alarm_rounded,
                titulo: 'Recordarme',
                valor: _n.recordar == null ? null : fechaHora(_n.recordar!),
                onTap: _elegirRecordatorio,
                onQuitar: () => setState(() => _n.recordar = null),
              ),
              if (_n.recordar != null && !_pedido) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in Repetir.values)
                      ChoiceChip(
                        label: Text(r.etiqueta),
                        selected: _n.repetir == r,
                        showCheckmark: false,
                        labelStyle: TextStyle(
                          color: _n.repetir == r ? Colors.white : Marea.tinta,
                        ),
                        onSelected: (_) => setState(() => _n.repetir = r),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              Text(
                _pedido ? 'Artículos del pedido' : 'Lista de pendientes',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                ),
              ),
              for (final r in _n.lista)
                Row(
                  children: [
                    Checkbox(
                      value: r.listo,
                      onChanged: (v) => setState(() => r.listo = v!),
                    ),
                    Expanded(child: Text(r.texto)),
                    IconButton(
                      tooltip: 'Quitar',
                      onPressed: () => setState(() => _n.lista.remove(r)),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('renglon-nota'),
                controller: _renglon,
                focusNode: _focoRenglon,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => _agregarRenglon(),
                decoration: InputDecoration(
                  hintText: 'Agregar a la lista',
                  suffixIcon: IconButton(
                    tooltip: 'Agregar',
                    onPressed: _agregarRenglon,
                    icon: const Icon(Icons.add_rounded),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: BarraGuardar(
        error: _err,
        texto: 'Guardar $nombre',
        onGuardar: _guardar,
      ),
    );
  }
}

class _FilaFecha extends StatelessWidget {
  const _FilaFecha({
    required this.icono,
    required this.titulo,
    required this.valor,
    required this.onTap,
    required this.onQuitar,
  });
  final IconData icono;
  final String titulo;
  final String? valor;
  final VoidCallback onTap, onQuitar;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(icono, color: Marea.marca),
      title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(valor ?? 'Sin fecha'),
      onTap: onTap,
      trailing: valor == null
          ? const Icon(Icons.add_rounded)
          : IconButton(
              tooltip: 'Quitar',
              onPressed: onQuitar,
              icon: const Icon(Icons.close_rounded),
            ),
    ),
  );
}
