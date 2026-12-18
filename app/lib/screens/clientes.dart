import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/agenda.dart';
import '../state/agenda_store.dart';
import '../state/finanzas_store.dart';
import '../theme.dart';
import '../utils/cobranza.dart';
import '../utils/cuentas.dart';
import '../utils/format.dart';
import '../widgets/campos.dart';
import '../widgets/comunes.dart';
import '../widgets/pago.dart';
import 'cobros.dart';
import 'editor.dart';
import 'notas.dart';

Future<void> abrirClientes(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ClientesPage()));

Future<void> abrirFicha(BuildContext context, String nombre) =>
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => FichaPage(clave: claveNombre(nombre))),
    );

/// Clientes y proveedores, armados con los nombres escritos en los movimientos.
class ClientesPage extends StatefulWidget {
  const ClientesPage({super.key});
  @override
  State<ClientesPage> createState() => _ClientesPageState();
}

class _ClientesPageState extends State<ClientesPage> {
  bool _proveedores = false;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final todas = agruparCuentas(context.watch<FinanzasStore>().movimientos);
    final q = claveNombre(_q);
    final lista = [
      for (final c in todas)
        if ((_proveedores ? c.esProveedor : c.esCliente) &&
            (q.isEmpty || c.clave.contains(q)))
          c,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Clientes y proveedores')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              SegmentedButton<bool>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: Marea.agua,
                  side: BorderSide(color: Marea.linea),
                  minimumSize: const Size(0, 48),
                ),
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.people_alt_rounded),
                    label: Text('Clientes'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.local_shipping_rounded),
                    label: Text('Proveedores'),
                  ),
                ],
                selected: {_proveedores},
                onSelectionChanged: (v) =>
                    setState(() => _proveedores = v.first),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('buscar-cliente'),
                onChanged: (v) => setState(() => _q = v),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Buscar por nombre',
                ),
              ),
              const SizedBox(height: 8),
              if (lista.isEmpty)
                VacioAmable(
                  icono: _proveedores
                      ? Icons.local_shipping_rounded
                      : Icons.people_alt_rounded,
                  titulo: q.isNotEmpty
                      ? 'Nadie con ese nombre'
                      : 'Todavía no hay ${_proveedores ? 'proveedores' : 'clientes'}',
                  texto:
                      'Escribe el nombre del ${_proveedores ? 'proveedor al registrar un gasto' : 'cliente al registrar una venta'} '
                      'y aquí verás todo su historial.',
                )
              else
                for (final c in lista)
                  _FilaCuenta(c: c, proveedor: _proveedores),
            ],
          ),
        ),
      ),
    );
  }
}

class _Inicial extends StatelessWidget {
  const _Inicial(this.nombre, {this.size = 44});
  final String nombre;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: Marea.agua, shape: BoxShape.circle),
    child: Text(
      nombre.characters.first.toUpperCase(),
      style: TextStyle(
        color: Marea.marca,
        fontWeight: FontWeight.w800,
        fontSize: size * .42,
      ),
    ),
  );
}

class _FilaCuenta extends StatelessWidget {
  const _FilaCuenta({required this.c, required this.proveedor});
  final Cuenta c;
  final bool proveedor;
  @override
  Widget build(BuildContext context) {
    final debe = proveedor ? c.leDebes : c.teDebe;
    final total = proveedor ? c.comprado : c.vendido;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => FichaPage(clave: c.clave))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            _Inicial(c.nombre),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    debe > 0
                        ? (proveedor
                              ? 'Le debes ${dinero(debe)}'
                              : 'Te debe ${dinero(debe)}')
                        : '${proveedor ? 'Le has comprado' : 'Te ha comprado'} ${dinero(total)}',
                    style: TextStyle(
                      color: debe > 0 ? Marea.pendiente : Marea.gris,
                      fontSize: 13,
                      fontWeight: debe > 0 ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              fechaCorta(c.ultima!),
              style: TextStyle(color: Marea.gris, fontSize: 12),
            ),
            Icon(Icons.chevron_right_rounded, color: Marea.gris),
          ],
        ),
      ),
    );
  }
}

/// Todo lo de un cliente o proveedor: lo que debe, lo que ha comprado,
/// sus pedidos y su historial.
class FichaPage extends StatelessWidget {
  const FichaPage({super.key, required this.clave});
  final String clave;

