import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

String _fmt(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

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
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(r'$', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: color)),
        const SizedBox(width: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 70, maxWidth: 280),
          child: IntrinsicWidth(
            child: TextField(
              controller: controller,
              autofocus: autofocus,
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              onChanged: (_) => onChanged?.call(),
              onSubmitted: (_) => onSubmitted?.call(),
              style: TextStyle(fontSize: 42, fontWeight: FontWeight.w800, color: color, letterSpacing: -.5),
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
      ]);
}

/// Diálogo sencillo para pedir un monto.
Future<double?> pedirMonto(BuildContext context, {required String titulo, double? inicial}) async {
  final c = TextEditingController(text: inicial == null ? '' : _fmt(inicial));
  final r = await showDialog<double>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: CampoMontoGrande(
        controller: c,
        color: Marea.verde,
        onSubmitted: () => Navigator.pop(ctx, leerMonto(c.text)),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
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
        backgroundColor: Marea.blanco,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: hijo),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Marea.blanco,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: hijo,
    ),
  );
}
