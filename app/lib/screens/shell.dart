import 'package:material_ui/material_ui.dart';

import '../models/movimiento.dart';
import '../theme.dart';
import '../widgets/marca.dart';
import 'ajustes.dart';
import 'editor.dart';
import 'inicio.dart';
import 'inventario.dart';
import 'movimientos.dart';
import 'notas.dart';
import 'surtir.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final paginas = [
      InicioPage(
        verTodos: () => setState(() => _i = 1),
        irSurtir: () => setState(() => _i = 3),
        irAjustes: () => setState(() => _i = 5),
      ),
      const MovimientosPage(),
      const InventarioPage(),
      const SurtirPage(),
      const NotasPage(),
      const AjustesPage(),
    ];
    const destinos = [
      (Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, 'Inicio'),
      (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Movimientos'),
      (Icons.checkroom_outlined, Icons.checkroom_rounded, 'Inventario'),
      (Icons.shopping_cart_outlined, Icons.shopping_cart_rounded, 'Surtir'),
      (Icons.sticky_note_2_outlined, Icons.sticky_note_2_rounded, 'Notas'),
      (Icons.tune_outlined, Icons.tune_rounded, 'Ajustes'),
    ];
    final ancho = MediaQuery.sizeOf(context).width;
    final fab = FloatingActionButton.extended(
      onPressed: () => abrirEditor(context, tipo: TipoMov.ingreso),
      backgroundColor: Marea.acento,
      foregroundColor: Marea.enAcento,
      elevation: 2,
      icon: const Icon(Icons.add_rounded),
      label: const Text(
        'Registrar',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    );
    final cuerpo = SafeArea(
      child: IndexedStack(index: _i, children: paginas),
    );

    if (ancho >= 840) {
      return Scaffold(
        floatingActionButton: _i >= 2 ? null : fab,
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _i,
              onDestinationSelected: (v) => setState(() => _i = v),
              labelType: NavigationRailLabelType.all,
              minWidth: 96,
              leading: const Padding(
                padding: EdgeInsets.only(top: 20, bottom: 28),
                child: OlaLogo(size: 44),
              ),
              destinations: [
                for (final d in destinos)
                  NavigationRailDestination(
                    icon: Icon(d.$1),
                    selectedIcon: Icon(d.$2),
                    label: Text(d.$3),
                  ),
              ],
            ),
            Expanded(child: cuerpo),
          ],
        ),
      );
    }
    return Scaffold(
      floatingActionButton: _i >= 2 ? null : fab,
      body: cuerpo,
      bottomNavigationBar: NavigationBar(
        // Ajustes no cabe abajo: se abre con el engrane de Inicio.
        selectedIndex: _i == 5 ? 0 : _i,
        onDestinationSelected: (v) => setState(() => _i = v),
        destinations: [
          for (final d in destinos.take(5))
            NavigationDestination(
              icon: Icon(d.$1),
              selectedIcon: Icon(d.$2),
              label: d.$3,
            ),
        ],
      ),
    );
  }
}
