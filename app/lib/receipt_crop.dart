import 'dart:ui';

/// Crop struk wajib (spec §4 scan): batas area crop selalu di dalam gambar.
/// Helper murni — tidak bergantung plugin native.

Rect clampCrop(double x, double y, double w, double h, Rect crop) {
  final left = crop.left.clamp(x, x + w);
  final top = crop.top.clamp(y, y + h);
  final right = crop.right.clamp(left, x + w);
  final bottom = crop.bottom.clamp(top, y + h);
  return Rect.fromLTRB(left, top, right, bottom);
}

bool cropAreaIsValid(Rect r, {double minWidth = 1, double minHeight = 1}) =>
    r.width >= minWidth && r.height >= minHeight;
