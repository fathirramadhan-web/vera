import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:vera/receipt_crop.dart';

void main() {
  test('crop penuh mengembalikan rect sumber', () {
    final r = clampCrop(0, 0, 1000, 1000, const Rect.fromLTWH(0, 0, 1000, 1000));
    expect(r, const Rect.fromLTWH(0, 0, 1000, 1000));
  });

  test('crop melewati tepi dikunci ke batas gambar', () {
    final r = clampCrop(0, 0, 1000, 1000, const Rect.fromLTWH(800, 900, 500, 500));
    expect(r.right, 1000);
    expect(r.bottom, 1000);
  });

  test('crop negatif dikunci ke nol', () {
    final r = clampCrop(0, 0, 1000, 1000, const Rect.fromLTWH(-50, -20, 300, 300));
    expect(r.left, 0);
    expect(r.top, 0);
  });

  test('crop wajib: bagian kosong ditolak', () {
    expect(cropAreaIsValid(const Rect.fromLTWH(10, 10, 0, 100)), false);
    expect(cropAreaIsValid(const Rect.fromLTWH(10, 10, 100, -5)), false);
    expect(cropAreaIsValid(const Rect.fromLTWH(10, 10, 100, 100)), true);
  });

  test('crop terlalu kecil ditolak (<10% lebar)', () {
    expect(cropAreaIsValid(const Rect.fromLTWH(0, 0, 50, 500), minWidth: 100), false);
    expect(cropAreaIsValid(const Rect.fromLTWH(0, 0, 150, 500), minWidth: 100), true);
  });
}
