# AirBrawl — Progress Log

## Current Status
- **Active Phase**: Phase 1 (F1 Sensor controller and calibration) — COMPLETE, awaiting `next` to begin Phase 2.
- **Last Updated**: 2026-12-22

## Completed
- [x] **Phase 0 — Repo inspection & plan**
  - Read official hackathon guide: `docs/LightHouse_x_Serverpod_Build_Guide (6).pdf`
  - Inspected workspace structure, package names, Serverpod config, Flutter web build pipeline, `AppConfigRoute`, `client.dart`, `AndroidManifest.xml`, `Dockerfile`, `.gitignore`
  - Checked installed CLI versions: Serverpod `4.2.0`, Flutter `3.50.3`, Dart `3.14.3`
  - Verified Serverpod runner status (`Not running`) and noted `serverpod` / `dart` MCP servers are not attached in this session
  - Verified `airbrawl_server/config/passwords.yaml` is git-ignored
  - Created `AGENT_RULES.md` and `PROGRESS.md`

- [x] **Phase 1 (F1) — Sensor controller and calibration**
  - Verified `airbrawl_flutter/android/` exists; added `RECORD_AUDIO` and `VIBRATE` permissions to `airbrawl_flutter/android/app/src/main/AndroidManifest.xml`
  - Added approved packages to `airbrawl_flutter/pubspec.yaml` (`flutter_riverpod ^3.0.0`, `go_router ^17.3.0`, `sensors_plus ^7.1.1`, `record ^7.2.0`, `permission_handler ^13.1.0`, `vibration ^3.3.0`, `wakelock_plus ^1.4.2`, `shared_preferences ^2.5.3`, `web ^1.1.2`) and ran `flutter pub get`
  - Kept template Serverpod auth wiring (`client.dart`, `sign_in_screen.dart`) and `greetings/` untouched; app boots strictly offline with zero blocking server calls
  - Created tunable configs:
    - `airbrawl_flutter/lib/core/config/sensor_config.dart`
    - `airbrawl_flutter/lib/core/config/combat_config.dart`
    - `airbrawl_flutter/lib/core/config/roar_blast_config.dart`
    - `airbrawl_flutter/lib/core/config/demo_config.dart`
  - Created core theme, router, platform helpers & lazy API provider:
    - `airbrawl_flutter/lib/core/theme/app_theme.dart`
    - `airbrawl_flutter/lib/core/router/app_router.dart` (hash URL strategy on web)
    - `airbrawl_flutter/lib/core/platform/haptics_service.dart`
    - `airbrawl_flutter/lib/core/platform/wakelock_service.dart`
    - `airbrawl_flutter/lib/core/api_client_provider.dart`
  - Created sensor & microphone layer:
    - `airbrawl_flutter/lib/features/sensors/sensor_models.dart`
    - `airbrawl_flutter/lib/features/sensors/sensor_processor.dart` (pure Dart)
    - `airbrawl_flutter/lib/features/sensors/mic_level_processor.dart` (pure Dart)
    - `airbrawl_flutter/lib/features/sensors/mic_level_interface.dart`
    - `airbrawl_flutter/lib/features/sensors/mic_level_service.dart` (conditional export)
    - `airbrawl_flutter/lib/features/sensors/mic_level_service_mobile.dart` (`record` PCM16 RMS in memory, zero audio saved)
    - `airbrawl_flutter/lib/features/sensors/mic_level_service_web.dart` (`package:web` `AnalyserNode` RMS)
    - `airbrawl_flutter/lib/features/sensors/calibration_store.dart` (`shared_preferences`)
    - `airbrawl_flutter/lib/features/sensors/sensor_input_service.dart`
    - `airbrawl_flutter/lib/features/sensors/permission_rationale_dialog.dart`
    - `airbrawl_flutter/lib/features/sensors/sensor_debug_overlay.dart`
    - `airbrawl_flutter/lib/features/sensors/calibration_screen.dart`
  - Created Riverpod providers & screens:
    - `airbrawl_flutter/lib/providers/sensor_providers.dart`
    - `airbrawl_flutter/lib/features/home/home_screen.dart` (platform-aware, includes **Sensor Lab** + long-press title debug overlay)
    - `airbrawl_flutter/lib/features/settings/settings_screen.dart`
    - Updated `airbrawl_flutter/lib/main.dart`
  - Added unit tests (15/15 passing):
    - `airbrawl_flutter/test/sensors/sensor_processor_test.dart`
    - `airbrawl_flutter/test/sensors/mic_level_processor_test.dart`
    - `airbrawl_flutter/test/sensors/calibration_data_test.dart`

## Next Up
- [ ] **Phase 2 (F2)** — Pure Dart 60 Hz deterministic fight engine, input recording, Sparring Bot, Ghost replay, Canvas neon renderer, HUD, Roar Blast v1, Solo screen, unit tests
- [ ] **Phase 3 (F3)** — Serverpod `.spy.yaml` models, endpoints with auth & rate limits, migration, Riverpod repositories/providers, Results, Leaderboard, Ghost picker, offline retry queue, first Serverpod Cloud deploy
- [ ] **Phase 4A (F4a)** — Arena rooms, bidirectional `roomChannel` stream, Web Host display, phone Controller, remote input source, hit haptics back to controllers, match save
- [ ] **Phase 4B (F4b)** — Crowd Roar spectator web page, web `AnalyserNode` mic level, server 100 ms roar aggregation, crowd roar meter, Roar Blast crowd bonus
- [ ] **Phase 5** — Visual polish (parallax, particles, hit-stop, KO slow-mo, Roar Blast beam quality, transitions), `DemoConfig.quickMatch`, "Simulate players" button, reduce-effects, perf pass
- [ ] **Phase 6** — Security/UX review, `TEST_CHECKLIST.md`, `DEMO_SCRIPT.md`, `README.md`, final Serverpod Cloud deploy

## Key Architectural Decisions
1. **Package name quirk**: `airbrawl_flutter/pubspec.yaml` defines `name: airbrawl`, so Flutter internal imports use `package:airbrawl/...`.
2. **Backend folder layout**: Use `airbrawl_server/lib/src/models/` and `airbrawl_server/lib/src/endpoints/` in Phase 3 (leaving template `greetings/` and `auth/` untouched until Phase 3).
3. **Real-time streaming approach**: Serverpod 4.2.0 bidirectional streaming method `roomChannel` backed by `session.messages` (`MessageScope.local`) + PostgreSQL `getRoom`.
4. **URL strategy on web**: `go_router ^17.3.0` (resolved `17.5.0`) default hash URL strategy (`/#/join?code=ABCD`).
5. **Mic level abstraction**: Conditional export (`mic_level_service_mobile.dart` via `record` PCM16 stream RMS in memory vs `mic_level_service_web.dart` via `package:web` `AnalyserNode`). Zero audio recordings stored or uploaded.
6. **Dart 3.12 compatibility**: Stayed on Dart 3.12 syntax across all files (`airbrawl_server/Dockerfile` uses `dart:3.12.2`). Used `// ignore: deprecated_member_use` on `package:flutter/material.dart` imports matching the template `main.dart` convention for Serverpod compatibility.
7. **Offline-first boot**: Phases 1–2 boot with zero server calls; `serverpodClientProvider` initializes `client.dart` lazily in Phase 3+.
