import 'package:flutter_test/flutter_test.dart';
import 'package:vera/google_auth.dart';

class FakeGateway implements GoogleAuthGateway {
  FakeGateway({this.error});
  bool signedIn = false;
  GoogleProfile? profile;
  Object? error;

  @override
  Future<GoogleProfile?> silentSignIn() async {
    if (!signedIn) return null;
    if (error != null) throw error!;
    return profile;
  }

  @override
  Future<GoogleProfile?> signIn() async {
    if (error != null) throw error!;
    signedIn = true;
    return profile;
  }

  @override
  Future<void> signOut() async => signedIn = false;
}

void main() {
  test('hash akun: deterministik, hex, dan tidak menyimpan email mentah', () {
    final a = accountHash('12345');
    final b = accountHash('12345');
    expect(a, b);
    expect(a.length, 64); // SHA-256 hex
    expect(a, isNot(contains('@')));
    expect(accountHash('67890'), isNot(a));
  });

  test('signIn sukses → profil tersedia + token untuk server', () async {
    final gw = (FakeGateway()..profile = const GoogleProfile(
        email: 'f@x.com', displayName: 'F', idToken: 'jwt', sub: 'sub-1'));
    final auth = GoogleAuth(gateway: gw);
    final p = await auth.signIn();
    expect(p, isNotNull);
    expect(p!.email, 'f@x.com');
    expect(p.idToken, 'jwt');
    expect(auth.profile, p);
  });

  test('silentSignIn tanpa sesi → null, status tetap logout', () async {
    final gw = FakeGateway(); // signedIn = false
    final auth = GoogleAuth(gateway: gw);
    await auth.restore();
    expect(auth.profile, isNull);
  });

  test('signIn dibatalkan pengguna → tidak lempar, profil tetap null', () async {
    final gw = FakeGateway(error: StateError('canceled'));
    final auth = GoogleAuth(gateway: gw);
    expect(await auth.signIn(), isNull);
    expect(auth.profile, isNull);
  });

  test('signOut membersihkan profil', () async {
    final gw = (FakeGateway()..profile = const GoogleProfile(
        email: 'f@x.com', displayName: 'F', idToken: 'jwt', sub: 'sub-1'));
    final auth = GoogleAuth(gateway: gw);
    await auth.signIn();
    await auth.signOut();
    expect(auth.profile, isNull);
  });

  test('signIn gagal konfigurasi → kembalikan null + simpan lastError', () async {
    final gw = FakeGateway(error: const GoogleAuthFailure('DEVELOPER_ERROR'));
    final auth = GoogleAuth(gateway: gw);
    expect(await auth.signIn(), isNull);
    expect(auth.lastError, contains('DEVELOPER_ERROR'));
  });

  test('token kosong tidak dianggap login valid', () async {
    final gw = (FakeGateway()..profile = const GoogleProfile(
        email: 'f@x.com', displayName: 'F', idToken: '', sub: 'sub-1'));
    final auth = GoogleAuth(gateway: gw);
    final p = await auth.signIn();
    expect(p, isNull, reason: 'spec §4.2: ID token diperlukan untuk verifikasi server');
  });
}
