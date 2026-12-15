import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis_auth/googleapis_auth.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:marea_finanzas/models/movimiento.dart';
import 'package:marea_finanzas/services/google_auth.dart';
import 'package:marea_finanzas/services/google_redireccion.dart';
import 'package:marea_finanzas/state/finanzas_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hoja_falsa.dart';

/// Google simulado: sólo acepta el permiso [valido].
class AuthFalsa extends GoogleAuth {
  AuthFalsa(this.hoja, {this.solo = true});
  final HojaFalsa hoja;
  final bool solo;
  String valido = 'a';
  bool disponible = true;

  AuthClient cliente(String token) => authenticatedClient(
        MockClient((r) async => r.headers['Authorization'] == 'Bearer $valido'
            ? hoja.manejar(r)
            : http.Response('{}', 401, headers: {'www-authenticate': 'Bearer error="invalid_token"'})),
        AccessCredentials(
            AccessToken('Bearer', token, DateTime.now().toUtc().add(const Duration(days: 1))), null, const []),
      );

  @override
  bool get renuevaSolo => solo;
  @override
  Future<AuthClient?> silencioso() async => disponible ? cliente(valido) : null;
  @override
  Future<AuthClient?> renovar({AuthClient? vencido}) => silencioso();
  @override
  Future<AuthClient> interactivo({Map<String, dynamic> pendiente = const {}}) async => cliente(valido);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(FinanzasStore, AuthFalsa)> abrir({bool solo = true, bool disponible = true}) async {
    SharedPreferences.setMockInitialValues({'modo': 'sheets', 'hojaId': 'hoja123'});
    final a = AuthFalsa(HojaFalsa(), solo: solo)..disponible = disponible;
    final f = FinanzasStore(auth: a);
    await f.cargar();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    return (f, a);
  }

  Future<void> registrar(FinanzasStore f) => f.guardarMovimiento(Movimiento(
      id: f.nuevoId(), fecha: DateTime(2026, 12, 3), tipo: TipoMov.ingreso, concepto: 'Venta', categoria: 'Ventas', monto: 10));

  test('En el teléfono, el permiso vencido se renueva solo', () async {
    final (f, a) = await abrir();
    expect(f.estado, EstadoSync.alDia);
    a.valido = 'b';
    await registrar(f);
    await f.sincronizar();
    expect(f.estado, EstadoSync.alDia);
    expect(f.pendientesDeEnviar, 0);
    f.dispose();
  });

  test('En el navegador pide reconectar y después envía lo pendiente', () async {
    final (f, a) = await abrir(solo: false);
    a.valido = 'b';
    await registrar(f);
    await f.sincronizar();
    expect(f.estado, EstadoSync.reconectar);
    expect(f.pendientesDeEnviar, 1);
    await f.reconectar();
    expect(f.estado, EstadoSync.alDia);
    expect(f.pendientesDeEnviar, 0);
    f.dispose();
  });

  test('La respuesta de Google sólo se acepta si esta pestaña la pidió', () {
    const permiso = 'https://www.googleapis.com/auth/drive.file';
    const guardado = '{"estado":"abc","pendiente":{"accion":"conectar"}}';
    RespuestaGoogle? leer(String f, [String? g = guardado]) => RespuestaGoogle.leer(f, g, [permiso]);
    final scope = Uri.encodeQueryComponent(permiso);
    final ok = leer('state=abc&access_token=t1&expires_in=3599&scope=$scope')!;
    expect(ok.token, 't1');
    expect(ok.pendiente['accion'], 'conectar');
    expect(leer('state=otro&access_token=t1&scope=$scope'), isNull);
    expect(leer('state=abc&access_token=t1&scope=$scope', null), isNull);
    expect(leer('/ruta'), isNull);
    expect(leer('state=abc&error=access_denied')!.error, contains('Permitir'));
    expect(leer('state=abc&access_token=t1&scope=email')!.token, isNull);
  });

  test('Recuperar: una hoja se conecta sola; con varias se elige; sin hojas avisa', () async {
    Future<(FinanzasStore, AuthFalsa)> nuevo(List<String> hojas) async {
      SharedPreferences.setMockInitialValues({});
      final a = AuthFalsa(HojaFalsa()..enDrive.addAll(hojas));
      final f = FinanzasStore(auth: a);
      await f.cargar();
      return (f, a);
    }

    final (una, _) = await nuevo(['h1']);
    await una.conectarGoogle(recuperar: true);
    expect(una.hojaId, 'h1');
    expect(una.estado, EstadoSync.alDia);
    una.dispose();

    final (varias, _) = await nuevo(['h1', 'h2']);
    await varias.conectarGoogle(recuperar: true);
    expect(varias.conectado, isFalse);
    expect(varias.hojasParaElegir, hasLength(2));
    await varias.elegirHoja('h2');
    expect(varias.hojaId, 'h2');
    expect(varias.hojasParaElegir, isNull);
    varias.dispose();

    final (ninguna, _) = await nuevo([]);
    await expectLater(ninguna.conectarGoogle(recuperar: true), throwsFormatException);
    expect(ninguna.error, contains('No encontramos'));
    expect(ninguna.conectado, isFalse);
    ninguna.dispose();
  });

  test('Página de regreso', () {
    String p(String u) => GoogleRedireccion.paginaRegreso(Uri.parse(u));
    expect(p('https://aksel96.github.io/Marea/app/?v=1#x'), 'https://aksel96.github.io/Marea/app/');
    expect(p('https://aksel96.github.io/Marea/app/index.html'), 'https://aksel96.github.io/Marea/app/');
    expect(p('http://localhost:7357/'), 'http://localhost:7357/');
  });

  test('Abrir el teléfono sin internet se recupera solo al volver', () async {
    final (f, a) = await abrir(disponible: false);
    expect(f.estado, EstadoSync.reconectar);
    a.disponible = true;
    await f.sincronizar();
    expect(f.estado, EstadoSync.alDia);
    f.dispose();
  });
}
