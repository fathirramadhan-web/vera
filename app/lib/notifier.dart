import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Notifikasi pengingat harian. Aman dipanggil di desktop (no-op): plugin
/// hanya aktif setelah initialize berhasil di platform yang mendukung.
class ReminderNotifier {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    tz.initializeTimeZones();
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwin = DarwinInitializationSettings();
    const settings = InitializationSettings(android: android, iOS: darwin);
    try {
      _ready = await _plugin.initialize(settings) ?? false;
      final impl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await impl?.requestNotificationsPermission();
    } catch (_) {
      _ready = false;
    }
  }

  Future<void> scheduleAt(int id, String title, String body, DateTime at) async {
    if (!_ready) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'vera_reminders',
        'Pengingat VERA',
        channelDescription: 'Pengingat servis, pajak, dan dokumen',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    final tzDate = tz.TZDateTime.from(at, tz.local);
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        tzDate,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {
      try {
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          tzDate,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } catch (_) {}
    }
  }

  Future<void> showTestNotification() async {
    if (!_ready) return;
    await _plugin.show(
      9999,
      'VERA · Tes Notifikasi',
      'Pengingat servis, pajak, dan dokumen siap mengingatkanmu!',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'vera_reminders',
          'Pengingat VERA',
          channelDescription: 'Pengingat servis, pajak, dan dokumen',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  /// Simpan daftar `id|judul|epochMs` untuk BootReceiver Android.
  Future<void> persistBoot(String encoded) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('vera_reminders', encoded);
  }

  Future<void> cancel(int id) async {
    if (_ready) await _plugin.cancel(id);
  }

  Future<void> cancelAll() async {
    if (_ready) await _plugin.cancelAll();
  }
}
