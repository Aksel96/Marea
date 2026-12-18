import 'dart:async';
import 'dart:convert';

import 'package:googleapis/sheets/v4.dart' show DetailedApiRequestError;
import 'package:googleapis_auth/googleapis_auth.dart' show AccessDeniedException, AuthClient;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../config.dart';
import '../models/catalogos.dart';
import '../models/movimiento.dart';
import '../services/google_auth.dart';
import '../services/google_redireccion.dart';
import '../services/sheets_service.dart';
import '../utils/cuentas.dart';
import 'demo.dart';

enum ModoDatos { ninguno, local, sheets }

enum EstadoSync { inactivo, sincronizando, alDia, sinConexion, reconectar, error }

class ResumenMes {
  double ingresos = 0, gastos = 0, porCobrar = 0, porPagar = 0;
  int nIngresos = 0, nGastos = 0;
  final Map<String, double> gastosCat = {};
  final Map<String, double> ingresosCat = {};
  double get utilidad => ingresos - gastos;
  double get margen => ingresos <= 0 ? 0 : utilidad / ingresos;
  List<MapEntry<String, double>> get gastosOrdenados =>
      gastosCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}

class _Op {
  _Op(this.tipo, this.id, [this.mov]);
  final String tipo; // alta | cambio | baja
  final String id;
  final Movimiento? mov;
  Map<String, dynamic> toJson() => {'t': tipo, 'id': id, if (mov != null) 'm': mov!.toJson()};
  static _Op fromJson(Map<String, dynamic> j) => _Op(j['t'] as String, j['id'] as String,
      j['m'] == null ? null : Movimiento.fromJson(j['m'] as Map<String, dynamic>));
}

/// Estado central: movimientos, catálogos y sincronización con Google Sheets.
///
/// Funciona "primero sin conexión": todo cambio se guarda al instante en el
/// teléfono y se envía a la hoja en cuanto hay conexión. Mientras la app está
/// abierta se leen los cambios de la hoja cada [AppConfig.syncInterval].
class FinanzasStore extends ChangeNotifier with WidgetsBindingObserver {
  FinanzasStore({GoogleAuth? auth}) : auth = auth ?? GoogleAuth();

  final GoogleAuth auth;
  late SharedPreferences _p;
  static const _uuid = Uuid();

  bool cargado = false;
  ModoDatos modo = ModoDatos.ninguno;
  String negocio = '';
  String? hojaId;
  String hojaTitulo = '';
  DateTime? ultimaSync;
  EstadoSync estado = EstadoSync.inactivo;
  String? error;
  Catalogos cat = Catalogos.porDefecto();
  List<Movimiento> _movs = [];
  List<_Op> _cola = [];
  DateTime mes = DateTime(DateTime.now().year, DateTime.now().month);

  AuthClient? _client;
  SheetsService? _sheets;
  Timer? _timer;
  bool _ocupado = false;
  bool _activa = true;

  /// Se llama en cada sincronización, después de los movimientos; lo usa el
  /// inventario para respaldarse en la misma hoja.
  Future<void> Function(SheetsService hoja, String hojaId)? alSincronizar;

  List<Movimiento> get movimientos => _movs;
  bool get esDemo => _movs.isNotEmpty && _movs.every((m) => m.demo);
  bool get conectado => modo == ModoDatos.sheets;
  int get pendientesDeEnviar => _cola.length;

  // ------------------------------------------------------------------ carga

  Future<void> cargar() async {
    _p = await SharedPreferences.getInstance();
    modo = ModoDatos.values.byName(_p.getString('modo') ?? 'ninguno');
    negocio = _p.getString('negocio') ?? '';
    hojaId = _p.getString('hojaId');
    hojaTitulo = _p.getString('hojaTitulo') ?? '';
    final us = _p.getString('ultimaSync');
    ultimaSync = us == null ? null : DateTime.tryParse(us);
    final c = _p.getString('cat');
    if (c != null) cat = Catalogos.fromJson(jsonDecode(c) as Map<String, dynamic>);
    final m = _p.getString('movs');
    if (m != null) {
      _movs = [for (final j in jsonDecode(m) as List) Movimiento.fromJson(j as Map<String, dynamic>)];
    }
    final q = _p.getString('cola');
    if (q != null) _cola = [for (final j in jsonDecode(q) as List) _Op.fromJson(j as Map<String, dynamic>)];
    _ordenar();
    cargado = true;
    WidgetsBinding.instance.addObserver(this);
    notifyListeners();

    final regreso = auth.regreso();
    if (regreso != null && await _volverDeGoogle(regreso)) return;
    if (modo == ModoDatos.sheets && hojaId != null) {
      _client = await auth.silencioso();
      if (_client == null) {
        estado = EstadoSync.reconectar;
        notifyListeners();
        if (auth.renuevaSolo) _iniciarSondeo(); // quizá sólo falta internet
      } else {
        _sheets = SheetsService(_client!);
        _iniciarSondeo();
        unawaited(sincronizar());
      }
    }
  }

