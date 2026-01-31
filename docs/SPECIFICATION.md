# Vera — Specification Document

Dokumen ini memisahkan **fakta yang teramati** dari **desain usulan** untuk
membangun ulang aplikasi dari nol. Sumber: base APK v1.1.0 + ABI split
(`libapp.so`, Dart 3.13.3) + listing publik + screenshot.

## 0. Fakta terverifikasi dari `libapp.so` (Dart AOT)

REA `identify_flutter_build` pada `split_config.arm64_v8a.apk`:

- Dart **3.13.3 (stable)**, build 2026-09-01, android_arm64
- `libapp.so` SHA-256 `fe5280af5f395e39bc0e1c9f575d16225116aa4e8932ec08c98c95a938a6199a`
- snapshot hash `0451907c2eaa8467e848c0067bfe8ed4`
- `libflutter.so` build-id `1164bae6165f15f0ecdcba31ceb73ad2ea73038d`
- Storage: **Drift/SQLite**. 17 tabel teramati:
  `vehicles`, `odometer_logs`, `fuel_logs`, `fuel_types`, `maintenances`,
  `maintenance_cost_items`, `maintenance_categories`, `maintenance_intervals`,
  `expenses`, `tax_payments`, `documents`, `reminders`, `workshops`,
  `app_preferences`, `entitlements`, `assistant_sessions`,
  `assistant_messages`, `assistant_drafts`
- Index unik: `fuel_types_name_unique`, `maintenance_categories_type_name_unique`,
  `assistant_one_active_session`, `assistant_one_unfinished_draft`
- Migrasi: `ALTER TABLE maintenances ADD COLUMN category_id`,
  `ALTER TABLE vehicles DROP COLUMN is_active`, `PRAGMA user_version`
- Endpoint API nyata: `/v1/assistant`, `/v1/features`,
  `/v1/receipts/fuel/parse`, `/v1/receipts/maintenance/parse`,
  `/v1/receipts/quota`
- Environment: `VERA_APP_ENV`, `VERA_API_URL`, `VERA_API_KEY`,
  `VERA_TOKEN_ENCRYPTION_KEY`, Google client ID dev/prod.
  **Jangan menyalin nilai asli.**
- Route Flutter (GoRouter) teramati: `/vehicles`, `/vehicles/add`,
  `/vehicles/qr-scan`, `/fuel/add`, `/fuel/types`, `/maintenance/add`,
  `/maintenance/categories`, `/maintenance/schedules`, `/expenses/add`,
  `/tax/:id/edit`, `/documents/add`, `/odometer/:id/edit`, `/scan/guide`,
  `/scan/receipt`, `/settings/backup-restore`, `/settings/lifetime`
- Motto: 3 status draft `collecting` / `awaiting_confirmation` / `committed`;
  session punya `epoch` + `garage_generation`; pesan punya `reply_to`,
  `status=pending|interrupted`; kuota 1x per pertanyaan termasuk retry;
  saran pertanyaan dibuat on-device; membuka sumber tidak pakai kuota.
- Scan struk: OCR membaca (BBM) *price per liter, total, fuel grade, station*;
  (servis) *jobs, parts & prices, total, workshop name*. Validasi jam perangkat;
  crop wajib; kuota terpisah reset tiap tanggal 1.
- Backup: format `com.vera.backup`, file
  `vera-backup-*`, ZIP berisi manifest + attachment; restore menggantikan
  seluruh data lokal; batas attachment & ukuran; validasi path (path traversal
  ditolak).
- Foto attachment maksimal **10 MB** di form; PDF hanya lampiran dokumen.
- Langganan: SKU `yearly`, Annual + Lifetime, trial 2 bulan lalu auto-renew;
  sisanya melalui Play Billing.
- Default reminder: STNK 30 hari; onboarding menyarankan 7 hari;
  pengingat jam harian `reminder_time_minutes` + `reminder_lead_days`.

## 1. Tujuan produk

Aplikasi asisten kendaraan pribadi untuk pemilik mobil/motor, terutama Indonesia.
Semua catatan kendaraan tersimpan lokal. Motto (maskot AI) membantu menjawab dari
catatan, membaca struk, dan mengingatkan servis/pajak/dokumen.

Tagline: **"Catat, rawat, berangkat bareng Motto."**

## 2. Desain visual (teramati)

### Palet

