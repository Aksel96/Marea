import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/carrito.dart';
import '../models/movimiento.dart';
import '../services/archivo_io.dart'
    if (dart.library.js_interop) '../services/archivo_web.dart';
import '../state/agenda_store.dart';
import '../theme.dart';
import '../utils/cobranza.dart';
import '../utils/cuentas.dart';
import '../utils/format.dart';

class LineaComprobante {
  const LineaComprobante(
    this.descripcion,
    this.importe, {
    this.cantidad,
    this.unitario,
  });
  final String descripcion;
  final double importe;
  final int? cantidad;
  final double? unitario;
}

/// Lo que dice un comprobante de venta o de pago.
class DatosComprobante {
  DatosComprobante({
    required this.negocio,
    required this.titulo,
    required this.folio,
    required this.fecha,
    required this.lineas,
    this.cliente = '',
    this.descuento = 0,
    this.metodo = '',
    this.pendiente = false,
    this.saldo,
  });

  final String negocio, titulo, folio, cliente, metodo;
  final DateTime fecha;
  final List<LineaComprobante> lineas;
  final double descuento;
  final bool pendiente; // la venta quedó por cobrar
  final double? saldo; // lo que el cliente sigue debiendo, si debe algo

  double get subtotal => centavos(lineas.fold(0, (a, l) => a + l.importe));
  double get total => centavos(subtotal - descuento);
  bool get esPago => titulo.contains('pago');

  /// Al terminar una venta rápida: con piezas y precio de cada artículo.
  factory DatosComprobante.deVenta({
    required String negocio,
    required String folio,
    required List<LineaCarrito> lineas,
    double descuento = 0,
    String cliente = '',
    String metodo = '',
    bool pendiente = false,
    double? saldo,
    DateTime? fecha,
  }) => DatosComprobante(
    negocio: negocio,
    titulo: 'Comprobante de venta',
    folio: folio,
    fecha: fecha ?? DateTime.now(),
    lineas: [
      for (final l in lineas)
        LineaComprobante(
          l.nombre,
          centavos(l.total),
          cantidad: l.cantidad,
          unitario: l.precio,
        ),
    ],
    descuento: centavos(descuento),
    cliente: cliente.trim(),
    metodo: metodo,
    pendiente: pendiente,
    saldo: saldo,
  );

  /// De ventas ya registradas (una sola o todas las de un mismo folio).
  factory DatosComprobante.deMovimientos(
    String negocio,
    List<Movimiento> movs, {
    double? saldo,
  }) {
    final m = movs.first;
    return DatosComprobante(
      negocio: negocio,
      titulo: 'Comprobante de venta',
      folio: folioDe(m) ?? 'M-${m.id.replaceFirst('mv-', '').toUpperCase()}',
      fecha: m.fecha,
      lineas: [
        for (final x in movs)
          LineaComprobante(
            x.concepto.isEmpty ? x.categoria : x.concepto,
            x.monto,
          ),
      ],
      cliente: m.contraparte,
      metodo: movs
          .map((x) => x.metodo)
          .firstWhere((x) => x.isNotEmpty, orElse: () => ''),
      pendiente: movs.any((x) => x.pendiente),
      saldo: saldo,
    );
  }

  /// Después de registrar un pago o un abono.
  factory DatosComprobante.dePago({
    required String negocio,
    required String cliente,
    required PlanPago plan,
    required String metodo,
    required double saldo,
    DateTime? fecha,
  }) => DatosComprobante(
    negocio: negocio,
    titulo: 'Comprobante de pago',
    folio:
        'P-${(plan.nuevos.firstOrNull ?? plan.cambios.first).id.replaceFirst('mv-', '').toUpperCase()}',
    fecha: fecha ?? DateTime.now(),
    lineas: [
      for (final m in plan.cambios)
        if (!m.pendiente) LineaComprobante('Pago: ${m.concepto}', m.monto),
      for (final m in plan.nuevos) LineaComprobante(m.concepto, m.monto),
    ],
    cliente: cliente,
    metodo: metodo,
    saldo: saldo,
  );

  /// Versión en texto, para mandarla por WhatsApp.
  String texto() {
    final b = StringBuffer();
    if (negocio.isNotEmpty) b.writeln('*$negocio*');
    b.writeln('$titulo $folio');
    b.writeln(
      [
        fechaCorta(fecha),
        if (cliente.isNotEmpty) 'Cliente: $cliente',
      ].join(' · '),
    );
    b.writeln();
    for (final l in lineas) {
      final piezas = (l.cantidad ?? 1) > 1 ? ' × ${l.cantidad}' : '';
      b.writeln('• ${l.descripcion}$piezas  ${dinero(l.importe)}');
    }
    if (descuento > 0) b.writeln('Descuento  −${dinero(descuento)}');
    b.writeln('*${esPago ? 'Pagaste' : 'Total'}: ${dinero(total)}*');
    if (pendiente) {
      b.writeln('Pendiente de pago');
    } else if (metodo.isNotEmpty) {
      b.writeln('Pagado con ${metodo.toLowerCase()}');
    }
    if (saldo != null && saldo! > 0) {
      b.writeln('Saldo pendiente: ${dinero(saldo!)}');
    }
    b.writeln();
    b.write('¡Gracias${esPago ? '' : ' por tu compra'}!');
    return b.toString();
  }
}

