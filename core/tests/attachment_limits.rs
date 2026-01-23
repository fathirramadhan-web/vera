use vera_core::{entry, model::*, vehicle};

fn v() -> NewVehicle {
    NewVehicle { vehicle_type: VehicleType::Car, brand: "Toyota".into(), model: "Avanza".into(),
        year: Some(2022), plate: None, nickname: None, initial_odometer: 0.0 }
}

#[test]
fn attachment_ikuti_batas_per_mime() {
    let db = vera_core::open_in_memory().unwrap();
    let a = vehicle::add(&db, v()).unwrap();
    vera_core::fuel::log_odometer(&db, NewOdometerLog {
        vehicle_id: a.id, date: "2026-11-01".into(), odometer: 1000.0, notes: None }).unwrap();

    // foto 11 MB ditolak (batas 10 MB)
    let foto = entry::attachment_add(&db, "odometer", a.id, "image/jpeg", "/tmp/foto.jpg",
        11 * 1024 * 1024);
    assert!(foto.is_err(), "foto di atas 10 MB harus ditolak");

    // foto pas 10 MB diterima
    entry::attachment_add(&db, "odometer", a.id, "image/jpeg", "/tmp/foto.jpg",
        10 * 1024 * 1024).unwrap();

    // PDF 11 MB diterima (batas 15 MB)
    entry::attachment_add(&db, "odometer", a.id, "application/pdf", "/tmp/bpkb.pdf",
        11 * 1024 * 1024).unwrap();

    // PDF 16 MB ditolak
    assert!(entry::attachment_add(&db, "odometer", a.id, "application/pdf", "/tmp/bpkb.pdf",
        16 * 1024 * 1024).is_err());

    // MIME tak dikenal tetap ditolak
    assert!(entry::attachment_add(&db, "odometer", a.id, "image/gif", "/tmp/x.gif", 1).is_err());
}
