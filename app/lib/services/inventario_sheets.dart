import 'package:googleapis/sheets/v4.dart';
import 'package:http/http.dart' as http;

import '../models/movimiento.dart';
import '../models/producto.dart';

typedef Fila = List<Object?>;

/// Una pestaña de la hoja: encabezados y qué columnas son datos (las demás se
/// calculan y sólo sirven para leer la hoja con comodidad).
class Pestana {
  const Pestana(this.titulo, this.encabezados, this.datos, this.ultimaCol);
  final String titulo;
  final List<String> encabezados;
  final List<int> datos;
  final String ultimaCol;
}

/// Conversión entre productos y renglones de la hoja.
class FilasInventario {
  static const productos = Pestana(
    'Inventario',
    [
      'ID', 'Producto', 'Código', 'Tipo', 'Talla', 'Color', 'Precio ofertado', 'Último costo',
      'Existencia', 'Vendidas', 'Última compra', 'Proveedor', 'Notas', 'Creado',
    ],
    [0, 1, 2, 3, 4, 5, 6, 12],
    'N',
  );
  static const operaciones = Pestana(
    'Compras y ventas',
    [
      'ID', 'ID producto', 'Fecha', 'Tipo', 'Producto', 'Piezas', 'Precio c/u', 'Total',
      'Proveedor', 'ID movimiento',
    ],
    [0, 1, 2, 3, 5, 6, 8, 9],
    'J',
  );

  static Fila deProducto(Producto p) {
    final lotes = [...p.lotes]..sort((a, b) => b.fecha.compareTo(a.fecha));
    return [
      p.id, p.nombre, p.codigo, p.categoria, p.talla, p.color, p.precioVenta,
      lotes.isEmpty ? '' : p.costoActual,
      p.existencia, p.vendidos,
      lotes.isEmpty ? '' : serie(p.ultimaCompra!),
      lotes.isEmpty ? '' : lotes.first.proveedor,
      p.notas, serie(p.creado),
    ];
  }

  static Fila deLote(Producto p, LoteCompra l) => [
        l.id, p.id, serie(l.fecha), 'Compra', p.nombre, l.cantidad, l.costoUnitario, l.total,
        l.proveedor, l.movimientoId ?? '',
      ];

  static Fila deVenta(Producto p, VentaProducto v) => [
        v.id, p.id, serie(v.fecha), 'Venta', p.nombre, v.cantidad, v.precioUnitario, v.total,
        '', v.movimientoId ?? '',
      ];

  /// null si el renglón está incompleto (por ejemplo, a medio editar).
  static Producto? aProducto(Fila r) {
    final precio = Movimiento.parseNum(_en(r, 6));
    if (texto(r, 0).isEmpty || texto(r, 1).isEmpty || precio == null || precio < 0) return null;
    return Producto(
      id: texto(r, 0),
      nombre: texto(r, 1),
      codigo: texto(r, 2),
      categoria: texto(r, 3),
      talla: texto(r, 4),
      color: texto(r, 5),
      precioVenta: precio,
      notas: texto(r, 12),
      creado: fecha(_en(r, 13)),
    );
  }

  static ({String producto, LoteCompra? lote, VentaProducto? venta})? aOperacion(Fila r) {
    final f = fecha(_en(r, 2));
    final n = Movimiento.parseNum(_en(r, 5));
    final precio = Movimiento.parseNum(_en(r, 6));
    final tipo = texto(r, 3).toLowerCase();
    if (texto(r, 0).isEmpty || texto(r, 1).isEmpty || f == null) return null;
    if (n == null || n < 1 || n != n.roundToDouble() || precio == null || precio < 0) return null;
    final mov = texto(r, 9).isEmpty ? null : texto(r, 9);
    if (tipo.startsWith('c')) {
      return (
        producto: texto(r, 1),
        venta: null,
        lote: LoteCompra(
            id: texto(r, 0), fecha: f, cantidad: n.toInt(), costoUnitario: precio,
            proveedor: texto(r, 8), movimientoId: mov),
      );
    }
    if (tipo.startsWith('v')) {
      return (
        producto: texto(r, 1),
        lote: null,
        venta: VentaProducto(
            id: texto(r, 0), fecha: f, cantidad: n.toInt(), precioUnitario: precio, movimientoId: mov),
      );
    }
    return null;
  }

  static Object? _en(Fila r, int i) => i < r.length ? r[i] : null;

  static String texto(Fila r, int i) {
    final v = _en(r, i);
    // Un código escrito a mano puede llegar como número: 7501.0 → "7501".
    if (v is double && v == v.roundToDouble() && v.abs() < 1e15) return v.toInt().toString();
    return (v ?? '').toString().trim();
  }

