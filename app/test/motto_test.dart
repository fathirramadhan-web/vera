import 'package:flutter_test/flutter_test.dart';
import 'package:vera/motto.dart';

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

  test('Motto odometer terakhir global', () {
    final a = Motto.answer('odometer terakhir berapa km?', rows);
    expect(a.text, contains('9999'));
    expect(a.sources.first, contains('#3'));
  });

  test('Motto total semua pengeluaran', () {
    final a = Motto.answer('total pengeluaran?', rows);
    expect(a.text, contains('450000'));
  });

  test('Motto pertanyaan tak dikenal tetap ramah', () {
    final a = Motto.answer('halo dunia', rows);
    expect(a.text, isNotEmpty);
  });

  test('Motto filter kendaraan memisahkan data', () {
    final a = Motto.answer('odometer terakhir?', rows, vehicleId: 2);
    expect(a.text, contains('9999'));
    final b = Motto.answer('odometer terakhir?', rows, vehicleId: 1);
    expect(b.text, contains('120'));
  });
}
