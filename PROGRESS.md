# AirBrawl — Progress Log

## Current Status
- **Active Phase**: Final Android Microphone, Air-Blow DSP & ROAR System Repair (**COMPLETE** — calibrated directly from live Samsung Galaxy M31 `adb logcat`; fixed `_superMeterFullSinceMs` bug, added independent Voice/Shout + Air-Blow ZCR/crest-factor DSP, progressive `leftMicRoar` ROAR meter charging, `950 ms` calibration timeout, removed obstructive fight-screen debug overlay; `131/131` tests passing; clean `63.8 MB` release APK installed on `SM_M315F` with zero runtime errors).
- **Last Updated**: 2026-12-25
- **Active Spec**: [docs/SPEC_V2.md](docs/SPEC_V2.md) (incl. V3 Remediation Addendum) & [AUDIO_EVENT_MAP.md](AUDIO_EVENT_MAP.md)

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

- [x] **Phase 2 (F2) — Fight engine and Solo Ghost mode**
  - Added pure Dart, deterministic, fixed 60 Hz fight engine (NO Flutter, NO `dart:io`, integer ticks, 31-bit Web/VM-safe seeded RNG, complete `InputRecord` log):
    - `airbrawl_flutter/lib/features/engine/core/seeded_rng.dart`
    - `airbrawl_flutter/lib/features/engine/core/engine_models.dart`
    - `airbrawl_flutter/lib/features/engine/core/input_source.dart` (`BufferedInputSource`, `BotInput`, `GhostReplayInput`, `KeyboardInput`)
    - `airbrawl_flutter/lib/features/engine/core/sparring_bot.dart` (deterministic FSM: Easy/Medium/Hard)
    - `airbrawl_flutter/lib/features/engine/core/fight_engine.dart` (windup/active/recovery, stamina fizzle/regen, auto-guard 75% / uppercut 50% pierce, 1.5x counter hit, hit-stop, KO slow-mo, Roar Blast v1 with 0 crowd bonus in Solo)
  - Updated `airbrawl_flutter/lib/core/config/combat_config.dart` with remaining timing/juice/offset constants
  - Added Canvas renderer (`airbrawl_flutter/lib/features/engine/render/arena_painter.dart`): cached gradient shaders, reusable `Paint` instances, pre-allocated 150-particle pool, `reduceEffects` switch, procedural neon fighters (HERO orange / VILLAIN purple), ROAR BLAST v1 beam (white core, cyan glow, additive blend), street-fighter HUD
  - Added Solo screens:
    - `airbrawl_flutter/lib/features/solo/solo_setup_screen.dart` (Sparring Bot Easy/Medium/Hard, Ghost disabled until Phase 3, Quick Match toggle)
    - `airbrawl_flutter/lib/features/solo/solo_fight_screen.dart` (landscape-only, wakelock on, 60 Hz accumulator ticker, `SensorInputService` + `KeyboardInput` + on-screen fallback buttons, haptics)
    - `airbrawl_flutter/lib/features/solo/solo_result_screen.dart` (local match summary, zero server calls)
  - Updated `airbrawl_flutter/lib/core/router/app_router.dart` (`/solo`, `/solo/fight`, `/solo/result`) and `airbrawl_flutter/lib/features/home/home_screen.dart` (Solo LIVE on both mobile & web)
  - Added unit tests (`airbrawl_flutter/test/engine/fight_engine_test.dart`): **23/23 total tests passing**

