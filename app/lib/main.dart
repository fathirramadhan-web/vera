import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'core_api.dart';
import 'catalog.dart';
import 'notifier.dart';
import 'motto_page.dart';
import 'scan_page.dart';
import 'history_page.dart';
import 'attachment_sheet.dart';
import 'theme.dart';
import 'insight_rules.dart';
import 'privacy_notices.dart';
import 'vehicle_manager.dart';
import 'export_rules.dart';
import 'backup_status.dart';
import 'debug_log.dart';
import 'locale_store.dart';
import 'reminder_schedule.dart';
import 'google_auth.dart';
import 'account_store.dart';
import 'onboarding.dart';
import 'entitlement.dart';
import 'entitlement_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VeraApp());
}

class VeraApp extends StatefulWidget {
  const VeraApp({super.key});
  @override
  State<VeraApp> createState() => _VeraAppState();
}

class _VeraAppState extends State<VeraApp> {
  final _theme = ThemeController();
  final _locale = LocaleController();

  @override
  void initState() { super.initState(); _theme.load(); _theme.addListener(_onTheme);
    _locale.load(); _locale.addListener(_onTheme); }

  void _onTheme() => setState(() {});

  @override
  void dispose() { _theme.removeListener(_onTheme); _locale.removeListener(_onTheme); _theme.dispose(); _locale.dispose(); super.dispose(); }

  static ThemeData _base(Brightness b) => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B4FD8), brightness: b),
    scaffoldBackgroundColor: b == Brightness.dark ? const Color(0xFF111114) : const Color(0xFFF5F5F7),
    useMaterial3: true,
    appBarTheme: AppBarTheme(backgroundColor: Colors.transparent, elevation: 0,
      foregroundColor: b == Brightness.dark ? Colors.white : const Color(0xFF1C1C1E)),
    cardTheme: CardThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)), elevation: 0,
      color: b == Brightness.dark ? const Color(0xFF1C1C1F) : Colors.white),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'VERA',
    debugShowCheckedModeBanner: false,
    theme: _base(Brightness.light),
    darkTheme: _base(Brightness.dark),
    themeMode: _theme.dark ? ThemeMode.dark : ThemeMode.light,
    home: HomeScreen(theme: _theme, locale: _locale),
  );
}

class HomeScreen extends StatefulWidget {
  final ThemeController theme;
  final LocaleController locale;
  const HomeScreen({super.key, required this.theme, required this.locale});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  CoreApi? _api;
  final GoogleAuth _auth = GoogleAuth();
  StoredAccount? _account;
  Entitlement? _entitlement;
  final _notifier = ReminderNotifier();
  List<Map<String, dynamic>> _vehicles = [];
  List<Map<String, dynamic>> _history = [];
  List<Map<String, dynamic>> _reminders = [];
  int _selected = 0;
  int _tab = 0;
  InsightPeriod _period = InsightPeriod.bulan;
  bool _loading = true;
  DateTime? _lastBackup;
  String? _error;

  @override
  void initState() { super.initState(); _init(); }

  Future<void> _init() async {
    try {
      _api = CoreApi('${await PlatformEnv.dataDir()}/vera.db');
      await _notifier.init();
      await _auth.restore();
      _account = loadAccount(_api!);
      _entitlement = loadEntitlement(_api!);
      await _refresh();
      if (mounted) await showOnboardingIfNeeded(context, onGoogleSignIn: _signInGoogle);
    } catch (e) {
      setState(() { _error = '$e'; _loading = false; });
    }
  }

  Future<void> _refresh() async {
    try {
      _vehicles = _list(await _api!.data('vehicle.list'));
      _history = _list(await _api!.data('history.list'));
      _reminders = _list(await _api!.data('reminder.list'));
      await _loadBackupStatus();
      await _syncNotifications();
      if (_selected >= _vehicles.length) _selected = 0;
      setState(() { _loading = false; _error = null; });
    } catch (e) {
      setState(() { _error = '$e'; _loading = false; });
    }
  }

  /// Baca waktu cadangan terakhir dari file ZIP di dataDir.
  Future<void> _loadBackupStatus() async {
    try {
      final dir = Directory(await PlatformEnv.dataDir());
      final zips = dir.listSync().whereType<File>()
          .where((f) => f.path.endsWith('.zip') && f.path.contains('vera-backup'));
      DateTime? latest;
      for (final f in zips) {
        final t = f.statSync().modified;
        if (latest == null || t.isAfter(latest)) latest = t;
      }
      _lastBackup = latest;
    } catch (_) { _lastBackup = null; }
  }

  /// Jadwalkan ulang pengingat yang belum selesai; batalkan yang selesai.
  Future<void> _syncNotifications() async {
    await _notifier.cancelAll();
    final boot = <(int, String, DateTime)>[];
    for (final row in _reminders) {
      final r = row['reminder'] as Map<String, dynamic>;
      final id = (r['id'] as num).toInt();
      if (r['completed_at'] != null) continue;
      final title = '${r['title']}';
      final due = r['due_date'] == null ? null : DateTime.tryParse('${r['due_date']}');
      final run = nextRun(DateTime.now(), due);
      await _notifier.scheduleAt(id, 'VERA: $title', 'Cek catatan kendaraanmu di VERA.', run);
      boot.add((id, title, run));
    }
    await _notifier.persistBoot(boot.map((e) => encodeBootReminder(e.$1, e.$2, e.$3)).join('\n'));
  }

