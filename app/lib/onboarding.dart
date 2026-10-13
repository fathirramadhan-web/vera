import 'package:flutter/material.dart';
import 'locale_store.dart';
import 'theme.dart';
import 'widgets/vera_widgets.dart';

/// Onboarding percakapan 8 langkah bersama Motto (meniru & menyempurnakan alur base app).
class OnboardingPage extends StatefulWidget {
  final ThemeController theme;
  final LocaleController locale;
  final AppPrefsController prefs;
  final Future<bool> Function()? onRestoreBackup;

  const OnboardingPage({
    super.key,
    required this.theme,
    required this.locale,
    required this.prefs,
    this.onRestoreBackup,
  });

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  int _step = 1; // 1..8
  final _nameCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  String _startMode = 'fresh';
  String _themeChoice = 'Terang';
  String _langChoice = 'Indonesia';
  String _userName = '';
  String _currencyChoice = 'Rupiah (IDR)';
  String _unitChoice = 'Kilometer (km)';
  int _leadDays = 7;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _advance(int next) {
    setState(() => _step = next);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _finish() async {
    await widget.prefs.setLeadDays(_leadDays);
    await widget.prefs.markOnboardingSeen();
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      const VeraMascot(pose: MottoPose.avatar, size: 42, circleAvatar: true),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Motto', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                          Text(
                            _step == 1 ? 'Asisten VERA' : 'Langkah $_step dari 8',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? VeraColors.textSecondaryDark : VeraColors.textSecondaryLight,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: _step == 1 ? 0.05 : _step / 8,
                      minHeight: 4,
                      backgroundColor: isDark ? VeraColors.borderDark : VeraColors.borderLight,
                      valueColor: const AlwaysStoppedAnimation(VeraColors.primary),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _step == 1
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const VeraMascot(pose: MottoPose.wave, size: 170),
                            const SizedBox(height: 20),
                            VeraCard(
                              child: RichText(
                                text: TextSpan(
                                  style: TextStyle(
                                    fontFamily: 'Sora',
                                    fontSize: 15,
                                    height: 1.45,
                                    color: isDark ? VeraColors.textPrimaryDark : VeraColors.textPrimaryLight,
                                  ),
                                  children: const [
                                    TextSpan(text: 'Halo, aku Motto! ', style: TextStyle(fontWeight: FontWeight.w700)),
                                    TextSpan(
                                      text: 'Aku asisten VERA. Aku bantu catat BBM, servis, dan pengeluaran kendaraanmu. Boleh kenalan dulu?',
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                      children: [
                        _botBubble('Halo, aku Motto! Boleh kenalan dulu?'),
                        _userBubble('Hai Motto, ayo mulai', stepIndex: 1),
                        if (_step >= 2) ...[
                          _botBubble(
                            _step == 2
                                ? 'Kamu sudah punya data VERA sebelumnya? Kalau ada file backup, aku pulihkan semuanya.'
                                : 'Kamu sudah punya data sebelumnya?',
                          ),
                          if (_step > 2)
                            _userBubble(
                              _startMode == 'fresh' ? 'Mulai dari awal' : 'Pulihkan dari backup',
                              stepIndex: 2,
                            ),
                        ],
                        if (_step >= 3) ...[
                          _botBubble(
                            _step == 3
                                ? 'Oke, mulai dari awal. Kamu lebih suka tampilan terang, gelap, atau ikut HP? Bisa diubah kapan saja di Pengaturan.'
                                : 'Terang, gelap, atau ikut HP?',
                          ),
                          if (_step > 3) _userBubble(_themeChoice, stepIndex: 3),
                        ],
                        if (_step >= 4) ...[
                          _botBubble(_step == 4 ? 'Sip. Mau ngobrol pakai bahasa apa?' : 'Mau ngobrol pakai bahasa apa?'),
                          if (_step > 4) _userBubble(_langChoice, stepIndex: 4),
                        ],
                        if (_step >= 5) ...[
                          _botBubble(
                            _step == 5
                                ? 'Aku harus panggil kamu siapa? Nama ini aku pakai untuk menyapamu di Beranda.'
                                : 'Aku harus panggil kamu siapa?',
                          ),
                          if (_step > 5) _userBubble(_userName, stepIndex: 5),
                        ],
                        if (_step >= 6) ...[
                          _botBubble(
                            _step == 6
                                ? 'Halo, $_userName! Biaya BBM dan servis mau dicatat pakai mata uang apa?'
                                : 'Mau dicatat pakai mata uang apa?',
                          ),
                          if (_step > 6) _userBubble(_currencyChoice, stepIndex: 6),
                        ],
                        if (_step >= 7) ...[
                          _botBubble(
                            _step == 7
                                ? 'Odometer kendaraanmu pakai satuan apa?'
                                : 'Odometer pakai satuan apa?',
                          ),
                          if (_step > 7) _userBubble(_unitChoice, stepIndex: 7),
                        ],
                        if (_step >= 8)
                          _botBubble(
                            'Terakhir! Berapa hari sebelum jatuh tempo aku ingatkan kamu? Aku sarankan 7 hari, cukup untuk siapkan dana dan jadwal.',
                          ),
                      ],
                    ),
            ),
            _bottomBar(context),
          ],
        ),
      ),
    );
  }

