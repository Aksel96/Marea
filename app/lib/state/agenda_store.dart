import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/agenda.dart';
import '../models/movimiento.dart';
import '../services/avisos/notificador.dart';
import '../services/avisos/plan.dart';
import '../utils/repeticion.dart';
import 'finanzas_store.dart';

/// Notas, pedidos, recordatorios, gastos fijos y fechas de cobro.
///
/// Se guarda en el dispositivo y viaja en el archivo de respaldo. Los gastos
/// fijos se registran solos en Movimientos cuando llega su fecha.
class AgendaStore extends ChangeNotifier with WidgetsBindingObserver {
  AgendaStore(this.finanzas, {Notificador? notificador, DateTime Function()? reloj})
      : notificador = notificador ?? NotificadorLocal(),
        _reloj = reloj ?? DateTime.now {
    finanzas.addListener(_alCambiarFinanzas);
  }

  final FinanzasStore finanzas;
  final Notificador notificador;
  final DateTime Function() _reloj;
  static const _clave = 'agenda';
  static const _uuid = Uuid();

  SharedPreferences? _p;
  bool _cargado = false;
  List<Nota> _notas = [];
  List<GastoFijo> _fijos = [];
  Map<String, DateTime> _cobros = {}; // movimiento → cuándo recordarlo
  Map<String, String> _telefonos = {}; // cliente en minúsculas → teléfono
  AjustesAvisos ajustes = AjustesAvisos();
  DateTime? ultimoRespaldo;
  DateTime? _desde; // primer uso: de ahí se cuenta el primer respaldo

  List<Nota> get notas => _notas;
  List<GastoFijo> get fijos => _fijos;
  DateTime? cobro(String movId) => _cobros[movId];
  String telefono(String cliente) => _telefonos[cliente.trim().toLowerCase()] ?? '';

  String nuevoId(String prefijo) => '$prefijo-${_uuid.v4().substring(0, 8)}';

  Future<void> cargar() async {
    _p = await SharedPreferences.getInstance();
    final raw = _p!.getString(_clave);
    if (raw != null) _leer(jsonDecode(raw) as Map<String, dynamic>);
    _cargado = true;
    WidgetsBinding.instance.addObserver(this);
    notifyListeners();
    await revisar();
  }

  void _leer(Map<String, dynamic> j) {
    final d = DatosAgenda.fromJson(j);
    _notas = d.notas;
    _fijos = d.fijos;
    _cobros = d.cobros;
    _telefonos = d.telefonos;
    ajustes = AjustesAvisos.fromJson(j['ajustes'] as Map<String, dynamic>? ?? const {});
    ultimoRespaldo = DateTime.tryParse(j['respaldo'] as String? ?? '');
    _desde = DateTime.tryParse(j['desde'] as String? ?? '');
    _ordenar();
  }

  Map<String, dynamic> exportar() => {
        'notas': [for (final n in _notas) n.toJson()],
        'fijos': [for (final f in _fijos) f.toJson()],
        'cobros': {for (final e in _cobros.entries) e.key: e.value.toIso8601String()},
        'telefonos': _telefonos,
      };

  Future<void> _guardar() async {
    _p ??= await SharedPreferences.getInstance();
    _desde ??= _reloj();
    await _p!.setString(
        _clave,
        jsonEncode({
          ...exportar(),
          'ajustes': ajustes.toJson(),
          'desde': _desde!.toIso8601String(),
          if (ultimoRespaldo != null) 'respaldo': ultimoRespaldo!.toIso8601String(),
        }));
    notifyListeners();
  }

  Future<void> _cambio() async {
    _ordenar();
    await _guardar();
    await revisar();
  }

  void _ordenar() {
    DateTime orden(Nota n) => n.entrega ?? n.recordar ?? DateTime(9999);
    _notas.sort((a, b) {
      final c = orden(a).compareTo(orden(b));
      return c != 0 ? c : b.creada.compareTo(a.creada);
    });
    _fijos.sort((a, b) => a.proximo.compareTo(b.proximo));
  }

