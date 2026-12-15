import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/movimiento.dart';
import '../models/surtido.dart';
import 'finanzas_store.dart';

/// Estado del "Modo surtir": el surtido en curso y el historial.
///
/// Se guarda en el dispositivo. Al terminar un surtido, el total gastado se
/// puede registrar como un gasto en Movimientos (y de ahí viaja a Sheets).
class SurtirStore extends ChangeNotifier {
  SurtirStore(this.finanzas) {
    finanzas.addListener(_alCambiarFinanzas);
  }

  final FinanzasStore finanzas;
  static const _clave = 'surtidos';
  static const _uuid = Uuid();

  SharedPreferences? _p;
  List<Surtido> _surtidos = []; // el más reciente primero

  Surtido? get actual => _surtidos.where((s) => s.activo).firstOrNull;
  List<Surtido> get historial => _surtidos.where((s) => !s.activo).toList();

  Future<void> cargar() async {
    _p = await SharedPreferences.getInstance();
    final raw = _p!.getString(_clave);
    if (raw != null) {
      _surtidos = [for (final j in jsonDecode(raw) as List) Surtido.fromJson(j as Map<String, dynamic>)];
    }
    notifyListeners();
  }

  // "Borrar todo" en Ajustes limpia el almacenamiento: aquí también.
  void _alCambiarFinanzas() {
    if (finanzas.modo == ModoDatos.ninguno && _surtidos.isNotEmpty) {
      _surtidos = [];
      notifyListeners();
    }
  }

  Future<void> _guardar() async {
    _p ??= await SharedPreferences.getInstance();
    await _p!.setString(_clave, jsonEncode([for (final s in _surtidos) s.toJson()]));
    notifyListeners();
  }

  List<Map<String, dynamic>> exportar() => [for (final s in _surtidos) s.toJson()];

  /// Agrega del respaldo los surtidos que falten (sin encimar el que esté en curso).
  Future<void> restaurar(List<Surtido> otros) async {
    final ids = {for (final s in _surtidos) s.id};
    for (final s in otros) {
      if (s.activo && actual != null) continue;
      if (ids.add(s.id)) _surtidos.add(s);
    }
    _surtidos.sort((a, b) => b.inicio.compareTo(a.inicio));
    await _guardar();
  }

  String _id(String prefijo) => '$prefijo-${_uuid.v4().substring(0, 8)}';

  Future<void> empezar(double inicial) async {
    if (actual != null) return;
    _surtidos.insert(0, Surtido(id: _id('sr'), inicial: inicial));
    await _guardar();
  }

  Future<void> cambiarInicial(double inicial) async {
    final s = actual;
    if (s == null) return;
    s.inicial = inicial;
    await _guardar();
  }

  Future<void> agregarCompra({
    required String concepto,
    required double monto,
    String proveedor = '',
    String cantidad = '',
  }) async {
    final s = actual;
    if (s == null) return;
    s.compras.insert(
      0,
      CompraSurtido(
        id: _id('cp'),
        concepto: concepto.trim().isEmpty ? 'Compra' : concepto.trim(),
        monto: monto,
        proveedor: proveedor.trim(),
        cantidad: cantidad.trim(),
      ),
    );
    await _guardar();
  }

  Future<void> editarCompra(CompraSurtido c) async {
    final s = actual;
    if (s == null) return;
    final i = s.compras.indexWhere((x) => x.id == c.id);
    if (i < 0) return;
    s.compras[i] = c;
    await _guardar();
  }

  /// Quita una compra y devuelve su posición para poder deshacer.
  Future<(int, CompraSurtido)?> quitarCompra(String id) async {
    final s = actual;
    if (s == null) return null;
    final i = s.compras.indexWhere((x) => x.id == id);
    if (i < 0) return null;
    final c = s.compras.removeAt(i);
    await _guardar();
    return (i, c);
  }

  Future<void> restaurarCompra(int i, CompraSurtido c) async {
    final s = actual;
    if (s == null) return;
    s.compras.insert(i.clamp(0, s.compras.length), c);
    await _guardar();
  }

  /// Categoría de gasto sugerida para la mercancía.
  String categoriaSugerida() {
    final g = finanzas.cat.gastos;
    return g.firstWhere((c) => c.toLowerCase().contains('mercanc'),
        orElse: () => g.firstWhere((c) => c.toLowerCase().contains('insumo'),
            orElse: () => g.isEmpty ? 'Insumos y mercancía' : g.first));
  }

  /// Cierra el surtido. Si [registrarGasto] es true y hubo compras, crea un
  /// gasto pagado por el total con el detalle de lo comprado en las notas.
  Future<Movimiento?> terminar({
    bool registrarGasto = true,
    String? categoria,
    String metodo = '',
    String proveedor = '',
  }) async {
    final s = actual;
    if (s == null) return null;
    s.fin = DateTime.now();
    Movimiento? mov;
    if (registrarGasto && s.gastado > 0) {
      mov = Movimiento(
        id: finanzas.nuevoId(),
        fecha: s.inicio,
        tipo: TipoMov.gasto,
        concepto: 'Surtido de mercancía (${s.compras.length} '
            '${s.compras.length == 1 ? 'compra' : 'compras'})',
        categoria: categoria ?? categoriaSugerida(),
        contraparte: proveedor,
        metodo: metodo,
        monto: double.parse(s.gastado.toStringAsFixed(2)),
        notas: detalle(s),
      );
      s.movimientoId = mov.id;
      await finanzas.guardarMovimiento(mov);
    }
    await _guardar();
    return mov;
  }

  /// Descarta el surtido en curso sin registrar nada.
  Future<void> cancelar() async {
    final s = actual;
    if (s == null) return;
    _surtidos.remove(s);
    await _guardar();
  }

  Future<void> borrarDelHistorial(String id) async {
    _surtidos.removeWhere((s) => s.id == id && !s.activo);
    await _guardar();
  }

  /// Texto con lo comprado, una línea por compra (va en las notas del gasto).
  static String detalle(Surtido s) {
    final lineas = [
      for (final c in s.compras.reversed)
        '• ${c.concepto}'
            '${c.cantidad.isEmpty ? '' : ' (${c.cantidad})'}'
            '${c.proveedor.isEmpty ? '' : ' · ${c.proveedor}'}'
            ': \$${c.monto.toStringAsFixed(2)}',
    ];
    return 'Salí con \$${s.inicial.toStringAsFixed(2)} · '
        'gasté \$${s.gastado.toStringAsFixed(2)} · '
        '${s.excedido ? 'me pasé por' : 'sobró'} \$${s.restante.abs().toStringAsFixed(2)}\n'
        '${lineas.join('\n')}';
  }

  @override
  void dispose() {
    finanzas.removeListener(_alCambiarFinanzas);
    super.dispose();
  }
}
