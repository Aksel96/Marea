import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/movimiento.dart';
import '../models/producto.dart';
import '../services/fotos/almacen.dart';
import 'finanzas_store.dart';
import 'surtir_store.dart';

/// Qué hacer con el dinero de una compra de mercancía.
enum DestinoCompra {
  /// Sólo inventario (por ejemplo, si ya lo anotaste en otro lado).
  ninguno,

  /// Se registra un gasto en Movimientos (y de ahí a Sheets).
  gasto,

  /// Se anota como compra del surtido en curso (Modo surtir).
  surtido,
}

/// Resumen del inventario completo.
class ResumenInventario {
  int productos = 0, piezas = 0, agotados = 0, estancados = 0;
  double valorCosto = 0, valorVenta = 0;
  double get gananciaPotencial => valorVenta - valorCosto;
}

/// Inventario: productos con foto, código de barras, compras (lotes) y ventas.
///
/// Se guarda en el dispositivo. Las ventas y compras pueden registrarse en
/// Movimientos para que cuadren con las finanzas y lleguen a Google Sheets.
class InventarioStore extends ChangeNotifier {
  InventarioStore(this.finanzas, this.surtir, {FotoAlmacen? fotos}) : fotos = fotos ?? FotoAlmacen() {
    finanzas.addListener(_alCambiarFinanzas);
  }

  final FinanzasStore finanzas;
  final SurtirStore surtir;
  final FotoAlmacen fotos;
  static const _clave = 'inventario';
  static const _uuid = Uuid();

  /// Días sin compras ni ventas para considerar un producto "estancado".
  static const diasEstancado = 60;

  SharedPreferences? _p;
  List<Producto> _productos = [];
  final Map<String, Uint8List?> _cacheFotos = {};

  List<Producto> get productos => _productos;

  Future<void> cargar() async {
    _p = await SharedPreferences.getInstance();
    final raw = _p!.getString(_clave);
    if (raw != null) {
      _productos = [for (final j in jsonDecode(raw) as List) Producto.fromJson(j as Map<String, dynamic>)];
      _ordenar();
    }
    notifyListeners();
  }

  void _alCambiarFinanzas() {
    if (finanzas.modo == ModoDatos.ninguno && _productos.isNotEmpty) {
      _productos = [];
      _cacheFotos.clear();
      notifyListeners();
    }
  }

  Future<void> _guardar() async {
    _p ??= await SharedPreferences.getInstance();
    await _p!.setString(_clave, jsonEncode([for (final p in _productos) p.toJson()]));
    notifyListeners();
  }

