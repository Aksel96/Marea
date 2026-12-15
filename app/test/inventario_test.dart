import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:marea_finanzas/models/movimiento.dart';
import 'package:marea_finanzas/models/producto.dart';
import 'package:marea_finanzas/screens/inventario.dart';
import 'package:marea_finanzas/services/fotos/almacen.dart';
import 'package:marea_finanzas/services/fotos/almacen_web.dart' as web;
import 'package:marea_finanzas/state/finanzas_store.dart';
import 'package:marea_finanzas/state/inventario_store.dart';
import 'package:marea_finanzas/state/surtir_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<(FinanzasStore, SurtirStore, InventarioStore, FotoAlmacenMemoria)> _stores() async {
  SharedPreferences.setMockInitialValues({});
  final f = FinanzasStore();
  final s = SurtirStore(f);
  final fotos = FotoAlmacenMemoria();
  final i = InventarioStore(f, s, fotos: fotos);
  await f.cargar();
  await f.empezarLocal(nombre: 'Boutique');
  await s.cargar();
  await i.cargar();
  return (f, s, i, fotos);
}

class _SinEspacio extends FotoAlmacenMemoria {
  @override
  Future<void> guardar(String id, Uint8List bytes) async => throw StateError('QuotaExceeded');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Las fotos del navegador se guardan, leen y borran', () async {
    SharedPreferences.setMockInitialValues({});
    final a = web.crear();
    await a.guardar('x', Uint8List.fromList([9, 8, 7]));
    expect(await web.crear().leer('x'), [9, 8, 7]);
    await a.borrar('x');
    expect(await a.leer('x'), isNull);
  });

  test('Si la foto no cabe, el producto se guarda de todos modos', () async {
    final (f, s, _, _) = await _stores();
    final inv = InventarioStore(f, s, fotos: _SinEspacio());
    final p = await inv.crear(
        nombre: 'Bolsa', precioVenta: 10, cantidad: 1, costoUnitario: 5, foto: Uint8List.fromList([1]));
    expect(inv.fotoFallo, isTrue);
    expect(p.tieneFoto, isFalse);
    expect(inv.productos, hasLength(1));
  });

  test('Alta con foto, compra como gasto, y guarda cuándo y a cuánto se compró', () async {
    final (f, _, inv, fotos) = await _stores();
    final p = await inv.crear(
      nombre: 'Blusa de manta',
      codigo: '7501234567890',
      talla: 'M',
      precioVenta: 350,
      cantidad: 10,
      costoUnitario: 180,
      fechaCompra: DateTime(2026, 12, 1),
      proveedor: 'Tepito',
      foto: Uint8List.fromList([1, 2, 3]),
      destino: DestinoCompra.gasto,
      metodoPago: 'Efectivo',
    );
    expect(p.existencia, 10);
    expect(p.costoActual, 180);
    expect(p.ultimaCompra, DateTime(2026, 12, 1));
    expect(p.gananciaUnitaria, 170);
    expect(p.tieneFoto, isTrue);
    expect(fotos.fotos[p.id], isNotNull);
    final gasto = f.movimientos.single;
    expect(gasto.tipo, TipoMov.gasto);
    expect(gasto.monto, 1800);
    expect(gasto.contraparte, 'Tepito');
    expect(inv.porCodigo(' 7501234567890 ')!.id, p.id);
  });

  test('Vender baja existencia y registra el ingreso; cancelar lo deshace', () async {
    final (f, _, inv, _) = await _stores();
    final p = await inv.crear(
        nombre: 'Tenis', precioVenta: 900, cantidad: 3, costoUnitario: 500, destino: DestinoCompra.ninguno);
    expect(f.movimientos, isEmpty);
    final m = await inv.vender(p, cantidad: 2, precioUnitario: 850, metodoPago: 'Transferencia');
    expect(p.existencia, 1);
    expect(m!.tipo, TipoMov.ingreso);
    expect(m.monto, 1700);
    expect(m.categoria, 'Ventas de productos');
    expect(f.movimientos.single.id, m.id);
    await inv.cancelarVenta(p, p.ventas.single);
    expect(p.existencia, 3);
    expect(f.movimientos, isEmpty);
  });

  test('En Modo surtir, la compra se anota en el surtido en curso', () async {
    final (f, s, inv, _) = await _stores();
    await s.empezar(3000);
    await inv.crear(
        nombre: 'Aretes', precioVenta: 80, cantidad: 12, costoUnitario: 30, destino: DestinoCompra.surtido);
    expect(s.actual!.gastado, 360);
    expect(s.actual!.compras.single.concepto, contains('Aretes'));
    expect(f.movimientos, isEmpty); // el gasto se registra al terminar el surtido
  });

  test('Resurtir con otro costo: costo actual, promedio y totales', () async {
    final (_, _, inv, _) = await _stores();
    final p = await inv.crear(
        nombre: 'Gorra', precioVenta: 200, cantidad: 10, costoUnitario: 100,
        fechaCompra: DateTime(2026, 11, 1));
    await inv.agregarPiezas(p, cantidad: 10, costoUnitario: 120, fecha: DateTime(2026, 12, 1));
    expect(p.costoActual, 120);
    expect(p.costoPromedio, 110);
    final r = inv.resumen();
    expect(r.piezas, 20);
    expect(r.valorCosto, 2200);
    expect(r.valorVenta, 4000);
    expect(r.gananciaPotencial, 1800);
  });

  test('Se guarda y se vuelve a cargar', () async {
    final (f, s, inv, _) = await _stores();
    await inv.crear(nombre: 'Falda', codigo: '123', precioVenta: 250, cantidad: 4, costoUnitario: 90);
    final otra = InventarioStore(f, s, fotos: FotoAlmacenMemoria());
    await otra.cargar();
    expect(otra.porCodigo('123')!.existencia, 4);
    expect(Producto.fromJson(otra.productos.single.toJson()).costoActual, 90);
  });

  testWidgets('Pantalla: agregar un producto y verlo en la lista', (t) async {
    final (f, s, inv, _) = await _stores();
    t.view.physicalSize = const Size(1200, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: f),
        ChangeNotifierProvider.value(value: s),
        ChangeNotifierProvider.value(value: inv),
      ],
      child: const MaterialApp(home: Scaffold(body: InventarioPage())),
    ));
    expect(find.text('Tu inventario está vacío'), findsOneWidget);
    await t.tap(find.byKey(const Key('agregar-producto')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('nombre-producto')), 'Vestido rojo');
    await t.enterText(find.byKey(const Key('codigo-producto')), '750000');
    await t.enterText(find.byKey(const Key('precio-producto')), '600');
    await t.enterText(find.byKey(const Key('cantidad-producto')), '5');
    await t.enterText(find.byKey(const Key('costo-producto')), '350');
    await t.pump();
    expect(find.textContaining('Ganas \$250.00'), findsOneWidget);
    await t.tap(find.byKey(const Key('guardar-producto')));
    await t.pumpAndSettle();
    expect(find.text('Vestido rojo'), findsOneWidget);
    expect(inv.productos.single.existencia, 5);
    expect(f.movimientos.single.monto, 1750);
  });
}
