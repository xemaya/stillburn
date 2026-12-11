# Validator for a guardian's appearing light (see docs/design/appearing-light-sop.md).
#
#   python3 -I lab/check_light.py <key> [--mod /lab/trial.js] [--out DIR] [--keep]
#   python3 -I lab/check_light.py selftest      the approved lights pass, the two fixtures fail
#
# Needs the server on :5280. Renders the appearing over a grid of moments twice, with the light and
# without it (the card alone, at the same moment of its own fade), so the light itself is the
# difference. Then it measures what the owner has ruled on, and prints PASS / WARN / FAIL per check.
# Exit status 1 if anything FAILs. Writes DIR/report.json and two sheets to look at:
#   DIR/<key>-light.png   the light alone, four times brighter, at eight moments
#   DIR/<key>-darks.png   the frames with the darks stretched, where any box would show
import argparse
import json
import os
import re
import subprocess
import sys

import numpy as np
from PIL import Image

WEB = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GRID = [round(0.06 + 0.04 * i, 2) for i in range(24)] + [0.98, 1.0]

# Thresholds, calibrated on the approved lights (manjushri, akasagarbha) and on the rejected boxed
# one (lab/fixtures/boxed-stars.js). Levels are 0..255 of luminance.
T = {
    'edge_jump': 2.0,        # a step in the light across the card's box edge, averaged along a side
    'edge_ratio': 1.8,       # ... that is this much sharper than the light's own slope beside it
    'band_d2': 2.6,          # a straight line of light parallel to the box (row/column profile kink)
    'brow_mean': 14.0,       # light within 8px of the brow, at most
    'face_light': 20.0,      # light over the face, mean, at most
    'face_lum': 80.0,        # the face itself (card plus light), mean, at most, unless the card's own is paler
    'hot_share': 0.0015,     # share of the card's area at >= 250, at most
    'end_mean': 0.35,        # light left at the very end, mean over the screen
    'end_max': 24.0,         # ... and at its brightest pixel
    'lines_min': 2.0,        # at the peak, median light on the engraving's lines, at least (gold in the cuts)
    'gaps_max': 1.5,         # ... and median light in the dark between them inside the arch, at most (no panel)
    'flat_max': 6.0,         # ... and median light on the broad pale shapes (pillars, robes, a lion), at most
    'flat_ratio': 0.55,      # ... and that over the light on the fine lines, at most (no sepia wash)
    'halo': 1.5,             # at the peak, light just outside the art, mean (WARN only)
    'pop': 0.45,             # largest jump in total light between grid steps / the peak (WARN only)
    # ms per frame on the CPU in the headless renderer, which draws in software: about ten times what
    # desktop Chrome takes (the approved lights measure 3.9 and 6.6 here, 0.3-0.6 there).
    'bench_median': 9.0,
    'bench_p90': 15.0,
}


def lum(a):
    return a[..., 0] * 0.3 + a[..., 1] * 0.59 + a[..., 2] * 0.11


def load(path):
    return np.asarray(Image.open(path).convert('RGB')).astype(np.float32)


def shift_max(m, r):
    out = m.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy > r * r:
                continue
            out = np.maximum(out, np.roll(np.roll(m, dy, 0), dx, 1))
    return out


def erode(m, r):
    out = m.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy <= r * r:
                out &= np.roll(np.roll(m, dy, 0), dx, 1)
    return out


def render(key, out, query, tag, times):
    env = dict(os.environ, LAB_QUERY=query, LAB_TAG=tag)
    subprocess.run(['node', os.path.join(WEB, 'lab', 'shoot.mjs'), key, out, *[str(t) for t in times]],
                   check=True, env=env, stdout=subprocess.DEVNULL)


