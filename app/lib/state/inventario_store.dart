import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/carrito.dart';
import '../models/movimiento.dart';
import '../models/producto.dart';
import '../services/fotos/almacen.dart';
import '../services/inventario_sheets.dart';
import '../services/sheets_service.dart';
import '../utils/cuentas.dart';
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
/// Se guarda en el dispositivo y, con Google Sheets conectado, se respalda en
/// la hoja (todo menos las fotos). Las ventas y compras pueden registrarse en
/// Movimientos para que cuadren con las finanzas y lleguen a Google Sheets.
class InventarioStore extends ChangeNotifier {
  InventarioStore(this.finanzas, this.surtir, {FotoAlmacen? fotos}) : fotos = fotos ?? FotoAlmacen() {
    finanzas.addListener(_alCambiarFinanzas);
  }

  final FinanzasStore finanzas;
  final SurtirStore surtir;
  final FotoAlmacen fotos;
  static const _clave = 'inventario';
  static const _claveBase = 'inventarioBase';
  static const _uuid = Uuid();

  /// Días sin compras ni ventas para considerar un producto "estancado".
  static const diasEstancado = 60;

  SharedPreferences? _p;
  List<Producto> _productos = [];

  /// Lo que la hoja y este equipo tenían igual en la última sincronización
  /// (ID → huella), y de qué hoja se trata.
  String? _baseHoja;
  Map<String, String> _baseProductos = {}, _baseOperaciones = {};
  final Map<String, Uint8List?> _cacheFotos = {};

  List<Producto> get productos => _productos;

  Future<void> cargar() async {
    _p = await SharedPreferences.getInstance();
    final raw = _p!.getString(_clave);
    if (raw != null) {
      _productos = [for (final j in jsonDecode(raw) as List) Producto.fromJson(j as Map<String, dynamic>)];
      _ordenar();
    }
    final b = _p!.getString(_claveBase);
    if (b != null) {
      final j = jsonDecode(b) as Map<String, dynamic>;
      _baseHoja = j['hoja'] as String?;
      _baseProductos = Map<String, String>.from(j['p'] as Map);
      _baseOperaciones = Map<String, String>.from(j['o'] as Map);
    }
    notifyListeners();
    // Hasta aquí, para no sincronizar un inventario a medio cargar.
    finanzas.alSincronizar = _sincronizar;
    finanzas.solicitarSync();
  }

  void _alCambiarFinanzas() {
    if (finanzas.modo != ModoDatos.ninguno) return;
    _baseHoja = null;
    _baseProductos = {};
    _baseOperaciones = {};
    if (_productos.isNotEmpty) {
      _productos = [];
      _cacheFotos.clear();
      notifyListeners();
    }
  }

  Future<void> _guardar() async {
    await _escribirLocal();
    notifyListeners();
    finanzas.solicitarSync();
  }

  Future<void> _escribirLocal() async {
    _p ??= await SharedPreferences.getInstance();
    await _p!.setString(_clave, jsonEncode([for (final p in _productos) p.toJson()]));
  }

  // ------------------------------------------------------------ Google Sheets

  /// Mezcla el inventario con el de la hoja y envía lo que falte.
  Future<void> _sincronizar(SheetsService sheets, String hojaId) async {
    const tp = FilasInventario.productos, to = FilasInventario.operaciones;
    bool vigente() => finanzas.conectado && finanzas.hojaId == hojaId;

    final leido = await sheets.inventario.leer(hojaId);
    if (!vigente()) return;

    // --- Desde aquí y hasta escribir no hay esperas: nadie cambia nada en medio.
    final (hojaP, filasP, malosP) = _indexar(leido[0], (r) {
      final p = FilasInventario.aProducto(r);
      return p == null ? null : FilasInventario.deProducto(p);
    });
    final (hojaO, filasO, malosO) = _indexar(leido[1], (r) {
      final o = FilasInventario.aOperacion(r);
      if (o == null) return null;
      final p = Producto(id: o.producto, nombre: '', precioVenta: 0);
      return o.lote != null ? FilasInventario.deLote(p, o.lote!) : FilasInventario.deVenta(p, o.venta!);
    });

    var baseP = _baseHoja == hojaId ? _baseProductos : const <String, String>{};
    var baseO = _baseHoja == hojaId ? _baseOperaciones : const <String, String>{};
    // Una pestaña vaciada de golpe parece un accidente, no una baja: se repone.
    if (filasP.isEmpty) {
      baseP = const {};
      baseO = const {};
    } else if (filasO.isEmpty && baseO.length >= 5) {
      baseO = const {};
    }

    final mp = mezclar(tp, local: _filasProductos(), hoja: hojaP, base: baseP, invalidos: malosP);
    final mo = mezclar(to, local: _filasOperaciones(), hoja: hojaO, base: baseO, invalidos: malosO)
      ..removeWhere((_, r) => !mp.containsKey(r[1]));
    final cambioLocal = _aplicar(mp, mo);

    final finalP = _filasProductos(), finalO = _filasOperaciones();
    final cambios = [
      _cambios(tp, finalP, leido[0], filasP, hojaP),
      _cambios(to, finalO, leido[1], filasO, hojaO),
    ];
    final nuevaP = {for (final e in finalP.entries) e.key: FilasInventario.huella(tp, e.value)};
    final nuevaO = {for (final e in finalO.entries) e.key: FilasInventario.huella(to, e.value)};

    if (cambioLocal) {
      await _escribirLocal();
      notifyListeners();
    }
    if (cambios.any((c) => !c.vacio)) await sheets.inventario.escribir(hojaId, cambios);
    if (!vigente()) return;
    if (_baseHoja == hojaId && mapEquals(nuevaP, _baseProductos) && mapEquals(nuevaO, _baseOperaciones)) return;
    _baseHoja = hojaId;
    _baseProductos = nuevaP;
    _baseOperaciones = nuevaO;
    await _p!.setString(_claveBase, jsonEncode({'hoja': hojaId, 'p': nuevaP, 'o': nuevaO}));
  }

