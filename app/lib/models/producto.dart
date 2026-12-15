/// Una compra de piezas de un producto (un "lote"): cuándo, cuántas y a qué costo.
class LoteCompra {
  LoteCompra({
    required this.id,
    required this.fecha,
    required this.cantidad,
    required this.costoUnitario,
    this.proveedor = '',
    this.movimientoId,
  });

  final String id;
  final DateTime fecha;
  final int cantidad;
  final double costoUnitario;
  final String proveedor;
  final String? movimientoId; // gasto registrado por esta compra (si se registró)

  double get total => cantidad * costoUnitario;

  Map<String, dynamic> toJson() => {
        'id': id,
        'fecha': fecha.toIso8601String(),
        'cantidad': cantidad,
        'costo': costoUnitario,
        'proveedor': proveedor,
        if (movimientoId != null) 'mov': movimientoId,
      };

  factory LoteCompra.fromJson(Map<String, dynamic> j) => LoteCompra(
        id: j['id'] as String,
        fecha: DateTime.parse(j['fecha'] as String),
        cantidad: (j['cantidad'] as num).toInt(),
        costoUnitario: (j['costo'] as num).toDouble(),
        proveedor: j['proveedor'] as String? ?? '',
        movimientoId: j['mov'] as String?,
      );
}

/// Una venta de piezas de un producto.
class VentaProducto {
  VentaProducto({
    required this.id,
    required this.fecha,
    required this.cantidad,
    required this.precioUnitario,
    this.movimientoId,
  });

  final String id;
  final DateTime fecha;
  final int cantidad;
  final double precioUnitario;
  final String? movimientoId; // ingreso registrado en Movimientos

  double get total => cantidad * precioUnitario;

  Map<String, dynamic> toJson() => {
        'id': id,
        'fecha': fecha.toIso8601String(),
        'cantidad': cantidad,
        'precio': precioUnitario,
        if (movimientoId != null) 'mov': movimientoId,
      };

  factory VentaProducto.fromJson(Map<String, dynamic> j) => VentaProducto(
        id: j['id'] as String,
        fecha: DateTime.parse(j['fecha'] as String),
        cantidad: (j['cantidad'] as num).toInt(),
        precioUnitario: (j['precio'] as num).toDouble(),
        movimientoId: j['mov'] as String?,
      );
}

/// Un producto (prenda, artículo…) del inventario.
class Producto {
  Producto({
    required this.id,
    required this.nombre,
    this.codigo = '',
    this.categoria = '',
    this.talla = '',
    this.color = '',
    required this.precioVenta,
    this.notas = '',
    this.tieneFoto = false,
    List<LoteCompra>? lotes,
    List<VentaProducto>? ventas,
    DateTime? creado,
  })  : lotes = lotes ?? [],
        ventas = ventas ?? [],
        creado = creado ?? DateTime.now();

  final String id;
  String nombre;
  String codigo; // código de barras (EAN, UPC, Code128…)
  String categoria;
  String talla;
  String color;
  double precioVenta; // precio ofertado
  String notas;
  bool tieneFoto;
  final List<LoteCompra> lotes;
  final List<VentaProducto> ventas;
  final DateTime creado;

  int get comprados => lotes.fold(0, (a, l) => a + l.cantidad);
  int get vendidos => ventas.fold(0, (a, v) => a + v.cantidad);
  int get existencia => comprados - vendidos;
  bool get agotado => existencia <= 0;

  /// Costo de la compra más reciente (el que se usa para calcular margen).
  double get costoActual {
    if (lotes.isEmpty) return 0;
    final l = [...lotes]..sort((a, b) => b.fecha.compareTo(a.fecha));
    return l.first.costoUnitario;
  }

  /// Costo promedio ponderado de todo lo comprado.
  double get costoPromedio {
    final n = comprados;
    if (n == 0) return 0;
    return lotes.fold<double>(0, (a, l) => a + l.total) / n;
  }

  DateTime? get ultimaCompra {
    if (lotes.isEmpty) return null;
    return lotes.map((l) => l.fecha).reduce((a, b) => a.isAfter(b) ? a : b);
  }

  /// Ganancia por pieza al precio ofertado.
  double get gananciaUnitaria => precioVenta - costoActual;

  /// Margen sobre el precio de venta (0.4 = 40 %).
  double get margen => precioVenta <= 0 ? 0 : gananciaUnitaria / precioVenta;

  /// Lo invertido en las piezas que siguen en existencia (a costo promedio).
  double get valorCosto => existencia <= 0 ? 0 : existencia * costoPromedio;

  /// Lo que valen las piezas en existencia al precio ofertado.
  double get valorVenta => existencia <= 0 ? 0 : existencia * precioVenta;

  double get totalVendido => ventas.fold(0, (a, v) => a + v.total);

  /// Días desde la última compra (para detectar mercancía estancada).
  int? get diasSinMoverse {
    final ultima = [
      ultimaCompra,
      if (ventas.isNotEmpty) ventas.map((v) => v.fecha).reduce((a, b) => a.isAfter(b) ? a : b),
    ].whereType<DateTime>();
    if (ultima.isEmpty) return null;
    final d = ultima.reduce((a, b) => a.isAfter(b) ? a : b);
    return DateTime.now().difference(d).inDays;
  }

  String get descripcionCorta => [
        if (talla.isNotEmpty) 'Talla $talla',
        if (color.isNotEmpty) color,
        if (categoria.isNotEmpty) categoria,
      ].join(' · ');

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'codigo': codigo,
        'categoria': categoria,
        'talla': talla,
        'color': color,
        'precioVenta': precioVenta,
        'notas': notas,
        'foto': tieneFoto,
        'lotes': [for (final l in lotes) l.toJson()],
        'ventas': [for (final v in ventas) v.toJson()],
        'creado': creado.toIso8601String(),
      };

  factory Producto.fromJson(Map<String, dynamic> j) => Producto(
        id: j['id'] as String,
        nombre: j['nombre'] as String? ?? '',
        codigo: j['codigo'] as String? ?? '',
        categoria: j['categoria'] as String? ?? '',
        talla: j['talla'] as String? ?? '',
        color: j['color'] as String? ?? '',
        precioVenta: (j['precioVenta'] as num? ?? 0).toDouble(),
        notas: j['notas'] as String? ?? '',
        tieneFoto: j['foto'] as bool? ?? false,
        lotes: [
          for (final l in (j['lotes'] as List? ?? const []))
            LoteCompra.fromJson(l as Map<String, dynamic>)
        ],
        ventas: [
          for (final v in (j['ventas'] as List? ?? const []))
            VentaProducto.fromJson(v as Map<String, dynamic>)
        ],
        creado: DateTime.tryParse(j['creado'] as String? ?? ''),
      );
}
