import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'account_store.dart';
import 'backup_status.dart';
import 'core_api.dart';
import 'debug_log.dart';
import 'export_rules.dart';
import 'locale_store.dart';
import 'notifier.dart';
import 'privacy_notices.dart';
import 'theme.dart';
import 'widgets/vera_widgets.dart';

/// Halaman Pengaturan (`20_setting.png` & `20b_setting_bottom.png` tanpa modul langganan).
class SettingsPage extends StatelessWidget {
  final CoreApi? api;
  final ThemeController theme;
  final LocaleController locale;
  final AppPrefsController prefs;
  final StoredAccount? account;
  final DateTime? lastBackup;
  final List<Map<String, dynamic>> history;
  final DebugLog debugLog;
  final ReminderNotifier notifier;
  final Future<void> Function() onSignInGoogle;
  final Future<void> Function() onSignOutGoogle;
  final VoidCallback onManageVehicles;
  final VoidCallback onAddVehicle;
  final VoidCallback onOpenReminders;
  final Future<void> Function() onRefresh;
  final Future<String> Function() getDataDir;

  const SettingsPage({
    super.key,
    required this.api,
    required this.theme,
    required this.locale,
    required this.prefs,
    required this.account,
    required this.lastBackup,
    required this.history,
    required this.debugLog,
    required this.notifier,
    required this.onSignInGoogle,
    required this.onSignOutGoogle,
    required this.onManageVehicles,
    required this.onAddVehicle,
    required this.onOpenReminders,
    required this.onRefresh,
    required this.getDataDir,
  });

