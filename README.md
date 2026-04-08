<p align="center">
  <img src="app/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" alt="VERA App Icon" width="84" />
</p>

<h1 align="center">VERA</h1>

<p align="center">
  <strong>V</strong>ehicle · <strong>E</strong>xpense · <strong>R</strong>eminder · <strong>A</strong>ssistant
</p>

<p align="center">
  An <em>offline-first</em> Android vehicle management assistant powered by <strong>Flutter</strong> and <strong>Rust (SQLite FFI)</strong>.<br />
  All vehicle records stay locally on your device—with no tracking, no ads, and no paywall.
</p>

---

## Project Overview

**VERA** helps car and motorcycle owners track daily vehicle operations—including fuel fill-ups, maintenance & spare parts, odometer logs, vehicle taxes, official documents, and miscellaneous expenses—inside one fast local garage. It supports bilingual **Indonesian & English (`ID`/`EN`)** localization and features the **Motto** assistant (a 100% offline local query engine with optional **OpenRouter `:free`** AI model integration).

### Key Features

- **Multi-Vehicle Garage (Cars & Motorcycles)**: Add vehicles manually or pick from the built-in catalog (47 car models + 34 motorcycle models), rename vehicles, switch the active vehicle, and render vehicle-specific mascots.
- **8 Integrated Tracking Modules**:
  1. **Garage** — list and manage active vehicles and specifications.
  2. **Maintenance / Service** — service categories, workshops, itemized parts & labor cost breakdown, and next-service interval scheduling.
  3. **Reminders** — date-based and odometer-based reminders backed by local Android notifications (`flutter_local_notifications` + `BootReceiver` across device restarts).
  4. **Fuel** — fuel type, volume (liters), total cost, odometer reading, and refueling interval/efficiency calculations.
  5. **Odometer** — sequential mileage logging with optional receipt/number scanning.
  6. **Taxes** — vehicle tax payment history (PKB/STNK) and due-date tracking.
  7. **Expenses** — parking, tolls, accessories, car/bike washes, insurance, and other costs.
  8. **Documents** — expiration tracking for registration, driver's license, title, and insurance policies with file/photo attachments.
- **Receipt OCR & QR Scanning (`mobile_scanner` + `google_mlkit_text_recognition`)**: Extract totals or odometer numbers from cropped receipt photos and scan QR codes directly from the FAB quick menu.
- **Activity History & Filtering (`History`)**: Search across all entries, filter by activity type or vehicle, and view, edit, or delete individual records.
- **Insights & Analytics**: Total distance traveled, total spending, estimated cost per km, fuel efficiency, and category breakdowns per active vehicle.
- **Ask Motto (`AI Assistant`)**:
  - **Local Mode (100% Offline)**: Answers questions on fuel spending, service totals, latest odometer reading, refueling intervals, active reminders, and quick-entry action drafts directly from SQLite.
  - **OpenRouter Mode (`:free`)**: Fetches live free-tier (`:free`) models from the OpenRouter API when AI mode is enabled with an optional API key, featuring automatic fallback to the local engine whenever network/API calls fail.
- **Backup, CSV Export & Settings**:
  - Export and restore full `.zip` archives (database + attachments) and export `.csv` spreadsheets.
  - Light / Dark theme (*Emerald-Teal & Slate*), real-time **Indonesian / English** switching, optional Google Sign-In for local account identity, and a **Support Developer** QR modal.

---

## Motto Mascot

VERA features original **Motto** mascot illustrations across core app states:

| Pose | Asset | Used In |
| --- | --- | --- |
| Wave / Welcome | [`motto_wave.png`](app/assets/motto/motto_wave.png) | Onboarding & welcome screen |
| Avatar / Chat | [`motto_avatar.png`](app/assets/motto/motto_avatar.png) | Ask Motto chat page & assistant header |
| Service / Workshop | [`motto_service.png`](app/assets/motto/motto_service.png) | Maintenance module & service reminders |
| Car | [`motto_car.png`](app/assets/motto/motto_car.png) | Garage, Home & Insights for cars |
| Motorcycle | [`motto_moto.png`](app/assets/motto/motto_moto.png) | Garage, Home & Insights for motorcycles |

---

## System Architecture

VERA cleanly separates the presentation layer (**Flutter / Dart**) from domain logic and persistence (**Rust `vera-core`**) across a JSON-over-FFI **`dart:ffi`** boundary. This keeps business validation, insight aggregation, and SQLite transactions deterministic and independently testable via `cargo test`.

