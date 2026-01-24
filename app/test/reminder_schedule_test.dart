import 'package:flutter_test/flutter_test.dart';
import 'package:vera/reminder_schedule.dart';

void main() {
  final now = DateTime(2026, 11, 27, 14, 30);

  test('due hari ini yang lewat jam → besok', () {
    final at = nextRun(now, DateTime(2026, 11, 27));
    expect(at, DateTime(2026, 11, 28, 8));
  });

  test('due di masa depan → jam 08 tanggal due', () {
    final at = nextRun(now, DateTime(2026, 12, 1));
    expect(at, DateTime(2026, 12, 1, 8));
  });

  test('tanpa due → besok jam 08', () {
    expect(nextRun(now, null), DateTime(2026, 11, 28, 8));
  });
}
