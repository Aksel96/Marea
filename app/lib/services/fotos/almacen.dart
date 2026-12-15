import 'dart:typed_data';

import 'almacen_web.dart' if (dart.library.io) 'almacen_io.dart' as impl;

/// Guarda las fotos de los productos.
///
/// En Android/iPhone van como archivos en la carpeta de la app; en el
/// navegador se guardan (ya comprimidas) en el almacenamiento local.
abstract class FotoAlmacen {
  factory FotoAlmacen() => impl.crear();

  Future<void> guardar(String id, Uint8List bytes);
  Future<Uint8List?> leer(String id);
  Future<void> borrar(String id);
}

/// En memoria: para pruebas.
class FotoAlmacenMemoria implements FotoAlmacen {
  final Map<String, Uint8List> fotos = {};
  @override
  Future<void> guardar(String id, Uint8List bytes) async => fotos[id] = bytes;
  @override
  Future<Uint8List?> leer(String id) async => fotos[id];
  @override
  Future<void> borrar(String id) async => fotos.remove(id);
}
