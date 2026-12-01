"""v1.4: texturas de detalle para la armadura (mapas normales y de rugosidad, repetibles).
Uso: python3 tools/gen_textures_v14.py textures/"""
import sys, os
import numpy as np
from PIL import Image, ImageFilter

OUT = sys.argv[1]
N = 512
rng = np.random.default_rng(7)


def tile_noise(scale, octaves=4):
    acc = np.zeros((N, N))
    amp = 1.0
    for o in range(octaves):
        k = scale * 2 ** o
        small = rng.normal(0, 1, (k, k))
        img = Image.fromarray(((small - small.min()) / (np.ptp(small) + 1e-9) * 255).astype(np.uint8))
        big = np.array(img.resize((N, N), Image.BICUBIC), float) / 255.0
        acc += big * amp
        amp *= 0.5
    return acc / acc.max()


def normal_from_height(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.dstack([-gx, gy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)


def panels(h, seams, depth, width):
    yy, xx = np.mgrid[0:N, 0:N]
    for (x0, y0, x1, y1) in seams:
        for x in (x0, x1):
            m = (np.abs(xx - x) < width) & (yy >= y0) & (yy <= y1)
            h[m] -= depth
        for y in (y0, y1):
            m = (np.abs(yy - y) < width) & (xx >= x0) & (xx <= x1)
            h[m] -= depth
    return h


def rivets(h, pts, r, height):
    yy, xx = np.mgrid[0:N, 0:N]
    for (x, y) in pts:
        d = np.sqrt((xx - x) ** 2 + (yy - y) ** 2)
        h += np.clip(1 - d / r, 0, 1) ** 2 * height
    return h


# Armadura: paneles grandes, ranuras finas, tornillos y micro-rayones
h = tile_noise(8, 3) * 0.08
seams = [(16, 16, 250, 250), (262, 16, 496, 120), (262, 132, 496, 250), (16, 262, 180, 496), (192, 262, 496, 496)]
h = panels(h, seams, 0.6, 2.2)
pts = []
for (x0, y0, x1, y1) in seams:
    for (x, y) in ((x0 + 10, y0 + 10), (x1 - 10, y0 + 10), (x0 + 10, y1 - 10), (x1 - 10, y1 - 10)):
        pts.append((x, y))
h = rivets(h, pts, 4.5, 0.5)
scratches = np.zeros((N, N))
for _ in range(90):
    x, y = rng.integers(0, N, 2)
    ang = rng.uniform(0, np.pi)
    ln = rng.integers(8, 40)
    for t in range(ln):
        xi = int(x + np.cos(ang) * t) % N
        yi = int(y + np.sin(ang) * t) % N
        scratches[yi, xi] = 1.0
h -= scratches * 0.05
hs = np.array(Image.fromarray((np.clip(h - h.min(), 0, None) / np.ptp(h) * 255).astype(np.uint8)).filter(
    ImageFilter.GaussianBlur(0.8)), float) / 255.0
Image.fromarray(normal_from_height(hs, 6.0)).save(os.path.join(OUT, "armor_normal.png"))
rough = 0.5 + tile_noise(16, 3) * 0.35 + scratches * 0.25
Image.fromarray((np.clip(rough, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6)).save(
    os.path.join(OUT, "armor_rough.png"))
# Metal: cepillado fino
hb = np.zeros((N, N))
for row in range(N):
    hb[row, :] = rng.normal(0, 1)
hb = np.array(Image.fromarray(((hb - hb.min()) / np.ptp(hb) * 255).astype(np.uint8)).filter(
    ImageFilter.GaussianBlur(1.2)), float) / 255.0 * 0.4 + tile_noise(32, 2) * 0.2
Image.fromarray(normal_from_height(hb, 2.0)).save(os.path.join(OUT, "metal_normal.png"))
print("ok")
