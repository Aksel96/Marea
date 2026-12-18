import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../state/finanzas_store.dart';
import '../theme.dart';
import '../utils/format.dart';

/// Ingresos cobrados vs. gastos pagados de los últimos meses.
class BarrasMensuales extends StatelessWidget {
  const BarrasMensuales({super.key, required this.serie});
  final List<({DateTime mes, ResumenMes r})> serie;

  @override
  Widget build(BuildContext context) {
    final maximo = serie.fold<double>(
      0,
      (a, e) => [a, e.r.ingresos, e.r.gastos].reduce((x, y) => x > y ? x : y),
    );
    final tope = maximo <= 0 ? 1000.0 : maximo * 1.15;
    return Column(
      children: [
        Row(
          children: [
            _Leyenda(color: Marea.marca, texto: 'Entró (cobrado)'),
            SizedBox(width: 16),
            _Leyenda(color: Marea.gasto, texto: 'Salió (pagado)'),
          ],
        ),
        const SizedBox(height: 16),
        Semantics(
          label:
              'Gráfica de barras por mes. ${[
                for (final e in serie)
                  '${mesCorto(e.mes.month)}: entró ${dinero(e.r.ingresos)}, salió ${dinero(e.r.gastos)}',
              ].join('. ')}',
          child: ExcludeSemantics(
            child: SizedBox(
              height: 190,
              child: BarChart(
                BarChartData(
                  maxY: tope,
                  alignment: BarChartAlignment.spaceAround,
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    horizontalInterval: tope / 4,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: Marea.linea,
                      strokeWidth: 1,
                      dashArray: [4, 4],
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 52,
                        interval: tope / 4,
                        getTitlesWidget: (v, meta) => v == meta.max
                            ? const SizedBox.shrink()
                            : SideTitleWidget(
                                meta: meta,
                                child: Text(
                                  dineroEje(v),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Marea.gris,
                                  ),
                                ),
                              ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 26,
                        getTitlesWidget: (v, meta) => SideTitleWidget(
                          meta: meta,
                          child: Text(
                            mesCorto(serie[v.toInt()].mes.month),
                            style: TextStyle(
                              fontSize: 12,
                              color: v.toInt() == serie.length - 1
                                  ? Marea.tinta
                                  : Marea.gris,
                              fontWeight: v.toInt() == serie.length - 1
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => Marea.tinta,
                      tooltipBorderRadius: BorderRadius.circular(10),
                      getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
                        '${ri == 0 ? 'Entró' : 'Salió'}\n${dinero(rod.toY)}',
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < serie.length; i++)
                      BarChartGroupData(
                        x: i,
                        barsSpace: 4,
                        barRods: [
                          BarChartRodData(
                            toY: serie[i].r.ingresos,
                            width: 12,
                            color: Marea.marca,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                          BarChartRodData(
                            toY: serie[i].r.gastos,
                            width: 12,
                            color: Marea.gasto,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                        ],
                      ),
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

class _Leyenda extends StatelessWidget {
  const _Leyenda({required this.color, required this.texto});
  final Color color;
  final String texto;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 6),
      Text(
        texto,
        style: TextStyle(
          fontSize: 12,
          color: Marea.gris,
          fontWeight: FontWeight.w500,
        ),
      ),
    ],
  );
}

/// Dona de gastos por categoría con leyenda (máx. 6 + "Otros").
class DonaCategorias extends StatefulWidget {
  const DonaCategorias({super.key, required this.datos, required this.total});
  final List<MapEntry<String, double>> datos;
  final double total;
  @override
  State<DonaCategorias> createState() => _DonaCategoriasState();
}

class _DonaCategoriasState extends State<DonaCategorias> {
  int? _toque;

  @override
  Widget build(BuildContext context) {
    final d = widget.datos;
    final items = <MapEntry<String, double>>[...d.take(6)];
    if (d.length > 6) {
      items.add(MapEntry('Otros', d.skip(6).fold(0.0, (a, e) => a + e.value)));
    }
    final sel = _toque != null && _toque! < items.length
        ? items[_toque!]
        : null;
    final dona = ExcludeSemantics(
      child: SizedBox(
        width: 150,
        height: 150,
        child: Stack(
          alignment: Alignment.center,
          children: [
            PieChart(
              PieChartData(
                centerSpaceRadius: 48,
                sectionsSpace: 2,
                startDegreeOffset: -90,
                pieTouchData: PieTouchData(
                  touchCallback: (e, r) {
                    if (!e.isInterestedForInteractions ||
                        r?.touchedSection == null) {
                      return;
                    }
                    setState(
                      () => _toque = r!.touchedSection!.touchedSectionIndex,
                    );
                  },
                ),
                sections: [
                  for (var i = 0; i < items.length; i++)
                    PieChartSectionData(
                      value: items[i].value,
                      color: Marea.categorias[i % Marea.categorias.length],
                      radius: _toque == i ? 24 : 20,
                      showTitle: false,
                    ),
                ],
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  sel == null
                      ? 'Total'
                      : '${(sel.value / widget.total * 100).round()}%',
                  style: TextStyle(fontSize: 12, color: Marea.gris),
                ),
                Text(
                  dineroCorto(sel?.value ?? widget.total),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    final leyenda = Column(
      children: [
        for (var i = 0; i < items.length; i++)
          InkWell(
            onTap: () => setState(() => _toque = _toque == i ? null : i),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: Marea.categorias[i % Marea.categorias.length],
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      items[i].key,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: _toque == i
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    '${(items[i].value / widget.total * 100).round()}%',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Marea.gris,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 340) {
          return Column(children: [dona, const SizedBox(height: 14), leyenda]);
        }
        return Row(
          children: [
            dona,
            const SizedBox(width: 22),
            Expanded(child: leyenda),
          ],
        );
      },
    );
  }
}
