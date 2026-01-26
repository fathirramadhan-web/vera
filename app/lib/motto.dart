/// Asisten lokal "Motto". Tidak memakai AI/jaringan: menjawab Pertanyaan
/// berdasarkan data yang sudah ada di perangkat, dengan sitasi ke baris
/// riwayat sehingga jawaban bisa diverifikasi manual.
class Motto {
  /// `rows` adalah hasil `history.list` (field id, kind, date, amount, title).
  static Answer answer(String question, List<Map<String, dynamic>> rows,
      {int? vehicleId}) {
    final q = question.toLowerCase().trim();
    final data = vehicleId == null
        ? rows
        : rows.where((r) => r['vehicle_id'] == vehicleId).toList();
    if (q.isEmpty) {
      return Answer('Tanya saya soal pengeluaran, BBM, servis, atau odometer.', const []);
    }
    if (q.contains('berapa') && (q.contains('servis') || q.contains('rawat'))) {
      final items = data.where((r) => r['kind'] == 'maintenance').toList();
      final total = items.fold<double>(0, (s, r) => s + (r['amount'] ?? 0));
      return Answer('Total biaya servis: Rp${total.toStringAsFixed(0)} '
          'dari ${items.length} catatan.', _cite(items));
    }
    if (q.contains('bbm') || q.contains('bensin') || q.contains('solar')) {
      final items = data.where((r) => r['kind'] == 'fuel').toList();
      final total = items.fold<double>(0, (s, r) => s + (r['amount'] ?? 0));
      return Answer('Total pengeluaran BBM: Rp${total.toStringAsFixed(0)} '
          'dari ${items.length} pengisian.', _cite(items));
    }
    if (q.contains('pengeluaran') || q.contains('biaya') || q.contains('uang')) {
      final items = data.where((r) => r['amount'] != null).toList();
      final total = items.fold<double>(0, (s, r) => s + (r['amount'] ?? 0));
      return Answer('Total semua pengeluaran: Rp${total.toStringAsFixed(0)} '
          'dari ${items.length} catatan.', _cite(items));
    }
    if (q.contains('odometer') || q.contains('km')) {
      final items = data.where((r) => r['kind'] == 'odometer').toList();
      if (items.isEmpty) return Answer('Belum ada catatan odometer.', const []);
      final last = items.reduce((a, b) =>
          ((a['odometer'] ?? 0) as num) >= ((b['odometer'] ?? 0) as num) ? a : b);
      return Answer('Odometer terakhir tercatat ${last['odometer']} km '
          'pada ${last['date']}.', _cite([last]));
    }
    if (q.contains('terakhir') || q.contains('baru')) {
      final items = data.take(3).toList();
      if (items.isEmpty) return Answer('Belum ada catatan.', const []);
      return Answer('Catatan terbaru: ${items.map((r) => r['title'] ?? r['kind']).join(', ')}.', _cite(items));
    }
    return Answer('Saya belum paham. Coba tanya: "Berapa pengeluaran BBM?", '
        '"Total biaya servis?", atau "Odometer terakhir?".', const []);
  }

  static List<String> _cite(List<Map<String, dynamic>> rows) => rows
      .take(5)
      .map((r) => 'Riwayat #${r['id']} · ${r['date']} · ${r['kind']}')
      .toList();
}

class Answer {
  final String text;
  final List<String> sources;
  const Answer(this.text, this.sources);
}
