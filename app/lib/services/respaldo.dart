import 'dart:convert';
import 'dart:typed_data';

import '../models/catalogos.dart';
import '../models/movimiento.dart';
import '../models/producto.dart';
import '../models/surtido.dart';
import '../state/agenda_store.dart';
import '../state/caja_store.dart';
import '../state/finanzas_store.dart';
import '../state/inventario_store.dart';
import '../state/surtir_store.dart';
import '../state/tickets_store.dart';
import '../utils/repeticion.dart';

/// Un respaldo ya leído y validado, listo para restaurarse.
class Respaldo {
  Respaldo._(this.fecha, this.negocio, this.cat, this.movimientos, this.productos, this.surtidos, this.agenda,
      this.fotos, this.tickets, this.cortes);

  final DateTime fecha;
  final String negocio;
  final Catalogos cat;
  final List<Movimiento> movimientos;
  final List<Producto> productos;
  final List<Surtido> surtidos;
  final DatosAgenda agenda;
  final Map<String, Uint8List> fotos, tickets;
  final List<Corte> cortes;

  static const version = 1;

  /// Lee todo antes de tocar nada: un archivo dañado no deja datos a medias.
  factory Respaldo.leer(Uint8List bytes) {
    final Map<String, dynamic> j;
    try {
      j = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    } catch (_) {
      throw const FormatException('Ese archivo no es un respaldo de MARÉA.');
    }
    if (j['app'] != 'marea') throw const FormatException('Ese archivo no es un respaldo de MARÉA.');
    if ((j['version'] as num? ?? 0) > version) {
      throw const FormatException('Ese respaldo es de una versión más nueva. Actualiza la app e inténtalo de nuevo.');
    }
    try {
      List<T> lista<T>(String k, T Function(Map<String, dynamic>) f) =>
          [for (final x in (j[k] as List? ?? const [])) f(x as Map<String, dynamic>)];
      Map<String, Uint8List> imagenes(String k) => {
            for (final e in (j[k] as Map? ?? const {}).entries) e.key as String: base64Decode(e.value as String)
          };
      final productos = lista('productos', Producto.fromJson);
      // El ID da nombre al archivo de la foto: sólo letras, números y guiones.
      if (productos.any((p) => !RegExp(r'^[\w-]{1,80}$').hasMatch(p.id))) throw const FormatException();
      final agenda = DatosAgenda.fromJson(j['agenda'] as Map<String, dynamic>? ?? const {});
      // Un gasto fijo que no avanza de fecha se registraría sin parar.
      if (agenda.fijos.any((g) => g.cada == Repetir.nunca)) throw const FormatException();
      return Respaldo._(
        DateTime.parse(j['fecha'] as String),
        j['negocio'] as String? ?? '',
        Catalogos.fromJson(j['catalogos'] as Map<String, dynamic>),
        lista('movimientos', Movimiento.fromJson),
        productos,
        lista('surtidos', Surtido.fromJson),
        agenda,
        imagenes('fotos'),
        imagenes('tickets'),
        CajaStore.leer(j['caja']),
      );
    } catch (_) {
      throw const FormatException('El respaldo está dañado o incompleto. No se cambió nada.');
    }
  }
}

class ServicioRespaldo {
  ServicioRespaldo(this.finanzas, this.surtir, this.inventario, this.agenda, this.tickets, {this.caja});
  final FinanzasStore finanzas;
  final SurtirStore surtir;
  final InventarioStore inventario;
  final AgendaStore agenda;
  final TicketsStore tickets;
  final CajaStore? caja;

  Future<Uint8List> crear() async {
    final fotos = <String, String>{}, comprobantes = <String, String>{};
    for (final p in inventario.productos.where((p) => p.tieneFoto).toList()) {
      final b = await inventario.foto(p.id);
      if (b != null) fotos[p.id] = base64Encode(b);
    }
    for (final id in tickets.ids.toList()) {
      final b = await tickets.leer(id);
      if (b != null) comprobantes[id] = base64Encode(b);
    }
    return utf8.encode(jsonEncode({
      'app': 'marea',
      'version': Respaldo.version,
      'fecha': DateTime.now().toIso8601String(),
      'negocio': finanzas.negocio,
      'catalogos': finanzas.cat.toJson(),
      'movimientos': [for (final m in finanzas.movimientos) if (!m.demo) m.toJson()],
      'productos': [for (final p in inventario.productos) p.toJson()],
      'surtidos': surtir.exportar(),
      'agenda': agenda.exportar(),
      if (caja != null) 'caja': caja!.exportar(),
      'fotos': fotos,
      'tickets': comprobantes,
    }));
  }

  static String nombreArchivo(DateTime f) =>
      'marea-respaldo-${f.year}-${f.month.toString().padLeft(2, '0')}-${f.day.toString().padLeft(2, '0')}.json';

  /// Agrega lo que falte; no borra ni reemplaza nada de lo que ya hay.
  Future<({int movimientos, int productos, int notas, int fotosPerdidas})> restaurar(Respaldo r) async {
    final m = await finanzas.restaurar(r.movimientos, negocio: r.negocio, cat: r.cat);
    final p = await inventario.restaurar(r.productos, r.fotos);
    await surtir.restaurar(r.surtidos);
    await caja?.restaurar(r.cortes);
    var perdidas = r.fotos.keys.where((id) => !(inventario.porId(id)?.tieneFoto ?? true)).length;
    for (final e in r.tickets.entries) {
      if (!tickets.tiene(e.key) && !await tickets.poner(e.key, e.value)) perdidas++;
    }
    // Al final: así los gastos fijos ya encuentran los movimientos que crearon.
    final n = await agenda.restaurar(r.agenda);
    return (movimientos: m, productos: p, notas: n, fotosPerdidas: perdidas);
  }
}
