"""Cut the raw photo of a blank sheet (on black) into the Ward's paper: cropped
to the sheet, black made transparent, fitted to the app's 0.46 : 1 sheet.
Usage: process_ward.py <raw_image> <out_png>"""
import sys
import numpy as np
from PIL import Image, ImageFilter

src, out = sys.argv[1], sys.argv[2]
im = Image.open(src).convert('RGB')
lum = np.asarray(im.convert('L')).astype(np.float32)
ys, xs = np.nonzero(lum > 60)
box = (xs.min() - 6, ys.min() - 6, xs.max() + 7, ys.max() + 7)
im = im.crop(box)
lum = np.asarray(im.convert('L')).astype(np.float32)
alpha = Image.fromarray((np.clip((lum - 30) / 60, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))
# Inside the sheet nothing is see-through, however dark a fibre is.
solid = Image.fromarray(((lum > 60) * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(9))
alpha = Image.fromarray(np.maximum(np.asarray(alpha), np.asarray(solid)))
# Pull the sheet's colour part of the way to the palette's paper (#F3EFE6): the
# raw sheet is yellower than anything else in the app.
rgb = np.asarray(im).astype(np.float32)
inside = lum > 60
mean = rgb[inside].mean(axis=0)
toned = rgb / mean * np.array([243, 239, 230], np.float32)
im = Image.fromarray(np.clip(rgb * 0.58 + toned * 0.42, 0, 255).astype(np.uint8))
im.putalpha(alpha)
h = 1200
im = im.resize((round(h * 0.46), h), Image.LANCZOS)
im.save(out, optimize=True)
print(out, im.size, 'from sheet', box[2] - box[0], 'x', box[3] - box[1])
