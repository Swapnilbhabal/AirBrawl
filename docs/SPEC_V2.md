CHANGE REQUEST V2 - READ ALL OF IT BEFORE TOUCHING CODE

FIRST ACTION: save this entire message as docs/SPEC_V2.md, add a pointer to it in AGENT_RULES.md and PROGRESS.md, then execute it. All earlier rules still apply (App Studio project already running, no installs or upgrades, no hand-editing generated code, no secrets, no git commands, ask before flutter run / flutter build). You MAY run dart format, dart analyze, flutter analyze, flutter test and flutter pub get without asking. Where this message conflicts with earlier priorities, THIS message wins. Do not rewrite the working sensor layer or the engine rules; keep all existing tests passing.

SITUATION
Phases 0-2 are built. Testing on a real phone and in Chrome found serious problems. The deadline is TOMORROW, so scope is cut hard (section 9). Fix the problems below, then build the Arena (the real product), then deploy to Serverpod Cloud.

PROBLEMS REPORTED (each one is an acceptance criterion)
1. There is NO sound: no punches, hits, blocks, super move, KO, menu or start sound. The user cannot even tell the game started.
2. The fighters look like crude stick figures with no detail, and the background is flat and boring. It must look like a real game.
3. "Ghost" is a bad name. Also, a scrollbar is visible in the middle of the Home screen on web instead of at the window edge.
4. Solo mode must NOT be the main feature. The main product is laptop screen + phones as controllers + audience (Arena). Solo is only for bored or alone players.
5. In solo, touch buttons AND sensors are active together and make a mess. Only ONE control scheme may be active at a time.

======================================================================
1. PRIORITIES AND NAMING
======================================================================
- PRIMARY: ARENA. A laptop browser is the big-screen display. Two phones are motion controllers. The audience joins on the web and shouts (Crowd Roar). Everything else supports this.
- SECONDARY: PRACTICE MODE (was "Solo Ghost Fight"): one phone (or keyboard) vs the Sparring Bot.
- STRETCH, only after Gate B and only if time remains: RIVAL REPLAYS (was "ghost"): fight a recorded real player. Rename everywhere in UI, code and docs: ghost -> rival, Ghost -> RivalReplay, GhostEndpoint -> RivalEndpoint. Do NOT build the server side for it before the stretch gate.
- Home menu names: "ARENA - BIG SCREEN BATTLE" (host), "JOIN AS FIGHTER" (phone controller), "JOIN AS CROWD" (spectator), "PRACTICE", "TRAINING LAB" (was Sensor Lab), "HALL OF FAME" (leaderboard), "SETTINGS". Never show internal words like "PHASE 4A" to users. Use a "COMING SOON" chip only for unavailable features.

======================================================================
2. WORKSTREAM A: AUDIO, CONTROLS, HOME UI  (R1, R3, R4)
======================================================================
R1 AUDIO (must-have)
- Create features/audio/ with AudioService, an SfxId enum, and SfxSynth (pure Dart). No downloaded files are required. SfxSynth generates mono 16-bit WAV bytes procedurally (22.05 kHz is fine), deterministic, cached in memory, generated lazily or in a background isolate with yields so the UI never freezes. Loading order: if assets/audio/<sfxId>.wav|ogg|mp3 exists, use it; otherwise use the synthesized sound. (I may drop free CC0 files into assets/audio/ later; list the expected file names in ASSETS_NEEDED.md.)
- Pick the audio package AFTER verifying it supports Android AND web: in-memory bytes playback, overlapping plays, looping, volume and playback-rate control, low latency (candidates: flutter_soloud, audioplayers). Tell me the choice and why. If audio fails to initialise, the game continues silently and Settings shows a warning. Never crash.
- Sounds needed: UI click and confirm; startup sting; menu music loop; battle music loop; countdown beeps (3-2-1); bell and horn for FIGHT; punch whoosh (3 variants); hit light/medium/heavy (low thump plus click, heavier = longer with sub bass); guard block (tonal clack); counter-hit sting; KO boom with descending sweep plus crowd swell; round-win and match-win jingle; defeat sting; crowd ambience loop (quiet); crowd "ooh" on heavy hits; Roar charge loop (rising tone whose playback rate follows the live charge level, with vibrato); Roar release (noise burst plus deep sub sweep plus shimmering tail); impact rumble; score count-up ticks.
- Randomise pitch +-8% and rotate variants so repeats never sound identical. Pan SFX slightly toward the acting fighter's side if the package supports it. Duck the music to about 35% during Roar charge, blast and KO.
- START EXPERIENCE: a splash screen (AIRBRAWL logo with glow pulse and "TAP TO START"). The tap unlocks audio (required by browsers), plays the startup sting and starts the menu music. Every fight shows an animated "ROUND 1 - FIGHT!" banner with countdown beeps, bell and horn.
- Settings: master / music / SFX volume sliders and a mute toggle, persisted.
- Where sound plays: in Arena the HOST DISPLAY plays all fight sounds (laptop speakers). Controller phones only vibrate (plus a tiny click). Spectator pages are silent.

