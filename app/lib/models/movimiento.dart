enum TipoMov { ingreso, gasto }

extension TipoMovX on TipoMov {
  String get etiqueta => this == TipoMov.ingreso ? 'Ingreso' : 'Gasto';
  static TipoMov parse(Object? v) {
    final s = (v ?? '').toString().trim().toLowerCase();
    return s.startsWith('g') || s.startsWith('e') ? TipoMov.gasto : TipoMov.ingreso;
  }
}

/// Un registro de dinero que entra o sale del negocio.
class Movimiento {
  Movimiento({
    required this.id,
    required this.fecha,
    required this.tipo,
    required this.concepto,
    required this.categoria,
    this.contraparte = '',
    this.metodo = '',
    this.pendiente = false,
    required this.monto,
    this.notas = '',
    DateTime? actualizado,
    this.demo = false,
  }) : actualizado = actualizado ?? DateTime.now();

  final String id;
  final DateTime fecha;
  final TipoMov tipo;
  final String concepto;
  final String categoria;
  final String contraparte; // cliente o proveedor
  final String metodo;
  final bool pendiente; // por cobrar / por pagar
  final double monto;
  final String notas;
  final DateTime actualizado;
  final bool demo;

  bool get esIngreso => tipo == TipoMov.ingreso;

  /// Texto de estado igual al de la hoja: Cobrado / Pagado / Pendiente.
  String get estado =>
      pendiente ? 'Pendiente' : (esIngreso ? 'Cobrado' : 'Pagado');

  Movimiento copyWith({
    DateTime? fecha,
    TipoMov? tipo,
    String? concepto,
    String? categoria,
    String? contraparte,
    String? metodo,
    bool? pendiente,
    double? monto,
    String? notas,
  }) =>
      Movimiento(
        id: id,
        fecha: fecha ?? this.fecha,
        tipo: tipo ?? this.tipo,
        concepto: concepto ?? this.concepto,
        categoria: categoria ?? this.categoria,
        contraparte: contraparte ?? this.contraparte,
        metodo: metodo ?? this.metodo,
        pendiente: pendiente ?? this.pendiente,
        monto: monto ?? this.monto,
        notas: notas ?? this.notas,
        demo: demo,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'fecha': fecha.toIso8601String(),
        'tipo': tipo.name,
        'concepto': concepto,
        'categoria': categoria,
        'contraparte': contraparte,
        'metodo': metodo,
        'pendiente': pendiente,
        'monto': monto,
        'notas': notas,
        'actualizado': actualizado.toIso8601String(),
        'demo': demo,
      };

  factory Movimiento.fromJson(Map<String, dynamic> j) => Movimiento(
        id: j['id'] as String,
        fecha: DateTime.parse(j['fecha'] as String),
        tipo: TipoMov.values.byName(j['tipo'] as String),
        concepto: j['concepto'] as String? ?? '',
        categoria: j['categoria'] as String? ?? '',
        contraparte: j['contraparte'] as String? ?? '',
        metodo: j['metodo'] as String? ?? '',
        pendiente: j['pendiente'] as bool? ?? false,
        monto: (j['monto'] as num).toDouble(),
        notas: j['notas'] as String? ?? '',
        actualizado: DateTime.tryParse(j['actualizado'] as String? ?? ''),
        demo: j['demo'] as bool? ?? false,
      );

  // ----- Fila de Google Sheets -----
  // A:ID  B:Fecha  C:Tipo  D:Concepto  E:Categoría  F:Cliente/Proveedor
  // G:Método de pago  H:Estado  I:Monto  J:Notas  K:Actualizado
  static const encabezados = [
    'ID', 'Fecha', 'Tipo', 'Concepto', 'Categoría', 'Cliente / Proveedor',
    'Método de pago', 'Estado', 'Monto', 'Notas', 'Actualizado',
  ];

  List<Object> toRow() => [
        id,
        _iso(fecha),
        tipo.etiqueta,
        _texto(concepto),
        _texto(categoria),
        _texto(contraparte),
        _texto(metodo),
        estado,
        monto,
        _texto(notas),
        actualizado.toIso8601String(),
      ];

  /// Convierte una fila leída de la hoja (UNFORMATTED_VALUE + SERIAL_NUMBER).
  /// Devuelve null si la fila no tiene fecha o monto válidos.
  static Movimiento? fromRow(List<Object?> r, {required String idSiFalta}) {
    Object? at(int i) => i < r.length ? r[i] : null;
    String str(int i) => (at(i) ?? '').toString().trim();
    final fecha = _parseFecha(at(1));
    final monto = _parseNum(at(8));
    if (fecha == null || monto == null) return null;
    final id = str(0).isEmpty ? idSiFalta : str(0);
    final estado = str(7).toLowerCase();
    return Movimiento(
      id: id,
      fecha: fecha,
      tipo: TipoMovX.parse(at(2)),
      concepto: str(3),
      categoria: str(4).isEmpty ? 'Sin categoría' : str(4),
      contraparte: str(5),
      metodo: str(6),
      pendiente: estado.startsWith('pend') || estado.startsWith('por'),
      monto: monto.abs(),
      notas: str(9),
      actualizado: DateTime.tryParse(str(10)),
    );
  }

  /// Evita que Sheets interprete el texto como fórmula o número.
  static String _texto(String t) => RegExp(r'^[=+\-@]').hasMatch(t) ? "'$t" : t;

  static String _iso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static double? _parseNum(Object? v) {
    if (v is num) return v.toDouble();
    if (v == null) return null;
    final s = v.toString().replaceAll(RegExp(r'[^0-9.,\-]'), '');
    if (s.isEmpty) return null;
    return double.tryParse(s.replaceAll(',', ''));
  }

  static DateTime? _parseFecha(Object? v) {
    if (v is num) {
      final base = DateTime(1899, 12, 30);
      return DateTime(base.year, base.month, base.day + v.floor());
    }
    if (v == null) return null;
    final s = v.toString().trim();
    if (s.isEmpty) return null;
    final iso = DateTime.tryParse(s);
    if (iso != null) return iso;
    final m = RegExp(r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})$').firstMatch(s);
    if (m != null) {
      var y = int.parse(m[3]!);
      if (y < 100) y += 2000;
      return DateTime(y, int.parse(m[2]!), int.parse(m[1]!));
    }
    return null;
  }
}