  Future<void> _toggleReminder(Map<String, dynamic> row) async {
    final r = row['reminder'] as Map<String, dynamic>;
    final id = (r['id'] as num).toInt();
    final done = r['completed_at'] != null;
    try {
      await _api!.data(done ? 'reminder.reopen' : 'reminder.complete', {'id': id});
      await _refresh();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  static List<Map<String, dynamic>> _list(dynamic raw) =>
      (raw as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  int? get _vehicleId => _vehicles.isEmpty ? null : (_vehicles[_selected]['id'] as num).toInt();
  Map<String, dynamic>? get _current => _vehicles.isEmpty ? null : _vehicles[_selected];

  String get _subscriptionText {
    final e = _entitlement;
    if (e == null || !e.isActive) return 'Belum aktif · premium buka chat AI';
    if (e.plan == 'lifetime') return 'Lifetime · aktif';
    if (e.plan == 'trial') return 'Trial · aktif${e.expiresAt == null ? '' : ' s/d ${_fmtDate(e.expiresAt!)}'}';
    return 'Tahunan · aktif${e.expiresAt == null ? '' : ' s/d ${_fmtDate(e.expiresAt!)}'}';
  }

  String _fmtDate(DateTime d) =>
      '${d.day}/${d.month}/${d.year}';

  Future<void> _openSubscription() async {
    await showModalBottomSheet<void>(context: context, builder: (_) => SafeArea(
      child: Padding(padding: const EdgeInsets.all(16), child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Langganan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(_subscriptionText),
          const SizedBox(height: 8),
          const Text('Pembelian diproses lewat Play Billing dan diverifikasi server.',
              style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.pop(context),
            child: Text(tr('Tutup', widget.locale.locale))),
        ],
      )),
    ));
  }

  Future<void> _signInGoogle() async {
    try {
      final profile = await _auth.signIn();
      if (profile == null) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Masuk dibatalkan')));
        return;
      }
      setState(() => _account = saveAccount(_api!, profile));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Halo, ${profile.displayName}')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal masuk: $e')));
    }
  }

  Future<void> _signOutGoogle() async {
    await _auth.signOut();
    clearAccount(_api!);
    setState(() => _account = null);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sudah keluar')));
  }

  Future<void> _openForm(String kind) async {
    if (_current == null && kind != 'reminder') {
      await _openVehicleForm();
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EntryForm(
          locale: widget.locale,      kind: kind, vehicles: _vehicles, vehicleId: _vehicleId, onSaved: _refresh,
    )));
  }

  Future<void> _openMoto() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MottoPage(
          locale: widget.locale,      history: _history, vehicles: _vehicles,
    )));
  }

  Future<void> _openVehicleForm() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => VehicleForm(onSaved: _refresh)));
  }

  Future<void> _pickVehicle() async {
    final i = await showModalBottomSheet<int>(context: context, builder: (_) => SafeArea(child: ListView(children: [
      const Padding(padding: EdgeInsets.all(16), child: Text('Pilih kendaraan', style: TextStyle(fontWeight: FontWeight.bold))),
      for (var n = 0; n < _vehicles.length; n++)
        ListTile(leading: Icon(n == _selected ? Icons.check_circle : Icons.radio_button_unchecked),
          title: Text(_name(_vehicles[n])),
          subtitle: Text('${_vehicles[n]['brand']} ${_vehicles[n]['model']}'),
          onTap: () => Navigator.pop(context, n)),
    ])));
    if (i != null && i != _selected) setState(() => _selected = i);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('VERA', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 12, color: Color(0xFF1B4FD8))),
        InkWell(onTap: _vehicles.isEmpty ? null : _pickVehicle, child: Row(children: [
          Text(_current == null ? 'Kendaraanmu, terawat.' : 'Halo, ${_name(_current!)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          if (_vehicles.length > 1) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.arrow_drop_down)),
        ])),
      ]), actions: [IconButton(onPressed: () => widget.theme.setDark(!widget.theme.dark), icon: Icon(widget.theme.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined))]),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showModalBottomSheet(context: context, builder: (_) => AddSheet(onSelect: _openForm)),
        child: const Icon(Icons.add, size: 32),
      ),
      bottomNavigationBar: NavigationBar(selectedIndex: _tab, onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: tr('Beranda', widget.locale.locale)),
          NavigationDestination(icon: const Icon(Icons.history_outlined), label: tr('Riwayat', widget.locale.locale)),
          NavigationDestination(icon: const Icon(Icons.insights_outlined), label: tr('Insight', widget.locale.locale)),
          NavigationDestination(icon: const Icon(Icons.settings_outlined), label: tr('Pengaturan', widget.locale.locale)),
        ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('$_error', textAlign: TextAlign.center)))
              : IndexedStack(index: _tab, children: [_home(), _historyPage(), _insight(), _settings()]),
    );
  }

  Widget _home() {
    if (_current == null) return _empty();
    final reminders = _reminders.where((r) => (r['reminder']['vehicle_id'] as num).toInt() == _vehicleId).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 100), children: [
      SizedBox(height: 48, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: _vehicles.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => ChoiceChip(label: Text(_name(_vehicles[i])), selected: i == _selected, onSelected: (_) => setState(() => _selected = i)))),
      const SizedBox(height: 16),
      if (reminders.isNotEmpty) _reminderCard(reminders.first),
      const SizedBox(height: 16),
      Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('ODOMETER TERAKHIR', style: TextStyle(fontSize: 11, color: Colors.grey, letterSpacing: 1.2)),
        const SizedBox(height: 4),
        Text('${(_current!['current_odometer'] as num?)?.toInt() ?? (_current!['initial_odometer'] as num?)?.toInt() ?? 0} km',
            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
        Text('${_current!['brand']} ${_current!['model']}', style: const TextStyle(color: Colors.grey)),
      ]))),
      const SizedBox(height: 20),
      const Text('Akses cepat', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      const SizedBox(height: 8),
      GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 4,
        children: _quick.map((q) => InkWell(onTap: () => _openForm(q.$1), borderRadius: BorderRadius.circular(12), child: Padding(padding: const EdgeInsets.all(6), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          CircleAvatar(radius: 24, backgroundColor: q.$3.withValues(alpha: .12), child: Icon(q.$2, color: q.$3, size: 26)),
          const SizedBox(height: 6), Text(q.$4, style: const TextStyle(fontSize: 12)),
        ])))).toList()),
      const SizedBox(height: 16),
      Card(child: InkWell(onTap: _openMoto, borderRadius: BorderRadius.circular(20), child: Padding(padding: const EdgeInsets.all(18), child: Row(children: [
        const CircleAvatar(radius: 28, backgroundColor: Color(0xFFE8F0FE), child: Icon(Icons.smart_toy_outlined, size: 30, color: Color(0xFF1B4FD8))),
        const SizedBox(width: 16), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Tanya Motto', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4), Text('Jawaban dari catatanmu, lengkap dengan sumber.', style: const TextStyle(color: Colors.grey, fontSize: 13)),
        ])), const Icon(Icons.chevron_right),
      ])))),
      if (_history.isNotEmpty) Card(child: InkWell(onTap: () => setState(() => _tab = 1), borderRadius: BorderRadius.circular(20), child: Padding(padding: const EdgeInsets.all(18), child: Row(children: [
        const Icon(Icons.history), const SizedBox(width: 16),
        Expanded(child: Text('${_kindLabel(_history.first['kind'])} · ${_history.first['date']}')), const Icon(Icons.chevron_right),
      ])))),
    ]);
  }

  Widget _empty() => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Text('🚗', style: TextStyle(fontSize: 64)), const SizedBox(height: 16),
    const Text('Mulai garasimu', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
    const Padding(padding: EdgeInsets.symmetric(horizontal: 40), child: Text('Tambah kendaraan pertama untuk mencatat perjalanan & biaya.', textAlign: TextAlign.center)),
    const SizedBox(height: 24),
    FilledButton.icon(onPressed: _openVehicleForm, icon: const Icon(Icons.add), label: Text(tr('Tambah kendaraan', widget.locale.locale))),
  ]));

  Widget _reminderCard(Map<String, dynamic> row) {
    final r = row['reminder'];
    final days = (row['days_left'] as num?)?.toInt();
    return Card(color: const Color(0xFFFFF4E5), child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
      const Icon(Icons.notifications_active_outlined, color: Color(0xFFD97706)), const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${r['title']}', style: const TextStyle(fontWeight: FontWeight.bold)),
        Text(days == null ? 'Perlu diperiksa' : '$days hari lagi', style: const TextStyle(color: Color(0xFFB45309))),
      ])),
      TextButton(onPressed: _openReminders, child: Text(tr('Lihat', widget.locale.locale))),
    ])));
  }

  Future<void> _openReminders() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReminderPage(
      reminders: _reminders, vehicles: _vehicles, onToggle: _toggleReminder,
      onAdd: () => _openForm('reminder'),
    )));
  }

  Widget _historyPage() => HistoryPage(api: _api, items: _history, vehicles: _vehicles, locale: widget.locale,
    vehicleId: _vehicleId, onChanged: _refresh);

  Widget _insight() {
    if (_vehicleId == null) return const Center(child: Text('Tambah kendaraan untuk melihat insight.'));
    final now = DateTime.now();
    final range = insightRange(_period, now);
    final from = range.from.toIso8601String().substring(0, 10);
    final to = range.to.toIso8601String().substring(0, 10);
    final tank = _history.where((h) => h['kind'] == 'fuel').isEmpty
        ? 0.0
        : ((_history.firstWhere((h) => h['kind'] == 'fuel')['liters'] as num?) ?? 0.0).toDouble();
    final summaryFuture = _api!.data('insight.summary', {'vehicle_id': _vehicleId, 'from': from, 'to': to});
    final estimateFuture = tank > 0
        ? _api!.data('insight.estimate', {'vehicle_id': _vehicleId, 'tank_liters': tank, 'today': to})
        : Future.value(null);
    return FutureBuilder<List<dynamic>>(future: Future.wait([summaryFuture, estimateFuture]),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        final d = (snap.data?[0] as Map<String, dynamic>?) ?? {};
        final est = snap.data?[1] as Map<String, dynamic>?;
        final days = est == null ? null : (est['days_to_next_fill'] as num?)?.toDouble();
        return ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 100), children: [
          const Text('Insight', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
          const Text('Ringkasan biaya dan penggunaan', style: TextStyle(color: Colors.grey)), const SizedBox(height: 12),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
            for (final p in InsightPeriod.values)
              Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(
                label: Text(_periodLabel(p)), selected: _period == p,
                onSelected: (_) => setState(() => _period = p))),
          ])), const SizedBox(height: 8),
          _stat('${range.label} — total biaya', _money(d['total_cost']), Icons.payments_outlined),
          _stat('Jarak', '${(d['distance_km'] as num?)?.toInt() ?? 0} km', Icons.route_outlined),
          _stat('Efisiensi', d['avg_km_per_liter'] == null ? '—' : '${(d['avg_km_per_liter'] as num).toStringAsFixed(1)} km/L', Icons.local_gas_station_outlined),
          _stat('Biaya per km', d['cost_per_km'] == null ? '—' : _money(d['cost_per_km']), Icons.savings_outlined),
          _stat('Perkiraan isi berikutnya', nextFillText(days) ?? '—', Icons.local_gas_station_outlined),
        ]);
      });
  }

  String _periodLabel(InsightPeriod p) => switch (p) {
    InsightPeriod.minggu => 'Minggu',
    InsightPeriod.bulan => 'Bulan',
    InsightPeriod.tahun => 'Tahun',
  };

  Widget _stat(String label, String value, IconData icon) => Card(margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(leading: Icon(icon, color: const Color(0xFF1B4FD8)), title: Text(label, style: const TextStyle(color: Colors.grey)),
      trailing: Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18))));

  void _manageVehicles() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => VehicleManager(
    vehicles: _vehicles, currentId: _vehicleId,
    onRename: (id, nickname) async { await _api!.data('vehicle.rename', {'id': id, 'nickname': nickname}); await _refresh(); },
    onRemove: (id) async { await _api!.data('vehicle.remove', {'id': id}); await _refresh(); },
  )));

  Widget _settings() => ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 100), children: [
    const Text('Pengaturan', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)), const SizedBox(height: 20),
    Card(child: Column(children: [
      ListTile(leading: const Icon(Icons.directions_car_outlined), title: Text(tr('Kendaraan', widget.locale.locale)), trailing: const Icon(Icons.chevron_right), onTap: _manageVehicles),
    ListTile(leading: const Icon(Icons.add_circle_outline), title: const Text('Tambah kendaraan baru'), onTap: _openVehicleForm),
      ListTile(leading: const Icon(Icons.notifications_outlined), title: Text(tr('Pengingat', widget.locale.locale)), trailing: const Icon(Icons.chevron_right), onTap: _openReminders),
      ListTile(leading: const Icon(Icons.table_chart_outlined), title: Text(tr('Ekspor CSV', widget.locale.locale)), subtitle: const Text('Unduh riwayat sebagai CSV'), onTap: _exportCsv),
      ListTile(leading: const Icon(Icons.backup_outlined), title: Text(tr('Cadangkan data', widget.locale.locale)),
        subtitle: Text(formatBackupStatus(_lastBackup)), trailing: const Icon(Icons.chevron_right), onTap: _backup),
      ListTile(leading: const Icon(Icons.restore_outlined), title: Text(tr('Pulihkan data', widget.locale.locale)), subtitle: const Text('Ganti data dari file cadangan'), trailing: const Icon(Icons.chevron_right), onTap: _restore),
      ListTile(leading: const Icon(Icons.account_circle_outlined), title: Text(_account == null ? 'Masuk dengan Google' : 'Akun Google'),
      subtitle: Text(_account == null ? 'Opsional · sinkron riwayat antar perangkat' : '${_account!.displayName} · ${_account!.email}'),
      trailing: _account == null ? const Icon(Icons.login) : const Icon(Icons.logout),
      onTap: _account == null ? _signInGoogle : _signOutGoogle),
      ListTile(leading: const Icon(Icons.bug_report_outlined), title: const Text('Ekspor log debug'),
        subtitle: const Text('Simpan log diagnostik ke file'), onTap: _exportDebugLog),
      ListTile(leading: const Icon(Icons.help_outline), title: Text(tr('Bantuan & privasi', widget.locale.locale)), trailing: const Icon(Icons.chevron_right), onTap: _help),
      ListTile(leading: const Icon(Icons.workspace_premium_outlined), title: Text(tr('Langganan', widget.locale.locale)),
      subtitle: Text(_subscriptionText),
      trailing: const Icon(Icons.chevron_right), onTap: _openSubscription),
      ListTile(leading: const Icon(Icons.delete_forever_outlined), title: Text(tr('Hapus semua data', widget.locale.locale)), subtitle: Text(tr('Tidak bisa dibatalkan', widget.locale.locale)), onTap: _wipe),
      ListTile(leading: Icon(widget.theme.dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined), title: Text(tr('Tema gelap', widget.locale.locale)), trailing: Switch(value: widget.theme.dark, onChanged: widget.theme.setDark)),
      ListTile(leading: const Icon(Icons.language), title: const Text('Bahasa / Language'),
        subtitle: Text(widget.locale.locale == 'id' ? 'Indonesia' : 'English'),
        trailing: DropdownButton<String>(value: widget.locale.locale,
          items: const [DropdownMenuItem(value: 'id', child: Text('Indonesia')),
                        DropdownMenuItem(value: 'en', child: Text('English'))],
          onChanged: (v) { if (v != null) widget.locale.setLocale(v); })),
      ListTile(leading: const Icon(Icons.info_outline), title: Text(tr('Tentang & lisensi', widget.locale.locale)), subtitle: const Text('VERA 0.1.0 · MIT'), onTap: _about),
      const ListTile(title: Text('Vehicle Expense Reminder Assistant · offline-first')),
    ])),
  ]);

  Future<void> _help() async {
    await showDialog<void>(context: context, builder: (_) => AlertDialog(
      title: Text(tr('Bantuan & privasi', widget.locale.locale)),
      content: const SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Cara pakai', style: TextStyle(fontWeight: FontWeight.bold)),
        SizedBox(height: 6),
        Text('1. Tambah kendaraan di Pengaturan → Kendaraan.\n'
             '2. Catat BBM, servis, biaya, pajak, dan dokumen lewat tombol +.\n'
             '3. Pindai QR SPBU atau foto struk untuk mengisi form otomatis.\n'
             '4. Buka Riwayat untuk mengedit atau menghapus catatan.\n'
             '5. Cadangkan data secara berkala ke file ZIP.'),
        SizedBox(height: 16),
        Text('Privasi', style: TextStyle(fontWeight: FontWeight.bold)),
        SizedBox(height: 6),
        Text('Semua catatan disimpan di perangkatmu. VERA tidak mengirim data ke server. '
             'Motto menjawab hanya dari riwayat lokal dan menyertakan sumbernya. '
             'Cadangan ZIP dibuat olehmu dan tidak diunggah otomatis.'),
        SizedBox(height: 16),
        Text('Lisensi', style: TextStyle(fontWeight: FontWeight.bold)),
        SizedBox(height: 6),
        Text('MIT License. Lib Rust (vera-core) dan aplikasi Flutter VERA.'),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Tutup', widget.locale.locale)))],
    ));
  }

  Future<void> _wipe() async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: const Text('Hapus semua data?'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Seluruh kendaraan, catatan, pengingat, dan lampiran akan dihapus permanen. '
            'Buat cadangan dulu bila perlu. Ketik HAPUS untuk melanjutkan.'),
        const SizedBox(height: 12),
        TextField(controller: controller, decoration: const InputDecoration(labelText: 'Ketik HAPUS', border: OutlineInputBorder())),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Batal', widget.locale.locale))),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus semua'))],
    ));
    if (ok != true) return;
    if (controller.text.trim().toUpperCase() != 'HAPUS') {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Konfirmasi salah, data tidak dihapus')));
      return;
    }
    try {
      await _api!.data('data.wipe');
      await _refresh();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Semua data dihapus')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _backup() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: Text(tr('Cadangkan data', widget.locale.locale)),
      content: const Text(backupUnencryptedWarning),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Batal', widget.locale.locale))),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Lanjut', widget.locale.locale)))],
    ));
    if (ok != true) return;
    try {
      final dir = await PlatformEnv.dataDir();
      final b64 = await _api!.data('backup.export', {'attachments_dir': dir}) as String;
      final path = '$dir/vera-backup-${DateTime.now().toIso8601String().substring(0, 10)}.zip';
      await File(path).writeAsBytes(base64Decode(b64));
      await _loadBackupStatus();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Cadangan tersimpan di $path')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  final DebugLog _debugLog = DebugLog();

  Future<void> _exportDebugLog() async {
    _debugLog.add('info', 'Pengguna mengekspor log debug');
    final f = await _debugLog.exportToFile();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Log tersimpan: ${f.path}')));
  }

  Future<void> _exportCsv() async {
    try {
      final dir = await PlatformEnv.dataDir();
      final rows = _history.map((h) => <String, dynamic>{
        'kind': h['kind'],
        'date': h['date'],
        'vehicle_id': h['vehicle']?['id'],
        'amount': h['data']?['amount'],
        'notes': h['data']?['notes'],
      }).toList();
      final path = '$dir/vera-riwayat-${DateTime.now().toIso8601String().substring(0, 10)}.csv';
      await File(path).writeAsString(toCsv(rows));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('CSV tersimpan di $path')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  void _about() => showDialog<void>(context: context, builder: (_) => AlertDialog(
    title: const Text('Tentang VERA'),
    content: const SingleChildScrollView(child: Text(
      'VERA 0.1.0 — Vehicle Expense Reminder Assistant.\n\n'
      'Aplikasi pencatat BBM, odometer, servis, pajak, dokumen, dan pengingat. '
      'Seluruh data disimpan lokal di perangkat (offline-first).\n\n'
      'Lisensi: MIT. Dibangun dengan Flutter + Rust (SQLite via rusqlite).')),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Tutup', widget.locale.locale)))],
  ));

  Future<void> _restore() async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
      title: Text(tr('Pulihkan data', widget.locale.locale)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Ini MENGHAPUS semua catatan saat ini lalu menggantinya dari file cadangan. Pastikan kamu sudah membuat cadangan.'),
        const SizedBox(height: 16),
        TextField(controller: controller, decoration: const InputDecoration(labelText: 'Path file .zip', border: OutlineInputBorder())),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Batal', widget.locale.locale))),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Pulihkan', widget.locale.locale)))],
    ));
    if (confirmed != true) return;
    try {
      final file = File(controller.text.trim());
      final b64 = base64Encode(await file.readAsBytes());
      final dir = await PlatformEnv.dataDir();
      await _api!.data('backup.import', {'base64': b64, 'attachments_dir': dir});
      await _refresh();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Data berhasil dipulihkan')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal memulihkan: $e')));
    }
  }

  @override
  void dispose() { _api?.dispose(); super.dispose(); }
}