  @override
  Widget build(BuildContext context) {
    final loc = locale.locale;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeLabel = switch (theme.mode) {
      'dark' => tr('Gelap', loc),
      'system' => tr('Ikut sistem', loc),
      _ => tr('Terang', loc),
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 110),
      children: [
        VeraCard(
          child: Row(
            children: [
              const VeraMascot(pose: MottoPose.wave, size: 78),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Motto memanggilmu', loc),
                        style: TextStyle(fontSize: 12, color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight)),
                    const SizedBox(height: 2),
                    Text(prefs.userName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => _editName(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isDark ? VeraColors.surfaceElevatedDark : const Color(0xFFF3F7F8),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.edit_outlined, size: 15),
                            const SizedBox(width: 6),
                            Text(tr('Ubah nama', loc), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        VeraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(account == null ? tr('Tanya Motto', loc) : tr('Akun Google', loc),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 4),
              Text(
                account == null
                    ? tr('Masuk dengan Google (opsional). Catatan kendaraan tetap tersimpan lokal tanpa login.', loc)
                    : '${account!.displayName} · ${account!.email}',
                style: TextStyle(fontSize: 12, color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: account == null ? onSignInGoogle : onSignOutGoogle,
                  icon: Icon(account == null ? Icons.login : Icons.logout, size: 18),
                  label: Text(account == null ? tr('Masuk dengan Google', loc) : tr('Keluar akun', loc)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(tr('Pengaturan utama', loc), style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _gridTile(
                context,
                icon: theme.dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                title: tr('Tema', loc),
                value: themeLabel,
                onTap: () => _pickTheme(context),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _gridTile(
                context,
                icon: Icons.language_rounded,
                title: tr('Bahasa', loc),
                value: loc == 'id' ? 'Indonesia' : 'English',
                onTap: () => _pickLocale(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _gridTile(
                context,
                icon: Icons.payments_outlined,
                title: tr('Mata uang', loc),
                value: prefs.currency == 'USD' ? tr('Dolar AS (USD)', loc) : tr('Rupiah (IDR)', loc),
                onTap: () => prefs.setCurrency(prefs.currency == 'IDR' ? 'USD' : 'IDR'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _gridTile(
                context,
                icon: Icons.straighten_outlined,
                title: tr('Satuan jarak', loc),
                value: prefs.distanceUnit == 'mi' ? tr('Mil (mi)', loc) : tr('Kilometer', loc),
                onTap: () => prefs.setDistanceUnit(prefs.distanceUnit == 'km' ? 'mi' : 'km'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        VeraCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: _iconBox(Icons.volume_up_outlined),
            title: Text(tr('Suara chat Motto', loc), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: Text(tr('Bunyi saat pesan dikirim dan diterima', loc), style: const TextStyle(fontSize: 12)),
            value: prefs.chatSound,
            activeColor: VeraColors.primary,
            onChanged: prefs.setChatSound,
          ),
        ),
        const SizedBox(height: 18),
        Text(tr('Pemberitahuan', loc), style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 8),
        VeraCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              ListTile(
                leading: _iconBox(Icons.event_available_outlined),
                title: Text(tr('Ingatkan sebelum jatuh tempo', loc), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                trailing: Text('${prefs.leadDays} ${loc == 'en' ? 'days' : 'hari'}', style: const TextStyle(color: Colors.grey)),
                onTap: () => _pickLeadDays(context),
              ),
              const Divider(),
              ListTile(
                leading: _iconBox(Icons.schedule_outlined),
                title: Text(tr('Jam notifikasi', loc), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                trailing: Text(
                  '${prefs.notifHour.toString().padLeft(2, '0')}.${prefs.notifMinute.toString().padLeft(2, '0')}',
                  style: const TextStyle(color: Colors.grey),
                ),
                onTap: () async {
                  final t = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(hour: prefs.notifHour, minute: prefs.notifMinute),
                  );
                  if (t != null) await prefs.setNotifTime(t.hour, t.minute);
                },
              ),
              const Divider(),
              ListTile(
                leading: _iconBox(Icons.notifications_active_outlined),
                title: Text(tr('Test notifikasi', loc), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await notifier.showTestNotification();
                  if (context.mounted) showVeraSnack(context, tr('Notifikasi percobaan dikirim.', loc));
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(tr('Data & catatan', loc), style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 8),
        VeraCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              ListTile(
                leading: _iconBox(Icons.directions_car_outlined),
                title: Text(tr('Kendaraan', loc), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                trailing: const Icon(Icons.chevron_right),
                onTap: onManageVehicles,
              ),
              const Divider(),
              ListTile(
                leading: _iconBox(Icons.cloud_upload_outlined),
                title: Text(tr('Backup & Pulihkan', loc), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: Text(formatBackupStatus(lastBackup, locale: loc), style: const TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BackupRestorePage(
                      api: api,
                      lastBackup: lastBackup,
                      getDataDir: getDataDir,
                      onRestored: onRefresh,
                      locale: loc,
                    ),
                  ),
                ),
              ),
              const Divider(),
              ListTile(
                leading: _iconBox(Icons.table_chart_outlined),
                title: Text(tr('Ekspor CSV', loc), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: Text(tr('Unduh riwayat sebagai CSV', loc), style: const TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _exportCsv(context),
              ),
              const Divider(),
              ListTile(
                leading: _iconBox(Icons.bug_report_outlined),
                title: Text(tr('Ekspor log debug', loc), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  debugLog.add('info', 'Pengguna mengekspor log debug');
                  final f = await debugLog.exportToFile();
                  if (context.mounted) showVeraSnack(context, 'Log tersimpan: ${f.path}');
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(tr('Tentang', loc), style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 8),
        VeraCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              ListTile(
                leading: _iconBox(Icons.info_outline),
                title: Text(tr('Tentang VERA', loc), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: const Text('VERA 1.0.0 · Offline-first', style: TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _about(context),
              ),
              const Divider(),
              ListTile(
                leading: _iconBox(Icons.help_outline),
                title: Text(tr('Bantuan & privasi', loc), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _help(context),
              ),
              const Divider(),
              ListTile(
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: VeraColors.warningSoft, borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.favorite_outline, color: VeraColors.warning, size: 20),
                ),
                title: Text(tr('Dukung pengembang', loc), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: Text(
                  tr('Apresiasi pengembangan aplikasi VERA', loc),
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _supportDeveloper(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(tr('Lanjutan', loc), style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 8),
        VeraCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: VeraColors.dangerSoft, borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.delete_outline, color: VeraColors.danger, size: 20),
            ),
            title: Text(tr('Hapus semua data', loc),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: VeraColors.danger)),
            onTap: () => _wipe(context),
          ),
        ),
      ],
    );
  }

  Widget _iconBox(IconData icon) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: VeraColors.primarySoft, borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: VeraColors.primary, size: 20),
      );

  Widget _gridTile(BuildContext context,
      {required IconData icon, required String title, required String value, required VoidCallback onTap}) {
    return VeraCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _iconBox(icon),
          const SizedBox(height: 14),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        ],
      ),
    );
  }

  Future<void> _editName(BuildContext context) async {
    final loc = locale.locale;
    final c = TextEditingController(text: prefs.userName);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('Ubah nama panggilan', loc)),
        content: TextField(controller: c, decoration: InputDecoration(labelText: tr('Nama', loc))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Batal', loc))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Simpan', loc))),
        ],
      ),
    );
    if (ok == true) await prefs.setUserName(c.text);
  }

  Future<void> _pickTheme(BuildContext context) async {
    final loc = locale.locale;
    final m = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(tr('Ikut sistem', loc)), onTap: () => Navigator.pop(context, 'system')),
            ListTile(title: Text(tr('Terang', loc)), onTap: () => Navigator.pop(context, 'light')),
            ListTile(title: Text(tr('Gelap', loc)), onTap: () => Navigator.pop(context, 'dark')),
          ],
        ),
      ),
    );
    if (m != null) await theme.setMode(m);
  }

  Future<void> _pickLocale(BuildContext context) async {
    final l = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: const Text('Indonesia'), onTap: () => Navigator.pop(context, 'id')),
            ListTile(title: const Text('English'), onTap: () => Navigator.pop(context, 'en')),
          ],
        ),
      ),
    );
    if (l != null) await locale.setLocale(l);
  }