  Widget _botBubble(String text) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10, right: 48),
        child: VeraCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(text, style: const TextStyle(fontSize: 14, height: 1.4)),
        ),
      ),
    );
  }

  Widget _userBubble(String text, {required int stepIndex}) {
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12, left: 60),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => setState(() => _step = stepIndex),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: VeraColors.slateMuted,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
                if (stepIndex == _step - 1)
                  const Text('Ketuk untuk ubah', style: TextStyle(color: Colors.white70, fontSize: 11)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
      child: switch (_step) {
        1 => Align(
            alignment: Alignment.centerRight,
            child: _pillOption(
              icon: Icons.waving_hand_outlined,
              label: 'Hai Motto, ayo mulai',
              primary: true,
              onTap: () => _advance(2),
            ),
          ),
        2 => Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 8,
            children: [
              _pillOption(
                icon: Icons.add_circle_outline,
                label: 'Mulai dari awal',
                primary: true,
                onTap: () {
                  _startMode = 'fresh';
                  _advance(3);
                },
              ),
              _pillOption(
                icon: Icons.restore,
                label: 'Pulihkan dari backup',
                onTap: () async {
                  if (widget.onRestoreBackup == null) return;
                  _startMode = 'restore';
                  final restored = await widget.onRestoreBackup!();
                  if (!restored) return;
                  await widget.prefs.markOnboardingSeen();
                  if (context.mounted) Navigator.of(context).pop(true);
                },
              ),
            ],
          ),
        3 => Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              _pillOption(
                icon: Icons.auto_awesome,
                label: 'Ikut sistem',
                primary: true,
                onTap: () async {
                  _themeChoice = 'Ikut sistem';
                  await widget.theme.setMode('system');
                  _advance(4);
                },
              ),
              _pillOption(
                icon: Icons.light_mode_outlined,
                label: 'Terang',
                onTap: () async {
                  _themeChoice = 'Terang';
                  await widget.theme.setMode('light');
                  _advance(4);
                },
              ),
              _pillOption(
                icon: Icons.dark_mode_outlined,
                label: 'Gelap',
                onTap: () async {
                  _themeChoice = 'Gelap';
                  await widget.theme.setMode('dark');
                  _advance(4);
                },
              ),
            ],
          ),
        4 => Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            children: [
              _pillOption(
                label: 'Indonesia',
                primary: true,
                onTap: () async {
                  _langChoice = 'Indonesia';
                  await widget.locale.setLocale('id');
                  _advance(5);
                },
              ),
              _pillOption(
                label: 'English',
                onTap: () async {
                  _langChoice = 'English';
                  await widget.locale.setLocale('en');
                  _advance(5);
                },
              ),
            ],
          ),
        5 => Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.person_outline, color: VeraColors.primary),
                    hintText: 'Masukkan nama kamu...',
                  ),
                  onSubmitted: (_) => _submitName(),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: VeraColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: _submitName,
                icon: const Icon(Icons.send_rounded),
              ),
            ],
          ),
        6 => Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            children: [
              _pillOption(
                label: 'Rupiah (IDR)',
                primary: true,
                onTap: () async {
                  _currencyChoice = 'Rupiah (IDR)';
                  await widget.prefs.setCurrency('IDR');
                  _advance(7);
                },
              ),
              _pillOption(
                label: 'Dolar AS (USD)',
                onTap: () async {
                  _currencyChoice = 'Dolar AS (USD)';
                  await widget.prefs.setCurrency('USD');
                  _advance(7);
                },
              ),
            ],
          ),
        7 => Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            children: [
              _pillOption(
                label: 'Kilometer (km)',
                primary: true,
                onTap: () async {
                  _unitChoice = 'Kilometer (km)';
                  await widget.prefs.setDistanceUnit('km');
                  _advance(8);
                },
              ),
              _pillOption(
                label: 'Mil (mi)',
                onTap: () async {
                  _unitChoice = 'Mil (mi)';
                  await widget.prefs.setDistanceUnit('mi');
                  _advance(8);
                },
              ),
            ],
          ),
        _ => Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final d in [3, 7, 14, 30])
                _pillOption(
                  icon: d == 7 ? Icons.check : null,
                  label: '$d hari',
                  primary: d == 7,
                  onTap: () {
                    _leadDays = d;
                    _finish();
                  },
                ),
            ],
          ),
      },
    );
  }

  Future<void> _submitName() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    _userName = name;
    await widget.prefs.setUserName(name);
    _advance(6);
  }

  Widget _pillOption({
    IconData? icon,
    required String label,
    bool primary = false,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          color: primary
              ? (isDark ? VeraColors.primarySoftDark : VeraColors.primarySoft)
              : (isDark ? VeraColors.surfaceDark : Colors.white),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: primary
                ? VeraColors.primary.withValues(alpha: 0.4)
                : (isDark ? VeraColors.borderDark : VeraColors.borderLight),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 17, color: VeraColors.primary),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                color: primary
                    ? VeraColors.primary
                    : (isDark ? VeraColors.textPrimaryDark : VeraColors.textPrimaryLight),
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
