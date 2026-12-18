import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/catalogos.dart';
import '../models/surtido.dart';
import '../state/finanzas_store.dart';
import '../state/surtir_store.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/campos.dart';
import '../widgets/comunes.dart';

/// "Modo surtir": control del dinero cuando sales a comprar mercancía.
class SurtirPage extends StatelessWidget {
  const SurtirPage({super.key});

  @override
  Widget build(BuildContext context) {
    final sr = context.watch<SurtirStore>();
    final actual = sr.actual;
    final ancho = MediaQuery.sizeOf(context).width;
    final pad = ancho < 600 ? 16.0 : 28.0;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: ListView(
          padding: EdgeInsets.fromLTRB(pad, 8, pad, 120),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Modo surtir',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                if (actual != null)
                  PopupMenuButton<String>(
                    tooltip: 'Más opciones',
                    onSelected: (v) async {
                      if (v == 'inicial') await _editarInicial(context, actual);
                      if (v == 'cancelar' && context.mounted) {
                        await _confirmarCancelar(context);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'inicial',
                        child: Text('Cambiar con cuánto salí'),
                      ),
                      PopupMenuItem(
                        value: 'cancelar',
                        child: Text('Descartar este surtido'),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Anota cada compra y ve en todo momento cuánto te queda.',
              style: TextStyle(color: Marea.gris),
            ),
            const SizedBox(height: 16),
            if (actual == null) const _Empezar() else _EnCurso(s: actual),
            const SizedBox(height: 24),
            _Historial(lista: sr.historial),
          ],
        ),
      ),
    );
  }

  static Future<void> _editarInicial(BuildContext context, Surtido s) async {
    final v = await pedirMonto(
      context,
      titulo: '¿Con cuánto saliste?',
      inicial: s.inicial,
    );
    if (v != null && context.mounted) {
      await context.read<SurtirStore>().cambiarInicial(v);
    }
  }

  static Future<void> _confirmarCancelar(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Descartar este surtido?'),
        content: const Text(
          'Se borran las compras anotadas y no se registra ningún gasto.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('No'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Marea.gasto,
              foregroundColor: Marea.sobre(Marea.gasto),
              minimumSize: const Size(0, 44),
            ),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<SurtirStore>().cancelar();
    }
  }
}

// ---------------------------------------------------------------- empezar

class _Empezar extends StatefulWidget {
  const _Empezar();
  @override
  State<_Empezar> createState() => _EmpezarState();
}

class _EmpezarState extends State<_Empezar> {
  final _monto = TextEditingController();
  String? _err;

  @override
  void dispose() {
    _monto.dispose();
    super.dispose();
  }

  Future<void> _empezar() async {
    final v = leerMonto(_monto.text);
    if (v == null || v <= 0) {
      setState(() => _err = 'Escribe con cuánto dinero sales');
      return;
    }
    FocusScope.of(context).unfocus();
    await context.read<SurtirStore>().empezar(v);
  }

