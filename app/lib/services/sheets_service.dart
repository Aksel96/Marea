import 'package:googleapis/drive/v3.dart' show DriveApi;
import 'package:googleapis/sheets/v4.dart';
import 'package:http/http.dart' as http;

import '../models/catalogos.dart';
import '../models/movimiento.dart';
import 'inventario_sheets.dart';

/// Una hoja de MARÉA en el Drive del usuario.
typedef HojaRemota = ({String id, String titulo, DateTime? modificada});

/// Lectura y escritura de la hoja de Google del negocio.
///
/// Estructura (se crea automáticamente):
///  • Movimientos: un renglón por ingreso o gasto (A:K) + columna Mes automática (L).
///  • Resumen: totales por mes y gastos por categoría con fórmulas vivas.
///  • Catálogos: categorías y métodos de pago editables.
///  • Inventario y Compras y ventas: ver [InventarioSheets].
class SheetsService {
  SheetsService(http.Client client)
      : _api = SheetsApi(client),
        _drive = DriveApi(client),
        inventario = InventarioSheets(client);
  final SheetsApi _api;
  final DriveApi _drive;
  final InventarioSheets inventario;

  static const hojaMov = 'Movimientos';
  static const hojaRes = 'Resumen';
  static const hojaCat = 'Catálogos';
  static String _r(String hoja, String rango) => "'$hoja'!$rango";

  final Map<String, int> _sheetIds = {};

  static String url(String id) => 'https://docs.google.com/spreadsheets/d/$id/edit';

  /// Hojas creadas con MARÉA en esta cuenta, de la más reciente a la más vieja.
  Future<List<HojaRemota>> listar() async {
    final r = await _drive.files.list(
      q: "mimeType='application/vnd.google-apps.spreadsheet' and trashed=false",
      orderBy: 'modifiedTime desc',
      pageSize: 50,
      $fields: 'files(id,name,modifiedTime)',
    );
    return [
      for (final f in r.files ?? const [])
        (id: f.id!, titulo: f.name ?? 'Hoja de MARÉA', modificada: f.modifiedTime?.toLocal()),
    ];
  }

  // ---------------------------------------------------------------- creación

  Future<({String id, String titulo})> crear(String negocio, Catalogos cat) async {
    final titulo = 'MARÉA · ${negocio.isEmpty ? 'Mi negocio' : negocio}';
    final s = await _api.spreadsheets.create(Spreadsheet(
      properties: SpreadsheetProperties(title: titulo, locale: 'es_MX', timeZone: 'America/Mexico_City'),
      sheets: [
        Sheet(properties: SheetProperties(title: hojaMov, index: 0)),
        Sheet(properties: SheetProperties(title: hojaRes, index: 1)),
        Sheet(properties: SheetProperties(title: hojaCat, index: 2)),
      ],
    ));
    final id = s.spreadsheetId!;
    for (final h in s.sheets!) {
      _sheetIds[h.properties!.title!] = h.properties!.sheetId!;
    }
    await _prepararEstructura(id, cat);
    return (id: id, titulo: titulo);
  }

  /// Conecta una hoja existente; agrega las pestañas que falten.
  Future<String> conectarExistente(String id, Catalogos cat) async {
    final s = await _api.spreadsheets.get(id, $fields: 'properties.title,sheets.properties');
    final existentes = {for (final h in s.sheets ?? <Sheet>[]) h.properties!.title!: h.properties!.sheetId!};
    _sheetIds.addAll(existentes);
    final faltan = [hojaMov, hojaRes, hojaCat].where((h) => !existentes.containsKey(h)).toList();
    if (faltan.isNotEmpty) {
      final r = await _api.spreadsheets.batchUpdate(
        BatchUpdateSpreadsheetRequest(requests: [
          for (final h in faltan) Request(addSheet: AddSheetRequest(properties: SheetProperties(title: h))),
        ]),
        id,
      );
      for (final rep in r.replies ?? <Response>[]) {
        final p = rep.addSheet?.properties;
        if (p != null) _sheetIds[p.title!] = p.sheetId!;
      }
      await _prepararEstructura(id, cat,
          movimientos: faltan.contains(hojaMov),
          resumen: faltan.contains(hojaRes),
          catalogos: faltan.contains(hojaCat));
    }
    return s.properties?.title ?? 'Hoja de MARÉA';
  }

