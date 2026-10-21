import 'package:flutter/material.dart';
import 'attachment_sheet.dart';
import 'core_api.dart';
import 'theme.dart';
import 'widgets/vera_widgets.dart';

/// Mengurutkan event odometer dari terbaru `(date DESC, odometer DESC, id DESC)`.
List<Map<String, dynamic>> sortOdometerEventsDesc(List<Map<String, dynamic>> events) {
  final list = events.map((e) => Map<String, dynamic>.from(e)).toList();
  list.sort((a, b) {
    final dc = '${b['date'] ?? ''}'.compareTo('${a['date'] ?? ''}');
    if (dc != 0) return dc;
    final oc = ((b['odometer'] as num?) ?? 0).compareTo((a['odometer'] as num?) ?? 0);
    if (oc != 0) return oc;
    return ((b['id'] as num?) ?? 0).compareTo((a['id'] as num?) ?? 0);
  });
  return list;
}

/// Menghitung selisih jarak total per kendaraan (`sum(max - min)` tiap kendaraan).
double computeOdometerDelta(List<Map<String, dynamic>> events) {
  final bounds = <int, (double, double)>{};
  for (final e in events) {
    final odo = (e['odometer'] as num?)?.toDouble();
    final vid = (e['vehicle_id'] as num?)?.toInt();
    if (odo == null || vid == null) continue;
    final cur = bounds[vid];
    if (cur == null) {
      bounds[vid] = (odo, odo);
    } else {
      bounds[vid] = (odo < cur.$1 ? odo : cur.$1, odo > cur.$2 ? odo : cur.$2);
    }
  }
  return bounds.values.fold<double>(0.0, (s, b) => s + (b.$2 - b.$1).clamp(0.0, 9999999.0));
}

/// Menghitung jarak per bulan selama 6 bulan terakhir per kendaraan secara akurat.
List<(String, double)> computeMonthlyOdometerDistance(List<Map<String, dynamic>> events, DateTime now) {
  const names = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
  final months = <(String, String)>[];
  for (var offset = 5; offset >= 0; offset--) {
    final d = DateTime(now.year, now.month - offset, 1);
    months.add((names[d.month - 1], '${d.year}-${d.month.toString().padLeft(2, '0')}'));
  }

  final byVehicle = <int, List<Map<String, dynamic>>>{};
  for (final e in events) {
    final vid = (e['vehicle_id'] as num?)?.toInt();
    if (vid != null && e['odometer'] is num) byVehicle.putIfAbsent(vid, () => []).add(e);
  }

  final totals = List<double>.filled(months.length, 0.0);
  for (final vRows in byVehicle.values) {
    vRows.sort((a, b) {
      final dc = '${a['date'] ?? ''}'.compareTo('${b['date'] ?? ''}');
      if (dc != 0) return dc;
      return ((a['odometer'] as num?) ?? 0).compareTo((b['odometer'] as num?) ?? 0);
    });
    final firstPrefix = months.first.$2;
    double? carryMax;
    for (final r in vRows) {
      final d = '${r['date'] ?? ''}';
      if (d.compareTo(firstPrefix) < 0) {
        final o = (r['odometer'] as num).toDouble();
        if (carryMax == null || o > carryMax) carryMax = o;
      }
    }
    for (var i = 0; i < months.length; i++) {
      final prefix = months[i].$2;
      double? mMin;
      double? mMax;
      for (final r in vRows) {
        if ('${r['date'] ?? ''}'.startsWith(prefix)) {
          final o = (r['odometer'] as num).toDouble();
          if (mMin == null || o < mMin) mMin = o;
          if (mMax == null || o > mMax) mMax = o;
        }
      }
      if (mMax != null && mMin != null) {
        final base = carryMax ?? mMin;
        if (mMax > base) totals[i] += (mMax - base);
        if (carryMax == null || mMax > carryMax) carryMax = mMax;
      }
    }
  }

  return [
    for (var i = 0; i < months.length; i++) (months[i].$1, totals[i]),
  ];
}

/// Halaman Odometer (`27_odometer.png` & `28_odometer_form.png`).
class OdometerPage extends StatefulWidget {
  final CoreApi api;
  final List<Map<String, dynamic>> vehicles;
  final List<Map<String, dynamic>> history;
  final AppPrefsController prefs;
  final int? initialVehicleId;
  final Future<void> Function() onChanged;

  const OdometerPage({
    super.key,
    required this.api,
    required this.vehicles,
    required this.history,
    required this.prefs,
    this.initialVehicleId,
    required this.onChanged,
  });

