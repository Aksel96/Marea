/// Una compra hecha durante un surtido (salida a comprar mercancía).
class CompraSurtido {
  CompraSurtido({
    required this.id,
    required this.concepto,
    required this.monto,
    this.proveedor = '',
    this.cantidad = '',
    DateTime? hora,
  }) : hora = hora ?? DateTime.now();

  final String id;
  final String concepto;
  final double monto;
  final String proveedor;
  final String cantidad; // texto libre: "3 cajas", "10 kg"…
  final DateTime hora;

  Map<String, dynamic> toJson() => {
        'id': id,
        'concepto': concepto,
        'monto': monto,
        'proveedor': proveedor,
        'cantidad': cantidad,
        'hora': hora.toIso8601String(),
      };

  factory CompraSurtido.fromJson(Map<String, dynamic> j) => CompraSurtido(
        id: j['id'] as String,
        concepto: j['concepto'] as String? ?? '',
        monto: (j['monto'] as num).toDouble(),
        proveedor: j['proveedor'] as String? ?? '',
        cantidad: j['cantidad'] as String? ?? '',
        hora: DateTime.tryParse(j['hora'] as String? ?? ''),
      );
}

/// Un "surtido": sales con cierto dinero a comprar mercancía y vas anotando
/// cada compra para saber cuánto te queda.
class Surtido {
  Surtido({
    required this.id,
    required this.inicial,
    DateTime? inicio,
    this.fin,
    List<CompraSurtido>? compras,
    this.nota = '',
    this.movimientoId,
  })  : inicio = inicio ?? DateTime.now(),
        compras = compras ?? [];

  final String id;
  double inicial; // con cuánto saliste
  final DateTime inicio;
  DateTime? fin; // null mientras está en curso
  final List<CompraSurtido> compras;
  String nota;
  String? movimientoId; // gasto registrado al terminar (si se registró)

  bool get activo => fin == null;
  double get gastado => compras.fold(0, (a, c) => a + c.monto);
  double get restante => inicial - gastado;
  bool get excedido => restante < 0;

  /// Fracción usada del dinero inicial (0..1, o más si te pasaste).
  double get avance => inicial <= 0 ? (gastado > 0 ? 1 : 0) : gastado / inicial;

  Map<String, dynamic> toJson() => {
        'id': id,
        'inicial': inicial,
        'inicio': inicio.toIso8601String(),
        if (fin != null) 'fin': fin!.toIso8601String(),
        'compras': [for (final c in compras) c.toJson()],
        'nota': nota,
        if (movimientoId != null) 'movimientoId': movimientoId,
      };

  factory Surtido.fromJson(Map<String, dynamic> j) => Surtido(
        id: j['id'] as String,
        inicial: (j['inicial'] as num).toDouble(),
        inicio: DateTime.tryParse(j['inicio'] as String? ?? ''),
        fin: j['fin'] == null ? null : DateTime.tryParse(j['fin'] as String),
        compras: [
          for (final c in (j['compras'] as List? ?? const []))
            CompraSurtido.fromJson(c as Map<String, dynamic>)
        ],
        nota: j['nota'] as String? ?? '',
        movimientoId: j['movimientoId'] as String?,
      );
}
