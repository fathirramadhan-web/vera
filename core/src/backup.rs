use crate::{Db, Error, Result};
use std::io::{Cursor, Write};
use zip::{write::FileOptions, ZipWriter};

pub const BACKUP_FORMAT: &str = "com.vera.backup";
pub const BACKUP_VERSION: u32 = 1;

#[derive(Debug, serde::Serialize, serde::Deserialize)]
pub struct Manifest {
    pub format: String,
    pub version: u32,
    pub created_at: String,
    pub table_counts: std::collections::BTreeMap<String, i64>,
}

const TABLES: &[&str] = &[
    "vehicles", "fuel_types", "odometer_logs", "fuel_logs", "workshops",
    "maintenance_categories", "maintenances", "maintenance_cost_items",
    "expenses", "tax_payments", "documents", "reminders", "attachments",
    "app_preferences", "entitlements",
];

/// Ekspor seluruh data ke ZIP (manifest.json + data/<table>.json).
/// Tidak menyertakan assistant_* maupun QR — sesuai privacy policy.
pub fn export(db: &Db) -> Result<Vec<u8>> {
    let conn = db.lock().unwrap();
    let mut manifest = Manifest {
        format: BACKUP_FORMAT.into(), version: BACKUP_VERSION,
        created_at: crate::now(), table_counts: Default::default(),
    };
    let mut buf = Cursor::new(Vec::new());
    {
        let mut zip = ZipWriter::new(&mut buf);
        let opts = FileOptions::default().compression_method(zip::CompressionMethod::Deflated);
        for table in TABLES {
            let mut stmt = conn.prepare(&format!("SELECT * FROM {table}"))?;
            let cols = stmt.column_count();
            let col_names: Vec<String> = (0..cols).map(|i| stmt.column_name(i).unwrap().to_string()).collect();
            let mut mapped = stmt.query_map([], |r| {
                let mut obj = serde_json::Map::new();
                for i in 0..cols {
                    let name = col_names[i].clone();
                    let val: rusqlite::types::ValueRef = r.get_ref(i)?;
                    let json = match val {
                        rusqlite::types::ValueRef::Null => serde_json::Value::Null,
                        rusqlite::types::ValueRef::Integer(v) => serde_json::Value::from(v),
                        rusqlite::types::ValueRef::Real(v) => serde_json::Value::from(v),
                        rusqlite::types::ValueRef::Text(v) =>
                            serde_json::Value::from(String::from_utf8_lossy(v).into_owned()),
                        rusqlite::types::ValueRef::Blob(v) =>
                            serde_json::Value::from(v.to_vec()),
                    };
                    obj.insert(name, json);
                }
                Ok(serde_json::Value::Object(obj))
            })?;
            let mut rows: Vec<serde_json::Value> = Vec::new();
            for row in &mut mapped { rows.push(row?); }
            drop(mapped);
            manifest.table_counts.insert((*table).into(), rows.len() as i64);
            let path = format!("data/{table}.json");
            zip.start_file(&path, opts).map_err(|e| Error::Zip(e.to_string()))?;
            zip.write_all(serde_json::to_string_pretty(&rows)?.as_bytes())?;
        }
        zip.start_file("manifest.json", opts).map_err(|e| Error::Zip(e.to_string()))?;
        zip.write_all(serde_json::to_string_pretty(&manifest)?.as_bytes())?;
        zip.finish().map_err(|e| Error::Zip(e.to_string()))?;
    }
    Ok(buf.into_inner())
}

/// Impor ZIP: validasi manifest + path, hapus semua data, isi dari JSON.
/// Path di luar `data/` ditolak (path traversal).
pub fn import(db: &Db, bytes: &[u8]) -> Result<Manifest> {
    let mut archive = zip::ZipArchive::new(Cursor::new(bytes))
        .map_err(|e| Error::Zip(e.to_string()))?;
    let manifest: Manifest = {
        let mut f = archive.by_name("manifest.json").map_err(|e| Error::Zip(e.to_string()))?;
        let mut s = String::new();
        std::io::Read::read_to_string(&mut f, &mut s)?;
        serde_json::from_str(&s)?
    };
    if manifest.format != BACKUP_FORMAT || manifest.version > BACKUP_VERSION {
        return Err(Error::Invalid("format/versi backup tidak didukung".into()));
    }
    let mut payloads: Vec<(String, Vec<serde_json::Value>)> = Vec::new();
    for i in 0..archive.len() {
        let mut f = archive.by_index(i).map_err(|e| Error::Zip(e.to_string()))?;
        let name = f.name();
        if name == "manifest.json" { continue; }
        if !name.starts_with("data/") || !name.ends_with(".json") || name.contains("..") || name.contains('/') && name.matches('/').count() != 1 {
            return Err(Error::Invalid(format!("path backup tidak aman: {name}")));
        }
        let table = name.trim_start_matches("data/").trim_end_matches(".json").to_string();
        if !TABLES.contains(&table.as_str()) {
            return Err(Error::Invalid(format!("tabel backup tidak dikenal: {table}")));
        }
        let mut s = String::new();
        std::io::Read::read_to_string(&mut f, &mut s)?;
        let rows: Vec<serde_json::Value> = serde_json::from_str(&s)?;
        payloads.push((table, rows));
    }
    let mut conn = db.lock().unwrap();
    let tx = conn.transaction()?;
    for table in TABLES {
        tx.execute(&format!("DELETE FROM {table}"), [])?;
    }
    for (table, rows) in payloads {
        for row in rows {
            let obj = row.as_object().ok_or_else(|| Error::Invalid("baris bukan objek".into()))?;
            let keys: Vec<String> = obj.keys().cloned().collect();
            let cols = keys.join(",");
            let marks = vec!["?"; keys.len()].join(",");
            let vals: Vec<rusqlite::types::Value> = keys.iter().map(|k| {
                match &obj[k] {
                    serde_json::Value::Null => rusqlite::types::Value::Null,
                    serde_json::Value::Bool(b) => rusqlite::types::Value::Integer(*b as i64),
                    serde_json::Value::Number(n) => n.as_i64().map(rusqlite::types::Value::Integer)
                        .or_else(|| n.as_f64().map(rusqlite::types::Value::Real))
                        .unwrap_or(rusqlite::types::Value::Null),
                    serde_json::Value::String(s) => rusqlite::types::Value::Text(s.clone()),
                    _ => rusqlite::types::Value::Null,
                }
            }).collect();
            tx.execute(&format!("INSERT INTO {table} ({cols}) VALUES ({marks})"),
                rusqlite::params_from_iter(vals))?;
        }
    }
    tx.commit()?;
    Ok(manifest)
}
