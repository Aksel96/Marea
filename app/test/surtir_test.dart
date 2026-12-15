import 'package:flutter_test/flutter_test.dart';
import 'package:marea_finanzas/models/movimiento.dart';
import 'package:marea_finanzas/models/surtido.dart';
import 'package:marea_finanzas/screens/surtir.dart';
import 'package:marea_finanzas/state/finanzas_store.dart';
import 'package:marea_finanzas/state/surtir_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<(FinanzasStore, SurtirStore)> _stores() async {
  SharedPreferences.setMockInitialValues({});
  final f = FinanzasStore();
  final s = SurtirStore(f);
  await f.cargar();
  await f.empezarLocal(nombre: 'Tienda');
  await s.cargar();
  return (f, s);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Lleva la cuenta de lo que queda y registra el gasto al terminar', () async {
    final (f, s) = await _stores();
    await s.empezar(2000);
    await s.agregarCompra(concepto: 'Refrescos', monto: 850, cantidad: '5 cajas', proveedor: 'Central');
    await s.agregarCompra(concepto: 'Bolsas', monto: 120.5);
    expect(s.actual!.gastado, 970.5);
    expect(s.actual!.restante, 1029.5);
    expect(s.actual!.excedido, isFalse);

    final mov = await s.terminar(metodo: 'Efectivo');
    expect(s.actual, isNull);
    expect(s.historial, hasLength(1));
    expect(mov, isNotNull);
    expect(mov!.tipo, TipoMov.gasto);
    expect(mov.monto, 970.5);
    expect(mov.categoria, 'Insumos y mercancía');
    expect(mov.notas, contains('Refrescos (5 cajas) · Central'));
    expect(f.movimientos.single.id, mov.id);
    expect(s.historial.single.movimientoId, mov.id);
  });

  test('Avisa cuando te pasas y se puede terminar sin registrar gasto', () async {
    final (f, s) = await _stores();
    await s.empezar(500);
    await s.agregarCompra(concepto: 'Harina', monto: 650);
    expect(s.actual!.excedido, isTrue);
    expect(s.actual!.restante, -150);
    final mov = await s.terminar(registrarGasto: false);
    expect(mov, isNull);
    expect(f.movimientos, isEmpty);
  });

  test('Quitar y deshacer una compra', () async {
    final (_, s) = await _stores();
    await s.empezar(1000);
    await s.agregarCompra(concepto: 'A', monto: 100);
    await s.agregarCompra(concepto: 'B', monto: 200);
    final r = await s.quitarCompra(s.actual!.compras.last.id);
    expect(s.actual!.gastado, 200);
    await s.restaurarCompra(r!.$1, r.$2);
    expect(s.actual!.gastado, 300);
    expect(s.actual!.compras.map((c) => c.concepto), ['B', 'A']);
  });

  test('El surtido en curso sobrevive a cerrar la app', () async {
    final (f, s) = await _stores();
    await s.empezar(800);
    await s.agregarCompra(concepto: 'Leche', monto: 300);
    final otra = SurtirStore(f);
    await otra.cargar();
    expect(otra.actual!.inicial, 800);
    expect(otra.actual!.restante, 500);
  });

  test('Surtido se convierte a JSON y de regreso', () {
    final s = Surtido(id: 'x', inicial: 100, compras: [CompraSurtido(id: 'c', concepto: 'Pan', monto: 40)]);
    final r = Surtido.fromJson(s.toJson());
    expect(r.restante, 60);
    expect(r.activo, isTrue);
  });

  testWidgets('Pantalla: empezar, anotar compra y ver lo que queda', (t) async {
    final (f, s) = await _stores();
    await t.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider.value(value: f), ChangeNotifierProvider.value(value: s)],
      child: const MaterialApp(home: Scaffold(body: SurtirPage())),
    ));
    await t.enterText(find.byType(TextField).first, '1500');
    await t.tap(find.byKey(const Key('empezar-surtido')));
    await t.pumpAndSettle();
    expect(find.text('Te queda'), findsOneWidget);

    await t.tap(find.byKey(const Key('agregar-compra')));
    await t.pumpAndSettle();
    await t.enterText(find.descendant(of: find.byKey(const Key('monto-compra')), matching: find.byType(TextField)), '400');
    await t.enterText(find.byKey(const Key('concepto-compra')), 'Galletas');
    await t.tap(find.byKey(const Key('guardar-compra')));
    await t.pumpAndSettle();

    expect(s.actual!.restante, 1100);
    expect(find.text('Galletas'), findsOneWidget);
  });
}
