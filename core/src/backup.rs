use crate::{Db, Error, Result};
use std::io::{Cursor, Read, Write};
use std::path::Path;
use zip::{write::FileOptions, ZipWriter};

pub const BACKUP_FORMAT: &str = "com.vera.backup";
pub const BACKUP_VERSION: u32 = 1;
/// Root dalam ZIP tempat file lampiran disimpan.
pub const FILES_DIR: &str = "files";

#[derive(Debug, serde::Serialize, serde::Deserialize)]
pub struct Manifest {
    pub format: String,
    pub version: u32,
    pub created_at: String,
    pub table_counts: std::collections::BTreeMap<String, i64>,
}

const TABLES: &[&str] = &[
    "app_preferences",
    "fuel_types",
    "workshops",
    "maintenance_categories",
    "attachments",
    "vehicles",
    "odometer_logs",
    "fuel_logs",
    "maintenances",
    "maintenance_cost_items",
    "expenses",
    "tax_payments",
    "documents",
    "reminders",
];

/// Ekspor seluruh data ke ZIP (manifest.json + data/<table>.json).
/// Tidak menyertakan assistant_* maupun QR — sesuai privacy policy.
pub fn export(db: &Db) -> Result<Vec<u8>> {
    export_with_files(db, None)
}

/// Sama seperti [`export`], plus menyertakan isi file lampiran dari
/// `attachments_dir` ke dalam `files/<id>_<filename>`.
pub fn export_with_files(db: &Db, attachments_dir: Option<&Path>) -> Result<Vec<u8>> {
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
        if let Some(dir) = attachments_dir {
            let dir = dir.join("attachments");
            if dir.is_dir() {
                let mut names: Vec<String> = std::fs::read_dir(&dir)?
                    .filter_map(|e| e.ok())
                    .filter(|e| e.file_type().map(|t| t.is_file()).unwrap_or(false))
                    .filter_map(|e| e.file_name().into_string().ok())
                    .collect();
                names.sort();
                for name in names {
                    let full = dir.join(&name);
                    let arc = format!("{FILES_DIR}/{name}");
                    zip.start_file(&arc, opts).map_err(|e| Error::Zip(e.to_string()))?;
                    let bytes = std::fs::read(&full)?;
                    zip.write_all(&bytes)?;
                }
            }
        }
        zip.finish().map_err(|e| Error::Zip(e.to_string()))?;
    }
    Ok(buf.into_inner())
}

/// Impor ZIP: validasi manifest + path, hapus semua data, isi dari JSON.
/// Path di luar `data/` ditolak (path traversal).
pub fn import(db: &Db, bytes: &[u8]) -> Result<Manifest> {
    import_with_files(db, bytes, None)
}