- [x] **Gate R (Change Request V2: Audio, Visual Overhaul, Controls, Home UI, Rename)**
  - Saved full Change Request V2 to `docs/SPEC_V2.md`; linked from `AGENT_RULES.md` and `PROGRESS.md`
  - **R1 Audio (`audioplayers ^6.8.1`)**:
    - Created `airbrawl_flutter/lib/features/audio/sfx_synth.dart` (pure Dart deterministic 22.05 kHz mono 16-bit WAV synth for all 25 SFX & music loops)
    - Created `airbrawl_flutter/lib/features/audio/audio_service.dart` (asset-first fallback, 6-player SFX pool, music/ambience/charge loops, pitch jitter ±8%, variant rotation, stereo pan, music ducking to 35% during charge/blast/KO, graceful silent fail-safe)
    - Created `airbrawl_flutter/lib/providers/audio_providers.dart` (persisted Master/Music/SFX/Mute settings)
    - Created `ASSETS_NEEDED.md` documenting optional CC0 drop-in filenames
    - Created `airbrawl_flutter/lib/features/splash/splash_screen.dart` (pulsing AIRBRAWL logo + TAP TO START audio unlock)
    - Added Audio unit test `airbrawl_flutter/test/audio/sfx_synth_test.dart`
  - **R2 Visual Overhaul**:
    - Created `airbrawl_flutter/lib/features/engine/render/fighter_skin.dart` (`FighterSkin` interface, `VisualPose`, `FighterArchetype`)
    - Created `airbrawl_flutter/lib/features/engine/render/cartoon_fighter_skin.dart` (Punch-Out style 2-bone IK cartoon boxers **BLAZE** & **VOLTAGE**, 3-tone cel shading, bold outlines, rim lights, facial expressions, mouthguard, sweat droplets, fluttering headband tails, glove cuffs/laces, boots, portraits)
    - Overhauled `airbrawl_flutter/lib/features/engine/render/arena_painter.dart` (cached `ui.Picture` static night-city backdrop, cratered moon, twinkling stars, clouds, flickering windows, made-up neon signs, energy-reactive bobbing crowd, perspective mat, turnbuckle posts, sagging back & front ropes, spotlights, rain, dust, vignette, camera zoom, shockwaves, speed lines, confetti, pro arcade HUD with portrait badges & ring-style timer)
    - Created hidden `/dev/gallery` route (`airbrawl_flutter/lib/features/dev/gallery_screen.dart`)
  - **R3 Home & UI**:
    - Rebuilt `airbrawl_flutter/lib/features/home/home_screen.dart` (platform-aware order, Arena hero on web / Join as Fighter hero on phone, single column mobile / 2-column centered grid on wide screens fitting 1366×768 without scrolling, hidden scrollbars globally in `main.dart`, exact V2 labels, zero internal phase text)
    - Updated `airbrawl_flutter/lib/features/settings/settings_screen.dart` (Audio sliders, mute toggle, warning banner, default ControlScheme)
  - **R4 One Control Scheme at a Time + Rename**:
    - Added `ControlScheme { touch, motion, keyboard }` to `sensor_models.dart`
    - Updated `solo_setup_screen.dart` (PRACTICE setup with prominent TOUCH/MOTION/KEYS switch, `"CALIBRATE NOW"` prompt when uncalibrated, disabled Rival Replay card)
    - Updated `solo_fight_screen.dart` (strictly ONE active control scheme at a time: TOUCH keeps sensors/mic completely off; MOTION hides touch punch/guard clutter; auto-fallback on unavailable sensors; full audio wiring)
    - Updated `solo_result_screen.dart` (PRACTICE RESULT + score tick audio)
    - Renamed `GhostReplayInput` → `RivalReplayInput` and removed remaining UI/code `ghost` references
    - Updated `airbrawl_flutter/lib/core/router/app_router.dart` (`/` Splash, `/home`, `/practice`, `/training-lab`, `/dev/gallery`, fade transitions)

- [x] **Quality Remediation V3 (Quality Gate R2)**
  - **Audio 404 fix**: `AudioService` loads Flutter's `AssetManifest` once at startup and checks exact bundled keys before touching `AssetSource` — zero HTTP 404 spam on Chrome or Android; added `AudioService.resolveBundledAudioPath` regression tests
  - **Riverpod lifecycle fix**: cached `AudioService`, `SensorInputService`, and `HapticsService` in `initState()` across `SoloFightScreen`, `SoloResultScreen`, `HomeScreen`, and `SplashScreen`; zero `ref.read()` calls in `dispose()`, `Timer`, stream listeners, or animation listeners; all timers explicitly cancelled on dispose
  - **Attack audio loop fix**: added generation counters (`_chargeGen`, `_musicGen`, `_resultGen`, `_ambienceGen`), `_chargeActive` guard, tick-level safety stop, and `stopAllFightLoops()` so Roar charge loop can never leak past release, pause, KO, or navigation
  - **Distinct Victory & Defeat themes**: added procedural `victoryTheme` (~3.4 s fanfare + crowd cheer) and `defeatTheme` (~3.0 s dramatic motif + ambience) in `SfxSynth`, played once via dedicated non-looping `_resultPlayer`
  - **Pause overlay**: added arcade `PAUSED` card inside `SoloFightScreen` (`RESUME`, `RESTART MATCH`, `QUIT TO MENU`, `ESC` shortcut)
  - **Character art overhaul (`cartoon_fighter_skin.dart`)**: replaced disconnected capsule lines with continuous tapered cel-shaded limb polygons, rounded deltoid shoulder caps, sculpted boxing gloves (thumb lobe, knuckle dome, taped cuff, laces), sculpted high-top boxing boots grounded flush on `y = 0`, distinct lean **BLAZE** vs bulky powerhouse **VOLTAGE** (lightning chevron, gold belt buckle, mohawk, scar, glowing crimson eye)
  - **UI/UX redesign**: rebuilt `HomeScreen` (full-bleed arena backdrop + live **BLAZE vs VOLTAGE** showcase, 3-tier hierarchy: Primary Arena hero, Secondary duo, compact Utility bar), `SplashScreen` (arena face-off behind glowing logo), and distinct `SoloResultScreen` experiences (gold/cyan victory w/ confetti & victory pose vs crimson/indigo defeat w/ rain & defeat pose)
  - **Docs updated**: created `AUDIO_EVENT_MAP.md`, updated `ASSETS_NEEDED.md`, appended V3 addendum to `docs/SPEC_V2.md`
  - **Tests**: **28/28 unit tests passing** (incl. 4 new `AudioService` regression tests + `victoryTheme`/`defeatTheme` synth checks)

