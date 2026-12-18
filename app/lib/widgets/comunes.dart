import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/catalogos.dart';
import '../models/movimiento.dart';
import '../state/finanzas_store.dart';
import '../state/tickets_store.dart';
import '../theme.dart';
import '../utils/format.dart';

class TituloSeccion extends StatelessWidget {
  const TituloSeccion(this.texto, {super.key, this.accion, this.subtitulo});
  final String texto;
  final String? subtitulo;
  final Widget? accion;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                texto,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (subtitulo != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitulo!,
                    style: TextStyle(color: Marea.gris, fontSize: 13),
                  ),
                ),
            ],
          ),
        ),
        ?accion,
      ],
    ),
  );
}

class Tarjeta extends StatelessWidget {
  const Tarjeta({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
  });
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  @override
  Widget build(BuildContext context) => Card(
    color: color,
    child: Padding(padding: padding, child: child),
  );
}

/// Indicador del estado de conexión con Google Sheets.
class ChipSync extends StatelessWidget {
  const ChipSync({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<FinanzasStore>();
    late final IconData icono;
    late final String texto;
    Color color = Marea.ingreso;
    if (!s.conectado) {
      icono = Icons.phone_iphone_rounded;
      texto = s.esDemo ? 'Demostración' : 'En este equipo';
      color = Marea.gris;
    } else {
      switch (s.estado) {
        case EstadoSync.sincronizando:
          icono = Icons.sync_rounded;
          texto = 'Sincronizando…';
        case EstadoSync.alDia:
        case EstadoSync.inactivo:
          icono = Icons.cloud_done_rounded;
          texto = 'Sheets · ${hace(s.ultimaSync)}';
        case EstadoSync.sinConexion:
          icono = Icons.cloud_off_rounded;
          texto = 'Sin conexión';
          color = Marea.pendiente;
        case EstadoSync.reconectar:
          icono = Icons.lock_clock_rounded;
          texto = 'Reconectar';
          color = Marea.gasto;
        case EstadoSync.error:
          icono = Icons.error_outline_rounded;
          texto = 'Revisar conexión';
          color = Marea.gasto;
      }
    }
    return Tooltip(
      message:
          s.error ??
          (s.conectado
              ? 'Conectado a “${s.hojaTitulo}”'
              : 'Tus datos viven en este dispositivo'),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () async {
          if (s.estado == EstadoSync.reconectar) {
            await s.reconectar();
          } else {
            await s.sincronizar();
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: color.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icono, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                texto,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class IconoCategoria extends StatelessWidget {
  const IconoCategoria({super.key, required this.m, this.size = 44});
  final Movimiento m;
  final double size;
  @override
  Widget build(BuildContext context) {
    final fondo = m.pendiente
        ? Marea.pendienteSuave
        : (m.esIngreso ? Marea.ingresoSuave : Marea.gastoSuave);
    final color = m.pendiente
        ? Marea.pendiente
        : (m.esIngreso ? Marea.ingreso : Marea.gasto);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(size * .32),
      ),
      child: Icon(iconoCategoria(m.categoria), color: color, size: size * .5),
    );
  }
}

class FilaMovimiento extends StatelessWidget {
  const FilaMovimiento({super.key, required this.m, this.onTap});
  final Movimiento m;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final signo = m.esIngreso ? '+' : '−';
    final color = m.esIngreso ? Marea.ingreso : Marea.tinta;
    final detalle = [
      m.categoria,
      if (m.contraparte.isNotEmpty) m.contraparte,
      if (m.metodo.isNotEmpty) m.metodo,
    ].join(' · ');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            IconoCategoria(m: m),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.concepto.isEmpty ? m.categoria : m.concepto,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detalle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Marea.gris, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            if (context.select<TicketsStore, bool>((t) => t.tiene(m.id)))
              Tooltip(
                message: 'Tiene foto del ticket',
                child: Icon(
                  Icons.attach_file_rounded,
                  size: 18,
                  color: Marea.gris,
                ),
              ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$signo${dinero(m.monto)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: color,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (m.pendiente)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Marea.pendienteSuave,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      m.esIngreso ? 'Por cobrar' : 'Por pagar',
                      style: TextStyle(
                        color: Marea.pendiente,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class VacioAmable extends StatelessWidget {
  const VacioAmable({
    super.key,
    required this.icono,
    required this.titulo,
    required this.texto,
  });
  final IconData icono;
  final String titulo, texto;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: Marea.bruma, shape: BoxShape.circle),
          child: Icon(icono, color: Marea.marca, size: 32),
        ),
        const SizedBox(height: 14),
        Text(
          titulo,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        const SizedBox(height: 6),
        Text(
          texto,
          textAlign: TextAlign.center,
          style: TextStyle(color: Marea.gris),
        ),
      ],
    ),
  );
}
