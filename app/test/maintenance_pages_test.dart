import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vera/core_api.dart';
import 'package:vera/locale_store.dart';
import 'package:vera/maintenance_pages.dart';
import 'package:vera/theme.dart';

class _FakeMaintApi implements CoreApi {
  final List<Map<String, dynamic>> history;
  final Map<int, Map<String, dynamic>> details;

  _FakeMaintApi(this.history, this.details);

  @override
  Map<String, dynamic> call(String method, [Map<String, dynamic>? args]) =>
      {'ok': true, 'data': data(method, args)};

  @override
  dynamic data(String method, [Map<String, dynamic>? args]) {
    switch (method) {
      case 'history.list':
        return history.map((e) => Map<String, dynamic>.from(e)).toList();
      case 'reminder.list':
        return const [];
      case 'entry.get':
        final id = (args!['id'] as num).toInt();
        return details[id]!;
      default:
        return null;
    }
  }

  @override
  void dispose() {}
}

void main() {
  testWidgets('MaintenanceDetailPage tampilkan jumlah item sebenarnya dan rincian biaya komponen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = AppPrefsController();
    await prefs.load();

    final api = _FakeMaintApi(
      [
        {'id': 5, 'kind': 'maintenance', 'vehicle_id': 1, 'date': '2026-12-07', 'odometer': 5580.0, 'amount': 80000.0, 'title': 'Oli Mesin'},
      ],
      {
        5: {
          'id': 5,
          'vehicle_id': 1,
          'title': 'Oli Mesin',
          'date': '2026-12-07',
          'odometer': 5580.0,
          'total_cost': 80000.0,
          'notes': 'Bengkel: AHASS',
          'items': [
            {'id': 1, 'name': 'Oli', 'cost': 65000.0},
            {'id': 2, 'name': 'Jasa', 'cost': 15000.0},
          ],
        },
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: VeraTheme.build(Brightness.light),
        home: MaintenanceDetailPage(
          api: api,
          item: api.history.first,
          vehicles: const [
            {'id': 1, 'brand': 'Honda', 'model': 'Vario 125', 'vehicle_type': 'motorcycle'},
          ],
          prefs: prefs,
          onChanged: () async {},
          onFollowUp: (_) {},
        ),
      ),
    );

    expect(find.text('2'), findsOneWidget);
    expect(find.text('Rincian biaya'), findsOneWidget);
    expect(find.text('Oli'), findsOneWidget);
    expect(find.text('Rp65.000'), findsOneWidget);
    expect(find.text('Jasa'), findsOneWidget);
    expect(find.text('Rp15.000'), findsOneWidget);
  });

  testWidgets('MaintenanceWizardPage pakai kategori kustom dan bengkel tersimpan dari prefs', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = AppPrefsController();
    await prefs.load();
    await prefs.addCustomCategory('motorcycle', 'CVT', 8000, 6);
    await prefs.addWorkshop('AHASS Jaya');

    final api = _FakeMaintApi([], {});
    await tester.pumpWidget(
      MaterialApp(
        theme: VeraTheme.build(Brightness.light),
        home: MaintenanceWizardPage(
          api: api,
          vehicles: const [
            {'id': 1, 'brand': 'Honda', 'model': 'Vario 125', 'vehicle_type': 'motorcycle', 'current_odometer': 5000},
          ],
          initialVehicleId: 1,
          prefs: prefs,
          locale: LocaleController(),
        ),
      ),
    );

    expect(find.text('CVT'), findsOneWidget);
    await tester.tap(find.text('CVT'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(find.text('AHASS Jaya'), findsOneWidget);
    await tester.tap(find.text('AHASS Jaya'));
    await tester.pump();
    expect(find.widgetWithText(TextField, 'AHASS Jaya'), findsOneWidget);
  });
}
