import 'package:flutter_test/flutter_test.dart';
import 'package:marea_finanzas/models/movimiento.dart';

void main() {
  test('Convierte una fila de Google Sheets en movimiento', () {
    final m = Movimiento.fromRow(
      ['', 46000, 'Gasto', 'Harina', 'Insumos y mercancía', 'Abarrotes', 'Efectivo', 'Pendiente', 350.5, '', ''],
      idSiFalta: 'nuevo123',
    )!;
    expect(m.id, 'nuevo123');
    expect(m.tipo, TipoMov.gasto);
    expect(m.pendiente, isTrue);
    expect(m.monto, 350.5);
    expect(m.fecha, DateTime(2025, 12, 9));
    expect(m.toRow()[7], 'Pendiente');
  });

  test('Acepta fechas escritas como texto dd/mm/aaaa', () {
    final m = Movimiento.fromRow(['a1', '05/03/2026', 'Ingreso', 'Venta', 'Servicios', '', '', 'Cobrado', '1,200'],
        idSiFalta: 'x')!;
    expect(m.fecha, DateTime(2026, 3, 5));
    expect(m.monto, 1200);
    expect(m.estado, 'Cobrado');
  });

  test('El texto que empieza con = no se vuelve fórmula', () {
    final m = Movimiento(id: 'mv-1', fecha: DateTime(2026), tipo: TipoMov.ingreso,
        concepto: '=SUMA(A1)', categoria: 'Ventas', monto: 1);
    expect(m.toRow()[3], "'=SUMA(A1)");
  });

  test('Ignora renglones vacíos', () {
    expect(Movimiento.fromRow(['', '', '', ''], idSiFalta: 'x'), isNull);
  });
}
