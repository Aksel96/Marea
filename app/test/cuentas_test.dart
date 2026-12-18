import 'package:flutter_test/flutter_test.dart';
import 'package:marea_finanzas/models/carrito.dart';
import 'package:marea_finanzas/models/movimiento.dart';
import 'package:marea_finanzas/screens/caja.dart';
import 'package:marea_finanzas/screens/clientes.dart';
import 'package:marea_finanzas/screens/cobros.dart';
import 'package:marea_finanzas/screens/comprobante.dart';
import 'package:marea_finanzas/screens/devolucion.dart';
import 'package:marea_finanzas/screens/editor.dart';
import 'package:marea_finanzas/screens/venta_rapida.dart';
import 'package:marea_finanzas/services/respaldo.dart';
import 'package:marea_finanzas/utils/cuentas.dart';
import 'package:material_ui/material_ui.dart';

import 'entorno.dart';

var _n = 0;
Movimiento mov(double monto,
        {String quien = 'Ana López',
        bool pendiente = false,
        bool ingreso = true,
        String metodo = 'Efectivo',
        DateTime? fecha,
        String id = ''}) =>
    Movimiento(
      id: id.isEmpty ? 'mv-t${_n++}' : id,
      fecha: fecha ?? DateTime(2026, 12, 15),
      tipo: ingreso ? TipoMov.ingreso : TipoMov.gasto,
      concepto: ingreso ? 'Blusa' : 'Tela',
      categoria: ingreso ? 'Ventas' : 'Insumos',
      contraparte: quien,
      metodo: metodo,
      pendiente: pendiente,
      monto: monto,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(cargarLetra);

  group('Clientes', () {
    test('Junta al mismo cliente aunque lo escribas distinto', () {
      final c = agruparCuentas([
        mov(300, quien: 'Ana López', fecha: DateTime(2026, 12, 1)),
        mov(200, quien: '  ana   lópez ', pendiente: true, fecha: DateTime(2026, 12, 10)),
        mov(100, quien: 'Proveedora', ingreso: false),
        mov(50, quien: ''),
      ]);
      expect(c.map((x) => x.nombre), ['ana   lópez', 'Proveedora']);
      final ana = c.first;
      expect((ana.vendido, ana.teDebe, ana.ventas), (300, 200, 2));
      expect(ana.ultima, DateTime(2026, 12, 10));
      expect(c.last.esProveedor && !c.last.esCliente, isTrue);
    });
  });

  group('Pagos y abonos', () {
    String Function() ids() {
      var i = 0;
      return () => 'mv-n${i++}';
    }

    test('Un pago parcial salda lo más antiguo y abona al siguiente', () {
      final viejo = mov(300, pendiente: true, fecha: DateTime(2026, 11, 1));
      final nuevo = mov(500, pendiente: true, fecha: DateTime(2026, 12, 1));
      final p = planearPago([viejo, nuevo], 450, fecha: DateTime(2026, 12, 15), metodo: 'Efectivo', nuevoId: ids());
      expect(p.aplicado, 450);
      expect(p.resta, 350);
      final saldado = p.cambios.firstWhere((m) => m.id == viejo.id);
      expect((saldado.pendiente, saldado.monto, saldado.fecha), (false, 300, DateTime(2026, 12, 15)));
      final reducido = p.cambios.firstWhere((m) => m.id == nuevo.id);
      expect((reducido.pendiente, reducido.monto), (true, 350));
      expect(p.nuevos.single.monto, 150);
      expect(p.nuevos.single.pendiente, isFalse);
      expect(p.nuevos.single.concepto, 'Abono: Blusa');
    });

    test('El pago completo de varios pendientes no crea movimientos nuevos', () {
      final p = planearPago([mov(100.10, pendiente: true), mov(200.20, pendiente: true)], 300.30,
          fecha: DateTime(2026, 12, 15), metodo: 'Transferencia', nuevoId: ids());
      expect(p.nuevos, isEmpty);
      expect(p.cambios.every((m) => !m.pendiente && m.metodo == 'Transferencia'), isTrue);
      expect(p.resta, 0);
    });

    test('Registrar un abono y deshacerlo deja todo como estaba', () async {
      final e = await Entorno.nuevo();
      final m = mov(500, pendiente: true, id: 'mv-1');
      await e.f.guardarMovimiento(m);
      final r = await e.f.registrarPago([m], 200, metodo: 'Efectivo');
      expect(e.f.pendientesTotales().cobrar, 300);
      expect(e.f.movimientos, hasLength(2));
      expect(r.plan.nuevos.single.monto, 200);
      await r.deshacer();
      expect(e.f.movimientos.single.monto, 500);
      expect(e.f.movimientos.single.pendiente, isTrue);
    });
  });

  group('Descuentos', () {
    test('Se reparte en proporción y la suma cuadra al centavo', () {
      final r = repartirDescuento([100, 50, 33.33], 10);
      expect(centavos(r.fold(0, (a, b) => a + b)), 173.33);
      expect(r.first, 94.55);
    });

    test('La venta rápida con descuento registra el total rebajado y el folio', () async {
      final e = await Entorno.nuevo();
      final p = await e.i.crear(nombre: 'Gorra', codigo: '1', precioVenta: 200, cantidad: 5, costoUnitario: 100);
      final c = Carrito()
        ..agregar(p)
        ..agregar(p)
        ..suelto('Bolsa', 100);
      final r = await e.i.cobrar(c, metodoPago: 'Efectivo', descuento: 50);
      expect(centavos(r.movimientos.fold(0, (a, m) => a + m.monto)), 450);
      expect(r.movimientos.every((m) => folioDe(m) == r.folio), isTrue);
      expect(p.ventas.single.precioUnitario, 180);
      expect(p.existencia, 3);
    });
  });

  group('Corte de caja', () {
    test('Cuenta sólo el efectivo cobrado o pagado y no lo repite en otro corte', () async {
      final e = await Entorno.nuevo();
      await e.caja.abrir(500);
      await e.f.guardarVarios([
        mov(300),
        mov(100, metodo: 'Tarjeta'),
        mov(80, ingreso: false),
        mov(1000, pendiente: true),
        mov(70, fecha: DateTime(2026, 12, 14)), // de ayer: no es de este turno
      ]);
      final k = e.caja.cuenta(e.caja.abierta!);
      expect((k.entradas, k.salidas, k.esperado), (300, 80, 720));
      final c = await e.caja.cerrar(contado: 700, dejado: 500);
      expect(c!.diferencia, -20);
      expect(e.caja.fondoSugerido, 500);

      // Un segundo turno el mismo día no vuelve a contar lo del primero.
      await e.caja.abrir(500);
      await e.f.guardarMovimiento(mov(40));
      expect(e.caja.cuenta(e.caja.abierta!).esperado, 540);
    });

    test('Viaja en el respaldo', () async {
      final e = await Entorno.nuevo();
      await e.caja.abrir(100);
      await e.caja.cerrar(contado: 100);
      final bytes = await e.respaldo.crear();
      final otro = await Entorno.nuevo();
      await otro.respaldo.restaurar(Respaldo.leer(bytes));
      expect(otro.caja.cerrados, hasLength(1));
    });
  });

  group('Comprobante', () {
    test('El texto lleva artículos, descuento, total y saldo', () {
      final d = DatosComprobante.deVenta(
        negocio: 'Boutique',
        folio: 'V-ABC',
        lineas: [LineaCarrito(nombre: 'Blusa', precio: 200, cantidad: 2)],
        descuento: 40,
        cliente: 'Ana',
        metodo: 'Efectivo',
        saldo: 150,
      );
      final t = d.texto();
      expect(t, contains('*Boutique*'));
      expect(t, contains('Blusa × 2'));
      expect(t, contains(r'Descuento  −$40.00'));
      expect(t, contains(r'*Total: $360.00*'));
      expect(t, contains('Pagado con efectivo'));
      expect(t, contains(r'Saldo pendiente: $150.00'));
    });
  });

  group('Pantallas', () {
    testWidgets('Abono desde la ficha del cliente', (t) async {
      telefono(t, const Size(320, 700));
      final e = await Entorno.nuevo();
      await e.f.guardarVarios([mov(300, pendiente: true), mov(200, pendiente: true), mov(150)]);
      await t.pumpWidget(e.app(FichaPage(clave: claveNombre('Ana López'))));
      await t.pumpAndSettle();
      expect(find.text(r'$500.00'), findsOneWidget);
      await t.tap(find.byKey(const Key('pago-ficha')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('monto-pago')), '350');
      await t.pump();
      expect(find.text('Registrar abono'), findsOneWidget);
      await t.tap(find.byKey(const Key('confirmar-pago')));
      await t.pumpAndSettle();
      expect(find.text(r'Quedan $150.00 pendientes'), findsOneWidget);
      await t.tap(find.byKey(const Key('comprobante-pago')));
      await t.pumpAndSettle();
      expect(find.byType(VistaComprobante), findsOneWidget);
      expect(find.text('Comprobante de pago'), findsOneWidget);
      expect(e.f.pendientesTotales().cobrar, 150);
    });

    testWidgets('Lista de clientes', (t) async {
      telefono(t, const Size(320, 700));
      final e = await Entorno.nuevo();
      await e.f.guardarVarios([mov(300, pendiente: true), mov(100, quien: 'Luis'), mov(90, quien: 'Telas MX', ingreso: false)]);
      await t.pumpWidget(e.app(const ClientesPage()));
      await t.pumpAndSettle();
      expect(find.text(r'Te debe $300.00'), findsOneWidget);
      expect(find.text('Luis'), findsOneWidget);
      expect(find.text('Telas MX'), findsNothing);
      await t.tap(find.text('Proveedores'));
      await t.pumpAndSettle();
      expect(find.text('Telas MX'), findsOneWidget);
    });

    testWidgets('Corte de caja: abrir, contar y ver si falta', (t) async {
      telefono(t, const Size(320, 700));
      final e = await Entorno.nuevo();
      await t.pumpWidget(e.app(const CajaPage()));
      await t.enterText(find.byKey(const Key('fondo-caja')), '200');
      await t.tap(find.byKey(const Key('abrir-caja')));
      await t.pumpAndSettle();
      await e.f.guardarMovimiento(mov(300));
      await t.pumpAndSettle();
      expect(find.text(r'$500.00'), findsOneWidget);
      await t.tap(find.byKey(const Key('hacer-corte')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('contado-caja')), '480');
      await t.pump();
      expect(find.text(r'Faltan $20.00'), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('cerrar-caja')));
      await t.tap(find.byKey(const Key('cerrar-caja')));
      await t.pumpAndSettle();
      await t.tap(find.text('Listo'));
      await t.pumpAndSettle();
      expect(find.text('Cortes anteriores'), findsOneWidget);
      expect(e.caja.abierta, isNull);
    });

    testWidgets('Devolución de una venta pagada regresa piezas y registra el reembolso', (t) async {
      telefono(t);
      final e = await Entorno.nuevo();
      final p = await e.i.crear(nombre: 'Gorra', codigo: '1', precioVenta: 200, cantidad: 5, costoUnitario: 100);
      final m = await e.i.vender(p, cantidad: 2, precioUnitario: 200, metodoPago: 'Efectivo');
      await t.pumpWidget(e.app(Scaffold(body: Builder(
          builder: (c) => TextButton(onPressed: () => abrirDevolucion(c, m!), child: const Text('abrir'))))));
      await t.tap(find.text('abrir'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('piezas-devolucion')), findsOneWidget);
      await t.tap(find.byTooltip('Una menos'));
      await t.pump();
      await t.ensureVisible(find.byKey(const Key('confirmar-devolucion')));
      await t.tap(find.byKey(const Key('confirmar-devolucion')));
      await t.pumpAndSettle();
      expect(p.existencia, 4);
      final reembolso = e.f.movimientos.firstWhere((x) => x.tipo == TipoMov.gasto);
      expect((reembolso.monto, reembolso.categoria), (200, 'Devoluciones'));
      expect(e.f.cat.gastos, contains('Devoluciones'));
      await t.tap(find.text('Deshacer'));
      await t.pumpAndSettle();
      expect(p.existencia, 3);
      expect(e.f.movimientos.where((x) => x.tipo == TipoMov.gasto), isEmpty);
    });

    testWidgets('Devolución de un fiado sólo baja lo que te deben', (t) async {
      telefono(t);
      final e = await Entorno.nuevo();
      final m = mov(500, pendiente: true, id: 'mv-1');
      await e.f.guardarMovimiento(m);
      await t.pumpWidget(e.app(Scaffold(body: Builder(
          builder: (c) => TextButton(onPressed: () => abrirEditor(c, existente: m), child: const Text('abrir'))))));
      await t.tap(find.text('abrir'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mas-editor')));
      await t.pumpAndSettle();
      await t.tap(find.text('Devolución'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('monto-devolucion')), '120');
      await t.tap(find.byKey(const Key('confirmar-devolucion')));
      await t.pumpAndSettle();
      expect(e.f.movimientos.single.monto, 380);
      expect(e.f.movimientos.single.pendiente, isTrue);
    });

    testWidgets('Venta rápida con descuento y comprobante', (t) async {
      telefono(t, const Size(320, 760));
      final e = await Entorno.nuevo();
      await e.i.crear(nombre: 'Gorra', codigo: '750123', precioVenta: 200, cantidad: 5, costoUnitario: 100);
      await t.pumpWidget(e.app(const VentaRapidaPage(conCamara: false)));
      await t.enterText(find.byKey(const Key('buscar-venta')), '750123');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('cobrar')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('agregar-descuento')));
      await t.pumpAndSettle();
      await t.tap(find.text('%'));
      await t.enterText(find.byKey(const Key('descuento')), '10');
      await t.pump();
      expect(find.text(r'$180.00'), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('confirmar-cobro')));
      await t.tap(find.byKey(const Key('confirmar-cobro')));
      await t.pumpAndSettle();
      expect(e.f.movimientos.single.monto, 180);
      expect(find.text('Venta registrada'), findsOneWidget);
      expect(find.text(r'$180.00'), findsOneWidget);
      await t.tap(find.byKey(const Key('comprobante-venta')));
      await t.pumpAndSettle();
      expect(find.text('Comprobante de venta'), findsOneWidget);
      expect(find.text(r'−$20.00'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Empieza a escanear'), findsOneWidget);
    });

    testWidgets('Cobros lleva a la ficha del cliente', (t) async {
      telefono(t);
      final e = await Entorno.nuevo();
      await e.f.guardarMovimiento(mov(350, pendiente: true));
      await t.pumpWidget(e.app(const CobrosPage()));
      await t.tap(find.text('Ana López'));
      await t.pumpAndSettle();
      expect(find.text('Historial'), findsOneWidget);
    });
  });
}
