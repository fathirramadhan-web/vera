<p align="center">
  <img src="app/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" alt="VERA App Icon" width="84" />
</p>

<h1 align="center">VERA</h1>

<p align="center">
  <strong>V</strong>ehicle · <strong>E</strong>xpense · <strong>R</strong>eminder · <strong>A</strong>ssistant
</p>

<p align="center">
  Asisten manajemen kendaraan <em>offline-first</em> untuk Android berbasis <strong>Flutter</strong> dan <strong>Rust (SQLite FFI)</strong>.<br />
  Seluruh catatan kendaraan tersimpan lokal di perangkat tanpa pelacakan, iklan, ataupun paywall.
</p>

---

## Ringkasan Proyek

**VERA** membantu pemilik mobil dan motor mencatat operasional kendaraan harian—mulai dari pengisian BBM, servis & penggantian suku cadang, odometer, pajak, dokumen kendaraan, hingga pengeluaran lain—dalam satu garasi lokal yang cepat, mendukung Bahasa Indonesia & Inggris (`ID`/`EN`), serta dilengkapi asisten **Motto** (mesin jawaban lokal *offline* + integrasi opsional model gratis **OpenRouter `:free`**).

### Fitur Utama

- **Garasi Multi-Kendaraan (Mobil & Motor)**: Tambah kendaraan manual atau via katalog bawaan (47 model mobil + 34 model motor), ganti nama, atur kendaraan aktif, serta tampilkan maskot spesifik mobil/motor.
- **8 Modul Pencatatan Terpadu**:
  1. **Garasi** — daftar & detail kendaraan aktif.
  2. **Perawatan / Servis** — kategori perawatan, bengkel, komponen rincian biaya (*itemized parts & jasa*), interval jadwal servis berikutnya.
  3. **Reminder** — pengingat berbasis tanggal maupun jarak odometer dengan notifikasi lokal (`flutter_local_notifications` + `BootReceiver` saat perangkat *restart*).
  4. **BBM** — jenis bahan bakar, liter, total biaya, posisi odometer, dan perhitungan interval/efisiensi pengisian.
  5. **Odometer** — pencatatan kilometer berurutan + pemindaian angka/struk.
  6. **Perpajakan** — riwayat pajak kendaraan (PKB/STNK) & jatuh tempo.
  7. **Pengeluaran** — biaya parkir, tol, aksesori, cuci kendaraan, asuransi, dll.
  8. **Dokumen** — masa berlaku STNK, SIM, BPKB, polis asuransi beserta lampiran file/foto.
- **Scan Struk & QR (`mobile_scanner` + `google_mlkit_text_recognition`)**: Ekstraksi nominal/odometer dari foto struk dan pemindaian QR langsung dari FAB menu.
- **Riwayat & Filter (`Riwayat`)**: Pencarian lintas transaksi, filter berdasarkan jenis aktivitas/kendaraan, serta lihat/ubah/hapus entri.
- **Insight & Statistik**: Total jarak tempuh, total pengeluaran, estimasi biaya per km, efisiensi BBM, serta breakdown kategori per kendaraan aktif.
- **Tanya Motto (`Asisten AI`)**:
  - **Mode Lokal (100% Offline)**: Menjawab pertanyaan pengeluaran BBM, servis, odometer terakhir, interval pengisian, daftar reminder, serta *draft* aksi cepat catat transaksi langsung dari data SQLite.
  - **Mode OpenRouter (`:free`)**: Mengambil daftar model gratis (`:free`) dari OpenRouter API secara langsung ketika pengguna mengaktifkan mode AI dan memasukkan API key opsional, lengkap dengan *automatic fallback* ke mesin lokal jika jaringan/API tidak tersedia.
- **Backup, Ekspor CSV & Pengaturan**:
  - Ekspor & pulihkan arsip `.zip` (berisi database + lampiran) serta ekspor laporan `.csv`.
  - Tema Terang / Gelap (*Emerald-Teal & Slate*), dwibahasa **Indonesia / English**, Google Sign-In opsional untuk profil akun lokal, serta modal QR **Dukung Pengembang**.

---

## Maskot Motto

VERA menghadirkan maskot orisinal **Motto** pada seluruh *state* visual utama aplikasi:

