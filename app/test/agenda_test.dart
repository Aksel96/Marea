import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marea_finanzas/models/agenda.dart';
import 'package:marea_finanzas/models/carrito.dart';
import 'package:marea_finanzas/models/movimiento.dart';
import 'package:marea_finanzas/models/producto.dart';
import 'package:marea_finanzas/screens/cobros.dart';
import 'package:marea_finanzas/screens/editor.dart';
import 'package:marea_finanzas/screens/notas.dart';
import 'package:marea_finanzas/screens/shell.dart';
import 'package:marea_finanzas/screens/venta_rapida.dart';
import 'package:marea_finanzas/services/avisos/notificador.dart';
import 'package:marea_finanzas/services/avisos/plan.dart';
import 'package:marea_finanzas/services/fotos/almacen.dart';
import 'package:marea_finanzas/services/respaldo.dart';
import 'package:marea_finanzas/state/agenda_store.dart';
import 'package:marea_finanzas/state/finanzas_store.dart';
import 'package:marea_finanzas/state/inventario_store.dart';
import 'package:marea_finanzas/state/surtir_store.dart';
import 'package:marea_finanzas/state/tickets_store.dart';
import 'package:marea_finanzas/utils/cobranza.dart';
import 'package:marea_finanzas/utils/repeticion.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Entorno {
  late final f = FinanzasStore();
  late final s = SurtirStore(f);
  late final i = InventarioStore(f, s, fotos: FotoAlmacenMemoria());
  late final avisos = NotificadorFalso();
  late final a = AgendaStore(f, notificador: avisos, reloj: () => ahora);
  late final fotosTickets = FotoAlmacenMemoria();
  late final t = TicketsStore(f, fotos: fotosTickets);
  DateTime ahora;
  Entorno(this.ahora);

  static Future<Entorno> nuevo({DateTime? ahora, bool iniciar = true}) async {
    SharedPreferences.setMockInitialValues({});
    final e = Entorno(ahora ?? DateTime(2026, 12, 15, 10));
    await e.cargar();
    if (iniciar) await e.f.empezarLocal(nombre: 'Boutique');
    await e.a.revisar();
    return e;
  }

  Future<void> cargar() async {
    await f.cargar();
    await Future.wait([s.cargar(), i.cargar(), a.cargar(), t.cargar()]);
  }

  ServicioRespaldo get respaldo => ServicioRespaldo(f, s, i, a, t);

  Widget app(Widget hijo) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: f),
          ChangeNotifierProvider.value(value: s),
          ChangeNotifierProvider.value(value: i),
          ChangeNotifierProvider.value(value: a),
          ChangeNotifierProvider.value(value: t),
        ],
        child: MaterialApp(home: hijo),
      );
}

GastoFijo renta(DateTime proximo, {Repetir cada = Repetir.mes, bool pagado = false}) => GastoFijo(
    id: 'gf-1', concepto: 'Renta', categoria: 'Renta', monto: 5000, cada: cada, proximo: proximo, yaPagado: pagado);