  Future<void> _guardar() async {
    await _p.setString('modo', modo.name);
    await _p.setString('negocio', negocio);
    if (hojaId == null) {
      await _p.remove('hojaId');
    } else {
      await _p.setString('hojaId', hojaId!);
    }
    await _p.setString('hojaTitulo', hojaTitulo);
    if (ultimaSync != null) await _p.setString('ultimaSync', ultimaSync!.toIso8601String());
    await _p.setString('cat', jsonEncode(cat.toJson()));
    await _p.setString('movs', jsonEncode([for (final m in _movs) m.toJson()]));
    await _p.setString('cola', jsonEncode([for (final o in _cola) o.toJson()]));
  }

  void _ordenar() => _movs.sort((a, b) {
        final c = b.fecha.compareTo(a.fecha);
        return c != 0 ? c : b.actualizado.compareTo(a.actualizado);
      });

  // ------------------------------------------------------------ modos

  Future<void> empezarLocal({required String nombre, bool demo = false}) async {
    negocio = nombre.trim();
    modo = ModoDatos.local;
    _movs = demo ? datosDemo() : [];
    await _guardar();
    notifyListeners();
  }

  Future<void> cambiarNegocio(String nombre) async {
    negocio = nombre.trim();
    await _guardar();
    notifyListeners();
  }

  Future<void> quitarDemo() async {
    _movs.removeWhere((m) => m.demo);
    await _guardar();
    notifyListeners();
  }

  /// Aviso para mostrar una vez, cuando ya no está abierta la pantalla de conectar.
  String? aviso;

  /// Sigue con lo que el usuario hacía antes de ir a Google (en el navegador).
  /// Devuelve false si hay que abrir la app como siempre.
  Future<bool> _volverDeGoogle(RespuestaGoogle r) async {
    final client = r.error == null ? await auth.silencioso() : null;
    if (client == null) {
      aviso = r.error ?? 'No se completó la conexión con Google. Inténtalo de nuevo.';
      notifyListeners();
      return false;
    }
    final accion = r.pendiente['accion'];
    if (accion != 'crear' && accion != 'recuperar') return false; // reconectar: ya hay permiso
    try {
      final nombre = r.pendiente['nombre'] as String?;
      if (accion == 'crear') {
        await _conectarCon(client, nombre: nombre);
      } else {
        await _buscarHojas(client, nombre);
      }
      if (conectado) aviso = 'Listo: tu negocio ya está conectado a Google Sheets.';
    } catch (_) {
      aviso = error;
    }
    notifyListeners();
    return conectado;
  }

  /// Hojas entre las que el usuario debe elegir; null si no hay nada que elegir.
  List<HojaRemota>? hojasParaElegir;
  AuthClient? _clientEleccion;
  String? _nombreEleccion;

  /// Conecta con Google: crea una hoja nueva o, con [recuperar], usa una que ya
  /// se creó con MARÉA. Debe llamarse desde un toque del usuario.
  Future<void> conectarGoogle({bool recuperar = false, String? nombre}) async {
    error = null;
    final AuthClient client;
    try {
      client = await auth.interactivo(
          pendiente: {'accion': recuperar ? 'recuperar' : 'crear', 'nombre': nombre});
    } catch (e) {
      error = GoogleAuth.explicar(e);
      notifyListeners();
      rethrow;
    }
    if (recuperar) {
      await _buscarHojas(client, nombre);
    } else {
      await _conectarCon(client, nombre: nombre);
    }
  }

