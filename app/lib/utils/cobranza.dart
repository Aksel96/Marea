import '../models/movimiento.dart';
import 'format.dart';

/// Deja el teléfono como lo pide WhatsApp: sólo dígitos y con clave de país.
/// Los de 10 dígitos se toman como de México. Null si no parece un teléfono.
String? telefonoWhatsApp(String t) {
  var d = t.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('00')) d = d.substring(2);
  if (d.length == 10) return '52$d';
  // 52 1 + 10 dígitos: formato anterior de celulares en México.
  if (d.length == 13 && d.startsWith('521')) return '52${d.substring(3)}';
  return d.length >= 11 && d.length <= 15 ? d : null;
}

/// Abre WhatsApp con el mensaje escrito; sin teléfono, deja elegir el contacto.
Uri enlaceWhatsApp(String telefono, String mensaje) =>
    Uri.parse('https://wa.me/${telefonoWhatsApp(telefono) ?? ''}?text=${Uri.encodeComponent(mensaje)}');

/// Para cobrar de una vez todo lo que debe un cliente.
String mensajeCobroTotal(String cliente, double total, String negocio) {
  final nombre = cliente.trim().split(' ').first;
  return 'Hola${nombre.isEmpty ? '' : ' $nombre'}, '
      '${negocio.isEmpty ? '' : 'te escribo de $negocio. '}'
      'Te recuerdo con gusto tu saldo pendiente de ${dinero(total)}. '
      '¡Muchas gracias!';
}

String mensajeCobro(Movimiento m, String negocio) {
  final nombre = m.contraparte.trim().split(' ').first;
  return 'Hola${nombre.isEmpty ? '' : ' $nombre'}, '
      '${negocio.isEmpty ? '' : 'te escribo de $negocio. '}'
      'Te recuerdo con gusto tu pago pendiente de ${dinero(m.monto)}'
      '${m.concepto.isEmpty ? '' : ' por ${m.concepto}'} (${fechaCorta(m.fecha)}). '
      '¡Muchas gracias!';
}
