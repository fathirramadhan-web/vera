/// Teks status cadangan terakhir untuk Pengaturan.
String formatBackupStatus(DateTime? at, {DateTime? now}) {
  if (at == null) return 'Belum pernah dicadangkan';
  final nowValue = now ?? DateTime.now();
  final today = DateTime(nowValue.year, nowValue.month, nowValue.day);
  final day = DateTime(at.year, at.month, at.day);
  final days = today.difference(day).inDays;
  if (days <= 0) return 'Terakhir: hari ini';
  if (days == 1) return 'Terakhir: 1 hari lalu';
  const months = ['Jan','Feb','Mar','Apr','Mei','Jun','Jul','Agu','Sep','Okt','Nov','Des'];
  return 'Terakhir: ${at.day} ${months[at.month - 1]} ${at.year}';
}
