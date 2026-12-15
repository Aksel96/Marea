import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/fotos/almacen.dart';
import 'finanzas_store.dart';

/// Fotos de tickets y comprobantes, una por movimiento.
///
/// Viven sólo en este dispositivo (la hoja de Google no guarda fotos); viajan
/// en el archivo de respaldo.
class TicketsStore extends ChangeNotifier {
  TicketsStore(this.finanzas, {FotoAlmacen? fotos}) : fotos = fotos ?? FotoAlmacen() {
    finanzas.addListener(_alCambiarFinanzas);
  }

  final FinanzasStore finanzas;
  final FotoAlmacen fotos;
  static const _clave = 'tickets';

  /// Días que se conserva la foto de un movimiento que ya no existe.
  static const diasGracia = 30;

  SharedPreferences? _p;

  /// ID del movimiento → '' o la fecha en que dejó de existir.
  Map<String, String> _ids = {};

  // Los ID pueden venir de la hoja con cualquier carácter: se codifican.
  static String _archivo(String id) => 'tk-${Uri.encodeComponent(id)}';

  bool tiene(String id) => _ids.containsKey(id);
  Iterable<String> get ids => _ids.keys;
  Future<Uint8List?> leer(String id) async => tiene(id) ? fotos.leer(_archivo(id)) : null;

  Future<void> cargar() async {
    _p = await SharedPreferences.getInstance();
    final raw = _p!.getString(_clave);
    if (raw != null) _ids = Map<String, String>.from(jsonDecode(raw) as Map);
    notifyListeners();
  }

  /// Borra fotos de movimientos que ya no existen. Debe llamarse con los
  /// movimientos ya cargados. Espera [diasGracia]: pudo quitarse por error.
  Future<void> limpiar() async {
    if (_ids.isEmpty) return;
    final vivos = {for (final m in finanzas.movimientos) m.id};
    final ahora = DateTime.now();
    var cambio = false;
    for (final id in _ids.keys.toList()) {
      final desde = DateTime.tryParse(_ids[id]!);
      if (vivos.contains(id)) {
        if (desde != null) {
          _ids[id] = '';
          cambio = true;
        }
      } else if (desde == null) {
        _ids[id] = ahora.toIso8601String();
        cambio = true;
      } else if (ahora.difference(desde).inDays >= diasGracia) {
        await fotos.borrar(_archivo(id));
        _ids.remove(id);
        cambio = true;
      }
    }
    if (cambio) await _guardar();
  }

  Future<void> _guardar() async {
    _p ??= await SharedPreferences.getInstance();
    await _p!.setString(_clave, jsonEncode(_ids));
  }

  /// Devuelve false si la foto no cupo (el navegador limita el espacio).
  Future<bool> poner(String id, Uint8List bytes) async {
    try {
      await fotos.guardar(_archivo(id), bytes);
    } catch (_) {
      return false;
    }
    _ids[id] = '';
    await _guardar();
    notifyListeners();
    return true;
  }

  Future<void> quitar(String id) async {
    if (_ids.remove(id) == null) return;
    await fotos.borrar(_archivo(id));
    await _guardar();
    notifyListeners();
  }

  void _alCambiarFinanzas() {
    if (!finanzas.cargado || finanzas.modo != ModoDatos.ninguno || _ids.isEmpty) return;
    final viejos = _ids.keys.toList();
    _ids = {};
    for (final id in viejos) {
      fotos.borrar(_archivo(id));
    }
    notifyListeners();
  }

  @override
  void dispose() {
    finanzas.removeListener(_alCambiarFinanzas);
    super.dispose();
  }
}
