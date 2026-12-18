import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// En el navegador el archivo se descarga. Con [compartir], si el navegador
/// sabe compartir archivos (en el teléfono), abre su menú para mandarlo.
Future<bool> entregarArchivo(Uint8List bytes, String nombre,
    {String tipo = 'application/json', bool compartir = false, String texto = ''}) async {
  if (compartir) {
    try {
      final archivo = web.File([bytes.toJS].toJS, nombre, web.FilePropertyBag(type: tipo));
      final datos = web.ShareData(files: [archivo].toJS, text: texto);
      if (web.window.navigator.canShare(datos)) {
        await web.window.navigator.share(datos).toDart;
        return true;
      }
    } catch (e) {
      // Si la persona cerró el menú, no se descarga nada.
      if (e.toString().contains('AbortError')) return false;
    }
  }
  final url = web.URL.createObjectURL(web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: tipo)));
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = nombre;
  web.document.body!.append(a);
  a.click();
  a.remove();
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  return true;
}
