import 'package:material_ui/material_ui.dart';

/// Listas editables (equivalente a la hoja CATÁLOGOS).
class Catalogos {
  Catalogos({
    required this.ingresos,
    required this.gastos,
    required this.metodos,
  });

  List<String> ingresos;
  List<String> gastos;
  List<String> metodos;

  factory Catalogos.porDefecto() => Catalogos(
        ingresos: [
          'Ventas de productos',
          'Servicios',
          'Pedidos en línea',
          'Anticipos',
          'Otros ingresos',
        ],
        gastos: [
          'Insumos y mercancía',
          'Renta',
          'Sueldos y apoyos',
          'Luz, agua e internet',
          'Publicidad',
          'Envíos y transporte',
          'Comisiones y bancos',
          'Mantenimiento',
          'Otros gastos',
        ],
        metodos: ['Efectivo', 'Transferencia', 'Tarjeta', 'Mercado Pago', 'Otro'],
      );

  Map<String, dynamic> toJson() =>
      {'ingresos': ingresos, 'gastos': gastos, 'metodos': metodos};

  factory Catalogos.fromJson(Map<String, dynamic> j) => Catalogos(
        ingresos: List<String>.from(j['ingresos'] as List),
        gastos: List<String>.from(j['gastos'] as List),
        metodos: List<String>.from(j['metodos'] as List),
      );
}

/// Ícono amigable según el nombre de la categoría.
IconData iconoCategoria(String c) {
  final s = c.toLowerCase();
  bool has(List<String> k) => k.any(s.contains);
  if (has(['venta', 'producto'])) return Icons.storefront_rounded;
  if (has(['servicio'])) return Icons.handshake_rounded;
  if (has(['línea', 'linea', 'online', 'pedido'])) return Icons.shopping_bag_rounded;
  if (has(['anticipo'])) return Icons.savings_rounded;
  if (has(['insumo', 'mercanc', 'material', 'inventario'])) return Icons.inventory_2_rounded;
  if (has(['renta', 'local', 'alquiler'])) return Icons.home_work_rounded;
  if (has(['sueldo', 'nómina', 'nomina', 'apoyo', 'personal'])) return Icons.groups_rounded;
  if (has(['luz', 'agua', 'internet', 'teléfono'])) return Icons.bolt_rounded;
  if (has(['publicidad', 'marketing', 'anuncio'])) return Icons.campaign_rounded;
  if (has(['envío', 'envio', 'transporte', 'gasolina'])) return Icons.local_shipping_rounded;
  if (has(['comisi', 'banco'])) return Icons.account_balance_rounded;
  if (has(['manten', 'reparac'])) return Icons.build_rounded;
  if (has(['comida', 'alimento'])) return Icons.restaurant_rounded;
  return Icons.label_rounded;
}
