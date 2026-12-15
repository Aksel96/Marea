import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// En el navegador el archivo se descarga.
Future<bool> entregarArchivo(Uint8List bytes, String nombre) async {
  final url = web.URL.createObjectURL(web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'application/json')));
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = nombre;
  web.document.body!.append(a);
  a.click();
  a.remove();
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  return true;
}
