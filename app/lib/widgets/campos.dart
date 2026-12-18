import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../state/agenda_store.dart';
import '../theme.dart';

String _fmt(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

/// Monto sin ceros de más: 1500 → "1500", 12.5 → "12.50".
String montoEditable(double v) => _fmt(v);

/// Lee un monto escrito por el usuario ("1,250.50" → 1250.5).
double? leerMonto(String t) => double.tryParse(t.replaceAll(',', '').trim());

/// Campo de monto grande y centrado, igual al del editor de movimientos.
class CampoMontoGrande extends StatelessWidget {
  const CampoMontoGrande({
    super.key,
    required this.controller,
    required this.color,
    this.autofocus = true,
    this.onChanged,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final Color color;
  final bool autofocus;
  final VoidCallback? onChanged;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Text(
        r'$',
        style: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
      const SizedBox(width: 6),
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 70, maxWidth: 280),
        child: IntrinsicWidth(
          child: TextField(
            controller: controller,
            autofocus: autofocus,
            textAlign: TextAlign.center,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            onChanged: (_) => onChanged?.call(),
            onSubmitted: (_) => onSubmitted?.call(),
            style: TextStyle(
              fontSize: 42,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: -.5,
            ),
            decoration: InputDecoration(
              filled: false,
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              hintText: '0',
              hintStyle: TextStyle(color: color.withValues(alpha: .3)),
            ),
          ),
        ),
      ),
    ],
  );
}

/// Diálogo sencillo para pedir un monto.
Future<double?> pedirMonto(
  BuildContext context, {
  required String titulo,
  double? inicial,
}) async {
  final c = TextEditingController(text: inicial == null ? '' : _fmt(inicial));
  final r = await showDialog<double>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: CampoMontoGrande(
        controller: c,
        color: Marea.marca,
        onSubmitted: () => Navigator.pop(ctx, leerMonto(c.text)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () => Navigator.pop(ctx, leerMonto(c.text)),
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
  return (r == null || r <= 0) ? null : r;
}

/// Hoja inferior en teléfono o diálogo centrado en pantallas anchas.
Future<T?> abrirHoja<T>(BuildContext context, Widget hijo) {
  final ancho = MediaQuery.sizeOf(context).width;
  if (ancho >= 720) {
    return showDialog<T>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Marea.espuma,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: hijo,
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Marea.espuma,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: hijo,
    ),
  );
}

/// Campo de monto de tamaño normal.
class CampoMonto extends StatelessWidget {
  const CampoMonto({
    super.key,
    required this.controller,
    required this.etiqueta,
    this.autofocus = false,
    this.onChanged,
  });
  final TextEditingController controller;
  final String etiqueta;
  final bool autofocus;
  final VoidCallback? onChanged;
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: autofocus,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
    onChanged: (_) => onChanged?.call(),
    decoration: InputDecoration(prefixText: r'$ ', labelText: etiqueta),
  );
}

/// Botón de guardar fijo abajo, con el error encima si lo hay.
class BarraGuardar extends StatelessWidget {
  const BarraGuardar({
    super.key,
    required this.texto,
    required this.onGuardar,
    this.error,
  });
  final String texto;
  final String? error;
  final VoidCallback onGuardar;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      // Sube con el teclado para que siempre se vea.
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        12 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                error!,
                style: TextStyle(
                  color: Marea.gasto,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          FilledButton.icon(
            key: const Key('guardar'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 56),
            ),
            onPressed: onGuardar,
            icon: const Icon(Icons.check_rounded),
            label: Text(texto),
          ),
        ],
      ),
    ),
  );
}

/// Pide día y hora para un recordatorio. Null si se canceló.
Future<DateTime?> pedirFechaHora(
  BuildContext context, {
  DateTime? inicial,
}) async {
  final h = DateTime.now();
  final hoy = DateTime(h.year, h.month, h.day);
  final base = inicial != null && inicial.isAfter(h)
      ? inicial
      : DateTime(h.year, h.month, h.day + 1, 9);
  final d = await showDatePicker(
    context: context,
    initialDate: base,
    firstDate: hoy,
    lastDate: DateTime(h.year + 3),
    locale: const Locale('es', 'MX'),
    helpText: '¿Qué día?',
  );
  if (d == null || !context.mounted) return null;
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(base),
    helpText: '¿A qué hora?',
  );
  if (t == null) return null;
  final r = DateTime(d.year, d.month, d.day, t.hour, t.minute);
  if (!r.isAfter(DateTime.now())) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Esa hora ya pasó. Elige una más adelante.'),
        ),
      );
    }
    return null;
  }
  return r;
}

/// Pide el permiso de notificaciones; si no se da, explica dónde verá el aviso.
/// Se llama después de guardar, para que la pregunta no detenga el guardado.
Future<void> avisarSinPermiso(
  ScaffoldMessengerState messenger,
  AgendaStore a,
) async {
  if (await a.notificador.pedirPermiso()) return;
  messenger.showSnackBar(
    const SnackBar(
      content: Text(
        'Sin permiso de notificaciones, sólo verás tus avisos dentro de la app.',
      ),
    ),
  );
}
