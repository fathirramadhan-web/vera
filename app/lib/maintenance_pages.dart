import 'package:flutter/material.dart';
import 'attachment_sheet.dart';
import 'core_api.dart';
import 'locale_store.dart';
import 'scan_page.dart';
import 'theme.dart';
import 'widgets/vera_widgets.dart';

class ServiceCatDef {
  final String name;
  final IconData icon;
  final Color color;
  final int defaultKm;
  final int defaultMonths;
  const ServiceCatDef(this.name, this.icon, this.color, this.defaultKm, this.defaultMonths);
}

const defaultServiceCategories = <ServiceCatDef>[
  ServiceCatDef('Oli Mesin', Icons.oil_barrel_outlined, Color(0xFF0284C7), 10000, 6),
  ServiceCatDef('Mesin', Icons.settings_outlined, Color(0xFF2563EB), 10000, 12),
  ServiceCatDef('Transmisi', Icons.sync_alt_rounded, Color(0xFF0D9488), 40000, 24),
  ServiceCatDef('Rem', Icons.build_outlined, Color(0xFF3B82F6), 20000, 12),
  ServiceCatDef('Kaki-kaki', Icons.swap_vert_circle_outlined, Color(0xFF0EA5E9), 40000, 24),
  ServiceCatDef('Pendingin', Icons.ac_unit_rounded, Color(0xFF38BDF8), 40000, 24),
  ServiceCatDef('Kelistrikan', Icons.bolt_rounded, Color(0xFFF59E0B), 20000, 12),
  ServiceCatDef('Ban', Icons.tire_repair_outlined, Color(0xFF0284C7), 10000, 12),
  ServiceCatDef('Aki', Icons.battery_charging_full_rounded, Color(0xFF0D9488), 0, 24),
  ServiceCatDef('Servis Berkala', Icons.handyman_outlined, Color(0xFF6366F1), 10000, 6),
  ServiceCatDef('Lainnya', Icons.more_horiz_rounded, Color(0xFF64748B), 0, 0),
];

ServiceCatDef findCatDef(String? title, {AppPrefsController? prefs, String? vehicleType}) {
  if (title == null) return defaultServiceCategories.last;
  for (final c in serviceCategoriesForVehicle(prefs, vehicleType)) {
    if (title.toLowerCase().contains(c.name.toLowerCase())) return c;
  }
  return defaultServiceCategories.last;
}

/// Gabungkan kategori servis bawaan + kategori kustom milik jenis kendaraan.
List<ServiceCatDef> serviceCategoriesForVehicle(AppPrefsController? prefs, String? vType) => [
      ...defaultServiceCategories,
      if (prefs != null)
        for (final c in prefs.customCategories.where((c) => vType == null || c['vehicle_type'] == vType))
          ServiceCatDef(
            '${c['name'] ?? ''}',
            Icons.build_circle_outlined,
            VeraColors.primary,
            (c['km'] as num?)?.toInt() ?? 0,
            (c['months'] as num?)?.toInt() ?? 0,
          ),
    ];

/// Halaman Perawatan (meniru `25` & `16b` dengan desain VERA).
class MaintenanceListPage extends StatefulWidget {
  final CoreApi api;
  final List<Map<String, dynamic>> vehicles;
  final List<Map<String, dynamic>> history;
  final List<Map<String, dynamic>> reminders;
  final AppPrefsController prefs;
  final LocaleController locale;
  final int? initialVehicleId;
  final Future<void> Function() onChanged;

  const MaintenanceListPage({
    super.key,
    required this.api,
    required this.vehicles,
    required this.history,
    required this.reminders,
    required this.prefs,
    required this.locale,
    this.initialVehicleId,
    required this.onChanged,
  });

  @override
  State<MaintenanceListPage> createState() => _MaintenanceListPageState();
}

class _MaintenanceListPageState extends State<MaintenanceListPage> {
  int? _vehicleId;
  late List<Map<String, dynamic>> _history = widget.history;
  late List<Map<String, dynamic>> _reminders = widget.reminders;

  @override
  void initState() {
    super.initState();
    _vehicleId = widget.initialVehicleId;
  }

  List<Map<String, dynamic>> get _rows => _history
      .where((h) => h['kind'] == 'maintenance' && (_vehicleId == null || h['vehicle_id'] == _vehicleId))
      .toList();

  List<Map<String, dynamic>> get _serviceReminders => _reminders
      .where((r) =>
          (r['reminder']['kind'] ?? r['reminder']['type']) == 'maintenance' &&
          r['reminder']['completed_at'] == null &&
          (_vehicleId == null || r['reminder']['vehicle_id'] == _vehicleId))
      .toList();