  Map<String, Fila> _filasProductos() => {for (final p in _productos) p.id: FilasInventario.deProducto(p)};

  Map<String, Fila> _filasOperaciones() => {
        for (final p in _productos) ...{
          for (final l in p.lotes) l.id: FilasInventario.deLote(p, l),
          for (final v in p.ventas) v.id: FilasInventario.deVenta(p, v),
        }
      };

  /// Renglones válidos por ID, número de fila de cada ID y los IDs ilegibles.
  static (Map<String, Fila>, Map<String, int>, Set<String>) _indexar(
      List<Fila> filas, Fila? Function(Fila) normalizar) {
    final validos = <String, Fila>{};
    final numero = <String, int>{};
    final malos = <String>{};
    for (var i = 0; i < filas.length; i++) {
      final id = FilasInventario.texto(filas[i], 0);
      if (id.isEmpty || numero.containsKey(id)) continue;
      numero[id] = i + 2;
      final n = normalizar(filas[i]);
      n == null ? malos.add(id) : validos[id] = n;
    }
    return (validos, numero, malos);
  }

  static CambiosPestana _cambios(Pestana t, Map<String, Fila> finales, List<Fila> crudas,
      Map<String, int> numero, Map<String, Fila> validos) {
    final c = CambiosPestana();
    for (final e in finales.entries) {
      final n = numero[e.key];
      if (n == null) {
        c.agregar.add(e.value);
      } else if (!FilasInventario.iguales(t, e.value, crudas[n - 2])) {
        c.actualizar[n] = e.value;
      }
    }
    for (final id in validos.keys) {
      if (!finales.containsKey(id)) c.borrar.add(numero[id]!);
    }
    return c;
  }