  Future<void> _prepararEstructura(String id, Catalogos cat,
      {bool movimientos = true, bool resumen = true, bool catalogos = true}) async {
    final datos = <ValueRange>[
      if (movimientos) ...[
        ValueRange(range: _r(hojaMov, 'A1:K1'), values: [Movimiento.encabezados]),
        ValueRange(range: _r(hojaMov, 'L1'), values: [
          ['=ARRAYFORMULA(IF(ROW(B:B)=1,"Mes",IF(B:B="","",TEXT(B:B,"yyyy-mm"))))']
        ]),
      ],
      if (catalogos) ..._rangosCatalogos(cat),
      if (resumen)
        ValueRange(range: _r(hojaRes, 'A1:I4'), values: [
          ['Resumen por mes', '', '', '', '', '', '', 'Gastos pagados por categoría', ''],
          ['Se actualiza solo con lo que registras en la app o en la pestaña Movimientos.', '', '', '', '', '', '', '', ''],
          ['Mes', 'Ingresos cobrados', 'Gastos pagados', 'Utilidad de caja', 'Por cobrar', 'Por pagar', '', '', ''],
          [
            '=IFERROR(SORT(UNIQUE(FILTER(Movimientos!L:L,Movimientos!L:L<>"",Movimientos!L:L<>"Mes")),1,FALSE),"")',
            _mapSuma('Ingreso', 'Cobrado'),
            _mapSuma('Gasto', 'Pagado'),
            '=MAP(A4:A,B4:B,C4:C,LAMBDA(m,i,g,IF(m="","",i-g)))',
            _mapSuma('Ingreso', 'Pendiente'),
            _mapSuma('Gasto', 'Pendiente'),
            '',
            '=IFERROR(QUERY(Movimientos!A:L,"select E, sum(I) where C=\'Gasto\' and H=\'Pagado\' group by E order by sum(I) desc label E \'Categoría\', sum(I) \'Total\'",1),"Sin gastos aún")',
            '',
          ],
        ]),
    ];
    await _api.spreadsheets.values.batchUpdate(
      BatchUpdateValuesRequest(valueInputOption: 'USER_ENTERED', data: datos),
      id,
    );

    final verde = Color(red: 0x17 / 255, green: 0x3B / 255, blue: 0x38 / 255);
    final beige = Color(red: 0xED / 255, green: 0xE7 / 255, blue: 0xDC / 255);
    final blanco = Color(red: 1, green: 1, blue: 1);
    Request encabezado(int sheetId, int fila, int colFin) => Request(
          repeatCell: RepeatCellRequest(
            range: GridRange(sheetId: sheetId, startRowIndex: fila, endRowIndex: fila + 1, startColumnIndex: 0, endColumnIndex: colFin),
            cell: CellData(userEnteredFormat: CellFormat(
              backgroundColor: verde,
              textFormat: TextFormat(bold: true, foregroundColor: blanco),
              verticalAlignment: 'MIDDLE',
            )),
            fields: 'userEnteredFormat(backgroundColor,textFormat,verticalAlignment)',
          ),
        );
    Request formato(int sheetId, int c0, int c1, String tipo, String patron, {int fila0 = 1}) => Request(
          repeatCell: RepeatCellRequest(
            range: GridRange(sheetId: sheetId, startRowIndex: fila0, startColumnIndex: c0, endColumnIndex: c1),
            cell: CellData(userEnteredFormat: CellFormat(numberFormat: NumberFormat(type: tipo, pattern: patron))),
            fields: 'userEnteredFormat.numberFormat',
          ),
        );
    Request congelar(int sheetId, int filas) => Request(
          updateSheetProperties: UpdateSheetPropertiesRequest(
            properties: SheetProperties(sheetId: sheetId, gridProperties: GridProperties(frozenRowCount: filas)),
            fields: 'gridProperties.frozenRowCount',
          ),
        );
    Request ancho(int sheetId, int c0, int c1, int px) => Request(
          updateDimensionProperties: UpdateDimensionPropertiesRequest(
            range: DimensionRange(sheetId: sheetId, dimension: 'COLUMNS', startIndex: c0, endIndex: c1),
            properties: DimensionProperties(pixelSize: px),
            fields: 'pixelSize',
          ),
        );
    Request lista(int sheetId, int col, List<String> valores) => Request(
          setDataValidation: SetDataValidationRequest(
            range: GridRange(sheetId: sheetId, startRowIndex: 1, startColumnIndex: col, endColumnIndex: col + 1),
            rule: DataValidationRule(
              condition: BooleanCondition(type: 'ONE_OF_LIST', values: [for (final v in valores) ConditionValue(userEnteredValue: v)]),
              showCustomUi: true,
              strict: false,
            ),
          ),
        );

    final mov = _sheetIds[hojaMov]!, res = _sheetIds[hojaRes]!, catId = _sheetIds[hojaCat]!;
    final reqs = <Request>[
      if (movimientos) ...[
        encabezado(mov, 0, 12),
        congelar(mov, 1),
        formato(mov, 1, 2, 'DATE', 'dd/mm/yyyy'),
        formato(mov, 8, 9, 'CURRENCY', r'"$"#,##0.00'),
        ancho(mov, 0, 1, 110),
        ancho(mov, 1, 2, 100),
        ancho(mov, 3, 4, 240),
        ancho(mov, 4, 7, 170),
        ancho(mov, 9, 10, 220),
        lista(mov, 2, ['Ingreso', 'Gasto']),
        lista(mov, 7, ['Cobrado', 'Pagado', 'Pendiente']),
        lista(mov, 6, cat.metodos),
      ],
      if (resumen) ...[
        encabezado(res, 2, 6),
        Request(repeatCell: RepeatCellRequest(
          range: GridRange(sheetId: res, startRowIndex: 0, endRowIndex: 1, startColumnIndex: 0, endColumnIndex: 9),
          cell: CellData(userEnteredFormat: CellFormat(textFormat: TextFormat(bold: true, fontSize: 14, foregroundColor: verde))),
          fields: 'userEnteredFormat.textFormat',
        )),
        Request(repeatCell: RepeatCellRequest(
          range: GridRange(sheetId: res, startRowIndex: 3, endRowIndex: 4, startColumnIndex: 7, endColumnIndex: 9),
          cell: CellData(userEnteredFormat: CellFormat(backgroundColor: beige, textFormat: TextFormat(bold: true))),
          fields: 'userEnteredFormat(backgroundColor,textFormat)',
        )),
        formato(res, 1, 6, 'CURRENCY', r'"$"#,##0.00', fila0: 3),
        formato(res, 8, 9, 'CURRENCY', r'"$"#,##0.00', fila0: 4),
        ancho(res, 0, 6, 140),
        ancho(res, 7, 8, 200),
        congelar(res, 3),
      ],
      if (catalogos) ...[encabezado(catId, 0, 3), ancho(catId, 0, 3, 200), congelar(catId, 1)],
    ];
    await _api.spreadsheets.batchUpdate(BatchUpdateSpreadsheetRequest(requests: reqs), id);
  }

