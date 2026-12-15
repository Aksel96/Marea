# MARÉA · Finanzas para tu negocio (v1)

App en Flutter (Android, iPhone y web) para que pequeños negocios y emprendedores registren
ventas y gastos desde el teléfono, con sincronización en tiempo real con Google Sheets.
Herramienta de **MARÍA Finanzas & Negocios**.

## Qué hace esta primera versión

| Pantalla | Qué ofrece |
|---|---|
| **Bienvenida** | Conectar con Google Sheets, empezar sólo en el dispositivo o ver un ejemplo con datos ficticios. |
| **Inicio** | “Te quedó en el mes” (utilidad de caja), lo que entró y salió, comparación con el mes anterior a la misma fecha, lo que te deben y lo que debes, gráfica de 6 meses, gastos por categoría y “Tus números en palabras”. |
| **Registrar** | Monto grande, “Entró dinero / Salió dinero”, categorías con un toque, cobrado o pendiente, fecha (Hoy/Ayer/otra), forma de pago, cliente o proveedor y notas. |
| **Movimientos** | Lista por día, búsqueda, filtros (entradas, salidas, pendientes), editar con un toque y deslizar para borrar (con “Deshacer”). |
| **Inventario** | Productos con foto, código de barras (cámara o a mano), talla, color, precio ofertado e historial de compras (fecha, piezas, costo, proveedor) y ventas. Calcula margen, existencias y dinero invertido. Vender registra el ingreso; comprar registra el gasto o lo suma al surtido en curso. Con Google Sheets conectado se respalda en la hoja (las fotos se quedan en el dispositivo). |
| **Surtir** | “Modo surtir” para cuando sales a comprar mercancía: escribes con cuánto sales, anotas cada compra (monto, qué, cantidad, dónde) y ves en todo momento cuánto te queda o si te pasaste. Al terminar, el total se registra como un gasto en Movimientos (y de ahí a Google Sheets) con el detalle de lo comprado en las notas. Guarda el historial de surtidos. |
| **Ajustes** | Conexión con Google Sheets (abrir hoja, sincronizar, reconectar, desconectar), nombre del negocio y edición de categorías y formas de pago. |

### Cómo funciona la sincronización con Google Sheets

* **Primero sin conexión:** cada cambio se guarda al instante en el teléfono y se envía a la hoja
  en cuanto hay internet (cola de cambios pendientes).
* **Tiempo real:** mientras la app está abierta, lee la hoja cada 15 s (`AppConfig.syncInterval`)
  y al volver a la app. Lo que se escribe directo en la hoja aparece en la app; si un renglón no
  tiene ID, la app le asigna uno.
* **Hoja creada automáticamente** en el Drive del usuario, con 3 pestañas:
  * `Movimientos`: ID, Fecha, Tipo, Concepto, Categoría, Cliente/Proveedor, Método de pago,
    Estado, Monto, Notas, Actualizado, y columna **Mes** automática. Tiene listas desplegables.
  * `Resumen`: ingresos cobrados, gastos pagados, utilidad de caja, por cobrar y por pagar por
    mes, y gastos por categoría (fórmulas vivas).
  * `Catálogos`: categorías de ingreso, de gasto y formas de pago (editables desde la app o la hoja).
  * `Inventario`: un renglón por producto. Nombre, código, tipo, talla, color, precio y notas se
    pueden corregir en la hoja; existencia, costos y vendidas los calcula la app.
  * `Compras y ventas`: un renglón por operación (fecha, piezas, precio, proveedor).
  * Los productos nuevos se dan de alta en la app. No muevas ni agregues columnas en medio de estas
    dos pestañas: la app detiene la sincronización del inventario y avisa.
* **Recuperar en otro teléfono:** conecta con la misma cuenta y elige “Usar una hoja que ya tengo”.
* También se puede **conectar una hoja existente** pegando su enlace; se agregan las pestañas que falten.

## Ejecutar

```bash
flutter pub get
flutter test                      # 36 pruebas, incluida una hoja de Google simulada
flutter run -d chrome --web-port 7357 \
  --dart-define=GOOGLE_CLIENT_ID=TU_ID_WEB.apps.googleusercontent.com
```