```mermaid
flowchart LR
  UI["Flutter UI Layer<br/>(Home, Garage, History, Insights, Ask Motto, Settings)"]
  Store["State Stores & Services<br/>(LocaleStore, AccountStore, AssistantStore, MottoLocalEngine, MottoAiService)"]
  FFI["CoreApi (dart:ffi)<br/>JSON-over-FFI Bridge"]
  Rust["Rust Core Engine (vera-core)<br/>Domain Validation, Insight, Reminder, ZIP Backup"]
  DB[("SQLite Database<br/>18 Tables via rusqlite bundled")]
  Ext["Device & Optional Integrations<br/>(Local Notifications, ML Kit OCR, Mobile Scanner, Google Sign-In, OpenRouter :free)"]

  UI --> Store
  Store --> FFI
  UI --> Ext
  Store --> Ext
  FFI <-->|"C ABI JSON Request / Response"| Rust
  Rust <--> DB
```

### FFI Contract (`core/src/ffi.rs`)

All core queries and mutations pass through a unified FFI entrypoint between Dart (`app/lib/core_api.dart`) and Rust (`core/src/ffi.rs`):

- **Vehicles**: `vehicle.add`, `vehicle.list`, `vehicle.rename`, `vehicle.remove`
- **Transactions**: `fuel.add`, `odometer.add`, `maintenance.add`, `expense.add`, `tax.add`, `document.add`
- **History & Entries**: `history.list`, `entry.get`, `entry.update`, `entry.remove`
- **Attachments**: `attachment.add`, `attachment.list`, `attachment.remove`
- **Reminders**: `reminder.add`, `reminder.complete`, `reminder.reopen`, `reminder.list`
- **Insights & Estimates**: `insight.summary`, `insight.efficiency`, `insight.estimate`
- **Account, Backup & Wipe**: `account.get`, `account.save`, `account.clear`, `backup.export`, `backup.import`, `data.wipe`

### SQLite Database Schema (`core/src/schema.rs`)

The local SQLite database is managed by `vera-core` across **18 tables**:

| Domain Group | Tables |
| --- | --- |
| **Garage & Master Data** | `vehicles`, `fuel_types`, `workshops`, `maintenance_categories` |
| **Operational Logs** | `odometer_logs`, `fuel_logs`, `maintenances`, `maintenance_cost_items`, `expenses`, `tax_payments`, `documents` |
| **Reminders & Files** | `reminders`, `attachments` |
| **Motto Assistant** | `assistant_sessions`, `assistant_messages`, `assistant_drafts` |
| **Preferences & Meta** | `app_preferences`, `schema_meta` |

---

## Application Flows (User & Data Flow)

```mermaid
flowchart TD
  Start["Launch VERA App"] --> Onboard{"Onboarding completed?"}
  Onboard -- No --> FlowOnboard["Interactive Onboarding (Language & Motto Intro)"]
  FlowOnboard --> Home
  Onboard -- Yes --> Home["Home (Active Vehicle Summary + 4x2 Quick Menu)"]

  Home --> AddVeh["Garage: Add Car / Motorcycle<br/>(Built-in Catalog or Manual)"]
  AddVeh --> CoreSave["Persist via CoreApi -> Rust FFI -> SQLite"]

  Home --> FAB["FAB (+) Log Activity / Scan Receipt / QR"]
  FAB --> Forms["Fuel / Service / Odometer / Tax / Expense / Document Forms"]
  Forms --> CoreSave
  CoreSave --> Recalc["Recompute Insights, Efficiency & History"]
  CoreSave --> Sched["Schedule Local Reminder Notifications"]

  Home --> Chat["Ask Motto"]
  Chat --> ModeCheck{"OpenRouter API Key configured?"}
  ModeCheck -- No / Offline --> LocalEngine["Motto Local Engine (Offline SQLite Querying)"]
  ModeCheck -- Yes --> OpenRouter["Fetch :free Models & Send Vehicle Context Prompt"]
  OpenRouter -- Failure / Timeout --> LocalEngine

  Home --> Settings["Settings"]
  Settings --> Extras["Switch Language (ID/EN) · Theme · Backup ZIP / CSV · Google Sign-In · Support Developer (QR)"]
```

### Core Flow Summary

