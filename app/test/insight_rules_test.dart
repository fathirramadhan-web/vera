import 'package:flutter_test/flutter_test.dart';
import 'package:vera/insight_page.dart';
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

  test('nextFillText: null/0/1/banyak dan terjemahan EN', () {
    expect(nextFillText(null), isNull);
    expect(nextFillText(0.4), 'segera');
    expect(nextFillText(1.2), 'besok');
    expect(nextFillText(10.0), '10 hari lagi');
    expect(nextFillText(0.4, locale: 'en'), 'soon');
    expect(nextFillText(1.2, locale: 'en'), 'tomorrow');
    expect(nextFillText(10.0, locale: 'en'), 'in 10 days');
  });

  test('formatInsightRangeLabel bedakan dalam bulan, lintas bulan, dan tahunan', () {
    expect(
      formatInsightRangeLabel(DateTime(2026, 12, 1), DateTime(2026, 12, 7)),
      '1–7 Desember 2026',
    );
    expect(
      formatInsightRangeLabel(DateTime(2026, 1, 1), DateTime(2026, 12, 7)),
      '1 Jan 2026 – 7 Des 2026',
    );
    expect(
      formatInsightRangeLabel(DateTime(2026, 11, 30), DateTime(2026, 12, 6), locale: 'en'),
      '30 Nov 2026 – 6 Dec 2026',
    );
    expect(
      formatInsightRangeLabel(DateTime(2026, 12, 7), DateTime(2026, 12, 7)),
      '7 Des 2026',
    );
  });

  test('previousInsightPeriod hitung periode lalu minggu, bulan, tahun', () {
    final (pfW, ptW) = previousInsightPeriod(
      InsightPeriod.minggu,
      DateTime(2026, 12, 7),
      DateTime(2026, 12, 13),
    );
    expect(pfW, DateTime(2026, 11, 30));
    expect(ptW, DateTime(2026, 12, 6));

    final (pfM, ptM) = previousInsightPeriod(
      InsightPeriod.bulan,
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 7),
    );
    expect(pfM, DateTime(2026, 11, 1));
    expect(ptM, DateTime(2026, 11, 7));

    final (pfY, ptY) = previousInsightPeriod(
      InsightPeriod.tahun,
      DateTime(2026, 1, 1),
      DateTime(2026, 12, 7),
    );
    expect(pfY, DateTime(2025, 1, 1));
    expect(ptY, DateTime(2025, 12, 7));
  });

  test('calcFuelIntervalEfficiency hitung interval full-to-full akurat', () {
    final (avg, best) = calcFuelIntervalEfficiency([
      {'date': '2026-12-07', 'odometer': 5200.0, 'liters': 4.0},
      {'date': '2026-12-07', 'odometer': 5360.0, 'liters': 4.0},
      {'date': '2026-12-07', 'odometer': 5520.0, 'liters': 4.0},
    ]);
    expect(avg, 40.0);
    expect(best, 40.0);
  });
}
