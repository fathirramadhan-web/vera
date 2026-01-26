import 'package:flutter_test/flutter_test.dart';
import 'package:vera/entitlement.dart';

void main() {
  group('entitlement aktif', () {
    test('trial aktif sampai expires_at', () {
      final e = Entitlement(plan: 'trial', status: 'active',
          expiresAt: DateTime(2026, 12, 31));
      expect(e.activeAt(DateTime(2026, 11, 27)), true);
    });

    test('expired tidak aktif', () {
      final e = Entitlement(plan: 'yearly', status: 'active',
          expiresAt: DateTime(2026, 1, 1));
      expect(e.activeAt(DateTime(2026, 11, 27)), false);
    });

    test('lifetime tanpa expires selamanya aktif', () {
      final e = Entitlement(plan: 'lifetime', status: 'active');
      expect(e.activeAt(DateTime(2035, 1, 1)), true);
    });

    test('status bukan active → tidak aktif', () {
      final e = Entitlement(plan: 'yearly', status: 'cancelled',
          expiresAt: DateTime(2030, 1, 1));
      expect(e.activeAt(DateTime(2026, 11, 27)), false);
    });

    test('parse dari map FFI', () {
      final e = Entitlement.fromJson({
        'plan': 'trial', 'status': 'active',
        'expires_at': '2026-12-31T00:00:00.000Z',
      });
      expect(e.plan, 'trial');
      expect(e.activeAt(DateTime.utc(2026, 11, 27)), true);
    });
  });
}
