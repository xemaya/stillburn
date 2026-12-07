"""Build the book's bundled art from the archived raws.

    python3 -I assets/book/process_book.py assets/book/raw <out-dir>

cover-1 -> book-cover.jpg   the closed book's front board (900 px wide). The raw
                            is oxblood leather; it is re-dyed black here, and
                            the gilt tooling and brass corners are left as
                            they are
page-1  -> page-paper.jpg   the dyed paper every page is laid on (portrait)

Prints where the cover's empty lacquer circle sits, as fractions of the
cover's width and height; BookCover.swift places the gilt wheel there.
"""
import sys
import numpy as np
from PIL import Image, ImageEnhance

raw, out = sys.argv[1:3]

cover = Image.open(f"{raw}/cover-1.jpg").convert("RGB")
cover = cover.resize((900, round(cover.height * 900 / cover.width)), Image.LANCZOS)


def dye_black(img):
    """Leather is red (little green for its red); gilt and brass are not.
    Red gives way to a blue-black that keeps the grain and the sheen."""
    px = np.asarray(img).astype(np.float32) / 255
    r, g = px[..., 0], px[..., 1]
    gilt = np.clip((g / (r + 1e-3) - 0.45) / 0.17, 0, 1)
    gilt = gilt * gilt * (3 - 2 * gilt)
    grain = px.max(axis=-1) ** 1.15 * 0.34
    leather = np.stack([grain * 0.92, grain * 0.97, grain * 1.1], axis=-1)
    mixed = px * gilt[..., None] + leather * (1 - gilt[..., None])
    return Image.fromarray((np.clip(mixed, 0, 1) * 255).astype(np.uint8))


dye_black(cover).save(f"{out}/book-cover.jpg", quality=88)

# The lacquer circle: the dark region around the centre of the cover.
grey = cover.convert("L")
w, h = grey.size
px = grey.load()
cy = h // 2
dark = lambda x, y: px[x, y] < 34
left = next(x for x in range(w // 2, 0, -1) if not dark(x, cy))
right = next(x for x in range(w // 2, w) if not dark(x, cy))
cx = (left + right) // 2
top = next(y for y in range(cy, 0, -1) if not dark(cx, y))
bottom = next(y for y in range(cy, h) if not dark(cx, y))
print(f"cover {w}x{h}  aspect {w / h:.4f}")
print(f"circle centre x {cx / w:.4f}  y {(top + bottom) / 2 / h:.4f}")
print(f"circle radius {(right - left) / 2 / w:.4f} of width (horizontal), {(bottom - top) / 2 / w:.4f} (vertical)")

page = Image.open(f"{raw}/page-1.jpg").convert("RGB").rotate(90, expand=True)
page = page.resize((800, 1200), Image.LANCZOS)
page = ImageEnhance.Brightness(page).enhance(0.8)
page.save(f"{out}/page-paper.jpg", quality=84)