R3 HOME AND UI
- Responsive: phone (<600 px) = single column. Wide screens (>=900 px) = centered 2-column card grid, max content width about 1100, fits a 1366x768 and a 1920x1080 window WITHOUT scrolling.
- Fix the scrollbar: the scroll view must span the full window width with content centered inside it, and scrollbars must be hidden on web/desktop (ScrollConfiguration with scrollbars off) or sit at the far window edge. No scrollbar may appear in the middle of the screen anywhere.
- Platform-aware order. Web/desktop: ARENA hero card first, then JOIN AS CROWD, PRACTICE, HALL OF FAME, TRAINING LAB, SETTINGS. Phone: JOIN AS FIGHTER hero first, then PRACTICE, TRAINING LAB, HALL OF FAME, SETTINGS.
- Polished feel: logo glow pulse, press animations, smooth page transitions, menu music.

R4 CONTROL SCHEME: EXACTLY ONE AT A TIME
- Add ControlScheme { touch, motion } (plus keyboard on desktop/web), persisted in settings.
- PRACTICE defaults to TOUCH on phones and KEYBOARD on desktop/web. The Practice setup screen has a prominent TOUCH / MOTION switch.
- TOUCH: SensorInputService is NOT started at all (no subscriptions, no mic permission request). Landscape thumb layout: three big punch buttons (Straight, Hook, Uppercut) on the right, hold-to-GUARD on the left, and a big hold-to-charge ROAR button that fires on release when the meter is full. No scream is needed.
- MOTION: the on-screen punch/guard buttons are hidden (only a pause button remains). Sensors, mic charge and calibration are active. If not calibrated, show a clear "CALIBRATE NOW" prompt.
- If sensors are unavailable, auto-switch to TOUCH and show a toast.
- Arena controller phones default to MOTION with a one-tap switch to a TOUCH PAD mode for players who cannot flick. Again, only one active at a time.
- Commute mode applies only to MOTION.

======================================================================
3. WORKSTREAM B: VISUAL OVERHAUL  (R2) - this must look like a real game
======================================================================
Keep the engine and combat rules unchanged. Replace only the renderer. Define a FighterSkin interface so a sprite-sheet skin can be plugged in later. The current skin is a detailed procedural cartoon boxer (Punch-Out style: big gloves, strong silhouettes).

FIGHTER RIG
- Skeleton: pelvis, torso (breathing), neck, head, and for each arm upper-arm / forearm / glove, for each leg thigh / shin / boot. Use 2-bone IK for arms and legs toward pose targets and ease between poses.
- Poses: idle bounce with guard up, footwork step in/out, straight, hook (arc), uppercut (knee bend, low to high), guard (both gloves covering the face), hurt (head snap, torso lean), KO (fall and bounce), charge (crouch, hands cupped, glow), release (thrust), victory, defeat.
- Rendering: filled shapes with 3-tone cel shading (base, shadow, highlight), a dark outline of 2-3 px, a team-colour rim light, soft ground shadow. Real details: eyes with whites, pupils and angry brows; mouth that opens on hit/punch; mouthguard; sweat droplets on hit; secondary motion (headband tails and hair flutter); glove highlights, cuffs and laces; shorts with waistband and side stripe; tank top; boots.
- HERO "BLAZE": lean athlete, spiky orange hair, red headband, white tank, blue shorts with an orange stripe, red gloves.
- VILLAIN "VOLTAGE": bulky, dark purple, mohawk, scar, glowing red eye, gold gloves.
- Fighters occupy about 55-60% of the arena height; exaggerated cartoon proportions; clearly different silhouettes.

ARENA BACKGROUND (layered, cached)
- Gradient night sky, twinkling stars, a big moon with craters and glow, drifting clouds.
- Far skyline with flickering lit windows; mid buildings with neon signs (use made-up names, no real brands) and billboard screens; light haze.
- A CROWD behind the ropes: rows of silhouettes with raised arms bobbing; their energy follows a crowdEnergy value (0..1). In Arena that value follows the live Crowd Roar level, in Practice it follows the action.
- Ring: perspective mat with texture and glossy reflections, corner posts with turnbuckle pads, three sagging ropes drawn in front of AND behind the fighters, a ring-apron edge.
- Spotlight cones with dust motes, fog, light rain, vignette.
- Camera: slight zoom on heavy hits and KO, small parallax with fighter positions.
- Performance: draw static layers once into cached ui.Picture or ui.Image; redraw only animated parts (windows, crowd, particles). Cache Paths and gradients. Keep 60 FPS on a mid-range phone and keep a reduceEffects switch.

