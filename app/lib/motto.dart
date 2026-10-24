/// Asisten lokal "Motto". Tidak memakai AI cloud/jaringan: menjawab pertanyaan
/// langsung dari data lokal di perangkat (mendukung ID & EN), lengkap dengan
/// sitasi baris riwayat dan tombol aksi cepat untuk membuka form pencatatan.
class Motto {
  /// `rows` adalah hasil `history.list` (field id, kind, date, amount, odometer, title).
  /// `vehicles`, `reminders`, dan `locale` opsional.
  static Answer answer(
    String question,
    List<Map<String, dynamic>> rows, {
    int? vehicleId,
    List<Map<String, dynamic>> vehicles = const [],
    List<Map<String, dynamic>> reminders = const [],
    String locale = 'id',
  }) {
    final q = question.toLowerCase().trim();
    final isEn = locale == 'en' || _looksEnglish(q);
    final effectiveVehicleId = vehicleId ?? _detectVehicleId(q, vehicles);
    final data = effectiveVehicleId == null
        ? rows
        : rows.where((r) => r['vehicle_id'] == effectiveVehicleId).toList();
    final vList = effectiveVehicleId == null
        ? vehicles
        : vehicles.where((v) => v['id'] == effectiveVehicleId).toList();
    final remList = effectiveVehicleId == null
        ? reminders
        : reminders.where((r) {
            final inner = r['reminder'] as Map<String, dynamic>?;
            return (inner?['vehicle_id'] ?? r['vehicle_id']) == effectiveVehicleId;
          }).toList();

    if (q.isEmpty) {
      return Answer(
        isEn
            ? 'Ask me about fuel, refuel interval, maintenance, odometer, taxes, documents, or reminders.'
            : 'Tanya saya soal pengeluaran, jeda isi BBM, servis, odometer, pajak, dokumen, atau pengingat.',
        const [],
      );
    }

    // Sapaan & bantuan cepat.
    if (q == 'halo' ||
        q == 'hai' ||
        q == 'hi' ||
        q == 'hello' ||
        q == 'hey' ||
        q == 'p' ||
        q.contains('halo motto') ||
        q.contains('bisa apa') ||
        q.contains('bantuan') ||
        q == 'help' ||
        q.contains('what can you do')) {
      return Answer(
        isEn
            ? 'Hi! I am Motto. I summarize your vehicle logs locally on this device — try asking:\n'
                '• "How much spent on fuel?"\n'
                '• "How often do I refuel?"\n'
                '• "Total maintenance cost?"\n'
                '• "Latest odometer?"\n'
                '• "Log fuel"'
            : 'Halo! Saya Motto. Saya merangkum data kendaraanmu langsung dari catatan di perangkat — coba tanya:\n'
                '• "Berapa pengeluaran BBM?"\n'
                '• "Berapa lama sekali pengisian BBM?"\n'
                '• "Total biaya servis?"\n'
                '• "Odometer terakhir?"\n'
                '• "Catat isi bensin"',
        const [],
      );
    }

    // Intent aksi cepat pencatatan (hanya membuka form, tidak langsung menulis DB).
    final wantsLog = q.startsWith('catat') ||
        q.startsWith('tambah') ||
        q.startsWith('isi ') ||
        q.startsWith('rekam') ||
        q.startsWith('log ') ||
        q.startsWith('add ') ||
        q.startsWith('record ') ||
        q.contains('mau catat') ||
        q.contains('ingin catat') ||
        q.contains('want to log');
    if (wantsLog) {
      if (q.contains('bbm') || q.contains('bensin') || q.contains('solar') || q.contains('pertamax') || q.contains('fuel') || q.contains('gas')) {
        return Answer(
          isEn ? 'Got it! Tap below to open the fuel entry form.' : 'Siap! Ketuk tombol di bawah untuk membuka form pencatatan BBM.',
          const [],
          actions: [MottoAction('fuel', isEn ? 'Add Fuel' : 'Catat Isi BBM')],
        );
      }
      if (q.contains('servis') || q.contains('rawat') || q.contains('oli') || q.contains('bengkel') || q.contains('service') || q.contains('maintenance')) {
        return Answer(
          isEn ? 'Got it! Tap below to log vehicle maintenance.' : 'Siap! Ketuk tombol di bawah untuk mencatat servis/perawatan kendaraan.',
          const [],
          actions: [MottoAction('maintenance', isEn ? 'Log Service' : 'Catat Perawatan')],
        );
      }
      if (q.contains('odometer') || q.contains('km') || q.contains('mileage')) {
        return Answer(
          isEn ? 'Got it! Tap below to update your odometer reading.' : 'Siap! Ketuk tombol di bawah untuk memperbarui angka odometer.',
          const [],
          actions: [MottoAction('odometer', isEn ? 'Log Odometer' : 'Catat Odometer')],
        );
      }
      if (q.contains('pajak') || q.contains('stnk') || q.contains('tax')) {
        return Answer(
          isEn ? 'Got it! Tap below to log a tax payment.' : 'Siap! Ketuk tombol di bawah untuk mencatat pembayaran pajak.',
          const [],
          actions: [MottoAction('tax', isEn ? 'Log Tax' : 'Catat Pajak')],
        );
      }
      if (q.contains('dokumen') || q.contains('bpkb') || q.contains('asuransi') || q.contains('document')) {
        return Answer(
          isEn ? 'Got it! Tap below to save a vehicle document.' : 'Siap! Ketuk tombol di bawah untuk menyimpan dokumen kendaraan.',
          const [],
          actions: [MottoAction('document', isEn ? 'Add Document' : 'Tambah Dokumen')],
        );
      }
      if (q.contains('pengingat') || q.contains('reminder')) {
        return Answer(
          isEn ? 'Got it! Tap below to open Reminders.' : 'Siap! Ketuk tombol di bawah untuk membuka halaman Pengingat.',
          const [],
          actions: [MottoAction('reminder', isEn ? 'Open Reminders' : 'Buka Pengingat')],
        );
      }
      return Answer(
        isEn ? 'Choose which record type you want to add:' : 'Pilih jenis catatan yang ingin kamu tambahkan:',
        const [],
        actions: isEn
            ? const [
                MottoAction('fuel', 'Add Fuel'),
                MottoAction('maintenance', 'Service'),
                MottoAction('odometer', 'Odometer'),
                MottoAction('expense', 'Expense'),
              ]
            : const [
                MottoAction('fuel', 'Isi BBM'),
                MottoAction('maintenance', 'Perawatan'),
                MottoAction('odometer', 'Odometer'),
                MottoAction('expense', 'Pengeluaran'),
              ],
      );
    }

    // Frekuensi / jeda / berapa lama sekali pengisian BBM.
    final asksFuelInterval = ((q.contains('lama') || q.contains('sering') || q.contains('sekali') || q.contains('interval') || q.contains('jeda') || q.contains('often') || q.contains('every') || q.contains('kapan')) &&
            (q.contains('pengisian') || q.contains('isi') || q.contains('bbm') || q.contains('bensin') || q.contains('solar') || q.contains('refuel') || q.contains('fill'))) ||
        q.contains('frekuensi bbm');
    if (asksFuelInterval) {
      final fills = data.where((r) => r['kind'] == 'fuel').toList()
        ..sort((a, b) => '${a['date']}'.compareTo('${b['date']}'));
      if (fills.isEmpty) {
        return Answer(
          isEn
              ? 'There are no fuel logs yet to calculate refueling intervals.'
              : 'Belum ada catatan pengisian BBM untuk menghitung jeda waktu pengisian.',
          const [],
          actions: [MottoAction('fuel', isEn ? 'Add Fuel' : 'Catat Isi BBM')],
        );
      }
      if (fills.length == 1) {
        final f = fills.first;
        final amt = ((f['amount'] as num?) ?? 0).toStringAsFixed(0);
        return Answer(
          isEn
              ? 'Only 1 fuel fill recorded so far (${f['date']}, Rp$amt). Log at least 2 fills so I can calculate how often you refuel.'
              : 'Baru tercatat 1 kali pengisian BBM (${f['date']}, Rp$amt). Catat minimal 2 kali pengisian agar saya bisa menghitung rata-rata jeda hari dan jarak pengisian.',
          _cite(fills),
          actions: [MottoAction('fuel', isEn ? 'Add Fuel' : 'Catat Isi BBM')],
        );
      }
      var totalDays = 0;
      var intervals = 0;
      var totalKm = 0.0;
      var kmIntervals = 0;
      for (var i = 1; i < fills.length; i++) {
        final d0 = DateTime.tryParse('${fills[i - 1]['date']}');
        final d1 = DateTime.tryParse('${fills[i]['date']}');
        if (d0 != null && d1 != null) {
          totalDays += d1.difference(d0).inDays.abs();
          intervals++;
        }
        final o0 = (fills[i - 1]['odometer'] as num?)?.toDouble();
        final o1 = (fills[i]['odometer'] as num?)?.toDouble();
        if (o0 != null && o1 != null && o1 > o0) {
          totalKm += (o1 - o0);
          kmIntervals++;
        }
      }
      final avgDays = intervals > 0 ? (totalDays / intervals) : 0.0;
      final avgDaysRounded = avgDays.round();
      final kmNote = kmIntervals > 0
          ? (isEn
              ? ' (about ${(totalKm / kmIntervals).round()} km apart)'
              : ' (rata-rata ${(totalKm / kmIntervals).round()} km antar pengisian)')
          : '';
      final lastDate = DateTime.tryParse('${fills.last['date']}');
      final nextDateStr = (lastDate != null && avgDaysRounded > 0)
          ? lastDate.add(Duration(days: avgDaysRounded)).toIso8601String().substring(0, 10)
          : null;
      final nextHint = nextDateStr == null
          ? ''
          : (isEn ? ' Estimated next fill: $nextDateStr.' : ' Perkiraan isi berikutnya: $nextDateStr.');

      if (avgDays <= 0) {
        return Answer(
          isEn
              ? '${fills.length} fuel fills are on the same date (${fills.last['date']})$kmNote.'
              : 'Tercatat ${fills.length} pengisian BBM pada tanggal yang sama (${fills.last['date']})$kmNote.',
          _cite(fills),
        );
      }
      return Answer(
        isEn
            ? 'You refuel roughly every ${avgDays.toStringAsFixed(1)} days$kmNote across ${fills.length} logs.$nextHint'
            : 'Rata-rata pengisian BBM setiap ${avgDays.toStringAsFixed(1)} hari sekali$kmNote dari ${fills.length} catatan.$nextHint',
        _cite(fills),
      );
    }

    // Efisiensi BBM / boros / irit.
    if (q.contains('efisiensi') || q.contains('konsumsi') || q.contains('boros') || q.contains('irit') || q.contains('km/l') || q.contains('efficiency')) {
      final fills = data.where((r) => r['kind'] == 'fuel').toList()
        ..sort((a, b) => '${a['date']}'.compareTo('${b['date']}'));
      if (fills.length < 2) {
        return Answer(
          isEn
              ? 'Log at least 2 fuel fills with odometer readings to calculate fuel efficiency.'
              : 'Catat minimal 2 pengisian BBM dengan angka odometer untuk menghitung efisiensi km/L.',
          _cite(fills),
        );
      }
      final firstOdo = (fills.first['odometer'] as num?)?.toDouble() ?? 0;
      final lastOdo = (fills.last['odometer'] as num?)?.toDouble() ?? 0;
      final dist = (lastOdo - firstOdo).clamp(0, 9999999);
      return Answer(
        isEn
            ? 'Distance tracked across ${fills.length} fuel fills: ${dist.round()} km (check the Insight tab for exact km/L).'
            : 'Jarak antar ${fills.length} pengisian BBM tercatat ${dist.round()} km (lihat tab Insight untuk rincian km/L).',
        _cite(fills),
      );
    }

    // Servis / perawatan.
    if (q.contains('servis') ||
        q.contains('rawat') ||
        q.contains('bengkel') ||
        q.contains('oli') ||
        q.contains('service') ||
        q.contains('maintenance')) {
      final items = data.where((r) => r['kind'] == 'maintenance').toList();
      if (items.isEmpty) {
        return Answer(
          isEn ? 'No maintenance records yet.' : 'Belum ada catatan servis atau perawatan.',
          const [],
          actions: [MottoAction('maintenance', isEn ? 'Log Service' : 'Catat Perawatan')],
        );
      }
      final total = items.fold<double>(0, (s, r) => s + ((r['amount'] as num?) ?? 0));
      return Answer(
        isEn
            ? 'Total service cost: Rp${total.toStringAsFixed(0)} across ${items.length} records.'
            : 'Total biaya servis: Rp${total.toStringAsFixed(0)} dari ${items.length} catatan.',
        _cite(items),
      );
    }

    // BBM / bensin / solar / pengisian umum.
    if (q.contains('bbm') ||
        q.contains('bensin') ||
        q.contains('solar') ||
        q.contains('pertalite') ||
        q.contains('pertamax') ||
        q.contains('pengisian') ||
        q.contains('fuel') ||
        q.contains('gas')) {
      final items = data.where((r) => r['kind'] == 'fuel').toList();
      if (items.isEmpty) {
        return Answer(
          isEn ? 'No fuel logs yet.' : 'Belum ada catatan pengisian BBM.',
          const [],
          actions: [MottoAction('fuel', isEn ? 'Add Fuel' : 'Isi BBM sekarang')],
        );
      }
      final total = items.fold<double>(0, (s, r) => s + ((r['amount'] as num?) ?? 0));
      return Answer(
        isEn
            ? 'Total fuel spending: Rp${total.toStringAsFixed(0)} across ${items.length} fills.'
            : 'Total pengeluaran BBM: Rp${total.toStringAsFixed(0)} dari ${items.length} pengisian.',
        _cite(items),
      );
    }

    // Pajak / STNK.
    if (q.contains('pajak') || q.contains('stnk') || q.contains('tax')) {
      final items = data.where((r) => r['kind'] == 'tax').toList();
      if (items.isEmpty) {
        return Answer(
          isEn ? 'No tax payments recorded yet.' : 'Belum ada catatan pembayaran pajak.',
          const [],
          actions: [MottoAction('tax', isEn ? 'Log Tax' : 'Catat Pajak')],
        );
      }
      final total = items.fold<double>(0, (s, r) => s + ((r['amount'] as num?) ?? 0));
      return Answer(
        isEn
            ? '${items.length} tax payments recorded totaling Rp${total.toStringAsFixed(0)}.'
            : 'Tercatat ${items.length} pembayaran pajak dengan total Rp${total.toStringAsFixed(0)}.',
        _cite(items),
      );
    }

    // Pengingat / jadwal.
    if (q.contains('pengingat') || q.contains('reminder') || q.contains('jadwal') || q.contains('jatuh tempo') || q.contains('due')) {
      final pending = remList.where((r) {
        final inner = (r['reminder'] as Map<String, dynamic>?) ?? r;
        return inner['completed_at'] == null;
      }).toList();
      if (pending.isEmpty) {
        return Answer(
          isEn ? 'No active reminders right now.' : 'Tidak ada pengingat aktif saat ini.',
          const [],
          actions: [MottoAction('reminder', isEn ? 'Manage Reminders' : 'Kelola Pengingat')],
        );
      }
      final preview = pending.take(3).map((r) {
        final inner = (r['reminder'] as Map<String, dynamic>?) ?? r;
        final days = r['days_left'];
        final suffix = days is num ? (isEn ? ' ($days days)' : ' ($days hari)') : '';
        return '${inner['title']}$suffix';
      }).join(', ');
      return Answer(
        isEn
            ? 'There are ${pending.length} active reminders: $preview.'
            : 'Ada ${pending.length} pengingat aktif: $preview.',
        const [],
        actions: [MottoAction('reminder', isEn ? 'View Reminders' : 'Lihat Pengingat')],
      );
    }

    // Dokumen.
    if (q.contains('dokumen') || q.contains('bpkb') || q.contains('asuransi') || q.contains('garansi') || q.contains('document')) {
      final items = data.where((r) => r['kind'] == 'document').toList();
      if (items.isEmpty) {
        return Answer(
          isEn ? 'No saved vehicle documents yet.' : 'Belum ada dokumen kendaraan yang tersimpan.',
          const [],
          actions: [MottoAction('document', isEn ? 'Add Document' : 'Tambah Dokumen')],
        );
      }
      return Answer(
        isEn
            ? '${items.length} documents saved: ${items.take(3).map((r) => r['title'] ?? 'Document').join(', ')}.'
            : 'Tersimpan ${items.length} dokumen: ${items.take(3).map((r) => r['title'] ?? 'Dokumen').join(', ')}.',
        _cite(items),
      );
    }

    // Odometer / jarak / km.
    if (q.contains('odometer') || q.contains('km') || q.contains('kilometer') || q.contains('jarak') || q.contains('mileage') || q.contains('distance')) {
      final items = data.where((r) => r['odometer'] != null).toList();
      if (items.isEmpty) {
        if (vList.isNotEmpty) {
          final v = vList.first;
          final cur = (v['current_odometer'] as num?) ?? (v['initial_odometer'] as num?) ?? 0;
          return Answer(
            isEn
                ? '${v['model'] ?? 'Vehicle'} odometer is ${cur.toStringAsFixed(0)} km (initial garage reading).'
                : 'Odometer kendaraan ${v['model'] ?? ''} tercatat ${cur.toStringAsFixed(0)} km (dari data awal garasi).',
            const [],
          );
        }
        return Answer(isEn ? 'No odometer logs yet.' : 'Belum ada catatan odometer.', const []);
      }
      final last = items.reduce((a, b) {
        final oa = (a['odometer'] ?? 0) as num;
        final ob = (b['odometer'] ?? 0) as num;
        if (oa != ob) return oa > ob ? a : b;
        return a['kind'] == 'odometer' ? a : b;
      });
      final odoText = _fmtOdo(last['odometer']);
      return Answer(
        isEn
            ? 'Latest odometer recorded: $odoText km on ${last['date']}.'
            : 'Odometer terakhir tercatat $odoText km pada ${last['date']}.',
        _cite([last]),
      );
    }

    // Semua pengeluaran / biaya.
    if (q.contains('pengeluaran') ||
        q.contains('biaya') ||
        q.contains('uang') ||
        q.contains('total') ||
        q.contains('tol') ||
        q.contains('parkir') ||
        q.contains('cuci') ||
        q.contains('expense') ||
        q.contains('cost') ||
        q.contains('spent') ||
        q.contains('spending')) {
      final onlyOther = q.contains('tol') || q.contains('parkir') || q.contains('cuci') || q.contains('lain');
      final items = data.where((r) {
        if (r['amount'] == null) return false;
        return !onlyOther || r['kind'] == 'expense';
      }).toList();
      final total = items.fold<double>(0, (s, r) => s + ((r['amount'] as num?) ?? 0));
      if (isEn) {
        return Answer(
          '${onlyOther ? 'Other expenses' : 'Total spending'}: Rp${total.toStringAsFixed(0)} across ${items.length} records.',
          _cite(items),
        );
      }
      final label = onlyOther ? 'Total pengeluaran lain' : 'Total semua pengeluaran';
      return Answer(
        '$label: Rp${total.toStringAsFixed(0)} dari ${items.length} catatan.',
        _cite(items),
      );
    }

    // Info kendaraan di garasi.
    if (q.contains('kendaraan') || q.contains('mobil') || q.contains('motor') || q.contains('garasi') || q.contains('vehicle') || q.contains('garage')) {
      if (vList.isEmpty) {
        return Answer(
          isEn ? 'No vehicles in your garage yet.' : 'Belum ada kendaraan di garasi.',
          const [],
          actions: [MottoAction('add_vehicle', isEn ? 'Add Vehicle' : 'Tambah Kendaraan')],
        );
      }
      final names = vList.map((v) {
        final odo = (v['current_odometer'] as num?)?.toStringAsFixed(0) ?? '0';
        return '${v['brand']} ${v['model']} ($odo km)';
      }).join(', ');
      return Answer(
        isEn ? 'Registered vehicles (${vList.length}): $names.' : 'Kendaraan terdaftar (${vList.length}): $names.',
        const [],
      );
    }

    // Catatan terbaru.
    if (q.contains('terakhir') || q.contains('baru') || q.contains('riwayat') || q.contains('recent') || q.contains('latest') || q.contains('history')) {
      final items = data.take(3).toList();
      if (items.isEmpty) return Answer(isEn ? 'No records yet.' : 'Belum ada catatan.', const []);
      return Answer(
        isEn
            ? 'Recent records: ${items.map((r) => r['title'] ?? r['kind']).join(', ')}.'
            : 'Catatan terbaru: ${items.map((r) => r['title'] ?? r['kind']).join(', ')}.',
        _cite(items),
      );
    }

    return Answer(
      isEn
          ? 'I did not understand that yet. Motto works 100% locally on your device.\n'
              'Try asking: "How much spent on fuel?", "How often do I refuel?", "Total service cost?", "Latest odometer?", or "Log fuel".'
          : 'Saya belum paham pertanyaan itu. Motto berjalan 100% lokal di perangkatmu.\n'
              'Coba tanya: "Berapa pengeluaran BBM?", "Berapa lama sekali pengisian BBM?", "Total biaya servis?", "Odometer terakhir?", atau "Catat isi bensin".',
      const [],
    );
  }