  void _ordenar() => _productos.sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));

  String _id(String prefijo) => '$prefijo-${_uuid.v4().substring(0, 8)}';

  Producto? porId(String id) => _productos.where((p) => p.id == id).firstOrNull;

  /// Busca por código de barras exacto (ignorando espacios).
  Producto? porCodigo(String codigo) {
    final c = codigo.trim();
    if (c.isEmpty) return null;
    return _productos.where((p) => p.codigo.trim() == c).firstOrNull;
  }

  ResumenInventario resumen() {
    final r = ResumenInventario();
    for (final p in _productos) {
      r.productos++;
      if (p.agotado) {
        r.agotados++;
        continue;
      }
      r.piezas += p.existencia;
      r.valorCosto += p.valorCosto;
      r.valorVenta += p.valorVenta;
      if ((p.diasSinMoverse ?? 0) >= diasEstancado) r.estancados++;
    }
    return r;
  }

  // ------------------------------------------------------------ fotos

  Future<Uint8List?> foto(String id) async {
    if (_cacheFotos.containsKey(id)) return _cacheFotos[id];
    final b = await fotos.leer(id);
    _cacheFotos[id] = b;
    return b;
  }

  /// true si la última foto no cupo (el navegador limita el espacio a ~5 MB).
  bool fotoFallo = false;

  Uint8List? fotoEnCache(String id) => _cacheFotos[id];

  Future<void> _ponerFoto(Producto p, Uint8List? bytes, {bool quitar = false}) async {
    fotoFallo = false;
    if (bytes != null) {
      try {
        await fotos.guardar(p.id, bytes);
      } catch (_) {
        fotoFallo = true; // el producto se guarda aunque la foto no quepa
        return;
      }
      _cacheFotos[p.id] = bytes;
      p.tieneFoto = true;
    } else if (quitar) {
      await fotos.borrar(p.id);
      _cacheFotos.remove(p.id);
      p.tieneFoto = false;
    }
  }

  // ------------------------------------------------------------ altas y cambios

  /// Da de alta un producto con su primera compra.
  Future<Producto> crear({
    required String nombre,
    String codigo = '',
    String categoria = '',
    String talla = '',
    String color = '',
    required double precioVenta,
    String notas = '',
    required int cantidad,
    required double costoUnitario,
    DateTime? fechaCompra,
    String proveedor = '',
    Uint8List? foto,
    DestinoCompra destino = DestinoCompra.ninguno,
    String metodoPago = '',
  }) async {
    final p = Producto(
      id: _id('pr'),
      nombre: nombre.trim().isEmpty ? 'Producto' : nombre.trim(),
      codigo: codigo.trim(),
      categoria: categoria.trim(),
      talla: talla.trim(),
      color: color.trim(),
      precioVenta: precioVenta,
      notas: notas.trim(),
    );
    await _ponerFoto(p, foto);
    _productos.add(p);
    if (cantidad > 0) {
      await _registrarLote(p,
          cantidad: cantidad,
          costoUnitario: costoUnitario,
          fecha: fechaCompra ?? DateTime.now(),
          proveedor: proveedor,
          destino: destino,
          metodoPago: metodoPago);
    }
    _ordenar();
    await _guardar();
    return p;
  }

  /// Guarda cambios de datos generales (no de compras ni ventas).
  Future<void> actualizar(
    Producto p, {
    required String nombre,
    required String codigo,
    required String categoria,
    required String talla,
    required String color,
    required double precioVenta,
    required String notas,
    Uint8List? fotoNueva,
    bool quitarFoto = false,
  }) async {
    p
      ..nombre = nombre.trim().isEmpty ? p.nombre : nombre.trim()
      ..codigo = codigo.trim()
      ..categoria = categoria.trim()
      ..talla = talla.trim()
      ..color = color.trim()
      ..precioVenta = precioVenta
      ..notas = notas.trim();
    await _ponerFoto(p, fotoNueva, quitar: quitarFoto);
    _ordenar();
    await _guardar();
  }

  /// Registra una nueva compra (más piezas) de un producto existente.
  Future<void> agregarPiezas(
    Producto p, {
    required int cantidad,
    required double costoUnitario,
    DateTime? fecha,
    String proveedor = '',
    DestinoCompra destino = DestinoCompra.ninguno,
    String metodoPago = '',
  }) async {
    if (cantidad <= 0) return;
    await _registrarLote(p,
        cantidad: cantidad,
        costoUnitario: costoUnitario,
        fecha: fecha ?? DateTime.now(),
        proveedor: proveedor,
        destino: destino,
        metodoPago: metodoPago);
    await _guardar();
  }

  Future<void> _registrarLote(
    Producto p, {
    required int cantidad,
    required double costoUnitario,
    required DateTime fecha,
    required String proveedor,
    required DestinoCompra destino,
    required String metodoPago,
  }) async {
    String? movId;
    final total = double.parse((cantidad * costoUnitario).toStringAsFixed(2));
    final concepto = '${p.nombre}${p.talla.isEmpty ? '' : ' (talla ${p.talla})'} × $cantidad';
    if (total > 0) {
      if (destino == DestinoCompra.surtido && surtir.actual != null) {
        await surtir.agregarCompra(
            concepto: concepto, monto: total, proveedor: proveedor, cantidad: '$cantidad pzas');
      } else if (destino == DestinoCompra.gasto ||
          (destino == DestinoCompra.surtido && surtir.actual == null)) {
        final m = Movimiento(
          id: finanzas.nuevoId(),
          fecha: fecha,
          tipo: TipoMov.gasto,
          concepto: 'Compra: $concepto',
          categoria: surtir.categoriaSugerida(),
          contraparte: proveedor.trim(),
          metodo: metodoPago,
          monto: total,
          notas: p.codigo.isEmpty ? '' : 'Código ${p.codigo}',
        );
        movId = m.id;
        await finanzas.guardarMovimiento(m);
      }
    }
    p.lotes.add(LoteCompra(
      id: _id('lt'),
      fecha: fecha,
      cantidad: cantidad,
      costoUnitario: costoUnitario,
      proveedor: proveedor.trim(),
      movimientoId: movId,
    ));
  }

  /// Vende piezas: baja la existencia y (opcional) registra el ingreso.
  Future<Movimiento?> vender(
    Producto p, {
    required int cantidad,
    required double precioUnitario,
    String metodoPago = '',
    String cliente = '',
    bool pendiente = false,
    bool registrarIngreso = true,
    DateTime? fecha,
  }) async {
    if (cantidad <= 0) return null;
    final f = fecha ?? DateTime.now();
    Movimiento? m;
    if (registrarIngreso && precioUnitario * cantidad > 0) {
      final ing = finanzas.cat.ingresos;
      final cat = ing.firstWhere((c) => c.toLowerCase().contains('venta'),
          orElse: () => ing.isEmpty ? 'Ventas de productos' : ing.first);
      m = Movimiento(
        id: finanzas.nuevoId(),
        fecha: f,
        tipo: TipoMov.ingreso,
        concepto: '${p.nombre}${p.talla.isEmpty ? '' : ' (talla ${p.talla})'}'
            '${cantidad > 1 ? ' × $cantidad' : ''}',
        categoria: cat,
        contraparte: cliente.trim(),
        metodo: metodoPago,
        pendiente: pendiente,
        monto: double.parse((cantidad * precioUnitario).toStringAsFixed(2)),
        notas: p.codigo.isEmpty ? '' : 'Código ${p.codigo}',
      );
      await finanzas.guardarMovimiento(m);
    }
    p.ventas.add(VentaProducto(
      id: _id('vt'),
      fecha: f,
      cantidad: cantidad,
      precioUnitario: precioUnitario,
      movimientoId: m?.id,
    ));
    await _guardar();
    return m;
  }

  /// Deshace una venta: devuelve las piezas y borra su ingreso si lo hubo.
  Future<void> cancelarVenta(Producto p, VentaProducto v) async {
    p.ventas.removeWhere((x) => x.id == v.id);
    if (v.movimientoId != null) await finanzas.eliminar(v.movimientoId!);
    await _guardar();
  }

  /// Borra una compra (lote). Si generó un gasto, también lo borra.
  Future<void> quitarLote(Producto p, LoteCompra l) async {
    p.lotes.removeWhere((x) => x.id == l.id);
    if (l.movimientoId != null) await finanzas.eliminar(l.movimientoId!);
    await _guardar();
  }

  Future<void> eliminar(Producto p) async {
    _productos.removeWhere((x) => x.id == p.id);
    if (p.tieneFoto) {
      await fotos.borrar(p.id);
      _cacheFotos.remove(p.id);
    }
    await _guardar();
  }

  /// Categorías ya usadas, para sugerirlas al capturar.
  List<String> get categoriasUsadas {
    final s = <String>{for (final p in _productos) if (p.categoria.isNotEmpty) p.categoria};
    return s.toList()..sort();
  }

  @override
  void dispose() {
    finanzas.removeListener(_alCambiarFinanzas);
    super.dispose();
  }
}
