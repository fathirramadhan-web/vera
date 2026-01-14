use crate::{model::{NewVehicle, Vehicle, VehicleType}, Db, Error, Result};
use rusqlite::{params, OptionalExtension};

pub fn add(db: &Db, input: NewVehicle) -> Result<Vehicle> {
    if input.initial_odometer < 0.0 { return Err(Error::Invalid("odometer negatif".into())); }
    let conn = db.lock().unwrap();
    let now = crate::now();
    conn.execute(
        "INSERT INTO vehicles (vehicle_type,brand,model,year,plate,nickname,display_order,
         initial_odometer,current_odometer,created_at,updated_at)
         VALUES (?1,?2,?3,?4,?5,?6,(SELECT COALESCE(MAX(display_order),0)+1 FROM vehicles),?7,?7,?8,?8)",
        params![input.vehicle_type.as_str(), input.brand, input.model, input.year,
                input.plate, input.nickname, input.initial_odometer, now],
    )?;
    let id = conn.last_insert_rowid();
    drop(conn);
    Ok(get(db, id)?.unwrap())
}

pub fn get(db: &Db, id: i64) -> Result<Option<Vehicle>> {
    let conn = db.lock().unwrap();
    Ok(conn.query_row(
        "SELECT id,vehicle_type,brand,model,year,plate,nickname,display_order,
                initial_odometer,current_odometer FROM vehicles WHERE id=?1",
        params![id], |r| {
            let t: String = r.get(1)?;
            Ok(Vehicle {
                id: r.get(0)?,
                vehicle_type: if t == "motorcycle" { VehicleType::Motorcycle } else { VehicleType::Car },
                brand: r.get(2)?, model: r.get(3)?, year: r.get(4)?, plate: r.get(5)?,
                nickname: r.get(6)?, display_order: r.get(7)?,
                initial_odometer: r.get(8)?, current_odometer: r.get(9)?,
            })
        },
    ).optional()?)
}

pub fn list(db: &Db) -> Result<Vec<Vehicle>> {
    let conn = db.lock().unwrap();
    let mut stmt = conn.prepare(
        "SELECT id,vehicle_type,brand,model,year,plate,nickname,display_order,
                initial_odometer,current_odometer FROM vehicles ORDER BY display_order,id")?;
    let rows = stmt.query_map([], |r| {
        let t: String = r.get(1)?;
        Ok(Vehicle {
            id: r.get(0)?,
            vehicle_type: if t == "motorcycle" { VehicleType::Motorcycle } else { VehicleType::Car },
            brand: r.get(2)?, model: r.get(3)?, year: r.get(4)?, plate: r.get(5)?,
            nickname: r.get(6)?, display_order: r.get(7)?,
            initial_odometer: r.get(8)?, current_odometer: r.get(9)?,
        })
    })?;
    rows.collect::<rusqlite::Result<Vec<_>>>().map_err(Into::into)
}

pub fn rename(db: &Db, id: i64, nickname: &str) -> Result<()> {
    let conn = db.lock().unwrap();
    let n = conn.execute("UPDATE vehicles SET nickname=?2, updated_at=?3 WHERE id=?1",
        params![id, nickname, crate::now()])?;
    if n == 0 { return Err(Error::NotFound(format!("vehicle {id}"))); }
    Ok(())
}

pub fn reorder(db: &Db, ids: &[i64]) -> Result<()> {
    let mut conn = db.lock().unwrap();
    let tx = conn.transaction()?;
    for (i, id) in ids.iter().enumerate() {
        tx.execute("UPDATE vehicles SET display_order=?2 WHERE id=?1", params![id, i])?;
    }
    tx.commit()?;
    Ok(())
}

pub fn remove(db: &Db, id: i64) -> Result<()> {
    let conn = db.lock().unwrap();
    let n = conn.execute("DELETE FROM vehicles WHERE id=?1", params![id])?;
    if n == 0 { return Err(Error::NotFound(format!("vehicle {id}"))); }
    Ok(())
}
