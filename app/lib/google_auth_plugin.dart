import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'google_auth_model.dart';

/// Implementasi nyata memakai plugin `google_sign_in`.
class PluginGoogleAuthGateway implements GoogleAuthGateway {
  PluginGoogleAuthGateway({String webClientId = ''}) : _clientId = webClientId;

  static const String _fromEnv = String.fromEnvironment(
    'VERA_GOOGLE_CLIENT_ID',
    defaultValue: '616186218206-50ofnqh3k5vn0e9vjjdlc93394303urr.apps.googleusercontent.com',
  );
  final String _clientId;
  String get clientId => _clientId.isNotEmpty ? _clientId : _fromEnv;

  late final GoogleSignIn _signIn = GoogleSignIn(
    scopes: const ['email', 'profile'],
    serverClientId: clientId.isEmpty ? null : clientId,
  );

  Future<GoogleProfile?> _map(GoogleSignInAccount? a) async {
    if (a == null) return null;
    final auth = await a.authentication;
    final idToken = auth.idToken ?? '';
    if (idToken.isEmpty) {
      throw const GoogleAuthFailure(
        'Akun Google terpilih, tetapi ID token kosong karena VERA_GOOGLE_CLIENT_ID (Web Client ID) belum disetel pada build ini.',
      );
    }
    return GoogleProfile(
      email: a.email,
      displayName: a.displayName ?? a.email.split('@').first,
      idToken: idToken,
      sub: a.id,
    );
  }

  @override
  Future<GoogleProfile?> silentSignIn() async {
    final a = await _signIn.signInSilently();
    return _map(a);
  }

  @override
  Future<GoogleProfile?> signIn() async {
    try {
      final a = await _signIn.signIn();
      return await _map(a);
    } on PlatformException catch (e) {
      final details = '${e.code} ${e.message ?? ''} ${e.details ?? ''}';
      if (details.contains('10:') || details.contains('DEVELOPER_ERROR')) {
        throw const GoogleAuthFailure(
          'Login Google gagal (ApiException 10 / DEVELOPER_ERROR): pastikan OAuth Client ID Android (id.web.vera + SHA-1 debug) sudah terdaftar dan VERA_GOOGLE_CLIENT_ID memakai Client ID bertipe Web application (bukan Android Client ID).',
        );
      }
      if (details.contains('12500') || details.contains('SIGN_IN_FAILED')) {
        throw const GoogleAuthFailure(
          'Google Sign-In gagal dimulai pada perangkat/emulator ini (kemungkinan Google Play Services belum aktif atau OAuth belum terdaftar). Fitur VERA tetap berjalan offline.',
        );
      }
      if (details.contains('7:') || details.contains('network')) {
        throw const GoogleAuthFailure(
          'Koneksi jaringan bermasalah saat mencoba masuk dengan Google. Periksa internet lalu coba lagi.',
        );
      }
      if (details.contains('12501') || details.contains('sign_in_canceled')) {
        return null;
      }
      throw GoogleAuthFailure('Login Google gagal (${e.code}): ${e.message ?? 'tidak diketahui'}');
    }
  }

  @override
  Future<void> signOut() async {
    await _signIn.signOut();
  }
}
