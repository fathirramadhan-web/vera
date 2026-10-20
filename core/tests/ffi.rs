use vera_core::ffi;

fn j(res: String) -> serde_json::Value { serde_json::from_str(&res).unwrap() }

fn seed(db: &str) -> (usize, i64, i64) {
    let h = ffi::open_handle(db).unwrap();
    let v = j(ffi::call(h, "vehicle.add", r#"{"vehicle_type":"car","brand":"Toyota","model":"Avanza","year":2022,"plate":null,"nickname":null,"initial_odometer":0.0}"#));
    let vid = v["data"]["id"].as_i64().unwrap();
    let f = j(ffi::call(h, "fuel.add", &format!(r#"{{"vehicle_id":{vid},"date":"2026-01-01","odometer":100.0,"fuel_type_id":null,"liters":10.0,"price_per_liter":10000.0,"station":null,"notes":null}}"#)));
    (h, vid, f["data"].as_i64().unwrap())
}

#[test]
fn ffi_vehicle_add_then_list() {
    let dir = tempfile::tempdir().unwrap();
    let h = ffi::open_handle(&dir.path().join("a.sqlite").to_string_lossy()).unwrap();

    let res = ffi::call(h, "vehicle.add", r#"{"vehicle_type":"car","brand":"Toyota","model":"Avanza","year":2022,"plate":null,"nickname":null,"initial_odometer":1000.0}"#);
    let v: serde_json::Value = serde_json::from_str(&res).unwrap();
    assert_eq!(v["ok"], true, "{res}");
    let id = v["data"]["id"].as_i64().unwrap();
    assert!(id > 0);

    let res = ffi::call(h, "vehicle.list", "{}");
    let v: serde_json::Value = serde_json::from_str(&res).unwrap();
    assert_eq!(v["ok"], true, "{res}");
    assert_eq!(v["data"].as_array().unwrap().len(), 1);
    assert_eq!(v["data"][0]["brand"], "Toyota");
}

#[test]
fn ffi_unknown_method_returns_error() {
    let dir = tempfile::tempdir().unwrap();
    let h = ffi::open_handle(&dir.path().join("b.sqlite").to_string_lossy()).unwrap();
    let res = ffi::call(h, "nope", "{}");
    let v: serde_json::Value = serde_json::from_str(&res).unwrap();
    assert_eq!(v["ok"], false);
    assert!(v["error"].as_str().unwrap().contains("unknown method"));
}

#[test]
fn ffi_fuel_add_then_history_list() {
    let dir = tempfile::tempdir().unwrap();
    let (h, _, _) = seed(&dir.path().join("a2.sqlite").to_string_lossy());
    let v = j(ffi::call(h, "history.list", "{}"));
    assert_eq!(v["data"].as_array().unwrap().len(), 1, "{v}");
    assert_eq!(v["data"][0]["kind"], "fuel");
}

#[test]
fn ffi_entry_remove_removes_history_row() {
    let dir = tempfile::tempdir().unwrap();
    let (h, _, id) = seed(&dir.path().join("b2.sqlite").to_string_lossy());
    let v = j(ffi::call(h, "entry.remove", &format!(r#"{{"kind":"fuel","id":{id}}}"#)));
    assert_eq!(v["ok"], true, "{v}");
    let v = j(ffi::call(h, "history.list", "{}"));
    assert_eq!(v["data"].as_array().unwrap().len(), 0, "{v}");
}

#[test]
fn ffi_entry_remove_rejects_unknown_kind() {
    let dir = tempfile::tempdir().unwrap();
    let (h, _, id) = seed(&dir.path().join("c2.sqlite").to_string_lossy());
    let v = j(ffi::call(h, "entry.remove", &format!(r#"{{"kind":"evil","id":{id}}}"#)));
    assert_eq!(v["ok"], false, "{v}");
}

#[test]
fn ffi_history_filter_by_kind_and_date() {
    let dir = tempfile::tempdir().unwrap();
    let (h, vid, _) = seed(&dir.path().join("d2.sqlite").to_string_lossy());
    j(ffi::call(h, "odometer.add", &format!(r#"{{"vehicle_id":{vid},"date":"2026-02-02","odometer":200.0,"notes":null}}"#)));
    let v = j(ffi::call(h, "history.list", r#"{"kind":"odometer"}"#));
    assert_eq!(v["data"].as_array().unwrap().len(), 1, "{v}");
    let v = j(ffi::call(h, "history.list", r#"{"date_from":"2026-02-01","date_to":"2026-02-28"}"#));
    assert_eq!(v["data"].as_array().unwrap().len(), 1, "{v}");
}

#[test]
fn ffi_odometer_add_rejects_backward_reading() {
    let dir = tempfile::tempdir().unwrap();
    let (h, vid, _) = seed(&dir.path().join("e2.sqlite").to_string_lossy());
    let v = j(ffi::call(h, "odometer.add", &format!(r#"{{"vehicle_id":{vid},"date":"2026-01-02","odometer":50.0,"notes":null}}"#)));
    assert_eq!(v["ok"], false, "{v}");
    assert!(v["error"].as_str().unwrap().contains("odometer"), "{v}");
}

#[test]
fn ffi_attachment_add_then_list() {
    let dir = tempfile::tempdir().unwrap();
    let h = ffi::open_handle(&dir.path().join("f2.sqlite").to_string_lossy()).unwrap();
    let v = j(ffi::call(h, "attachment.add", &format!(r#"{{"kind":"fuel","entry_id":1,"mime_type":"image/jpeg","path":"/tmp/a.jpg","size_bytes":42}}"#)));
    assert_eq!(v["ok"], true, "{v}");
    let v = j(ffi::call(h, "attachment.list", r#"{"kind":"fuel","entry_id":1}"#));
    assert_eq!(v["data"].as_array().unwrap().len(), 1, "{v}");
}

#[test]
fn ffi_wipe_removes_all_user_data() {
    let dir = tempfile::tempdir().unwrap();
    let (h, _, _) = seed(&dir.path().join("g2.sqlite").to_string_lossy());
    let v = j(ffi::call(h, "data.wipe", "{}"));
    assert_eq!(v["ok"], true, "{v}");
    let v = j(ffi::call(h, "history.list", "{}"));
    assert_eq!(v["data"].as_array().unwrap().len(), 0, "{v}");
    let v = j(ffi::call(h, "vehicle.list", "{}"));
    assert_eq!(v["data"].as_array().unwrap().len(), 0, "{v}");
}

#[test]
fn ffi_entry_get_and_update_roundtrip() {
    let dir = tempfile::tempdir().unwrap();
    let (h, _, id) = seed(&dir.path().join("h2.sqlite").to_string_lossy());
    let v = j(ffi::call(h, "entry.get", &format!(r#"{{"kind":"fuel","id":{id}}}"#)));
    assert_eq!(v["ok"], true, "{v}");
    assert_eq!(v["data"]["liters"], 10.0, "{v}");
    let v = j(ffi::call(h, "entry.update", &format!(r#"{{"kind":"fuel","id":{id},"fields":{{"liters":12.0,"notes":"revisi"}}}}"#)));
    assert_eq!(v["ok"], true, "{v}");
    let v = j(ffi::call(h, "entry.get", &format!(r#"{{"kind":"fuel","id":{id}}}"#)));
    assert_eq!(v["data"]["liters"], 12.0, "{v}");
    assert_eq!(v["data"]["notes"], "revisi", "{v}");
}

#[test]
fn ffi_wipe_keeps_master_catalogs() {
    let dir = tempfile::tempdir().unwrap();
    let (h, _, _) = seed(&dir.path().join("i2.sqlite").to_string_lossy());
    j(ffi::call(h, "data.wipe", "{}"));
    let v = j(ffi::call(h, "backup.export", "{}"));
    assert_eq!(v["ok"], true, "{v}");
}

#[test]
fn ffi_edit_odometer_recomputes_current_max() {
    let dir = tempfile::tempdir().unwrap();
    let (h, vid, fid) = seed(&dir.path().join("j2.sqlite").to_string_lossy());
    // seed belum punya odometer_logs; tambah dua bacaan
    let o = j(ffi::call(h, "odometer.add", &format!(r#"{{"vehicle_id":{vid},"date":"2026-01-02","odometer":200.0,"notes":null}}"#)));
    let oid = o["data"].as_i64().unwrap();
    let v: serde_json::Value = serde_json::from_str(&ffi::call(h, "vehicle.list", "{}")).unwrap();
    let before = v["data"][0]["current_odometer"].as_f64().unwrap();
    assert_eq!(before, 200.0);
    // ubah ke 300 → current ikut naik; hapus → turun ke MAX entri tersisa
    j(ffi::call(h, "entry.update", &format!(r#"{{"kind":"odometer","id":{oid},"fields":{{"odometer":300.0}}}}"#)));
    let v: serde_json::Value = serde_json::from_str(&ffi::call(h, "vehicle.list", "{}")).unwrap();
    assert_eq!(v["data"][0]["current_odometer"].as_f64().unwrap(), 300.0);
    j(ffi::call(h, "entry.remove", &format!(r#"{{"kind":"odometer","id":{oid}}}"#)));
    let v: serde_json::Value = serde_json::from_str(&ffi::call(h, "vehicle.list", "{}")).unwrap();
    assert_eq!(v["data"][0]["current_odometer"].as_f64().unwrap(), 100.0, "{v}");
    // hapus jg fuel id -> current kembali ke initial 0
    j(ffi::call(h, "entry.remove", &format!(r#"{{"kind":"fuel","id":{fid}}}"#)));
    let v: serde_json::Value = serde_json::from_str(&ffi::call(h, "vehicle.list", "{}")).unwrap();
    assert_eq!(v["data"][0]["current_odometer"].as_f64().unwrap(), 0.0, "{v}");
}

#[test]
fn ffi_history_includes_fuel_liters_and_handles_null_tax_due_date() {
    let dir = tempfile::tempdir().unwrap();
    let (h, vid, _) = seed(&dir.path().join("k2.sqlite").to_string_lossy());
    let t = j(ffi::call(h, "tax.add", &format!(r#"{{"vehicle_id":{vid},"tax_type":"Tahunan","due_date":null,"amount":100000.0,"notes":null}}"#)));
    assert_eq!(t["ok"], true, "{t}");
    let v = j(ffi::call(h, "history.list", "{}"));
    assert_eq!(v["ok"], true, "{v}");
    let rows = v["data"].as_array().unwrap();
    assert_eq!(rows.len(), 2, "{v}");
    let fuel = rows.iter().find(|r| r["kind"] == "fuel").unwrap();
    assert_eq!(fuel["liters"].as_f64().unwrap(), 10.0);
}

#[test]
fn ffi_maintenance_entry_get_includes_cost_items() {
    let dir = tempfile::tempdir().unwrap();
    let (h, vid, _) = seed(&dir.path().join("m2.sqlite").to_string_lossy());
    let m = j(ffi::call(
        h,
        "maintenance.add",
        &format!(r#"{{"vehicle_id":{vid},"parent_id":null,"date":"2026-12-07","odometer":200.0,"title":"Oli Mesin","workshop_id":null,"category_id":null,"notes":null,"next_date":null,"next_odometer":null,"items":[["Oli",65000.0],["Jasa",15000.0]]}}"#),
    ));
    assert_eq!(m["ok"], true, "{m}");
    let mid = m["data"].as_i64().unwrap();
    let got = j(ffi::call(h, "entry.get", &format!(r#"{{"kind":"maintenance","id":{mid}}}"#)));
    assert_eq!(got["ok"], true, "{got}");
    let items = got["data"]["items"].as_array().unwrap();
    assert_eq!(items.len(), 2, "{got}");
    assert_eq!(items[0]["name"], "Oli");
    assert_eq!(items[0]["cost"], 65000.0);
    assert_eq!(items[1]["name"], "Jasa");
    assert_eq!(items[1]["cost"], 15000.0);
}

#[test]
fn ffi_entry_update_recomputes_fuel_total_cost_and_validates_fields() {
    let dir = tempfile::tempdir().unwrap();
    let (h, vid, fid) = seed(&dir.path().join("u2.sqlite").to_string_lossy());
    // Seed fuel has 10.0 L * 10000.0 = 100000.0. Updating liters -> 12.0 must update total_cost -> 120000.0
    let upd = j(ffi::call(h, "entry.update", &format!(r#"{{"kind":"fuel","id":{fid},"fields":{{"liters":12.0}}}}"#)));
    assert_eq!(upd["ok"], true, "{upd}");
    let got = j(ffi::call(h, "entry.get", &format!(r#"{{"kind":"fuel","id":{fid}}}"#)));
    assert_eq!(got["data"]["total_cost"].as_f64().unwrap(), 120000.0);
    let hist = j(ffi::call(h, "history.list", "{}"));
    assert_eq!(hist["data"][0]["amount"].as_f64().unwrap(), 120000.0);

    // Reject negative odometer / non-positive liters / unknown expense category
    let bad_liters = j(ffi::call(h, "entry.update", &format!(r#"{{"kind":"fuel","id":{fid},"fields":{{"liters":0.0}}}}"#)));
    assert_eq!(bad_liters["ok"], false, "{bad_liters}");
    let bad_odo = j(ffi::call(h, "entry.update", &format!(r#"{{"kind":"fuel","id":{fid},"fields":{{"odometer":-5.0}}}}"#)));
    assert_eq!(bad_odo["ok"], false, "{bad_odo}");

    let eid = j(ffi::call(h, "expense.add", &format!(r#"{{"vehicle_id":{vid},"date":"2026-01-01","category":"parking","title":"Parkir","amount":5000.0,"notes":null}}"#)))["data"].as_i64().unwrap();
    let bad_cat = j(ffi::call(h, "entry.update", &format!(r#"{{"kind":"expense","id":{eid},"fields":{{"category":"bogus"}}}}"#)));
    assert_eq!(bad_cat["ok"], false, "{bad_cat}");
}

