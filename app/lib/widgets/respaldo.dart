import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/archivo_io.dart'
    if (dart.library.js_interop) '../services/archivo_web.dart';
import '../services/respaldo.dart';
import '../state/agenda_store.dart';
import '../state/caja_store.dart';
import '../state/finanzas_store.dart';
import '../state/inventario_store.dart';
import '../state/surtir_store.dart';
import '../state/tickets_store.dart';
import '../theme.dart';
import '../utils/format.dart';
import 'comunes.dart';

ServicioRespaldo _servicio(BuildContext c) => ServicioRespaldo(
  c.read<FinanzasStore>(),
  c.read<SurtirStore>(),
  c.read<InventarioStore>(),
  c.read<AgendaStore>(),
  c.read<TicketsStore>(),
  caja: c.read<CajaStore>(),
);

Future<void> guardarRespaldo(BuildContext context) async {
  final servicio = _servicio(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    final bytes = await servicio.crear();
    final ok = await entregarArchivo(
      bytes,
      ServicioRespaldo.nombreArchivo(DateTime.now()),
    );
    if (!ok) return;
    await servicio.agenda.anotarRespaldo();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          kIsWeb
              ? 'Respaldo descargado. Guárdalo en un lugar seguro.'
              : 'Respaldo listo.',
        ),
      ),
    );
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('No se pudo crear el respaldo. Inténtalo de nuevo.'),
      ),
    );
  }
}

Future<void> restaurarRespaldo(BuildContext context) async {
  final servicio = _servicio(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    // Sin filtro de tipo: WhatsApp y Drive a veces cambian el tipo del archivo.
    final archivo = await openFile();
    if (archivo == null) return;
    final r = Respaldo.leer(await archivo.readAsBytes());
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Restaurar este respaldo?'),
        content: Text(
          '${r.negocio.isEmpty ? 'Respaldo' : r.negocio} · ${fechaCorta(r.fecha)}\n\n'
          '• ${r.movimientos.length} movimientos\n'
          '• ${r.productos.length} productos\n'
          '• ${r.agenda.notas.length} notas y pedidos\n'
          '• ${r.agenda.fijos.length} gastos fijos\n\n'
          'Se agregará lo que falte (también lo que hayas borrado después de esa fecha). '
          'Lo que ya tienes no cambia.'
          '${servicio.finanzas.conectado ? ' También se enviará a tu hoja de Google.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final n = await servicio.restaurar(r);
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Text(
          'Se agregaron ${n.movimientos} movimientos, ${n.productos} productos y ${n.notas} notas.'
          '${n.fotosPerdidas > 0 ? ' ${n.fotosPerdidas} fotos no cupieron en este dispositivo.' : ''}',
        ),
      ),
    );
  } on FormatException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('No se pudo abrir ese archivo.')),
    );
  }
}

/// Tarjeta de Ajustes para guardar o recuperar una copia completa.
class TarjetaRespaldo extends StatelessWidget {
  const TarjetaRespaldo({super.key});
  @override
  Widget build(BuildContext context) {
    final ultimo = context.watch<AgendaStore>().ultimoRespaldo;
    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ultimo == null
                ? 'Aún no has hecho un respaldo'
                : 'Último respaldo: ${fechaLarga(ultimo)}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Un solo archivo con todo: movimientos, inventario, notas, gastos fijos y fotos. Guárdalo en Drive o '
            'mándatelo por WhatsApp. No lleva contraseña: compártelo sólo con gente de confianza.',
            style: TextStyle(color: Marea.gris, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: () => guardarRespaldo(context),
                icon: const Icon(Icons.save_alt_rounded),
                label: const Text('Guardar respaldo'),
              ),
              OutlinedButton.icon(
                onPressed: () => restaurarRespaldo(context),
                icon: const Icon(Icons.settings_backup_restore_rounded),
                label: const Text('Restaurar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
