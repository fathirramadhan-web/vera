//! Jembatan JSON in-process untuk Flutter/Dart via dart:ffi.
//! Dart kirim UTF-8 JSON, terima UTF-8 JSON `{ok, data|error}`.

use crate::{account, backup, entry, fuel, insight, maintenance, model::*, reminder, vehicle, Db, Result};
use serde::Serialize;
use serde_json::{json, Value};

#[derive(Debug, Serialize)]
struct Reply {
    ok: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    data: Option<Value>,
    #[serde(skip_serializing_if = "Option::is_none")]
    error: Option<String>,
}

/// Handle opaque: pointer ke Db. Dipanggil sekali saat aplikasi start.
pub fn open_handle(path: &str) -> Result<usize> {
    let db = crate::open(path)?;
    let boxed = Box::new(db);
    Ok(Box::into_raw(boxed) as usize)
}

pub unsafe fn close_handle(handle: usize) {
    if handle != 0 {
        drop(Box::from_raw(handle as *mut Db));
    }
}

unsafe fn db<'a>(handle: usize) -> &'a Db {
    &*(handle as *const Db)
}

fn parse<T: serde::de::DeserializeOwned>(args: &str) -> Result<T> {
    Ok(serde_json::from_str(args)?)
}

fn ok<T: Serialize>(value: T) -> String {
    serde_json::to_string(&Reply {
        ok: true, data: serde_json::to_value(value).ok(), error: None,
    }).unwrap()
}

fn err(message: String) -> String {
    serde_json::to_string(&Reply { ok: false, data: None, error: Some(message) }).unwrap()
}