  static String _fmtOdo(dynamic value) {
    final n = value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
    return n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(1);
  }

  static int? _detectVehicleId(String q, List<Map<String, dynamic>> vehicles) {
    if (vehicles.isEmpty || q.contains('semua') || q.contains('all vehicle')) return null;

    bool hasWord(String term) {
      if (term.length < 3) return false;
      final escaped = RegExp.escape(term);
      return RegExp('(^|[^a-z0-9])$escaped([^a-z0-9]|\$)').hasMatch(q);
    }

    final exactMatches = <int>{};
    for (final v in vehicles) {
      final id = (v['id'] as num?)?.toInt();
      if (id == null) continue;
      for (final raw in [v['nickname'], v['model'], v['brand'], v['plate']]) {
        final term = '${raw ?? ''}'.trim().toLowerCase();
        if (hasWord(term)) {
          exactMatches.add(id);
          break;
        }
      }
    }
    if (exactMatches.length == 1) return exactMatches.first;

    final tokenMatches = <int>{};
    for (final v in vehicles) {
      final id = (v['id'] as num?)?.toInt();
      if (id == null) continue;
      for (final raw in [v['nickname'], v['model']]) {
        final tokens = '${raw ?? ''}'.trim().toLowerCase().split(RegExp(r'[\s\-_]+'));
        if (tokens.any(hasWord)) {
          tokenMatches.add(id);
          break;
        }
      }
    }
    return tokenMatches.length == 1 ? tokenMatches.first : null;
  }

  static bool _looksEnglish(String q) =>
      q.contains('how ') ||
      q.contains('what ') ||
      q.contains('fuel') ||
      q.contains('service') ||
      q.contains('expense') ||
      q.contains('reminder') ||
      q.contains('latest') ||
      q.contains('refuel');

  static List<String> _cite(List<Map<String, dynamic>> rows) => rows
      .take(5)
      .map((r) => 'Riwayat #${r['id']} · ${r['date']} · ${r['kind']}')
      .toList();
}

class MottoAction {
  final String kind;
  final String label;
  const MottoAction(this.kind, this.label);
}

class Answer {
  final String text;
  final List<String> sources;
  final List<MottoAction> actions;
  const Answer(this.text, this.sources, {this.actions = const []});
}
