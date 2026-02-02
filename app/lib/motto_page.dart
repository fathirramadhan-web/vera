import 'package:flutter/material.dart';
import 'motto.dart';
import 'assistant_store.dart';
import 'locale_store.dart';

class MottoPage extends StatefulWidget {
  final List<Map<String, dynamic>> history;
  final List<Map<String, dynamic>> vehicles;
  const MottoPage({super.key, required this.history, required this.vehicles, required this.locale});
  final LocaleController locale;

  @override
  State<MottoPage> createState() => _MottoPageState();
}

class _MottoPageState extends State<MottoPage> {
  final _input = TextEditingController();
  final _messages = <({String text, List<String> sources})>[];
  List<String> _suggestions = const [];
  int? _vehicle;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final draft = await AssistantStore.loadDraft();
    final suggestions = await AssistantStore.suggestions();
    final last = await AssistantStore.loadLastChat();
    if (!mounted) return;
    setState(() {
      if (draft != null) _input.text = draft;
      _suggestions = suggestions;
      for (final m in last) {
        _messages.add((text: m['q']!, sources: const []));
        _messages.add((text: m['a']!, sources: const []));
      }
    });
  }

  Future<void> _send() async {
    final q = _input.text.trim();
    if (q.isEmpty) return;
    final a = Motto.answer(q, widget.history, vehicleId: _vehicle);
    setState(() {
      _messages.add((text: q, sources: const []));
      _messages.add((text: a.text, sources: a.sources));
      _input.clear();
    });
    await AssistantStore.saveDraft('');
    final s = await AssistantStore.addSuggestion(q);
    if (!mounted) return;
    setState(() => _suggestions = s);
    await AssistantStore.saveLastChat([
      for (var i = 0; i < _messages.length; i += 2)
        {'q': _messages[i].text, 'a': _messages[i + 1].text},
    ]);
  }

  Future<void> _onChangedDraft(String v) async {
    await AssistantStore.saveDraft(v);
    setState(() {}); // refresh tombol saran (draft berubah)
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('Tanya Motto', widget.locale.locale))),
    body: Column(children: [
      Padding(padding: const EdgeInsets.all(12), child: DropdownButtonFormField<int?>(
        initialValue: _vehicle,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Kendaraan'),
        items: [
          DropdownMenuItem(value: null, child: Text(tr('Semua kendaraan', widget.locale.locale))),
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
      if (_suggestions.isNotEmpty) Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Wrap(spacing: 8, children: [
          for (final s in _suggestions) ActionChip(
            label: Text(s, style: const TextStyle(fontSize: 12)),
            onPressed: () { _input.text = s; _send(); },
          ),
        ]),
      ),
      SafeArea(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
        Expanded(child: TextField(controller: _input, decoration: const InputDecoration(
          hintText: 'Contoh: berapa pengeluaran BBM?', border: OutlineInputBorder()),
          onChanged: _onChangedDraft,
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