COMBAT EFFECTS
Starburst hit sparks, shockwave ring, speed lines on heavy punches, glove motion trails, hit-stop, screen shake, floating damage numbers, combo counter, counter-hit text, dust puffs on footwork, KO slow motion with zoom and flash, confetti on victory. ROAR BLAST: crouch pose, growing energy orb with inward particles, screen dim, then a Canvas beam (white core, cyan glow, wide soft glow, additive blend), impact with knockback.

HUD
Fighter portrait badges, name plates, health bars with a delayed red trail, a thin stamina bar, a ring-style round timer, round pips, a super meter that glows when full, a combo counter, and a crowd-roar meter in Arena. Remove the flat orange/green bars.

DEV TOOL: add a hidden route /dev/gallery that shows every pose of both fighters at large scale in a grid on top of the arena. I will screenshot it to review the art quickly.

GATE R (stop here): audio works; visuals replaced; Home fixed; one control scheme at a time; ghost renamed; analyze and tests pass. Tell me exactly what to run (Chrome: flutter run -d chrome; phone: flutter run -d <id>) and what I should see and hear.

======================================================================
4. PHASE A: ARENA CORE (the real product)
======================================================================
Backend (Serverpod 4.2.0; use the bidirectional streaming approach you chose in Phase 0). Keep it minimal:
- Models: PlayerSession (token, nickname), Room (code unique 4 chars, state waiting/live/ended, hostToken), RoomParticipant (roomId, playerToken, nickname, role host/player1/player2/spectator, supportedSide left/right/none), MatchRecord (mode solo/arena, names, winner, damageDealt, damageTaken, maxChargeLevel, superMovesLanded, rounds, durationSeconds, score computed ON THE SERVER, createdAt), RoomMessage (stream envelope, no table: type input/guard/hit/roar/roarUpdate/roomState/matchEvent/ping, roomCode, senderRole, seq, punchKind, tier, level, side, damage, text).
- Endpoints: registerPlayer; createRoom; joinRoom(code, role, side); getRoom (late joiners read state from the DB); leaveRoom; roomChannel stream; saveMatch (clamp values, server recomputes the score); topScores.
- Authorization on EVERY endpoint: token validated server-side; room role enforced (controller sends input/guard only for ITS side; spectator sends only roar, capped at about 15 messages/s; only the host sends hit/roomState/matchEvent); in-memory rate limits.
- Score: damageDealt*10 + (win ? 500 : 0) + maxChargeLevel*300 + superMovesLanded*150 + (win ? max(0, 180 - durationSeconds)*5 : 0) - damageTaken*3, minimum 0.
- Create the migration, regenerate the client, never hand-edit generated code. Clean up: end the room when the match ends and delete rooms/participants after a TTL.