1. **Initialization & Onboarding**: `LocaleStore`, `AccountStore`, and `CoreApi` load language preferences, local account profile, and the SQLite database inside app storage. First-time users are guided through language selection and introduced to Motto.
2. **Vehicle Selection & Setup**: From **Garage**, users add cars or motorcycles via the catalog or manually with initial odometer data. Switching the active vehicle immediately updates **Home**, **Insights**, and **Ask Motto**.
3. **Logging & Attachments**: From the 4×2 quick grid on **Home** or the **FAB (+)** menu, users log fuel, maintenance (with itemized parts/labor), odometer readings, taxes, expenses, and documents—attaching photos/files or scanning receipts with ML Kit OCR before persisting via `vera-core`.
4. **Reminders & Notifications**: Saving a reminder schedules timezone-aware local notifications and syncs completion/reopen status between SQLite and Android receivers (`BootReceiver` / `ShowReceiver`).
5. **Analytics & Motto Assistant**: **Insights** computes distance, total expenses, cost per km, and fuel efficiency directly from Rust `vera-core`. In **Ask Motto**, users can chat 100% offline or pick an OpenRouter `:free` model from the selector bottom sheet, falling back gracefully to the local engine on any network error.
6. **Data Portability & Preferences**: Users can export/import full ZIP backups (database + attachments), export CSV reports, optionally connect a Google Account, switch `ID`/`EN` in real time, and open the **Support Developer** QR sheet.

---

## Directory Structure

```text
vera/
├── app/                              # Flutter Android app (package id.web.vera)
│   ├── android/                      # Gradle config, AndroidManifest, launcher icons & alarm receivers
│   ├── assets/
│   │   ├── data/                     # Built-in vehicle catalog JSON
│   │   ├── icons/                    # Custom icons & Support Developer QR (support_qr.png)
│   │   └── motto/                    # Motto mascot assets (5 poses)
│   ├── lib/
│   │   ├── main.dart                 # App entry point, Home, bottom navigation & FAB menu
│   │   ├── core_api.dart             # dart:ffi bindings to Rust vera-core
│   │   ├── theme.dart                # Emerald-Teal / Slate Material 3 theme (Light & Dark)
│   │   ├── locale_store.dart         # ID / EN localization strings & state
│   │   ├── garage_pages.dart         # Garage & vehicle add/detail pages
│   │   ├── fuel_pages.dart           # Fuel tracking module & forms
│   │   ├── maintenance_pages.dart    # Maintenance module & itemized service costs
│   │   ├── feature_pages.dart        # Odometer, Expenses, Taxes, Documents, Reminders & Scanner
│   │   ├── history_page.dart         # Activity history, filters & entry details
│   │   ├── insight_page.dart         # Analytics & vehicle cost estimation dashboard
│   │   ├── motto.dart                # 100% offline local assistant engine
│   │   ├── motto_ai.dart             # OpenRouter (:free models) client + fallback
│   │   ├── motto_page.dart           # Ask Motto chat UI & model selector
│   │   ├── assistant_store.dart      # Persistent assistant sessions, messages & AI settings
│   │   ├── settings_pages.dart       # Settings, ZIP/CSV backup, Google Auth & Support Developer
│   │   ├── account_store.dart        # Local account storage & preferences
│   │   ├── google_auth*.dart         # Optional Google Sign-In integration
│   │   └── widgets/                  # Reusable UI components & mascot widgets
│   ├── test/                         # 78 Flutter unit & widget tests
│   └── pubspec.yaml                  # Flutter dependencies, Sora font & assets
├── core/                             # Rust library (vera-core)
│   ├── src/
│   │   ├── lib.rs                    # Core module exports
│   │   ├── schema.rs                 # 18-table SQLite schema definition
│   │   ├── ffi.rs                    # JSON-over-FFI endpoints
│   │   ├── model.rs                  # Domain structs & serialization
│   │   ├── vehicle.rs, fuel.rs, ...  # Domain modules (vehicle, fuel, maintenance, entry, reminder, insight, backup, account)
│   └── tests/                        # 25 Rust integration tests
└── docs/
    └── screenshots_vera/             # UI & E2E verification screenshots
```

---

## Screen Gallery

### 1. Onboarding, Home & Navigation

<table>
  <tr>
    <td align="center"><img src="docs/screenshots_vera/02_onboarding_motto.png" width="185" /><br /><sub>Motto Onboarding</sub></td>
    <td align="center"><img src="docs/screenshots_vera/35_home_compact_menu.png" width="185" /><br /><sub>Home (Dark Mode)</sub></td>
    <td align="center"><img src="docs/screenshots_vera/31_home_english.png" width="185" /><br /><sub>Home (English)</sub></td>
    <td align="center"><img src="docs/screenshots_vera/09_fab_menu.png" width="185" /><br /><sub>FAB Quick Menu (+)</sub></td>
  </tr>
</table>

### 2. Garage & Logging Modules

