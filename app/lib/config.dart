/// Configuración central de marca y credenciales.
///
/// Las credenciales de Google se pasan al compilar, por ejemplo:
///   flutter run -d chrome --web-port 7357 \
///     --dart-define=GOOGLE_CLIENT_ID=xxxx.apps.googleusercontent.com
/// Ver README.md para crear el ID de cliente en Google Cloud.
class AppConfig {
  static const appName = 'MARÉA';
  static const appTagline = 'Finanzas claras. Negocios inteligentes.';
  static const empresa = 'MARÍA Finanzas & Negocios';

  /// ID de cliente OAuth (Web en navegador / iOS en iPhone).
  static const googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

  /// ID de cliente "Web" usado como serverClientId en Android.
  static const googleServerClientId =
      String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  /// Cada cuánto se leen cambios de Google Sheets mientras la app está abierta.
  static const syncInterval = Duration(seconds: 15);

  static const avisoAlcance =
      'MARÉA es una herramienta de control administrativo. La “utilidad de caja” '
      'es lo que efectivamente cobraste menos lo que efectivamente pagaste; no '
      'equivale a utilidad contable o fiscal ni sustituye la asesoría de un contador.';
}
