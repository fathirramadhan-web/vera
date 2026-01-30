import 'package:flutter_test/flutter_test.dart';
import 'package:vera/locale_store.dart';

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
}