Future<void> abrirComprobante(BuildContext context, DatosComprobante d) =>
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ComprobantePage(datos: d)));

class ComprobantePage extends StatefulWidget {
  const ComprobantePage({super.key, required this.datos});
  final DatosComprobante datos;
  @override
  State<ComprobantePage> createState() => _ComprobantePageState();
}

class _ComprobantePageState extends State<ComprobantePage> {
  final _clave = GlobalKey();
  bool _ocupado = false;

  Future<void> _imagen() async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final b =
          _clave.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      await entregarArchivo(
        png!.buffer.asUint8List(),
        'comprobante-${widget.datos.folio}.png',
        tipo: 'image/png',
        compartir: true,
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No se pudo crear la imagen. Envíalo como texto.'),
        ),
      );
    }
    if (mounted) setState(() => _ocupado = false);
  }

  Future<void> _whatsapp() async {
    final tel = context.read<AgendaStore>().telefono(widget.datos.cliente);
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(
        enlaceWhatsApp(tel, widget.datos.texto()),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo abrir WhatsApp.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Comprobante')),
    body: Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Center(
              child: RepaintBoundary(
                key: _clave,
                child: VistaComprobante(datos: widget.datos),
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('comprobante-texto'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52),
                      ),
                      onPressed: _whatsapp,
                      icon: const Icon(Icons.chat_rounded),
                      label: const Text('Como texto'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('comprobante-imagen'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 52),
                      ),
                      onPressed: _ocupado ? null : _imagen,
                      icon: const Icon(Icons.image_rounded),
                      label: const Text('Imagen'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// El comprobante tal como se ve en la imagen que se comparte.
class VistaComprobante extends StatelessWidget {
  const VistaComprobante({super.key, required this.datos});
  final DatosComprobante datos;

  @override
  Widget build(BuildContext context) {
    final d = datos;
    final gris = TextStyle(color: Marea.gris, fontSize: 13);
    Widget fila(String a, String b, {TextStyle? estilo}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(a, style: estilo)),
          const SizedBox(width: 12),
          Text(
            b,
            style: (estilo ?? const TextStyle()).copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
    return Container(
      constraints: const BoxConstraints(maxWidth: 360),
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Marea.linea),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            d.negocio.isEmpty ? 'Mi negocio' : d.negocio,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Marea.marca,
            ),
          ),
          const SizedBox(height: 2),
          Text(d.titulo, textAlign: TextAlign.center, style: gris),
          const SizedBox(height: 14),
          fila('Folio ${d.folio}', fechaCorta(d.fecha), estilo: gris),
          if (d.cliente.isNotEmpty) fila('Cliente', d.cliente, estilo: gris),
          Divider(height: 24, color: Marea.linea),
          for (final l in d.lineas)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.descripcion,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if ((l.cantidad ?? 1) > 1 && l.unitario != null)
                          Text(
                            '${l.cantidad} × ${dinero(l.unitario!)}',
                            style: gris,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    dinero(l.importe),
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          Divider(height: 24, color: Marea.linea),
          if (d.descuento > 0) ...[
            fila('Subtotal', dinero(d.subtotal), estilo: gris),
            fila('Descuento', '−${dinero(d.descuento)}', estilo: gris),
          ],
          fila(
            d.esPago ? 'Pagaste' : 'Total',
            dinero(d.total),
            estilo: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: d.pendiente ? Marea.pendienteSuave : Marea.ingresoSuave,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                d.pendiente
                    ? 'Pendiente de pago'
                    : (d.metodo.isEmpty
                          ? 'Pagado'
                          : 'Pagado con ${d.metodo.toLowerCase()}'),
                style: TextStyle(
                  color: d.pendiente ? Marea.pendiente : Marea.ingreso,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
          ),
          if (d.saldo != null && d.saldo! > 0) ...[
            const SizedBox(height: 8),
            fila(
              'Saldo pendiente',
              dinero(d.saldo!),
              estilo: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            '¡Gracias${d.esPago ? '' : ' por tu compra'}!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Este comprobante no es una factura.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Marea.gris, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
