import 'dart:io';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../models/models.dart';

class ReminderService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const _classChannelId = 'cuaderno_clases';
  static const _backupChannelId = 'cuaderno_copias';
  static const _backupNotifId = 99001;

  static bool get supportsNativeReminders => Platform.isAndroid;

  static void _ensureTimezone() {
    tz_data.initializeTimeZones();
    final now = DateTime.now();
    final offsetMs = now.timeZoneOffset.inMilliseconds;
    final loc = tz.Location(
      'LocalOffset',
      [tz.minTime],
      [0],
      [
        tz.TimeZone(
          offsetMs,
          isDst: false,
          abbreviation: now.timeZoneName.isEmpty ? 'LOC' : now.timeZoneName,
        ),
      ],
    );
    tz.setLocalLocation(loc);
  }

  static Future<void> init() async {
    if (_initialized || !supportsNativeReminders) return;
    try {
      _ensureTimezone();
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _plugin.initialize(initSettings);
      _initialized = true;
    } catch (_) {
      // En entornos sin canal de plataforma (pruebas) ignorar silenciosamente.
    }
  }

  static Future<bool> requestPermission() async {
    if (!supportsNativeReminders) return false;
    await init();
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return false;
    }
  }

  /// Calcula la próxima fecha/hora para un día semanal (1=Lun..7=Dom) y hora:minuto,
  /// restando [minutesBefore] minutos de anticipación.
  static DateTime computeNextWeeklyTrigger({
    required int weekday,
    required String hhmm,
    required int minutesBefore,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final parts = hhmm.split(':');
    final h = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 7) : 7;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

    var diffDays = (weekday - ref.weekday) % 7;
    if (diffDays < 0) diffDays += 7;

    var candidate = DateTime(
      ref.year,
      ref.month,
      ref.day + diffDays,
      h,
      m,
    ).subtract(Duration(minutes: minutesBefore));

    if (!candidate.isAfter(ref)) {
      candidate = candidate.add(const Duration(days: 7));
    }
    return candidate;
  }

  /// Reprograma todas las notificaciones locales según el horario y ajustes actuales.
  static Future<int> syncAll(AppState state) async {
    if (!supportsNativeReminders) return 0;
    await init();
    if (!_initialized) return 0;

    try {
      await _plugin.cancelAll();
      final s = state.settings;
      var scheduled = 0;

      if (s.classReminders) {
        final courseNames = {
          for (final c in state.currentYear.courses) c.id: c.name,
        };
        const details = NotificationDetails(
          android: AndroidNotificationDetails(
            _classChannelId,
            'Recordatorios de clase',
            channelDescription: 'Avisos previos al inicio de cada clase del horario',
            importance: Importance.high,
            priority: Priority.high,
          ),
        );

        var id = 1000;
        for (final b in state.currentYear.sched) {
          final trigger = computeNextWeeklyTrigger(
            weekday: b.day.clamp(1, 7),
            hhmm: b.start,
            minutesBefore: s.reminderMinutes.clamp(5, 60),
          );
          final tzDate = tz.TZDateTime.from(trigger, tz.local);
          final course = courseNames[b.courseId] ?? 'Clase';
          final room = b.room.isNotEmpty ? ' · ${b.room}' : '';
          await _plugin.zonedSchedule(
            id++,
            'Próxima clase: $course (${b.start})',
            '${b.subject.isNotEmpty ? "${b.subject}$room" : "Inicia en ${s.reminderMinutes} min$room"}',
            tzDate,
            details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
            matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
          );
          scheduled++;
        }
      }

      if (s.weeklyBackupReminder) {
        final trigger = computeNextWeeklyTrigger(
          weekday: DateTime.friday,
          hhmm: '17:00',
          minutesBefore: 0,
        );
        final tzDate = tz.TZDateTime.from(trigger, tz.local);
        const details = NotificationDetails(
          android: AndroidNotificationDetails(
            _backupChannelId,
            'Recordatorio de copia semanal',
            channelDescription: 'Recordatorio semanal para respaldar tus datos',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        );
        await _plugin.zonedSchedule(
          _backupNotifId,
          'Copia semanal de Cuaderno del docente',
          'Recuerda verificar tu copia en Drive o exportar tu archivo .json.',
          tzDate,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        );
        scheduled++;
      }

      return scheduled;
    } catch (_) {
      return 0;
    }
  }

  static Future<void> sendTestNotification() async {
    if (!supportsNativeReminders) return;
    await init();
    if (!_initialized) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _classChannelId,
        'Recordatorios de clase',
        channelDescription: 'Avisos previos al inicio de cada clase del horario',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    await _plugin.show(
      99999,
      'Cuaderno del docente',
      'Los recordatorios locales están funcionando correctamente.',
      details,
    );
  }
}
