import 'dart:math';

import 'package:uuid/uuid.dart';

import '../models/movimiento.dart';

/// Datos ficticios, claramente marcados como demostración.
List<Movimiento> datosDemo() {
  final r = Random(7);
  const uuid = Uuid();
  final hoy = DateTime.now();
  final lista = <Movimiento>[];
  double redondo(double v) => (v / 10).round() * 10.0;

  void add(DateTime f, TipoMov t, String concepto, String cat, double monto,
      {String metodo = 'Efectivo', String quien = '', bool pendiente = false}) {
    if (f.isAfter(hoy)) return;
    lista.add(Movimiento(
      id: 'mv-${uuid.v4().substring(0, 8)}',
      fecha: f,
      tipo: t,
      concepto: concepto,
      categoria: cat,
      contraparte: quien,
      metodo: metodo,
      pendiente: pendiente,
      monto: redondo(monto),
      demo: true,
    ));
  }

  const clientes = ['Laura M.', 'Oficinas Roble', 'Diego P.', 'Fer & Ana', 'Colegio Sol'];
  for (var k = 5; k >= 0; k--) {
    final mes = DateTime(hoy.year, hoy.month - k, 1);
    final dias = DateTime(mes.year, mes.month + 1, 0).day;
    final temporada = 1 + (5 - k) * 0.05;
    for (var d = 1; d <= dias; d += 2 + r.nextInt(2)) {
      add(DateTime(mes.year, mes.month, d), TipoMov.ingreso, 'Ventas de mostrador',
          'Ventas de productos', (1400 + r.nextInt(2200)) * temporada,
          metodo: r.nextBool() ? 'Efectivo' : 'Tarjeta');
    }
    for (var i = 0; i < 3; i++) {
      final actual = k == 0 && i == 0;
      add(DateTime(mes.year, mes.month, 5 + i * 8), TipoMov.ingreso,
          'Pedido de pastel para evento', 'Servicios', 1800 + r.nextInt(2400).toDouble(),
          metodo: 'Transferencia', quien: clientes[r.nextInt(clientes.length)], pendiente: actual);
    }
    add(DateTime(mes.year, mes.month, 12), TipoMov.ingreso, 'Pedidos por WhatsApp',
        'Pedidos en línea', 2100 + r.nextInt(1800).toDouble(), metodo: 'Mercado Pago');
    add(DateTime(mes.year, mes.month, 1), TipoMov.gasto, 'Renta del local', 'Renta', 6500,
        metodo: 'Transferencia', quien: 'Arrendador');
    for (var s = 3; s <= dias; s += 7) {
      add(DateTime(mes.year, mes.month, s), TipoMov.gasto, 'Compra de insumos',
          'Insumos y mercancía', 1700 + r.nextInt(1500).toDouble(),
          metodo: 'Tarjeta', quien: 'Central de abasto');
    }
    add(DateTime(mes.year, mes.month, 15), TipoMov.gasto, 'Apoyo quincenal', 'Sueldos y apoyos', 3200);
    add(DateTime(mes.year, mes.month, dias), TipoMov.gasto, 'Apoyo quincenal', 'Sueldos y apoyos', 3200);
    add(DateTime(mes.year, mes.month, 9), TipoMov.gasto, 'Luz e internet', 'Luz, agua e internet',
        880 + r.nextInt(300).toDouble(), metodo: 'Transferencia');
    add(DateTime(mes.year, mes.month, 18), TipoMov.gasto, 'Anuncio en Instagram', 'Publicidad',
        350 + r.nextInt(500).toDouble(), metodo: 'Tarjeta');
    add(DateTime(mes.year, mes.month, 22), TipoMov.gasto, 'Comisión terminal', 'Comisiones y bancos',
        240 + r.nextInt(160).toDouble(), metodo: 'Transferencia');
    if (k == 0) {
      add(DateTime(mes.year, mes.month, min(hoy.day, 20)), TipoMov.gasto, 'Factura de empaques',
          'Insumos y mercancía', 1450, metodo: 'Transferencia', quien: 'Empaques del Bajío', pendiente: true);
    }
  }
  lista.sort((a, b) => b.fecha.compareTo(a.fecha));
  return lista;
}
