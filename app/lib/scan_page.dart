import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';
import 'receipt_crop_page.dart';
import 'receipt_parser.dart';
import 'locale_store.dart';

/// Pemindai dua mode: QR (langsung dari kamera) dan struk (foto → OCR lokal).
/// Hasil selalu dikembalikan sebagai prefill, tidak langsung menulis data.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key, required this.locale});
  final LocaleController locale;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _scanner = MobileScannerController();
  final _recognizer = TextRecognizer();
  String? _raw;
  Map<String, dynamic>? _prefill;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _scanner.dispose();
    _recognizer.close();
    super.dispose();
  }

  void _use(String raw, Map<String, dynamic> prefill) =>
      setState(() { _raw = raw; _prefill = prefill; });

  Future<void> _scanReceipt() async {
    final picker = ImagePicker();
    final x = await picker.pickImage(source: ImageSource.camera, imageQuality: 85);
    if (x == null) return;
    if (!mounted) return;
    final bytes = await File(x.path).readAsBytes();
    if (!mounted) return;
    final cropped = await Navigator.of(context).push<Uint8List>(MaterialPageRoute(
      builder: (_) => ReceiptCropPage(imageBytes: bytes, onCropped: (b) => Navigator.of(context).pop(b))));
    if (cropped == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final dir = await getTemporaryDirectory();
      final tmp = File('${dir.path}/vera-crop-${DateTime.now().millisecondsSinceEpoch}.png');
      await tmp.writeAsBytes(cropped);
      final text = (await _recognizer.processImage(InputImage.fromFilePath(tmp.path))).text;
      _use(text, ReceiptParser.receiptPrefill(text));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${tr('Gagal membaca struk', widget.locale.locale)}: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('Pindai', widget.locale.locale)), bottom: TabBar(controller: _tabs,
      tabs: const [Tab(text: 'QR'), Tab(text: 'Struk')])),
    body: TabBarView(controller: _tabs, children: [
      Column(children: [
        Expanded(child: MobileScanner(controller: _scanner, onDetect: (capture) {
          final raw = capture.barcodes.firstOrNull?.rawValue;
          if (raw != null && _raw == null) _use(raw, ReceiptParser.qrPayload(raw));
        })),
        _result(),
      ]),
      Column(children: [
        Expanded(child: Center(child: _busy
          ? const CircularProgressIndicator()
          : const Icon(Icons.receipt_long_outlined, size: 96, color: Colors.grey))),
        Padding(padding: const EdgeInsets.all(16), child: FilledButton.icon(
          onPressed: _scanReceipt, icon: const Icon(Icons.camera_alt), label: Text(tr('Ambil foto struk', widget.locale.locale)))),
        _result(),
      ]),
    ]),
  );

  Widget _result() {
    if (_prefill == null) return Padding(padding: const EdgeInsets.all(16), child: Text(tr('Arahkan kamera ke QR atau foto struk.', widget.locale.locale)));
    return Container(width: double.infinity, padding: const EdgeInsets.all(16), color: Colors.green.withValues(alpha: .08),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('Hasil — periksa sebelum dipakai', widget.locale.locale), style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (_raw != null) Text(_raw!, maxLines: 3, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 8),
        Text(_prefill.toString()),
        const SizedBox(height: 12),
        FilledButton(onPressed: () => Navigator.pop(context, _prefill), child: Text(tr('Pakai isian ini', widget.locale.locale))),
        TextButton(onPressed: () => setState(() { _raw = null; _prefill = null; }), child: Text(tr('Ulangi', widget.locale.locale))),
      ]));
  }
}
