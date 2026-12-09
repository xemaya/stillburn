# The web cards (img/plates/*.png) are made from the app's plates on black with this:
#   python3 -I lab/plate-alpha.py <plate.jpg> <out.png> && pngquant --quality 70-90 --speed 1 -f -o img/plates/<key>.png <out.png>
# Plate on black -> the same light as an alpha image: a = max channel (with a toe that drops the
# JPEG noise in the black), rgb = rgb / a. Over any dark ground it looks like the plate "screened" on.
import sys
import numpy as np
from PIL import Image
src, dst = sys.argv[1], sys.argv[2]
im = np.asarray(Image.open(src).convert('RGB')).astype(np.float32) / 255
m = im.max(axis=2)
# The black is JPEG noise up to ~0.045: below that nothing at all, then a soft rise to the true value
# by 0.1, so no trace of the card's box is left on the page.
lo, hi = 0.05, 0.1
r = np.clip((m - lo) / (hi - lo), 0, 1)
a = m * r * r * (3 - 2 * r)
safe = np.maximum(m, 1e-4)[..., None]
rgb = np.clip(im / safe, 0, 1)
out = np.dstack([rgb, a[..., None]])
Image.fromarray((out * 255 + 0.5).astype(np.uint8), 'RGBA').save(dst)