  static String _mapSuma(String tipo, String estado) =>
      '=MAP(A4:A,LAMBDA(m,IF(m="","",SUMIFS(Movimientos!I:I,Movimientos!L:L,m,Movimientos!C:C,"$tipo",Movimientos!H:H,"$estado"))))';

  List<ValueRange> _rangosCatalogos(Catalogos c) {
    final n = [c.ingresos.length, c.gastos.length, c.metodos.length].reduce((a, b) => a > b ? a : b);
    String at(List<String> l, int i) => i < l.length ? l[i] : '';
    return [
      ValueRange(range: _r(hojaCat, 'A1:C${n + 40}'), values: [
        ['Categorías de ingreso', 'Categorías de gasto', 'Métodos de pago'],
        for (var i = 0; i < n + 39; i++) [at(c.ingresos, i), at(c.gastos, i), at(c.metodos, i)],
      ]),
    ];
  }

  Future<void> _sheetIdsSiFaltan(String id) async {
    if (_sheetIds.containsKey(hojaMov)) return;
    final s = await _api.spreadsheets.get(id, $fields: 'sheets.properties');
    for (final h in s.sheets ?? <Sheet>[]) {
      _sheetIds[h.properties!.title!] = h.properties!.sheetId!;
    }
  }

  // ---------------------------------------------------------------- lectura

