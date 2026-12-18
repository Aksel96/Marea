import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/catalogos.dart';
import '../models/movimiento.dart';
import '../state/finanzas_store.dart';
import '../state/tickets_store.dart';
import '../theme.dart';
import '../utils/cuentas.dart';
import '../utils/format.dart';
import '../widgets/pago.dart';
import '../widgets/foto_producto.dart';
import 'clientes.dart';
import 'comprobante.dart';
import 'devolucion.dart';

Future<void> abrirEditor(
  BuildContext context, {
  Movimiento? existente,
  TipoMov tipo = TipoMov.ingreso,
}) {
  final ancho = MediaQuery.sizeOf(context).width;
  final hijo = EditorMovimiento(
    existente: existente,
    tipoInicial: existente?.tipo ?? tipo,
  );
  if (ancho >= 720) {
    return showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Marea.espuma,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 820),
          child: hijo,
        ),
      ),
    );
  }
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Marea.espuma,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => FractionallySizedBox(heightFactor: .94, child: hijo),
  );
}

class EditorMovimiento extends StatefulWidget {
  const EditorMovimiento({
    super.key,
    this.existente,
    required this.tipoInicial,
  });
  final Movimiento? existente;
  final TipoMov tipoInicial;
  @override
  State<EditorMovimiento> createState() => _EditorMovimientoState();
}

class _EditorMovimientoState extends State<EditorMovimiento> {
  late TipoMov _tipo = widget.tipoInicial;
  late final _monto = TextEditingController(
    text: widget.existente == null ? '' : _fmtMonto(widget.existente!.monto),
  );
  late final _concepto = TextEditingController(
    text: widget.existente?.concepto ?? '',
  );
  late final _quien = TextEditingController(
    text: widget.existente?.contraparte ?? '',
  );
  late final _notas = TextEditingController(
    text: widget.existente?.notas ?? '',
  );
  late DateTime _fecha = widget.existente?.fecha ?? DateTime.now();
  late String? _categoria = widget.existente?.categoria;
  late String? _metodo = widget.existente?.metodo;
  late bool _pendiente = widget.existente?.pendiente ?? false;
  bool _mas = false;
  String? _errMonto;
  Uint8List? _ticket;
  bool _ticketCambio = false;

  static String _fmtMonto(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

  @override
  void initState() {
    super.initState();
    _mas = (widget.existente?.notas.isNotEmpty ?? false);
    final id = widget.existente?.id;
    if (id != null) {
      context.read<TicketsStore>().leer(id).then((b) {
        if (mounted && !_ticketCambio) setState(() => _ticket = b);
      });
    }
  }

  @override
  void dispose() {
    for (final c in [_monto, _concepto, _quien, _notas]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _tomarTicket() async {
    // El navegador tiene poco espacio: ahí se guarda más chica.
    final b = await tomarFoto(context, lado: kIsWeb ? 1000 : 1500);
    if (b == null || !mounted) return;
    setState(() {
      _ticket = b;
      _ticketCambio = true;
    });
  }

  Future<void> _guardar() async {
    final s = context.read<FinanzasStore>();
    final monto = double.tryParse(_monto.text.replaceAll(',', '').trim());
    if (monto == null || monto <= 0) {
      setState(() => _errMonto = 'Escribe cuánto fue');
      return;
    }
    final cats = _tipo == TipoMov.ingreso ? s.cat.ingresos : s.cat.gastos;
    final cat = (_categoria != null && cats.contains(_categoria))
        ? _categoria!
        : (_categoria ?? cats.last);
    final base = widget.existente;
    final m = Movimiento(
      id: base?.id ?? s.nuevoId(),
      fecha: _fecha,
      tipo: _tipo,
      concepto: _concepto.text.trim().isEmpty ? cat : _concepto.text.trim(),
      categoria: cat,
      contraparte: _quien.text.trim(),
      metodo: _metodo ?? '',
      pendiente: _pendiente,
      monto: monto,
      notas: _notas.text.trim(),
      demo: base?.demo ?? false,
    );
    final tickets = context.read<TicketsStore>();
    var cupo = true;
    if (_ticketCambio) {
      if (_ticket == null) {
        await tickets.quitar(m.id);
      } else {
        cupo = await tickets.poner(m.id, _ticket!);
      }
    }
    await s.guardarMovimiento(m);
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          !cupo
              ? 'Se guardó, pero la foto no cupo en este navegador. Usa la app en tu teléfono para guardar más fotos.'
              : base == null
              ? '${_tipo == TipoMov.ingreso ? 'Ingreso' : 'Gasto'} de ${dinero(monto)} guardado${s.conectado ? ' · enviando a Sheets' : ''}'
              : 'Cambios guardados',
        ),
      ),
    );
  }

