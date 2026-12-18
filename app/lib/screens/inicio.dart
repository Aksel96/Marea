import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/movimiento.dart';
import '../state/caja_store.dart';
import '../state/finanzas_store.dart';
import '../state/surtir_store.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/comunes.dart';
import '../widgets/graficas.dart';
import 'avisos.dart';
import 'caja.dart';
import 'clientes.dart';
import 'cobros.dart';
import 'editor.dart';
import 'gastos_fijos.dart';
import 'venta_rapida.dart';

class InicioPage extends StatelessWidget {
  const InicioPage({
    super.key,
    required this.verTodos,
    required this.irSurtir,
    required this.irAjustes,
  });
  final VoidCallback verTodos;
  final VoidCallback irSurtir;
  final VoidCallback irAjustes;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<FinanzasStore>();
    final r = s.resumen(s.mes);
    final anterior = s.resumen(
      DateTime(s.mes.year, s.mes.month - 1),
      hastaDia: s.esMesActual ? DateTime.now().day : null,
    );
    final pend = s.pendientesTotales();
    final serie = s.serie(6);
    final recientes = s.movimientos
        .where(
          (m) => m.fecha.year == s.mes.year && m.fecha.month == s.mes.month,
        )
        .take(5)
        .toList();
    final ancho = MediaQuery.sizeOf(context).width;
    final dosColumnas = ancho >= 1000;

