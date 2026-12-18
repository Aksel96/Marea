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
import '../widgets/escaner.dart';
import '../widgets/foto_producto.dart';
import 'producto_detalle.dart';

/// Abre el formulario para dar de alta ([existente] nulo) o editar un producto.
Future<Producto?> abrirEditorProducto(
  BuildContext context, {
  Producto? existente,
  String? codigo,
}) => Navigator.of(context).push<Producto>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => EditorProducto(existente: existente, codigoInicial: codigo),
  ),
);

class EditorProducto extends StatefulWidget {
  const EditorProducto({super.key, this.existente, this.codigoInicial});
  final Producto? existente;
  final String? codigoInicial;
  @override
  State<EditorProducto> createState() => _EditorProductoState();
}

class _EditorProductoState extends State<EditorProducto> {
  Producto? get _e => widget.existente;

  late final _nombre = TextEditingController(text: _e?.nombre ?? '');
  late final _codigo = TextEditingController(
    text: _e?.codigo ?? widget.codigoInicial ?? '',
  );
  late final _categoria = TextEditingController(text: _e?.categoria ?? '');
  late final _talla = TextEditingController(text: _e?.talla ?? '');
  late final _color = TextEditingController(text: _e?.color ?? '');
  late final _precio = TextEditingController(
    text: _e == null ? '' : montoEditable(_e!.precioVenta),
  );
  late final _notas = TextEditingController(text: _e?.notas ?? '');
  // Sólo para altas (primera compra):
  final _cantidad = TextEditingController(text: '1');
  final _costo = TextEditingController();
  final _proveedor = TextEditingController();
  DateTime _fecha = DateTime.now();
  DestinoCompra? _destino;
  String? _metodo = 'Efectivo';

  Uint8List? _fotoNueva;
  bool _quitarFoto = false;
  String? _errNombre, _errPrecio, _errCantidad, _errCosto;
  bool _guardando = false;

  static const _tallasRapidas = ['CH', 'M', 'G', 'XG', 'Unitalla'];

