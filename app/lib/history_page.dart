import 'package:flutter/material.dart';
import 'core_api.dart';
import 'locale_store.dart';
import 'theme.dart';
import 'widgets/vera_widgets.dart';

const kindLabels = {
  'fuel': 'BBM',
  'odometer': 'Odometer',
  'maintenance': 'Perawatan',
  'expense': 'Pengeluaran',
  'tax': 'Pajak',
  'document': 'Dokumen',
};

const kindColors = {
  'fuel': VeraColors.catFuel,
  'odometer': VeraColors.catOdometer,
  'maintenance': VeraColors.catService,
  'expense': VeraColors.catExpense,
  'tax': VeraColors.catTax,
  'document': VeraColors.catDocument,
};

const kindIcons = {
  'fuel': Icons.local_gas_station_rounded,
  'odometer': Icons.speed_rounded,
  'maintenance': Icons.build_rounded,
  'expense': Icons.payments_rounded,
  'tax': Icons.receipt_long_rounded,
  'document': Icons.folder_rounded,
};

String money(dynamic n) => formatMoney(n);

/// Halaman Riwayat bergaya timeline dengan filter sheet, ringkasan Motto, dan edit/hapus.
class HistoryPage extends StatefulWidget {
  final CoreApi? api;
  final List<Map<String, dynamic>> items;
  final List<Map<String, dynamic>> vehicles;
  final int? vehicleId;
  final Future<void> Function() onChanged;
  final LocaleController locale;

  const HistoryPage({
    super.key,
    this.api,
    this.items = const [],
    this.vehicles = const [],
    this.vehicleId,
    this.onChanged = _noop,
    required this.locale,
  });

  static Future<void> _noop() async {}

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  int? _filterVehicleId;
  bool _allVehicles = false;
  String _kind = 'all';
  String _month = 'all';
  DateTimeRange? _customRange;

  int? get _effectiveVehicleId => _allVehicles ? null : (_filterVehicleId ?? widget.vehicleId);

  List<Map<String, dynamic>> get _filtered => widget.items.where((h) {
        final vFilter = _effectiveVehicleId;
        if (vFilter != null && (h['vehicle_id'] as num?)?.toInt() != vFilter) return false;
        if (_kind != 'all' && h['kind'] != _kind) return false;
        if (_customRange != null) {
          final d = DateTime.tryParse('${h['date']}');
          if (d == null || d.isBefore(_customRange!.start) || d.isAfter(_customRange!.end)) return false;
        } else if (_month != 'all' && !'${h['date']}'.startsWith(_month)) {
          return false;
        }
        return true;
      }).toList();

  List<String> get _months {
    final set = <String>{};
    for (final h in widget.items) {
      final d = '${h['date']}';
      if (d.length >= 7) set.add(d.substring(0, 7));
    }
    final sorted = set.toList()..sort((a, b) => b.compareTo(a));
    return ['all', ...sorted];
  }

