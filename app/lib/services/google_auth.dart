import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/sheets/v4.dart';
import 'package:googleapis_auth/googleapis_auth.dart';

import '../config.dart';

/// Inicio de sesión con Google y permiso para leer/escribir hojas de cálculo.
///
/// En el navegador (web) Google sólo entrega un token de acceso de 1 hora; cuando
/// caduca, la app pide al usuario tocar "Reconectar".
class GoogleAuth {
  static const scopes = [SheetsApi.spreadsheetsScope];

  bool _listo = false;
  String? correo;

  bool get configurado =>
      AppConfig.googleClientId.isNotEmpty ||
      AppConfig.googleServerClientId.isNotEmpty;

  Future<void> _init() async {
    if (_listo) return;
    await GoogleSignIn.instance.initialize(
      clientId: AppConfig.googleClientId.isEmpty ? null : AppConfig.googleClientId,
      serverClientId: AppConfig.googleServerClientId.isEmpty
          ? null
          : AppConfig.googleServerClientId,
    );
    _listo = true;
  }

  /// Intenta recuperar el permiso sin mostrar nada al usuario.
  Future<AuthClient?> silencioso() async {
    try {
      await _init();
      final gs = GoogleSignIn.instance;
      GoogleSignInAuthorizationClient cliente = gs.authorizationClient;
      if (gs.supportsAuthenticate()) {
        final cuenta = await gs.attemptLightweightAuthentication();
        if (cuenta == null) return null;
        correo = cuenta.email;
        cliente = cuenta.authorizationClient;
      }
      final auth = await cliente.authorizationForScopes(scopes);
      return auth?.authClient(scopes: scopes);
    } catch (_) {
      return null;
    }
  }

  /// Debe llamarse desde un botón (requisito de Google en web).
  Future<AuthClient> interactivo() async {
    await _init();
    final gs = GoogleSignIn.instance;
    if (gs.supportsAuthenticate()) {
      final cuenta = await gs.authenticate(scopeHint: scopes);
      correo = cuenta.email;
      final auth = await cuenta.authorizationClient.authorizeScopes(scopes);
      return auth.authClient(scopes: scopes);
    }
    final auth = await gs.authorizationClient.authorizeScopes(scopes);
    return auth.authClient(scopes: scopes);
  }

  Future<void> salir() async {
    correo = null;
    try {
      await _init();
      await GoogleSignIn.instance.disconnect();
    } catch (_) {}
  }
}