- [x] **Rescue Prompt 1 — Crash Fix, Chibi Mascots, Arcade Design System & Home Redesign**
  - **STEP 0 Critical Crash Fix**: removed the non-uniform `Border` + `borderRadius` in `home_screen.dart` (the root cause of Chrome paint exceptions & empty rectangles); audited whole codebase (0 remaining); added `airbrawl_flutter/test/ui/smoke_test.dart` pumping Home, Practice Setup, Training Lab, and Settings at `360×800`, `1366×768`, and `1920×1080` (**12/12 passing**)
  - **STEPS 1–3 Chibi / Mascot Fighters**: deleted IK rig; replaced `cartoon_fighter_skin.dart` with parameter-based Mario/Pokémon-style mascot boxers (**BLAZE** & **VOLTAGE**): huge rounded bean head (~46% H), big oval eyes w/ 2 highlight dots & tracking pupils, blush cheeks, 7 eye / 5 mouth expressions, pear torso, jointless tapered "rubber arms", big star gloves w/ white cuffs & stitched seams, stub legs & rounded boots, `#1B1030` outline, 2-tone purple-shifted cel shading, auto-blink, taunt pose
  - **STEP 4–5 Arena Polish & Comic FX**: brighter `#140B2E→#2A1458` palette, magenta/cyan spotlights, colourful chibi crowd driven by `crowdEnergy`, `AIRBRAWL CHAMPIONSHIP` banner, painted mat logo, `BRAWL!`/`NOVA`/`ZAP!` signs, front+back ropes, squash-pop comic bursts (`POW!`, `BAM!`, `COUNTER!`, `K.O.!`, `ROAR!`), coin-style round timer, portrait badges w/ chibi faces, crowd-roar meter slot
  - **STEP 6 Design System & Home**: created `airbrawl_flutter/lib/widgets/game_ui.dart` (`GameButton`, `GamePanel`, `GameBadge`, `GameTitle`, `GameRoundIconButton`); updated `app_theme.dart` to Lilita One / Nunito (offline-safe fallbacks, no runtime fetch); rebuilt `home_screen.dart` (desktop: logo + stacked GameButtons left, live mini ring right, round icon top bar, zero scroll/scrollbar; phone: JOIN AS FIGHTER first) and `splash_screen.dart` (bouncing logo + jump-in fighters); exact routes `/arena`, `/fight`, `/crowd`, `/practice`, `/lab`, `/hall`, `/settings`; zero `"COMING SOON"` badges
  - **STEP 7 Optional Sprite Skin**: added `airbrawl_flutter/lib/features/engine/render/sprite_fighter_skin.dart` (manifest-checked PNG fallback per pose, zero 404s)
  - **STEP 8 Dev Gallery & Tests**: updated `/dev/gallery` with Poses + Expressions tabs; updated `ASSETS_NEEDED.md`; total **40/40 tests passing** (28 unit + 12 widget smoke)

