# Optional Bundled Fonts, Sprites & Audio Assets

AirBrawl runs out-of-the-box with **zero downloaded files** — procedural audio (`SfxSynth`), chibi mascot fighters (`CartoonFighterSkin`), and offline system font fallbacks work cleanly with zero HTTP 404 errors.

## 1. Bundled Fonts (Recommended — Offline Safe)
To get the exact chunky arcade typography without fetching from Google Fonts at runtime:
1. Download from Google Fonts (SIL Open Font License):
   - `LilitaOne-Regular.ttf` → place in `airbrawl_flutter/assets/fonts/LilitaOne-Regular.ttf`
   - `Nunito-Bold.ttf` → place in `airbrawl_flutter/assets/fonts/Nunito-Bold.ttf`
   - `Nunito-ExtraBold.ttf` → place in `airbrawl_flutter/assets/fonts/Nunito-ExtraBold.ttf`
2. Add to `airbrawl_flutter/pubspec.yaml` under `flutter:`:
   ```yaml
   fonts:
     - family: LilitaOne
       fonts:
         - asset: assets/fonts/LilitaOne-Regular.ttf
     - family: Nunito
       fonts:
         - asset: assets/fonts/Nunito-Bold.ttf
           weight: 700
         - asset: assets/fonts/Nunito-ExtraBold.ttf
           weight: 800
   ```

## 2. Optional Sprite Fighter Skin (`SpriteFighterSkin`)
Drop transparent PNGs facing **right**, feet at bottom center (~512 px tall):
- `airbrawl_flutter/assets/fighters/blaze/<idle|jab|hook|uppercut|guard|hit|ko|victory|charge>.png`
- `airbrawl_flutter/assets/fighters/voltage/<idle|jab|hook|uppercut|guard|hit|ko|victory|charge>.png`
Missing poses automatically fall back to the procedural chibi mascot rig.

## 3. Optional CC0 Audio Files (`assets/audio/`)
`AudioService` checks Flutter's `AssetManifest` once at startup. Any missing file falls back silently to `SfxSynth` with zero 404 console spam. Drop `.wav`, `.ogg`, or `.mp3` files into `airbrawl_flutter/assets/audio/` and declare `- assets/audio/` in `pubspec.yaml`:

| File Base Name | Type | Purpose |
|---|---|---|
| `ui_click`, `ui_confirm` | One-shot | Button clicks & confirmations |
| `startup_sting` | One-shot | Splash `"TAP TO START"` sting |
| `menu_music`, `battle_music` | Loop | Background music loops |
| `countdown_beep`, `fight_bell_horn` | One-shot | 3-2-1 beeps & bell/horn |
| `whoosh_1`, `whoosh_2`, `whoosh_3` | One-shot | Rotated punch whoosh |
| `hit_light`, `hit_medium`, `hit_heavy` | One-shot | Punch impacts |
| `guard_block`, `counter_sting` | One-shot | Block clack & counter sting |
| `ko_boom`, `round_win` | One-shot | KO boom & round win |
| `victory_theme`, `defeat_theme` | One-shot | Full match result themes |
| `crowd_ambience` | Loop | Quiet stadium murmur |
| `crowd_ooh` | One-shot | Heavy hit reaction |
| `roar_charge_loop` | Loop | Rising charge tone |
| `roar_release`, `impact_rumble` | One-shot | ROAR BLAST release & impact |
| `score_tick` | One-shot | Score count-up tick |
