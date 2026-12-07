"""Turn the raw rubbings (off-white on black) into paper-coloured images whose
alpha is the rubbing's brightness. Usage: process_compass.py <raw_dir> <out_dir>"""
import sys, os
import numpy as np
from PIL import Image

raw, out = sys.argv[1], sys.argv[2]
PAPER = (243, 239, 230)

def lum(name):
    path = next(p for p in (os.path.join(raw, name + ext) for ext in ('.png', '.jpg')) if os.path.exists(p))
    return np.asarray(Image.open(path).convert('L')).astype(np.float32)

def circle(a):
    ys, xs = np.nonzero(a > 60)
    return (xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2, ((xs.max() - xs.min()) + (ys.max() - ys.min())) / 4

def sample(a, x, y):
    """Bilinear sample of a at float coords."""
    h, w = a.shape
    x = np.clip(x, 0, w - 1.001); y = np.clip(y, 0, h - 1.001)
    x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int)
    fx = x - x0; fy = y - y0
    return (a[y0, x0] * (1 - fx) * (1 - fy) + a[y0, x0 + 1] * fx * (1 - fy)
            + a[y0 + 1, x0] * (1 - fx) * fy + a[y0 + 1, x0 + 1] * fx * fy)

def polar(n):
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    dx, dy = xx - (n - 1) / 2, yy - (n - 1) / 2
    return np.hypot(dx, dy) / (n / 2), np.arctan2(dy, dx)

def save(alpha, name, levels=40):
    a = np.clip(alpha, 0, 1)
    a = np.round(a * levels) / levels          # fewer levels: grain needs no more, and it packs far smaller
    n = a.shape[0]
    rgba = np.zeros((n, n, 4), np.uint8)
    rgba[..., 0], rgba[..., 1], rgba[..., 2] = PAPER
    rgba[..., 3] = (a * 255).astype(np.uint8)
    path = os.path.join(out, name + '.png')
    Image.fromarray(rgba, 'RGBA').save(path, optimize=True)
    print(name, n, os.path.getsize(path) // 1024, 'KB')

def tone(v, lo=14, hi=215, gamma=0.9):
    return np.clip((v - lo) / (hi - lo), 0, 1) ** gamma

# Twelve roundels: crop to the roundel, keep its rim.
for b in 'rat ox tiger rabbit dragon snake horse goat monkey rooster dog pig'.split():
    a = lum('zodiac-' + b)
    cx, cy, ro = circle(a)
    n = 340
    r, th = polar(n)
    v = sample(a, cx + r * ro * np.cos(th), cy + r * ro * np.sin(th))
    alpha = tone(v) * np.clip((1.0 - r) * n / 2, 0, 1)
    save(alpha, 'zodiac-' + b)

# Star disc: drop its own rim, the band's inner rim is the edge.
a = lum(sys.argv[3] if len(sys.argv) > 3 else 'star-disc-1')
cx, cy, ro = circle(a)
n = 900
r, th = polar(n)
keep = 0.925                                   # fraction of the raw radius shown
v = sample(a, cx + r * keep * ro * np.cos(th), cy + r * keep * ro * np.sin(th))
alpha = tone(v, lo=10, hi=190, gamma=0.8) * np.clip((1.0 - r) / 0.03, 0, 1)
save(alpha, 'star-disc')

# Ring band: widen it by moving the inner rim inward (radial remap).
a = lum(sys.argv[4] if len(sys.argv) > 4 else 'wheel-band-2')
cx, cy, ro = circle(a)
n = 1200
r, th = polar(n)
R = ro + 4                                     # raw px shown at the image edge
ro_px = r * R
shift = 52.0
in_lo, in_hi, mid_hi = 385.0, 440.0, 560.0     # raw radii: inner rim zone, start of outer zone
src = np.where(ro_px >= mid_hi, ro_px,
      np.where(ro_px >= in_hi - shift,
               in_hi + (ro_px - (in_hi - shift)) * (mid_hi - in_hi) / (mid_hi - in_hi + shift),
               ro_px + shift))
v = sample(a, cx + src * np.cos(th), cy + src * np.sin(th))
alpha = tone(v, lo=34, hi=235, gamma=1.55)
alpha[ro_px < in_lo - shift - 6] = 0
save(alpha, 'wheel-band')
print('ratios of wheel radius: outer rim', 600 / R, 'inner rim', (412 - shift) / R, 'band mid', ((in_hi - shift + 0) + 585) / 2 / R)
