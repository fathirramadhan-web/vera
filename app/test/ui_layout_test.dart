import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vera/main.dart';
import 'package:vera/theme.dart';

void main() {
  test('veraSystemOverlayStyle mengatur kontras status bar terang dan gelap', () {
    final light = veraSystemOverlayStyle(Brightness.light);
    expect(light.statusBarIconBrightness, Brightness.dark);
    expect(light.statusBarBrightness, Brightness.light);
    expect(light.statusBarColor, Colors.transparent);

    final dark = veraSystemOverlayStyle(Brightness.dark);
    expect(dark.statusBarIconBrightness, Brightness.light);
    expect(dark.statusBarBrightness, Brightness.dark);
    expect(dark.statusBarColor, Colors.transparent);
  });

  test('VeraTheme.build mengikat systemOverlayStyle ke AppBarTheme', () {
    final lightTheme = VeraTheme.build(Brightness.light);
    expect(lightTheme.appBarTheme.systemOverlayStyle?.statusBarIconBrightness, Brightness.dark);

    final darkTheme = VeraTheme.build(Brightness.dark);
    expect(darkTheme.appBarTheme.systemOverlayStyle?.statusBarIconBrightness, Brightness.light);
  });

  testWidgets('VeraApp memasang AnnotatedRegion dan merender nav dock tanpa overflow di 360px', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const VeraApp());
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(AnnotatedRegion<SystemUiOverlayStyle>), findsOneWidget);
  });
}
