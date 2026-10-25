import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vera/locale_store.dart';
import 'package:vera/settings_pages.dart';
import 'package:vera/theme.dart';
import 'package:vera/vehicle_manager.dart';
import 'package:vera/widgets/vera_widgets.dart';

void main() {
  test('format locale valid', () {
    expect(normalizeLocale('id'), 'id');
    expect(normalizeLocale('en'), 'en');
    expect(normalizeLocale('ID'), 'id');
    expect(normalizeLocale('en-US'), 'en');
    expect(normalizeLocale('junk'), 'id');
    expect(normalizeLocale(null), 'id');
  });

  test('terjemahan navigasi kunci', () {
    expect(tr('Riwayat', 'en'), 'History');
    expect(tr('Riwayat', 'id'), 'Riwayat');
    expect(tr('Pengaturan', 'en'), 'Settings');
    expect(tr('Kendaraan', 'en'), 'Vehicles');
    expect(tr('Pindai', 'en'), 'Scan');
    expect(tr('Insight', 'en'), 'Insight');
    expect(tr('Tanya Motto', 'en'), 'Ask Motto');
  });

  test('kunci tanpa terjemahan EN kembali ke ID', () {
    expect(tr('Label yang belum diterjemahkan', 'en'),
        'Label yang belum diterjemahkan');
  });

  testWidgets('VehicleManager, VehicleSelectorStrip & BackupRestorePage terjemahkan teks ke EN', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: VeraTheme.build(Brightness.light),
        home: VehicleManager(
          vehicles: const [
            {'id': 1, 'brand': 'Honda', 'model': 'Vario 125', 'nickname': 'Vario 125'},
          ],
          currentId: 1,
          locale: 'en',
          onRename: (_, __) async {},
          onRemove: (_) async {},
        ),
      ),
    );
    expect(find.text('Manage vehicles'), findsOneWidget);
    expect(find.textContaining('Currently selected'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: VeraTheme.build(Brightness.light),
        home: Scaffold(
          body: VehicleSelectorStrip(
            vehicles: const [
              {'id': 1, 'brand': 'Honda', 'model': 'Vario 125', 'nickname': 'Vario 125'},
            ],
            selectedId: null,
            totalCount: 3,
            locale: 'en',
            onChanged: (_) {},
          ),
        ),
      ),
    );
    expect(find.text('Switch'), findsOneWidget);
    expect(find.textContaining('All vehicles', findRichText: true), findsOneWidget);
    expect(find.textContaining('3 records', findRichText: true), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: VeraTheme.build(Brightness.light),
        home: BackupRestorePage(
          api: null,
          lastBackup: DateTime.now(),
          getDataDir: () async => '/tmp',
          onRestored: () async {},
          locale: 'en',
        ),
      ),
    );
    expect(find.text('Create backup'), findsOneWidget);
    expect(find.textContaining('Last backup: today'), findsOneWidget);
    expect(find.text('Restore backup'), findsOneWidget);
    expect(find.textContaining('NOT encrypted'), findsOneWidget);
  });
}
