import 'package:flutter_test/flutter_test.dart';
import 'package:vera/debug_log.dart';

void main() {
  test('catat log dengan timestamp dan level', () {
    final log = DebugLog();
    log.add('info', 'aplikasi dimulai');
    final lines = log.export();
    expect(lines.length, 1);
    expect(lines.first, contains('[INFO]'));
    expect(lines.first, contains('aplikasi dimulai'));
  });

  test('log terbaru di belakang, urut', () {
    final log = DebugLog();
    log.add('info', 'pertama');
    log.add('error', 'kedua');
    final lines = log.export();
    expect(lines[0], contains('pertama'));
    expect(lines[1], contains('kedua'));
  });

  test('data sensitif di-sanitasi', () {
    final log = DebugLog();
    log.add('info', 'login user@example.com token abc123');
    final text = log.export().join('\n');
    expect(text, isNot(contains('user@example.com')));
    expect(text, isNot(contains('abc123')));
    expect(text, contains('[REDACTED]'));
  });

  test('batas 500 entri, yang terlama dibuang', () {
    final log = DebugLog();
    for (var i = 0; i < 505; i++) {
      log.add('info', 'pesan-$i');
    }
    final lines = log.export();
    expect(lines.length, 500);
    expect(lines.first, contains('pesan-5'));
    expect(lines.last, contains('pesan-504'));
  });
}
