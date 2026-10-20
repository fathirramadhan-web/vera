use crate::{Db, Error, Result};
use rusqlite::{params, OptionalExtension};

pub const KINDS: &[&str] = &["fuel", "odometer", "maintenance", "expense", "tax", "document"];

pub fn table(kind: &str) -> Result<&'static str> {
    match kind {
        "fuel" => Ok("fuel_logs"),
        "odometer" => Ok("odometer_logs"),
        "maintenance" => Ok("maintenances"),
        "expense" => Ok("expenses"),
        "tax" => Ok("tax_payments"),
        "document" => Ok("documents"),
        _ => Err(Error::Invalid("jenis entri tidak dikenal".into())),
    }
}

pub fn remove(db: &Db, kind: &str, id: i64) -> Result<()> {
    let table = table(kind)?;
    let conn = db.lock().unwrap();
    let vehicle_id: Option<i64> = conn.query_row(
        &format!("SELECT vehicle_id FROM {table} WHERE id=?1"), params![id],
        |r| r.get::<_, i64>(0)).optional()?;
    let n = conn.execute(&format!("DELETE FROM {table} WHERE id=?1"), params![id])?;
    if n == 0 { return Err(Error::NotFound("entri tidak ditemukan".into())); }
    conn.execute("DELETE FROM attachments WHERE kind=?1 AND entry_id=?2", params![kind, id])?;
    if let Some(vid) = vehicle_id { crate::fuel::recompute_odometer(&conn, vid)?; }
    Ok(())
}

pub fn get(db: &Db, kind: &str, id: i64) -> Result<serde_json::Value> {
    let table = table(kind)?;
    let conn = db.lock().unwrap();
    let mut stmt = conn.prepare(&format!("SELECT * FROM {table} WHERE id=?1"))?;
    let cols: Vec<String> = (0..stmt.column_count()).map(|i| stmt.column_name(i).unwrap().to_string()).collect();
    let vals: Vec<rusqlite::types::Value> = stmt.query_row(params![id], |r| {
        (0..cols.len()).map(|i| r.get::<_, rusqlite::types::Value>(i)).collect()
    })?;
    let mut obj = serde_json::Map::new();
    for (k, v) in cols.iter().zip(vals) {
        obj.insert(k.clone(), match v {
            rusqlite::types::Value::Null => serde_json::Value::Null,
            rusqlite::types::Value::Integer(n) => serde_json::Value::from(n),
            rusqlite::types::Value::Real(n) => serde_json::Value::from(n),
            rusqlite::types::Value::Text(s) => serde_json::Value::from(s),
            rusqlite::types::Value::Blob(b) => serde_json::Value::from(b),
        });
    }
    if kind == "maintenance" {
        let mut istmt = conn.prepare(
            "SELECT id, name, cost FROM maintenance_cost_items WHERE maintenance_id=?1 ORDER BY id",
        )?;
        let items: Vec<serde_json::Value> = istmt
            .query_map(params![id], |r| {
                Ok(serde_json::json!({
                    "id": r.get::<_, i64>(0)?,
                    "name": r.get::<_, String>(1)?,
                    "cost": r.get::<_, f64>(2)?,
                }))
            })?
            .collect::<rusqlite::Result<Vec<_>>>()?;
        obj.insert("items".into(), serde_json::Value::Array(items));
    }
    Ok(serde_json::Value::Object(obj))
}