  @override
  void dispose() {
    for (final c in [
      _nombre,
      _codigo,
      _categoria,
      _talla,
      _color,
      _precio,
      _notas,
      _cantidad,
      _costo,
      _proveedor,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _escanear() async {
    final c = await escanearCodigo(context);
    if (c == null || !mounted) return;
    final inv = context.read<InventarioStore>();
    final otro = inv.porCodigo(c);
    if (otro != null && otro.id != _e?.id) {
      final abrir = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Ese código ya existe'),
          content: Text(
            'Está en “${otro.nombre}”. ¿Quieres abrir ese producto?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('No, seguir aquí'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Abrir'),
            ),
          ],
        ),
      );
      if (abrir == true && mounted) {
        Navigator.of(context).pop();
        await abrirDetalleProducto(context, otro);
      }
      return;
    }
    setState(() => _codigo.text = c);
  }

  Future<void> _foto() async {
    final b = await tomarFoto(context);
    if (b != null && mounted) {
      setState(() {
        _fotoNueva = b;
        _quitarFoto = false;
      });
    }
  }

  Future<void> _guardar() async {
    final precio = leerMonto(_precio.text);
    final cantidad = int.tryParse(_cantidad.text.trim()) ?? 0;
    final costo = leerMonto(_costo.text);
    setState(() {
      _errNombre = _nombre.text.trim().isEmpty
          ? 'Escribe qué producto es'
          : null;
      _errPrecio = precio == null || precio < 0
          ? 'Escribe el precio de venta'
          : null;
      if (_e == null) {
        _errCantidad = cantidad < 0 ? 'Revisa la cantidad' : null;
        _errCosto = cantidad > 0 && (costo == null || costo < 0)
            ? 'Escribe cuánto te costó'
            : null;
      }
    });
    if ([_errNombre, _errPrecio, _errCantidad, _errCosto].any((e) => e != null)) {
      return;
    }
    setState(() => _guardando = true);
    final inv = context.read<InventarioStore>();
    final destino = _destino ?? _destinoInicial(context);
    Producto p;
    if (_e == null) {
      p = await inv.crear(
        nombre: _nombre.text,
        codigo: _codigo.text,
        categoria: _categoria.text,
        talla: _talla.text,
        color: _color.text,
        precioVenta: precio!,
        notas: _notas.text,
        cantidad: cantidad,
        costoUnitario: costo ?? 0,
        fechaCompra: _fecha,
        proveedor: _proveedor.text,
        foto: _fotoNueva,
        destino: cantidad > 0 && (costo ?? 0) > 0
            ? destino
            : DestinoCompra.ninguno,
        metodoPago: _metodo ?? '',
      );
    } else {
      p = _e!;
      await inv.actualizar(
        p,
        nombre: _nombre.text,
        codigo: _codigo.text,
        categoria: _categoria.text,
        talla: _talla.text,
        color: _color.text,
        precioVenta: precio!,
        notas: _notas.text,
        fotoNueva: _fotoNueva,
        quitarFoto: _quitarFoto,
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop(p);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          inv.fotoFallo
              ? 'Producto guardado, pero la foto no cupo en este dispositivo'
              : _e == null
              ? '“${p.nombre}” agregado al inventario'
              : 'Cambios guardados',
        ),
      ),
    );
  }

  DestinoCompra _destinoInicial(BuildContext context) =>
      context.read<SurtirStore>().actual != null
      ? DestinoCompra.surtido
      : DestinoCompra.gasto;

  @override
  Widget build(BuildContext context) {
    final inv = context.watch<InventarioStore>();
    final surtidoActivo = context.watch<SurtirStore>().actual != null;
    final metodos = context.watch<FinanzasStore>().cat.metodos;
    final destino = _destino ?? _destinoInicial(context);
    final precio = leerMonto(_precio.text) ?? 0;
    final costo = leerMonto(_costo.text) ?? 0;
    final costoRef = _e?.costoActual ?? costo;
    final ancho = MediaQuery.sizeOf(context).width;
    final cats = inv.categoriasUsadas;

    return Scaffold(
      backgroundColor: Marea.espuma,
      appBar: AppBar(
        title: Text(_e == null ? 'Agregar producto' : 'Editar producto'),
        leading: IconButton(
          tooltip: 'Cerrar',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              ancho < 600 ? 16 : 24,
              8,
              ancho < 600 ? 16 : 24,
              24,
            ),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CajaFoto(
                    existente: _e,
                    nueva: _fotoNueva,
                    quitada: _quitarFoto,
                    onTap: _foto,
                    onQuitar:
                        (_fotoNueva != null ||
                            (_e?.tieneFoto ?? false) && !_quitarFoto)
                        ? () => setState(() {
                            _fotoNueva = null;
                            _quitarFoto = _e?.tieneFoto ?? false;
                          })
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          key: const Key('codigo-producto'),
                          controller: _codigo,
                          decoration: const InputDecoration(
                            labelText: 'Código de barras',
                            hintText: 'Escanéalo o escríbelo',
                          ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _escanear,
                          icon: const Icon(Icons.qr_code_scanner_rounded),
                          label: const Text('Escanear'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('nombre-producto'),
                controller: _nombre,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() => _errNombre = null),
                decoration: InputDecoration(
                  labelText: '¿Qué producto es?',
                  hintText: 'Ej. Blusa de manta, tenis, aretes…',
                  errorText: _errNombre,
                  prefixIcon: const Icon(Icons.checkroom_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _categoria,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Tipo (opcional)',
                  hintText: 'Ej. Blusas, pantalones, accesorios',
                ),
              ),
              if (cats.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final c in cats)
                      ChoiceChip(
                        label: Text(c),
                        selected: _categoria.text.trim() == c,
                        showCheckmark: false,
                        labelStyle: TextStyle(
                          color: _categoria.text.trim() == c
                              ? Colors.white
                              : Marea.tinta,
                        ),
                        onSelected: (_) => setState(() => _categoria.text = c),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _talla,
                      onChanged: (_) => setState(() {}),
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(labelText: 'Talla'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _color,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(labelText: 'Color'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final t in _tallasRapidas)
                    ActionChip(
                      label: Text(t),
                      onPressed: () => setState(() => _talla.text = t),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              const TituloSeccion(
                '¿En cuánto lo ofreces?',
                subtitulo: 'Precio de venta al cliente',
              ),
              TextField(
                key: const Key('precio-producto'),
                controller: _precio,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                onChanged: (_) => setState(() => _errPrecio = null),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                ),
                decoration: InputDecoration(
                  prefixText: r'$ ',
                  labelText: 'Precio ofertado',
                  errorText: _errPrecio,
                ),
              ),
              if (precio > 0 && costoRef > 0) ...[
                const SizedBox(height: 10),
                _Margen(precio: precio, costo: costoRef),
              ],
              if (_e == null) ...[
                const SizedBox(height: 22),
                const TituloSeccion(
                  '¿Cuándo y a cuánto lo compraste?',
                  subtitulo: 'Así sabes tu costo y tu ganancia por pieza',
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('cantidad-producto'),
                        controller: _cantidad,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setState(() => _errCantidad = null),
                        decoration: InputDecoration(
                          labelText: 'Piezas',
                          errorText: _errCantidad,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        key: const Key('costo-producto'),
                        controller: _costo,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                        ],
                        onChanged: (_) => setState(() => _errCosto = null),
                        decoration: InputDecoration(
                          prefixText: r'$ ',
                          labelText: 'Costo c/u',
                          errorText: _errCosto,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _SelectorFecha(
                  fecha: _fecha,
                  onCambio: (d) => setState(() => _fecha = d),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _proveedor,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Proveedor (opcional)',
                    prefixIcon: Icon(Icons.store_mall_directory_outlined),
                  ),
                ),
                const SizedBox(height: 16),
                SelectorDestino(
                  destino: destino,
                  surtidoActivo: surtidoActivo,
                  total: (int.tryParse(_cantidad.text) ?? 0) * costo,
                  onCambio: (d) => setState(() => _destino = d),
                ),
                if (destino == DestinoCompra.gasto) ...[
                  const SizedBox(height: 10),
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
                          onSelected: (s) =>
                              setState(() => _metodo = s ? m : null),
                        ),
                    ],
                  ),
                ],
              ],
              const SizedBox(height: 16),
              TextField(
                controller: _notas,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notas (opcional)',
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            key: const Key('guardar-producto'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: _guardando ? null : _guardar,
            icon: const Icon(Icons.check_rounded),
            label: Text(
              _e == null ? 'Agregar al inventario' : 'Guardar cambios',
            ),
          ),
        ),
      ),
    );
  }
}

class _CajaFoto extends StatelessWidget {
  const _CajaFoto({
    required this.existente,
    required this.nueva,
    required this.quitada,
    required this.onTap,
    this.onQuitar,
  });
  final Producto? existente;
  final Uint8List? nueva;
  final bool quitada;
  final VoidCallback onTap;
  final VoidCallback? onQuitar;
  @override
  Widget build(BuildContext context) {
    Widget contenido;
    if (nueva != null) {
      contenido = ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Image.memory(nueva!, width: 130, height: 130, fit: BoxFit.cover),
      );
    } else if (existente != null && existente!.tieneFoto && !quitada) {
      contenido = FotoProducto(p: existente!, size: 130, radio: 18);
    } else {
      contenido = Container(
        width: 130,
        height: 130,
        decoration: BoxDecoration(
          color: Marea.bruma,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Marea.linea, width: 1.4),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_a_photo_rounded, color: Marea.marca, size: 30),
            SizedBox(height: 8),
            Text(
              'Tomar foto',
              style: TextStyle(fontWeight: FontWeight.w600, color: Marea.marca),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        InkWell(
          key: const Key('foto-producto'),
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: contenido,
        ),
        if (onQuitar != null)
          TextButton(onPressed: onQuitar, child: const Text('Quitar foto')),
      ],
    );
  }
}

