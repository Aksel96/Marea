import 'package:web/web.dart' as web;

/// Datos que sólo viven en esta pestaña; se borran al cerrarla.
String? leerSesion(String clave) => web.window.sessionStorage.getItem(clave);

void guardarSesion(String clave, String? valor) => valor == null
    ? web.window.sessionStorage.removeItem(clave)
    : web.window.sessionStorage.setItem(clave, valor);

void irA(String url) => web.window.location.assign(url);

/// Quita de la barra (y del historial) lo que Google agregó tras el “#”.
void limpiarDireccion() => web.window.history
    .replaceState(null, '', web.window.location.pathname + web.window.location.search);