| Peran | Warna | Catatan |
|---|---|---|
| Primary | Royal blue `~#1B4FD8` | splash, promo, aksen utama |
| Accent | Blue `~#2563EB` | link, tab aktif, chart |
| Background | Off-white `~#F5F5F7` | screen utama |
| Surface | White `#FFFFFF` | card, bubble, nav |
| Text primary | Near-black `~#1C1C1E` | heading, nominal |
| Text secondary | Gray `~#6B7280` | subjudul, meta |
| Dark action | Near-black `~#1F2937` | user bubble, FAB, chip aktif |
| Warning/due | Amber/orange | badge jatuh tempo, reminder hero |
| Success | Green | km/L, selesai |
| Border/soft | `~#E5E7EB` | divider, progress track |
| Nav aktif | Light blue `~#E8F0FE` | pill Beranda/Riwayat/Insight |

### Tipografi

- Heading & body: **Sora** (5 weight, font di-bundle).
- Ikon: **Material Symbols** Outlined/Rounded/Sharp + MaterialIcons.

### Bentuk

- Radius card besar ~16–24 px.
- Chip & tab = pill.
- Bottom nav floating rounded + FAB hitam di tengah.
- White card dengan shadow sangat halus.
- Bahasa default Indonesia; English tersedia.

### Mascot

Motto = robot 3D kawaii biru, badan bulat, antena seperti telinga, visor hitam
mengilap, mata cyan, pipi pink, lampu kuning, gauge di perut, satu roda.
15 ekspresi/pose siap pakai.

## 3. Navigasi

Beranda:
```
┌────────────────────────────────────┐
│ Halo, azmi         Minggu, 25 Okt  │
│ [🌙]                                │
│ [Avanza] [Brio] [Vario 160]        │
│                                    │
│ ⚠ Ban Avanza tinggal 5 hari lagi   │
│    jatuh tempo 30 Okt.              │
│                         Catat servis│
│                                    │
│ Odometer terakhir           41.300 │
│                                    │
│ ┌──────┬──────┬──────┬──────┐     │
│ │Garasi│Rawat │Ingat │ BBM  │     │
│ ├──────┼──────┼──────┼──────┤     │
│ │Odom. │Pajak │Biaya │Dok.  │     │
│ └──────┴──────┴──────┴──────┘     │
│                                    │
│ Ada yang mau ditanyain?           │
│ Motto jawab dari catatanmu.        │
│ [Tanya Motto]             [Motto]   │
│                                    │
│      +                             │
│ [Beranda] [Riwayat] [Insight] [⚙]  │
└────────────────────────────────────┘
```

4 tab utama: Beranda, Riwayat, Insight, Pengaturan. FAB `+` membuka action sheet
untuk BBM, Odometer, Perawatan, Pengeluaran, Pajak, Dokumen.

## 4. Layar & komponen

### 4.1 Onboarding / login (desain usulan)

- Splash dengan Motto + logo, brand royal blue.
- 2–3 halaman pengenalan fitur (asli memakai 8 marketing slide).
- Login Google opsional; tombol "Lewati" tetap.
- Pilih kendaraan pertama dari katalog mobil/motor.

### 4.2 Beranda

- Greeting + tanggal + toggle mode gelap.
- Horizontal vehicle chips.
- Reminder card paling dekat, CTA ke form servis/pajak/dokumen terkait.
- Ringkasan odometer terakhir.
- Quick menu 2×4 dengan ikon berwarna.
- Promo Tanya Motto.
- Bottom nav + FAB.

### 4.3 Garasi (multi-vehicle)

**Teramati:** 47 merek mobil, 34 merek motor, masing-masing model current/legacy.

**Usulan model data:**
```
Vehicle {
  id, name, type: car|motorcycle,
  brand, model, year, plate,
  initialOdometer, createdAt,
  photoPath?, notes?
}
```

Kartu kendaraan: foto/bentuk kendaraan, nama, plat, odometer, jumlah catatan.
Tambah: pilih jenis → merek → model (search) → tahun/plat/odometer awal.
Edit, arsipkan, hapus (konfirmasi).

### 4.4 BBM

Form (desain usulan; field inferensi dari screenshot + aset):
- Tanggal
- Kendaraan
- Odometer
- Liter
- Harga per liter (opsional; total dihitung otomatis)
- Total biaya
- Jenis BBM (Pertamax/Pertalite/Pertamax Turbo/Solar/listrik/dll)
- SPBU / lokasi (teks bebas)
- Catatan
- Pindai struk (kamera → crop → AI prefill → user review)
- Lampiran foto struk