class _Margen extends StatelessWidget {
  const _Margen({required this.precio, required this.costo});
  final double precio, costo;
  @override
  Widget build(BuildContext context) {
    final g = precio - costo;
    final pct = precio > 0 ? g / precio * 100 : 0;
    final ok = g > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: ok ? Marea.ingresoSuave : Marea.gastoSuave,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            ok ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            color: ok ? Marea.ingreso : Marea.gasto,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              ok
                  ? 'Ganas ${dinero(g)} por pieza (${pct.toStringAsFixed(0)} % del precio)'
                  : 'Pierdes ${dinero(-g)} por pieza: el costo es mayor al precio',
              style: TextStyle(
                color: ok ? Marea.ingreso : Marea.gasto,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectorFecha extends StatelessWidget {
  const _SelectorFecha({required this.fecha, required this.onCambio});
  final DateTime fecha;
  final ValueChanged<DateTime> onCambio;
  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: () async {
      final d = await showDatePicker(
        context: context,
        initialDate: fecha,
        firstDate: DateTime(2020),
        lastDate: DateTime.now(),
        locale: const Locale('es', 'MX'),
      );
      if (d != null) onCambio(d);
    },
    child: InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Fecha de compra',
        prefixIcon: Icon(Icons.calendar_month_rounded),
      ),
      child: Text(
        fechaLarga(fecha),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
  );
}

/// Elige si la compra va a gastos, al surtido en curso o sólo al inventario.
class SelectorDestino extends StatelessWidget {
  const SelectorDestino({
    super.key,
    required this.destino,
    required this.surtidoActivo,
    required this.total,
    required this.onCambio,
  });
  final DestinoCompra destino;
  final bool surtidoActivo;
  final double total;
  final ValueChanged<DestinoCompra> onCambio;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '¿Dónde anoto ${total > 0 ? 'los ${dinero(total)}' : 'lo que pagaste'}?',
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final (d, t, i) in [
            if (surtidoActivo)
              (
                DestinoCompra.surtido,
                'Surtido en curso',
                Icons.shopping_cart_rounded,
              ),
            (
              DestinoCompra.gasto,
              'Gasto en Movimientos',
              Icons.receipt_long_rounded,
            ),
            (DestinoCompra.ninguno, 'Ya lo anoté', Icons.check_rounded),
          ])
            ChoiceChip(
              avatar: Icon(
                i,
                size: 18,
                color: destino == d ? Colors.white : Marea.marca,
              ),
              label: Text(t),
              selected: destino == d,
              showCheckmark: false,
              labelStyle: TextStyle(
                color: destino == d ? Colors.white : Marea.tinta,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (_) => onCambio(d),
            ),
        ],
      ),
    ],
  );
}
