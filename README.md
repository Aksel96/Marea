# MARÉA · MARÍA Finanzas & Negocios

| Carpeta | Contenido |
|---|---|
| `app/` | App Flutter (Android, iPhone y web) para registrar ventas y gastos con sincronización a Google Sheets. Ver `app/README.md`. |
| `web_negocio/` | Página web de presentación del negocio (HTML estático). |

## Descargar el APK

Cada cambio en `app/` compila el APK automáticamente con GitHub Actions:

1. Pestaña **Actions** → **Compilar APK** → la ejecución más reciente.
2. Abajo, en **Artifacts**, descarga `MAREA-apk` (un .zip con el APK).
3. En el teléfono Android, abre el APK y permite “instalar apps de origen desconocido”.

Para compilarlo a mano: **Actions → Compilar APK → Run workflow**.
Para publicar una versión descargable en **Releases**: crea una etiqueta `v1.0.0` y súbela.

### Conectar Google Sheets en Android (opcional)

1. Crea una llave de firma (una sola vez y guárdala bien):
   `keytool -genkey -v -keystore upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias marea`
2. En **Settings → Secrets and variables → Actions**, agrega los secretos
   `ANDROID_KEYSTORE_BASE64` (salida de `base64 -w0 upload.jks`), `ANDROID_KEYSTORE_PASSWORD`,
   `ANDROID_KEY_ALIAS` y `ANDROID_KEY_PASSWORD`.
3. Saca la huella SHA-1 (`keytool -list -v -keystore upload.jks -alias marea`) y créala como
   ID de cliente **Android** en Google Cloud (paquete `mx.marea.marea_finanzas`).
4. Agrega la **variable** `GOOGLE_SERVER_CLIENT_ID` con el ID de cliente **Web** de Google Cloud.

Sin esto el APK funciona igual en modo “sólo en este dispositivo” y con datos de demostración.