| Pose | Asset | Digunakan Pada |
| --- | --- | --- |
| Wave / Welcome | [`motto_wave.png`](app/assets/motto/motto_wave.png) | Onboarding & sapaan awal |
| Avatar / Chat | [`motto_avatar.png`](app/assets/motto/motto_avatar.png) | Halaman Tanya Motto & header asisten |
| Service / Bengkel | [`motto_service.png`](app/assets/motto/motto_service.png) | Modul Perawatan & pengingat servis |
| Mobil | [`motto_car.png`](app/assets/motto/motto_car.png) | Garasi, Beranda & Insight untuk tipe mobil |
| Motor | [`motto_moto.png`](app/assets/motto/motto_moto.png) | Garasi, Beranda & Insight untuk tipe motor |

---

## Arsitektur Sistem

VERA memisahkan lapisan presentasi (**Flutter / Dart**) dari lapisan domain dan penyimpanan (**Rust `vera-core`**) menggunakan jembatan **`dart:ffi`** bertipe JSON-over-FFI. Pendekatan ini menjaga seluruh validasi bisnis, agregasi insight, dan transaksi SQLite bersifat deterministik serta dapat diuji langsung lewat `cargo test`.

```mermaid
flowchart LR
  UI["Flutter UI Layer<br/>(Beranda, Garasi, Riwayat, Insight, Tanya Motto, Pengaturan)"]
  Store["State Stores & Services<br/>(LocaleStore, AccountStore, AssistantStore, MottoLocalEngine, MottoAiService)"]
  FFI["CoreApi (dart:ffi)<br/>JSON-over-FFI Bridge"]
  Rust["Rust Core Engine (vera-core)<br/>Domain Validation, Insight, Reminder, ZIP Backup"]
  DB[("SQLite Database<br/>18 Tabel via rusqlite bundled")]
  Ext["Integrasi Perangkat & Opsional<br/>(Local Notifications, ML Kit OCR, Mobile Scanner, Google Sign-In, OpenRouter :free)"]

  UI --> Store
  Store --> FFI
  UI --> Ext
  Store --> Ext
  FFI <-->|"C ABI JSON Request / Response"| Rust
  Rust <--> DB
```

### Kontrak FFI (`core/src/ffi.rs`)

Semua mutasi dan kueri inti melewati titik masuk FFI terpadu antara Dart (`app/lib/core_api.dart`) dan Rust (`core/src/ffi.rs`):

- **Kendaraan**: `vehicle.add`, `vehicle.list`, `vehicle.rename`, `vehicle.remove`
- **Transaksi**: `fuel.add`, `odometer.add`, `maintenance.add`, `expense.add`, `tax.add`, `document.add`
- **Riwayat & Detail Entri**: `history.list`, `entry.get`, `entry.update`, `entry.remove`
- **Lampiran**: `attachment.add`, `attachment.list`, `attachment.remove`
- **Pengingat**: `reminder.add`, `reminder.complete`, `reminder.reopen`, `reminder.list`
- **Insight & Estimasi**: `insight.summary`, `insight.efficiency`, `insight.estimate`
- **Akun, Backup & Pembersihan**: `account.get`, `account.save`, `account.clear`, `backup.export`, `backup.import`, `data.wipe`

### Skema Database SQLite (`core/src/schema.rs`)

Database lokal dikelola oleh `vera-core` dengan **18 tabel** berikut:

| Kelompok | Tabel |
| --- | --- |
| **Garasi & Master** | `vehicles`, `fuel_types`, `workshops`, `maintenance_categories` |
| **Log Operasional** | `odometer_logs`, `fuel_logs`, `maintenances`, `maintenance_cost_items`, `expenses`, `tax_payments`, `documents` |
| **Pengingat & Lampiran** | `reminders`, `attachments` |
| **Asisten Motto** | `assistant_sessions`, `assistant_messages`, `assistant_drafts` |
| **Preferensi & Metadata** | `app_preferences`, `schema_meta` |

---

## Alur Aplikasi (User & Data Flow)

