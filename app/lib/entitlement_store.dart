import 'core_api.dart';
import 'entitlement.dart';

/// Baca status langganan terakhir yang tersimpan (offline-first).
/// Purchase diverifikasi backend, lalu hasilnya ditulis via [saveEntitlement].
Entitlement? loadEntitlement(CoreApi api) {
  final data = api.data('entitlement.get');
  return data == null ? null : Entitlement.fromJson(data as Map<String, dynamic>);
}

Entitlement saveEntitlement(CoreApi api, {
  required String plan, required String status, required String? expiresAt,
}) {
  final data = api.data('entitlement.set', {
    'plan': plan,
    'status': status,
    'expires_at': expiresAt,
  }) as Map<String, dynamic>;
  return Entitlement.fromJson(data);
}
