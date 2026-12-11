import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:marea_finanzas/models/movimiento.dart';
import 'package:marea_finanzas/state/finanzas_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Hoja de Google simulada en memoria (sólo lo que usa la app).
class HojaFalsa {
  final Map<String, List<List<Object?>>> hojas = {
    'Movimientos': [Movimiento.encabezados.cast<Object?>()],
    'Catálogos': [
      ['Categorías de ingreso', 'Categorías de gasto', 'Métodos de pago'],
      ['Ventas', 'Renta', 'Efectivo'],
    ],
  };
  int llamadas = 0;

  static int _col(String l) => l.codeUnitAt(0) - 65;

  ({String hoja, int f0, int c0, int? f1, int? c1}) _rango(String r) {
    final m = RegExp(r"^'?([^'!]+)'?!([A-Z])(\d*)(?::([A-Z])(\d*))?$").firstMatch(r)!;
    return (
      hoja: m[1]!,
      c0: _col(m[2]!),
      f0: m[3]!.isEmpty ? 1 : int.parse(m[3]!),
      c1: m[4] == null ? _col(m[2]!) : _col(m[4]!),
      f1: m[5] == null || m[5]!.isEmpty ? (m[4] == null && m[3]!.isNotEmpty ? int.parse(m[3]!) : null) : int.parse(m[5]!),
    );
  }

  void _escribir(String rango, List values) {
    final r = _rango(rango);
    final t = hojas[r.hoja]!;
    for (var i = 0; i < values.length; i++) {
      final fila = r.f0 - 1 + i;
      while (t.length <= fila) {
        t.add([]);
      }
      final row = t[fila];
      for (var j = 0; j < (values[i] as List).length; j++) {
        final c = r.c0 + j;
        while (row.length <= c) {
          row.add('');
        }
        var v = (values[i] as List)[j];
        if (c == 1 && v is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v)) {
          final d = DateTime.parse(v);
          v = d.difference(DateTime(1899, 12, 30)).inDays; // como USER_ENTERED
        }
        row[c] = v;
      }
    }
  }

  Future<http.Response> manejar(http.Request req) async {
    llamadas++;
    final path = Uri.decodeComponent(req.url.path);
    final body = req.body.isEmpty ? <String, dynamic>{} : jsonDecode(req.body) as Map<String, dynamic>;
    http.Response ok(Object o) => http.Response(jsonEncode(o), 200, headers: {'content-type': 'application/json'});

    if (req.method == 'GET' && path.contains('/values/')) {
      final rango = path.split('/values/').last;
      final r = _rango(rango);
      final t = hojas[r.hoja]!;
      final filas = <List<Object?>>[];
      for (var f = r.f0 - 1; f < t.length && (r.f1 == null || f < r.f1!); f++) {
        final row = t[f];
        filas.add([for (var c = r.c0; c <= r.c1! && c < row.length; c++) row[c]]);
      }
      while (filas.isNotEmpty && filas.last.every((e) => e == null || e == '')) {
        filas.removeLast();
      }
      if (req.url.queryParameters['majorDimension'] == 'COLUMNS') {
        final n = r.c1! - r.c0 + 1;
        return ok({
          'values': [
            for (var c = 0; c < n; c++) [for (final f in filas) c < f.length ? f[c] : '']
          ]
        });
      }
      return ok({'values': filas});
    }
    if (path.endsWith(':append')) {
      final t = hojas['Movimientos']!;
      var ultima = t.length;
      while (ultima > 0 && t[ultima - 1].every((e) => e == null || e == '')) {
        ultima--;
      }
      _escribir("'Movimientos'!A${ultima + 1}", body['values'] as List);
      return ok({});
    }
    if (path.endsWith('/values:batchUpdate')) {
      for (final d in body['data'] as List) {
        _escribir(d['range'] as String, d['values'] as List);
      }
      return ok({});
    }
    if (path.endsWith(':batchUpdate')) {
      for (final rq in body['requests'] as List) {
        final dd = rq['deleteDimension'];
        if (dd != null) hojas['Movimientos']!.removeAt(dd['range']['startIndex'] as int);
      }
      return ok({'replies': []});
    }
    if (req.method == 'GET') {
      return ok({
        'sheets': [
          {'properties': {'title': 'Movimientos', 'sheetId': 0}},
          {'properties': {'title': 'Catálogos', 'sheetId': 2}},
        ]
      });
    }
    return http.Response('no soportado: ${req.method} $path', 400);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HojaFalsa hoja;
  late FinanzasStore s;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    hoja = HojaFalsa();
    s = FinanzasStore();
    await s.cargar();
    await s.conectarParaPruebas(MockClient(hoja.manejar), 'hoja123');
  });

  Movimiento mov(String concepto, double monto, {TipoMov tipo = TipoMov.ingreso}) => Movimiento(
      id: s.nuevoId(),
      fecha: DateTime(2026, 12, 3),
      tipo: tipo,
      concepto: concepto,
      categoria: 'Ventas',
      monto: monto);

  test('alta, cambio y baja llegan a la hoja', () async {
    final a = mov('Venta A', 100);
    final b = mov('Gasto B', 40, tipo: TipoMov.gasto);
    await s.guardarMovimiento(a);
    await s.guardarMovimiento(b);
    await s.sincronizar();
    expect(hoja.hojas['Movimientos']!.length, 3);
    expect(s.pendientesDeEnviar, 0);

    await s.guardarMovimiento(a.copyWith(monto: 150, pendiente: true));
    await s.sincronizar();
    final filaA = hoja.hojas['Movimientos']!.firstWhere((r) => r[0] == a.id);
    expect(filaA[8], 150);
    expect(filaA[7], 'Pendiente');

    await s.eliminar(b.id);
    await s.sincronizar();
    expect(hoja.hojas['Movimientos']!.length, 2);
    expect(s.movimientos.map((m) => m.id), [a.id]);
  });

  test('lee renglones capturados directo en la hoja y les pone ID', () async {
    hoja.hojas['Movimientos']!.add(['', '15/12/2026', 'Gasto', 'Luz', 'Renta', '', 'Efectivo', 'Pagado', 820]);
    await s.sincronizar();
    expect(s.movimientos.length, 1);
    final m = s.movimientos.single;
    expect(m.monto, 820);
    expect(m.esIngreso, isFalse);
    expect(hoja.hojas['Movimientos']![1][0], m.id); // ID escrito de vuelta
    expect(s.cat.gastos, ['Renta']); // catálogos leídos de la hoja
  });

  test('alta y baja antes de sincronizar no tocan la hoja', () async {
    final a = mov('Error de captura', 999);
    await s.guardarMovimiento(a);
    await s.eliminar(a.id);
    await s.sincronizar();
    expect(hoja.hojas['Movimientos']!.length, 1);
  });

  test('sin conexión: los cambios esperan en cola', () async {
    await s.conectarParaPruebas(MockClient((_) async => throw http.ClientException('sin red')), 'hoja123');
    await s.guardarMovimiento(mov('Offline', 50));
    await s.sincronizar();
    expect(s.estado, EstadoSync.sinConexion);
    expect(s.pendientesDeEnviar, 1);
    expect(s.movimientos.length, 1);

    await s.conectarParaPruebas(MockClient(hoja.manejar), 'hoja123');
    await s.sincronizar();
    expect(s.pendientesDeEnviar, 0);
    expect(hoja.hojas['Movimientos']!.length, 2);
  });
}
