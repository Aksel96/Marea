import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:marea_finanzas/models/movimiento.dart';
import 'package:marea_finanzas/state/finanzas_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hoja_falsa.dart';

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
