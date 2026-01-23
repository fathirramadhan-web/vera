import 'package:flutter_test/flutter_test.dart';
import 'package:vera/export_rules.dart';

void main() {
  test('toCsv: header + baris, kolom aman dari koma', () {
    final rows = [
      {'kind': 'fuel', 'date': '2026-11-01', 'amount': 100000, 'vehicle': 'Avanza'},
      {'kind': 'servis', 'date': '2026-11-05', 'amount': 500000, 'vehicle': 'Brio, Ayu'},
    ];
    final csv = toCsv(rows);
    final lines = csv.split('\n');
    expect(lines[0], 'kind,date,amount,vehicle');
    expect(lines[1], 'fuel,2026-11-01,100000,Avanza');
    // kolom dengan koma dikutip
    expect(lines[2], 'servis,2026-11-05,500000,"Brio, Ayu"');
  });

  test('toCsv: string dengan tanda kutip di-escape ganda', () {
    final csv = toCsv([{'kind': 'x', 'vehicle': 'A"B'}]);
    expect(csv.split('\n')[1], 'x,"A""B"');
  });
}
