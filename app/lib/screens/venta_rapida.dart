import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../models/carrito.dart';
import '../models/producto.dart';
import '../state/finanzas_store.dart';
import '../state/inventario_store.dart';
import '../theme.dart';
import '../utils/cuentas.dart';
import '../utils/format.dart';
import '../widgets/campos.dart';
import '../widgets/comunes.dart';
import '../widgets/escaner.dart';
import '../widgets/foto_producto.dart';
import 'comprobante.dart';
import 'producto_editor.dart';

Future<void> abrirVentaRapida(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const VentaRapidaPage()));

/// Escanea, escanea, cobra. La cámara se queda abierta mientras se arma la venta.
class VentaRapidaPage extends StatefulWidget {
  const VentaRapidaPage({super.key, this.conCamara = true});

  /// false en pruebas, donde no hay cámara.
  final bool conCamara;
  @override
  State<VentaRapidaPage> createState() => _VentaRapidaPageState();
}

class _VentaRapidaPageState extends State<VentaRapidaPage> {
  final _carrito = Carrito();
  final _filtro = FiltroLecturas();
  final _buscar = TextEditingController();
  final _foco = FocusNode();
  late final MobileScannerController? _camara = widget.conCamara
      ? MobileScannerController(
          formats: formatosCodigo,
          detectionSpeed: DetectionSpeed.normal,
        )
      : null;
  bool _verCamara = true;
  bool _ocupado = false; // hay un diálogo abierto: no se leen códigos
  String? _ultimo;