  /// Fecha y hora (al minuto) como número de serie de Sheets.
  static double serie(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(1899, 12, 30)).inDays +
      (d.hour * 60 + d.minute) / 1440;

  static DateTime? fecha(Object? v) {
    if (v is! num) return Movimiento.parseFecha(v);
    final minutos = (v * 1440).round();
    return DateTime(1899, 12, 30 + minutos ~/ 1440, 0, minutos % 1440);
  }

  static String _canon(Object? v) => v is num ? v.toStringAsFixed(6) : (v ?? '').toString();

  /// Huella de los datos (sin columnas calculadas) para saber si algo cambió.
  static String huella(Pestana t, Fila r) => [for (final i in t.datos) _canon(_en(r, i))].join('\u001f');

  /// true si el renglón se ve exactamente igual en la hoja.
  static bool iguales(Pestana t, Fila a, Fila b) {
    for (var i = 0; i < t.encabezados.length; i++) {
      if (_canon(_en(a, i)) != _canon(_en(b, i))) return false;
    }
    return true;
  }
}

/// Mezcla de tres vías por ID: lo local, lo de la hoja y [base], que es lo que
/// ambos tenían en la última sincronización. Así se distingue "lo borré aquí"
/// de "lo agregaron allá". Si cambió en los dos lados, gana lo local.
Map<String, Fila> mezclar(
  Pestana t, {
  required Map<String, Fila> local,
  required Map<String, Fila> hoja,
  required Map<String, String> base,
  Set<String> invalidos = const {},
}) {
  final r = <String, Fila>{};
  for (final id in {...local.keys, ...hoja.keys}) {
    final l = local[id], h = hoja[id], b = base[id];
    final hl = l == null ? null : FilasInventario.huella(t, l);
    final hh = h == null ? null : FilasInventario.huella(t, h);
    if (l != null && h != null) {
      r[id] = hl != hh && hl == b ? h : l;
    } else if (l != null) {
      if (hl != b || invalidos.contains(id)) r[id] = l;
    } else if (hh != b) {
      r[id] = h!;
    }
  }
  return r;
}

/// Cambios por hacer en una pestaña.
class CambiosPestana {
  final Map<int, Fila> actualizar = {}; // fila de la hoja (1 = encabezado) → valores
  final List<Fila> agregar = [];
  final List<int> borrar = [];
  bool get vacio => actualizar.isEmpty && agregar.isEmpty && borrar.isEmpty;
}

/// Lectura y escritura de las pestañas del inventario.
class InventarioSheets {
  InventarioSheets(http.Client client) : _api = SheetsApi(client);
  final SheetsApi _api;
  final Map<String, int> _ids = {};
  bool _listo = false;

  static const pestanas = [FilasInventario.productos, FilasInventario.operaciones];

  static String _r(Pestana t, String rango) => "'${t.titulo}'!$rango";

  /// Crea las pestañas que falten, con encabezado y formato en un solo paso.
  Future<void> _asegurar(String id) async {
    if (_listo) return;
    final s = await _api.spreadsheets.get(id, $fields: 'sheets.properties');
    _ids
      ..clear()
      ..addAll({for (final h in s.sheets ?? <Sheet>[]) h.properties!.title!: h.properties!.sheetId!});
    final faltan = [for (final t in pestanas) if (!_ids.containsKey(t.titulo)) t];
    if (faltan.isNotEmpty) {
      var nuevo = _ids.values.fold(1000, (a, b) => a > b ? a : b);
      final reqs = <Request>[];
      for (final t in faltan) {
        _ids[t.titulo] = ++nuevo;
        reqs.addAll(_crear(t, nuevo));
      }
      await _api.spreadsheets.batchUpdate(BatchUpdateSpreadsheetRequest(requests: reqs), id);
    }
    _listo = true;
  }

