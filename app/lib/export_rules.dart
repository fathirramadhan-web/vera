/// Buat CSV dari daftar map. Kolom diambil dari gabungan kunci (urut kemunculan).
/// Nilai berisi koma, tanda kutip, atau newline di-escape sesuai RFC 4180.
String toCsv(List<Map<String, dynamic>> rows) {
  final cols = <String>[];
  for (final r in rows) {
    for (final k in r.keys) {
      if (!cols.contains(k)) cols.add(k);
    }
  }
  String esc(Object? v) {
    final s = v?.toString() ?? '';
    final need = s.contains(',') || s.contains('"') || s.contains('\n');
    final escaped = s.replaceAll('"', '""');
    return need ? '"$escaped"' : escaped;
  }
  final lines = [cols.join(',')];
  for (final r in rows) {
    lines.add(cols.map((c) => esc(r[c])).join(','));
  }
  return lines.join('\n');
}
