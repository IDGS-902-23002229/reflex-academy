"""Convierte los perfiles renderizados por tools/weapon_icons_render.gd en íconos tipo silueta para el
selector de armas del HUD: cuerpo claro (el HUD lo pinta con el color de energía), líneas oscuras entre
piezas y un contorno oscuro para que se lea sobre fondos claros.

Uso: python3 tools/weapon_icons.py <carpeta_renders> ui/weapons
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

OUT = (256, 96)          # tamaño final (los renders vienen a 3x: 768 x 288)
OUTLINE_PX = 13          # grosor del contorno a 3x (impar)


def _blur(a: np.ndarray, r: float) -> np.ndarray:
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(r))).astype(float) / 255


def icon(src: Path) -> Image.Image:
    arr = np.asarray(Image.open(src).convert("RGBA")).astype(float) / 255
    a = arr[..., 3]
    rgb = arr[..., :3]
    lum = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    lum_s = _blur(lum, 1.6)
    gy, gx = np.gradient(lum_s)
    edge = np.clip((np.hypot(gx, gy) - 0.012) * 22.0, 0, 1)
    # borde interior de la silueta
    solid = Image.fromarray(((a > 0.5) * 255).astype(np.uint8))
    inner = np.clip(a - np.asarray(solid.filter(ImageFilter.MinFilter(5))).astype(float) / 255, 0, 1)
    tone = 0.80 + 0.16 * lum_s           # piezas negras ≈ 0.80, blancas ≈ 0.96
    tone = np.where(sat > 0.35, 1.0, tone)   # franjas de energía: lo más claro
    tone = tone * (1.0 - 0.62 * np.maximum(edge, inner * 0.8))
    ring = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).filter(
        ImageFilter.MaxFilter(OUTLINE_PX))).astype(float) / 255
    ring = _blur(ring, 1.0) * 0.85
    alpha = a + (1 - a) * ring
    dark = 0.06
    color = (tone * a + dark * (1 - a) * ring) / np.maximum(alpha, 1e-4)
    out = np.dstack([color, color, color, alpha])
    img = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA")
    return img.resize(OUT, Image.LANCZOS)


def main() -> None:
    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    dst.mkdir(parents=True, exist_ok=True)
    for f in sorted(src.glob("*.png")):
        icon(f).save(dst / f.name)
        print("ícono", dst / f.name)


if __name__ == "__main__":
    main()
