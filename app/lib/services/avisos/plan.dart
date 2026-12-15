import '../../models/agenda.dart';
import '../../models/movimiento.dart';
import '../../utils/format.dart';
import '../../utils/repeticion.dart';

/// Una notificación por programar en el teléfono.
class Aviso {
  const Aviso(this.cuando, this.titulo, this.texto, {this.repetir = Repetir.nunca});
  final DateTime cuando;
  final String titulo, texto;

  /// Sólo día, semana, mes o año: los repite el propio teléfono.
  final Repetir repetir;

  String get huella => '${cuando.toIso8601String()}|${repetir.name}|$titulo|$texto';
}

/// iPhone admite 64 avisos programados por app: se dejan los más próximos.
const maxAvisos = 50;

/// Calcula todos los avisos futuros a partir de lo que hay guardado.
List<Aviso> planearAvisos({
  required DateTime ahora,
  required List<Nota> notas,
  required List<GastoFijo> fijos,
  required List<Movimiento> movimientos,
  required Map<String, DateTime> cobros,
  required AjustesAvisos ajustes,
  DateTime? ultimoRespaldo,
}) {
  final r = <Aviso>[];
  void poner(Aviso a) {
    if (a.cuando.isAfter(ahora)) r.add(a);
  }

  for (final n in notas) {
    if (n.hecha || n.recordar == null) continue;
    final titulo = switch (n.tipo) {
      TipoNota.pedido => 'Pedido: ${n.nombre}',
      _ => n.nombre,
    };
    final texto = n.tipo == TipoNota.pedido
        ? [
            if (n.cliente.isNotEmpty) n.cliente,
            if (n.entrega != null) 'Entrega: ${fechaCorta(n.entrega!)}',
            if (n.resta > 0) 'Resta ${dinero(n.resta)}',
          ].join(' · ')
        : (n.texto == n.nombre ? '' : n.texto);
    if (n.repetir == Repetir.quincena) {
      // El teléfono no sabe repetir quincenas: se programan las siguientes.
      var f = siguienteDespuesDe(n.recordar!, n.repetir, ahora);
      for (var i = 0; i < 4; i++) {
        poner(Aviso(f, titulo, texto));
        f = siguienteFecha(f, n.repetir);
      }
    } else {
      poner(Aviso(siguienteDespuesDe(n.recordar!, n.repetir, ahora), titulo, texto, repetir: n.repetir));
    }
  }

  for (final g in fijos) {
    if (!g.activo || !g.avisar) continue;
    var f = g.proximo;
    for (var i = 0; i < 2; i++) {
      poner(Aviso(DateTime(f.year, f.month, f.day - 1, 9), 'Mañana toca: ${g.concepto}', dinero(g.monto)));
      poner(Aviso(DateTime(f.year, f.month, f.day, 9), 'Hoy toca: ${g.concepto}',
          '${dinero(g.monto)}${g.yaPagado ? '' : ' · márcalo cuando lo pagues'}'));
      f = siguienteFecha(f, g.cada, dia: g.dia);
    }
  }

  for (final m in movimientos) {
    final f = cobros[m.id];
    if (f == null || !m.pendiente) continue;
    final quien = m.contraparte.isEmpty ? '' : ' a ${m.contraparte}';
    poner(Aviso(f, m.esIngreso ? 'Cobrar$quien' : 'Pagar$quien', '${dinero(m.monto)} · ${m.concepto}'));
  }

  if (ajustes.diario) {
    final hoy = DateTime(ahora.year, ahora.month, ahora.day, ajustes.horaDiaria ~/ 60, ajustes.horaDiaria % 60);
    poner(Aviso(hoy.isAfter(ahora) ? hoy : siguienteFecha(hoy, Repetir.dia), '¿Cómo te fue hoy?',
        'Registra tus ventas y gastos del día. Te toma un minuto.',
        repetir: Repetir.dia));
  }
  if (ajustes.respaldo && ultimoRespaldo != null) {
    final u = ultimoRespaldo;
    poner(Aviso(DateTime(u.year, u.month, u.day + diasRespaldo, 11), 'Respalda tu negocio',
        'Ya pasó un mes desde tu último respaldo.'));
  }

  r.sort((a, b) => a.cuando.compareTo(b.cuando));
  return r.length > maxAvisos ? r.sublist(0, maxAvisos) : r;
}

const diasRespaldo = 30;