  Future<void> _reloadLocal() async {
    final h = widget.api.data('history.list') as List;
    final rem = widget.api.data('reminder.list') as List;
    if (mounted) {
      setState(() {
        _history = h.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _reminders = rem.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
    }
    await widget.onChanged();
  }

  Future<void> _openForm({String? initialCat}) async {
    if (widget.vehicles.isEmpty) {
      showVeraSnack(context, 'Tambah kendaraan dulu di Garasi.');
      return;
    }
    final savedId = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => MaintenanceWizardPage(
          api: widget.api,
          vehicles: widget.vehicles,
          initialVehicleId: _vehicleId ?? (widget.vehicles.first['id'] as int),
          prefs: widget.prefs,
          locale: widget.locale,
          initialCategory: initialCat,
        ),
      ),
    );
    if (savedId != null) {
      await _reloadLocal();
      if (!mounted) return;
      final row = _history.where((h) => h['kind'] == 'maintenance' && h['id'] == savedId).firstOrNull;
      if (row != null) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => MaintenanceDetailPage(
              api: widget.api,
              item: row,
              vehicles: widget.vehicles,
              prefs: widget.prefs,
              onChanged: _reloadLocal,
              onFollowUp: (cat) => _openForm(initialCat: cat),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = widget.locale.locale;
    final rows = _rows;
    final hasAnyMaintenance = _history.any((h) => h['kind'] == 'maintenance');
    final schedules = _serviceReminders;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final heroText = schedules.isNotEmpty
        ? (loc == 'en'
            ? 'Service schedule ${schedules.first['reminder']['title']} is logged. Plenty of time to prepare.'
            : 'Jadwal servis ${schedules.first['reminder']['title']} sudah tercatat. Masih ada waktu untuk menyiapkannya.')
        : (loc == 'en'
            ? 'Log your maintenance so upcoming service schedules stay tracked automatically.'
            : 'Catat perawatanmu agar jadwal servis berikutnya terpantau otomatis.');

    return Scaffold(
      appBar: AppBar(title: Text(tr('Perawatan', loc))),
      floatingActionButton: !hasAnyMaintenance
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openForm(),
              backgroundColor: VeraColors.slateDark,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add, color: VeraColors.accent),
              label: Text(loc == 'en' ? 'Log maintenance' : 'Catat perawatan'),
            ),
      body: !hasAnyMaintenance
          ? ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
              children: [
                _topShortcuts(context),
                const SizedBox(height: 80),
                const Center(child: VeraMascot(pose: MottoPose.service, size: 140)),
                const SizedBox(height: 16),
                Center(
                  child: Text(loc == 'en' ? 'No maintenance yet' : 'Belum ada perawatan',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 6),
                Text(
                  loc == 'en'
                      ? 'Log your first maintenance record to track vehicle service.'
                      : 'Catat perawatan pertama untuk melacak servis kendaraan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
                ),
                const SizedBox(height: 20),
                Center(
                  child: FilledButton.icon(
                    onPressed: () => _openForm(),
                    icon: const Icon(Icons.add),
                    label: Text(loc == 'en' ? 'Log first service' : 'Catat servis pertama'),
                  ),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
              children: [
                MascotSpeechBanner(
                  pose: MottoPose.service,
                  message: Text(heroText, style: const TextStyle(fontSize: 13.5, height: 1.4)),
                ),
                const SizedBox(height: 12),
                VehicleSelectorStrip(
                  vehicles: widget.vehicles,
                  selectedId: _vehicleId,
                  totalCount: rows.length,
                  locale: loc,
                  onChanged: (v) => setState(() => _vehicleId = v),
                ),
                const SizedBox(height: 10),
                _topShortcuts(context),
                if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: Text(
                        loc == 'en'
                            ? 'No maintenance records for this vehicle yet.'
                            : 'Belum ada perawatan untuk kendaraan ini.',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),
                if (schedules.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Jadwal berikutnya', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      Text('Terjadwal', style: TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final s in schedules) _scheduleCard(context, s),
                ],
                const SizedBox(height: 18),
                const Text('Riwayat', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 10),
                for (final r in rows) ...[
                  _historyTile(context, r),
                  const SizedBox(height: 10),
                ],
              ],
            ),
    );
  }

  Widget _topShortcuts(BuildContext context) => Row(
        children: [
          VeraCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => WorkshopPage(prefs: widget.prefs)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.storefront_outlined, size: 18, color: VeraColors.warning),
                SizedBox(width: 6),
                Text('Bengkel', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          VeraCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => MaintenanceCategoryPage(prefs: widget.prefs)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.category_outlined, size: 18, color: VeraColors.primary),
                SizedBox(width: 6),
                Text('Kategori', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              ],
            ),
          ),
        ],
      );

  Widget _scheduleCard(BuildContext context, Map<String, dynamic> row) {
    final r = row['reminder'] as Map<String, dynamic>;
    final daysLeft = (row['days_left'] as num?)?.toInt();
    final targetKm = (r['target_km'] as num?)?.toDouble();
    final v = widget.vehicles.where((e) => e['id'] == r['vehicle_id']).firstOrNull;
    final curKm = (v?['current_odometer'] as num?)?.toDouble() ?? 0;
    final remainKm = targetKm == null ? null : (targetKm - curKm).clamp(0, 999999);
    final cat = findCatDef('${r['title']}');

    return VeraCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: cat.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(cat.icon, color: cat.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${r['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (targetKm != null)
                      Text('Target ${formatKm(targetKm, unit: widget.prefs.distanceUnit)}',
                          style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: VeraColors.successSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text('Terjadwal',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: VeraColors.success)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            remainKm != null
                ? '${formatKm(remainKm, unit: widget.prefs.distanceUnit)} lagi'
                : (daysLeft != null ? '$daysLeft hari lagi' : 'Terjadwal'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (remainKm != null && targetKm != null && targetKm > 0)
                  ? (1 - (remainKm / 10000)).clamp(0.05, 1.0)
                  : 0.2,
              minHeight: 6,
              backgroundColor: VeraColors.borderLight,
              valueColor: const AlwaysStoppedAnimation(VeraColors.primary),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Kini ${formatKm(curKm, unit: widget.prefs.distanceUnit)}',
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
              if (r['due_date'] != null)
                Text('Target ${formatDateShort('${r['due_date']}'.substring(0, 10))}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _historyTile(BuildContext context, Map<String, dynamic> r) {
    final cat = findCatDef(r['title']?.toString());
    return VeraCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => MaintenanceDetailPage(
            api: widget.api,
            item: r,
            vehicles: widget.vehicles,
            prefs: widget.prefs,
            onChanged: widget.onChanged,
            onFollowUp: (c) => _openForm(initialCat: c),
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: cat.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(cat.icon, color: cat.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r['title']?.toString() ?? 'Perawatan', style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  '${formatDateShort('${r['date']}')} · ${formatKm(r['odometer'], unit: widget.prefs.distanceUnit)}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          Text(
            formatMoney(r['amount'], currency: widget.prefs.currency),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// Detail Perawatan (`25d` / `27`).
class MaintenanceDetailPage extends StatelessWidget {
  final CoreApi api;
  final Map<String, dynamic> item;
  final List<Map<String, dynamic>> vehicles;
  final AppPrefsController prefs;
  final Future<void> Function() onChanged;
  final ValueChanged<String?> onFollowUp;

  const MaintenanceDetailPage({
    super.key,
    required this.api,
    required this.item,
    required this.vehicles,
    required this.prefs,
    required this.onChanged,
    required this.onFollowUp,
  });

  @override
  Widget build(BuildContext context) {
    final detail = api.data('entry.get', {'kind': 'maintenance', 'id': item['id']}) as Map<String, dynamic>;
    final v = vehicles.where((e) => e['id'] == detail['vehicle_id']).firstOrNull;
    final title = '${detail['title'] ?? 'Perawatan'}';
    final nextOdo = detail['next_odometer'];
    final nextDate = detail['next_date'];
    final rawItems = detail['items'];
    final items = rawItems is List
        ? rawItems.map((e) => Map<String, dynamic>.from(e as Map)).toList()
        : const <Map<String, dynamic>>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Perawatan'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: VeraColors.danger),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Hapus catatan perawatan?'),
                  content: Text('$title tanggal ${detail['date']} akan dihapus permanen.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: VeraColors.danger),
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Hapus'),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                api.data('entry.remove', {'kind': 'maintenance', 'id': item['id']});
                await onChanged();
                if (context.mounted) Navigator.pop(context);
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
        children: [
          MascotSpeechBanner(
            pose: MottoPose.service,
            message: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$title selesai dicatat.', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                if (nextOdo != null || nextDate != null)
                  Text(
                    'Target ${nextOdo != null ? formatKm(nextOdo, unit: prefs.distanceUnit) : ''}'
                    '${nextOdo != null && nextDate != null ? ' atau ' : ''}'
                    '${nextDate != null ? formatDateShort('$nextDate') : ''}.',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: VeraCard(
                  color: VeraColors.slateDark,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(formatMoneyCompact(detail['total_cost'], currency: prefs.currency),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 2),
                      const Text('Total', style: TextStyle(color: Colors.white70, fontSize: 11)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: VeraCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatKm(detail['odometer'], unit: prefs.distanceUnit),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text('Odometer', style: TextStyle(color: Colors.grey, fontSize: 11)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: VeraCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${items.isNotEmpty ? items.length : 1}',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 2),
                      const Text('Item', style: TextStyle(color: Colors.grey, fontSize: 11)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text('Rincian biaya', style: TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 8),
            VeraCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const Divider(),
                    _row(
                      '${items[i]['name'] ?? 'Item'}',
                      formatMoney(items[i]['cost'], currency: prefs.currency),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          const Text('Lainnya', style: TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 8),
          VeraCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                _row('Kategori', title),
                const Divider(),
                _row('Tanggal', formatDateShort('${detail['date']}')),
                const Divider(),
                _row('Kendaraan', v == null ? '-' : vehicleFullName(v)),
                if (detail['notes'] != null && '${detail['notes']}'.isNotEmpty) ...[
                  const Divider(),
                  _row('Catatan', '${detail['notes']}'),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
          child: FilledButton.icon(
            onPressed: () {
              Navigator.pop(context);
              onFollowUp(title);
            },
            icon: const Icon(Icons.build_outlined, color: VeraColors.accent),
            label: const Text('Catat servis lanjutan'),
          ),
        ),
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Text(k, style: const TextStyle(color: Colors.grey)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                v,
                textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
}

/// Bengkel Langganan (`25b_bengkel.png`).
class WorkshopPage extends StatefulWidget {
  final AppPrefsController prefs;
  const WorkshopPage({super.key, required this.prefs});
  @override
  State<WorkshopPage> createState() => _WorkshopPageState();
}

class _WorkshopPageState extends State<WorkshopPage> {
  Future<void> _add() async {
    final name = TextEditingController();
    final addr = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Tambah bengkel'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama bengkel')),
            const SizedBox(height: 10),
            TextField(controller: addr, decoration: const InputDecoration(labelText: 'Alamat / catatan (opsional)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      await widget.prefs.addWorkshop(name.text.trim(), address: addr.text.trim());
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.prefs.workshops;
    return Scaffold(
      appBar: AppBar(title: const Text('Bengkel')),
      floatingActionButton: list.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _add,
              backgroundColor: VeraColors.slateDark,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add, color: VeraColors.accent),
              label: const Text('Tambah bengkel'),
            ),
      body: list.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const VeraMascot(pose: MottoPose.wave, size: 132),
                  const SizedBox(height: 14),
                  const Text('Belum ada bengkel', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  const Text('Simpan bengkel langgananmu di sini.', style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 18),
                  FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Tambah bengkel')),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(18),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => VeraCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: VeraColors.primarySoft,
                    child: Icon(Icons.storefront_outlined, color: VeraColors.primary),
                  ),
                  title: Text(list[i]['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: (list[i]['address'] ?? '').isNotEmpty ? Text(list[i]['address']!) : null,
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: VeraColors.danger),
                    onPressed: () async {
                      await widget.prefs.removeWorkshop(i);
                      setState(() {});
                    },
                  ),
                ),
              ),
            ),
    );
  }
}

/// Kategori Perawatan & Interval (`25c_kategori_perawatan.png`).
class MaintenanceCategoryPage extends StatefulWidget {
  final AppPrefsController prefs;
  const MaintenanceCategoryPage({super.key, required this.prefs});
  @override
  State<MaintenanceCategoryPage> createState() => _MaintenanceCategoryPageState();
}

class _MaintenanceCategoryPageState extends State<MaintenanceCategoryPage> {
  String _vType = 'car';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final cats = serviceCategoriesForVehicle(widget.prefs, _vType)
        .where((c) => q.isEmpty || c.name.toLowerCase().contains(q))
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Kategori perawatan')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCustom,
        backgroundColor: VeraColors.slateDark,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add, color: VeraColors.accent),
        label: const Text('Tambah'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
        children: [
          const MascotSpeechBanner(
            pose: MottoPose.wave,
            message: Text('Interval dipakai untuk mengisi jadwal berikutnya otomatis.',
                style: TextStyle(fontSize: 13)),
          ),
          const SizedBox(height: 12),
          VeraCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            onTap: () => setState(() => _vType = _vType == 'car' ? 'motorcycle' : 'car'),
            child: Row(
              children: [
                VeraMascot(pose: _vType == 'motorcycle' ? MottoPose.motorcycle : MottoPose.car, size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${_vType == 'car' ? 'Mobil' : 'Motor'} · ${cats.length} kategori',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: VeraColors.primarySoft, borderRadius: BorderRadius.circular(14)),
                  child: const Text('Ganti', style: TextStyle(color: VeraColors.primary, fontWeight: FontWeight.w600, fontSize: 12)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Cari kategori'),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Punya interval', style: TextStyle(fontWeight: FontWeight.w700)),
              Text('${cats.length}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 8),
          VeraCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < cats.length; i++) ...[
                  if (i > 0) const Divider(),
                  _catRow(cats[i]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _catRow(ServiceCatDef c) {
    final override = widget.prefs.categoryIntervals['$_vType:${c.name}'];
    final km = override?['km'] ?? c.defaultKm;
    final months = override?['months'] ?? c.defaultMonths;
    final sub = [
      if (km > 0) formatKm(km),
      if (months > 0) '$months bln',
    ].join(' / ');

    return ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: c.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
        child: Icon(c.icon, color: c.color, size: 20),
      ),
      title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(sub.isEmpty ? 'Belum diatur' : sub, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _editInterval(c.name, km, months),
    );
  }

  Future<void> _editInterval(String name, int km, int months) async {
    final kmCtrl = TextEditingController(text: '$km');
    final moCtrl = TextEditingController(text: '$months');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Interval $name'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: kmCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Interval jarak (km)')),
            const SizedBox(height: 10),
            TextField(controller: moCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Interval waktu (bulan)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true) {
      await widget.prefs.setCategoryInterval(
        '$_vType:$name',
        int.tryParse(kmCtrl.text.trim()) ?? km,
        int.tryParse(moCtrl.text.trim()) ?? months,
      );
      setState(() {});
    }
  }

  Future<void> _addCustom() async {
    final nameCtrl = TextEditingController();
    final kmCtrl = TextEditingController(text: '10000');
    final moCtrl = TextEditingController(text: '6');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Kategori baru'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama kategori')),
            const SizedBox(height: 10),
            TextField(controller: kmCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Interval km')),
            const SizedBox(height: 10),
            TextField(controller: moCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Interval bulan')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      await widget.prefs.addCustomCategory(
        _vType,
        nameCtrl.text.trim(),
        int.tryParse(kmCtrl.text.trim()) ?? 0,
        int.tryParse(moCtrl.text.trim()) ?? 0,
      );
      setState(() {});
    }
  }
}

/// Wizard 6 langkah Catat Perawatan (`26`–`26f`).
class MaintenanceWizardPage extends StatefulWidget {
  final CoreApi api;
  final List<Map<String, dynamic>> vehicles;
  final int initialVehicleId;
  final AppPrefsController prefs;
  final LocaleController locale;
  final String? initialCategory;

  const MaintenanceWizardPage({
    super.key,
    required this.api,
    required this.vehicles,
    required this.initialVehicleId,
    required this.prefs,
    required this.locale,
    this.initialCategory,
  });

  @override
  State<MaintenanceWizardPage> createState() => _MaintenanceWizardPageState();
}

class _MaintenanceWizardPageState extends State<MaintenanceWizardPage> {
  int _step = 2; // 2=type+cat, 3=date+odo, 4=workshop+notes, 5=cost+attach, 6=schedule, 7=confirm
  late int _vehicleId = widget.initialVehicleId;
  bool _isFollowUp = false;
  String? _category;
  DateTime _date = DateTime.now();
  final _odoCtrl = TextEditingController();
  final _workshopCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  bool _itemized = false;
  final List<(TextEditingController, TextEditingController)> _items = [];
  final _nextOdoCtrl = TextEditingController();
  DateTime? _nextDate;
  String? _error;

  Map<String, dynamic> get _vehicle =>
      widget.vehicles.where((v) => v['id'] == _vehicleId).firstOrNull ?? widget.vehicles.first;

  @override
  void initState() {
    super.initState();
    final curOdo = (_vehicle['current_odometer'] as num?)?.round() ?? 0;
    _odoCtrl.text = '$curOdo';
    if (widget.initialCategory != null) {
      _category = widget.initialCategory;
      _applyCategoryInterval(_category!, curOdo);
      _step = 3;
    }
  }

  @override
  void dispose() {
    _odoCtrl.dispose();
    _workshopCtrl.dispose();
    _notesCtrl.dispose();
    _costCtrl.dispose();
    _nextOdoCtrl.dispose();
    for (final i in _items) {
      i.$1.dispose();
      i.$2.dispose();
    }
    super.dispose();
  }

  void _applyCategoryInterval(String catName, int currentKm) {
    final vType = '${_vehicle['vehicle_type'] ?? 'car'}';
    final def = findCatDef(catName, prefs: widget.prefs, vehicleType: vType);
    final override = widget.prefs.categoryIntervals['$vType:$catName'];
    final intKm = override?['km'] ?? def.defaultKm;
    final intMo = override?['months'] ?? def.defaultMonths;
    _nextOdoCtrl.text = intKm > 0 ? '${currentKm + intKm}' : '';
    _nextDate = intMo > 0 ? DateTime(_date.year, _date.month + intMo, _date.day) : null;
  }

  double get _totalCost {
    if (_itemized && _items.isNotEmpty) {
      return _items.fold<double>(
        0,
        (s, e) => s + (parseNumericInput(e.$2.text) ?? 0),
      );
    }
    return parseNumericInput(_costCtrl.text) ?? 0;
  }

  Future<void> _save() async {
    final odo = parseNumericInput(_odoCtrl.text) ?? 0;
    final nextOdo = parseNumericInput(_nextOdoCtrl.text);
    final nextDateStr = _nextDate?.toIso8601String().substring(0, 10);
    final notesCombined = [
      if (_workshopCtrl.text.trim().isNotEmpty) 'Bengkel: ${_workshopCtrl.text.trim()}',
      if (_notesCtrl.text.trim().isNotEmpty) _notesCtrl.text.trim(),
    ].join(' · ');

    try {
      final costItems = _itemized && _items.isNotEmpty
          ? [
              for (final it in _items)
                if (it.$1.text.trim().isNotEmpty)
                  [it.$1.text.trim(), parseNumericInput(it.$2.text) ?? 0.0],
            ]
          : [
              [_category ?? 'Servis', _totalCost],
            ];
      final savedId = widget.api.data('maintenance.add', {
        'vehicle_id': _vehicleId,
        'parent_id': null,
        'date': _date.toIso8601String().substring(0, 10),
        'odometer': odo,
        'title': _category ?? 'Servis',
        'workshop_id': null,
        'category_id': null,
        'notes': notesCombined.isEmpty ? null : notesCombined,
        'next_date': nextDateStr,
        'next_odometer': nextOdo,
        'items': costItems,
      });

      if (nextDateStr != null || nextOdo != null) {
        widget.api.data('reminder.add', {
          'vehicle_id': _vehicleId,
          'kind': 'maintenance',
          'title': _category ?? 'Servis',
          'due_date': nextDateStr != null ? '${nextDateStr}T00:00:00Z' : null,
          'due_odometer': odo,
          'target_km': nextOdo,
          'lead_days': widget.prefs.leadDays,
        });
      }

      if (mounted && savedId is num) {
        await showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (_) => AttachmentSheet(api: widget.api, kind: 'maintenance', entryId: savedId.toInt()),
        );
      }
      if (mounted) Navigator.of(context).pop(savedId is num ? savedId.toInt() : 1);
    } catch (e) {
      setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayStep = _step.clamp(2, 6);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        title: const Text('Catat perawatan'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: Text('$displayStep dari 6', style: const TextStyle(fontSize: 12, color: Colors.grey))),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              children: [
                _botPrompt('Servis untuk kendaraan mana?'),
                _userBubble(vehicleFullName(_vehicle), () async {
                  final picked = await showModalBottomSheet<int>(
                    context: context,
                    builder: (_) => SafeArea(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final v in widget.vehicles)
                            ListTile(
                              title: Text(vehicleFullName(v)),
                              onTap: () => Navigator.pop(context, v['id'] as int),
                            ),
                        ],
                      ),
                    ),
                  );
                  if (picked != null) setState(() => _vehicleId = picked);
                }, subtitle: false),
                _botPrompt('Servis baru, atau lanjutan dari jadwal?'),
                if (_step == 2) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 44, bottom: 12),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        _pill('Servis baru', selected: !_isFollowUp, onTap: () => setState(() => _isFollowUp = false)),
                        _pill('Lanjutan jadwal', selected: _isFollowUp, onTap: () => setState(() => _isFollowUp = true)),
                      ],
                    ),
                  ),
                  _botPrompt('Servis apa yang dikerjakan?'),
                  Padding(
                    padding: const EdgeInsets.only(left: 44, bottom: 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in serviceCategoriesForVehicle(widget.prefs, '${_vehicle['vehicle_type'] ?? 'car'}'))
                          _pill(c.name, icon: c.icon, iconColor: c.color, onTap: () {
                            final cur = (parseNumericInput(_odoCtrl.text) ?? 0).round();
                            setState(() {
                              _category = c.name;
                              _applyCategoryInterval(c.name, cur);
                              _step = 3;
                            });
                          }),
                      ],
                    ),
                  ),
                ] else
                  _userBubble('${_isFollowUp ? 'Lanjutan' : 'Servis baru'}: ${_category ?? 'Servis'}',
                      () => setState(() => _step = 2)),

                if (_step >= 3) ...[
                  _botPrompt('Kapan dan di km berapa? Terakhir tercatat ${formatKm(_vehicle['current_odometer'])}'),
                  if (_step == 3)
                    VeraCard(
                      margin: const EdgeInsets.only(left: 44, bottom: 14),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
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
                                    decoration: const InputDecoration(
                                      labelText: 'Tanggal',
                                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                                    ),
                                    child: Text(formatDateShort(_date.toIso8601String().substring(0, 10))),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _odoCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    labelText: 'Odometer',
                                    suffixText: widget.prefs.distanceUnit,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () async {
                                final res = await Navigator.of(context).push<Map<String, dynamic>>(
                                  MaterialPageRoute(builder: (_) => ScanPage(locale: widget.locale)),
                                );
                                if (res != null) {
                                  setState(() {
                                    if (res['amount'] is num) _costCtrl.text = '${(res['amount'] as num).round()}';
                                    if (res['odometer'] is num) _odoCtrl.text = '${(res['odometer'] as num).round()}';
                                    if (res['date'] is String) _date = DateTime.tryParse(res['date'] as String) ?? _date;
                                  });
                                }
                              },
                              icon: const Icon(Icons.qr_code_scanner, size: 18),
                              label: const Text('Pindai struk saja'),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    _userBubble(
                      '${formatDateShort(_date.toIso8601String().substring(0, 10))} · ${formatKm(parseNumericInput(_odoCtrl.text) ?? 0, unit: widget.prefs.distanceUnit)}',
                      () => setState(() => _step = 3),
                    ),
                ],

                if (_step >= 4) ...[
                  _botPrompt('Di bengkel mana? Tambahkan catatan bila perlu.'),
                  if (_step == 4)
                    VeraCard(
                      margin: const EdgeInsets.only(left: 44, bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.prefs.workshops.isNotEmpty) ...[
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final ws in widget.prefs.workshops)
                                  if ((ws['name'] ?? '').isNotEmpty)
                                    ActionChip(
                                      avatar: const Icon(Icons.storefront_outlined, size: 15, color: VeraColors.primary),
                                      label: Text(ws['name']!, style: const TextStyle(fontSize: 12)),
                                      onPressed: () => setState(() => _workshopCtrl.text = ws['name']!),
                                    ),
                              ],
                            ),
                            const SizedBox(height: 10),
                          ],
                          TextField(
                            controller: _workshopCtrl,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.storefront_outlined, color: VeraColors.primary),
                              labelText: 'Bengkel',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _notesCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(labelText: 'Detail pekerjaan yang dilakukan...'),
                          ),
                        ],
                      ),
                    )
                  else
                    _userBubble(
                      _workshopCtrl.text.trim().isEmpty ? 'Bengkel umum' : _workshopCtrl.text.trim(),
                      () => setState(() => _step = 4),
                    ),
                ],

                if (_step >= 5) ...[
                  _botPrompt('Berapa biayanya? Rinci per komponen, atau isi totalnya saja.'),
                  if (_step == 5)
                    Builder(
                      builder: (context) {
                        final moneyPrefix = widget.prefs.currency == 'USD' ? r'$ ' : 'Rp ';
                        return VeraCard(
                          margin: const EdgeInsets.only(left: 44, bottom: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextButton.icon(
                                onPressed: () {
                                  setState(() {
                                    _itemized = !_itemized;
                                    if (_itemized && _items.isEmpty) {
                                      _items.add((TextEditingController(), TextEditingController()));
                                    }
                                  });
                                },
                                icon: Icon(_itemized ? Icons.summarize_outlined : Icons.add_circle_outline),
                                label: Text(_itemized ? 'Isi total saja' : 'Rinci per komponen'),
                              ),
                              if (!_itemized)
                                TextField(
                                  controller: _costCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(labelText: 'Total Biaya', prefixText: moneyPrefix),
                                )
                              else ...[
                                for (var i = 0; i < _items.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: [
                                        Expanded(flex: 3, child: TextField(controller: _items[i].$1, decoration: const InputDecoration(hintText: 'Komponen'))),
                                        const SizedBox(width: 8),
                                        Expanded(flex: 2, child: TextField(controller: _items[i].$2, keyboardType: TextInputType.number, decoration: InputDecoration(prefixText: moneyPrefix))),
                                      ],
                                    ),
                                  ),
                                TextButton.icon(
                                  onPressed: () => setState(() => _items.add((TextEditingController(), TextEditingController()))),
                                  icon: const Icon(Icons.add),
                                  label: const Text('Tambah komponen'),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    )
                  else
                    _userBubble(formatMoney(_totalCost, currency: widget.prefs.currency), () => setState(() => _step = 5)),
                ],

                if (_step >= 6) ...[
                  _botPrompt('Kapan servis berikutnya? Motto mengisinya dari interval kategori.'),
                  if (_step == 6)
                    VeraCard(
                      margin: const EdgeInsets.only(left: 44, bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? VeraColors.primarySoftDark
                                  : VeraColors.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.auto_awesome, size: 14, color: VeraColors.primary),
                                SizedBox(width: 4),
                                Text('Otomatis dari kategori', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: VeraColors.primary)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _nextOdoCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(labelText: 'Target km', suffixText: widget.prefs.distanceUnit),
                          ),
                          const SizedBox(height: 10),
                          InkWell(
                            onTap: () async {
                              final d = await showDatePicker(
                                context: context,
                                initialDate: _nextDate ?? DateTime.now().add(const Duration(days: 180)),
                                firstDate: DateTime.now(),
                                lastDate: DateTime(2100),
                              );
                              if (d != null) setState(() => _nextDate = d);
                            },
                            child: InputDecorator(
                              decoration: InputDecoration(
                                labelText: 'Target tanggal',
                                suffixIcon: IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () => setState(() => _nextDate = null),
                                ),
                              ),
                              child: Text(_nextDate == null
                                  ? 'Tidak diatur'
                                  : formatDateShort(_nextDate!.toIso8601String().substring(0, 10))),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    _userBubble(
                      () {
                        final parts = [
                          if (_nextOdoCtrl.text.trim().isNotEmpty) '${_nextOdoCtrl.text.trim()} ${widget.prefs.distanceUnit}',
                          if (_nextDate != null) formatDateShort(_nextDate!.toIso8601String().substring(0, 10)),
                        ];
                        return parts.isEmpty ? 'Tidak diatur' : parts.join(' · ');
                      }(),
                      () => setState(() => _step = 6),
                    ),
                    _botPrompt('Sudah lengkap. Periksa sekali lagi, lalu simpan.'),
                  ],
                ],

                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 44),
                    child: Text(_error!, style: const TextStyle(color: VeraColors.danger)),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
              child: _step < 7
                  ? (_step >= 3
                      ? SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () {
                              if (_step == 3) {
                                final cur = (parseNumericInput(_odoCtrl.text) ?? 0).round();
                                _applyCategoryInterval(_category ?? 'Servis', cur);
                              }
                              setState(() => _step++);
                            },
                            icon: const Icon(Icons.arrow_forward),
                            label: const Text('Lanjut'),
                          ),
                        )
                      : const SizedBox.shrink())
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Total', style: TextStyle(color: Colors.grey)),
                            Text(formatMoney(_totalCost, currency: widget.prefs.currency),
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _save,
                            icon: const Icon(Icons.check),
                            label: const Text('Simpan'),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _botPrompt(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            const VeraMascot(pose: MottoPose.avatar, size: 34, circleAvatar: true),
            const SizedBox(width: 10),
            Flexible(
              child: VeraCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
              ),
            ),
          ],
        ),
      );

  Widget _userBubble(String text, VoidCallback onTap, {bool subtitle = true}) => Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12, left: 64),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: VeraColors.slateDark, borderRadius: BorderRadius.circular(18)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                  if (subtitle) const Text('Ketuk untuk ubah', style: TextStyle(color: Colors.white60, fontSize: 10)),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _pill(String label, {IconData? icon, Color? iconColor, bool selected = false, required VoidCallback onTap}) =>
      VeraCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        color: selected ? VeraColors.slateDark : null,
        onTap: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: selected ? Colors.white : (iconColor ?? VeraColors.primary)),
              const SizedBox(width: 6),
            ],
            Text(label, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: selected ? Colors.white : null)),
          ],
        ),
      );
}
