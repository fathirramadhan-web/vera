/// Helper periode untuk halaman Insight. Murni, tanpa Flutter/DB — mudah dites.
enum InsightPeriod { minggu, bulan, tahun }

class InsightRange {
  final String label;
  final DateTime from;
  final DateTime to;
  const InsightRange(this.label, this.from, this.to);
}

/// Rentang [from,to] inklusif untuk periode yang dipilih, dihitung dari `now`.
InsightRange insightRange(InsightPeriod period, DateTime now) {
  DateTime from;
  String label;
  switch (period) {
    case InsightPeriod.minggu:
      from = now.subtract(Duration(days: now.weekday - 1));
      label = 'Minggu ini';
    case InsightPeriod.bulan:
      from = DateTime(now.year, now.month, 1);
      label = 'Bulan ini';
    case InsightPeriod.tahun:
      from = DateTime(now.year, 1, 1);
      label = 'Tahun ini';
  }
  return InsightRange(label, from, now);
}

/// Teks estimasi isi berikutnya; `null` bila data belum cukup.
String? nextFillText(double? days) {
  if (days == null) return null;
  final rounded = days.round();
  if (rounded <= 0) return 'segera';
  if (rounded == 1) return 'besok';
  return '$rounded hari lagi';
}