/// Satu entry point: `call(handle, method, json_args) -> json`.
pub fn call(handle: usize, method: &str, args: &str) -> String {
    let result = (|| -> Result<String> {
        let db = unsafe { db(handle) };
        match method {
            "vehicle.add" => {
                let i: NewVehicle = parse(args)?;
                Ok(ok(vehicle::add(db, i)?))
            }
            "vehicle.list" => Ok(ok(vehicle::list(db)?)),
            "history.list" => {
                #[derive(serde::Deserialize)]
                struct A { vehicle_id: Option<i64>, limit: Option<i64>, kind: Option<String>,
                         date_from: Option<String>, date_to: Option<String> }
                let a: A = if args.trim().is_empty() { A { vehicle_id: None, limit: None, kind: None, date_from: None, date_to: None } } else { parse(args)? };
                if let Some(k) = &a.kind { crate::entry::table(k)?; }
                Ok(ok(history(db, a.vehicle_id, a.kind.as_deref(), a.date_from.as_deref(),
                    a.date_to.as_deref(), a.limit.unwrap_or(100).clamp(1, 1000))?))
            }
            "entry.get" => {
                #[derive(serde::Deserialize)]
                struct A { kind: String, id: i64 }
                let a: A = parse(args)?;
                Ok(ok(entry::get(db, &a.kind, a.id)?))
            }
            "entry.update" => {
                #[derive(serde::Deserialize)]
                struct A { kind: String, id: i64, fields: serde_json::Map<String, Value> }
                let a: A = parse(args)?;
                entry::update(db, &a.kind, a.id, &a.fields)?;
                Ok(ok(json!({})))
            }
            "entry.remove" => {
                #[derive(serde::Deserialize)]
                struct A { kind: String, id: i64 }
                let a: A = parse(args)?;
                entry::remove(db, &a.kind, a.id)?;
                Ok(ok(json!({})))
            }
            "attachment.add" => {
                #[derive(serde::Deserialize)]
                struct A { kind: String, entry_id: i64, mime_type: String, path: String, size_bytes: i64 }
                let a: A = parse(args)?;
                Ok(ok(entry::attachment_add(db, &a.kind, a.entry_id, &a.mime_type, &a.path, a.size_bytes)?))
            }
            "attachment.list" => {
                #[derive(serde::Deserialize)]
                struct A { kind: String, entry_id: i64 }
                let a: A = parse(args)?;
                Ok(ok(entry::attachment_list(db, &a.kind, a.entry_id)?))
            }
            "attachment.remove" => {
                #[derive(serde::Deserialize)]
                struct A { id: i64 }
                let a: A = parse(args)?;
                entry::attachment_remove(db, a.id)?;
                Ok(ok(json!({})))
            }
            "data.wipe" => {
                entry::wipe(db)?;
                Ok(ok(json!({})))
            }
            "vehicle.rename" => {
                #[derive(serde::Deserialize)]
                struct A { id: i64, nickname: String }
                let a: A = parse(args)?;
                vehicle::rename(db, a.id, &a.nickname)?;
                Ok(ok(json!({})))
            }
            "vehicle.remove" => {
                #[derive(serde::Deserialize)]
                struct A { id: i64 }
                let a: A = parse(args)?;
                vehicle::remove(db, a.id)?;
                Ok(ok(json!({})))
            }
            "fuel.add" => {
                let i: NewFuelLog = parse(args)?;
                Ok(ok(fuel::log_fuel(db, i)?))
            }
            "odometer.add" => {
                let i: NewOdometerLog = parse(args)?;
                Ok(ok(fuel::log_odometer(db, i)?))
            }
            "maintenance.add" => {
                let i: NewMaintenance = parse(args)?;
                Ok(ok(maintenance::log_maintenance(db, i)?))
            }
            "expense.add" => {
                let i: NewExpense = parse(args)?;
                Ok(ok(maintenance::log_expense(db, i)?))
            }
            "tax.add" => {
                let i: NewTaxPayment = parse(args)?;
                Ok(ok(maintenance::log_tax(db, i)?))
            }
            "document.add" => {
                let i: NewDocument = parse(args)?;
                Ok(ok(maintenance::log_document(db, i)?))
            }
            "reminder.add" => {
                let i: NewReminder = parse(args)?;
                Ok(ok(reminder::add(db, i)?))
            }
            "reminder.complete" => {
                #[derive(serde::Deserialize)]
                struct A { id: i64 }
                let a: A = parse(args)?;
                reminder::complete(db, a.id)?;
                Ok(ok(json!({})))
            }
            "reminder.reopen" => {
                #[derive(serde::Deserialize)]
                struct A { id: i64 }
                let a: A = parse(args)?;
                reminder::reopen(db, a.id)?;
                Ok(ok(json!({})))
            }
            "reminder.list" => {
                let rows = reminder::list(db)?;
                let data: Vec<Value> = rows.into_iter().map(|(r, st, dl)| {
                    json!({
                        "reminder": r,
                        "status": format!("{st:?}"),
                        "days_left": dl,
                    })
                }).collect();
                Ok(ok(data))
            }
            "insight.summary" => {
                #[derive(serde::Deserialize)]
                struct A { vehicle_id: i64, from: String, to: String }
                let a: A = parse(args)?;
                Ok(ok(insight::summary(db, a.vehicle_id, &a.from, &a.to)?))
            }
            "insight.efficiency" => {
                #[derive(serde::Deserialize)]
                struct A { vehicle_id: i64, from: Option<String>, to: Option<String> }
                let a: A = parse(args)?;
                match (a.from.as_deref(), a.to.as_deref()) {
                    (Some(from), Some(to)) => Ok(ok(insight::avg_km_per_liter_in_range(db, a.vehicle_id, from, to)?)),
                    _ => Ok(ok(insight::avg_km_per_liter(db, a.vehicle_id)?)),
                }
            }
            "insight.estimate" => {
                #[derive(serde::Deserialize)]
                struct A { vehicle_id: i64, tank_liters: f64, today: Option<String> }
                let a: A = parse(args)?;
                let today = a.today.unwrap_or_else(|| crate::now()[..10].into());
                Ok(ok(insight::estimate_next_fill(db, a.vehicle_id, a.tank_liters, &today)?))
            }
            "account.get" => Ok(ok(account::get(db)?)),
            "account.save" => {
                let a: account::NewAccount = parse(args)?;
                Ok(ok(account::save(db, a)?))
            }
            "account.clear" => Ok(ok(account::clear(db)?)),
            "backup.export" => {
                #[derive(serde::Deserialize, Default)]
                struct A { attachments_dir: Option<String> }
                let a: A = parse(args).unwrap_or_default();
                let root = a.attachments_dir.as_deref().map(std::path::Path::new);
                let bytes = backup::export_with_files(db, root)?;
                Ok(ok(base64_encode(&bytes)))
            }
            "backup.import" => {
                #[derive(serde::Deserialize)]
                struct A { base64: String, attachments_dir: Option<String> }
                let a: A = parse(args)?;
                let bytes = base64_decode(&a.base64)?;
                let root = a.attachments_dir.as_deref().map(std::path::Path::new);
                Ok(ok(backup::import_with_files(db, &bytes, root)?))
            }
            _ => Err(crate::Error::Invalid(format!("unknown method: {method}"))),
        }
    })();
    result.unwrap_or_else(|e| err(e.to_string()))
}

