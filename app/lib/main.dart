import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'account_store.dart';
import 'catalog.dart';
import 'core_api.dart';
import 'debug_log.dart';
import 'feature_pages.dart';
import 'fuel_pages.dart';
import 'garage_pages.dart';
import 'google_auth.dart';
import 'history_page.dart';
import 'insight_page.dart';
import 'locale_store.dart';
import 'maintenance_pages.dart';
import 'motto_page.dart';
import 'notifier.dart';
import 'onboarding.dart';
import 'reminder_schedule.dart';
import 'settings_pages.dart';
import 'theme.dart';
import 'vehicle_manager.dart';
import 'widgets/vera_widgets.dart';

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
  final _prefs = AppPrefsController();

  @override
  void initState() {
    super.initState();
    _theme.load();
    _locale.load();
    _prefs.load();
    _theme.addListener(_onChanged);
    _locale.addListener(_onChanged);
    _prefs.addListener(_onChanged);
  }

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    _theme.removeListener(_onChanged);
    _locale.removeListener(_onChanged);
    _prefs.removeListener(_onChanged);
    _theme.dispose();
    _locale.dispose();
    _prefs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'VERA',
        debugShowCheckedModeBanner: false,
        theme: VeraTheme.build(Brightness.light),
        darkTheme: VeraTheme.build(Brightness.dark),
        themeMode: _theme.themeMode,
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          sized: false,
          value: veraSystemOverlayStyle(Theme.of(context).brightness),
          child: child ?? const SizedBox.shrink(),
        ),
        home: HomeScreen(theme: _theme, locale: _locale, prefs: _prefs),
      );
}

class HomeScreen extends StatefulWidget {
  final ThemeController theme;
  final LocaleController locale;
  final AppPrefsController prefs;
  const HomeScreen({super.key, required this.theme, required this.locale, required this.prefs});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  CoreApi? _api;
  final GoogleAuth _auth = GoogleAuth();
  final ReminderNotifier _notifier = ReminderNotifier();
  final DebugLog _debugLog = DebugLog();

