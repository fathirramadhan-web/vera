use crate::{model::{NewReminder, Reminder}, Db, Result};
use chrono::{DateTime, Utc};
use rusqlite::params;

pub fn add(db: &Db, input: NewReminder) -> Result<i64> {
    let conn = db.lock().unwrap();
    let now = crate::now();
    conn.execute(
        "INSERT INTO reminders (vehicle_id,type,title,due_date,due_odometer,target_km,
         lead_days,created_at,updated_at) VALUES (?1,?2,?3,?4,?5,?6,?7,?8,?8)",
        params![input.vehicle_id, input.kind, input.title, input.due_date,
                input.due_odometer, input.target_km, input.lead_days.unwrap_or(7), now])?;
    Ok(conn.last_insert_rowid())
}

pub fn complete(db: &Db, id: i64) -> Result<()> {
    let conn = db.lock().unwrap();
    conn.execute("UPDATE reminders SET completed_at=?2, updated_at=?2 WHERE id=?1",
        params![id, crate::now()])?;
    Ok(())
}

pub fn reopen(db: &Db, id: i64) -> Result<()> {
    let conn = db.lock().unwrap();
    conn.execute("UPDATE reminders SET completed_at=NULL, updated_at=?2 WHERE id=?1",
        params![id, crate::now()])?;
    Ok(())
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Status { Done, Overdue, Soon, Upcoming }

pub fn status(r: &Reminder, now: DateTime<Utc>) -> Status {
    if r.completed_at.is_some() { return Status::Done; }
    if let Some(ref due) = r.due_date {
        if let Ok(dt) = DateTime::parse_from_rfc3339(due) {
            let days = (dt.with_timezone(&Utc) - now).num_days();
            if days < 0 { return Status::Overdue; }
            if days <= r.lead_days { return Status::Soon; }
            return Status::Upcoming;
        }
    }
    if let (Some(current), Some(target)) = (r.due_odometer, r.target_km) {
        if current >= target { return Status::Overdue; }
    }
    Status::Upcoming
}

pub fn days_left(r: &Reminder, now: DateTime<Utc>) -> Option<i64> {
    r.due_date.as_ref().and_then(|d| DateTime::parse_from_rfc3339(d).ok()).map(|dt| {
        (dt.with_timezone(&Utc) - now).num_days()
    })
}

pub fn list(db: &Db) -> Result<Vec<(Reminder, Status, Option<i64>)>> {
    let conn = db.lock().unwrap();
    let mut stmt = conn.prepare(
        "SELECT id,vehicle_id,type,source_id,title,due_date,due_odometer,
                target_km,lead_days,completed_at FROM reminders
         ORDER BY due_date, id")?;
    let rows = stmt.query_map([], |r| Ok(Reminder {
        id: r.get(0)?, vehicle_id: r.get(1)?, kind: r.get(2)?, source_id: r.get(3)?,
        title: r.get(4)?, due_date: r.get(5)?, due_odometer: r.get(6)?,
        target_km: r.get(7)?, lead_days: r.get(8)?, completed_at: r.get(9)?,
    }))?;
    let now = Utc::now();
    let mut out = Vec::new();
    for row in rows {
        let r = row?;
        let st = status(&r, now);
        let dl = days_left(&r, now);
        out.push((r, st, dl));
    }
    Ok(out)
}