/// Timeline lintasan: BBM, odometer, servis, biaya, pajak, dokumen.
/// Satu query UNION ALL diurutkan tanggal terbaru.
fn history(db: &Db, vehicle_id: Option<i64>, kind: Option<&str>, date_from: Option<&str>,
           date_to: Option<&str>, limit: i64) -> Result<Vec<Value>> {
    let conn = db.lock().unwrap();
    let mut stmt = conn.prepare(
        "SELECT * FROM (
           SELECT id,'fuel' AS kind,date,vehicle_id,total_cost AS amount,odometer,CAST(NULL AS TEXT) AS title,CAST(liters AS REAL) AS liters FROM fuel_logs
           UNION ALL SELECT id,'odometer',date,vehicle_id,CAST(NULL AS REAL),odometer,CAST(NULL AS TEXT),CAST(NULL AS REAL) FROM odometer_logs
           UNION ALL SELECT id,'maintenance',date,vehicle_id,total_cost,odometer,title,CAST(NULL AS REAL) FROM maintenances
           UNION ALL SELECT id,'expense',date,vehicle_id,amount,CAST(NULL AS REAL),title,CAST(NULL AS REAL) FROM expenses
           UNION ALL SELECT id,'tax',COALESCE(due_date, substr(created_at, 1, 10)) AS date,vehicle_id,amount,CAST(NULL AS REAL),type,CAST(NULL AS REAL) FROM tax_payments
           UNION ALL SELECT id,'document',COALESCE(issue_date,expiry_date,created_at) AS date,vehicle_id,CAST(NULL AS REAL),CAST(NULL AS REAL),title,CAST(NULL AS REAL) FROM documents
         ) h WHERE (?1 IS NULL OR vehicle_id=?1)
           AND (?2 IS NULL OR kind=?2)
           AND (?3 IS NULL OR date>=?3)
           AND (?4 IS NULL OR date<=?4)
         ORDER BY date DESC, id DESC LIMIT ?5",
    )?;
    let rows = stmt.query_map(rusqlite::params![vehicle_id, kind, date_from, date_to, limit], |r| {
        Ok(json!({
            "id": r.get::<_, i64>(0)?,
            "kind": r.get::<_, String>(1)?,
            "date": r.get::<_, String>(2)?,
            "vehicle_id": r.get::<_, i64>(3)?,
            "amount": r.get::<_, Option<f64>>(4)?,
            "odometer": r.get::<_, Option<f64>>(5)?,
            "title": r.get::<_, Option<String>>(6)?,
            "liters": r.get::<_, Option<f64>>(7)?,
        }))
    })?;
    rows.collect::<rusqlite::Result<Vec<_>>>().map_err(Into::into)
}

// Base64 stdlib-less: cukup untuk FFI, tanpa dependency baru.
fn base64_encode(bytes: &[u8]) -> String {
    const T: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity((bytes.len() + 2) / 3 * 4);
    for chunk in bytes.chunks(3) {
        let b0 = chunk[0] as u32;
        let b1 = *chunk.get(1).unwrap_or(&0) as u32;
        let b2 = *chunk.get(2).unwrap_or(&0) as u32;
        let n = (b0 << 16) | (b1 << 8) | b2;
        out.push(T[((n >> 18) & 63) as usize] as char);
        out.push(T[((n >> 12) & 63) as usize] as char);
        out.push(if chunk.len() > 1 { T[((n >> 6) & 63) as usize] as char } else { '=' });
        out.push(if chunk.len() > 2 { T[(n & 63) as usize] as char } else { '=' });
    }
    out
}

fn base64_decode(s: &str) -> Result<Vec<u8>> {
    fn val(c: u8) -> Option<u8> {
        match c {
            b'A'..=b'Z' => Some(c - b'A'),
            b'a'..=b'z' => Some(c - b'a' + 26),
            b'0'..=b'9' => Some(c - b'0' + 52),
            b'+' => Some(62),
            b'/' => Some(63),
            _ => None,
        }
    }
    let b = s.as_bytes();
    if b.len() % 4 != 0 { return Err(crate::Error::Invalid("base64 panjang salah".into())); }
    let mut out = Vec::with_capacity(b.len() / 4 * 3);
    for c in b.chunks(4) {
        let a = val(c[0]).ok_or_else(|| crate::Error::Invalid("base64 invalid".into()))? as u32;
        let d = val(c[1]).ok_or_else(|| crate::Error::Invalid("base64 invalid".into()))? as u32;
        let e = if c[2] == b'=' { 0 } else { val(c[2]).ok_or_else(|| crate::Error::Invalid("base64 invalid".into()))? as u32 };
        let f = if c[3] == b'=' { 0 } else { val(c[3]).ok_or_else(|| crate::Error::Invalid("base64 invalid".into()))? as u32 };
        let n = (a << 18) | (d << 12) | (e << 6) | f;
        out.push((n >> 16) as u8);
        if c[2] != b'=' { out.push((n >> 8) as u8); }
        if c[3] != b'=' { out.push(n as u8); }
    }
    Ok(out)
}
