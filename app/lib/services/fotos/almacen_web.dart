import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'almacen.dart';

FotoAlmacen crear() => _FotoAlmacenNavegador();

/// En el navegador las fotos se guardan en base64 (ya vienen reducidas a
/// ~500 px por image_picker, unas 30–50 KB cada una).
class _FotoAlmacenNavegador implements FotoAlmacen {
  static String _clave(String id) => 'foto_$id';

  @override
  Future<void> guardar(String id, Uint8List bytes) async =>
      (await SharedPreferences.getInstance()).setString(_clave(id), base64Encode(bytes));

  @override
  Future<Uint8List?> leer(String id) async {
    final s = (await SharedPreferences.getInstance()).getString(_clave(id));
    return s == null ? null : base64Decode(s);
  }

  @override
  Future<void> borrar(String id) async => (await SharedPreferences.getInstance()).remove(_clave(id));
}