  StoredAccount? _account;
  List<Map<String, dynamic>> _vehicles = [];
  List<Map<String, dynamic>> _history = [];
  List<Map<String, dynamic>> _reminders = [];
  int _selected = 0;
  bool _appliedInitialPrimary = false;
  int _tab = 0;
  bool _loading = true;
  bool _fabOpen = false;
  DateTime? _lastBackup;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      await BrandCatalog.ensureLoaded();
      await widget.prefs.load();
      _api = CoreApi('${await PlatformEnv.dataDir()}/vera.db');
      await _notifier.init();
      await _auth.restore();
      _account = loadAccount(_api!);
      await _refresh();
      if (mounted && !widget.prefs.onboardingSeen) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => OnboardingPage(
              theme: widget.theme,
              locale: widget.locale,
              prefs: widget.prefs,
              onRestoreBackup: () => restoreBackupFromPicker(
                context,
                api: _api!,
                getDataDir: PlatformEnv.dataDir,
                onRestored: _refresh,
                locale: widget.locale.locale,
              ),
            ),
          ),
        );
        if (_api != null) _account = loadAccount(_api!);
        await _refresh();
      }
    } catch (e) {
      if (mounted) setState(() { _error = '$e'; _loading = false; });
    }
  }

  Future<void> _refresh() async {
    if (_api == null) return;
    try {
      _vehicles = _list(_api!.data('vehicle.list'));
      _history = _list(_api!.data('history.list'));
      _reminders = _list(_api!.data('reminder.list'));
      await _loadBackupStatus();
      await _syncNotifications();
      _selected = resolveSelectedVehicleIndex(
        _vehicles,
        widget.prefs.primaryVehicleId,
        _selected,
        isInitial: !_appliedInitialPrimary,
      );
      _appliedInitialPrimary = true;
      if (mounted) setState(() { _loading = false; _error = null; });
    } catch (e) {
      if (mounted) setState(() { _error = '$e'; _loading = false; });
    }
  }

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
    } catch (_) {
      _lastBackup = null;
    }
  }

  Future<void> _syncNotifications() async {
    try {
      await _notifier.cancelAll();
      final boot = <(int, String, DateTime)>[];
      for (final row in _reminders) {
        final r = row['reminder'] as Map<String, dynamic>;
        final id = (r['id'] as num).toInt();
        if (r['completed_at'] != null) continue;
        final title = '${r['title']}';
        final due = r['due_date'] == null ? null : DateTime.tryParse('${r['due_date']}');
        final run = nextRun(DateTime.now(), due, hour: widget.prefs.notifHour);
        await _notifier.scheduleAt(id, 'VERA: $title', 'Cek catatan kendaraanmu di VERA.', run);
        boot.add((id, title, run));
      }
      await _notifier.persistBoot(boot.map((e) => encodeBootReminder(e.$1, e.$2, e.$3)).join('\n'));
    } catch (_) {}
  }

  static List<Map<String, dynamic>> _list(dynamic raw) =>
      (raw as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  int? get _vehicleId => _vehicles.isEmpty ? null : (_vehicles[_selected]['id'] as num).toInt();
  Map<String, dynamic>? get _current => _vehicles.isEmpty ? null : _vehicles[_selected];

  Future<void> _signInGoogle() async {
    try {
      final profile = await _auth.signIn();
      if (profile == null) {
        if (!mounted) return;
        final err = _auth.lastError;
        if (err != null && err.isNotEmpty) {
          await showDialog<void>(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text('Masuk Google tidak tersedia'),
              content: Text(err),
              actions: [
                FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Mengerti')),
              ],
            ),
          );
        } else {
          showVeraSnack(context, 'Masuk dibatalkan');
        }
        return;
      }
      setState(() => _account = saveAccount(_api!, profile));
      if (mounted) showVeraSnack(context, 'Halo, ${profile.displayName}');
    } catch (e) {
      if (mounted) showVeraSnack(context, 'Gagal masuk: $e');
    }
  }

  Future<void> _signOutGoogle() async {
    await _auth.signOut();
    clearAccount(_api!);
    setState(() => _account = null);
    if (mounted) showVeraSnack(context, 'Sudah keluar');
  }

  Future<void> _openModule(String kind, {int? overrideVehicleId}) async {
    if (_api == null) return;
    final vId = overrideVehicleId ?? _vehicleId;
    if (kind == 'garage') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => GaragePage(
            api: _api!,
            vehicles: _vehicles,
            history: _history,
            prefs: widget.prefs,
            locale: widget.locale.locale,
            onChanged: _refresh,
            onQuickAction: (k, id) => _openModule(k, overrideVehicleId: id),
          ),
        ),
      );
      await _refresh();
      return;
    }
    if (kind == 'add_vehicle') {
      final created = await Navigator.of(context).push<Map<String, dynamic>>(
        MaterialPageRoute(
          builder: (_) => AddVehicleWizard(api: _api!, prefs: widget.prefs, locale: widget.locale.locale),
        ),
      );
      if (created != null) {
        await _refresh();
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => VehicleDetailPage(
              api: _api!,
              vehicle: created,
              history: _history,
              prefs: widget.prefs,
              locale: widget.locale.locale,
              onChanged: _refresh,
              onQuickAction: (k, id) => _openModule(k, overrideVehicleId: id),
            ),
          ),
        );
      }
      return;
    }
      if (kind == 'fuel') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => FuelHistoryPage(
            api: _api!,
            vehicles: _vehicles,
            history: _history,
            prefs: widget.prefs,
            locale: widget.locale,
            initialVehicleId: vId,
            onChanged: _refresh,
          ),
        ),
      );
      await _refresh();
      return;
    }
    if (kind == 'maintenance') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => MaintenanceListPage(
            api: _api!,
            vehicles: _vehicles,
            history: _history,
            reminders: _reminders,
            prefs: widget.prefs,
            locale: widget.locale,
            initialVehicleId: vId,
            onChanged: _refresh,
          ),
        ),
      );
      await _refresh();
      return;
    }
    if (kind == 'odometer') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OdometerPage(
            api: _api!,
            vehicles: _vehicles,
            history: _history,
            prefs: widget.prefs,
            locale: widget.locale.locale,
            initialVehicleId: vId,
            onChanged: _refresh,
          ),
        ),
      );
      await _refresh();
      return;
    }
    if (kind == 'tax') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => TaxPage(
            api: _api!,
            vehicles: _vehicles,
            history: _history,
            prefs: widget.prefs,
            locale: widget.locale.locale,
            initialVehicleId: vId,
            onChanged: _refresh,
          ),
        ),
      );
      await _refresh();
      return;
    }
    if (kind == 'expense') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ExpensePage(
            api: _api!,
            vehicles: _vehicles,
            history: _history,
            prefs: widget.prefs,
            locale: widget.locale.locale,
            initialVehicleId: vId,
            onChanged: _refresh,
          ),
        ),
      );
      await _refresh();
      return;
    }
    if (kind == 'document') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DocumentPage(
            api: _api!,
            vehicles: _vehicles,
            history: _history,
            prefs: widget.prefs,
            locale: widget.locale.locale,
            initialVehicleId: vId,
            onChanged: _refresh,
          ),
        ),
      );
      await _refresh();
      return;
    }
    if (kind == 'reminder') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ReminderListPage(
            api: _api!,
            reminders: _reminders,
            vehicles: _vehicles,
            prefs: widget.prefs,
            locale: widget.locale.locale,
            onChanged: _refresh,
          ),
        ),
      );
      await _refresh();
      return;
    }
  }

  Future<void> _openQuickForm(String kind) async {
    setState(() => _fabOpen = false);
    if (_api == null) return;
    if (_vehicles.isEmpty) {
      await _openModule('add_vehicle');
      return;
    }
    if (kind == 'fuel') {
      final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => FuelEntryWizardPage(
            api: _api!,
            vehicles: _vehicles,
            initialVehicleId: _vehicleId!,
            prefs: widget.prefs,
            locale: widget.locale,
          ),
        ),
      );
      if (ok == true) await _refresh();
    } else if (kind == 'maintenance') {
      final savedId = await Navigator.of(context).push<int>(
        MaterialPageRoute(
          builder: (_) => MaintenanceWizardPage(
            api: _api!,
            vehicles: _vehicles,
            initialVehicleId: _vehicleId!,
            prefs: widget.prefs,
            locale: widget.locale,
          ),
        ),
      );
      if (savedId != null) await _refresh();
    } else {
      await _openModule(kind);
    }
  }

  Future<void> _openMotto() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MottoPage(
          locale: widget.locale,
          history: _history,
          vehicles: _vehicles,
          reminders: _reminders,
          onSignInGoogle: _signInGoogle,
          onOpenAction: (kind) => _openModule(kind),
          isSignedIn: _account != null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      extendBody: true,
      floatingActionButton: _floatingMottoFab(context),
      floatingActionButtonLocation: FloatingActionButtonLocation.endDocked,
      bottomNavigationBar: _floatingNavDock(context),
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: _loading
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('VERA', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22, letterSpacing: 2, color: VeraColors.primary)),
                        SizedBox(height: 16),
                        CircularProgressIndicator(),
                      ],
                    ),
                  )
                : _error != null
                    ? _errorView()
                    : IndexedStack(
                        index: _tab,
                        children: [
                          _home(context),
                          HistoryPage(
                            api: _api,
                            items: _history,
                            vehicles: _vehicles,
                            locale: widget.locale,
                            vehicleId: _vehicleId,
                            onChanged: _refresh,
                          ),
                          InsightPage(
                            api: _api,
                            vehicles: _vehicles,
                            history: _history,
                            prefs: widget.prefs,
                            locale: widget.locale.locale,
                            selectedVehicleId: _vehicleId,
                            onSelectVehicle: (id) {
                              final i = _vehicles.indexWhere((v) => v['id'] == id);
                              if (i >= 0) setState(() => _selected = i);
                            },
                          ),
                          SettingsPage(
                            api: _api,
                            theme: widget.theme,
                            locale: widget.locale,
                            prefs: widget.prefs,
                            account: _account,
                            lastBackup: _lastBackup,
                            history: _history,
                            debugLog: _debugLog,
                            notifier: _notifier,
                            onSignInGoogle: _signInGoogle,
                            onSignOutGoogle: _signOutGoogle,
                            onManageVehicles: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => VehicleManager(
                                  vehicles: _vehicles,
                                  currentId: _vehicleId,
                                  locale: widget.locale.locale,
                                  onReload: () async {
                                    await _refresh();
                                    return (_vehicles, _vehicleId);
                                  },
                                  onRename: (id, nick) async {
                                    _api!.data('vehicle.rename', {'id': id, 'nickname': nick});
                                    await _refresh();
                                  },
                                  onRemove: (id) async {
                                    _api!.data('vehicle.remove', {'id': id});
                                    if (widget.prefs.primaryVehicleId == id) {
                                      await widget.prefs.setPrimaryVehicle(null);
                                    }
                                    await _refresh();
                                  },
                                ),
                              ),
                            ),
                            onAddVehicle: () => _openModule('add_vehicle'),
                            onOpenReminders: () => _openModule('reminder'),
                            onRefresh: _refresh,
                            getDataDir: PlatformEnv.dataDir,
                          ),
                        ],
                      ),
          ),
          if (_fabOpen) _fabMenuOverlay(isDark),
        ],
      ),
    );
  }

  Widget _errorView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('VERA', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22, color: VeraColors.primary)),
              const SizedBox(height: 10),
              Text('$_error', textAlign: TextAlign.center),
            ],
          ),
        ),
      );

  Widget _floatingNavDock(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 80, 12),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? VeraColors.surfaceDark : Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: isDark ? VeraColors.borderDark : VeraColors.borderLight),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.0,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: NavigationBarTheme(
                data: NavigationBarThemeData(
                  height: 68,
                  indicatorShape: const StadiumBorder(),
                  labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
                  labelTextStyle: WidgetStateProperty.resolveWith(
                    (states) => TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      height: 1.1,
                      letterSpacing: -0.2,
                      color: states.contains(WidgetState.selected)
                          ? VeraColors.primary
                          : (isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
                    ),
                  ),
                ),
                child: NavigationBar(
                  height: 68,
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  indicatorColor: isDark ? VeraColors.primarySoftDark : VeraColors.primarySoft,
                  selectedIndex: _tab,
                  labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
                  onDestinationSelected: (i) => setState(() {
                    _fabOpen = false;
                    _tab = i;
                  }),
                  destinations: [
                    NavigationDestination(
                      icon: const Icon(Icons.home_outlined),
                      selectedIcon: const Icon(Icons.home_rounded, color: VeraColors.primary),
                      label: tr('Beranda', widget.locale.locale),
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.calendar_today_outlined),
                      selectedIcon: const Icon(Icons.calendar_today_rounded, color: VeraColors.primary),
                      label: tr('Riwayat', widget.locale.locale),
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.bar_chart_outlined),
                      selectedIcon: const Icon(Icons.bar_chart_rounded, color: VeraColors.primary),
                      label: tr('Insight', widget.locale.locale),
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.settings_outlined),
                      selectedIcon: const Icon(Icons.settings_rounded, color: VeraColors.primary),
                      label: tr('Pengaturan', widget.locale.locale),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _floatingMottoFab(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: FloatingActionButton(
        elevation: 4,
        backgroundColor: _fabOpen ? VeraColors.slateDark : VeraColors.primary,
        shape: const CircleBorder(),
        onPressed: () => setState(() => _fabOpen = !_fabOpen),
        child: _fabOpen
            ? const Icon(Icons.close, color: Colors.white, size: 28)
            : Stack(
                clipBehavior: Clip.none,
                children: [
                  const Padding(
                    padding: EdgeInsets.all(4),
                    child: VeraMascot(pose: MottoPose.avatar, size: 46, circleAvatar: true),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: VeraColors.primary, width: 2),
                      ),
                      child: const Icon(Icons.add, size: 14, color: VeraColors.primary),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _fabMenuOverlay(bool isDark) {
    final loc = widget.locale.locale;
    final actions = [
      ('fuel', tr('Isi BBM', loc), Icons.local_gas_station_rounded, VeraColors.catFuel),
      ('odometer', tr('Odometer', loc), Icons.speed_rounded, VeraColors.catOdometer),
      ('maintenance', tr('Perawatan', loc), Icons.build_rounded, VeraColors.catService),
      ('expense', tr('Pengeluaran', loc), Icons.payments_rounded, VeraColors.catExpense),
      ('tax', tr('Pajak', loc), Icons.receipt_long_rounded, VeraColors.catTax),
      ('document', tr('Dokumen', loc), Icons.folder_rounded, VeraColors.catDocument),
    ];

    return GestureDetector(
      onTap: () => setState(() => _fabOpen = false),
      child: Container(
        color: Colors.black.withValues(alpha: 0.48),
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 102),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    VeraCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Text(
                        '${tr('Mau dibantu nyatet apa hari ini', loc)}, ${widget.prefs.userName}?',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const VeraMascot(pose: MottoPose.wave, size: 112),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final a in actions) ...[
                    VeraCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      onTap: () => _openQuickForm(a.$1),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: a.$4.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(a.$3, color: a.$4, size: 17),
                          ),
                          const SizedBox(width: 10),
                          Text(a.$2, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _home(BuildContext context) {
    final loc = widget.locale.locale;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('VERA', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2, color: VeraColors.primary)),
                Text('${tr('Halo', loc)}, ${widget.prefs.userName}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                Text(formatTodayHeader(DateTime.now(), locale: loc),
                    style: TextStyle(fontSize: 12, color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight)),
              ],
            ),
          ),
          VeraCard(
            padding: const EdgeInsets.all(10),
            onTap: () => widget.theme.setDark(!widget.theme.dark),
            child: Icon(widget.theme.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 22),
          ),
        ],
      ),
    );

    if (_current == null) {
      return Column(
        children: [
          header,
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const VeraMascot(pose: MottoPose.car, size: 150),
                    const SizedBox(height: 16),
                    Text(tr('Belum ada kendaraan', loc), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(
                      tr('Tambahkan kendaraan pertamamu untuk mulai mencatat.', loc),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () => _openModule('add_vehicle'),
                      icon: const Icon(Icons.add),
                      label: Text(tr('Tambah Kendaraan', loc)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    final v = _current!;
    final vId = _vehicleId!;
    final reminders = _reminders
        .where((r) => (r['reminder']['vehicle_id'] as num).toInt() == vId && r['reminder']['completed_at'] == null)
        .toList();
    final odo = (v['current_odometer'] as num?)?.toDouble() ?? (v['initial_odometer'] as num?)?.toDouble() ?? 0;

    final now = DateTime.now();
    final monthPrefix = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final monthRows = _history.where((h) => h['vehicle_id'] == vId && '${h['date']}'.startsWith(monthPrefix)).toList();
    final fuelTotal = monthRows.where((h) => h['kind'] == 'fuel').fold<double>(0, (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0));
    final maintTotal = monthRows.where((h) => h['kind'] == 'maintenance').fold<double>(0, (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0));
    final otherTotal = monthRows
        .where((h) => h['kind'] != 'fuel' && h['kind'] != 'maintenance')
        .fold<double>(0, (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0));
    final grandTotal = fuelTotal + maintTotal + otherTotal;

    return ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        header,
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              for (var i = 0; i < _vehicles.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => setState(() => _selected = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: i == _selected
                            ? VeraColors.slateDark
                            : (isDark ? VeraColors.surfaceDark : Colors.white),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: isDark ? VeraColors.borderDark : VeraColors.borderLight),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          VeraMascot(pose: vehicleMascotPose(_vehicles[i]), size: 22),
                          const SizedBox(width: 6),
                          Text(
                            vehicleDisplayName(_vehicles[i]),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: i == _selected ? Colors.white : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              VeraCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                onTap: () => _openModule('add_vehicle'),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add, size: 16, color: VeraColors.primary),
                    const SizedBox(width: 4),
                    Text(tr('Tambah', loc), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _heroReminderCard(context, v, reminders),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: InkWell(
            onTap: () => _openModule('odometer'),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Odometer', style: TextStyle(color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight)),
                Text(formatKm(odo, unit: widget.prefs.distanceUnit),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: VeraCard(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var row = 0; row < 2; row++) ...[
                  if (row > 0) const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final q in _quickMenu.skip(row * 4).take(4))
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _openModule(q.$1),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: q.$3.withValues(alpha: isDark ? 0.2 : 0.12),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(q.$2, color: q.$3, size: 22),
                                  ),
                                  const SizedBox(height: 6),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      tr(q.$4, loc),
                                      maxLines: 1,
                                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? const [Color(0xFF12363B), Color(0xFF0E2430)]
                    : const [Color(0xFFE0F5F2), Color(0xFFD1EFEA)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: VeraColors.primary.withValues(alpha: 0.2)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: _openMotto,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('Ada yang mau\nditanyain?', loc),
                              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.2)),
                          const SizedBox(height: 6),
                          Text(
                            tr('Motto jawab dari catatan kendaraanmu.', loc),
                            style: TextStyle(fontSize: 12, color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                            decoration: BoxDecoration(
                              color: isDark ? VeraColors.primary : Colors.white,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Text(
                              tr('Tanya Motto', loc),
                              style: TextStyle(
                                color: isDark ? Colors.white : VeraColors.primaryDark,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const VeraMascot(pose: MottoPose.wave, size: 108),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: VeraCard(
            onTap: () => setState(() => _tab = 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      loc == 'en'
                          ? '${formatMonthYear(monthPrefix, locale: loc).split(' ').first} expenses'
                          : 'Pengeluaran ${formatMonthYear(monthPrefix).split(' ').first}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  formatMoney(grandTotal, currency: widget.prefs.currency),
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 8,
                    child: grandTotal <= 0
                        ? Container(color: isDark ? VeraColors.borderDark : VeraColors.borderLight)
                        : Row(
                            children: [
                              if (fuelTotal > 0)
                                Expanded(
                                  flex: fuelTotal.round().clamp(1, 1000000),
                                  child: Container(color: VeraColors.accent),
                                ),
                              if (maintTotal > 0)
                                Expanded(
                                  flex: maintTotal.round().clamp(1, 1000000),
                                  child: Container(color: VeraColors.primaryDark),
                                ),
                              if (otherTotal > 0)
                                Expanded(
                                  flex: otherTotal.round().clamp(1, 1000000),
                                  child: Container(color: VeraColors.warning),
                                ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                _legendRow(VeraColors.accent, tr('BBM', loc), formatMoney(fuelTotal, currency: widget.prefs.currency)),
                const SizedBox(height: 6),
                _legendRow(VeraColors.primaryDark, tr('Perawatan', loc), formatMoney(maintTotal, currency: widget.prefs.currency)),
                const SizedBox(height: 6),
                _legendRow(VeraColors.warning, tr('Lainnya', loc), formatMoney(otherTotal, currency: widget.prefs.currency)),
              ],
            ),
          ),
        ),
        if (_history.isNotEmpty) ...[
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(tr('Aktivitas terbaru', loc), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                TextButton(
                  onPressed: () => setState(() => _tab = 1),
                  child: Text(tr('Lihat semua', loc), style: const TextStyle(color: VeraColors.primary, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
          for (final h in _history.where((e) => e['vehicle_id'] == vId).take(3))
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: VeraCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                onTap: () => setState(() => _tab = 1),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: (kindColors[h['kind']] ?? VeraColors.primary).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(kindIcons[h['kind']] ?? Icons.history, color: kindColors[h['kind']] ?? VeraColors.primary, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(h['title']?.toString() ?? kindLabels[h['kind']] ?? '${h['kind']}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                          Text(formatDateShort('${h['date']}'), style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                        ],
                      ),
                    ),
                    if (h['amount'] != null)
                      Text(formatMoney(h['amount'], currency: widget.prefs.currency),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _heroReminderCard(BuildContext context, Map<String, dynamic> v, List<Map<String, dynamic>> reminders) {
    final loc = widget.locale.locale;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (reminders.isEmpty) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const VeraMascot(pose: MottoPose.service, size: 96),
          const SizedBox(width: 10),
          Expanded(
            child: VeraCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isDark ? VeraColors.primarySoftDark : VeraColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.info_outline, size: 13, color: VeraColors.primary),
                        const SizedBox(width: 4),
                        Text(tr('Belum ada jadwal', loc), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: VeraColors.primary)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    loc == 'en'
                        ? "I don't know when ${vehicleDisplayName(v)} needs service yet. Log your last service and target so I can remind you."
                        : 'Aku belum tahu kapan ${vehicleDisplayName(v)} perlu servis. Catat servis terakhir dan targetnya, nanti aku ingatkan.',
                    style: const TextStyle(fontSize: 12.5, height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                      onPressed: () => _openQuickForm('maintenance'),
                      icon: const Icon(Icons.build_outlined, size: 16),
                      label: Text(tr('Catat servis', loc), style: const TextStyle(fontSize: 13)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final first = reminders.first;
    final r = first['reminder'] as Map<String, dynamic>;
    final days = (first['days_left'] as num?)?.toInt();
    final isUrgent = days != null && days <= widget.prefs.leadDays;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const VeraMascot(pose: MottoPose.service, size: 96),
        const SizedBox(width: 10),
        Expanded(
          child: VeraCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isUrgent ? VeraColors.warningSoft : VeraColors.successSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isUrgent ? Icons.warning_amber_rounded : Icons.check_circle_outline,
                        size: 13,
                        color: isUrgent ? VeraColors.warning : VeraColors.success,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        tr(isUrgent ? 'Perlu tindakan' : 'Aman', loc),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isUrgent ? VeraColors.warning : VeraColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  loc == 'en'
                      ? '${vehicleDisplayName(v)} ${isUrgent ? 'needs' : 'is all set. Next:'} ${r['title']}${days != null ? ' (in $days days)' : ''}.'
                      : '${vehicleDisplayName(v)} ${isUrgent ? 'perlu' : 'aman. Berikutnya'} ${r['title']}${days != null ? ' ($days hari lagi)' : ''}.',
                  style: const TextStyle(fontSize: 12.5, height: 1.4),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                    onPressed: () => _openModule('reminder'),
                    icon: const Icon(Icons.calendar_today_outlined, size: 15),
                    label: Text(tr('Lihat jadwal', loc), style: const TextStyle(fontSize: 13)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _legendRow(Color c, String label, String val) => Row(
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
          Text(val, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        ],
      );

  @override
  void dispose() {
    _api?.dispose();
    super.dispose();
  }
}

const _quickMenu = [
  ('garage', Icons.garage_outlined, VeraColors.catGarage, 'Garasi'),
  ('maintenance', Icons.build_outlined, VeraColors.catService, 'Perawatan'),
  ('reminder', Icons.notifications_active_outlined, VeraColors.catReminder, 'Reminder'),
  ('fuel', Icons.local_gas_station_outlined, VeraColors.catFuel, 'BBM'),
  ('odometer', Icons.speed_outlined, VeraColors.catOdometer, 'Odometer'),
  ('tax', Icons.receipt_long_outlined, VeraColors.catTax, 'Perpajakan'),
  ('expense', Icons.account_balance_wallet_outlined, VeraColors.catExpense, 'Pengeluaran'),
  ('document', Icons.folder_outlined, VeraColors.catDocument, 'Dokumen'),
];

/// Menentukan indeks kendaraan terpilih di Beranda saat startup atau refresh.
int resolveSelectedVehicleIndex(
  List<Map<String, dynamic>> vehicles,
  int? primaryVehicleId,
  int currentIndex, {
  required bool isInitial,
}) {
  if (vehicles.isEmpty) return 0;
  final primaryIdx = primaryVehicleId == null
      ? -1
      : vehicles.indexWhere((v) => v['id'] == primaryVehicleId);
  if (isInitial) {
    return primaryIdx >= 0 ? primaryIdx : 0;
  }
  if (currentIndex >= 0 && currentIndex < vehicles.length) {
    return currentIndex;
  }
  return primaryIdx >= 0 ? primaryIdx : 0;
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
