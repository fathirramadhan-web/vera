import 'package:flutter/material.dart';
import 'attachment_sheet.dart';
import 'core_api.dart';
import 'insight_rules.dart';
import 'locale_store.dart';
import 'scan_page.dart';
import 'theme.dart';
import 'widgets/vera_widgets.dart';

/// Mengurai input angka bertitik ribuan (`5.200`) atau desimal koma (`4,5`).
double? parseFuelNumber(String raw) => parseNumericInput(raw);

/// Ringkasan prediksi isi BBM berikutnya pada halaman Riwayat BBM.
String buildFuelPredictionSubtitle(
  int fillCount, {
  double? daysToNextFill,
  double? remainingRangeKm,
  double? efficiencyKmPerL,
  String unit = 'km',
  String locale = 'id',
}) {
  if (fillCount < 3) {
    final rem = 3 - fillCount;
    return locale == 'en'
        ? 'Log $rem more fill-up${rem == 1 ? '' : 's'} to calculate prediction.'
        : 'Catat $rem pengisian lagi supaya prediksi bisa dihitung.';
  }
  if (daysToNextFill != null) {
    final when = nextFillText(daysToNextFill, locale: locale) ?? '';
    final eff = efficiencyKmPerL?.toStringAsFixed(1) ?? '-';
    return locale == 'en'
        ? 'Estimated next fill $when (± ${remainingRangeKm?.round() ?? 0} $unit · $eff km/L).'
        : 'Perkiraan isi $when (± ${remainingRangeKm?.round() ?? 0} $unit · $eff km/L).';
  }
  if (efficiencyKmPerL != null) {
    final eff = efficiencyKmPerL.toStringAsFixed(1);
    return locale == 'en'
        ? 'Average $eff km/L · Log fills on different days for daily prediction.'
        : 'Efisiensi rata-rata $eff km/L. Catat di hari berbeda untuk prediksi harian.';
  }
  return locale == 'en'
      ? 'Based on your vehicle average daily consumption.'
      : 'Berdasarkan rata-rata konsumsi harian kendaraanmu.';
}

const _defaultFuels = [
  ('Pertalite', 'bensin'),
  ('Pertamax', 'bensin'),
  ('Pertamax Turbo', 'bensin'),
  ('Premium', 'bensin'),
  ('Dexlite', 'diesel'),
  ('Solar', 'diesel'),
];

/// Halaman Riwayat BBM (meniru `23` & `23c` dengan desain VERA).
class FuelHistoryPage extends StatefulWidget {
  final CoreApi api;
  final List<Map<String, dynamic>> vehicles;
  final List<Map<String, dynamic>> history;
  final AppPrefsController prefs;
  final LocaleController locale;
  final int? initialVehicleId;
  final Future<void> Function() onChanged;

  const FuelHistoryPage({
    super.key,
    required this.api,
    required this.vehicles,
    required this.history,
    required this.prefs,
    required this.locale,
    this.initialVehicleId,
    required this.onChanged,
  });

  @override
  State<FuelHistoryPage> createState() => _FuelHistoryPageState();
}

class _FuelHistoryPageState extends State<FuelHistoryPage> {
  int? _vehicleId;
  late List<Map<String, dynamic>> _history = widget.history;

  @override
  void initState() {
    super.initState();
    _vehicleId = widget.initialVehicleId;
  }

  List<Map<String, dynamic>> get _fuelRows => _history
      .where((h) => h['kind'] == 'fuel' && (_vehicleId == null || h['vehicle_id'] == _vehicleId))
      .toList();