  @override
  void dispose() {
    _camara?.dispose();
    _buscar.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _detectado(BarcodeCapture c) {
    final v = c.barcodes
        .map((b) => b.rawValue?.trim())
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .firstOrNull;
    if (v == null || !_filtro.acepta(v, DateTime.now()) || _ocupado) return;
    _porCodigo(v);
  }

  void _agregar(Producto p) {
    HapticFeedback.mediumImpact();
    setState(() {
      final l = _carrito.agregar(p);
      _ultimo = '${p.nombre} · ${l.cantidad}';
    });
  }

  Future<void> _porCodigo(String codigo) async {
    final inv = context.read<InventarioStore>();
    final p = inv.porCodigo(codigo);
    if (p != null) return _agregar(p);
    _ocupado = true;
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Ese código no está en tu inventario'),
        content: Text(codigo),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Ignorar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, 'suelto'),
            child: const Text('Sólo cobrarlo'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(c, 'alta'),
            child: const Text('Darlo de alta'),
          ),
        ],
      ),
    );
    if (r == 'alta' && mounted) {
      final nuevo = await abrirEditorProducto(context, codigo: codigo);
      if (nuevo != null && mounted) _agregar(nuevo);
    } else if (r == 'suelto' && mounted) {
      await _suelto();
    }
    _ocupado = false;
  }

  Future<void> _suelto() async {
    _ocupado = true;
    final nombre = TextEditingController(), precio = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Otro artículo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CampoMonto(
              key: const Key('precio-suelto'),
              controller: precio,
              etiqueta: 'Precio',
              autofocus: true,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nombre,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: '¿Qué es? (opcional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('agregar-suelto'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Agregar'),
          ),
        ],
      ),
    );
    final monto = leerMonto(precio.text) ?? 0;
    if (ok == true && monto > 0 && mounted) {
      setState(() => _carrito.suelto(nombre.text, monto));
    }
    _ocupado = false;
  }

  // Los lectores USB o Bluetooth escriben el código y dan Enter.
  void _enviado(String t) {
    final q = t.trim();
    if (q.isEmpty) return;
    final inv = context.read<InventarioStore>();
    final porNombre = _resultados(inv, q);
    if (inv.porCodigo(q) == null && porNombre.length == 1) {
      _agregar(porNombre.single);
    } else if (inv.porCodigo(q) != null || RegExp(r'^\d{6,}$').hasMatch(q)) {
      _porCodigo(q);
    } else {
      return; // varios parecidos: que elija de la lista
    }
    setState(_buscar.clear);
    _foco.requestFocus();
  }

  List<Producto> _resultados(InventarioStore inv, String q) {
    final t = q.toLowerCase();
    return inv.productos
        .where(
          (p) => [
            p.nombre,
            p.codigo,
            p.talla,
            p.color,
            p.categoria,
          ].any((x) => x.toLowerCase().contains(t)),
        )
        .take(6)
        .toList();
  }

  Future<void> _cobrar() async {
    _ocupado = true;
    await abrirHoja<void>(
      context,
      _Cobrar(
        carrito: _carrito,
        // En cuanto se registra se vacía el carrito: aunque se cierre la hoja,
        // no se puede cobrar dos veces.
        alCobrar: () {
          if (mounted) {
            setState(() {
              _carrito.lineas.clear();
              _ultimo = null;
            });
          }
        },
      ),
    );
    _ocupado = false;
  }

  Future<bool> _confirmarSalida() async {
    if (_carrito.vacio) return true;
    return await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('¿Salir sin cobrar?'),
            content: const Text('Se perderá la lista de esta venta.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Seguir vendiendo'),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Marea.gasto),
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Salir'),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final inv = context.watch<InventarioStore>();
    final q = _buscar.text.trim();
    final res = q.isEmpty ? const <Producto>[] : _resultados(inv, q);
    final camara = _camara;
    return PopScope(
      canPop: _carrito.vacio,
      onPopInvokedWithResult: (salio, _) async {
        if (salio) return;
        final nav = Navigator.of(context);
        if (await _confirmarSalida()) {
          setState(_carrito.lineas.clear);
          WidgetsBinding.instance.addPostFrameCallback((_) => nav.pop());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Venta rápida'),
          actions: [
            if (camara != null)
              IconButton(
                tooltip: _verCamara ? 'Ocultar cámara' : 'Usar cámara',
                onPressed: () => setState(() => _verCamara = !_verCamara),
                icon: Icon(
                  _verCamara
                      ? Icons.videocam_off_rounded
                      : Icons.qr_code_scanner_rounded,
                ),
              ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                if (camara != null && _verCamara)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: SizedBox(
                      height: 190,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ColoredBox(color: Colors.black),
                          MobileScanner(
                            controller: camara,
                            onDetect: _detectado,
                            errorBuilder: (_, _) => const Center(
                              child: Padding(
                                padding: EdgeInsets.all(20),
                                child: Text(
                                  'No pudimos usar la cámara. Revisa el permiso, o busca el producto aquí abajo.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.white),
                                ),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              width: double.infinity,
                              color: Colors.black54,
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 12,
                              ),
                              child: Text(
                                _ultimo == null
                                    ? 'Apunta al código de barras'
                                    : '✓ $_ultimo',
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('buscar-venta'),
                        controller: _buscar,
                        focusNode: _foco,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: _enviado,
                        decoration: const InputDecoration(
                          hintText: 'Código o nombre',
                          prefixIcon: Icon(Icons.search_rounded),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      key: const Key('otro-articulo'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: _suelto,
                      child: const Text('Otro'),
                    ),
                  ],
                ),
                for (final p in res)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    leading: FotoProducto(p: p, size: 42, radio: 10),
                    title: Text(
                      p.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      [
                        if (p.descripcionCorta.isNotEmpty) p.descripcionCorta,
                        p.agotado ? 'Agotado' : '${p.existencia} en existencia',
                      ].join(' · '),
                    ),
                    trailing: Text(
                      dinero(p.precioVenta),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    onTap: () {
                      _agregar(p);
                      setState(_buscar.clear);
                    },
                  ),
                const SizedBox(height: 14),
                if (_carrito.vacio)
                  const VacioAmable(
                    icono: Icons.shopping_basket_rounded,
                    titulo: 'Empieza a escanear',
                    texto: 'Cada lectura suma una pieza. Al final cobras todo junto y tu inventario se actualiza solo.',
                  )
                else
                  Tarjeta(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        for (final (i, l) in _carrito.lineas.indexed) ...[
                          if (i > 0) const Divider(),
                          _Linea(
                            l: l,
                            onCambio: (n) => setState(
                              () => n <= 0
                                  ? _carrito.lineas.remove(l)
                                  : l.cantidad = n,
                            ),
                            onPrecio: () async {
                              final p = await pedirMonto(
                                context,
                                titulo: 'Precio de ${l.nombre}',
                                inicial: l.precio,
                              );
                              if (p != null && mounted) {
                                setState(() => l.precio = p);
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _carrito.vacio
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: FilledButton(
                    key: const Key('cobrar'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Marea.ingreso,
                      foregroundColor: Marea.sobre(Marea.ingreso),
                      minimumSize: const Size(double.infinity, 58),
                    ),
                    onPressed: _cobrar,
                    child: Text(
                      'Cobrar ${dinero(_carrito.total)} · ${_carrito.piezas} pieza${_carrito.piezas == 1 ? '' : 's'}',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _Linea extends StatelessWidget {
  const _Linea({
    required this.l,
    required this.onCambio,
    required this.onPrecio,
  });
  final LineaCarrito l;
  final ValueChanged<int> onCambio;
  final VoidCallback onPrecio;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onPrecio,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text.rich(
                  TextSpan(
                    text: '${dinero(l.precio)} c/u ',
                    children: [
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Icon(
                          Icons.edit_rounded,
                          size: 13,
                          color: Marea.gris,
                        ),
                      ),
                    ],
                  ),
                  style: TextStyle(color: Marea.gris, fontSize: 12.5),
                ),
                if (l.rebasa)
                  Text(
                    l.producto!.existencia <= 0
                        ? 'Agotado en tu inventario'
                        : 'Sólo tienes ${l.producto!.existencia} en inventario',
                    style: TextStyle(
                      color: Marea.gasto,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: l.cantidad == 1 ? 'Quitar' : 'Una menos',
          onPressed: () => onCambio(l.cantidad - 1),
          icon: Icon(
            l.cantidad == 1
                ? Icons.delete_outline_rounded
                : Icons.remove_rounded,
          ),
        ),
        Text(
          '${l.cantidad}',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        IconButton(
          tooltip: 'Una más',
          onPressed: () => onCambio(l.cantidad + 1),
          icon: const Icon(Icons.add_rounded),
        ),
        SizedBox(
          width: 84,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              dinero(l.total),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Cobrar extends StatefulWidget {
  const _Cobrar({required this.carrito, required this.alCobrar});
  final Carrito carrito;
  final VoidCallback alCobrar;
  @override
  State<_Cobrar> createState() => _CobrarState();
}

class _CobrarState extends State<_Cobrar> {
  late String? _metodo = context.read<FinanzasStore>().cat.metodos.firstOrNull;
  final _recibido = TextEditingController();
  final _cliente = TextEditingController();
  final _descuento = TextEditingController();
  bool _debe = false;
  bool _guardando = false;
  bool _conDescuento = false, _porciento = false;
  late final List<LineaCarrito>
  _lineas; // copia para el comprobante: el carrito se vacía al cobrar
  ({String folio, double descuento, double total})? _hecho;

  @override
  void initState() {
    super.initState();
    _lineas = [...widget.carrito.lineas];
  }

  @override
  void dispose() {
    _recibido.dispose();
    _cliente.dispose();
    _descuento.dispose();
    super.dispose();
  }

  double get _subtotal => centavos(widget.carrito.total);

  /// El descuento en pesos (si es porcentaje, ya convertido).
  double get _montoDescuento {
    if (!_conDescuento) return 0;
    final v = leerMonto(_descuento.text) ?? 0;
    final d = _porciento ? _subtotal * v / 100 : v;
    return centavos(d.clamp(0, _subtotal).toDouble());
  }

  Future<void> _confirmar() async {
    if (_guardando) return; // un doble toque no cobra dos veces
    setState(() => _guardando = true);
    // Antes de cobrar: al registrarse, el carrito se vacía.
    final d = _montoDescuento;
    final total = centavos(_subtotal - d);
    final r = await context.read<InventarioStore>().cobrar(
      widget.carrito,
      metodoPago: _debe ? '' : (_metodo ?? ''),
      cliente: _cliente.text,
      pendiente: _debe,
      descuento: d,
    );
    widget.alCobrar();
    if (mounted) {
      setState(() => _hecho = (folio: r.folio, descuento: d, total: total));
    }
  }

  Widget _listo(BuildContext context) {
    final h = _hecho!;
    final s = context.read<FinanzasStore>();
    final recibido = leerMonto(_recibido.text);
    final cambio =
        !_debe &&
            _metodo == 'Efectivo' &&
            recibido != null &&
            recibido > h.total
        ? recibido - h.total
        : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.check_circle_rounded, color: Marea.ingreso, size: 48),
        const SizedBox(height: 6),
        Text(
          _debe ? 'Fiado registrado' : 'Venta registrada',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        Text(
          dinero(h.total),
          textAlign: TextAlign.center,
          style: TextStyle(color: Marea.gris, fontSize: 16),
        ),
        if (cambio != null) ...[
          const SizedBox(height: 8),
          Text(
            'Su cambio: ${dinero(cambio)}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
        ],
        const SizedBox(height: 18),
        FilledButton.icon(
          key: const Key('comprobante-venta'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
          onPressed: () {
            final k = claveNombre(_cliente.text);
            final saldo = k.isEmpty
                ? null
                : centavos(
                    s.movimientos
                        .where(
                          (m) =>
                              m.pendiente &&
                              m.esIngreso &&
                              claveNombre(m.contraparte) == k,
                        )
                        .fold<double>(0, (a, m) => a + m.monto),
                  );
            final d = DatosComprobante.deVenta(
              negocio: s.negocio,
              folio: h.folio,
              lineas: _lineas,
              descuento: h.descuento,
              cliente: _cliente.text,
              metodo: _debe ? '' : (_metodo ?? ''),
              pendiente: _debe,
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
        TextButton(
          key: const Key('nueva-venta'),
          onPressed: () => Navigator.pop(context),
          child: const Text('Nueva venta'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_hecho != null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: _listo(context),
      );
    }
    final metodos = context.watch<FinanzasStore>().cat.metodos;
    final total = centavos(_subtotal - _montoDescuento);
    final recibido = leerMonto(_recibido.text);
    final cambio = recibido == null ? null : recibido - total;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Total',
            textAlign: TextAlign.center,
            style: TextStyle(color: Marea.gris),
          ),
          Text(
            dinero(total),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w800,
              color: Marea.ingreso,
            ),
          ),
          if (_montoDescuento > 0)
            Text(
              '${dinero(_subtotal)} − ${dinero(_montoDescuento)} de descuento',
              textAlign: TextAlign.center,
              style: TextStyle(color: Marea.gris),
            ),
          if (!_conDescuento)
            Center(
              child: TextButton.icon(
                key: const Key('agregar-descuento'),
                onPressed: () => setState(() => _conDescuento = true),
                icon: const Icon(Icons.sell_rounded, size: 18),
                label: const Text('Agregar descuento'),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('descuento'),
                      controller: _descuento,
                      autofocus: true,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Descuento',
                        prefixText: _porciento ? null : r'$ ',
                        suffixText: _porciento ? '%' : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    segments: const [
                      ButtonSegment(value: false, label: Text(r'$')),
                      ButtonSegment(value: true, label: Text('%')),
                    ],
                    selected: {_porciento},
                    onSelectionChanged: (v) =>
                        setState(() => _porciento = v.first),
                  ),
                  IconButton(
                    tooltip: 'Quitar descuento',
                    onPressed: () => setState(() {
                      _conDescuento = false;
                      _descuento.clear();
                    }),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          if (!_debe) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.center,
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
            if (_metodo == 'Efectivo') ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: CampoMonto(
                      key: const Key('recibido'),
                      controller: _recibido,
                      etiqueta: 'Recibes',
                      onChanged: () => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cambio != null && cambio < 0 ? 'Faltan' : 'Su cambio',
                          style: TextStyle(color: Marea.gris),
                        ),
                        Text(
                          cambio == null ? '—' : dinero(cambio.abs()),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                            color: cambio != null && cambio < 0
                                ? Marea.gasto
                                : Marea.tinta,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _debe,
            onChanged: (v) => setState(() => _debe = v),
            title: const Text(
              'Me lo van a pagar después',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          TextField(
            controller: _cliente,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: _debe ? '¿Quién te debe?' : 'Cliente (opcional)',
              prefixIcon: const Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('confirmar-cobro'),
            style: FilledButton.styleFrom(
              backgroundColor: Marea.ingreso,
              foregroundColor: Marea.sobre(Marea.ingreso),
              minimumSize: const Size(0, 56),
            ),
            onPressed: _guardando ? null : _confirmar,
            icon: const Icon(Icons.check_rounded),
            label: Text(_debe ? 'Registrar como fiado' : 'Listo, cobrado'),
          ),
        ],
      ),
    );
  }
}
