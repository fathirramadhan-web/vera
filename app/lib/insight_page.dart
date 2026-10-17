import 'package:flutter/material.dart';
import 'core_api.dart';
import 'insight_chart.dart';
import 'insight_rules.dart';
import 'locale_store.dart';
import 'theme.dart';
import 'widgets/vera_widgets.dart';

/// Halaman Insight (`19_insight.png` & `36_insight_populated.png`).
class InsightPage extends StatefulWidget {
  final CoreApi? api;
  final List<Map<String, dynamic>> vehicles;
  final List<Map<String, dynamic>> history;
  final AppPrefsController prefs;
  final String locale;
  final int? selectedVehicleId;
  final ValueChanged<int> onSelectVehicle;

  const InsightPage({
    super.key,
    required this.api,
    required this.vehicles,
    required this.history,
    required this.prefs,
    this.locale = 'id',
    required this.selectedVehicleId,
    required this.onSelectVehicle,
  });

  @override
  State<InsightPage> createState() => _InsightPageState();
}

/// Format label rentang tanggal untuk ringkasan Insight.
String formatInsightRangeLabel(DateTime from, DateTime to, {String locale = 'id'}) {
  final fromIso = from.toIso8601String().substring(0, 10);
  final toIso = to.toIso8601String().substring(0, 10);
  if (from.year == to.year && from.month == to.month) {
    if (from.day == to.day) return formatDateShort(toIso, locale: locale);
    final monthYear = formatMonthYear(
      '${to.year}-${to.month.toString().padLeft(2, '0')}',
      locale: locale,
    );
    return '${from.day}–${to.day} $monthYear';
  }
  return '${formatDateShort(fromIso, locale: locale)} – ${formatDateShort(toIso, locale: locale)}';
}

class _InsightPageState extends State<InsightPage> {
  String _tab = 'bulan'; // minggu | bulan | tahun | kustom
  DateTimeRange? _customRange;

  InsightPeriod? get _selectedPeriod => switch (_tab) {
        'minggu' => InsightPeriod.minggu,
        'tahun' => InsightPeriod.tahun,
        'kustom' => _customRange == null ? InsightPeriod.bulan : null,
        _ => InsightPeriod.bulan,
      };

  (DateTime, DateTime, String) _range(DateTime now, String loc) {
    if (_tab == 'kustom' && _customRange != null) {
      return (
        _customRange!.start,
        _customRange!.end,
        formatInsightRangeLabel(_customRange!.start, _customRange!.end, locale: loc),
      );
    }
    final period = _selectedPeriod ?? InsightPeriod.bulan;
    final r = insightRange(period, now);
    return (r.from, r.to, formatInsightRangeLabel(r.from, r.to, locale: loc));
  }

  String _fmtEff(double? val, String loc) {
    if (val == null) return '—';
    final s = val.toStringAsFixed(1);
    return '${loc == 'id' ? s.replaceAll('.', ',') : s} km/L';
  }