const _quick = [
  ('garage', Icons.directions_car_filled_outlined, Color(0xFF2563EB), 'Garasi'),
  ('maintenance', Icons.build_outlined, Color(0xFF7C3AED), 'Rawat'),
  ('reminder', Icons.notifications_none_outlined, Color(0xFFD97706), 'Ingat'),
  ('fuel', Icons.local_gas_station_outlined, Color(0xFF16A34A), 'BBM'),
  ('odometer', Icons.speed_outlined, Color(0xFF0891B2), 'Odom.'),
  ('tax', Icons.receipt_long_outlined, Color(0xFFDC2626), 'Pajak'),
  ('expense', Icons.account_balance_wallet_outlined, Color(0xFFDB2777), 'Biaya'),
  ('document', Icons.folder_outlined, Color(0xFF4B5563), 'Dok.'),
];

String _name(Map<String, dynamic> v) => (v['nickname']?.isNotEmpty ?? false) ? v['nickname'] : '${v['model'] ?? ''}';
String _money(dynamic n) => 'Rp${((n as num?)?.toInt() ?? 0).toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.')}';
String _kindLabel(dynamic k) => const {'fuel': 'Isi BBM', 'odometer': 'Odometer', 'maintenance': 'Perawatan', 'expense': 'Pengeluaran', 'tax': 'Pajak', 'document': 'Dokumen', 'reminder': 'Pengingat'}[k] ?? '$k';

