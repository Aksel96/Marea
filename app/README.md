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
| **Venta rápida** | La cámara se queda abierta: cada código suma una pieza. También se busca por nombre, se usa un lector USB/Bluetooth o se cobra un artículo suelto. Calcula el cambio y baja el inventario. |
| **Notas** | Pedidos (cliente, total, anticipo, entrega), recordatorios con fecha, hora y repetición, y notas libres con lista. Al entregar un pedido ofrece registrar la venta. |
| **Pendientes de pago** | Lo que te deben y lo que debes (toca “Te deben” o “Debes” en Inicio). Mensaje de cobro por WhatsApp, recordatorio con fecha y “Registrar pago”: si pagan menos, es un **abono** y el resto sigue pendiente. |
| **Clientes** | Clientes y proveedores, armados con los nombres de los movimientos. Ficha con lo que debe (pagar o abonar todo de una vez, del más antiguo al más reciente), lo que ha comprado, sus pedidos, su teléfono y su historial. |
| **Corte de caja** | Abres con el efectivo inicial; cuenta las ventas y gastos cobrados o pagados en efectivo; al cerrar escribes lo que contaste y te dice si sobra o falta. Guarda el historial de cortes. |
| **Comprobantes** | Comprobante de venta o de pago (no fiscal) como imagen o como texto para WhatsApp: al terminar una venta rápida, al registrar un pago o desde el menú ⋮ de una venta. |
| **Devoluciones y descuentos** | Descuento en pesos o porcentaje en la venta rápida, repartido entre los artículos. Devolución desde el menú ⋮ de una venta: regresa piezas al inventario y registra el reembolso como gasto en “Devoluciones” (si aún no la pagaban, sólo baja lo que te deben). |
| **Gastos fijos** | Renta, internet, sueldos… cada semana, quincena, mes o año. Se registran solos al abrir la app cuando llega la fecha, como pagados o por pagar. |
| **Avisos** | Campana en Inicio con lo que toca hoy y productos por agotarse, más notificaciones del teléfono. |
| **Ajustes** | Respaldo, avisos, conexión con Google Sheets (abrir hoja, sincronizar, reconectar, desconectar), nombre del negocio y edición de categorías y formas de pago. En el teléfono se abre con el engrane de Inicio. |

En cada movimiento se puede guardar además la **foto del ticket** o comprobante.

### Qué se guarda dónde

* **En la hoja de Google:** movimientos, catálogos e inventario.
* **Sólo en el dispositivo:** notas, pedidos, recordatorios, gastos fijos, surtidos, cortes de caja, teléfonos de clientes y todas las fotos.
* Los abonos, devoluciones y descuentos son movimientos normales, así que sí llegan a la hoja.
* **Archivo de respaldo** (Ajustes › Respaldo): todo lo anterior en un `.json` sin cifrar. Restaurar agrega lo
  que falte y nunca borra ni reemplaza lo que ya hay; lo que se borró después del respaldo vuelve a aparecer.
* En el navegador caben unos 5 MB en total; para guardar muchas fotos conviene la app del teléfono.

### Notificaciones

En Android y iPhone llegan con la app cerrada (Android puede retrasarlas unos minutos, porque no se pide el
permiso de alarmas exactas). En el navegador sólo suenan mientras la página está abierta.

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
* **Recuperar en otro teléfono:** conecta con la misma cuenta y elige “Recuperar mi negocio”.

## Ejecutar

```bash
flutter pub get
flutter test                      # 80 pruebas, incluida una hoja de Google simulada
flutter run -d chrome --web-port 7357 \
  --dart-define=GOOGLE_CLIENT_ID=TU_ID_WEB.apps.googleusercontent.com
```

Sin `GOOGLE_CLIENT_ID` la app funciona en modo local y de demostración; el botón de Google
muestra un aviso de configuración pendiente.

## Activar Google Sheets (una sola vez)

1. En [Google Cloud Console](https://console.cloud.google.com/) crea un proyecto y habilita
   **Google Sheets API** y **Google Drive API**.
2. **Pantalla de consentimiento OAuth:** tipo *Externo*, nombre “MARÉA”, con el alcance
   `.../auth/drive.file` (sólo los archivos creados con la app). Google no lo considera sensible,
   así que la app se puede publicar sin la verificación de alcances. Mientras esté en modo *Prueba*,
   sólo entran los correos agregados como usuarios de prueba.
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
  state/agenda_store.dart     notas, gastos fijos, cobros por recordar y plan de avisos
  state/tickets_store.dart    fotos de tickets
  state/caja_store.dart       cortes de caja
  utils/cuentas.dart          clientes, reparto de pagos y abonos, descuentos y folios
  services/avisos/            qué avisar (plan.dart) y cómo (notificador.dart)
  services/respaldo.dart      crear, validar y restaurar el archivo de respaldo
  state/demo.dart             datos ficticios de demostración
  screens/                    bienvenida, inicio, movimientos, surtir, editor, ajustes, conectar
  widgets/                    marca (ola), gráficas, componentes comunes
test/                         pruebas de modelo y de sincronización con hoja simulada
```

## Siguientes pasos sugeridos

* Probar la conexión real con Google con 3–5 clientes (usuarios de prueba) antes de publicar.
* Exportar resumen mensual a PDF para enviar por WhatsApp.
* Varios negocios por usuario y acceso de “asesora” de sólo lectura.
* Respaldar también notas y gastos fijos en la hoja de Google.

*MARÉA es una herramienta de control administrativo. La “utilidad de caja” es lo efectivamente
cobrado menos lo efectivamente pagado; no equivale a utilidad contable o fiscal.*
