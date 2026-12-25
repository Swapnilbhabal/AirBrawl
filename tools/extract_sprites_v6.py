"""Extracts chroma-keyed, anchor-aligned multi-frame PNG sequences from the
Gemini image-to-video MP4 sources into `airbrawl_flutter/assets/fighters/`.

Does NOT modify any original MP4 files.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(r"E:\hack\airbrawl")
SRC_DIR = ROOT / "docs" / "animation_source" / "original"
TARGET_DIR = ROOT / "airbrawl_flutter" / "assets" / "fighters"

CANVAS_W = 512
CANVAS_H = 448
ANCHOR_X = 256
ANCHOR_Y = 434
TARGET_STAND_H = 328  # Consistent character height across every action

# Wide canvas strictly for beam clips so fighter stays identical scale/position
ROAR_CANVAS_W = 720
ROAR_ANCHOR_X = 190

# Exact verified action segments: (source_mp4, start, end, step, fps, loop, impact_frame, hold_last, airborne, wide_beam)
SPECS: dict[str, dict[str, tuple]] = {
    "blaze": {
        "idle": ("blaze_01.mp4", 0, 22, 2, 10, True, None, False, False, False),
        "jab": ("blaze_01.mp4", 24, 40, 2, 22, False, 4, False, False, False),
        "hook": ("blaze_01.mp4", 48, 70, 2, 22, False, 6, False, False, False),
        "uppercut": ("blaze_01.mp4", 76, 98, 2, 22, False, 6, False, True, False),
        "guard": ("blaze_01.mp4", 100, 124, 4, 10, True, None, False, False, False),
        "hurt": ("blaze_01.mp4", 128, 146, 3, 16, False, None, False, False, False),
        "ko": ("blaze_01.mp4", 148, 178, 3, 14, False, None, True, False, False),
        "roar_charge": ("blaze_02.mp4", 28, 48, 2, 14, True, None, False, False, False),
        "roar_release": ("blaze_02.mp4", 50, 74, 2, 16, False, 4, False, False, True),
        "victory": ("blaze_02.mp4", 108, 134, 3, 12, True, None, False, True, False),
        "run": ("blaze_02.mp4", 140, 176, 4, 14, True, None, False, False, False),
    },
    "voltage": {
        "idle": ("voltage_01.mp4", 0, 28, 3, 10, True, None, False, False, False),
        "jab": ("voltage_01.mp4", 28, 44, 2, 22, False, 3, False, False, False),
        "hook": ("voltage_01.mp4", 56, 76, 2, 22, False, 4, False, False, False),
        "uppercut": ("voltage_01.mp4", 84, 108, 2, 22, False, 5, False, True, False),
        "guard": ("voltage_01.mp4", 110, 140, 5, 10, True, None, False, False, False),
        "hurt": ("voltage_01.mp4", 146, 166, 3, 16, False, None, False, False, False),
        "ko": ("voltage_04.mp4", 20, 56, 3, 14, False, None, True, False, False),
        "roar_charge": ("voltage_03.mp4", 28, 56, 3, 14, True, None, False, False, False),
        "roar_release": ("voltage_03.mp4", 64, 92, 3, 16, False, 4, False, False, True),
        "victory": ("voltage_04.mp4", 124, 152, 3, 12, True, None, False, True, False),
        "run": ("voltage_04.mp4", 168, 200, 4, 14, True, None, False, False, False),
    },
}


def chroma_key_frame(bgr: np.ndarray) -> np.ndarray:
    """Removes pure green chroma background cleanly with edge despill while
    preserving white highlights, hair, gloves, boots, and dark outlines.
    """
    rgb = cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB).astype(np.float32)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]

    # Sample background green from outer corner strips (robust to effects)
    corners = np.concatenate(
        [
            rgb[8:40, 8:40].reshape(-1, 3),
            rgb[8:40, -40:-8].reshape(-1, 3),
            rgb[-40:-8, 8:40].reshape(-1, 3),
        ],
        axis=0,
    )
    bg_rgb = np.median(corners, axis=0)
    dist_bg = np.linalg.norm(rgb - bg_rgb, axis=2)

    # Green excess strictly separates green backdrop from white/blue/purple/orange/gold
    max_rb = np.maximum(r, b)
    g_excess = g - max_rb

    # Soft alpha ramp: strongly green & close to backdrop -> 0, character -> 255
    alpha = np.ones(g.shape, dtype=np.float32) * 255.0
    hard_bg = (g_excess > 48.0) & (dist_bg < 115.0)
    soft_band = (g_excess > 18.0) & (dist_bg < 135.0) & (~hard_bg)
    alpha[hard_bg] = 0.0
    alpha[soft_band] = np.clip((48.0 - g_excess[soft_band]) / 30.0 * 255.0, 0.0, 255.0)

    # Exclude tiny far-right sparkle region outside fighter (report honestly in audit!)
    alpha_u8 = alpha.astype(np.uint8)
    # Remove isolated specks (< 25 px) only — preserves flying stars & sparks!
    num_labels, labels, stats, _ = cv2.connectedComponentsWithStats(
        (alpha_u8 > 24).astype(np.uint8), connectivity=8
    )
    for lbl in range(1, num_labels):
        if stats[lbl, cv2.CC_STAT_AREA] < 25:
            alpha_u8[labels == lbl] = 0

    # Mild edge green-spill suppression so outlines stay dark purple/black
    edge_mask = (alpha_u8 > 0) & (alpha_u8 < 252) & (g_excess > 6.0)
    rgb[:, :, 1][edge_mask] = np.minimum(g[edge_mask], max_rb[edge_mask] + 6.0)
    # Remove lingering green tint on bright halo fringes
    halo_mask = (alpha_u8 > 0) & (g_excess > 24.0) & (r < 170) & (b < 170)
    rgb[:, :, 1][halo_mask] = max_rb[halo_mask] + 4.0

    # Zero RGB under fully transparent pixels for clean PNG compression
    transparent = alpha_u8 == 0
    rgb[transparent] = 0.0

    rgba = np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), alpha_u8])
    return rgba


def main_body_bbox(rgba: np.ndarray) -> tuple[int, int, int, int] | None:
    """Computes bounding box over significant foreground pixels (excluding the
    tiny far-right Gemini sparkle diamond if it falls outside the fighter).
    """
    mask = (rgba[:, :, 3] > 32).astype(np.uint8)
    num, labels, stats, _ = cv2.connectedComponentsWithStats(mask, connectivity=8)
    if num <= 1:
        return None
    # Keep the largest connected component + any nearby components within main body range
    areas = [(stats[i, cv2.CC_STAT_AREA], i) for i in range(1, num)]
    areas.sort(reverse=True)
    main_lbl = areas[0][1]
    mx1 = stats[main_lbl, cv2.CC_STAT_LEFT]
    my1 = stats[main_lbl, cv2.CC_STAT_TOP]
    mx2 = mx1 + stats[main_lbl, cv2.CC_STAT_WIDTH]
    my2 = my1 + stats[main_lbl, cv2.CC_STAT_HEIGHT]

    # Merge nearby secondary components (stars, dust, beam fragments, gloves)
    # while ignoring distant corner watermark specks
    x1, y1, x2, y2 = mx1, my1, mx2, my2
    for area, i in areas[1:]:
        if area < 40:
            continue
        cx = stats[i, cv2.CC_STAT_LEFT]
        cy = stats[i, cv2.CC_STAT_TOP]
        cw = stats[i, cv2.CC_STAT_WIDTH]
        ch = stats[i, cv2.CC_STAT_HEIGHT]
        # Skip isolated tiny far-right sparkle diamond (never overlaps fighter)
        if cx > 1130 and area < 900 and (cx - mx2) > 90:
            continue
        x1 = min(x1, cx)
        y1 = min(y1, cy)
        x2 = max(x2, cx + cw)
        y2 = max(y2, cy + ch)
    return x1, y1, x2, y2


def read_frames(mp4_name: str, indices: list[int]) -> list[np.ndarray]:
    cap = cv2.VideoCapture(str(SRC_DIR / mp4_name))
    out: list[np.ndarray] = []
    for fi in indices:
        cap.set(cv2.CAP_PROP_POS_FRAMES, fi)
        ok, frame = cap.read()
        if ok:
            out.append(frame)
    cap.release()
    return out


def process_character(char: str) -> dict[str, dict]:
    print(f"\n=== Processing {char.upper()} ===")
    specs = SPECS[char]

    # 1. Derive consistent scale & baseline strictly from character's idle frames
    idle_mp4, s, e, step, *_ = specs["idle"]
    idle_raw = read_frames(idle_mp4, list(range(s, e + 1, step)))
    idle_rgba = [chroma_key_frame(f) for f in idle_raw]
    idle_boxes = [main_body_bbox(im) for im in idle_rgba]
    idle_boxes = [b for b in idle_boxes if b is not None]
    med_h = float(np.median([b[3] - b[1] for b in idle_boxes]))
    med_cx = float(np.median([(b[0] + b[2]) * 0.5 for b in idle_boxes]))
    med_y2 = float(np.median([b[3] for b in idle_boxes]))
    scale = TARGET_STAND_H / max(1.0, med_h)
    print(f"Idle ref: med_h={med_h:.1f}px med_cx={med_cx:.1f} med_y2={med_y2:.1f} scale={scale:.4f}")

    manifest_actions: dict[str, dict] = {}
    for action, (mp4_name, start, end, step, fps, loop, impact, hold_last, airborne, wide_beam) in specs.items():
        idxs = list(range(start, end + 1, step))
        raw_frames = read_frames(mp4_name, idxs)
        rgba_frames = [chroma_key_frame(f) for f in raw_frames]
        boxes = [main_body_bbox(im) for im in rgba_frames]
        valid_boxes = [b for b in boxes if b is not None]
        if not valid_boxes:
            print(f"  SKIP {action}: no valid foreground")
            continue

        cw = ROAR_CANVAS_W if wide_beam else CANVAS_W
        ax = ROAR_ANCHOR_X if wide_beam else ANCHOR_X
        ay = ANCHOR_Y

        # Use median ground baseline from the video itself for airborne jumps
        # and common idle center X so standing/punch/ko don't jitter horizontally
        action_y2 = float(np.percentile([b[3] for b in valid_boxes], 90))
        if action in ("hurt", "ko", "roar_charge", "roar_release", "victory", "run"):
            # Anchor standing/grounded actions softly around their own torso X
            action_cx = float(np.median([(b[0] + b[2]) * 0.5 for b in valid_boxes[:3]])) if wide_beam else float(np.median([(b[0] + b[2]) * 0.5 for b in valid_boxes]))
        else:
            action_cx = med_cx

        # If wide_beam, anchor to fighter's rear/center before the beam explodes
        if wide_beam:
            # First frame before huge beam keeps true fighter X
            b0 = valid_boxes[0]
            action_cx = (b0[0] + b0[2]) * 0.5

        out_dir = TARGET_DIR / char / action
        out_dir.mkdir(parents=True, exist_ok=True)
        # Clear any stale PNGs in that action folder
        for old in out_dir.glob("*.png"):
            old.unlink()

        written = 0
        hashes: set[str] = set()
        for im, b in zip(rgba_frames, boxes):
            if b is None:
                continue
            x1, y1, x2, y2 = b
            # Clear tiny isolated right-edge sparkle outside body before cropping
            if not wide_beam and x2 > 1130:
                x2 = 1130
            crop = im[y1:y2, x1:x2]
            new_w = max(1, int(round(crop.shape[1] * scale)))
            new_h = max(1, int(round(crop.shape[0] * scale)))
            resized = cv2.resize(crop, (new_w, new_h), interpolation=cv2.INTER_AREA)

            # Place onto locked canvas relative to action_cx & ground baseline
            canvas = np.zeros((CANVAS_H, cw, 4), dtype=np.uint8)
            rel_x1 = int(round(ax + (x1 - action_cx) * scale))
            if airborne:
                # Preserve real vertical jump lift above the ground baseline
                rel_y2 = int(round(ay + (y2 - action_y2) * scale))
            else:
                rel_y2 = ay
            rel_y1 = rel_y2 - new_h

            # Clip safely if a wild smear/firework extends past canvas edge
            dx1 = max(0, rel_x1)
            dy1 = max(0, rel_y1)
            dx2 = min(cw, rel_x1 + new_w)
            dy2 = min(CANVAS_H, rel_y1 + new_h)
            sx1 = dx1 - rel_x1
            sy1 = dy1 - rel_y1
            sx2 = sx1 + (dx2 - dx1)
            sy2 = sy1 + (dy2 - dy1)
            if dx2 > dx1 and dy2 > dy1:
                canvas[dy1:dy2, dx1:dx2] = resized[sy1:sy2, sx1:sx2]

            out_path = out_dir / f"{written:02d}.png"
            pil_img = Image.fromarray(canvas, mode="RGBA")
            pil_img.save(out_path, optimize=True)
            hashes.add(hashlib.sha256(out_path.read_bytes()).hexdigest()[:12])
            written += 1

        meta: dict = {
            "frames": written,
            "fps": fps,
            "loop": loop,
            "canvas": [cw, CANVAS_H],
            "anchor": [ax, ay],
        }
        if impact is not None and impact < written:
            meta["impactFrame"] = impact
        if hold_last:
            meta["holdLastFrame"] = True
        manifest_actions[action] = meta
        print(
            f"  {action:13s}: {written:2d} frames ({len(hashes):2d} unique) | {cw}x{CANVAS_H} anchor=({ax},{ay}) | fps={fps} loop={loop}"
        )

    return manifest_actions


def main() -> None:
    blaze_actions = process_character("blaze")
    voltage_actions = process_character("voltage")

    manifest_path = TARGET_DIR / "manifest.json"
    existing = json.loads(manifest_path.read_text(encoding="utf-8"))
    existing["canvas"] = [CANVAS_W, CANVAS_H]
    existing["anchor"] = [ANCHOR_X, ANCHOR_Y]
    existing["standingHeight"] = TARGET_STAND_H
    # Keep legacy 9-pose map intact as fallback
    existing["characters"] = {
        "blaze": {"actions": blaze_actions},
        "voltage": {"actions": voltage_actions},
    }
    # Common actions mirror voltage's keys for legacy manifest.actionMeta callers
    existing["actions"] = voltage_actions
    manifest_path.write_text(json.dumps(existing, indent=2) + "\n", encoding="utf-8")
    print(f"\nUpdated {manifest_path}")


if __name__ == "__main__":
    main()
