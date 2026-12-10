# Stillburn on iOS: the look, mapped from the web prototype

Source of truth: the web prototype on branch `move-star`, commit `10ea427` (2026-12-10). Every value here is read from
`web/css/app.css` and `web/js/*.js` at that commit and checked against reference renders of the prototype (Appendix A).
Where the web does something a native app should not copy, or where a value conflicts with a rule or an older decision,
it is listed in section 7, not changed here. Product decisions are not reopened.

Files read: `web/index.html`, `web/css/app.css` (all of it), `web/js/ui.js`, `fx.js`, `glyphs.js`, `mark.js`,
`opening.js`, `asking.js`, `reading.js`, `clearing.js`, `lamp.js`, `keeping.js`, `help.js`, `consent.js`, `paywall.js`,
`where.js`, the copy they name in `copy.js`; the old iOS package under `ios/` (every file in `Design/`, `Sanctuary/`,
`Compass/`, `Ward/`, `Shell/`; the `Book/`, `Keeper/` and `Onboarding/` screens for what they are; the snapshot tool,
`Package.swift`, `check-screens.py`, `test.sh`, `make-icon.sh`, `README.md`), `docs/design/screen-checker.md` and
doc 14 of the 2026-12-08 review.

Placeholders: `<API_BASE_URL>` for the server, `<PUBLIC_SITE_URL>` for the public pages. Nothing here names a host, key,
account or provider.

-----------------------------------------------------------------------------------------------------------------------

## 0. Conventions

