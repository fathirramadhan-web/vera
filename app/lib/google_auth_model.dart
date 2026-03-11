/// Profil akun Google yang dipakai UI. [idToken] dipakai verifikasi server;
/// jangan pernah di-log atau ditulis ke DB (spec §11).
class GoogleProfile {
  final String email;
  final String displayName;
  final String idToken;
  /// `sub` Google (account.id). Dipakai untuk accountHash, bukan email.
  final String sub;
  const GoogleProfile({required this.email, required this.displayName,
      required this.idToken, required this.sub});
}

/// Exception dengan pesan yang ramah pengguna saat login Google gagal karena
/// konfigurasi OAuth / layanan perangkat (bukan pembatalan pengguna).
class GoogleAuthFailure implements Exception {
  final String message;
  const GoogleAuthFailure(this.message);
  @override
  String toString() => message;
}

/// Boundary ke plugin, supaya logika bisa diuji tanpa Android.
abstract class GoogleAuthGateway {
  Future<GoogleProfile?> silentSignIn();
  Future<GoogleProfile?> signIn();
  Future<void> signOut();
}
