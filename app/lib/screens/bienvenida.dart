import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../state/finanzas_store.dart';
import '../theme.dart';
import '../widgets/marca.dart';
import '../widgets/respaldo.dart';
import 'conectar.dart';

class BienvenidaPage extends StatefulWidget {
  const BienvenidaPage({super.key});
  @override
  State<BienvenidaPage> createState() => _BienvenidaPageState();
}

class _BienvenidaPageState extends State<BienvenidaPage> {
  final _nombre = TextEditingController();

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<FinanzasStore>();
    final ancho = MediaQuery.sizeOf(context).width;
    final panel = _Panel(nombre: _nombre, store: s);
    if (ancho >= 980) {
      return Scaffold(
        body: Row(children: [
          const Expanded(flex: 5, child: _Presentacion()),
          Expanded(
            flex: 4,
            child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: panel)),
          ),
        ]),
      );
    }
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(children: [
          const _Presentacion(compacta: true),
          Padding(padding: const EdgeInsets.all(20), child: panel),
        ]),
      ),
    );
  }
}

class _Presentacion extends StatelessWidget {
  const _Presentacion({this.compacta = false});
  final bool compacta;
  @override
  Widget build(BuildContext context) {
    final puntos = [
      (Icons.touch_app_rounded, 'Registra una venta o un gasto en segundos, sin fórmulas.'),
      (Icons.insights_rounded, 'Ve cuánto entró, cuánto salió y cuánto te quedó.'),
      (Icons.table_chart_rounded, 'Todo se guarda en tu Google Sheets en tiempo real.'),
    ];
    return Container(
      width: double.infinity,
      constraints: compacta ? null : const BoxConstraints.expand(),
      padding: EdgeInsets.fromLTRB(28, compacta ? 56 : 64, 28, compacta ? 36 : 64),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Marea.profundo, Marea.profundo2]),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(0)),
      ),
      child: Column(
        mainAxisAlignment: compacta ? MainAxisAlignment.start : MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Marca(claro: true, size: 38),
          SizedBox(height: compacta ? 28 : 48),
          Text('Los números de tu negocio,\nclaros y en tu bolsillo.',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: compacta ? 28 : 40,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.5)),
          const SizedBox(height: 14),
          Text(AppConfig.appTagline,
              style: TextStyle(color: Marea.turquesa, fontSize: compacta ? 15 : 18, fontWeight: FontWeight.w600)),
          SizedBox(height: compacta ? 22 : 36),
          for (final (i, t) in puntos)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(12)),
                  child: Icon(i, color: Marea.turquesa, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(t, style: TextStyle(color: Colors.white.withValues(alpha: .9), height: 1.4))),
              ]),
            ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.nombre, required this.store});
  final TextEditingController nombre;
  final FinanzasStore store;
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Empecemos', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Text('Sólo necesitamos el nombre de tu negocio.', style: TextStyle(color: Marea.gris)),
        const SizedBox(height: 18),
        TextField(
          controller: nombre,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nombre de tu negocio',
            hintText: 'Ej. Café Aroma, Uñas Bella…',
            prefixIcon: Icon(Icons.storefront_rounded),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: () => mostrarConectar(context, nombre: nombre.text),
          icon: const Icon(Icons.table_chart_rounded),
          label: const Text('Conectar con Google Sheets'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => store.empezarLocal(nombre: nombre.text),
          icon: const Icon(Icons.phone_iphone_rounded),
          label: const Text('Empezar sólo en este dispositivo'),
        ),
        const SizedBox(height: 6),
        TextButton.icon(
          onPressed: () => store.empezarLocal(nombre: 'Café Aroma (demo)', demo: true),
          icon: const Icon(Icons.play_circle_outline_rounded),
          label: const Text('Ver un ejemplo con datos ficticios'),
        ),
        TextButton.icon(
          onPressed: () => restaurarRespaldo(context),
          icon: const Icon(Icons.settings_backup_restore_rounded),
          label: const Text('Tengo un archivo de respaldo'),
        ),
        const SizedBox(height: 18),
        const Text(
          'Puedes conectar Google Sheets después desde Ajustes. ${AppConfig.avisoAlcance}',
          style: TextStyle(color: Marea.gris, fontSize: 11.5, height: 1.45),
        ),
      ]);
}