  static List<Request> _crear(Pestana t, int sheetId) {
    Request formato(int c0, int c1, String tipo, [String? patron]) => Request(
          repeatCell: RepeatCellRequest(
            range: GridRange(sheetId: sheetId, startRowIndex: 1, startColumnIndex: c0, endColumnIndex: c1),
            cell: CellData(userEnteredFormat: CellFormat(numberFormat: NumberFormat(type: tipo, pattern: patron))),
            fields: 'userEnteredFormat.numberFormat',
          ),
        );
    const pesos = r'"$"#,##0.00';
    return [
      Request(
        addSheet: AddSheetRequest(
          properties: SheetProperties(
              title: t.titulo, sheetId: sheetId, gridProperties: GridProperties(frozenRowCount: 1)),
        ),
      ),
      Request(
        updateCells: UpdateCellsRequest(
          start: GridCoordinate(sheetId: sheetId, rowIndex: 0, columnIndex: 0),
          rows: [
            RowData(values: [
              for (final e in t.encabezados)
                CellData(
                  userEnteredValue: ExtendedValue(stringValue: e),
                  userEnteredFormat: CellFormat(
                    backgroundColor: Color(red: 0x17 / 255, green: 0x3B / 255, blue: 0x38 / 255),
                    textFormat: TextFormat(bold: true, foregroundColor: Color(red: 1, green: 1, blue: 1)),
                  ),
                ),
            ]),
          ],
          fields: 'userEnteredValue,userEnteredFormat(backgroundColor,textFormat)',
        ),
      ),
      if (t == FilasInventario.productos) ...[
        formato(2, 6, 'TEXT'), // códigos y tallas conservan sus ceros
        formato(6, 8, 'CURRENCY', pesos),
        formato(10, 11, 'DATE', 'dd/mm/yyyy'),
        formato(13, 14, 'DATE', 'dd/mm/yyyy'),
      ] else ...[
        formato(2, 3, 'DATE', 'dd/mm/yyyy'),
        formato(6, 8, 'CURRENCY', pesos),
      ],
    ];
  }

  /// Renglones de ambas pestañas, desde la fila 2. Las fechas son números.
  Future<List<List<Fila>>> leer(String id) async {
    await _asegurar(id);
    final BatchGetValuesResponse v;
    try {
      v = await _api.spreadsheets.values.batchGet(
        id,
        ranges: [for (final t in pestanas) _r(t, 'A1:${t.ultimaCol}')],
        valueRenderOption: 'UNFORMATTED_VALUE',
        dateTimeRenderOption: 'SERIAL_NUMBER',
      );
    } on DetailedApiRequestError {
      _listo = false; // quizá borraron una pestaña: se revisa en la próxima vuelta
      rethrow;
    }
    final r = <List<Fila>>[];
    for (var k = 0; k < pestanas.length; k++) {
      final t = pestanas[k];
      final filas = v.valueRanges?[k].values ?? const <List<Object?>>[];
      final enc = filas.isEmpty ? const <Object?>[] : filas.first;
      if (enc.every((e) => (e ?? '').toString().trim().isEmpty)) {
        await _api.spreadsheets.values.batchUpdate(
          BatchUpdateValuesRequest(valueInputOption: 'RAW', data: [
            ValueRange(range: _r(t, 'A1:${t.ultimaCol}1'), values: [t.encabezados]),
          ]),
          id,
        );
      } else {
        for (var i = 0; i < t.encabezados.length; i++) {
          if (FilasInventario.texto(enc, i) != t.encabezados[i]) {
            // Con columnas movidas leeríamos datos equivocados: mejor no tocar nada.
            throw FormatException('Cambiaron las columnas de la pestaña “${t.titulo}”. '
                'Déjalas como estaban para seguir respaldando el inventario.');
          }
        }
      }
      r.add(filas.skip(1).toList());
    }
    return r;
  }

  /// Aplica los cambios (en el orden de [pestanas]). Se borra antes de agregar
  /// para que los números de fila leídos sigan siendo válidos.
  Future<void> escribir(String id, List<CambiosPestana> cambios) async {
    final datos = <ValueRange>[];
    final bajas = <Request>[];
    for (var k = 0; k < pestanas.length; k++) {
      final t = pestanas[k];
      for (final e in cambios[k].actualizar.entries) {
        datos.add(ValueRange(range: _r(t, 'A${e.key}:${t.ultimaCol}${e.key}'), values: [e.value]));
      }
      for (final f in [...cambios[k].borrar]..sort((a, b) => b.compareTo(a))) {
        bajas.add(Request(
          deleteDimension: DeleteDimensionRequest(
            range: DimensionRange(sheetId: _ids[t.titulo], dimension: 'ROWS', startIndex: f - 1, endIndex: f),
          ),
        ));
      }
    }
    if (datos.isNotEmpty) {
      await _api.spreadsheets.values
          .batchUpdate(BatchUpdateValuesRequest(valueInputOption: 'RAW', data: datos), id);
    }
    if (bajas.isNotEmpty) {
      await _api.spreadsheets.batchUpdate(BatchUpdateSpreadsheetRequest(requests: bajas), id);
    }
    for (var k = 0; k < pestanas.length; k++) {
      if (cambios[k].agregar.isEmpty) continue;
      final t = pestanas[k];
      await _api.spreadsheets.values.append(
        ValueRange(values: cambios[k].agregar),
        id,
        _r(t, 'A1:${t.ultimaCol}1'),
        valueInputOption: 'RAW',
        insertDataOption: 'INSERT_ROWS',
      );
    }
  }
}
