import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vera/locale_store.dart';
import 'package:vera/onboarding.dart';
import 'package:vera/theme.dart';

void main() {
  testWidgets('restore dibatalkan tetap di langkah 2 dan belum tandai onboarding selesai', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeController();
    final locale = LocaleController();
    final prefs = AppPrefsController();
    await prefs.load();

    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingPage(
          theme: theme,
          locale: locale,
          prefs: prefs,
          onRestoreBackup: () async => false,
        ),
      ),
    );

    await tester.tap(find.text('Hai Motto, ayo mulai'));
    await tester.pumpAndSettle();
    expect(find.text('Pulihkan dari backup'), findsOneWidget);

    await tester.tap(find.text('Pulihkan dari backup'));
    await tester.pumpAndSettle();

    expect(find.text('Pulihkan dari backup'), findsOneWidget);
    expect(prefs.onboardingSeen, isFalse);
  });

  testWidgets('restore berhasil menandai onboarding selesai dan menutup halaman', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final theme = ThemeController();
    final locale = LocaleController();
    final prefs = AppPrefsController();
    await prefs.load();

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(ctx).push(
                  MaterialPageRoute(
                    builder: (_) => OnboardingPage(
                      theme: theme,
                      locale: locale,
                      prefs: prefs,
                      onRestoreBackup: () async => true,
                    ),
                  ),
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hai Motto, ayo mulai'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pulihkan dari backup'));
    await tester.pumpAndSettle();

    expect(prefs.onboardingSeen, isTrue);
    expect(find.text('Buka'), findsOneWidget);
  });
}
