import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vera/core_api.dart';
import 'package:vera/garage_pages.dart';
import 'package:vera/theme.dart';
import 'package:vera/vehicle_manager.dart';

class _FakeCoreApi implements CoreApi {
  final List<Map<String, dynamic>> vehicles;
  final List<Map<String, dynamic>> history;

  _FakeCoreApi(this.vehicles, this.history);

  @override
  Map<String, dynamic> call(String method, [Map<String, dynamic>? args]) =>
      {'ok': true, 'data': data(method, args)};

  @override
  dynamic data(String method, [Map<String, dynamic>? args]) {
    switch (method) {
      case 'vehicle.list':
        return vehicles.map((e) => Map<String, dynamic>.from(e)).toList();
      case 'history.list':
        return history.map((e) => Map<String, dynamic>.from(e)).toList();
      case 'vehicle.rename':
        final id = (args!['id'] as num).toInt();
        final nick = args['nickname'] as String;
        for (final v in vehicles) {
          if ((v['id'] as num).toInt() == id) v['nickname'] = nick;
        }
        return true;
      case 'vehicle.remove':
        final id = (args!['id'] as num).toInt();
        vehicles.removeWhere((v) => (v['id'] as num).toInt() == id);
        return true;
      default:
        throw UnimplementedError(method);
    }
  }

  @override
  void dispose() {}
}

void main() {
  testWidgets('VehicleManager langsung memperbarui tampilan saat rename dan hapus', (tester) async {
    var backing = [
      {'id': 1, 'brand': 'Toyota', 'model': 'Avanza', 'nickname': 'AvanzaBaru', 'vehicle_type': 'car'},
      {'id': 2, 'brand': 'Honda', 'model': 'Vario 125', 'nickname': 'Vario 125', 'vehicle_type': 'motorcycle'},
    ];
    int? currentId = 1;

    await tester.pumpWidget(
      MaterialApp(
        home: VehicleManager(
          vehicles: backing,
          currentId: currentId,
          onReload: () async => (backing, currentId),
          onRename: (id, nick) async {
            backing = [
              for (final v in backing)
                if (v['id'] == id) {...v, 'nickname': nick} else v,
            ];
          },
          onRemove: (id) async {
            backing = backing.where((v) => v['id'] != id).toList();
            if (currentId == id) currentId = backing.isEmpty ? null : backing.first['id'] as int;
          },
        ),
      ),
    );

    expect(find.text('AvanzaBaru'), findsOneWidget);
    expect(find.text('Toyota Avanza · Sedang dipilih'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'AvanzaTest');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(find.text('AvanzaTest'), findsOneWidget);
    expect(find.text('AvanzaBaru'), findsNothing);

    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    expect(find.text('AvanzaTest'), findsNothing);
    expect(find.text('Vario 125'), findsOneWidget);
    expect(find.text('Honda Vario 125 · Sedang dipilih'), findsOneWidget);
  });

  testWidgets('GaragePage & VehicleDetailPage tampilkan nickname dan sinkron setelah rename/hapus/utama', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = AppPrefsController();
    await prefs.load();

    final api = _FakeCoreApi(
      [
        {
          'id': 1,
          'brand': 'Toyota',
          'model': 'Avanza',
          'nickname': 'AvanzaLama',
          'vehicle_type': 'car',
          'initial_odometer': 10000,
          'current_odometer': 10500,
        },
        {
          'id': 2,
          'brand': 'Honda',
          'model': 'Vario 125',
          'nickname': 'SiGesit',
          'vehicle_type': 'motorcycle',
          'initial_odometer': 5000,
          'current_odometer': 5000,
        },
      ],
      [
        {'id': 10, 'vehicle_id': 1, 'kind': 'fuel'},
      ],
    );

    var parentRefreshCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: VeraTheme.build(Brightness.light),
        home: GaragePage(
          api: api,
          vehicles: api.vehicles,
          history: api.history,
          prefs: prefs,
          onChanged: () async {
            parentRefreshCount++;
          },
          onQuickAction: (kind, id) async {
            api.vehicles.firstWhere((v) => v['id'] == id)['current_odometer'] = 10800;
            api.history.add({'id': 11, 'vehicle_id': id, 'kind': 'document'});
          },
        ),
      ),
    );

    expect(find.text('AvanzaLama'), findsOneWidget);
    expect(find.text('Toyota Avanza'), findsOneWidget);
    expect(find.text('SiGesit'), findsOneWidget);
    expect(find.text('1 catatan'), findsOneWidget);

    await tester.tap(find.text('AvanzaLama'));
    await tester.pumpAndSettle();

    expect(find.text('AvanzaLama'), findsOneWidget);
    expect(find.text('10.500 km'), findsOneWidget);

    // Quick action updates VehicleDetailPage live
    await tester.tap(find.text('Isi BBM'));
    await tester.pumpAndSettle();
    expect(find.text('10.800 km'), findsOneWidget);
    expect(find.text('1 berkas'), findsOneWidget);

    // Rename stays on VehicleDetailPage and shows updated name immediately
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'AvanzaBaru');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('AvanzaBaru'), findsOneWidget);

    // Pop back to GaragePage and verify updated name + record count
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('AvanzaBaru'), findsOneWidget);
    expect(find.text('AvanzaLama'), findsNothing);
    expect(find.text('2 catatan'), findsOneWidget);
    expect(parentRefreshCount, greaterThan(0));

    // Delete vehicle from VehicleDetailPage removes it from GaragePage too
    await tester.tap(find.text('AvanzaBaru'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(find.text('AvanzaBaru'), findsNothing);
    expect(find.text('SiGesit'), findsOneWidget);
  });
}