```mermaid
flowchart TD
  Start["Buka Aplikasi VERA"] --> Onboard{"Sudah melewati Onboarding?"}
  Onboard -- Belum --> FlowOnboard["Onboarding Interaktif (Bahasa & Pengenalan Motto)"]
  FlowOnboard --> Home
  Onboard -- Sudah --> Home["Beranda (Ringkasan Kendaraan Aktif + Menu Cepat 4x2)"]

  Home --> AddVeh["Garasi: Tambah Mobil / Motor<br/>(Katalog atau Manual)"]
  AddVeh --> CoreSave["Simpan via CoreApi -> Rust FFI -> SQLite"]

  Home --> FAB["FAB (+) Catat Aktivitas / Scan Struk / QR"]
  FAB --> Forms["Form BBM / Servis / Odometer / Pajak / Pengeluaran / Dokumen"]
  Forms --> CoreSave
  CoreSave --> Recalc["Update Insight, Efisiensi & Riwayat"]
  CoreSave --> Sched["Jadwalkan Notifikasi Reminder Lokal"]

  Home --> Chat["Tanya Motto"]
  Chat --> ModeCheck{"OpenRouter API Key terpasang?"}
  ModeCheck -- Tidak / Offline --> LocalEngine["Motto Local Engine (Analisis SQLite Lokal)"]
  ModeCheck -- Ya --> OpenRouter["Fetch Model :free & Prompt Konteks Kendaraan"]
  OpenRouter -- Gagal / Timeout --> LocalEngine

  Home --> Settings["Pengaturan"]
  Settings --> Extras["Ganti Bahasa (ID/EN) · Tema · Backup ZIP / CSV · Google Sign-In · Dukung Pengembang (QR)"]
```

### Ringkasan Alur Utama

1. **Inisialisasi & Onboarding**: `LocaleStore`, `AccountStore`, dan `CoreApi` memuat preferensi bahasa, akun lokal, serta database SQLite pada direktori aplikasi. Pengguna baru dipandu memilih bahasa dan mengenal maskot Motto.
2. **Pemilihan & Penambahan Kendaraan**: Jika garasi kosong atau pengguna menambah kendaraan baru di halaman **Garasi**, pengguna memilih jenis (*Mobil* / *Motor*), merek, model, tahun, dan odometer awal. Pemilihan kendaraan aktif langsung memperbarui seluruh widget **Beranda**, **Insight**, dan **Tanya Motto**.
3. **Pencatatan Transaksi & Lampiran**: Melalui grid menu 4×2 di **Beranda** atau tombol **FAB (+)**, pengguna mencatat BBM, servis (termasuk rincian biaya sparepart/jasa), odometer, pajak, pengeluaran, maupun dokumen. Pengguna dapat melampirkan foto/berkas atau memindai struk menggunakan ML Kit OCR sebelum menyimpan ke `vera-core`.
4. **Pengingat & Notifikasi**: Penambahan reminder menjadwalkan alarm notifikasi lokal berbasis `timezone`. Status selesai/buka ulang disinkronkan antara SQLite dan penjadwalan Android (`BootReceiver` / `ShowReceiver`).
5. **Analisis & Asisten Motto**: Halaman **Insight** menghitung total jarak, pengeluaran total, biaya per km, dan efisiensi BBM langsung dari log di Rust `vera-core`. Di **Tanya Motto**, pengguna bisa berkonsultasi 100% *offline* atau memilih model `:free` OpenRouter melalui bottom sheet pemilih model; apabila respons API gagal, aplikasi otomatis turun (*fallback*) ke mesin lokal agar percakapan tetap berjalan.
6. **Portabilitas Data & Pengaturan**: Pengguna dapat mengekspor backup ZIP penuh (database + lampiran), memulihkannya ke perangkat lain, mengekspor CSV, masuk dengan Google Account (opsional untuk identitas cadangan/profil), mengubah bahasa ID/EN *real-time*, serta membuka QR **Dukung Pengembang**.

---

## Struktur Direktori