class ReminderPage extends StatefulWidget {
  final List<Map<String, dynamic>> reminders;
  final List<Map<String, dynamic>> vehicles;
  final Future<void> Function(Map<String, dynamic>) onToggle;
  final VoidCallback onAdd;
  const ReminderPage({super.key, required this.reminders, required this.vehicles, required this.onToggle, required this.onAdd});

  @override
  State<ReminderPage> createState() => _ReminderPageState();
}

class _ReminderPageState extends State<ReminderPage> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final pending = widget.reminders.where((r) => r['reminder']['completed_at'] == null).toList();
    final done = widget.reminders.where((r) => r['reminder']['completed_at'] != null).toList();
    final items = _filter == 'all' ? [...pending, ...done] : _filter == 'pending' ? pending : done;
    return Scaffold(
      appBar: AppBar(title: const Text('Pengingat', style: TextStyle(fontWeight: FontWeight.bold))),
      floatingActionButton: FloatingActionButton(onPressed: widget.onAdd, child: const Icon(Icons.add)),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 100), children: [
        const Text('Ada yang perlu ditindak?', style: TextStyle(fontSize: 16, color: Colors.grey)), const SizedBox(height: 16),
        SegmentedButton<String>(segments: [
          ButtonSegment(value: 'all', label: Text('Semua ${widget.reminders.length}')),
          ButtonSegment(value: 'pending', label: Text('Perlu ${pending.length}')),
          ButtonSegment(value: 'done', label: Text('Selesai ${done.length}')),
        ], selected: {_filter}, onSelectionChanged: (s) => setState(() => _filter = s.first)),
        const SizedBox(height: 20),
        if (items.isEmpty) const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: Text('Belum ada pengingat.')))
        else ...items.map(_tile),
      ]),
    );
  }

  Widget _tile(Map<String, dynamic> row) {
    final r = row['reminder'] as Map<String, dynamic>;
    final isDone = r['completed_at'] != null;
    final vehicle = widget.vehicles.where((v) => v['id'] == r['vehicle_id']).firstOrNull;
    final days = row['days_left'] as num?;
    final label = vehicle == null ? '' : '${vehicle['brand']} ${vehicle['model']}';
    final due = isDone ? 'Selesai' : (days == null ? 'Perlu diperiksa' : '$days hari lagi');
    return Card(margin: const EdgeInsets.only(bottom: 8), child: ListTile(
      leading: CircleAvatar(backgroundColor: isDone ? const Color(0xFFDCFCE7) : const Color(0xFFFFEDD5),
        child: Icon(isDone ? Icons.check_circle : Icons.notifications_active, color: isDone ? const Color(0xFF16A34A) : const Color(0xFFD97706))),
      title: Text(r['title'] as String),
      subtitle: Text('${_kindLabel(r['kind'])} · $due${label.isEmpty ? '' : '\n$label'}'),
      trailing: IconButton(
        tooltip: isDone ? 'Buka lagi' : 'Tandai selesai',
        icon: Icon(isDone ? Icons.replay : Icons.check_circle_outline),
        onPressed: () => widget.onToggle(row),
      ),
      isThreeLine: label.isNotEmpty,
    ));
  }
}

