use crate::{model::{NewMaintenance, NewExpense, NewTaxPayment, NewDocument}, Db, Error, Result};
use rusqlite::params;

pub fn log_maintenance(db: &Db, input: NewMaintenance) -> Result<i64> {
    if input.odometer < 0.0 { return Err(Error::Invalid("odometer negatif".into())); }
    let mut conn = db.lock().unwrap();
    let now = crate::now();
    let tx = conn.transaction()?;
    tx.execute(
        "INSERT INTO maintenances (vehicle_id,parent_id,date,odometer,title,workshop_id,
         total_cost,category_id,notes,next_date,next_odometer,created_at,updated_at)
         VALUES (?1,?2,?3,?4,?5,?6,?7,?8,?9,?10,?11,?12,?12)",
        params![input.vehicle_id, input.parent_id, input.date, input.odometer, input.title,
                input.workshop_id, 0.0, input.category_id, input.notes,
                input.next_date, input.next_odometer, now],
    )?;
    let id = tx.last_insert_rowid();
    let mut total = 0.0;
    for (name, cost) in &input.items {
        tx.execute(
            "INSERT INTO maintenance_cost_items (maintenance_id,name,cost) VALUES (?1,?2,?3)",
            params![id, name, cost])?;
        total += cost;
    }
    tx.execute("UPDATE maintenances SET total_cost=?2 WHERE id=?1", params![id, total])?;
    crate::fuel::sync_odometer(&tx, input.vehicle_id, input.odometer)?;
    tx.commit()?;
    Ok(id)
}

pub fn categories(db: &Db) -> Result<Vec<String>> {
    let conn = db.lock().unwrap();
    let mut stmt = conn.prepare("SELECT name FROM maintenance_categories ORDER BY vehicle_type,name")?;
    let rows = stmt.query_map([], |r| r.get::<_, String>(0))?;
    rows.collect::<rusqlite::Result<Vec<_>>>().map_err(Into::into)
}

pub fn seed_categories(db: &Db) -> Result<()> {
    let conn = db.lock().unwrap();
    let now = crate::now();
    for vehicle_type in ["car", "motorcycle"] {
        for name in ["ganti oli mesin", "servis rutin", "ganti oli transmisi",
                     "tune-up", "ban", "rem", "baterai"] {
            conn.execute(
                "INSERT OR IGNORE INTO maintenance_categories
                 (vehicle_type,name,interval_months,interval_km,created_at)
                 VALUES (?1,?2,NULL,NULL,?3)", params![vehicle_type, name, now])?;
        }
    }
    Ok(())
}

pub fn log_expense(db: &Db, input: NewExpense) -> Result<i64> {
    if !crate::model::EXPENSE_CATEGORIES.contains(&input.category.as_str()) {
        return Err(Error::Invalid(format!("kategori '{}' tidak dikenal", input.category)));
    }
    if input.amount < 0.0 { return Err(Error::Invalid("nominal negatif".into())); }
    let conn = db.lock().unwrap();
    let now = crate::now();
    conn.execute(
        "INSERT INTO expenses (vehicle_id,date,category,title,amount,notes,created_at,updated_at)
         VALUES (?1,?2,?3,?4,?5,?6,?7,?7)",
        params![input.vehicle_id, input.date, input.category, input.title, input.amount,
                input.notes, now])?;
    Ok(conn.last_insert_rowid())
}

pub fn log_tax(db: &Db, input: NewTaxPayment) -> Result<i64> {
    let conn = db.lock().unwrap();
    let now = crate::now();
    conn.execute(
        "INSERT INTO tax_payments (vehicle_id,type,due_date,amount,notes,created_at,updated_at)
         VALUES (?1,?2,?3,?4,?5,?6,?6)",
        params![input.vehicle_id, input.tax_type, input.due_date, input.amount,
                input.notes, now])?;
    Ok(conn.last_insert_rowid())
}

pub fn log_document(db: &Db, input: NewDocument) -> Result<i64> {
    if !crate::model::DOCUMENT_TYPES.contains(&input.doc_type.as_str()) {
        return Err(Error::Invalid(format!("tipe dokumen '{}' tidak dikenal", input.doc_type)));
    }
    let conn = db.lock().unwrap();
    let now = crate::now();
    conn.execute(
        "INSERT INTO documents (vehicle_id,type,title,issue_date,expiry_date,notes,
         created_at,updated_at) VALUES (?1,?2,?3,?4,?5,?6,?7,?7)",
        params![input.vehicle_id, input.doc_type, input.title, input.issue_date,
                input.expiry_date, input.notes, now])?;
    Ok(conn.last_insert_rowid())
}
