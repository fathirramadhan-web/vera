use vera_core::ffi;

fn tmp(name: &str) -> String {
    let p = std::env::temp_dir().join(name);
    let _ = std::fs::remove_file(&p);
    p.to_string_lossy().into_owned()
}

#[test]
fn backup_roundtrip_via_ffi() {
    let path = tmp("vera-ffi-backup.db");
    let h = ffi::open_handle(&path).unwrap();
    let call = |m: &str, a: &str| -> serde_json::Value {
        let v: serde_json::Value = serde_json::from_str(&ffi::call(h, m, a)).unwrap();
        assert_eq!(v["ok"], true, "{m}: {v}");
        v["data"].clone()
    };

    let v = call("vehicle.add", r#"{"vehicle_type":"car","brand":"Honda","model":"Civic","year":2020,"plate":null,"nickname":null,"initial_odometer":0}"#);
    let vid = v["id"].as_i64().unwrap();
    call("expense.add", &format!(r#"{{"vehicle_id":{vid},"date":"2026-01-20","category":"other","amount":75000,"title":"Bensin"}}"#));

    let b64 = call("backup.export", "{}").as_str().unwrap().to_string();
    assert!(!b64.is_empty());

    call("vehicle.remove", &format!(r#"{{"id":{vid}}}"#));
    assert!(call("vehicle.list", "{}").as_array().unwrap().is_empty());

    let manifest = call("backup.import", &format!(r#"{{"base64":"{b64}"}}"#));
    assert_eq!(manifest["table_counts"]["vehicles"], 1);
    let rows = call("vehicle.list", "{}");
    assert_eq!(rows.as_array().unwrap().len(), 1);
    assert_eq!(rows[0]["brand"], "Honda");

    let bad: serde_json::Value = serde_json::from_str(
        &ffi::call(h, "backup.import", r#"{"base64":"bm90IGEgemlw"}"#)).unwrap();
    assert_eq!(bad["ok"], false);
    unsafe { ffi::close_handle(h) };
    let _ = std::fs::remove_file(&path);
}

#[test]
fn backup_import_menjaga_urutan_fk_semua_tabel() {
    let db = vera_core::open_in_memory().unwrap();
    let src_dir = std::env::temp_dir().join("vera-backup-fk-src");
    let dst_dir = std::env::temp_dir().join("vera-backup-fk-dst");
    let _ = std::fs::remove_dir_all(&src_dir);
    let _ = std::fs::remove_dir_all(&dst_dir);
    std::fs::create_dir_all(src_dir.join("attachments")).unwrap();
    let file_path = src_dir.join("attachments/nota.jpg");
    std::fs::write(&file_path, b"IMG-FK").unwrap();

    let att_id = vera_core::entry::attachment_add(
        &db, "maintenance", 1, "image/jpeg", file_path.to_str().unwrap(), 6,
    ).unwrap();

    {
        let conn = db.lock().unwrap();
        conn.execute(
            "INSERT INTO fuel_types(id,name,unit_price,is_hidden,is_default,created_at) VALUES(10,'Pertamax',12950,0,1,'2026-01-01')",
            [],
        ).unwrap();
        conn.execute(
            "INSERT INTO workshops(id,name,created_at) VALUES(20,'AHASS Resmi','2026-01-01')",
            [],
        ).unwrap();
        conn.execute(
            "INSERT INTO maintenance_categories(id,vehicle_type,name,interval_km,created_at) VALUES(30,'motorcycle','Oli Mesin',2000,'2026-01-01')",
            [],
        ).unwrap();
        conn.execute(
            "INSERT INTO vehicles(id,vehicle_type,brand,model,year,plate,nickname,display_order,initial_odometer,current_odometer,fuel_type_id,created_at,updated_at)
             VALUES(1,'motorcycle','Honda','Vario 125',2024,'B 9999 VV','Vario',0,1000,1500,10,'2026-01-01','2026-01-01')",
            [],
        ).unwrap();
        conn.execute(
            "INSERT INTO fuel_logs(id,vehicle_id,date,odometer,fuel_type_id,liters,price_per_liter,total_cost,attachment_id,created_at,updated_at)
             VALUES(1,1,'2026-01-05',1500,10,4.0,10000,40000,?1,'2026-01-05','2026-01-05')",
            [att_id],
        ).unwrap();
        // Child maintenance row inserted with lower id referencing higher parent id to verify topological order.
        conn.execute(
            "INSERT INTO maintenances(id,vehicle_id,parent_id,date,odometer,title,workshop_id,total_cost,category_id,attachment_id,created_at,updated_at)
             VALUES(2,1,NULL,'2026-01-02',1200,'Servis Induk',20,50000,30,?1,'2026-01-02','2026-01-02')",
            [att_id],
        ).unwrap();
        conn.execute(
            "INSERT INTO maintenances(id,vehicle_id,parent_id,date,odometer,title,workshop_id,total_cost,category_id,attachment_id,created_at,updated_at)
             VALUES(1,1,2,'2026-01-06',1500,'Servis Lanjutan',20,80000,30,?1,'2026-01-06','2026-01-06')",
            [att_id],
        ).unwrap();
        conn.execute(
            "INSERT INTO maintenance_cost_items(id,maintenance_id,name,cost) VALUES(1,1,'Oli',60000)",
            [],
        ).unwrap();
        conn.execute(
            "INSERT INTO expenses(id,vehicle_id,date,category,title,amount,attachment_id,created_at,updated_at)
             VALUES(1,1,'2026-01-07','parking','Parkir',10000,?1,'2026-01-07','2026-01-07')",
            [att_id],
        ).unwrap();
        conn.execute(
            "INSERT INTO tax_payments(id,vehicle_id,type,due_date,amount,attachment_id,created_at,updated_at)
             VALUES(1,1,'annual','2026-12-01',250000,?1,'2026-01-01','2026-01-01')",
            [att_id],
        ).unwrap();
        conn.execute(
            "INSERT INTO documents(id,vehicle_id,type,title,attachment_id,created_at,updated_at)
             VALUES(1,1,'stnk','STNK Vario',?1,'2026-01-01','2026-01-01')",
            [att_id],
        ).unwrap();
        conn.execute(
            "INSERT INTO reminders(id,vehicle_id,type,document_id,title,due_date,lead_days,created_at,updated_at)
             VALUES(1,1,'document',1,'Perpanjang STNK','2027-01-01',7,'2026-01-01','2026-01-01')",
            [],
        ).unwrap();
    }

    let bytes = vera_core::backup::export_with_files(&db, Some(&src_dir)).unwrap();
    vera_core::entry::wipe(&db).unwrap();
    let manifest = vera_core::backup::import_with_files(&db, &bytes, Some(&dst_dir)).unwrap();
    assert_eq!(manifest.table_counts["vehicles"], 1);
    assert_eq!(manifest.table_counts["fuel_logs"], 1);
    assert_eq!(manifest.table_counts["maintenances"], 2);
    assert_eq!(manifest.table_counts["reminders"], 1);

    let restored_files = vera_core::entry::attachment_list(&db, "maintenance", 1).unwrap();
    assert_eq!(restored_files.len(), 1);
    let restored_path = restored_files[0]["path"].as_str().unwrap();
    assert!(restored_path.contains("vera-backup-fk-dst"));
    assert_eq!(std::fs::read(restored_path).unwrap(), b"IMG-FK");

    let _ = std::fs::remove_dir_all(&src_dir);
    let _ = std::fs::remove_dir_all(&dst_dir);
}
