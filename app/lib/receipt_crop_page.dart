import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'receipt_crop.dart';

/// Crop struk wajib sebelum OCR (spec §4). Area bisa digeser/diubah dengan drag
/// dua sudut; implementasi awal pakai area penuh yang bisa dikecilkan via drag.
class ReceiptCropPage extends StatefulWidget {
  final Uint8List imageBytes;
  final ValueChanged<Uint8List> onCropped;
  const ReceiptCropPage({super.key, required this.imageBytes, required this.onCropped});

  @override
  State<ReceiptCropPage> createState() => _ReceiptCropPageState();
}

class _ReceiptCropPageState extends State<ReceiptCropPage> {
  ui.Image? _image;
  Rect? _crop;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final codec = await ui.instantiateImageCodec(widget.imageBytes);
    final frame = await codec.getNextFrame();
    if (!mounted) return;
    setState(() {
      _image = frame.image;
      _crop = Rect.fromLTWH(0, 0, frame.image.width.toDouble(), frame.image.height.toDouble());
      _busy = false;
    });
  }

  Future<void> _confirm() async {
    final img = _image;
    final r = _crop;
    if (img == null || r == null || !cropAreaIsValid(r)) return;
    final clamped = clampCrop(0, 0, img.width.toDouble(), img.height.toDouble(), r);
    final rec = ui.PictureRecorder();
    final c = ui.Canvas(rec);
    c.drawImageRect(img, clamped,
        Rect.fromLTWH(0, 0, clamped.width, clamped.height), ui.Paint());
    final cropped = await rec.endRecording().toImage(
        clamped.width.round(), clamped.height.round());
    final byteData = await cropped.toByteData(format: ui.ImageByteFormat.png);
    if (!mounted || byteData == null) return;
    widget.onCropped(byteData.buffer.asUint8List());
  }

  void _onPan(DragUpdateDetails d) {
    final img = _image;
    if (img == null) return;
    setState(() {
      final c = _crop ?? Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
      _crop = Rect.fromLTWH(
        (c.left + d.delta.dx).clamp(0.0, img.width - 20.0),
        (c.top + d.delta.dy).clamp(0.0, img.height - 20.0),
        c.width, c.height);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pilih area struk')),
    body: _busy
        ? const Center(child: CircularProgressIndicator())
        : Column(children: [
            Expanded(child: Center(child: GestureDetector(
              onPanUpdate: _onPan,
              child: CustomPaint(painter: _CropPainter(_image!, _crop!),
                child: const SizedBox.expand()),
            ))),
            Padding(padding: const EdgeInsets.all(16), child: FilledButton.icon(
              onPressed: _confirm, icon: const Icon(Icons.crop_rounded),
              label: const Text('Gunakan area ini'))),
          ]),
  );
}

class _CropPainter extends CustomPainter {
  final ui.Image image;
  final Rect crop;
  _CropPainter(this.image, this.crop);
  @override
  void paint(Canvas canvas, Size size) {
    final src = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    final scale = size.width / src.width;
    final dst = Rect.fromLTWH(0, 0, src.width * scale, src.height * scale);
    canvas.drawImageRect(image, src, dst, Paint());
    final r = Rect.fromLTWH(crop.left * scale, crop.top * scale,
        crop.width * scale, crop.height * scale);
    canvas.drawRect(r, Paint()
      ..style = PaintingStyle.stroke..strokeWidth = 3..color = const Color(0xFF1B4FD8));
    canvas.drawRect(r, Paint()..color = const Color(0x221B4FD8));
  }
  @override
  bool shouldRepaint(_CropPainter old) => old.crop != crop || old.image != image;
}
