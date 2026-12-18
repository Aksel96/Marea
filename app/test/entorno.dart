import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marea_finanzas/models/agenda.dart';
import 'package:marea_finanzas/models/movimiento.dart';
import 'package:marea_finanzas/services/avisos/notificador.dart';
import 'package:marea_finanzas/services/fotos/almacen.dart';
import 'package:marea_finanzas/services/respaldo.dart';
import 'package:marea_finanzas/state/agenda_store.dart';
import 'package:marea_finanzas/state/apariencia_store.dart';
import 'package:marea_finanzas/state/caja_store.dart';
import 'package:marea_finanzas/state/finanzas_store.dart';
import 'package:marea_finanzas/state/inventario_store.dart';
import 'package:marea_finanzas/state/surtir_store.dart';
import 'package:marea_finanzas/state/tickets_store.dart';
import 'package:marea_finanzas/utils/repeticion.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Todas las piezas de la app, con almacenes en memoria y un reloj fijo.
class Entorno {
  late final f = FinanzasStore();
  late final s = SurtirStore(f);
  late final i = InventarioStore(f, s, fotos: FotoAlmacenMemoria());
  late final avisos = NotificadorFalso();
  late final a = AgendaStore(f, notificador: avisos, reloj: () => ahora);
  late final fotosTickets = FotoAlmacenMemoria();
  late final t = TicketsStore(f, fotos: fotosTickets);
  late final caja = CajaStore(f, reloj: () => ahora);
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
    await Future.wait([s.cargar(), i.cargar(), a.cargar(), t.cargar(), caja.cargar()]);
  }

  ServicioRespaldo get respaldo => ServicioRespaldo(f, s, i, a, t, caja: caja);

  Widget app(Widget hijo) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: AparienciaStore()),
          ChangeNotifierProvider.value(value: f),
          ChangeNotifierProvider.value(value: s),
          ChangeNotifierProvider.value(value: i),
          ChangeNotifierProvider.value(value: a),
          ChangeNotifierProvider.value(value: t),
          ChangeNotifierProvider.value(value: caja),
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


/// La letra de pruebas es mucho más ancha que una real: con ella no se puede
/// saber si algo cabe en la pantalla. Se usa Roboto, que viene con Flutter.
Future<void> cargarLetra() async {
  final carpeta = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final letra = FontLoader('Roboto');
  // En Linux importan las mayúsculas del nombre: se comparan sin ellas.
  final archivos = Directory(carpeta).listSync().whereType<File>();
  for (final v in ['regular', 'medium', 'bold']) {
    final f = archivos.firstWhere((f) => f.path.toLowerCase().endsWith('roboto-$v.ttf'));
    letra.addFont(f.readAsBytes().then((b) => ByteData.sublistView(b)));
  }
  await letra.load();
}

void telefono(WidgetTester t, [Size s = const Size(360, 760)]) {
  t.view.physicalSize = s;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}
