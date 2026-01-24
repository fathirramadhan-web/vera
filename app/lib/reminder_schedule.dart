/// Waktu notifikasi berikutnya: 08.00 pada tanggal due.
/// Tanggal due sudah lewat (atau null) → besok 08.00.
DateTime nextRun(DateTime now, DateTime? due, {int hour = 8}) {
  final base = due ?? now.add(const Duration(days: 1));
  var at = DateTime(base.year, base.month, base.day, hour);
  if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
  return at;
}


/// Format baris untuk BootReceiver Android: id|judul|epochMs due.
String encodeBootReminder(int id, String title, DateTime due) =>
    '$id|$title|${due.millisecondsSinceEpoch}';

/// Decode baris BootReceiver. `null` bila format tidak valid.
(int, String, DateTime)? decodeBootReminder(String? line) {
  if (line == null) return null;
  final parts = line.split('|');
  if (parts.length != 3) return null;
  final id = int.tryParse(parts[0]);
  final ms = int.tryParse(parts[2]);
  if (id == null || ms == null) return null;
  return (id, parts[1], DateTime.fromMillisecondsSinceEpoch(ms));
}
