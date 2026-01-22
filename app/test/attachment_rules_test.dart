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

  test('maxAttachmentBytes is 20 MB', () => expect(maxAttachmentBytes, 20 * 1024 * 1024));
}
