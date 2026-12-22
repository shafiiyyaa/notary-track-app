import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tzdata;

import 'package:notarytrackapp/main.dart';
import 'package:notarytrackapp/features/notification/view/reminder_ring_screen.dart';

@pragma('vm:entry-point')
void notificationTapBackgroundHandler(NotificationResponse response) {
  NotificationService._handleTap(response);
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  // Khusus web: pengingat dijadwalkan dengan Timer selama tab masih terbuka.
  final Map<int, Timer> _webTimers = {};

  // Browser tidak mendukung Timer yang lebih lama dari sekitar 24 hari.
  static const Duration _maksTimerWeb = Duration(days: 24);

  Future<void> init() async {
    if (_initialized) return;

    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

    // Di web, plugin notifikasi lokal tidak dipakai.
    if (kIsWeb) {
      _initialized = true;
      return;
    }

    const androidSettings = AndroidInitializationSettings('ic_notification');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: _handleTap,
      onDidReceiveBackgroundNotificationResponse: notificationTapBackgroundHandler,
    );

    // Request permissions for Android 13+
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    await android?.requestNotificationsPermission();
    await android?.requestExactAlarmsPermission();

    _initialized = true;
  }

  static void _handleTap(NotificationResponse response) {
    final payloadStr = response.payload;
    if (payloadStr == null || payloadStr.isEmpty) return;

    try {
      final data = jsonDecode(payloadStr) as Map<String, dynamic>;
      final isRing = data['isRing'] == true;
      if (!isRing) return;

      Future.delayed(const Duration(milliseconds: 300), () {
        navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => ReminderRingScreen(
              title: data['title'] ?? 'Pengingat',
              subtitle: data['subtitle'] ?? '',
              clientName: data['clientName'] ?? '',
              location: data['location'] ?? '',
              scheduledDateIso: data['scheduledDate'] ?? '',
            ),
          ),
        );
      });
    } catch (e) {
      debugPrint('Gagal parse payload notifikasi: $e');
    }
  }

  Future<void> showInstantNotification({
    required String title,
    required String body,
  }) async {
    if (kIsWeb) {
      _tampilkanBannerWeb(title, body);
      return;
    }

    final vibrationPattern = Int64List.fromList([0, 1000, 500, 1000]);

    await _plugin.show(
      88888,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          'instant_channel',
          'Notifikasi Instan',
          channelDescription: 'Channel untuk notifikasi instan',
          icon: 'ic_notification',
          importance: Importance.max,
          priority: Priority.high,
          enableVibration: true,
          vibrationPattern: vibrationPattern,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }

  Future<void> scheduleDeadlineNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    required bool isRing,
    Map<String, dynamic>? payloadData,
  }) async {
    // Konversi ke WIB (Asia/Jakarta)
    final tz.TZDateTime scheduledTZ = tz.TZDateTime.from(scheduledDate, tz.local);

    if (scheduledTZ.isBefore(tz.TZDateTime.now(tz.local))) {
      debugPrint('SKIP schedule id=$id: waktu ($scheduledDate) sudah lewat');
      return;
    }

    // Harus sebelum Int64List, karena Int64List error di web.
    if (kIsWeb) {
      _jadwalkanWeb(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        isRing: isRing,
        data: payloadData ?? {},
      );
      return;
    }

    final vibrationPattern = isRing
        ? Int64List.fromList([0, 1000, 500, 1000, 500, 1000, 500, 1000])
        : Int64List.fromList([0, 500, 250, 500]);

    final payload = jsonEncode({
      'isRing': isRing,
      'title': title,
      ...?payloadData,
    });

    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduledTZ,
        NotificationDetails(
          android: AndroidNotificationDetails(
            isRing ? 'ring_channel' : 'deadline_channel',
            isRing ? 'Dering Pengingat' : 'Deadline & Janji Temu',
            channelDescription: isRing
                ? 'Notifikasi dering saat waktu janji temu / deadline tiba'
                : 'Notifikasi deadline dokumen dan janji temu',
            icon: 'ic_notification',
            importance: Importance.max,
            priority: Priority.high,
            fullScreenIntent: isRing,
            enableVibration: true,
            vibrationPattern: vibrationPattern,
            category: isRing ? AndroidNotificationCategory.alarm : null,
            ongoing: isRing,
            autoCancel: !isRing,
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            interruptionLevel: InterruptionLevel.critical,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: payload,
      );
      debugPrint('OK schedule id=$id "$title" pada $scheduledDate (tz: $scheduledTZ)');
    } catch (e, stack) {
      debugPrint('GAGAL schedule id=$id "$title": $e');
      debugPrint('$stack');
    }
  }

  void _jadwalkanWeb({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    required bool isRing,
    required Map<String, dynamic> data,
  }) {
    _webTimers.remove(id)?.cancel();

    final jeda = scheduledDate.difference(DateTime.now());
    if (jeda.isNegative || jeda > _maksTimerWeb) return;

    _webTimers[id] = Timer(jeda, () {
      _webTimers.remove(id);

      if (!isRing) {
        _tampilkanBannerWeb(title, body);
        return;
      }

      navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => ReminderRingScreen(
            title: title,
            subtitle: data['subtitle'] ?? '',
            clientName: data['clientName'] ?? '',
            location: data['location'] ?? '',
            scheduledDateIso: data['scheduledDate'] ?? '',
          ),
        ),
      );
    });
  }

  void _tampilkanBannerWeb(String title, String body) {
    final context = navigatorKey.currentContext;
    if (context == null) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.removeCurrentMaterialBanner();
    messenger.showMaterialBanner(
      MaterialBanner(
        leading: const Icon(Icons.notifications_active),
        content: Text('$title\n$body'),
        actions: [
          TextButton(
            onPressed: messenger.removeCurrentMaterialBanner,
            child: const Text('TUTUP'),
          ),
        ],
      ),
    );
  }

  Future<void> _batalkan(int id) async {
    if (kIsWeb) {
      _webTimers.remove(id)?.cancel();
      return;
    }
    await _plugin.cancel(id);
  }

  Future<void> scheduleAppointmentReminders({
    required int baseId,
    required String clientName,
    required String location,
    required String message,
    required DateTime appointmentTime,
  }) async {
    await cancelAppointmentReminders(baseId);

    final jamMenit =
        "${appointmentTime.hour.toString().padLeft(2, '0')}:${appointmentTime.minute.toString().padLeft(2, '0')}";
    final tanggal =
        "${appointmentTime.day}/${appointmentTime.month}/${appointmentTime.year}";

    final basePayload = {
      'clientName': clientName,
      'location': location,
      'scheduledDate': appointmentTime.toIso8601String(),
    };

    final h1 = DateTime(
        appointmentTime.year, appointmentTime.month, appointmentTime.day - 1, 8, 0);
    if (h1.isAfter(DateTime.now())) {
      await scheduleDeadlineNotification(
        id: baseId + 1,
        title: 'Pengingat Janji Temu Besok',
        body: 'Besok jam $jamMenit ada janji temu dengan $clientName. $message',
        scheduledDate: h1,
        isRing: false,
        payloadData: {...basePayload, 'subtitle': 'Besok, $jamMenit'},
      );
    }

    final h1hour = appointmentTime.subtract(const Duration(hours: 1));
    if (h1hour.isAfter(DateTime.now())) {
      await scheduleDeadlineNotification(
        id: baseId + 2,
        title: 'Janji Temu 1 Jam Lagi',
        body: '1 jam lagi janji temu dengan $clientName. $message',
        scheduledDate: h1hour,
        isRing: true,
        payloadData: {...basePayload, 'subtitle': '1 jam lagi'},
      );
    }

    final h15m = appointmentTime.subtract(const Duration(minutes: 15));
    if (h15m.isAfter(DateTime.now())) {
      await scheduleDeadlineNotification(
        id: baseId + 3,
        title: '🔔 Janji Temu 15 Menit Lagi!',
        body: 'Segera bersiap, 15 menit lagi janji temu dengan $clientName.',
        scheduledDate: h15m,
        isRing: true,
        payloadData: {...basePayload, 'subtitle': '15 menit lagi'},
      );
    }

    if (appointmentTime.isAfter(DateTime.now())) {
      await scheduleDeadlineNotification(
        id: baseId + 4,
        title: '🔔 Janji Temu Dimulai!',
        body: 'Janji temu dengan $clientName pada $tanggal jam $jamMenit. $message',
        scheduledDate: appointmentTime,
        isRing: true,
        payloadData: {...basePayload, 'subtitle': 'Sekarang, $jamMenit'},
      );
    }
  }

  Future<void> scheduleForDocument({
    required int docId,
    required String clientName,
    required String documentType,
    required DateTime deadline,
  }) async {
    await cancelForDocument(docId);

    final jamMenitDeadline =
        "${deadline.hour.toString().padLeft(2, '0')}:${deadline.minute.toString().padLeft(2, '0')}";

    const daysBeforeMilestones = [14, 7, 3, 1];

    for (final h in daysBeforeMilestones) {
      final notifDate = DateTime(deadline.year, deadline.month, deadline.day - h, 8, 0);
      await scheduleDeadlineNotification(
        id: _makeId(docId, 'd$h'),
        title: '📌 Deadline Mendekat',
        body: 'H-$h: $documentType milik $clientName harus selesai (deadline jam $jamMenitDeadline)',
        scheduledDate: notifDate,
        isRing: false,
        payloadData: {
          'clientName': clientName,
          'location': documentType,
          'subtitle': 'H-$h',
          'scheduledDate': deadline.toIso8601String(),
        },
      );
    }

    await scheduleDeadlineNotification(
      id: _makeId(docId, 'd0'),
      title: '⏰🔔 Deadline Hari Ini!',
      body: 'Deadline HARI INI jam $jamMenitDeadline: $documentType - $clientName',
      scheduledDate: deadline,
      isRing: true,
      payloadData: {
        'clientName': clientName,
        'location': documentType,
        'subtitle': 'Hari ini, $jamMenitDeadline',
        'scheduledDate': deadline.toIso8601String(),
      },
    );

    final h1jam = deadline.subtract(const Duration(hours: 1));
    await scheduleDeadlineNotification(
      id: _makeId(docId, '1jam'),
      title: '🔔 Deadline 1 Jam Lagi!',
      body: '1 jam lagi deadline: $documentType - $clientName',
      scheduledDate: h1jam,
      isRing: true,
      payloadData: {
        'clientName': clientName,
        'location': documentType,
        'subtitle': '1 jam lagi',
        'scheduledDate': deadline.toIso8601String(),
      },
    );

    final h15m = deadline.subtract(const Duration(minutes: 15));
    await scheduleDeadlineNotification(
      id: _makeId(docId, '15menit'),
      title: '🔔 Deadline 15 Menit Lagi!',
      body: '15 menit lagi deadline: $documentType - $clientName',
      scheduledDate: h15m,
      isRing: true,
      payloadData: {
        'clientName': clientName,
        'location': documentType,
        'subtitle': '15 menit lagi',
        'scheduledDate': deadline.toIso8601String(),
      },
    );
  }

  Future<void> cancelForDocument(int docId) async {
    for (final h in [14, 7, 3, 1, 0]) {
      await _batalkan(_makeId(docId, 'd$h'));
    }
    await _batalkan(_makeId(docId, '1jam'));
    await _batalkan(_makeId(docId, '15menit'));
    // Sisa pengingat 5 detik versi lama, supaya ikut terhapus.
    await _batalkan(_makeId(docId, '5detik'));
  }

  Future<void> cancelAppointmentReminders(int baseId) async {
    await _batalkan(baseId + 1);
    await _batalkan(baseId + 2);
    await _batalkan(baseId + 3);
    await _batalkan(baseId + 4);
  }

  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    final pending = await _plugin.pendingNotificationRequests();
    debugPrint('===== PENDING NOTIFICATIONS (${pending.length}) =====');
    for (final p in pending) {
      debugPrint('ID: ${p.id} | Title: ${p.title} | Body: ${p.body}');
    }
    debugPrint('=====================================');
    return pending;
  }

  Future<bool?> canScheduleExactAlarms() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final canSchedule = await android?.canScheduleExactNotifications();
    debugPrint('Can schedule exact alarms: $canSchedule');
    return canSchedule;
  }

  int _makeId(int docId, String suffix) => ('$docId-$suffix').hashCode & 0x7fffffff;
}