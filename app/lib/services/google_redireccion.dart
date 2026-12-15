import 'dart:convert';
import 'dart:math';

import 'package:googleapis_auth/googleapis_auth.dart';
import 'package:http/http.dart' as http;

import 'pagina_io.dart' if (dart.library.js_interop) 'pagina_web.dart' as pagina;

/// No se pudo entrar; [mensaje] se le muestra al usuario.
class ErrorConexion implements Exception {
  const ErrorConexion(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

/// Lo que respondió Google al volver a la app.
class RespuestaGoogle {
  RespuestaGoogle({required this.pendiente, this.token, this.segundos = 0, this.error});

  /// Lo que el usuario estaba haciendo al salir hacia Google.
  final Map<String, dynamic> pendiente;
  final String? token;
  final int segundos;
  final String? error;

  /// null si [fragmento] no es una respuesta que esta pestaña haya pedido.
  static RespuestaGoogle? leer(String fragmento, String? guardado, List<String> scopes) {
    if (guardado == null || !fragmento.contains('state=')) return null;
    final Map<String, String> r;
    final Map<String, dynamic> g;
    try {
      r = Uri.splitQueryString(fragmento);
      g = jsonDecode(guardado) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
    // Evita que otra página meta una cuenta ajena.
    if (r['state'] != g['estado']) return null;
    final pendiente = g['pendiente'] as Map<String, dynamic>;
    final token = r['access_token'];
    if (r['error'] != null || token == null) {
      return RespuestaGoogle(
          pendiente: pendiente,
          error: r['error'] == 'access_denied'
              ? 'No se terminó de dar el permiso en Google. Inténtalo de nuevo y toca “Permitir”.'
              : 'Google no permitió la conexión (${r['error'] ?? 'sin respuesta'}).');
    }
    if (!scopes.every((r['scope'] ?? '').split(' ').contains)) {
      return RespuestaGoogle(
          pendiente: pendiente,
          error: 'Faltó el permiso para hojas de cálculo. Inténtalo de nuevo y marca esa casilla.');
    }
    return RespuestaGoogle(
        pendiente: pendiente, token: token, segundos: int.tryParse(r['expires_in'] ?? '') ?? 3600);
  }
}

/// Inicio de sesión para el navegador, en la misma página y sin ventana
/// emergente (Safari y las apps instaladas en iPhone suelen bloquearla).
class GoogleRedireccion {
  GoogleRedireccion(this.clientId, this.scopes);
  final String clientId;
  final List<String> scopes;

  static const _claveSalida = 'google_salida';
  static const _claveToken = 'google_permiso';

  static Uri urlPermiso(String clientId, List<String> scopes, Uri pagina, String estado) =>
      Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
        'client_id': clientId,
        'redirect_uri': paginaRegreso(pagina),
        'response_type': 'token',
        'scope': scopes.join(' '),
        'state': estado,
      });

  /// Debe coincidir con una URI de redireccionamiento autorizada en Google Cloud.
  static String paginaRegreso(Uri u) =>
      '${u.origin}${u.path.substring(0, u.path.lastIndexOf('/') + 1)}';

  void salir(Map<String, dynamic> pendiente) {
    final azar = Random.secure();
    final estado = [for (var i = 0; i < 24; i++) azar.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
    pagina.guardarSesion(_claveSalida, jsonEncode({'estado': estado, 'pendiente': pendiente}));
    pagina.irA(urlPermiso(clientId, scopes, Uri.base, estado).toString());
  }

  /// Respuesta de Google si la página se acaba de abrir de regreso.
  RespuestaGoogle? regreso() {
    final fragmento = Uri.base.fragment;
    final r = RespuestaGoogle.leer(fragmento, pagina.leerSesion(_claveSalida), scopes);
    if (fragmento.contains('access_token=') || r != null) pagina.limpiarDireccion();
    if (r == null) return null;
    pagina.guardarSesion(_claveSalida, null);
    if (r.token != null) {
      // Con un minuto de margen, para no usarlo justo al vencer.
      final vence = DateTime.now().add(Duration(seconds: r.segundos - 60));
      pagina.guardarSesion(_claveToken, jsonEncode({'t': r.token, 'v': vence.millisecondsSinceEpoch}));
    }
    return r;
  }

  /// Permiso vigente de esta pestaña, si lo hay (por ejemplo, al recargar).
  AuthClient? vigente() {
    try {
      final j = jsonDecode(pagina.leerSesion(_claveToken)!) as Map<String, dynamic>;
      final vence = DateTime.fromMillisecondsSinceEpoch(j['v'] as int);
      if (vence.isBefore(DateTime.now())) return null;
      return cliente(j['t'] as String);
    } catch (_) {
      return null;
    }
  }

  void olvidar() => pagina.guardarSesion(_claveToken, null);

  /// La hoja avisará con un 401 cuando venza; por eso la fecha es lejana.
  AuthClient cliente(String token) => authenticatedClient(
      http.Client(),
      AccessCredentials(
          AccessToken('Bearer', token, DateTime.now().toUtc().add(const Duration(days: 365))), null, scopes));
}
