import 'package:flutter/material.dart';
import 'catalog.dart';
import 'core_api.dart';
import 'locale_store.dart';
import 'privacy_notices.dart';
import 'scan_page.dart';
import 'theme.dart';
import 'widgets/vera_widgets.dart';

/// Halaman Garasi: daftar kendaraan, pencarian, urutkan, kartu utama, dan tambah kendaraan.
class GaragePage extends StatefulWidget {
  final CoreApi api;
  final List<Map<String, dynamic>> vehicles;
  final List<Map<String, dynamic>> history;
  final AppPrefsController prefs;
  final String locale;
  final Future<void> Function() onChanged;
  final Future<void> Function(String kind, int vehicleId) onQuickAction;

  const GaragePage({
    super.key,
    required this.api,
    required this.vehicles,
    required this.history,
    required this.prefs,
    this.locale = 'id',
    required this.onChanged,
    required this.onQuickAction,
  });

  @override
  State<GaragePage> createState() => _GaragePageState();
}

class _GaragePageState extends State<GaragePage> {
  final _searchCtrl = TextEditingController();
  bool _sortByOdo = false;
  late List<Map<String, dynamic>> _vehicles = _copyList(widget.vehicles);
  late List<Map<String, dynamic>> _history = _copyList(widget.history);

  static List<Map<String, dynamic>> _copyList(List<dynamic> src) =>
      src.map((e) => Map<String, dynamic>.from(e as Map)).toList();

  @override
  void didUpdateWidget(covariant GaragePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.vehicles != oldWidget.vehicles) _vehicles = _copyList(widget.vehicles);
    if (widget.history != oldWidget.history) _history = _copyList(widget.history);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _reloadLocal() async {
    final v = widget.api.data('vehicle.list') as List;
    final h = widget.api.data('history.list') as List;
    if (mounted) {
      setState(() {
        _vehicles = _copyList(v);
        _history = _copyList(h);
      });
    }
    await widget.onChanged();
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    final list = _vehicles.where((v) {
      if (q.isEmpty) return true;
      final hay = '${v['brand']} ${v['model']} ${v['nickname'] ?? ''} ${v['plate'] ?? ''}'.toLowerCase();
      return hay.contains(q);
    }).toList();
    if (_sortByOdo) {
      list.sort((a, b) => ((b['current_odometer'] as num?) ?? 0).compareTo((a['current_odometer'] as num?) ?? 0));
    }
    return list;
  }

  int _recordCount(int vehicleId) =>
      _history.where((h) => (h['vehicle_id'] as num?)?.toInt() == vehicleId).length;

