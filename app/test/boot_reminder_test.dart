import 'package:flutter_test/flutter_test.dart';
import 'package:vera/reminder_schedule.dart';

void main() {
  test('encode/decode boot reminder', () {
    final due = DateTime(2026, 12, 1);
    final line = encodeBootReminder(7, 'Servis', due);
    final decoded = decodeBootReminder(line);
    expect(decoded, isNotNull);
    expect(decoded!.$1, 7);
    expect(decoded.$2, 'Servis');
    expect(decoded.$3, due);
  });

  test('baris rusak/null ditolak', () {
    expect(decodeBootReminder(null), isNull);
    expect(decodeBootReminder('7|Servis'), isNull);
    expect(decodeBootReminder('abc|Servis|123'), isNull);
  });
}
