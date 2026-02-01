import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vera/locale_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ganti bahasa ke EN dan persist', () async {
    SharedPreferences.setMockInitialValues({});
    final c = LocaleController();
    await c.setLocale('en');
    expect(c.locale, 'en');
    expect(tr('Riwayat', c.locale), 'History');

    final reloaded = LocaleController();
    await reloaded.load();
    expect(reloaded.locale, 'en');
  });
}