class PlatformEnv {
  static Future<String> dataDir() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ?? '.';
      return '$home/.vera';
    }
    final dir = await getApplicationSupportDirectory();
    return dir.path;
  }
}

class AddSheet extends StatelessWidget {
  final Future<void> Function(String) onSelect;
  const AddSheet({super.key, required this.onSelect});
  @override
  Widget build(BuildContext context) => SafeArea(child: Padding(padding: const EdgeInsets.all(16), child: Wrap(children: [
    const Padding(padding: EdgeInsets.only(bottom: 12), child: Text('Catat apa?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
    ..._quick.map((q) => ListTile(leading: CircleAvatar(backgroundColor: q.$3.withValues(alpha: .12), child: Icon(q.$2, color: q.$3)),
      title: Text('Tambah ${q.$4.toLowerCase()}'), onTap: () { Navigator.of(context).pop(); onSelect(q.$1); })),
  ])));
}

class VehicleForm extends StatefulWidget {
  final VoidCallback onSaved;
  const VehicleForm({super.key, required this.onSaved});
  @override
  State<VehicleForm> createState() => _VehicleFormState();
}

class _VehicleFormState extends State<VehicleForm> {
  final _formKey = GlobalKey<FormState>();
  String _type = 'car';
  final _brand = TextEditingController();
  final _model = TextEditingController();
  final _year = TextEditingController();
  final _plate = TextEditingController();
  final _nickname = TextEditingController();
  final _odo = TextEditingController(text: '0');
  String? _error;

  @override
  void dispose() { _brand.dispose(); _model.dispose(); _year.dispose(); _plate.dispose(); _nickname.dispose(); _odo.dispose(); super.dispose(); }

  Widget _field(TextEditingController c, String label, {TextInputType? keyboard, String? Function(String?)? validator}) =>
      TextFormField(controller: c, decoration: _deco(label), keyboardType: keyboard, validator: validator);

  InputDecoration _deco(String label) => InputDecoration(labelText: label, filled: true, fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none));

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final api = CoreApi('${await PlatformEnv.dataDir()}/vera.db');
    try {
      await api.data('vehicle.add', {
        'vehicle_type': _type, 'brand': _brand.text.trim(), 'model': _model.text.trim(),
        'year': int.tryParse(_year.text.trim()), 'plate': _plate.text.trim().isEmpty ? null : _plate.text.trim(),
        'nickname': _nickname.text.trim().isEmpty ? null : _nickname.text.trim(),
        'initial_odometer': double.tryParse(_odo.text.trim()) ?? 0.0,
      });
      api.dispose();
      widget.onSaved();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Tambah kendaraan')),
    body: Form(key: _formKey, child: ListView(padding: const EdgeInsets.all(20), children: [
      SegmentedButton<String>(segments: const [ButtonSegment(value: 'car', label: Text('Mobil')), ButtonSegment(value: 'motorcycle', label: Text('Motor'))],
        selected: {_type}, onSelectionChanged: (s) => setState(() => _type = s.first)),
      const SizedBox(height: 16),
      TextField(controller: _brand, decoration: _deco('Merek'), onChanged: (_) => setState(() {})),
      const SizedBox(height: 8),
      if (_brand.text.isNotEmpty && BrandCatalog.search(_type, _brand.text).isNotEmpty)
        Wrap(spacing: 8, runSpacing: 4, children: BrandCatalog.search(_type, _brand.text).take(6).map((b) =>
          ActionChip(label: Text(b), onPressed: () => setState(() => _brand.text = b))).toList()),
      _field(_model, 'Model', validator: (v) => v?.isEmpty == true ? 'Wajib' : null),
      _field(_nickname, 'Panggilan (mis. Avanza Bapak)'),
      _field(_year, 'Tahun', keyboard: TextInputType.number),
      _field(_plate, 'Nomor polisi'),
      _field(_odo, 'Odometer awal (km)', keyboard: TextInputType.number, validator: (v) => double.tryParse(v ?? '') == null ? 'Angka' : null),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Colors.red))),
      const SizedBox(height: 24),
      FilledButton(onPressed: _save, child: const Text('Simpan kendaraan')),
    ])));
}

