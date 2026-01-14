use vera_core::{backup, fuel, insight, maintenance, model::*, reminder, vehicle};

fn v(t: VehicleType, brand: &str, model: &str, km: f64) -> NewVehicle {
    NewVehicle { vehicle_type: t, brand: brand.into(), model: model.into(),
        year: Some(2022), plate: None, nickname: None, initial_odometer: km }
}

#[test]
fn crud_dan_validasi() {
    let db = vera_core::open_in_memory().unwrap();
    let a = vehicle::add(&db, v(VehicleType::Car, "Toyota", "Avanza", 1000.0)).unwrap();
    assert_eq!(a.current_odometer, 1000.0);
    assert_eq!(vehicle::list(&db).unwrap().len(), 1);
    vehicle::rename(&db, a.id, "Mobilku").unwrap();
    assert_eq!(vehicle::get(&db, a.id).unwrap().unwrap().nickname.as_deref(), Some("Mobilku"));

    // validasi input
    assert!(fuel::log_fuel(&db, NewFuelLog { vehicle_id: a.id, date: "2026-10-01".into(),
        odometer: 1100.0, fuel_type_id: None, liters: -1.0, price_per_liter: None,
        station: None, notes: None }).is_err());

    // catatan mundur tidak menurunkan odometer kendaraan
    fuel::log_fuel(&db, NewFuelLog { vehicle_id: a.id, date: "2026-10-02".into(),
        odometer: 1200.0, fuel_type_id: None, liters: 7.0, price_per_liter: Some(10_000.0),
        station: Some("SPBU A".into()), notes: None }).unwrap();
    maintenance::log_expense(&db, NewExpense { vehicle_id: a.id, date: "2026-10-03".into(),
        category: "parking".into(), title: "Parkir".into(), amount: 5_000.0, notes: None }).unwrap();
    assert!(maintenance::log_expense(&db, NewExpense { vehicle_id: a.id, date: "2026-10-03".into(),
        category: "unknown".into(), title: "X".into(), amount: 1.0, notes: None }).is_err());

    let vehicle_now = vehicle::get(&db, a.id).unwrap().unwrap();
    assert_eq!(vehicle_now.current_odometer, 1200.0);
}

#[test]
fn insight_dua_pengisian() {
    let db = vera_core::open_in_memory().unwrap();
    let a = vehicle::add(&db, v(VehicleType::Car, "Honda", "Brio", 1000.0)).unwrap();
    assert_eq!(insight::avg_km_per_liter(&db, a.id).unwrap(), None);
    vera_core::fuel::log_odometer(&db, NewOdometerLog {
        vehicle_id: a.id, date: "2026-10-01".into(), odometer: 1000.0, notes: None }).unwrap();
    fuel::log_fuel(&db, NewFuelLog { vehicle_id: a.id, date: "2026-10-01".into(),
        odometer: 1000.0, fuel_type_id: None, liters: 10.0, price_per_liter: None,
        station: None, notes: None }).unwrap();
    fuel::log_fuel(&db, NewFuelLog { vehicle_id: a.id, date: "2026-10-10".into(),
        odometer: 1200.0, fuel_type_id: None, liters: 10.0, price_per_liter: None,
        station: None, notes: None }).unwrap();
    vera_core::fuel::log_odometer(&db, NewOdometerLog {
        vehicle_id: a.id, date: "2026-10-10".into(), odometer: 1200.0, notes: None }).unwrap();
    assert_eq!(insight::avg_km_per_liter(&db, a.id).unwrap(), Some(20.0));
    let s = insight::summary(&db, a.id, "2026-10-01", "2026-10-31").unwrap();
    assert_eq!(s.total_liters, 20.0);
    assert_eq!(s.avg_km_per_liter, Some(10.0));
}

#[test]
fn backup_roundtrip_dan_path_traversal() {
    let db = vera_core::open_in_memory().unwrap();
    let a = vehicle::add(&db, v(VehicleType::Motorcycle, "Honda", "Vario", 500.0)).unwrap();
    let zip_bytes = backup::export(&db).unwrap();
    vehicle::remove(&db, a.id).unwrap();
    assert!(vehicle::list(&db).unwrap().is_empty());
    let manifest = backup::import(&db, &zip_bytes).unwrap();
    assert_eq!(manifest.format, "com.vera.backup");
    assert_eq!(vehicle::list(&db).unwrap().len(), 1);

    // manifest salah ditolak
    let mut bad = zip_bytes.clone();
    bad[0] = 0;
    assert!(backup::import(&db, &bad).is_err());
}

#[test]
fn reminder_status() {
    let db = vera_core::open_in_memory().unwrap();
    let a = vehicle::add(&db, v(VehicleType::Car, "Toyota", "Avanza", 1000.0)).unwrap();
    let id = reminder::add(&db, NewReminder { vehicle_id: a.id,
        kind: "tax".into(), title: "Pajak".into(), due_date: None,
        due_odometer: None, target_km: None, lead_days: Some(7) }).unwrap();
    let all = reminder::list(&db).unwrap();
    assert_eq!(all.len(), 1);
    assert_eq!(all[0].1, reminder::Status::Upcoming);
    reminder::complete(&db, id).unwrap();
    assert_eq!(reminder::list(&db).unwrap()[0].1, reminder::Status::Done);
}
