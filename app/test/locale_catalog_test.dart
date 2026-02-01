import 'package:flutter_test/flutter_test.dart';
import 'package:vera/locale_store.dart';

void main() {
  test('semua aksi utama punya padanan English', () {
    const keys = [
      'Simpan', 'Batal', 'Hapus', 'Lihat', 'Tutup', 'Lanjut', 'Lewati',
      'Pulihkan', 'Pindai', 'Pengaturan', 'Riwayat', 'Kendaraan',
      'Beranda', 'Tanya Motto', 'Pengingat', 'Ekspor CSV', 'Cadangkan data',
      'Pulihkan data', 'Hapus semua data', 'Tema gelap', 'Tentang & lisensi',
      'Bantuan & privasi', 'Langganan', 'Tambah kendaraan', 'Pilih kendaraan',
      'Mobil', 'Motor', 'Semua kendaraan', 'Masuk dengan Google',
      'Tidak bisa dibatalkan', 'Selamat datang di VERA',
    ];
    for (final k in keys) {
      expect(tr(k, 'en') != k, isTrue, reason: '$k belum punya terjemahan');
    }
  });

  test('locale tidak dikenal jatuh ke Indonesia', () {
    expect(tr('Simpan', 'junk'), 'Simpan');
    expect(tr('Simpan', 'id'), 'Simpan');
  });
}
