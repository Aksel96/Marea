import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/sheets/v4.dart';
import 'package:googleapis_auth/googleapis_auth.dart';

import '../config.dart';

/// Inicio de sesión con Google y permiso para leer/escribir hojas de cálculo.
///
/// El permiso dura 1 hora. En Android/iPhone se renueva solo; en el navegador
/// Google exige un toque del usuario ("Reconectar").
class GoogleAuth {
  static const scopes = [SheetsApi.spreadsheetsScope];

  Future<void>? _inicio;
  GoogleSignInAccount? _cuenta;
  String? correo;

  bool get configurado =>
      (kIsWeb ? AppConfig.googleClientId : AppConfig.googleServerClientId + AppConfig.googleClientId).isNotEmpty;

  /// true si el permiso se puede renovar sin que el usuario toque nada.
  bool get renuevaSolo => !kIsWeb;

  Future<void> _init() => _inicio ??= GoogleSignIn.instance
          .initialize(
        clientId: AppConfig.googleClientId.isEmpty ? null : AppConfig.googleClientId,
        serverClientId: kIsWeb || AppConfig.googleServerClientId.isEmpty ? null : AppConfig.googleServerClientId,
      )
          .onError((Object e, StackTrace s) {
        _inicio = null; // por ejemplo, sin internet: se reintenta después
        Error.throwWithStackTrace(e, s);
      });

  /// Carga lo necesario antes del toque: si el navegador tarda entre el toque y
  /// la ventana de Google, Safari la bloquea.
  Future<void> preparar() async {
    if (!configurado) return;
    try {
      await _init();
    } catch (_) {}
  }

  /// Intenta recuperar el permiso al abrir la app.
  Future<AuthClient?> silencioso() async {
    try {
      await _init();
      final gs = GoogleSignIn.instance;
      if (gs.supportsAuthenticate()) {
        _cuenta = await gs.attemptLightweightAuthentication();
        correo = _cuenta?.email;
      }
    } catch (_) {}
    return renovar();
  }

  /// Pide otro permiso sin mostrar nada. [vencido] es el que Google ya rechazó.
  Future<AuthClient?> renovar({AuthClient? vencido}) async {
    try {
      await _init();
      final cliente = _cuenta?.authorizationClient ?? GoogleSignIn.instance.authorizationClient;
      if (vencido != null) {
        await cliente.clearAuthorizationToken(accessToken: vencido.credentials.accessToken.data);
      }
      return (await cliente.authorizationForScopes(scopes))?.authClient(scopes: scopes);
    } catch (_) {
      return null;
    }
  }

  /// Debe llamarse desde un botón (requisito de Google en web).
  Future<AuthClient> interactivo() async {
    await _init();
    final gs = GoogleSignIn.instance;
    if (gs.supportsAuthenticate()) {
      final cuenta = _cuenta = await gs.authenticate(scopeHint: scopes);
      correo = cuenta.email;
      final auth = await cuenta.authorizationClient.authorizeScopes(scopes);
      return auth.authClient(scopes: scopes);
    }
    final auth = await gs.authorizationClient.authorizeScopes(scopes);
    return auth.authClient(scopes: scopes);
  }

  /// Explica en español por qué no se pudo entrar; null si no es error de acceso.
  static String? explicar(Object e) {
    if (e is! GoogleSignInException) return null;
    return switch (e.code) {
      GoogleSignInExceptionCode.canceled || GoogleSignInExceptionCode.interrupted =>
        'No se terminó de dar el permiso en Google. Inténtalo de nuevo y toca “Permitir”.',
      GoogleSignInExceptionCode.uiUnavailable =>
        'El teléfono o navegador bloqueó la ventana de Google. Permite las ventanas emergentes e inténtalo de nuevo.',
      GoogleSignInExceptionCode.clientConfigurationError ||
      GoogleSignInExceptionCode.providerConfigurationError =>
        'Esta versión de la app no está registrada en Google. Instala la versión oficial más reciente.',
      _ => 'Google no permitió la conexión${e.description == null ? '' : ' (${e.description})'}. '
          'Si la app sigue en modo de prueba, tu correo debe estar en la lista de usuarios de prueba.',
    };
  }

  Future<void> salir() async {
    correo = null;
    _cuenta = null;
    try {
      await _init();
      await GoogleSignIn.instance.disconnect();
    } catch (_) {}
  }
}