fn validate_update_field(kind: &str, k: &str, v: &serde_json::Value) -> Result<()> {
    let num_val = v.as_f64();
    match (kind, k) {
        (_, "odometer") => {
            let n = num_val.ok_or_else(|| Error::Invalid("odometer harus berupa angka".into()))?;
            if n < 0.0 { return Err(Error::Invalid("odometer negatif".into())); }
        }
        ("fuel", "liters") => {
            let n = num_val.ok_or_else(|| Error::Invalid("liter harus berupa angka".into()))?;
            if n <= 0.0 { return Err(Error::Invalid("liter harus > 0".into())); }
        }
        ("fuel", "price_per_liter") => {
            if !v.is_null() {
                let n = num_val.ok_or_else(|| Error::Invalid("harga per liter harus berupa angka".into()))?;
                if n < 0.0 { return Err(Error::Invalid("harga per liter negatif".into())); }
            }
        }
        ("expense" | "tax", "amount") => {
            let n = num_val.ok_or_else(|| Error::Invalid("nominal harus berupa angka".into()))?;
            if n < 0.0 { return Err(Error::Invalid("nominal negatif".into())); }
        }
        ("expense", "category") => {
            let cat = v.as_str().ok_or_else(|| Error::Invalid("kategori harus teks".into()))?;
            if !crate::model::EXPENSE_CATEGORIES.contains(&cat) {
                return Err(Error::Invalid(format!("kategori '{}' tidak dikenal", cat)));
            }
        }
        ("document", "type") => {
            let dt = v.as_str().ok_or_else(|| Error::Invalid("tipe dokumen harus teks".into()))?;
            if !crate::model::DOCUMENT_TYPES.contains(&dt) {
                return Err(Error::Invalid(format!("tipe dokumen '{}' tidak dikenal", dt)));
            }
        }
        _ => {}
    }
    Ok(())
}

pub fn update(db: &Db, kind: &str, id: i64, fields: &serde_json::Map<String, serde_json::Value>) -> Result<()> {
    let table = table(kind)?;
    if fields.is_empty() { return Ok(()); }
    let allowed: &[&str] = match kind {
        "fuel" => &["date", "odometer", "liters", "price_per_liter", "station", "notes"],
        "odometer" => &["date", "odometer", "notes"],
        "maintenance" => &["date", "odometer", "title", "notes"],
        "expense" => &["date", "category", "title", "amount", "notes"],
        "tax" => &["type", "due_date", "amount", "notes"],
        "document" => &["type", "title", "issue_date", "expiry_date", "notes"],
        _ => &[],
    };
    let mut sets = Vec::new();
    let mut vals: Vec<rusqlite::types::Value> = Vec::new();
    for (k, v) in fields {
        if !allowed.contains(&k.as_str()) { return Err(Error::Invalid(format!("kolom '{}' tidak bisa diubah", k))); }
        validate_update_field(kind, k, v)?;
        sets.push(format!("{k}=?{}", sets.len() + 1));
        vals.push(match v {
            serde_json::Value::Null => rusqlite::types::Value::Null,
            serde_json::Value::Bool(b) => rusqlite::types::Value::Integer(*b as i64),
            serde_json::Value::Number(n) => n.as_i64().map(rusqlite::types::Value::Integer)
                .or_else(|| n.as_f64().map(rusqlite::types::Value::Real)).unwrap(),
            serde_json::Value::String(s) => rusqlite::types::Value::Text(s.clone()),
            _ => return Err(Error::Invalid("nilai tidak didukung".into())),
        });
    }
    let id_param = sets.len() + 1;
    sets.push(format!("updated_at=?{}", id_param));
    vals.push(rusqlite::types::Value::Text(crate::now()));
    vals.push(rusqlite::types::Value::Integer(id));
    let mut conn = db.lock().unwrap();
    let tx = conn.transaction()?;
    let vid: Option<i64> = tx.query_row(&format!("SELECT vehicle_id FROM {table} WHERE id=?1"),
        params![id], |r| r.get::<_, i64>(0)).optional()?;
    let sql = format!("UPDATE {table} SET {} WHERE id=?{}", sets.join(","), id_param + 1);
    let n = tx.execute(&sql, rusqlite::params_from_iter(vals))?;
    if n == 0 { return Err(Error::NotFound("entri tidak ditemukan".into())); }
    if kind == "fuel" && (fields.contains_key("liters") || fields.contains_key("price_per_liter")) {
        let (liters, ppl): (f64, Option<f64>) = tx.query_row(
            "SELECT liters, price_per_liter FROM fuel_logs WHERE id=?1",
            params![id],
            |r| Ok((r.get(0)?, r.get(1)?)),
        )?;
        if let Some(price) = ppl {
            tx.execute("UPDATE fuel_logs SET total_cost=?1 WHERE id=?2", params![liters * price, id])?;
        } else if fields.get("price_per_liter") == Some(&serde_json::Value::Null) {
            tx.execute("UPDATE fuel_logs SET total_cost=0.0 WHERE id=?1", params![id])?;
        }
    }
    if fields.contains_key("odometer") {
        if let Some(vid) = vid { crate::fuel::recompute_odometer(&tx, vid)?; }
    }
    tx.commit()?;
    Ok(())
}