def static_checks(key, mod):
    path = os.path.join(WEB, mod.lstrip('/')) if mod else os.path.join(WEB, 'js', 'lights', f'{key}.js')
    src = open(path, encoding='utf-8').read()
    res = []
    code = re.sub(r'//[^\n]*', '', src)
    ms = re.search(r'export const ms\s*=\s*(\d+)', code)
    res.append(('static.point', 'FAIL' if not re.search(r'export const point\s*=\s*false', code) else 'PASS',
                'exports point = false (no point of light at the brow)'))
    res.append(('static.plate', 'FAIL' if not re.search(r'export const plate\s*=\s*true', code) else 'PASS',
                'exports plate = true (draws from the engraving)'))
    ok_ms = ms and 6000 <= int(ms.group(1)) <= 7600
    res.append(('static.ms', 'PASS' if ok_ms else 'FAIL', f'ms {ms.group(1) if ms else "missing"} within 6000..7600'))
    old = re.search(r'\b(loadLayers|drawLayer|placeLayer|layers)\b', code)
    res.append(('static.layers', 'FAIL' if old else 'PASS', 'no painted layers (they were cut to the card box)'))
    rnd = 'Math.random(' in code
    res.append(('static.random', 'FAIL' if rnd else 'PASS', 'no Math.random(): the same light every time (seed it)'))
    cjk = re.search(r'[㐀-鿿]', src)
    res.append(('static.cjk', 'FAIL' if cjk else 'PASS', 'no Chinese characters in the source'))
    png = os.path.join(WEB, 'img', 'plates', f'{key}.png')
    if os.path.exists(png):
        a = np.asarray(Image.open(png).convert('RGBA'))[..., 3]
        corners = np.concatenate([a[:40, :40].ravel(), a[:40, -40:].ravel(), a[-40:, :40].ravel(), a[-40:, -40:].ravel()])
        ok = corners.max() <= 10 and corners.mean() < 0.5
        res.append(('static.card', 'PASS' if ok else 'FAIL', f'card art has no ground (corner alpha max {int(corners.max())}, mean {corners.mean():.2f})'))
    else:
        res.append(('static.card', 'FAIL', f'missing {png}'))
    return res


SELFTEST = [
    # (name, key, module, expected verdict, checks that must FAIL)
    ('manjushri', 'manjushri', None, 'PASS', []),
    ('akasagarbha', 'akasagarbha', None, 'PASS', []),
    ('boxed', 'akasagarbha', '/lab/fixtures/boxed-stars.js', 'FAIL', ['box.edge', 'box.band', 'brow', 'grooves']),
    ('washed', 'manjushri', '/lab/fixtures/washed.js', 'FAIL', ['wash']),
]


def selftest(out):
    ok = True
    for name, key, mod, want, must in SELFTEST:
        d = os.path.join(out, name)
        cmd = [sys.executable, '-I', os.path.abspath(__file__), key, '--out', d] + (['--mod', mod] if mod else [])
        got = 'PASS' if subprocess.run(cmd, stdout=subprocess.DEVNULL).returncode == 0 else 'FAIL'
        failed = {r['check'] for r in json.load(open(os.path.join(d, 'report.json')))['results'] if r['verdict'] == 'FAIL'}
        missing = [m for m in must if m not in failed]
        good = got == want and not missing
        ok &= good
        print(f'{"ok " if good else "BAD"}  {name:12} {got} (want {want})' + (f'; did not catch {missing}' if missing else ''))
    print('selftest passed' if ok else 'selftest FAILED: the thresholds no longer tell the approved lights from the rejected')
    sys.exit(0 if ok else 1)