  Future<void> _pickLeadDays(BuildContext context) async {
    final loc = locale.locale;
    final d = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final v in [3, 7, 14, 30])
              ListTile(
                title: Text(loc == 'en' ? '$v days before due date' : '$v hari sebelum jatuh tempo'),
                onTap: () => Navigator.pop(context, v),
              ),
          ],
        ),
      ),
    );
    if (d != null) await prefs.setLeadDays(d);
  }

  Future<void> _exportCsv(BuildContext context) async {
    final loc = locale.locale;
    try {
      final dir = await getDataDir();
      final rows = history
          .map((h) => <String, dynamic>{
                'kind': h['kind'],
                'date': h['date'],
                'vehicle_id': h['vehicle_id'],
                'amount': h['amount'],
                'odometer': h['odometer'],
                'title': h['title'],
              })
          .toList();
      final path = '$dir/vera-riwayat-${DateTime.now().toIso8601String().substring(0, 10)}.csv';
      await File(path).writeAsString(toCsv(rows));
      if (context.mounted) showVeraSnack(context, loc == 'en' ? 'CSV saved to $path' : 'CSV tersimpan di $path');
    } catch (e) {
      if (context.mounted) showVeraSnack(context, '$e');
    }
  }

  Future<void> _wipe(BuildContext context) async {
    final loc = locale.locale;
    final isEn = loc == 'en';
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('Hapus semua data?', loc)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isEn
                  ? 'All vehicles, records, reminders, and attachments will be permanently deleted. Type DELETE to continue.'
                  : 'Seluruh kendaraan, catatan, pengingat, dan lampiran akan dihapus permanen. Ketik HAPUS untuk melanjutkan.',
            ),
            const SizedBox(height: 12),
            TextField(controller: c, decoration: InputDecoration(labelText: isEn ? 'Type DELETE' : 'Ketik HAPUS')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Batal', loc))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: VeraColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Hapus semua', loc)),
          ),
        ],
      ),
    );
    final typed = c.text.trim().toUpperCase();
    if (ok == true && (typed == 'HAPUS' || (isEn && typed == 'DELETE')) && api != null) {
      api!.data('data.wipe');
      await onRefresh();
      if (context.mounted) showVeraSnack(context, isEn ? 'All data deleted.' : 'Semua data dihapus.');
    }
  }

  void _about(BuildContext context) {
    final loc = locale.locale;
    final isEn = loc == 'en';
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('Tentang VERA', loc)),
        content: Text(
          isEn
              ? 'VERA 1.0.0 — Vehicle Expense Reminder Assistant.\n\n'
                  'Track fuel, odometer, maintenance, taxes, documents, and reminders. '
                  'All records are stored locally on your device (offline-first).\n\n'
                  'License: MIT. Built with Flutter + Rust (SQLite via rusqlite).'
              : 'VERA 1.0.0 — Vehicle Expense Reminder Assistant.\n\n'
                  'Aplikasi pencatat BBM, odometer, servis, pajak, dokumen, dan pengingat. '
                  'Seluruh data disimpan lokal di perangkat (offline-first).\n\n'
                  'Lisensi: MIT. Dibangun dengan Flutter + Rust (SQLite via rusqlite).',
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(context), child: Text(tr('Tutup', loc)))],
      ),
    );
  }

  void _help(BuildContext context) {
    final loc = locale.locale;
    final isEn = loc == 'en';
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('Bantuan & privasi', loc)),
        content: SingleChildScrollView(
          child: Text(
            isEn
                ? '1. Add a vehicle via Home → Garage.\n'
                    '2. Log fuel, maintenance, expenses, taxes, and documents using the + button.\n'
                    '3. Scan a fuel QR or receipt photo to auto-fill entries.\n'
                    '4. Back up your data regularly to a ZIP file.\n\n'
                    'Privacy: All records stay locally on your device. VERA never uploads your database to any server.'
                : '1. Tambah kendaraan di Beranda → Garasi.\n'
                    '2. Catat BBM, servis, biaya, pajak, dan dokumen lewat tombol +.\n'
                    '3. Pindai QR SPBU atau foto struk untuk mengisi form otomatis.\n'
                    '4. Cadangkan data secara berkala ke file ZIP.\n\n'
                    'Privasi: Semua catatan disimpan lokal di perangkatmu. VERA tidak mengirim database ke server.',
          ),
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(context), child: Text(tr('Tutup', loc)))],
      ),
    );
  }

  void _supportDeveloper(BuildContext context) {
    final loc = locale.locale;
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Row(
          children: [
            const VeraMascot(pose: MottoPose.avatar, size: 32, circleAvatar: true),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tr('Dukung pengembang', loc),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                'assets/icons/support_qr.png',
                width: 240,
                height: 240,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              loc == 'en'
                  ? 'Scan the QR code above to support VERA development. Thank you!'
                  : 'Pindai kode QR di atas untuk mendukung pengembangan VERA. Terima kasih!',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, height: 1.4, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('Tutup', loc)),
          ),
        ],
      ),
    );
  }
}