Flow
- Host display (web/desktop): ARENA -> create room -> big lobby with a huge room code, a QR code (current web origin + /#/join?code=ABCD), two fighter slots showing nicknames and READY state, a crowd counter, and START (also auto-start when both are ready) -> countdown -> fight -> results with REMATCH and NEW PLAYERS. The host display is authoritative: it runs the engine and plays all sound. Controllers send only events (punch kind/tier, guard on/off, super release power), never raw sensor data.
- Controller (phone app, portrait): enter code and nickname, calibration shortcut, READY. During the fight show a minimal status screen: connection and latency, own health and super state, a live loudness ring with "ROAR READY - SCREAM!" when the meter is full, and haptic feedback on every hit received (the host sends hit events). If a controller disconnects, the fighter keeps guarding; allow reconnect for 15 seconds.
- Include a SIMULATE PLAYERS button and keyboard keys on the host screen (P1: Q W E punches, S guard, R charge; P2: I O P, K, L) as demo insurance.
- Practice mode results also save to MatchRecord (mode solo).
- HALL OF FAME screen: top 10 scores, loading, empty and error states.

GATE A1: test locally with two Chrome tabs only (host tab + controller tab using touch pad or keyboard). Tell me how.
GATE A2: after A1 works, prepare the Serverpod Cloud deploy exactly as the guide says (web build served from Cloud, apiUrl for the phone app), tell me the exact steps, and wait while I deploy. Then phones test on the live Cloud URL.

======================================================================
5. PHASE B: CROWD ROAR (the unique feature)
======================================================================
- Spectator web page (route /join, hash URL): nickname, choose a fighter (left/right), a mic reason screen, then a big live loudness ring. Mic level comes from package:web AudioContext + AnalyserNode (numbers only, no audio leaves the device, nothing is recorded). Send level 0..1 about 10 times/s. "CHEER" tap-button fallback if the mic is denied.
- Server aggregates every 100 ms into a smoothed per-side roar level (average weighted by participant count, with a cap) and sends roarUpdate to the host and controllers.
- Effects: the host shows a crowd-roar meter per side; the background crowd jumps higher; the supported fighter's super meter fills faster (roarMeterGainPerSecond = 6 * roarLevel); the Roar Blast power bonus is +0.3 * roarLevel (cap total power at 1.0). Add a short on-screen shout-out ("CROWD POWER!"). Parameters go in RoarBlastConfig.
GATE B: test with one phone controller pair plus a different device as spectator on mobile data against the Cloud URL.

======================================================================
6. PHASE C: POLISH, DEMO AND SUBMISSION
======================================================================
- Fix bugs found at the gates; performance pass (60 FPS during Roar Blast, no memory growth after 10 matches).
- Create README.md (setup, run, deploy, sensor tuning), DEMO_SCRIPT.md (3 minutes: problem, user, wow moment with judges shouting, what is next, plus backup plans if mic, network or a sensor fails), TEST_CHECKLIST.md (short real-device checklist).
- Run this review: "Check authorization on every endpoint, secrets in source files, loading, empty and error states, permission explanations, and that a new user can finish the main flow. List problems by priority; fix only what I approve."
- Final Cloud deploy, then verify the Cloud web link and the GitHub repo in a private window and confirm no secrets (including config/passwords.yaml) are committed.

======================================================================
7. DEFINITION OF DONE
======================================================================
Sound everywhere; the new fighters and arena; Arena works over Serverpod Cloud with 2 phone controllers and a browser display; Crowd Roar works from a spectator device; matches persist and the leaderboard loads from Cloud; Practice mode works with one control scheme at a time; no secrets in Git.

======================================================================
8. WORKFLOW RULES FOR THIS CHANGE
======================================================================
- Work through the gates in order (R, A1, A2, B, C). At each gate: list the files you changed, tell me exactly how to test, update PROGRESS.md, then STOP and wait for "next".
- Do not ask me questions you can answer from the code or docs. If something is ambiguous, choose the simplest option, state the assumption in one line, and continue.
- Keep Dart 3.12 syntax (the Cloud Dockerfile uses 3.12).

======================================================================
9. SCOPE CUT ORDER (if time runs short, cut in this order and tell me)
======================================================================
1) Rival replays. 2) Gesture Trainer. 3) Procedural music (keep all SFX). 4) Extra Practice difficulties. 5) Extra pose variety and results-screen animation. NEVER cut: Arena over Serverpod Cloud, sound effects, the new visuals, one-control-scheme-at-a-time, match save and leaderboard.

BEGIN WITH GATE R.


======================================================================
ADDENDUM — QUALITY REMEDIATION V3 (Quality Gate R2)
======================================================================
Executed after Chrome and real-device feedback on Gate R (original spec above preserved verbatim):
1. Audio 404 fix: check Flutter AssetManifest once at startup before loading optional assets; zero 404 console spam when falling back to SfxSynth.
2. Riverpod lifecycle fix: cache AudioService/HapticsService references in initState, never call ref.read inside dispose/Timer/Stream/Animation listeners, cancel all Timers and subscriptions explicitly.
3. Power attack loop fix: generation-guarded charge loop, strict one-shot deduplication, immediate stop on release/pause/KO/navigation.
4. Distinct Victory & Defeat themes (one-shot non-overlapping themes on separate Victory and Defeat result screens).
5. Full `AUDIO_EVENT_MAP.md` documenting owner, trigger, type, and stop condition for every sound.
6. Character art overhaul: cohesive anatomically connected stylized cartoon boxers (BLAZE & VOLTAGE) with tapered filled limbs, sculpted gloves/boots, shoulder/hip connections, proper weight shift across all 13 poses.
7. Complete Home, Practice Setup, Fight HUD, Pause Overlay, Victory Result, Defeat Result, Settings, and Training Lab visual redesign cohesive with an arcade boxing game.
8. STOP at Quality Gate R2 before starting Phase A (Arena Core / Serverpod backend).