Riwayat BBM:
- Header total bulan + rata-rata km/L.
- Bar chart bulanan.
- Daftar pengisian: liter, jenis, tanggal, odometer, SPBU, total, km/L.
- Filter semua kendaraan dengan counter.
- CTA `+ Isi BBM`.

### 4.5 Odometer

- Form tanggal + km + catatan + foto opsional.
- Riwayat kenaikan jarak antar-entri.
- Tidak mengizinkan km mundur di bawah entri sebelumnya (validasi usulan).

### 4.6 Perawatan / servis

- Form tanggal, kendaraan, odometer, kategori servis, item/biaya,
  bengkel, catatan, lampiran foto/PDF.
- Kategori 18: battery, body, brake, cabin, charging, climate, coolant, cooling,
  diagnostics, electrical, engine, ev, filter, fluids, fuel, oil, other, service,
  speed, suspension, tire, transmission.
- Kategori custom + interval tanggal/odometer (Play Store description).
- Pindai struk servis (kamera → crop → AI prefill).
- Opsi buat pengingat otomatis dari servis.

### 4.7 Pengeluaran

- Form tanggal, kendaraan, kategori, nominal, keterangan, lampiran.
- Kategori: accessories, car_wash, insurance, other, parking, toll.
- Rekap per bulan/kategori.

### 4.8 Perpajakan

- Form jenis pajak (tahunan/5 tahunan/lainnya), nominal, tanggal jatuh tempo,
  kendaraan, catatan, lampiran.
- Pengingat notifikasi lokal.

### 4.9 Dokumen

- Jenis: BPKB, STNK, insurance, purchase_document, service_invoice, warranty, other.
- Tanggal dokumen + masa berlaku + kendaraan.
- Lampiran lokal: foto maksimal 10 MB (validasi AOT); PDF maksimal 15 MB (privacy §5).
- PDF tidak dikirim ke AI (privacy §5).

### 4.10 Pengingat

Tampilan teramati:
- Header `Pengingat`.
- Bubble Motto: jumlah perlu tindakan + saran terdekat.
- Filter kendaraan.
- Tab pill `Semua 3` / `Perlu tindakan 2` / `Selesai 1`.
- Card: ikon, judul, jenis+deadline, kendaraan, badge sisa hari, aksi.
- Bagian `Selesai` dengan check hijau.

Aturan usulan:
- Reminder punya `dueType: date|odometer`, `dueDate?`, `dueOdometer?`,
  `repeatInterval?`, `source: service|tax|document|custom`, `completedAt?`.
- Status `done` / `overdue` / `soon` / `upcoming`.
- Notifikasi lokal dijadwalkan; receiver reboot menjadwalkan ulang.

### 4.11 Riwayat (timeline)

- Tab bulan + total per bulan.
- Filter kendaraan & jenis.
- Bubble ringkasan Motto (jumlah catatan, pengeluaran terbesar).
- Timeline: ikon, judul, detail tanggal/odometer, nominal atau delta km,
  chip kendaraan.
- Tap card → detail; edit/hapus sesuai tipe.
- Bottom nav Riwayat aktif.

### 4.12 Insight

Teramati:
- Header `Insight` + subtitle `Ringkasan biaya dan penggunaan`.
- Vehicle selector.
- Tabs Minggu / Bulan / Tahun / Custom.
- Bubble Motto ringkasan.
- Kartu Jarak tempuh, Konsumsi BBM, Pengeluaran + tren vs periode lalu.
- Kartu BBM: estimasi sisa jarak, rata-rata km/L, progress bar,
  perkiraan isi berikutnya (hari), line chart tren efisiensi W1–W5.

Perhitungan minimum:
```
distance = lastOdometer - firstOdometer
fuelEfficiency = distance / liters
costPerKm = totalExpense / distance
nextFillEstimate = remainingRange / avgDailyDistance
```

### 4.13 Tanya Motto (chat)

Teramati:
- Header avatar Motto, `Tanya Motto`, subtitle.
- Bubble user gelap rata kanan; bubble Motto putih rata kiri.
- Kartu sitasi `Lihat sumber` + jumlah catatan + chevron.
- Input `Tanya atau ceritakan yang mau dicatat...`, tombol kirim bulat gelap.
- Footer `Tanyain apapun soal kendaraanmu ke Motto.`

