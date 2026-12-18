import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/finanzas_store.dart';
import '../theme.dart';

/// Lista de hojas de MARÉA en la cuenta de Google, para recuperar el negocio.
class ElegirHojaPage extends StatefulWidget {
  const ElegirHojaPage({super.key});
  @override
  State<ElegirHojaPage> createState() => _ElegirHojaPageState();
}

class _ElegirHojaPageState extends State<ElegirHojaPage> {
  String? _abriendo;

  Future<void> _elegir(String id) async {
    setState(() => _abriendo = id);
    final s = context.read<FinanzasStore>();
    try {
      await s.elegirHoja(id);
    } catch (_) {
      if (mounted) setState(() => _abriendo = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<FinanzasStore>();
    final hojas = s.hojasParaElegir ?? const [];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(22),
              children: [
                Text(
                  '¿Cuál es tu negocio?',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Estas son las hojas de MARÉA que hay en tu cuenta de Google.',
                  style: TextStyle(color: Marea.gris, height: 1.4),
                ),
                const SizedBox(height: 18),
                for (final h in hojas)
                  Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.table_chart_rounded,
                        color: Marea.ingreso,
                      ),
                      title: Text(
                        h.titulo,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: h.modificada == null
                          ? null
                          : Text(
                              'Último cambio: ${DateFormat("d 'de' MMMM, h:mm a", 'es_MX').format(h.modificada!)}',
                            ),
                      trailing: _abriendo == h.id
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                              ),
                            )
                          : const Icon(Icons.chevron_right_rounded),
                      onTap: _abriendo == null ? () => _elegir(h.id) : null,
                    ),
                  ),
                if (s.error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    s.error!,
                    style: TextStyle(
                      color: Marea.gasto,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _abriendo == null ? s.cancelarEleccion : null,
                  child: const Text('Cancelar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