  @override
  State<OdometerPage> createState() => _OdometerPageState();
}

class _OdometerPageState extends State<OdometerPage> {
  int? _vehicleId;
  late List<Map<String, dynamic>> _vehicles = widget.vehicles;
  late List<Map<String, dynamic>> _history = widget.history;

  @override
  void initState() {
    super.initState();
    _vehicleId = widget.initialVehicleId;
  }

  List<Map<String, dynamic>> get _odoEvents => sortOdometerEventsDesc(
        _history
            .where((h) => h['odometer'] != null && (_vehicleId == null || h['vehicle_id'] == _vehicleId))
            .toList(),
      );

  Future<void> _reloadLocal() async {
    final v = widget.api.data('vehicle.list') as List;
    final h = widget.api.data('history.list') as List;
    if (mounted) {
      setState(() {
        _vehicles = v.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _history = h.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
    }
    await widget.onChanged();
  }

  Future<void> _add() async {
    if (_vehicles.isEmpty) {
      showVeraSnack(context, 'Tambah kendaraan dulu.');
      return;
    }
    final vId = _vehicleId ?? (_vehicles.first['id'] as int);
    final v = _vehicles.where((e) => e['id'] == vId).firstOrNull ?? _vehicles.first;
    final last = (v['current_odometer'] as num?)?.toDouble() ?? 0;
    final odoCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var date = DateTime.now();
    String? errMsg;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Catat odometer', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('${vehicleFullName(v)} · Terakhir ${formatKm(last, unit: widget.prefs.distanceUnit)}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 14),
              TextField(
                controller: odoCtrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Angka odometer terbaru',
                  suffixText: widget.prefs.distanceUnit,
                ),
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: date,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (d != null) setS(() => date = d);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Tanggal',
                    suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                  ),
                  child: Text(formatDateShort(date.toIso8601String().substring(0, 10))),
                ),
              ),
              const SizedBox(height: 10),
              TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'Catatan (opsional)')),
              if (errMsg != null) ...[
                const SizedBox(height: 8),
                Text(errMsg!, style: const TextStyle(color: VeraColors.danger, fontSize: 12.5)),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    final val = parseNumericInput(odoCtrl.text);
                    if (val == null || val < last) {
                      setS(() => errMsg = 'Odometer tidak boleh mundur di bawah ${formatKm(last, unit: widget.prefs.distanceUnit)}.');
                      return;
                    }
                    Navigator.pop(ctx, true);
                  },
                  child: const Text('Simpan odometer'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true) {
      final val = parseNumericInput(odoCtrl.text);
      if (val == null) return;
      try {
        widget.api.data('odometer.add', {
          'vehicle_id': vId,
          'date': date.toIso8601String().substring(0, 10),
          'odometer': val,
          'notes': noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
        });
        await _reloadLocal();
        if (mounted) showVeraSnack(context, 'Odometer diperbarui.');
      } catch (e) {
        if (mounted) showVeraSnack(context, '$e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _odoEvents;
    final latest = rows.isNotEmpty ? (rows.first['odometer'] as num).toDouble() : 0.0;
    final delta = computeOdometerDelta(rows);
    final now = DateTime.now();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final monthly = computeMonthlyOdometerDistance(rows, now);
    final activeMonths = monthly.where((e) => e.$2 > 0).length;
    final avgMonthly = activeMonths > 0 ? (monthly.fold<double>(0, (s, e) => s + e.$2) / activeMonths) : delta;

    return Scaffold(
      appBar: AppBar(title: const Text('Odometer')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        backgroundColor: VeraColors.slateDark,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.speed_outlined, color: VeraColors.accent),
        label: const Text('Catat'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
        children: [
          MascotSpeechBanner(
            pose: vehicleMascotPose(
              _vehicleId == null
                  ? _vehicles.firstOrNull
                  : _vehicles.where((e) => e['id'] == _vehicleId).firstOrNull,
            ),
            message: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Odometer terakhir tercatat ${formatKm(latest, unit: widget.prefs.distanceUnit)}.',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  delta > 0
                      ? 'Selisihnya +${formatKm(delta, unit: widget.prefs.distanceUnit)} dari catatan awal.'
                      : 'Catat odometer berkala untuk melacak jarak bulanan.',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          VehicleSelectorStrip(
            vehicles: _vehicles,
            selectedId: _vehicleId,
            totalCount: rows.length,
            onChanged: (v) => setState(() => _vehicleId = v),
          ),
          const SizedBox(height: 12),
          VeraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Jarak per bulan', style: TextStyle(fontSize: 12, color: Colors.grey)),
                        Text('± ${formatKm(avgMonthly, unit: widget.prefs.distanceUnit)}',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark ? VeraColors.primarySoftDark : VeraColors.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text('Rata-rata', style: TextStyle(color: VeraColors.primary, fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SixMonthBarChart(
                  data: monthly,
                  color: VeraColors.catOdometer,
                  valueFormatter: (v) => '${v.round()}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < rows.length; i++) ...[
            VeraCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: VeraColors.catOdometer.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.speed_outlined, color: VeraColors.catOdometer),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(formatKm(rows[i]['odometer'], unit: widget.prefs.distanceUnit),
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(
                          '${formatDateShort('${rows[i]['date']}')} · ${rows[i]['kind'] == 'fuel' ? 'Otomatis dari BBM' : (rows[i]['kind'] == 'maintenance' ? 'Dari servis' : 'Catatan odometer')}',
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  if (i == 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark ? VeraColors.primarySoftDark : VeraColors.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text('Terbaru', style: TextStyle(color: VeraColors.primary, fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

/// Halaman Perpajakan (`29` & `30`).
class TaxPage extends StatefulWidget {
  final CoreApi api;
  final List<Map<String, dynamic>> vehicles;
  final List<Map<String, dynamic>> history;
  final AppPrefsController prefs;
  final int? initialVehicleId;
  final Future<void> Function() onChanged;

  const TaxPage({
    super.key,
    required this.api,
    required this.vehicles,
    required this.history,
    required this.prefs,
    this.initialVehicleId,
    required this.onChanged,
  });

  @override
  State<TaxPage> createState() => _TaxPageState();
}

class _TaxPageState extends State<TaxPage> {
  late int? _vehicleId = widget.initialVehicleId;
  late List<Map<String, dynamic>> _history = widget.history;

  Future<void> _reloadLocal() async {
    final raw = widget.api.data('history.list') as List;
    if (mounted) setState(() => _history = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    await widget.onChanged();
  }

  Future<void> _add() async {
    if (widget.vehicles.isEmpty) {
      showVeraSnack(context, 'Tambah kendaraan dulu.');
      return;
    }
    final targetVehicle = widget.vehicles.where((e) => e['id'] == _vehicleId).firstOrNull ?? widget.vehicles.first;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _ChatSimpleWizard(
          title: 'Catat pembayaran pajak',
          prompt: 'Bayar pajak apa untuk ${vehicleDisplayName(targetVehicle)}?',
          choices: const [
            ('Pajak Tahunan', Icons.receipt_long_outlined, VeraColors.catTax),
            ('Pajak 5 Tahun', Icons.badge_outlined, VeraColors.primary),
          ],
          amountLabel: 'Nominal pajak',
          dateLabel: 'Jatuh tempo berikutnya',
          currency: widget.prefs.currency,
          onSave: (choice, amount, date, notes) async {
            final vId = (targetVehicle['id'] as num).toInt();
            final dStr = date.toIso8601String().substring(0, 10);
            final id = widget.api.data('tax.add', {
              'vehicle_id': vId,
              'tax_type': choice == 'Pajak 5 Tahun' ? '5_tahunan' : 'tahunan',
              'due_date': dStr,
              'amount': amount,
              'notes': notes.isEmpty ? null : notes,
            });
            widget.api.data('reminder.add', {
              'vehicle_id': vId,
              'kind': 'tax',
              'title': choice,
              'due_date': '${dStr}T00:00:00Z',
              'lead_days': widget.prefs.leadDays,
            });
            if (mounted && id is num) {
              await showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (_) => AttachmentSheet(api: widget.api, kind: 'tax', entryId: id.toInt()),
              );
            }
          },
        ),
      ),
    );
    if (saved == true) {
      await _reloadLocal();
      if (mounted) showVeraSnack(context, 'Pembayaran pajak tersimpan.');
    }
  }

  Future<void> _remove(Map<String, dynamic> r) async {
    widget.api.data('entry.remove', {'kind': 'tax', 'id': r['id']});
    await _reloadLocal();
    if (mounted) showVeraSnack(context, 'Pembayaran pajak dihapus.');
  }

  @override
  Widget build(BuildContext context) {
    final rows = _history
        .where((h) => h['kind'] == 'tax' && (_vehicleId == null || h['vehicle_id'] == _vehicleId))
        .toList();
    final hasAny = _history.any((h) => h['kind'] == 'tax');
    return Scaffold(
      appBar: AppBar(title: const Text('Pajak kendaraan')),
      floatingActionButton: !hasAny
          ? null
          : FloatingActionButton.extended(
              onPressed: _add,
              backgroundColor: VeraColors.slateDark,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add, color: VeraColors.accent),
              label: const Text('Catat pembayaran'),
            ),
      body: !hasAny
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const VeraMascot(pose: MottoPose.wave, size: 132),
                  const SizedBox(height: 14),
                  const Text('Belum ada pembayaran pajak', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  const Text('Catat pembayaran pajak untuk melacak jatuh temponya.', style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 18),
                  FilledButton.icon(onPressed: _add, icon: const Icon(Icons.receipt_long_outlined), label: const Text('Catat pembayaran')),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
              children: [
                VehicleSelectorStrip(
                  vehicles: widget.vehicles,
                  selectedId: _vehicleId,
                  totalCount: rows.length,
                  onChanged: (v) => setState(() => _vehicleId = v),
                ),
                const SizedBox(height: 12),
                if (rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: Text('Belum ada pembayaran pajak untuk kendaraan ini.', style: TextStyle(color: Colors.grey))),
                  )
                else
                  for (final r in rows) ...[
                    VeraCard(
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(color: VeraColors.catTax.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                            child: const Icon(Icons.receipt_long_outlined, color: VeraColors.catTax),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r['title'] == '5_tahunan' ? 'Pajak 5 Tahunan' : 'Pajak Tahunan', style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text('Jatuh tempo ${formatDateShort('${r['date']}')}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                              ],
                            ),
                          ),
                          Text(formatMoney(r['amount'], currency: widget.prefs.currency), style: const TextStyle(fontWeight: FontWeight.w700)),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
                            onPressed: () => _remove(r),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
    );
  }
}

/// Halaman Pengeluaran (`31` & `32`).
class ExpensePage extends StatefulWidget {
  final CoreApi api;
  final List<Map<String, dynamic>> vehicles;
  final List<Map<String, dynamic>> history;
  final AppPrefsController prefs;
  final int? initialVehicleId;
  final Future<void> Function() onChanged;

  const ExpensePage({
    super.key,
    required this.api,
    required this.vehicles,
    required this.history,
    required this.prefs,
    this.initialVehicleId,
    required this.onChanged,
  });

  @override
  State<ExpensePage> createState() => _ExpensePageState();
}

class _ExpensePageState extends State<ExpensePage> {
  late int? _vehicleId = widget.initialVehicleId;
  late List<Map<String, dynamic>> _history = widget.history;

  Future<void> _reloadLocal() async {
    final raw = widget.api.data('history.list') as List;
    if (mounted) setState(() => _history = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    await widget.onChanged();
  }

  Future<void> _add() async {
    if (widget.vehicles.isEmpty) {
      showVeraSnack(context, 'Tambah kendaraan dulu.');
      return;
    }
    const catMap = {
      'Parkir': 'parking',
      'Tol': 'toll',
      'Cuci': 'car_wash',
      'Aksesoris': 'accessories',
      'Asuransi': 'insurance',
      'Lainnya': 'other',
    };
    final targetVehicle = widget.vehicles.where((e) => e['id'] == _vehicleId).firstOrNull ?? widget.vehicles.first;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _ChatSimpleWizard(
          title: 'Catat pengeluaran',
          prompt: 'Untuk apa pengeluaran ${vehicleDisplayName(targetVehicle)} ini?',
          choices: const [
            ('Parkir', Icons.local_parking_outlined, VeraColors.info),
            ('Tol', Icons.toll_outlined, VeraColors.primary),
            ('Cuci', Icons.local_car_wash_outlined, VeraColors.catFuel),
            ('Aksesoris', Icons.auto_awesome_outlined, VeraColors.warning),
            ('Asuransi', Icons.verified_user_outlined, VeraColors.catService),
            ('Lainnya', Icons.more_horiz, Colors.grey),
          ],
          amountLabel: 'Nominal pengeluaran',
          dateLabel: 'Tanggal',
          currency: widget.prefs.currency,
          onSave: (choice, amount, date, notes) async {
            final vId = (targetVehicle['id'] as num).toInt();
            final id = widget.api.data('expense.add', {
              'vehicle_id': vId,
              'date': date.toIso8601String().substring(0, 10),
              'category': catMap[choice] ?? 'other',
              'title': notes.isEmpty ? choice : notes,
              'amount': amount,
              'notes': notes.isEmpty ? null : notes,
            });
            if (mounted && id is num) {
              await showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (_) => AttachmentSheet(api: widget.api, kind: 'expense', entryId: id.toInt()),
              );
            }
          },
        ),
      ),
    );
    if (saved == true) {
      await _reloadLocal();
      if (mounted) showVeraSnack(context, 'Pengeluaran tersimpan.');
    }
  }

  Future<void> _remove(Map<String, dynamic> r) async {
    widget.api.data('entry.remove', {'kind': 'expense', 'id': r['id']});
    await _reloadLocal();
    if (mounted) showVeraSnack(context, 'Pengeluaran dihapus.');
  }

  @override
  Widget build(BuildContext context) {
    final rows = _history
        .where((h) => h['kind'] == 'expense' && (_vehicleId == null || h['vehicle_id'] == _vehicleId))
        .toList();
    final hasAny = _history.any((h) => h['kind'] == 'expense');
    return Scaffold(
      appBar: AppBar(title: const Text('Pengeluaran')),
      floatingActionButton: !hasAny
          ? null
          : FloatingActionButton.extended(
              onPressed: _add,
              backgroundColor: VeraColors.slateDark,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add, color: VeraColors.accent),
              label: const Text('Catat pengeluaran'),
            ),
      body: !hasAny
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const VeraMascot(pose: MottoPose.wave, size: 132),
                  const SizedBox(height: 14),
                  const Text('Belum ada pengeluaran', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  const Text('Catat pengeluaran seperti parkir, tol, dan lainnya.', style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 18),
                  FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Catat pengeluaran')),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
              children: [
                VehicleSelectorStrip(
                  vehicles: widget.vehicles,
                  selectedId: _vehicleId,
                  totalCount: rows.length,
                  onChanged: (v) => setState(() => _vehicleId = v),
                ),
                const SizedBox(height: 12),
                if (rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: Text('Belum ada pengeluaran untuk kendaraan ini.', style: TextStyle(color: Colors.grey))),
                  )
                else
                  for (final r in rows) ...[
                    VeraCard(
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(color: VeraColors.catExpense.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                            child: const Icon(Icons.payments_outlined, color: VeraColors.catExpense),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r['title']?.toString() ?? 'Pengeluaran', style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(formatDateShort('${r['date']}'), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                              ],
                            ),
                          ),
                          Text(formatMoney(r['amount'], currency: widget.prefs.currency), style: const TextStyle(fontWeight: FontWeight.w700)),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
                            onPressed: () => _remove(r),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
    );
  }
}

/// Halaman Dokumen (`33` & `34`).
class DocumentPage extends StatefulWidget {
  final CoreApi api;
  final List<Map<String, dynamic>> vehicles;
  final List<Map<String, dynamic>> history;
  final AppPrefsController prefs;
  final int? initialVehicleId;
  final Future<void> Function() onChanged;

  const DocumentPage({
    super.key,
    required this.api,
    required this.vehicles,
    required this.history,
    required this.prefs,
    this.initialVehicleId,
    required this.onChanged,
  });

  @override
  State<DocumentPage> createState() => _DocumentPageState();
}

class _DocumentPageState extends State<DocumentPage> {
  late int? _vehicleId = widget.initialVehicleId;
  late List<Map<String, dynamic>> _history = widget.history;

  Future<void> _reloadLocal() async {
    final raw = widget.api.data('history.list') as List;
    if (mounted) setState(() => _history = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    await widget.onChanged();
  }

  Future<void> _add() async {
    if (widget.vehicles.isEmpty) {
      showVeraSnack(context, 'Tambah kendaraan dulu.');
      return;
    }
    const typeMap = {
      'STNK': 'stnk',
      'BPKB': 'bpkb',
      'Asuransi': 'insurance',
      'Nota servis': 'service_invoice',
      'Garansi': 'warranty',
      'Dokumen pembelian': 'purchase_document',
      'Lainnya': 'other',
    };
    final targetVehicle = widget.vehicles.where((e) => e['id'] == _vehicleId).firstOrNull ?? widget.vehicles.first;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _ChatSimpleWizard(
          title: 'Tambah dokumen',
          prompt: 'Dokumen apa untuk ${vehicleDisplayName(targetVehicle)}?',
          choices: const [
            ('STNK', Icons.credit_card_outlined, VeraColors.info),
            ('BPKB', Icons.menu_book_outlined, VeraColors.slateDark),
            ('Asuransi', Icons.verified_user_outlined, VeraColors.primary),
            ('Nota servis', Icons.receipt_outlined, VeraColors.warning),
            ('Garansi', Icons.workspace_premium_outlined, VeraColors.catFuel),
            ('Dokumen pembelian', Icons.description_outlined, VeraColors.catDocument),
            ('Lainnya', Icons.folder_outlined, Colors.grey),
          ],
          amountLabel: null,
          dateLabel: 'Masa berlaku',
          currency: widget.prefs.currency,
          onSave: (choice, _, date, notes) async {
            final vId = (targetVehicle['id'] as num).toInt();
            final dStr = date.toIso8601String().substring(0, 10);
            final id = widget.api.data('document.add', {
              'vehicle_id': vId,
              'doc_type': typeMap[choice] ?? 'other',
              'title': notes.isEmpty ? choice : notes,
              'issue_date': DateTime.now().toIso8601String().substring(0, 10),
              'expiry_date': dStr,
              'notes': notes.isEmpty ? null : notes,
            });
            if (mounted && id is num) {
              await showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (_) => AttachmentSheet(api: widget.api, kind: 'document', entryId: id.toInt()),
              );
            }
          },
        ),
      ),
    );
    if (saved == true) {
      await _reloadLocal();
      if (mounted) showVeraSnack(context, 'Dokumen tersimpan.');
    }
  }

  Future<void> _remove(Map<String, dynamic> r) async {
    widget.api.data('entry.remove', {'kind': 'document', 'id': r['id']});
    await _reloadLocal();
    if (mounted) showVeraSnack(context, 'Dokumen dihapus.');
  }

  @override
  Widget build(BuildContext context) {
    final rows = _history
        .where((h) => h['kind'] == 'document' && (_vehicleId == null || h['vehicle_id'] == _vehicleId))
        .toList();
    final hasAny = _history.any((h) => h['kind'] == 'document');
    return Scaffold(
      appBar: AppBar(title: const Text('Dokumen')),
      floatingActionButton: !hasAny
          ? null
          : FloatingActionButton.extended(
              onPressed: _add,
              backgroundColor: VeraColors.slateDark,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add, color: VeraColors.accent),
              label: const Text('Tambah dokumen'),
            ),
      body: !hasAny
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const VeraMascot(pose: MottoPose.wave, size: 132),
                    const SizedBox(height: 14),
                    const Text('Belum ada dokumen', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    const Text('Simpan foto STNK, BPKB, polis, dan nota servis di sini.',
                        textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                    const SizedBox(height: 18),
                    FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Tambah dokumen')),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
              children: [
                VehicleSelectorStrip(
                  vehicles: widget.vehicles,
                  selectedId: _vehicleId,
                  totalCount: rows.length,
                  onChanged: (v) => setState(() => _vehicleId = v),
                ),
                const SizedBox(height: 12),
                if (rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: Text('Belum ada dokumen untuk kendaraan ini.', style: TextStyle(color: Colors.grey))),
                  )
                else
                  for (final r in rows) ...[
                    VeraCard(
                      onTap: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => AttachmentSheet(api: widget.api, kind: 'document', entryId: r['id'] as int),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(color: VeraColors.catDocument.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                            child: const Icon(Icons.folder_outlined, color: VeraColors.catDocument),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r['title']?.toString() ?? 'Dokumen', style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(formatDateShort('${r['date']}'), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                              ],
                            ),
                          ),
                          const Icon(Icons.attach_file, size: 18, color: Colors.grey),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
                            onPressed: () => _remove(r),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
    );
  }
}

/// Form percakapan ringkas untuk Pajak, Pengeluaran, dan Dokumen (`30`, `32`, `34`).
class _ChatSimpleWizard extends StatefulWidget {
  final String title;
  final String prompt;
  final List<(String, IconData, Color)> choices;
  final String? amountLabel;
  final String dateLabel;
  final String currency;
  final Future<void> Function(String choice, double amount, DateTime date, String notes) onSave;

  const _ChatSimpleWizard({
    required this.title,
    required this.prompt,
    required this.choices,
    required this.amountLabel,
    required this.dateLabel,
    this.currency = 'IDR',
    required this.onSave,
  });

  @override
  State<_ChatSimpleWizard> createState() => _ChatSimpleWizardState();
}

class _ChatSimpleWizardState extends State<_ChatSimpleWizard> {
  String? _choice;
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  DateTime _date = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        title: Text(widget.title),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              children: [
                Row(
                  children: [
                    const VeraMascot(pose: MottoPose.avatar, size: 34, circleAvatar: true),
                    const SizedBox(width: 10),
                    Flexible(
                      child: VeraCard(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Text(widget.prompt, style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_choice == null)
                  Padding(
                    padding: const EdgeInsets.only(left: 44),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in widget.choices)
                          VeraCard(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            onTap: () => setState(() => _choice = c.$1),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(c.$2, size: 17, color: c.$3),
                                const SizedBox(width: 6),
                                Text(c.$1, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  )
                else ...[
                  Align(
                    alignment: Alignment.centerRight,
                    child: InkWell(
                      onTap: () => setState(() => _choice = null),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(color: VeraColors.slateDark, borderRadius: BorderRadius.circular(18)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(_choice!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                            const Text('Ketuk untuk ubah', style: TextStyle(color: Colors.white60, fontSize: 10)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  VeraCard(
                    margin: const EdgeInsets.only(left: 44),
                    child: Column(
                      children: [
                        if (widget.amountLabel != null) ...[
                          TextField(
                            controller: _amountCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(
                              labelText: widget.amountLabel,
                              prefixText: widget.currency == 'USD' ? r'$ ' : 'Rp ',
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        InkWell(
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
                            decoration: InputDecoration(
                              labelText: widget.dateLabel,
                              suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
                            ),
                            child: Text(formatDateShort(_date.toIso8601String().substring(0, 10))),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _notesCtrl,
                          decoration: const InputDecoration(labelText: 'Keterangan / catatan (opsional)'),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (_choice != null)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _saving
                        ? null
                        : () async {
                            final parsed = parseNumericInput(_amountCtrl.text);
                            if (widget.amountLabel != null && (parsed == null || parsed <= 0)) {
                              showVeraSnack(context, 'Masukkan nominal yang valid.');
                              return;
                            }
                            setState(() => _saving = true);
                            try {
                              await widget.onSave(_choice!, parsed ?? 0, _date, _notesCtrl.text.trim());
                              if (context.mounted) Navigator.of(context).pop(true);
                            } catch (e) {
                              if (context.mounted) showVeraSnack(context, '$e');
                            } finally {
                              if (mounted) setState(() => _saving = false);
                            }
                          },
                    icon: const Icon(Icons.check),
                    label: Text(_saving ? 'Menyimpan...' : 'Simpan'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Halaman Pengingat (`22` & `38`).
class ReminderListPage extends StatefulWidget {
  final CoreApi api;
  final List<Map<String, dynamic>> reminders;
  final List<Map<String, dynamic>> vehicles;
  final AppPrefsController prefs;
  final Future<void> Function() onChanged;

  const ReminderListPage({
    super.key,
    required this.api,
    required this.reminders,
    required this.vehicles,
    required this.prefs,
    required this.onChanged,
  });

  @override
  State<ReminderListPage> createState() => _ReminderListPageState();
}

class _ReminderListPageState extends State<ReminderListPage> {
  String _tab = 'all'; // all | pending | done
  int? _vehicleId;
  late List<Map<String, dynamic>> _reminders = widget.reminders;

  Future<void> _reloadLocal() async {
    final rem = widget.api.data('reminder.list') as List;
    if (mounted) setState(() => _reminders = rem.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    await widget.onChanged();
  }

  Future<void> _addCustom() async {
    if (widget.vehicles.isEmpty) {
      showVeraSnack(context, 'Tambah kendaraan dulu.');
      return;
    }
    final titleCtrl = TextEditingController();
    var dueDate = DateTime.now().add(const Duration(days: 30));
    var type = 'maintenance';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Tambah pengingat'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Judul pengingat')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: type,
                decoration: const InputDecoration(labelText: 'Jenis'),
                items: const [
                  DropdownMenuItem(value: 'maintenance', child: Text('Perawatan')),
                  DropdownMenuItem(value: 'tax', child: Text('Pajak')),
                  DropdownMenuItem(value: 'document', child: Text('Dokumen')),
                ],
                onChanged: (v) => setS(() => type = v ?? 'maintenance'),
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Jatuh tempo'),
                subtitle: Text(formatDateShort(dueDate.toIso8601String().substring(0, 10))),
                trailing: const Icon(Icons.calendar_today_outlined),
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: dueDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2100),
                  );
                  if (d != null) setS(() => dueDate = d);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      final vId = _vehicleId ?? (widget.vehicles.first['id'] as int);
      widget.api.data('reminder.add', {
        'vehicle_id': vId,
        'kind': type,
        'title': titleCtrl.text.trim(),
        'due_date': '${dueDate.toIso8601String().substring(0, 10)}T00:00:00Z',
        'lead_days': widget.prefs.leadDays,
      });
      await _reloadLocal();
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _reminders
        .where((r) => _vehicleId == null || r['reminder']['vehicle_id'] == _vehicleId)
        .toList();
    final pending = all.where((r) => r['reminder']['completed_at'] == null).toList();
    final done = all.where((r) => r['reminder']['completed_at'] != null).toList();
    final shown = _tab == 'all' ? [...pending, ...done] : (_tab == 'pending' ? pending : done);

    final urgent = pending.where((r) => ((r['days_left'] as num?)?.toInt() ?? 999) <= widget.prefs.leadDays).length;
    final bannerText = urgent > 0
        ? 'Ada $urgent pengingat yang perlu segera ditindaklanjuti.'
        : 'Semua pengingat aman untuk saat ini. Belum ada yang perlu ditindaklanjuti.';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengingat'),
        actions: [
          IconButton(
            tooltip: 'Tambah pengingat',
            icon: const Icon(Icons.notifications_none_outlined),
            onPressed: _addCustom,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCustom,
        backgroundColor: VeraColors.slateDark,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add, color: VeraColors.accent),
        label: const Text('Pengingat'),
      ),
      body: all.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const VeraMascot(pose: MottoPose.wave, size: 132),
                    const SizedBox(height: 14),
                    const Text('Belum ada pengingat', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    const Text('Pengingat perawatan & pajak akan muncul di sini secara otomatis.',
                        textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
              children: [
                MascotSpeechBanner(
                  pose: MottoPose.wave,
                  message: Text(bannerText, style: const TextStyle(fontSize: 13.5, height: 1.4)),
                ),
                const SizedBox(height: 12),
                VehicleSelectorStrip(
                  vehicles: widget.vehicles,
                  selectedId: _vehicleId,
                  totalCount: all.length,
                  onChanged: (v) => setState(() => _vehicleId = v),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'all', label: Text('Semua ${all.length}')),
                    ButtonSegment(value: 'pending', label: Text('Perlu ${pending.length}')),
                    ButtonSegment(value: 'done', label: Text('Selesai ${done.length}')),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
                const SizedBox(height: 14),
                for (final row in shown) ...[
                  _tile(context, row),
                  const SizedBox(height: 10),
                ],
              ],
            ),
    );
  }

  Widget _tile(BuildContext context, Map<String, dynamic> row) {
    final r = row['reminder'] as Map<String, dynamic>;
    final isDone = r['completed_at'] != null;
    final days = (row['days_left'] as num?)?.toInt();
    final v = widget.vehicles.where((e) => e['id'] == r['vehicle_id']).firstOrNull;
    final dueText = r['due_date'] == null ? '' : formatDateShort('${r['due_date']}'.substring(0, 10));
    final typeLabel = const {'maintenance': 'Perawatan', 'tax': 'Pajak', 'document': 'Dokumen'}[r['kind'] ?? r['type']] ?? 'Pengingat';
    final isUrgent = !isDone && days != null && days <= widget.prefs.leadDays;

    return VeraCard(
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isDone ? VeraColors.successSoft : (isUrgent ? VeraColors.warningSoft : VeraColors.primarySoft),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isDone ? Icons.check_circle_outline : Icons.oil_barrel_outlined,
              color: isDone ? VeraColors.success : (isUrgent ? VeraColors.warning : VeraColors.primary),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${r['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('$typeLabel${dueText.isNotEmpty ? ' · $dueText' : ''}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey)),
                if (v != null) Text(vehicleFullName(v), style: const TextStyle(fontSize: 11, color: Colors.grey)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isDone ? VeraColors.successSoft : (isUrgent ? VeraColors.warningSoft : VeraColors.primarySoft),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isDone ? 'Selesai' : (days == null ? 'Aktif' : '$days hari'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isDone ? VeraColors.success : (isUrgent ? VeraColors.warning : VeraColors.primary),
                  ),
                ),
              ),
              IconButton(
                tooltip: isDone ? 'Buka lagi' : 'Tandai selesai',
                icon: Icon(isDone ? Icons.replay : Icons.check_circle_outline, color: VeraColors.primary),
                onPressed: () async {
                  widget.api.data(isDone ? 'reminder.reopen' : 'reminder.complete', {'id': r['id']});
                  await _reloadLocal();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
