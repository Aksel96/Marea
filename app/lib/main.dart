import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'screens/bienvenida.dart';
import 'screens/elegir_hoja.dart';
import 'screens/shell.dart';
import 'state/agenda_store.dart';
import 'state/apariencia_store.dart';
import 'state/caja_store.dart';
import 'state/finanzas_store.dart';
import 'state/inventario_store.dart';
import 'state/surtir_store.dart';
import 'state/tickets_store.dart';
import 'theme.dart';
import 'widgets/marca.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_MX');
  final apariencia = AparienciaStore();
  await apariencia.cargar();
  final store = FinanzasStore();
  final surtir = SurtirStore(store);
  final inventario = InventarioStore(store, surtir);
  final agenda = AgendaStore(store);
  final tickets = TicketsStore(store);
  final caja = CajaStore(store);
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: apariencia),
        ChangeNotifierProvider.value(value: store),
        ChangeNotifierProvider.value(value: surtir),
        ChangeNotifierProvider.value(value: inventario),
        ChangeNotifierProvider.value(value: agenda),
        ChangeNotifierProvider.value(value: tickets),
        ChangeNotifierProvider.value(value: caja),
      ],
      child: const MareaApp(),
    ),
  );
  await Future.wait([
    store.cargar(),
    surtir.cargar(),
    inventario.cargar(),
    agenda.cargar(),
    tickets.cargar(),
    caja.cargar(),
  ]);
  await tickets.limpiar();
}

class MareaApp extends StatelessWidget {
  const MareaApp({super.key});
  @override
  Widget build(BuildContext context) {
    context.watch<AparienciaStore>();
    return MaterialApp(
      title: '${AppConfig.appName} · Finanzas',
      debugShowCheckedModeBanner: false,
      theme: Marea.tema(),
      themeAnimationDuration: Duration.zero,
      locale: const Locale('es', 'MX'),
      supportedLocales: const [Locale('es', 'MX'), Locale('es'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      home: const _Raiz(),
    );
  }
}

class _Raiz extends StatelessWidget {
  const _Raiz();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<FinanzasStore>();
    if (!s.cargado) {
      return const Scaffold(body: Center(child: OlaLogo(size: 64)));
    }
    final aviso = s.aviso;
    if (aviso != null) {
      s.aviso = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(aviso), duration: const Duration(seconds: 6)),
        );
      });
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: s.hojasParaElegir != null
          ? const ElegirHojaPage()
          : s.modo == ModoDatos.ninguno
          ? const BienvenidaPage()
          : const Shell(),
    );
  }
}
