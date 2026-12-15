import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// Abre el menú de compartir para guardar el archivo en Drive, WhatsApp, etc.
/// Devuelve false si el usuario lo cerró sin elegir nada.
Future<bool> entregarArchivo(Uint8List bytes, String nombre) async {
  final r = await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, mimeType: 'application/json', name: nombre)],
    fileNameOverrides: [nombre],
    title: nombre,
  ));
  return r.status != ShareResultStatus.dismissed;
}
