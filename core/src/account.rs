//! Akun Google lokal: disimpan di `app_preferences` key `vera_account`.
//! Email & nama tampil untuk UI; `google_account_hash` untuk memisahkan
//! data lokal per akun (spec §4.2, §11 jangan log token/email mentah).

use crate::{Db, Error, Result};
use serde::Serialize;

#[derive(Debug, Clone, Serialize, serde::Deserialize)]
pub struct Account {
    pub email: String,
    pub display_name: String,
    pub google_account_hash: String,
}

#[derive(serde::Deserialize)]
pub struct NewAccount {
    pub email: String,
    pub display_name: String,
    pub google_account_hash: String,
}

const KEY: &str = "vera_account";

pub fn get(db: &Db) -> Result<Option<Account>> {
    let conn = db.lock().unwrap();
    let v: Option<String> = conn
        .query_row("SELECT value FROM app_preferences WHERE key=?1", [KEY], |r| r.get(0))
        .map(Some)
        .unwrap_or(None);
    Ok(v.and_then(|s| serde_json::from_str(&s).ok()))
}

pub fn save(db: &Db, a: NewAccount) -> Result<Account> {
    if a.google_account_hash.trim().is_empty() {
        return Err(Error::Invalid("google_account_hash tidak boleh kosong".into()));
    }
    let acc = Account {
        email: a.email.trim().into(),
        display_name: a.display_name.trim().into(),
        google_account_hash: a.google_account_hash.trim().into(),
    };
    let json = serde_json::to_string(&acc)?;
    let conn = db.lock().unwrap();
    conn.execute(
        "INSERT INTO app_preferences(key,value) VALUES(?1,?2)
         ON CONFLICT(key) DO UPDATE SET value=excluded.value",
        rusqlite::params![KEY, json],
    )?;
    Ok(acc)
}

pub fn clear(db: &Db) -> Result<()> {
    let conn = db.lock().unwrap();
    conn.execute("DELETE FROM app_preferences WHERE key=?1", [KEY])?;
    Ok(())
}
