import 'dart:convert';

/// Parser lokal untuk teks hasil scan (struk bensin atau payload QR).
/// Tidak memakai kamera/AI: hanya menormalkan teks/JSON menjadi isian
/// formulir yang bisa diedit user. Semua hasil wajib dikonfirmasi.
class ReceiptParser {
  /// Ambil angka rupiah dari teks struk: "Rp 250.000", "250000", "1.500.000".
  static double? amount(String text) {
    // Abaikan angka yang jelas odometer (diikuti km/kilometer).
    final cleaned = text.replaceAll(RegExp(r'\d{2,7}\s*(?:km|kilometer)', caseSensitive: false), '');
    final re = RegExp(r'(?:rp\.?\s*)?(\d{1,3}(?:[.,]\d{3})+|\d{3,})', caseSensitive: false);
    final matches = re.allMatches(cleaned).map((m) => m.group(1)!).toList();
    if (matches.isEmpty) return null;
    // Nilai terbesar biasanya total.
    final values = matches
        .map((s) => double.tryParse(s.replaceAll(RegExp(r'[.,]'), '')))
        .whereType<double>()
        .toList();
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a > b ? a : b);
  }

  /// Liter BBM: "20 L", "20,5 liter", "20.5L".
  static double? liters(String text) {
    final re = RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:l\b|lt\b|liter|litre)', caseSensitive: false);
    final m = re.firstMatch(text);
    return m == null ? null : double.tryParse(m.group(1)!.replaceAll(',', '.'));
  }

  /// Odometer: "odometer 12345", "12345 km".
  static double? odometer(String text) {
    final re = RegExp(r'(\d{2,7})\s*(?:km|kilometer)', caseSensitive: false);
    final m = re.firstMatch(text);
    return m == null ? null : double.tryParse(m.group(1)!);
  }

  /// Tanggal: 2026-01-20 atau 20/01/2026 atau 20-01-2026.
  static String? date(String text) {
    final iso = RegExp(r'(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
    if (iso != null) return iso.group(0);
    final dmy = RegExp(r'(\d{2})[/-](\d{2})[/-](\d{4})').firstMatch(text);
    if (dmy != null) return '${dmy.group(3)}-${dmy.group(2)}-${dmy.group(1)}';
    return null;
  }

  /// Parse payload QR berisi JSON `{kind, amount, liters, odometer, date}`.
  /// Mengembalikan map hanya untuk kunci yang dikenal.
  static Map<String, dynamic> qrPayload(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith('{')) return {'raw': trimmed};
    try {
      final obj = jsonDecode(trimmed);
      if (obj is! Map) return {'raw': trimmed};
      const allowed = {'kind', 'amount', 'liters', 'odometer', 'date', 'title', 'vehicle_id'};
      return {
        for (final e in obj.entries)
          if (allowed.contains(e.key)) e.key: e.value
      };
    } catch (_) {
      return {'raw': trimmed};
    }
  }

  /// Gabungkan hasil ekstraksi struk menjadi prefill formulir BBM.
  static Map<String, dynamic> receiptPrefill(String text) => {
    'amount': amount(text),
    'liters': liters(text),
    'odometer': odometer(text),
    'date': date(text),
  }..removeWhere((_, v) => v == null);
}
