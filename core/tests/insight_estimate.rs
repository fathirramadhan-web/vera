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

#[test]
fn summary_hitung_jarak_semua_log_total_biaya_dan_efisiensi_interval() {
    let db = vera_core::open_in_memory().unwrap();
    let a = vehicle::add(&db, v()).unwrap();
    fuel::log_fuel(&db, NewFuelLog {
        vehicle_id: a.id, date: "2026-12-07".into(), odometer: 5200.0,
        fuel_type_id: None, liters: 4.0, price_per_liter: Some(10_000.0),
        station: None, notes: None,
    }).unwrap();
    fuel::log_fuel(&db, NewFuelLog {
        vehicle_id: a.id, date: "2026-12-07".into(), odometer: 5360.0,
        fuel_type_id: None, liters: 4.0, price_per_liter: Some(10_000.0),
        station: None, notes: None,
    }).unwrap();
    fuel::log_fuel(&db, NewFuelLog {
        vehicle_id: a.id, date: "2026-12-07".into(), odometer: 5520.0,
        fuel_type_id: None, liters: 4.0, price_per_liter: Some(10_000.0),
        station: None, notes: None,
    }).unwrap();
    vera_core::maintenance::log_maintenance(&db, NewMaintenance {
        vehicle_id: a.id, parent_id: None, date: "2026-12-07".into(), odometer: 5580.0,
        category_id: None, title: Some("Oli Mesin".into()), workshop_id: None,
        notes: None, items: vec![("Total".into(), 80_000.0)],
        next_odometer: None, next_date: None,
    }).unwrap();
    vera_core::maintenance::log_tax(&db, NewTaxPayment {
        vehicle_id: a.id, tax_type: "Tahunan".into(),
        due_date: Some("2026-12-07".into()), amount: 250_000.0, notes: None,
    }).unwrap();
    vera_core::maintenance::log_expense(&db, NewExpense {
        vehicle_id: a.id, date: "2026-12-07".into(), category: "parking".into(),
        title: "Parkir".into(), amount: 20_000.0, notes: None,
    }).unwrap();

    let s = insight::summary(&db, a.id, "2026-12-01", "2026-12-07").unwrap();
    assert_eq!(s.distance_km, 380.0);
    assert_eq!(s.total_cost, 470_000.0);
    assert_eq!(s.interval_km_per_liter, Some(40.0));
    assert_eq!(s.best_km_per_liter, Some(40.0));
}
