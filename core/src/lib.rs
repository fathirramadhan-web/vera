//! vera-core: inti offline Vera.
//! DB Drift-like SQLite; skema mengikuti fakta AOT aplikasi referensi (bukan salinan source).

mod schema;

pub mod model;
pub mod vehicle;
pub mod fuel;
pub mod odometer;
pub mod maintenance;
pub mod entry;
pub mod expense;
pub mod tax;
pub mod document;
pub mod reminder;
pub mod insight;
pub mod backup;
pub mod capi;
pub mod ffi;
pub mod account;
pub mod entitlement;

pub use schema::SCHEMA;

use rusqlite::Connection;
use std::sync::Mutex;

pub type Db = Mutex<Connection>;

#[derive(Debug, thiserror::Error)]
pub enum Error {
    #[error("db: {0}")]
    Db(#[from] rusqlite::Error),
    #[error("io: {0}")]
    Io(#[from] std::io::Error),
    #[error("json: {0}")]
    Json(#[from] serde_json::Error),
    #[error("zip: {0}")]
    Zip(String),
    #[error("invalid input: {0}")]
    Invalid(String),
    #[error("not found: {0}")]
    NotFound(String),
}

pub type Result<T> = std::result::Result<T, Error>;

/// Buka DB in-memory dan jalankan skema + seed kategori.
pub fn open_in_memory() -> Result<Db> {
    let conn = Connection::open_in_memory()?;
    init(&conn)?;
    Ok(Mutex::new(conn))
}

/// Buka DB file (WAL). Buat direktori induk bila perlu.
pub fn open(path: &str) -> Result<Db> {
    if let Some(parent) = std::path::Path::new(path).parent() {
        if !parent.as_os_str().is_empty() {
            std::fs::create_dir_all(parent)?;
        }
    }
    let conn = Connection::open(path)?;
    conn.pragma_update(None, "journal_mode", "WAL")?;
    init(&conn)?;
    Ok(Mutex::new(conn))
}

fn init(conn: &Connection) -> Result<()> {
    conn.execute_batch(SCHEMA)?;
    migrate(conn)?;
    Ok(())
}

/// Migration ringan untuk DB yang dibuat sebelum kolom attachments.kind/entry_id ada.
fn migrate(conn: &Connection) -> Result<()> {
    let has = |col: &str| -> Result<bool> {
        let mut stmt = conn.prepare(&format!("PRAGMA table_info(attachments)"))?;
        let found = stmt.query_map([], |r| r.get::<_, String>(1))?
            .any(|c| c.as_deref() == Ok(col));
        Ok(found)
    };
    if !has("kind")? { conn.execute("ALTER TABLE attachments ADD COLUMN kind TEXT", [])?; }
    if !has("entry_id")? { conn.execute("ALTER TABLE attachments ADD COLUMN entry_id INTEGER", [])?; }
    Ok(())
}

fn now() -> String {
    chrono::Utc::now().to_rfc3339()
}
