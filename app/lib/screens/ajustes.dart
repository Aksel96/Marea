import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../models/catalogos.dart';
import '../services/sheets_service.dart';
import '../state/finanzas_store.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/apariencia.dart';
import '../widgets/comunes.dart';
import '../widgets/marca.dart';
import '../widgets/respaldo.dart';
import 'avisos.dart';
import 'conectar.dart';
import 'gastos_fijos.dart';

class AjustesPage extends StatelessWidget {
  const AjustesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<FinanzasStore>();
    final pad = MediaQuery.sizeOf(context).width < 600 ? 16.0 : 28.0;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: EdgeInsets.fromLTRB(pad, 8, pad, 120),
          children: [
            Text(
              'Ajustes',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 18),
            const TituloSeccion(
              'Apariencia',
              subtitulo: 'Elige tus colores y si la quieres clara u oscura',
            ),
            const SelectorPaleta(),
            const SizedBox(height: 4),
            const SelectorModo(),
            const SizedBox(height: 22),
            const TituloSeccion('Google Sheets'),
            _TarjetaSheets(),
            const SizedBox(height: 22),
            const TituloSeccion(
              'Respaldo',
              subtitulo: 'Una copia completa, con o sin Google',
            ),
            const TarjetaRespaldo(),
            const SizedBox(height: 22),
            const TituloSeccion('Avisos y recordatorios'),
            const AjustesDeAvisos(),
            const SizedBox(height: 22),
            const TituloSeccion('Mi negocio'),
            Tarjeta(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: ListTile(
                leading: Icon(Icons.storefront_rounded, color: Marea.marca),
                title: Text(
                  s.negocio.isEmpty ? 'Sin nombre' : s.negocio,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Nombre que aparece en el inicio'),
                trailing: const Icon(Icons.edit_rounded, size: 20),
                onTap: () async {
                  final c = TextEditingController(text: s.negocio);
                  final v = await showDialog<String>(
                    context: context,
                    builder: (d) => AlertDialog(
                      title: const Text('Nombre del negocio'),
                      content: TextField(controller: c, autofocus: true),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(d),
                          child: const Text('Cancelar'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(d, c.text),
                          child: const Text('Guardar'),
                        ),
                      ],
                    ),
                  );
                  if (v != null) await s.cambiarNegocio(v);
                },
              ),
            ),
            const SizedBox(height: 10),
            Tarjeta(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: ListTile(
                leading: Icon(Icons.event_repeat_rounded, color: Marea.marca),
                title: const Text(
                  'Gastos fijos',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Renta, internet, sueldos…'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => abrirGastosFijos(context),
              ),
            ),
            const SizedBox(height: 22),
            const TituloSeccion(
              'Categorías y formas de pago',
              subtitulo: 'Edítalas a tu medida. Con Google Sheets conectado, también cambian en la hoja.',
            ),
            _EditorLista(
              titulo: 'Entradas de dinero',
              valores: s.cat.ingresos,
              onCambio: (l) => s.guardarCatalogos(
                Catalogos(
                  ingresos: l,
                  gastos: s.cat.gastos,
                  metodos: s.cat.metodos,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _EditorLista(
              titulo: 'Salidas de dinero',
              valores: s.cat.gastos,
              onCambio: (l) => s.guardarCatalogos(
                Catalogos(
                  ingresos: s.cat.ingresos,
                  gastos: l,
                  metodos: s.cat.metodos,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _EditorLista(
              titulo: 'Formas de pago',
              valores: s.cat.metodos,
              onCambio: (l) => s.guardarCatalogos(
                Catalogos(
                  ingresos: s.cat.ingresos,
                  gastos: s.cat.gastos,
                  metodos: l,
                ),
              ),
            ),
            const SizedBox(height: 22),
            const TituloSeccion('Acerca de'),
            Tarjeta(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Marca(size: 30),
                  const SizedBox(height: 10),
                  const Text(
                    AppConfig.appTagline,
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Una herramienta de ${AppConfig.empresa}',
                    style: TextStyle(color: Marea.gris),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppConfig.avisoAlcance,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Marea.gris,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Versión 1.0 · Primera versión',
                    style: TextStyle(fontSize: 12, color: Marea.gris),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (s.esDemo)
              OutlinedButton.icon(
                onPressed: s.quitarDemo,
                icon: const Icon(Icons.cleaning_services_rounded),
                label: const Text('Quitar datos de demostración'),
              ),
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Marea.gasto),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: const Text('¿Borrar los datos de este dispositivo?'),
                    content: const Text(
                      'Se borrará la información guardada en este teléfono o navegador, incluidas tus notas, gastos fijos y fotos, que no están en Google. Si quieres conservarlas, guarda antes un respaldo. Tu hoja de Google no se toca.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(d, false),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Marea.gasto,
                          foregroundColor: Marea.sobre(Marea.gasto),
                        ),
                        onPressed: () => Navigator.pop(d, true),
                        child: const Text('Borrar'),
                      ),
                    ],
                  ),
                );
                if (ok == true) await s.borrarTodo();
              },
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Borrar datos de este dispositivo'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TarjetaSheets extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = context.watch<FinanzasStore>();
    if (!s.conectado) {
      return Tarjeta(
        color: Marea.profundo,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.cloud_sync_rounded, color: Marea.turquesa, size: 28),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Lleva tus números a Google Sheets',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Ten un respaldo en la nube, comparte la hoja con tu asesora o socio y ve los cambios en tiempo real '
              'desde el teléfono y la computadora.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: .85),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Marea.claro,
                foregroundColor: Marea.profundo,
              ),
              onPressed: () => mostrarConectar(context),
              icon: const Icon(Icons.add_link_rounded),
              label: const Text('Conectar con Google Sheets'),
            ),
          ],
        ),
      );
    }
    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Marea.ingresoSuave,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.table_chart_rounded, color: Marea.ingreso),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.hojaTitulo,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      [
                        if (s.auth.correo != null) s.auth.correo!,
                        'Última sincronización: ${hace(s.ultimaSync)}',
                      ].join(' · '),
                      style: TextStyle(color: Marea.gris, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const ChipSync(),
            ],
          ),
          if (s.error != null) ...[
            const SizedBox(height: 10),
            Text(s.error!, style: TextStyle(color: Marea.gasto, fontSize: 13)),
          ],
          if (s.pendientesDeEnviar > 0) ...[
            const SizedBox(height: 8),
            Text(
              '${s.pendientesDeEnviar} cambio(s) esperando para enviarse.',
              style: TextStyle(color: Marea.pendiente, fontSize: 13),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: () =>
                    launchUrl(Uri.parse(SheetsService.url(s.hojaId!))),
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Abrir mi hoja'),
              ),
              if (s.estado == EstadoSync.reconectar)
                OutlinedButton.icon(
                  onPressed: s.reconectar,
                  icon: const Icon(Icons.login_rounded),
                  label: const Text('Reconectar'),
                )
              else
                OutlinedButton.icon(
                  onPressed: s.sincronizar,
                  icon: const Icon(Icons.sync_rounded),
                  label: const Text('Sincronizar ahora'),
                ),
              TextButton(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (d) => AlertDialog(
                      title: const Text('¿Desconectar Google Sheets?'),
                      content: const Text(
                        'Tu hoja se queda en tu Drive. La app conservará una copia en este dispositivo.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(d, false),
                          child: const Text('Cancelar'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(d, true),
                          child: const Text('Desconectar'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) await s.desconectar();
                },
                child: const Text('Desconectar'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Consejo: puedes capturar también directo en la pestaña “Movimientos” de la hoja; la app lo leerá sola.',
            style: TextStyle(color: Marea.gris, fontSize: 12.5, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _EditorLista extends StatelessWidget {
  const _EditorLista({
    required this.titulo,
    required this.valores,
    required this.onCambio,
  });
  final String titulo;
  final List<String> valores;
  final ValueChanged<List<String>> onCambio;

  @override
  Widget build(BuildContext context) => Tarjeta(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final v in valores)
              InputChip(
                label: Text(v),
                avatar: Icon(iconoCategoria(v), size: 16, color: Marea.marca),
                onDeleted: valores.length <= 1
                    ? null
                    : () => onCambio([...valores]..remove(v)),
                deleteIcon: const Icon(Icons.close_rounded, size: 16),
              ),
            ActionChip(
              avatar: Icon(Icons.add_rounded, size: 18, color: Marea.marca),
              label: const Text('Agregar'),
              backgroundColor: Marea.agua.withValues(alpha: .5),
              onPressed: () async {
                final c = TextEditingController();
                final v = await showDialog<String>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: Text('Agregar a “$titulo”'),
                    content: TextField(
                      controller: c,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (t) => Navigator.pop(d, t),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(d),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(d, c.text),
                        child: const Text('Agregar'),
                      ),
                    ],
                  ),
                );
                final t = v?.trim() ?? '';
                if (t.isNotEmpty && !valores.contains(t)) {
                  onCambio([...valores, t]);
                }
              },
            ),
          ],
        ),
      ],
    ),
  );
}