<table>
  <tr>
    <td align="center"><img src="docs/screenshots_vera/10_garasi.png" width="185" /><br /><sub>Car Garage</sub></td>
    <td align="center"><img src="docs/screenshots_vera/23_garasi_moto.png" width="185" /><br /><sub>Motorcycle Garage</sub></td>
    <td align="center"><img src="docs/screenshots_vera/12_bbm.png" width="185" /><br /><sub>Fuel Logs</sub></td>
    <td align="center"><img src="docs/screenshots_vera/11_perawatan.png" width="185" /><br /><sub>Maintenance & Service</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots_vera/24_odometer_moto.png" width="185" /><br /><sub>Motorcycle Odometer</sub></td>
    <td align="center"><img src="docs/screenshots_vera/25_pengeluaran_e2e.png" width="185" /><br /><sub>Expenses</sub></td>
    <td align="center"><img src="docs/screenshots_vera/26_pajak_e2e.png" width="185" /><br /><sub>Vehicle Taxes</sub></td>
    <td align="center"><img src="docs/screenshots_vera/13_riwayat.png" width="185" /><br /><sub>Activity History</sub></td>
  </tr>
</table>

### 3. Insights, Ask Motto & Settings

<table>
  <tr>
    <td align="center"><img src="docs/screenshots_vera/27_insight_motor.png" width="185" /><br /><sub>Insights & Analytics</sub></td>
    <td align="center"><img src="docs/screenshots_vera/16_tanya_motto.png" width="185" /><br /><sub>Ask Motto (Chat)</sub></td>
    <td align="center"><img src="docs/screenshots_vera/33_motto_openrouter_sheet.png" width="185" /><br /><sub>OpenRouter (:free) Models</sub></td>
    <td align="center"><img src="docs/screenshots_vera/15_pengaturan.png" width="185" /><br /><sub>Settings</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots_vera/29_google_signin_success.png" width="185" /><br /><sub>Google Sign-In Active</sub></td>
    <td align="center"><img src="docs/screenshots_vera/30_settings_english.png" width="185" /><br /><sub>Settings (English)</sub></td>
    <td align="center"><img src="docs/screenshots_vera/28_backup_e2e.png" width="185" /><br /><sub>ZIP Backup & Restore</sub></td>
    <td align="center"><img src="docs/screenshots_vera/34_dukung_pengembang.png" width="185" /><br /><sub>Support Developer (QR)</sub></td>
  </tr>
</table>

---

## Tech Stack & Dependencies

- **Mobile Frontend**: Flutter (Dart SDK `>=3.5`), `Sora` typography, custom Material 3 theme (`app/lib/theme.dart`).
- **Core Engine**: Rust (`vera-core`) using `rusqlite` (*bundled SQLite*), compiled to Android `.so` libraries (`arm64-v8a`, `armeabi-v7a`, `x86_64`) and accessed via `dart:ffi`.
- **Platform & Utilities**: `flutter_local_notifications`, `timezone`, `shared_preferences`, `path_provider`, `image_picker`, `file_picker`, `open_filex`, `mobile_scanner`, `google_mlkit_text_recognition`, `google_sign_in`, `crypto`.
- **Android Minimum SDK**: `minSdk = 26` (Android 8.0+), `applicationId = "id.web.vera"`.

---

## Testing & Building

### 1. Rust Core Tests (`vera-core`)

```powershell
cd core
cargo test
```

> All **25 integration tests** (`account`, `attachment_limits`, `backup`, `backup_attachment`, `core`, `ffi`, `insight_estimate`, `reminder`) verify domain rules, SQLite queries, FFI contracts, and ZIP backups.

### 2. Flutter Static Analysis & Tests (`app/`)

```powershell
cd app
flutter analyze
flutter test
```

> `flutter analyze` passes cleanly (*No issues found!*) and all **78 unit & widget tests** pass.

### 3. Build Android APK

```powershell
cd app
flutter build apk --debug --dart-define=VERA_GOOGLE_CLIENT_ID=<YOUR_WEB_CLIENT_ID>
```

Optionally bundle a default OpenRouter API key at build time (users can still override or manage keys directly inside **Ask Motto**):

```powershell
flutter build apk --debug `
  --dart-define=VERA_GOOGLE_CLIENT_ID=<YOUR_WEB_CLIENT_ID> `
  --dart-define=VERA_OPENROUTER_API_KEY=<YOUR_OPENROUTER_KEY>
```

---

## Privacy Notes

- All vehicle databases, photo/document attachments, and assistant chat histories are stored locally inside private app storage.
- Outbound network requests only happen on explicit user actions (optional Google Sign-In or querying OpenRouter `:free` models when online AI mode is enabled).
- No private API keys or personal credentials are committed to this repository.