- [x] **Rescue Prompt 2 (Gate A1B) — Arena Core, Crowd Roar, Hall of Fame & Serverpod Backend**
  - **Models & Migration (`airbrawl_server`)**:
    - Added enums (`room_state`, `participant_role`, `supported_side`, `match_mode`, `room_message_type`), tables (`player_session`, `room`, `room_participant`, `match_record`), DTOs (`room_snapshot`, `match_draft`, `leaderboard_entry`, `room_message`), and `api_exception` in `airbrawl_server/lib/src/models/`
    - Fixed Serverpod 4.2.0 ORM sort syntax (`orderBy: (t) => t.score.desc()` / `t.createdAt.desc()`) in `leaderboard_endpoint.dart` and `match_endpoint.dart`
    - Ran `serverpod generate` (`✓ Done.`) and `serverpod create-migration --tag arena-core` (`migrations/20261223134629098-arena-core`)
  - **Services & Endpoints (`airbrawl_server`)**:
    - `score_calculator.dart`, `rate_limiter.dart`, `room_hub.dart` (4-char code gen omitting `0/O/1/I/L`, strict role authorization, 100 ms `RoomRoarAggregator`), `auth_guard.dart` (`requirePlayer`, 2 h expired room TTL cleanup)
    - `player_endpoint.dart` (`ping`, `registerPlayer`, `touch`), `room_endpoint.dart` (`createRoom`, `joinRoom`, `getRoom`, `setReady`, `setRoomState`, `leaveRoom`, bidirectional `roomChannel` w/ role auth, 15/s roar limit, disconnect auto-guard), `match_endpoint.dart` (`saveMatch` w/ clamping & server-side score recompute, `getMyMatches`), `leaderboard_endpoint.dart` (`topScores`)
  - **Flutter API, Routing & Screens (`airbrawl_flutter`)**:
    - Added `qr_flutter ^4.1.0`; added `RoarBlastConfig` crowd roar constants (`roarMeterGainPerSecond = 6.0`, `roarSendIntervalMs = 100`, `roarMaxMessagesPerSecond = 15`, `roarSmoothingAlpha = 0.35`, `controllerReconnectSeconds = 15`)
    - Created `core/api/server_config_store.dart` and `providers/backend_providers.dart`
    - Created `features/arena/arena_host_screen.dart` (`/arena`: lobby w/ huge code + QR `/#/join?code=ABCD`, P1/P2 slots, crowd count, auto-start, authoritative 60 Hz engine + audio + hit haptics, `SIMULATE PLAYERS`, dual keyboard `W/A/D S SPACE` & `↑/←/→ ↓ ENTER`, `CROWD POWER!` shout-out, Arena `saveMatch`, results w/ `REMATCH` & `NEW PLAYERS`)
    - Created `features/arena/controller_screen.dart` (`/fight`: portrait controller, code/nickname, calibration shortcut, READY, latency/HP/super/crowd status, `ROAR READY — SCREAM!`, hit haptics, `MOTION` vs `TOUCH PAD` strictly one active, 15 s reconnect)
    - Created `features/crowd/crowd_roar_screen.dart` (`/crowd` & `/#/join?code=ABCD`: nickname, fighter choice, mic rationale, loudness ring, ~10/s roar stream, `CHEER!` fallback)
    - Created `features/leaderboard/hall_of_fame_screen.dart` (`/hall`: real top-10, loading/error/retry/empty `"Be the first in the Hall of Fame!"`)
    - Updated `core/router/app_router.dart`: removed `_ComingSoonScreen`; registered `/arena`, `/fight`, `/crowd`, `/join`, `/practice`, `/lab` (`+ /training-lab` redirect), `/hall` (`+ /leaderboard` redirect), `/settings`
    - Updated `features/settings/settings_screen.dart`: added Advanced → `"Server URL"` override (mobile/desktop) + `"Test connection"` (`client.player.ping()`)
    - Updated `features/solo/solo_result_screen.dart`: non-blocking `saveMatchSummaryToServer` (`MatchMode.solo`)
    - Updated `features/engine/core/fight_engine.dart`: uses `RoarBlastConfig.roarMeterGainPerSecond * CombatConfig.fixedDtSeconds` (removed duplicate manual add in host)
  - **Tests**:
    - `airbrawl_server/test/unit/arena_logic_test.dart` (**6/6 passing**)
    - `airbrawl_flutter/test/ui/arena_smoke_test.dart` (**6/6 passing**)
    - `dart analyze` clean in both `airbrawl_server` and `airbrawl_flutter`; `flutter test` **46/46 passing**

