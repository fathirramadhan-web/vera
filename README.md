# VERA

**V**ehicle · **E**xpense · **R**eminder · **A**ssistant

Asisten kendaraan offline-first berbasis Rust, diimplementasikan ulang dari
spesifikasi hasil analisis statis aplikasi referensi v1.1.0. Seluruh data tersimpan lokal.

## Arsitektur

- `core/` — Rust core (`vera-core`): SQLite via rusqlite (bundled),
  model domain, validasi, insight, backup ZIP. Dapat dikompilasi dan diuji
  secara lokal.
- `docs/` — REA report + spesifikasi fitur, UI, data model, dan alur.

## Status

Fase 1 selesai: skema 17 tabel, CRUD kendaraan/BBM/odometer/servis/biaya/
pajak/dokumen/pengingat, kalkulasi insight, backup-roundtrip, 4 tes lulus.

## Jalankan

```
cd /home/ubuntu/vera
cargo test
```

## Catatan

Dokumen REA dan spesifikasi di `docs/` berasal dari analisis artefak publik.
Tidak ada kredensial, kunci API, atau kode sumber aplikasi lain yang disalin.
