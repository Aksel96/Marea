import '../models/movimiento.dart';

/// Redondea a centavos.
double centavos(double v) => (v * 100).roundToDouble() / 100;

/// El mismo cliente escrito con otras mayúsculas o espacios es el mismo.
String claveNombre(String nombre) => nombre.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Lo que se sabe de un cliente o proveedor a partir de sus movimientos.
class Cuenta {
  Cuenta(this.clave, this.nombre);
  final String clave;
  String nombre; // como se escribió la última vez
  final List<Movimiento> movimientos = []; // del más reciente al más antiguo

  double vendido = 0, comprado = 0; // ya cobrado / ya pagado
  double teDebe = 0, leDebes = 0;
  int ventas = 0, compras = 0;
  DateTime? ultima;

  bool get esCliente => ventas > 0 || teDebe > 0;
  bool get esProveedor => compras > 0 || leDebes > 0;

  /// Pendientes del más antiguo al más reciente: así se abonan.
  List<Movimiento> pendientes({required bool ingreso}) =>
      [for (final m in movimientos.reversed) if (m.pendiente && m.esIngreso == ingreso) m];
}

/// Agrupa los movimientos por cliente o proveedor. Los que no tienen nombre se omiten.
List<Cuenta> agruparCuentas(Iterable<Movimiento> movs) {
  final porClave = <String, Cuenta>{};
  final orden = [...movs]..sort((a, b) => b.fecha.compareTo(a.fecha));
  for (final m in orden) {
    final k = claveNombre(m.contraparte);
    if (k.isEmpty) continue;
    final c = porClave.putIfAbsent(k, () => Cuenta(k, m.contraparte.trim()));
    c.movimientos.add(m);
    c.ultima ??= m.fecha;
    if (m.esIngreso) {
      m.pendiente ? c.teDebe += m.monto : c.vendido += m.monto;
      c.ventas++;
    } else {
      m.pendiente ? c.leDebes += m.monto : c.comprado += m.monto;
      c.compras++;
    }
  }
  for (final c in porClave.values) {
    c.teDebe = centavos(c.teDebe);
    c.leDebes = centavos(c.leDebes);
  }
  // Primero quien debe; luego lo más reciente.
  return porClave.values.toList()
    ..sort((a, b) {
      final d = (b.teDebe + b.leDebes > 0 ? 1 : 0) - (a.teDebe + a.leDebes > 0 ? 1 : 0);
      return d != 0 ? d : b.ultima!.compareTo(a.ultima!);
    });
}

/// Qué cambia al registrar un pago: los pendientes que quedan saldados o
/// reducidos, y los movimientos nuevos por los abonos parciales.
class PlanPago {
  PlanPago(this.cambios, this.nuevos, this.aplicado, this.resta);
  final List<Movimiento> cambios, nuevos;
  final double aplicado, resta; // lo que se usó del pago y lo que sigue pendiente
}

String _dia(DateTime d) => '${d.day}/${d.month}/${d.year}';

/// Reparte un pago entre los pendientes, del más antiguo al más reciente.
/// Un pendiente cubierto completo se marca pagado con la fecha del pago; uno
/// cubierto en parte se queda pendiente con lo que falta y el abono se
/// registra aparte, para que el dinero cuente el día que llegó.
PlanPago planearPago(
  List<Movimiento> pendientes,
  double monto, {
  required DateTime fecha,
  required String metodo,
  required String Function() nuevoId,
}) {
  var queda = centavos(monto);
  final cambios = <Movimiento>[], nuevos = <Movimiento>[];
  for (final m in pendientes) {
    if (queda <= 0) break;
    if (queda >= m.monto - 0.004) {
      final nota = '${m.esIngreso ? 'Venta' : 'Gasto'} del ${_dia(m.fecha)}';
      cambios.add(m.copyWith(
          pendiente: false,
          fecha: fecha,
          metodo: metodo.isEmpty ? null : metodo,
          notas: m.notas.isEmpty ? nota : '${m.notas}\n$nota'));
      queda = centavos(queda - m.monto);
    } else {
      final resta = centavos(m.monto - queda);
      nuevos.add(Movimiento(
        id: nuevoId(),
        fecha: fecha,
        tipo: m.tipo,
        concepto: 'Abono: ${m.concepto}',
        categoria: m.categoria,
        contraparte: m.contraparte,
        metodo: metodo,
        monto: queda,
        notas: 'Abono a ${m.esIngreso ? 'la venta' : 'el gasto'} del ${_dia(m.fecha)} · quedan ${resta.toStringAsFixed(2)}',
      ));
      final nota = 'Abono de ${queda.toStringAsFixed(2)} el ${_dia(fecha)}';
      cambios.add(m.copyWith(monto: resta, notas: m.notas.isEmpty ? nota : '${m.notas}\n$nota'));
      queda = 0;
    }
  }
  final total = pendientes.fold<double>(0, (a, m) => a + m.monto);
  final aplicado = centavos(monto - queda);
  return PlanPago(cambios, nuevos, aplicado, centavos(total - aplicado));
}

/// Reparte un descuento entre varios importes en proporción a cada uno.
/// El último absorbe el redondeo, para que la suma cuadre al centavo.
List<double> repartirDescuento(List<double> importes, double descuento) {
  final total = importes.fold<double>(0, (a, b) => a + b);
  if (importes.isEmpty || total <= 0 || descuento <= 0) return [...importes];
  final d = descuento.clamp(0, total).toDouble();
  final res = <double>[];
  var usado = 0.0;
  for (var i = 0; i < importes.length; i++) {
    final parte = i == importes.length - 1 ? centavos(d - usado) : centavos(d * importes[i] / total);
    usado = centavos(usado + parte);
    res.add(centavos(importes[i] - parte));
  }
  return res;
}

/// La línea que agrupa en las notas los artículos de una misma venta.
String lineaFolio(String folio) => 'Venta $folio';
final _folio = RegExp(r'^Venta (V-[\w]+)$', multiLine: true);
String? folioDe(Movimiento m) => _folio.firstMatch(m.notas)?.group(1);

bool esEfectivo(String metodo) => metodo.toLowerCase().contains('efectivo');
