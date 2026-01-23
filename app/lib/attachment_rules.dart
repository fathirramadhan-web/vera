/// Label ringkas untuk ukuran lampiran.
String sizeLabel(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Ekstensi → MIME yang diterima core.
String? mimeFor(String path) {
  final p = path.toLowerCase();
  if (p.endsWith('.jpg') || p.endsWith('.jpeg')) return 'image/jpeg';
  if (p.endsWith('.png')) return 'image/png';
  if (p.endsWith('.pdf')) return 'application/pdf';
  return null;
}

const int _photoMax = 10 * 1024 * 1024;
const int _pdfMax = 15 * 1024 * 1024;

/// Batas ukuran lampiran per MIME (spec §6/§4.9): foto 10 MB, PDF 15 MB.
int maxAttachmentBytes(String mime) =>
    mime == 'application/pdf' ? _pdfMax : _photoMax;

/// Validasi ukuran: > 0 dan tidak melebihi batas untuk MIME tersebut.
bool attachmentOk(int sizeBytes, String mime) =>
    sizeBytes > 0 && sizeBytes <= maxAttachmentBytes(mime);