Sin `GOOGLE_CLIENT_ID` la app funciona en modo local y de demostración; el botón de Google
muestra un aviso de configuración pendiente.

## Activar Google Sheets (una sola vez)

1. En [Google Cloud Console](https://console.cloud.google.com/) crea un proyecto y habilita
   **Google Sheets API**.
2. **Pantalla de consentimiento OAuth:** tipo *Externo*, nombre “MARÉA”, agrega el alcance
   `.../auth/spreadsheets`. Mientras esté en modo *Prueba*, agrega como usuarios de prueba los
   correos de tus primeros clientes (hasta 100). Para abrirla a todo el público, Google pide
   verificar la app porque el alcance de hojas de cálculo es “sensible”.
3. **Credenciales → ID de cliente OAuth:**
   * **Web:** URIs de redireccionamiento autorizadas `http://localhost:7357/` y
     `https://aksel96.github.io/Marea/app/` (con la diagonal final), y esos dominios como orígenes. Pon el ID en
     `--dart-define=GOOGLE_CLIENT_ID=...` (y opcionalmente en la etiqueta
     `google-signin-client_id` de `web/index.html`).
   * **Android:** ejecuta `app/herramientas/crear_firma.ps1` (crea la llave de firma y te guía para
     guardar los secretos de GitHub `ANDROID_KEYSTORE_BASE64` y `ANDROID_KEYSTORE_PASSWORD`). Con la
     huella SHA-1 que muestra, crea un ID tipo Android con el paquete `mx.marea.marea_finanzas`.
     Se compila con `--dart-define=GOOGLE_SERVER_CLIENT_ID=<ID del cliente Web>`; en GitHub ya se
     toma de la variable `GOOGLE_CLIENT_ID`.
   * **iOS:** crea un ID tipo iOS (bundle `mx.marea.mareaFinanzas`), pásalo en
     `GOOGLE_CLIENT_ID` y agrega el *reversed client ID* como URL scheme en
     `ios/Runner/Info.plist` (ver la documentación de `google_sign_in_ios`).

> En el navegador, Google entrega permisos de 1 hora. Al expirar, el indicador muestra
> “Reconectar” y basta un toque. En Android/iPhone se renueva solo.

## Compilar

```bash
flutter build web --release --no-web-resources-cdn --dart-define=GOOGLE_CLIENT_ID=...
flutter build apk --release --dart-define=GOOGLE_SERVER_CLIENT_ID=...
flutter build ipa --dart-define=GOOGLE_CLIENT_ID=...   # en una Mac con Xcode
```

## Estructura

```
lib/
  config.dart                 marca, IDs de Google, intervalo de sincronización
  theme.dart                  paleta (verde profundo, salvia, beige, blanco cálido) y Montserrat
  models/                     Movimiento (↔ renglón de la hoja) y Catálogos
  services/google_auth.dart   inicio de sesión y permiso de hojas de cálculo
  services/sheets_service.dart crea, lee y escribe la hoja
  services/inventario_sheets.dart  respaldo del inventario y mezcla de cambios
  state/finanzas_store.dart   estado, cola sin conexión, sincronización, cálculos
  state/surtir_store.dart     modo surtir: surtido en curso, compras e historial
  state/demo.dart             datos ficticios de demostración
  screens/                    bienvenida, inicio, movimientos, surtir, editor, ajustes, conectar
  widgets/                    marca (ola), gráficas, componentes comunes
test/                         pruebas de modelo y de sincronización con hoja simulada
```

## Siguientes pasos sugeridos

* Probar la conexión real con Google con 3–5 clientes (usuarios de prueba) antes de publicar.
* Aviso de privacidad y verificación de la app en Google (alcance sensible).
* Exportar resumen mensual a PDF para enviar por WhatsApp.
* Varios negocios por usuario y acceso de “asesora” de sólo lectura.
* Calculadora de costos y márgenes, y control de inventario (catálogo de productos).

*MARÉA es una herramienta de control administrativo. La “utilidad de caja” es lo efectivamente
cobrado menos lo efectivamente pagado; no equivale a utilidad contable o fiscal.*
