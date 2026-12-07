"""Build the Sanctuary's bundled objects from the archived raws.

    python3 -I assets/shrine/process_shrine.py assets/shrine/raw <out-dir>

censer-1 -> censer.png   the incense burner with its stick, cut out of its black
                         ground (the app adds a glow to the ember)
seal-1   -> seal.png     the cinnabar seal, cut to its circle
"""
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

raw, out = sys.argv[1:3]


def bbox_of(img, floor=30):
    return img.convert("L").point(lambda v: 255 if v > floor else 0).getbbox()


# Censer: alpha from brightness, so the black ground drops out with a soft edge.
censer = Image.open(f"{raw}/censer-1.jpg").convert("RGB")
r, g, b = censer.split()
peak = ImageChops.lighter(ImageChops.lighter(r, g), b)
alpha = peak.point(lambda v: max(0, min(255, int((v - 10) * 255 / 26))))
left, top, right, bottom = bbox_of(censer)
# The body starts where the object first becomes wide; keep a short stick above it.
grey = censer.convert("L").point(lambda v: 255 if v > 30 else 0)
row_width = lambda y: (lambda bb: 0 if bb is None else bb[2] - bb[0])(grey.crop((left, y, right, y + 1)).getbbox())
rim = next(y for y in range(top, bottom) if row_width(y) > (right - left) * 0.5)
# The whole stick is kept: the censers stand at the two sides of the card,
# where a tall stick is in nobody's way.
box = (left - 6, top - 6, right + 6, bottom + 4)
cut = censer.crop(box).convert("RGBA")
cut.putalpha(alpha.crop(box))
cut = cut.resize((300, round(cut.height * 300 / cut.width)), Image.LANCZOS)
cut.save(f"{out}/censer.png")
print(f"censer {cut.size}, stick is {(rim - top) / (bottom - top):.3f} of the height")

# Seal: a circle, inset a little so none of the black ground is kept.
seal = Image.open(f"{raw}/seal-1.jpg").convert("RGB")
l, t, r_, b_ = bbox_of(seal, 40)
cx, cy = (l + r_) / 2, (t + b_) / 2
rad = min(r_ - l, b_ - t) / 2 - 5
mask = Image.new("L", seal.size, 0)
ImageDraw.Draw(mask).ellipse((cx - rad, cy - rad, cx + rad, cy + rad), fill=255)
mask = mask.filter(ImageFilter.GaussianBlur(1.6))
seal = seal.convert("RGBA")
seal.putalpha(mask)
seal = seal.crop((int(cx - rad - 3), int(cy - rad - 3), int(cx + rad + 3), int(cy + rad + 3)))
seal = seal.resize((240, 240), Image.LANCZOS)
seal.save(f"{out}/seal.png")
print("seal", seal.size)
