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

  test('formatStatus bahasa Inggris saat locale en', () {
    expect(formatBackupStatus(null, locale: 'en'), 'Never backed up');
    final now = DateTime(2026, 5, 27, 14, 30);
    expect(formatBackupStatus(now, now: now, locale: 'en'), 'Last backup: today');
    final yesterday = DateTime(2026, 5, 26, 20, 0);
    expect(formatBackupStatus(yesterday, now: now, locale: 'en'), 'Last backup: 1 day ago');
    final older = DateTime(2026, 5, 12, 9, 0);
    expect(formatBackupStatus(older, now: now, locale: 'en'), 'Last backup: 12 May 2026');
  });
}
