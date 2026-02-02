import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vera/history_page.dart';
import 'package:vera/locale_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('history page shows filter chips', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final locale = LocaleController();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HistoryPage(locale: locale))));
    expect(find.text('Semua'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
  });
}