  Future<void> _buscarHojas(AuthClient client, String? nombre) async {
    final List<HojaRemota> hojas;
    try {
      hojas = await SheetsService(client).listar();
      if (hojas.isEmpty) {
        throw const FormatException(
            'No encontramos hojas de MARÉA en esa cuenta de Google. Prueba con otra cuenta o crea una hoja nueva.');
      }
    } catch (e) {
      error = _mensaje(e);
      notifyListeners();
      rethrow;
    }
    if (hojas.length == 1) return _conectarCon(client, hoja: hojas.single.id, nombre: nombre);
    _clientEleccion = client;
    _nombreEleccion = nombre;
    hojasParaElegir = hojas;
    notifyListeners();
  }

  Future<void> elegirHoja(String id) async {
    error = null;
    await _conectarCon(_clientEleccion!, hoja: id, nombre: _nombreEleccion);
    cancelarEleccion();
  }

  void cancelarEleccion() {
    hojasParaElegir = null;
    _clientEleccion = null;
    if (!conectado) {
      error = null;
      estado = EstadoSync.inactivo;
    }
    notifyListeners();
  }

  Future<void> _conectarCon(AuthClient client, {String? hoja, String? nombre}) async {
    if (nombre != null && nombre.trim().isNotEmpty) negocio = nombre.trim();
    _client = client;
    final s = _sheets = SheetsService(_client!);
    estado = EstadoSync.sincronizando;
    notifyListeners();
    try {
      final propios = _movs.where((m) => !m.demo).toList();
      if (hoja != null) {
        hojaTitulo = await s.conectarExistente(hoja, cat);
        hojaId = hoja;
        if (negocio.isEmpty && hojaTitulo.startsWith('MARÉA · ')) negocio = hojaTitulo.substring(8);
      } else {
        final r = await s.crear(negocio, cat);
        hojaId = r.id;
        hojaTitulo = r.titulo;
      }
      _cola = [for (final m in propios) _Op('alta', m.id, m)];
      _movs = propios;
      modo = ModoDatos.sheets;
      await _guardar();
      _iniciarSondeo();
      await sincronizar();
    } catch (e) {
      estado = EstadoSync.error;
      error = _mensaje(e);
      notifyListeners();
      rethrow;
    }
  }

  /// Sólo para pruebas: conecta con un cliente HTTP simulado.
  @visibleForTesting
  Future<void> conectarParaPruebas(http.Client cliente, String id) async {
    _sheets = SheetsService(cliente);
    hojaId = id;
    hojaTitulo = 'Prueba';
    modo = ModoDatos.sheets;
    await _guardar();
  }

  Future<void> reconectar() async {
    try {
      _client = await auth.interactivo(pendiente: {'accion': 'reconectar'});
    } catch (e) {
      error = GoogleAuth.explicar(e) ?? _mensaje(e);
      notifyListeners();
      return;
    }
    error = null;
    _sheets = SheetsService(_client!);
    estado = EstadoSync.inactivo;
    _iniciarSondeo();
    await sincronizar();
  }

  /// Deja de sincronizar; conserva una copia de los datos en el dispositivo.
  Future<void> desconectar() async {
    _timer?.cancel();
    await auth.salir();
    _client = null;
    _sheets = null;
    modo = ModoDatos.local;
    hojaId = null;
    hojaTitulo = '';
    _cola.clear();
    estado = EstadoSync.inactivo;
    await _guardar();
    notifyListeners();
  }

  Future<void> borrarTodo() async {
    _timer?.cancel();
    if (conectado) await auth.salir();
    await _p.clear();
    modo = ModoDatos.ninguno;
    _movs = [];
    _cola = [];
    hojaId = null;
    hojaTitulo = '';
    negocio = '';
    cat = Catalogos.porDefecto();
    estado = EstadoSync.inactivo;
    notifyListeners();
  }

  // ------------------------------------------------------------ edición

  /// Con prefijo para que Sheets nunca lo convierta en número.
  String nuevoId() => 'mv-${_uuid.v4().substring(0, 8)}';

  Future<void> guardarMovimiento(Movimiento m) async {
    final i = _movs.indexWhere((x) => x.id == m.id);
    if (i >= 0) {
      _movs[i] = m;
    } else {
      _movs.add(m);
    }
    _ordenar();
    if (conectado) _cola.add(_Op(i >= 0 ? 'cambio' : 'alta', m.id, m));
    await _guardar();
    notifyListeners();
    _enviarPronto();
  }

