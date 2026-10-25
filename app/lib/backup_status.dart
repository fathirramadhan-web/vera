/// Teks status cadangan terakhir untuk Pengaturan.
String formatBackupStatus(DateTime? at, {DateTime? now, String locale = 'id'}) {
  final isEn = locale == 'en';
  if (at == null) return isEn ? 'Never backed up' : 'Belum pernah dicadangkan';
  final nowValue = now ?? DateTime.now();
  final today = DateTime(nowValue.year, nowValue.month, nowValue.day);
  final day = DateTime(at.year, at.month, at.day);
  final days = today.difference(day).inDays;
  if (days <= 0) return isEn ? 'Last backup: today' : 'Terakhir: hari ini';
  if (days == 1) return isEn ? 'Last backup: 1 day ago' : 'Terakhir: 1 hari lalu';
  const monthsId = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
  const monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final months = isEn ? monthsEn : monthsId;
  return '${isEn ? 'Last backup' : 'Terakhir'}: ${at.day} ${months[at.month - 1]} ${at.year}';
}
