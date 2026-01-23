import 'package:flutter_test/flutter_test.dart';
import 'package:vera/attachment_rules.dart';

void main() {
  test('sizeLabel formats bytes, KB, MB', () {
    expect(sizeLabel(500), '500 B');
    expect(sizeLabel(1024), '1 KB');
    expect(sizeLabel(2 * 1024 * 1024), '2.0 MB');
  });

  test('mimeFor maps extension to supported MIME', () {
    expect(mimeFor('a.jpg'), 'image/jpeg');
    expect(mimeFor('A.PNG'), 'image/png');
    expect(mimeFor('struk.PDF'), 'application/pdf');
    expect(mimeFor('x.gif'), isNull);
  });

  test('batas ukuran: foto 10 MB, PDF 15 MB (spec §6)', () {
    expect(maxAttachmentBytes('image/jpeg'), 10 * 1024 * 1024);
    expect(maxAttachmentBytes('image/png'), 10 * 1024 * 1024);
    expect(maxAttachmentBytes('application/pdf'), 15 * 1024 * 1024);
    // MIME tak dikenal → pakai batas foto (terkecil).
    expect(maxAttachmentBytes('other/thing'), 10 * 1024 * 1024);
  });

  test('attachmentOk: tolak nol, negatif, dan lewat batas per MIME', () {
    expect(attachmentOk(0, 'image/jpeg'), isFalse);
    expect(attachmentOk(-1, 'image/jpeg'), isFalse);
    expect(attachmentOk(10 * 1024 * 1024, 'image/jpeg'), isTrue);
    expect(attachmentOk(10 * 1024 * 1024 + 1, 'image/jpeg'), isFalse);
    expect(attachmentOk(15 * 1024 * 1024, 'application/pdf'), isTrue);
    expect(attachmentOk(11 * 1024 * 1024, 'application/pdf'), isTrue);
  });
}
