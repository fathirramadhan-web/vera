import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vera/attachment_sheet.dart';

void main() {
  testWidgets('attachment sheet shows add button', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: AttachmentSheet())));
    expect(find.text('Lampiran'), findsOneWidget);
    expect(find.text('Tambah foto/PDF'), findsOneWidget);
  });
}
