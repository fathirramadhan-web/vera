import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Log debug lokal (spec §9 "Export Debug Logs"). Data sensitif dihapus
/// sebelum disimpan/ekspor agar tidak bocor saat dibagikan pengguna.
class DebugLog {
  final List<String> _entries = [];
  static const _max = 500;

  void add(String level, String message) {
    final ts = DateTime.now().toIso8601String();
    _entries.add('$ts [${level.toUpperCase()}] ${_sanitize(message)}');
    if (_entries.length > _max) _entries.removeAt(0);
  }

  static String _sanitize(String s) => s
      .replaceAll(RegExp(r'[\w.+-]+@[\w-]+\.[\w.-]+'), '[REDACTED]')
      .replaceAll(RegExp(r'\b[A-Za-z0-9_-]{20,}\b'), '[REDACTED]')
      .replaceAll(RegExp(r'(token\s+)[A-Za-z0-9_-]+', caseSensitive: false), r'$1[REDACTED]');

  List<String> export() => List.unmodifiable(_entries);

  Future<File> exportToFile() async {
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/vera-debug-${DateTime.now().millisecondsSinceEpoch}.log');
    await f.writeAsString(export().join('\n'));
    return f;
  }
}
