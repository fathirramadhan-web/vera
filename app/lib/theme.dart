import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends ChangeNotifier {
  bool dark = false;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    dark = p.getBool('vera_dark') ?? false;
    notifyListeners();
  }

  Future<void> setDark(bool value) async {
    dark = value;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool('vera_dark', value);
  }
}