  @override
  Widget build(BuildContext context) {
    final loc = widget.locale;
    return ListenableBuilder(
      listenable: widget.prefs,
      builder: (context, _) {
        final items = _filtered;
        final primaryId = widget.prefs.primaryVehicleId ??
            (_vehicles.isNotEmpty ? (_vehicles.first['id'] as num).toInt() : null);

        return Scaffold(
          appBar: AppBar(
            title: Text(tr('Garasi', loc)),
            actions: [
              IconButton(
                tooltip: tr('Urutkan', loc),
                icon: const Icon(Icons.swap_vert),
                onPressed: () => setState(() => _sortByOdo = !_sortByOdo),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () async {
              final created = await Navigator.of(context).push<Map<String, dynamic>>(
                MaterialPageRoute(
                  builder: (_) => AddVehicleWizard(api: widget.api, prefs: widget.prefs, locale: loc),
                ),
              );
              if (created != null) {
                await _reloadLocal();
                if (!context.mounted) return;
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => VehicleDetailPage(
                      api: widget.api,
                      vehicle: created,
                      history: _history,
                      prefs: widget.prefs,
                      locale: loc,
                      onChanged: _reloadLocal,
                      onQuickAction: widget.onQuickAction,
                    ),
                  ),
                );
                await _reloadLocal();
              }
            },
            backgroundColor: VeraColors.slateDark,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add, color: VeraColors.accent),
            label: Text(tr('Tambah kendaraan', loc)),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
            children: [
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: tr('Cari nama kendaraan', loc),
                ),
              ),
              const SizedBox(height: 16),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 80),
                  child: Column(
                    children: [
                      const VeraMascot(pose: MottoPose.car, size: 120),
                      const SizedBox(height: 12),
                      Text(tr('Belum ada kendaraan', loc), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                        tr('Tambahkan mobil atau motormu di sini.', loc),
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                )
              else
                for (final v in items) ...[
                  _vehicleCard(context, v, isPrimary: (v['id'] as num).toInt() == primaryId),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        );
      },
    );
  }

  Widget _vehicleCard(BuildContext context, Map<String, dynamic> v, {required bool isPrimary}) {
    final loc = widget.locale;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final id = (v['id'] as num).toInt();
    final odo = (v['current_odometer'] as num?)?.toDouble() ?? (v['initial_odometer'] as num?)?.toDouble() ?? 0;
    final count = _recordCount(id);
    final isCar = v['vehicle_type'] != 'motorcycle';
    final title = vehicleTitleName(v);
    final fullName = vehicleFullName(v);

    return VeraCard(
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => VehicleDetailPage(
              api: widget.api,
              vehicle: v,
              history: _history,
              prefs: widget.prefs,
              locale: loc,
              onChanged: _reloadLocal,
              onQuickAction: widget.onQuickAction,
            ),
          ),
        );
        await _reloadLocal();
      },
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isPrimary)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isDark ? VeraColors.warningSoftDark : VeraColors.warningSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star, size: 13, color: VeraColors.warning),
                        const SizedBox(width: 4),
                        Text(tr('Utama', loc), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: VeraColors.warning)),
                      ],
                    ),
                  ),
                Text(
                  title,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                if (fullName.isNotEmpty && fullName != title) ...[
                  const SizedBox(height: 2),
                  Text(
                    fullName,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    if (v['plate'] != null && '${v['plate']}'.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: VeraColors.slateDark,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${v['plate']}',
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                    Text(
                      loc == 'en' ? '$count records' : '$count catatan',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    _miniMetricPill(context, Icons.speed_outlined, formatKm(odo, unit: widget.prefs.distanceUnit)),
                    _miniMetricPill(context, Icons.local_gas_station_outlined, '—'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          VeraMascot(pose: isCar ? MottoPose.car : MottoPose.motorcycle, size: 88),
        ],
      ),
    );
  }

  Widget _miniMetricPill(BuildContext context, IconData icon, String label) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? VeraColors.surfaceElevatedDark : const Color(0xFFF3F7F8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: VeraColors.primary),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Detail Kendaraan (meniru `14_beranda_populated.png` + edit + hapus + QR Subsidi Tepat).
class VehicleDetailPage extends StatefulWidget {
  final CoreApi api;
  final Map<String, dynamic> vehicle;
  final List<Map<String, dynamic>> history;
  final AppPrefsController prefs;
  final String locale;
  final Future<void> Function() onChanged;
  final Future<void> Function(String kind, int vehicleId) onQuickAction;

  const VehicleDetailPage({
    super.key,
    required this.api,
    required this.vehicle,
    required this.history,
    required this.prefs,
    this.locale = 'id',
    required this.onChanged,
    required this.onQuickAction,
  });

  @override
  State<VehicleDetailPage> createState() => _VehicleDetailPageState();
}

class _VehicleDetailPageState extends State<VehicleDetailPage> {
  late Map<String, dynamic> _vehicle = Map<String, dynamic>.from(widget.vehicle);
  late List<Map<String, dynamic>> _history =
      widget.history.map((e) => Map<String, dynamic>.from(e)).toList();

  @override
  void didUpdateWidget(covariant VehicleDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.vehicle != oldWidget.vehicle) {
      _vehicle = Map<String, dynamic>.from(widget.vehicle);
    }
    if (widget.history != oldWidget.history) {
      _history = widget.history.map((e) => Map<String, dynamic>.from(e)).toList();
    }
  }

  Future<void> _reload() async {
    final id = (_vehicle['id'] as num).toInt();
    final vehicles = (widget.api.data('vehicle.list') as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final updated = vehicles.where((v) => (v['id'] as num).toInt() == id).firstOrNull;
    final hist = (widget.api.data('history.list') as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    if (mounted) {
      setState(() {
        if (updated != null) _vehicle = updated;
        _history = hist;
      });
    }
    await widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final loc = widget.locale;
    final isEn = loc == 'en';
    return ListenableBuilder(
      listenable: widget.prefs,
      builder: (context, _) {
        final id = (_vehicle['id'] as num).toInt();
        final isCar = _vehicle['vehicle_type'] != 'motorcycle';
        final odo = (_vehicle['current_odometer'] as num?)?.toDouble() ??
            (_vehicle['initial_odometer'] as num?)?.toDouble() ??
            0;
        final docCount = _history
            .where((h) => (h['vehicle_id'] as num?)?.toInt() == id && h['kind'] == 'document')
            .length;
        final qrData = widget.prefs.qrSubsidiByVehicle[id];
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final title = vehicleTitleName(_vehicle);
        final fullName = vehicleFullName(_vehicle);

        return Scaffold(
          appBar: AppBar(
            actions: [
              IconButton(
                tooltip: tr('Ubah panggilan', loc),
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _rename(context, id),
              ),
              IconButton(
                tooltip: tr('Hapus kendaraan', loc),
                icon: const Icon(Icons.delete_outline, color: VeraColors.danger),
                onPressed: () => _delete(context, id),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 40),
            children: [
              Center(
                child: Container(
                  width: 170,
                  height: 170,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark ? VeraColors.primarySoftDark : VeraColors.primarySoft,
                  ),
                  child: Center(
                    child: VeraMascot(pose: isCar ? MottoPose.car : MottoPose.motorcycle, size: 136),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
              ),
              if (fullName.isNotEmpty && fullName != title) ...[
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    fullName,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight,
                    ),
                  ),
                ),
              ],
              if (_vehicle['plate'] != null && '${_vehicle['plate']}'.isNotEmpty) ...[
                const SizedBox(height: 8),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                    decoration: BoxDecoration(
                      color: VeraColors.slateDark,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${_vehicle['plate']}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Center(
                child: Text(
                  '${isCar ? tr('Mobil', loc) : tr('Motor', loc)}${_vehicle['year'] != null ? ' · ${_vehicle['year']}' : ''}',
                  style: TextStyle(color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: VeraCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('Odometer saat ini', loc),
                              style: TextStyle(
                                  fontSize: 12,
                                  color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight)),
                          const SizedBox(height: 6),
                          Text(formatKm(odo, unit: widget.prefs.distanceUnit),
                              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: VeraCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('Dokumen', loc),
                              style: TextStyle(
                                  fontSize: 12,
                                  color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight)),
                          const SizedBox(height: 6),
                          Text(isEn ? '$docCount files' : '$docCount berkas',
                              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _actionChip(context, Icons.local_gas_station_outlined, tr('Isi BBM', loc), VeraColors.catFuel, () async {
                      await widget.onQuickAction('fuel', id);
                      await _reload();
                    }),
                    const SizedBox(width: 8),
                    _actionChip(context, Icons.build_outlined, tr('Servis', loc), VeraColors.catService, () async {
                      await widget.onQuickAction('maintenance', id);
                      await _reload();
                    }),
                    const SizedBox(width: 8),
                    _actionChip(context, Icons.payments_outlined, tr('Biaya', loc), VeraColors.catExpense, () async {
                      await widget.onQuickAction('expense', id);
                      await _reload();
                    }),
                    const SizedBox(width: 8),
                    _actionChip(context, Icons.speed_outlined, tr('Odometer', loc), VeraColors.catOdometer, () async {
                      await widget.onQuickAction('odometer', id);
                      await _reload();
                    }),
                  ],
                ),
              ),
              if (isCar) ...[
                const SizedBox(height: 16),
                VeraCard(
                  child: Row(
                    children: [
                      const VeraMascot(pose: MottoPose.wave, size: 68),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(isEn ? 'Subsidi Tepat QR' : 'QR Subsidi Tepat',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            const SizedBox(height: 4),
                            Text(
                              qrData == null
                                  ? (isEn
                                      ? 'None yet. Scan from this car\'s Subsidi Tepat card.'
                                      : 'Belum ada. Pindai dari kartu Subsidi Tepat mobil ini.')
                                  : '${isEn ? 'Saved' : 'Tersimpan'}: ${qrData.length > 24 ? '${qrData.substring(0, 24)}...' : qrData}',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              children: [
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                                  onPressed: () async {
                                    final scanLocale = LocaleController()..locale = loc;
                                    final res = await Navigator.of(context).push<Map<String, dynamic>>(
                                      MaterialPageRoute(builder: (_) => ScanPage(locale: scanLocale)),
                                    );
                                    final raw = res?['raw']?.toString() ?? res?.toString();
                                    if (raw != null && raw.isNotEmpty) {
                                      await widget.prefs.setQrSubsidi(id, raw);
                                      if (context.mounted) {
                                        showVeraSnack(context, isEn ? 'Subsidi Tepat QR saved.' : 'QR Subsidi Tepat disimpan.');
                                      }
                                    }
                                  },
                                  icon: const Icon(Icons.qr_code_scanner, size: 17),
                                  label: Text(qrData == null ? tr('Pindai', loc) : tr('Perbarui', loc)),
                                ),
                                if (qrData != null)
                                  OutlinedButton(
                                    onPressed: () => showDialog<void>(
                                      context: context,
                                      builder: (_) => AlertDialog(
                                        title: Text(isEn ? 'Subsidi Tepat QR' : 'QR Subsidi Tepat'),
                                        content: SelectableText(qrData),
                                        actions: [
                                          TextButton(
                                            onPressed: () {
                                              widget.prefs.setQrSubsidi(id, null);
                                              Navigator.pop(context);
                                            },
                                            child: Text(tr('Hapus QR', loc)),
                                          ),
                                          FilledButton(
                                            onPressed: () => Navigator.pop(context),
                                            child: Text(tr('Tutup', loc)),
                                          ),
                                        ],
                                      ),
                                    ),
                                    child: Text(tr('Lihat', loc)),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              VeraCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.star_outline, color: VeraColors.warning),
                  title: Text(tr('Jadikan kendaraan utama', loc)),
                  subtitle: Text(tr('Ditampilkan pertama saat membuka Beranda', loc)),
                  trailing: Switch(
                    value: widget.prefs.primaryVehicleId == id,
                    activeColor: VeraColors.primary,
                    onChanged: (v) => widget.prefs.setPrimaryVehicle(v ? id : null),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _actionChip(BuildContext context, IconData icon, String label, Color color, VoidCallback onTap) {
    return VeraCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        ],
      ),
    );
  }

  Future<void> _rename(BuildContext context, int id) async {
    final loc = widget.locale;
    final ctrl = TextEditingController(text: '${_vehicle['nickname'] ?? ''}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('Ubah panggilan', loc)),
        content: TextField(controller: ctrl, autofocus: true, decoration: InputDecoration(labelText: tr('Panggilan kendaraan', loc))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Batal', loc))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Simpan', loc))),
        ],
      ),
    );
    if (ok == true) {
      try {
        widget.api.data('vehicle.rename', {'id': id, 'nickname': ctrl.text.trim()});
        await _reload();
        if (context.mounted) showVeraSnack(context, tr('Nama kendaraan diperbarui', loc));
      } catch (e) {
        if (context.mounted) showVeraSnack(context, '$e');
      }
    }
  }

  Future<void> _delete(BuildContext context, int id) async {
    final loc = widget.locale;
    final name = vehicleTitleName(_vehicle);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(loc == 'en' ? 'Delete $name?' : 'Hapus $name?'),
        content: Text(vehicleDeleteCascadeFor(loc)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Batal', loc))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: VeraColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Hapus', loc)),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        widget.api.data('vehicle.remove', {'id': id});
        if (widget.prefs.primaryVehicleId == id) {
          await widget.prefs.setPrimaryVehicle(null);
        }
        await widget.onChanged();
        if (context.mounted) Navigator.pop(context);
      } catch (e) {
        if (context.mounted) showVeraSnack(context, '$e');
      }
    }
  }
}

/// Wizard 3 langkah Tambah Kendaraan (meniru `11`–`13c` dengan desain VERA).
class AddVehicleWizard extends StatefulWidget {
  final CoreApi api;
  final AppPrefsController prefs;
  final String locale;
  const AddVehicleWizard({super.key, required this.api, required this.prefs, this.locale = 'id'});

  @override
  State<AddVehicleWizard> createState() => _AddVehicleWizardState();
}

class _AddVehicleWizardState extends State<AddVehicleWizard> {
  int _step = 1;
  String _type = 'car';
  String? _brand;
  String? _model;

  final _plate1 = TextEditingController();
  final _plate2 = TextEditingController();
  final _plate3 = TextEditingController();
  final _year = TextEditingController();
  final _odo = TextEditingController(text: '0');
  final _variant = TextEditingController();
  final _color = TextEditingController();
  final _vin = TextEditingController();
  final _engineNo = TextEditingController();
  final _buyPrice = TextEditingController();

  DateTime _odoDate = DateTime.now();
  String? _fuelName;
  String? _transmission;
  bool _specOpen = false;
  bool _buyOpen = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    BrandCatalog.ensureLoaded();
  }

  @override
  void dispose() {
    _plate1.dispose();
    _plate2.dispose();
    _plate3.dispose();
    _year.dispose();
    _odo.dispose();
    _variant.dispose();
    _color.dispose();
    _vin.dispose();
    _engineNo.dispose();
    _buyPrice.dispose();
    super.dispose();
  }

  Future<void> _pickBrand() async {
    await BrandCatalog.ensureLoaded();
    if (!mounted) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SearchableCatalogSheet(
        title: 'Pilih merek',
        subtitle: _type == 'car' ? 'Mobil' : 'Motor',
        hint: 'Cari merek...',
        items: BrandCatalog.forType(_type),
        allowCustom: true,
      ),
    );
    if (picked != null && picked.isNotEmpty) {
      setState(() {
        _brand = picked;
        _model = null;
      });
    }
  }

  Future<void> _pickModel() async {
    if (_brand == null) return;
    await BrandCatalog.ensureLoaded();
    if (!mounted) return;
    final entry = BrandCatalog.modelsFor(_type, _brand!);
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SearchableModelSheet(
        brand: _brand!,
        typeLabel: _type == 'car' ? 'Mobil' : 'Motor',
        entry: entry,
      ),
    );
    if (picked != null && picked.isNotEmpty) {
      setState(() => _model = picked);
    }
  }

  Future<void> _save() async {
    final plate = [_plate1.text.trim(), _plate2.text.trim(), _plate3.text.trim()]
        .where((s) => s.isNotEmpty)
        .join(' ')
        .toUpperCase();
    final rawOdo = _odo.text.trim();
    final odoVal = rawOdo.isEmpty ? 0.0 : (parseNumericInput(rawOdo) ?? -1.0);
    if (odoVal < 0) {
      setState(() => _error = 'Odometer awal harus berupa angka valid (>= 0).');
      return;
    }
    try {
      final created = widget.api.data('vehicle.add', {
        'vehicle_type': _type,
        'brand': _brand ?? 'Lainnya',
        'model': _model ?? 'Kendaraan',
        'year': int.tryParse(_year.text.trim()),
        'plate': plate.isEmpty ? null : plate,
        'nickname': _model,
        'initial_odometer': odoVal,
      }) as Map<String, dynamic>;
      final id = (created['id'] as num).toInt();

      if (rawOdo.isNotEmpty || odoVal > 0) {
        widget.api.data('odometer.add', {
          'vehicle_id': id,
          'date': _odoDate.toIso8601String().substring(0, 10),
          'odometer': odoVal,
          'notes': 'Odometer awal',
        });
      }

      await widget.prefs.setVehicleMeta(id, {
        if (_fuelName != null) 'fuel': _fuelName!,
        if (_variant.text.isNotEmpty) 'variant': _variant.text.trim(),
        if (_color.text.isNotEmpty) 'color': _color.text.trim(),
        if (_transmission != null) 'transmission': _transmission!,
        if (_vin.text.isNotEmpty) 'vin': _vin.text.trim(),
        if (_engineNo.text.isNotEmpty) 'engine': _engineNo.text.trim(),
        if (_buyPrice.text.isNotEmpty) 'buy_price': _buyPrice.text.trim(),
      });

      if (mounted) Navigator.of(context).pop(created);
    } catch (e) {
      setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = widget.locale;
    final isEn = loc == 'en';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(_step == 1 ? Icons.close : Icons.arrow_back),
          onPressed: () {
            if (_step > 1) {
              setState(() => _step--);
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(tr('Tambah kendaraan', loc)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    for (var s = 1; s <= 3; s++)
                      Expanded(
                        child: Container(
                          height: 4,
                          margin: EdgeInsets.only(right: s < 3 ? 6 : 0),
                          decoration: BoxDecoration(
                            color: s <= _step
                                ? VeraColors.primary
                                : (isDark ? VeraColors.borderDark : VeraColors.borderLight),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  isEn ? 'Step $_step of 3' : 'Langkah $_step dari 3',
                  style: TextStyle(fontSize: 12, color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              children: [
                if (_step == 1) ...[
                  MascotSpeechBanner(
                    pose: MottoPose.wave,
                    message: RichText(
                      text: TextSpan(
                        style: TextStyle(
                          fontFamily: 'Sora',
                          fontSize: 14,
                          color: isDark ? VeraColors.textPrimaryDark : VeraColors.textPrimaryLight,
                        ),
                        children: isEn
                            ? const [
                                TextSpan(text: 'Is your new vehicle a '),
                                TextSpan(text: 'car', style: TextStyle(fontWeight: FontWeight.w700)),
                                TextSpan(text: ' or '),
                                TextSpan(text: 'motorcycle', style: TextStyle(fontWeight: FontWeight.w700)),
                                TextSpan(text: '?'),
                              ]
                            : const [
                                TextSpan(text: 'Kendaraan barumu '),
                                TextSpan(text: 'mobil', style: TextStyle(fontWeight: FontWeight.w700)),
                                TextSpan(text: ' atau '),
                                TextSpan(text: 'motor', style: TextStyle(fontWeight: FontWeight.w700)),
                                TextSpan(text: '?'),
                              ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _typeCard(
                          selected: _type == 'car',
                          title: tr('Mobil', loc),
                          subtitle: isEn ? 'Supports fuel QR storage' : 'Bisa simpan QR Subsidi',
                          graphic: const VeraMascot(pose: MottoPose.car, size: 112),
                          onTap: () => setState(() {
                            _type = 'car';
                            _brand = null;
                            _model = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _typeCard(
                          selected: _type == 'motorcycle',
                          title: tr('Motor', loc),
                          subtitle: isEn ? 'Scooter, commuter, sport' : 'Skuter, bebek, sport',
                          graphic: const VeraMascot(pose: MottoPose.motorcycle, size: 112),
                          onTap: () => setState(() {
                            _type = 'motorcycle';
                            _brand = null;
                            _model = null;
                          }),
                        ),
                      ),
                    ],
                  ),
                ] else if (_step == 2) ...[
                  MascotSpeechBanner(
                    pose: _type == 'motorcycle' ? MottoPose.motorcycle : MottoPose.car,
                    message: Text(
                      isEn ? 'What is the brand and model?' : 'Mereknya apa, dan modelnya?',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(isEn ? 'Brand *' : 'Merek *', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 6),
                  VeraCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                    onTap: _pickBrand,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _brand ?? (isEn ? 'Select brand' : 'Pilih merek'),
                            style: TextStyle(
                              fontWeight: _brand != null ? FontWeight.w600 : FontWeight.w400,
                              color: _brand != null ? null : Colors.grey,
                            ),
                          ),
                        ),
                        const Icon(Icons.keyboard_arrow_down),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Model *', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 6),
                  VeraCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                    onTap: _brand == null ? null : _pickModel,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _model ??
                                (_brand == null
                                    ? (isEn ? 'Select brand first' : 'Pilih merek dulu')
                                    : (isEn ? 'Select model' : 'Pilih model')),
                            style: TextStyle(
                              fontWeight: _model != null ? FontWeight.w600 : FontWeight.w400,
                              color: _model != null ? null : Colors.grey,
                            ),
                          ),
                        ),
                        Icon(_brand == null ? Icons.lock_outline : Icons.keyboard_arrow_down, size: 20, color: Colors.grey),
                      ],
                    ),
                  ),
                ] else ...[
                  Text(isEn ? 'License plate' : 'Plat nomor', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _plate1,
                          textCapitalization: TextCapitalization.characters,
                          textAlign: TextAlign.center,
                          decoration: const InputDecoration(hintText: 'B'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _plate2,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          decoration: const InputDecoration(hintText: '1234'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _plate3,
                          textCapitalization: TextCapitalization.characters,
                          textAlign: TextAlign.center,
                          decoration: const InputDecoration(hintText: 'XYZ'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(isEn ? 'Year' : 'Tahun', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _year,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(hintText: '2022'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(tr('BBM', loc), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: _fuelName,
                              isExpanded: true,
                              hint: Text(isEn ? 'Select fuel' : 'Pilih BBM'),
                              items: const [
                                DropdownMenuItem(value: 'Pertalite', child: Text('Pertalite')),
                                DropdownMenuItem(value: 'Pertamax', child: Text('Pertamax')),
                                DropdownMenuItem(value: 'Pertamax Turbo', child: Text('Pertamax Turbo')),
                                DropdownMenuItem(value: 'Solar', child: Text('Solar')),
                                DropdownMenuItem(value: 'Dexlite', child: Text('Dexlite')),
                                DropdownMenuItem(value: 'Listrik', child: Text('Listrik')),
                              ],
                              onChanged: (v) => setState(() => _fuelName = v),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(tr('Odometer saat ini', loc), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _odo,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(suffixText: widget.prefs.distanceUnit),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isEn ? 'Optional — recorded as initial reading' : 'Opsional — dipakai sebagai pencatatan awal',
                    style: TextStyle(fontSize: 11, color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
                  ),
                  const SizedBox(height: 14),
                  Text(isEn ? 'Odometer Date' : 'Tanggal Odometer', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 6),
                  VeraCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    onTap: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _odoDate,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (d != null) setState(() => _odoDate = d);
                    },
                    child: Row(
                      children: [
                        Expanded(child: Text(formatDateShort(_odoDate.toIso8601String().substring(0, 10), locale: loc))),
                        const Icon(Icons.calendar_today_outlined, size: 18),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  VeraCard(
                    child: Column(
                      children: [
                        InkWell(
                          onTap: () => setState(() => _specOpen = !_specOpen),
                          child: Row(
                            children: [
                              Expanded(child: Text(isEn ? 'Specifications' : 'Spesifikasi', style: const TextStyle(fontWeight: FontWeight.w700))),
                              _optionalBadge(context, isEn),
                              Icon(_specOpen ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down),
                            ],
                          ),
                        ),
                        if (_specOpen) ...[
                          const SizedBox(height: 12),
                          TextField(controller: _variant, decoration: InputDecoration(labelText: isEn ? 'Variant' : 'Varian')),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(child: TextField(controller: _color, decoration: InputDecoration(labelText: isEn ? 'Color' : 'Warna'))),
                              const SizedBox(width: 10),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: _transmission,
                                  hint: Text(isEn ? 'Transmission' : 'Transmisi'),
                                  items: [
                                    DropdownMenuItem(value: 'AT', child: Text(isEn ? 'Automatic (AT/CVT)' : 'Otomatis (AT/CVT)')),
                                    DropdownMenuItem(value: 'MT', child: Text(isEn ? 'Manual (MT)' : 'Manual (MT)')),
                                  ],
                                  onChanged: (v) => setState(() => _transmission = v),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(controller: _vin, decoration: InputDecoration(labelText: isEn ? 'VIN / Chassis no.' : 'VIN / No. rangka')),
                          const SizedBox(height: 10),
                          TextField(controller: _engineNo, decoration: InputDecoration(labelText: isEn ? 'Engine no.' : 'No. mesin')),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  VeraCard(
                    child: Column(
                      children: [
                        InkWell(
                          onTap: () => setState(() => _buyOpen = !_buyOpen),
                          child: Row(
                            children: [
                              Expanded(child: Text(isEn ? 'Purchase' : 'Pembelian', style: const TextStyle(fontWeight: FontWeight.w700))),
                              _optionalBadge(context, isEn),
                              Icon(_buyOpen ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down),
                            ],
                          ),
                        ),
                        if (_buyOpen) ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _buyPrice,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: isEn ? 'Purchase price' : 'Harga beli',
                              prefixText: widget.prefs.currency == 'USD' ? r'$ ' : 'Rp ',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(_error!, style: const TextStyle(color: VeraColors.danger)),
                    ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
              child: Row(
                children: [
                  if (_step > 1)
                    Expanded(
                      flex: 1,
                      child: TextButton(
                        onPressed: () => setState(() => _step--),
                        child: Text(tr('Kembali', loc)),
                      ),
                    ),
                  if (_step > 1) const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: () {
                        if (_step == 1) {
                          setState(() => _step = 2);
                        } else if (_step == 2) {
                          if (_brand == null || _model == null) {
                            showVeraSnack(
                              context,
                              isEn ? 'Please select brand and model first.' : 'Pilih merek dan model terlebih dahulu.',
                            );
                            return;
                          }
                          setState(() => _step = 3);
                        } else {
                          _save();
                        }
                      },
                      icon: Icon(_step == 3 ? Icons.add : Icons.arrow_forward),
                      label: Text(_step == 3 ? tr('Tambah kendaraan', loc) : tr('Lanjut', loc)),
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

  Widget _optionalBadge(BuildContext context, bool isEn) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? VeraColors.surfaceElevatedDark : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(isEn ? 'Optional' : 'Opsional', style: const TextStyle(fontSize: 11)),
    );
  }

  Widget _typeCard({
    required bool selected,
    required String title,
    required String subtitle,
    required Widget graphic,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return VeraCard(
      onTap: onTap,
      color: selected
          ? (isDark ? VeraColors.primarySoftDark : VeraColors.primarySoft)
          : null,
      border: BorderSide(
        color: selected ? VeraColors.primary : (isDark ? VeraColors.borderDark : VeraColors.borderLight),
        width: selected ? 2 : 1,
      ),
      child: Column(
        children: [
          Align(
            alignment: Alignment.topRight,
            child: Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected ? VeraColors.primary : Colors.grey.shade400,
              size: 22,
            ),
          ),
          graphic,
          const SizedBox(height: 10),
          Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: selected ? VeraColors.primary : null)),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
          ),
        ],
      ),
    );
  }
}

class _SearchableCatalogSheet extends StatefulWidget {
  final String title;
  final String subtitle;
  final String hint;
  final List<String> items;
  final bool allowCustom;
  const _SearchableCatalogSheet({
    required this.title,
    required this.subtitle,
    required this.hint,
    required this.items,
    this.allowCustom = false,
  });
  @override
  State<_SearchableCatalogSheet> createState() => _SearchableCatalogSheetState();
}

class _SearchableCatalogSheetState extends State<_SearchableCatalogSheet> {
  final _ctrl = TextEditingController();
  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _ctrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.items
        : widget.items.where((i) => i.toLowerCase().contains(q)).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (_, sc) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        Text(widget.subtitle, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      ],
                    ),
                  ),
                  const VeraMascot(pose: MottoPose.avatar, size: 42, circleAvatar: true),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _ctrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: widget.hint),
              ),
            ),
            if (q.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
                child: Text('${filtered.length} dari ${widget.items.length}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                controller: sc,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                children: [
                  for (final b in filtered)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: VeraCard(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        onTap: () => Navigator.pop(context, b),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: VeraColors.primarySoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: Text(
                                  b.isNotEmpty ? b[0].toUpperCase() : '?',
                                  style: const TextStyle(color: VeraColors.primary, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Text(b, style: const TextStyle(fontWeight: FontWeight.w600))),
                            const Icon(Icons.radio_button_unchecked, size: 20, color: Colors.grey),
                          ],
                        ),
                      ),
                    ),
                  if (widget.allowCustom && q.isNotEmpty)
                    VeraCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      onTap: () => Navigator.pop(context, _ctrl.text.trim()),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.add_circle_outline, color: VeraColors.primary),
                        title: Text('Pakai "${_ctrl.text.trim()}"'),
                        subtitle: const Text('Simpan apa yang kamu ketik'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchableModelSheet extends StatefulWidget {
  final String brand;
  final String typeLabel;
  final BrandEntry? entry;
  const _SearchableModelSheet({required this.brand, required this.typeLabel, required this.entry});

  @override
  State<_SearchableModelSheet> createState() => _SearchableModelSheetState();
}

class _SearchableModelSheetState extends State<_SearchableModelSheet> {
  final _ctrl = TextEditingController();
  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _ctrl.text.trim().toLowerCase();
    final cur = (widget.entry?.current ?? const []).where((m) => q.isEmpty || m.toLowerCase().contains(q)).toList();
    final leg = (widget.entry?.legacy ?? const []).where((m) => q.isEmpty || m.toLowerCase().contains(q)).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (_, sc) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Pilih model', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        Text('${widget.brand} · ${widget.typeLabel}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      ],
                    ),
                  ),
                  VeraMascot(
                    pose: widget.typeLabel == 'Motor' ? MottoPose.motorcycle : MottoPose.car,
                    size: 52,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _ctrl,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Cari model...'),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                controller: sc,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                children: [
                  if (cur.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text('MASIH DIJUAL', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.grey)),
                    ),
                    for (final m in cur) _modelItem(m),
                  ],
                  if (leg.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.only(top: 10, bottom: 8),
                      child: Text('MODEL SEBELUMNYA', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.grey)),
                    ),
                    for (final m in leg) _modelItem(m),
                  ],
                  if (q.isNotEmpty || (cur.isEmpty && leg.isEmpty))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: VeraCard(
                        onTap: () {
                          final v = _ctrl.text.trim();
                          if (v.isNotEmpty) Navigator.pop(context, v);
                        },
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.edit_outlined, color: VeraColors.primary),
                          title: Text(q.isEmpty ? 'Ketik nama model manual' : 'Pakai "${_ctrl.text.trim()}"'),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modelItem(String m) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: VeraCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          onTap: () => Navigator.pop(context, m),
          child: Row(
            children: [
              Expanded(child: Text(m, style: const TextStyle(fontWeight: FontWeight.w600))),
              const Icon(Icons.radio_button_unchecked, size: 20, color: Colors.grey),
            ],
          ),
        ),
      );
}
