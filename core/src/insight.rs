use crate::{Db, Result};
use rusqlite::params;

#[derive(Debug, Clone, Serialize)]
pub struct Insight {
    pub vehicle_id: i64,
    pub from: String,
    pub to: String,
    pub distance_km: f64,
    pub total_liters: f64,
    pub total_cost: f64,
    pub avg_km_per_liter: Option<f64>,
    pub cost_per_km: Option<f64>,
}

/// Interval efisiensi: dari pengisian ke-1 sampai pengisian berikutnya.
/// Interval mundur dikecualikan; arahkan perhitungan seperti referensi.
pub fn avg_km_per_liter(db: &Db, vehicle_id: i64) -> Result<Option<f64>> {
    let rows = crate::fuel::fuel_history(db, vehicle_id)?;
    if rows.len() < 2 { return Ok(None); }
    let mut total_km = 0.0;
    let mut total_liters = 0.0;
    for pair in rows.windows(2) {
        let (_, _, prev_km, prev_liters, _) = pair[0];
        let (_, _, next_km, next_liters, _) = pair[1];
        let km = next_km - prev_km;
        if km > 0.0 && next_liters > 0.0 {
            total_km += km;
            total_liters += next_liters;
            // prev_liters sengaja tidak dipakai: basis interval
            // adalah isi setelah interval (same as full-to-full approximation).
            let _ = prev_liters;
        }
    }
    if total_liters <= 0.0 { Ok(None) } else { Ok(Some(total_km / total_liters)) }
}

pub fn summary(db: &Db, vehicle_id: i64, from: &str, to: &str) -> Result<Insight> {
    let distance = {
        let conn = db.lock().unwrap();
        let (first_odo, last_odo): (Option<f64>, Option<f64>) = conn.query_row(
            "SELECT
              (SELECT odometer FROM odometer_logs WHERE vehicle_id=?1 AND date>=?2 AND date<=?3 ORDER BY date LIMIT 1),
              (SELECT odometer FROM odometer_logs WHERE vehicle_id=?1 AND date>=?2 AND date<=?3 ORDER BY date DESC LIMIT 1)",
            params![vehicle_id, from, to],
            |r| Ok((r.get(0)?, r.get(1)?)))?;
        match (first_odo, last_odo) { (Some(a), Some(b)) => (b - a).max(0.0), _ => 0.0 }
    };
    let conn = db.lock().unwrap();
    let (liters, cost): (f64, f64) = conn.query_row(
        "SELECT COALESCE(SUM(liters),0),COALESCE(SUM(total_cost),0)
         FROM fuel_logs WHERE vehicle_id=?1 AND date>=?2 AND date<=?3",
        params![vehicle_id, from, to], |r| Ok((r.get(0)?, r.get(1)?)))?;
    let expense: f64 = conn.query_row(
        "SELECT COALESCE(SUM(amount),0) FROM expenses WHERE vehicle_id=?1 AND date>=?2 AND date<=?3",
        params![vehicle_id, from, to], |r| r.get(0))?;
    let total_cost = cost + expense;
    Ok(Insight {
        vehicle_id, from: from.into(), to: to.into(), distance_km: distance,
        total_liters: liters, total_cost,
        avg_km_per_liter: if distance > 0.0 && liters > 0.0 { Some(distance / liters) } else { None },
        cost_per_km: if distance > 0.0 { Some(total_cost / distance) } else { None },
    })
}

use serde::Serialize;

#[derive(Debug, Clone, Serialize)]
pub struct FillEstimate {
    /// Jarak yang bisa ditempuh dengan liter tangki terakhir.
    pub remaining_range_km: Option<f64>,
    /// Perkiraan hari sampai isi berikutnya (sisa jarak / rata km harian).
    pub days_to_next_fill: Option<f64>,
}

/// Rata-rata km harian dari pengisian pertama ke terakhir.
/// `fills` berisi (tanggal, odometer). `None` bila < 2 isi atau rentang 0 hari.
fn avg_daily_km(fills: &[(String, f64)]) -> Option<f64> {
    let first = fills.first()?;
    let last = fills.last()?;
    let days = (parse_date(&last.0) - parse_date(&first.0)).num_days() as f64;
    let km = last.1 - first.1;
    if days <= 0.0 || km <= 0.0 { return None; }
    Some(km / days)
}

fn parse_date(s: &str) -> chrono::NaiveDate {
    chrono::NaiveDate::from_ymd_opt(
        s.get(0..4).and_then(|x| x.parse().ok()).unwrap_or(1970),
        s.get(5..7).and_then(|x| x.parse().ok()).unwrap_or(1),
        s.get(8..10).and_then(|x| x.parse().ok()).unwrap_or(1),
    ).unwrap_or(chrono::NaiveDate::from_ymd_opt(1970, 1, 1).unwrap())
}

/// Estimasi jarak sisa & hari sampai isi berikutnya.
/// `tank_liters` = liter pengisian terakhir; `today` = tanggal acuan.
/// `remaining_range = tank_liters * avg_km_per_liter`,
/// `days = remaining_range / avg_daily_km`.
pub fn estimate_next_fill(db: &Db, vehicle_id: i64, tank_liters: f64, _today: &str) -> Result<FillEstimate> {
    let fills: Vec<(String, f64)> = crate::fuel::fuel_history(db, vehicle_id)?
        .into_iter().map(|(_, d, km, _, _)| (d, km)).collect();
    let eff = avg_km_per_liter(db, vehicle_id)?;
    let range = eff.map(|e| tank_liters * e);
    let daily = avg_daily_km(&fills);
    let days = match (range, daily) {
        (Some(r), Some(d)) if d > 0.0 && r > 0.0 => Some(r / d),
        _ => None,
    };
    Ok(FillEstimate { remaining_range_km: range, days_to_next_fill: days })
}
