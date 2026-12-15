import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:marea_finanzas/models/producto.dart';
import 'package:marea_finanzas/services/fotos/almacen.dart';
import 'package:marea_finanzas/state/finanzas_store.dart';
import 'package:marea_finanzas/state/inventario_store.dart';
import 'package:marea_finanzas/state/surtir_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'hoja_falsa.dart';

/// Un teléfono con su propio almacenamiento, conectado a [hoja].
Future<(FinanzasStore, InventarioStore)> _equipo(HojaFalsa hoja) async {
  SharedPreferences.setMockInitialValues({});
  final f = FinanzasStore();
  final i = InventarioStore(f, SurtirStore(f), fotos: FotoAlmacenMemoria());
  await f.cargar();
  await i.cargar();
  await f.conectarParaPruebas(MockClient(hoja.manejar), 'hoja123');
  return (f, i);
}

Future<Producto> _blusa(InventarioStore inv) => inv.crear(
    nombre: 'Blusa',
    codigo: '0075012345',
    talla: '28',
    precioVenta: 350,
    cantidad: 10,
    costoUnitario: 180.5,
    fechaCompra: DateTime(2026, 12, 1, 10, 9, 37),
    proveedor: 'Central');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HojaFalsa hoja;
  List<List<Object?>> prods() => hoja.hojas['Inventario']!;
  List<List<Object?>> ops() => hoja.hojas['Compras y ventas']!;
  setUp(() => hoja = HojaFalsa());

  test('Crea las pestañas, respalda y un teléfono nuevo recupera todo', () async {
    final (f, inv) = await _equipo(hoja);
    final p = await _blusa(inv);
    await inv.vender(p, cantidad: 2, precioUnitario: 340);
    await f.sincronizar();
    expect(f.estado, EstadoSync.alDia);
    expect(prods()[0].first, 'ID');
    expect(prods()[1].sublist(1, 10), ['Blusa', '0075012345', '', '28', '', 350.0, 180.5, 8, 2]);
    expect(ops(), hasLength(3));

    final (f2, inv2) = await _equipo(hoja);
    await f2.sincronizar();
    final q = inv2.porCodigo('0075012345')!;
    expect(q.existencia, 8);
    expect(q.talla, '28');
    expect(q.costoActual, 180.5);
    expect(q.ultimaCompra, DateTime(2026, 12, 1, 10, 9));
    expect(q.lotes.single.proveedor, 'Central');
    expect(q.ventas.single.movimientoId, p.ventas.single.movimientoId);
  });

  test('Sin cambios no escribe nada', () async {
    final (f, inv) = await _equipo(hoja);
    await _blusa(inv);
    await f.sincronizar();
    final antes = hoja.llamadas;
    await f.sincronizar();
    expect(hoja.llamadas - antes, 3); // movimientos, catálogos e inventario: sólo lecturas
  });

  test('Dos equipos venden a la vez y no se pierde ninguna venta', () async {
    final (f1, i1) = await _equipo(hoja);
    final p1 = await _blusa(i1);
    await f1.sincronizar();
    final (f2, i2) = await _equipo(hoja);
    await f2.sincronizar();
    final p2 = i2.productos.single;
    await i1.vender(p1, cantidad: 1, precioUnitario: 350);
    await i2.vender(p2, cantidad: 3, precioUnitario: 300);
    await f1.sincronizar();
    await f2.sincronizar();
    await f1.sincronizar();
    expect(p1.existencia, 6);
    expect(p2.existencia, 6);
    expect(prods()[1][8], 6);
  });

  test('Bajas: cancelar venta y eliminar producto llegan al otro equipo', () async {
    final (f1, i1) = await _equipo(hoja);
    final p1 = await _blusa(i1);
    final otro = await i1.crear(nombre: 'Gorra', precioVenta: 90, cantidad: 1, costoUnitario: 40);
    await i1.vender(p1, cantidad: 1, precioUnitario: 350);
    await f1.sincronizar();
    final (f2, i2) = await _equipo(hoja);
    await f2.sincronizar();

    await i1.cancelarVenta(p1, p1.ventas.single);
    await i1.eliminar(otro);
    await f1.sincronizar();
    expect(prods(), hasLength(2));
    expect(ops(), hasLength(2));
    await f2.sincronizar();
    expect(i2.productos.single.nombre, 'Blusa');
    expect(i2.productos.single.existencia, 10);
  });

  test('Un precio corregido en la hoja llega a la app', () async {
    final (f, inv) = await _equipo(hoja);
    final p = await _blusa(inv);
    await f.sincronizar();
    prods()[1][6] = 399;
    await f.sincronizar();
    expect(p.precioVenta, 399);
    prods()[1][6] = ''; // a medio editar: se conserva lo de la app
    await f.sincronizar();
    expect(p.precioVenta, 399);
    expect(prods()[1][6], 399);
  });

  test('Si vacían o borran las pestañas, se vuelven a llenar', () async {
    final (f, inv) = await _equipo(hoja);
    await _blusa(inv);
    await f.sincronizar();
    prods().clear();
    ops().clear();
    await f.sincronizar();
    expect(inv.productos.single.existencia, 10);
    expect(prods(), hasLength(2));
    expect(ops(), hasLength(2));

    for (final t in ['Inventario', 'Compras y ventas']) {
      hoja.hojas.remove(t);
      hoja.ids.remove(t);
    }
    await f.sincronizar();
    expect(f.estado, EstadoSync.error);
    await f.sincronizar();
    expect(f.estado, EstadoSync.alDia);
    expect(inv.productos.single.existencia, 10);
    expect(ops(), hasLength(2));
  });

  test('Con columnas movidas avisa y no toca el inventario', () async {
    final (f, inv) = await _equipo(hoja);
    final p = await _blusa(inv);
    await f.sincronizar();
    for (final r in prods()) {
      r.insert(1, 'x');
    }
    await f.sincronizar();
    expect(f.estado, EstadoSync.error);
    expect(f.error, contains('columnas'));
    expect(p.nombre, 'Blusa');
  });

  test('Sin conexión espera y se envía después, aunque se cierre la app', () async {
    final (f, inv) = await _equipo(hoja);
    final p = await _blusa(inv);
    await f.sincronizar();
    await f.conectarParaPruebas(MockClient((_) async => throw http.ClientException('sin red')), 'hoja123');
    await inv.vender(p, cantidad: 4, precioUnitario: 350);
    await f.sincronizar();
    expect(f.estado, EstadoSync.sinConexion);

    // Arranque sin iniciar sesión de Google (no existe en las pruebas).
    await (await SharedPreferences.getInstance()).setString('modo', 'local');
    final f2 = FinanzasStore();
    await f2.cargar();
    final i2 = InventarioStore(f2, SurtirStore(f2), fotos: FotoAlmacenMemoria());
    await i2.cargar();
    await f2.conectarParaPruebas(MockClient(hoja.manejar), 'hoja123');
    await f2.sincronizar();
    expect(i2.productos.single.existencia, 6);
    expect(prods()[1][8], 6);
  });

  test('Borrar todo en el equipo no borra el respaldo', () async {
    final (f, inv) = await _equipo(hoja);
    await _blusa(inv);
    await f.sincronizar();
    f.modo = ModoDatos.ninguno; // lo que deja “Borrar todo”, sin cerrar sesión de Google
    f.notifyListeners();
    expect(inv.productos, isEmpty);
    await f.conectarParaPruebas(MockClient(hoja.manejar), 'hoja123');
    await f.sincronizar();
    expect(inv.productos.single.existencia, 10);
    expect(prods(), hasLength(2));
  });
}