  Future<void> _telefono(BuildContext context, Cuenta c) async {
    final a = context.read<AgendaStore>();
    final ctrl = TextEditingController(text: a.telefono(c.nombre));
    final tel = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Teléfono de ${c.nombre}'),
        content: TextField(
          key: const Key('telefono-ficha'),
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'WhatsApp (10 dígitos)',
            prefixIcon: Icon(Icons.phone_rounded),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, ctrl.text),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (tel != null) await a.guardarTelefono(c.nombre, tel);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<FinanzasStore>();
    final a = context.watch<AgendaStore>();
    final c = agruparCuentas(s.movimientos)
        .where((x) => x.clave == clave)
        .firstOrNull;
    if (c == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const VacioAmable(
          icono: Icons.person_off_rounded,
          titulo: 'Sin movimientos',
          texto: 'Ya no hay movimientos con este nombre.',
        ),
      );
    }
    final tel = a.telefono(c.nombre);
    final pedidos = [
      for (final n in a.notas)
        if (n.tipo == TipoNota.pedido &&
            !n.hecha &&
            claveNombre(n.cliente) == clave)
          n,
    ];
    final cobrar = c.pendientes(ingreso: true),
        pagar = c.pendientes(ingreso: false);
    return Scaffold(
      appBar: AppBar(
        title: Text(c.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            children: [
              Row(
                children: [
                  _Inicial(c.nombre, size: 56),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.nombre,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                          ),
                        ),
                        TextButton.icon(
                          key: const Key('editar-telefono'),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => _telefono(context, c),
                          icon: const Icon(Icons.phone_rounded, size: 17),
                          label: Text(tel.isEmpty ? 'Agregar teléfono' : tel),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (cobrar.isNotEmpty)
                _Deuda(
                  titulo: 'Te debe',
                  monto: c.teDebe,
                  pendientes: cobrar.length,
                  desde: cobrar.first.fecha,
                  acciones: [
                    FilledButton.icon(
                      key: const Key('pago-ficha'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Marea.ingreso,
                        foregroundColor: Marea.sobre(Marea.ingreso),
                      ),
                      onPressed: () =>
                          registrarPago(context, cobrar, nombre: c.nombre),
                      icon: const Icon(Icons.payments_rounded, size: 19),
                      label: const Text('Registrar pago'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => abrirHoja<void>(
                        context,
                        MensajeCobro(
                          cliente: c.nombre,
                          texto: mensajeCobroTotal(
                            c.nombre,
                            c.teDebe,
                            s.negocio,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.chat_rounded, size: 19),
                      label: const Text('Cobrar por WhatsApp'),
                    ),
                  ],
                ),
              if (pagar.isNotEmpty)
                _Deuda(
                  titulo: 'Le debes',
                  monto: c.leDebes,
                  pendientes: pagar.length,
                  desde: pagar.first.fecha,
                  acciones: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Marea.gasto,
                        foregroundColor: Marea.sobre(Marea.gasto),
                      ),
                      onPressed: () =>
                          registrarPago(context, pagar, nombre: c.nombre),
                      icon: const Icon(Icons.payments_rounded, size: 19),
                      label: const Text('Registrar pago'),
                    ),
                  ],
                ),
              Row(
                children: [
                  if (c.ventas > 0)
                    Expanded(
                      child: _Dato(
                        'Te ha comprado',
                        dinero(c.vendido),
                        '${c.ventas} venta${c.ventas == 1 ? '' : 's'}',
                      ),
                    ),
                  if (c.ventas > 0 && c.compras > 0) const SizedBox(width: 10),
                  if (c.compras > 0)
                    Expanded(
                      child: _Dato(
                        'Le has comprado',
                        dinero(c.comprado),
                        '${c.compras} compra${c.compras == 1 ? '' : 's'}',
                      ),
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Dato(
                      'La última vez',
                      fechaCorta(c.ultima!),
                      _haceDias(c.ultima!),
                    ),
                  ),
                ],
              ),
              if (pedidos.isNotEmpty) ...[
                const SizedBox(height: 18),
                const TituloSeccion('Pedidos por entregar'),
                for (final n in pedidos)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.shopping_bag_rounded,
                      color: Marea.marca,
                    ),
                    title: Text(n.nombre),
                    subtitle: Text(
                      [
                        if (n.entrega != null)
                          'Entrega ${fechaLarga(n.entrega!).toLowerCase()}',
                        if (n.total > 0) 'resta ${dinero(n.resta)}',
                      ].join(' · '),
                    ),
                    onTap: () => abrirEditorNota(context, existente: n),
                  ),
              ],
              const SizedBox(height: 18),
              const TituloSeccion('Historial'),
              for (final m in c.movimientos)
                FilaMovimiento(
                  m: m,
                  onTap: () => abrirEditor(context, existente: m),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _haceDias(DateTime d) {
  final h = DateTime.now();
  final n = DateTime(
    h.year,
    h.month,
    h.day,
  ).difference(DateTime(d.year, d.month, d.day)).inDays;
  return n <= 0
      ? 'hoy'
      : n == 1
      ? 'ayer'
      : 'hace $n días';
}

class _Deuda extends StatelessWidget {
  const _Deuda({
    required this.titulo,
    required this.monto,
    required this.pendientes,
    required this.desde,
    required this.acciones,
  });
  final String titulo;
  final double monto;
  final int pendientes;
  final DateTime desde;
  final List<Widget> acciones;
  @override
  Widget build(BuildContext context) {
    final dias = DateTime.now().difference(desde).inDays;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Tarjeta(
        color: Marea.pendienteSuave,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              style: TextStyle(
                color: Marea.pendiente,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              dinero(monto),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            ),
            Text(
              '$pendientes pendiente${pendientes == 1 ? '' : 's'} · '
              '${dias <= 0 ? 'desde hoy' : 'el más antiguo de hace $dias día${dias == 1 ? '' : 's'}'}',
              style: TextStyle(color: Marea.gris, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: acciones),
          ],
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.titulo, this.valor, this.nota);
  final String titulo, valor, nota;
  @override
  Widget build(BuildContext context) => Tarjeta(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: Marea.gris, fontSize: 12),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            valor,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
        ),
        Text(
          nota,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: Marea.gris, fontSize: 12),
        ),
      ],
    ),
  );
}