    final izquierda = <Widget>[
      _Hero(r: r, anterior: anterior),
      const SizedBox(height: 14),
      const _AccionesRapidas(),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _BotonGrande(
              key: const Key('venta-rapida'),
              icono: Icons.qr_code_scanner_rounded,
              texto: 'Venta rápida',
              fondo: Marea.agua,
              color: Marea.marca,
              onTap: () => abrirVentaRapida(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _BotonGrande(
              key: const Key('gastos-fijos'),
              icono: Icons.event_repeat_rounded,
              texto: 'Gastos fijos',
              fondo: Marea.pendienteSuave,
              color: Marea.pendiente,
              onTap: () => abrirGastosFijos(context),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _BotonGrande(
              key: const Key('clientes'),
              icono: Icons.people_alt_rounded,
              texto: 'Clientes',
              fondo: Marea.bruma,
              color: Marea.marca,
              onTap: () => abrirClientes(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _BotonGrande(
              key: const Key('corte-caja'),
              icono: Icons.point_of_sale_rounded,
              texto: context.select<CajaStore, bool>((c) => c.abierta != null)
                  ? 'Caja abierta'
                  : 'Corte de caja',
              fondo: Marea.ingresoSuave,
              color: Marea.ingreso,
              onTap: () => abrirCaja(context),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      _BotonSurtir(onTap: irSurtir),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: _MiniKpi(
              icono: Icons.call_received_rounded,
              titulo: 'Te deben',
              valor: pend.cobrar,
              color: Marea.pendiente,
              nota: 'por cobrar',
              onTap: () => abrirCobros(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _MiniKpi(
              icono: Icons.call_made_rounded,
              titulo: 'Debes',
              valor: pend.pagar,
              color: Marea.gasto,
              nota: 'por pagar',
              onTap: () => abrirCobros(context, pagar: true),
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      _Consejo(r: r, anterior: anterior),
    ];
    final derecha = <Widget>[
      Tarjeta(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TituloSeccion(
              'Últimos 6 meses',
              subtitulo: 'Lo que entró contra lo que salió',
            ),
            BarrasMensuales(serie: serie),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Tarjeta(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TituloSeccion(
              '¿En qué se va el dinero?',
              subtitulo: 'Gastos pagados en ${mesNombre(s.mes.month)}',
            ),
            if (r.gastosCat.isEmpty)
              const VacioAmable(
                icono: Icons.pie_chart_outline_rounded,
                titulo: 'Sin gastos este mes',
                texto: 'Cuando registres gastos verás aquí en qué se va tu dinero.',
              )
            else
              DonaCategorias(datos: r.gastosOrdenados, total: r.gastos),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Tarjeta(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TituloSeccion(
              'Movimientos recientes',
              accion: TextButton(
                onPressed: verTodos,
                child: const Text('Ver todos'),
              ),
            ),
            if (recientes.isEmpty)
              const VacioAmable(
                icono: Icons.receipt_long_rounded,
                titulo: 'Aún no hay movimientos',
                texto: 'Registra tu primera venta o gasto con los botones de arriba.',
              )
            else
              for (final m in recientes)
                FilaMovimiento(
                  m: m,
                  onTap: () => abrirEditor(context, existente: m),
                ),
          ],
        ),
      ),
    ];

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  ancho < 600 ? 16 : 28,
                  8,
                  ancho < 600 ? 16 : 28,
                  120,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Encabezado(irAjustes: irAjustes),
                    const SizedBox(height: 16),
                    if (s.esDemo) const _AvisoDemo(),
                    if (dosColumnas)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: Column(children: izquierda)),
                          const SizedBox(width: 20),
                          Expanded(flex: 6, child: Column(children: derecha)),
                        ],
                      )
                    else ...[
                      ...izquierda,
                      const SizedBox(height: 14),
                      ...derecha,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado({required this.irAjustes});
  final VoidCallback irAjustes;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<FinanzasStore>();
    final h = DateTime.now().hour;
    final saludo = h < 12
        ? 'Buenos días'
        : (h < 19 ? 'Buenas tardes' : 'Buenas noches');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    saludo,
                    style: TextStyle(color: Marea.gris, fontSize: 14),
                  ),
                  Text(
                    s.negocio.isEmpty ? 'Mi negocio' : s.negocio,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            const ChipSync(),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Flexible(
              child: Container(
                decoration: BoxDecoration(
                  color: Marea.superficie,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Marea.linea),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Mes anterior',
                      onPressed: () => s.moverMes(-1),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Flexible(
                      child: SizedBox(
                        width: 150,
                        child: Text(
                          mesAnio(s.mes),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Mes siguiente',
                      onPressed: s.esMesActual ? null : () => s.moverMes(1),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            const BotonAvisos(),
            if (MediaQuery.sizeOf(context).width < 840)
              IconButton(
                key: const Key('ir-ajustes'),
                tooltip: 'Ajustes',
                onPressed: irAjustes,
                icon: const Icon(Icons.settings_outlined),
              ),
          ],
        ),
      ],
    );
  }
}

class _AvisoDemo extends StatelessWidget {
  const _AvisoDemo();
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
    decoration: BoxDecoration(
      color: Marea.pendienteSuave,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        Icon(Icons.science_rounded, color: Marea.pendiente),
        const SizedBox(width: 12),
        const Expanded(
          child: Text(
            'Estás viendo datos de demostración (ficticios). Bórralos cuando quieras empezar con los tuyos.',
            style: TextStyle(fontSize: 13, height: 1.35),
          ),
        ),
        TextButton(
          onPressed: () => context.read<FinanzasStore>().quitarDemo(),
          child: const Text('Empezar'),
        ),
      ],
    ),
  );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.r, required this.anterior});
  final ResumenMes r, anterior;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<FinanzasStore>();
    final cambio = anterior.utilidad == 0
        ? null
        : (r.utilidad - anterior.utilidad) / anterior.utilidad.abs();
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Marea.profundo, Marea.profundo2],
        ),
        boxShadow: [
          BoxShadow(
            color: Marea.profundo.withValues(alpha: .25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Te quedó en ${mesNombre(s.mes.month)}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .8),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: 'Utilidad de caja: lo que cobraste menos lo que pagaste. No es utilidad contable ni fiscal.',
                triggerMode: TooltipTriggerMode.tap,
                child: Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: Colors.white.withValues(alpha: .7),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              dinero(r.utilidad),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 38,
                fontWeight: FontWeight.w800,
                letterSpacing: -.5,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (cambio != null)
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${cambio >= 0 ? '▲' : '▼'} ${(cambio.abs() * 100).round()}% vs. ${mesNombre(DateTime(s.mes.year, s.mes.month - 1).month)}${s.esMesActual ? ' a la misma fecha' : ''}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _HeroDato(
                  icono: Icons.south_west_rounded,
                  titulo: 'Entró',
                  valor: r.ingresos,
                  color: Marea.turquesa,
                ),
              ),
              Container(width: 1, height: 38, color: Colors.white24),
              const SizedBox(width: 16),
              Expanded(
                child: _HeroDato(
                  icono: Icons.north_east_rounded,
                  titulo: 'Salió',
                  valor: r.gastos,
                  color: const Color(0xFFE8A58F),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroDato extends StatelessWidget {
  const _HeroDato({
    required this.icono,
    required this.titulo,
    required this.valor,
    required this.color,
  });
  final IconData icono;
  final String titulo;
  final double valor;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .2),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icono, size: 16, color: color),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              style: TextStyle(
                color: Colors.white.withValues(alpha: .7),
                fontSize: 12,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                dinero(valor),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _AccionesRapidas extends StatelessWidget {
  const _AccionesRapidas();
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _BotonGrande(
          icono: Icons.add_rounded,
          texto: 'Registrar venta',
          fondo: Marea.ingresoSuave,
          color: Marea.ingreso,
          onTap: () => abrirEditor(context, tipo: TipoMov.ingreso),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: _BotonGrande(
          icono: Icons.remove_rounded,
          texto: 'Registrar gasto',
          fondo: Marea.gastoSuave,
          color: Marea.gasto,
          onTap: () => abrirEditor(context, tipo: TipoMov.gasto),
        ),
      ),
    ],
  );
}

class _BotonGrande extends StatelessWidget {
  const _BotonGrande({
    super.key,
    required this.icono,
    required this.texto,
    required this.fondo,
    required this.color,
    required this.onTap,
  });
  final IconData icono;
  final String texto;
  final Color fondo, color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: fondo,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icono, color: Marea.sobre(color), size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                texto,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Acceso al "Modo surtir"; si hay un surtido en curso, muestra cuánto queda.
class _BotonSurtir extends StatelessWidget {
  const _BotonSurtir({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<SurtirStore>().actual;
    final activo = s != null;
    final subtitulo = !activo
        ? 'Lleva la cuenta cuando sales a comprar mercancía'
        : (s.excedido
              ? 'En curso · te pasaste por ${dinero(-s.restante)}'
              : 'En curso · te quedan ${dinero(s.restante)}');
    return Material(
      color: activo ? Marea.profundo : Marea.bruma,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: const Key('ir-surtir'),
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: activo ? Marea.turquesa : Marea.profundo,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.shopping_cart_rounded,
                  color: Marea.sobre(activo ? Marea.turquesa : Marea.profundo),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Modo surtir',
                      style: TextStyle(
                        color: activo ? Colors.white : Marea.marca,
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitulo,
                      style: TextStyle(
                        color: activo ? Colors.white70 : Marea.gris,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: activo ? Colors.white : Marea.marca,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniKpi extends StatelessWidget {
  const _MiniKpi({
    required this.icono,
    required this.titulo,
    required this.valor,
    required this.color,
    required this.nota,
    required this.onTap,
  });
  final IconData icono;
  final VoidCallback onTap;
  final String titulo, nota;
  final double valor;
  final Color color;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icono, size: 18, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    titulo,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Marea.gris,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: Marea.gris),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                dinero(valor),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Text(nota, style: TextStyle(color: Marea.gris, fontSize: 12)),
          ],
        ),
      ),
    ),
  );
}

/// Lectura en lenguaje sencillo: lo que un número significa.
class _Consejo extends StatelessWidget {
  const _Consejo({required this.r, required this.anterior});
  final ResumenMes r, anterior;
  @override
  Widget build(BuildContext context) {
    final frases = <String>[];
    if (r.ingresos > 0) {
      final de100 = (r.margen * 100).round();
      frases.add(
        de100 >= 0
            ? 'De cada \$100 que cobraste, te quedaron \$$de100 después de pagar gastos.'
            : 'Este mes pagaste más de lo que cobraste. Revisa los gastos más altos.',
      );
    }
    if (r.gastosCat.isNotEmpty && r.gastos > 0) {
      final top = r.gastosOrdenados.first;
      frases.add(
        'Tu gasto más grande fue “${top.key}”: ${(top.value / r.gastos * 100).round()}% de lo que salió.',
      );
    }
    if (r.porCobrar > 0) {
      frases.add(
        'Tienes ${dinero(r.porCobrar)} por cobrar de este mes. ¡No lo olvides!',
      );
    }
    if (frases.isEmpty) {
      frases.add(
        'Registra tus ventas y gastos del día: en un minuto sabrás cuánto te queda.',
      );
    }
    return Tarjeta(
      color: Marea.bruma,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lightbulb_rounded, color: Marea.marca),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tus números en palabras',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                for (final f in frases)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '• $f',
                      style: const TextStyle(fontSize: 13.5, height: 1.4),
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