Kontrak usulan (backend terpisah, jangan tiru kredensial original):
- `POST /v1/assistant` (endpoint asli teramati; kontrak usulan di bawah).
- Kirim `{message, history[], vehicleLabels[], contextRecords[]}`; terima `{answer, sources[], suggestedActions[]}`.
- `suggestedActions` boleh membuka form tambah record; tidak langsung menulis DB.
- Riwayat lokal per `googleAccountHash + environment`.
- Draft & chat kedaluwarsa 90 hari.
- Kuota chat per akun per bulan WIB.
- Google Sign-In opsional; token Google untuk verifikasi server.
- Tampilkan disclaimer AI dapat keliru.

### 4.14 Pindai struk

- Buka dari form BBM/perawatan.
- Kamera/galeri → crop wajib ditawarkan (batal = tidak kirim).
- Kirim foto + nonce kuota + metadata teknis.
- AI mengembalikan kandidat field.
- Tampilkan hasil untuk dikoreksi; tidak auto-save.
- Jatah pindai bulanan terpisah dari chat.
- Hanya BBM & servis yang didukung.

### 4.15 QR Subsidi Tepat

- Buka scanner kamera.
- ML Kit barcode membaca QR on-device.
- Simpan isi QR hanya jika user memilih.
- QR tidak disertakan backup ZIP.

### 4.16 Pengaturan

Desain usulan berdasarkan manifest + privacy:
- Tampilan (terang/gelap/sistem, bahasa ID/EN).
- Kendaraan default.
- Pengingat (jam notifikasi).
- Backup & Pulihkan (ZIP).
- Hapus semua data.
- Akun Google / logout / riwayat chat.
- Langganan (Annual/Lifetime).
- Legal: privasi & ketentuan.
- Export Debug Logs.
- Bantuan & Masalah (email/share).

## 5. Data model — 17 tabel Drift (terverifikasi dari `libapp.so`)

Nama tabel & kolom berikut dibangun ulang dari string AOT; gunakan sebagai
acuan, bukan salinan persis:

```
vehicles(id, vehicle_type /* car|motorcycle */, brand, model, year, plate,
         nickname, display_order, initial_odometer, current_odometer,
         fuel_type_id?, is_active, created_at, updated_at)

odometer_logs(id, vehicle_id FK, date, odometer /* km */,
              notes?, source_record_id?, created_at, updated_at)

fuel_logs(id, vehicle_id FK, date, odometer, fuel_type_id?,
          liters, price_per_liter, total_cost, station?,
          notes?, attachment_id?, created_at, updated_at)

fuel_types(id, name UNIQUE COLLATE NOCASE, unit_price?,
           is_hidden, is_default, created_at)

maintenances(id, vehicle_id FK, parent_id? /* lanjutan dari jadwal */,
             date, odometer, title?, workshop_id?, total_cost,
             category_id?, notes?, next_date?, next_odometer?,
             attachment_id?, created_at, updated_at)

maintenance_cost_items(id, maintenance_id FK, name, cost)

maintenance_categories(id, vehicle_type, name UNIQUE /* per type */,
                       interval_months?, interval_km?, created_at)

maintenance_intervals /* jadwal target berikutnya dari kategori */ (...)

expenses(id, vehicle_id FK, date, category /* accessories|car_wash|insurance|
         other|parking|toll */, title, amount, notes?, attachment_id?,
         created_at, updated_at)

tax_payments(id, vehicle_id FK, type /* tahunan|5_tahunan */,
             due_date, amount, notes?, reminder_id?, attachment_id?,
             created_at, updated_at)

documents(id, vehicle_id FK, type /* stnk|bpkb|insurance|purchase_document|
          service_invoice|warranty|other */, title,
          issue_date?, expiry_date?, notes?, attachment_id?,
          created_at, updated_at)

reminders(id, vehicle_id FK, type /* maintenance|tax|document */,
          source_id?, document_id?, title, due_date?,
          due_odometer?, target_km?, repeat_interval_months?,
          lead_days, completed_at?, created_at, updated_at)

workshops(id, name, address?, phone?, notes?, rating?, created_at)

attachments(id, mime_type, path, size_bytes, created_at)

app_preferences(key, value)

entitlements(id, plan /* yearly|lifetime|trial */, status,
             expires_at?, source /* play_billing */, updated_at)

assistant_sessions(id, owner /* account_key */, environment, active,
                   epoch, garage_generation, created_at, updated_at)

assistant_messages(id, session_id FK, role, content,
                   source_ids?, reply_to?, status /* pending|done|
                   interrupted|error */, created_at)

assistant_drafts(id, owner, environment, status
                 /* collecting|awaiting_confirmation|committed */,
                 fields_json, local_json, summary_id?, updated_at)
```

