import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../theme.dart';

/// Abre la cámara para leer un código de barras o QR.
/// Devuelve el código leído o escrito a mano, o null si se canceló.
Future<String?> escanearCodigo(BuildContext context, {String titulo = 'Escanear código'}) =>
    Navigator.of(context).push<String>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _PantallaEscaner(titulo: titulo),
    ));

class _PantallaEscaner extends StatefulWidget {
  const _PantallaEscaner({required this.titulo});
  final String titulo;
  @override
  State<_PantallaEscaner> createState() => _PantallaEscanerState();
}

class _PantallaEscanerState extends State<_PantallaEscaner> {
  final _ctrl = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.code93,
      BarcodeFormat.itf14,
      BarcodeFormat.codabar,
      BarcodeFormat.qrCode,
    ],
  );
  bool _listo = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _detectado(BarcodeCapture c) {
    if (_listo) return;
    final v = c.barcodes.map((b) => b.rawValue).whereType<String>().where((s) => s.trim().isNotEmpty).firstOrNull;
    if (v == null) return;
    _listo = true;
    Navigator.of(context).pop(v.trim());
  }

  Future<void> _escribir() async {
    final c = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Escribir código'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.text,
          decoration: const InputDecoration(hintText: 'Ej. 7501234567890'),
          onSubmitted: (t) => Navigator.pop(ctx, t),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('Usar'),
          ),
        ],
      ),
    );
    if (v != null && v.trim().isNotEmpty && mounted) Navigator.of(context).pop(v.trim());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(widget.titulo, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          actions: [
            IconButton(
              tooltip: 'Linterna',
              onPressed: () => _ctrl.toggleTorch(),
              icon: const Icon(Icons.flashlight_on_rounded),
            ),
          ],
        ),
        body: Stack(fit: StackFit.expand, children: [
          MobileScanner(
            controller: _ctrl,
            onDetect: _detectado,
            errorBuilder: (context, error) => _ErrorCamara(onEscribir: _escribir),
            overlayBuilder: (context, _) => IgnorePointer(
              child: Center(
                child: Container(
                  width: 280,
                  height: 170,
                  decoration: BoxDecoration(
                    border: Border.all(color: Marea.salvia, width: 3),
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 28,
            child: SafeArea(
              child: Column(children: [
                const Text('Apunta al código de barras de la etiqueta',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                    minimumSize: const Size(0, 50),
                  ),
                  onPressed: _escribir,
                  icon: const Icon(Icons.keyboard_rounded),
                  label: const Text('Escribirlo a mano'),
                ),
              ]),
            ),
          ),
        ]),
      );
}

class _ErrorCamara extends StatelessWidget {
  const _ErrorCamara({required this.onEscribir});
  final VoidCallback onEscribir;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.no_photography_rounded, color: Colors.white70, size: 48),
            const SizedBox(height: 12),
            const Text(
              'No pudimos usar la cámara. Revisa que la app tenga permiso de cámara '
              '(en iPhone: Ajustes › Safari › Cámara).',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: onEscribir, icon: const Icon(Icons.keyboard_rounded), label: const Text('Escribir código')),
          ]),
        ),
      );
}