Movimiento fiado({String id = 'mv-1', String quien = 'Ana López'}) => Movimiento(
    id: id,
    fecha: DateTime(2026, 12, 1),
    tipo: TipoMov.ingreso,
    concepto: 'Blusa',
    categoria: 'Ventas',
    contraparte: quien,
    pendiente: true,
    monto: 350);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // La letra de pruebas es mucho más ancha que una real: con ella no se puede
  // saber si algo cabe en la pantalla.
  setUpAll(() async {
    final carpeta = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final letra = FontLoader('Roboto');
    // En Linux importan las mayúsculas del nombre: se comparan sin ellas.
    final archivos = Directory(carpeta).listSync().whereType<File>();
    for (final v in ['regular', 'medium', 'bold']) {
      final f = archivos.firstWhere((f) => f.path.toLowerCase().endsWith('roboto-$v.ttf'));
      letra.addFont(f.readAsBytes().then((b) => ByteData.sublistView(b)));
    }
    await letra.load();
  });

  group('Repetición', () {
    test('El 31 de cada mes se ajusta a meses cortos y no se pierde', () {
      var f = DateTime(2027, 1, 31);
      final r = <DateTime>[];
      for (var i = 0; i < 3; i++) {
        f = siguienteFecha(f, Repetir.mes, dia: 31);
        r.add(f);
      }
      expect(r, [DateTime(2027, 2, 28), DateTime(2027, 3, 31), DateTime(2027, 4, 30)]);
    });

    test('La quincena es el 15 y el último del mes', () {
      expect(siguienteFecha(DateTime(2026, 12, 3), Repetir.quincena), DateTime(2026, 12, 15));
      expect(siguienteFecha(DateTime(2026, 12, 15), Repetir.quincena), DateTime(2026, 12, 31));
      expect(siguienteFecha(DateTime(2026, 12, 31), Repetir.quincena), DateTime(2027, 1, 15));
      expect(siguienteFecha(DateTime(2027, 2, 15), Repetir.quincena), DateTime(2027, 2, 28));
    });

    test('Conserva la hora', () {
      expect(siguienteDespuesDe(DateTime(2026, 12, 1, 9, 30), Repetir.semana, DateTime(2026, 12, 15, 10)),
          DateTime(2026, 12, 22, 9, 30));
    });
  });

  group('Gastos fijos', () {
    test('Registra lo atrasado una sola vez y avanza la fecha', () async {
      final e = await Entorno.nuevo();
      await e.a.guardarFijo(renta(DateTime(2026, 10, 5)));
      expect(e.f.movimientos.map((m) => m.fecha), [DateTime(2026, 12, 5), DateTime(2026, 11, 5), DateTime(2026, 10, 5)]);
      expect(e.f.movimientos.every((m) => m.pendiente && m.tipo == TipoMov.gasto), isTrue);
      expect(e.a.fijos.single.proximo, DateTime(2027, 1, 5));
      await e.a.revisar();
      expect(e.f.movimientos, hasLength(3));
    });

    test('Si borras el movimiento no vuelve a aparecer', () async {
      final e = await Entorno.nuevo();
      await e.a.guardarFijo(renta(DateTime(2026, 12, 15), pagado: true));
      expect(e.f.movimientos.single.pendiente, isFalse);
      await e.f.eliminar(e.f.movimientos.single.id);
      await e.a.revisar();
      expect(e.f.movimientos, isEmpty);
    });

    test('En pausa no registra, y al reanudar no cobra lo que pasó', () async {
      final e = await Entorno.nuevo();
      await e.a.guardarFijo(renta(DateTime(2027, 1, 5)));
      await e.a.pausarFijo(e.a.fijos.single, false);
      e.ahora = DateTime(2027, 3, 10);
      await e.a.revisar();
      expect(e.f.movimientos, isEmpty);
      await e.a.pausarFijo(e.a.fijos.single, true);
      expect(e.f.movimientos, isEmpty);
      expect(e.a.fijos.single.proximo, DateTime(2027, 4, 5));
    });
  });

  group('Avisos', () {
    test('Planea notas, cobros y gastos fijos; ignora lo hecho y lo pagado', () {
      final ahora = DateTime(2026, 12, 15, 10);
      final plan = planearAvisos(
        ahora: ahora,
        notas: [
          Nota(id: 'a', tipo: TipoNota.recordatorio, titulo: 'Luz', recordar: DateTime(2026, 12, 16, 9)),
          Nota(id: 'b', tipo: TipoNota.recordatorio, titulo: 'Hecha', recordar: DateTime(2026, 12, 16), hecha: true),
          Nota(id: 'c', tipo: TipoNota.recordatorio, titulo: 'Pasada', recordar: DateTime(2026, 12, 1)),
          Nota(
              id: 'd',
              tipo: TipoNota.recordatorio,
              titulo: 'Semanal',
              recordar: DateTime(2026, 12, 1, 8),
              repetir: Repetir.semana),
        ],
        fijos: [renta(DateTime(2027, 1, 5))],
        movimientos: [fiado(), fiado(id: 'mv-2').copyWith(pendiente: false)],
        cobros: {'mv-1': DateTime(2026, 12, 20, 9), 'mv-2': DateTime(2026, 12, 20, 9)},
        ajustes: AjustesAvisos()..diario = true,
        ultimoRespaldo: ahora,
      );
      final t = [for (final a in plan) a.titulo];
      expect(t, containsAll(['Luz', 'Semanal', 'Cobrar a Ana López', 'Mañana toca: Renta', 'Hoy toca: Renta',
        '¿Cómo te fue hoy?', 'Respalda tu negocio']));
      expect(t, isNot(contains('Hecha')));
      expect(t, isNot(contains('Pasada')));
      expect(t.where((x) => x.startsWith('Cobrar')), hasLength(1));
      expect(plan.firstWhere((a) => a.titulo == 'Semanal').cuando, DateTime(2026, 12, 22, 8));
      expect(plan.every((a) => a.cuando.isAfter(ahora)), isTrue);
    });

    test('Al cobrar se cancela el aviso; sin cambios no se reprograma', () async {
      final e = await Entorno.nuevo();
      await e.f.guardarMovimiento(fiado());
      await e.a.recordarCobro('mv-1', DateTime(2026, 12, 20, 9));
      expect(e.avisos.ultimo.any((a) => a.titulo.startsWith('Cobrar')), isTrue);
      final veces = e.avisos.veces;
      await e.a.revisar();
      expect(e.avisos.veces, veces);
      await e.f.liquidar(e.f.movimientos.single);
      await pumpEventQueue();
      expect(e.avisos.ultimo.any((a) => a.titulo.startsWith('Cobrar')), isFalse);
      expect(e.f.movimientos.single.pendiente, isFalse);
    });

    test('Un recordatorio repetido pasa a la siguiente fecha al marcarlo', () async {
      final e = await Entorno.nuevo();
      final n = Nota(
          id: 'n', tipo: TipoNota.recordatorio, titulo: 'x', recordar: DateTime(2026, 12, 15, 9), repetir: Repetir.dia);
      await e.a.guardarNota(n);
      expect(e.a.notasDeHoy, hasLength(1));
      await e.a.marcar(n, true);
      expect(n.hecha, isFalse);
      expect(n.recordar, DateTime(2026, 12, 16, 9));
      expect(e.a.notasDeHoy, isEmpty);
    });
  });

  group('Pedidos', () {
    Nota pedido() =>
        Nota(id: 'p', tipo: TipoNota.pedido, titulo: 'Pastel', cliente: 'Eva', total: 800, anticipo: 300);

    test('Entregado y pagado: una venta por el total', () async {
      final e = await Entorno.nuevo();
      await e.a.entregar(pedido(), registrar: true);
      expect(e.f.movimientos.single.monto, 800);
    });

    test('Me deben el resto: anticipo cobrado y resto pendiente', () async {
      final e = await Entorno.nuevo();
      await e.a.entregar(pedido(), registrar: true, debe: true);
      final p = e.f.movimientos.firstWhere((m) => m.pendiente);
      final c = e.f.movimientos.firstWhere((m) => !m.pendiente);
      expect((c.monto, p.monto), (300, 500));
    });

    test('Si el anticipo ya estaba registrado no se duplica', () async {
      final e = await Entorno.nuevo();
      await e.a.entregar(pedido(), registrar: true, anticipoRegistrado: true);
      expect(e.f.movimientos.single.monto, 500);
    });
  });

  group('Respaldo', () {
    Future<(Entorno, Uint8List)> lleno() async {
      final e = await Entorno.nuevo();
      final p = await e.i.crear(
          nombre: 'Falda', codigo: '123', precioVenta: 250, cantidad: 4, costoUnitario: 90, foto: Uint8List.fromList([7]));
      await e.i.vender(p, cantidad: 1, precioUnitario: 250);
      await e.f.guardarMovimiento(fiado(id: 'a/b'));
      await e.t.poner('a/b', Uint8List.fromList([1, 2]));
      await e.a.guardarNota(Nota(id: 'n1', tipo: TipoNota.nota, texto: 'Hola'));
      await e.a.guardarFijo(renta(DateTime(2026, 12, 5)));
      await e.a.guardarTelefono('Ana López', '5512345678');
      await e.s.empezar(1000);
      return (e, await e.respaldo.crear());
    }

    test('En un teléfono nuevo lo recupera todo, con fotos', () async {
      final (_, bytes) = await lleno();
      final e = await Entorno.nuevo(iniciar: false);
      final n = await e.respaldo.restaurar(Respaldo.leer(bytes));
      expect(n.movimientos, 3);
      expect(n.fotosPerdidas, 0);
      expect(e.f.modo, ModoDatos.local);
      expect(e.f.negocio, 'Boutique');
      expect(e.f.movimientos, hasLength(3)); // la renta no se registra otra vez
      final p = e.i.porCodigo('123')!;
      expect(p.existencia, 3);
      expect(await e.i.foto(p.id), [7]);
      expect(await e.t.leer('a/b'), [1, 2]);
      expect(e.a.notas.single.texto, 'Hola');
      expect(e.a.telefono('ana lópez'), '5512345678');
      expect(e.s.actual!.inicial, 1000);
      // Y sigue ahí al volver a abrir.
      final otra = Entorno(e.ahora);
      await otra.cargar();
      expect(otra.f.movimientos, hasLength(3));
      expect(otra.a.fijos.single.proximo, DateTime(2027, 1, 5));
    });

    test('Restaurar dos veces no duplica ni pisa cambios', () async {
      final (e, bytes) = await lleno();
      await e.f.guardarMovimiento(e.f.movimientos.firstWhere((m) => m.id == 'a/b').copyWith(monto: 999));
      final n = await e.respaldo.restaurar(Respaldo.leer(bytes));
      expect((n.movimientos, n.productos, n.notas), (0, 0, 0));
      expect(e.f.movimientos.firstWhere((m) => m.id == 'a/b').monto, 999);
      expect(e.i.productos, hasLength(1));
    });

    test('Rechaza archivos ajenos, dañados o peligrosos', () async {
      Uint8List j(Object o) => utf8.encode(jsonEncode(o));
      expect(() => Respaldo.leer(utf8.encode('hola')), throwsFormatException);
      expect(() => Respaldo.leer(j({'app': 'otra'})), throwsFormatException);
      expect(() => Respaldo.leer(j({'app': 'marea', 'version': 1})), throwsFormatException);
      final (_, bytes) = await lleno();
      final m = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      ((m['productos'] as List).first as Map)['id'] = '../../x';
      expect(() => Respaldo.leer(j(m)), throwsFormatException);
    });
  });

  test('Borrar todo limpia agenda, tickets y avisos', () async {
    final e = await Entorno.nuevo();
    await e.f.guardarMovimiento(fiado());
    await e.t.poner('mv-1', Uint8List.fromList([1]));
    await e.a.guardarNota(
        Nota(id: 'n', tipo: TipoNota.recordatorio, titulo: 'x', recordar: DateTime(2026, 12, 20)));
    expect(e.avisos.ultimo, isNotEmpty);
    await e.f.borrarTodo();
    await pumpEventQueue();
    expect(e.a.notas, isEmpty);
    expect(e.avisos.ultimo, isEmpty);
    expect(e.fotosTickets.fotos, isEmpty);
  });

  test('La foto de un movimiento borrado se conserva 30 días', () async {
    final e = await Entorno.nuevo();
    await e.f.guardarMovimiento(fiado());
    await e.t.poner('mv-1', Uint8List.fromList([1]));
    final m = await e.f.eliminar('mv-1');
    await e.t.limpiar();
    expect(await e.t.leer('mv-1'), [1]);
    await e.f.guardarMovimiento(m!);
    await e.t.limpiar();
    await e.f.eliminar('mv-1');
    final p = await SharedPreferences.getInstance();
    await p.setString('tickets', jsonEncode({'mv-1': '2020-01-01T00:00:00'}));
    await e.t.cargar();
    await e.t.limpiar();
    expect(e.t.tiene('mv-1'), isFalse);
  });

  test('WhatsApp: números y mensaje', () {
    expect(telefonoWhatsApp('55 1234 5678'), '525512345678');
    expect(telefonoWhatsApp('+52 1 55 1234 5678'), '525512345678');
    expect(telefonoWhatsApp('+1 (415) 555-0100'), '14155550100');
    expect(telefonoWhatsApp('12345'), isNull);
    final u = enlaceWhatsApp('5512345678', mensajeCobro(fiado(), 'Café & Té'));
    expect(u.path, '/525512345678');
    expect(u.queryParameters['text'], allOf(contains('Hola Ana,'), contains('Café & Té'), contains(r'$350.00')));
  });

  test('El escáner no cuenta de más mientras ve el mismo código', () {
    final f = FiltroLecturas();
    final t = DateTime(2026);
    DateTime ms(int n) => t.add(Duration(milliseconds: n));
    expect(f.acepta('A', t), isTrue);
    expect(f.acepta('A', ms(1000)), isFalse);
    expect(f.acepta('A', ms(2000)), isFalse); // nunca dejó de verse
    expect(f.acepta('B', ms(2100)), isTrue);
    expect(f.acepta('B', ms(4000)), isTrue); // se quitó y se volvió a poner
  });

  test('Carrito: junta el mismo producto y avisa si rebasa', () {
    final p = Producto(id: 'p', nombre: 'Gorra', precioVenta: 200, lotes: [
      LoteCompra(id: 'l', fecha: DateTime(2026), cantidad: 1, costoUnitario: 100)
    ]);
    final c = Carrito()..agregar(p);
    expect(c.lineas.single.rebasa, isFalse);
    c
      ..agregar(p)
      ..suelto('', 50);
    expect(c.lineas, hasLength(2));
    expect((c.total, c.piezas), (450, 3));
    expect(c.lineas.last.rebasa, isTrue);
  });

  void telefono(WidgetTester t, [Size s = const Size(360, 760)]) {
    t.view.physicalSize = s;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('Venta rápida: teclear código, sumar y cobrar', (t) async {
    telefono(t);
    final e = await Entorno.nuevo();
    final p = await e.i.crear(nombre: 'Gorra', codigo: '750123', precioVenta: 200, cantidad: 5, costoUnitario: 100);
    await t.pumpWidget(e.app(const VentaRapidaPage(conCamara: false)));
    for (var i = 0; i < 2; i++) {
      await t.enterText(find.byKey(const Key('buscar-venta')), '750123');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
    }
    await t.tap(find.byKey(const Key('otro-articulo')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('precio-suelto')), '50');
    await t.tap(find.byKey(const Key('agregar-suelto')));
    await t.pumpAndSettle();
    expect(find.textContaining(r'Cobrar $450.00 · 3 piezas'), findsOneWidget);
    await t.tap(find.byKey(const Key('cobrar')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('recibido')), '500');
    await t.pump();
    expect(find.text(r'$50.00'), findsWidgets);
    await t.ensureVisible(find.byKey(const Key('confirmar-cobro')));
    await t.tap(find.byKey(const Key('confirmar-cobro')));
    await t.pumpAndSettle();
    expect(p.existencia, 3);
    expect(e.f.movimientos.map((m) => m.monto), unorderedEquals([400, 50]));
    expect(e.f.movimientos.every((m) => m.metodo == 'Efectivo'), isTrue);
    expect(find.text('Empieza a escanear'), findsOneWidget);
  });

  testWidgets('Notas: crear un pedido y entregarlo fiado', (t) async {
    telefono(t);
    final e = await Entorno.nuevo();
    await t.pumpWidget(e.app(const Scaffold(body: NotasPage())));
    await t.tap(find.byKey(const Key('nueva-pedido')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('titulo-nota')), 'Pastel de fresa');
    await t.enterText(find.byKey(const Key('cliente-nota')), 'Eva');
    await t.enterText(find.byKey(const Key('total-nota')), '800');
    await t.enterText(find.byKey(const Key('anticipo-nota')), '900');
    await t.tap(find.byKey(const Key('guardar')));
    await t.pumpAndSettle();
    expect(find.text('El anticipo no puede ser mayor que el total'), findsOneWidget);
    await t.enterText(find.byKey(const Key('anticipo-nota')), '300');
    await t.tap(find.byKey(const Key('guardar')));
    await t.pumpAndSettle();
    expect(find.text('Pastel de fresa'), findsOneWidget);
    await t.tap(find.byKey(Key('terminar-${e.a.notas.single.id}')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pedido-deben')));
    await t.pumpAndSettle();
    expect(e.f.pendientesTotales().cobrar, 500);
    expect(e.a.notas.single.hecha, isTrue);
  });

  testWidgets('Cobros: se ve la deuda y se marca pagada', (t) async {
    telefono(t);
    final e = await Entorno.nuevo();
    await e.f.guardarMovimiento(fiado());
    await t.pumpWidget(e.app(const CobrosPage()));
    expect(find.text('Ana López'), findsOneWidget);
    await t.tap(find.byKey(const Key('whatsapp-mv-1')));
    await t.pumpAndSettle();
    expect(find.textContaining('Hola Ana'), findsOneWidget);
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('liquidar-mv-1')));
    await t.pumpAndSettle();
    expect(find.text('Nadie te debe'), findsOneWidget);
  });

  testWidgets('Editor: muestra el ticket guardado', (t) async {
    telefono(t);
    final e = await Entorno.nuevo();
    final m = fiado();
    await e.f.guardarMovimiento(m);
    final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
    await e.t.poner('mv-1', png);
    await t.pumpWidget(e.app(Scaffold(body: EditorMovimiento(existente: m, tipoInicial: m.tipo))));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('ticket')), 300, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('ticket')), findsOneWidget);
  });

  for (final ancho in [320.0, 360.0, 1200.0]) {
    testWidgets('Todas las pestañas caben a $ancho px', (t) async {
      telefono(t, Size(ancho, 900));
      final e = await Entorno.nuevo(ahora: DateTime.now());
      await e.f.guardarMovimiento(fiado());
      await e.a.guardarNota(Nota(id: 'n', tipo: TipoNota.pedido, titulo: 'Pastel', entrega: DateTime.now()));
      await t.pumpWidget(e.app(const Shell()));
      await t.pumpAndSettle();
      expect(find.byTooltip('Avisos: 1 por atender'), findsOneWidget);
      for (final d in ['Movimientos', 'Inventario', 'Surtir', 'Notas', 'Inicio']) {
        await t.tap(find.text(d).hitTestable().last);
        await t.pumpAndSettle();
      }
      await t.tap(ancho < 840 ? find.byKey(const Key('ir-ajustes')) : find.text('Ajustes').hitTestable().first);
      await t.pumpAndSettle();
      expect(find.text('Guardar respaldo'), findsOneWidget);
    });
  }
}
