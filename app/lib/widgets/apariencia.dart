import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../paletas.dart';
import '../state/apariencia_store.dart';
import '../theme.dart';

/// Las tres paletas, cada una con su vista previa en el tema que está activo.
class SelectorPaleta extends StatelessWidget {
  const SelectorPaleta({super.key});

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AparienciaStore>();
    return Column(
      children: [
        for (final p in paletas) ...[
          _TarjetaPaleta(
            paleta: p,
            elegida: p.id == a.paleta.id,
            alElegir: () => a.elegirPaleta(p),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _TarjetaPaleta extends StatelessWidget {
  const _TarjetaPaleta({
    required this.paleta,
    required this.elegida,
    required this.alElegir,
  });
  final PaletaMarea paleta;
  final bool elegida;
  final VoidCallback alElegir;

  @override
  Widget build(BuildContext context) {
    final t = Marea.oscuro ? paleta.oscuro : paleta.claro;
    final r = 18 * paleta.redondez;
    return Semantics(
      button: true,
      selected: elegida,
      label: 'Paleta ${paleta.nombre}. ${paleta.descripcion}',
      child: InkWell(
        key: Key('paleta-${paleta.id}'),
        borderRadius: BorderRadius.circular(r),
        onTap: alElegir,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.espuma,
            borderRadius: BorderRadius.circular(r),
            border: Border.all(
              color: elegida ? Marea.marca : Marea.linea,
              width: elegida ? 2.2 : 1,
            ),
          ),
          child: Row(
            children: [
              _Muestra(t: t, redondez: paleta.redondez),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      paleta.nombre,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: t.tinta,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      paleta.descripcion,
                      style: TextStyle(
                        color: t.gris,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                elegida ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: elegida ? Marea.marca : Marea.gris,
                size: 26,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mini pantalla: tarjeta oscura, botón destacado y un par de fichas.
class _Muestra extends StatelessWidget {
  const _Muestra({required this.t, required this.redondez});
  final Tonos t;
  final double redondez;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 74,
      height: 74,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: t.superficie,
        borderRadius: BorderRadius.circular(12 * redondez),
        border: Border.all(color: t.linea),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: Container(
              decoration: BoxDecoration(
                color: t.profundo,
                borderRadius: BorderRadius.circular(7 * redondez),
              ),
              alignment: Alignment.bottomLeft,
              padding: const EdgeInsets.all(5),
              child: Container(
                width: 18,
                height: 4,
                decoration: BoxDecoration(
                  color: t.claro,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Expanded(
            flex: 3,
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: t.acento,
                      borderRadius: BorderRadius.circular(6 * redondez),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: t.agua,
                      borderRadius: BorderRadius.circular(6 * redondez),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: t.turquesa,
                      borderRadius: BorderRadius.circular(6 * redondez),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Claro, oscuro o el que use el teléfono.
class SelectorModo extends StatelessWidget {
  const SelectorModo({super.key});

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AparienciaStore>();
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<ModoTema>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(
            value: ModoTema.claro,
            icon: Icon(Icons.light_mode_rounded),
            label: Text('Claro'),
          ),
          ButtonSegment(
            value: ModoTema.oscuro,
            icon: Icon(Icons.dark_mode_rounded),
            label: Text('Oscuro'),
          ),
          ButtonSegment(
            value: ModoTema.sistema,
            icon: Icon(Icons.brightness_auto_rounded),
            label: Text('Auto'),
          ),
        ],
        selected: {a.modo},
        onSelectionChanged: (v) => a.elegirModo(v.first),
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? Marea.agua
                : Marea.superficie,
          ),
          foregroundColor: WidgetStatePropertyAll(Marea.tinta),
          side: WidgetStatePropertyAll(BorderSide(color: Marea.linea)),
        ),
      ),
    );
  }
}
