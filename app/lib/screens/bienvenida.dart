import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../state/finanzas_store.dart';
import '../theme.dart';
import '../widgets/apariencia.dart';
import '../widgets/marca.dart';
import '../widgets/respaldo.dart';
import 'conectar.dart';

/// Primer arranque: un carrusel que va pasando de ajuste en ajuste.
/// Bienvenida → nombre → colores → claro u oscuro → cómo guardar los datos.
class BienvenidaPage extends StatefulWidget {
  const BienvenidaPage({super.key});
  @override
  State<BienvenidaPage> createState() => _BienvenidaPageState();
}

class _BienvenidaPageState extends State<BienvenidaPage> {
  final _nombre = TextEditingController();
  final _pagina = PageController();
  int _i = 0;
  static const _total = 5;

  @override
  void dispose() {
    _nombre.dispose();
    _pagina.dispose();
    super.dispose();
  }

  void _ir(int n) {
    FocusScope.of(context).unfocus();
    _pagina.animateToPage(
      n,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<FinanzasStore>();
    final ultima = _i == _total - 1;
    final reducir = MediaQuery.disableAnimationsOf(context);
    final pasos = <Widget>[
      const _PasoBienvenida(),
      _Paso(
        icono: Icons.storefront_rounded,
        titulo: '¿Cómo se llama tu negocio?',
        texto: 'Aparecerá en tu pantalla de inicio. Lo puedes cambiar cuando quieras.',
        hijo: TextField(
          controller: _nombre,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => _ir(2),
          decoration: const InputDecoration(
            labelText: 'Nombre de tu negocio',
            hintText: 'Ej. Café Aroma, Uñas Bella…',
            prefixIcon: Icon(Icons.storefront_rounded),
          ),
        ),
      ),
      const _Paso(
        icono: Icons.palette_rounded,
        titulo: 'Elige tus colores',
        texto: 'Toca una para verla al instante. Podrás cambiarla en Ajustes.',
        hijo: SelectorPaleta(),
      ),
      const _Paso(
        icono: Icons.contrast_rounded,
        titulo: '¿Claro u oscuro?',
        texto: 'El oscuro cansa menos la vista de noche. “Automático” sigue a tu teléfono.',
        hijo: SelectorModo(),
      ),
      _Paso(
        icono: Icons.cloud_sync_rounded,
        titulo: '¿Dónde guardamos tus números?',
        texto: 'Con Google Sheets los ves también en la computadora. Puedes conectarlo después.',
        hijo: _OpcionesDatos(nombre: _nombre, store: s),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(
                children: [
                  if (_i > 0)
                    const Marca(size: 28)
                  else
                    const SizedBox(height: 28),
                  const Spacer(),
                  if (!ultima)
                    TextButton(
                      key: const Key('omitir'),
                      onPressed: () => _ir(_total - 1),
                      child: const Text('Omitir'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pagina,
                onPageChanged: (v) => setState(() => _i = v),
                children: [
                  for (final p in pasos)
                    Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: p,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 18),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 96,
                        child: _i == 0
                            ? null
                            : TextButton.icon(
                                key: const Key('atras'),
                                onPressed: () => _ir(_i - 1),
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  size: 18,
                                ),
                                label: const Text('Atrás'),
                              ),
                      ),
                      Expanded(
                        child: Semantics(
                          label: 'Paso ${_i + 1} de $_total',
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var k = 0; k < _total; k++)
                                AnimatedContainer(
                                  duration: reducir
                                      ? Duration.zero
                                      : const Duration(milliseconds: 220),
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  width: k == _i ? 22 : 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: k == _i ? Marea.marca : Marea.linea,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 120,
                        child: ultima
                            ? null
                            : FilledButton(
                                key: const Key('siguiente'),
                                onPressed: () => _ir(_i + 1),
                                child: Text(_i == 0 ? 'Empezar' : 'Siguiente'),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Paso extends StatelessWidget {
  const _Paso({
    required this.icono,
    required this.titulo,
    required this.texto,
    required this.hijo,
  });
  final IconData icono;
  final String titulo, texto;
  final Widget hijo;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Marea.agua,
            borderRadius: BorderRadius.circular(16 * Marea.paleta.redondez),
          ),
          child: Icon(icono, color: Marea.marca, size: 28),
        ),
      ),
      const SizedBox(height: 16),
      Text(
        titulo,
        style: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Text(texto, style: TextStyle(color: Marea.gris, height: 1.45)),
      const SizedBox(height: 22),
      hijo,
    ],
  );
}

class _PasoBienvenida extends StatelessWidget {
  const _PasoBienvenida();
  @override
  Widget build(BuildContext context) {
    final puntos = [
      (
        Icons.touch_app_rounded,
        'Registra una venta o un gasto en segundos, sin fórmulas.',
      ),
      (
        Icons.insights_rounded,
        'Ve cuánto entró, cuánto salió y cuánto te quedó.',
      ),
      (Icons.palette_rounded, 'Ponla a tu gusto: colores, claro u oscuro.'),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Marea.profundo, Marea.profundo2],
        ),
        borderRadius: BorderRadius.circular(28 * Marea.paleta.redondez),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Marca(claro: true, size: 38),
          const SizedBox(height: 28),
          const Text(
            'Los números de tu negocio,\nclaros y en tu bolsillo.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 28,
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: -.5,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppConfig.appTagline,
            style: TextStyle(
              color: Marea.claro.withValues(alpha: .92),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 24),
          for (final (i, t) in puntos)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(i, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      t,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .92),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _OpcionesDatos extends StatelessWidget {
  const _OpcionesDatos({required this.nombre, required this.store});
  final TextEditingController nombre;
  final FinanzasStore store;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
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
        onPressed: () =>
            store.empezarLocal(nombre: 'Café Aroma (demo)', demo: true),
        icon: const Icon(Icons.play_circle_outline_rounded),
        label: const Text('Ver un ejemplo con datos ficticios'),
      ),
      TextButton.icon(
        onPressed: () => restaurarRespaldo(context),
        icon: const Icon(Icons.settings_backup_restore_rounded),
        label: const Text('Tengo un archivo de respaldo'),
      ),
      const SizedBox(height: 14),
      Text(
        'Puedes conectar Google Sheets después desde Ajustes. ${AppConfig.avisoAlcance}',
        style: TextStyle(color: Marea.gris, fontSize: 12.5, height: 1.45),
      ),
    ],
  );
}
