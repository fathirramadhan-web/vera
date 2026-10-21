import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vera/core_api.dart';
import 'package:vera/feature_pages.dart';
import 'package:vera/theme.dart';

class _FakeFeatureApi implements CoreApi {
  final List<Map<String, dynamic>> vehicles;
  final List<Map<String, dynamic>> history;

  _FakeFeatureApi(this.vehicles, this.history);

  @override
  Map<String, dynamic> call(String method, [Map<String, dynamic>? args]) =>
      {'ok': true, 'data': data(method, args)};

  @override
  dynamic data(String method, [Map<String, dynamic>? args]) {
    if (method == 'vehicle.list') return vehicles;
    if (method == 'history.list') return history;
    if (method == 'odometer.add') {
      final odo = (args!['odometer'] as num).toDouble();
      final vid = args['vehicle_id'] as int;
      history.insert(0, {'id': 99, 'kind': 'odometer', 'vehicle_id': vid, 'date': args['date'], 'odometer': odo});
      vehicles.firstWhere((v) => v['id'] == vid)['current_odometer'] = odo;
      return 99;
    }
    if (method == 'entry.remove') {
      history.removeWhere((h) => h['kind'] == args!['kind'] && h['id'] == args['id']);
      return null;
    }
    return null;
  }

  @override
  void dispose() {}
}

void main() {
  test('sortOdometerEventsDesc dan computeOdometerDelta tangani entri hari yang sama dan multi kendaraan', () {
    final events = [
      {'id': 3, 'kind': 'fuel', 'vehicle_id': 2, 'date': '2026-12-07', 'odometer': 5520.0},
      {'id': 1, 'kind': 'maintenance', 'vehicle_id': 2, 'date': '2026-12-07', 'odometer': 5580.0},
      {'id': 2, 'kind': 'fuel', 'vehicle_id': 2, 'date': '2026-12-07', 'odometer': 5200.0},
      {'id': 4, 'kind': 'fuel', 'vehicle_id': 1, 'date': '2026-12-07', 'odometer': 10000.0},
      {'id': 5, 'kind': 'odometer', 'vehicle_id': 1, 'date': '2026-12-07', 'odometer': 10200.0},
    ];
    final sorted = sortOdometerEventsDesc(events);
    expect(sorted.first['odometer'], 10200.0);
    // Vehicle 1: 200 km, Vehicle 2: 380 km -> total delta 580 km (not 10200 - 5200)
    expect(computeOdometerDelta(events), 580.0);

    final monthly = computeMonthlyOdometerDistance(events, DateTime(2026, 12, 7));
    expect(monthly.last.$2, 580.0);
  });

  test('computeMonthlyOdometerDistance lacak jarak per bulan berbeda', () {
    final events = [
      {'id': 1, 'vehicle_id': 1, 'date': '2026-11-10', 'odometer': 1000.0},
      {'id': 2, 'vehicle_id': 1, 'date': '2026-11-28', 'odometer': 1300.0},
      {'id': 3, 'vehicle_id': 1, 'date': '2026-12-07', 'odometer': 1550.0},
    ];
    final monthly = computeMonthlyOdometerDistance(events, DateTime(2026, 12, 7));
    expect(monthly[4], ('Nov', 300.0));
    expect(monthly[5], ('Des', 250.0));
  });

  testWidgets('OdometerPage tampilkan odometer tertinggi dan simpan catatan baru', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = AppPrefsController();
    await prefs.load();

    final api = _FakeFeatureApi(
      [
        {'id': 2, 'brand': 'Honda', 'model': 'Vario 125', 'nickname': 'Vario 125', 'vehicle_type': 'motorcycle', 'current_odometer': 5580.0},
      ],
      [
        {'id': 3, 'kind': 'fuel', 'vehicle_id': 2, 'date': '2026-12-07', 'odometer': 5520.0},
        {'id': 1, 'kind': 'maintenance', 'vehicle_id': 2, 'date': '2026-12-07', 'odometer': 5580.0},
        {'id': 2, 'kind': 'fuel', 'vehicle_id': 2, 'date': '2026-12-07', 'odometer': 5200.0},
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: VeraTheme.build(Brightness.light),
        home: OdometerPage(
          api: api,
          vehicles: api.vehicles,
          history: api.history,
          prefs: prefs,
          initialVehicleId: 2,
          onChanged: () async {},
        ),
      ),
    );

    expect(find.textContaining('5.580 km'), findsWidgets);
    expect(find.textContaining('+380 km'), findsOneWidget);

    await tester.tap(find.text('Catat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '5.620');
    await tester.tap(find.text('Simpan odometer'));
    await tester.pumpAndSettle();

    expect(find.textContaining('5.620 km'), findsWidgets);
    expect(find.textContaining('+420 km'), findsOneWidget);
  });

  testWidgets('TaxPage mendukung ganti kendaraan tanpa kehilangan strip pemilih', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = AppPrefsController();
    await prefs.load();

    final api = _FakeFeatureApi(
      [
        {'id': 1, 'brand': 'Toyota', 'model': 'Avanza', 'nickname': 'Avanza', 'vehicle_type': 'car'},
        {'id': 2, 'brand': 'Honda', 'model': 'Vario 125', 'nickname': 'Vario 125', 'vehicle_type': 'motorcycle'},
      ],
      [
        {'id': 7, 'kind': 'tax', 'vehicle_id': 2, 'date': '2026-12-07', 'amount': 250000.0, 'title': 'tahunan'},
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: VeraTheme.build(Brightness.light),
        home: TaxPage(
          api: api,
          vehicles: api.vehicles,
          history: api.history,
          prefs: prefs,
          initialVehicleId: 2,
          onChanged: () async {},
        ),
      ),
    );

    expect(find.text('Pajak Tahunan'), findsOneWidget);
    await tester.tap(find.text('Ganti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toyota Avanza'));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada pembayaran pajak untuk kendaraan ini.'), findsOneWidget);
    expect(find.text('Ganti'), findsOneWidget);
  });
}
