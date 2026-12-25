# AirBrawl Animation Pipeline (V7 — 14 HD Single-Pose Set + Per-Pose Anchors)

> **Note:** Experimental AI-generated video animation frames were rejected and removed from `assets/fighters/`. AirBrawl renders the **26 HD single-pose RGBA PNGs** (`13` Blaze + `13` Voltage) synchronized with `CombatLayout` world-space attack movement, per-pose planted-foot anchors, exact contact-point VFX, and deterministic punch-kind SFX mapping.

## Folder Layout

```text
airbrawl_flutter/assets/fighters/
  manifest.json
  blaze/
    idle.png, run.png, jab.png, cross.png, hook.png,
    uppercut.png, guard.png, hurt.png, ko.png, victory.png,
    charge.png, roar.png, taunt.png
  voltage/
    (same 13 files)
```

All sprites are `636×498` RGBA facing **RIGHT**, scaled uniformly with `standingHeight: 460`. `VOLTAGE` is flipped horizontally around its per-pose anchor at runtime.

## Per-Character, Per-Pose Ground Anchors

Because poses like `blaze/ko` (`footY = 389`), `voltage/guard` (`footY = 452`), and `voltage/jab` (`anchorX = 372`) have distinct framing offsets inside the `636×498` canvas, `manifest.json` stores exact alpha-measured anchors under `characters.<name>.poses.<pose>.anchor`. `SpriteFighterSkin` reads `manifest.poseAnchorFor(charName, actionName)` so **no pose floats or teleports horizontally**.

## State & Transition Rules

- `idle` uses only `idle.png` with constant scale (`1.0, 1.0`), zero horizontal drift, and a subtle smooth vertical breathing bob (`0 .. -2.0 px` at `1.1 Hz`).
- `run` displays on strong forward approach (`lungeOffset > 0.14`).
- `straight` alternates `jab.png` (even combo) and `cross.png` (odd combo) for 1-2 boxing combos.
- `hook` maps to `hook.png`; `uppercut` maps to `uppercut.png`.
- `charge` maps to `charge.png`; `release` maps to `roar.png`; `taunt` maps to `taunt.png`.
- `guard`, `hurt` (immediate impact hit-flash), `ko`, and `victory` transition deterministically from `FightEngine`.
- Strictly **one crisp sprite** renders per fighter (zero duplicate afterimages, zero legacy procedural flash).
