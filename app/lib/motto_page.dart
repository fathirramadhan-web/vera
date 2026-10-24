import 'package:flutter/material.dart';
import 'assistant_store.dart';
import 'locale_store.dart';
import 'motto.dart';
import 'motto_ai.dart';
import 'theme.dart';
import 'widgets/vera_widgets.dart';

/// Halaman Tanya Motto (`21_tanya_otto.png` + `SPECIFICATION.md §4.13`).
/// Mendukung OpenRouter (`:free` / `openrouter/free`) saat key terpasang & online,
/// dengan fallback otomatis ke Motto lokal offline.
class MottoPage extends StatefulWidget {
  final List<Map<String, dynamic>> history;
  final List<Map<String, dynamic>> vehicles;
  final List<Map<String, dynamic>> reminders;
  final LocaleController locale;
  final VoidCallback? onSignInGoogle;
  final ValueChanged<String>? onOpenAction;
  final bool isSignedIn;

  const MottoPage({
    super.key,
    required this.history,
    required this.vehicles,
    this.reminders = const [],
    required this.locale,
    this.onSignInGoogle,
    this.onOpenAction,
    this.isSignedIn = false,
  });

  @override
  State<MottoPage> createState() => _MottoPageState();
}

class _MottoPageState extends State<MottoPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _aiClient = MottoAiClient();
  final _messages = <({String text, List<String> sources, List<MottoAction> actions, bool isUser})>[];
  static List<String> _defaultSuggestions(String loc) => loc == 'en'
      ? const [
          'How much spent on fuel?',
          'How often do I refuel?',
          'Total service cost?',
          'Latest odometer?',
          'Any active reminders?',
          'Log fuel',
        ]
      : const [
          'Berapa pengeluaran BBM?',
          'Berapa lama sekali pengisian?',
          'Total biaya servis?',
          'Odometer terakhir?',
          'Ada pengingat apa?',
          'Catat isi bensin',
        ];

  late List<String> _suggestions = _defaultSuggestions(widget.locale.locale);
  int? _vehicle;
  final Set<int> _expandedSources = {};
  String _apiKey = '';
  String _model = defaultOpenRouterFreeModel;
  bool _thinking = false;

  bool get _aiActive => MottoAiClient.resolveKey(_apiKey).isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _loadSaved() async {
    final draft = await AssistantStore.loadDraft();
    final savedSugg = await AssistantStore.suggestions();
    final last = await AssistantStore.loadLastChat();
    final aiCfg = await AssistantStore.loadAiConfig();
    if (!mounted) return;
    setState(() {
      _apiKey = aiCfg.apiKey;
      _model = aiCfg.model;
      if (draft != null) _input.text = draft;
      if (savedSugg.isNotEmpty) _suggestions = savedSugg;
      for (final m in last) {
        _messages.add((text: '${m['q'] ?? ''}', sources: const [], actions: const [], isUser: true));
        final srcs = (m['sources'] as List?)?.map((e) => '$e').toList() ?? const <String>[];
        _messages.add((text: '${m['a'] ?? ''}', sources: srcs, actions: const [], isUser: false));
      }
    });
    _scrollToBottom();
  }

  Future<void> _send([String? preset]) async {
    final q = (preset ?? _input.text).trim();
    if (q.isEmpty || _thinking) return;

    final priorTurns = _messages.map((m) => (text: m.text, isUser: m.isUser)).toList();
    final localHint = Motto.answer(
      q,
      widget.history,
      vehicleId: _vehicle,
      vehicles: widget.vehicles,
      reminders: widget.reminders,
      locale: widget.locale.locale,
    );

    setState(() {
      _messages.add((text: q, sources: const [], actions: const [], isUser: true));
      if (preset == null) _input.clear();
      if (_aiActive && localHint.actions.isEmpty) _thinking = true;
    });
    _scrollToBottom();
    await AssistantStore.saveDraft('');

    late String replyText;
    late List<String> replySources;
    List<MottoAction> replyActions = const [];

    // Jika perintah "catat ...", langsung kembalikan tombol aksi cepat lokal.
    if (localHint.actions.isNotEmpty || !_aiActive) {
      replyText = localHint.text;
      replySources = localHint.sources;
      replyActions = localHint.actions;
    } else {
      final res = await _aiClient.ask(
        question: q,
        apiKey: _apiKey,
        model: _model,
        vehicles: widget.vehicles,
        history: widget.history,
        reminders: widget.reminders,
        chatHistory: priorTurns,
        vehicleId: _vehicle,
        locale: widget.locale.locale,
      );
      replyText = res.text;
      replySources = res.sources;
      if (res.usedLocalFallback && res.errorNote != null && mounted) {
        showVeraSnack(
          context,
          widget.locale.locale == 'en'
              ? 'OpenRouter unavailable (${res.errorNote}), switched to offline Motto.'
              : 'OpenRouter gagal (${res.errorNote}), memakai Motto offline.',
        );
      }
    }

    if (!mounted) return;
    setState(() {
      _thinking = false;
      _messages.add((text: replyText, sources: replySources, actions: replyActions, isUser: false));
    });
    _scrollToBottom();

    final s = await AssistantStore.addSuggestion(q);
    if (!mounted) return;
    setState(() => _suggestions = s);
    await AssistantStore.saveLastChat([
      for (var i = 0; i + 1 < _messages.length; i += 2)
        {
          'q': _messages[i].text,
          'a': _messages[i + 1].text,
          'sources': _messages[i + 1].sources,
        },
    ]);
  }

  Future<void> _clearChat() async {
    setState(() {
      _messages.clear();
      _expandedSources.clear();
    });
    await AssistantStore.saveLastChat(const []);
  }

  Future<void> _openAiConfig() async {
    final loc = widget.locale.locale;
    final keyCtrl = TextEditingController(text: _apiKey);
    var selectedModel = _model;
    var models = List<(String, String)>.from(presetFreeModels);
    if (!models.any((m) => m.$1 == selectedModel)) {
      models.insert(0, (selectedModel, selectedModel));
    }
    var loadingModels = false;
    String? fetchError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.of(ctx).viewInsets.bottom + 22),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loc == 'en' ? 'Motto AI (OpenRouter Free)' : 'AI Motto (OpenRouter Gratis)',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  loc == 'en'
                      ? 'Connect an OpenRouter API key (free at openrouter.ai/keys) to unlock natural conversations. Only :free models are allowed.'
                      : 'Masukkan OpenRouter API key (gratis di openrouter.ai/keys) agar Motto bisa menjawab bebas layaknya AI. Hanya memakai model :free (Rp0).',
                  style: const TextStyle(fontSize: 12, color: Colors.grey, height: 1.4),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: keyCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'OpenRouter API Key',
                    hintText: 'sk-or-v1-...',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () => keyCtrl.clear(),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      loc == 'en' ? 'Free Model (:free)' : 'Model Gratis (:free)',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    TextButton.icon(
                      onPressed: loadingModels
                          ? null
                          : () async {
                              setS(() {
                                loadingModels = true;
                                fetchError = null;
                              });
                              try {
                                final live = await _aiClient.fetchFreeModels();
                                if (live.isNotEmpty) {
                                  setS(() {
                                    models = live;
                                    if (!models.any((m) => m.$1 == selectedModel)) {
                                      selectedModel = models.first.$1;
                                    }
                                  });
                                }
                              } catch (e) {
                                setS(() => fetchError = '$e');
                              } finally {
                                setS(() => loadingModels = false);
                              }
                            },
                      icon: loadingModels
                          ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.refresh, size: 16),
                      label: Text(loc == 'en' ? 'Refresh :free' : 'Muat :free live', style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
                if (fetchError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(fetchError!, style: const TextStyle(fontSize: 11, color: VeraColors.danger)),
                  ),
                DropdownButtonFormField<String>(
                  value: selectedModel,
                  isExpanded: true,
                  items: [
                    for (final m in models)
                      DropdownMenuItem(
                        value: m.$1,
                        child: Text('${m.$2} (${m.$1})', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setS(() => selectedModel = v);
                  },
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      await AssistantStore.saveAiConfig(apiKey: keyCtrl.text.trim(), model: selectedModel);
                      if (mounted) {
                        setState(() {
                          _apiKey = keyCtrl.text.trim();
                          _model = selectedModel;
                        });
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: Text(tr('Simpan', loc)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    keyCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = widget.locale.locale;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedVehicle = widget.vehicles.any((v) => v['id'] == _vehicle) ? _vehicle : null;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            const VeraMascot(pose: MottoPose.avatar, size: 38, circleAvatar: true),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Tanya Motto', loc), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text(
                    _aiActive ? 'OpenRouter · $_model' : tr('Asisten lokal kendaraanmu.', loc),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: loc == 'en' ? 'OpenRouter AI Settings' : 'Pengaturan AI OpenRouter',
            icon: Icon(
              _aiActive ? Icons.auto_awesome : Icons.auto_awesome_outlined,
              size: 20,
              color: _aiActive ? VeraColors.primary : null,
            ),
            onPressed: _openAiConfig,
          ),
          if (_messages.isNotEmpty)
            IconButton(
              tooltip: tr('Bersihkan chat', loc),
              icon: const Icon(Icons.delete_sweep_outlined, size: 20),
              onPressed: _clearChat,
            ),
        ],
      ),
      body: Column(
        children: [
          if (widget.vehicles.isNotEmpty)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(tr('Semua kendaraan', loc), style: const TextStyle(fontSize: 12)),
                      selected: selectedVehicle == null,
                      onSelected: (_) => setState(() => _vehicle = null),
                    ),
                  ),
                  for (final v in widget.vehicles)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(vehicleDisplayName(v), style: const TextStyle(fontSize: 12)),
                        selected: selectedVehicle == v['id'],
                        onSelected: (_) => setState(() => _vehicle = v['id'] as int?),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
              children: [
                VeraCard(
                  margin: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _aiActive
                                  ? (loc == 'en' ? 'Motto AI · OpenRouter Free Active' : 'Motto AI · OpenRouter Gratis Aktif')
                                  : tr('Teman nyatet kendaraanmu · Mode Lokal', loc),
                              style: const TextStyle(color: VeraColors.primary, fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ),
                          InkWell(
                            onTap: _openAiConfig,
                            child: Text(
                              _aiActive
                                  ? (loc == 'en' ? 'Switch model' : 'Ganti model')
                                  : (loc == 'en' ? 'Enable AI' : 'Aktifkan AI'),
                              style: const TextStyle(color: VeraColors.primary, fontSize: 11.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(tr('Mau ngobrol soal kendaraanmu?', loc), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                        _aiActive
                            ? (loc == 'en'
                                ? 'Powered by $_model with your local vehicle records as context. Falls back to offline mode anytime.'
                                : 'Dijawab oleh $_model menggunakan konteks catatan kendaraanmu. Otomatis kembali ke mode offline bila tanpa internet.')
                            : tr('Motto menjawab langsung dari catatan offline di perangkatmu beserta sitasi Riwayat (tanpa mengirim data ke server).', loc),
                        style: TextStyle(fontSize: 12.5, color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
                      ),
                      if (!widget.isSignedIn && widget.onSignInGoogle != null) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: widget.onSignInGoogle,
                            icon: const Icon(Icons.login, size: 18, color: VeraColors.primary),
                            label: Text(tr('Masuk dengan Google (opsional)', loc)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                for (var i = 0; i < _messages.length; i++) _bubble(i, _messages[i], loc),
                if (_thinking)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: VeraCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                          const SizedBox(width: 10),
                          Text(
                            loc == 'en' ? 'Motto is thinking...' : 'Motto sedang berpikir...',
                            style: const TextStyle(fontSize: 12.5, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_suggestions.isNotEmpty)
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  for (final s in _suggestions.take(6))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(s, style: const TextStyle(fontSize: 12)),
                        onPressed: () => _send(s),
                      ),
                    ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          decoration: InputDecoration(hintText: tr('Tanya atau ketik "catat bensin"...', loc)),
                          onChanged: (v) => AssistantStore.saveDraft(v),
                          onSubmitted: (_) => _send(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: VeraColors.slateDark,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: _thinking ? null : () => _send(),
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _aiActive
                        ? (loc == 'en'
                            ? 'AI answers use OpenRouter :free model. Always verify cited records.'
                            : 'Jawaban AI memakai model :free OpenRouter. Periksa catatan sumber sebelum mencatat.')
                        : tr('Motto membaca database lokal secara offline. Periksa sumber sebelum mencatat.', loc),
                    style: const TextStyle(fontSize: 10.5, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(int idx, ({String text, List<String> sources, List<MottoAction> actions, bool isUser}) m, String loc) {
    final expanded = _expandedSources.contains(idx);
    return Align(
      alignment: m.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(bottom: 12, left: m.isUser ? 48 : 0, right: m.isUser ? 0 : 36),
        child: m.isUser
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: VeraColors.slateDark,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(m.text, style: const TextStyle(color: Colors.white, fontSize: 13.5)),
              )
            : VeraCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.text, style: const TextStyle(fontSize: 13.5, height: 1.4)),
                    if (m.actions.isNotEmpty && widget.onOpenAction != null) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final act in m.actions)
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 40),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                backgroundColor: Theme.of(context).brightness == Brightness.dark
                                    ? VeraColors.primarySoftDark
                                    : VeraColors.primarySoft,
                                foregroundColor: Theme.of(context).brightness == Brightness.dark
                                    ? VeraColors.accent
                                    : VeraColors.primaryDark,
                                iconColor: Theme.of(context).brightness == Brightness.dark
                                    ? VeraColors.accent
                                    : VeraColors.primaryDark,
                              ),
                              onPressed: () {
                                Navigator.of(context).pop();
                                widget.onOpenAction!(act.kind);
                              },
                              icon: const Icon(Icons.add_circle_outline, size: 16),
                              label: Text(act.label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                            ),
                        ],
                      ),
                    ],
                    if (m.sources.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () => setState(() {
                          if (expanded) {
                            _expandedSources.remove(idx);
                          } else {
                            _expandedSources.add(idx);
                          }
                        }),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${tr('Lihat sumber', loc)} (${m.sources.length})',
                              style: const TextStyle(color: VeraColors.primary, fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                            Icon(expanded ? Icons.expand_less : Icons.chevron_right, size: 16, color: VeraColors.primary),
                          ],
                        ),
                      ),
                      if (expanded) ...[
                        const SizedBox(height: 6),
                        for (final s in m.sources)
                          Text('• $s', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      ],
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}
