use vera_core::ffi;

struct Db(tempfile::TempDir);
fn h() -> (usize, Db) {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("account.sqlite").to_string_lossy().into_owned();
    let handle = ffi::open_handle(&path).unwrap();
    (handle, Db(dir))
}

fn j(s: String) -> serde_json::Value {
    serde_json::from_str(&s).unwrap()
}

#[test]
fn account_save_get_clear() {
    let (handle, path) = h();
    assert_eq!(j(ffi::call(handle, "account.get", "{}"))["data"], serde_json::Value::Null);

    let args = r#"{"email":"fathir@gmail.com","display_name":"Fathir","google_account_hash":"abc123"}"#;
    let r = j(ffi::call(handle, "account.save", args));
    assert_eq!(r["ok"], true, "{r}");

    let got = j(ffi::call(handle, "account.get", "{}"));
    assert_eq!(got["data"]["email"], "fathir@gmail.com");
    assert_eq!(got["data"]["display_name"], "Fathir");
    assert_eq!(got["data"]["google_account_hash"], "abc123");

    // Simpan lagi menimpa, bukan duplikat.
    let args2 = r#"{"email":"baru@gmail.com","display_name":"Baru","google_account_hash":"def456"}"#;
    assert_eq!(j(ffi::call(handle, "account.save", args2))["ok"], true);
    let got = j(ffi::call(handle, "account.get", "{}"));
    assert_eq!(got["data"]["email"], "baru@gmail.com");

    assert_eq!(j(ffi::call(handle, "account.clear", "{}"))["ok"], true);
    assert_eq!(j(ffi::call(handle, "account.get", "{}"))["data"], serde_json::Value::Null);
    unsafe { ffi::close_handle(handle) };
    drop(path);
}

#[test]
fn account_save_tolak_hash_kosong() {
    let (handle, path) = h();
    let args = r#"{"email":"x@gmail.com","display_name":"X","google_account_hash":""}"#;
    assert_eq!(j(ffi::call(handle, "account.save", args))["ok"], false);
    unsafe { ffi::close_handle(handle) };
    drop(path);
}
