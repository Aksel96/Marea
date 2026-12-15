import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../utils/repeticion.dart';
import 'plan.dart';

/// Programa los avisos del teléfono.
abstract class Notificador {
  /// Pide permiso al usuario. Debe llamarse desde un toque.
  Future<bool> pedirPermiso();

  /// Reemplaza todos los avisos programados por estos.
  Future<void> programar(List<Aviso> avisos);
}

/// En Android y iPhone los avisos llegan con la app cerrada. En el navegador
/// sólo pueden sonar mientras la página está abierta.
class NotificadorLocal implements Notificador {
  final _p = FlutterLocalNotificationsPlugin();
  Future<void>? _inicio;

  static const _detalle = NotificationDetails(
    android: AndroidNotificationDetails(
      'recordatorios',
      'Recordatorios',
      channelDescription: 'Pedidos, cobros, gastos fijos y recordatorios que tú programas',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  Future<void> _iniciar() => _inicio ??= () async {
        if (!kIsWeb) {
          tzdata.initializeTimeZones();
          try {
            tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
          } catch (_) {
            // Sin zona conocida queda UTC: la hora del aviso sigue siendo la correcta.
          }
        }
        await _p.initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings('ic_aviso'),
            iOS: DarwinInitializationSettings(
                requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
          ),
        );
      }();

  @override
  Future<bool> pedirPermiso() async {
    try {
      await _iniciar();
      if (kIsWeb) {
        return await _p
                .resolvePlatformSpecificImplementation<WebFlutterLocalNotificationsPlugin>()
                ?.requestNotificationsPermission() ??
            false;
      }
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await _p
                .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
                ?.requestNotificationsPermission() ??
            false;
      }
      return await _p
              .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
              ?.requestPermissions(alert: true, badge: true, sound: true) ??
          false;
    } catch (e) {
      debugPrint('Avisos: $e');
      return false;
    }
  }

  // Cada plan espera al anterior, para que no se mezclen.
  Future<void> _fila = Future.value();

  @override
  Future<void> programar(List<Aviso> avisos) => kIsWeb ? _enNavegador(avisos) : _fila = _fila.then((_) => _enTelefono(avisos));

  Future<void> _enTelefono(List<Aviso> avisos) async {
    try {
      await _iniciar();
      await _p.cancelAllPendingNotifications();
      for (final (i, a) in avisos.indexed) {
        if (!a.cuando.isAfter(DateTime.now())) continue;
        await _p.zonedSchedule(
          id: i,
          title: a.titulo,
          body: a.texto,
          scheduledDate: tz.TZDateTime.from(a.cuando, tz.local),
          notificationDetails: _detalle,
          // Puede llegar unos minutos tarde, pero no exige el permiso de alarmas.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: switch (a.repetir) {
            Repetir.dia => DateTimeComponents.time,
            Repetir.semana => DateTimeComponents.dayOfWeekAndTime,
            Repetir.mes => DateTimeComponents.dayOfMonthAndTime,
            Repetir.anio => DateTimeComponents.dateAndTime,
            _ => null,
          },
        );
      }
    } catch (e) {
      debugPrint('Avisos: $e');
    }
  }

  // ------------------------------------------------------------ navegador

  Timer? _reloj;
  List<Aviso> _espera = [];

  Future<void> _enNavegador(List<Aviso> avisos) async {
    _espera = [...avisos];
    _reloj ??= Timer.periodic(const Duration(seconds: 20), (_) => _revisar());
  }

  Future<void> _revisar() async {
    final ahora = DateTime.now();
    final tocan = _espera.where((a) => !a.cuando.isAfter(ahora)).toList();
    if (tocan.isEmpty) return;
    _espera.removeWhere(tocan.contains);
    for (final a in tocan) {
      if (a.repetir != Repetir.nunca) {
        _espera.add(Aviso(siguienteDespuesDe(a.cuando, a.repetir, ahora), a.titulo, a.texto, repetir: a.repetir));
      }
      try {
        await _iniciar();
        await _p.show(id: a.huella.hashCode & 0x7fffffff, title: a.titulo, body: a.texto, notificationDetails: _detalle);
      } catch (e) {
        debugPrint('Avisos: $e'); // sin permiso: queda en la campana de Inicio
      }
    }
  }
}

/// No programa nada: para pruebas.
class NotificadorFalso implements Notificador {
  List<Aviso> ultimo = [];
  int veces = 0;
  @override
  Future<bool> pedirPermiso() async => true;
  @override
  Future<void> programar(List<Aviso> avisos) async {
    ultimo = avisos;
    veces++;
  }
}
