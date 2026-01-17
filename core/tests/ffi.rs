use vera_core::ffi;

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
