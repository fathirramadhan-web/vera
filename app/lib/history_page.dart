import 'package:flutter/material.dart';
import 'core_api.dart';
import 'locale_store.dart';

const kindLabels = {'fuel': 'Isi BBM', 'odometer': 'Odometer', 'maintenance': 'Perawatan',
  'expense': 'Pengeluaran', 'tax': 'Pajak', 'document': 'Dokumen'};
const kindColors = {'fuel': Color(0xFF16A34A), 'odometer': Color(0xFF0891B2),
  'maintenance': Color(0xFF7C3AED), 'expense': Color(0xFFDB2777),
  'tax': Color(0xFFDC2626), 'document': Color(0xFF4B5563)};
const kindIcons = {'fuel': Icons.local_gas_station, 'odometer': Icons.speed, 'maintenance': Icons.build,
  'expense': Icons.payments, 'tax': Icons.receipt_long, 'document': Icons.folder};

String money(dynamic n) => 'Rp${((n as num?)?.toInt() ?? 0).toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.')}';

/// Riwayat dengan filter jenis/bulan dan aksi edit/hapus.
class HistoryPage extends StatefulWidget {
  final CoreApi? api;
  final List<Map<String, dynamic>> items;
  final List<Map<String, dynamic>> vehicles;
  final int? vehicleId;
  final Future<void> Function() onChanged;
  const HistoryPage({super.key, this.api, this.items = const [], this.vehicles = const [],
    this.vehicleId, this.onChanged = _noop, required this.locale});
  final LocaleController locale;
  static Future<void> _noop() async {}
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String _kind = 'all';
  String _month = 'all';

  List<Map<String, dynamic>> get _filtered => widget.items.where((h) {
    if (widget.vehicleId != null && (h['vehicle_id'] as num).toInt() != widget.vehicleId) return false;
    if (_kind != 'all' && h['kind'] != _kind) return false;
    if (_month != 'all' && !('${h['date']}'.startsWith(_month))) return false;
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

  Future<void> _delete(Map<String, dynamic> h) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: Text(tr('Hapus catatan?', widget.locale.locale)),
      content: Text('${kindLabels[h['kind']] ?? h['kind']} tanggal ${h['date']} akan dihapus permanen.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Batal', widget.locale.locale))),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Hapus', widget.locale.locale)))],
    ));
    if (ok != true || widget.api == null) return;
    try {
      await widget.api!.data('entry.remove', {'kind': h['kind'], 'id': h['id']});
      await widget.onChanged();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Catatan dihapus', widget.locale.locale))));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _edit(Map<String, dynamic> h) async {
    if (widget.api == null) return;
    try {
      final data = await widget.api!.data('entry.get', {'kind': h['kind'], 'id': h['id']}) as Map<String, dynamic>;
      if (!mounted) return;
      final result = await showModalBottomSheet<Map<String, dynamic>>(context: context, isScrollControlled: true,
        builder: (_) => _EditSheet(kind: h['kind'], data: data, locale: widget.locale));
      if (result == null || result.isEmpty) return;
      await widget.api!.data('entry.update', {'kind': h['kind'], 'id': h['id'], 'fields': result});
      await widget.onChanged();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Catatan diperbarui', widget.locale.locale))));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 100), children: [
      Text(tr('Riwayat', widget.locale.locale), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
      const SizedBox(height: 4), Text(tr('Semua catatan kendaraanmu', widget.locale.locale), style: const TextStyle(color: Colors.grey)),
      const SizedBox(height: 16),
      SizedBox(height: 40, child: ListView(scrollDirection: Axis.horizontal, children: [
        for (final k in ['all', ...kindLabels.keys])
          Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(
            label: Text(k == 'all' ? tr('Semua', widget.locale.locale) : kindLabels[k]!),
            selected: _kind == k, onSelected: (_) => setState(() => _kind = k))),
      ])),
      const SizedBox(height: 8),
      SizedBox(height: 40, child: ListView(scrollDirection: Axis.horizontal, children: [
        for (final m in _months)
          Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(
            label: Text(m == 'all' ? tr('Semua bulan', widget.locale.locale) : m), selected: _month == m,
            onSelected: (_) => setState(() => _month = m))),
      ])),
      const SizedBox(height: 16),
      if (items.isEmpty) Padding(padding: const EdgeInsets.only(top: 60), child: Center(
        child: Text(tr('Tidak ada catatan untuk filter ini.', widget.locale.locale), textAlign: TextAlign.center)))
      else ...items.map((h) => Card(margin: const EdgeInsets.only(bottom: 8), child: ListTile(
        leading: CircleAvatar(backgroundColor: kindColors[h['kind']] ?? Colors.blueGrey,
          child: Icon(kindIcons[h['kind']] ?? Icons.history, color: Colors.white)),
        title: Text(h['title'] ?? kindLabels[h['kind']] ?? '${h['kind']}'),
        subtitle: Text('${h['date']} · ${kindLabels[h['kind']] ?? h['kind']}'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if ((h['amount'] as num?) != null) Text(money(h['amount']), style: const TextStyle(fontWeight: FontWeight.bold)),
          PopupMenuButton<String>(onSelected: (v) => v == 'edit' ? _edit(h) : _delete(h), itemBuilder: (_) => [
            PopupMenuItem(value: 'edit', child: Text(tr('Edit', widget.locale.locale))), PopupMenuItem(value: 'delete', child: Text(tr('Hapus', widget.locale.locale))),
          ]),
        ]),
      ))),
    ]);
  }
}

