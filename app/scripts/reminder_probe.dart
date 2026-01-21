import 'dart:io';
import 'package:vera/core_api.dart';

void main() {
  final path = '${Directory.systemTemp.path}/vera-reminder-probe.db';
  final file = File(path);
  if (file.existsSync()) file.deleteSync();
  final api = CoreApi(path);
  try {
    final due = DateTime.now().add(const Duration(days: 30)).toIso8601String().substring(0, 10);
    final v = api.data('vehicle.add', {
      'vehicle_type': 'car', 'brand': 'Toyota', 'model': 'Avanza', 'year': 2022,
      'plate': null, 'nickname': null, 'initial_odometer': 0.0,
    }) as Map<String, dynamic>;
    final id = (v['id'] as num).toInt();

    final rid = api.data('reminder.add', {
      'vehicle_id': id, 'kind': 'tax', 'title': 'Pajak tahunan',
      'due_date': '${due}T00:00:00Z', 'due_odometer': null,
      'target_km': null, 'lead_days': 7,
    }) as int;
    assert(rid > 0);

    var list = api.data('reminder.list') as List;
    assert(list.length == 1, 'list: $list');
    assert(list.first['status'] == 'Soon' || list.first['status'] == 'Upcoming',
        'status: ${list.first}');
    assert(list.first['reminder']['completed_at'] == null, 'new reminder must be pending');

    api.data('reminder.complete', {'id': rid});
    list = api.data('reminder.list') as List;
    assert(list.first['status'] == 'Done', 'after complete: ${list.first}');
    assert(list.first['reminder']['completed_at'] != null);

    api.data('reminder.reopen', {'id': rid});
    list = api.data('reminder.list') as List;
    assert(list.first['status'] != 'Done', 'after reopen: ${list.first}');
    assert(list.first['reminder']['completed_at'] == null);

    // ignore: avoid_print
    print('Reminder end-to-end OK: add → list → complete → reopen');
  } finally {
    api.dispose();
  }
}
