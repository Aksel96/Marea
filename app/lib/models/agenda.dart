import '../utils/repeticion.dart';

DateTime? _fecha(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// Un gasto que se repite (renta, internet, sueldos…). La app lo registra sola
/// cuando llega su fecha.
class GastoFijo {
  GastoFijo({
    required this.id,
    required this.concepto,
    required this.categoria,
    required this.monto,
    required this.cada,
    required this.proximo,
    int? dia,
    this.metodo = '',
    this.proveedor = '',
    this.yaPagado = false,
    this.avisar = true,
    this.activo = true,
  }) : dia = dia ?? proximo.day;

  final String id;
  final String concepto, categoria, metodo, proveedor;
  final double monto;
  final Repetir cada;

  /// Día del mes elegido; se conserva aunque un mes corto lo recorra (31 → 28).
  final int dia;

  /// La siguiente fecha que falta registrar.
  DateTime proximo;

  /// true: se registra como pagado (domiciliado). false: queda "por pagar".
  final bool yaPagado;
  final bool avisar;
  bool activo;

  /// Siempre el mismo para la misma fecha: evita registrarlo dos veces.
  String idMovimiento(DateTime f) =>
      'mv-$id-${f.year}${f.month.toString().padLeft(2, '0')}${f.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
        'id': id,
        'concepto': concepto,
        'categoria': categoria,
        'metodo': metodo,
        'proveedor': proveedor,
        'monto': monto,
        'cada': cada.name,
        'dia': dia,
        'proximo': proximo.toIso8601String(),
        'yaPagado': yaPagado,
        'avisar': avisar,
        'activo': activo,
      };

  factory GastoFijo.fromJson(Map<String, dynamic> j) => GastoFijo(
        id: j['id'] as String,
        concepto: j['concepto'] as String? ?? '',
        categoria: j['categoria'] as String? ?? 'Otros gastos',
        metodo: j['metodo'] as String? ?? '',
        proveedor: j['proveedor'] as String? ?? '',
        monto: (j['monto'] as num).toDouble(),
        cada: RepetirX.leer(j['cada'], Repetir.mes),
        dia: (j['dia'] as num?)?.toInt(),
        proximo: DateTime.parse(j['proximo'] as String),
        yaPagado: j['yaPagado'] as bool? ?? false,
        avisar: j['avisar'] as bool? ?? true,
        activo: j['activo'] as bool? ?? true,
      );
}

enum TipoNota { nota, pedido, recordatorio }

class Renglon {
  Renglon(this.texto, {this.listo = false});
  String texto;
  bool listo;
  Map<String, dynamic> toJson() => {'t': texto, 'l': listo};
  factory Renglon.fromJson(Map<String, dynamic> j) =>
      Renglon(j['t'] as String? ?? '', listo: j['l'] as bool? ?? false);
}

/// Una nota libre, un pedido de un cliente o un recordatorio.
class Nota {
  Nota({
    required this.id,
    required this.tipo,
    this.titulo = '',
    this.texto = '',
    List<Renglon>? lista,
    this.cliente = '',
    this.telefono = '',
    this.total = 0,
    this.anticipo = 0,
    this.entrega,
    this.recordar,
    this.repetir = Repetir.nunca,
    this.hecha = false,
    this.movimientoId,
    DateTime? creada,
  })  : lista = lista ?? [],
        creada = creada ?? DateTime.now();

  final String id;
  TipoNota tipo;
  String titulo, texto;
  List<Renglon> lista;

  // Sólo pedidos
  String cliente, telefono;
  double total, anticipo;
  DateTime? entrega;

  DateTime? recordar;
  Repetir repetir;
  bool hecha;
  String? movimientoId; // venta registrada al entregar el pedido
  final DateTime creada;

  double get resta => total - anticipo;

  String get nombre => titulo.isNotEmpty
      ? titulo
      : texto.isNotEmpty
          ? texto.split('\n').first
          : lista.isNotEmpty
              ? lista.first.texto
              : switch (tipo) {
                  TipoNota.nota => 'Nota',
                  TipoNota.pedido => cliente.isEmpty ? 'Pedido' : 'Pedido de $cliente',
                  TipoNota.recordatorio => 'Recordatorio',
                };

  Map<String, dynamic> toJson() => {
        'id': id,
        'tipo': tipo.name,
        'titulo': titulo,
        'texto': texto,
        'lista': [for (final r in lista) r.toJson()],
        'cliente': cliente,
        'telefono': telefono,
        'total': total,
        'anticipo': anticipo,
        if (entrega != null) 'entrega': entrega!.toIso8601String(),
        if (recordar != null) 'recordar': recordar!.toIso8601String(),
        'repetir': repetir.name,
        'hecha': hecha,
        if (movimientoId != null) 'mov': movimientoId,
        'creada': creada.toIso8601String(),
      };

  factory Nota.fromJson(Map<String, dynamic> j) => Nota(
        id: j['id'] as String,
        tipo: TipoNota.values.asNameMap()[j['tipo']] ?? TipoNota.nota,
        titulo: j['titulo'] as String? ?? '',
        texto: j['texto'] as String? ?? '',
        lista: [
          for (final r in (j['lista'] as List? ?? const [])) Renglon.fromJson(r as Map<String, dynamic>)
        ],
        cliente: j['cliente'] as String? ?? '',
        telefono: j['telefono'] as String? ?? '',
        total: (j['total'] as num? ?? 0).toDouble(),
        anticipo: (j['anticipo'] as num? ?? 0).toDouble(),
        entrega: _fecha(j['entrega']),
        recordar: _fecha(j['recordar']),
        repetir: RepetirX.leer(j['repetir'], Repetir.nunca),
        hecha: j['hecha'] as bool? ?? false,
        movimientoId: j['mov'] as String?,
        creada: _fecha(j['creada']),
      );
}

/// Preferencias de avisos.
class AjustesAvisos {
  bool diario = false;
  int horaDiaria = 20 * 60; // minutos desde medianoche
  bool respaldo = true; // recordar hacer un respaldo cada mes

  Map<String, dynamic> toJson() => {'diario': diario, 'hora': horaDiaria, 'respaldo': respaldo};

  static AjustesAvisos fromJson(Map<String, dynamic> j) => AjustesAvisos()
    ..diario = j['diario'] as bool? ?? false
    ..horaDiaria = (j['hora'] as num? ?? 20 * 60).toInt()
    ..respaldo = j['respaldo'] as bool? ?? true;
}
