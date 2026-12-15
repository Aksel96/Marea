import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'almacen.dart';

FotoAlmacen crear() => _FotoAlmacenArchivos();

class _FotoAlmacenArchivos implements FotoAlmacen {
  Directory? _dir;

  Future<Directory> _carpeta() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}${Platform.pathSeparator}fotos_inventario');
    if (!await d.exists()) await d.create(recursive: true);
    return _dir = d;
  }

  Future<File> _archivo(String id) async =>
      File('${(await _carpeta()).path}${Platform.pathSeparator}$id.jpg');

  @override
  Future<void> guardar(String id, Uint8List bytes) async => (await _archivo(id)).writeAsBytes(bytes, flush: true);

  @override
  Future<Uint8List?> leer(String id) async {
    final f = await _archivo(id);
    return await f.exists() ? f.readAsBytes() : null;
  }

  @override
  Future<void> borrar(String id) async {
    final f = await _archivo(id);
    if (await f.exists()) await f.delete();
  }
}
