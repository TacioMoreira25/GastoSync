import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Item concreto de lembrete agendado para data e turno específicos no dispositivo.
@immutable
class ScheduledBillReminder {
  const ScheduledBillReminder({
    required this.id,
    required this.scheduledAt,
    required this.title,
    required this.body,
  });

  final int id;
  final DateTime scheduledAt;
  final String title;
  final String body;
}

/// Resultado de diagnóstico/teste de notificação nativa em segundo plano.
@immutable
class BillNotificationTestResult {
  const BillNotificationTestResult({
    required this.notificationsAllowed,
    required this.exactAlarmsAllowed,
    required this.scheduled,
    required this.message,
  });

  final bool notificationsAllowed;
  final bool exactAlarmsAllowed;
  final bool scheduled;
  final String message;
}

/// Diagnóstico atual do agendador nativo de notificações no Android.
@immutable
class BillNotificationDiagnostic {
  const BillNotificationDiagnostic({
    required this.notificationsAllowed,
    required this.exactAlarmsAllowed,
    required this.pendingCount,
    this.lastError,
  });

  final bool notificationsAllowed;
  final bool exactAlarmsAllowed;
  final int pendingCount;
  final String? lastError;
}

/// Ponte de notificações nativas Android (`flutter_local_notifications`)
/// para alertar nos 2 horários diários de boletos mesmo com o app fechado.
class NativeBillNotificationHelper {
  NativeBillNotificationHelper._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static Future<void> _scheduleQueue = Future<void>.value();
  static int _scheduleRevision = 0;
  static String? _lastScheduleError;

  static const String _channelId = 'gastosync_bill_reminders';
  static const String _channelName = 'Lembretes de Boletos';
  static const String _channelDescription =
      'Alertas diários nos 2 horários configurados para boletos vencendo ou em atraso.';

  static const int _testNotificationId = 1999;

  static AndroidFlutterLocalNotificationsPlugin? get _androidImpl =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  static void _configureLocalTimeZoneFromDatabase() {
    tz_data.initializeTimeZones();
  }

  static Future<void> _configureLocalTimeZone() async {
    _configureLocalTimeZoneFromDatabase();
    try {
      final localTimeZone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(localTimeZone.identifier));
      return;
    } catch (error) {
      debugPrint(
        'Não foi possível resolver fuso via FlutterTimezone: $error. '
        'Aplicando fallback por offset do sistema.',
      );
    }

    final offsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
    // Prioridade para America/Sao_Paulo no fuso UTC-3 padrão do Brasil
    if (offsetMs == -3 * 60 * 60 * 1000) {
      try {
        final sp = tz.getLocation('America/Sao_Paulo');
        if (sp.currentTimeZone.offset == offsetMs) {
          tz.setLocalLocation(sp);
          return;
        }
      } catch (_) {}
    }

    for (final location in tz.timeZoneDatabase.locations.values) {
      if (location.currentTimeZone.offset == offsetMs) {
        tz.setLocalLocation(location);
        return;
      }
    }

