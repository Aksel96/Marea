import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// Abre el menú de compartir para guardar el archivo en Drive, WhatsApp, etc.
/// Devuelve false si el usuario lo cerró sin elegir nada.
Future<bool> entregarArchivo(Uint8List bytes, String nombre,
    {String tipo = 'application/json', bool compartir = false, String texto = ''}) async {
  final r = await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, mimeType: tipo, name: nombre)],
    fileNameOverrides: [nombre],
    title: nombre,
    text: texto.isEmpty ? null : texto,
  ));
  return r.status != ShareResultStatus.dismissed;
}
