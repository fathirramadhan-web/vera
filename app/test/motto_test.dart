import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vera/locale_store.dart';
import 'package:vera/motto.dart';
import 'package:vera/motto_page.dart';
import 'package:vera/theme.dart';

void main() {
  final rows = <Map<String, dynamic>>[
    {'id': 1, 'kind': 'fuel', 'date': '2026-01-01', 'vehicle_id': 1, 'amount': 100000.0, 'odometer': 100.0, 'title': null},
    {'id': 2, 'kind': 'maintenance', 'date': '2026-01-02', 'vehicle_id': 1, 'amount': 350000.0, 'odometer': 120.0, 'title': 'Ganti oli'},
    {'id': 3, 'kind': 'odometer', 'date': '2026-01-03', 'vehicle_id': 2, 'amount': null, 'odometer': 9999.0, 'title': null},
    {'id': 4, 'kind': 'odometer', 'date': '2026-01-02', 'vehicle_id': 1, 'amount': null, 'odometer': 120.0, 'title': null},
  ];

  test('Motto jumlahkan BBM dengan sitasi', () {
    final a = Motto.answer('Berapa pengeluaran BBM?', rows, vehicleId: 1);
    expect(a.text, contains('100000'));
    expect(a.sources, contains('Riwayat #1 · 2026-01-01 · fuel'));
  });

  test('Motto jumlahkan servis dengan sitasi', () {
    final a = Motto.answer('berapa biaya servis?', rows, vehicleId: 1);
    expect(a.text, contains('350000'));
    expect(a.sources.length, 1);
  });

  test('Motto jumlahkan servis tanpa kata berapa (chip default)', () {
    final a = Motto.answer('Total biaya servis?', rows, vehicleId: 1);
    expect(a.text, contains('350000'));
    expect(a.sources.length, 1);
  });

  test('Motto odometer terakhir global', () {
    final a = Motto.answer('odometer terakhir berapa km?', rows);
    expect(a.text, contains('9999'));
    expect(a.sources.first, contains('#3'));
  });

  test('Motto total semua pengeluaran', () {
    final a = Motto.answer('total pengeluaran?', rows);
    expect(a.text, contains('450000'));
  });

  test('Motto kembalikan aksi cepat untuk perintah catat', () {
    final a = Motto.answer('catat isi bensin', rows);
    expect(a.actions.map((e) => e.kind), contains('fuel'));
  });

  test('Motto baca pengingat aktif', () {
    final a = Motto.answer('ada pengingat apa?', rows, reminders: [
      {
        'reminder': {'vehicle_id': 1, 'title': 'Ganti Oli', 'completed_at': null},
        'days_left': 10,
      },
    ]);
    expect(a.text, contains('Ganti Oli'));
  });

  test('Motto hitung interval pengisian BBM (berapa lama sekali pengisian)', () {
    final fuelRows = [
      {'id': 10, 'kind': 'fuel', 'date': '2026-11-01', 'vehicle_id': 1, 'amount': 50000.0, 'odometer': 5000.0},
      {'id': 11, 'kind': 'fuel', 'date': '2026-11-08', 'vehicle_id': 1, 'amount': 50000.0, 'odometer': 5200.0},
      {'id': 12, 'kind': 'fuel', 'date': '2026-11-15', 'vehicle_id': 1, 'amount': 50000.0, 'odometer': 5400.0},
    ];
    final a = Motto.answer('berapa lama sekali pengisian', fuelRows);
    expect(a.text, contains('7.0 hari'));
    expect(a.text, contains('200 km'));
    expect(a.text, contains('2026-11-22'));
    expect(a.sources.length, 3);
  });

  test('Motto dukung jawaban berbahasa Inggris saat locale en', () {
    final a = Motto.answer('Berapa pengeluaran BBM?', rows, vehicleId: 1, locale: 'en');
    expect(a.text, contains('Total fuel spending'));
  });

  test('Motto pertanyaan tak dikenal tetap ramah', () {
    final a = Motto.answer('halo dunia', rows);
    expect(a.text, isNotEmpty);
  });

  test('Motto filter kendaraan memisahkan data', () {
    final a = Motto.answer('odometer terakhir?', rows, vehicleId: 2);
    expect(a.text, contains('9999 km'));
    expect(a.text, isNot(contains('9999.0')));
    final b = Motto.answer('odometer terakhir?', rows, vehicleId: 1);
    expect(b.text, contains('120 km'));
  });

  test('Motto deteksi nama kendaraan pada pertanyaan saat semua kendaraan dipilih', () {
    final vehicles = [
      {'id': 1, 'brand': 'Honda', 'model': 'Vario 125', 'nickname': 'Vario 125'},
      {'id': 2, 'brand': 'Toyota', 'model': 'Avanza', 'nickname': 'Avanza'},
    ];
    final varioFuel = Motto.answer('Total BBM Vario', rows, vehicles: vehicles);
    expect(varioFuel.text, contains('100000'));
    final avanzaFuel = Motto.answer('Total BBM Avanza', rows, vehicles: vehicles);
    expect(avanzaFuel.text, contains('Belum ada catatan pengisian BBM'));
  });

  testWidgets('MottoPage tampilkan judul Tanya Motto penuh & chip kendaraan pada 360px', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final locale = LocaleController();
    await tester.pumpWidget(
      MaterialApp(
        theme: VeraTheme.build(Brightness.light),
        home: MottoPage(
          history: rows,
          vehicles: const [
            {'id': 1, 'brand': 'Honda', 'model': 'Vario 125', 'nickname': 'Vario 125'},
            {'id': 2, 'brand': 'Toyota', 'model': 'Avanza', 'nickname': 'Avanza'},
          ],
          locale: locale,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Send a message so clear-chat icon appears in AppBar actions too.
    await tester.enterText(find.byType(TextField), 'Total BBM Vario');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    final titleBox = tester.getSize(find.text('Tanya Motto'));
    expect(titleBox.width, greaterThanOrEqualTo(90));
    expect(find.text('Semua kendaraan'), findsOneWidget);
    expect(find.text('Vario 125'), findsOneWidget);
    expect(find.textContaining('100000'), findsOneWidget);
  });
}
