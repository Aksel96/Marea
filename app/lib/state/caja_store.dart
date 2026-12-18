import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/movimiento.dart';
import '../utils/cuentas.dart';
import 'finanzas_store.dart';

/// Un turno de caja: con cuánto efectivo se abrió y, al cerrarlo, cuánto se contó.
class Corte {
  Corte({
    required this.id,
    required this.abierta,
    required this.fondo,
    this.cerrada,
    this.esperado = 0,
    this.contado = 0,
    this.entradas = 0,
    this.salidas = 0,
    this.dejado,
    this.notas = '',
    List<String>? ids,
  }) : ids = ids ?? [];

  final String id;
  final DateTime abierta;
  final double fondo;
  DateTime? cerrada;
  double esperado, contado, entradas, salidas;
  double? dejado; // lo que se queda en caja para el siguiente turno
  String notas;
  final List<String> ids; // movimientos en efectivo que ya se contaron en este corte

  bool get abiertaAun => cerrada == null;

  /// Positivo: sobra dinero. Negativo: falta.
  double get diferencia => centavos(contado - esperado);

  Map<String, dynamic> toJson() => {
        'id': id,
        'abierta': abierta.toIso8601String(),
        'fondo': fondo,
        if (cerrada != null) 'cerrada': cerrada!.toIso8601String(),
        'esperado': esperado,
        'contado': contado,
        'entradas': entradas,
        'salidas': salidas,
        if (dejado != null) 'dejado': dejado,
        'notas': notas,
        'ids': ids,
      };

  factory Corte.fromJson(Map<String, dynamic> j) => Corte(
        id: j['id'] as String,
        abierta: DateTime.parse(j['abierta'] as String),
        fondo: (j['fondo'] as num).toDouble(),
        cerrada: DateTime.tryParse(j['cerrada'] as String? ?? ''),
        esperado: (j['esperado'] as num? ?? 0).toDouble(),
        contado: (j['contado'] as num? ?? 0).toDouble(),
        entradas: (j['entradas'] as num? ?? 0).toDouble(),
        salidas: (j['salidas'] as num? ?? 0).toDouble(),
        dejado: (j['dejado'] as num?)?.toDouble(),
        notas: j['notas'] as String? ?? '',
        ids: [for (final x in (j['ids'] as List? ?? const [])) x as String],
      );
}

/// El efectivo que debería haber en caja ahora.
class CuentaCaja {
  CuentaCaja(this.fondo, this.movimientos);
  final double fondo;
  final List<Movimiento> movimientos;
  double get entradas => centavos(movimientos.where((m) => m.esIngreso).fold(0, (a, m) => a + m.monto));
  double get salidas => centavos(movimientos.where((m) => !m.esIngreso).fold(0, (a, m) => a + m.monto));
  double get esperado => centavos(fondo + entradas - salidas);
}

/// Cortes de caja. Viven en el dispositivo y viajan en el archivo de respaldo.
class CajaStore extends ChangeNotifier {
  CajaStore(this.finanzas, {DateTime Function()? reloj}) : _reloj = reloj ?? DateTime.now {
    finanzas.addListener(_alCambiarFinanzas);
  }

  final FinanzasStore finanzas;
  final DateTime Function() _reloj;
  static const _clave = 'caja';
  static const _uuid = Uuid();

  SharedPreferences? _p;
  List<Corte> _cortes = []; // el más reciente primero

  List<Corte> get cortes => _cortes;
  List<Corte> get cerrados => [for (final c in _cortes) if (!c.abiertaAun) c];
  Corte? get abierta => _cortes.where((c) => c.abiertaAun).firstOrNull;

  /// Lo que se dejó en caja al cerrar el último turno: el fondo sugerido.
  double? get fondoSugerido => cerrados.firstOrNull?.dejado;

  Future<void> cargar() async {
    _p = await SharedPreferences.getInstance();
    final raw = _p!.getString(_clave);
    if (raw != null) _cortes = leer(jsonDecode(raw));
    _ordenar();
    notifyListeners();
  }

  static List<Corte> leer(Object? j) => [for (final c in (j as List? ?? const [])) Corte.fromJson(c as Map<String, dynamic>)];
  List<Map<String, dynamic>> exportar() => [for (final c in _cortes) c.toJson()];

  void _ordenar() => _cortes.sort((a, b) => b.abierta.compareTo(a.abierta));

  Future<void> _guardar() async {
    _p ??= await SharedPreferences.getInstance();
    _ordenar();
    await _p!.setString(_clave, jsonEncode(exportar()));
    notifyListeners();
  }

  void _alCambiarFinanzas() {
    if (finanzas.cargado && finanzas.modo == ModoDatos.ninguno && _cortes.isNotEmpty) {
      _cortes = [];
      notifyListeners();
    } else {
      notifyListeners(); // el efectivo esperado depende de los movimientos
    }
  }

  /// Los movimientos en efectivo ya cobrados o pagados desde que se abrió la caja
  /// y que no se contaron en otro corte.
  CuentaCaja cuenta(Corte c) {
    final contados = {for (final x in cerrados) if (x.id != c.id) ...x.ids};
    final desde = DateTime(c.abierta.year, c.abierta.month, c.abierta.day);
    final f = c.cerrada ?? _reloj();
    final hasta = DateTime(f.year, f.month, f.day + 1);
    final movs = [
      for (final m in finanzas.movimientos)
        if (!m.pendiente &&
            esEfectivo(m.metodo) &&
            !m.fecha.isBefore(desde) &&
            m.fecha.isBefore(hasta) &&
            !contados.contains(m.id))
          m
    ];
    return CuentaCaja(c.fondo, movs);
  }

  Future<Corte> abrir(double fondo) async {
    final previa = abierta;
    if (previa != null) return previa;
    final c = Corte(id: 'cj-${_uuid.v4().substring(0, 8)}', abierta: _reloj(), fondo: centavos(fondo));
    _cortes.add(c);
    await _guardar();
    return c;
  }

  Future<Corte?> cerrar({required double contado, double? dejado, String notas = ''}) async {
    final c = abierta;
    if (c == null) return null;
    final k = cuenta(c);
    c
      ..cerrada = _reloj()
      ..esperado = k.esperado
      ..entradas = k.entradas
      ..salidas = k.salidas
      ..contado = centavos(contado)
      ..dejado = dejado == null ? null : centavos(dejado)
      ..notas = notas.trim()
      ..ids.addAll(k.movimientos.map((m) => m.id));
    await _guardar();
    return c;
  }

  /// Quita la caja abierta sin hacer corte (por si se abrió por error).
  Future<void> cancelar() async {
    _cortes.removeWhere((c) => c.abiertaAun);
    await _guardar();
  }

  Future<void> borrar(Corte c) async {
    _cortes.removeWhere((x) => x.id == c.id);
    await _guardar();
  }

  /// Agrega del respaldo los cortes que falten. Devuelve cuántos agregó.
  Future<int> restaurar(List<Corte> otros) async {
    final ids = {for (final c in _cortes) c.id};
    final nuevos = [
      for (final c in otros)
        // No se trae una caja abierta si aquí ya hay otra.
        if (ids.add(c.id) && (!c.abiertaAun || abierta == null)) c
    ];
    _cortes.addAll(nuevos);
    await _guardar();
    return nuevos.length;
  }

  @override
  void dispose() {
    finanzas.removeListener(_alCambiarFinanzas);
    super.dispose();
  }
}
