import 'package:flutter/material.dart';
import '../theme.dart';

/// Format angka rupiah dengan pemisah titik ribuan.
String formatMoney(dynamic n, {String currency = 'IDR'}) {
  final val = (n as num?)?.round() ?? 0;
  if (currency == 'USD') {
    return '\$$val';
  }
  final s = val.abs().toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');
  return val < 0 ? '-Rp$s' : 'Rp$s';
}

/// Format rupiah ringkas untuk KPI card: "Rp450 rb", "Rp1,2 jt".
String formatMoneyCompact(dynamic n, {String currency = 'IDR'}) {
  final val = (n as num?)?.toDouble() ?? 0;
  if (currency == 'USD') return '\$${val.toStringAsFixed(0)}';
  if (val >= 1000000) {
    return 'Rp${(val / 1000000).toStringAsFixed(1).replaceAll('.', ',')} jt';
  }
  if (val >= 1000) {
    return 'Rp${(val / 1000).round()} rb';
  }
  return 'Rp${val.round()}';
}

/// Mengurai angka input pengguna: mendukung titik ribuan (`5.200`),
/// koma desimal (`4,5`), format campuran (`1.250,5`), serta desimal titik standar (`5520.0`, `4.25`).
double? parseNumericInput(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;
  if (s.contains('.') && s.contains(',')) {
    return double.tryParse(s.replaceAll('.', '').replaceAll(',', '.'));
  }
  if (s.contains(',')) {
    return double.tryParse(s.replaceAll(',', '.'));
  }
  if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(s)) {
    return double.tryParse(s.replaceAll('.', ''));
  }
  return double.tryParse(s);
}

/// Format angka kilometer dengan pemisah titik ribuan.
String formatKm(dynamic n, {String unit = 'km'}) {
  final val = (n as num?)?.round() ?? 0;
  final s = val.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');
  return '$s $unit';
}

const _monthsShortId = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
const _monthsShortEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monthsLongId = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
];
const _monthsLongEn = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];
const _daysId = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const _daysEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

String formatDateShort(String? iso, {String locale = 'id'}) {
  if (iso == null || iso.isEmpty) return '-';
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  final months = locale == 'en' ? _monthsShortEn : _monthsShortId;
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

String formatDateDayMonth(String? iso, {String locale = 'id'}) {
  if (iso == null || iso.isEmpty) return '-';
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  final months = locale == 'en' ? _monthsShortEn : _monthsShortId;
  return '${d.day} ${months[d.month - 1]}';
}

String formatMonthYear(String yyyyMm, {String locale = 'id'}) {
  final parts = yyyyMm.split('-');
  if (parts.length < 2) return yyyyMm;
  final y = parts[0];
  final m = int.tryParse(parts[1]) ?? 1;
  final months = locale == 'en' ? _monthsLongEn : _monthsLongId;
  return '${months[(m - 1).clamp(0, 11)]} $y';
}

String formatTodayHeader(DateTime now, {String locale = 'id'}) {
  final days = locale == 'en' ? _daysEn : _daysId;
  final months = locale == 'en' ? _monthsShortEn : _monthsShortId;
  return '${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]}';
}

String vehicleDisplayName(Map<String, dynamic> v) {
  final nick = v['nickname']?.toString().trim() ?? '';
  if (nick.isNotEmpty) return nick;
  return '${v['model'] ?? ''}'.trim().isNotEmpty ? '${v['model']}' : '${v['brand'] ?? 'Kendaraan'}';
}

String vehicleFullName(Map<String, dynamic> v) =>
    '${v['brand'] ?? ''} ${v['model'] ?? ''}'.trim();

/// Nama utama kendaraan: utamakan `nickname` jika ada, lalu `Brand Model`.
String vehicleTitleName(Map<String, dynamic> v) {
  final nick = v['nickname']?.toString().trim() ?? '';
  if (nick.isNotEmpty) return nick;
  final full = vehicleFullName(v);
  return full.isNotEmpty ? full : vehicleDisplayName(v);
}

/// Pose maskot Motto asli VERA.
enum MottoPose { wave, avatar, service, car, motorcycle }

/// Kembalikan pose maskot sesuai jenis kendaraan (`car` atau `motorcycle`).
MottoPose vehicleMascotPose(Map<String, dynamic>? v) =>
    v?['vehicle_type'] == 'motorcycle' ? MottoPose.motorcycle : MottoPose.car;

class VeraMascot extends StatelessWidget {
  final MottoPose pose;
  final double size;
  final bool circleAvatar;
  const VeraMascot({
    super.key,
    this.pose = MottoPose.wave,
    this.size = 72,
    this.circleAvatar = false,
  });

  String get _asset => switch (pose) {
    MottoPose.wave => 'assets/motto/motto_wave.png',
    MottoPose.avatar => 'assets/motto/motto_avatar.png',
    MottoPose.service => 'assets/motto/motto_service.png',
    MottoPose.car => 'assets/motto/motto_car.png',
    MottoPose.motorcycle => 'assets/motto/motto_moto.png',
  };

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(_asset, width: size, height: size, fit: BoxFit.contain);
    if (!circleAvatar) return img;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Theme.of(context).brightness == Brightness.dark
            ? VeraColors.primarySoftDark
            : VeraColors.primarySoft,
        border: Border.all(color: VeraColors.primary.withValues(alpha: 0.25), width: 1.5),
      ),
      child: ClipOval(child: Image.asset(_asset, fit: BoxFit.cover)),
    );
  }
}

