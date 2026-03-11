import 'dart:convert';
import 'package:flutter/services.dart';

class BrandEntry {
  final String name;
  final List<String> current;
  final List<String> legacy;
  const BrandEntry({
    required this.name,
    this.current = const [],
    this.legacy = const [],
  });
}

/// Katalog merek & model kendaraan Indonesia (47 merek mobil, 34 merek motor).
/// Memuat data lengkap dari `assets/data/vehicle_catalog.json` saat runtime.
class BrandCatalog {
  /// 47 merek mobil.
  static const cars = <String>[
    'Aion', 'Audi', 'Bimantara', 'BMW', 'BYD', 'Chery', 'Chevrolet', 'Citroen',
    'Daewoo', 'Daihatsu', 'Datsun', 'DFSK', 'Esemka', 'Ford', 'Geely', 'GWM',
    'Hino', 'Honda', 'Hyundai', 'Isuzu', 'Jaecoo', 'Jeep', 'Kia', 'Land Rover',
    'Lexus', 'Mazda', 'Mercedes-Benz', 'MG', 'Mini', 'Mitsubishi',
    'Mitsubishi Fuso', 'Neta', 'Nissan', 'Opel', 'Peugeot', 'Porsche', 'Proton',
    'Renault', 'Subaru', 'Suzuki', 'Tesla', 'Timor', 'Toyota', 'VinFast',
    'Volkswagen', 'Volvo', 'Wuling',
  ];

  /// 34 merek motor.
  static const motorcycles = <String>[
    'Alva', 'Aprilia', 'Bajaj', 'Benelli', 'BMW Motorrad', 'CFMoto', 'Ducati',
    'Gesits', 'Harley-Davidson', 'Honda', 'Kaisar', 'Kanzen', 'Kawasaki', 'KTM',
    'Kymco', 'Lambretta', 'Minerva', 'Moto Guzzi', 'Piaggio', 'Polytron',
    'Royal Enfield', 'Scomadi', 'Selis', 'Smoot', 'Suzuki', 'SYM', 'Triumph',
    'TVS', 'United', 'Vespa', 'Viar', 'Volta', 'Yadea', 'Yamaha',
  ];

  static Map<String, List<BrandEntry>>? _loaded;

  static Future<void> ensureLoaded() async {
    if (_loaded != null) return;
    try {
      final raw = await rootBundle.loadString('assets/data/vehicle_catalog.json');
      final json = jsonDecode(raw) as Map<String, dynamic>;
      _loaded = {
        'car': _parseList(json['cars'] as List<dynamic>? ?? const []),
        'motorcycle': _parseList(json['motorcycles'] as List<dynamic>? ?? const []),
      };
    } catch (_) {
      _loaded = {'car': const [], 'motorcycle': const []};
    }
  }

  static List<BrandEntry> _parseList(List<dynamic> list) => list.map((item) {
        final m = item as Map<String, dynamic>;
        return BrandEntry(
          name: '${m['name']}',
          current: ((m['current'] as List<dynamic>?) ?? const []).map((e) => '$e').toList(),
          legacy: ((m['legacy'] as List<dynamic>?) ?? const []).map((e) => '$e').toList(),
        );
      }).toList();

  static List<String> forType(String type) {
    final loaded = _loaded?[type];
    if (loaded != null && loaded.isNotEmpty) {
      return loaded.map((b) => b.name).toList();
    }
    return type == 'motorcycle' ? motorcycles : cars;
  }

  static List<String> search(String type, String query) {
    final all = forType(type);
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all.where((b) => b.toLowerCase().contains(q)).toList();
  }

  static BrandEntry? modelsFor(String type, String brand) {
    final loaded = _loaded?[type];
    if (loaded == null) return null;
    for (final b in loaded) {
      if (b.name.toLowerCase() == brand.trim().toLowerCase()) return b;
    }
    return null;
  }
}
