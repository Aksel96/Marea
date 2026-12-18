import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/producto.dart';
import '../state/inventario_store.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/comunes.dart';
import '../widgets/escaner.dart';
import '../widgets/foto_producto.dart';
import 'producto_detalle.dart';
import 'producto_editor.dart';

enum _Filtro { todos, disponibles, porAgotarse, agotados, estancados }

/// Inventario: qué tienes, cuánto te costó, en cuánto lo ofreces y cuándo lo compraste.
class InventarioPage extends StatefulWidget {
  const InventarioPage({super.key});
  @override
  State<InventarioPage> createState() => _InventarioPageState();
}

class _InventarioPageState extends State<InventarioPage> {
  String _q = '';
  _Filtro _f = _Filtro.todos;

  bool _pasa(Producto p) {
    final ok = switch (_f) {
      _Filtro.todos => true,
      _Filtro.disponibles => !p.agotado,
      _Filtro.porAgotarse => !p.agotado && p.existencia <= 2,
      _Filtro.agotados => p.agotado,
      _Filtro.estancados =>
        !p.agotado && (p.diasSinMoverse ?? 0) >= InventarioStore.diasEstancado,
    };
    if (!ok) return false;
    if (_q.isEmpty) return true;
    final q = _q.toLowerCase();
    return [
      p.nombre,
      p.codigo,
      p.categoria,
      p.talla,
      p.color,
      p.notas,
      ...p.lotes.map((l) => l.proveedor),
    ].any((t) => t.toLowerCase().contains(q));
  }

  Future<void> _escanear() async {
    final codigo = await escanearCodigo(context, titulo: 'Buscar por código');
    if (codigo == null || !mounted) return;
    final p = context.read<InventarioStore>().porCodigo(codigo);
    if (p != null) {
      await abrirDetalleProducto(context, p);
      return;
    }
    final agregar = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('No está en tu inventario'),
        content: Text(
          'El código $codigo todavía no tiene producto. ¿Quieres agregarlo?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('No'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Agregar'),
          ),
        ],
      ),
    );
    if (agregar == true && mounted) {
      await abrirEditorProducto(context, codigo: codigo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inv = context.watch<InventarioStore>();
    final r = inv.resumen();
    final lista = inv.productos.where(_pasa).toList();
    final ancho = MediaQuery.sizeOf(context).width;
    final pad = ancho < 600 ? 16.0 : 28.0;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pad, 8, pad, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Inventario',
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton.filledTonal(
                          key: const Key('escanear-inventario'),
                          tooltip: 'Buscar por código de barras',
                          onPressed: _escanear,
                          icon: const Icon(Icons.qr_code_scanner_rounded),
                        ),
                      ],
                    ),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: ChipSync(),
                    ),
                    const SizedBox(height: 12),
                    if (inv.productos.isNotEmpty) ...[
                      _Resumen(r: r),
                      const SizedBox(height: 12),
                    ],
                    FilledButton.icon(
                      key: const Key('agregar-producto'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 54),
                      ),
                      onPressed: () => abrirEditorProducto(context),
                      icon: const Icon(Icons.add_a_photo_rounded),
                      label: const Text('Agregar producto'),
                    ),
                    if (inv.productos.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      TextField(
                        onChanged: (v) => setState(() => _q = v.trim()),
                        decoration: const InputDecoration(
                          hintText:
                              'Buscar por nombre, código, talla, proveedor…',
                          prefixIcon: Icon(Icons.search_rounded),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final (f, t) in [
                              (_Filtro.todos, 'Todos'),
                              (_Filtro.disponibles, 'Disponibles'),
                              (_Filtro.porAgotarse, 'Por agotarse'),
                              (
                                _Filtro.agotados,
                                'Agotados${r.agotados > 0 ? ' (${r.agotados})' : ''}',
                              ),
                              (
                                _Filtro.estancados,
                                'Sin moverse${r.estancados > 0 ? ' (${r.estancados})' : ''}',
                              ),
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
                      if (_f == _Filtro.estancados)
                        Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'Piezas que llevan 60 días o más sin venderse ni resurtirse. Una promoción puede ayudar a recuperar ese dinero.',
                            style: TextStyle(color: Marea.gris, fontSize: 12.5),
                          ),
                        ),
                    ],
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
            if (inv.productos.isEmpty)
              const SliverToBoxAdapter(
                child: VacioAmable(
                  icono: Icons.checkroom_rounded,
                  titulo: 'Tu inventario está vacío',
                  texto:
                      'Toma foto de cada prenda o producto, escanea su código y anota cuándo lo compraste, '
                      'a cuánto y en cuánto lo vendes.',
                ),
              )
            else if (lista.isEmpty)
              const SliverToBoxAdapter(
                child: VacioAmable(
                  icono: Icons.search_off_rounded,
                  titulo: 'Nada por aquí',
                  texto: 'Prueba con otro filtro o búsqueda.',
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(pad, 0, pad, 120),
                sliver: SliverToBoxAdapter(
                  child: Tarjeta(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < lista.length; i++) ...[
                          if (i > 0) const Divider(indent: 74),
                          _FilaProducto(p: lista[i]),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Resumen extends StatelessWidget {
  const _Resumen({required this.r});
  final ResumenInventario r;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Marea.profundo,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${r.piezas} pieza${r.piezas == 1 ? '' : 's'} · ${r.productos} producto${r.productos == 1 ? '' : 's'}',
          style: TextStyle(color: Marea.turquesa, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _DatoResumen('Invertido', r.valorCosto, 'a tu costo'),
            ),
            Expanded(
              child: _DatoResumen('A la venta', r.valorVenta, 'a tu precio'),
            ),
            Expanded(
              child: _DatoResumen(
                'Ganancia',
                r.gananciaPotencial,
                'si vendes todo',
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _DatoResumen extends StatelessWidget {
  const _DatoResumen(this.t, this.v, this.nota);
  final String t, nota;
  final double v;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(t, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      const SizedBox(height: 2),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          dineroCorto(v),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ),
      Text(nota, style: const TextStyle(color: Colors.white70, fontSize: 12)),
    ],
  );
}

class _FilaProducto extends StatelessWidget {
  const _FilaProducto({required this.p});
  final Producto p;
  @override
  Widget build(BuildContext context) {
    final n = p.existencia;
    final (fondo, color, texto) = p.agotado
        ? (Marea.gastoSuave, Marea.gasto, 'Agotado')
        : n <= 2
        ? (Marea.pendienteSuave, Marea.pendiente, '$n pza${n == 1 ? '' : 's'}')
        : (Marea.ingresoSuave, Marea.ingreso, '$n pzas');
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => abrirDetalleProducto(context, p),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            FotoProducto(p: p, size: 58),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  if (p.descripcionCorta.isNotEmpty)
                    Text(
                      p.descripcionCorta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Marea.gris, fontSize: 12.5),
                    ),
                  Text(
                    [
                      if (p.lotes.isNotEmpty) 'Costo ${dinero(p.costoActual)}',
                      if (p.ultimaCompra != null) fechaCorta(p.ultimaCompra!),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Marea.gris, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  dinero(p.precioVenta),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: fondo,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    texto,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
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