/// Kartu permukaan standar VERA dengan sudut 22px & border halus.
class VeraCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final VoidCallback? onTap;
  final BorderSide? border;

  const VeraCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.color,
    this.onTap,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = color ?? (isDark ? VeraColors.surfaceDark : VeraColors.surfaceLight);
    final bd = border ?? BorderSide(color: isDark ? VeraColors.borderDark : VeraColors.borderLight);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
        border: Border.fromBorderSide(bd),
      ),
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
            ),
    );
  }
}

/// Header banner maskot Motto + speech bubble di atas halaman modul.
class MascotSpeechBanner extends StatelessWidget {
  final MottoPose pose;
  final Widget message;
  final double mascotSize;

  const MascotSpeechBanner({
    super.key,
    this.pose = MottoPose.wave,
    required this.message,
    this.mascotSize = 76,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        VeraMascot(pose: pose, size: mascotSize),
        const SizedBox(width: 12),
        Expanded(
          child: VeraCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: message,
          ),
        ),
      ],
    );
  }
}

/// Bar pemilih kendaraan di halaman modul ("Semua kendaraan · N catatan [Ganti v]").
class VehicleSelectorStrip extends StatelessWidget {
  final List<Map<String, dynamic>> vehicles;
  final int? selectedId;
  final int totalCount;
  final ValueChanged<int?> onChanged;
  final String locale;

  const VehicleSelectorStrip({
    super.key,
    required this.vehicles,
    required this.selectedId,
    required this.totalCount,
    required this.onChanged,
    this.locale = 'id',
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isEn = locale == 'en';
    final selected = selectedId == null
        ? null
        : vehicles.where((v) => v['id'] == selectedId).firstOrNull;
    final label = selected == null
        ? (isEn ? 'All vehicles' : 'Semua kendaraan')
        : vehicleDisplayName(selected);
    return VeraCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      onTap: () => _openPicker(context),
      child: Row(
        children: [
          VeraMascot(pose: vehicleMascotPose(selected), size: 32),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(
                  fontFamily: 'Sora',
                  fontSize: 13,
                  color: isDark ? VeraColors.textPrimaryDark : VeraColors.textPrimaryLight,
                ),
                children: [
                  TextSpan(text: label, style: const TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(
                    text: ' · $totalCount ${isEn ? 'records' : 'catatan'}',
                    style: TextStyle(
                      color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isDark ? VeraColors.primarySoftDark : VeraColors.primarySoft,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isEn ? 'Switch' : 'Ganti',
                  style: const TextStyle(
                    color: VeraColors.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(Icons.keyboard_arrow_down, size: 16, color: VeraColors.primary),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openPicker(BuildContext context) async {
    final isEn = locale == 'en';
    final res = await showModalBottomSheet<int?>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                isEn ? 'Select vehicle' : 'Pilih kendaraan',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: Icon(
                selectedId == null ? Icons.check_circle : Icons.radio_button_unchecked,
                color: selectedId == null ? VeraColors.primary : null,
              ),
              title: Text(isEn ? 'All vehicles' : 'Semua kendaraan'),
              onTap: () => Navigator.pop(context, -1),
            ),
            for (final v in vehicles)
              ListTile(
                leading: Icon(
                  selectedId == v['id'] ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: selectedId == v['id'] ? VeraColors.primary : null,
                ),
                title: Text(vehicleFullName(v)),
                subtitle: v['plate'] != null ? Text('${v['plate']}') : null,
                onTap: () => Navigator.pop(context, v['id'] as int),
              ),
          ],
        ),
      ),
    );
    if (res == null) return;
    onChanged(res == -1 ? null : res);
  }
}

/// Bar chart 6 bulan untuk halaman BBM, Odometer, dan Insight.
class SixMonthBarChart extends StatelessWidget {
  final List<(String label, double value)> data;
  final Color color;
  final String Function(double) valueFormatter;

  const SixMonthBarChart({
    super.key,
    required this.data,
    this.color = VeraColors.primary,
    required this.valueFormatter,
  });

  @override
  Widget build(BuildContext context) {
    final maxVal = data.fold<double>(0, (m, e) => e.$2 > m ? e.$2 : m);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 118,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < data.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (data[i].$2 > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            valueFormatter(data[i].$2),
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight,
                            ),
                          ),
                        ),
                      ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      height: maxVal <= 0 ? 4 : (data[i].$2 / maxVal * 70).clamp(4.0, 70.0),
                      decoration: BoxDecoration(
                        color: data[i].$2 > 0
                            ? color
                            : (isDark ? VeraColors.borderDark : VeraColors.borderLight),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      data[i].$1,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: i == data.length - 1 ? FontWeight.w700 : FontWeight.w500,
                        color: i == data.length - 1
                            ? (isDark ? VeraColors.textPrimaryDark : VeraColors.textPrimaryLight)
                            : (isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Floating snackbar bertema VERA dengan ikon maskot Motto.
void showVeraSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: VeraColors.slateDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      content: Row(
        children: [
          const VeraMascot(pose: MottoPose.avatar, size: 28, circleAvatar: true),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
          const Icon(Icons.check_circle_outline, color: VeraColors.accent, size: 18),
        ],
      ),
    ),
  );
}
