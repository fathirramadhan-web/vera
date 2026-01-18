import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vera/main.dart';

void main() {
  testWidgets('VERA app merender header dan navigasi', (WidgetTester tester) async {
    await tester.pumpWidget(const VeraApp());
    expect(find.text('VERA'), findsWidgets);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });
}