  Future<void> _openFilterSheet() async {
    var vId = _effectiveVehicleId;
    var kind = _kind;
    var useCustom = _customRange != null;
    var range = _customRange;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final count = widget.items.where((h) {
            if (vId != null && (h['vehicle_id'] as num?)?.toInt() != vId) return false;
            if (kind != 'all' && h['kind'] != kind) return false;
            return true;
          }).length;

          final loc = widget.locale.locale;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(tr('Filter riwayat', loc), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                    TextButton(
                      onPressed: () => setS(() {
                        vId = null;
                        kind = 'all';
                        useCustom = false;
                        range = null;
                      }),
                      child: Text(tr('Reset', loc)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(tr('Kendaraan', loc), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _sheetChip(tr('Semua kendaraan', loc), vId == null, () => setS(() => vId = null)),
                    for (final v in widget.vehicles)
                      _sheetChip(vehicleDisplayName(v), vId == v['id'], () => setS(() => vId = v['id'] as int)),
                  ],
                ),
                const SizedBox(height: 14),
                Text(tr('Jenis catatan', loc), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _sheetChip(tr('Semua', loc), kind == 'all', () => setS(() => kind = 'all')),
                    for (final k in kindLabels.keys)
                      _sheetChip(tr(kindLabels[k]!, loc), kind == k, () => setS(() => kind = k)),
                  ],
                ),
                const SizedBox(height: 14),
                Text(tr('Rentang waktu', loc), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: false, label: Text(tr('Per bulan', loc))),
                    ButtonSegment(value: true, label: Text(tr('Rentang khusus', loc))),
                  ],
                  selected: {useCustom},
                  onSelectionChanged: (s) async {
                    final pickCustom = s.first;
                    if (pickCustom) {
                      final r = await showDateRangePicker(
                        context: ctx,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030),
                      );
                      if (r != null) setS(() { useCustom = true; range = r; });
                    } else {
                      setS(() { useCustom = false; range = null; });
                    }
                  },
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(tr('Batal', loc)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: () {
                          setState(() {
                            _allVehicles = vId == null;
                            _filterVehicleId = vId;
                            _kind = kind;
                            _customRange = useCustom ? range : null;
                          });
                          Navigator.pop(ctx);
                        },
                        child: Text(loc == 'en' ? 'Show $count records' : 'Tampilkan $count catatan'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _sheetChip(String label, bool selected, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? VeraColors.slateDark : VeraColors.bgLight,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : VeraColors.textPrimaryLight,
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
            ),
          ),
        ),
      );

  Future<void> _delete(Map<String, dynamic> h) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('Hapus catatan?', widget.locale.locale)),
        content: Text('${kindLabels[h['kind']] ?? h['kind']} tanggal ${h['date']} akan dihapus permanen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Batal', widget.locale.locale))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Hapus', widget.locale.locale))),
        ],
      ),
    );
    if (ok != true || widget.api == null) return;
    try {
      widget.api!.data('entry.remove', {'kind': h['kind'], 'id': h['id']});
      await widget.onChanged();
      if (mounted) showVeraSnack(context, tr('Catatan dihapus', widget.locale.locale));
    } catch (e) {
      if (mounted) showVeraSnack(context, '$e');
    }
  }

  Future<void> _edit(Map<String, dynamic> h) async {
    if (widget.api == null) return;
    try {
      final data = widget.api!.data('entry.get', {'kind': h['kind'], 'id': h['id']}) as Map<String, dynamic>;
      if (!mounted) return;
      final result = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _EditSheet(kind: h['kind'], data: data, locale: widget.locale),
      );
      if (result == null || result.isEmpty) return;
      widget.api!.data('entry.update', {'kind': h['kind'], 'id': h['id'], 'fields': result});
      await widget.onChanged();
      if (mounted) showVeraSnack(context, tr('Catatan diperbarui', widget.locale.locale));
    } catch (e) {
      if (mounted) showVeraSnack(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = widget.locale.locale;
    final items = _filtered;
    final activeVehicle = _effectiveVehicleId == null
        ? tr('Semua kendaraan', loc)
        : vehicleDisplayName(widget.vehicles.where((v) => v['id'] == _effectiveVehicleId).firstOrNull ?? {});
    final activeKind = _kind == 'all' ? (loc == 'en' ? 'All types' : 'Semua jenis') : tr(kindLabels[_kind] ?? _kind, loc);

    // Hitung catatan terbesar untuk ringkasan Motto
    Map<String, dynamic>? biggest;
    for (final r in items) {
      final a = (r['amount'] as num?)?.toDouble() ?? 0;
      if (a > ((biggest?['amount'] as num?)?.toDouble() ?? 0)) biggest = r;
    }

    // Kelompokkan per bulan
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final h in items) {
      final d = '${h['date']}';
      final key = d.length >= 7 ? d.substring(0, 7) : 'Lainnya';
      grouped.putIfAbsent(key, () => []).add(h);
    }
    final monthKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 110),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Riwayat', loc), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                  Text('$activeVehicle · $activeKind', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
            VeraCard(
              padding: const EdgeInsets.all(10),
              onTap: _openFilterSheet,
              child: const Icon(Icons.tune_rounded, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 12),
        MascotSpeechBanner(
          pose: MottoPose.wave,
          message: RichText(
            text: TextSpan(
              style: TextStyle(
                fontFamily: 'Sora',
                fontSize: 13.5,
                color: Theme.of(context).brightness == Brightness.dark ? VeraColors.textPrimaryDark : VeraColors.textPrimaryLight,
              ),
              children: [
                TextSpan(text: loc == 'en' ? 'Recorded ' : 'Tercatat '),
                TextSpan(
                  text: loc == 'en' ? '${items.length} records' : '${items.length} catatan',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (biggest != null)
                  TextSpan(
                    text: loc == 'en'
                        ? '. Largest: ${biggest['title'] ?? tr(kindLabels[biggest['kind']] ?? '${biggest['kind']}', loc)}, ${formatMoney(biggest['amount'])}.'
                        : '. Paling besar ${biggest['title'] ?? kindLabels[biggest['kind']]}, ${formatMoney(biggest['amount'])}.',
                  )
                else
                  const TextSpan(text: '.'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final k in ['all', ...kindLabels.keys])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(k == 'all' ? tr('Semua', loc) : tr(kindLabels[k]!, loc)),
                    selected: _kind == k,
                    onSelected: (_) => setState(() => _kind = k),
                  ),
                ),
            ],
          ),
        ),
        if (_months.length > 2) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final m in _months)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(m == 'all' ? 'Semua bulan' : formatMonthYear(m)),
                      selected: _month == m,
                      onSelected: (_) => setState(() {
                        _customRange = null;
                        _month = m;
                      }),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 56),
            child: Center(
              child: Text(tr('Tidak ada catatan untuk filter ini.', widget.locale.locale), textAlign: TextAlign.center),
            ),
          )
        else
          for (final mKey in monthKeys) ...[
            _monthTimelineSection(mKey, grouped[mKey]!),
            const SizedBox(height: 14),
          ],
      ],
    );
  }

  Widget _monthTimelineSection(String monthKey, List<Map<String, dynamic>> rows) {
    final total = rows.fold<double>(0, (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(color: VeraColors.primary, shape: BoxShape.circle),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(formatMonthYear(monthKey), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ),
            Text(
              '${rows.length} aktivitas${total > 0 ? ' · ${formatMoney(total)}' : ''}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final h in rows) _timelineItem(h),
      ],
    );
  }

  Widget _timelineItem(Map<String, dynamic> h) {
    final kind = '${h['kind']}';
    final color = kindColors[kind] ?? VeraColors.primary;
    final icon = kindIcons[kind] ?? Icons.history;
    final title = h['title']?.toString().isNotEmpty == true
        ? '${h['title']}'
        : (kind == 'odometer' && h['odometer'] != null
            ? formatKm(h['odometer'])
            : (kindLabels[kind] ?? kind));

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 18,
            child: Column(
              children: [
                Expanded(child: Container(width: 1.5, color: VeraColors.borderLight)),
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                Expanded(child: Container(width: 1.5, color: VeraColors.borderLight)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: VeraCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: color, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                          Text(
                            '${formatDateDayMonth('${h['date']}')}'
                            '${h['odometer'] != null ? ' · ${formatKm(h['odometer'])}' : ''}',
                            style: const TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    if ((h['amount'] as num?) != null)
                      Text(money(h['amount']), style: const TextStyle(fontWeight: FontWeight.w700)),
                    PopupMenuButton<String>(
                      onSelected: (v) => v == 'edit' ? _edit(h) : _delete(h),
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'edit', child: Text(tr('Edit', widget.locale.locale))),
                        PopupMenuItem(value: 'delete', child: Text(tr('Hapus', widget.locale.locale))),
                      ],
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
}

/// Form edit generik; hanya field yang diizinkan core yang ditampilkan.
class _EditSheet extends StatefulWidget {
  final String kind;
  final Map<String, dynamic> data;
  final LocaleController locale;
  const _EditSheet({required this.kind, required this.data, required this.locale});
  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final _controllers = <String, TextEditingController>{};
  late final _initialText = <String, String>{};
  String? _error;

  static const _fields = {
    'fuel': ['date', 'odometer', 'liters', 'price_per_liter', 'station', 'notes'],
    'odometer': ['date', 'odometer', 'notes'],
    'maintenance': ['date', 'odometer', 'title', 'notes'],
    'expense': ['date', 'category', 'title', 'amount', 'notes'],
    'tax': ['type', 'due_date', 'amount', 'notes'],
    'document': ['type', 'title', 'issue_date', 'expiry_date', 'notes'],
  };

  static const _labels = {
    'date': 'Tanggal (YYYY-MM-DD)',
    'odometer': 'Odometer (km)',
    'liters': 'Liter',
    'price_per_liter': 'Harga per liter',
    'station': 'SPBU',
    'notes': 'Catatan',
    'title': 'Judul',
    'category': 'Kategori',
    'amount': 'Nominal',
    'type': 'Jenis',
    'due_date': 'Jatuh tempo',
    'issue_date': 'Terbit',
    'expiry_date': 'Kedaluwarsa',
  };

  static const _numericKeys = {'odometer', 'liters', 'price_per_liter', 'amount'};
  static const _requiredNumericKeys = {'odometer', 'liters', 'amount'};

  String _formatInitial(String key, dynamic raw) {
    if (raw == null) return '';
    if (_numericKeys.contains(key) && raw is num) {
      return raw == raw.roundToDouble() ? '${raw.round()}' : '$raw';
    }
    final s = '$raw';
    return s == 'null' ? '' : s;
  }

  @override
  void initState() {
    super.initState();
    for (final f in _fields[widget.kind] ?? const <String>[]) {
      final text = _formatInitial(f, widget.data[f]);
      _initialText[f] = text;
      _controllers[f] = TextEditingController(text: text);
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final fields = <String, dynamic>{};
    for (final e in _controllers.entries) {
      final original = _initialText[e.key] ?? '';
      if (e.value.text == original) continue;
      final text = e.value.text.trim();
      if (text.isEmpty) {
        if (_requiredNumericKeys.contains(e.key)) {
          setState(() => _error = '${_labels[e.key] ?? e.key} wajib diisi.');
          return;
        }
        fields[e.key] = null;
      } else if (_numericKeys.contains(e.key)) {
        final parsed = parseNumericInput(text);
        if (parsed == null) {
          setState(() => _error = '${_labels[e.key] ?? e.key} harus berupa angka valid.');
          return;
        }
        if (e.key == 'liters' && parsed <= 0) {
          setState(() => _error = 'Liter harus lebih besar dari 0.');
          return;
        }
        if (parsed < 0) {
          setState(() => _error = '${_labels[e.key] ?? e.key} tidak boleh negatif.');
          return;
        }
        fields[e.key] = parsed;
      } else {
        fields[e.key] = text;
      }
    }
    Navigator.pop(context, fields);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(20),
          children: [
            Text('Edit ${kindLabels[widget.kind] ?? widget.kind}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            for (final e in _controllers.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: e.value,
                  keyboardType: _numericKeys.contains(e.key)
                      ? const TextInputType.numberWithOptions(decimal: true)
                      : TextInputType.text,
                  decoration: InputDecoration(labelText: _labels[e.key] ?? e.key),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(_error!, style: const TextStyle(color: VeraColors.danger, fontSize: 13)),
              ),
            FilledButton(onPressed: _save, child: Text(tr('Simpan perubahan', widget.locale.locale))),
          ],
        ),
      );
}
