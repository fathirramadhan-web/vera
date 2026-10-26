import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';
import 'locale_store.dart';
import 'receipt_crop_page.dart';
import 'receipt_parser.dart';
import 'theme.dart';
import 'widgets/vera_widgets.dart';

/// Bottom sheet Pindai Struk (`40_scan_guide.png`): Kamera, Galeri, dan Panduan pemindaian.
Future<Map<String, dynamic>?> showScanReceiptSheet(
  BuildContext context, {
  required LocaleController locale,
}) async {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Pindai struk', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                      SizedBox(height: 2),
                      Text('Foto struk SPBU atau servis, form terisi otomatis.',
                          style: TextStyle(fontSize: 12.5, color: Colors.grey)),
                    ],
                  ),
                ),
                VeraMascot(pose: MottoPose.wave, size: 58),
              ],
            ),
            const SizedBox(height: 14),
            VeraCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              onTap: () async {
                final res = await Navigator.of(ctx).push<Map<String, dynamic>>(
                  MaterialPageRoute(builder: (_) => ScanPage(locale: locale, initialTab: 1)),
                );
                if (ctx.mounted) Navigator.pop(ctx, res);
              },
              child: const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.camera_alt_outlined, color: VeraColors.primary),
                title: Text('Foto sekarang', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Buka kamera'),
                trailing: Icon(Icons.chevron_right),
              ),
            ),
            const SizedBox(height: 10),
            VeraCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              onTap: () async {
                final res = await Navigator.of(ctx).push<Map<String, dynamic>>(
                  MaterialPageRoute(builder: (_) => ScanPage(locale: locale, initialTab: 1, useGallery: true)),
                );
                if (ctx.mounted) Navigator.pop(ctx, res);
              },
              child: const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.photo_library_outlined, color: VeraColors.primary),
                title: Text('Dari Galeri', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Struk yang sudah difoto'),
                trailing: Icon(Icons.chevron_right),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: TextButton(
                onPressed: () => showDialog<void>(
                  context: ctx,
                  builder: (_) => AlertDialog(
                    title: const Text('Panduan pemindaian'),
                    content: const Text(
                      '1. Pastikan struk terlihat utuh dan terang.\n'
                      '2. Hindari bayangan atau tangan menutupi angka.\n'
                      '3. Potong (crop) bagian struk sebelum diproses.\n'
                      '4. Periksa kembali angka hasil pindai sebelum menyimpan.',
                    ),
                    actions: [
                      FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Mengerti')),
                    ],
                  ),
                ),
                child: const Text('Panduan pemindaian', style: TextStyle(color: VeraColors.primary, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Pemindai dua mode: QR (langsung dari kamera) dan struk (foto → crop wajib → OCR lokal).
class ScanPage extends StatefulWidget {
  final LocaleController locale;
  final int initialTab;
  final bool useGallery;
  const ScanPage({super.key, required this.locale, this.initialTab = 0, this.useGallery = false});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _scanner = MobileScannerController();
  final _recognizer = TextRecognizer();
  String? _raw;
  Map<String, dynamic>? _prefill;
  String? _scannerError;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
    if (widget.useGallery) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scanReceipt(ImageSource.gallery));
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _scanner.dispose();
    _recognizer.close();
    super.dispose();
  }

  void _use(String raw, Map<String, dynamic> prefill) => setState(() {
        _raw = raw;
        _prefill = prefill;
      });

  Future<void> _scanReceipt(ImageSource source) async {
    final picker = ImagePicker();
    final x = await picker.pickImage(source: source, imageQuality: 85);
    if (x == null || !mounted) return;
    final bytes = await File(x.path).readAsBytes();
    if (!mounted) return;
    final cropped = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(
        builder: (_) => ReceiptCropPage(imageBytes: bytes, onCropped: (b) => Navigator.of(context).pop(b)),
      ),
    );
    if (cropped == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final dir = await getTemporaryDirectory();
      final tmp = File('${dir.path}/vera-crop-${DateTime.now().millisecondsSinceEpoch}.png');
      await tmp.writeAsBytes(cropped);
      final text = (await _recognizer.processImage(InputImage.fromFilePath(tmp.path))).text;
      _use(text, ReceiptParser.receiptPrefill(text));
    } catch (e) {
      if (mounted) showVeraSnack(context, '${tr('Gagal membaca struk', widget.locale.locale)}: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(tr('Pindai', widget.locale.locale)),
          bottom: TabBar(controller: _tabs, tabs: const [Tab(text: 'QR'), Tab(text: 'Struk')]),
        ),
        body: TabBarView(
          controller: _tabs,
          children: [
            Column(
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      MobileScanner(
                        controller: _scanner,
                        onDetect: (capture) {
                          if (_scannerError != null && mounted) setState(() => _scannerError = null);
                          final raw = capture.barcodes.firstOrNull?.rawValue;
                          if (raw != null && _raw == null) _use(raw, ReceiptParser.qrPayload(raw));
                        },
                        onDetectError: (err, _) {
                          if (!mounted) return;
                          final msg = '$err';
                          if (_scannerError != msg) setState(() => _scannerError = msg);
                        },
                        errorBuilder: (_, error, __) => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              widget.locale.locale == 'en'
                                  ? 'QR scanner unavailable: ${error.errorDetails?.message ?? error.errorCode.name}'
                                  : 'Pemindai QR belum siap: ${error.errorDetails?.message ?? error.errorCode.name}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.grey),
                            ),
                          ),
                        ),
                      ),
                      if (_scannerError != null)
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 12,
                          child: Material(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              child: Text(
                                widget.locale.locale == 'en'
                                    ? 'Preparing QR module from Google Play Services...'
                                    : 'Menyiapkan modul QR Google Play Services...',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white, fontSize: 12),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                _result(),
              ],
            ),
            Column(
              children: [
                Expanded(
                  child: Center(
                    child: _busy
                        ? const CircularProgressIndicator()
                        : const VeraMascot(pose: MottoPose.wave, size: 140),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _scanReceipt(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt),
                          label: Text(tr('Ambil foto struk', widget.locale.locale)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: () => _scanReceipt(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Galeri'),
                      ),
                    ],
                  ),
                ),
                _result(),
              ],
            ),
          ],
        ),
      );

  Widget _result() {
    if (_prefill == null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(tr('Arahkan kamera ke QR atau foto struk.', widget.locale.locale)),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: VeraColors.primarySoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Hasil — periksa sebelum dipakai', widget.locale.locale),
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_raw != null) Text(_raw!, maxLines: 3, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 8),
          Text(_prefill.toString()),
          const SizedBox(height: 12),
          Row(
            children: [
              FilledButton(
                onPressed: () => Navigator.pop(context, _prefill),
                child: Text(tr('Pakai isian ini', widget.locale.locale)),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => setState(() {
                  _raw = null;
                  _prefill = null;
                }),
                child: Text(tr('Ulangi', widget.locale.locale)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
