import 'producto.dart';

class LineaCarrito {
  LineaCarrito({this.producto, required this.nombre, required this.precio, this.cantidad = 1});
  final Producto? producto; // null: artículo suelto, fuera del inventario
  final String nombre;
  double precio;
  int cantidad;
  double get total => precio * cantidad;

  /// Se vende más de lo que dice el inventario (se permite, pero se avisa).
  bool get rebasa => producto != null && cantidad > producto!.existencia;
}

/// Lo que se va a cobrar en la venta rápida.
class Carrito {
  final List<LineaCarrito> lineas = [];

  double get total => lineas.fold(0, (a, l) => a + l.total);
  int get piezas => lineas.fold(0, (a, l) => a + l.cantidad);
  bool get vacio => lineas.isEmpty;

  /// Suma una pieza; si el producto ya estaba, aumenta su cantidad.
  LineaCarrito agregar(Producto p) {
    final previa = lineas.where((l) => l.producto?.id == p.id).firstOrNull;
    if (previa != null) {
      previa.cantidad++;
      return previa;
    }
    final l = LineaCarrito(producto: p, nombre: p.nombre, precio: p.precioVenta);
    lineas.insert(0, l);
    return l;
  }

  void suelto(String nombre, double precio) =>
      lineas.insert(0, LineaCarrito(nombre: nombre.trim().isEmpty ? 'Venta' : nombre.trim(), precio: precio));
}

/// La cámara ve el mismo código muchas veces por segundo. Sólo cuenta de nuevo
/// cuando deja de verse un momento (o cuando aparece otro código).
class FiltroLecturas {
  FiltroLecturas({this.pausa = const Duration(milliseconds: 1200)});
  final Duration pausa;
  String? _codigo;
  DateTime? _visto;

  bool acepta(String codigo, DateTime ahora) {
    final nuevo = codigo != _codigo || ahora.difference(_visto!) > pausa;
    _codigo = codigo;
    _visto = ahora;
    return nuevo;
  }
}
