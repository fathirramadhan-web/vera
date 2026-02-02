import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bahasa UI (spec §2: default ID, EN tersedia). Terjemahan kunci inti;
/// string yang belum diterjemahkan otomatis tetap tampil dalam bahasa Indonesia.
class LocaleStore {
  static const _key = 'app_locale';
  static const _table = {
    'en': {
      'Beranda': 'Home',
      'Riwayat': 'History',
      'Pengaturan': 'Settings',
      'Kendaraan': 'Vehicles',
      'Pindai': 'Scan',
      'Insight': 'Insight',
      'Tanya Motto': 'Ask Motto',
      'Simpan': 'Save',
      'Batal': 'Cancel',
      'Hapus': 'Delete',
      'Edit': 'Edit',
      'Lihat': 'View',
      'Tutup': 'Close',
      'Lanjut': 'Continue',
      'Lewati': 'Skip',
      'Pulihkan': 'Restore',
      'Pengingat': 'Reminders',
      'Ekspor CSV': 'Export CSV',
      'Cadangkan data': 'Back up data',
      'Pulihkan data': 'Restore data',
      'Hapus semua data': 'Delete all data',
      'Tema gelap': 'Dark theme',
      'Tentang & lisensi': 'About & licenses',
      'Bantuan & privasi': 'Help & privacy',
      'Langganan': 'Subscription',
      'Tambah kendaraan': 'Add vehicle',
      'Pilih kendaraan': 'Select vehicle',
      'Mobil': 'Car',
      'Motor': 'Motorcycle',
      'Semua kendaraan': 'All vehicles',
      'Masuk dengan Google': 'Sign in with Google',
      'Tidak bisa dibatalkan': 'Cannot be undone',
      'Selamat datang di VERA': 'Welcome to VERA',
      'Tidak ada catatan untuk filter ini.': 'No records match this filter.',
      'Semua catatan kendaraanmu': 'All your vehicle records',
      'Ulangi': 'Retake',
      'Simpan perubahan': 'Save changes',
      'Pakai isian ini': 'Use these fields',
      'Hapus catatan?': 'Delete this record?',
      'Catatan diperbarui': 'Record updated',
      'Catatan dihapus': 'Record deleted',
      'Arahkan kamera ke QR atau foto struk.': 'Point the camera at a QR code or receipt photo.',
      'Ambil foto struk': 'Take receipt photo',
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