/// Sama seperti [`import`]; bila `attachments_dir` diberi, file lampiran di
/// `files/` ditulis kembali ke disk dan kolom `path` tiap attachment diperbarui.
pub fn import_with_files(db: &Db, bytes: &[u8], attachments_dir: Option<&Path>) -> Result<Manifest> {
    let mut archive = zip::ZipArchive::new(Cursor::new(bytes))
        .map_err(|e| Error::Zip(e.to_string()))?;
    let manifest: Manifest = {
        let mut f = archive.by_name("manifest.json").map_err(|e| Error::Zip(e.to_string()))?;
        let s = read_to_string(&mut f)?;
        serde_json::from_str(&s)?
    };
    if manifest.format != BACKUP_FORMAT || manifest.version > BACKUP_VERSION {
        return Err(Error::Invalid("format/versi backup tidak didukung".into()));
    }
    // Ambil nama file lampiran (file di bawah files/) untuk dipulihkan.
    let mut file_names: Vec<String> = Vec::new();
    let mut payloads: Vec<(String, Vec<serde_json::Value>)> = Vec::new();
    for i in 0..archive.len() {
        let f = archive.by_index(i).map_err(|e| Error::Zip(e.to_string()))?;
        let name = f.name().to_string();
        if name == "manifest.json" { continue; }
        if name.starts_with(FILES_DIR) && name.get(FILES_DIR.len()..).map_or(false, |s| s.starts_with('/')) {
            let base = &name[FILES_DIR.len() + 1..];
            if base.is_empty() || base.contains("..") || base.contains('/') || base.contains('\\') {
                return Err(Error::Invalid(format!("path backup tidak aman: {name}")));
            }
            file_names.push(base.to_string());
            continue;
        }
        if !name.starts_with("data/") || !name.ends_with(".json") || name.contains("..") || name.matches('/').count() != 1 {
            return Err(Error::Invalid(format!("path backup tidak aman: {name}")));
        }
        let table = name.trim_start_matches("data/").trim_end_matches(".json").to_string();
        if !TABLES.contains(&table.as_str()) {
            return Err(Error::Invalid(format!("tabel backup tidak dikenal: {table}")));
        }
        let s = read_to_string(f)?;
        let rows: Vec<serde_json::Value> = serde_json::from_str(&s)?;
        payloads.push((table, rows));
    }

    // Pulihkan file lampiran dulu (di luar transaksi DB).
    let restored: Vec<(String, String)> = if let Some(root) = attachments_dir {
        let dest = root.join("attachments");
        std::fs::create_dir_all(&dest)?;
        let mut out = Vec::new();
        for base in &file_names {
            let mut f = archive.by_name(&format!("{FILES_DIR}/{base}")).map_err(|e| Error::Zip(e.to_string()))?;
            let mut buf = Vec::new();
            f.read_to_end(&mut buf)?;
            let full = dest.join(base);
            std::fs::write(&full, &buf)?;
            out.push((base.clone(), full.to_string_lossy().into_owned()));
        }
        out
    } else {
        Vec::new()
    };

    payloads.sort_by_key(|(t, _)| TABLES.iter().position(|x| *x == t.as_str()).unwrap_or(usize::MAX));

    let mut conn = db.lock().unwrap();
    let tx = conn.transaction()?;
    for table in TABLES.iter().rev() {
        tx.execute(&format!("DELETE FROM {table}"), [])?;
    }
    for (table, mut rows) in payloads {
        if table == "maintenances" {
            rows = order_maintenances(rows);
        }
        for row in rows {
            let obj = row.as_object().ok_or_else(|| Error::Invalid("baris bukan objek".into()))?;
            let mut keys: Vec<String> = obj.keys().cloned().collect();
            // Bila file attachment dipulihkan, paksa path menunjuk file baru.
            if !restored.is_empty() && table == "attachments" && keys.iter().any(|k| k == "path") {
                if let Some(orig) = obj.get("path").and_then(|v| v.as_str()) {
                    let orig_name = orig.rsplit(['/', '\\']).next().unwrap_or("");
                    if let Some((_, new_path)) = restored.iter().find(|(b, _)| *b == orig_name) {
                        let new_path = new_path.clone();
                        keys.retain(|k| k != "path");
                        // sisipkan path baru pada posisi terakhir agar param cocok
                        keys.push("path".into());
                        let keys2 = keys.clone();
                        let cols = keys2.join(",");
                        let marks = vec!["?"; keys2.len()].join(",");
                        let vals: Vec<rusqlite::types::Value> = keys2.iter().map(|k| {
                            let v = if k == "path" { &serde_json::Value::String(new_path.clone()) } else { &obj[k] };
                            json_to_sql(v)
                        }).collect();
                        tx.execute(&format!("INSERT INTO {table} ({cols}) VALUES ({marks})"),
                            rusqlite::params_from_iter(vals))?;
                        continue;
                    }
                }
            }
            let cols = keys.join(",");
            let marks = vec!["?"; keys.len()].join(",");
            let vals: Vec<rusqlite::types::Value> = keys.iter().map(|k| json_to_sql(&obj[k])).collect();
            tx.execute(&format!("INSERT INTO {table} ({cols}) VALUES ({marks})"),
                rusqlite::params_from_iter(vals))?;
        }
    }
    tx.commit()?;
    Ok(manifest)
}

fn order_maintenances(rows: Vec<serde_json::Value>) -> Vec<serde_json::Value> {
    let mut pending = rows;
    let mut ordered = Vec::with_capacity(pending.len());
    let mut seen_ids = std::collections::HashSet::new();
    while !pending.is_empty() {
        let mut progressed = false;
        let mut next = Vec::with_capacity(pending.len());
        for row in pending {
            let parent_id = row.get("parent_id").and_then(|v| v.as_i64());
            let ready = parent_id.map_or(true, |pid| seen_ids.contains(&pid));
            if ready {
                if let Some(id) = row.get("id").and_then(|v| v.as_i64()) {
                    seen_ids.insert(id);
                }
                ordered.push(row);
                progressed = true;
            } else {
                next.push(row);
            }
        }
        if !progressed {
            ordered.extend(next);
            break;
        }
        pending = next;
    }
    ordered
}

fn json_to_sql(v: &serde_json::Value) -> rusqlite::types::Value {
    match v {
        serde_json::Value::Null => rusqlite::types::Value::Null,
        serde_json::Value::Bool(b) => rusqlite::types::Value::Integer(*b as i64),
        serde_json::Value::Number(n) => n.as_i64().map(rusqlite::types::Value::Integer)
            .or_else(|| n.as_f64().map(rusqlite::types::Value::Real))
            .unwrap_or(rusqlite::types::Value::Null),
        serde_json::Value::String(s) => rusqlite::types::Value::Text(s.clone()),
        _ => rusqlite::types::Value::Null,
    }
}

fn read_to_string<R: Read>(mut r: R) -> Result<String> {
    let mut s = String::new();
    r.read_to_string(&mut s)?;
    Ok(s)
}
