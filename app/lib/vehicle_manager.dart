import 'package:flutter/material.dart';
import 'locale_store.dart';
import 'privacy_notices.dart';
import 'widgets/vera_widgets.dart';

/// Kelola kendaraan: ganti panggilan & hapus (dengan konfirmasi cascade).
class VehicleManager extends StatefulWidget {
  final List<Map<String, dynamic>> vehicles;
  final int? currentId;
  final String locale;
  final Future<void> Function(int id, String nickname) onRename;
  final Future<void> Function(int id) onRemove;
  final Future<(List<Map<String, dynamic>>, int?)> Function()? onReload;
  const VehicleManager({
    super.key,
    required this.vehicles,
    this.currentId,
    this.locale = 'id',
    required this.onRename,
    required this.onRemove,
    this.onReload,
  });

  @override
  State<VehicleManager> createState() => _VehicleManagerState();
}

class _VehicleManagerState extends State<VehicleManager> {
  String? _error;
  late List<Map<String, dynamic>> _vehicles = _copy(widget.vehicles);
  late int? _currentId = widget.currentId;

  static List<Map<String, dynamic>> _copy(List<Map<String, dynamic>> src) =>
      src.map((e) => Map<String, dynamic>.from(e)).toList();

  @override
  void didUpdateWidget(covariant VehicleManager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.vehicles != oldWidget.vehicles) _vehicles = _copy(widget.vehicles);
    if (widget.currentId != oldWidget.currentId) _currentId = widget.currentId;
  }

  Future<void> _syncAfterMutation({int? renamedId, String? nickname, int? removedId}) async {
    if (widget.onReload != null) {
      final (fresh, curId) = await widget.onReload!();
      if (!mounted) return;
      setState(() {
        _vehicles = _copy(fresh);
        _currentId = curId;
        _error = null;
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      if (renamedId != null) {
        _vehicles = [
          for (final item in _vehicles)
            if ((item['id'] as num?)?.toInt() == renamedId)
              {...item, 'nickname': nickname}
            else
              item,
        ];
      }
      if (removedId != null) {
        _vehicles = _vehicles.where((item) => (item['id'] as num?)?.toInt() != removedId).toList();
        if (_currentId == removedId) {
          _currentId = _vehicles.isEmpty ? null : (_vehicles.first['id'] as num?)?.toInt();
        }
      }
      _error = null;
    });
  }

  Future<void> _rename(Map<String, dynamic> v) async {
    final loc = widget.locale;
    final c = TextEditingController(text: '${v['nickname'] ?? ''}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('Ganti panggilan', loc)),
        content: TextField(controller: c, autofocus: true, decoration: InputDecoration(labelText: tr('Panggilan', loc))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Batal', loc))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Simpan', loc))),
        ],
      ),
    );
    if (ok != true) return;
    final id = (v['id'] as num).toInt();
    final nick = c.text.trim();
    try {
      await widget.onRename(id, nick);
      await _syncAfterMutation(renamedId: id, nickname: nick);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _remove(Map<String, dynamic> v) async {
    final loc = widget.locale;
    final title = vehicleTitleName(v);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(loc == 'en' ? 'Delete $title?' : 'Hapus $title?'),
        content: Text(vehicleDeleteCascadeFor(loc)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Batal', loc))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Hapus', loc))),
        ],
      ),
    );
    if (ok != true) return;
    final id = (v['id'] as num).toInt();
    try {
      await widget.onRemove(id);
      await _syncAfterMutation(removedId: id);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  String? _subtitle(Map<String, dynamic> v, String title) {
    final full = vehicleFullName(v);
    final parts = <String>[
      if (full.isNotEmpty && full != title) full,
      if ((v['id'] as num?)?.toInt() == _currentId) tr('Sedang dipilih', widget.locale),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final loc = widget.locale;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Kelola kendaraan', loc))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          if (_vehicles.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text(tr('Belum ada kendaraan.', loc))),
            ),
          for (final v in _vehicles)
            Builder(builder: (context) {
              final title = vehicleTitleName(v);
              final sub = _subtitle(v, title);
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.directions_car_outlined),
                  title: Text(title),
                  subtitle: sub == null ? null : Text(sub),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: tr('Ganti panggilan', loc),
                        onPressed: () => _rename(v),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: tr('Hapus', loc),
                        onPressed: () => _remove(v),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
