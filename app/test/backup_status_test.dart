import 'package:flutter_test/flutter_test.dart';
import 'package:vera/backup_status.dart';

void main() {
  test('formatStatus: null = belum pernah', () {
    expect(formatBackupStatus(null), 'Belum pernah dicadangkan');
  });

  test('formatStatus: hari ini / tanggal', () {
    final now = DateTime(2026, 11, 27, 14, 30);
    expect(formatBackupStatus(now, now: now), 'Terakhir: hari ini');
    final yesterday = DateTime(2026, 11, 26, 20, 0);
    expect(formatBackupStatus(yesterday, now: now), 'Terakhir: 1 hari lalu');
    final older = DateTime(2026, 11, 20, 9, 0);
    expect(formatBackupStatus(older, now: now), 'Terakhir: 20 Nov 2026');
  });
}
