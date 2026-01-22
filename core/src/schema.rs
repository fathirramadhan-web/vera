//! Skema SQLite vera-core.
//! Nama tabel mengikuti fakta AOT (SPECIFICATION.md §0), bukan salinan source.

pub const SCHEMA: &str = r#"
PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;

CREATE TABLE IF NOT EXISTS vehicles (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  vehicle_type TEXT NOT NULL CHECK (vehicle_type IN ('car','motorcycle')),
  brand TEXT NOT NULL,
  model TEXT NOT NULL,
  year INTEGER,
  plate TEXT,
  nickname TEXT,
  display_order INTEGER NOT NULL DEFAULT 0,
  initial_odometer REAL NOT NULL DEFAULT 0,
  current_odometer REAL NOT NULL DEFAULT 0,
  fuel_type_id INTEGER REFERENCES fuel_types(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS fuel_types (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL COLLATE NOCASE,
  unit_price REAL,
  is_hidden INTEGER NOT NULL DEFAULT 0,
  is_default INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL
);
CREATE UNIQUE INDEX IF NOT EXISTS fuel_types_name_unique
  ON fuel_types (name COLLATE NOCASE);

CREATE TABLE IF NOT EXISTS odometer_logs (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
  date TEXT NOT NULL,
  odometer REAL NOT NULL CHECK (odometer >= 0),
  notes TEXT,
  source_record_id TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS fuel_logs (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
  date TEXT NOT NULL,
  odometer REAL NOT NULL,
  fuel_type_id INTEGER REFERENCES fuel_types(id) ON DELETE SET NULL,
  liters REAL NOT NULL CHECK (liters > 0),
  price_per_liter REAL,
  total_cost REAL NOT NULL,
  station TEXT,
  notes TEXT,
  attachment_id INTEGER REFERENCES attachments(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS fuel_logs_vehicle_date ON fuel_logs(vehicle_id, date);

CREATE TABLE IF NOT EXISTS workshops (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  address TEXT,
  phone TEXT,
  notes TEXT,
  rating REAL,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS maintenance_categories (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  vehicle_type TEXT NOT NULL CHECK (vehicle_type IN ('car','motorcycle')),
  name TEXT NOT NULL COLLATE NOCASE,
  interval_months INTEGER,
  interval_km REAL,
  created_at TEXT NOT NULL
);
CREATE UNIQUE INDEX IF NOT EXISTS maintenance_categories_type_name_unique
  ON maintenance_categories (vehicle_type, name COLLATE NOCASE);

CREATE TABLE IF NOT EXISTS maintenances (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
  parent_id INTEGER REFERENCES maintenances(id) ON DELETE SET NULL,
  date TEXT NOT NULL,
  odometer REAL NOT NULL,
  title TEXT,
  workshop_id INTEGER REFERENCES workshops(id) ON DELETE SET NULL,
  total_cost REAL NOT NULL DEFAULT 0,
  category_id INTEGER REFERENCES maintenance_categories(id) ON DELETE SET NULL,
  notes TEXT,
  next_date TEXT,
  next_odometer REAL,
  attachment_id INTEGER REFERENCES attachments(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS maintenances_vehicle_date ON maintenances(vehicle_id, date);

CREATE TABLE IF NOT EXISTS maintenance_cost_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  maintenance_id INTEGER NOT NULL REFERENCES maintenances(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  cost REAL NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS expenses (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
  date TEXT NOT NULL,
  category TEXT NOT NULL CHECK (category IN
    ('accessories','car_wash','insurance','other','parking','toll')),
  title TEXT NOT NULL,
  amount REAL NOT NULL CHECK (amount >= 0),
  notes TEXT,
  attachment_id INTEGER REFERENCES attachments(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS tax_payments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
  type TEXT NOT NULL,
  due_date TEXT,
  amount REAL NOT NULL DEFAULT 0,
  notes TEXT,
  attachment_id INTEGER REFERENCES attachments(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS documents (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
  type TEXT NOT NULL CHECK (type IN
    ('stnk','bpkb','insurance','purchase_document','service_invoice','warranty','other')),
  title TEXT NOT NULL,
  issue_date TEXT,
  expiry_date TEXT,
  notes TEXT,
  attachment_id INTEGER REFERENCES attachments(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS reminders (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  vehicle_id INTEGER NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
  type TEXT NOT NULL CHECK (type IN ('maintenance','tax','document')),
  source_id INTEGER,
  document_id INTEGER REFERENCES documents(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  due_date TEXT,
  due_odometer REAL,
  target_km REAL,
  repeat_interval_months INTEGER,
  lead_days INTEGER NOT NULL DEFAULT 7,
  completed_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS attachments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  kind TEXT,
  entry_id INTEGER,
  mime_type TEXT NOT NULL,
  path TEXT NOT NULL,
  size_bytes INTEGER NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS app_preferences (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS entitlements (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  plan TEXT NOT NULL CHECK (plan IN ('yearly','lifetime','trial')),
  status TEXT NOT NULL,
  expires_at TEXT,
  source TEXT NOT NULL DEFAULT 'play_billing',
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS assistant_sessions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  owner TEXT NOT NULL,
  environment TEXT NOT NULL,
  active INTEGER NOT NULL DEFAULT 0,
  epoch INTEGER NOT NULL DEFAULT 0,
  garage_generation INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE UNIQUE INDEX IF NOT EXISTS assistant_one_active_session
  ON assistant_sessions (active) WHERE active = 1;

CREATE TABLE IF NOT EXISTS assistant_messages (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  session_id INTEGER NOT NULL REFERENCES assistant_sessions(id) ON DELETE CASCADE,
  role TEXT NOT NULL CHECK (role IN ('user','assistant')),
  content TEXT NOT NULL,
  source_ids TEXT,
  reply_to INTEGER REFERENCES assistant_messages(id) ON DELETE SET NULL,
  status TEXT NOT NULL DEFAULT 'done',
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS assistant_drafts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  owner TEXT NOT NULL,
  environment TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('collecting','awaiting_confirmation','committed')),
  fields_json TEXT NOT NULL DEFAULT '{}',
  local_json TEXT NOT NULL DEFAULT '{}',
  summary_id INTEGER,
  updated_at TEXT NOT NULL
);
CREATE UNIQUE INDEX IF NOT EXISTS assistant_one_unfinished_draft
  ON assistant_drafts (owner, environment)
  WHERE status IN ('collecting','awaiting_confirmation');

CREATE TABLE IF NOT EXISTS schema_meta (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);
"#;
