use crate::{model::{NewFuelLog, NewOdometerLog}, Db, Error, Result};
use rusqlite::params;

/// Catat log BBM dan sinkronkan odometer kendaraan bila lebih tinggi.
pub fn log_fuel(db: &Db, input: NewFuelLog) -> Result<i64> {
    if input.liters <= 0.0 { return Err(Error::Invalid("liter harus > 0".into())); }
    if input.odometer < 0.0 { return Err(Error::Invalid("odometer negatif".into())); }
    let cost = input.price_per_liter.map(|p| p * input.liters).unwrap_or(0.0);
    let conn = db.lock().unwrap();
    let now = crate::now();
    conn.execute(
        "INSERT INTO fuel_logs (vehicle_id,date,odometer,fuel_type_id,liters,
         price_per_liter,total_cost,station,notes,created_at,updated_at)
         VALUES (?1,?2,?3,?4,?5,?6,?7,?8,?9,?10,?10)",
        params![input.vehicle_id, input.date, input.odometer, input.fuel_type_id,
                input.liters, input.price_per_liter, cost, input.station, input.notes, now],
    )?;
    let id = conn.last_insert_rowid();
    sync_odometer(&conn, input.vehicle_id, input.odometer)?;
    Ok(id)
}

/// Catat pembacaan odometer. Validasi jangan lebih rendah dari entri sebelumnya.
pub fn log_odometer(db: &Db, input: NewOdometerLog) -> Result<i64> {
    if input.odometer < 0.0 { return Err(Error::Invalid("odometer negatif".into())); }
    let conn = db.lock().unwrap();
    let last: Option<f64> = conn.query_row(
        "SELECT MAX(km) FROM (
           SELECT odometer AS km, vehicle_id FROM odometer_logs
           UNION ALL SELECT odometer, vehicle_id FROM fuel_logs
           UNION ALL SELECT odometer, vehicle_id FROM maintenances
         ) WHERE vehicle_id=?1",
        params![input.vehicle_id], |r| r.get::<_, Option<f64>>(0))?;
    if let Some(l) = last {
        if input.odometer < l {
            return Err(Error::Invalid(format!("odometer mundur: {current} < {last}", current = input.odometer, last = l)));
        }
    }
    let now = crate::now();
    conn.execute(
        "INSERT INTO odometer_logs (vehicle_id,date,odometer,notes,created_at,updated_at)
         VALUES (?1,?2,?3,?4,?5,?5)",
        params![input.vehicle_id, input.date, input.odometer, input.notes, now],
    )?;
    let id = conn.last_insert_rowid();
    sync_odometer(&conn, input.vehicle_id, input.odometer)?;
    Ok(id)
}

/// Hitung ulang odometer kendaraan dari MAX seluruh entri + nilai awal.
pub fn recompute_odometer(conn: &rusqlite::Connection, vehicle_id: i64) -> Result<()> {
    let initial: f64 = conn.query_row("SELECT initial_odometer FROM vehicles WHERE id=?1",
        params![vehicle_id], |r| r.get::<_, f64>(0)).unwrap_or(0.0);
    let highest: Option<f64> = conn.query_row(
        "SELECT MAX(km) FROM (
           SELECT odometer AS km, vehicle_id FROM odometer_logs
           UNION ALL SELECT odometer, vehicle_id FROM fuel_logs
           UNION ALL SELECT odometer, vehicle_id FROM maintenances
         ) WHERE vehicle_id=?1",
        params![vehicle_id], |r| r.get::<_, Option<f64>>(0))?;
    let current = highest.map(|h| h.max(initial)).unwrap_or(initial);
    conn.execute("UPDATE vehicles SET current_odometer=?2, updated_at=?3 WHERE id=?1",
        params![vehicle_id, current, crate::now()])?;
    Ok(())
}

/// Tingkatkan current_odometer hanya bila lebih besar; jangan pernah menurun.
pub fn sync_odometer(conn: &rusqlite::Connection, vehicle_id: i64, km: f64) -> Result<()> {
    conn.execute(
        "UPDATE vehicles SET current_odometer=MAX(current_odometer,?2), updated_at=?3 WHERE id=?1",
        params![vehicle_id, km, crate::now()],
    )?;
    Ok(())
}

pub fn fuel_history(db: &Db, vehicle_id: i64) -> Result<Vec<(i64, String, f64, f64, f64)>> {
    let conn = db.lock().unwrap();
    let mut stmt = conn.prepare(
        "SELECT id,date,odometer,liters,total_cost FROM fuel_logs
         WHERE vehicle_id=?1 ORDER BY date,odometer")?;
    let rows = stmt.query_map(params![vehicle_id], |r| {
        Ok((r.get(0)?, r.get(1)?, r.get(2)?, r.get(3)?, r.get(4)?))
    })?;
    rows.collect::<rusqlite::Result<Vec<_>>>().map_err(Into::into)
}

pub fn odometer_history(db: &Db, vehicle_id: i64) -> Result<Vec<(i64, String, f64)>> {
    let conn = db.lock().unwrap();
    let mut stmt = conn.prepare(
        "SELECT id,date,odometer FROM odometer_logs
         WHERE vehicle_id=?1 ORDER BY date,odometer")?;
    let rows = stmt.query_map(params![vehicle_id], |r| {
        Ok((r.get(0)?, r.get(1)?, r.get(2)?))
    })?;
    rows.collect::<rusqlite::Result<Vec<_>>>().map_err(Into::into)
}
