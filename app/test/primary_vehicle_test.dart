import 'package:flutter_test/flutter_test.dart';
import 'package:vera/main.dart';

void main() {
  final vehicles = [
    {'id': 1, 'brand': 'Toyota', 'model': 'Avanza'},
    {'id': 2, 'brand': 'Honda', 'model': 'Vario 125'},
  ];

  test('startup memilih kendaraan utama bila tersedia', () {
    expect(
      resolveSelectedVehicleIndex(vehicles, 2, 0, isInitial: true),
      1,
    );
  });

  test('refresh biasa mempertahankan pilihan pengguna saat masih valid', () {
    expect(
      resolveSelectedVehicleIndex(vehicles, 2, 0, isInitial: false),
      0,
    );
  });

  test('ketika kendaraan aktif terhapus, jatuh kembali ke kendaraan utama', () {
    expect(
      resolveSelectedVehicleIndex(vehicles, 2, 5, isInitial: false),
      1,
    );
  });

  test('daftar kendaraan kosong aman mengembalikan indeks 0', () {
    expect(
      resolveSelectedVehicleIndex(const [], 2, 0, isInitial: true),
      0,
    );
  });
}