def main():
    if len(sys.argv) > 1 and sys.argv[1] == 'selftest':
        selftest(sys.argv[2] if len(sys.argv) > 2 else '/tmp/check-selftest')
    ap = argparse.ArgumentParser()
    ap.add_argument('key')
    ap.add_argument('--mod', default=None, help='a module under trial, e.g. /lab/trial-acala.js')
    ap.add_argument('--out', default=None)
    ap.add_argument('--keep', action='store_true', help='reuse frames already rendered in --out')
    o = ap.parse_args()
    key = o.key
    out = o.out or os.path.join('/tmp', f'check-{key}')
    os.makedirs(out, exist_ok=True)
    q = 'check=1' + (f'&mod={o.mod}' if o.mod else '')
    results = static_checks(key, o.mod)

    have = lambda t, tag: os.path.exists(os.path.join(out, f'{key}-{t}{tag}.png'))
    if not (o.keep and all(have(t, '') and have(t, '-base') for t in GRID)):
        render(key, out, q, '', GRID)
        render(key, out, q + '&light=0', '-base', GRID)
    render(key, out, q + '&bench=1', '-bench', [0.5])
    info = json.load(open(os.path.join(out, f'{key}-info.json')))['geom']
    bench = json.load(open(os.path.join(out, f'{key}-bench-info.json'))).get('bench')

    W, H = int(info['w']), int(info['h'])
    r = info['rect']
    L0, T0 = int(round(r['left'])), int(round(r['top']))
    RW, RH = int(round(r['width'])), int(round(r['height']))
    R0, B0 = L0 + RW, T0 + RH
    # The art's own alpha, where it sits on the screen.
    art = np.zeros((H, W), np.float32)
    pa = Image.open(os.path.join(WEB, 'img', 'plates', f'{key}.png')).convert('RGBA').resize((RW, RH), Image.BILINEAR)
    art[T0:B0, L0:R0] = np.asarray(pa)[..., 3].astype(np.float32) / 255
    lines = art > 0.5
    # The broad pale shapes (deep inside solid art) against the fine cut lines around them.
    solid = art > 0.55
    flats = erode(solid, 1)
    fine = solid & ~flats
    near_art = shift_max((art > 0.03).astype(np.uint8), 2) > 0
    # The dark inside the arch, where a wash would show (the same gate on every card).
    gaps = np.zeros_like(lines)
    gaps[T0 + int(0.22 * RH):T0 + int(0.95 * RH), L0 + int(0.16 * RW):L0 + int(0.84 * RW)] = True
    gaps &= ~near_art
    night = ~near_art
    halo_band = (shift_max((art > 0.03).astype(np.uint8), 30) > 0) & ~(shift_max((art > 0.03).astype(np.uint8), 6) > 0)
    outside = np.ones((H, W), bool)
    outside[T0:B0, L0:R0] = False
    halo_band &= outside
    yy, xx = np.mgrid[0:H, 0:W]
    bx, by = info['brow']['x'], info['brow']['y']
    brow = (xx - bx) ** 2 + (yy - by) ** 2 <= 64
    (e1, e2) = info['eyes']
    s = max(6.0, abs(e2['x'] - e1['x']))
    fc = ((e1['x'] + e2['x']) / 2, (e1['y'] + e2['y']) / 2 + 0.45 * s)
    face = ((xx - fc[0]) / (1.25 * s)) ** 2 + ((yy - fc[1]) / (1.7 * s)) ** 2 <= 1
    card = np.zeros((H, W), bool)
    card[max(0, T0 - 30):min(H, B0 + 30), max(0, L0 - 30):min(W, R0 + 30)] = True

    frames = {}
    for t in GRID:
        f = load(os.path.join(out, f'{key}-{t}.png'))
        b = load(os.path.join(out, f'{key}-{t}-base.png'))
        frames[t] = (f, np.clip(f - b, 0, None))
    Ls = {t: lum(l) for t, (f, l) in frames.items()}
    energy = {t: float(Ls[t][card].mean()) for t in GRID}
    peak_t = sorted(GRID, key=lambda t: -energy[t])[:3]

    # Box: a step in the light right at the card's edges, or a straight line of light beside them.
    worst_edge, worst_band = (0, None, None), (0, None, None)
    for t in GRID:
        L = Ls[t]
        if energy[t] < 0.3:
            continue
        # Profiles across each edge, on the night only (never on the art), as medians (a star is not a box).
        def med(vals, keep):
            v = vals[keep]
            return float(np.median(v)) if v.size > 8 else 0.0
        xs = slice(L0 + RW // 10, R0 - RW // 10)
        ys = slice(T0 + RH // 10, B0 - RH // 10)
        sides = {
            'top': lambda d: med(L[T0 - d, xs], night[T0 - d, xs]),
            'bottom': lambda d: med(L[B0 - 1 + d, xs], night[B0 - 1 + d, xs]),
            'left': lambda d: med(L[ys, L0 - d], night[ys, L0 - d]),
            'right': lambda d: med(L[ys, R0 - 1 + d], night[ys, R0 - 1 + d]),
        }
        for name, P in sides.items():
            o1 = (P(1) + P(2)) / 2
            i1 = (P(-1) + P(-2)) / 2
            o2 = (P(5) + P(6)) / 2
            i2 = (P(-5) + P(-6)) / 2
            jump = abs(o1 - i1)
            slope = (abs(o2 - o1) + abs(i1 - i2)) / 2
            score = jump - T['edge_ratio'] * slope
            if jump > T['edge_jump'] and score > worst_edge[0]:
                worst_edge = (score, t, f'{name} edge: step {jump:.1f} against slope {slope:.1f}')
        # Rows above and below, columns beside: a kink in the mean profile is a straight line of light.
        def rowp(y0, y1):
            return [med(L[y, L0:R0], night[y, L0:R0]) for y in range(max(0, y0), min(H, y1))]
        def colp(x0, x1):
            return [med(L[T0:B0, x], night[T0:B0, x]) for x in range(max(0, x0), min(W, x1))]
        rows = rowp(T0 - 50, T0 - 3) + [None] + rowp(B0 + 3, B0 + 50)
        cols = colp(L0 - 50, L0 - 3) + [None] + colp(R0 + 3, R0 + 50)
        for prof, what in ((rows, 'row'), (cols, 'column')):
            for i in range(1, len(prof) - 1):
                a, m, c = prof[i - 1], prof[i], prof[i + 1]
                if None in (a, m, c):
                    continue
                d2 = abs(a - 2 * m + c)
                if d2 > worst_band[0]:
                    worst_band = (d2, t, f'a straight {what} of light beside the card ({d2:.1f})')
    results.append(('box.edge', 'FAIL' if worst_edge[0] > 0 else 'PASS',
                    worst_edge[2] + f' at t={worst_edge[1]}' if worst_edge[1] is not None else 'no step at the card box edges'))
    results.append(('box.band', 'FAIL' if worst_band[0] > T['band_d2'] else 'PASS',
                    (worst_band[2] + f' at t={worst_band[1]}') if worst_band[1] is not None else 'no straight lines'))

    brow_max = max(float(Ls[t][brow].mean()) for t in GRID)
    results.append(('brow', 'FAIL' if brow_max > T['brow_mean'] else 'PASS', f'light at the brow, mean at most {brow_max:.1f} (<= {T["brow_mean"]})'))
    face_light = max(float(Ls[t][face].mean()) for t in GRID)
    face_lum = max(float(lum(frames[t][0])[face].mean()) for t in GRID)
    # Some cards carve the face pale (Infinite Light, Great Strength): then it may not get paler than
    # the card's own at the end by more than a little.
    own = float(lum(load(os.path.join(out, f'{key}-1.0-base.png')))[face].mean())
    face_cap = max(T['face_lum'], own + 10)
    results.append(('face.light', 'FAIL' if face_light > T['face_light'] else 'PASS', f'light over the face, mean at most {face_light:.1f} (<= {T["face_light"]})'))
    results.append(('face.dark', 'FAIL' if face_lum > face_cap else 'PASS', f'the face stays readable, mean at most {face_lum:.1f} (<= {face_cap:.0f}; the card\'s own {own:.0f})'))
    hot = max(float((lum(frames[t][0])[card] >= 250).mean()) for t in GRID)
    results.append(('hot', 'FAIL' if hot > T['hot_share'] else 'PASS', f'clipped share of the card at most {hot * 100:.3f}% (<= {T["hot_share"] * 100:.2f}%)'))
    end_mean = float(Ls[1.0].mean())
    end_max = float(Ls[1.0].max())
    ok_end = end_mean <= T['end_mean'] and end_max <= T['end_max']
    results.append(('end', 'PASS' if ok_end else 'FAIL', f'at the end: mean {end_mean:.2f}, max {end_max:.0f} (<= {T["end_mean"]}, {T["end_max"]})'))
    on_lines = min(float(np.median(Ls[t][lines])) for t in peak_t)
    in_gaps = max(float(np.median(Ls[t][gaps])) for t in peak_t)
    results.append(('grooves', 'FAIL' if on_lines < T['lines_min'] else 'PASS', f'at the peak, light on the lines (median) {on_lines:.1f} (>= {T["lines_min"]}): it lives in the cuts'))
    results.append(('panel', 'FAIL' if in_gaps > T['gaps_max'] else 'PASS', f'at the peak, light in the dark inside the arch (median) {in_gaps:.1f} (<= {T["gaps_max"]}): no lit panel'))
    on_flats = max(float(np.median(Ls[t][flats])) for t in peak_t)
    ratio = max(float(np.median(Ls[t][flats])) / max(0.5, float(np.median(Ls[t][fine]))) for t in peak_t)
    ok = on_flats <= T['flat_max'] and ratio <= T['flat_ratio']
    results.append(('wash', 'PASS' if ok else 'FAIL', f'at the peak, light on broad pale shapes {on_flats:.1f} (<= {T["flat_max"]}), {ratio:.2f} of the fine lines (<= {T["flat_ratio"]}): no sepia wash'))
    halo = max(float(Ls[t][halo_band].mean()) for t in peak_t)
    results.append(('halo', 'WARN' if halo < T['halo'] else 'PASS', f'at the peak, light just outside the art {halo:.1f} (>= {T["halo"]})'))
    seq = [energy[t] for t in GRID]
    pop = max(abs(seq[i + 1] - seq[i]) for i in range(len(seq) - 1)) / max(0.01, max(seq))
    results.append(('pop', 'WARN' if pop > T['pop'] else 'PASS', f'largest jump between steps {pop:.2f} of the peak (<= {T["pop"]})'))
    if bench:
        ok = bench['median'] <= T['bench_median'] and bench['p90'] <= T['bench_p90']
        results.append(('bench', 'PASS' if ok else 'FAIL', f'CPU per frame: median {bench["median"]:.2f} ms, p90 {bench["p90"]:.2f} ms, setup {bench["setup"]:.1f} ms'))
    else:
        results.append(('bench', 'FAIL', 'no bench numbers'))

    # Sheets to look at.
    pick = [0.1, 0.22, 0.34, 0.46, 0.58, 0.7, 0.82, 0.98]
    pick = [min(GRID, key=lambda g: abs(g - p)) for p in pick]
    light_sheet = np.concatenate([np.clip(frames[t][1] * 4, 0, 255) for t in pick], 1).astype(np.uint8)
    Image.fromarray(light_sheet).resize((light_sheet.shape[1] // 2, light_sheet.shape[0] // 2)).save(os.path.join(out, f'{key}-light.png'))
    darks = np.concatenate([np.clip(frames[t][0] * 4, 0, 255) for t in pick], 1).astype(np.uint8)
    Image.fromarray(darks).resize((darks.shape[1] // 2, darks.shape[0] // 2)).save(os.path.join(out, f'{key}-darks.png'))

    fails = [r for r in results if r[1] == 'FAIL']
    for name, verdict, note in results:
        print(f'{verdict:4}  {name:14} {note}')
    print(f'\n{"FAIL" if fails else "PASS"}  {key}: {len(fails)} failing, peak at t={peak_t[0]}; sheets in {out}')
    json.dump({'key': key, 'mod': o.mod, 'results': [dict(check=a, verdict=b, note=c) for a, b, c in results],
               'peak': peak_t, 'energy': energy, 'bench': bench}, open(os.path.join(out, 'report.json'), 'w'), indent=1)
    sys.exit(1 if fails else 0)


if __name__ == '__main__':
    main()
