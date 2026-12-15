import 'package:intl/intl.dart';

final _mxn = NumberFormat.currency(locale: 'es_MX', symbol: r'$', decimalDigits: 2);
final _mxn0 = NumberFormat.currency(locale: 'es_MX', symbol: r'$', decimalDigits: 0);
final _compact = NumberFormat.compactCurrency(locale: 'es_MX', symbol: r'$');

String dinero(double v) => _mxn.format(v);
String dineroCorto(double v) =>
    v.abs() >= 100000 ? _compact.format(v) : _mxn0.format(v);
String dineroEje(double v) => _compact.format(v);

const _meses = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio',
  'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'
];

String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
String mesNombre(int m) => _meses[m - 1];
String mesCorto(int m) => cap(_meses[m - 1].substring(0, 3));
String mesAnio(DateTime d) => '${cap(mesNombre(d.month))} ${d.year}';

String fechaLarga(DateTime d) {
  final hoy = DateTime.now();
  final h = DateTime(hoy.year, hoy.month, hoy.day);
  final x = DateTime(d.year, d.month, d.day);
  final diff = h.difference(x).inDays;
  if (diff == 0) return 'Hoy';
  if (diff == 1) return 'Ayer';
  const dias = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
  return '${cap(dias[d.weekday - 1])} ${d.day} de ${mesNombre(d.month)}'
      '${d.year != hoy.year ? ' ${d.year}' : ''}';
}

String fechaCorta(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// 9:05 a. m.
String horaCorta(int h, int m) =>
    '${h % 12 == 0 ? 12 : h % 12}:${m.toString().padLeft(2, '0')} ${h < 12 ? 'a. m.' : 'p. m.'}';

String fechaHora(DateTime d) {
  final h = DateTime.now();
  final manana = DateTime(h.year, h.month, h.day + 1);
  final dia = d.year == manana.year && d.month == manana.month && d.day == manana.day ? 'Mañana' : fechaLarga(d);
  return '$dia, ${horaCorta(d.hour, d.minute)}';
}

String hace(DateTime? t) {
  if (t == null) return 'nunca';
  final s = DateTime.now().difference(t).inSeconds;
  if (s < 10) return 'justo ahora';
  if (s < 60) return 'hace $s s';
  if (s < 3600) return 'hace ${s ~/ 60} min';
  return 'hace ${s ~/ 3600} h';
}
