import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vera/core_api.dart';
import 'package:vera/fuel_pages.dart';
import 'package:vera/locale_store.dart';
import 'package:vera/theme.dart';

class _FakeFuelApi implements CoreApi {
  final List<Map<String, dynamic>> history;
  final double? eff;
  final Map<String, dynamic>? est;

  _FakeFuelApi(this.history, {this.eff, this.est});

  @override
  Map<String, dynamic> call(String method, [Map<String, dynamic>? args]) =>
      {'ok': true, 'data': data(method, args)};

  @override
  dynamic data(String method, [Map<String, dynamic>? args]) {
    switch (method) {
      case 'history.list':
        return history.map((e) => Map<String, dynamic>.from(e)).toList();
      case 'insight.efficiency':
        return eff;
      case 'insight.estimate':
        return est ?? {'remaining_range_km': null, 'days_to_next_fill': null};
      case 'entry.get':
        final id = (args!['id'] as num).toInt();
        final row = history.firstWhere((e) => e['id'] == id);
        return {
          'id': id,
          'date': row['date'],
          'odometer': row['odometer'],
          'liters': row['liters'] ?? 4.0,
          'price_per_liter': 10000.0,
          'total_cost': row['amount'],
          'station': 'Pertamina',
          'notes': 'Pertamax',
        };
      default:
        return null;
    }
  }

  @override
  void dispose() {}
}

void main() {
  test('parseFuelNumber mendukung titik ribuan dan desimal koma', () {
    expect(parseFuelNumber('5.200'), 5200.0);
    expect(parseFuelNumber('4,5'), 4.5);
    expect(parseFuelNumber(''), isNull);
  });

  test('buildFuelPredictionSubtitle hitung teks prediksi sesuai jumlah isi', () {
    expect(buildFuelPredictionSubtitle(1), contains('Catat 2 pengisian lagi'));
    expect(
      buildFuelPredictionSubtitle(3, daysToNextFill: 4.0, remainingRangeKm: 160, efficiencyKmPerL: 40.0),
      contains('4 hari lagi'),
    );
    expect(
      buildFuelPredictionSubtitle(3, efficiencyKmPerL: 40.0),
      contains('40.0 km/L'),
    );
  });

  testWidgets('FuelHistoryPage tampilkan liter, prediksi, detail, dan tetap tampilkan selector saat kosong', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = AppPrefsController();
    await prefs.load();
    final locale = LocaleController();

    final api = _FakeFuelApi(
      [
        {'id': 1, 'kind': 'fuel', 'vehicle_id': 2, 'date': '2026-12-07', 'odometer': 5520.0, 'amount': 40000.0, 'liters': 4.0},
        {'id': 2, 'kind': 'fuel', 'vehicle_id': 2, 'date': '2026-12-07', 'odometer': 5360.0, 'amount': 40000.0, 'liters': 4.0},
        {'id': 3, 'kind': 'fuel', 'vehicle_id': 2, 'date': '2026-12-07', 'odometer': 5200.0, 'amount': 40000.0, 'liters': 4.0},
      ],
      eff: 40.0,
      est: {'remaining_range_km': 160.0, 'days_to_next_fill': 3.0},
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: VeraTheme.build(Brightness.light),
        home: FuelHistoryPage(
          api: api,
          vehicles: const [
            {'id': 1, 'brand': 'Toyota', 'model': 'Avanza', 'nickname': 'Avanza', 'vehicle_type': 'car', 'current_odometer': 10000},
            {'id': 2, 'brand': 'Honda', 'model': 'Vario 125', 'nickname': 'Vario 125', 'vehicle_type': 'motorcycle', 'current_odometer': 5520},
          ],
          history: api.history,
          prefs: prefs,
          locale: locale,
          initialVehicleId: 2,
          onChanged: () async {},
        ),
      ),
    );

    expect(find.textContaining('3 hari lagi'), findsOneWidget);
    expect(find.textContaining('4,00 L'), findsAtLeastNWidgets(2));

    // Tap first row -> opens detail bottom sheet
    await tester.tap(find.text('Isi BBM').first);
    await tester.pumpAndSettle();
    expect(find.text('Pertamax'), findsOneWidget);
    expect(find.text('Pertamina'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    // Switch vehicle selector to Avanza (0 fills) -> selector remains accessible
    await tester.tap(find.text('Ganti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toyota Avanza'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada pengisian BBM untuk kendaraan ini.'), findsOneWidget);
    expect(find.text('Ganti'), findsOneWidget);
  });

  testWidgets('FuelEntryWizardPage step 2 pakai mata uang & step 3 urai 5.200 jadi 5.200 km', (tester) async {
    SharedPreferences.setMockInitialValues({'vera_currency': 'USD'});
    final prefs = AppPrefsController();
    await prefs.load();

    final api = _FakeFuelApi([]);
    await tester.pumpWidget(
      MaterialApp(
        theme: VeraTheme.build(Brightness.light),
        home: FuelEntryWizardPage(
          api: api,
          vehicles: const [
            {'id': 1, 'brand': 'Toyota', 'model': 'Avanza', 'nickname': 'Avanza', 'vehicle_type': 'car', 'current_odometer': 5000},
          ],
          initialVehicleId: 1,
          prefs: prefs,
          locale: LocaleController(),
        ),
      ),
    );

    await tester.tap(find.text('Pertamax'));
    await tester.pumpAndSettle();
    expect(find.text('Total bayar *'), findsOneWidget);
    expect(find.text('Harga per liter'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '20');
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '5.200');
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(find.textContaining('5.200 km'), findsOneWidget);
    expect(find.textContaining('5 km'), findsNothing);
  });
}
