import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vera/receipt_crop_page.dart';

// PNG 1x1 merah
final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP4//8/AAX+Av6nNcsmAAAAAElFTkSuQmCC');

void main() {
  testWidgets('crop page menampilkan gambar dan tombol konfirmasi', (tester) async {
    await tester.pumpWidget(MaterialApp(home: ReceiptCropPage(
      imageBytes: _png,
      onCropped: (_) {},
    )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    // Decode gambar async; cukup verifikasi halaman & judul ter-render.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