  /// Agrega lo que falte de un respaldo; lo que ya existe no se toca.
  /// Devuelve cuántos movimientos agregó.
  Future<int> restaurar(List<Movimiento> movs, {required String negocio, required Catalogos cat}) async {
    _movs.removeWhere((m) => m.demo);
    if (modo == ModoDatos.ninguno) {
      modo = ModoDatos.local;
      this.negocio = negocio;
      this.cat = cat;
    }
    final ids = {for (final m in _movs) m.id};
    final nuevos = [for (final m in movs) if (ids.add(m.id)) m];
    _movs.addAll(nuevos);
    _ordenar();
    if (conectado) _cola.addAll([for (final m in nuevos) _Op('alta', m.id, m)]);
    await _guardar();
    notifyListeners();
    _enviarPronto();
    return nuevos.length;
  }

  /// Guarda varios cambios de una vez (un solo aviso a la pantalla).
  Future<void> guardarVarios(List<Movimiento> lista, {List<String> borrar = const []}) async {
    for (final m in lista) {
      final i = _movs.indexWhere((x) => x.id == m.id);
      i >= 0 ? _movs[i] = m : _movs.add(m);
      if (conectado) _cola.add(_Op(i >= 0 ? 'cambio' : 'alta', m.id, m));
    }
    for (final id in borrar) {
      final i = _movs.indexWhere((x) => x.id == id);
      if (i < 0) continue;
      _movs.removeAt(i);
      if (conectado) _cola.add(_Op('baja', id));
    }
    _ordenar();
    await _guardar();
    notifyListeners();
    _enviarPronto();
  }

  /// Registra un pago (completo o un abono) sobre los pendientes, del más
  /// antiguo al más reciente. Devuelve cómo deshacerlo.
  Future<({PlanPago plan, Future<void> Function() deshacer})> registrarPago(
    List<Movimiento> pendientes,
    double monto, {
    String metodo = '',
    DateTime? fecha,
  }) async {
    final antes = [for (final m in pendientes) m];
    final plan = planearPago(pendientes, monto, fecha: fecha ?? DateTime.now(), metodo: metodo, nuevoId: nuevoId);
    await guardarVarios([...plan.cambios, ...plan.nuevos]);
    final tocados = {for (final m in plan.cambios) m.id};
    return (
      plan: plan,
      deshacer: () => guardarVarios([for (final m in antes) if (tocados.contains(m.id)) m],
          borrar: [for (final m in plan.nuevos) m.id]),
    );
  }

  /// Agrega una categoría de gasto si todavía no existe (p. ej. "Devoluciones").
  Future<String> asegurarCategoriaGasto(String nombre) async {
    final ya = cat.gastos.where((c) => c.toLowerCase() == nombre.toLowerCase()).firstOrNull;
    if (ya != null) return ya;
    await guardarCatalogos(Catalogos(ingresos: cat.ingresos, gastos: [...cat.gastos, nombre], metodos: cat.metodos));
    return nombre;
  }

  /// Marca un pendiente como cobrado o pagado hoy (cuando el dinero se movió).
  Future<void> liquidar(Movimiento m) {
    final antes = '${m.esIngreso ? 'Venta' : 'Gasto'} del ${m.fecha.day}/${m.fecha.month}/${m.fecha.year}';
    return guardarMovimiento(m.copyWith(
        pendiente: false, fecha: DateTime.now(), notas: m.notas.isEmpty ? antes : '${m.notas}\n$antes'));
  }

  Future<Movimiento?> eliminar(String id) async {
    final i = _movs.indexWhere((x) => x.id == id);
    if (i < 0) return null;
    final m = _movs.removeAt(i);
    if (conectado) _cola.add(_Op('baja', id));
    await _guardar();
    notifyListeners();
    _enviarPronto();
    return m;
  }

  /// Categoría de ingreso para las ventas de productos.
  String get categoriaVentas => cat.ingresos.firstWhere((c) => c.toLowerCase().contains('venta'),
      orElse: () => cat.ingresos.isEmpty ? 'Ventas de productos' : cat.ingresos.first);

