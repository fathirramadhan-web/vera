import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bahasa UI (spec §2: default ID, EN tersedia). Terjemahan kunci inti;
/// string yang belum diterjemahkan otomatis tetap tampil dalam bahasa Indonesia.
class LocaleStore {
  static const _key = 'app_locale';
  static const _table = {
    'id': {
      'Beranda': 'Beranda',
      'Riwayat': 'Riwayat',
      'Pengaturan': 'Pengaturan',
      'Kendaraan': 'Kendaraan',
      'Pindai': 'Pindai',
      'Insight': 'Insight',
      'Tanya Motto': 'Tanya Motto',
    },
    'en': {
      'Beranda': 'Home',
      'Riwayat': 'History',
      'Pengaturan': 'Settings',
      'Kendaraan': 'Vehicles',
      'Pindai': 'Scan',
      'Insight': 'Insight',
      'Tanya Motto': 'Ask Motto',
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

String tr(String idText, String locale) =>
    LocaleStore._table[normalizeLocale(locale)]?[idText] ?? idText;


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
