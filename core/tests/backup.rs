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
