// Ringkasan biaya per bulan untuk halaman Insight.
// Murni, tanpa Flutter — mudah dites. Chart-nya widget bar sederhana
// (tanpa dependency) berdasarkan hasil fungsi ini.
import 'package:flutter/material.dart';

/// (bulan "2026-01", total biaya) untuk 12 bulan pada `year`, urut.
/// Tanggal rusak atau tahun lain diabaikan; amount null = 0.
List<(String, double)> monthlyCost(List<Map<String, dynamic>> rows, int year) {
  final totals = List<double>.filled(12, 0.0);
  for (final row in rows) {
    final raw = row['date'];
    if (raw is! String || raw.length < 7) continue;
    final y = int.tryParse(raw.substring(0, 4));
    final m = int.tryParse(raw.substring(5, 7));
    if (y != year || m == null || m < 1 || m > 12) continue;
    final amount = row['amount'];
    totals[m - 1] += amount is num ? amount.toDouble() : 0.0;
  }
  return [
    for (var m = 0; m < 12; m++)
      ('$year-${m + 1 < 10 ? '0${m + 1}' : m + 1}', totals[m]),
  ];
}

/// Label rupiah ringkas untuk bar (tanpa pemisah ribuan).
String rpCompact(double v) => 'Rp${v.toStringAsFixed(0)}';

/// Widget bar biaya per bulan. `months` = hasil [monthlyCost].
class CostChart extends StatelessWidget {
  final List<(String, double)> months;
  final Color color;
  final String Function(double)? formatter;

  const CostChart({
    super.key,
    required this.months,
    this.color = const Color(0xFF1B4FD8),
    this.formatter,
  });

  @override
  Widget build(BuildContext context) {
    final max = months.fold<double>(0, (m, e) => e.$2 > m ? e.$2 : m);
    final fmt = formatter ?? rpCompact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (label, value) in months)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              SizedBox(width: 52, child: Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey))),
              Expanded(
                child: Stack(children: [
                  Container(height: 12, decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6))),
                  FractionallySizedBox(
                    widthFactor: max <= 0 ? 0 : value / max,
                    child: Container(height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6))),
                  ),
                ]),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 82,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(fmt(value), textAlign: TextAlign.right, style: const TextStyle(fontSize: 11)),
                ),
              ),
            ]),
          ),
      ],
    );
  }
}
