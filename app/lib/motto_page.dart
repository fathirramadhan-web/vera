import 'package:flutter/material.dart';
import 'motto.dart';

class MotoPage extends StatefulWidget {
  final List<Map<String, dynamic>> history;
  final List<Map<String, dynamic>> vehicles;
  const MotoPage({super.key, required this.history, required this.vehicles});

  @override
  State<MotoPage> createState() => _MotoPageState();
}

class _MotoPageState extends State<MotoPage> {
  final _input = TextEditingController();
  final _messages = <({String text, List<String> sources})>[];
  int? _vehicle;

  void _send() {
    final q = _input.text.trim();
    if (q.isEmpty) return;
    final a = Motto.answer(q, widget.history, vehicleId: _vehicle);
    setState(() {
      _messages.add((text: q, sources: const []));
      _messages.add((text: a.text, sources: a.sources));
      _input.clear();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Tanya Motto')),
    body: Column(children: [
      Padding(padding: const EdgeInsets.all(12), child: DropdownButtonFormField<int?>(
        initialValue: _vehicle,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Kendaraan'),
        items: [
          const DropdownMenuItem(value: null, child: Text('Semua kendaraan')),
          ...widget.vehicles.map((v) => DropdownMenuItem(value: v['id'] as int,
            child: Text('${v['brand']} ${v['model']}'))),
        ],
        onChanged: (v) => setState(() => _vehicle = v),
      )),
      Expanded(child: ListView(padding: const EdgeInsets.all(16), children: [
        const Card(child: Padding(padding: EdgeInsets.all(16), child: Text(
          'Motto menjawab dari catatan di perangkatmu. Setiap angka menyertakan '
          'sumber Riwayat agar bisa diperiksa. Tidak mengubah data otomatis.'))),
        ..._messages.map(_bubble),
      ])),
      SafeArea(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
        Expanded(child: TextField(controller: _input, decoration: const InputDecoration(
          hintText: 'Contoh: berapa pengeluaran BBM?', border: OutlineInputBorder()),
          onSubmitted: (_) => _send())),
        IconButton.filled(onPressed: _send, icon: const Icon(Icons.send)),
      ]))),
    ]),
  );

  Widget _bubble(({String text, List<String> sources}) m) => Align(
    alignment: m.sources.isEmpty ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: m.sources.isEmpty ? const Color(0xFF1B4FD8) : Colors.grey.withValues(alpha: .15), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(m.text, style: TextStyle(color: m.sources.isEmpty ? Colors.white : null)),
        if (m.sources.isNotEmpty) ...[const SizedBox(height: 8),
          Text(m.sources.join('\n'), style: const TextStyle(fontSize: 11, color: Colors.grey))],
      ])),
  );
}
