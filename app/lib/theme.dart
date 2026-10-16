import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Palet desain VERA — identitas visual Teal & Slate modern (dimodifikasi dari base app).
class VeraColors {
  // Brand utama: Racing Teal + Mint Accent
  static const primary = Color(0xFF0D9488);
  static const primaryDark = Color(0xFF0F766E);
  static const accent = Color(0xFF14B8A6);
  static const primarySoft = Color(0xFFE6F7F5);
  static const primarySoftDark = Color(0xFF12363B);

  // Dark action / CTA
  static const slateDark = Color(0xFF0F172A);
  static const slateMuted = Color(0xFF1E293B);

  // Light surfaces
  static const bgLight = Color(0xFFF2F6F7);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const borderLight = Color(0xFFE2ECEE);
  static const textPrimaryLight = Color(0xFF0F172A);
  static const textSecondaryLight = Color(0xFF64748B);

  // Dark surfaces
  static const bgDark = Color(0xFF0B1116);
  static const surfaceDark = Color(0xFF131C24);
  static const surfaceElevatedDark = Color(0xFF1A2632);
  static const borderDark = Color(0xFF233240);
  static const textPrimaryDark = Color(0xFFF1F5F9);
  static const textSecondaryDark = Color(0xFF94A3B8);

  // Semantik
  static const warning = Color(0xFFF59E0B);
  static const warningSoft = Color(0xFFFEF3C7);
  static const warningSoftDark = Color(0xFF3B2B10);
  static const success = Color(0xFF10B981);
  static const successSoft = Color(0xFFD1FAE5);
  static const successSoftDark = Color(0xFF0D3326);
  static const danger = Color(0xFFEF4444);
  static const dangerSoft = Color(0xFFFEE2E2);
  static const dangerSoftDark = Color(0xFF3C1618);
  static const info = Color(0xFF0284C7);
  static const infoSoft = Color(0xFFE0F2FE);

  // Warna kategori / modul
  static const catGarage = Color(0xFF0D9488);
  static const catService = Color(0xFF6366F1);
  static const catReminder = Color(0xFFF59E0B);
  static const catFuel = Color(0xFF10B981);
  static const catOdometer = Color(0xFF0284C7);
  static const catTax = Color(0xFFEF4444);
  static const catExpense = Color(0xFFEC4899);
  static const catDocument = Color(0xFF8B5CF6);
}

/// Gaya status bar & navigation bar Android/iOS sesuai tema aktif.
SystemUiOverlayStyle veraSystemOverlayStyle(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: isDark ? VeraColors.bgDark : VeraColors.bgLight,
    systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
  );
}

class VeraTheme {
  static ThemeData build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? VeraColors.bgDark : VeraColors.bgLight;
    final surface = isDark ? VeraColors.surfaceDark : VeraColors.surfaceLight;
    final fg = isDark ? VeraColors.textPrimaryDark : VeraColors.textPrimaryLight;
    final border = isDark ? VeraColors.borderDark : VeraColors.borderLight;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'Sora',
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: VeraColors.primary,
        brightness: brightness,
        primary: VeraColors.primary,
        secondary: VeraColors.accent,
        surface: surface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: fg,
        systemOverlayStyle: veraSystemOverlayStyle(brightness),
        titleTextStyle: TextStyle(
          fontFamily: 'Sora',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: border, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: isDark ? VeraColors.primary : VeraColors.slateDark,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
          textStyle: const TextStyle(
            fontFamily: 'Sora',
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          side: BorderSide(color: border),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? VeraColors.surfaceElevatedDark : const Color(0xFFF8FAFB),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: VeraColors.primary, width: 1.6),
        ),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
    );
  }
}

/// Pengontrol tema: mendukung mode `system`, `light`, dan `dark`.
class ThemeController extends ChangeNotifier {
  bool dark = false;
  String mode = 'light'; // 'system' | 'light' | 'dark'

  ThemeMode get themeMode => switch (mode) {
    'dark' => ThemeMode.dark,
    'system' => ThemeMode.system,
    _ => dark ? ThemeMode.dark : ThemeMode.light,
  };

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    mode = p.getString('vera_theme_mode') ?? (p.getBool('vera_dark') == true ? 'dark' : 'light');
    dark = mode == 'dark';
    notifyListeners();
  }

  Future<void> setDark(bool value) async {
    dark = value;
    mode = value ? 'dark' : 'light';
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool('vera_dark', value);
    await p.setString('vera_theme_mode', mode);
  }

  Future<void> setMode(String newMode) async {
    mode = newMode;
    dark = newMode == 'dark';
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('vera_theme_mode', newMode);
    await p.setBool('vera_dark', dark);
  }
}

/// Preferensi aplikasi lengkap yang disimpan lokal di SharedPreferences.
class AppPrefsController extends ChangeNotifier {
  String userName = 'Pengendara';
  String currency = 'IDR'; // 'IDR' | 'USD'
  String distanceUnit = 'km'; // 'km' | 'mi'
  int leadDays = 7; // 3 | 7 | 14 | 30
  int notifHour = 8;
  int notifMinute = 0;
  bool chatSound = true;
  bool onboardingSeen = false;
  int? primaryVehicleId;