    tz.setLocalLocation(tz.UTC);
  }

  static Future<void> ensureInitialized() async {
    if (kIsWeb || _initialized) return;
    try {
      await _configureLocalTimeZone();

      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const initSettings = InitializationSettings(android: androidSettings);
      await _plugin.initialize(initSettings);

      final androidImpl = _androidImpl;
      await androidImpl?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        ),
      );

      final notificationsEnabled =
          await androidImpl?.areNotificationsEnabled() ?? true;
      if (!notificationsEnabled) {
        await androidImpl?.requestNotificationsPermission();
      }
      _initialized = true;
    } catch (error, stackTrace) {
      debugPrint(
        'Falha ao inicializar notificações de boletos: $error\n$stackTrace',
      );
    }
  }

  static Future<AndroidScheduleMode> _resolveScheduleMode() async {
    final canExact = await _androidImpl?.canScheduleExactNotifications() ?? false;
    return canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// Solicita permissão de alarme exato no Android 12+ caso ainda não esteja concedida.
  static Future<bool> requestExactAlarmsPermissionIfNeeded() async {
    if (kIsWeb) return false;
    await ensureInitialized();
    final androidImpl = _androidImpl;
    if (androidImpl == null) return false;
    final canExact = await androidImpl.canScheduleExactNotifications() ?? false;
    if (canExact) return true;
    return await androidImpl.requestExactAlarmsPermission() ?? false;
  }

  /// Retorna o estado real de permissões e lembretes pendentes no Android.
  static Future<BillNotificationDiagnostic> getDiagnostics() async {
    if (kIsWeb) {
      return const BillNotificationDiagnostic(
        notificationsAllowed: false,
        exactAlarmsAllowed: false,
        pendingCount: 0,
      );
    }
    await ensureInitialized();
    final androidImpl = _androidImpl;
    final notificationsAllowed =
        await androidImpl?.areNotificationsEnabled() ?? false;
    final exactAlarmsAllowed =
        await androidImpl?.canScheduleExactNotifications() ?? false;
    var pendingCount = 0;
    try {
      final pending = await _plugin.pendingNotificationRequests();
      pendingCount = pending
          .where(
            (r) =>
                r.id == 1001 ||
                r.id == 1002 ||
                (r.id >= 1100 && r.id < 1200),
          )
          .length;
    } catch (_) {}
    return BillNotificationDiagnostic(
      notificationsAllowed: notificationsAllowed,
      exactAlarmsAllowed: exactAlarmsAllowed,
      pendingCount: pendingCount,
      lastError: _lastScheduleError,
    );
  }

  static NotificationDetails _buildNotificationDetails(String body) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        visibility: NotificationVisibility.public,
        category: AndroidNotificationCategory.reminder,
        styleInformation: BigTextStyleInformation(body),
      ),
    );
  }

  static Future<void> showImmediateAlert({
    required int id,
    required String title,
    required String body,
  }) async {
    if (kIsWeb) return;
    try {
      await ensureInitialized();
      if (!_initialized) return;
      await _plugin.show(id, title, body, _buildNotificationDetails(body));
    } catch (error, stackTrace) {
      debugPrint('Falha ao exibir notificação de boleto: $error\n$stackTrace');
    }
  }

  static Future<void> _cancelManagedBillReminders() async {
    try {
      final pending = await _plugin.pendingNotificationRequests();
      for (final req in pending) {
        if (req.id == 1001 ||
            req.id == 1002 ||
            (req.id >= 1100 && req.id < 1200)) {
          await _plugin.cancel(req.id);
        }
      }
    } catch (_) {
      await _plugin.cancel(1001);
      await _plugin.cancel(1002);
    }
  }

  /// Agenda todos os lembretes calculados para os próximos dias (incluindo boletos
  /// que só entrarão na janela de 3 dias em datas futuras), garantindo entrega com o app fechado.
  static Future<void> scheduleBillReminders(
    List<ScheduledBillReminder> reminders,
  ) {
    if (kIsWeb) return Future<void>.value();
    final revision = ++_scheduleRevision;
    _scheduleQueue = _scheduleQueue.then((_) async {
      if (revision != _scheduleRevision) return;
      _lastScheduleError = null;
      try {
        await ensureInitialized();
        if (!_initialized || revision != _scheduleRevision) return;

        await _cancelManagedBillReminders();
        if (reminders.isEmpty || revision != _scheduleRevision) return;

        final scheduleMode = await _resolveScheduleMode();
        final now = tz.TZDateTime.now(tz.local);

        for (final reminder in reminders) {
          if (revision != _scheduleRevision) return;
          final dt = reminder.scheduledAt;
          final scheduled = tz.TZDateTime(
            tz.local,
            dt.year,
            dt.month,
            dt.day,
            dt.hour,
            dt.minute,
            dt.second,
          );
          if (!scheduled.isAfter(now)) continue;

          try {
            await _plugin.zonedSchedule(
              reminder.id,
              reminder.title,
              reminder.body,
              scheduled,
              _buildNotificationDetails(reminder.body),
              androidScheduleMode: scheduleMode,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
            );
          } catch (exactError) {
            if (scheduleMode == AndroidScheduleMode.exactAllowWhileIdle) {
              await _plugin.zonedSchedule(
                reminder.id,
                reminder.title,
                reminder.body,
                scheduled,
                _buildNotificationDetails(reminder.body),
                androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
                uiLocalNotificationDateInterpretation:
                    UILocalNotificationDateInterpretation.absoluteTime,
              );
            } else {
              _lastScheduleError = exactError.toString();
            }
          }
        }
      } catch (error, stackTrace) {
        _lastScheduleError = error.toString();
        debugPrint(
          'Falha ao agendar notificações de boletos: $error\n$stackTrace',
        );
      }
    });
    return _scheduleQueue;
  }

  /// Mantido para compatibilidade: agenda os 2 turnos diários recorrentes a partir de hoje/amanhã.
  static Future<void> scheduleDailyBillReminders({
    required String reminderTime1,
    required String reminderTime2,
    required int actionableCount,
    required String summaryBody,
  }) async {
    if (kIsWeb) return;
    if (actionableCount <= 0) {
      await scheduleBillReminders(const []);
      return;
    }

    final now = DateTime.now();
    final reminders = <ScheduledBillReminder>[];
    for (final entry in [
      (id: 1001, hhmm: reminderTime1),
      (id: 1002, hhmm: reminderTime2),
    ]) {
      final parts = entry.hhmm.trim().split(':');
      if (parts.length != 2) continue;
      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);
      if (hour == null || minute == null) continue;
      var target = DateTime(
        now.year,
        now.month,
        now.day,
        hour.clamp(0, 23),
        minute.clamp(0, 59),
      );
      if (!target.isAfter(now)) {
        target = target.add(const Duration(days: 1));
      }
      reminders.add(
        ScheduledBillReminder(
          id: entry.id,
          scheduledAt: target,
          title: 'GastoSync • Lembrete de Boletos',
          body: summaryBody,
        ),
      );
    }
    await scheduleBillReminders(reminders);
  }

  /// Agenda uma notificação real em poucos segundos para o usuário validar
  /// a entrega em segundo plano e permissões do aparelho.
  static Future<BillNotificationTestResult> scheduleTestNotification({
    Duration delay = const Duration(seconds: 5),
  }) async {
    if (kIsWeb) {
      return const BillNotificationTestResult(
        notificationsAllowed: false,
        exactAlarmsAllowed: false,
        scheduled: false,
        message: 'Disponível apenas no aplicativo Android.',
      );
    }

    try {
      await ensureInitialized();
      if (!_initialized) {
        return const BillNotificationTestResult(
          notificationsAllowed: false,
          exactAlarmsAllowed: false,
          scheduled: false,
          message: 'Não foi possível inicializar o serviço de notificações.',
        );
      }

      final androidImpl = _androidImpl;
      var notificationsAllowed =
          await androidImpl?.areNotificationsEnabled() ?? true;
      if (!notificationsAllowed) {
        notificationsAllowed =
            await androidImpl?.requestNotificationsPermission() ?? false;
      }

      if (!notificationsAllowed) {
        return const BillNotificationTestResult(
          notificationsAllowed: false,
          exactAlarmsAllowed: false,
          scheduled: false,
          message:
              'Permissão de notificações negada. Ative nas configurações do Android para receber alertas.',
        );
      }

      var exactAlarmsAllowed =
          await androidImpl?.canScheduleExactNotifications() ?? false;
      if (!exactAlarmsAllowed) {
        exactAlarmsAllowed =
            await androidImpl?.requestExactAlarmsPermission() ?? false;
      }

      final now = tz.TZDateTime.now(tz.local);
      final target = now.add(delay);
      const body =
          'Seu aparelho está configurado para entregar lembretes de boletos mesmo com o GastoSync fechado.';

      await _plugin.cancel(_testNotificationId);
      await _plugin.zonedSchedule(
        _testNotificationId,
        'GastoSync • Teste de Segundo Plano',
        body,
        target,
        _buildNotificationDetails(body),
        androidScheduleMode: exactAlarmsAllowed
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );

      final seconds = delay.inSeconds;
      final suffix = exactAlarmsAllowed
          ? 'alarme exato ativo'
          : 'modo econômico do sistema (pode haver pequeno atraso)';
      return BillNotificationTestResult(
        notificationsAllowed: true,
        exactAlarmsAllowed: exactAlarmsAllowed,
        scheduled: true,
        message:
            'Notificação agendada para ${seconds}s ($suffix). Minimize o app para confirmar.',
      );
    } catch (error, stackTrace) {
      debugPrint('Erro ao agendar notificação de teste: $error\n$stackTrace');
      return const BillNotificationTestResult(
        notificationsAllowed: false,
        exactAlarmsAllowed: false,
        scheduled: false,
        message: 'Falha ao agendar teste de notificação neste dispositivo.',
      );
    }
  }
}