/// Halaman Backup & Pulihkan (`35_backup.png`).
class BackupRestorePage extends StatefulWidget {
  final CoreApi? api;
  final DateTime? lastBackup;
  final Future<String> Function() getDataDir;
  final Future<void> Function() onRestored;
  final String locale;

  const BackupRestorePage({
    super.key,
    required this.api,
    required this.lastBackup,
    required this.getDataDir,
    required this.onRestored,
    this.locale = 'id',
  });

  @override
  State<BackupRestorePage> createState() => _BackupRestorePageState();
}

class _BackupRestorePageState extends State<BackupRestorePage> {
  late DateTime? _lastBackup = widget.lastBackup;

  @override
  Widget build(BuildContext context) {
    final loc = widget.locale;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Backup & Pulihkan', loc))),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          MascotSpeechBanner(
            pose: MottoPose.wave,
            message: Text(
              loc == 'en'
                  ? 'Backup files contain your vehicle records, settings, and attachments. Store this file in a safe place.'
                  : 'File backup berisi data kendaraan, pengaturan, dan lampiran yang tersedia. Simpan file ini di tempat yang aman.',
              style: const TextStyle(fontSize: 13.5, height: 1.4),
            ),
          ),
          const SizedBox(height: 16),
          VeraCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: VeraColors.primarySoft, borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.cloud_upload_outlined, color: VeraColors.primary),
                  ),
                  title: Text(tr('Buat backup', loc), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    loc == 'en'
                        ? 'Save a copy of your data to file (${formatBackupStatus(_lastBackup, locale: loc)})'
                        : 'Simpan salinan data ke file (${formatBackupStatus(_lastBackup, locale: loc)})',
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () => _backup(context),
                ),
                const Divider(),
                ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: VeraColors.primarySoft, borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.restore_rounded, color: VeraColors.primary),
                  ),
                  title: Text(tr('Pulihkan backup', loc), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    loc == 'en' ? 'Replace all data from backup file' : 'Ganti seluruh data dari file backup',
                    style: const TextStyle(fontSize: 12),
                  ),
                  onTap: () => _restore(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: VeraColors.warningSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.warning_amber_rounded, color: VeraColors.warning),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    loc == 'en'
                        ? 'Restoring will replace all local data in this app. Make sure your backup is up to date. ${backupUnencryptedWarningFor(loc)}'
                        : 'Restore akan menggantikan seluruh data lokal di aplikasi ini, pastikan data backup milikmu yang paling terbaru. ${backupUnencryptedWarningFor(loc)}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF78350F)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _backup(BuildContext context) async {
    if (widget.api == null) return;
    try {
      final dir = await widget.getDataDir();
      final b64 = widget.api!.data('backup.export', {'attachments_dir': dir}) as String;
      final path = '$dir/vera-backup-${DateTime.now().toIso8601String().substring(0, 10)}.zip';
      await File(path).writeAsBytes(base64Decode(b64));
      await widget.onRestored();
      if (mounted) setState(() => _lastBackup = DateTime.now());
      if (context.mounted) {
        showVeraSnack(context, widget.locale == 'en' ? 'Backup saved: $path' : 'Cadangan tersimpan: $path');
      }
    } catch (e) {
      if (context.mounted) showVeraSnack(context, '$e');
    }
  }

  Future<void> _restore(BuildContext context) async {
    if (widget.api == null) return;
    await restoreBackupFromPicker(
      context,
      api: widget.api!,
      getDataDir: widget.getDataDir,
      onRestored: widget.onRestored,
      locale: widget.locale,
    );
  }
}

/// Memilih file ZIP cadangan dari perangkat dan memulihkan isi database + lampiran.
/// Mengembalikan `true` hanya jika pemulihan berhasil dijalankan.
Future<bool> restoreBackupFromPicker(
  BuildContext context, {
  required CoreApi api,
  required Future<String> Function() getDataDir,
  required Future<void> Function() onRestored,
  String locale = 'id',
}) async {
  final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['zip']);
  final path = picked?.files.single.path;
  if (path == null) return false;
  try {
    final b64 = base64Encode(await File(path).readAsBytes());
    final dir = await getDataDir();
    api.data('backup.import', {'base64': b64, 'attachments_dir': dir});
    await onRestored();
    if (context.mounted) {
      showVeraSnack(context, locale == 'en' ? 'Backup restored successfully.' : 'Data berhasil dipulihkan.');
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      showVeraSnack(context, locale == 'en' ? 'Failed to restore: $e' : 'Gagal memulihkan: $e');
    }
    return false;
  }
}