  // Data tambahan per kendaraan/pengguna (QR Subsidi, bengkel, kategori, fuel types)
  Map<int, String> qrSubsidiByVehicle = {};
  Map<int, Map<String, String>> vehicleMeta = {};
  List<Map<String, String>> workshops = [];
  List<String> hiddenFuelTypes = [];
  List<Map<String, String>> customFuelTypes = [];
  Map<String, Map<String, int>> categoryIntervals = {};
  List<Map<String, dynamic>> customCategories = [];

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    userName = p.getString('vera_user_name') ?? 'Pengendara';
    currency = p.getString('vera_currency') ?? 'IDR';
    distanceUnit = p.getString('vera_distance_unit') ?? 'km';
    leadDays = p.getInt('vera_lead_days') ?? 7;
    notifHour = p.getInt('vera_notif_hour') ?? 8;
    notifMinute = p.getInt('vera_notif_minute') ?? 0;
    chatSound = p.getBool('vera_chat_sound') ?? true;
    onboardingSeen = p.getBool('vera_onboarding_seen') ?? false;
    primaryVehicleId = p.getInt('vera_primary_vehicle_id');
    hiddenFuelTypes = p.getStringList('vera_hidden_fuels') ?? [];

    final qrRaw = p.getString('vera_qr_subsidi');
    if (qrRaw != null) {
      final decoded = jsonDecode(qrRaw) as Map<String, dynamic>;
      qrSubsidiByVehicle = {
        for (final e in decoded.entries)
          if (int.tryParse(e.key) != null) int.parse(e.key): '${e.value}',
      };
    }
    final metaRaw = p.getString('vera_vehicle_meta');
    if (metaRaw != null) {
      final decoded = jsonDecode(metaRaw) as Map<String, dynamic>;
      vehicleMeta = {
        for (final e in decoded.entries)
          if (int.tryParse(e.key) != null)
            int.parse(e.key): Map<String, String>.from(e.value as Map),
      };
    }
    final wsRaw = p.getString('vera_workshops');
    if (wsRaw != null) {
      workshops = (jsonDecode(wsRaw) as List)
          .map((e) => Map<String, String>.from(e as Map))
          .toList();
    }
    final cfRaw = p.getString('vera_custom_fuels');
    if (cfRaw != null) {
      customFuelTypes = (jsonDecode(cfRaw) as List)
          .map((e) => Map<String, String>.from(e as Map))
          .toList();
    }
    final ciRaw = p.getString('vera_cat_intervals');
    if (ciRaw != null) {
      final decoded = jsonDecode(ciRaw) as Map<String, dynamic>;
      categoryIntervals = {
        for (final e in decoded.entries)
          e.key: Map<String, int>.from(e.value as Map),
      };
    }
    final ccRaw = p.getString('vera_custom_cats');
    if (ccRaw != null) {
      customCategories = (jsonDecode(ccRaw) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
    notifyListeners();
  }

  Future<void> setUserName(String v) async {
    userName = v.trim().isEmpty ? 'Pengendara' : v.trim();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('vera_user_name', userName);
  }

  Future<void> setCurrency(String v) async {
    currency = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('vera_currency', v);
  }

  Future<void> setDistanceUnit(String v) async {
    distanceUnit = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('vera_distance_unit', v);
  }

  Future<void> setLeadDays(int v) async {
    leadDays = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt('vera_lead_days', v);
  }

  Future<void> setNotifTime(int h, int m) async {
    notifHour = h;
    notifMinute = m;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt('vera_notif_hour', h);
    await p.setInt('vera_notif_minute', m);
  }

  Future<void> setChatSound(bool v) async {
    chatSound = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool('vera_chat_sound', v);
  }

  Future<void> markOnboardingSeen() async {
    onboardingSeen = true;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool('vera_onboarding_seen', true);
  }

  Future<void> setPrimaryVehicle(int? id) async {
    primaryVehicleId = id;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    if (id == null) {
      await p.remove('vera_primary_vehicle_id');
    } else {
      await p.setInt('vera_primary_vehicle_id', id);
    }
  }

  Future<void> setQrSubsidi(int vehicleId, String? qrData) async {
    if (qrData == null || qrData.isEmpty) {
      qrSubsidiByVehicle.remove(vehicleId);
    } else {
      qrSubsidiByVehicle[vehicleId] = qrData;
    }
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(
      'vera_qr_subsidi',
      jsonEncode({for (final e in qrSubsidiByVehicle.entries) '${e.key}': e.value}),
    );
  }

  Future<void> setVehicleMeta(int vehicleId, Map<String, String> meta) async {
    vehicleMeta[vehicleId] = meta;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(
      'vera_vehicle_meta',
      jsonEncode({for (final e in vehicleMeta.entries) '${e.key}': e.value}),
    );
  }

  Future<void> addWorkshop(String name, {String address = '', String phone = ''}) async {
    workshops.add({'name': name, 'address': address, 'phone': phone});
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('vera_workshops', jsonEncode(workshops));
  }

  Future<void> removeWorkshop(int index) async {
    if (index >= 0 && index < workshops.length) {
      workshops.removeAt(index);
      notifyListeners();
      final p = await SharedPreferences.getInstance();
      await p.setString('vera_workshops', jsonEncode(workshops));
    }
  }

  Future<void> toggleFuelVisibility(String name) async {
    if (hiddenFuelTypes.contains(name)) {
      hiddenFuelTypes.remove(name);
    } else {
      hiddenFuelTypes.add(name);
    }
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setStringList('vera_hidden_fuels', hiddenFuelTypes);
  }

  Future<void> addCustomFuel(String name, String category) async {
    customFuelTypes.add({'name': name, 'category': category});
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('vera_custom_fuels', jsonEncode(customFuelTypes));
  }

  Future<void> setCategoryInterval(String cat, int km, int months) async {
    categoryIntervals[cat] = {'km': km, 'months': months};
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('vera_cat_intervals', jsonEncode(categoryIntervals));
  }

  Future<void> addCustomCategory(String vehicleType, String name, int km, int months) async {
    customCategories.add({
      'vehicle_type': vehicleType,
      'name': name,
      'km': km,
      'months': months,
    });
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('vera_custom_cats', jsonEncode(customCategories));
  }
}