  Future<void> _eliminar() async {
    final s = context.read<FinanzasStore>();
    final messenger = ScaffoldMessenger.of(context);
    final m = await s.eliminar(widget.existente!.id);
    if (!mounted) return;
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Movimiento eliminado'),
        action: SnackBarAction(
          label: 'Deshacer',
          textColor: Marea.turquesa,
          onPressed: () => s.guardarMovimiento(m!),
        ),
      ),
    );
  }

  /// Cierra el editor y sigue con otra pantalla (comprobante, devolución…).
  void _despues(String accion) {
    final s = context.read<FinanzasStore>();
    final m =
        s.movimientos.where((x) => x.id == widget.existente!.id).firstOrNull ??
        widget.existente!;
    final nav = Navigator.of(context);
    nav.pop();
    final c = nav.context;
    switch (accion) {
      case 'comprobante':
        final folio = folioDe(m);
        final movs = folio == null
            ? [m]
            : [
                for (final x in s.movimientos.reversed)
                  if (folioDe(x) == folio) x,
              ];
        final k = claveNombre(m.contraparte);
        final saldo = k.isEmpty
            ? null
            : centavos(
                s.movimientos
                    .where(
                      (x) =>
                          x.pendiente &&
                          x.esIngreso &&
                          claveNombre(x.contraparte) == k,
                    )
                    .fold<double>(0, (a, x) => a + x.monto),
              );
        nav.push(
          MaterialPageRoute(
            builder: (_) => ComprobantePage(
              datos: DatosComprobante.deMovimientos(
                s.negocio,
                movs,
                saldo: saldo,
              ),
            ),
          ),
        );
      case 'devolucion':
        abrirDevolucion(c, m);
      case 'pago':
        registrarPago(c, [m]);
      case 'ficha':
        nav.push(
          MaterialPageRoute(
            builder: (_) => FichaPage(clave: claveNombre(m.contraparte)),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<FinanzasStore>();
    final ingreso = _tipo == TipoMov.ingreso;
    final ex = widget.existente;
    final color = ingreso ? Marea.ingreso : Marea.gasto;
    final cats = ingreso ? s.cat.ingresos : s.cat.gastos;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.existente == null
                      ? 'Nuevo movimiento'
                      : 'Editar movimiento',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              if (ex != null &&
                  (ex.esIngreso ||
                      ex.pendiente ||
                      ex.contraparte.trim().isNotEmpty))
                PopupMenuButton<String>(
                  key: const Key('mas-editor'),
                  tooltip: 'Más opciones',
                  icon: const Icon(Icons.more_vert_rounded),
                  onSelected: _despues,
                  itemBuilder: (_) => [
                    if (ex.esIngreso)
                      const PopupMenuItem(
                        value: 'comprobante',
                        child: ListTile(
                          leading: Icon(Icons.receipt_long_rounded),
                          title: Text('Enviar comprobante'),
                        ),
                      ),
                    if (ex.pendiente)
                      const PopupMenuItem(
                        value: 'pago',
                        child: ListTile(
                          leading: Icon(Icons.payments_rounded),
                          title: Text('Registrar pago o abono'),
                        ),
                      ),
                    if (ex.esIngreso)
                      const PopupMenuItem(
                        value: 'devolucion',
                        child: ListTile(
                          leading: Icon(Icons.undo_rounded),
                          title: Text('Devolución'),
                        ),
                      ),
                    if (ex.contraparte.trim().isNotEmpty)
                      PopupMenuItem(
                        value: 'ficha',
                        child: ListTile(
                          leading: const Icon(Icons.person_rounded),
                          title: Text(
                            'Ver a ${ex.contraparte}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                  ],
                ),
              if (widget.existente != null)
                IconButton(
                  tooltip: 'Eliminar',
                  onPressed: _eliminar,
                  icon: Icon(Icons.delete_outline_rounded, color: Marea.gasto),
                ),
              IconButton(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            children: [
              // Tipo
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Marea.bruma,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    for (final t in TipoMov.values)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: _tipo == t,
                          label: t == TipoMov.ingreso
                              ? 'Entrada de dinero'
                              : 'Salida de dinero',
                          excludeSemantics: true,
                          child: GestureDetector(
                            onTap: () => setState(() {
                              _tipo = t;
                              _categoria = null;
                            }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: _tipo == t
                                    ? Marea.superficie
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: _tipo == t
                                    ? [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: .06,
                                          ),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    t == TipoMov.ingreso
                                        ? Icons.south_west_rounded
                                        : Icons.north_east_rounded,
                                    size: 18,
                                    color: _tipo == t
                                        ? (t == TipoMov.ingreso
                                              ? Marea.ingreso
                                              : Marea.gasto)
                                        : Marea.gris,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    t == TipoMov.ingreso
                                        ? 'Entró dinero'
                                        : 'Salió dinero',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: _tipo == t
                                          ? Marea.tinta
                                          : Marea.gris,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              // Monto grande
              Center(
                child: Text(
                  '¿Cuánto?',
                  style: TextStyle(
                    color: Marea.gris,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    r'$',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 70,
                      maxWidth: 300,
                    ),
                    child: IntrinsicWidth(
                      child: TextField(
                        controller: _monto,
                        autofocus: widget.existente == null,
                        textAlign: TextAlign.center,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                        ],
                        onChanged: (_) => setState(() => _errMonto = null),
                        style: TextStyle(
                          fontSize: 44,
                          fontWeight: FontWeight.w800,
                          color: color,
                          letterSpacing: -.5,
                        ),
                        decoration: InputDecoration(
                          filled: false,
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: '0',
                          hintStyle: TextStyle(
                            color: color.withValues(alpha: .3),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_errMonto != null)
                Center(
                  child: Text(
                    _errMonto!,
                    style: TextStyle(
                      color: Marea.gasto,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              TextField(
                controller: _concepto,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: ingreso
                      ? '¿Qué vendiste o cobraste?'
                      : '¿En qué gastaste?',
                  hintText: ingreso
                      ? 'Ej. 3 pasteles, corte de cabello…'
                      : 'Ej. compra de harina, pago de luz…',
                  prefixIcon: const Icon(Icons.edit_note_rounded),
                ),
              ),
              const SizedBox(height: 20),
              _Etiqueta('Categoría'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in cats)
                    ChoiceChip(
                      avatar: Icon(
                        iconoCategoria(c),
                        size: 18,
                        color: _categoria == c ? Colors.white : color,
                      ),
                      label: Text(c),
                      selected: _categoria == c,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        color: _categoria == c ? Colors.white : Marea.tinta,
                        fontWeight: FontWeight.w600,
                      ),
                      selectedColor: color,
                      onSelected: (_) => setState(() => _categoria = c),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              _Etiqueta('¿Ya se ${ingreso ? 'cobró' : 'pagó'}?'),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: _pendiente
                      ? Marea.pendienteSuave
                      : Marea.agua,
                  side: BorderSide(color: Marea.linea),
                  minimumSize: const Size(0, 48),
                ),
                segments: [
                  ButtonSegment(
                    value: false,
                    icon: const Icon(Icons.check_circle_rounded),
                    label: Text(ingreso ? 'Sí, cobrado' : 'Sí, pagado'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: const Icon(Icons.schedule_rounded),
                    label: Text(ingreso ? 'Me deben' : 'Lo debo'),
                  ),
                ],
                selected: {_pendiente},
                onSelectionChanged: (v) => setState(() => _pendiente = v.first),
              ),
              const SizedBox(height: 20),
              _Etiqueta('Fecha'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (txt, d) in [
                    ('Hoy', DateTime.now()),
                    ('Ayer', DateTime.now().subtract(const Duration(days: 1))),
                  ])
                    ChoiceChip(
                      label: Text(txt),
                      selected: _mismoDia(_fecha, d),
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        color: _mismoDia(_fecha, d)
                            ? Colors.white
                            : Marea.tinta,
                      ),
                      onSelected: (_) => setState(() => _fecha = d),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.calendar_month_rounded, size: 18),
                    label: Text(
                      _esHoyOAyer(_fecha) ? 'Otra fecha' : fechaCorta(_fecha),
                    ),
                    backgroundColor: _esHoyOAyer(_fecha) ? null : Marea.agua,
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _fecha,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                        locale: const Locale('es', 'MX'),
                      );
                      if (d != null) setState(() => _fecha = d);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _Etiqueta('¿Cómo ${ingreso ? 'te pagaron' : 'pagaste'}?'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in s.cat.metodos)
                    ChoiceChip(
                      label: Text(m),
                      selected: _metodo == m,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        color: _metodo == m ? Colors.white : Marea.tinta,
                      ),
                      onSelected: (sel) =>
                          setState(() => _metodo = sel ? m : null),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _quien,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: ingreso
                      ? 'Cliente (opcional)'
                      : 'Proveedor (opcional)',
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                ),
              ),
              const SizedBox(height: 12),
              _FotoTicket(
                foto: _ticket,
                ingreso: ingreso,
                onTomar: _tomarTicket,
                onQuitar: () => setState(() {
                  _ticket = null;
                  _ticketCambio = true;
                }),
              ),
              if (!_mas)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _mas = true),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Agregar nota'),
                  ),
                )
              else
                TextField(
                  controller: _notas,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Notas',
                    prefixIcon: Icon(Icons.notes_rounded),
                  ),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: color,
                  minimumSize: const Size(0, 56),
                ),
                onPressed: _guardar,
                icon: const Icon(Icons.check_rounded),
                label: Text(
                  widget.existente == null
                      ? 'Guardar ${ingreso ? 'ingreso' : 'gasto'}'
                      : 'Guardar cambios',
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
  static bool _esHoyOAyer(DateTime d) =>
      _mismoDia(d, DateTime.now()) ||
      _mismoDia(d, DateTime.now().subtract(const Duration(days: 1)));
}

class _FotoTicket extends StatelessWidget {
  const _FotoTicket({
    required this.foto,
    required this.ingreso,
    required this.onTomar,
    required this.onQuitar,
  });
  final Uint8List? foto;
  final bool ingreso;
  final VoidCallback onTomar, onQuitar;
  @override
  Widget build(BuildContext context) {
    final f = foto;
    if (f == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const Key('foto-ticket'),
          onPressed: onTomar,
          icon: const Icon(Icons.receipt_rounded),
          label: Text(
            ingreso
                ? 'Agregar foto del comprobante'
                : 'Agregar foto del ticket',
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Ver la foto en grande',
            child: InkWell(
              onTap: () => showDialog<void>(
                context: context,
                builder: (c) => Dialog.fullscreen(
                  backgroundColor: Colors.black,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: InteractiveViewer(
                          maxScale: 6,
                          child: Image.memory(f, fit: BoxFit.contain),
                        ),
                      ),
                      SafeArea(
                        child: IconButton(
                          tooltip: 'Cerrar',
                          onPressed: () => Navigator.pop(c),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  f,
                  key: const Key('ticket'),
                  width: 72,
                  height: 72,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Toca la foto para verla completa',
              style: TextStyle(color: Marea.gris, fontSize: 13),
            ),
          ),
          IconButton(
            tooltip: 'Cambiar foto',
            onPressed: onTomar,
            icon: const Icon(Icons.photo_camera_rounded),
          ),
          IconButton(
            tooltip: 'Quitar foto',
            onPressed: onQuitar,
            icon: Icon(Icons.delete_outline_rounded, color: Marea.gasto),
          ),
        ],
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.t);
  final String t;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      t,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
    ),
  );
}
