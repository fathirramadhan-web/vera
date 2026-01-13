# Vera — Hasil Analisis REA

Target: `/home/ubuntu/Downloads/vera_splits/base.apk` (base APK dari Play Store split)
SHA-256: `153eb32b7d7350b027b3240c3b5b029892004178f7ffb803828d8e2353024650`

Split tambahan (SHA-256):
- `split_config.arm64_v8a.apk` `71264b07ee777d802720fd9dac7e08e2444a4789c4254b61b99819aa67488478`
- `split_config.in.apk` `e35383dbd3087c354f64a000249a9e2ec97d3039d53e98e4b71e871334cf7da1`
- `split_config.xxhdpi.apk` `b52372eda84cf6637046847667f36f768218d4067b3ba03b85bb6cc84ec9f5e5`

## Hasil REA pada ABI split (Dart AOT)

`mcp__rea__identify_flutter_build` pada `split_config.arm64_v8a.apk`
(evidence `ev_f5d3bf7a`):

- Flutter terdeteksi. `libapp.so` arm64 valid, 11.666.312 byte,
  SHA-256 `fe5280af5f395e39bc0e1c9f575d16225116aa4e8932ec08c98c95a938a6199a`.
- Dart snapshot hash `0451907c2eaa8467e848c0067bfe8ed4` (1 header; REA
  mencatat coverage `partial` karena layout snapshot bukan legacy split).
- `libflutter.so` 11.747.864 byte, SHA-256 `9cad0ddc4fb535c7d53b4bb19e81af863fc9dbc0407277d3af089a1a2f11a2b3`,
  GNU build-id `1164bae6165f15f0ecdcba31ceb73ad2ea73038d`.
- Dart toolchain string `3.13.3 (stable) (Tue Sep 1 01:07:17 2026 -0700) on "android_arm64"`.
- Clang 19.0.1 (Android NDK r530567e, +pgo +bolt +lto +mlgo).
- Library arm64: `libapp.so`, `libbarhopper_v3.so` (ML Kit barcode),
  `libdartjni.so`, `libdatastore_shared_counter.so`, `libflutter.so`,
  `libimage_processing_util_jni.so`, `libsqlite3.so`, `libsurface_util_jni.so`.
  `libsqlite3.so` + `libdartjni.so` konsisten dengan Drift + SQLCipher.

Ekstraksi string AOT (`strings -n 6` → 20.171 run ASCII) menghasilkan
nama tabel Drift, endpoint API, rute GoRouter, ikon Otto, harga langganan,
dan banyak copy UI yang dikutip di SPECIFICATION §0.

## Identitas aplikasi

| Bidang | Nilai | Sumber Evidence |
|---|---|---|
| Package | `com.azlabs.carbuddy` | `ev_2fea70d4` (jadx `get_app_info`) |
| Label | Vera | manifest `android:label` |
| Version | 1.1.0 (code 20) | manifest |
| minSdk / targetSdk / compileSdk | 32 / 36 / 36 | manifest |
| Developer | AZLabs (kontak: Muhamad Azmi Rizkifar, dev@itsazmi.com) | `assets/legal/privacy_id.md` |
| Store | Auto & Vehicles, 100+, Everyone, in-app purchases | Play Store listing |
| Build stamp | `com.android.stamp.type=STAMP_TYPE_DISTRIBUTION_APK`, source `https://play.google.com/store` | manifest meta-data |
| Vending splits | `required=true`, `@xml/splits0`, derived apk id=4 | manifest meta-data |
| PairIP | Application = `com.pairip.application.Application`, ada `com.pairip.licensecheck.LicenseActivity` | manifest |

Split APK: manifest menandai `requiredSplitTypes=base__abi,base__density`.
Base APK ini **tidak** memuat `libapp.so` / `libflutter.so`, jadi AOT Dart (logika
aplikasi) tidak berada dalam artefak ini. Semua data di bawah berasal dari
manifest, resource Android, aset Flutter, dan screenshot publik.

## Stack & dependensi

- Flutter (embedding 2), `assets/flutter_assets/`
- SQLite lokal via native-asset `package:sqlite3` (libsqlite3.so per-ABI) —
  dinyatakan `NativeAssetsManifest.json`. Privacy menyebut database lokal + SQLCipher.
- Google Sign-In (`credentials` + `play-services-auth` + `googleid`)
- Google Play Billing 8.0.0
- Google Play App Update 2.1.0
- ML Kit Barcode Scanning 17.3.0 (model `barcode_ssd_mobilenet_v1_dmp25_quant.tflite`)
- CameraX (`androidx.camera` camera2, core, lifecycle, video)
- `flutter_local_notifications` (dexterous) + boot receiver
- Image picker, email sender, printing (PDF), share_plus, url_launcher
- DataStore Preferences + DataStore Core
- Firebase components (ML Kit registrars), Play Services auth/identity/location/places
- Biometric (`USE_BIOMETRIC`, `USE_FINGERPRINT`)
- Play Integrity/License (`com.android.vending.CHECK_LICENSE`)

Font: Sora (Regular/Medium/SemiBold/Bold/ExtraBold) + Material Symbols (Outlined/Rounded/Sharp) + MaterialIcons + CupertinoIcons.

## Permissions

POST_NOTIFICATIONS, RECEIVE_BOOT_COMPLETED, CAMERA, WRITE_EXTERNAL_STORAGE (≤28),
READ_EXTERNAL_STORAGE, VIBRATE, INTERNET, USE_BIOMETRIC, USE_FINGERPRINT,
com.android.vending.BILLING, com.android.vending.CHECK_LICENSE, ACCESS_NETWORK_STATE,
custom `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` (signature).
Tidak ada lokasi/kontak/mikrofon pada runtime — sesuai privacy policy.

