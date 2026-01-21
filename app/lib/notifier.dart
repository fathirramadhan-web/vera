import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Notifikasi pengingat harian. Aman dipanggil di Linux (no-op): plugin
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
      _ready = await _plugin.initialize(settings: settings) ?? false;
      final impl = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await impl?.requestNotificationsPermission();
    } catch (_) {
      _ready = false;
    }
  }

  Future<void> scheduleDaily(int id, String title, String body, {int hour = 8}) async {
    if (!_ready) return;
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: _next(hour),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'vera_reminders', 'Pengingat VERA',
          channelDescription: 'Pengingat servis, pajak, dan dokumen',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  /// Simpan daftar `id|judul` untuk BootReceiver Android (reschedule setelah reboot).
  Future<void> persistBoot(List<(int, String)> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('vera_reminders', items.map((e) => '${e.$1}|${e.$2}').join('\n'));
  }

  Future<void> cancel(int id) async {
    if (_ready) await _plugin.cancel(id: id);
  }

  Future<void> cancelAll() async {
    if (_ready) await _plugin.cancelAll();
  }

  static tz.TZDateTime _next(int hour) {
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour);
    if (at.isBefore(now)) at = at.add(const Duration(days: 1));
    return at;
  }
}
