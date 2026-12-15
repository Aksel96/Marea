import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:marea_finanzas/models/movimiento.dart';

/// Hoja de Google simulada en memoria (sólo lo que usa la app).
class HojaFalsa {
  final Map<String, List<List<Object?>>> hojas = {
    'Movimientos': [Movimiento.encabezados.cast<Object?>()],
    'Catálogos': [
      ['Categorías de ingreso', 'Categorías de gasto', 'Métodos de pago'],
      ['Ventas', 'Renta', 'Efectivo'],
    ],
  };
  final Map<String, int> ids = {'Movimientos': 0, 'Resumen': 1, 'Catálogos': 2};
  final List<String> enDrive = [];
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

  void _escribir(String rango, List values, {bool usuario = true}) {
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
        if (usuario && c == 1 && v is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v)) {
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

    if (path.endsWith('/drive/v3/files')) {
      return ok({
        'files': [
          for (final id in enDrive) {'id': id, 'name': 'MARÉA · $id', 'modifiedTime': '2026-12-14T10:00:00.000Z'}
        ]
      });
    }
    if (path.endsWith('/values:batchGet')) {
      final rangos = req.url.queryParametersAll['ranges']!;
      if (rangos.any((r) => !hojas.containsKey(_rango(r).hoja))) {
        return http.Response(jsonEncode({'error': {'code': 400, 'message': 'Unable to parse range'}}), 400,
            headers: {'content-type': 'application/json'});
      }
      return ok({
        'valueRanges': [
          for (final r in rangos) {'range': r, 'values': hojas[_rango(r).hoja]!}
        ]
      });
    }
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
      final nombre = _rango(path.split('/values/').last.replaceAll(':append', '')).hoja;
      final t = hojas[nombre]!;
      var ultima = t.length;
      while (ultima > 0 && t[ultima - 1].every((e) => e == null || e == '')) {
        ultima--;
      }
      _escribir("'$nombre'!A${ultima + 1}", body['values'] as List,
          usuario: req.url.queryParameters['valueInputOption'] == 'USER_ENTERED');
      return ok({});
    }
    if (path.endsWith('/values:batchUpdate')) {
      for (final d in body['data'] as List) {
        _escribir(d['range'] as String, d['values'] as List, usuario: body['valueInputOption'] == 'USER_ENTERED');
      }
      return ok({});
    }
    if (path.endsWith(':batchUpdate')) {
      for (final rq in body['requests'] as List) {
        String hojaDe(Object? id) => ids.entries.firstWhere((e) => e.value == id).key;
        final alta = rq['addSheet']?['properties'];
        if (alta != null) {
          ids[alta['title'] as String] = alta['sheetId'] as int;
          hojas[alta['title'] as String] = [];
        }
        final uc = rq['updateCells'];
        if (uc != null) {
          hojas[hojaDe(uc['start']['sheetId'])]!.add([
            for (final c in uc['rows'][0]['values'] as List) c['userEnteredValue']['stringValue'],
          ]);
        }
        final dd = rq['deleteDimension'];
        if (dd != null) hojas[hojaDe(dd['range']['sheetId'])]!.removeAt(dd['range']['startIndex'] as int);
      }
      return ok({'replies': []});
    }
    if (req.method == 'GET') {
      return ok({
        'sheets': [
          for (final e in ids.entries)
            {'properties': {'title': e.key, 'sheetId': e.value}},
        ]
      });
    }
    return http.Response('no soportado: ${req.method} $path', 400);
  }
}
