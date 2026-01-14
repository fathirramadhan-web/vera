//! Tipe data bersama.

use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum VehicleType { Car, Motorcycle }

impl VehicleType {
    pub fn as_str(self) -> &'static str {
        match self { Self::Car => "car", Self::Motorcycle => "motorcycle" }
    }
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Vehicle {
    pub id: i64,
    pub vehicle_type: VehicleType,
    pub brand: String,
    pub model: String,
    pub year: Option<i64>,
    pub plate: Option<String>,
    pub nickname: Option<String>,
    pub display_order: i64,
    pub initial_odometer: f64,
    pub current_odometer: f64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NewVehicle {
    pub vehicle_type: VehicleType,
    pub brand: String,
    pub model: String,
    pub year: Option<i64>,
    pub plate: Option<String>,
    pub nickname: Option<String>,
    pub initial_odometer: f64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FuelLog {
    pub id: i64,
    pub vehicle_id: i64,
    pub date: String,
    pub odometer: f64,
    pub fuel_type_id: Option<i64>,
    pub liters: f64,
    pub price_per_liter: Option<f64>,
    pub total_cost: f64,
    pub station: Option<String>,
    pub notes: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NewFuelLog {
    pub vehicle_id: i64,
    pub date: String,
    pub odometer: f64,
    pub fuel_type_id: Option<i64>,
    pub liters: f64,
    pub price_per_liter: Option<f64>,
    pub station: Option<String>,
    pub notes: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct OdometerLog {
    pub id: i64,
    pub vehicle_id: i64,
    pub date: String,
    pub odometer: f64,
    pub notes: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NewOdometerLog {
    pub vehicle_id: i64,
    pub date: String,
    pub odometer: f64,
    pub notes: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Expense {
    pub id: i64,
    pub vehicle_id: i64,
    pub date: String,
    pub category: String,
    pub title: String,
    pub amount: f64,
    pub notes: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NewExpense {
    pub vehicle_id: i64,
    pub date: String,
    pub category: String,
    pub title: String,
    pub amount: f64,
    pub notes: Option<String>,
}

pub const EXPENSE_CATEGORIES: &[&str] = &[
    "accessories", "car_wash", "insurance", "other", "parking", "toll",
];

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Maintenance {
    pub id: i64,
    pub vehicle_id: i64,
    pub parent_id: Option<i64>,
    pub date: String,
    pub odometer: f64,
    pub title: Option<String>,
    pub workshop_id: Option<i64>,
    pub total_cost: f64,
    pub category_id: Option<i64>,
    pub notes: Option<String>,
    pub next_date: Option<String>,
    pub next_odometer: Option<f64>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NewMaintenance {
    pub vehicle_id: i64,
    pub parent_id: Option<i64>,
    pub date: String,
    pub odometer: f64,
    pub title: Option<String>,
    pub workshop_id: Option<i64>,
    pub category_id: Option<i64>,
    pub notes: Option<String>,
    pub next_date: Option<String>,
    pub next_odometer: Option<f64>,
    pub items: Vec<(String, f64)>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TaxPayment {
    pub id: i64,
    pub vehicle_id: i64,
    pub tax_type: String,
    pub due_date: Option<String>,
    pub amount: f64,
    pub notes: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NewTaxPayment {
    pub vehicle_id: i64,
    pub tax_type: String,
    pub due_date: Option<String>,
    pub amount: f64,
    pub notes: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Document {
    pub id: i64,
    pub vehicle_id: i64,
    pub doc_type: String,
    pub title: String,
    pub issue_date: Option<String>,
    pub expiry_date: Option<String>,
    pub notes: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NewDocument {
    pub vehicle_id: i64,
    pub doc_type: String,
    pub title: String,
    pub issue_date: Option<String>,
    pub expiry_date: Option<String>,
    pub notes: Option<String>,
}

pub const DOCUMENT_TYPES: &[&str] = &[
    "stnk", "bpkb", "insurance", "purchase_document",
    "service_invoice", "warranty", "other",
];

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Reminder {
    pub id: i64,
    pub vehicle_id: i64,
    pub kind: String,
    pub source_id: Option<i64>,
    pub title: String,
    pub due_date: Option<String>,
    pub due_odometer: Option<f64>,
    pub target_km: Option<f64>,
    pub lead_days: i64,
    pub completed_at: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NewReminder {
    pub vehicle_id: i64,
    pub kind: String,
    pub title: String,
    pub due_date: Option<String>,
    pub due_odometer: Option<f64>,
    pub target_km: Option<f64>,
    pub lead_days: Option<i64>,
}