class EntryForm extends StatefulWidget {
  final String kind;
  final List<Map<String, dynamic>> vehicles;
  final int? vehicleId;
  final VoidCallback onSaved;
  const EntryForm({super.key, required this.kind, required this.vehicles, required this.vehicleId, required this.onSaved, required this.locale});
  final LocaleController locale;
  @override
  State<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<EntryForm> {
  final _formKey = GlobalKey<FormState>();
  late int? _vehicle = widget.vehicleId;
  final _date = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
  final _amount = TextEditingController();
  final _odo = TextEditingController();
  final _liters = TextEditingController();
  final _title = TextEditingController();
  final _notes = TextEditingController();
  String? _category;
  String? _error;

  static const _expenseCats = ['accessories', 'car_wash', 'insurance', 'other', 'parking', 'toll'];
  static const _taxTypes = ['tahunan', '5-tahunan', 'lainnya'];
  static const _docTypes = ['stnk', 'bpkb', 'insurance', 'purchase_document', 'service_invoice', 'warranty', 'other'];

  @override
  void dispose() { _date.dispose(); _amount.dispose(); _odo.dispose(); _liters.dispose(); _title.dispose(); _notes.dispose(); super.dispose(); }

  String get _kind => widget.kind;
  String get _method => const {
    'fuel': 'fuel.add', 'odometer': 'odometer.add', 'maintenance': 'maintenance.add',
    'expense': 'expense.add', 'tax': 'tax.add', 'document': 'document.add', 'reminder': 'reminder.add',
  }[_kind]!;

  Future<void> _scan() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => ScanPage(locale: widget.locale)),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (result['date'] is String) _date.text = result['date'] as String;
      if (result['amount'] is num) _amount.text = '${result['amount']}';
      if (result['liters'] is num) _liters.text = '${result['liters']}';
      if (result['odometer'] is num) _odo.text = '${result['odometer']}';
      if (result['title'] is String) _title.text = result['title'] as String;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _vehicle == null) { setState(() => _error ??= 'Kendaraan wajib dipilih'); return; }
    final api = CoreApi('${await PlatformEnv.dataDir()}/vera.db');
    final fields = <String, dynamic>{'vehicle_id': _vehicle, 'date': _date.text};
    switch (_kind) {
      case 'fuel':
        fields.addAll({'odometer': double.parse(_odo.text), 'liters': double.parse(_liters.text), 'total_cost': double.parse(_amount.text), 'notes': _notes.text.isEmpty ? null : _notes.text});
      case 'odometer':
        fields.addAll({'odometer': double.parse(_odo.text), 'notes': _notes.text.isEmpty ? null : _notes.text});
      case 'maintenance':
        fields.addAll({'odometer': double.parse(_odo.text), 'title': _title.text.isEmpty ? 'Servis' : _title.text, 'total_cost': double.parse(_amount.text), 'notes': _notes.text.isEmpty ? null : _notes.text});
      case 'expense':
        fields.addAll({'category': _category ?? 'other', 'title': _title.text.isEmpty ? 'Pengeluaran' : _title.text, 'amount': double.parse(_amount.text), 'notes': _notes.text.isEmpty ? null : _notes.text});
      case 'tax':
        fields.addAll({'type': _category ?? 'tahunan', 'amount': double.parse(_amount.text), 'due_date': _date.text, 'notes': _notes.text.isEmpty ? null : _notes.text});
      case 'document':
        fields.addAll({'type': _category ?? 'stnk', 'title': _title.text.isEmpty ? 'Dokumen' : _title.text, 'issue_date': _date.text, 'expiry_date': _date.text, 'notes': _notes.text.isEmpty ? null : _notes.text});
      case 'reminder':
        fields.remove('date');
        fields.addAll({
          'kind': _category ?? 'maintenance',
          'title': _title.text.isEmpty ? 'Pengingat' : _title.text,
          'due_date': '${_date.text}T00:00:00Z',
          'due_odometer': null,
          'target_km': null,
          'lead_days': 7,
        });
    }
    try {
      final saved = await api.data(_method, fields);
      if (_kind != 'reminder' && mounted && saved is num) {
        final api2 = api;
        await showModalBottomSheet(context: context, isScrollControlled: true,
          builder: (_) => AttachmentSheet(api: api2, kind: _kind, entryId: saved.toInt()));
      }
      api.dispose();
      widget.onSaved();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(_titleText)),
    body: Form(key: _formKey, child: ListView(padding: const EdgeInsets.all(20), children: [
      DropdownButtonFormField<int>(initialValue: _vehicle, hint: const Text('Pilih kendaraan'), items: widget.vehicles
        .map((v) => DropdownMenuItem(value: (v['id'] as num).toInt(), child: Text('${v['brand']} ${v['model']}'))).toList(),
        onChanged: (v) => setState(() => _vehicle = v)),
      const SizedBox(height: 16),
      if (_kind == 'fuel' || _kind == 'odometer' || _kind == 'maintenance')
        Padding(padding: const EdgeInsets.only(bottom: 16), child: OutlinedButton.icon(onPressed: _scan, icon: const Icon(Icons.qr_code_scanner), label: const Text('Pindai QR / struk'))),
      _dateField('Tanggal', _date),
      const SizedBox(height: 16),
      ..._kindFields(),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Colors.red))),
      const SizedBox(height: 24),
      FilledButton(onPressed: _save, child: Text(_saveText)),
    ])));

  String get _titleText => 'Tambah ${_kindLabel(_kind).toLowerCase()}';
  String get _saveText => 'Simpan ${_kindLabel(_kind).toLowerCase()}';

  List<Widget> _kindFields() {
    final money = _kind != 'odometer' && _kind != 'reminder' && _kind != 'document';
    final fields = <Widget>[
      _field(_title, _kind == 'maintenance' ? 'Judul servis' : _kind == 'expense' ? 'Keterangan' : _kind == 'reminder' ? 'Judul pengingat' : _kind == 'document' ? 'Judul dokumen' : 'Catatan singkat',
        validator: (_kind == 'reminder' || _kind == 'document') ? (v) => v?.trim().isEmpty == true ? 'Wajib diisi' : null : null),
      const SizedBox(height: 16),
    ];
    if (money) {
      fields.add(_field(_amount, _kind == 'fuel' ? 'Total biaya' : _kind == 'tax' ? 'Nominal pajak' : 'Nominal', keyboard: TextInputType.number, validator: _numValidator));
      fields.add(const SizedBox(height: 16));
    }
    if (_kind == 'fuel') {
      fields.add(_field(_liters, 'Liter', keyboard: TextInputType.number, validator: _numValidator));
      fields.add(const SizedBox(height: 16));
    }
    if (_kind == 'fuel' || _kind == 'odometer' || _kind == 'maintenance') {
      fields.add(_field(_odo, 'Odometer (km)', keyboard: TextInputType.number, validator: _numValidator));
      fields.add(const SizedBox(height: 16));
    }
    if (_kind == 'expense') fields.addAll([_dropdown(_expenseCats, 'Kategori'), const SizedBox(height: 16)]);
    if (_kind == 'tax') fields.addAll([_dropdown(_taxTypes, 'Jenis pajak'), const SizedBox(height: 16)]);
    if (_kind == 'document') fields.addAll([_dropdown(_docTypes, 'Jenis dokumen'), const SizedBox(height: 16)]);
    if (_kind == 'reminder') fields.addAll([_dropdown(const ['maintenance', 'tax', 'document'], 'Jenis pengingat'), const SizedBox(height: 16)]);
    if (_kind != 'tax' && _kind != 'document' && _kind != 'reminder') {
      fields.add(_field(_notes, 'Catatan'));
      fields.add(const SizedBox(height: 16));
    }
    return fields;
  }

  Widget _dropdown(List<String> items, String label) => DropdownButtonFormField<String>(
    initialValue: _category, decoration: _deco(label), hint: Text(label), items: items.map((c) => DropdownMenuItem(value: c, child: Text(c.replaceAll('_', ' ')))).toList(),
    onChanged: (v) => setState(() => _category = v),
  );

  static String? _numValidator(String? v) => double.tryParse(v ?? '') == null ? 'Masukkan angka' : null;

  Widget _field(TextEditingController c, String label, {TextInputType? keyboard, String? Function(String?)? validator}) =>
      TextFormField(controller: c, decoration: _deco(label), keyboardType: keyboard, validator: validator);

  InputDecoration _deco(String label, {IconData? suffix}) => InputDecoration(
    labelText: label, filled: true, fillColor: Colors.white,
    suffixIcon: suffix == null ? null : Icon(suffix),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
  );

  Widget _dateField(String label, TextEditingController c) => TextFormField(
    controller: c, readOnly: true, decoration: _deco(label, suffix: Icons.calendar_today),
    onTap: () async {
      final d = await showDatePicker(context: context, initialDate: DateTime.parse(c.text), firstDate: DateTime(2000), lastDate: DateTime(2100));
      if (d != null) c.text = d.toIso8601String().substring(0, 10);
    },
  );
}
