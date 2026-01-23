use vera_core::{fuel, insight, model::*, vehicle};

fn v() -> NewVehicle {
    NewVehicle { vehicle_type: VehicleType::Car, brand: "Toyota".into(), model: "Avanza".into(),
        year: Some(2022), plate: None, nickname: None, initial_odometer: 1000.0 }
}

fn fuel_at(db: &vera_core::Db, vid: i64, date: &str, km: f64, liters: f64) {
    fuel::log_fuel(db, NewFuelLog { vehicle_id: vid, date: date.into(), odometer: km,
        fuel_type_id: None, liters, price_per_liter: None, station: None, notes: None }).unwrap();
}

#[test]
fn estimasi_isi_berikutnya_pakai_rata_km_per_liter() {
    // 2 pengisian: 1000 km/10 L, 1200 km/10 L -> efisiensi 20 km/L.
    // Tangki terakhir 10 L -> sisa jarak = 10*20 = 200 km.
    // Rata harian 200 km / 10 hari = 20 km/hari -> isi lagi ~10 hari.
    let db = vera_core::open_in_memory().unwrap();
    let a = vehicle::add(&db, v()).unwrap();
    fuel_at(&db, a.id, "2026-10-01", 1000.0, 10.0);
    fuel_at(&db, a.id, "2026-10-11", 1200.0, 10.0);
    let est = insight::estimate_next_fill(&db, a.id, 10.0, "2026-10-11").unwrap();
    assert_eq!(est.remaining_range_km, Some(200.0));
    assert_eq!(est.days_to_next_fill, Some(10.0));
}

#[test]
fn estimasi_tanpa_odometer_cukup_kembali_none() {
    let db = vera_core::open_in_memory().unwrap();
    let a = vehicle::add(&db, v()).unwrap();
    fuel_at(&db, a.id, "2026-10-01", 1000.0, 10.0);
    let est = insight::estimate_next_fill(&db, a.id, 10.0, "2026-10-01").unwrap();
    assert_eq!(est.remaining_range_km, None);
    assert_eq!(est.days_to_next_fill, None);
}
