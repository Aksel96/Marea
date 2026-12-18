import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/producto.dart';
import '../state/inventario_store.dart';
import '../theme.dart';

/// Miniatura de la foto de un producto (o un ícono si no tiene).
class FotoProducto extends StatelessWidget {
  const FotoProducto({
    super.key,
    required this.p,
    this.size = 56,
    this.radio = 14,
  });
  final Producto p;
  final double size;
  final double radio;

  @override
  Widget build(BuildContext context) {
    final inv = context.read<InventarioStore>();
    Widget vacio() => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Marea.bruma,
        borderRadius: BorderRadius.circular(radio),
      ),
      child: Icon(
        Icons.checkroom_rounded,
        color: Marea.marca,
        size: size * .45,
      ),
    );
    if (!p.tieneFoto) return vacio();
    Widget imagen(Uint8List b) => ClipRRect(
      borderRadius: BorderRadius.circular(radio),
      child: Image.memory(
        b,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
      ),
    );
    final enCache = inv.fotoEnCache(p.id);
    if (enCache != null) return imagen(enCache);
    return FutureBuilder<Uint8List?>(
      future: inv.foto(p.id),
      builder: (_, s) => s.data == null ? vacio() : imagen(s.data!),
    );
  }
}

/// Pide una foto a la cámara o la galería, ya reducida para no ocupar mucho.
/// Un ticket necesita más detalle ([lado] mayor) para que se lea.
Future<Uint8List?> tomarFoto(BuildContext context, {double lado = 700}) async {
  final origen = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: Marea.espuma,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          ListTile(
            leading: Icon(Icons.photo_camera_rounded, color: Marea.marca),
            title: const Text('Tomar foto'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: Icon(Icons.photo_library_rounded, color: Marea.marca),
            title: const Text('Elegir de la galería'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (origen == null) return null;
  try {
    final x = await ImagePicker().pickImage(
      source: origen,
      maxWidth: lado,
      maxHeight: lado,
      imageQuality: 65,
    );
    return x == null ? null : await x.readAsBytes();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo abrir la cámara. Revisa los permisos de la app.',
          ),
        ),
      );
    }
    return null;
  }
}
