import 'package:flutter_test/flutter_test.dart';
import 'package:vera/privacy_notices.dart';

void main() {
  test('warning backup menyebut tidak terenkripsi', () {
    expect(backupUnencryptedWarning.toLowerCase(), contains('tidak terenkripsi'));
  });

  test('peringatan hapus kendaraan menjelaskan data ikut terhapus', () {
    for (final w in ['BBM', 'servis', 'pengeluaran', 'lampiran']) {
      expect(vehicleDeleteCascade, contains(w), reason: 'harus sebut "$w"');
    }
  });
}