pub fn attachment_add(db: &Db, kind: &str, entry_id: i64, mime_type: &str, path: &str, size_bytes: i64) -> Result<i64> {
    table(kind)?;
    if !matches!(mime_type, "image/jpeg" | "image/png" | "application/pdf") {
        return Err(Error::Invalid("tipe lampiran harus JPG, PNG, atau PDF".into()));
    }
    let limit = if mime_type == "application/pdf" { 15 } else { 10 } * 1024 * 1024;
    if size_bytes <= 0 || size_bytes > limit {
        return Err(Error::Invalid(format!("ukuran lampiran harus 1 byte–{} MB", limit / (1024 * 1024))));
    }
    let conn = db.lock().unwrap();
    conn.execute(
        "INSERT INTO attachments(kind,entry_id,mime_type,path,size_bytes,created_at) VALUES(?1,?2,?3,?4,?5,?6)",
        params![kind, entry_id, mime_type, path, size_bytes, crate::now()],
    )?;
    Ok(conn.last_insert_rowid())
}

pub fn attachment_list(db: &Db, kind: &str, entry_id: i64) -> Result<Vec<serde_json::Value>> {
    table(kind)?;
    let conn = db.lock().unwrap();
    let mut stmt = conn.prepare("SELECT id,kind,entry_id,mime_type,path,size_bytes,created_at FROM attachments WHERE kind=?1 AND entry_id=?2 ORDER BY id DESC")?;
    let rows = stmt.query_map(params![kind, entry_id], |r| Ok(serde_json::json!({
        "id": r.get::<_, i64>(0)?, "kind": r.get::<_, String>(1)?, "entry_id": r.get::<_, i64>(2)?,
        "mime_type": r.get::<_, String>(3)?, "path": r.get::<_, String>(4)?,
        "size_bytes": r.get::<_, i64>(5)?, "created_at": r.get::<_, String>(6)?,
    })))?;
    rows.collect::<rusqlite::Result<Vec<_>>>().map_err(Into::into)
}

pub fn attachment_remove(db: &Db, id: i64) -> Result<()> {
    let path = {
        let conn = db.lock().unwrap();
        let mut stmt = conn.prepare("SELECT path FROM attachments WHERE id=?1")?;
        stmt.query_row(params![id], |r| r.get::<_, String>(0))?
    };
    let conn = db.lock().unwrap();
    conn.execute("DELETE FROM attachments WHERE id=?1", params![id])?;
    let _ = std::fs::remove_file(path);
    Ok(())
}

/// Hapus data pengguna; katalog master tetap agar data valid.
pub fn wipe(db: &Db) -> Result<()> {
    let mut conn = db.lock().unwrap();
    let tx = conn.transaction()?;
    for table in ["assistant_messages", "assistant_drafts", "assistant_sessions", "attachments",
        "maintenance_cost_items", "reminders", "documents", "tax_payments", "expenses",
        "maintenances", "fuel_logs", "odometer_logs", "vehicles", "app_preferences"] {
        tx.execute(&format!("DELETE FROM {table}"), [])?;
    }
    tx.commit()?;
    Ok(())
}
