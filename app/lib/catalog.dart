/// Katalog merek kendaraan Indonesia untuk pemilihan saat menambah kendaraan.
/// Dipakai onboarding dan form kendaraan; pencarian lokal, tanpa jaringan.
class BrandCatalog {
  /// 47 merek mobil.
  static const cars = <String>[
    'Audi', 'BAIC', 'Bentley', 'BMW', 'BYD', 'Chery', 'Chevrolet', 'Citroen',
    'Daihatsu', 'Datsun', 'DFSK', 'Ferrari', 'Fiat', 'Ford', 'Geely', 'GMC',
    'Haval', 'Honda', 'Hyundai', 'Isuzu', 'Jaguar', 'Jeep', 'Kia', 'Land Rover',
    'Lexus', 'Mazda', 'Mercedes-Benz', 'MG', 'Mini', 'Mitsubishi', 'Nissan',
    'Opel', 'Peugeot', 'Porsche', 'Renault', 'Saab', 'Seat', 'Skoda', 'Smart',
    'SsangYong', 'Subaru', 'Suzuki', 'Tesla', 'Toyota', 'Volkswagen', 'Volvo',
    'Wuling',
  ];

  /// 34 merek motor.
  static const motorcycles = <String>[
    'Aprilia', 'Benelli', 'BMW Motorrad', 'Ducati', 'Gesits', 'Harley-Davidson',
    'Honda', 'Husqvarna', 'Kawasaki', 'KTM', 'Kymco', 'Lifan', 'Minerva',
    'Moto Guzzi', 'Niu', 'Piaggio', 'Royal Enfield', 'Suzuki', 'SYM', 'TVS',
    'United', 'Vespa', 'Viar', 'Yadea', 'Yamaha', 'Zero', 'Alva', 'Astra Honda',
    'Binter', 'Can-Am', 'CFMoto', 'Dayang', 'Eliga', 'Smoot',
  ];

  static List<String> forType(String type) => type == 'motorcycle' ? motorcycles : cars;

  static List<String> search(String type, String query) {
    final all = forType(type);
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all.where((b) => b.toLowerCase().contains(q)).toList();
  }
}
