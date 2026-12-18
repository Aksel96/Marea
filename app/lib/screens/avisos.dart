import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/agenda_store.dart';
import '../state/inventario_store.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/campos.dart';
import '../widgets/comunes.dart';
import '../widgets/respaldo.dart';
import 'cobros.dart';
import 'notas.dart';
import 'producto_detalle.dart';

/// Campana de Inicio, con el número de cosas que ya tocan.
class BotonAvisos extends StatelessWidget {
  const BotonAvisos({super.key});
  @override
  Widget build(BuildContext context) {
    final a = context.watch<AgendaStore>();
    final n =
        a.notasDeHoy.length + a.cobrosDeHoy.length + (a.tocaRespaldo ? 1 : 0);
    return IconButton(
      key: const Key('campana'),
      tooltip: n == 0 ? 'Avisos' : 'Avisos: $n por atender',
      onPressed: () =>
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const AvisosPage())),
      icon: Badge(
        isLabelVisible: n > 0,
        label: Text('$n'),
        backgroundColor: Marea.gasto,
        textColor: Marea.sobre(Marea.gasto),
        child: const Icon(Icons.notifications_none_rounded),
      ),
    );
  }
}

/// Lo que hay que atender hoy: recordatorios, pedidos, cobros y existencias.
class AvisosPage extends StatelessWidget {
  const AvisosPage({super.key});
  @override
  Widget build(BuildContext context) {
    final a = context.watch<AgendaStore>();
    final inv = context.watch<InventarioStore>();
    final notas = a.notasDeHoy, cobros = a.cobrosDeHoy;
    // Sólo lo que sí se vende: un producto agotado hace meses no es noticia.
    final limite = DateTime.now().subtract(
      const Duration(days: InventarioStore.diasEstancado),
    );
    final bajos =
        inv.productos
            .where(
              (p) =>
                  p.existencia <= 2 &&
                  p.ventas.any((v) => v.fecha.isAfter(limite)),
            )
            .toList()
          ..sort((x, y) => x.existencia.compareTo(y.existencia));
    Widget titulo(String t) => Padding(
      padding: const EdgeInsets.only(top: 18),
      child: TituloSeccion(t),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Avisos')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
            children: [
              if (notas.isEmpty &&
                  cobros.isEmpty &&
                  bajos.isEmpty &&
                  !a.tocaRespaldo)
                const VacioAmable(
                  icono: Icons.notifications_none_rounded,
                  titulo: 'Todo al día',
                  texto: 'Aquí verás tus recordatorios, entregas, cobros y productos por agotarse.',
                ),
              if (a.tocaRespaldo) ...[
                titulo('Respaldo'),
                Tarjeta(
                  color: Marea.pendienteSuave,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Ya pasó un mes desde tu último respaldo. Guarda una copia por si pierdes el teléfono.',
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => guardarRespaldo(context),
                        icon: const Icon(Icons.save_alt_rounded),
                        label: const Text('Respaldar ahora'),
                      ),
                    ],
                  ),
                ),
              ],
              if (notas.isNotEmpty) ...[
                titulo('Para hoy'),
                for (final n in notas) ...[
                  TarjetaNota(n: n),
                  const SizedBox(height: 10),
                ],
              ],
              if (cobros.isNotEmpty) ...[
                titulo('Cobros y pagos'),
                for (final m in cobros) ...[
                  TarjetaCobro(m: m),
                  const SizedBox(height: 10),
                ],
              ],
              if (bajos.isNotEmpty) ...[
                titulo('Por agotarse'),
                Tarjeta(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      for (final p in bajos)
                        ListTile(
                          title: Text(
                            p.nombre,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: p.descripcionCorta.isEmpty
                              ? null
                              : Text(p.descripcionCorta),
                          trailing: Text(
                            p.agotado
                                ? 'Agotado'
                                : 'Queda${p.existencia == 1 ? '' : 'n'} ${p.existencia}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: p.agotado ? Marea.gasto : Marea.pendiente,
                            ),
                          ),
                          onTap: () => abrirDetalleProducto(context, p),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de Ajustes: qué notificaciones llegan al teléfono.
class AjustesDeAvisos extends StatelessWidget {
  const AjustesDeAvisos({super.key});
  @override
  Widget build(BuildContext context) {
    final a = context.watch<AgendaStore>();
    final hora = TimeOfDay(
      hour: a.ajustes.horaDiaria ~/ 60,
      minute: a.ajustes.horaDiaria % 60,
    );
    return Tarjeta(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Column(
        children: [
          ListTile(
            leading: Icon(
              Icons.notifications_active_rounded,
              color: Marea.marca,
            ),
            title: const Text(
              'Permitir notificaciones',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              kIsWeb
                  ? 'En el navegador sólo llegan con MARÉA abierta. En la app de Android llegan siempre.'
                  : 'Para avisarte aunque la app esté cerrada',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () async {
              final messenger = ScaffoldMessenger.of(context);
              final ok = await a.notificador.pedirPermiso();
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    ok ? 'Listo: las notificaciones están activas.' : 'Están bloqueadas. Actívalas en los ajustes del teléfono o del navegador.',
                  ),
                ),
              );
            },
          ),
          SwitchListTile(
            secondary: Icon(Icons.today_rounded, color: Marea.marca),
            title: const Text(
              'Registrar mi día',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Cada día a las ${horaCorta(hora.hour, hora.minute)}',
            ),
            value: a.ajustes.diario,
            onChanged: (v) async {
              final messenger = ScaffoldMessenger.of(context);
              await a.cambiarAjustes((x) => x.diario = v);
              if (v) await avisarSinPermiso(messenger, a);
            },
          ),
          if (a.ajustes.diario)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () async {
                  final t = await showTimePicker(
                    context: context,
                    initialTime: hora,
                  );
                  if (t != null) {
                    await a.cambiarAjustes(
                      (x) => x.horaDiaria = t.hour * 60 + t.minute,
                    );
                  }
                },
                child: const Text('Cambiar hora'),
              ),
            ),
          SwitchListTile(
            secondary: Icon(Icons.save_alt_rounded, color: Marea.marca),
            title: const Text(
              'Respaldar cada mes',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            value: a.ajustes.respaldo,
            onChanged: (v) => a.cambiarAjustes((x) => x.respaldo = v),
          ),
        ],
      ),
    );
  }
}
