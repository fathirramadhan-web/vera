use vera_core::ffi;
use serde_json::Value;

fn call(h: usize, m: &str, a: &str) -> Value {
    serde_json::from_str(&ffi::call(h, m, a)).unwrap()
}

#[test]
fn reminder_add_uses_kind_field_and_lists_it() {
    let dir = tempfile::tempdir().unwrap();
    let h = ffi::open_handle(&dir.path().join("r.sqlite").to_string_lossy()).unwrap();
    let v = call(h, "vehicle.add", r#"{"vehicle_type":"car","brand":"Toyota","model":"Avanza","year":2022,"plate":null,"nickname":null,"initial_odometer":0.0}"#);
    let id = v["data"]["id"].as_i64().unwrap();

    let res = call(h, "reminder.add", &format!(
        r#"{{"vehicle_id":{id},"kind":"maintenance","title":"Servis 40.000 km","due_date":"2026-02-01T00:00:00Z","due_odometer":40000.0,"target_km":40000.0,"lead_days":7}}"#
    ));
    assert_eq!(res["ok"], true, "reminder.add: {res}");
    assert!(res["data"].as_i64().unwrap() > 0);

    let list = call(h, "reminder.list", "{}");
    assert_eq!(list["ok"], true, "reminder.list: {list}");
    assert_eq!(list["data"].as_array().unwrap().len(), 1, "{list}");
}

#[test]
fn reminder_complete_marks_done() {
    let dir = tempfile::tempdir().unwrap();
    let h = ffi::open_handle(&dir.path().join("r2.sqlite").to_string_lossy()).unwrap();
    let v = call(h, "vehicle.add", r#"{"vehicle_type":"car","brand":"Toyota","model":"Avanza","year":2022,"plate":null,"nickname":null,"initial_odometer":0.0}"#);
    let id = v["data"]["id"].as_i64().unwrap();
    let res = call(h, "reminder.add", &format!(
        r#"{{"vehicle_id":{id},"kind":"tax","title":"Pajak","due_date":"2026-02-01T00:00:00Z","due_odometer":null,"target_km":null,"lead_days":7}}"#
    ));
    let rid = res["data"].as_i64().unwrap();

    let done = call(h, "reminder.complete", &format!(r#"{{"id":{rid}}}"#));
    assert_eq!(done["ok"], true, "reminder.complete: {done}");

    let list = call(h, "reminder.list", "{}");
    assert_eq!(list["data"][0]["reminder"]["completed_at"].is_null(), false, "{list}");
    assert_eq!(list["data"][0]["status"], "Done", "{list}");
}