/// Form edit generik; hanya field yang diizinkan core yang ditampilkan.
class _EditSheet extends StatefulWidget {
  final String kind;
  final Map<String, dynamic> data;
  const _EditSheet({required this.kind, required this.data, required this.locale});
  final LocaleController locale;
  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final _controllers = <String, TextEditingController>{};

  static const _fields = {
    'fuel': ['date', 'odometer', 'liters', 'price_per_liter', 'station', 'notes'],
    'odometer': ['date', 'odometer', 'notes'],
    'maintenance': ['date', 'odometer', 'title', 'notes'],
    'expense': ['date', 'category', 'title', 'amount', 'notes'],
    'tax': ['type', 'due_date', 'amount', 'notes'],
    'document': ['type', 'title', 'issue_date', 'expiry_date', 'notes'],
  };

  static const _labels = {'date': 'Tanggal (YYYY-MM-DD)', 'odometer': 'Odometer (km)', 'liters': 'Liter',
    'price_per_liter': 'Harga per liter', 'station': 'SPBU', 'notes': 'Catatan', 'title': 'Judul',
    'category': 'Kategori', 'amount': 'Nominal', 'type': 'Jenis', 'due_date': 'Jatuh tempo',
    'issue_date': 'Terbit', 'expiry_date': 'Kedaluwarsa'};

  @override
  void initState() {
    super.initState();
    for (final f in _fields[widget.kind] ?? const <String>[]) {
      _controllers[f] = TextEditingController(text: '${widget.data[f] ?? ''}'.replaceAll('null', ''));
    }
  }

  @override
  void dispose() { for (final c in _controllers.values) { c.dispose(); } super.dispose(); }

  void _save() {
    final fields = <String, dynamic>{};
    for (final e in _controllers.entries) {
      final original = '${widget.data[e.key] ?? ''}'.replaceAll('null', '');
      if (e.value.text == original) continue;
      final text = e.value.text.trim();
      fields[e.key] = text.isEmpty ? null : (num.tryParse(text) ?? text);
    }
    Navigator.pop(context, fields);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [
      Text('Edit ${kindLabels[widget.kind] ?? widget.kind}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      for (final e in _controllers.entries) Padding(padding: const EdgeInsets.only(bottom: 12),
        child: TextField(controller: e.value, decoration: InputDecoration(labelText: _labels[e.key] ?? e.key,
          border: const OutlineInputBorder()))),
      FilledButton(onPressed: _save, child: Text(tr('Simpan perubahan', widget.locale.locale))),
    ]));
}
