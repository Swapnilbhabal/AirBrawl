# AirBrawl — Agent Rules

Source of truth for every phase of building **AirBrawl** (LightHouse × Serverpod Hackathon, Challenge 02: "Superpowers in Your Pocket"). Re-read this file, `PROGRESS.md`, and **[docs/SPEC_V2.md](docs/SPEC_V2.md)** (active Change Request V2 — supersedes earlier priorities where conflicting) at the start of every phase/gate.

## 1. Environment & Non-Negotiable Constraints
- Project was created with **Serverpod App Studio**. Do **NOT** create a new project (`serverpod create`).
- Do **NOT** install or upgrade Flutter, Dart, the Serverpod CLI, or any SDK. If something is missing or mismatched, report it to the user instead of installing/upgrading.
- Keep the app inside **Serverpod App Studio**. Do **NOT** run `flutter run`, `serverpod start`, or launch Flutter on other devices unless the user explicitly asks.
- Do **NOT** run `serverpod cloud` / `scloud` commands unless explicitly approved by the user — the user may publish from Serverpod App Studio or approve deployment steps.
- Do **NOT** run `git` commands; the user handles all commits.
- Stack: **Flutter + Riverpod + Serverpod 4.2.0 + PostgreSQL** (embedded locally, managed on Serverpod Cloud). Never set up a second database.

## 2. Actual Repository Structure (Three-Package Workspace)
Workspace root: `e:\hack\airbrawl` (`pubspec.yaml` Dart workspace).

| Folder | Dart Package Name | Purpose |
|---|---|---|
| `airbrawl_server/` | `airbrawl_server` | Endpoints, `.spy.yaml` models, database, auth rules, migrations, web server |
| `airbrawl_client/` | `airbrawl_client` | Generated type-safe RPC client (`lib/src/protocol/` — **NEVER hand-edit**) |
| `airbrawl_flutter/` | `airbrawl` *(note: not `airbrawl_flutter`!)* | Flutter UI, Riverpod state, game engine, sensor layer, web & mobile targets |

- Request flow: **Flutter app → generated client → server endpoint → database**.
- Serverpod 4.2.0 scans all `*.spy.yaml` and `*endpoint.dart` files under `airbrawl_server/lib/src/`. We can group new backend code under `lib/src/models/` and `lib/src/endpoints/` (or feature folders) consistently.
- **NEVER hand-edit generated files**: `airbrawl_server/lib/src/generated/**` and `airbrawl_client/lib/src/protocol/**`.
- Keep Dart syntax compatible with **Dart `^3.12.2`** (`airbrawl_server/Dockerfile` builds with `dart:3.12.2`).

## 3. Feature Build Order & Code Generation
Build every backend-backed feature strictly in this order:
1. `.spy.yaml` model
2. Endpoint **with server-side authorization**, validation, clamping, and rate limiting
3. Database migration (`create_migration` & `apply_migrations` via MCP when running, or `serverpod generate` + `serverpod create-migration` only when MCP is unavailable)
4. Regenerated client
5. Riverpod provider with **loading / success / error** states
6. Flutter screen with **loading / empty / error / permission-denied** states

After changes (in order):
1. `dart analyze`
2. `dart format`
3. Migrations (if schema changed)
4. `hot_restart` (when MCP/runner is active)
5. `dart test` / `flutter test`
6. Check server & Flutter logs for issues

## 4. Security, Privacy & Permissions
- **NO secrets, API keys, or tokens** in code, prompts, or Git. This app requires **no third-party API keys**.
- `airbrawl_server/config/passwords.yaml` is git-ignored in `airbrawl_server/.gitignore` — never read it into code/prompts or commit it.
- Server-side identity is anonymous (`registerPlayer(nickname)` → random token). Every other endpoint validates the token (`requirePlayer`), checks room role on room endpoints, clamps/validates all numeric inputs (reject `NaN`, negatives, oversize), and applies in-memory rate limits.
- **Never trust a client-computed score.** Recompute scores on the server.
- Request **only** needed permissions: microphone (`RECORD_AUDIO`) and vibration (`VIBRATE`). No camera, no location, no contacts, no storage permissions.
- Always show a clear **on-screen rationale BEFORE** every system permission prompt. If denied, offer a button to open system settings plus an on-screen fallback.
- Data minimization: **no raw sensor streams, no audio recordings, no location** leave the phone. Only numeric levels and discrete events are sent.

## 5. Architecture & MVP Scope
- **4 MVP features only** (demo-able in 3 minutes):
  - **F1** Sensor controller & calibration
  - **F2** Fight engine & Solo Ghost mode
  - **F3** Persistence (players, matches, ghosts, leaderboard)
  - **F4** Arena & Crowd Roar
- **Pure Dart game engine** (`airbrawl_flutter/lib/features/engine/core/`): NO Flutter imports, NO `dart:io` imports. Fixed 60 Hz accumulator tick, deterministic (seeded RNG, integer ticks), serializable state, `InputRecord` log.
- All tunable constants live in `airbrawl_flutter/lib/core/config/` (`SensorConfig`, `CombatConfig`, `RoarBlastConfig`, `DemoConfig`).
- Original art only (procedural Canvas neon night-city ring & fighters; no sprite files, no copyrighted assets, no audio packages in MVP).
- Real Android phone is required for authentic sensor testing. Every mobile-only API must be guarded with `kIsWeb` or conditional imports so the **Flutter web build compiles cleanly**.

## 6. Phase Discipline
- Work strictly **one phase at a time**.
- After each phase: stop, list every changed file, give exact run/test instructions (commands + what to verify on a real phone), update `PROGRESS.md`, and **WAIT** for the user to say `next`.
