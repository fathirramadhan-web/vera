import 'package:flutter_test/flutter_test.dart';
import 'package:vera/catalog.dart';

void main() {
  test('catalog punya 47 merek mobil dan 34 motor', () {
    expect(BrandCatalog.cars.length, 47);
    expect(BrandCatalog.motorcycles.length, 34);
  });

  test('search tidak case sensitive', () {
    expect(BrandCatalog.search('car', 'TOY'), ['Toyota']);
    expect(BrandCatalog.search('motorcycle', 'yam'), ['Yamaha']);
  });

  test('jenis memisahkan katalog', () {
    expect(BrandCatalog.forType('car'), isNot(contains('Yamaha')));
    expect(BrandCatalog.forType('motorcycle'), contains('Yamaha'));
  });
}
