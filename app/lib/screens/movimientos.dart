import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/movimiento.dart';
import '../state/finanzas_store.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/comunes.dart';
import 'editor.dart';

enum _Filtro { todos, ingresos, gastos, pendientes }

class MovimientosPage extends StatefulWidget {
  const MovimientosPage({super.key});
  @override
  State<MovimientosPage> createState() => _MovimientosPageState();
}

class _MovimientosPageState extends State<MovimientosPage> {
  _Filtro _f = _Filtro.todos;
  String _q = '';

  bool _pasa(Movimiento m) {
    switch (_f) {
      case _Filtro.ingresos:
        if (!m.esIngreso) return false;
      case _Filtro.gastos:
        if (m.esIngreso) return false;
      case _Filtro.pendientes:
        if (!m.pendiente) return false;
      case _Filtro.todos:
        break;
    }
    if (_q.isEmpty) return true;
    final q = _q.toLowerCase();
    return [
      m.concepto,
      m.categoria,
      m.contraparte,
      m.metodo,
      m.notas,
    ].any((t) => t.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<FinanzasStore>();
    final lista = s.movimientos.where(_pasa).toList();
    final grupos = <DateTime, List<Movimiento>>{};
    for (final m in lista) {
      grupos
          .putIfAbsent(
            DateTime(m.fecha.year, m.fecha.month, m.fecha.day),
            () => [],
          )
          .add(m);
    }
    final ancho = MediaQuery.sizeOf(context).width;
    final pad = ancho < 600 ? 16.0 : 28.0;
    double totalFiltro = 0;
    for (final m in lista) {
      totalFiltro += m.esIngreso ? m.monto : -m.monto;
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pad, 8, pad, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Movimientos',
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const ChipSync(),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      onChanged: (v) => setState(() => _q = v.trim()),
                      decoration: const InputDecoration(
                        hintText: 'Buscar por concepto, cliente, categoría…',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final (f, t) in [
                            (_Filtro.todos, 'Todos'),
                            (_Filtro.ingresos, 'Entradas'),
                            (_Filtro.gastos, 'Salidas'),
                            (_Filtro.pendientes, 'Pendientes'),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(t),
                                selected: _f == f,
                                showCheckmark: false,
                                labelStyle: TextStyle(
                                  color: _f == f ? Colors.white : Marea.tinta,
                                  fontWeight: FontWeight.w600,
                                ),
                                onSelected: (_) => setState(() => _f = f),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${lista.length} movimientos · balance ${dinero(totalFiltro)}',
                      style: TextStyle(color: Marea.gris, fontSize: 12.5),
                    ),
                    const SizedBox(height: 6),
                  ],
                ),
              ),
            ),
            if (lista.isEmpty)
              const SliverToBoxAdapter(
                child: VacioAmable(
                  icono: Icons.search_off_rounded,
                  titulo: 'Nada por aquí',
                  texto: 'No hay movimientos con ese filtro. Prueba otra búsqueda o registra uno nuevo.',
                ),
              ),
            for (final e in grupos.entries)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(pad, 10, pad, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                        child: Row(
                          children: [
                            Text(
                              fechaLarga(e.key),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Marea.gris,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              dinero(
                                e.value.fold<double>(
                                  0,
                                  (a, m) =>
                                      a + (m.esIngreso ? m.monto : -m.monto),
                                ),
                              ),
                              style: TextStyle(
                                color: Marea.gris,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Tarjeta(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < e.value.length; i++) ...[
                              if (i > 0) const Divider(indent: 58),
                              _Deslizable(m: e.value[i]),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        ),
      ),
    );
  }
}

class _Deslizable extends StatelessWidget {
  const _Deslizable({required this.m});
  final Movimiento m;
  @override
  Widget build(BuildContext context) {
    final s = context.read<FinanzasStore>();
    return Dismissible(
      key: ValueKey(m.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: Marea.gastoSuave,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(Icons.delete_outline_rounded, color: Marea.gasto),
      ),
      onDismissed: (_) async {
        final messenger = ScaffoldMessenger.of(context);
        final borrado = await s.eliminar(m.id);
        messenger.showSnackBar(
          SnackBar(
            content: const Text('Movimiento eliminado'),
            action: SnackBarAction(
              label: 'Deshacer',
              textColor: Marea.turquesa,
              onPressed: () => s.guardarMovimiento(borrado!),
            ),
          ),
        );
      },
      child: FilaMovimiento(
        m: m,
        onTap: () => abrirEditor(context, existente: m),
      ),
    );
  }
}