  void _alCambiarFinanzas() {
    if (!_cargado || !finanzas.cargado) return;
    if (finanzas.modo == ModoDatos.ninguno) {
      // "Borrar todo" en Ajustes limpió el almacenamiento: aquí también.
      _notas = [];
      _fijos = [];
      _cobros = {};
      _telefonos = {};
      ajustes = AjustesAvisos();
      ultimoRespaldo = null;
      _desde = null;
      notifyListeners();
    }
    revisar();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) revisar();
  }

  // ------------------------------------------------------------ al día

  Future<void>? _revision;
  bool _otraVez = false;
  String? _planPrevio;

  /// Registra los gastos fijos que ya tocan y reprograma los avisos.
  /// Si ya hay una revisión en marcha, se repite al terminar y se espera a esa.
  Future<void> revisar() {
    if (!_cargado || !finanzas.cargado) return Future.value();
    _otraVez = true;
    return _revision ??= _revisar().whenComplete(() => _revision = null);
  }

  Future<void> _revisar() async {
    while (_otraVez) {
      _otraVez = false;
      if (finanzas.modo != ModoDatos.ninguno) {
        if (_desde == null) await _guardar();
        await _registrarFijos();
      }
      await _programar();
    }
  }

  Future<void> _registrarFijos() async {
    final ahora = _reloj();
    final finDeHoy = DateTime(ahora.year, ahora.month, ahora.day, 23, 59, 59);
    final nombres = <String>[];
    for (final g in [..._fijos]) {
      while (g.activo && !g.proximo.isAfter(finDeHoy)) {
        final id = g.idMovimiento(g.proximo);
        if (!finanzas.movimientos.any((m) => m.id == id)) {
          nombres.add(g.concepto);
          finanzas.aviso = nombres.length == 1
              ? 'Se registró tu gasto fijo: ${g.concepto}'
              : 'Se registraron ${nombres.length} gastos fijos';
          await finanzas.guardarMovimiento(Movimiento(
            id: id,
            fecha: g.proximo,
            tipo: TipoMov.gasto,
            concepto: g.concepto,
            categoria: g.categoria,
            contraparte: g.proveedor,
            metodo: g.metodo,
            pendiente: !g.yaPagado,
            monto: g.monto,
            notas: 'Gasto fijo · ${g.cada.etiqueta.toLowerCase()}',
          ));
        }
        g.proximo = siguienteFecha(g.proximo, g.cada, dia: g.dia);
        await _guardar();
      }
    }
    _ordenar();
  }

  Future<void> _programar() async {
    final plan = finanzas.modo == ModoDatos.ninguno
        ? const <Aviso>[]
        : planearAvisos(
            ahora: _reloj(),
            notas: _notas,
            fijos: _fijos,
            movimientos: finanzas.movimientos,
            cobros: _cobros,
            ajustes: ajustes,
            ultimoRespaldo: ultimoRespaldo ?? _desde,
          );
    final huella = plan.map((a) => a.huella).join('\n');
    if (huella == _planPrevio) return;
    _planPrevio = huella;
    await notificador.programar(plan);
  }

  // ------------------------------------------------------------ notas

  Future<void> guardarNota(Nota n) async {
    final i = _notas.indexWhere((x) => x.id == n.id);
    i < 0 ? _notas.add(n) : _notas[i] = n;
    if (n.cliente.isNotEmpty && n.telefono.isNotEmpty) _telefonos[n.cliente.trim().toLowerCase()] = n.telefono;
    await _cambio();
  }

  /// Marca o desmarca. Un recordatorio que se repite pasa a su siguiente fecha.
  Future<void> marcar(Nota n, bool hecha) async {
    if (hecha && n.recordar != null && n.repetir != Repetir.nunca) {
      final dia = n.recordar!.day;
      n.recordar = siguienteDespuesDe(siguienteFecha(n.recordar!, n.repetir), n.repetir, _reloj(), dia: dia);
      for (final r in n.lista) {
        r.listo = false;
      }
    } else {
      n.hecha = hecha;
    }
    await _cambio();
  }

  Future<void> marcarRenglon(Renglon r, bool listo) async {
    r.listo = listo;
    await _guardar();
  }

  Future<void> borrarNota(Nota n) async {
    _notas.removeWhere((x) => x.id == n.id);
    await _cambio();
  }

  /// Entrega un pedido y registra su venta. Con [debe], lo que resta queda por
  /// cobrar. [anticipoRegistrado]: el anticipo ya estaba en Movimientos.
  Future<void> entregar(Nota n, {required bool registrar, bool debe = false, bool anticipoRegistrado = false}) async {
    n.hecha = true;
    if (registrar && n.movimientoId == null) {
      Movimiento venta(double monto, {bool pendiente = false, String extra = ''}) => Movimiento(
            id: finanzas.nuevoId(),
            fecha: _reloj(),
            tipo: TipoMov.ingreso,
            concepto: '${n.nombre}$extra',
            categoria: finanzas.categoriaVentas,
            contraparte: n.cliente,
            pendiente: pendiente,
            monto: monto,
            notas: 'Pedido entregado',
          );
      final anticipo = n.anticipo.clamp(0, n.total).toDouble();
      final resta = n.total - anticipo;
      final movs = [
        if (debe) ...[
          if (!anticipoRegistrado) venta(anticipo, extra: ' (anticipo)'),
          venta(resta, pendiente: true),
        ] else
          venta(anticipoRegistrado ? resta : n.total),
      ].where((m) => m.monto > 0).toList();
      for (final m in movs) {
        await finanzas.guardarMovimiento(m);
      }
      n.movimientoId = movs.lastOrNull?.id;
    }
    await _cambio();
  }

  // ------------------------------------------------------------ gastos fijos

  Future<void> guardarFijo(GastoFijo g) async {
    final i = _fijos.indexWhere((x) => x.id == g.id);
    i < 0 ? _fijos.add(g) : _fijos[i] = g;
    await _cambio();
  }

  Future<void> pausarFijo(GastoFijo g, bool activo) async {
    // Al reanudar no se registran las fechas que pasaron en pausa.
    if (activo) {
      final h = _reloj();
      g.proximo = siguienteDespuesDe(g.proximo, g.cada, DateTime(h.year, h.month, h.day - 1, 23, 59), dia: g.dia);
    }
    g.activo = activo;
    await _cambio();
  }

  Future<void> borrarFijo(GastoFijo g) async {
    _fijos.removeWhere((x) => x.id == g.id);
    await _cambio();
  }

  // ------------------------------------------------------------ cobros y ajustes

  Future<void> recordarCobro(String movId, DateTime? cuando) async {
    cuando == null ? _cobros.remove(movId) : _cobros[movId] = cuando;
    await _cambio();
  }

  Future<void> guardarTelefono(String cliente, String tel) async {
    final c = cliente.trim().toLowerCase();
    if (c.isEmpty) return;
    tel.trim().isEmpty ? _telefonos.remove(c) : _telefonos[c] = tel.trim();
    await _guardar();
  }

  Future<void> cambiarAjustes(void Function(AjustesAvisos) f) async {
    f(ajustes);
    await _cambio();
  }

  Future<void> anotarRespaldo() async {
    ultimoRespaldo = _reloj();
    await _cambio();
  }

  bool get tocaRespaldo {
    final u = ultimoRespaldo ?? _desde;
    return ajustes.respaldo && u != null && _reloj().difference(u).inDays >= diasRespaldo;
  }

  /// Agrega del respaldo lo que falte. Devuelve cuántas notas agregó.
  Future<int> restaurar(DatosAgenda d) async {
    final idsN = {for (final n in _notas) n.id}, idsF = {for (final f in _fijos) f.id};
    final nuevas = [for (final n in d.notas) if (idsN.add(n.id)) n];
    _notas.addAll(nuevas);
    _fijos.addAll([for (final f in d.fijos) if (idsF.add(f.id)) f]);
    for (final e in d.cobros.entries) {
      _cobros.putIfAbsent(e.key, () => e.value);
    }
    for (final e in d.telefonos.entries) {
      _telefonos.putIfAbsent(e.key, () => e.value);
    }
    await _cambio();
    return nuevas.length;
  }

  // ------------------------------------------------------------ campana

  /// Notas y pedidos que ya tocan: recordatorio vencido o entrega hoy o antes.
  List<Nota> get notasDeHoy {
    final h = _reloj();
    final manana = DateTime(h.year, h.month, h.day + 1);
    return [
      for (final n in _notas)
        if (!n.hecha &&
            ((n.recordar != null && !n.recordar!.isAfter(h)) || (n.entrega != null && n.entrega!.isBefore(manana))))
          n
    ];
  }

  /// Cobros y pagos pendientes cuyo recordatorio ya llegó.
  List<Movimiento> get cobrosDeHoy {
    final h = _reloj();
    return [
      for (final m in finanzas.movimientos)
        if (m.pendiente && _cobros[m.id] != null && !_cobros[m.id]!.isAfter(h)) m
    ];
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    finanzas.removeListener(_alCambiarFinanzas);
    super.dispose();
  }
}

/// La parte de la agenda que viaja en un respaldo.
class DatosAgenda {
  DatosAgenda(this.notas, this.fijos, this.cobros, this.telefonos);
  final List<Nota> notas;
  final List<GastoFijo> fijos;
  final Map<String, DateTime> cobros;
  final Map<String, String> telefonos;

  factory DatosAgenda.fromJson(Map<String, dynamic> j) => DatosAgenda(
        [for (final n in (j['notas'] as List? ?? const [])) Nota.fromJson(n as Map<String, dynamic>)],
        [for (final f in (j['fijos'] as List? ?? const [])) GastoFijo.fromJson(f as Map<String, dynamic>)],
        {
          for (final e in (j['cobros'] as Map? ?? const {}).entries)
            e.key as String: DateTime.parse(e.value as String)
        },
        Map<String, String>.from(j['telefonos'] as Map? ?? const {}),
      );
}
