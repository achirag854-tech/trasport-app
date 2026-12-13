# Truck & Goods Transport Marketplace (`chiragtimepass`)

Android-first Flutter + Dart marketplace application connecting customers directly with verified truck drivers, built from the **Master Project Document v2.0**.

## Implemented Features & Architecture
- **Three Strict Roles**: `Customer`, `Driver`, and `Admin` (provisioned only; no public admin signup).
- **Localization (`lib/l10n/`)**: Full **English (`en`)**, **Hindi (`hi`)**, and **Gujarati (`gu`)** support via `flutter gen-l10n`.
- **Shared Visual System (`lib/core/theme/app_theme.dart`)**:
  - Primary Blue `#1759AE`, Success Green `#16834A`, Destructive Red `#DC2626`, Light Background `#F4F7FB`, minimum 48 dp touch targets.
- **Customer Experience**: 4-tab shell (`Home`, `Requests`, `Chat`, `Profile`), `SEND GOODS` 3-step request wizard (Location, Goods, Price & Date + Review, with local draft saving), `My Requests` status filters, driver offer comparison, atomic confirmation, live trip tracking, payments & receipt/LR preview, and rating.
- **Driver Experience**: 4-tab shell (`Home`, `Loads`, `Chat`, `Profile`), Online/Offline toggle, verification document upload (`My Truck`), sanitized load discovery with city/truck/price filters, `Accept Price` & `Change Price` counteroffers, active trip progression, active-trip-only GPS sharing, delivery proof (photo/OTP), and net earnings.
- **Price Negotiation & Booking**: Immutable offer revisions, stale-offer/self-accept prevention, atomic single-booking confirmation with idempotency key and automatic closure of competing offers, plus separate text chat.
- **Admin Dashboard**: KPI overview, driver/document verification queue, request & trip monitor, user suspension with audit reason, 5% commission reconciliation, complaint resolution, and immutable audit trail.
- **PostgreSQL / Supabase Migrations (`supabase/migrations/`)**:
  - `0001_initial_schema.sql`: UUID PKs, integer paise monetary columns, indexes, unique booking constraint on `request_id`.
  - `0002_rls_and_storage.sql`: Row Level Security on all tables, privilege-escalation triggers, sanitized `open_loads_sanitized` view, private storage buckets (`identity-docs`, `goods-photos`, `delivery-proofs`).
  - `0003_rpc_functions.sql`: Transactional RPCs (`submit_offer_revision`, `confirm_driver_booking`, `transition_trip_status`).

## Running Locally
- **Interactive Sandbox Mode (default, no credentials needed)**:
  ```bash
  flutter pub get
  flutter gen-l10n
  flutter run
  ```
- **Live Supabase Mode**:
  ```bash
  flutter run --dart-define=SUPABASE_URL=https://your-project.supabase.co --dart-define=SUPABASE_ANON_KEY=your-anon-key
  ```

## Verification Commands
```bash
flutter analyze
flutter test
```
