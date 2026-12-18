import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/movimiento.dart';
import '../state/agenda_store.dart';
import '../state/finanzas_store.dart';
import '../theme.dart';
import '../utils/cobranza.dart';
import '../utils/format.dart';
import '../widgets/campos.dart';
import '../widgets/comunes.dart';
import '../widgets/pago.dart';
import 'clientes.dart';
import 'editor.dart';

Future<void> abrirCobros(BuildContext context, {bool pagar = false}) =>
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => CobrosPage(pagar: pagar)));

/// Lo que te deben y lo que debes, con recordatorios y cobro por WhatsApp.
class CobrosPage extends StatefulWidget {
  const CobrosPage({super.key, this.pagar = false});
  final bool pagar;
  @override
  State<CobrosPage> createState() => _CobrosPageState();
}

class _CobrosPageState extends State<CobrosPage> {
  late bool _pagar = widget.pagar;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<FinanzasStore>();
    // Lo más antiguo primero: es lo que más urge.
    final lista = s.movimientos
        .where((m) => m.pendiente && m.esIngreso != _pagar)
        .toList()
        .reversed
        .toList();
    final total = lista.fold<double>(0, (a, m) => a + m.monto);
    return Scaffold(
      appBar: AppBar(title: const Text('Pendientes de pago')),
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
                    icon: Icon(Icons.call_received_rounded),
                    label: Text('Te deben'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.call_made_rounded),
                    label: Text('Debes'),
                  ),
                ],
                selected: {_pagar},
                onSelectionChanged: (v) => setState(() => _pagar = v.first),
              ),
              const SizedBox(height: 14),
              if (lista.isEmpty)
                VacioAmable(
                  icono: Icons.celebration_rounded,
                  titulo: _pagar ? 'No debes nada' : 'Nadie te debe',
                  texto: _pagar
                      ? 'Los gastos que registres como “Lo debo” aparecerán aquí.'
                      : 'Las ventas que registres como “Me deben” aparecerán aquí para que las cobres.',
                )
              else ...[
                Text(
                  '${dinero(total)} en ${lista.length} pendiente${lista.length == 1 ? '' : 's'}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 12),
                for (final m in lista) ...[
                  TarjetaCobro(m: m, key: ValueKey(m.id)),
                  const SizedBox(height: 10),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class TarjetaCobro extends StatelessWidget {
  const TarjetaCobro({super.key, required this.m});
  final Movimiento m;

  Future<void> _recordar(BuildContext context) async {
    final a = context.read<AgendaStore>();
    final d = await pedirFechaHora(context, inicial: a.cobro(m.id));
    if (d == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    await a.recordarCobro(m.id, d);
    await avisarSinPermiso(messenger, a);
  }

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AgendaStore>();
    final aviso = a.cobro(m.id);
    final dias = DateTime.now().difference(m.fecha).inDays;
    return Tarjeta(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => abrirEditor(context, existente: m),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (m.contraparte.isEmpty)
                        Text(
                          m.concepto,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15.5,
                          ),
                        )
                      else
                        // El nombre lleva a la ficha con todo lo de esa persona.
                        GestureDetector(
                          onTap: () => abrirFicha(context, m.contraparte),
                          child: Text(
                            m.contraparte,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15.5,
                              decoration: TextDecoration.underline,
                              decorationColor: Marea.linea,
                            ),
                          ),
                        ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (m.contraparte.isNotEmpty) m.concepto,
                          dias <= 0
                              ? 'desde hoy'
                              : 'hace $dias día${dias == 1 ? '' : 's'}',
                        ].join(' · '),
                        style: TextStyle(
                          color: dias > 30 ? Marea.gasto : Marea.gris,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  dinero(m.monto),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          if (aviso != null)
            InputChip(
              avatar: Icon(
                Icons.alarm_rounded,
                size: 17,
                color: aviso.isBefore(DateTime.now())
                    ? Marea.gasto
                    : Marea.marca,
              ),
              label: Text(fechaHora(aviso)),
              onPressed: () => _recordar(context),
              onDeleted: () => a.recordarCobro(m.id, null),
              deleteButtonTooltipMessage: 'Quitar recordatorio',
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            children: [
              if (m.esIngreso)
                TextButton.icon(
                  key: Key('whatsapp-${m.id}'),
                  onPressed: () => abrirHoja<void>(
                    context,
                    MensajeCobro(
                      cliente: m.contraparte,
                      texto: mensajeCobro(
                        m,
                        context.read<FinanzasStore>().negocio,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.chat_rounded, size: 19),
                  label: const Text('Cobrar por WhatsApp'),
                ),
              if (aviso == null)
                TextButton.icon(
                  onPressed: () => _recordar(context),
                  icon: const Icon(Icons.alarm_add_rounded, size: 19),
                  label: const Text('Recordarme'),
                ),
              TextButton.icon(
                key: Key('liquidar-${m.id}'),
                style: TextButton.styleFrom(foregroundColor: Marea.ingreso),
                onPressed: () => registrarPago(context, [m]),
                icon: const Icon(Icons.check_circle_rounded, size: 19),
                label: const Text('Registrar pago'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Deja revisar el mensaje antes de abrir WhatsApp; lo envía el usuario.
class MensajeCobro extends StatefulWidget {
  const MensajeCobro({super.key, required this.cliente, required this.texto});
  final String cliente, texto;
  @override
  State<MensajeCobro> createState() => _MensajeCobroState();
}

class _MensajeCobroState extends State<MensajeCobro> {
  late final _tel = TextEditingController(
    text: context.read<AgendaStore>().telefono(widget.cliente),
  );
  late final _texto = TextEditingController(text: widget.texto);
  String? _err;

  @override
  void dispose() {
    _tel.dispose();
    _texto.dispose();
    super.dispose();
  }

  Future<void> _abrir() async {
    final tel = _tel.text.trim();
    if (tel.isNotEmpty && telefonoWhatsApp(tel) == null) {
      setState(() => _err = 'Revisa el número: deben ser 10 dígitos');
      return;
    }
    final a = context.read<AgendaStore>();
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Primero el enlace: el navegador sólo lo permite justo después del toque.
    var ok = false;
    try {
      ok = await launchUrl(
        enlaceWhatsApp(tel, _texto.text),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    await a.guardarTelefono(widget.cliente, tel);
    nav.pop();
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo abrir WhatsApp.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Cobrar por WhatsApp',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('telefono-cobro'),
          controller: _tel,
          keyboardType: TextInputType.phone,
          onChanged: (_) => setState(() => _err = null),
          decoration: InputDecoration(
            labelText: 'Número (10 dígitos)',
            helperText: 'Si lo dejas vacío, eliges el contacto en WhatsApp',
            errorText: _err,
            prefixIcon: const Icon(Icons.phone_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _texto,
          minLines: 4,
          maxLines: 8,
          decoration: const InputDecoration(
            labelText: 'Mensaje',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _abrir,
          icon: const Icon(Icons.open_in_new_rounded),
          label: const Text('Abrir WhatsApp'),
        ),
      ],
    ),
  );
}
