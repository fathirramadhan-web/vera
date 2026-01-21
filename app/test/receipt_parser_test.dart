import 'package:flutter_test/flutter_test.dart';
import 'package:vera/receipt_parser.dart';

void main() {
  test('ekstrak struk bensin lengkap', () {
    final text = 'SPBU 31\n20,5 Liter\nODOMETER 12500 km\nTANGGAL 20/01/2026\nTOTAL Rp 250.000';
    final p = ReceiptParser.receiptPrefill(text);
    expect(p['liters'], 20.5);
    expect(p['odometer'], 12500);
    expect(p['amount'], 250000);
    expect(p['date'], '2026-01-20');
  });

  test('format rupiah tanpa titik', () {
    expect(ReceiptParser.amount('TOTAL Rp 250000'), 250000);
  });

  test('QR JSON dibatasi kunci dikenal', () {
    final p = ReceiptParser.qrPayload('{"kind":"fuel","amount":100000,"rahasia":"x"}');
    expect(p['kind'], 'fuel');
    expect(p.containsKey('rahasia'), false);
  });

  test('QR bukan JSON dibaca mentah', () {
    expect(ReceiptParser.qrPayload('INV/123')['raw'], 'INV/123');
  });

  test('teks tanpa angka aman', () {
    expect(ReceiptParser.receiptPrefill('struk kosong'), isEmpty);
  });
}
