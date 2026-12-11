"""
Stylized PBR 4-Map Forge for Roblox Studio
--------------------------------------------------
Converts any flat 2D orthographic stylized/hand-painted albedo PNG into a 100% seamless
4-map Roblox MaterialVariant PBR set:
  - <name>_albedo.png     (seamless tileable ColorMap, value-floored against black crush)
  - <name>_normal.png     (seamless low-frequency bevel/brush NormalMap, zero photo noise)
  - <name>_roughness.png  (calibrated stylized matte/satin RoughnessMap)
  - <name>_metalness.png  (calibrated MetalnessMap)

Usage (zero manual venv with uv, or any Python 3 with Pillow + numpy):
  uv run --with pillow --with numpy python forge_dauntless_pbr.py <input.png> <out_dir> <stem> <preset>
  Presets: grass | wood | leather | metal | rock | fabric | ceramic | scifi_panel
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

PRESETS: dict[str, dict[str, float]] = {
    "grass": {
        "normal_strength": 1.6,
        "blur_fine": 2.2,
        "blur_broad": 6.5,
        "rough_min": 0.78,
        "rough_max": 0.94,
        "metal_min": 0.0,
        "metal_max": 0.0,
    },
    "wood": {
        "normal_strength": 2.4,
        "blur_fine": 1.8,
        "blur_broad": 5.5,
        "rough_min": 0.66,
        "rough_max": 0.86,
        "metal_min": 0.0,
        "metal_max": 0.0,
    },
    "leather": {
        "normal_strength": 1.9,
        "blur_fine": 2.2,
        "blur_broad": 6.0,
        "rough_min": 0.56,
        "rough_max": 0.76,
        "metal_min": 0.0,
        "metal_max": 0.0,
    },
    "metal": {
        "normal_strength": 2.0,
        "blur_fine": 2.0,
        "blur_broad": 6.0,
        "rough_min": 0.30,
        "rough_max": 0.48,
        "metal_min": 0.72,
        "metal_max": 0.88,
    },
    "rock": {
        "normal_strength": 2.8,
        "blur_fine": 2.0,
        "blur_broad": 7.0,
        "rough_min": 0.78,
        "rough_max": 0.92,
        "metal_min": 0.0,
        "metal_max": 0.0,
    },
    "fabric": {
        "normal_strength": 1.4,
        "blur_fine": 2.4,
        "blur_broad": 6.5,
        "rough_min": 0.80,
        "rough_max": 0.96,
        "metal_min": 0.0,
        "metal_max": 0.0,
    },
    "ceramic": {
        "normal_strength": 1.6,
        "blur_fine": 1.8,
        "blur_broad": 5.5,
        "rough_min": 0.34,
        "rough_max": 0.56,
        "metal_min": 0.0,
        "metal_max": 0.0,
    },
    "scifi_panel": {
        "normal_strength": 2.2,
        "blur_fine": 1.4,
        "blur_broad": 4.8,
        "rough_min": 0.28,
        "rough_max": 0.46,
        "metal_min": 0.58,
        "metal_max": 0.82,
    },
}


def make_seamless_tile(img: Image.Image, target_size: int = 1024, border_frac: float = 0.06) -> np.ndarray:
    """Create a 100% seamless tileable RGB float32 array [0, 1] using narrow edge-feather quilting
    so 100% of interior gouache brushstrokes stay crisp without ghosting."""
    rgb = img.convert("RGB").resize((target_size, target_size), Image.Resampling.LANCZOS)
    arr = np.asarray(rgb, dtype=np.float32) / 255.0
    h, w, _ = arr.shape

    # Narrow cosine ramp along only the outer `border_frac` margin so interior stays untouched
    margin_y = max(8, int(round(h * border_frac)))
    margin_x = max(8, int(round(w * border_frac)))

    # 1. Horizontal seam heal: roll by W/2 and feather only the seam band at W/2
    rolled_x = np.roll(arr, w // 2, axis=1)
    wx = np.ones(w, dtype=np.float32)
    t_x = np.linspace(0.0, 2.0 * np.pi, margin_x * 2, endpoint=False)
    # Ramp smoothly 1 -> 0 (at center seam w//2) -> 1
    seam_x = 0.5 + 0.5 * np.cos(t_x)
    cx = w // 2
    wx[cx - margin_x : cx + margin_x] = seam_x
    # Mix rolled_x (where seam sits at center) with original arr (which is continuous at center!)
    healed_x = rolled_x * wx[None, :, None] + arr * (1.0 - wx[None, :, None])
    # Roll back so original framing is preserved and left/right edges match seamlessly
    healed_x = np.roll(healed_x, -(w // 2), axis=1)

    # 2. Vertical seam heal on the horizontally seamless image
    rolled_y = np.roll(healed_x, h // 2, axis=0)
    wy = np.ones(h, dtype=np.float32)
    t_y = np.linspace(0.0, 2.0 * np.pi, margin_y * 2, endpoint=False)
    seam_y = 0.5 + 0.5 * np.cos(t_y)
    cy = h // 2
    wy[cy - margin_y : cy + margin_y] = seam_y
    healed = rolled_y * wy[:, None, None] + healed_x * (1.0 - wy[:, None, None])
    healed = np.roll(healed, -(h // 2), axis=0)

    # Gentle stylized value floor/ceiling (Dauntless rule: avoid pitch-black #000000 crush)
    healed = np.clip(healed * 0.96 + 0.02, 0.04, 0.97)
    return healed


def periodic_blur(gray: np.ndarray, radius: float) -> np.ndarray:
    """Gaussian blur with periodic (tile-wrapping) boundary padding so normals stay 100% seamless."""
    h, w = gray.shape
    pad = int(max(4, min(h // 4, round(radius * 3))))
    padded = np.pad(gray, ((pad, pad), (pad, pad)), mode="wrap")
    pil_g = Image.fromarray(np.clip(padded * 255.0, 0, 255).astype(np.uint8), mode="L")
    blurred = pil_g.filter(ImageFilter.GaussianBlur(radius=radius))
    out = np.asarray(blurred, dtype=np.float32) / 255.0
    return out[pad : pad + h, pad : pad + w]


def build_pbr_maps(albedo: np.ndarray, preset_name: str) -> tuple[Image.Image, Image.Image, Image.Image, Image.Image]:
    cfg = PRESETS[preset_name]

    # Perceived luminance height proxy (painterly bright planes = raised, darker crevices = recessed)
    lum = 0.299 * albedo[:, :, 0] + 0.587 * albedo[:, :, 1] + 0.114 * albedo[:, :, 2]

    # Multi-scale low-pass height: removes photo micro-noise, keeps chunky Dauntless brushstroke bevels
    h_fine = periodic_blur(lum, cfg["blur_fine"])
    h_broad = periodic_blur(lum, cfg["blur_broad"])
    height = 0.45 * h_fine + 0.55 * h_broad

    # Normalize height smoothly without clipping bright edge plateaus
    lo, hi = float(np.percentile(height, 0.5)), float(np.percentile(height, 99.5))
    height_n = np.clip((height - lo) / max(hi - lo, 1e-4), 0.0, 1.0)

    # Seamless periodic gradients for NormalMap (OpenGL / Roblox convention: +X right, +Y up)
    dx = (np.roll(height_n, -1, axis=1) - np.roll(height_n, 1, axis=1)) * 0.5 * cfg["normal_strength"] * 12.0
    dy = (np.roll(height_n, 1, axis=0) - np.roll(height_n, -1, axis=0)) * 0.5 * cfg["normal_strength"] * 12.0
    nz = np.ones_like(height_n)
    norm_len = np.sqrt(dx * dx + dy * dy + nz * nz)
    nx = (-dx / norm_len) * 0.5 + 0.5
    ny = (-dy / norm_len) * 0.5 + 0.5
    nz_n = (nz / norm_len) * 0.5 + 0.5
    normal_rgb = np.stack([nx, ny, nz_n], axis=2)

    # Stylized Roughness: recessed crevices are rougher/matte; raised brushstrokes/bevels catch soft light
    rough = cfg["rough_max"] - height_n * (cfg["rough_max"] - cfg["rough_min"])
    rough = np.clip(rough, 0.05, 0.98)

    # Metalness
    if cfg["metal_max"] > 0.0:
        metal = cfg["metal_min"] + height_n * (cfg["metal_max"] - cfg["metal_min"])
    else:
        metal = np.zeros_like(height_n)

    albedo_img = Image.fromarray(np.clip(albedo * 255.0, 0, 255).astype(np.uint8), mode="RGB")
    normal_img = Image.fromarray(np.clip(normal_rgb * 255.0, 0, 255).astype(np.uint8), mode="RGB")
    rough_img = Image.fromarray(np.clip(rough * 255.0, 0, 255).astype(np.uint8), mode="L")
    metal_img = Image.fromarray(np.clip(metal * 255.0, 0, 255).astype(np.uint8), mode="L")
    return albedo_img, normal_img, rough_img, metal_img


def main() -> None:
    if len(sys.argv) < 5:
        print("Usage: python forge_dauntless_pbr.py <input.png> <out_dir> <stem> <preset>")
        sys.exit(1)

    in_path = Path(sys.argv[1])
    out_dir = Path(sys.argv[2])
    stem = sys.argv[3]
    preset = sys.argv[4].lower()
    if preset not in PRESETS:
        raise ValueError(f"Unknown preset '{preset}'. Choose from: {list(PRESETS.keys())}")

    out_dir.mkdir(parents=True, exist_ok=True)
    src = Image.open(in_path)
    albedo = make_seamless_tile(src, target_size=1024)
    albedo_img, normal_img, rough_img, metal_img = build_pbr_maps(albedo, preset)

    paths = {
        "albedo": str(out_dir / f"{stem}_albedo.png"),
        "normal": str(out_dir / f"{stem}_normal.png"),
        "roughness": str(out_dir / f"{stem}_roughness.png"),
        "metalness": str(out_dir / f"{stem}_metalness.png"),
    }
    albedo_img.save(paths["albedo"], format="PNG", optimize=True)
    normal_img.save(paths["normal"], format="PNG", optimize=True)
    rough_img.save(paths["roughness"], format="PNG", optimize=True)
    metal_img.save(paths["metalness"], format="PNG", optimize=True)

    print(json.dumps({"ok": True, "stem": stem, "preset": preset, "maps": paths}, indent=2))


if __name__ == "__main__":
    main()