  @override
  Widget build(BuildContext context) => Tarjeta(
    padding: const EdgeInsets.all(22),
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Marea.bruma, shape: BoxShape.circle),
          child: Icon(
            Icons.shopping_cart_rounded,
            color: Marea.marca,
            size: 34,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          '¿Vas a surtir mercancía?',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        const SizedBox(height: 6),
        Text(
          'Escribe con cuánto dinero sales. Después anota cada compra y te diremos cuánto te queda.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Marea.gris),
        ),
        const SizedBox(height: 18),
        CampoMontoGrande(
          controller: _monto,
          color: Marea.marca,
          autofocus: false,
          onChanged: () => setState(() => _err = null),
          onSubmitted: _empezar,
        ),
        if (_err != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _err!,
              style: TextStyle(color: Marea.gasto, fontWeight: FontWeight.w600),
            ),
          ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('empezar-surtido'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: _empezar,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Empezar a surtir'),
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------- en curso

class _EnCurso extends StatelessWidget {
  const _EnCurso({required this.s});
  final Surtido s;

  @override
  Widget build(BuildContext context) {
    final color = s.excedido
        ? Marea.gasto
        : (s.avance >= .85 ? Marea.pendiente : Marea.ingreso);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Marea.profundo,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.shopping_cart_rounded,
                    color: Marea.turquesa,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Surtiendo desde ${_hora(s.inicio)}',
                    style: TextStyle(
                      color: Marea.turquesa,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                s.excedido ? 'Te pasaste por' : 'Te queda',
                style: const TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                dinero(s.restante.abs()),
                key: const Key('surtido-restante'),
                style: TextStyle(
                  color: s.excedido ? const Color(0xFFF3B9A8) : Colors.white,
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: s.avance.clamp(0, 1).toDouble(),
                  minHeight: 10,
                  backgroundColor: Colors.white.withValues(alpha: .15),
                  valueColor: AlwaysStoppedAnimation(
                    color == Marea.ingreso ? Marea.turquesa : color,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _Dato(titulo: 'Saliste con', valor: s.inicial),
                  ),
                  Expanded(
                    child: _Dato(titulo: 'Llevas gastado', valor: s.gastado),
                  ),
                  _DatoTexto(titulo: 'Compras', valor: '${s.compras.length}'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: FilledButton.icon(
                key: const Key('agregar-compra'),
                style: FilledButton.styleFrom(
                  backgroundColor: Marea.gasto,
                  foregroundColor: Marea.sobre(Marea.gasto),
                  minimumSize: const Size(0, 56),
                ),
                onPressed: () => abrirCompra(context),
                icon: const Icon(Icons.add_shopping_cart_rounded),
                label: const Text('Anotar compra'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: OutlinedButton.icon(
                key: const Key('terminar-surtido'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
                onPressed: () => _abrirTerminar(context),
                icon: const Icon(Icons.flag_rounded),
                label: const Text('Terminar'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Tarjeta(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TituloSeccion(
                'Lo que llevas comprado',
                subtitulo: 'Toca para corregir · desliza para quitar',
              ),
              if (s.compras.isEmpty)
                const VacioAmable(
                  icono: Icons.receipt_rounded,
                  titulo: 'Aún no anotas compras',
                  texto: 'Cada vez que pagues algo, toca “Anotar compra”.',
                )
              else
                for (var i = 0; i < s.compras.length; i++) ...[
                  if (i > 0) const Divider(indent: 58),
                  _FilaCompra(c: s.compras[i]),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.titulo, required this.valor});
  final String titulo;
  final double valor;
  @override
  Widget build(BuildContext context) =>
      _DatoTexto(titulo: titulo, valor: dinero(valor));
}

class _DatoTexto extends StatelessWidget {
  const _DatoTexto({required this.titulo, required this.valor});
  final String titulo, valor;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(titulo, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      const SizedBox(height: 2),
      Text(
        valor,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    ],
  );
}

class _FilaCompra extends StatelessWidget {
  const _FilaCompra({required this.c});
  final CompraSurtido c;
  @override
  Widget build(BuildContext context) {
    final sr = context.read<SurtirStore>();
    final detalle = [
      _hora(c.hora),
      if (c.cantidad.isNotEmpty) c.cantidad,
      if (c.proveedor.isNotEmpty) c.proveedor,
    ].join(' · ');
    return Dismissible(
      key: ValueKey(c.id),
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
        final r = await sr.quitarCompra(c.id);
        if (r == null) return;
        messenger.showSnackBar(
          SnackBar(
            content: Text('Compra de ${dinero(c.monto)} quitada'),
            action: SnackBarAction(
              label: 'Deshacer',
              textColor: Marea.turquesa,
              onPressed: () => sr.restaurarCompra(r.$1, r.$2),
            ),
          ),
        );
      },
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => abrirCompra(context, existente: c),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Marea.gastoSuave,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.inventory_2_rounded,
                  color: Marea.gasto,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.concepto,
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
              const SizedBox(width: 10),
              Text(
                '−${dinero(c.monto)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- anotar compra

Future<void> abrirCompra(BuildContext context, {CompraSurtido? existente}) =>
    abrirHoja(context, _EditorCompra(existente: existente));

class _EditorCompra extends StatefulWidget {
  const _EditorCompra({this.existente});
  final CompraSurtido? existente;
  @override
  State<_EditorCompra> createState() => _EditorCompraState();
}

class _EditorCompraState extends State<_EditorCompra> {
  late final _monto = TextEditingController(
    text: widget.existente == null ? '' : _fmt(widget.existente!.monto),
  );
  late final _concepto = TextEditingController(
    text: widget.existente?.concepto ?? '',
  );
  late final _cantidad = TextEditingController(
    text: widget.existente?.cantidad ?? '',
  );
  late final _proveedor = TextEditingController(
    text: widget.existente?.proveedor ?? '',
  );
  String? _err;

  @override
  void dispose() {
    for (final c in [_monto, _concepto, _cantidad, _proveedor]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    final v = leerMonto(_monto.text);
    if (v == null || v <= 0) {
      setState(() => _err = 'Escribe cuánto pagaste');
      return;
    }
    final sr = context.read<SurtirStore>();
    final e = widget.existente;
    if (e == null) {
      await sr.agregarCompra(
        concepto: _concepto.text,
        monto: v,
        proveedor: _proveedor.text,
        cantidad: _cantidad.text,
      );
    } else {
      await sr.editarCompra(
        CompraSurtido(
          id: e.id,
          concepto: _concepto.text.trim().isEmpty
              ? 'Compra'
              : _concepto.text.trim(),
          monto: v,
          proveedor: _proveedor.text.trim(),
          cantidad: _cantidad.text.trim(),
          hora: e.hora,
        ),
      );
    }
    if (!mounted) return;
    final queda = sr.actual?.restante ?? 0;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          queda < 0
              ? 'Anotado. Te pasaste por ${dinero(-queda)}'
              : 'Anotado. Te quedan ${dinero(queda)}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final queda = context.watch<SurtirStore>().actual?.restante;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                widget.existente == null ? 'Anotar compra' : 'Corregir compra',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          if (queda != null)
            Text(
              'Te quedan ${dinero(queda)}',
              style: TextStyle(color: Marea.gris),
            ),
          const SizedBox(height: 14),
          Center(
            child: Text(
              '¿Cuánto pagaste?',
              style: TextStyle(color: Marea.gris, fontWeight: FontWeight.w600),
            ),
          ),
          CampoMontoGrande(
            key: const Key('monto-compra'),
            controller: _monto,
            color: Marea.gasto,
            autofocus: widget.existente == null,
            onChanged: () => setState(() => _err = null),
          ),
          if (_err != null)
            Center(
              child: Text(
                _err!,
                style: TextStyle(
                  color: Marea.gasto,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('concepto-compra'),
            controller: _concepto,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: '¿Qué compraste?',
              hintText: 'Ej. refrescos, harina, bolsas…',
              prefixIcon: Icon(Icons.inventory_2_outlined),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _cantidad,
                  decoration: const InputDecoration(
                    labelText: 'Cantidad',
                    hintText: 'Ej. 3 cajas',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _proveedor,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Dónde',
                    hintText: 'Ej. Central',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            key: const Key('guardar-compra'),
            style: FilledButton.styleFrom(
              backgroundColor: Marea.gasto,
              foregroundColor: Marea.sobre(Marea.gasto),
              minimumSize: const Size(0, 56),
            ),
            onPressed: _guardar,
            icon: const Icon(Icons.check_rounded),
            label: Text(
              widget.existente == null ? 'Anotar compra' : 'Guardar cambios',
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- terminar

Future<void> _abrirTerminar(BuildContext context) =>
    abrirHoja(context, const _Terminar());

class _Terminar extends StatefulWidget {
  const _Terminar();
  @override
  State<_Terminar> createState() => _TerminarState();
}

class _TerminarState extends State<_Terminar> {
  bool _registrar = true;
  String? _categoria;
  String? _metodo = 'Efectivo';

  Future<void> _terminar() async {
    final sr = context.read<SurtirStore>();
    final s = sr.actual!;
    final messenger = ScaffoldMessenger.of(context);
    final conectado = context.read<FinanzasStore>().conectado;
    final resto = s.restante;
    final mov = await sr.terminar(
      registrarGasto: _registrar,
      categoria: _categoria,
      metodo: _metodo ?? '',
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    final cierre = resto < 0
        ? 'Te pasaste por ${dinero(-resto)}'
        : 'Te sobraron ${dinero(resto)}';
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          mov == null
              ? 'Surtido terminado. $cierre'
              : 'Gasto de ${dinero(mov.monto)} registrado${conectado ? ' · enviando a Sheets' : ''}. $cierre',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sr = context.watch<SurtirStore>();
    final f = context.watch<FinanzasStore>();
    final s = sr.actual;
    if (s == null) return const SizedBox(height: 80);
    final cat = _categoria ?? sr.categoriaSugerida();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Terminar surtido',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Tarjeta(
            color: Marea.bruma,
            child: Column(
              children: [
                _Renglon('Saliste con', dinero(s.inicial)),
                _Renglon(
                  'Gastaste (${s.compras.length} compras)',
                  dinero(s.gastado),
                ),
                const Divider(height: 18),
                _Renglon(
                  s.excedido ? 'Te pasaste por' : 'Te sobró',
                  dinero(s.restante.abs()),
                  fuerte: true,
                  color: s.excedido ? Marea.gasto : Marea.ingreso,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _registrar && s.gastado > 0,
            onChanged: s.gastado > 0
                ? (v) => setState(() => _registrar = v)
                : null,
            title: const Text(
              'Registrar como gasto',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              s.gastado > 0
                  ? 'Se guarda un gasto de ${dinero(s.gastado)} en Movimientos con el detalle de lo comprado.'
                  : 'No anotaste compras, no hay gasto que registrar.',
            ),
          ),
          if (_registrar && s.gastado > 0) ...[
            const SizedBox(height: 8),
            const Text(
              'Categoría',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in f.cat.gastos)
                  ChoiceChip(
                    avatar: Icon(
                      iconoCategoria(c),
                      size: 18,
                      color: cat == c ? Marea.sobre(Marea.gasto) : Marea.gasto,
                    ),
                    label: Text(c),
                    selected: cat == c,
                    showCheckmark: false,
                    selectedColor: Marea.gasto,
                    labelStyle: TextStyle(
                      color: cat == c ? Marea.sobre(Marea.gasto) : Marea.tinta,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) => setState(() => _categoria = c),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              '¿Cómo pagaste?',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in f.cat.metodos)
                  ChoiceChip(
                    label: Text(m),
                    selected: _metodo == m,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      color: _metodo == m ? Colors.white : Marea.tinta,
                    ),
                    onSelected: (sel) =>
                        setState(() => _metodo = sel ? m : null),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          FilledButton.icon(
            key: const Key('confirmar-terminar'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: _terminar,
            icon: const Icon(Icons.flag_rounded),
            label: const Text('Terminar surtido'),
          ),
        ],
      ),
    );
  }
}

class _Renglon extends StatelessWidget {
  const _Renglon(this.t, this.v, {this.fuerte = false, this.color});
  final String t, v;
  final bool fuerte;
  final Color? color;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            t,
            style: TextStyle(
              fontWeight: fuerte ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          v,
          style: TextStyle(
            fontWeight: fuerte ? FontWeight.w800 : FontWeight.w600,
            fontSize: fuerte ? 17 : 14,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------- historial

class _Historial extends StatelessWidget {
  const _Historial({required this.lista});
  final List<Surtido> lista;
  @override
  Widget build(BuildContext context) {
    if (lista.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TituloSeccion('Surtidos anteriores'),
        Tarjeta(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < lista.length; i++) ...[
                if (i > 0) const Divider(),
                _ItemHistorial(s: lista[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ItemHistorial extends StatelessWidget {
  const _ItemHistorial({required this.s});
  final Surtido s;
  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
    child: ExpansionTile(
      shape: const Border(),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Marea.bruma,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(Icons.shopping_cart_outlined, color: Marea.marca, size: 20),
      ),
      title: Text(
        '${fechaLarga(s.inicio)} · ${dinero(s.gastado)}',
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
      ),
      subtitle: Text(
        'Saliste con ${dinero(s.inicial)} · ${s.excedido ? 'te pasaste' : 'sobró'} ${dinero(s.restante.abs())}',
        style: TextStyle(
          color: s.excedido ? Marea.gasto : Marea.gris,
          fontSize: 12.5,
        ),
      ),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final c in s.compras.reversed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${c.concepto}${c.cantidad.isEmpty ? '' : ' (${c.cantidad})'}'
                    '${c.proveedor.isEmpty ? '' : ' · ${c.proveedor}'}',
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
                Text(
                  dinero(c.monto),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(
              s.movimientoId == null
                  ? Icons.info_outline_rounded
                  : Icons.check_circle_outline_rounded,
              size: 16,
              color: Marea.gris,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                s.movimientoId == null
                    ? 'No se registró como gasto'
                    : 'Registrado como gasto en Movimientos',
                style: TextStyle(color: Marea.gris, fontSize: 12.5),
              ),
            ),
            TextButton(
              onPressed: () =>
                  context.read<SurtirStore>().borrarDelHistorial(s.id),
              child: const Text('Quitar del historial'),
            ),
          ],
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------- utilidades

String _hora(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String _fmt(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