  Future<void> _reloadLocal() async {
    final raw = widget.api.data('history.list') as List;
    if (mounted) setState(() => _history = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    await widget.onChanged();
  }

  Future<void> _openForm({Map<String, dynamic>? prefill}) async {
    if (widget.vehicles.isEmpty) {
      showVeraSnack(context, 'Tambah kendaraan dulu di Garasi.');
      return;
    }
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FuelEntryWizardPage(
          api: widget.api,
          vehicles: widget.vehicles,
          initialVehicleId: _vehicleId ?? (widget.vehicles.first['id'] as int),
          prefs: widget.prefs,
          locale: widget.locale,
          prefill: prefill,
        ),
      ),
    );
    if (saved == true) {
      await _reloadLocal();
      if (mounted) showVeraSnack(context, 'Catatan pengisian tersimpan.');
    }
  }

  (double?, double?, double?) _predictionStats(List<Map<String, dynamic>> rows, DateTime now) {
    final targetVid = _vehicleId ??
        (widget.vehicles.length == 1 ? (widget.vehicles.first['id'] as num).toInt() : null);
    if (targetVid == null || rows.length < 3) return (null, null, null);
    double? eff;
    double? days;
    double? rangeKm;
    try {
      final rawEff = widget.api.data('insight.efficiency', {'vehicle_id': targetVid});
      if (rawEff is num) eff = rawEff.toDouble();
      final tank = (rows.first['liters'] as num?)?.toDouble() ?? 0.0;
      if (tank > 0) {
        final est = widget.api.data('insight.estimate', {
          'vehicle_id': targetVid,
          'tank_liters': tank,
          'today': now.toIso8601String().substring(0, 10),
        });
        if (est is Map<String, dynamic>) {
          days = (est['days_to_next_fill'] as num?)?.toDouble();
          rangeKm = (est['remaining_range_km'] as num?)?.toDouble();
        }
      }
    } catch (_) {}
    return (days, rangeKm, eff);
  }

  Future<void> _openFuelDetail(Map<String, dynamic> row) async {
    final id = (row['id'] as num?)?.toInt();
    if (id == null) return;
    Map<String, dynamic>? detail;
    try {
      final raw = widget.api.data('entry.get', {'kind': 'fuel', 'id': id});
      if (raw is Map<String, dynamic>) detail = raw;
    } catch (_) {}
    if (!mounted) return;
    final d = detail ?? row;
    final liters = (d['liters'] as num?)?.toDouble();
    final ppl = (d['price_per_liter'] as num?)?.toDouble();
    final station = d['station']?.toString();
    final notes = d['notes']?.toString();

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                notes != null && notes.isNotEmpty ? notes : 'Isi BBM',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              _detailKv('Tanggal', formatDateShort('${d['date'] ?? row['date']}')),
              _detailKv('Odometer', formatKm(d['odometer'] ?? row['odometer'], unit: widget.prefs.distanceUnit)),
              _detailKv('Total biaya', formatMoney(d['total_cost'] ?? row['amount'], currency: widget.prefs.currency)),
              if (liters != null) _detailKv('Jumlah liter', '${liters.toStringAsFixed(2).replaceAll('.', ',')} L'),
              if (ppl != null && ppl > 0)
                _detailKv('Harga / liter', formatMoney(ppl, currency: widget.prefs.currency)),
              if (station != null && station.isNotEmpty) _detailKv('SPBU', station),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        widget.api.data('entry.remove', {'kind': 'fuel', 'id': id});
                        _reloadLocal();
                      },
                      icon: const Icon(Icons.delete_outline, color: VeraColors.danger),
                      label: const Text('Hapus', style: TextStyle(color: VeraColors.danger)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Tutup'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailKv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k, style: const TextStyle(color: Colors.grey, fontSize: 13)),
            Text(v, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final rows = _fuelRows;
    final hasAnyFuel = _history.any((h) => h['kind'] == 'fuel');
    final now = DateTime.now();
    final sixMonths = _lastSixMonths(rows, now);
    final monthTotal = sixMonths.last.$2;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (predDays, predRangeKm, predEff) = _predictionStats(rows, now);
    final loc = widget.locale.locale;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat BBM'),
        actions: [
          IconButton(
            tooltip: 'Jenis BBM',
            icon: const Icon(Icons.local_gas_station_outlined),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => FuelTypesPage(prefs: widget.prefs)),
              );
              setState(() {});
            },
          ),
        ],
      ),
      floatingActionButton: !hasAnyFuel && rows.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openForm(),
              backgroundColor: VeraColors.slateDark,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add, color: VeraColors.accent),
              label: const Text('Isi BBM'),
            ),
      body: !hasAnyFuel
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const VeraMascot(pose: MottoPose.wave, size: 132),
                    const SizedBox(height: 16),
                    const Text('Belum ada pengisian BBM', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(
                      'Catat pengisian pertama untuk mulai melihat efisiensi dan biaya per km.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () => _openForm(),
                      icon: const Icon(Icons.add),
                      label: const Text('Isi BBM'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () async {
                        final res = await Navigator.of(context).push<Map<String, dynamic>>(
                          MaterialPageRoute(builder: (_) => ScanPage(locale: widget.locale)),
                        );
                        if (res != null) await _openForm(prefill: res);
                      },
                      child: const Text('Pindai struk saja', style: TextStyle(color: VeraColors.primary)),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
              children: [
                VeraCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isDark ? VeraColors.primarySoftDark : VeraColors.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.hourglass_bottom_rounded, color: VeraColors.primary),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Prediksi isi berikutnya', style: TextStyle(fontWeight: FontWeight.w700)),
                                Text(
                                  buildFuelPredictionSubtitle(
                                    rows.length,
                                    daysToNextFill: predDays,
                                    remainingRangeKm: predRangeKm,
                                    efficiencyKmPerL: predEff,
                                    unit: widget.prefs.distanceUnit,
                                    locale: loc,
                                  ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          for (var i = 0; i < 3; i++)
                            Expanded(
                              child: Container(
                                height: 4,
                                margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
                                decoration: BoxDecoration(
                                  color: i < rows.length
                                      ? VeraColors.primary
                                      : (isDark ? VeraColors.borderDark : VeraColors.borderLight),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                VehicleSelectorStrip(
                  vehicles: widget.vehicles,
                  selectedId: _vehicleId,
                  totalCount: rows.length,
                  locale: loc,
                  onChanged: (v) => setState(() => _vehicleId = v),
                ),
                const SizedBox(height: 12),
                if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: Text(
                        loc == 'en'
                            ? 'No fuel records for this vehicle yet.'
                            : 'Belum ada pengisian BBM untuk kendaraan ini.',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                else ...[
                  VeraCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatMonthYear('${now.year}-${now.month.toString().padLeft(2, '0')}'),
                          style: TextStyle(fontSize: 12, color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatMoney(monthTotal, currency: widget.prefs.currency),
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 10),
                        SixMonthBarChart(
                          data: sixMonths,
                          color: VeraColors.catFuel,
                          valueFormatter: (v) => formatMoneyCompact(v, currency: widget.prefs.currency),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  ..._groupedCards(rows),
                ],
              ],
            ),
    );
  }

  List<(String, double)> _lastSixMonths(List<Map<String, dynamic>> rows, DateTime now) {
    const names = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    final out = <(String, double)>[];
    for (var offset = 5; offset >= 0; offset--) {
      final d = DateTime(now.year, now.month - offset, 1);
      final prefix = '${d.year}-${d.month.toString().padLeft(2, '0')}';
      final sum = rows
          .where((r) => '${r['date']}'.startsWith(prefix))
          .fold<double>(0, (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0));
      out.add((names[d.month - 1], sum));
    }
    return out;
  }

  List<Widget> _groupedCards(List<Map<String, dynamic>> rows) {
    final months = <String, List<Map<String, dynamic>>>{};
    for (final r in rows) {
      final d = '${r['date']}';
      final key = d.length >= 7 ? d.substring(0, 7) : 'Lainnya';
      months.putIfAbsent(key, () => []).add(r);
    }
    final keys = months.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final k in keys) ...[
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(formatMonthYear(k), style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(
                formatMoney(
                  months[k]!.fold<double>(0, (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0)),
                  currency: widget.prefs.currency,
                ),
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
        for (final r in months[k]!)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: VeraCard(
              onTap: () => _openFuelDetail(r),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: VeraColors.catFuel.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.local_gas_station_rounded, color: VeraColors.catFuel),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r['title']?.toString() ?? 'Isi BBM', style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(
                          '${formatDateDayMonth('${r['date']}')} · ${formatKm(r['odometer'], unit: widget.prefs.distanceUnit)}'
                          '${r['liters'] is num ? ' · ${(r['liters'] as num).toStringAsFixed(2).replaceAll('.', ',')} L' : ''}',
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    formatMoney(r['amount'], currency: widget.prefs.currency),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
      ],
    ];
  }
}

/// Kelola Jenis BBM (`23b_jenis_bbm.png`).
class FuelTypesPage extends StatefulWidget {
  final AppPrefsController prefs;
  const FuelTypesPage({super.key, required this.prefs});
  @override
  State<FuelTypesPage> createState() => _FuelTypesPageState();
}

class _FuelTypesPageState extends State<FuelTypesPage> {
  String _cat = 'bensin';

  @override
  Widget build(BuildContext context) {
    final all = [
      ..._defaultFuels.map((e) => {'name': e.$1, 'category': e.$2}),
      ...widget.prefs.customFuelTypes,
    ];
    final bensin = all.where((e) => e['category'] == 'bensin').toList();
    final diesel = all.where((e) => e['category'] == 'diesel').toList();
    final current = _cat == 'bensin' ? bensin : diesel;

    return Scaffold(
      appBar: AppBar(title: const Text('Jenis BBM')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCustom,
        backgroundColor: VeraColors.slateDark,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add, color: VeraColors.accent),
        label: const Text('Tambah'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 100),
        children: [
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'bensin', label: Text('Bensin · ${bensin.length}')),
              ButtonSegment(value: 'diesel', label: Text('Diesel · ${diesel.length}')),
            ],
            selected: {_cat},
            onSelectionChanged: (s) => setState(() => _cat = s.first),
          ),
          const SizedBox(height: 16),
          const Text('Tampil di form Catat BBM', style: TextStyle(fontSize: 13, color: Colors.grey)),
          const SizedBox(height: 8),
          VeraCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < current.length; i++) ...[
                  if (i > 0) const Divider(),
                  ListTile(
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: VeraColors.primarySoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.local_gas_station_outlined, color: VeraColors.primary),
                    ),
                    title: Text(current[i]['name']!, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('Tersedia di pilihan cepat', style: TextStyle(fontSize: 12)),
                    trailing: Switch(
                      value: !widget.prefs.hiddenFuelTypes.contains(current[i]['name']),
                      activeColor: VeraColors.primary,
                      onChanged: (_) async {
                        await widget.prefs.toggleFuelVisibility(current[i]['name']!);
                        setState(() {});
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addCustom() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Tambah jenis BBM'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Nama BBM (mis. Shell V-Power)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await widget.prefs.addCustomFuel(ctrl.text.trim(), _cat);
      setState(() {});
    }
  }
}

/// Form Catat BBM progresif bergaya percakapan Motto (`24`–`24d`).
class FuelEntryWizardPage extends StatefulWidget {
  final CoreApi api;
  final List<Map<String, dynamic>> vehicles;
  final int initialVehicleId;
  final AppPrefsController prefs;
  final LocaleController locale;
  final Map<String, dynamic>? prefill;

  const FuelEntryWizardPage({
    super.key,
    required this.api,
    required this.vehicles,
    required this.initialVehicleId,
    required this.prefs,
    required this.locale,
    this.prefill,
  });

  @override
  State<FuelEntryWizardPage> createState() => _FuelEntryWizardPageState();
}

class _FuelEntryWizardPageState extends State<FuelEntryWizardPage> {
  int _step = 1; // 1=fuel, 2=cost, 3=date+odo, 4=spbu+save
  late final int _vehicleId = widget.initialVehicleId;
  String? _fuelType;
  final _totalCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _odoCtrl = TextEditingController();
  final _stationCtrl = TextEditingController();
  DateTime _date = DateTime.now();
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.prefill;
    if (p != null) {
      if (p['amount'] is num) _totalCtrl.text = '${(p['amount'] as num).round()}';
      if (p['odometer'] is num) _odoCtrl.text = '${(p['odometer'] as num).round()}';
      if (p['date'] is String) _date = DateTime.tryParse(p['date'] as String) ?? _date;
      _fuelType = 'Pertamax';
      _step = 2;
    }
  }

  @override
  void dispose() {
    _totalCtrl.dispose();
    _priceCtrl.dispose();
    _odoCtrl.dispose();
    _stationCtrl.dispose();
    super.dispose();
  }

  double get _total => parseFuelNumber(_totalCtrl.text) ?? 0;
  double get _pricePerLiter => parseFuelNumber(_priceCtrl.text) ?? 0;
  double get _liters => (_total > 0 && _pricePerLiter > 0)
      ? _total / _pricePerLiter
      : (_total > 0 && widget.prefs.currency != 'USD' ? _total / 10000 : 0);

  Map<String, dynamic> get _vehicle =>
      widget.vehicles.where((v) => v['id'] == _vehicleId).firstOrNull ?? widget.vehicles.first;

  Future<void> _save() async {
    final odo = parseFuelNumber(_odoCtrl.text);
    if (odo == null || odo < 0 || _total <= 0) {
      setState(() => _error = 'Odometer dan total bayar wajib valid.');
      return;
    }
    try {
      final liters = double.parse((_liters > 0 ? _liters : 1.0).toStringAsFixed(2));
      final ppl = _pricePerLiter > 0 ? _pricePerLiter : (_total / liters);
      final savedId = widget.api.data('fuel.add', {
        'vehicle_id': _vehicleId,
        'date': _date.toIso8601String().substring(0, 10),
        'odometer': odo,
        'liters': liters,
        'price_per_liter': ppl,
        'station': _stationCtrl.text.trim().isEmpty ? null : _stationCtrl.text.trim(),
        'notes': _fuelType,
      });
      if (mounted && savedId is num) {
        await showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (_) => AttachmentSheet(api: widget.api, kind: 'fuel', entryId: savedId.toInt()),
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleFuels = [
      ..._defaultFuels.map((e) => e.$1),
      ...widget.prefs.customFuelTypes.map((e) => e['name']!),
    ].where((n) => !widget.prefs.hiddenFuelTypes.contains(n)).toList();

    final lastOdo = (_vehicle['current_odometer'] as num?)?.toDouble() ?? 0;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        title: const Text('Catat pengisian BBM'),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              children: [
                _botPrompt('Isi BBM apa?'),
                if (_step == 1) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 44, bottom: 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final f in visibleFuels)
                          _choiceChip(f, () => setState(() {
                                _fuelType = f;
                                _step = 2;
                              })),
                        _choiceChip('Kelola', () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => FuelTypesPage(prefs: widget.prefs)),
                          );
                          setState(() {});
                        }, icon: Icons.tune),
                        _choiceChip('Pindai struk saja', () async {
                          final res = await Navigator.of(context).push<Map<String, dynamic>>(
                            MaterialPageRoute(builder: (_) => ScanPage(locale: widget.locale)),
                          );
                          if (res != null) {
                            setState(() {
                              if (res['amount'] is num) _totalCtrl.text = '${(res['amount'] as num).round()}';
                              if (res['odometer'] is num) _odoCtrl.text = '${(res['odometer'] as num).round()}';
                              if (res['date'] is String) _date = DateTime.tryParse(res['date'] as String) ?? _date;
                              _fuelType = 'Pertamax';
                              _step = 2;
                            });
                          }
                        }, icon: Icons.qr_code_scanner),
                      ],
                    ),
                  ),
                ] else
                  _userBubble(_fuelType ?? 'Pertamax', () => setState(() => _step = 1)),

                if (_step >= 2) ...[
                  _botPrompt('Berapa yang kamu bayar?'),
                  if (_step == 2)
                    Builder(
                      builder: (context) {
                        final isDark = Theme.of(context).brightness == Brightness.dark;
                        final moneyPrefix = widget.prefs.currency == 'USD' ? r'$ ' : 'Rp ';
                        return VeraCard(
                          margin: const EdgeInsets.only(left: 44, bottom: 14),
                          child: Column(
                            children: [
                              TextField(
                                controller: _totalCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(labelText: 'Total bayar *', prefixText: moneyPrefix),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _priceCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(labelText: 'Harga per liter', prefixText: moneyPrefix),
                              ),
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: isDark ? VeraColors.primarySoftDark : VeraColors.primarySoft,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.water_drop_outlined, size: 18, color: VeraColors.primary),
                                    const SizedBox(width: 8),
                                    const Expanded(child: Text('Kamu dapat', style: TextStyle(color: VeraColors.primary, fontWeight: FontWeight.w600))),
                                    Text(
                                      _liters > 0 ? '${_liters.toStringAsFixed(2).replaceAll('.', ',')} L' : '—',
                                      style: const TextStyle(fontWeight: FontWeight.w700, color: VeraColors.primary),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    )
                  else
                    _userBubble(
                      '${formatMoney(_total, currency: widget.prefs.currency)} · ${_liters.toStringAsFixed(2).replaceAll('.', ',')} L',
                      () => setState(() => _step = 2),
                    ),
                ],

                if (_step >= 3) ...[
                  _botPrompt('Kapan, dan odometer berapa?'),
                  if (_step == 3)
                    VeraCard(
                      margin: const EdgeInsets.only(left: 44, bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () async {
                                    final d = await showDatePicker(
                                      context: context,
                                      initialDate: _date,
                                      firstDate: DateTime(2000),
                                      lastDate: DateTime(2100),
                                    );
                                    if (d != null) setState(() => _date = d);
                                  },
                                  child: InputDecorator(
                                    decoration: const InputDecoration(
                                      labelText: 'Tanggal *',
                                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                                    ),
                                    child: Text(formatDateShort(_date.toIso8601String().substring(0, 10))),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _odoCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    labelText: 'Odometer *',
                                    suffixText: widget.prefs.distanceUnit,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Odometer saat ini ${formatKm(lastOdo, unit: widget.prefs.distanceUnit)}',
                            style: const TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  else
                    _userBubble(
                      '${formatDateShort(_date.toIso8601String().substring(0, 10))} · ${formatKm(parseFuelNumber(_odoCtrl.text) ?? 0, unit: widget.prefs.distanceUnit)}',
                      () => setState(() => _step = 3),
                    ),
                ],

                if (_step >= 4) ...[
                  _botPrompt('Isi di SPBU mana? Boleh dilewati.'),
                  VeraCard(
                    margin: const EdgeInsets.only(left: 44, bottom: 14),
                    child: TextField(
                      controller: _stationCtrl,
                      decoration: const InputDecoration(
                        labelText: 'SPBU (opsional)',
                        prefixIcon: Icon(Icons.local_gas_station_outlined, color: VeraColors.primary),
                        hintText: 'Nama SPBU',
                      ),
                    ),
                  ),
                ],

                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 44, top: 8),
                    child: Text(_error!, style: const TextStyle(color: VeraColors.danger)),
                  ),
              ],
            ),
          ),
          if (_step == 2 || _step == 3)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      if (_step == 2) {
                        if (_total <= 0) {
                          showVeraSnack(context, 'Masukkan total bayar terlebih dahulu.');
                          return;
                        }
                        setState(() => _step = 3);
                      } else {
                        final odo = parseFuelNumber(_odoCtrl.text);
                        if (odo == null || odo < 0) {
                          showVeraSnack(context, 'Masukkan odometer yang valid.');
                          return;
                        }
                        setState(() => _step = 4);
                      }
                    },
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('Lanjut'),
                  ),
                ),
              ),
            )
          else if (_step == 4)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
                child: VeraCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      const VeraMascot(pose: MottoPose.avatar, size: 36, circleAvatar: true),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_fuelType ?? 'BBM'} · ${_liters.toStringAsFixed(2).replaceAll('.', ',')} L',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                            Text(
                              '${formatMoney(_total, currency: widget.prefs.currency)} · ${vehicleDisplayName(_vehicle)}',
                              style: const TextStyle(fontSize: 11, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                        onPressed: _save,
                        icon: const Icon(Icons.check, size: 18),
                        label: const Text('Simpan'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _botPrompt(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            const VeraMascot(pose: MottoPose.avatar, size: 34, circleAvatar: true),
            const SizedBox(width: 10),
            Flexible(
              child: VeraCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
              ),
            ),
          ],
        ),
      );

  Widget _userBubble(String text, VoidCallback onTap) => Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12, left: 64),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: VeraColors.slateDark, borderRadius: BorderRadius.circular(18)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                  const Text('Ketuk untuk ubah', style: TextStyle(color: Colors.white60, fontSize: 10)),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _choiceChip(String label, VoidCallback onTap, {IconData? icon}) => VeraCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        onTap: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: VeraColors.primary),
              const SizedBox(width: 6),
            ],
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          ],
        ),
      );
}