```text
vera/
├── app/                              # Aplikasi Android Flutter (package id.web.vera)
│   ├── android/                      # Konfigurasi Gradle, AndroidManifest, ikon & receiver notifikasi
│   ├── assets/
│   │   ├── data/                     # Katalog kendaraan lokal
│   │   ├── icons/                    # Ikon custom & QR Dukung Pengembang (support_qr.png)
│   │   └── motto/                    # Aset maskot Motto (5 pose)
│   ├── lib/
│   │   ├── main.dart                 # Entry point, Beranda, navigasi utama & FAB menu
│   │   ├── core_api.dart             # Binding dart:ffi menuju library Rust vera-core
│   │   ├── theme.dart                # Palet Emerald-Teal / Slate (Light & Dark)
│   │   ├── locale_store.dart         # Lokalisasi ID / EN
│   │   ├── garage_pages.dart         # Garasi & form tambah/detail kendaraan
│   │   ├── fuel_pages.dart           # Modul & form pencatatan BBM
│   │   ├── maintenance_pages.dart    # Modul perawatan & rincian biaya servis
│   │   ├── feature_pages.dart        # Modul Odometer, Pengeluaran, Pajak, Dokumen, Reminder & Scan
│   │   ├── history_page.dart         # Riwayat transaksi, filter & detail entri
│   │   ├── insight_page.dart         # Dashboard analitik & estimasi biaya kendaraan
│   │   ├── motto.dart                # Mesin asisten lokal 100% offline
│   │   ├── motto_ai.dart             # Klien OpenRouter (:free models) + fallback
│   │   ├── motto_page.dart           # Antarmuka obrolan Tanya Motto & model picker
│   │   ├── assistant_store.dart      # Persistensi sesi/pesan asisten & pengaturan AI
│   │   ├── settings_pages.dart       # Pengaturan, backup ZIP/CSV, Google auth & Dukung Pengembang
│   │   ├── account_store.dart        # Penyimpanan akun lokal & preferensi
│   │   ├── google_auth*.dart         # Integrasi Google Sign-In opsional
│   │   └── widgets/                  # Komponen UI reusable & widget maskot
│   ├── test/                         # 78 unit & widget test Flutter
│   └── pubspec.yaml                  # Dependensi Flutter, font Sora & aset
├── core/                             # Library Rust (vera-core)
│   ├── src/
│   │   ├── lib.rs                    # Ekspor modul inti
│   │   ├── schema.rs                 # Definisi skema 18 tabel SQLite
│   │   ├── ffi.rs                    # Endpoint JSON-over-FFI
│   │   ├── model.rs                  # Tipe domain & serialisasi
│   │   ├── vehicle.rs, fuel.rs, ...  # Logika domain (kendaraan, BBM, servis, entry, reminder, insight, backup, akun)
│   └── tests/                        # 25 integration test Rust
└── docs/
    └── screenshots_vera/             # Dokumentasi screenshot verifikasi UI & E2E
```

---

## Galeri Halaman

### 1. Onboarding, Beranda & Navigasi

<table>
  <tr>
    <td align="center"><img src="docs/screenshots_vera/02_onboarding_motto.png" width="185" /><br /><sub>Onboarding Motto</sub></td>
    <td align="center"><img src="docs/screenshots_vera/35_home_compact_menu.png" width="185" /><br /><sub>Beranda (Dark Mode)</sub></td>
    <td align="center"><img src="docs/screenshots_vera/31_home_english.png" width="185" /><br /><sub>Beranda (English)</sub></td>
    <td align="center"><img src="docs/screenshots_vera/09_fab_menu.png" width="185" /><br /><sub>Menu Cepat FAB (+)</sub></td>
  </tr>
</table>

### 2. Garasi & Modul Pencatatan

<table>
  <tr>
    <td align="center"><img src="docs/screenshots_vera/10_garasi.png" width="185" /><br /><sub>Garasi Mobil</sub></td>
    <td align="center"><img src="docs/screenshots_vera/23_garasi_moto.png" width="185" /><br /><sub>Garasi Motor</sub></td>
    <td align="center"><img src="docs/screenshots_vera/12_bbm.png" width="185" /><br /><sub>Pencatatan BBM</sub></td>
    <td align="center"><img src="docs/screenshots_vera/11_perawatan.png" width="185" /><br /><sub>Perawatan & Servis</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots_vera/24_odometer_moto.png" width="185" /><br /><sub>Odometer Motor</sub></td>
    <td align="center"><img src="docs/screenshots_vera/25_pengeluaran_e2e.png" width="185" /><br /><sub>Pengeluaran</sub></td>
    <td align="center"><img src="docs/screenshots_vera/26_pajak_e2e.png" width="185" /><br /><sub>Perpajakan</sub></td>
    <td align="center"><img src="docs/screenshots_vera/13_riwayat.png" width="185" /><br /><sub>Riwayat Aktivitas</sub></td>
  </tr>