  Future<String> titulo(String id) async {
    final s = await _api.spreadsheets.get(id, $fields: 'properties.title');
    return s.properties?.title ?? '';
  }

  /// Filas de Movimientos (desde la fila 2). Fechas como número de serie.
  Future<List<List<Object?>>> leerMovimientos(String id) async {
    final v = await _api.spreadsheets.values.get(
      id,
      _r(hojaMov, 'A2:K'),
      valueRenderOption: 'UNFORMATTED_VALUE',
      dateTimeRenderOption: 'SERIAL_NUMBER',
    );
    return v.values ?? const [];
  }

  Future<Catalogos?> leerCatalogos(String id) async {
    final v = await _api.spreadsheets.values.get(id, _r(hojaCat, 'A2:C'), majorDimension: 'COLUMNS');
    final cols = v.values;
    if (cols == null || cols.isEmpty) return null;
    List<String> col(int i) => i < cols.length
        ? cols[i].map((e) => (e ?? '').toString().trim()).where((e) => e.isNotEmpty).toList()
        : <String>[];
    final c = Catalogos(ingresos: col(0), gastos: col(1), metodos: col(2));
    final d = Catalogos.porDefecto();
    if (c.ingresos.isEmpty) c.ingresos = d.ingresos;
    if (c.gastos.isEmpty) c.gastos = d.gastos;
    if (c.metodos.isEmpty) c.metodos = d.metodos;
    return c;
  }

  // ---------------------------------------------------------------- escritura

  Future<void> escribirCatalogos(String id, Catalogos c) async {
    await _api.spreadsheets.values.batchUpdate(
      BatchUpdateValuesRequest(valueInputOption: 'RAW', data: _rangosCatalogos(c)),
      id,
    );
  }

  /// Número de fila (1-based) de cada ID en la columna A.
  Future<Map<String, int>> mapaFilas(String id) async {
    final v = await _api.spreadsheets.values.get(id, _r(hojaMov, 'A:A'));
    final m = <String, int>{};
    final filas = v.values ?? const [];
    for (var i = 1; i < filas.length; i++) {
      final f = filas[i];
      if (f.isNotEmpty && (f.first ?? '').toString().isNotEmpty) m[f.first.toString()] = i + 1;
    }
    return m;
  }

  Future<void> agregar(String id, List<Movimiento> movs) async {
    if (movs.isEmpty) return;
    await _api.spreadsheets.values.append(
      ValueRange(values: [for (final m in movs) m.toRow()]),
      id,
      _r(hojaMov, 'A1:K1'),
      valueInputOption: 'USER_ENTERED',
      // INSERT_ROWS copia el estilo del encabezado y recorre las fórmulas.
      insertDataOption: 'OVERWRITE',
    );
  }

  Future<void> actualizar(String id, Map<int, Movimiento> porFila) async {
    if (porFila.isEmpty) return;
    await _api.spreadsheets.values.batchUpdate(
      BatchUpdateValuesRequest(valueInputOption: 'USER_ENTERED', data: [
        for (final e in porFila.entries)
          ValueRange(range: _r(hojaMov, 'A${e.key}:K${e.key}'), values: [e.value.toRow()]),
      ]),
      id,
    );
  }

  Future<void> escribirIds(String id, Map<int, String> idsPorFila) async {
    if (idsPorFila.isEmpty) return;
    await _api.spreadsheets.values.batchUpdate(
      BatchUpdateValuesRequest(valueInputOption: 'RAW', data: [
        for (final e in idsPorFila.entries)
          ValueRange(range: _r(hojaMov, 'A${e.key}'), values: [[e.value]]),
      ]),
      id,
    );
  }

  Future<void> borrarFilas(String id, Iterable<int> filas) async {
    final orden = filas.toSet().toList()..sort((a, b) => b.compareTo(a));
    if (orden.isEmpty) return;
    await _sheetIdsSiFaltan(id);
    final sheetId = _sheetIds[hojaMov]!;
    await _api.spreadsheets.batchUpdate(
      BatchUpdateSpreadsheetRequest(requests: [
        for (final f in orden)
          Request(deleteDimension: DeleteDimensionRequest(
            range: DimensionRange(sheetId: sheetId, dimension: 'ROWS', startIndex: f - 1, endIndex: f),
          )),
      ]),
      id,
    );
  }
}
