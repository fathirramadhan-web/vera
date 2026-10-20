import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vera/core_api.dart';
import 'package:vera/history_page.dart';
import 'package:vera/locale_store.dart';
import 'package:vera/widgets/vera_widgets.dart';

class _FakeHistoryApi implements CoreApi {
  Map<String, dynamic> entry;
  Map<String, dynamic>? lastUpdateFields;

  _FakeHistoryApi(this.entry);

  @override
  Map<String, dynamic> call(String method, [Map<String, dynamic>? args]) =>
      {'ok': true, 'data': data(method, args)};

  @override
  dynamic data(String method, [Map<String, dynamic>? args]) {
    if (method == 'entry.get') return Map<String, dynamic>.from(entry);
    if (method == 'entry.update') {
      lastUpdateFields = Map<String, dynamic>.from(args!['fields'] as Map);
      entry = {...entry, ...lastUpdateFields!};
      return null;
    }
    return null;
  }

  @override
  void dispose() {}
}

void main() {
  test('parseNumericInput bedakan desimal dan pemisah ribuan', () {
    expect(parseNumericInput('5.200'), 5200.0);
    expect(parseNumericInput('1.250.000'), 1250000.0);
    expect(parseNumericInput('5520.0'), 5520.0);
    expect(parseNumericInput('4.25'), 4.25);
    expect(parseNumericInput('4,5'), 4.5);
    expect(parseNumericInput('1.250,5'), 1250.5);
  });

  testWidgets('history page shows filter chips', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final locale = LocaleController();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HistoryPage(locale: locale))));
    expect(find.text('Semua'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
  });

  testWidgets('filter Semua kendaraan tampilkan catatan semua kendaraan dan _EditSheet validasi angka', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final locale = LocaleController();
    final api = _FakeHistoryApi({
      'id': 1,
      'date': '2026-12-07',
      'odometer': 5520.0,
      'liters': 4.0,
      'price_per_liter': 10000.0,
      'station': 'SPBU',
      'notes': 'Pertamax',
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistoryPage(
            api: api,
            locale: locale,
            vehicleId: 2,
            vehicles: const [
              {'id': 1, 'brand': 'Toyota', 'model': 'Avanza', 'nickname': 'Avanza', 'vehicle_type': 'car'},
              {'id': 2, 'brand': 'Honda', 'model': 'Vario 125', 'nickname': 'Vario 125', 'vehicle_type': 'motorcycle'},
            ],
            items: const [
              {'id': 1, 'kind': 'fuel', 'vehicle_id': 2, 'date': '2026-12-07', 'odometer': 5520.0, 'amount': 40000.0},
              {'id': 2, 'kind': 'expense', 'vehicle_id': 1, 'date': '2026-12-07', 'amount': 25000.0, 'title': 'Tol'},
            ],
          ),
        ),
      ),
    );

    expect(find.text('Tol'), findsNothing);

    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Semua kendaraan').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tampilkan 2 catatan'));
    await tester.pumpAndSettle();

    expect(find.text('Tol'), findsOneWidget);

    // Edit fuel entry via popup menu
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // Negative/zero liters should be blocked inline
    await tester.enterText(find.widgetWithText(TextField, '4'), '0');
    await tester.tap(find.text('Simpan perubahan'));
    await tester.pumpAndSettle();
    expect(find.text('Liter harus lebih besar dari 0.'), findsOneWidget);
    expect(api.lastUpdateFields, isNull);

    // Valid dotted odometer + decimals save cleanly
    await tester.enterText(find.widgetWithText(TextField, '0'), '6,5');
    await tester.enterText(find.widgetWithText(TextField, '5520'), '5.620');
    await tester.tap(find.text('Simpan perubahan'));
    await tester.pumpAndSettle();

    expect(api.lastUpdateFields, {'odometer': 5620.0, 'liters': 6.5});
  });
}
