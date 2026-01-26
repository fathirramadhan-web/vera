use vera_core::ffi;
use serde_json::Value;

fn j(s: String) -> Value { serde_json::from_str(&s).unwrap() }

struct Db(tempfile::TempDir);
fn h() -> (usize, Db) {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("ent.sqlite").to_string_lossy().into_owned();
    let handle = ffi::open_handle(&path).unwrap();
    (handle, Db(dir))
}

#[test]
fn entitlement_get_kosong_lalu_set_yearly() {
    let (h, db) = h();
    // awal: belum ada langganan
    assert_eq!(j(ffi::call(h, "entitlement.get", "{}"))["data"], Value::Null);

    let args = r#"{"plan":"yearly","status":"active","expires_at":"2027-01-01T00:00:00Z"}"#;
    assert_eq!(j(ffi::call(h, "entitlement.set", args))["ok"], true);

    let got = j(ffi::call(h, "entitlement.get", "{}"));
    assert_eq!(got["data"]["plan"], "yearly");
    assert_eq!(got["data"]["status"], "active");
    assert_eq!(got["data"]["source"], "play_billing");

    // timpa pakai lifetime — jangan duplikat
    let args2 = r#"{"plan":"lifetime","status":"active","expires_at":null}"#;
    assert_eq!(j(ffi::call(h, "entitlement.set", args2))["ok"], true);
    let got = j(ffi::call(h, "entitlement.get", "{}"));
    assert_eq!(got["data"]["plan"], "lifetime");

    unsafe { ffi::close_handle(h) };
    drop(db);
}

#[test]
fn entitlement_set_tolak_plan_tak_kenal() {
    let (h, db) = h();
    let args = r#"{"plan":"harian","status":"active","expires_at":null}"#;
    assert_eq!(j(ffi::call(h, "entitlement.set", args))["ok"], false);
    unsafe { ffi::close_handle(h) };
    drop(db);
}