Index unik:
```
fuel_types_name_unique ON fuel_types(name COLLATE NOCASE)
maintenance_categories_type_name_unique ON maintenance_categories(vehicle_type, name COLLATE NOCASE)
assistant_one_active_session ON assistant_sessions(active) WHERE active = 1
assistant_one_unfinished_draft ON assistant_drafts(owner, environment) WHERE status IN ('collecting','awaiting_confirmation')
```

Insight (rumus dari string `libapp.so`):
```
avg_km_per_litre = sum(valid forward interval km) / sum(corresponding litres)
  # butuh 2+ pengisian penuh; interval tidak maju dikecualikan
jarak_bulan      = last_odometer - first_odometer pada rentang
biaya_per_km     = total biaya / jarak tercatat (tanpa jarak inferred)
remaining_range  = total_liters * avg_km_per_litre - (odometer_now - last_full_odometer)
```

## 6. Validasi & aturan bisnis (usulan)

- Nominal ≥ 0; liter > 0; odometer ≥ 0.
- Total BBM = liter × harga/liter bila keduanya diisi.
- Odometer baru tidak boleh mundur dari entri terakhir kendaraan.
- Hapus kendaraan harus konfirmasi dan menjelaskan data yang ikut terhapus.
- Backup ZIP tidak terenkripsi → warning eksplisit.
- Backup exclude: sesi login, QR, chat, draft, permintaan pending.
- Foto attachment maksimal 10 MB (validasi teramati); PDF hanya lampiran dokumen; tidak dikirim ke AI.
- Chat tidak boleh menulis/menghapus catatan tanpa form manual user.
- Semua AI prefill harus bisa diedit & dikonfirmasi.

## 7. Keamanan

- Simpan catatan lokal; jangan menyalin API key/token asli.
- Enkripsi token sesi lokal (privacy: `VERA_TOKEN_ENCRYPTION_KEY`).
- Jangan mengirim seluruh DB ke AI; kirim konteks minimum + sitasi.
- Log lokal rolling; export hanya aksi manual user.
- Jangan log token Google, isi chat, isi PDF, isi QR.
- Network: Google Sign-In, chat, scan, billing, license, app update.
- Tidak ada permission lokasi/kontak/mikrofon.

## 8. Monetisasi

- Annual: normal Rp48.000/tahun; promo eligible 2 bulan gratis → Rp12.000/12 bulan.
- Lifetime: normal Rp129.000; diskon 55% (contoh Rp58.050).
- Harga & promo berasal dari Play Billing, bukan hard-code.
- Catatan lokal tetap tersedia; chat AI premium memakai langganan.

## 9. Kriteria selesai (checklist implementasi)

- [ ] Beranda dengan vehicle chips, reminder hero, 8 quick menu, chat card, nav+FAB
- [ ] CRUD kendaraan dari katalog 47+34 merek
- [ ] CRUD odometer + validasi mundur
- [ ] CRUD BBM + hitung km/L + riwayat + chart bulanan
- [ ] CRUD servis + kategori + biaya item + bengkel + lampiran
- [ ] CRUD pengeluaran 6 kategori
- [ ] CRUD pajak + due date
- [ ] CRUD dokumen + PDF lampiran lokal
- [ ] CRUD pengingat date/odometer + notifikasi + reboot receiver
- [ ] Riwayat gabungan + filter bulan/kendaraan/jenis
- [ ] Insight 4 periode + kartu + chart + estimasi isi
- [x] Tanya Motto dengan sitasi + form suggestion + history/draft
- [x] Scan struk crop + prefill + konfirmasi
- [ ] QR scan on-device
- [ ] Backup ZIP + warning + exclude list
- [ ] Pengaturan: tema, bahasa (navigasi saja), hapus data, legal, log, bantuan
- [ ] Google Sign-In + billing via backend sendiri
- [ ] Tes CRUD, kalkulasi, reminder, backup roundtrip

## 10. Unknown / perlu bukti tambahan

- Route/class Dart & model internal pasti: tidak ada di base APK.
- Warna/font/spacing presisi: masih estimasi dari screenshot.
- Field form persis, API contract, endpoint, kredensial: jangan ditiru;
  tentukan ulang untuk implementasi baru.
- Interval notifikasi default, aturan kuota presisi, detail kategori custom.
- Split arm64 sudah tersedia; yang belum: dekompilasi AOT penuh (blok Dart tidak diekspos REA sebagai pseudo-kode, hanya string + metadata snapshot).
