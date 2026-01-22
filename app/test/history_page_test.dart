import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vera/history_page.dart';

void main() {
  testWidgets('history page shows filter chips', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: HistoryPage())));
    expect(find.text('Semua'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
  });
}
