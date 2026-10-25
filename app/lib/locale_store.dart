import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bahasa UI (spec §2: default ID, EN tersedia).
/// String tanpa terjemahan otomatis kembali ke teks bahasa Indonesia.
class LocaleStore {
  static const _key = 'app_locale';
  static const _table = {
    'en': {
      // Navigasi & Tab
      'Beranda': 'Home',
      'Riwayat': 'History',
      'Pengaturan': 'Settings',
      'Kendaraan': 'Vehicles',
      'Pindai': 'Scan',
      'Insight': 'Insight',
      'Tanya Motto': 'Ask Motto',
      'Semua': 'All',

      // Aksi umum
      'Simpan': 'Save',
      'Batal': 'Cancel',
      'Hapus': 'Delete',
      'Edit': 'Edit',
      'Lihat': 'View',
      'Tutup': 'Close',
      'Lanjut': 'Continue',
      'Lewati': 'Skip',
      'Kembali': 'Back',
      'Pulihkan': 'Restore',
      'Ulangi': 'Retake',
      'Simpan perubahan': 'Save changes',
      'Pakai isian ini': 'Use these fields',
      'Mengerti': 'Got it',
      'Tambah': 'Add',
      'Ganti': 'Switch',
      'Reset': 'Reset',

      // Beranda
      'Halo': 'Hello',
      'Belum ada kendaraan': 'No vehicles yet',
      'Tambahkan kendaraan pertamamu untuk mulai mencatat.': 'Add your first vehicle to start logging.',
      'Tambah Kendaraan': 'Add Vehicle',
      'Tambah kendaraan': 'Add vehicle',
      'Pilih kendaraan': 'Select vehicle',
      'Semua kendaraan': 'All vehicles',
      'Garasi': 'Garage',
      'Perawatan': 'Maintenance',
      'Reminder': 'Reminders',
      'Pengingat': 'Reminders',
      'BBM': 'Fuel',
      'Odometer': 'Odometer',
      'Perpajakan': 'Taxes',
      'Pajak': 'Tax',
      'Pengeluaran': 'Expenses',
      'Dokumen': 'Documents',
      'Lainnya': 'Others',
      'Isi BBM': 'Add Fuel',
      'Catat servis': 'Log Service',
      'Catat': 'Log',
      'Belum ada jadwal': 'No schedule yet',
      'Aman': 'All good',
      'Perlu tindakan': 'Action needed',
      'Lihat jadwal': 'View schedule',
      'Ada yang mau\nditanyain?': 'Got any\nquestions?',
      'Motto jawab dari catatan kendaraanmu.': 'Motto answers from your vehicle records.',
      'Aktivitas terbaru': 'Recent activity',
      'Lihat semua': 'See all',
      'Mobil': 'Car',
      'Motor': 'Motorcycle',
      'Pengeluaran bulan ini': 'This month expenses',
      'Mau dibantu nyatet apa hari ini': 'What can I help you log today',

      // Riwayat
      'Semua catatan kendaraanmu': 'All your vehicle records',
      'Tidak ada catatan untuk filter ini.': 'No records match this filter.',
      'Filter riwayat': 'Filter history',
      'Jenis catatan': 'Record type',
      'Rentang waktu': 'Time range',
      'Per bulan': 'Monthly',
      'Rentang khusus': 'Custom range',
      'Hapus catatan?': 'Delete this record?',
      'Catatan diperbarui': 'Record updated',
      'Catatan dihapus': 'Record deleted',
      'Semua catatan': 'All records',

      // Insight
      'Ringkasan biaya dan penggunaan': 'Cost & usage summary',
      'Minggu ini': 'This week',
      'Bulan ini': 'This month',
      'Tahun ini': 'This year',
      'Kustom': 'Custom',
      'Ringkasan': 'Summary',
      'Total Jarak': 'Total Distance',
      'Efisiensi BBM': 'Fuel Efficiency',
      'Total Pengeluaran': 'Total Expenses',
      'Tren Efisiensi BBM': 'Fuel Efficiency Trend',
      'Catat minimal 2 pengisian BBM untuk tren efisiensi.': 'Log at least 2 fuel fills to see efficiency trends.',
      'Terbaik': 'Best',
      'Perkiraan isi berikutnya': 'Next fill estimate',
      'Pengeluaran per bulan': 'Monthly expenses',
      'Per Kilometer': 'Per Kilometer',
      'Biaya tiap km': 'Cost per km',
      'Belum ada data Insight': 'No Insight data yet',
      'Tambahkan kendaraan dan catatan BBM/servis untuk melihat analisis.': 'Add a vehicle and fuel/service logs to see analytics.',
      'Belum ada catatan di periode ini': 'No records in this period',
      'Statistik muncul setelah ada catatan BBM, odometer, atau pengeluaran.': 'Statistics appear once you log fuel, odometer, or expenses.',

      // Pengaturan
      'Motto memanggilmu': 'Motto calls you',
      'Ubah nama': 'Edit name',
      'Ubah nama panggilan': 'Edit nickname',
      'Nama': 'Name',
      'Akun Google': 'Google Account',
      'Masuk dengan Google': 'Sign in with Google',
      'Masuk dengan Google (opsional)': 'Sign in with Google (optional)',
      'Masuk dengan Google (opsional). Catatan kendaraan tetap tersimpan lokal tanpa login.': 'Sign in with Google (optional). Vehicle records stay saved locally without signing in.',
      'Keluar akun': 'Sign out',
      'Pengaturan utama': 'General settings',
      'Tema': 'Theme',
      'Tema gelap': 'Dark theme',
      'Ikut sistem': 'System default',
      'Terang': 'Light',
      'Gelap': 'Dark',
      'Bahasa': 'Language',
      'Indonesia': 'Indonesian',
      'English': 'English',
      'Mata uang': 'Currency',
      'Rupiah (IDR)': 'Indonesian Rupiah (IDR)',
      'Dolar AS (USD)': 'US Dollar (USD)',
      'Satuan jarak': 'Distance unit',
      'Kilometer': 'Kilometers',
      'Mil (mi)': 'Miles (mi)',
      'Suara chat Motto': 'Motto chat sound',
      'Bunyi saat pesan dikirim dan diterima': 'Play sound when messages are sent & received',
      'Pemberitahuan': 'Notifications',
      'Ingatkan sebelum jatuh tempo': 'Remind before due date',
      'Jam notifikasi': 'Notification time',
      'Test notifikasi': 'Test notification',
      'Notifikasi percobaan dikirim.': 'Test notification sent.',
      'Data & catatan': 'Data & records',
      'Backup & Pulihkan': 'Backup & Restore',
      'Cadangkan data': 'Back up data',
      'Pulihkan data': 'Restore data',
      'Buat backup': 'Create backup',
      'Pulihkan backup': 'Restore backup',
      'Ekspor CSV': 'Export CSV',
      'Unduh riwayat sebagai CSV': 'Download history as CSV',
      'Ekspor log debug': 'Export debug log',
      'Tentang': 'About',
      'Tentang VERA': 'About VERA',
      'Tentang & lisensi': 'About & licenses',
      'Bantuan & privasi': 'Help & privacy',
      'Dukung pengembang': 'Support developer',
      'Apresiasi pengembangan aplikasi VERA': 'Support VERA app development',
      'Lanjutan': 'Advanced',
      'Hapus semua data': 'Delete all data',
      'Hapus semua data?': 'Delete all data?',
      'Hapus semua': 'Delete all',
      'Tidak bisa dibatalkan': 'Cannot be undone',
      'Selamat datang di VERA': 'Welcome to VERA',

      // Tanya Motto
      'Asisten lokal kendaraanmu.': 'Your local vehicle assistant.',
      'Teman nyatet kendaraanmu · Mode Lokal': 'Your vehicle logging buddy · Local Mode',
      'Mau ngobrol soal kendaraanmu?': 'Want to chat about your vehicle?',
      'Motto menjawab langsung dari catatan offline di perangkatmu beserta sitasi Riwayat (tanpa mengirim data ke server).': 'Motto answers directly from offline records on your device with History citations (no data sent to servers).',
      'Tanya atau ketik "catat bensin"...': 'Ask anything or type "log fuel"...',
      'Motto membaca database lokal secara offline. Periksa sumber sebelum mencatat.': 'Motto reads your local database offline. Always verify sources.',
      'Lihat sumber': 'View sources',
      'Bersihkan chat': 'Clear chat',

      // Pindai
      'Arahkan kamera ke QR atau foto struk.': 'Point the camera at a QR code or receipt photo.',
      'Ambil foto struk': 'Take receipt photo',
      'Hasil — periksa sebelum dipakai': 'Result — review before applying',
      'Gagal membaca struk': 'Failed to scan receipt',

      // Modul lain
      'Cari nama kendaraan': 'Search vehicle name',
      'Utama': 'Primary',
      'Detail Kendaraan': 'Vehicle Details',
      'Jadikan kendaraan utama': 'Set as primary vehicle',
      'Ditampilkan pertama saat membuka Beranda': 'Shown first when opening Home',
      'Kelola kendaraan': 'Manage vehicles',
      'Belum ada kendaraan.': 'No vehicles yet.',
      'Sedang dipilih': 'Currently selected',
      'Ganti panggilan': 'Edit nickname',
      'Ubah panggilan': 'Edit nickname',
      'Panggilan': 'Nickname',
      'Panggilan kendaraan': 'Vehicle nickname',
      'Nama kendaraan diperbarui': 'Vehicle name updated',
      'Hapus kendaraan': 'Delete vehicle',
      'Urutkan': 'Sort',
      'Tambahkan mobil atau motormu di sini.': 'Add your car or motorcycle here.',
      'Odometer saat ini': 'Current odometer',
      'Perbarui': 'Update',
      'Hapus QR': 'Delete QR',
      'Servis': 'Service',
      'Biaya': 'Expense',
      'Riwayat BBM': 'Fuel History',
      'Pajak kendaraan': 'Vehicle Taxes',
      'Catat pembayaran': 'Log Payment',
      'Catat pengeluaran': 'Log Expense',
      'Tambah dokumen': 'Add Document',
      'Tambah pengingat': 'Add reminder',
      'Judul pengingat': 'Reminder title',
      'Jenis': 'Type',
      'Jatuh tempo': 'Due date',
      'Belum ada pengingat': 'No reminders yet',
      'Pengingat perawatan & pajak akan muncul di sini secara otomatis.': 'Maintenance & tax reminders will appear here automatically.',
      'Perlu': 'Due',
      'Selesai': 'Done',
      'Aktif': 'Active',
      'Buka lagi': 'Reopen',
      'Tandai selesai': 'Mark as done',
      'Semua pengingat aman untuk saat ini. Belum ada yang perlu ditindaklanjuti.': 'All reminders are clear right now. Nothing urgent.',
    },
  };

  Future<String> load() async {
    final prefs = await SharedPreferences.getInstance();
    return normalizeLocale(prefs.getString(_key));
  }

  Future<void> save(String locale) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, normalizeLocale(locale));
  }
}

String normalizeLocale(String? raw) {
  if (raw == null) return 'id';
  final v = raw.toLowerCase().split('-').first;
  return (v == 'id' || v == 'en') ? v : 'id';
}

String tr(String idText, String locale) {
  if (normalizeLocale(locale) != 'en') return idText;
  return LocaleStore._table['en']?[idText] ?? idText;
}

class LocaleController extends ChangeNotifier {
  String locale = 'id';

  Future<void> load() async {
    locale = await LocaleStore().load();
    notifyListeners();
  }

  Future<void> setLocale(String value) async {
    locale = normalizeLocale(value);
    notifyListeners();
    await LocaleStore().save(locale);
  }
}
