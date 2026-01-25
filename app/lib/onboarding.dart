import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _seenKey = 'vera_onboarding_seen';

/// Onboarding login: Google opsional, tombol "Lewati" wajib (spec §4.1).
/// Dipanggil sekali saat pertama kali aplikasi dibuka.
Future<void> showOnboardingIfNeeded(BuildContext context, {
  required Future<void> Function() onGoogleSignIn,
}) async {
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(_seenKey) == true) return;
  if (!context.mounted) return;
  final action = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AlertDialog(
      title: const Text('Selamat datang di VERA'),
      content: const Text('Catat BBM, servis, dan pengeluaran kendaraanmu. '
          'Masuk dengan Google opsional — data tetap tersimpan di perangkat.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, 'skip'),
            child: const Text('Lewati')),
        FilledButton(onPressed: () => Navigator.pop(context, 'google'),
            child: const Text('Masuk dengan Google')),
      ],
    ),
  );
  await prefs.setBool(_seenKey, true);
  if (action == 'google') await onGoogleSignIn();
}
