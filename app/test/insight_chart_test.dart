import 'package:flutter_test/flutter_test.dart';
import 'package:vera/insight_chart.dart';

void main() {
  test('kelompokkan biaya per bulan dari history', () {
    final rows = [
      {'date': '2026-01-05', 'amount': 100000.0},
      {'date': '2026-01-20', 'amount': 150000.0},
      {'date': '2026-02-02', 'amount': 85000.0},
      {'date': '2026-01-09', 'amount': null},
    ];
    final result = monthlyCost(rows, 2026);
    expect(result.length, 12);
    expect(result[0].$1, '2026-01');
    expect(result[0].$2, 250000.0);
    expect(result[1].$1, '2026-02');
    expect(result[1].$2, 85000.0);
    expect(result[11].$1, '2026-12');
    expect(result[11].$2, 0.0);
  });

  test('bulan tanpa transaksi tetap muncul dengan nol', () {
    final rows = [{'date': '2026-03-01', 'amount': 120000.0}];
    final result = monthlyCost(rows, 2026);
    expect(result.length, 12);
    expect(result[0].$2, 0.0);
    expect(result[1].$2, 0.0);
    expect(result[2].$2, 120000.0);
  });

  test('tanggal rusak dan tahun lain diabaikan', () {
    final rows = [
      {'date': 'bukan-tanggal', 'amount': 90000.0},
      {'date': '2025-12-31', 'amount': 90000.0},
    ];
    expect(monthlyCost(rows, 2026).every((e) => e.$2 == 0.0), isTrue);
  });
}