  Future<void> guardarCatalogos(Catalogos c) async {
    cat = c;
    await _guardar();
    notifyListeners();
    if (conectado && _sheets != null) {
      try {
        await _sheets!.escribirCatalogos(hojaId!, c);
      } catch (e) {
        _manejarError(e);
      }
    }
  }

  // ------------------------------------------------------------ sincronización

  void _iniciarSondeo() {
    _timer?.cancel();
    _timer = Timer.periodic(AppConfig.syncInterval, (_) {
      if (_activa) sincronizar();
    });
  }

  /// Pide sincronizar en un momento (si hay una hoja conectada).
  void solicitarSync() => _enviarPronto();

  Timer? _debounce;
  void _enviarPronto() {
    if (!conectado) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), sincronizar);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _activa = state == AppLifecycleState.resumed;
    if (_activa && conectado) sincronizar();
  }

  Future<void> sincronizar() async {
    if (!conectado || hojaId == null || _ocupado) return;
    if (estado == EstadoSync.reconectar) {
      if (!auth.renuevaSolo) return;
      _ocupado = true;
      final listo = await _renovar();
      _ocupado = false;
      if (!listo || !conectado) return;
      estado = EstadoSync.inactivo;
    }
    if (_sheets == null) return;
    _ocupado = true;
    // Las lecturas periódicas no hacen parpadear el indicador.
    if (estado != EstadoSync.alDia) {
      estado = EstadoSync.sincronizando;
      notifyListeners();
    }
    try {
      try {
        await _vuelta();
      } catch (e) {
        // El permiso dura 1 hora: donde se puede, se renueva y se sigue.
        if (!_permisoVencido(e) || !auth.renuevaSolo || !await _renovar()) rethrow;
        await _vuelta();
      }
      ultimaSync = DateTime.now();
      estado = EstadoSync.alDia;
      error = null;
      await _guardar();
    } catch (e) {
      _manejarError(e);
    } finally {
      _ocupado = false;
      notifyListeners();
    }
  }

  static bool _permisoVencido(Object e) =>
      e is AccessDeniedException || (e is DetailedApiRequestError && e.status == 401);

  Future<bool> _renovar() async {
    final c = await auth.renovar(vencido: _client);
    if (c == null || !conectado) return false;
    _client = c;
    _sheets = SheetsService(c);
    return true;
  }

  /// Una sincronización completa: envía lo pendiente y lee la hoja.
  Future<void> _vuelta() async {
    await _vaciarCola();
    final filas = await _sheets!.leerMovimientos(hojaId!);
    final nuevos = <Movimiento>[];
    final idsNuevos = <int, String>{};
    final vistos = <String>{};
    for (var i = 0; i < filas.length; i++) {
      final generado = nuevoId();
      final m = Movimiento.fromRow(filas[i], idSiFalta: generado);
      if (m == null) continue;
      if (m.id == generado || vistos.contains(m.id)) {
        // Renglón capturado directo en la hoja (sin ID) o ID repetido.
        final fijo = m.id == generado ? m : _conId(m, generado);
        idsNuevos[i + 2] = fijo.id;
        nuevos.add(fijo);
        vistos.add(fijo.id);
      } else {
        nuevos.add(m);
        vistos.add(m.id);
      }
    }
    await _sheets!.escribirIds(hojaId!, idsNuevos);
    // Cambios hechos mientras leíamos: se respetan y se enviarán en la próxima vuelta.
    for (final op in _cola) {
      nuevos.removeWhere((x) => x.id == op.id);
      if (op.mov != null) nuevos.add(op.mov!);
    }
    _movs = nuevos;
    _ordenar();
    final c = await _sheets!.leerCatalogos(hojaId!);
    if (c != null) cat = c;
    await _guardar();
    await alSincronizar?.call(_sheets!, hojaId!);
  }

  Movimiento _conId(Movimiento m, String id) => Movimiento(
        id: id, fecha: m.fecha, tipo: m.tipo, concepto: m.concepto, categoria: m.categoria,
        contraparte: m.contraparte, metodo: m.metodo, pendiente: m.pendiente,
        monto: m.monto, notas: m.notas);

  Future<void> _vaciarCola() async {
    if (_cola.isEmpty) return;
    final lote = List<_Op>.from(_cola);
    // Estado final por ID (la última operación manda).
    final fin = <String, _Op>{};
    for (final o in lote) {
      final previo = fin[o.id];
      if (o.tipo == 'cambio' && previo?.tipo == 'alta') {
        fin[o.id] = _Op('alta', o.id, o.mov);
      } else if (o.tipo == 'baja' && previo?.tipo == 'alta') {
        fin.remove(o.id); // nunca llegó a la hoja
      } else {
        fin[o.id] = o;
      }
    }
    final filas = await _sheets!.mapaFilas(hojaId!);
    final altas = <Movimiento>[];
    final cambios = <int, Movimiento>{};
    final bajas = <int>[];
    for (final o in fin.values) {
      final fila = filas[o.id];
      if (o.tipo == 'baja') {
        if (fila != null) bajas.add(fila);
      } else if (fila != null) {
        cambios[fila] = o.mov!;
      } else {
        altas.add(o.mov!);
      }
    }
    await _sheets!.actualizar(hojaId!, cambios);
    await _sheets!.agregar(hojaId!, altas);
    await _sheets!.borrarFilas(hojaId!, bajas);
    _cola.removeRange(0, lote.length);
    await _guardar();
  }

  void _manejarError(Object e) {
    if (_permisoVencido(e)) {
      estado = EstadoSync.reconectar;
      error = 'Tu sesión de Google expiró. Toca “Reconectar”.';
    } else if (e is DetailedApiRequestError) {
      estado = EstadoSync.error;
      error = _mensaje(e);
    } else if (e is FormatException) {
      estado = EstadoSync.error;
      error = e.message;
    } else {
      estado = EstadoSync.sinConexion;
      error = 'Sin conexión. Tus cambios se guardaron y se enviarán después.';
    }
    notifyListeners();
  }

  String _mensaje(Object e) {
    if (e is DetailedApiRequestError) {
      if (e.status == 403) return 'No tienes permiso para editar esa hoja.';
      if (e.status == 404) return 'No encontramos tu hoja. Quizá se borró o es de otra cuenta de Google.';
      return 'Google respondió: ${e.message ?? e.status}';
    }
    if (e is AccessDeniedException) return 'Google no dio permiso para tus hojas. Inténtalo de nuevo y toca “Permitir”.';
    if (e is FormatException) return e.message;
    return 'No se pudo conectar. Revisa tu internet e inténtalo de nuevo.';
  }

  // ------------------------------------------------------------ cálculos

  void moverMes(int delta) {
    mes = DateTime(mes.year, mes.month + delta);
    notifyListeners();
  }

  bool get esMesActual {
    final h = DateTime.now();
    return mes.year == h.year && mes.month == h.month;
  }

  /// Totales del mes. Con [hastaDia] sólo cuenta hasta ese día (comparaciones justas).
  ResumenMes resumen(DateTime m, {int? hastaDia}) {
    final r = ResumenMes();
    for (final x in _movs) {
      if (x.fecha.year != m.year || x.fecha.month != m.month) continue;
      if (hastaDia != null && x.fecha.day > hastaDia) continue;
      if (x.esIngreso) {
        if (x.pendiente) {
          r.porCobrar += x.monto;
        } else {
          r.ingresos += x.monto;
          r.nIngresos++;
          r.ingresosCat.update(x.categoria, (v) => v + x.monto, ifAbsent: () => x.monto);
        }
      } else {
        if (x.pendiente) {
          r.porPagar += x.monto;
        } else {
          r.gastos += x.monto;
          r.nGastos++;
          r.gastosCat.update(x.categoria, (v) => v + x.monto, ifAbsent: () => x.monto);
        }
      }
    }
    return r;
  }

  /// Pendientes de todos los meses (lo que te deben y lo que debes).
  ({double cobrar, double pagar, int n}) pendientesTotales() {
    double c = 0, p = 0;
    var n = 0;
    for (final x in _movs.where((x) => x.pendiente)) {
      n++;
      x.esIngreso ? c += x.monto : p += x.monto;
    }
    return (cobrar: c, pagar: p, n: n);
  }

  List<({DateTime mes, ResumenMes r})> serie(int meses) => [
        for (var k = meses - 1; k >= 0; k--)
          (mes: DateTime(mes.year, mes.month - k), r: resumen(DateTime(mes.year, mes.month - k))),
      ];

  @override
  void dispose() {
    _timer?.cancel();
    _debounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
