// Lab only: the painted light layers the rejected lights were drawn from, kept so the validator's
// negative control (fixtures/boxed-stars.js) still renders. The app no longer uses them: every
// guardian's light now comes out of its card's own engraving (js/lights/seep.js).


/**
 * Each guardian's light is painted (lab/fixtures/<key>-1.jpg and -2.jpg, light on black, drawn with
 * 'lighter'); the modules only decide how it arrives, lives and goes. The layers were made around the
 * card at this place and size, so they are drawn wherever the card is on screen, at its scale.
 */
export const LAYER = { w: 1024, h: 1536, card: { x: 232, y: 333, w: 560, h: 750 } };

/** Where to draw a layer so its card lines up with `rect`; also maps a point given in layer pixels. */
export function placeLayer(rect) {
  const s = rect.width / LAYER.card.w;
  const x = rect.left - LAYER.card.x * s;
  const y = rect.top - LAYER.card.y * s;
  return { x, y, w: LAYER.w * s, h: LAYER.h * s, s, at: (px, py) => ({ x: x + px * s, y: y + py * s }) };
}

const cache = new Map();
/** Load a guardian's two layers once; resolves to the images that loaded (possibly none). */
export function loadLayers(key) {
  if (!cache.has(key)) {
    cache.set(key, Promise.all([1, 2].map((n) => new Promise((resolve) => {
      const img = new Image();
      img.decoding = 'async';
      img.onload = () => {
        try { resolve(toLight(img)); } catch (e) { console.warn(e); resolve(null); }
      };
      img.onerror = () => resolve(null);
      img.src = `/lab/fixtures/${key}-${n}.jpg`;
    }))).then((imgs) => {
      const ok = imgs.filter(Boolean);
      if (!ok.length) cache.delete(key); // a network blip should not cost the next try
      return ok;
    }));
  }
  return cache.get(key);
}

/**
 * Light painted on black, turned into light on nothing: alpha is how bright a pixel is, so the black
 * leaves the screen beneath untouched. Done once per image, when it loads.
 */
function toLight(img) {
  const c = document.createElement('canvas');
  c.width = img.naturalWidth;
  c.height = img.naturalHeight;
  const x = c.getContext('2d', { willReadFrequently: true });
  if (!x || !img.naturalWidth) return null;
  x.drawImage(img, 0, 0);
  const d = x.getImageData(0, 0, c.width, c.height);
  const px = d.data;
  for (let i = 0; i < px.length; i += 4) {
    const m = Math.max(px[i], px[i + 1], px[i + 2]);
    if (m < 3) { px[i + 3] = 0; continue; }
    const k = 255 / m;
    px[i] *= k;
    px[i + 1] *= k;
    px[i + 2] *= k;
    px[i + 3] = m;
  }
  // Read once, drawn every frame: hand back a GPU-friendly copy, not the CPU-backed canvas we read from.
  const out = document.createElement('canvas');
  out.width = c.width;
  out.height = c.height;
  const o = out.getContext('2d');
  if (!o) return null;
  o.putImageData(d, 0, 0);
  return out;
}


/** Draw a layer image placed at `p`, optionally scaled about a point (for a breath or a reach). */
export function drawLayer(b, img, p, alpha = 1, scale = 1, about = null) {
  if (!img || alpha <= 0.003) return;
  b.globalAlpha = Math.min(1, alpha);
  if (scale === 1 || !about) { b.drawImage(img, p.x, p.y, p.w, p.h); return; }
  b.save();
  b.translate(about.x, about.y);
  b.scale(scale, scale);
  b.translate(-about.x, -about.y);
  b.drawImage(img, p.x, p.y, p.w, p.h);
  b.restore();
}