- [x] **Change Request V3 + Addendum V3.1 — Final Visual, Audio & UX Pass**
  - **Assets & Fonts**: registered `assets/fighters/{,blaze/,voltage/}`, `assets/audio/`, `assets/icon/`, plus bundled `LilitaOne` & `Nunito` static font weights in `airbrawl_flutter/pubspec.yaml`
  - **Sprite & Sequence Animation (`V3.1`)**: added `fighter_manifest.dart`, `fighter_animator.dart` (sequence -> single pose -> procedural fallback, exact `impactFrame` hit-tick alignment, squash/stretch, afterimages, hit flash), overhauled `sprite_fighter_skin.dart` (shared preloaded cache, rim glow, ground shadow, head-cropped HUD portraits), wrote `docs/ANIMATION_PIPELINE.md`, upgraded `/dev/gallery` (debug-only, play/pause + frame scrubber)
  - **Home Screen**: rebuilt `home_screen.dart` matching `docs/reference/home_screen_target.png` (3D gold logo + ribbon, 4 chunky glint buttons, gold-bracketed live arena w/ VS emblem & beat-synced flare/flash/jab loop, 5 round top icons incl. `?`, responsive portrait/landscape/desktop)
  - **How To Play & Copy Cleanup**: added `/how-to-play` (`how_to_play_screen.dart`, 6 swipeable illustrated cards, `"Don't show again"`), hid `/dev/gallery` behind `kDebugMode` and Settings Server URL behind `kDebugMode` / 7-tap version footer
  - **Standard Keys**: updated `KeyboardInput` (`P1: W/A/D S SPACE`, `P2: ↑/←/→ ↓ ENTER`, ignores punch auto-repeat) + keycap hints on fight HUDs
  - **Audio**: `AudioService` loads real `bgm_main` (mp3 on web, wav on mobile), `impact_heavy`, `impact_medium`, `punch_hit`; preloads/pre-synthesizes at Splash; priority voices for ROAR release & KO; Android `USAGE_GAME` context + low-latency SFX pool; ±6% pitch jitter; battle BGM 70% ducked to 35%; live `musicPositionSec` & debug `lastPlayLatencyMs`
  - **Microphone**: disabled AGC/EC/NS on Android (`AndroidAudioSource.mic`, `modeNormal`) & web (`getUserMedia` constraints); added pure dBFS mapping in `mic_level_processor.dart`; replaced Blow setup with single **3s Shout Test** in Training Lab
  - **Orientation & Branding**: added `AirBrawlOrientationObserver` (phones landscape except `/fight` portrait); set exact `"AirBrawl"` name in Android, iOS, web `index.html`/`manifest.json`, and Windows
  - **Tests**: added `fighter_animator_test.dart`, `keyboard_input_test.dart`, dBFS test in `mic_level_processor_test.dart`; expanded `smoke_test.dart` to 9 screens × 4 viewports (`360×800`, `800×360`, `1366×768`, `1920×1080`)

- [x] **V6 Correction — Reject Video Animations & Fix Combat Visual Synchronization**
  - Deleted all 22 failed video-extracted subdirectories (`222` PNGs) under `assets/fighters/{blaze,voltage}/`; removed their 22 `pubspec.yaml` entries; restored `assets/fighters/manifest.json` to the clean original `636×498`, anchor `[318, 486]`, `standingHeight: 480`, 9-pose map; preserved all **18 original single-pose PNGs** intact
  - Added pure-Dart `CombatLayout` (`lib/features/engine/core/combat_layout.dart`) shared by `FightEngine`, `ArenaPainter`, `SoloFightScreen`, and `ArenaHostScreen` (all distances measured directly from the original `636×498` sprites)
  - Fixed empty-space punching in `FightEngine`: real world `posX`, windup pull-back + controlled forward lunge into exact striking range (`0.56H`/`0.53H`/`0.47H`), exact `(contactX, contactY)` emitted on `FightEvent`, recoil knockback, anti-overlap clamp (`0.46H`), arena boundary clamp (`±1.05H`), smooth return recovery, symmetric P1/P2
  - Fixed backwards animation bug: added `poseDurationTicks` on `FighterState` and inverted `resolvePoseProgress` so every pose runs **forward** (`0.0 → 1.0`), ensuring `hurt` hit-flash triggers immediately on impact
  - Removed duplicate sprite afterimages (`showAfterimage = false` + deleted ghost draw path in `SpriteFighterSkin`), added attacker-on-top Z-order & subtle ROAR white-flash cap in `ArenaPainter`, aligned ROAR beam height to `beamContactHeight`
  - Updated `docs/ANIMATION_PIPELINE.md`, `fight_engine_test.dart`, and `fighter_animator_test.dart`; verified with before/after rendered combat screenshots

- [x] **V7 — Full-Viewport Background & Victory Screen Centering Fix**
  - Fixed root cause in `solo_result_screen.dart`: `Stack` used default `fit: StackFit.loose` around `SingleChildScrollView`, shrinking the background painter to content height and exposing the purple `Scaffold` background below the card
  - Applied `Stack(fit: StackFit.expand)` + matching `Scaffold.backgroundColor` + `LayoutBuilder` -> `SingleChildScrollView` -> `ConstrainedBox(minHeight: constraints.maxHeight)` -> `Center` + compact mobile-landscape mode (`height < 520`) in `solo_result_screen.dart`
  - Added `fit: StackFit.expand` defense on `home_screen.dart`, `splash_screen.dart`, `solo_fight_screen.dart`, and `arena_host_screen.dart` (plus full-viewport gradient wrapper on Arena Host `_buildResults()`)
  - Added `SoloResultVictory` full-viewport `Stack` size assertion across all 4 viewports in `test/ui/smoke_test.dart`; verified with before/after screenshots at `1920×1080`, `1366×768`, `1280×720`, and `844×390`