- 1 CSS px = 1 pt.
- W, H: the full screen in points, safe areas included (402 x 874 on the 6.3" iPhone 16 Pro / 17 Pro). T, B: the top and
  bottom safe-area insets (62 and 34 there; 20 and 0 on the 375 x 667 iPhone SE).
- vw = W / 100, vh = H / 100. The prototype runs with `viewport-fit=cover`, so vh is a share of the whole screen.
- "Compact" = H <= 700 (the one height breakpoint; the SE is compact, every notched iPhone is not).
- `pearl@.66` = #EAE6DD at 66 % opacity.
- sigma = Gaussian standard deviation; 1.5 says how each CSS blur converts.
- "Measured" positions (y = top edge, in pt) come from the 402 x 874 reference renders, T 62, B 34, unless marked SE.
- CSS `ease` = `.timingCurve(0.25, 0.1, 0.25, 1, duration:)`; `ease-in-out` = `(0.42, 0, 0.58, 1)`. Every custom curve is
  given as written.

-----------------------------------------------------------------------------------------------------------------------

## 1. Design tokens

### 1.1 Colour

Named tokens (`app.css:9-25`):

| Token | Value | Role | Used by |
|---|---|---|---|
| night | `#0B0C0E` | the ground; launch screen and status-bar ground (`theme-color`); the ground of the kept mark picture | html/body, `index.html`, `mark.js` |
| pearl | `#EAE6DD` | every text and line by default; button text and borders; door, object and lot strokes; dust motes | everywhere |
| pearl-dim | pearl@.66 | second voice: quiet buttons, door labels, the corner word, `.deva`, `.anchor`, `.special`, `.note.plain`, sheet `h2`, help `.more`, `.giftline.dim` | |
| pearl-faint | pearl@.40 | labels and asides: `.meta`, `.note`, `.hint`, unset date fields, the gift placeholder, the night-dot ring, the help-card label | |
| hair | pearl@.16 | hairlines: input underlines, card and pack borders, the reading's rules | |
| glow | `rgba(242,226,196,.45)` | declared, never referenced; the same warm colour appears literally in every glow (table below) | |
| mint | `#C9E7E2` | only the orb's widest halo, at .08 | `.orb` |
| paper | `#F3EFE6` | paper white: the stamped syllable, the foretold line, the tick's inner dot; the paper card (.045 fill, .3 border) | |
| cinnabar | `#C8372D` | the one red: seal, her star and its label, the moving line, `.meta.red`, an opened eye, the caret, a tick that is on, the erase underline, the stamp flares | |
| cinnabar-deep | `#B32821` | declared, unused | |
| ember | `#D96B27` | embers, and only while something burns | `fx.js embers` (literal) |

The ground (`app.css:36-43`, `index.html`):

| Layer | Value |
|---|---|
| ground | `radial-gradient(130% 90% at 50% 36%, #17181C 0%, #0F1013 46%, #08090A 100%)` on a full-screen layer: an ellipse centred at (0.5 W, 0.36 H) with radii 1.3 W across and 0.9 H down. The screen never reaches the last stop: the top corners sit about 55 % of the way out, the bottom corners about 81 % |
| grain | an SVG fractal-noise tile (`feTurbulence fractalNoise`, base frequency .85, 2 octaves, stitched), 180 x 180 pt, repeated over the whole screen at opacity .06, above the content and the particles, below sheets. The exact tile is in `ref/assets/grain-tile@2x.png` / `@3x.png` (RGBA noise; apply the .06 in the app) |
| sheet ground | `#090A0C`, flat, opaque; no gradient, no grain, no dust |

Light colours, written as literals in the CSS and JS (keep them as named constants; do not round them into the tokens):

| Colour | Where |
|---|---|
| `#FFFBF2` -> `#F5E9D2` -> transparent | the lit orb's core (stops 0 / 38 % / 72 %) |
| `rgba(242,226,196, a)` | every warm glow: orb .34, object .18 / lifted .55, eye ring .16, lot line .35, plate awake .10, mark lines .55, mark lit .16, knot .7, mark picture .10 |
| `#FFF6E4` with `rgba(255,240,210, a)` | tonight's star (glow .9) and the lit night dots (glow .7) |
| `rgba(245,231,205, a)` | door light (.55 spill, .9 open border, .22 open glow); the chosen card (border .7, glow .10) |
| `rgba(250,240,220,.85)` | the open door's inner light |
| `#FFF6DC` -> `#F4CF7E` | the gold orb (stops 0 / 40 % / 72 %); gold dots `#F4CF7E`; gold glow `rgba(244,207,126, .45 / .12 / .8)` |
| `#FFF8EA`, `rgba(255,244,220,.8)` | the eye's glint |
| `rgba(255,246,228,.95)` | a point of light: the mark's tracing point, the knot's heart |
| `#F6ECD8` | words turning to light (default), the scattered lights |
| `#F6D79A` | the vow's words going into the gold lamp |
| `#FFF4DE` | flare, default |
| `#F6C9A8` | flare after a gift, and when the mark is traced |
| `#FF8E7E` | flare when an eye opens |
| `#D96B27` -> `#6E5A4E` | ember, cooling to ash at 55 % of its life |
| `#EDE3CF` | the knot's line |
| `rgba(205,207,205,.93)`; blobs `rgba(240,240,236,.35)` / `rgba(150,154,156,.28)` -> `rgba(200,200,200,0)` | the haze over the plate |
| `rgba(255,255,255,.015)` | the shadow cards' fill |

Pearl opacities in use, so none is invented: 1 text; .8 ring labels; .7 seal progress ring; .66 dim; .6 eye ring, tick
box border; .55 ring stars, mark picture stamp; .5 a tick that is on; .40 faint; .35 link underline, the out orb's
core; .32 button border; .30 date underline, help-card border; .28 door frame, `.voice.dim` (as element opacity), mark
picture brand line; .22 tick border, ring ticks; .20 halo; .16 hair; .13 ring rims; .06 pressed button fill; .035
door wash; .03 a tick's fill when on.

Contrast (WCAG 2 ratios, computed for the flat colours):

| Text | on night `#0B0C0E` | on the ground's centre `#17181C` | on the sheet `#090A0C` |
|---|---|---|---|
| pearl | 15.7 | 14.2 | 15.9 |
| pearl-dim (.66) | 7.1 | 6.8 | 7.2 |
| pearl-faint (.40): meta 10.5, note 12.5, hint 10 | **3.3** | **3.3** | **3.3** |
| hint at the bottom of its breath (.40 x .35) | **1.4** | **1.4** | **1.4** |
| `.voice.dim` (.28, while she holds) | 2.2 | 2.3 | - |
| disabled button (.22) | 1.8 | 1.9 | 1.8 |
| cinnabar: `.meta.red` 10.5 | **3.8** | **3.4** | 3.8 |
| paper on the stamped disc (cinnabar .94) | 5.0 | | |

Bold values fail AA for small text (4.5). See 7.1.

### 1.2 Typography

Faces. All five files are already in the iOS package (`ios/StillburnKit/Sources/StillburnKit/Resources/Fonts/`), and
the web serves these same files from there (`server/src/app.js` maps `/assets/fonts/` and `/assets/plates/` onto the package's `Fonts` and `Plates` folders).

| CSS family | File | Instance -> name to ask Core Text for | Comes back as |
|---|---|---|---|
| Cormorant | `CormorantGaramond-VF.ttf` | 400 `CormorantGaramond-Regular`; 500 `CormorantGaramond-Medium` | same names, wght 400 / 500 |
| Cormorant italic | `CormorantGaramond-Italic-VF.ttf` | 400 `CormorantGaramond-Italic` | same |
| Inter | `Inter-VF.ttf` | 300 `Inter-Light`; 400 `Inter-Regular`; 500 `Inter-Medium` | `Inter-Regular_Light`, `Inter-Regular`, `Inter-Regular_Medium` |
| JetBrains Mono | `JetBrainsMono-VF.ttf` | 400 `JetBrainsMono-Regular` | same |
| Noto Serif Devanagari | `NotoSerifDevanagari-VF.ttf` | 400 `NotoSerifDevanagari-Regular`; 600 `NotoSerifDevanagari-SemiBold` | `NotoSerifDevanagari-Regular`, `...-Regular_SemiBold` |

Checked on this Mac (`fontcheck/check.swift` in the output folder): after `CTFontManagerRegisterFontsForURL(.process)`
each name resolves to the right `wght`. Inter's optical-size axis (opsz 14-32) is set by Core Text from the point size
(14 below 14 pt, the size itself up to 32, then 32), which is what browsers do with `font-optical-sizing: auto`
(`fontcheck/opsz.swift`). So `Font.custom(name, fixedSize: size)`, or `Font(CTFontCreateWithName(name, size, nil))` as
the old `SBFont` does, gives the browser's faces. Sizes are fixed (7.2).

Natural line height of each face (Core Text ascent + descent, leading 0), per point of size: Cormorant 1.211,
Inter 1.210, JetBrains Mono 1.320, Noto Serif Devanagari 1.555. A CSS `line-height: L` becomes
`.lineSpacing((L - natural) * size)`. Three roles want less than natural (title, block name, page h1); SwiftUI cannot
set negative spacing, so they come out 2-8 pt taller when they wrap. They are one line nearly always; accept it, or
draw the lines with a `TextRenderer` on iOS 18. CSS also puts half the extra leading above the first line and below
the last; to sit a line exactly, pad the text by `(L - natural) * size / 2` top and bottom (about 1 pt for the voice).

Default alignment is centred. Left-aligned: the notice page body, ticks and foot; the crisis and help page; the
Privacy & help sheet; shadow cards; plan rows; the lot's text beside its lines; text boxes.

Roles (sizes at W 402; fluid sizes in the next table):

| Role (CSS) | Face | Size | Line height -> lineSpacing | Tracking | Style / case | Colour | Width |
|---|---|---|---|---|---|---|---|
| `.voice` | Cormorant Italic | clamp(24, 6.5vw, 31) = 26.13; compact 23 | 1.3 -> +2.3 | .005em = .13 | italic | pearl | max 16.5em; balanced |
| `.voice.small` | Cormorant Italic | clamp(21, 5.6vw, 26) = 22.51 (not changed when compact) | 1.3 -> +2.0 | .13 | italic | pearl | max 16.5em; balanced |
| `.slot.talk .voice` (lamp room) | Cormorant Italic | clamp(20, 5.3vw, 24) = 21.31 | 1.3 -> +1.9 | .11 | italic | pearl | balanced |
| `.voice.dim` | - | - | - | - | - | element opacity .28 | |
| `.title` (guardian's name) | Cormorant 500 | clamp(36, 10vw, 46) = 40.2 | 1.02 -> natural | 0 | - | pearl | |
| `.deva` (under the name) | Noto Serif Devanagari 400 | 15 | normal | .05em = .75 | - | pearl-dim | |
| `.matter` (her matter) | Cormorant 400 | clamp(25, 6.8vw, 31) = 27.34 | 1.28 -> +1.9 | 0 | roman | pearl | max 15em; balanced |
| `.anchor` | Cormorant Italic | 19 | normal | 0 | italic | pearl-dim | |
| `.meta` | JetBrains Mono 400 | 10.5 | 1.7 -> +4.0 | .22em = 2.31 | UPPERCASE | pearl-faint | |
| `.meta.red` | as `.meta` | | | | | cinnabar | |
| the reading's last meta | as `.meta` | 9 | 1.7 | 1.98 | UPPERCASE | pearl-faint | margin-top 6 |
| `.note` | Inter 400 | 12.5 | 1.5 -> +3.6 | 0 | - | pearl-faint | max 26em = 325 |
| `.note.plain` | as `.note` | | | | | pearl-dim | |
| `.hint` | JetBrains Mono 400 | 10 | normal | .24em = 2.4 | UPPERCASE | pearl-faint, breathing | full width |
| `.btn` | Inter 500 | 11.5 | normal | .22em = 2.53 | UPPERCASE | pearl; `.quiet` pearl-dim | |
| `.corner` | JetBrains Mono 400 | 9.5 | normal | .2em = 1.9 | UPPERCASE | pearl-dim | |
| `.door .label` | JetBrains Mono 400 | 10 | normal | .2em = 2.0 | UPPERCASE | pearl-dim | |
| `.card` | Cormorant 400 | 22 | 1.2 -> 0 | 0 | left | pearl | full |
| `textarea.tell` | Cormorant 400 | 23 | 1.38 -> +3.9 | 0 | left; caret cinnabar | pearl | full |
| `input.gift` | Cormorant 400 | 21 | normal | 0 | centred; placeholder italic pearl-faint; caret cinnabar | pearl | min(100 %, 320) |
| `.giftline` | Cormorant 400 | 21 | 1.35 -> +2.9 | 0 | one line each, no wrap | pearl; `.dim` pearl-dim | |
| `.datebox select` | JetBrains Mono 400 | 16 | normal | .08em = 1.28 | centred; unset pearl-faint | pearl | 8.2em / 3.6em / 4.8em |
| `.date-big` | JetBrains Mono 400 | 22 | normal | .2em = 4.4 | UPPERCASE | pearl | |
| `input.code` (web gate only) | JetBrains Mono 400 | 20 | normal | .3em = 6 | UPPERCASE, centred | pearl | 12em |
| `.paperline` | Cormorant 400 | 22 | 1.35 -> +3.1 | 0 | centred | pearl | 330 box |
| `.plan-row p` | Cormorant 400 | 19.5 | 1.36 -> +2.9 | 0 | left | pearl | list max 21em = 336 |
| `.reading .poem` | Cormorant Italic | 19.5 | 1.35 -> +2.7 | 0 | italic, two lines | pearl | max 19em |
| `.reading .blockname` | Cormorant 500 | clamp(29, 8vw, 36) = 32.16 | 1.08 -> natural | 0 | first letter capitalised | pearl | max 12em; balanced |
| `.reading .verdict` | Cormorant 400 | 19.5; compact 18 | 1.42 -> +4.1 | 0 | each sentence its own block, 8 below | pearl | max 19em |
| `.reading .special` | Cormorant Italic | 17 | normal | 0 | italic | pearl-dim | max 20em = 340 |
| `.reading .gives` | Cormorant 400 | 19; compact 18 | 1.4 -> +3.6 | 0 | | pearl | max 19em |
| `.reading .guardian` | Cormorant Italic | 20 | 1.38 -> +3.4 | 0 | italic | pearl | max 18em |
| `.reading .bija-mark` | Noto Serif Devanagari 400 | 18 | normal | 0 | | cinnabar | |
| `.reading .foretold` | Cormorant Italic | 20 | normal | 0 | italic | paper | |
| `.help h1`, `.sheet h1` | Cormorant 500 | 31 | 1.15 -> natural | 0 | left | pearl | (sheet: 4 below) |
| `.help p` | Inter 400 | 15 | 1.55 -> +5.1 | 0 | left | pearl | |
| `.help a` (a line) | Inter 400 | 16 | normal | 0 | left | pearl | full |
| `.help a span` (who answers) | JetBrains Mono 400 | 11 | normal | .18em = 1.98 | as written, not uppercased | pearl-faint | |
| `.help a.more` | Inter 400 | 14 | normal | 0 | underlined, offset 4 | pearl-dim | |
| `.notice-body p`, `.sheet p` | Inter 300 | 14.5 | 1.55 -> +4.9 | 0 | left | pearl | |
| `.tick` | Inter 400 | 14 | 1.5 -> +4.1 | 0 | left | pearl | full |
| `p.notice-foot` | Inter 400 | 13 | 1.5 -> +3.8 | 0 | left | pearl-dim | |
| `.links a` | JetBrains Mono 400 | 10.5 | normal | .2em = 2.1 | UPPERCASE; underline pearl@.35, 1 pt, offset 5 | pearl | |
| `.sheet h2` | JetBrains Mono 400 | 10.5 | normal | .22em = 2.31 | UPPERCASE | pearl-dim | 18 above |
| `.pack-name` | Cormorant 400 | 20 | normal | 0 | | pearl | |
| `.seal .bija` | Noto Serif Devanagari 600 | 46; small 22; plan row 15 | 1 | 0 | | cinnabar; paper once stamped | |
| ring labels | JetBrains Mono 400 | 9 ring units = 7.8 at W 402 (ring width / 400) | | .16em | UPPERCASE | hidden; her star cinnabar@.95; tonight's pearl@.8 | |
| the mark: star name | JetBrains Mono 400 | 10 mark units = 8.0 (canvas width / 300) | | 3 units | UPPERCASE | pearl | |
| the mark: syllable | Noto Serif Devanagari 600 | 30 mark units | | | | cinnabar | |
| the kept picture: stamp / brand | JetBrains Mono 400 | 30 / 22 px of 1080 | | 9 / 8 px | UPPERCASE | pearl@.55 / pearl@.28 | |

Body default (for em-sized boxes): Inter 16, so `.slot` min-height 7.4em = 118.4, `.slot.talk` 6.6em = 105.6.

Numbers: no `font-feature-settings` anywhere, so each face's default figures: Cormorant's are old-style ("the 13th"
in the reading), Inter and the mono are lining. Core Text's defaults are the same.

Fluid sizes by screen width (`clamp(min, k vw, max)`):

| Role | 375 | 390 | 393 | 402 | 420 | 430 | 440 |
|---|---|---|---|---|---|---|---|
| `.voice` (not compact) | 24.38 | 25.35 | 25.55 | 26.13 | 27.30 | 27.95 | 28.60 |
| `.voice.small` | 21.00 | 21.84 | 22.01 | 22.51 | 23.52 | 24.08 | 24.64 |
| `.slot.talk .voice` | 20.00 | 20.67 | 20.83 | 21.31 | 22.26 | 22.79 | 23.32 |
| `.title` | 37.50 | 39.00 | 39.30 | 40.20 | 42.00 | 43.00 | 44.00 |
| `.matter` | 25.50 | 26.52 | 26.72 | 27.34 | 28.56 | 29.24 | 29.92 |
| `.reading .blockname` | 30.00 | 31.20 | 31.44 | 32.16 | 33.60 | 34.40 | 35.20 |
| content column (min(W, 460) - 52) | 323 | 338 | 341 | 350 | 368 | 378 | 388 |
| sky ring, min(86vw, 380) | 322.5 | 335.4 | 338.0 | 345.7 | 361.2 | 369.8 | 378.4 |
| plate width, min(70vw, 330) (height x 1200/896) | 262.5 | 273.0 | 275.1 | 281.4 | 294.0 | 301.0 | 308.0 |
| plate, compact: min(62vw, 270) | 232.5 | | | | | | |
| plate, small: min(42vw, 190) | 157.5 | 163.8 | 165.1 | 168.8 | 176.4 | 180.6 | 184.8 |
| mark, min(60vw, 250) (height x 470/300) | 225.0 | 234.0 | 235.8 | 241.2 | 250.0 | 250.0 | 250.0 |

Compact (H <= 700) changes exactly three things: `.voice` 23 (the `.small` and lamp-room sizes stay fluid);
the plate min(62vw, 270); `.reading .verdict` and `.gives` 18.

### 1.3 Spacing

The column: `min(W, 460)` wide, centred, 26 in from each side; 350 of text at W 402, 323 on the SE.

Screen padding by family:

| Family | Top | Bottom | Content | Gap |
|---|---|---|---|---|
| default `screen()` | T + 28 | B + 64 | centred vertically | 26 |
| `screen('top')` | T + 9vh | B + 64 | from the top | 26 |
| `screen('scroll')`: the reading, the notice | T + 7vh | B + 64 | from the top, scrolls | reading 16, notice 18 |
| `screen('night')`: the lamp room | T + 5vh | B + 64 | from the top | 16 |
| `.plate-screen` (the guardian) | T + 4vh | B + 64 | from the top | 18 |
| `screen('top','help')`: crisis | T + 9vh | B + 64 | from the top, left, full width | 18 |
| `.sheet-in`: Privacy & help, the mark again | T + 7vh | B + 48 | from the top (mark again: centred) | 14 (mark again 22) |

The vh paddings by screen height:

| H | 667 (SE) | 812 | 844 | 852 | 874 | 912 | 932 | 956 |
|---|---|---|---|---|---|---|---|---|
| 9vh | 60.0 | 73.1 | 76.0 | 76.7 | 78.7 | 82.1 | 83.9 | 86.0 |
| 7vh | 46.7 | 56.8 | 59.1 | 59.6 | 61.2 | 63.8 | 65.2 | 66.9 |
| 5vh | 33.4 | 40.6 | 42.2 | 42.6 | 43.7 | 45.6 | 46.6 | 47.8 |
| 4vh | 26.7 | 32.5 | 33.8 | 34.1 | 35.0 | 36.5 | 37.3 | 38.2 |

Inside components:

| Where | Spacing |
|---|---|
| `.row` | gap 10, centred, wraps |
| `.stack` | column, gap 10, full width, children stretched |
| `.answers` | column, gap 8, width min(100 %, 290) |
| `.cards` | column, gap 10, full width |
| `.plan` / `.plan-row` | column gap 20, max 21em (336) / icon 46 x 46 + 18 + text |
| `.doors` / `.door` | row gap 16, 8 above / frame, 12, label |
| `.doors-note` | 22 above |
| `.objects` | 2 x 2 grid, 22 between rows, 46 between columns, 6 above |
| `.datebox` | gap 14 |
| `.slot` / `.slot.talk` | min height 118.4 / 105.6 (+ 6 above); content sits at the bottom; gap 8 |
| `.below` (lamp room) | min height 176; content from the top, centred across |
| `.giftbox` / `.giftwords` | gap 12 / gap 2 |
| `.packs` / `.pack` | gap 12 / padding 16 x 12, gap 6, max 150 wide |
| `.nights` | gap 13 |
| `.lotline` | gap 18 |
| `.notice-body` / `.notice-rest` / the notice's row | gap 12 / gap 10 / column, left, gap 4, 6 above |
| `.links` | column gap 24; each link padded 12 top and bottom |
| `.btn` | padding 14 x 26, min height 48; `.quiet.left` has no side padding |
| `.corner` | padding 12 x 14, min height 44 |
| `.card` | padding 17 x 20 |
| `.tick` | padding 14 x 16, gap 14, box 18 (2 down from the top) |
| `.help a` / `.help a.more` | padding 16 x 18, gap 12 / padding 12 x 0 |
| `.paperline` | padding 24 x 22, max 330 |
| `textarea.tell` / `input.gift` / date fields / `input.code` | padding 6 0 12 / 8 0 10 / 10 4 / 10 0 |
| the reading | its verdict's sentences 8 apart; last meta 6 above; a 20 pt spacer at the end |

### 1.4 Radii

Capsule (999): `.btn`. Circles: the orb, its hit area, the halo, the seal, the eyes, the night dots, the tick box, the
objects, the gather area. Door frame: 29 29 3 3 (a round arch on a flat sill). Card 14; tick and help line 12; pack 10;
paper line 6; plate, its image and its haze 2; lot lines 1. Text inputs have no radius and no box, only an underline.

### 1.5 Shadows and glows

Converting:

- `box-shadow: 0 0 B S color`: sigma = B / 2; S grows the shape by S on every side. An outer box-shadow is clipped to
  outside the element's own box. In SwiftUI: a copy of the shape grown by S, filled, blurred by sigma, then masked to
  outside the element (an even-odd hole). The hole matters for the orb: it is why the lit orb has a faint darker ring
  at its edge (the core's gradient has faded by 72 % and the glow only starts outside), visible in every render.
- `filter: drop-shadow(0 0 R color)`: R is already sigma; it follows the drawn alpha (strokes), unclipped. ->
  `.shadow(color:radius:)`.
- canvas `shadowBlur S`: sigma = S / 2.  `filter: blur(r)`: sigma = r.
- SwiftUI's `.blur(radius:)` and `.shadow(radius:)` behave close to sigma in points; set them from sigma, then compare
  with the reference renders.

| Element | CSS | SwiftUI |
|---|---|---|
| `.orb` (22 pt) | `0 0 26px 7px rgba(242,226,196,.34)`, `0 0 90px 24px rgba(201,231,226,.08)` | circle 36 blur 13 + circle 70 blur 45, both outside the 22 circle; they scale with the orb |
| `.orb.gold` | `0 0 30px 9px rgba(244,207,126,.45)`, `0 0 100px 30px rgba(244,207,126,.12)` | circle 40 blur 15 + circle 82 blur 50 |
| `.nights i.lit` (7 pt) | `0 0 10px rgba(255,240,210,.7)`; gold `rgba(244,207,126,.8)` | blur 5 |
| `.eye i` (13 pt ring) | `0 0 10px 1px rgba(242,226,196,.16)` | |
| `.eye.done i` (8 pt dot) | `0 0 16px 6px rgba(200,55,45,.55)` | |
| eye glint, at 30 % | `0 0 24px 10px rgba(255,244,220,.8)` | |
| `.door.open .frame` | `0 0 44px rgba(245,231,205,.22)` | blur 22 |
| `.card.on` | `0 0 30px rgba(245,231,205,.10)` | blur 15 |
| `.plate.awake` | `0 0 110px 8px rgba(242,226,196,.10)` | blur 55; over 2 s |
| `.hex .ln i` | `0 0 10px rgba(242,226,196,.35)`; moving `rgba(200,55,45,.5)` | blur 5 |
| `.obj svg` | `drop-shadow(0 0 6px rgba(242,226,196,.18))`; lifted `14px .55` | shadow 6 -> 14 |
| tonight's star on the ring | `drop-shadow(0 0 6px rgba(255,240,210,.9))` | shadow 6 |
| `canvas.mark.lit` | `drop-shadow(0 0 22px rgba(242,226,196,.16))` | shadow 22; over 1.2 s |
| mark strokes (canvas) | `shadowBlur 10 * s`, `rgba(242,226,196,.55)` | sigma 5 * s |
| knot line (canvas) | `shadowBlur 8`, `rgba(242,226,196,.7)` | sigma 4 |

### 1.6 Breakpoints and adaptivity

- One column, at most 460 wide, centred. The web has no landscape layout: lock the iPhone app to portrait.
- Fluid sizes are the clamp() table in 1.2. Top paddings are in vh (1.3). The single height breakpoint is compact
  (H <= 700). The only other media query is reduced motion (4.4).
- The ground, dust, particles and grain cover the whole screen; content uses T and B as above. The hint sits B + 26
  above the bottom edge; the corner word T + 6 below the top, 8 from the column's right edge.
- iPad is not designed (7.6).

### 1.7 Layers, bottom to top

1. ground (the radial gradient)
2. dust (46 motes; `#dust`, z 1)
3. the screen (`#stage`, z 2); on resting screens the corner word sits above its content (z 3)
4. particles (`#fx`, z 4), drawn additively (`globalCompositeOperation = 'lighter'` -> `.plusLighter`)
5. grain (z 5), 6 %
6. a sheet (z 8): Privacy & help, or the mark again; opaque, so nothing below shows

A root `ZStack` in this order; every layer except 3 and 6 is `.allowsHitTesting(false)` and ignores the safe area.

-----------------------------------------------------------------------------------------------------------------------

## 2. Layout per screen family

For each family: the structure top to bottom, measured positions, and the screens that use it. A screen fades out,
then the next fades in (4.2); nothing is pushed or slid.

### 2.1 Default: one centred column

`screen()`: the content is stacked with 26 between items and centred vertically between T + 28 and H - B - 64 (90 to
776 at 402 x 874, so the visual centre is y 433, not the screen's 437). Each item keeps its own width and is centred
across. Items that appear later are usually already in place at opacity 0, so nothing moves when they fade in; items
that are removed (`vanish`) leave, and the column re-centres at once (7.4).

Screens: arrival, breath, take one, the warm close, birth night, the seal invitation, the doors, listening, the sealed
matter, declined, the next lamp (paywall), what the guardian will bring (plan), their star (between), the sky, the
clearing acts, the mark, the first lamp, the lamp at rest, the shop, the sanctuary; the web's invite gate.

Measured at 402 x 874 (y = top edge; h = height):

| Screen | Positions |
|---|---|
| arrival | meta 377.1 (17.8); voice 421.0 (67.9, two lines); hint 801 |
| breath | prompt `.voice.small` 295.7 (58.5); orb area 380.3 (190 x 190, x 106); hint "Press and hold the light" 801 |
| take one | voice 232.1; objects 298.0 (242 x 218, x 80); name meta 542.0; "Take it" 585.9 (114.9 x 48) |
| birth night | voice 311.4; date fields 395.9 (month 131.2, day 57.6, year 76.8 wide, 40 tall; x 54.2 / 199.4 / 271.0); note 461.9; button 506.6 |
| the seal invitation | voice 323.7; seal 408.3 (134); hint 801 |
| doors | corner word 68 (x 259.6, 134.4 x 44); voice 282.1; doors 350.1 (each 58 x 167 at x 61 / 135 / 209 / 283); note 565.1. SE (375 x 667): corner 26, voice 176.7 (23 pt, compact), doors 240.6, note 455.6 |
| listening | meta 316.1; orb area 359.9 (190) |
| the sealed matter | meta 285.9; matter 329.8 (105, three lines); small seal 460.8 (64); voice 550.8 |
| declined | meta 302.5; voice 346.4; second voice 430.9; button 515.5 |
| paywall / shop | meta 249.3; voice 293.2; packs 377.7 (350 x 101.5); note 505.2 (325 wide); row 568.7 |
| plan | meta 275.0; list 318.9 (336 wide; rows 53 tall at 318.9 / 391.9 / 464.9 / 538.0) |
| their star | voice 316.6; date fields 371.9; note 437.9; row 501.4 |
| burn | voice 335.8; paper 391.1 (330 x 139.1, x 36); hint 801 |
| untie | voice 270.7; knot 355.3 (240 x 240) |
| call back | voice 280.7; gather 365.3 (220 x 220) |
| the mark | voice 216.4; canvas 271.7 (241.2 x 377.9, x 80.4); hint 801 |
| first lamp | orb area 257.3 (190); meta 473.3; dots 517.2; voice 550.2; hint "Rest" 801 |
| lamp at rest | corner; orb area 179.2 (190); meta 395.2; dots 439.0 (127 wide, x 137.5); voice 472.0; note 556.6 (225 wide); quiet button "Your mark for Friday" 638.8 |
| sanctuary | corner; small stamped seal 321.7 (64); voice 411.7; quiet button 496.3 |

### 2.2 `screen('top')`: from the top

Content starts at T + 9vh (140.7 at 874; 80.0 on the SE), 26 apart.

Screens: the shadows, telling, "Is this the matter?", the one question (probe), "say it your way", the crisis page
(2.8).

| Screen | Positions |
|---|---|
| shadows | door name meta 140.7; voice 184.5; cards 239.8 (four, 350 x 62.4, 10 apart) |
| telling | anchor 140.7 (the shadow she chose); voice 189.7; text box 244.9 (350 x 150); note 420.9; "Give it to me" 484.4 |
| is this the matter | meta 140.7; matter 184.5 (105); row 315.5 ("This is it" 133.3, "Not quite" quiet 139.4) |
| probe | voice 140.7; stack 225.2: full-width buttons 48 tall, 10 apart, the last one quiet |

### 2.3 The lamp room (`screen('night')`)

A later night: the lamp stays at the top and the words take turns under it (`lamp.js lampRoom`).

```
T + 5vh   orb area 150 x 150 (the orb at scale 1.7 in its middle)       y 105.7
  16      meta "Night 3 of 7"                                            y 271.7
  16      seven dots, 7 pt, 13 apart (127 wide)                          y 305.5
  16 + 6  slot: min 105.6 tall, words sit at its bottom, grow upward     y 334.5
  16      below: min 176 tall, content from its top                       y 456.1
```

SE: orb area 53.3, meta 219.3, dots 253.2, slot 282.2, below 403.8.

What fills the slot and the space below, in turn (`speak()` clears both with a .4 s fade, then says each line, 700 ms
apart, sentences 1.1 s apart):

| State | Slot | Below | Orb |
|---|---|---|---|
| opening line | one line (missed nights / same hour / earlier / later) | - | out (unlit) until she tends it; already lit once all seven nights have been tended |
| the question | the question about the block | `.answers`: three buttons, 290 wide, 8 apart (y 456.1 / 512.1 / 568.1) | out |
| the answer | the word back, then tonight's line; tap hint (1.4 s) | - | out |
| a gift | "If there is one thing from today..." | `.giftbox`: input 320 x 44 (y 456.1), note 512.1, row 542.9 ("Give it" disabled until there are words; "Not tonight" quiet) | out |
| the gift goes in | cleared | the words, broken at about 24 characters a line, one `.giftline` each, rise into the lamp one after another (4.3) | out |
| tending | "Hold the lamp until it's bright again." | - ; hint "Press and hold the lamp" | grows from 1.7 to 2.7 while held (1.4 s), then lit + flare |
| the seventh night | "Seventh night. Has it given?" | row: "It has", "Not yet" (quiet) | lit |
| returning the vow | her matter, broken at 26 characters, `.giftline.dim` in `.giftwords` (y 351.1) | - | held 2.4 s (1.7 -> 2.5), turns gold, the dots turn gold, then the words rise into it and a small seal closes over it (4.3) |

### 2.4 The lamp, first night and at rest

The default centred column with the larger orb area (190): orb at scale 1.7 (lit), meta, dots, a `.voice.small`, then
on the resting screen the matter's line as a `.note` at most 18em (225) wide and, if the lamp has a mark, one quiet
button that opens it again (2.9). The corner word is on the resting screen, not on the first night. The sanctuary (no
lamp burning) is the corner word, a small stamped seal, one voice line and one quiet button.

### 2.5 The reading (`screen('scroll','reading')`)

Starts at T + 7vh (123.2), 16 between parts, scrolls. Parts in order (`reading.js showReading`), measured:

| # | Part | Measured |
|---|---|---|
| 1 | meta "Your reading · Dec 10" | 123.2 |
| 2 | lot line: the small lot (46 wide, lines 4 tall, 5 apart) beside a left-aligned block of meta "Lot 17 · Following the Hour", `.meta.red` grade, `.note` clause; 18 between | 157.0 (54.4 tall) |
| 3 | the poem: two italic lines | 227.5 (52.6) |
| 4 | a rule, 46 x 1, hair | 296.1 (see 7.4) |
| 5 | the block's name, `h1.blockname` | 312.1 (34.7) |
| 6 | the verdict: each sentence a block, 8 apart | 362.8 (154.4) |
| 7 | optional `.special` | |
| 8 | meta "When it gives", then `.gives` | 533.2, 567.1 |
| 9 | for a plan with a night to act or a second person: meta, `.gives`, `.special` | 636.3, 670.1, 712.7 |
| 10 | a rule | 770.7 (see 7.4) |
| 11 | the syllable, `.bija-mark` | 786.7 |
| 12 | the guardian's word, `.guardian` | 830.7 |
| 13 | optional `.special` (a still night), optional `.foretold` (paper colour) | 901.9 |
| 14 | the remedy's button ("Burn it" ...) | 941.9 |
| 15 | the last meta at 9 pt (line height 1.7, tracking .22em), 6 above: "Your star The Root · Tonight The Maiden · ..." | 1011.9 (two lines) |
| 16 | a 20 pt spacer | |

The whole page is about 1156 tall at W 402 (`ref/26b-reading-full.png`). Parts come in one at a time (4.3).
The reading may be reordered by doc 14 §4.1 (7.7); build it from a list of parts so reordering is cheap.

### 2.6 The guardian (`.plate-screen`)

```
T + 4vh   slot: min 118.4, its words at the bottom                        y 97.0
  18      plate: min(70vw, 330) wide, 896:1200                            y 233.3 (281.4 x 376.9)
```

States (`opening.js inviteGuardian`):

| State | Slot | Plate | Hint |
|---|---|---|---|
| haze | `.voice.small` "It has waited a long time." | the plate under the haze (3.17) | "Wipe away the haze" (1.6 s) |
| eyes | "An image is only wood until its eyes are opened." (156.8) | zoomed 2.8x about the point between the eyes (1.5 s); two eye targets | "Touch its eyes" (1.4 s) |
| awake | - | dimming filter lifts (2.4 s), glow (2 s), glints, zoom back (1.5 s) | - |
| name | `.title` + `.deva`, centred, at the slot's bottom (151.3) | shrinks to min(42vw, 190) (1.2 s) | - |
| words | - | small (233.3, 168.8 x 226.1) | the guardian's words `.voice.small` below the plate (477.4); then "Tap to go on" |
| seal | the plate, words and name fade (.6 s); the column switches to centred | - | `.voice.small` and the seal (2.1, 3.9) |

Compact (SE): the plate is min(62vw, 270) = 232.5 wide (`ref/se-08-plate-eyes.png`).

### 2.7 The sky (`reading.js turnSky`)

Default centred: a slot (118.4, words at its bottom), the ring (min(86vw, 380) square), and a caption block that is
there from the start (so the ring never moves): first meta "Your star" + `.note` (the stars of her mansion: "the scales of Libra" for the
sample; see 7.7), later meta "Lot 17 · Following the Hour" + meta "Cast from the night, your star, and your words". Measured: slot 146.2, ring 290.6
(345.7), caption 666.3; hint 801. The lot forms in the ring's centre (3.13).

### 2.8 The crisis page (`help.js`)

`screen('top','help')`: left-aligned, every child full width except the link to other countries, 18 apart, from
T + 9vh.

| Part | Look | Measured |
|---|---|---|
| title | `h1`, Cormorant 500 31 | 140.7 (71.3, two lines) |
| body | `p`, Inter 15 / 1.55 | 229.9 |
| each line | a card: 1 pt border pearl@.3, radius 12, padding 16 x 18, the action (Inter 16) at the left and who answers (mono 11, pearl-faint) at the right | 317.7, 389.7 (54 tall) |
| danger | `p` "If you are in danger right now:" | 461.7 |
| emergency | a card like the lines | 502.9 |
| other countries | an underlined link, Inter 14, pearl-dim, 41 tall | 574.9 |
| back | quiet button "I'm safe. Take me back.", full width, label centred | 633.9 |

The lines come from `CRISIS.lines[country]`; `where.js` picks the country from the time zone, then the language's
region, and its comment says the app will use the App Store country instead. The reference used a US time zone. Each
card opens `tel:`, `sms:` or a web page; "Lines in other countries" opens `<PUBLIC_SITE_URL>/crisis.html`. The same
lines appear in the sheet's help view (2.9) under a softer body line.

### 2.9 Privacy & help, and the mark again (sheets)

A full-screen layer over whatever screen is there (`keeping.js`): ground `#090A0C`, fades in and out over .4 s, scrolls
on its own, column 460 at most, padding T + 7vh / 26 / B + 48, left-aligned, 14 apart. Closing it leaves the screen
below as it was. Reached from the corner word on resting screens (doors, the lamp at rest, the sanctuary).

Main view, measured (402 x 874):

| Part | Look | y |
|---|---|---|
| meta "Privacy & help" | `.meta` | 123.2 |
| "What is kept" | sheet `h1` | 155.0 |
| what this phone keeps; what the server keeps | `.sheet p` (Inter 300 14.5) | 208.7, 267.6 |
| "Erase everything" | `.btn.quiet.left` (no side padding) | 393.9 |
| "The AI" | sheet `h2` (18 above) | 473.9 |
| the AI's state; "Stillburn is for adults..." | `p`, `p` (only the first when the server has no AI) | 501.9, 583.3 |
| "Keep my words here from now on" when she has agreed; "Read the notice again" when she has not; nothing when there is no AI | `.btn.quiet.left` | 642.3 |
| privacy notice, health data, terms | `.links` | 704.3 |
| "Someone to talk to" | `h2` | 774.3 |
| "Talk to someone tonight" | `.btn.left` (bordered) | 802.3 |
| "Close" | `.btn.quiet.left` | 864.3 |

Erase view: meta, `h1` "Erase everything?", two to four `p` (what goes from the server; what the phone clears; the
lamp, if one burns; lamps bought and not lit, if any), "It cannot be undone.", then "Keep it" (`.btn.left`, bordered)
and "Yes, erase it all" (`.btn.quiet.left.danger`: pearl text, cinnabar 1 pt underline, offset 6), then a status `p`
(pearl, min 1.5em) that shows the failure line if the server fails. On success the view clears to a single `h1` and
the app starts again from the door 1.8 s later. Measured: h1 155.0, `p` 208.7 / 290.1 / 349.0, buttons 385.5 and
447.5, status 509.5.

Help view: the crisis block (2.8) with the body "If tonight is heavier than a lamp can hold...", then a quiet "Back".

Notice view: the notice (2.10), with its title shown at once instead of said.

The mark again (`mark.js showMark`): the same layer, its column centred, 22 apart: meta stamp "Friday · Dec 11"
(184.7), the lit mark (224.6, 241.2 x 377.9), a row "Keep the mark" / "Back to the lamp" (624.4; wraps to two lines
of buttons at W 402).

On iOS: an overlay in the root `ZStack` with an opacity transition (.4 s ease), not a system sheet (no slide, no
drag-to-dismiss). Mark it modal for VoiceOver and give it an escape action that closes it (the web closes on Escape).
The legal links open `<PUBLIC_SITE_URL>/privacy.html`, `/health-data.html`, `/terms.html` in Safari or an
`SFSafariViewController`; those pages are web pages with their own paper look (`web/css/pages.css`), not rebuilt.

### 2.10 The notice before her words go to the model (`consent.js`)

`screen('scroll','notice')`: from T + 7vh, 18 apart, left-aligned, except the meta and the title, which are centred.
"This page is read, not felt. Nothing on it is faint" (`app.css:359`).

| Part | Look | y |
|---|---|---|
| meta "Before you tell me" | centred | 123.2 |
| title | `.voice.small`, said sentence by sentence, centred | 159.0 |
| body | three `p`, Inter 300 14.5 / 1.55, 12 apart; fades in when the title is done | 206.3 |
| the two agreements | `.tick` buttons: 1 pt border pearl@.22 (on: .5, fill .03), radius 12; an 18 pt ring (pearl@.6) that fills cinnabar with a 6 pt paper dot when on | the rest block from 495.4 |
| links | privacy notice, health data, terms | |
| row | column, left, 4 apart: "Agree" (`.btn`, disabled until both ticks are on) and "Keep my words here" (quiet, no side padding) | 734.4, 786.4 |
| foot | `p.notice-foot`, Inter 13, pearl-dim | |

The page scrolls at every phone size (the rest block runs past 874).

### 2.11 Forms

| Field | Look | Behaviour to keep |
|---|---|---|
| birth date | three underlined mono fields, centred, 14 apart: Month (8.2em), Day (3.6em), Year (4.8em); 1 pt underline pearl@.3; placeholder words "Month", "Day", "Year" in pearl-faint until set | years from this year minus 18 down to 1930 (18+); the button stays disabled until the date is real (no 31 February) |
| their birthday (between) | the same three fields | years from this year down to 1920 |
| her words (`textarea.tell`) | no box: Cormorant 23, a hair underline, min 150 tall, caret cinnabar | starts with a starter phrase and a space, cursor at the end; at most 600 characters; the button needs two more words than the starter |
| say it your way | the same, 3 rows, at most 240 | needs four words |
| a gift (`input.gift`) | no box: Cormorant 21, centred, hair underline, 320 wide at most, italic faint placeholder "One thing from today", caret cinnabar | at most 90 characters; Return gives; it never leaves the phone |
| invite code (`input.code`) | mono 20, tracking 6, uppercase, centred, 12em, hair underline | web gate only; whether the app has a gate is a flow question |

Native mapping: the date fields can be three `Picker`s with `.menu` style whose labels are drawn as the underlined mono
fields (on iPhone, Safari opens its own system picker for a `<select>`; any system picker is acceptable as long as the
closed field looks like the web). Text: `TextEditor` with `.scrollContentBackground(.hidden)` and `TextField`, both with
`.tint(cinnabar)`, autocapitalisation by sentence, no autocorrect bar styling needed. Keyboard: the gift row sits low
in the lamp room (2.3) and will be under the keyboard; see 7.5.

### 2.12 Other single screens

| Screen | Composition |
|---|---|
| take one | voice "Take one."; 2 x 2 objects (lamp, key, thread, paper); a meta under them that names the lifted object; "Take it" fades in after the first lift (3.10) |
| breath | prompt; orb area with orb (idle) and halo; the prompt dims to .28 while she holds (3.4, 3.7) |
| doors | voice; four doors; under them, when she has no lamp left, a `.note.plain` "A new matter takes a new lamp." The door the guardian guessed is lit; the chosen one opens and the others go to .12 (3.11) |
| shadows | meta (the door), voice, four cards; the chosen card lights, the others fade to 0 and are then removed (7.4) |
| listening | meta "Listening", the orb (idle) in its 190 area; at least 1.8 s |
| sealed matter | meta "The matter", `.matter`, a small seal that stamps after .9 s, a voice line |
| plan | meta, then rows (icon 46 + text) that come in one by one: the lot (a small six-line lot drawn whole-broken-whole-whole-broken-whole, 34 wide), the stars icon (night to act, or between), the small stamped seal (the mark), the lamp icon |
| paywall / shop | meta, voice, the two packs side by side (each max 150: name Cormorant 20, note), a note, a row |
| the clearing acts | a voice line at the top of the column; the act's object below; a hold hint (3.15) |

-----------------------------------------------------------------------------------------------------------------------

## 3. Components

### 3.1 Buttons: `.btn`, `.btn.quiet`

| | Default | Quiet |
|---|---|---|
| shape | capsule, 1 pt border pearl@.32, no fill | no border |
| text | Inter 500 11.5, tracking 2.53, uppercase, pearl | pearl-dim |
| size | padding 14 x 26, min height 48; own width, except in `.answers` (290), `.stack` (full) and the crisis page (full) | same; `.left` variants align to the leading edge and lose the side padding |
| pressed | scale .97 (.15 s) and fill pearl@.06 (.3 s) | same |
| disabled | whole button at opacity .22 (.5 s), no hits | same |
| `.danger` | - | pearl text, 1 pt cinnabar underline, offset 6 |

A `ButtonStyle` reading `configuration.isPressed` and `isEnabled` covers all of it. No haptics on the web (7.8).

### 3.2 Rows, stacks, answers

`.row`: horizontal, 10 apart, centred, wraps to a second line when too wide (the mark-again row does at W 402).
`.stack`: vertical, 10 apart, children full width. `.answers`: vertical, 8 apart, 290 wide. In SwiftUI a wrapping row
needs a small flow `Layout`; `ViewThatFits { HStack; VStack }` is enough for two buttons.

### 3.3 Meta

JetBrains Mono 10.5, tracking 2.31, uppercase, pearl-faint, line height 1.7; `.red` makes it cinnabar. A short label,
never a sentence to read. Parts of a label are separated by a spaced middle dot (" · "), as in "Lot 17 · Following
the Hour".

### 3.4 The voice and how a line arrives

`.voice` / `.voice.small` / the lamp room's size (1.2), italic Cormorant, centred, balanced lines (`text-wrap:
balance`).

A line arrives sentence by sentence (`ui.js say`): the text is split into sentences (each run ending in `.`, `!` or `?`
plus a closing quote, or the trailing rest), each sentence starts at opacity 0 and blur 7 and goes to opacity 1 and
blur 0 over 1.2 s (`ease`); the first starts 60 ms after the line is added, each next one `stagger` later (1000 by
default; 1100 in the lamp room; 1300 / 1400 / 1500 where the copy is long; 0 for `.matter`, which comes in at once);
the line counts as said 800 ms after its last sentence starts. Layout is fixed from the start: hidden sentences
already take their place.

Native recipe that works on iOS 17 without `TextRenderer`: a `ZStack` of N identical copies of the whole paragraph,
where copy i colours sentence i and makes the others `.clear` (concatenated `Text`, same string, same font, so every
copy lays out identically); animate each copy's `opacity` and `blur(radius: 7 -> 0)` on its own. On iOS 18 a
`TextRenderer` can do the same per run. Join sentences with single spaces and no trailing space.

Balanced wrapping: SwiftUI has none. A one-child `Layout` that first measures the text at the proposed width, then
binary-searches the narrowest width that keeps the same height (same number of lines), then centres the text at that
width, reproduces it. Browsers stop balancing past a handful of lines (Chrome: 6); the voice lines are 1-4.

`.dim`: the whole line to opacity .28 over .6 s (the breath prompt while she holds).

### 3.5 Notes

`.note`: Inter 12.5 / 1.5, pearl-faint, at most 325 wide. `.note.plain` is pearl-dim and is used where the note
discloses something ("An AI model reads this, not a person.", "A new matter takes a new lamp.", the purchase note).

### 3.6 Hints

`.hint`: a quiet instruction at the foot, full width, its box ending B + 26 above the bottom edge (top at y 801 at
874), mono 10, tracking 2.4, uppercase, pearl-faint, never touchable. It appears after a delay (default 2.2 s; 1-5 s
by screen), fades in over 1 s, then breathes: opacity 1 -> .35 -> 1 every 3.4 s (`ease-in-out`), forever. When its
step is done it is removed at once, with no fade.

- `tap()`: the hint "Tap to go on" (or "Rest") after 2.4 s by default (0.6-1.6 s on some screens); a tap anywhere on
  the screen that is not a control goes on; taps count only from 350 ms after it is set, so a tap that ended the
  last step cannot skip this one.
- `holdHint`: the hint of a hold. It goes at once when her finger goes down (no fade), and comes back 1.4 s after she
  lets go too early.

### 3.7 The orb

| | Look |
|---|---|
| core | 22 pt circle filled with a radial gradient `#FFFBF2` 0 %, `#F5E9D2` 38 %, transparent 72 %, measured to the box's corner (CSS `circle` = farthest-corner, so the gradient's radius is 15.6 and it reaches transparent at 11.2, just past the edge) |
| glow | the two box-shadows of 1.5, outside the circle only |
| scale | everything scales with `--s` (1 by default): 1 breath idle, 1.7 lamp, 1.4 the lamp act, .6 -> 2.8 call back |
| `.idle` | pulse: every 3.2 s, scale x1.18 and opacity .82 at the middle (`ease-in-out`) |
| `.flicker` | every 2.6 s (`ease-in-out`): x1 at 0 %, x1.07 at 30 %, x.96 at 55 %, x1.04 at 75 %, x1 at 100 % |
| `.out` | no glow; a soft spot: pearl@.35 at the centre to transparent at 65 % |
| `.gold` | core `#FFF6DC` 0 %, `#F4CF7E` 40 %, transparent 72 %; gold glows |
| `.away` | over 1.6 s (`ease`): up 46 pt, to .6 of its scale, opacity 0 |
| changes of state | out, lit and gold switch at once (the orb has no transition on its fill or glow); a flare covers each switch |
| hit area | 190 pt circle (150 in the lamp room); this is what she presses |
| halo (breath only) | a 1 pt ring, pearl@.2, the size of the hit area, scaled by `--h` (.2 at rest), opacity `--ho` (0 at rest) |

While she holds the breath: `--s = 1 + 3.4 (1 - e^(-t/3.4))`, `--h = .18 + .82 (1 - e^(-t/2.8))`,
`--ho = min(.8, t/2)`, t in seconds. On release the orb eases to 1.5 over 1.6 s (`cubic-bezier(.2,.8,.2,1)`), the halo
fades over 1.4 s. `ref/51-lights.png` shows idle, flicker, out and gold side by side.

### 3.8 Night dots

Seven 7 pt circles, 13 apart, 1 pt ring pearl-faint. Lit: fill `#FFF6E4`, no ring, glow `rgba(255,240,210,.7)`.
`.nights.gold`: lit dots `#F4CF7E` with a gold glow. Fill and glow change over .8 s.

### 3.9 The seal

134 pt (small 64; in a plan row 42), drawn in a 120 unit box:

| Layer | Look |
|---|---|
| disc | r 54, cinnabar, opacity 0; .94 when stamped (.12 s) |
| outer ring | r 54, stroke 4.5, cinnabar |
| inner ring | r 47, stroke 1, cinnabar at .7 |
| roughness | disc and rings go through `feTurbulence fractalNoise` (frequency 1.1, 2 octaves, seed 7) and a displacement of 2.6 units: a hand-stamped edge |
| progress | r 63 (outside the seal), stroke 1.2, pearl at .7, round cap, from 12 o'clock clockwise, length = progress x full circle; hidden once stamped |
| syllable | Noto Serif Devanagari 600, 46 (22, 15), cinnabar, paper once stamped (.2 s); nudged 4 (2, 1) pt down from the centre of its line box |
| stamp | .55 s `cubic-bezier(.3,1.6,.5,1)`: scale 1.18 -> .94 at 60 % -> 1; with a cinnabar flare (4.5) |

The rough rings and disc are in `ref/assets/seal-rings@2x/@3x.png` and `seal-disc@2x/@3x.png` (exact renders of the
web's SVG at 134 pt, transparent); scale them for 64 and 42. Draw the progress ring and the syllable natively; place
the syllable by its ink with the old `CentredGlyph` (6) instead of the web's nudge.

### 3.10 The four objects (take one)

98 pt circular buttons in a 2 x 2 grid; each holds a 62 pt line drawing (64 unit box, stroke 1.25, round caps and
joins, pearl; the thread is cinnabar, stroke 1.4) with a soft warm drop shadow. They bob: up 6 pt and back every 6 s
(`ease-in-out`), each 1.7 s further into the cycle than the last (delays 0, -1.7, -3.4, -5.1 s). Lifted: up 10 and x1.18 with a stronger glow
(.5 s, `cubic-bezier(.2,.8,.2,1)`); the others drop to .3; once taken, the others go to 0. Path data in Appendix C.

### 3.11 Doors

A frame 58 x 142, arched (29 29 3 3), 1 pt border pearl@.28, a faint wash from the sill (pearl@.035 to 0), and a
label under it (12 below). Inside, a light at the sill: `radial-gradient(70% 60% at 50% 100%, rgba(245,231,205,.55),
transparent 72%)`, hidden. The lit door (the guardian's guess) shows the light at .55, breathing to .3 every 3.6 s. The
open door: border `rgba(245,231,205,.9)`, glow, and a fuller light `radial-gradient(90% 90% at 50% 80%,
rgba(250,240,220,.85), transparent 80%)` at 1; the other doors go to .12 (.7 s).

### 3.12 Shadow cards

Full width, radius 14, fill white@.015, 1 pt hair border, padding 17 x 20, Cormorant 22, left. Chosen: border
`rgba(245,231,205,.7)`, glow; the rest fade to 0 (.6 s).

### 3.13 The lot (six lines)

A column, bottom line first, 86 wide, lines 7 tall and 9 apart; whole lines full width, broken lines two 41 % bars at
the ends; pearl with a warm glow; the moving line cinnabar with a red glow; ends rounded 1. Each line grows from its
centre (scale-x 0 -> 1) and fades in over .7 s (`cubic-bezier(.2,.8,.2,1)`), one every 420 ms from the bottom.
Small: 46 wide, lines 4 tall, 5 apart (the reading); 34 wide, 3 tall, 4 apart (plan rows).

### 3.14 The sky ring

A 400 unit square scaled to min(86vw, 380):

- fixed: rims r 186 and r 128, stroke .8, pearl@.13; a marker at the top, a small filled pearl triangle pointing down
  (apex 4 units below the top edge, 9 wide, 8 tall, so its base sits 4 units above the edge; the SVG does not clip);
- turning: rim r 148; for each of the 27 mansions, rotated by i x 13.33 deg: a tick from r 128 to r 136 (pearl@.22,
  .8), a star at r 148 (r 2.1, pearl@.55; hers r 3.6 cinnabar; tonight's r 4.2 `#FFF6E4` with glow) and a label 14
  units outside the star (mono 9, tracking .16em, uppercase), drawn in the rotated frame, so it reads upright at the
  top, sideways at the sides and upside down at the bottom. Only two labels are ever shown: hers (cinnabar@.95) and tonight's once the sky stops
  (fades in over 1 s); hers hides when tonight's mansion is the next one on either side;
- the lot appears in its centre.

Motion is in 4.3 (turning by finger, then spinning to tonight).

### 3.15 The clearing's objects

| Act | Object | Interaction (from the web) |
|---|---|---|
| burn | the paper line (3.16) | hold, adding up across touches, 2.8 s: the paper is cut away from the bottom up as it burns; embers rise from the burning edge every 45 ms (4.5); then it is gone |
| seal | the paper line above a seal | hold the seal .9 s (progress ring); the seal flies onto the paper (.5 s, `cubic-bezier(.4,0,.2,1)`, to .8 of its size) and stamps (red flare); the paper fades to .35 (1 s) |
| untie | a 240 pt knot of light | hold 2.4 s, adding up: the knot (a trefoil, radius 13 % of the box) loosens into a gently waving line from 4 % to 96 % of the width (geometry in Appendix C); the heart's glow fades with it; the line dims to 40 % over the last 15 % |
| lamp | an unlit orb (scale 1.4) | one touch lights it (flicker) with a flare |
| send-off | the paper line | drag it up; past 70 pt it flies away (2.4 s, `cubic-bezier(.4,0,.6,1)`: up 60vh, x.5, -4 deg, opacity 0); let go early and it snaps back at once (7.4) |
| call back | a 220 pt area with a small orb (scale .6) and 70 scattered lights | hold, adding up, 4.2 s, or until every light is home: lights drift in while held; the orb grows with the share that is home (to 2.8), then a flare |

On a later night the same act may come again at half the hold (`k = .5`).

### 3.16 The paper line

Max 330 wide, padding 24 x 22, radius 6, 1 pt border paper@.3, fill paper@.045, Cormorant 22 / 1.35, centred. While
burning, `clip-path: inset(0 0 burn% 0)`: a straight edge moving up from the bottom.

### 3.17 Plate, haze and eyes

- Plate: min(70vw, 330) wide, 896:1200, radius 2, clipped. The image fills it without cropping (the plate is the
  image's own shape), at first dimmed: `grayscale(.6) brightness(.38) contrast(.92)`; awake: no filter (2.4 s) and a
  warm glow (2 s). Small: min(42vw, 190) (1.2 s). Close-up: the image scales x2.8 inside the frame about the point
  midway between the eyes (1.5 s, `cubic-bezier(.4,0,.2,1)`); the frame stays put.
- Haze: a layer over the plate: `rgba(205,207,205,.93)` with 140 soft blobs (radius 10-70, half lighter
  `rgba(240,240,236,.35)`, half darker `rgba(150,154,156,.28)`, fading out). Her finger erases with a soft round brush
  of radius max(26, 10 % of the plate width) (opaque .95 at the centre to 0 at the edge), stamped every .35 brush along
  the stroke. Every sixth move and on lift, it is measured on a 24 x 32 copy: the share of samples whose alpha is under
  90/255; at 55 % the rest of the haze fades (1 s) and the step ends .9 s later.
- Eyes: one target per eye at the guardian's eye point (`GUARDIANS[k].eyes`, % of the full 896 x 1200 plate, moved by
  the zoom). Each is a 13 pt ring (1 pt pearl@.6, glow), pulsing like the idle orb every 1.9 s. A touch opens whichever
  unopened eye is nearest, within 64 pt: it becomes an 8 pt cinnabar dot with a red glow (colour and glow over .4 s, the size at once), with a small `#FF8E7E`
  flare. When both are open: after .6 s the plate wakes and both glint (1.6 s: x2.2 and white-hot at 30 %, then x.4
  and gone), then the zoom returns.

### 3.18 The mark

Drawn in a 300 x 470 unit box scaled to min(60vw, 250) wide (`mark.js drawMark`):

| Part | Geometry (units) |
|---|---|
| the stroke of light | x 150, from y 26 to 448, width 1.4, pearl, round caps; broken around the seal (centre 74, r 38, gap 6), the lot (top 172 - 14 to 172 + 127 + 14) and the star (centre 382, r 11, gap 8) |
| the seal | circle r 38 stroke 3 + circle r 32 stroke 1, cinnabar; the syllable 600 30 cinnabar, centred 3 below the seal's centre |
| the lot | six bars from y 172, 24 apart, 124 wide, 7 thick, bottom line lowest; broken lines two 41 % bars; the moving line cinnabar |
| her star | a four-pointed star (r 11, waist .28 r) at y 382; her star's name 34 below, mono 10, tracking 3, uppercase |
| unlit | everything at .16 |
| lit | drawn again at 1 with a warm shadow (blur 10 x scale), clipped to the part above the lit line |

Tracing: her finger must stay within 46 units of the stroke and within 70 of the lit point; the lit point only moves
down; at 97 % it is done. A soft point of light (radius 16 units, `rgba(255,246,228,.95)` to 0) sits at the lit point
while tracing. Done: a flare (r 46, `#F6C9A8`) at the seal and a soft glow on the whole mark (1.2 s).

The kept picture: PNG 1080 x 1620, night ground, a warm radial glow (centre 540, 760; radius 20 -> 760; .10), the mark
at x2.7 centred, top 150; the stamp ("FRIDAY · DEC 11") at y 108, mono 30, tracking 9, pearl@.55; "STILLBURN" at y
1560, mono 22, tracking 8, pearl@.28. Keeping it opens the share sheet (7.5).

### 3.19 Gift words

`.giftwords`: a centred column, 2 apart, of `.giftline`s: Cormorant 21 / 1.35, one line each, never wrapped (the words
are broken into lines of about 24 characters at spaces for a gift, 26 for the vow). Gift lines are pearl, vow lines
pearl-dim. They leave by turning to light (4.5). The web drops the gift's text as soon as the lines are built (the
input is emptied and the variable cleared); natively, keep it only in memory for the animation, never in storage,
logs, analytics or a request.

### 3.20 Packs, ticks, links, the corner word, help cards

Packs: side by side, each at most 150, 1 pt hair border, radius 10, padding 16 x 12, name (Cormorant 20) over a note.
Ticks, links: 2.10. The corner word: `.corner`, a plain text button "Privacy & help", mono 9.5, pearl-dim, 44 tall.
Help cards: 2.8.

### 3.21 Accessibility notes that touch the look

The web labels its drawn controls: "The light", "The lamp", "Seal", "Eye", "Haze", "The knot", "Call it back", the door
names, the mark. Holds and drags have no non-touch path on the web except the eyes; the old Ward screen completed a
burn for VoiceOver and Switch Control without a hold (`burnWithoutHolding`). Give every hold, wipe, drag and trace an
accessibility action that completes it. The ring's hidden labels are hidden by opacity on the web; on iOS hide them
from VoiceOver too.

-----------------------------------------------------------------------------------------------------------------------

## 4. Motion

### 4.1 The clock

Every pause in the flow goes through `wait(ms)`, which is multiplied by `SPEED`: 1 normally, .5 with Reduce Motion,
.12 with `?fast` (a developer switch that also makes every hold a tap). The CSS durations below are not multiplied
(7.4). A native build should keep one clock with the same factors; a launch argument can stand in for `?fast` in
UI tests.

### 4.2 Screens and elements

| What | Duration | Easing | Notes |
|---|---|---|---|
| change of screen | out .55 s, then in .55 s | `ease` | not a cross-fade: the old screen fades out completely (`screen()` waits 560 ms), is removed, then the new one fades in; the ground, dust and grain stay |
| a line's sentence | 1.2 s, opacity 0 -> 1 and blur 7 -> 0 | `ease` | 3.4 |
| `.fade` -> `.fade.on` | 1.1 s, opacity | `ease` | blocks that appear after a line: buttons, rows, notes, date fields, the ring, captions |
| `vanish(el, ms)` | 300 / 400 / 500 / 600 ms, opacity to 0, then removed | `ease` | |
| `.voice.dim` | .6 s | `ease` | |
| hint | appears after its delay over 1 s; then breathes 3.4 s | `ease`; breath `ease-in-out` | |
| button | press .15 s scale; fill .3 s; border .3 s; disabled .5 s | `ease` | |
| sheet | .4 s opacity | `ease` | |
| `.reading > *` | 1 s, opacity and up 6 pt | `ease` | one after another: 250 ms before each meta, 650 ms before anything else |
| `.plan-row` | 1 s, opacity and up 6 pt | `ease` | one every 1.56 s |
| night dot | .8 s fill and glow | `ease` | |
| tick / tick box | .3 s / .2 s | `ease` | |
| ring label | 1 s opacity | `ease` | |

### 4.3 Objects and acts

| What | Duration | Easing / shape |
|---|---|---|
| orb idle pulse | 3.2 s loop | `ease-in-out`; x1.18, opacity .82 at 50 % |
| orb flicker | 2.6 s loop | `ease-in-out`; 1, 1.07 (30 %), .96 (55 %), 1.04 (75 %), 1 |
| orb grows while held (breath) | per frame | `1 + 3.4 (1 - e^(-t/3.4))` |
| orb after the breath | 1.6 s to 1.5 | `cubic-bezier(.2,.8,.2,1)`; halo out 1.4 s `ease` |
| orb grows while tended / vow | per frame | 1.7 + p (tend, 1.4 s) / 1.7 + .8 p (vow, 2.4 s) |
| orb away (vow) | 1.6 s | `ease`; up 46, x.6, to 0 |
| call-back core | .3 s per change | `ease` |
| objects bob | 6 s loop | `ease-in-out`; up 6 at 50 %; offsets 0, -1.7, -3.4, -5.1 s |
| object lift | .5 s | `cubic-bezier(.2,.8,.2,1)`; others' opacity .6 s |
| door light breathing | 3.6 s loop | `ease-in-out`; .55 -> .3 -> .55 |
| door opens | border .6 s, glow .8 s, light .8 s; others .7 s | `ease` |
| card chosen | border .5 s, glow .6 s, others' opacity .6 s | `ease` |
| plate close-up / back | 1.5 s | `cubic-bezier(.4,0,.2,1)` |
| plate wakes | filter 2.4 s, glow 2 s | `ease` |
| plate shrinks | 1.2 s | `ease` |
| haze lifts | 1 s | `ease` |
| eye pulse | 1.9 s loop | `ease-in-out` |
| eye opens | .4 s colour, border and glow; the size changes at once | `ease` |
| eye glint | 1.6 s, once | `ease`; 1 -> 2.2 (30 %) -> .4 and opacity 0 |
| seal progress | per frame, linear in held time | |
| seal stamp | .55 s | `cubic-bezier(.3,1.6,.5,1)`; 1.18 -> .94 (60 %) -> 1; disc .12 s; syllable colour .2 s |
| seal flies to the paper | .5 s | `cubic-bezier(.4,0,.2,1)` |
| lot lines | .7 s each, 420 ms apart | `cubic-bezier(.2,.8,.2,1)` |
| ring turned by finger | follows the angle of the finger about the centre | |
| ring spin to tonight | min(5.6 s, 2.6 s + 1.6 ms per degree): 3.2-5.6 s, since it always makes at least one full turn | ease-out quart `1 - (1 - k)^4`; turns = 1 + min(3, 1.2 x release speed in deg/ms); speed from the last 120 ms of the drag, and a flick under .05 deg/ms counts as .6 |
| paper burning | the hold's progress, linear | |
| paper sent off | 2.4 s | `cubic-bezier(.4,0,.6,1)` |
| knot loosening | the hold's progress through ease-in-out cubic | |
| knot / untie fade | 1.2 s | |
| mark lit glow | 1.2 s | `ease` |
| `.vow-seal` appears | .4 s | `ease` |

Choreography of the main moments, as the web runs them (ms at SPEED 1):

| Moment | Sequence |
|---|---|
| arrival | meta fades in at 700; the line at 1900; "Tap to go on" 2.4 s after it is said |
| birth date given | the date fields become the date in large mono (22) at once; note and button out (300), line out (500); +700; the date turns to light and rises to a point 16 % of the screen's height above its centre (2.2 s); flare r 36; +900 |
| the guardian | wipe; eyes (zoom 1.5 s, hint after 1.4 s); both open, +600 wake + glints; +2000 zoom back; +1500 the line goes (.4 s), name in; +1800 plate small; +900 words (1.5 s apart); tap; plate, words and name out (.6 s); the seal; stamped, +1800 |
| the matter sealed | +900 the small seal stamps (flare r 40 cinnabar 800); the line; +700 |
| the sky | her star's line (1.3 s apart); flare r 30 on her star; +2200 the line goes; the prompt; hint after 1.8 s; she turns it; spin; tonight's star lights, flare r 30; tonight's line; the lot forms (6 x 420 ms); +500 caption; +1400; tap (hint after 1.2 s) |
| a gift | slot out (400); +400; each line rises to the lamp 220 ms after the last (1.9 s each); flare r 44 `#F6C9A8`; "given" line; +1000 |
| tending | hold 1.4 s; lit; flare r 60; meta and the next dot update |
| the vow returned | hold 2.4 s; gold; flare r 70 `#F4CF7E`; slot out; her matter in (`.fade`); +2200 its lines rise into the lamp (#F6D79A, 2 s, 200 ms apart); the small seal over the orb; the orb goes away; +1100 the seal stamps (flare r 60 cinnabar 900); meta "Returned"; line; tap |

### 4.4 Reduced motion

What the web does (`prefers-reduced-motion: reduce`, read once at load):

- These loops stop: objects bobbing, the idle pulse, the flicker, the lit door's breathing, the eyes' pulse, the hint's
  breathing (the hint then simply fades in and stays).
- The eyes' glint does not play either: the rule that stops their pulse (`.eye i { animation: none !important }`)
  also beats the glint's animation. Probably a side effect rather than a choice; the eyes just turn red and go.
- Every `wait()` is halved: sentence staggers, hint delays, the pauses between steps.
- The dust is not drawn at all.
- The ring's spin takes 600 ms.
- Unchanged: CSS transitions and their durations, the sentences' blur, the stamp, the plate's zoom, the paper flying
  off, the orb going away, every particle effect (flares, embers, words turning to light, scattered lights).

Native: follow `accessibilityReduceMotion` live, and do the same as the web, with one correction the web needs anyway
(7.4): halve the fades together with the waits, so nothing is removed mid-fade. Whether to keep the glint, and whether
to go further than the web (cross-fade instead of the paper's flight, the zoom, the words' flight), is a choice to put
to the user; the web does not go further.

### 4.5 Particles (the `#fx` layer)

One full-screen canvas, cleared each frame, drawn additively; frame time capped at 48 ms; it stops when empty.

| Effect | Parameters |
|---|---|
| flare(x, y, {color, r, ms}) | a radial gradient from `color` to transparent, radius r (.6 + t), alpha .9 (1 - t), t linear over ms. Defaults: `#FFF4DE`, r 30, 1100 ms. Uses: stars r 30; birth r 36; eye r 18 `#FF8E7E` 800; stamping r 70 cinnabar 900 (opening seal, clearing seal), r 40 cinnabar 800 (sealed matter), r 60 cinnabar 900 (vow); lamp lit / tended r 60; call back r 70; gift r 44 `#F6C9A8`; mark r 46 `#F6C9A8`; gold r 70 `#F4CF7E`; their star r 30 |
| dissolveToPoint(el, target, {color, ms}) | the element's text is drawn off-screen and sampled every 3 px where alpha > 120; the element hides and each sample becomes a dot (r .9, alpha .8) that waits up to 35 % of ms, then travels a quadratic curve (control point: halfway across +- 60, and 40-160 above the higher of start and target) to the target over 55-80 % of ms with ease-in-out cubic, shrinking from r 1.1 to .6 and alpha .9 to .5; done when all have arrived. Defaults `#F6ECD8`, 2200 ms |
| embers(x0, x1, y, n) | n dots along the edge: rise .03-.10 pt/ms, drift +-.015 with a sway of sin(life x .004 + phase) x .012; radius .8-2.6, shrinking to 40 %; life .9-2.2 s; ember `#D96B27` until 55 %, then ash `#6E5A4E`; alpha .9 (1 - t); a halo of 3 r while young (alpha (.35 - t) x .35) |
| scattered(center, 70) | dots r .7-2.0, alpha .25-.75 twinkling, placed 90 to 90 + 45 % of the screen's longer side away; drifting +-.015 pt/ms; while held, each moves toward the centre at min(d, .05 dt + .0028 d dt); home within 6 pt |
| dust (`#dust`, under the screen) | 46 motes, r .4-1.6, pearl, alpha .05-.27 twinkling (x .6-1, period about 5.2 s), rising .03-.11 pt/ms and drifting +-.03; they wrap from the top to a random place at the bottom; not drawn with Reduce Motion |

In SwiftUI: a `TimelineView(.animation)` + `Canvas` per layer, `.blendMode(.plusLighter)` for the particle layer, an
observable particle store that the flow pushes into, and the dust as its own canvas under the content. To turn text
into dots, draw the `Text` into a small bitmap (`ImageRenderer` or Core Text) and sample it as the web does.

-----------------------------------------------------------------------------------------------------------------------

## 5. Assets

| Asset | Location | Size | Licence | In the iOS package? |
|---|---|---|---|---|
| Cormorant Garamond, roman | `ios/StillburnKit/Sources/StillburnKit/Resources/Fonts/CormorantGaramond-VF.ttf` | 1,195,560 B, variable wght | SIL OFL 1.1 (`OFL-CormorantGaramond.txt`) | yes (the web serves this copy) |
| Cormorant Garamond, italic | `.../Fonts/CormorantGaramond-Italic-VF.ttf` | 715,644 B | OFL 1.1 (same file) | yes |
| Inter | `.../Fonts/Inter-VF.ttf` | 876,576 B, wght + opsz | OFL 1.1 (`OFL-Inter.txt`) | yes |
| JetBrains Mono | `.../Fonts/JetBrainsMono-VF.ttf` | 187,208 B | OFL 1.1 (`OFL-JetBrainsMono.txt`) | yes |
| Noto Serif Devanagari | `.../Fonts/NotoSerifDevanagari-VF.ttf` | 757,692 B | OFL 1.1 (`OFL-NotoSerifDevanagari.txt`) | yes |
| the eight guardian plates | `.../Resources/Plates/{acala, akasagarbha, amitabha, mahasthamaprapta, manjushri, sahasrabhuja, samantabhadra, vairocana}.jpg` | 896 x 1200 JPEG each, 379-425 KB | the repo keeps an art-direction prompt for them (`data/guardians.json`, `art_style_prompt_base`; see `assets/guardians/README.md`) but no licence or record of how they were made | yes (the web serves these copies) |
| grain tile | inline SVG in `app.css:42`; exact renders in this folder: `ref/assets/grain-tile@2x.png` (360 px), `@3x.png` (540 px) | 180 pt tile | made from the repo's own CSS | no: add (or generate at launch) |
| seal rings / disc | drawn by `glyphs.js seal()`; exact renders: `ref/assets/seal-rings@2x/@3x.png`, `seal-disc@2x/@3x.png` (134 pt) | | the repo's own SVG | no: add, or draw natively |
| object drawings (lamp, key, thread, paper), the plan's stars icon | SVG paths in `glyphs.js OBJECT_SVG`, `asking.js STARS_SVG` | 64 unit box | the repo's own | no: port as `Path` (Appendix C) |
| the ground gradient, the ring, the lot, the mark, the knot, the haze, the orb, the dots | code | | | build natively |
| the public pages (privacy, health data, terms, crisis protocol) | `web/*.html`, `web/css/pages.css` | | | link out to `<PUBLIC_SITE_URL>`; do not bundle |
| app icon | `ios/Stillburn/Assets.xcassets/AppIcon.appiconset/icon-1024.png` | 1024 | rendered from the old `AppIconArt` | yes, but it is the old look: a gilt ring round a dark star disc with asterism figures, a red dot at the top, a glowing pearl (7.9) |
| accent colour | `ios/Stillburn/Assets.xcassets/AccentColor.colorset` | `#C8372D` | | yes; matches cinnabar, keep |

Notes:

- The OFL texts must ship with the fonts (they are in the folder already; keep them in the bundle or list them in an
  acknowledgements screen). Total font weight is about 3.7 MB; subsetting to Latin + Devanagari is possible later.
- The plates are 896 px wide: under 3x for the 330 pt plate (990 px), and far under for the x2.8 close-up on the eyes,
  where a 3x phone would need about 2,360 px across the 281 pt plate to stay sharp (each image pixel covers about 2.6
  screen pixels). They look soft there on the web too. Masters at 1792 x 2400 or larger would help both (7.9).
- Resources in the package that the new look does not use: `Book/` (book-cover.jpg, page-paper.jpg), `Compass/`
  (wheel-band.png, star-disc.png), `Sanctuary/` (censer.png, seal.png), `Ward/` (ward-paper.png). `guardians.json`
  carries fields the web does not show (`zodiac_branch_mapping`, `zodiac_signs`, `epithet`, `meta_header`,
  `psychological_mirror`, `heart_mantra`, `sample_vows`); the guardian's
  shown name ("The Sky Vault"), `deva` line, `bija`, words and eye points come from `copy.js GUARDIANS`.

-----------------------------------------------------------------------------------------------------------------------

## 6. The old iOS design code

Verdicts: reuse as is, adapt, or drop. "Look" files only; `Core/` is logic and is left to the logic map, except where
noted.

| File (lines) | Verdict | Why, and what to take |
|---|---|---|
| `Design/Theme.swift` (203) | adapt | Keep `Color(hex:)` as is. Keep `SBFont`'s registration (`CTFontManagerRegisterFontsForURL`, `.process`) and its `has()` family check. Change the palette names: the web's `night` is the old `urushi`, the web's `pearl` `#EAE6DD` is the old `ivory`, and the old `pearl` `#C9E7E2` is the web's `mint`, used in one glow; rename to the web's names or every colour will be wrong. `paper`, `cinnabar`, `cinnabarDeep` and `ember` already match. Drop `lilac`, `ash`, `ink`, `paperShade`, `urushiRaised`, `gilt`, `giltLight`, `giltDeep`, `foil`: none is in the web look. Add the faces the web uses: Cormorant Medium (titles), Inter Regular and Medium (the old `body()` is Inter Light; the web's body is Regular, Light is only for the notice and sheet paragraphs), Devanagari SemiBold (the seal). `metaStyle` defaults to 9.5 pt, tracking .18 em, mint@.68: change to 10.5, .22 em, pearl@.40. Drop `LacquerBackground` (another gradient and a diagonal sheen; the web's ground is in 1.1), `MetaRow` (a two-ended date bar the web does not have), `QuietLink` (an italic link with an arrow; the web uses quiet buttons) and `stillburnDateLine`. `Haptics` can stay for later (7.8). |
| `Design/Ornaments.swift` (138) | adapt one, drop the rest | `CentredGlyph` places a Devanagari syllable by its ink, which is better than the web's 4 pt nudge: reuse it for the seal and the reading's syllable, with a weight (600 for the seal) and a colour (cinnabar, paper when stamped) as parameters. Drop `GiltRim`, `BijaMedallion`, `SignMedallion`, `Medallion` (gilt rims and bead strings; the web's seal is a rough cinnabar ring), `QuietLine` and `TextLink` (the web speaks in `.voice` lines and quiet buttons). |
| `Design/AppIconArt.swift` (44) | drop | Draws the Compass in gilt with a mint pearl. A new icon needs drawing from the new look; that is a design decision (7.9). |
| `Sanctuary/DustField.swift` (244) | adapt | A Core Graphics bitmap that a finger erases, with "how much is clear" measured on the bitmap and tests without a screen: the same machine as the web's haze. Change what is painted (grey .93 and 140 blobs, 3.17), the brush (soft round, radius max(26, 10 % of the width)), the measure (share of a 24 x 32 sample under alpha 90/255) and the threshold (.55, not .3). The seeded generator can stay if snapshots should be deterministic. |
| `Sanctuary/GuardianPlate.swift` (113) | adapt | Keep loading the plate through `GuardianLibrary.plate(for:)`. Remove `.scaleEffect(1.055)`: the web shows the whole plate, and the eye points are percentages of the whole 896 x 1200 image, so the old crop would move the painted eyes by up to 0.9 % of the plate's height (the eyes sit 34-38 % down); under the 2.8x close-up that is about 9 pt, most of the 13 pt eye ring. Drop `PlaceholderEngraving`: all eight plates ship. |
| `Sanctuary/Smoke.swift` (143) | drop | Incense smoke; nothing in the web rises as smoke. |
| `Sanctuary/ShrineArt.swift` (47) | drop | Censer and seal cut-outs; the web's seal is drawn, and there is no censer. |
| `Sanctuary/ShrineCard.swift` (196) | drop | The turning shrine card with dust; the web has no card. |
| `Sanctuary/SanctuaryScreen.swift` (668) | drop | The old evening page. Its `GroundingView` (a light paper sheet with "Call 988" and "Text 988") is replaced by the crisis page of 2.8, which is on the night ground, has each country's lines, the emergency number and the public page; keep only the idea of not letting it be swiped away (`interactiveDismissDisabled`). |
| `Sanctuary/SpeechListener.swift` (173) | drop | Speech input; the web flow has none. |
| `Compass/SkyChart.swift` (322), `Compass/CompassScreen.swift` (116) | drop the look | Rubbing images, asterism figures, Sanskrit marks and a pearl arc; the web's sky is 27 dots, ticks and two labels (3.14). Nothing visual carries over. |
| `Ward/WardScreen.swift` (522) | adapt parts | `Sparks` (glow, then cool to ash) is the web's embers almost exactly: reuse it with the web's numbers (4.5). Its burn keeps what has burned between holds (`burned`), as the web's adding-up hold does. `burnWithoutHolding` is the accessibility path every hold needs (3.21). Drop `BurnFront`'s wandering edge (the web burns with a straight edge) and `ward-paper.png` (the web's paper is a drawn translucent card). |
| `Book/BookCover.swift` (173), `Book/BookPage.swift` (139), `Book/PageCurlBook.swift` (160) | drop | The app was a book; the web is one column of screens. |
| `Keeper/KeeperScreen.swift` (188), `Keeper/KeeperSheets.swift` (255) | drop | Replaced by the Privacy & help sheet (2.9). |
| `Onboarding/OfferScreen.swift` (177), `Onboarding/OnboardingFlow.swift` (150) | drop the look | The opening and the next-lamp screen are new (2.1, 2.12). Any StoreKit wiring inside is logic. |
| `Shell/AppShell.swift` (172) | drop | The book shell. The new root is the layered stage of 1.7 plus a flow coordinator. |
| `Core/Guardian.swift` (99) | keep the loader | `GuardianLibrary`'s plate loading (decoded once) is reusable. `zodiacSigns` and `signsLabel` (the zodiac animals) must never reach a view. |
| `Core/*` (the rest) | not look | For the logic map. |
| `Stillburn/StillburnApp.swift` (18) | adapt | Shows `StillburnRoot()` and installs the evening reminder; the root changes. Keep `AccentColor`; replace the icon (7.9). |
| `Package.swift` (18) | keep | `resources: [.process("Resources")]` and Swift 5 mode are fine. iOS 17 is enough with the layered-copies recipe for sentences (3.4); `TextRenderer` would need iOS 18. |
| `StillburnSnapshots/main.swift` (211) | adapt | Keep the harness (`render(view, name, size)` through `ImageRenderer` at scale 2, no simulator). Change the sizes to 402 x 874 and 375 x 667 (the old 393 x 852, 375 x 647 and 402 x 778 do not match the reference renders), pass T and B explicitly (an `ImageRenderer` has no safe area; the web gallery emulates them the same way), and render the views of Appendix A under the same names, so each native PNG can be laid beside its web reference. |
| `ios/test.sh` (15) | reuse | Runs the checker, then `swift test` with the Command Line Tools flags for swift-testing. |
| `ios/make-icon.sh` (13) | adapt | Renders the icon through the snapshot tool and flattens the alpha channel, which the App Store requires. Keep the pipeline; point it at the new icon view (7.9). |
| `Tests/StillburnKitTests/CoreTests.swift`, `DustTests` | adapt | Tests the erase bitmap without a screen; move them to the haze's numbers (threshold .55). The other tests are logic. |
| `ios/check-screens.py` (94) | adapt | See below. |
| `docs/design/screen-checker.md` (176) | adapt | The by-eye checklist assumes the book: "No date line", `GiltRim`, `QuietLine`/`TextLink`, turn buttons, ".8 opacity". Rewrite those items against this document; keep the rest (one meaning per line, every control answers, nothing jumps, seen not assumed). |

`check-screens.py` can be adapted: it is a line-by-line regex linter over Swift sources and does not depend on the old
screens. Proposed rule set for the new app:

| Rule | Keep / change |
|---|---|
| no Chinese character anywhere in the package (comments too) | keep; also run it over any bundled copy (JSON or strings files) |
| no zodiac animal in a string | change: the copy already uses animal words in idioms that are not her animal: the block "Two Tigers, One Bowl" (and "Two tigers, one bowl", "the other tiger" in its lines), the lot "The Tiger's Tail" ("You step on the tiger's tail..."), the lot "The Ram at the Fence" ("A ram at the fence..."). Allow those lines by name, flag any other animal word, and flag any view that reads `zodiacSigns`, `signsLabel`, `branch` or `zodiac` |
| faint text below .7 | change: the web uses .40 on purpose (7.1). Flag any pearl opacity not in the ladder of 1.1 instead, so values stay in the token set |
| date line | drop: the web shows the day, hour and moon on arrival, the date on the reading and the mark's stamp |
| second way on (`QuietLink`) | drop |
| bare circle | drop: the web draws plain circles (dots, halo, tick box, rims) |
| loose syllable | keep if `CentredGlyph` is reused: flag `SBFont.deva(` in views |
| new: brand faces only | flag `Font.system(` and text styles (`.body`, `.title` ...) outside the font file's fallback |
| new: colours from the palette | flag hex literals outside the palette file |
| new: the hard rules that can be read in code | the app target has no model SDK and no model endpoint, and only the API client makes requests (to `<API_BASE_URL>`); no request type carries the birth date (only the mansion number and guardian go to the server); the gift text is never referenced by the API client; the birth year list stops at this year minus 18. Consent before her words are sent is better as a unit test |

-----------------------------------------------------------------------------------------------------------------------

## 7. Conflicts, open questions, and what not to copy from the web

### 7.1 Contrast (needs the user)

The web's faint text (meta 10.5, notes 12.5, hints 10, at pearl@.40) is 3.3:1; a hint at the bottom of its breath is
1.4:1; the cinnabar grade label is 3.4-3.8:1. All fail WCAG AA for small text. The old checker required .7 or more.
Matching the web keeps these values; raising them changes the look. A middle way that changes nothing by default: when
the system's Increase Contrast is on, draw faint as dim (.66) and stop the hint's breathing.

### 7.2 Dynamic Type (needs a decision)

The web's sizes are fixed (and fluid by width only); the old app's README already lists Dynamic Type as "a decision
still to make". The layouts are composed to the point (slots, the lamp room's fixed areas), so this spec uses fixed
sizes (`Font.custom(_, fixedSize:)`). Bold Text can be honoured cheaply (Cormorant Medium, Inter Medium).

### 7.3 Sentences on iOS 17

The per-sentence blur is done with layered copies (3.4), which works on iOS 17. No minimum-version change is needed
for the look.

### 7.4 Web behaviours not to copy (or to copy knowingly)

- With Reduce Motion, `wait()` is halved but CSS fades are not: `vanish` removes an element when its fade is half done,
  and a screen change removes the old screen part-way through its fade. Halve both natively.
- The reading's two rules (46 x 1) and its 20 pt end spacer are empty flex items; when the reading is taller than the
  screen (every phone) they shrink to 0 and do not show. Measured: 0 tall at 874, 1 tall at a 1500 pt viewport. The
  intent is a visible hairline, but on a phone they have never shown. Decide which to build (recommend: draw them).
- When an element is removed, the centred column re-centres at once (a jump), e.g. the doors' line leaving, the take-one
  grid after "Take it". Natively the reflow can be animated with the same fade; either is defensible, but pick one.
- The chosen shadow card jumps up when the others are removed: they get `display: none` 400 ms after the choice,
  before their .6 s fade has finished.
- The send-off paper snaps back with no animation when let go too early.
- The hint's 1 s fade-in and its breathing start on the same class, so they fight over opacity (how it shows depends
  on the browser). Natively: fade in over 1 s, then breathe.
- The ring's hidden labels are there for screen readers; hide them.

### 7.5 Native needs the web does not have

- The keyboard: on a 402 x 874 phone the keyboard and its suggestions bar cover roughly the bottom 336 pt, so the gift
  row ("Give it", y 542.9-590.9) is hidden; on the SE (keyboard about 260 of 667 pt) the gift input itself
  (403.8-447.8) is hidden too, and so is the telling screen's "Give it to me" (421.8-469.8; at 874 it just clears the
  keyboard at 484.4-532.4). Lift the lamp room's lower half, or scroll, while typing; keep "Give it to me" reachable.
- Keeping the mark: the web shares a PNG or downloads it. Natively: `ShareLink` / `UIActivityViewController` with the
  1080 x 1620 PNG. "Save Image" needs `NSPhotoLibraryAddUsageDescription`.
- Portrait lock; status bar light on dark; launch screen `#0B0C0E` with nothing on it (the web's first frame is the
  bare ground).

### 7.6 iPad

The web is a 460 pt column on any wide screen, with the corner word at the column's edge, not the screen's. iPad is
not designed. Either ship iPhone-only or centre the column and put the corner word at the screen's corner.

### 7.7 Pending changes that would move screens (not reopened here)

Doc 14 §4 (`docs/review-2026-12-08/14-app-review-again.md`, 2026-12-09) lists changes for App Review. The web at
`10ea427` already has some (the "Privacy & help" corner with "Talk to someone tonight", the AI notice and its two
ticks, 18+). Not yet in the web, and each would move a screen in this document:

- §4.1 the reading reordered: the block's name as the title at the top, then the verdict; the lot folded into a small
  seal-like mark (lines and number) that opens to show its name, grade and poem; the remedy button on the first
  screenful (2.5).
- §4.2 the "When it gives" wording (marked for the user to decide).
- §4.3 more in the corner menu: Lamps, About, Talk to someone tonight, and a free "Set this lamp down"; perhaps a
  more neutral name or an icon for the menu (2.9, 3.20).
- §4.4 (for the user to decide) no names of the Western zodiac's constellations on the first path: the sky's caption shows "the
  scales of Libra" for the sample (2.7; `MANSION_STARS` in `rules.js`), plus the chosen nights and "between".
- §4.6 plainer labels: "Your reading" to "What holds you", "Cast from ..." to "From the night, your star, and your
  words".
- §4.7 a small "Report" beside each model-written line (the restated matter, the model's line in the verdict).

Build the reading, the sheet and the sky's caption from data-driven parts so these land cheaply.

### 7.8 Haptics

The web has none. The old app had a soft tap and a success tick on sealing. A light impact on each stamp and on a hold
completing would suit the look, but it is an addition: off unless the user agrees.

### 7.9 Assets to decide

- The app icon is the old Compass in gilt and mint; nothing in the new look is gilt. A new icon needs a design (the lit
  lamp on night, or the stamped seal, are the new look's own marks).
- Plate masters at 2x the current size would make the eyes' close-up sharp.
- The repo has no licence or provenance record for the plates (only the art-direction prompt in `data/guardians.json`);
  confirm the rights before release. (Doc 14 §4.10 also asks for a review of the Sanskrit names and syllables; that is copy.)

-----------------------------------------------------------------------------------------------------------------------

## Appendix A. Reference renders

All in `ios/docs/rebuild/ref/`: 68 PNGs at 2x with a JSON beside each (the
box, font, tracking, colour and opacity of every visible element). Rendered from the prototype's own CSS and JS at
`10ea427` by headless Chrome with phone emulation (DevTools `Emulation.setDeviceMetricsOverride`, touch, scale 2); the
safe areas are emulated by restating the CSS padding rules with T and B (an `<style>` in the gallery page). Chrome,
not Safari: anti-aliasing and line balancing can differ slightly; the numbers come from the CSS and hold for both.

402 x 874, T 62, B 34: `01-gate` (web only), `02-arrival`, `03-breath`, `04-take`, `05-take-lifted`, `06-birth`,
`07-plate-haze`, `08-plate-eyes` (one eye opened), `09-plate-name`, `10-seal-invite`, `11-doors`, `12-doors-chosen`,
`13-shadows`, `14-notice`, `15-tell`, `16-listening`, `17-confirm`, `18-probe`, `19-sealed`, `20-paywall`, `21-plan`,
`22-between`, `23-declined`, `24-sky-born`, `25-sky-lot`, `26-reading`, `26b-reading-full` (the whole scroll),
`27-burn` (42 % burnt), `28-seal`, `29-untie`, `30-lamp-act`, `31-callback`, `32-mark-trace`, `33-mark-again`,
`34-lamp-first`, `35-lamp-rest`, `36-night-ask`, `37-night-gift`, `38-night-giftwords`, `39-night-tend`,
`40-night-seventh`, `41-vow-gold`, `42-vow-returned`, `43-shop`, `44-sanctuary`, `45-crisis`, `46-privacy`,
`47-privacy-erase`, `48-privacy-help`, and four specimen sheets: `49-type`, `50-controls` (buttons, answers, stack,
ticks, links), `51-lights` (orb idle / flicker / out / gold, dots), `52-seals` (held at 62 %, stamped, small, plan
row, the lot large and small, the syllable).

375 x 667 (SE, compact), T 20, B 0: `se-02-arrival`, `se-06-birth`, `se-08-plate-eyes`, `se-09-plate-name`,
`se-11-doors`, `se-14-notice`, `se-15-tell`, `se-25-sky-lot`, `se-26-reading`, `se-35-lamp-rest`,
`se-36-night-ask`, `se-37-night-gift`, `se-45-crisis`, `se-46-privacy`, `se-49-type`.

Sample data used everywhere: born 15 March 1998 (her star the Root, guardian Akasagarbha, "The Sky Vault", syllable
`trah`), sealed 10 Dec 2026, door Work, shadow "One above you" (the Hidden Hand), lot 17 "Following the Hour", a tight
knot, moving line 6; tonight the Maiden, a Break night; a mark "For Friday". The sample account says the AI is on and
names "Example Provider" (a placeholder). The crisis views use a US time zone.

Tooling (`ref-src/`), to render again after a web change:

```
node ref-src/serve.mjs <repo> 5391     # read-only: serves web/css, web/js, the package's fonts and plates, and ref-src under /g/
node ref-src/shoot.mjs ref ref-src/jobs.json   # needs Google Chrome; one PNG + JSON per job
```

`gallery.js` builds each view from the prototype's own modules; `jobs.json` lists the views, sizes and settle times;
`grain.html` and `seal.html` produced `ref/assets/`. Nothing in the repository was changed.

## Appendix B. CSS to SwiftUI, quick reference

| CSS | SwiftUI |
|---|---|
| `ease`, `ease-in-out`, `cubic-bezier(a,b,c,d)` | `.timingCurve(a, b, c, d, duration:)` with (.25,.1,.25,1), (.42,0,.58,1) |
| `@keyframes` loops | `PhaseAnimator` or `keyframeAnimator` (iOS 17) with the same stops |
| `opacity` on a container | `.compositingGroup().opacity()` (so overlapping children fade as one) |
| `letter-spacing: k em` | `.tracking(k * size)` |
| `text-transform: uppercase` | `.textCase(.uppercase)` |
| `text-wrap: balance` | the balancing `Layout` of 3.4 |
| `line-height: L` | `.lineSpacing((L - natural) * size)` (1.2) |
| `max-width: n em` | `.frame(maxWidth: n * size)` |
| `clamp(a, k vw, b)` | `min(max(a, k * W / 100), b)` from a root `Metrics` value |
| `env(safe-area-inset-*)` | the root `GeometryProxy.safeAreaInsets`, passed down with W, H |
| radial-gradient(130% 90% at 50% 36%) | a `Canvas`: translate to (.5 W, .36 H), scale x by 1.3 W / .9 H, fill a radial gradient of radius .9 H with stops 0 / .46 / 1 |
| `box-shadow` | a grown, blurred copy masked to outside the shape (1.5) |
| `filter: drop-shadow` | `.shadow(color:radius:)` |
| `filter: grayscale(.6) brightness(.38) contrast(.92)` | in the same order: `.grayscale(0.6)`, then `.colorMultiply(Color(white: 0.38))` (CSS brightness multiplies; SwiftUI's `.brightness` adds), then `.contrast(0.92)`; compare with `ref/07-plate-haze.png` |
| canvas `'lighter'` | `.blendMode(.plusLighter)` |
| `clip-path: inset(0 0 p% 0)` | `.mask(alignment: .top) { Rectangle().frame(height: h * (1 - p)) }` |
| `pointer-events: none` | `.allowsHitTesting(false)` |
| press-and-hold with progress | `DragGesture(minimumDistance: 0)` for down/up and a `TimelineView` (or display link) for progress |

## Appendix C. Line art (from `glyphs.js` and `asking.js`, 64 unit box)

Stroke 1.25, round caps and joins, pearl, unless noted. SVG path syntax as written (M, L, l, h, v, C, c, S, a, z, with
implicit line-tos after M); convert by hand or with a small path parser.

```
lamp    M32 9c3.6 5.2 5.8 8.4 5.8 12.2a5.8 5.8 0 0 1-11.6 0C26.2 17.4 28.4 14.2 32 9z
        M32 27v6
        M17 35h30c-.6 8.2-6.8 13.6-15 13.6S17.6 43.2 17 35z
        M26 53.5h12
key     circle (21,21) r 9.5; circle (21,21) r 3.2
        M27.8 27.8 52 52   M45.5 45.5 51 40   M40.5 40.5 45 36
thread  (cinnabar #C8372D, stroke 1.4)
        M8 46c7-1 9-14 17-17 7-2.6 13 4 9.6 9.4-3.4 5.4-12.6 1.6-9.2-6.4C29 23.6 41 20 46.5 25.5 51 30 52 38 57 40
paper   M12 20.5 32 13l20 7.5v24L32 52l-20-7.5z   M32 13v39   M18 27.5l8 3M18 33.5l8 3
stars   circle (32,32) r 21 at opacity .55; filled circle (32,11) r 3.2;
        filled circles (50.2,42.5) and (13.8,42.5) r 2 at opacity .7
```

The knot (`fx.js knot`), in the 240 pt box, centre (cx, cy), R = .13 x 240 = 31.2, 261 points (i = 0...260,
t = 2 pi i / 260):

```
knot  x = cx + R (sin t + 2 sin 2t)          y = cy + R (cos t - 2 cos 2t) + .3 R
line  x = lerp(.04 w, .96 w, i / 260)        y = cy + 3 sin(3 pi i / 260)
drawn point = lerp(knot, line, e), e = easeInOutCubic(progress); stroke 1.6 #EDE3CF, shadow rgba(242,226,196,.7)
blur 8; alpha 1, falling to .4 over the last 15 % of progress; heart: radial r 18 at (cx, cy + .3 R),
rgba(255,246,228,.95) -> 0, alpha 1 - e
```