</table>

### 3. Insight, Tanya Motto & Pengaturan

<table>
  <tr>
    <td align="center"><img src="docs/screenshots_vera/27_insight_motor.png" width="185" /><br /><sub>Insight & Statistik</sub></td>
    <td align="center"><img src="docs/screenshots_vera/16_tanya_motto.png" width="185" /><br /><sub>Tanya Motto (Chat)</sub></td>
    <td align="center"><img src="docs/screenshots_vera/33_motto_openrouter_sheet.png" width="185" /><br /><sub>Model OpenRouter (:free)</sub></td>
    <td align="center"><img src="docs/screenshots_vera/15_pengaturan.png" width="185" /><br /><sub>Pengaturan</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots_vera/29_google_signin_success.png" width="185" /><br /><sub>Google Sign-In Aktif</sub></td>
    <td align="center"><img src="docs/screenshots_vera/30_settings_english.png" width="185" /><br /><sub>Pengaturan (English)</sub></td>
    <td align="center"><img src="docs/screenshots_vera/28_backup_e2e.png" width="185" /><br /><sub>Backup & Restore ZIP</sub></td>
    <td align="center"><img src="docs/screenshots_vera/34_dukung_pengembang.png" width="185" /><br /><sub>Dukung Pengembang (QR)</sub></td>
  </tr>
</table>

---

## Teknologi & Dependensi

- **Frontend Mobile**: Flutter (Dart SDK `>=3.5`), font `Sora`, tema kustom *Material 3* (`app/lib/theme.dart`).
- **Core Engine**: Rust (`vera-core`) dengan `rusqlite` (*bundled SQLite*), dikompilasi ke `.so` Android (`arm64-v8a`, `armeabi-v7a`, `x86_64`) dan dipanggil melalui `dart:ffi`.
- **Perangkat & Utilitas**: `flutter_local_notifications`, `timezone`, `shared_preferences`, `path_provider`, `image_picker`, `file_picker`, `open_filex`, `mobile_scanner`, `google_mlkit_text_recognition`, `google_sign_in`, `crypto`.
- **Minimum SDK Android**: `minSdk = 26` (Android 8.0+), `applicationId = "id.web.vera"`.

---

## Pengujian & Build

### 1. Uji Rust Core (`vera-core`)

```powershell
cd core
cargo test
```

> Seluruh **25 integration test** (`account`, `attachment_limits`, `backup`, `backup_attachment`, `core`, `ffi`, `insight_estimate`, `reminder`) memvalidasi logika domain, SQLite, FFI, dan arsip backup.

### 2. Analisis & Uji Flutter (`app/`)

```powershell
cd app
flutter analyze
flutter test
```

> `flutter analyze` bersih tanpa isu (*No issues found!*) dan seluruh **78 unit & widget test** lolos.

### 3. Build APK Android

```powershell
cd app
flutter build apk --debug --dart-define=VERA_GOOGLE_CLIENT_ID=<YOUR_WEB_CLIENT_ID>
```

Opsional, jika ingin menyertakan OpenRouter API key bawaan saat kompilasi (pengguna tetap dapat menggantinya langsung di halaman **Tanya Motto**):

```powershell
flutter build apk --debug `
  --dart-define=VERA_GOOGLE_CLIENT_ID=<YOUR_WEB_CLIENT_ID> `
  --dart-define=VERA_OPENROUTER_API_KEY=<YOUR_OPENROUTER_KEY>
```

---

## Catatan Privasi

- Seluruh database kendaraan, lampiran foto/dokumen, serta riwayat obrolan disimpan lokal pada penyimpanan privat aplikasi.
- Koneksi eksternal hanya terjadi atas tindakan eksplisit pengguna (login Google Sign-In opsional atau memanggil API OpenRouter dengan model `:free` ketika mode online diaktifkan).
- Tidak ada API key maupun kredensial pribadi yang tertanam di repositori.