- [x] **V7 HD — 14-Pose HD Character Integration, Per-Pose Anchors & Audio Sync**
  - Audited all **28 HD RGBA PNGs** (`14` Blaze + `14` Voltage, `636×498`) on checkerboard contact sheets; measured exact per-pose planted-foot anchors (`blaze/ko` `footY=389`, `voltage/guard` `footY=452`, `voltage/jab` `anchorX=372`, etc.) so zero poses float or slide
  - Regenerated `assets/fighters/manifest.json` (`standingHeight: 460`, `characters.<char>.poses.<pose>.anchor`) via scratch audit script
  - Extended `fighter_manifest.dart` (`poseAnchors` + `poseAnchorFor`), `fighter_skin.dart` (`VisualPose.cross`, 1-2 `jab`/`cross` alternation, `run` on forward lunge), `cartoon_fighter_skin.dart` (`case VisualPose.cross`), `fighter_animator.dart` (asymmetric `3.8s` `idle`/`idle2` alternation, `charge.png`, `roar.png`, `hook.png`, `taunt.png`, `cross.png`, zero duplicate afterimages), and `sprite_fighter_skin.dart` (applies `poseAnchorFor` uniformly)
  - Retuned `combat_config.dart` strike distances & beam contact height (`0.64 H`) to match exact HD pose reaches
  - Audited all 6 source MP4s (`soun=True`, `mp4a=True`); documented honestly that `ffmpeg` / Python AAC decoders are not installed locally so MP4 audio extraction was NOT performed (no unauthorized installs)
  - Added deterministic `AudioService.sfxForPunchHit(kind, damage)` and brought `arena_host_screen.dart` up to full audio parity with Practice (`playWhoosh`, `startRoarChargeLoop`, `stopRoarChargeLoop`, `impactRumble`, `crowdOoh`)
  - Updated `docs/ANIMATION_PIPELINE.md`, `fighter_animator_test.dart`, and `audio_service_test.dart` (`120/120` tests passing)

