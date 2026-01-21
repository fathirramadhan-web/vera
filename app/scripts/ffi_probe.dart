import 'dart:io';
import 'package:vera/core_api.dart';

/// Probe end-to-end FFI Dart → C ABI → Rust → SQLite.
/// Dijalankan: `dart run scripts/ffi_probe.dart`
void main() {
  final path = '${Directory.systemTemp.path}/vera-ffi-probe.db';
  final file = File(path);
  if (file.existsSync()) file.deleteSync();

  final api = CoreApi(path);
  try {
    final vehicle = api.data('vehicle.add', {
      'vehicle_type': 'car', 'brand': 'Toyota', 'model': 'Avanza', 'year': 2022,
      'plate': 'B 123 ABC', 'nickname': null, 'initial_odometer': 1000.0,
    }) as Map<String, dynamic>;
    assert(vehicle['id'] > 0, 'vehicle.add failed: $vehicle');

    api.data('fuel.add', {
      'vehicle_id': vehicle['id'], 'date': '2026-01-17', 'odometer': 1100.0,
      'fuel_type_id': null, 'liters': 10.0, 'price_per_liter': 12000.0,
      'station': 'SPBU', 'notes': null,
    });
    api.data('fuel.add', {
      'vehicle_id': vehicle['id'], 'date': '2026-01-20', 'odometer': 1200.0,
      'fuel_type_id': null, 'liters': 8.0, 'price_per_liter': 12000.0,
      'station': 'SPBU', 'notes': null,
    });

    api.data('odometer.add', {
      'vehicle_id': vehicle['id'], 'date': '2026-01-01', 'odometer': 1000.0, 'notes': null,
    });
    api.data('odometer.add', {
      'vehicle_id': vehicle['id'], 'date': '2026-01-17', 'odometer': 1100.0, 'notes': null,
    });

    final history = api.data('history.list') as List;
    assert(history.length >= 2, 'history.list: $history');
    // ignore: avoid_print
    print('history kinds: ${history.map((e) => e['kind']).toList()}');

    final insight = api.data('insight.summary', {
      'vehicle_id': vehicle['id'], 'from': '2026-01-01', 'to': '2026-01-31',
    }) as Map<String, dynamic>;
    assert(insight['total_cost'] == 216000.0, 'insight: $insight');
    assert((insight['distance_km'] as num) > 0, 'distance: $insight');
    assert((insight['avg_km_per_liter'] as num) > 0, 'efficiency: $insight');
    // ignore: avoid_print
    print('FFI end-to-end OK: vehicle → fuel → history → insight');
    // ignore: avoid_print
    print('insight: $insight');
  } finally {
    api.dispose();
  }
}
