import 'package:flutter_test/flutter_test.dart';
import 'package:vera/insight_rules.dart';

void main() {
  final now = DateTime(2026, 11, 27); // Jumat

  test('minggu mulai Senin', () {
    final r = insightRange(InsightPeriod.minggu, now);
    expect(r.from, DateTime(2026, 11, 23)); // Senin
    expect(r.to, now);
    expect(r.label, 'Minggu ini');
  });

  test('bulan mulai tgl 1', () {
    final r = insightRange(InsightPeriod.bulan, now);
    expect(r.from, DateTime(2026, 11, 1));
    expect(r.label, 'Bulan ini');
  });

  test('tahun mulai 1 Jan', () {
    final r = insightRange(InsightPeriod.tahun, now);
    expect(r.from, DateTime(2026, 1, 1));
    expect(r.label, 'Tahun ini');
  });

  test('nextFillText: null/0/1/banyak', () {
    expect(nextFillText(null), isNull);
    expect(nextFillText(0.4), 'segera');
    expect(nextFillText(1.2), 'besok');
    expect(nextFillText(10.0), '10 hari lagi');
  });
}