- [x] **V7 Cache & Web Audio Reload Fix**
  - Fixed Web reload silence: `main.dart` now eagerly loads `audioSettingsProvider` on every route and wraps the router in a translucent `Listener` calling `AudioService.unlockFromUserGesture()` on first valid tap; `playMusic` caches `_pendingMusic` before unlock; Home displays compact `TAP FOR SOUND` chip on Web until first interaction (disappears immediately via `unlockedNotifier`)
  - Fixed stale-asset / fallback bugs: `sprite_fighter_skin.dart` simplified to V7 28-PNG single-pose loading with `decodeRevision` redraw notifier, fixed `idle.png` fallback anchor leak (never applies another pose's anchor onto `idle.png`), and updated `paintPortrait` crop to `636×498` HD head region (`0.24, 0.04, 0.52, 0.48`)
  - Added production-safe `v7-hd-20261225` Cache Storage / Service Worker one-time invalidation script + `no-cache, must-revalidate` HTML shell headers in `web/index.html`; hid cluttered wall banner inside Home showcase card (`ArenaBackdropCache.getStaticBackdrop(showBanner: false)`)
  - Flagged stale template build at `airbrawl_server/web/app/` (contains no `fighters/`, `audio/`, or `fonts/`)
  - Rebuilt clean `build/web` (`28/28` HD PNG SHA-256 match, `0` mismatches); `121/121` tests passing; verified fresh headless Chrome screenshots

- [x] **V7 Stable Idle Fix — Remove `idle2` & Lock Scale/Anchor**
  - Removed all active `idle2` references from `assets/fighters/manifest.json`, `fighter_animator.dart`, `fighter_animator_test.dart`, and `docs/ANIMATION_PIPELINE.md` (`26` HD PNGs: `13` Blaze + `13` Voltage)
  - Updated `FighterAnimator` idle transform to keep constant `scaleX = 1.0`, `scaleY = 1.0`, `offsetX = 0.0`, `rotationRad = 0.0` with a subtle smooth vertical breathing bob (`0 .. -2.0 px` at `1.1 Hz`)
  - Bumped asset cache version to `v7-hd-stable-idle-20261225` so returning browsers automatically pick up the updated manifest

- [x] **V8 Permanent Web Audio Reload & Playback Fix**
  - Fixed all 6 root causes of post-reload silence on Flutter Web:
    1. Eager `AudioService.ensureInitialized()` at boot (guarded by `_initFuture` so no duplicate players) so the first pointer **or keyboard** gesture triggers `player.play()` immediately within Chrome's transient activation window
    2. Added `audioBlockedNotifier` + `_markPlaybackBlocked()` rollback when `play()` rejects so blocked autoplay stays retryable instead of permanently marking `_unlocked = true`
    3. Fixed `playMusic()` to check real `PlayerState` (`playing` = no restart, `paused` = `resume()`, `stopped`/`completed` = fresh `play()`) plus `_startingMusic` concurrent-start guard
    4. Fixed `SharedPreferences` race & mute→unmute gap (`markSettingsLoaded`, `updateSettings` awaits `future` before falling back, unmuting restores `_desiredMusic`)
    5. Added single-source-of-truth route listener (`appRouter.routerDelegate` → `AudioService.setCurrentRoute()` + `desiredMusicForRoute()`) and restored `menuMusic` in `ArenaHostScreen` (`initState`, `dispose`, and `NEW PLAYERS`)
    6. Upgraded Home's static `TAP FOR SOUND` pill to a clickable **`ENABLE AUDIO`** / **`RETRY AUDIO`** button driven by both `unlockedNotifier` and `audioBlockedNotifier`
  - Added `kDebugMode`-only `[AirBrawlAudio]` diagnostic logs (route, desired/current track, unlocked/blocked state, player state, prefsLoaded, muted, volumes, visibility)
  - Bumped `web/index.html` cache-invalidation version to `v8-web-audio-reload-20261225`
  - Added 5 V8 regression tests in `test/audio/audio_service_test.dart` (`127/127` passing); `flutter analyze lib test` → `No issues found!`; clean `flutter build web --release --base-href /` verified in headless Chrome (`33` HTTP requests, `0` 4xx/5xx, `0` console audio/error messages)

- [x] **Android Microphone Input & ROAR Detection Fix**
  - Proved exact root causes via code trace + live `dumpsys audio` on Samsung Galaxy M31 (`SM_M315F`):
    1. `SoloFightScreen._activateMotionSensors()` never called `checkMicPermission()`, `requestMicPermission()`, or `startMic()` (confirmed in `dumpsys audio`: zero `rec start` events during the user's `16:55–16:56` Practice match!)
    2. `SoloFightScreen` never pushed `FighterAction.superStart()` or `superRelease()` from mic input in Motion mode — `ROAR` button is hidden in Motion mode, so voice/blow could never start charging
    3. `MobileMicLevelService` used `record`'s default `audioInterruption: AudioInterruptionMode.pause`, causing `record_android 2.3.0`'s `AudioSessionManager` to request Android AudioFocus and fight with `audioplayers` (`gainTransientMayDuck`); also swallowed all errors silently and kept `echoCancel: false`
    4. `ControllerScreen._enableMotion()` also never started the mic
    5. `MicLevelProcessor` used fixed high linear thresholds (`0.03` gate / `0.32` range) with no auto-calibration, playback-bleed rejection, or debounced ROAR trigger
  - Fixed cleanly:
    - `MobileMicLevelService`: `audioInterruption: AudioInterruptionMode.none`, `echoCancel: true` (with automatic `echoCancel: false` fallback), tracked `sampleCount` & `lastError`, `kDebugMode` `[AirBrawlMic]` logging
    - `MicLevelProcessor` + `RoarMicTrigger` + `SensorConfig`: adaptive dBFS floor (`30th`-percentile 800 ms startup auto-calibration), voice/blow margins (`9.0 dB` / `7.5 dB`), playback-bleed extra margin (`+4.5 dB`), debounced `start` (`140 ms` hold) & `release` (`650 ms` quiet)
    - `SensorInputService`: `MicDiagnostics` snapshot, deduplicated `requestMicPermission()`, `setPlaybackLoud(bool)`, `startMic(autoCalibrate: true)`
    - `SoloFightScreen`: rationale dialog + single permission prompt, auto-start/stop mic + `WidgetsBindingObserver` lifecycle handling, live `SHOUT OR BLOW FOR ROAR!` cue, debug-only (`kDebugMode`) mic diagnostics overlay (stripped from release APK)
    - `ControllerScreen`: starts/stops mic alongside Motion when permission is already granted
  - Verified: `flutter analyze --no-pub lib test` → `No issues found!`, `flutter test --no-pub` → `131/131 passed`, `flutter build apk --release --no-pub` → `63.8 MB` installed cleanly onto `SM_M315F` (`lastUpdateTime=2026-12-25 17:19:06`, zero `AndroidRuntime`/`flutter:E` errors on launch)
  - **Follow-up (false auto-trigger fix on real `SM_M315F`)**: `dumpsys audio` confirmed the mic stream stayed open during matches, so speaker bleed (BGM + SFX) + phone movement triggered the old `+9 dB` / `140 ms` gate automatically and `FightEngine` auto-unleashed after 3 s. Replaced with a strict dual-gate detector: rolling 65th-percentile BGM/room floor (`~90` samples, fast-up/slow-down), absolute linear RMS floor (`0.18` shout / `0.12` blow), `+15 dB` / `+12 dB` margin, `320 ms` sustained hold, `1200 ms` post-full arming delay, `700 ms` release quiet window, plus interactive **HOLD OR SHOUT LOUD FOR ROAR!** pill in Motion mode. Tightened `ControllerScreen` mic release check with the same dual gate. Rebuilt & installed release APK (`Success`), `131/131` tests passing, `No issues found!`.
  - **Final Calibration from Live Galaxy M31 `adb logcat` (`[AirBrawlMic]`)**:
    - Measured real `SM_M315F` PCM16 values: quiet room `0.001–0.008` (`-60..-42 dBFS`), speaker BGM/SFX `0.01–0.07`, deliberate shout/blow `0.10–0.37` (`-20..-8.6 dBFS`). Confirmed `ROAR START` fired at `17:43:13` (`rms=0.3570`) and `17:43:45` (`rms=0.2810`), while `17:43:11` (`rms=0.3464`) was wrongly blocked by `arm=false` because `_superReadySinceMs` tracked `isSuperReady` (flickers false during punches/hurt).
    - Removed obstructive `_buildDebugMicOverlay()` completely from `SoloFightScreen` (0 matches in release code) and removed the manual hold button from Motion mode.
    - Added single-pass PCM16 `MicFrameFeatures` (`rms`, `zcr`, `crestFactor`, `peak`) with **two independent detection channels** in `MicLevelProcessor.processFrameFeatures`: Voice/Shout (`rms >= 0.095`, `+10.5 dB`, `crest <= 5.2`) and Air-Blow (`rms >= 0.055`, `+8.5 dB`, `zcr >= 0.14`, `crest <= 5.2`).
    - Added progressive ROAR meter charging via optional `FightEngine.step(leftMicRoar: ...)` (`38%/s` at full intensity), `950 ms` hard calibration safety timeout (`CALIBRATING MIC...` → brief `MIC READY` → clean hidden state), and `superMeter`-based `500 ms` arming check.
    - Verified: `dart analyze lib test` → `No issues found!`, `flutter test --no-pub` → `131/131 passed`, `flutter build apk --release --no-pub` → `63.8 MB` installed cleanly on `SM_M315F` (`lastUpdateTime=2026-12-25 18:00:09`, `0` runtime errors).

## Next Up (Final Release)
- [ ] Approve & run `dart run flutter_launcher_icons` for app icons (`assets/icon/app_icon.png` & `app_icon_fg.png`)
- [ ] Rebuild & test Android APK + Chrome on real device (verify audio latency, mic while playing SFX, orientation lock, two-phone Arena battle)
- [ ] Deploy to Serverpod Cloud (**Publish to Cloud** in Serverpod App Studio or CLI)

## Key Architectural Decisions
1. **Package name quirk**: `airbrawl_flutter/pubspec.yaml` defines `name: airbrawl`, so Flutter internal imports use `package:airbrawl/...`.
2. **Backend folder layout**: Use `airbrawl_server/lib/src/models/` and `airbrawl_server/lib/src/endpoints/` in Phase 3 (leaving template `greetings/` and `auth/` untouched until Phase 3).
3. **Real-time streaming approach**: Serverpod 4.2.0 bidirectional streaming method `roomChannel` backed by `session.messages` (`MessageScope.local`) + PostgreSQL `getRoom`.
4. **URL strategy on web**: `go_router ^17.3.0` (resolved `17.5.0`) default hash URL strategy (`/#/join?code=ABCD`).
5. **Mic level abstraction**: Conditional export (`mic_level_service_mobile.dart` via `record` PCM16 stream RMS in memory vs `mic_level_service_web.dart` via `package:web` `AnalyserNode`). Zero audio recordings stored or uploaded.
6. **Dart 3.12 compatibility**: Stayed on Dart 3.12 syntax across all files (`airbrawl_server/Dockerfile` uses `dart:3.12.2`). Used `// ignore: deprecated_member_use` on `package:flutter/material.dart` imports matching the template `main.dart` convention for Serverpod compatibility.
7. **Offline-first boot**: Phases 1–2 boot with zero server calls; `serverpodClientProvider` initializes `client.dart` lazily in Phase 3+.
