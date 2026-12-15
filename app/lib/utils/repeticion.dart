enum Repetir { nunca, dia, semana, quincena, mes, anio }

extension RepetirX on Repetir {
  String get etiqueta => switch (this) {
        Repetir.nunca => 'No se repite',
        Repetir.dia => 'Cada día',
        Repetir.semana => 'Cada semana',
        Repetir.quincena => 'Cada quincena',
        Repetir.mes => 'Cada mes',
        Repetir.anio => 'Cada año',
      };

  static Repetir leer(Object? v, Repetir siFalta) => Repetir.values.asNameMap()[v] ?? siFalta;
}

int ultimoDia(int anio, int mes) => DateTime(anio, mes + 1, 0).day;

/// La fecha que sigue después de [f]. [dia] es el día del mes original, para
/// que el 31 de enero siga siendo fin de mes en febrero y 31 en marzo.
/// La quincena es el 15 y el último día del mes.
DateTime siguienteFecha(DateTime f, Repetir r, {int? dia}) {
  DateTime con(int a, int m, int d) {
    final base = DateTime(a, m);
    final fin = ultimoDia(base.year, base.month);
    return DateTime(base.year, base.month, d > fin ? fin : d, f.hour, f.minute);
  }

  final d = dia ?? f.day;
  return switch (r) {
    Repetir.nunca => f,
    Repetir.dia => DateTime(f.year, f.month, f.day + 1, f.hour, f.minute),
    Repetir.semana => DateTime(f.year, f.month, f.day + 7, f.hour, f.minute),
    Repetir.quincena => f.day < 15
        ? con(f.year, f.month, 15)
        : f.day < ultimoDia(f.year, f.month)
            ? con(f.year, f.month, 31)
            : con(f.year, f.month + 1, 15),
    Repetir.mes => con(f.year, f.month + 1, d),
    Repetir.anio => con(f.year + 1, f.month, d),
  };
}

/// La primera fecha de la serie que cae después de [limite].
DateTime siguienteDespuesDe(DateTime f, Repetir r, DateTime limite, {int? dia}) {
  if (r == Repetir.nunca) return f;
  final d = dia ?? f.day;
  var x = f;
  while (!x.isAfter(limite)) {
    x = siguienteFecha(x, r, dia: d);
  }
  return x;
}
