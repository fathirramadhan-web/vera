import 'package:flutter/material.dart';
import 'privacy_notices.dart';

/// Kelola kendaraan: ganti panggilan & hapus (dengan konfirmasi cascade).
class VehicleManager extends StatefulWidget {
  final List<Map<String, dynamic>> vehicles;
  final int? currentId;
  final Future<void> Function(int id, String nickname) onRename;
  final Future<void> Function(int id) onRemove;
  const VehicleManager({super.key, required this.vehicles, this.currentId,
    required this.onRename, required this.onRemove});

  @override
  State<VehicleManager> createState() => _VehicleManagerState();
}

class _VehicleManagerState extends State<VehicleManager> {
  String? _error;

  String _name(Map<String, dynamic> v) => (v['nickname']?.isNotEmpty ?? false)
      ? v['nickname'] : '${v['model'] ?? ''} ${v['brand'] ?? ''}'.trim();

  Future<void> _rename(Map<String, dynamic> v) async {
    final c = TextEditingController(text: v['nickname'] ?? '');
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Ganti panggilan'),
      content: TextField(controller: c, autofocus: true, decoration: const InputDecoration(labelText: 'Panggilan')),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Simpan'))],
    ));
    if (ok != true) return;
    try { await widget.onRename(v['id'] as int, c.text.trim()); }
    catch (e) { if (mounted) setState(() => _error = '$e'); }
  }

  Future<void> _remove(Map<String, dynamic> v) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: Text('Hapus ${_name(v)}?'),
      content: const Text(vehicleDeleteCascade),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus'))],
    ));
    if (ok != true) return;
    try { await widget.onRemove(v['id'] as int); }
    catch (e) { if (mounted) setState(() => _error = '$e'); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Kelola kendaraan')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8),
        child: Text(_error!, style: const TextStyle(color: Colors.red))),
      for (final v in widget.vehicles)
        Card(child: ListTile(
          leading: const Icon(Icons.directions_car_outlined),
          title: Text(_name(v)),
          subtitle: v['id'] == widget.currentId ? const Text('Sedang dipilih') : null,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(icon: const Icon(Icons.edit_outlined), tooltip: 'Ganti panggilan', onPressed: () => _rename(v)),
            IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Hapus', onPressed: () => _remove(v)),
          ]),
        )),
    ]));
}
