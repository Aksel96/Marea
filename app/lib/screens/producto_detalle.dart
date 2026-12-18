import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/producto.dart';
import '../state/finanzas_store.dart';
import '../state/inventario_store.dart';
import '../state/surtir_store.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/campos.dart';
import '../widgets/comunes.dart';
import '../widgets/foto_producto.dart';
import 'producto_editor.dart';

Future<void> abrirDetalleProducto(BuildContext context, Producto p) =>
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => DetalleProducto(id: p.id)));

class DetalleProducto extends StatelessWidget {
  const DetalleProducto({super.key, required this.id});
  final String id;

  Future<void> _eliminar(BuildContext context, Producto p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('¿Eliminar “${p.nombre}”?'),
        content: const Text(
          'Se borra del inventario con su foto e historial. Los gastos e ingresos ya registrados en Movimientos no se tocan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Marea.gasto,
              foregroundColor: Marea.sobre(Marea.gasto),
              minimumSize: const Size(0, 44),
            ),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final inv = context.read<InventarioStore>();
    Navigator.of(context).pop();
    await inv.eliminar(p);
  }

  @override
  Widget build(BuildContext context) {
    final inv = context.watch<InventarioStore>();
    final p = inv.porId(id);
    if (p == null) return const Scaffold(body: SizedBox.shrink());
    final ancho = MediaQuery.sizeOf(context).width;
    final lotes = [...p.lotes]..sort((a, b) => b.fecha.compareTo(a.fecha));
    final ventas = [...p.ventas]..sort((a, b) => b.fecha.compareTo(a.fecha));
    return Scaffold(
      backgroundColor: Marea.espuma,
      appBar: AppBar(
        title: const Text('Producto'),
        actions: [
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_rounded),
            onPressed: () => abrirEditorProducto(context, existente: p),
          ),
          PopupMenuButton<String>(
            tooltip: 'Más opciones',
            onSelected: (_) => _eliminar(context, p),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'x', child: Text('Eliminar producto')),
            ],
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              ancho < 600 ? 16 : 24,
              4,
              ancho < 600 ? 16 : 24,
              32,
            ),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    image: true,
                    button: p.tieneFoto,
                    label: p.tieneFoto
                        ? 'Foto de ${p.nombre}. Toca para verla en grande'
                        : 'Sin foto de ${p.nombre}',
                    excludeSemantics: true,
                    child: GestureDetector(
                      onTap: p.tieneFoto
                          ? () => showDialog<void>(
                              context: context,
                              builder: (_) => Dialog(
                                backgroundColor: Colors.transparent,
                                child: FittedBox(
                                  child: FotoProducto(
                                    p: p,
                                    size: 600,
                                    radio: 24,
                                  ),
                                ),
                              ),
                            )
                          : null,
                      child: FotoProducto(p: p, size: 120, radio: 22),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.nombre,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        if (p.descripcionCorta.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              p.descripcionCorta,
                              style: TextStyle(color: Marea.gris),
                            ),
                          ),
                        if (p.codigo.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.qr_code_2_rounded,
                                  size: 16,
                                  color: Marea.gris,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    p.codigo,
                                    style: TextStyle(
                                      color: Marea.gris,
                                      fontSize: 13,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 10),
                        _Existencia(p: p),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Tarjeta(
                color: Marea.bruma,
                child: Row(
                  children: [
                    Expanded(
                      child: _Dato(
                        'Precio ofertado',
                        dinero(p.precioVenta),
                        fuerte: true,
                      ),
                    ),
                    Expanded(
                      child: _Dato(
                        'Último costo',
                        p.lotes.isEmpty ? '—' : dinero(p.costoActual),
                      ),
                    ),
                    Expanded(
                      child: _Dato(
                        'Ganancia c/u',
                        p.lotes.isEmpty ? '—' : dinero(p.gananciaUnitaria),
                        color: p.gananciaUnitaria >= 0
                            ? Marea.ingreso
                            : Marea.gasto,
                        nota: p.lotes.isEmpty
                            ? null
                            : '${(p.margen * 100).toStringAsFixed(0)} %',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('vender-producto'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Marea.ingreso,
                        foregroundColor: Marea.sobre(Marea.ingreso),
                        minimumSize: const Size(0, 54),
                      ),
                      onPressed: p.agotado
                          ? null
                          : () => abrirHoja(context, _Vender(p: p)),
                      icon: const Icon(Icons.sell_rounded),
                      label: Text(p.agotado ? 'Agotado' : 'Vender'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('agregar-piezas'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 54),
                      ),
                      onPressed: () => abrirHoja(context, _AgregarPiezas(p: p)),
                      icon: const Icon(Icons.add_box_rounded),
                      label: const Text('Resurtir'),
                    ),
                  ),
                ],
              ),
              if (p.notas.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(p.notas, style: TextStyle(color: Marea.gris)),
              ],
              const SizedBox(height: 20),
              Tarjeta(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TituloSeccion(
                      'Compras',
                      subtitulo: lotes.isEmpty
                          ? null
                          : 'Costo promedio ${dinero(p.costoPromedio)} por pieza',
                    ),
                    if (lotes.isEmpty)
                      Text(
                        'Aún no registras compras de este producto.',
                        style: TextStyle(color: Marea.gris),
                      )
                    else
                      for (final l in lotes)
                        _FilaHistorial(
                          icono: Icons.inventory_2_rounded,
                          titulo:
                              '${l.cantidad} pza${l.cantidad == 1 ? '' : 's'} a ${dinero(l.costoUnitario)}',
                          detalle: [
                            fechaCorta(l.fecha),
                            if (l.proveedor.isNotEmpty) l.proveedor,
                          ].join(' · '),
                          total: dinero(l.total),
                          color: Marea.gasto,
                          onBorrar: () => _confirmar(
                            context,
                            'Se quitan ${l.cantidad} pzas del inventario'
                            '${l.movimientoId != null ? ' y su gasto en Movimientos' : ''}.',
                            () => inv.quitarLote(p, l),
                          ),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Tarjeta(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TituloSeccion(
                      'Ventas',
                      subtitulo: ventas.isEmpty
                          ? null
                          : '${p.vendidos} pza${p.vendidos == 1 ? '' : 's'} · ${dinero(p.totalVendido)}',
                    ),
                    if (ventas.isEmpty)
                      Text(
                        'Todavía no vendes piezas de este producto.',
                        style: TextStyle(color: Marea.gris),
                      )
                    else
                      for (final v in ventas)
                        _FilaHistorial(
                          icono: Icons.sell_rounded,
                          titulo:
                              '${v.cantidad} pza${v.cantidad == 1 ? '' : 's'} a ${dinero(v.precioUnitario)}',
                          detalle: fechaCorta(v.fecha),
                          total: dinero(v.total),
                          color: Marea.ingreso,
                          onBorrar: () => _confirmar(
                            context,
                            'Las piezas vuelven al inventario'
                            '${v.movimientoId != null ? ' y se borra su ingreso en Movimientos' : ''}.',
                            () => inv.cancelarVenta(p, v),
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> _confirmar(
    BuildContext context,
    String texto,
    Future<void> Function() accion,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Borrar este registro?'),
        content: Text(texto),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Marea.gasto,
              foregroundColor: Marea.sobre(Marea.gasto),
              minimumSize: const Size(0, 44),
            ),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (ok == true) await accion();
  }
}

class _Existencia extends StatelessWidget {
  const _Existencia({required this.p});
  final Producto p;
  @override
  Widget build(BuildContext context) {
    final n = p.existencia;
    final (fondo, color, texto) = p.agotado
        ? (Marea.gastoSuave, Marea.gasto, 'Agotado')
        : n <= 2
        ? (Marea.pendienteSuave, Marea.pendiente, 'Quedan $n')
        : (Marea.ingresoSuave, Marea.ingreso, '$n en existencia');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        texto,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(
    this.titulo,
    this.valor, {
    this.fuerte = false,
    this.color,
    this.nota,
  });
  final String titulo, valor;
  final bool fuerte;
  final Color? color;
  final String? nota;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(titulo, style: TextStyle(color: Marea.gris, fontSize: 12)),
      const SizedBox(height: 3),
      Text(
        valor,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: fuerte ? 18 : 16,
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      if (nota != null)
        Text(nota!, style: TextStyle(color: color ?? Marea.gris, fontSize: 12)),
    ],
  );
}

class _FilaHistorial extends StatelessWidget {
  const _FilaHistorial({
    required this.icono,
    required this.titulo,
    required this.detalle,
    required this.total,
    required this.color,
    required this.onBorrar,
  });
  final IconData icono;
  final String titulo, detalle, total;
  final Color color;
  final VoidCallback onBorrar;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Icon(icono, size: 20, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (detalle.isNotEmpty)
                Text(
                  detalle,
                  style: TextStyle(color: Marea.gris, fontSize: 12.5),
                ),
            ],
          ),
        ),
        Text(total, style: const TextStyle(fontWeight: FontWeight.w700)),
        IconButton(
          tooltip: 'Borrar',
          visualDensity: VisualDensity.compact,
          onPressed: onBorrar,
          icon: Icon(Icons.close_rounded, size: 18, color: Marea.gris),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------- vender

class _Vender extends StatefulWidget {
  const _Vender({required this.p});
  final Producto p;
  @override
  State<_Vender> createState() => _VenderState();
}

class _VenderState extends State<_Vender> {
  int _n = 1;
  late final _precio = TextEditingController(
    text: montoEditable(widget.p.precioVenta),
  );
  final _cliente = TextEditingController();
  String? _metodo = 'Efectivo';
  bool _pendiente = false;
  bool _ingreso = true;
  String? _err;

  @override
  void dispose() {
    _precio.dispose();
    _cliente.dispose();
    super.dispose();
  }

  Future<void> _vender() async {
    final precio = leerMonto(_precio.text);
    if (precio == null || precio < 0) {
      setState(() => _err = 'Escribe el precio');
      return;
    }
    final inv = context.read<InventarioStore>();
    final messenger = ScaffoldMessenger.of(context);
    await inv.vender(
      widget.p,
      cantidad: _n,
      precioUnitario: precio,
      metodoPago: _metodo ?? '',
      cliente: _cliente.text,
      pendiente: _pendiente,
      registrarIngreso: _ingreso,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Vendiste $_n × ${widget.p.nombre} en ${dinero(precio * _n)}'
          '${widget.p.agotado ? '. ¡Se agotó!' : ' · quedan ${widget.p.existencia}'}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final metodos = context.watch<FinanzasStore>().cat.metodos;
    final precio = leerMonto(_precio.text) ?? 0;
    final ganancia = (precio - widget.p.costoActual) * _n;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Vender ${widget.p.nombre}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _Contador(
            n: _n,
            max: widget.p.existencia,
            onCambio: (v) => setState(() => _n = v),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('precio-venta'),
            controller: _precio,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            onChanged: (_) => setState(() => _err = null),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            decoration: InputDecoration(
              prefixText: r'$ ',
              labelText: 'Precio por pieza',
              errorText: _err,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Total ${dinero(precio * _n)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              if (widget.p.lotes.isNotEmpty)
                Text(
                  '${ganancia >= 0 ? 'Ganas' : 'Pierdes'} ${dinero(ganancia.abs())}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: ganancia >= 0 ? Marea.ingreso : Marea.gasto,
                  ),
                ),
            ],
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
                  onSelected: (s) => setState(() => _metodo = s ? m : null),
                ),
            ],
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _pendiente,
            onChanged: _ingreso ? (v) => setState(() => _pendiente = v) : null,
            title: const Text(
              'Me lo van a pagar después',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          if (_pendiente || _cliente.text.isNotEmpty)
            TextField(
              controller: _cliente,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Cliente',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _ingreso,
            onChanged: (v) => setState(() => _ingreso = v),
            title: const Text(
              'Registrar como ingreso',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: const Text('Aparece en Movimientos y en Google Sheets'),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            key: const Key('confirmar-venta'),
            style: FilledButton.styleFrom(
              backgroundColor: Marea.ingreso,
              foregroundColor: Marea.sobre(Marea.ingreso),
              minimumSize: const Size(0, 56),
            ),
            onPressed: _vender,
            icon: const Icon(Icons.check_rounded),
            label: Text('Vender $_n pieza${_n == 1 ? '' : 's'}'),
          ),
        ],
      ),
    );
  }
}

class _Contador extends StatelessWidget {
  const _Contador({required this.n, required this.max, required this.onCambio});
  final int n, max;
  final ValueChanged<int> onCambio;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton.filledTonal(
        tooltip: 'Una pieza menos',
        onPressed: n > 1 ? () => onCambio(n - 1) : null,
        icon: const Icon(Icons.remove_rounded),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: Column(
          children: [
            Text(
              '$n',
              style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800),
            ),
            Text(
              'de $max',
              style: TextStyle(color: Marea.gris, fontSize: 12.5),
            ),
          ],
        ),
      ),
      IconButton.filledTonal(
        tooltip: 'Una pieza más',
        onPressed: n < max ? () => onCambio(n + 1) : null,
        icon: const Icon(Icons.add_rounded),
      ),
    ],
  );
}

// ---------------------------------------------------------------- resurtir

class _AgregarPiezas extends StatefulWidget {
  const _AgregarPiezas({required this.p});
  final Producto p;
  @override
  State<_AgregarPiezas> createState() => _AgregarPiezasState();
}

class _AgregarPiezasState extends State<_AgregarPiezas> {
  final _cantidad = TextEditingController(text: '1');
  late final _costo = TextEditingController(
    text: widget.p.lotes.isEmpty ? '' : montoEditable(widget.p.costoActual),
  );
  late final _proveedor = TextEditingController(
    text: widget.p.lotes.isEmpty
        ? ''
        : ([
            ...widget.p.lotes,
          ]..sort((a, b) => b.fecha.compareTo(a.fecha))).first.proveedor,
  );
  DateTime _fecha = DateTime.now();
  DestinoCompra? _destino;
  String? _err;

  @override
  void dispose() {
    _cantidad.dispose();
    _costo.dispose();
    _proveedor.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final n = int.tryParse(_cantidad.text.trim()) ?? 0;
    final costo = leerMonto(_costo.text);
    if (n <= 0 || costo == null || costo < 0) {
      setState(() => _err = 'Revisa cuántas piezas y a qué costo');
      return;
    }
    final inv = context.read<InventarioStore>();
    final destino =
        _destino ??
        (context.read<SurtirStore>().actual != null
            ? DestinoCompra.surtido
            : DestinoCompra.gasto);
    final messenger = ScaffoldMessenger.of(context);
    await inv.agregarPiezas(
      widget.p,
      cantidad: n,
      costoUnitario: costo,
      fecha: _fecha,
      proveedor: _proveedor.text,
      destino: destino,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '+$n ${widget.p.nombre}. Ahora hay ${widget.p.existencia}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final surtido = context.watch<SurtirStore>().actual != null;
    final destino =
        _destino ?? (surtido ? DestinoCompra.surtido : DestinoCompra.gasto);
    final total =
        (int.tryParse(_cantidad.text) ?? 0) * (leerMonto(_costo.text) ?? 0.0);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Resurtir ${widget.p.nombre}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _cantidad,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() => _err = null),
                  decoration: const InputDecoration(labelText: 'Piezas'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _costo,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  onChanged: (_) => setState(() => _err = null),
                  decoration: const InputDecoration(
                    prefixText: r'$ ',
                    labelText: 'Costo c/u',
                  ),
                ),
              ),
            ],
          ),
          if (_err != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _err!,
                style: TextStyle(
                  color: Marea.gasto,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final (t, d) in [
                ('Hoy', DateTime.now()),
                ('Ayer', DateTime.now().subtract(const Duration(days: 1))),
              ])
                ChoiceChip(
                  label: Text(t),
                  selected: _mismoDia(_fecha, d),
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    color: _mismoDia(_fecha, d) ? Colors.white : Marea.tinta,
                  ),
                  onSelected: (_) => setState(() => _fecha = d),
                ),
              ActionChip(
                avatar: const Icon(Icons.calendar_month_rounded, size: 18),
                label: Text(fechaCorta(_fecha)),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _fecha,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                    locale: const Locale('es', 'MX'),
                  );
                  if (d != null) setState(() => _fecha = d);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _proveedor,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Proveedor (opcional)',
            ),
          ),
          const SizedBox(height: 14),
          SelectorDestino(
            destino: destino,
            surtidoActivo: surtido,
            total: total,
            onCambio: (d) => setState(() => _destino = d),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('confirmar-piezas'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: _guardar,
            icon: const Icon(Icons.add_box_rounded),
            label: const Text('Agregar piezas'),
          ),
        ],
      ),
    );
  }

  static bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
