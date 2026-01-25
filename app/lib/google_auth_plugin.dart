import 'package:google_sign_in/google_sign_in.dart';
import 'google_auth_model.dart';

/// Implementasi nyata memakai plugin. Client ID Web diisi di [webClientId].
/// Kosongkan untuk sementara: `signIn()` akan gagal sampai Client ID diisi
/// dari Google Cloud Console (lihat panduan langkah A5).
class PluginGoogleAuthGateway implements GoogleAuthGateway {
  PluginGoogleAuthGateway({String webClientId = ''})
      : _clientId = webClientId;

  /// TODO(credential): isi Web OAuth Client ID dari Google Cloud Console.
  /// Jangan commit nilai ini bila repo publik; pakai --dart-define.
  static const String _fromEnv = String.fromEnvironment('VERA_GOOGLE_CLIENT_ID');
  final String _clientId;
  String get clientId => _clientId.isNotEmpty ? _clientId : _fromEnv;

  GoogleSignIn get _signIn => GoogleSignIn.instance;
  bool _initialized = false;

  Future<void> _ensureInit() async {
    if (_initialized) return;
    final id = clientId;
    await _signIn.initialize(
      serverClientId: id.isEmpty ? null : id,
    );
    _initialized = true;
  }

  GoogleProfile? _map(GoogleSignInAccount? a) {
    if (a == null) return null;
    final idToken = a.authentication.idToken;
    if (idToken == null || idToken.isEmpty) return null; // butuh untuk verifikasi server
    return GoogleProfile(
      email: a.email,
      displayName: a.displayName ?? a.email.split('@').first,
      idToken: idToken,
      sub: a.id,
    );
  }

  @override
  Future<GoogleProfile?> silentSignIn() async {
    await _ensureInit();
    final future = _signIn.attemptLightweightAuthentication();
    if (future == null) return null; // platform mengirim lewat stream, tak ada sesi langsung
    return _map(await future);
  }

  @override
  Future<GoogleProfile?> signIn() async {
    await _ensureInit();
    final a = await _signIn.authenticate();
    return _map(a);
  }

  @override
  Future<void> signOut() async {
    await _ensureInit();
    await _signIn.signOut();
  }
}
