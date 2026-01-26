/// Status hak akses premium (langganan/lifetime/trial) dari core.
class Entitlement {
  final String plan;
  final String status;
  final DateTime? expiresAt;
  const Entitlement({required this.plan, required this.status, this.expiresAt});

  factory Entitlement.fromJson(Map<String, dynamic> j) => Entitlement(
        plan: '${j['plan']}',
        status: '${j['status']}',
        expiresAt: j['expires_at'] == null || '${j['expires_at']}'.isEmpty
            ? null
            : DateTime.tryParse('${j['expires_at']}'),
      );

  bool get isActive => status == 'active';

  /// Aktif pada [now]: status active, dan belum lewat expires_at
  /// (kecuali lifetime — tanpa batas waktu).
  bool activeAt(DateTime now) {
    if (!isActive) return false;
    final exp = expiresAt;
    if (exp == null) return true; // lifetime / tanpa batas
    return !now.isAfter(exp);
  }
}