## Aset Flutter (diekstrak ke `/home/ubuntu/Downloads/vera_dump/assets/flutter_assets/`)

- `.env` (production config; berisi API URL/key, Google client ID dev+prod,
  token encryption key, flag `CARBUDDY_SEED_DUMMY_DATA=false`)
- `assets/data/vehicle_catalog.json` — 47 merek mobil + 34 merek motor, tiap merek
  punya daftar `current` dan opsional `legacy` (contoh: BMW `current` termasuk i4/iX/
  Seri 1–7/X1–X7, `legacy` termasuk E30/E36/E46/E39/E60/Seri 6/X6)
- Mascot Otto (15 varian): idle, wave, celebrate, worried, service, fuel, scan,
  documents, garage, drive_car, drive_motorcycle, hero, master, key, fab, avatar
- Menu tiles (8): garage, maintenance, reminder, fuel, odometer, tax, expenses, documents
- Kategori servis (18): battery, body, brake, cabin, charging, climate, coolant,
  cooling, diagnostics, electrical, engine, ev, filter, fluids, fuel, oil, other,
  service, speed, suspension, tire, transmission
- Dokumen (7): BPKB, STNK, insurance, purchase_document, service_invoice, warranty, other
- Pengeluaran (6): accessories, car_wash, insurance, other, parking, toll
- Scan guide (4) + contoh struk BBM (5) & servis (4) untuk onboarding OCR
- Suara chat: `otto_sent.wav`, `otto_received.wav`
- Legal: privacy/tos EN+ID
- Shaders flutter: `ink_sparkle.frag`, `stretch_effect.frag` (efek Material 3)

## Fitur dari aset + manifest

1. Multi-kendaraan (mobil + motor) dengan profil & riwayat terpisah.
2. Odometer — entri manual, ditampilkan di beranda.
3. BBM — isi liter, jenis (Pertamax dsb.), odometer, SPBU, biaya, km/L.
4. Perawatan / servis — kategori (lihat daftar 18 ikon), biaya, bengkel, lampiran.
5. Pengeluaran — parkir, tol, cuci mobil, asuransi, aksesori, lainnya.
6. Pajak — jadwal & nominal.
7. Dokumen — BPKB/STNK/asuransi/faktur/garansi; privacy §5 menyebut PDF ≤15 MB,
   validasi form AOT menyebut foto ≤10 MB — dua batas berbeda per jenis file.
8. Pengingat — berbasis tanggal atau odometer; notifikasi lokal + boot receiver.
9. Riwayat / timeline — tab bulanan, agregat biaya, filter kendaraan & jenis.
10. Insight — Minggu/Bulan/Tahun/Custom; jarak tempuh, konsumsi BBM, pengeluaran,
    tren efisiensi, perkiraan isi berikutnya.
11. Tanya Otto — chat AI dengan Google Sign-In opsional, sitasi sumber catatan,
    riwayat chat lokal per akun+environment, draft kedaluwarsa 90 hari,
    chat >90 hari dihapus, kuota bulanan WIB.
12. Pindai struk — kamera + crop, kirim ke layanan Vera → AI membaca struk
    BBM/perawatan; jatah pindai bulanan; hasil diisi ke formulir manual untuk
    dikonfirmasi sebelum disimpan.
13. Pindai QR Subsidi Tepat — ML Kit barcode, dibaca on-device.
14. Backup & Pulihkan — ZIP lokal (tanpa QR, sesi, chat, draft, permintaan tertunda).
15. Hapus semua data di Pengaturan.
16. Pembelian: Annual Rp48.000/tahun (promo 2 bulan gratis lalu Rp12.000/12 bulan),
    Lifetime Rp129.000 (diskon 55% → contoh Rp58.050).
17. Export Debug Logs & Bantuan/Masalah (kirim manual lewat email/share).
18. Mode gelap (toggle di beranda).

## Alur kunci (dari privacy ID)

- Tanpa akun untuk pencatatan lokal; login Google hanya untuk Tanya Otto.
- Tanya Otto mengirim teks + konteks catatan relevan (bukan seluruh DB) ke layanan
  Vera → provider AI "Netraruntime" dengan Zero Data Retention.
- Pindai struk mengirim foto (setelah crop opsional) + nonce kuota + metadata teknis.
- Metadata server (email terverifikasi, hash akun, kuota, token, model, biaya)
  disimpan ≤ 3 bulan.
- Database lokal: profil kendaraan, odometer, BBM, perawatan, pengeluaran, pajak,
  dokumen, bengkel, pengaturan, nama panggilan, isi QR (opsional), lampiran.

## Evidence

- `ev_6ff312fb9c` — inspect_artifact (374 entri, 313 node graph)
- `ev_170fa53d66` — inspect_android_package summary (28 komponen)
- `ev_2fea70d479` — inspect_android_package complete (manifest penuh)
- `ev_6caf660925` — decode_android_resources (apktool 2.11.0, 25 string default)
- Aset Flutter & legal dibaca langsung dari ZIP; screenshot publik dari listing.

## Batas analisis

- Tidak ada `libapp.so` di base APK → model data Dart, route, dan logika bisnis
  kini terbaca sebagian dari `libapp.so` di split `split_config.arm64_v8a.apk`
  (lihat bagian "Hasil REA pada ABI split"). Dekompilasi pseudo-kode AOT
  masih tidak tersedia lewat REA.
- Signature APK tidak diverifikasi (khas untuk APK yang ditarik dari Play Store).
- PairIP LicenseCheck + CHECK_LICENSE aktif: build ulang harus membuang pairip.