  @override
  Widget build(BuildContext context) {
    final loc = widget.locale;
    if (widget.vehicles.isEmpty || widget.selectedVehicleId == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const VeraMascot(pose: MottoPose.wave, size: 120),
              const SizedBox(height: 12),
              Text(tr('Belum ada data Insight', loc), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(tr('Tambahkan kendaraan dan catatan BBM/servis untuk melihat analisis.', loc), textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    final v = widget.vehicles.where((e) => e['id'] == widget.selectedVehicleId).firstOrNull ?? widget.vehicles.first;
    final vId = (v['id'] as num).toInt();
    final now = DateTime.now();
    final (fromDt, toDt, rangeLabel) = _range(now, loc);
    final (prevFromDt, prevToDt) = previousInsightPeriod(_selectedPeriod, fromDt, toDt);
    final from = fromDt.toIso8601String().substring(0, 10);
    final to = toDt.toIso8601String().substring(0, 10);
    final prevFrom = prevFromDt.toIso8601String().substring(0, 10);
    final prevTo = prevToDt.toIso8601String().substring(0, 10);

    final vHistory = widget.history.where((h) => h['vehicle_id'] == vId).toList();
    final periodHistory = vHistory.where((h) {
      final date = '${h['date'] ?? ''}';
      return date.compareTo(from) >= 0 && date.compareTo(to) <= 0;
    }).toList();
    final fuelRows = vHistory.where((h) => h['kind'] == 'fuel').toList();
    final periodFuelRows = periodHistory.where((h) => h['kind'] == 'fuel').toList();
    final latestLiters = fuelRows.isEmpty ? 0.0 : ((fuelRows.first['liters'] as num?)?.toDouble() ?? 0.0);
    final tank = latestLiters > 0 ? latestLiters : 0.0;

    Map<String, dynamic> d = {};
    Map<String, dynamic> prevSummary = {};
    Map<String, dynamic>? est;
    try {
      if (widget.api != null) {
        final rawSummary = widget.api!.data('insight.summary', {'vehicle_id': vId, 'from': from, 'to': to});
        if (rawSummary is Map<String, dynamic>) d = rawSummary;
        final rawPrev = widget.api!.data('insight.summary', {'vehicle_id': vId, 'from': prevFrom, 'to': prevTo});
        if (rawPrev is Map<String, dynamic>) prevSummary = rawPrev;
        if (tank > 0) {
          final rawEst = widget.api!.data('insight.estimate', {'vehicle_id': vId, 'tank_liters': tank, 'today': to});
          if (rawEst is Map<String, dynamic>) est = rawEst;
        }
      }
    } catch (_) {}

    final periodOdos = periodHistory
        .map((h) => (h['odometer'] as num?)?.toDouble())
        .whereType<double>()
        .toList();
    var dist = (d['distance_km'] as num?)?.toInt() ?? 0;
    if (dist == 0 && periodOdos.length >= 2) {
      final minOdo = periodOdos.reduce((a, b) => a < b ? a : b);
      final maxOdo = periodOdos.reduce((a, b) => a > b ? a : b);
      dist = (maxOdo - minOdo).round();
    }
    final periodCostAll = periodHistory.fold<double>(0, (s, h) => s + ((h['amount'] as num?)?.toDouble() ?? 0));
    var totalCost = (d['total_cost'] as num?)?.toDouble() ?? 0;
    if (periodCostAll > totalCost) totalCost = periodCostAll;

    final prevHistoryCost = vHistory.where((h) {
      final date = '${h['date'] ?? ''}';
      return date.compareTo(prevFrom) >= 0 && date.compareTo(prevTo) <= 0;
    }).fold<double>(0, (s, h) => s + ((h['amount'] as num?)?.toDouble() ?? 0));
    var prevCost = (prevSummary['total_cost'] as num?)?.toDouble() ?? 0;
    if (prevHistoryCost > prevCost) prevCost = prevHistoryCost;

    final (fallbackAvgEff, fallbackBestEff) = calcFuelIntervalEfficiency(periodFuelRows);
    final avgEff = (d['interval_km_per_liter'] as num?)?.toDouble() ??
        (widget.api == null ? fallbackAvgEff : null);
    final bestEff = (d['best_km_per_liter'] as num?)?.toDouble() ??
        (widget.api == null ? fallbackBestEff : avgEff);
    final costPerKm = dist > 0 ? totalCost / dist : (d['cost_per_km'] as num?)?.toDouble();
    final nextDays = est == null ? null : (est['days_to_next_fill'] as num?)?.toDouble();
    final nextLabel = nextFillText(nextDays, locale: loc);
    final hasData = dist > 0 || totalCost > 0 || periodHistory.isNotEmpty;

    return ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 110),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Insight', loc), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                      Text(tr('Ringkasan biaya dan penggunaan', loc), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ),
                VeraCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  onTap: () async {
                    final picked = await showModalBottomSheet<int>(
                      context: context,
                      showDragHandle: true,
                      builder: (_) => SafeArea(
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            for (final item in widget.vehicles)
                              ListTile(
                                title: Text(vehicleFullName(item)),
                                onTap: () => Navigator.pop(context, item['id'] as int),
                              ),
                          ],
                        ),
                      ),
                    );
                    if (picked != null) widget.onSelectVehicle(picked);
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      VeraMascot(pose: vehicleMascotPose(v), size: 22),
                      const SizedBox(width: 6),
                      Text(vehicleDisplayName(v), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      const Icon(Icons.keyboard_arrow_down, size: 18),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _periodBar(context),
            const SizedBox(height: 14),
            if (!hasData)
              Padding(
                padding: const EdgeInsets.only(top: 60),
                child: Column(
                  children: [
                    const VeraMascot(pose: MottoPose.wave, size: 128),
                    const SizedBox(height: 12),
                    Text(tr('Belum ada catatan di periode ini', loc), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      tr('Statistik muncul setelah ada catatan BBM, odometer, atau pengeluaran.', loc),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12.5, color: Colors.grey),
                    ),
                  ],
                ),
              )
            else ...[
              MascotSpeechBanner(
                pose: MottoPose.wave,
                message: Text(
                  loc == 'en'
                      ? '${vehicleDisplayName(v)} traveled ${formatKm(dist, unit: widget.prefs.distanceUnit)} with ${formatMoney(totalCost, currency: widget.prefs.currency)} spent.'
                      : '${vehicleDisplayName(v)} menempuh ${formatKm(dist, unit: widget.prefs.distanceUnit)} dengan pengeluaran ${formatMoney(totalCost, currency: widget.prefs.currency)}.',
                  style: const TextStyle(fontSize: 13.5, height: 1.4),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(tr('Ringkasan', loc), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  Text(rangeLabel, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: VeraCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('Total Jarak', loc), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                          const SizedBox(height: 4),
                          Text(formatKm(dist, unit: widget.prefs.distanceUnit),
                              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: VeraCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('Efisiensi BBM', loc), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                          const SizedBox(height: 4),
                          Text(
                            _fmtEff(avgEff, loc),
                            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              VeraCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Total Pengeluaran', loc), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    const SizedBox(height: 4),
                    Text(formatMoney(totalCost, currency: widget.prefs.currency),
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(
                      loc == 'en'
                          ? 'Previous period ${formatMoney(prevCost, currency: widget.prefs.currency)}'
                          : 'Periode lalu ${formatMoney(prevCost, currency: widget.prefs.currency)}',
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(tr('BBM', loc), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 8),
              VeraCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Tren Efisiensi BBM', loc), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    const SizedBox(height: 14),
                    Center(
                      child: Text(
                        periodFuelRows.length < 2
                            ? tr('Catat minimal 2 pengisian BBM untuk tren efisiensi.', loc)
                            : '${loc == 'en' ? 'Average' : 'Rata-rata'} ${_fmtEff(avgEff, loc)} · ${nextLabel ?? '—'}',
                        style: const TextStyle(fontSize: 12.5, color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Divider(),
                    _kv(tr('Terbaik', loc), _fmtEff(bestEff, loc)),
                    const Divider(),
                    _kv(tr('Perkiraan isi berikutnya', loc), nextLabel ?? '—'),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(tr('Pengeluaran per bulan', loc), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 8),
              VeraCard(
                child: CostChart(
                  months: monthlyCost(vHistory, now.year),
                  color: VeraColors.primary,
                  formatter: (val) => formatMoney(val, currency: widget.prefs.currency),
                ),
              ),
              const SizedBox(height: 16),
              Text(tr('Per Kilometer', loc), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 8),
              VeraCard(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(tr('Biaya tiap km', loc), style: const TextStyle(color: Colors.grey)),
                    Text(
                      costPerKm == null ? '—' : formatMoney(costPerKm, currency: widget.prefs.currency),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
  }

  Widget _periodBar(BuildContext context) {
    final loc = widget.locale;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tabs = [
      ('minggu', tr('Minggu ini', loc)),
      ('bulan', tr('Bulan ini', loc)),
      ('tahun', tr('Tahun ini', loc)),
      ('kustom', tr('Kustom', loc)),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? VeraColors.surfaceDark : const Color(0xFFE6ECEE),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          for (final t in tabs)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () async {
                  if (t.$1 == 'kustom') {
                    final r = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (r != null) setState(() { _customRange = r; _tab = 'kustom'; });
                  } else {
                    setState(() => _tab = t.$1);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: _tab == t.$1
                        ? (isDark ? VeraColors.surfaceElevatedDark : Colors.white)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    t.$2,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: _tab == t.$1 ? FontWeight.w700 : FontWeight.w500,
                      color: _tab == t.$1
                          ? (isDark ? VeraColors.textPrimaryDark : VeraColors.textPrimaryLight)
                          : (isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k, style: const TextStyle(color: Colors.grey)),
            Text(v, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );
}
