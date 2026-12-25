# AirBrawl — Audio Event Map (V3)

All audio runs through `AudioService` (`airbrawl_flutter/lib/features/audio/audio_service.dart`). Missing optional files in `assets/audio/` are checked against Flutter's `AssetManifest` **once** at startup and fall back silently to `SfxSynth` (zero HTTP 404 spam).

| Event / Action | `SfxId` | Type | Owner | Trigger | Stop / Cleanup Condition | Ducking / Pan / Notes |
|---|---|---|---|---|---|---|
| App startup (user tap) | `startupSting` | One-shot | SplashScreen | Tap `"TAP TO START"` | Auto-ends (~0.85 s) | Unlocks Web Audio first |
| Menu / Home music | `menuMusic` | Loop | Home / Menus | After splash tap; entering Home | Stopped on Fight start or mute | Full music volume |
| Menu button click | `uiClick` | One-shot | Buttons / Nav | Secondary taps, tab switches | Auto-ends (~0.05 s) | ±8% pitch jitter |
| Confirm / Start / Ready | `uiConfirm` | One-shot | Setup / Result | `"FIGHT!"`, `"Save Name"`, `"Rematch"` | Auto-ends (~0.14 s) | Clean pitch |
| Fight countdown (3-2-1) | `countdownBeep` | One-shot | Fight Screen | `MatchPhase.intro` ticks (3, 2, 1) | Auto-ends (~0.18 s) | Deduped per step int |
| Fight start bell + horn | `fightBellHorn` | One-shot | Fight Screen | Transition to `"FIGHT!"` | Auto-ends (~0.95 s) | Deduped via `_playedBell` |
| Battle music | `battleMusic` | Loop | Fight Screen | `SoloFightScreen.initState` | Stopped on Pause-Quit, Match End, or Dispose | Ducked to 35% on Roar/KO |
| Crowd ambience | `crowdAmbience` | Loop | Fight Screen | `SoloFightScreen.initState` | Stopped on Match End or Dispose | Quiet bed (22% SFX vol) |
| Punch whoosh | `whoosh1/2/3` | One-shot | Fight Screen | Pose enters `punchActive` | Auto-ends (~0.12 s) | Rotated variant, panned ±0.45 |
| Light hit | `hitLight` | One-shot | Fight Screen | `FightEventType.hit` (`< 8 dmg`) | Auto-ends (~0.11 s) | Panned ±0.35, ±8% jitter |
| Medium hit | `hitMedium` | One-shot | Fight Screen | `FightEventType.hit` (`8–11.9 dmg`) | Auto-ends (~0.17 s) | Panned ±0.35, ±8% jitter |
| Heavy hit | `hitHeavy` | One-shot | Fight Screen | `FightEventType.hit` (`>= 12 dmg`) | Auto-ends (~0.28 s) | Panned ±0.35, sub bass |
| Heavy hit crowd reaction | `crowdOoh` | One-shot | Fight Screen | Heavy hit / counter / Roar impact | Auto-ends (~0.55 s) | Layered behind impact |
| Guard block | `guardBlock` | One-shot | Fight Screen | `FightEventType.blocked` | Auto-ends (~0.11 s) | Tonal clack, panned ±0.35 |
| Counter hit | `counterSting` | One-shot | Fight Screen | `FightEventType.counterHit` | Auto-ends (~0.28 s) | Sharp metallic sting |
| Player / Opponent damage | `hitLight/Medium/Heavy` | One-shot | Fight Screen | Same discrete `FightEvent` | Auto-ends | Panned left for player hit, right for opp |
| Roar charge | `roarChargeLoop` | Loop | Fight Screen | `FightEventType.superStart` | **Immediate stop** on `superRelease`, Pause, Round End, Match End, or Dispose (generation-guarded) | Ducks music to 35%; playback rate `0.8 → 1.95` tracks live charge level |
| Roar release | `roarRelease` | One-shot | Fight Screen | `FightEventType.superRelease` | Auto-ends (~0.85 s) | Keeps music ducked until impact ends |
| Roar impact | `impactRumble` | One-shot | Fight Screen | `FightEventType.superImpact` | Auto-ends (~0.55 s) | Restores music ducking after timer (cancelled on dispose) |
| KO boom + crowd swell | `koBoom` | One-shot | Fight Screen | `FightEventType.roundEnd` | Auto-ends (~1.25 s) | Ducks music to 35%, deduped per round |
| Round victory jingle | `roundWin` | One-shot | Fight Screen | `roundEnd` (non-final round, left won) | Auto-ends | Skipped on final round (result theme takes over) |
| Match victory theme | `victoryTheme` | One-shot | Result Screen | `SoloResultScreen.initState` when `won == true` | Stopped immediately on Rematch/Home/Dispose | Never loops; never restarts on rebuild |
| Match defeat theme | `defeatTheme` | One-shot | Result Screen | `SoloResultScreen.initState` when `won == false` | Stopped immediately on Retry/Home/Dispose | Never loops; never overlaps battle music |
| Score count-up tick | `scoreTick` | One-shot | Result Screen | Animated counter bucket advance | Stops when animation ends or screen disposes | Subtle 40% scale |
| Rematch / Retry | `uiConfirm` | One-shot | Result Screen | Tap Rematch / Retry | Stops result theme first | Smooth handoff |
| Navigation / Back | `uiClick` | One-shot | Global | Back / Home / Pause buttons | Stops screen-specific loops | Clean transition |

## Ownership & Safety Rules
1. **No audio is ever triggered inside `CustomPainter.paint()` or widget `build()`.**
2. Every fight event is processed strictly once inside the fixed 60 Hz tick handler.
3. `AudioService` uses a **generation counter** (`_chargeGeneration`, `_resultGeneration`, `_musicGeneration`) so delayed async loads can never start a sound after its stop method has been called.
4. Widgets cache `AudioService` in `initState()` and **never** call `ref.read()` inside `dispose()`, `Timer`, stream listeners, or animation listeners.
5. In Arena (Phase A): **only the Host display plays fight audio**; controller phones only vibrate (+ tiny click); spectator pages stay silent.