  /// Deja el inventario como la mezcla. Devuelve true si algo cambió.
  bool _aplicar(Map<String, Fila> prods, Map<String, Fila> ops) {
    const tp = FilasInventario.productos, to = FilasInventario.operaciones;
    String foto(Map<String, Fila> p, Map<String, Fila> o) => [
          for (final id in p.keys.toList()..sort()) FilasInventario.huella(tp, p[id]!),
          for (final id in o.keys.toList()..sort()) FilasInventario.huella(to, o[id]!),
        ].join('\n');
    if (foto(prods, ops) == foto(_filasProductos(), _filasOperaciones())) return false;

    // Se actualizan los mismos objetos porque las pantallas abiertas los usan.
    final lotes = {for (final p in _productos) for (final l in p.lotes) l.id: l};
    final ventas = {for (final p in _productos) for (final v in p.ventas) v.id: v};
    final previas = _filasOperaciones();
    final actuales = {for (final p in _productos) p.id: p};
    _productos = [
      for (final e in prods.entries)
        () {
          final n = FilasInventario.aProducto(e.value);
          final p = actuales[e.key];
          if (p == null) return n!;
          if (n == null) return p;
          return p
            ..nombre = n.nombre
            ..codigo = n.codigo
            ..categoria = n.categoria
            ..talla = n.talla
            ..color = n.color
            ..precioVenta = n.precioVenta
            ..notas = n.notas;
        }(),
    ];
    final porId = {for (final p in _productos) p.id: p};
    for (final p in _productos) {
      p.lotes.clear();
      p.ventas.clear();
    }
    for (final e in ops.entries) {
      final o = FilasInventario.aOperacion(e.value);
      final p = porId[e.value[1]];
      if (p == null) continue;
      // Lo que no cambió conserva su objeto original (con segundos exactos).
      final previa = previas[e.key];
      final igual = previa != null && FilasInventario.huella(to, previa) == FilasInventario.huella(to, e.value);
      final l = igual ? lotes[e.key] : o?.lote;
      final v = igual ? ventas[e.key] : o?.venta;
      if (l != null) p.lotes.add(l);
      if (v != null) p.ventas.add(v);
    }
    _ordenar();
    return true;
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
    double? total, // con descuento: el importe exacto de la línea
    String nota = '',
  }) async {
    if (cantidad <= 0) return null;
    final f = fecha ?? DateTime.now();
    final importe = centavos(total ?? cantidad * precioUnitario);
    Movimiento? m;
    if (registrarIngreso && importe > 0) {
      m = Movimiento(
        id: finanzas.nuevoId(),
        fecha: f,
        tipo: TipoMov.ingreso,
        concepto: '${p.nombre}${p.talla.isEmpty ? '' : ' (talla ${p.talla})'}'
            '${cantidad > 1 ? ' × $cantidad' : ''}',
        categoria: finanzas.categoriaVentas,
        contraparte: cliente.trim(),
        metodo: metodoPago,
        pendiente: pendiente,
        monto: importe,
        notas: [if (p.codigo.isNotEmpty) 'Código ${p.codigo}', if (nota.isNotEmpty) nota].join('\n'),
      );
      await finanzas.guardarMovimiento(m);
    }
    p.ventas.add(VentaProducto(
      id: _id('vt'),
      fecha: f,
      cantidad: cantidad,
      precioUnitario: total == null ? precioUnitario : centavos(importe / cantidad),
      movimientoId: m?.id,
    ));
    await _guardar();
    return m;
  }

  /// La venta de inventario que registró un movimiento, si la hay.
  ({Producto producto, VentaProducto venta})? ventaDe(String movimientoId) {
    for (final p in _productos) {
      for (final v in p.ventas) {
        if (v.movimientoId == movimientoId) return (producto: p, venta: v);
      }
    }
    return null;
  }

  /// Regresa piezas vendidas a la existencia (por una devolución).
  Future<void> regresarPiezas(Producto p, VentaProducto v, int piezas) async {
    final i = p.ventas.indexWhere((x) => x.id == v.id);
    if (i < 0 || piezas <= 0) return;
    final quedan = v.cantidad - piezas;
    if (quedan <= 0) {
      p.ventas.removeAt(i);
    } else {
      p.ventas[i] = VentaProducto(
          id: v.id, fecha: v.fecha, cantidad: quedan, precioUnitario: v.precioUnitario, movimientoId: v.movimientoId);
    }
    await _guardar();
  }

  /// Deshace [regresarPiezas]: deja la venta como estaba.
  Future<void> reponerVenta(Producto p, VentaProducto v) async {
    p.ventas
      ..removeWhere((x) => x.id == v.id)
      ..add(v);
    await _guardar();
  }

  /// Cobra todo lo de la venta rápida: un movimiento por artículo, para poder
  /// cancelar uno solo después. Todos llevan el mismo folio en las notas, así
  /// se puede rehacer el comprobante. El descuento se reparte entre los artículos.
  Future<({String folio, List<Movimiento> movimientos})> cobrar(Carrito c,
      {String metodoPago = '', String cliente = '', bool pendiente = false, double descuento = 0}) async {
    final folio = 'V-${_uuid.v4().substring(0, 6).toUpperCase()}';
    final lineas = [...c.lineas];
    final importes = repartirDescuento([for (final l in lineas) centavos(l.total)], descuento);
    final nota = [lineaFolio(folio), if (descuento > 0) 'Descuento en la venta: ${centavos(descuento).toStringAsFixed(2)}'].join('\n');
    final movs = <Movimiento>[];
    for (var i = 0; i < lineas.length; i++) {
      final l = lineas[i];
      final p = l.producto;
      if (p != null) {
        final m = await vender(p,
            cantidad: l.cantidad,
            precioUnitario: l.precio,
            total: importes[i],
            metodoPago: metodoPago,
            cliente: cliente,
            pendiente: pendiente,
            nota: nota);
        if (m != null) movs.add(m);
      } else if (importes[i] > 0) {
        final m = Movimiento(
          id: finanzas.nuevoId(),
          fecha: DateTime.now(),
          tipo: TipoMov.ingreso,
          concepto: '${l.nombre}${l.cantidad > 1 ? ' × ${l.cantidad}' : ''}',
          categoria: finanzas.categoriaVentas,
          contraparte: cliente.trim(),
          metodo: metodoPago,
          pendiente: pendiente,
          monto: importes[i],
          notas: nota,
        );
        await finanzas.guardarMovimiento(m);
        movs.add(m);
      }
    }
    return (folio: folio, movimientos: movs);
  }

  /// Agrega del respaldo los productos que falten y recupera las fotos perdidas.
  /// Devuelve cuántos productos agregó.
  Future<int> restaurar(List<Producto> otros, Map<String, Uint8List> fotosRespaldo) async {
    var n = 0;
    for (final o in otros) {
      var p = porId(o.id);
      if (p == null) {
        p = o..tieneFoto = false;
        _productos.add(p);
        n++;
      }
      final f = fotosRespaldo[p.id];
      if (!p.tieneFoto && f != null) await _ponerFoto(p, f);
    }
    _ordenar();
    await _guardar();
    return n;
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
    finanzas.alSincronizar = null;
    finanzas.removeListener(_alCambiarFinanzas);
    super.dispose();
  }
}
