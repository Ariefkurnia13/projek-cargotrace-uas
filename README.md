# CargoTrace — Global Shipment Visibility & Tracking Platform

[![Laravel](https://img.shields.io/badge/Laravel-12.x-FF2D20?style=for-the-badge&logo=laravel&logoColor=white)](https://laravel.com)
[![PHP](https://img.shields.io/badge/PHP-8.2%2B-777BB4?style=for-the-badge&logo=php&logoColor=white)](https://php.net)
[![Tailwind CSS](https://img.shields.io/badge/Tailwind_CSS-3.x-38B2AC?style=for-the-badge&logo=tailwind-css&logoColor=white)](https://tailwindcss.com)
[![Leaflet](https://img.shields.io/badge/Leaflet-1.9.4-199900?style=for-the-badge&logo=leaflet&logoColor=white)](https://leafletjs.com)
[![Database](https://img.shields.io/badge/MySQL_8%2B_%2F_SQLite-4479A1?style=for-the-badge&logo=mysql&logoColor=white)](https://mysql.com)

> **Web Programming  — Final Project (UAS)**
> A shipment tracking platform for ocean and air freight, built around a strict lifecycle state machine, deterministic ETA/delay rules, exception management, interactive maps, and a role-protected REST API.

---

## Table of Contents

1. [Live Demo](#live-demo)
2. [Overview](#overview)
3. [Key Features](#key-features)
4. [Tech Stack](#tech-stack)
5. [Architecture](#architecture)
6. [User Roles & Permissions](#user-roles--permissions)
7. [Business Rules](#business-rules)
8. [Demo Accounts & Seed Data](#demo-accounts--seed-data)
9. [Getting Started](#getting-started)
10. [Configuration](#configuration)
11. [Running with Docker](#running-with-docker)
12. [REST API](#rest-api)
13. [Web Routes](#web-routes)
14. [Testing](#testing)
15. [Project Structure](#project-structure)
16. [Documentation](#documentation)
17. [Known Notes & Limitations](#known-notes--limitations)
18. [External Services & Attribution](#external-services--attribution)
19. [Academic Information](#academic-information)

---

## Live Demo

The application is deployed on Railway and publicly accessible:

**🔗 [https://projek-cargotrace-uas-production.up.railway.app](https://projek-cargotrace-uas-production.up.railway.app)**

Sign in with any of the [demo accounts](#demo-accounts--seed-data) (password: `Password123!`):

| Role | Email |
| :--- | :--- |
| Administrator | `admin@cargotrace.test` |
| Operator | `operator@cargotrace.test` |
| Customer | `customer1@cargotrace.test` |

The REST API is available under the same host, e.g. `https://projek-cargotrace-uas-production.up.railway.app/api/login`.

> The demo runs from the bundled `Dockerfile` with a SQLite database that is re-seeded on every build, so any data created during testing may be reset after a redeploy.

---

## Overview

International shippers and consignees often lack a single, trustworthy view of their cargo. Status updates are scattered across carrier portals, emails, and manifests; delays are discovered late; and operators have no consistent way to prioritize problem shipments.

**CargoTrace** addresses this by modelling the full physical lifecycle of a shipment and exposing it through both a Blade web application and a Sanctum-secured REST API. Every rule that matters — which status may follow which, whether a tracking event is valid, how severe a delay is — lives in a dedicated service layer, so the web UI and the API behave identically.

## Key Features

- **Shipment lifecycle state machine** — `CREATED → BOOKED → PICKED_UP → IN_TRANSIT → DELIVERED`. Skipping steps is rejected, and `DELIVERED` is a locked terminal state. Departure and arrival timestamps are stamped automatically.
- **Append-only tracking timeline** — chronological checkpoint history. Events dated before the latest recorded event are rejected, and a valid event updates the shipment's current location.
- **ETA & delay engine** — compares estimated arrival against the SLA expected arrival and classifies severity as `NONE`, `LOW`, `MEDIUM`, or `HIGH`.
- **Exception management** — six exception types with default severities and an `OPEN → INVESTIGATING → RESOLVED` workflow. Reporting an exception with an impact in hours automatically pushes the ETA, writes a tracking event, notifies the customer, and creates an audit entry.
- **Interactive maps** — Leaflet.js + OpenStreetMap route visualization, with ambient weather from Open-Meteo and location search via Nominatim (both with timeouts and graceful fallbacks).
- **KPI dashboard** — totals, in-transit and delivered counts, on-time / delay / exception rates, status and carrier charts (Chart.js), and a recent-activity feed. All figures are scoped to the signed-in user's role.
- **In-app notifications** — customers are notified of exceptions and their resolution; with mark-as-read and mark-all-as-read.
- **Audit trail** — IP address, user agent, and old/new values recorded for key actions; viewable by administrators.
- **Role-based access control** — enforced server-side through middleware, a `ShipmentPolicy`, and query scoping (not just hidden UI elements).
- **Dual interface** — Blade web app and a JSON REST API (Postman collection included).

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| Backend | Laravel 12 (composer allows `^11.0 \| ^12.0`), PHP 8.2+ (Docker image uses PHP 8.4) |
| Authentication | Session auth (web), Laravel Sanctum Bearer tokens (API) |
| Database | MySQL 8+ (default in `.env.example`) or SQLite |
| Frontend | Blade templates, Tailwind CSS (CDN), Leaflet 1.9.4 (CDN), Chart.js (CDN) |
| HTTP client | Laravel HTTP client / Guzzle |
| Testing | PHPUnit 11 (in-memory SQLite) |
| Code style | Laravel Pint |

> The frontend has **no Node/npm build step** — Tailwind, Leaflet, and Chart.js are loaded from CDNs, so an internet connection is needed in the browser.

## Architecture

Controllers stay thin and delegate all domain logic to services (Service Layer pattern):

```
Browser / REST client
        │
        ▼
Routes & Middleware      (auth, sanctum, role:ADMIN,OPERATOR)
        │
        ▼
Controllers              (Web/* and Api/* — validation & orchestration)
        │
        ▼
Services                 (domain rules)
 ├─ ShipmentService      lifecycle state machine, shipment creation
 ├─ TrackingService      append-only timeline, chronological validation
 ├─ EtaService           delay calculation and severity classification
 ├─ ExceptionService     exception creation / status workflow, ETA impact
 ├─ ExternalApiService   weather & geocoding with timeout + fallback
 └─ AuditService         audit log writer
        │
        ▼
Eloquent models, enums, policies
        │
        ▼
MySQL / SQLite
```

Supporting building blocks:

- **Enums** — `ShipmentStatus`, `ExceptionStatus`, `ExceptionType`, `DelaySeverity`, `UserRole`
- **Form Requests** — `StoreShipmentRequest`, `UpdateShipmentStatusRequest`, `StoreTrackingEventRequest`, `StoreExceptionRequest`, `UpdateExceptionStatusRequest`
- **Policy** — `ShipmentPolicy` (view, create, update, delete, updateStatus, addTracking, manageExceptions)
- **Middleware** — `RoleMiddleware` (`role:ADMIN,OPERATOR`)

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for more detail.

## User Roles & Permissions

| Capability | Administrator | Operator | Customer |
| :--- | :---: | :---: | :---: |
| Dashboard (KPIs) | ✅ All data | ✅ All data | ✅ Own shipments only |
| View shipments | ✅ All | ✅ All | ✅ Own only |
| Create / edit shipments | ✅ | ✅ | ❌ 403 |
| Change shipment status | ✅ | ✅ | ❌ 403 |
| Log tracking events | ✅ | ✅ | ❌ 403 |
| Report / update exceptions | ✅ | ✅ | ❌ 403 |
| Exceptions page | ✅ | ✅ | ❌ |
| Delete shipments (API, soft delete) | ✅ | ❌ | ❌ |
| Manage carriers & locations (web UI) | ✅ | ❌ | ❌ |
| Create carriers & locations (API) | ✅ | ❌ | ❌ |
| Read carriers & locations (API) | ✅ | ✅ | ✅ |
| Audit logs | ✅ | ❌ | ❌ |
| In-app notifications | ✅ | ✅ | ✅ |

Customers requesting another customer's shipment receive **HTTP 403**.

## Business Rules

### 1. Shipment lifecycle

```
CREATED → BOOKED → PICKED_UP → IN_TRANSIT → DELIVERED
```

- Only the next status in the chain is accepted; anything else throws an `InvalidArgumentException` (surfaced as a validation error).
- `DELIVERED` is terminal and cannot be modified.
- Entering `IN_TRANSIT` stamps `actual_departure`; entering `DELIVERED` stamps `actual_arrival`.
- Every transition automatically appends a tracking event (`CHECKPOINT`, or `ARRIVAL` on delivery).
- New shipments always start as `CREATED`, with `current_location_id = origin_id` and `estimated_arrival = expected_arrival`. If no number is supplied, one is generated as `CT-<year>-<6 random chars>`.

### 2. ETA & delay severity

```
delay = max(0, estimated_arrival − expected_arrival)
```

| Severity | Condition |
| :--- | :--- |
| `NONE` | Estimated arrival ≤ expected arrival |
| `LOW` | Delay ≤ 6 hours |
| `MEDIUM` | 6 h < delay ≤ 24 h |
| `HIGH` | Delay > 24 hours |

The severity cut-offs live in `config/cargotrace.php` (`severity_thresholds`). The scenario threshold (`CARGOTRACE_DELAY_THRESHOLD_HOURS`, default `12` for Group A) is reported in the delay explanation text and is available to the engine as the group benchmark.

### 3. Tracking events

- Append-only: events are never overwritten.
- A new event whose `event_time` precedes the latest recorded event is rejected ("historical integrity violation").
- When a `location_id` is provided, the location name and coordinates are filled in automatically and the shipment's current location is updated.

### 4. Exceptions

- Types: `CUSTOMS_HOLD`, `WEATHER_DELAY`, `PORT_CONGESTION`, `DAMAGED`, `MISROUTED`, `DOCUMENTATION_ISSUE`, each with a default severity (e.g. `CUSTOMS_HOLD` → `HIGH`, `DOCUMENTATION_ISSUE` → `LOW`).
- Workflow: `OPEN → INVESTIGATING → RESOLVED` (or `OPEN → RESOLVED`). `RESOLVED` is final.
- If `impact_delay_hours > 0`, the estimated arrival is extended and delay metrics are recalculated.
- Each exception action writes a tracking event, notifies the customer in-app, and records an audit log.

## Demo Accounts & Seed Data

All seeded accounts use the password **`Password123!`**.

| Role | Email | Organization |
| :--- | :--- | :--- |
| Administrator | `admin@cargotrace.test` | CargoTrace Global HQ |
| Operator | `operator@cargotrace.test` | CargoTrace Control Tower |
| Customer 1 | `customer1@cargotrace.test` | PT Nusantara Manufacturing |
| Customer 2 | `customer2@cargotrace.test` | Indo Global Exporters |

> ⚠️ Change or remove these credentials before any real deployment.

`php artisan migrate:fresh --seed` also loads:

- **Carriers:** Maersk Line (`MSK`), CMA CGM Group (`CMA`), DHL Global Forwarding (`DHL-GF`)
- **Locations:** Jakarta, Singapore, Suez, Rotterdam, Hamburg, Shanghai, Los Angeles, Sydney (UN/LOCODE-style codes with coordinates)
- **Scenario shipments:**

| Shipment | Scenario | Status | Highlights |
| :--- | :--- | :--- | :--- |
| `CT-2026-EU01` | Group A benchmark — Jakarta → Rotterdam | `IN_TRANSIT` | Customs hold at Suez, ~16.5 h delay |
| `CT-2026-EU02` | Jakarta → Europe | `DELIVERED` | Completed on time |
| `CT-2026-US01` | Group B — Asia → North America | `IN_TRANSIT` | Weather delay, ~26 h (`HIGH`) |
| `CT-2026-AU01` | Group C — SE Asia → Australia | `PICKED_UP` | Documentation issue, ~4 h (`LOW`) |

## Getting Started

### Prerequisites

- PHP 8.2+ with `pdo`, `pdo_mysql` or `pdo_sqlite`, `curl`, `mbstring`, `openssl`, `fileinfo`, `bcmath`
- Composer 2.x
- MySQL 8+ **or** SQLite

### Installation

```bash
# 1. Install dependencies
composer install

# 2. Environment file and application key
cp .env.example .env
php artisan key:generate

# 3. Configure the database in .env (see below), then migrate and seed
php artisan migrate:fresh --seed

# 4. Start the development server
php artisan serve
```

Open **http://127.0.0.1:8000** and sign in with a demo account.

### Database options

**MySQL** (default in `.env.example`):

```env
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=cargotrace_db
DB_USERNAME=root
DB_PASSWORD=
```

**SQLite** (zero configuration):

```env
DB_CONNECTION=sqlite
DB_DATABASE=database/database.sqlite
```

```bash
touch database/database.sqlite
```

> 💡 `.env.example` sets `CACHE_STORE=database` and `QUEUE_CONNECTION=database`, but the migrations only create the `sessions` table. If you hit cache-table errors locally, set `CACHE_STORE=file` and `QUEUE_CONNECTION=sync` (the values the Docker image uses).

## Configuration

CargoTrace-specific settings (`config/cargotrace.php`, driven by `.env`):

| Variable | Default | Purpose |
| :--- | :--- | :--- |
| `CARGOTRACE_SCENARIO_GROUP` | `Group A` | Active scenario label |
| `CARGOTRACE_DELAY_THRESHOLD_HOURS` | `12` | Scenario delay threshold (A = 12, B = 18, C = 24) |
| `WEATHER_API_ENABLED` | `true` | Toggle Open-Meteo integration |
| `WEATHER_API_TIMEOUT` | `3` | Weather request timeout (seconds) |
| `WEATHER_API_BASE_URL` | Open-Meteo forecast URL | Weather endpoint |
| `GEOCODING_API_ENABLED` | `true` | Toggle Nominatim integration |
| `GEOCODING_API_TIMEOUT` | `3` | Geocoding request timeout (seconds) |
| `GEOCODING_API_BASE_URL` | Nominatim search URL | Geocoding endpoint |

Scenario reference: **Group A** — Southeast Asia → Europe, 12 h, customs hold. **Group B** — Asia → North America, 18 h, weather delay. **Group C** — Southeast Asia → Australia, 24 h, documentation issue.

If an external API is disabled, slow, or unreachable, the app falls back to simulated data instead of failing. Weather data is for situational visibility only and is not proof of a delay.

## Running with Docker

The included `Dockerfile` (PHP 8.4 Alpine + SQLite) builds a self-contained image that installs dependencies, generates the key, runs `migrate:fresh --seed`, and serves the app on `$PORT` (default `8080`).

```bash
docker build -t cargotrace .
docker run --rm -p 8080:8080 cargotrace
```

Then open **http://localhost:8080**.

> ⚠️ The image rebuilds and reseeds the database at build time, so data does not persist across rebuilds. It also writes `APP_DEBUG=true` and a hard-coded `APP_URL` (Railway) into its `.env` — adjust both for your own deployment.

## REST API

Base path: `/api`. Responses are JSON (`success`, `data`, optional `message` / `meta`). Protected endpoints require `Authorization: Bearer <token>`.

### Authentication

| Method | Endpoint | Description |
| :--- | :--- | :--- |
| POST | `/api/register` | Register a customer account (returns a token) |
| POST | `/api/login` | Log in and receive a Bearer token |
| GET | `/api/user` | Current user profile |
| POST | `/api/logout` | Revoke the current token |

### Read endpoints (all authenticated roles)

| Method | Endpoint | Description |
| :--- | :--- | :--- |
| GET | `/api/shipments` | Paginated list, scoped by role |
| GET | `/api/shipments/{id}` | Shipment with items, timeline, exceptions |
| GET | `/api/shipments/{id}/tracking` | Chronological tracking timeline |
| GET | `/api/shipments/{id}/exceptions` | Exceptions for a shipment |
| GET | `/api/carriers` | List carriers |
| GET | `/api/locations` | List locations |

`GET /api/shipments` supports these query parameters: `search`, `status`, `carrier_id`, `origin_id`, `destination_id`, `is_delayed`, `date_from`, `date_to`, `per_page` (default 15).

### Operator & Administrator

| Method | Endpoint | Description |
| :--- | :--- | :--- |
| POST | `/api/shipments` | Create a shipment |
| PUT / PATCH | `/api/shipments/{id}` | Update shipment data |
| POST | `/api/shipments/{id}/status` | Validated status transition |
| POST | `/api/shipments/{id}/tracking` | Append a tracking event |
| POST | `/api/shipments/{id}/exceptions` | Report an exception |
| PATCH | `/api/exceptions/{id}` | Update exception status |

### Administrator only

| Method | Endpoint | Description |
| :--- | :--- | :--- |
| DELETE | `/api/shipments/{id}` | Soft-delete a shipment |
| POST | `/api/carriers` | Create a carrier |
| POST | `/api/locations` | Create a location |

Import [`docs/CargoTrace_Postman_Collection.json`](docs/CargoTrace_Postman_Collection.json) to try the main endpoints.

### Quick example

```bash
# Log in
curl -X POST http://127.0.0.1:8000/api/login \
  -H "Accept: application/json" -H "Content-Type: application/json" \
  -d '{"email":"operator@cargotrace.test","password":"Password123!"}'

# List delayed shipments
curl "http://127.0.0.1:8000/api/shipments?is_delayed=1" \
  -H "Accept: application/json" \
  -H "Authorization: Bearer <token>"
```

## Web Routes

| Area | Routes | Access |
| :--- | :--- | :--- |
| Auth | `/login`, `/register`, `POST /logout` | Guest / authenticated |
| Dashboard | `/`, `/dashboard` | All roles |
| Shipments | `/shipments`, `/shipments/{shipment}` | All roles (customers: own only) |
| Notifications | `/notifications`, mark one / mark all as read | All roles |
| Shipment management | `/shipment/create`, `/shipments/{shipment}/edit`, status, tracking, exceptions | Admin, Operator |
| Exceptions | `/exceptions`, `PATCH /exceptions/{exception}/status` | Admin, Operator |
| Geocoding helper | `/locations/geocode` | Admin, Operator |
| Master data | `/carriers`, `/locations` | Admin |
| Audit trail | `/audit-logs` | Admin |

## Testing

The suite runs against an in-memory SQLite database, so no setup is required:

```bash
php artisan test
# or
vendor/bin/phpunit
```

Coverage:

| File | What it verifies |
| :--- | :--- |
| `AuthTest` | Guest redirect, valid / invalid login, logout |
| `ShipmentAuthorizationTest` | Customer sees only own shipments; 403 on others and on the create form; admin/operator access |
| `ShipmentLifecycleTest` | Sequential transitions, illegal jumps rejected, terminal state locked |
| `TrackingEventTest` | Append-only history and rejection of events older than the latest one |

## Project Structure

```
app/
├── Enums/                 ShipmentStatus, ExceptionStatus, ExceptionType, DelaySeverity, UserRole
├── Http/
│   ├── Controllers/
│   │   ├── Api/           REST controllers (Sanctum)
│   │   └── Web/           Blade controllers
│   ├── Middleware/        RoleMiddleware
│   └── Requests/          Form Request validation
├── Models/                User, Carrier, Location, Shipment, ShipmentItem,
│                          TrackingEvent, ShipmentException, InAppNotification, AuditLog
├── Policies/              ShipmentPolicy
├── Providers/
└── Services/              Shipment, Tracking, Eta, Exception, ExternalApi, Audit
config/cargotrace.php      Scenario thresholds, lifecycle map, external API settings
database/
├── migrations/            Users (+ sessions), carriers, locations, shipments, items,
│                          exceptions, tracking events, notifications, audit logs, API tokens
└── seeders/               UserSeeder, CarrierLocationSeeder, ShipmentScenarioSeeder
docs/                      ARCHITECTURE.md, ERD.md, Postman collection, GIT_COMMITS_GUIDE.md
resources/views/           Blade views (dashboard, shipments, exceptions, carriers,
│                          locations, notifications, audit_logs, auth, layouts)
routes/                    web.php, api.php
tests/Feature/             Auth, authorization, lifecycle, tracking tests
```

## Documentation

- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — layered architecture and design decisions
- [`docs/ERD.md`](docs/ERD.md) — entity-relationship diagram (Mermaid) and data dictionary
- [`docs/CargoTrace_Postman_Collection.json`](docs/CargoTrace_Postman_Collection.json) — importable API collection
- [`docs/GIT_COMMITS_GUIDE.md`](docs/GIT_COMMITS_GUIDE.md) — milestone and commit plan (in Indonesian)

## Known Notes & Limitations

- **Delay flag:** `EtaService` marks a shipment as delayed whenever the estimated arrival is later than the expected arrival; the scenario threshold is used as a reference in the explanation text rather than as the only trigger.
- **Severity values:** the code defines `NONE`, `LOW`, `MEDIUM`, `HIGH`. `docs/ERD.md` also lists `CRITICAL` for exceptions, which is not an enum value in the current code.
- **Shipment deletion:** soft delete is available through the API only (admin); there is no delete action in the web UI.
- **Docker / production:** the bundled image runs with `APP_DEBUG=true` and a SQLite database rebuilt on every build — treat it as a demo setup.
- **CDN dependency:** the UI needs internet access in the browser for Tailwind, Leaflet, and Chart.js.

## External Services & Attribution

- **[Leaflet.js](https://leafletjs.com) 1.9.4** — interactive maps
- **[OpenStreetMap](https://www.openstreetmap.org/copyright)** — map tiles © OpenStreetMap contributors
- **[Open-Meteo](https://open-meteo.com)** — ambient weather data
- **[Nominatim](https://nominatim.org)** — geocoding / location search
- **[Chart.js](https://www.chartjs.org)** — dashboard charts
- **[Tailwind CSS](https://tailwindcss.com)** — styling

## Academic Information

- **Course:** Web Programming 2 — Final Project (UAS)
- **Architecture:** Laravel 12 · Service Layer · Blade · REST API (Sanctum)
- **Primary scenario:** Group A — Southeast Asia → Europe, 12-hour delay threshold, customs-hold benchmark

## License

Released under the MIT License, as declared in `composer.json`.