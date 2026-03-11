import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'google_auth_model.dart';
import 'google_auth_plugin.dart';

export 'google_auth_model.dart';

/// Hash SHA-256 dari `sub` Google. Data lokal dipisah per hash, bukan email.
String accountHash(String sub) => sha256.convert(utf8.encode(sub)).toString();

class GoogleAuth {
  /// Tanpa gateway eksplisit: pakai plugin nyata (google_auth_plugin.dart).
  factory GoogleAuth({GoogleAuthGateway? gateway}) =>
      GoogleAuth._(gateway ?? PluginGoogleAuthGateway());
  GoogleAuth._(this.gateway);
  final GoogleAuthGateway gateway;
  GoogleProfile? _profile;
  GoogleProfile? get profile => _profile;
  String? _lastError;
  String? get lastError => _lastError;

  /// Pulihkan sesi saat app start. Gagal/expired → tetap logout.
  Future<void> restore() async {
    try {
      final p = await gateway.silentSignIn();
      if (p != null && p.idToken.isNotEmpty) _profile = p;
    } catch (_) { /* sesi hangus: perlakukan sebagai logout */ }
  }

  Future<GoogleProfile?> signIn() async {
    _lastError = null;
    try {
      final p = await gateway.signIn();
      if (p == null) return null;
      if (p.idToken.isEmpty) {
        _lastError = 'ID token Google kosong sehingga sesi tidak bisa diverifikasi.';
        return null;
      }
      _profile = p;
      return p;
    } on GoogleAuthFailure catch (e) {
      _lastError = e.message;
      return null;
    } catch (_) {
      return null; // pembatalan pengguna = tidak login, bukan error fatal
    }
  }

  Future<void> signOut() async {
    await gateway.signOut();
    _profile = null;
  }
}
