//! Langganan lokal (spec §7 `entitlements`, §8 Monetisasi).
//! Sumber harga/purchase tetap Play Billing; core hanya menyimpan status
//! yang diterima backend agar UI bisa cek premium secara offline.

use crate::{Db, Error, Result};
use chrono::Utc;
use serde::Serialize;

#[derive(Debug, Clone, Serialize)]
pub struct Entitlement {
    pub plan: String,
    pub status: String,
    pub expires_at: Option<String>,
    pub source: String,
    pub updated_at: String,
}

#[derive(serde::Deserialize)]
pub struct NewEntitlement {
    pub plan: String,
    pub status: String,
    pub expires_at: Option<String>,
}

const PLANS: [&str; 3] = ["yearly", "lifetime", "trial"];

pub fn get(db: &Db) -> Result<Option<Entitlement>> {
    let conn = db.lock().unwrap();
    let mut stmt =
        conn.prepare("SELECT plan,status,expires_at,source,updated_at FROM entitlements ORDER BY id DESC LIMIT 1")?;
    let mut rows = stmt.query([])?;
    if let Some(r) = rows.next()? {
        return Ok(Some(Entitlement {
            plan: r.get(0)?,
            status: r.get(1)?,
            expires_at: r.get(2)?,
            source: r.get(3)?,
            updated_at: r.get(4)?,
        }));
    }
    Ok(None)
}

pub fn set(db: &Db, n: NewEntitlement) -> Result<Entitlement> {
    if !PLANS.contains(&n.plan.as_str()) {
        return Err(Error::Invalid(format!("plan tidak dikenal: {}", n.plan)));
    }
    if n.status.trim().is_empty() {
        return Err(Error::Invalid("status tidak boleh kosong".into()));
    }
    let updated_at = Utc::now().to_rfc3339();
    let conn = db.lock().unwrap();
    let existing: Option<i64> = conn
        .query_row("SELECT id FROM entitlements ORDER BY id ASC LIMIT 1", [], |r| r.get(0))
        .map(Some)
        .unwrap_or(None);
    let row = match existing {
        Some(id) => {
            conn.execute(
                "UPDATE entitlements SET plan=?1,status=?2,expires_at=?3,updated_at=?4 WHERE id=?5",
                rusqlite::params![n.plan, n.status, n.expires_at, updated_at, id],
            )?;
            Entitlement { plan: n.plan, status: n.status, expires_at: n.expires_at,
                source: "play_billing".into(), updated_at }
        }
        None => {
            conn.execute(
                "INSERT INTO entitlements(plan,status,expires_at,source,updated_at) VALUES(?1,?2,?3,'play_billing',?4)",
                rusqlite::params![n.plan, n.status, n.expires_at, updated_at],
            )?;
            Entitlement { plan: n.plan, status: n.status, expires_at: n.expires_at,
                source: "play_billing".into(), updated_at }
        }
    };
    Ok(row)
}
