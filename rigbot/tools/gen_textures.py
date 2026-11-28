"""Tileable room textures for the Backrooms levels (generated, so no licensing questions).
Run:  python tools/gen_textures.py   (writes assets/textures/room/*.png)
Wall UVs are 1 m per tile, floor UVs are 2 m per tile (see the Blender room kit).
"""
import os
import zlib
import struct
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "textures", "room")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(3)


def save_png(name, rgb):
    rgb = np.clip(rgb * 255 + 0.5, 0, 255).astype(np.uint8)
    h, w, c = rgb.shape
    raw = b"".join(b"\x00" + rgb[y].tobytes() for y in range(h))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2 if c == 3 else 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    open(os.path.join(OUT, name + ".png"), "wb").write(png)


def tile_noise(n, scale, octaves=4):
    """Seamless value noise: sum of random periodic grids upsampled with wraparound."""
    out = np.zeros((n, n))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        cells = max(2, int(scale * 2 ** o))
        g = rng.uniform(-1, 1, (cells, cells))
        idx = np.arange(n) * cells / n
        i0 = np.floor(idx).astype(int) % cells
        i1 = (i0 + 1) % cells
        f = idx - np.floor(idx)
        f = f * f * (3 - 2 * f)
        rows = g[i0][:, i0] * (1 - f)[None, :] + g[i0][:, i1] * f[None, :]
        rows1 = g[i1][:, i0] * (1 - f)[None, :] + g[i1][:, i1] * f[None, :]
        out += amp * (rows * (1 - f)[:, None] + rows1 * f[:, None])
        total += amp
        amp *= 0.5
    return out / total


def hexrgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


N = 512
yy, xx = np.mgrid[0:N, 0:N] / N

# Wallpaper (1 m tile): mono-yellow with faint vertical stripes and a small diamond motif, slightly stained.
base = hexrgb("#C8B560")
stripe = 0.5 + 0.5 * np.cos(2 * np.pi * xx * 8)
dia = (np.abs(((xx * 8) % 1) - 0.5) + np.abs(((yy * 8) % 1) - 0.5)) < 0.12
wp = base[None, None, :] * (0.94 + 0.05 * stripe[..., None])
wp[dia] *= 0.9
stain = tile_noise(N, 3, 3)
wp *= (1.0 - 0.07 * np.clip(stain, 0, 1))[..., None]
wp *= (0.97 + 0.03 * tile_noise(N, 40, 2))[..., None]
save_png("wallpaper", wp)

# Damp carpet (2 m tile): beige fibre noise + darker damp blotches.
cb = hexrgb("#8F7F52")
fib = tile_noise(N, 120, 2)
damp = np.clip(tile_noise(N, 2.5, 3) * 1.6, 0, 1)
cp = cb[None, None, :] * (0.92 + 0.12 * fib[..., None])
cp *= (1.0 - 0.22 * damp)[..., None]
save_png("carpet", cp)

# Pool tile (2 m tile = 8 x 8 tiles of 25 cm): white-cyan tiles with grout.
tb = hexrgb("#EEF3F2")
g = ((xx * 8) % 1 < 0.04) | ((yy * 8) % 1 < 0.04)
pt = np.tile(tb, (N, N, 1)) * (0.96 + 0.04 * tile_noise(N, 8, 1))[..., None]
pt[g] = hexrgb("#9FB9BE")
save_png("pool_tile", pt)

# Small wall tile (1 m tile = 6 x 6)
g2 = ((xx * 6) % 1 < 0.05) | ((yy * 6) % 1 < 0.05)
wt = np.tile(hexrgb("#F4F8F7"), (N, N, 1)) * (0.97 + 0.03 * tile_noise(N, 6, 1))[..., None]
wt[g2] = hexrgb("#A9C3C6")
save_png("wall_tile", wt)

# Concrete (2 m tile): grey speckle + slab seams + oil stains.
cc = hexrgb("#7A7872")
spk = tile_noise(N, 90, 2)
ct = cc[None, None, :] * (0.9 + 0.12 * spk[..., None] + 0.06 * tile_noise(N, 4, 3)[..., None])
seam = ((xx * 2) % 1 < 0.006) | ((yy * 2) % 1 < 0.006)
ct[seam] *= 0.7
oil = np.clip(tile_noise(N, 3, 2) * 2 - 0.6, 0, 1)
ct *= (1.0 - 0.3 * oil)[..., None]
save_png("concrete", ct)

# Hazard stripes (1 x 0.25 m strip; repeats along U)
hz = np.zeros((128, 512, 3))
hy, hx = np.mgrid[0:128, 0:512]
band = ((hx + hy) // 32) % 2 == 0
hz[band] = hexrgb("#F2C21E")
hz[~band] = hexrgb("#1A1712")
save_png("hazard", hz)
print("textures ->", sorted(os.listdir(OUT)))
