import 'core_api.dart';
import 'google_auth.dart';

/// Profil akun yang disimpan lokal di core (tanpa ID token).
class StoredAccount {
  final String email;
  final String displayName;
  final String googleAccountHash;
  const StoredAccount({required this.email, required this.displayName,
      required this.googleAccountHash});
  factory StoredAccount.fromJson(Map<String, dynamic> j) => StoredAccount(
        email: '${j['email']}',
        displayName: '${j['display_name']}',
        googleAccountHash: '${j['google_account_hash']}',
      );
}

/// Simpan profil hasil Sign-In. ID token sengaja tidak dikirim ke DB.
StoredAccount saveAccount(CoreApi api, GoogleProfile profile) {
  final hash = accountHash(profile.sub);
  final data = api.data('account.save', {
    'email': profile.email,
    'display_name': profile.displayName,
    'google_account_hash': hash,
  }) as Map<String, dynamic>;
  return StoredAccount.fromJson(data);
}

StoredAccount? loadAccount(CoreApi api) {
  final data = api.data('account.get');
  return data == null ? null : StoredAccount.fromJson(data as Map<String, dynamic>);
}

void clearAccount(CoreApi api) => api.data('account.clear');
