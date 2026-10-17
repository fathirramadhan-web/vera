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

/// Rentang periode pembanding sebelumnya untuk ringkasan "Periode lalu".
(DateTime, DateTime) previousInsightPeriod(
  InsightPeriod? period,
  DateTime from,
  DateTime to,
) {
  switch (period) {
    case InsightPeriod.minggu:
      return (from.subtract(const Duration(days: 7)), from.subtract(const Duration(days: 1)));
    case InsightPeriod.bulan:
      final prevLast = DateTime(from.year, from.month, 0);
      final prevFirst = DateTime(prevLast.year, prevLast.month, 1);
      final clampedDay = to.day > prevLast.day ? prevLast.day : to.day;
      return (prevFirst, DateTime(prevLast.year, prevLast.month, clampedDay));
    case InsightPeriod.tahun:
      final prevYear = from.year - 1;
      final maxDay = DateTime(prevYear, to.month + 1, 0).day;
      return (DateTime(prevYear, 1, 1), DateTime(prevYear, to.month, to.day > maxDay ? maxDay : to.day));
    case null:
      final span = to.difference(from);
      final prevEnd = from.subtract(const Duration(days: 1));
      return (prevEnd.subtract(span), prevEnd);
  }
}

/// Hitung `(rata_rata, terbaik)` berbasis interval full-to-full di Dart sebagai fallback tanpa FFI.
(double?, double?) calcFuelIntervalEfficiency(List<Map<String, dynamic>> fuelRows) {
  if (fuelRows.length < 2) return (null, null);
  final sorted = fuelRows.map((e) => Map<String, dynamic>.from(e)).toList()
    ..sort((a, b) {
      final dc = '${a['date'] ?? ''}'.compareTo('${b['date'] ?? ''}');
      if (dc != 0) return dc;
      return ((a['odometer'] as num?) ?? 0).compareTo((b['odometer'] as num?) ?? 0);
    });
  var totalKm = 0.0;
  var totalLiters = 0.0;
  double? best;
  for (var i = 1; i < sorted.length; i++) {
    final prevKm = (sorted[i - 1]['odometer'] as num?)?.toDouble();
    final nextKm = (sorted[i]['odometer'] as num?)?.toDouble();
    final liters = (sorted[i]['liters'] as num?)?.toDouble();
    if (prevKm == null || nextKm == null || liters == null) continue;
    final km = nextKm - prevKm;
    if (km > 0 && liters > 0) {
      final eff = km / liters;
      totalKm += km;
      totalLiters += liters;
      if (best == null || eff > best) best = eff;
    }
  }
  return (totalLiters <= 0 ? null : totalKm / totalLiters, best);
}

/// Teks estimasi isi berikutnya; `null` bila data belum cukup.
String? nextFillText(double? days, {String locale = 'id'}) {
  if (days == null) return null;
  final rounded = days.round();
  if (locale == 'en') {
    if (rounded <= 0) return 'soon';
    if (rounded == 1) return 'tomorrow';
    return 'in $rounded days';
  }
  if (rounded <= 0) return 'segera';
  if (rounded == 1) return 'besok';
  return '$rounded hari lagi';
}
