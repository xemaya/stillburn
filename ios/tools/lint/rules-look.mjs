// The look rules (D; architecture.md 9.1, map-look 6 "check-screens" and 1.1): brand faces only, colours from the
// palette only, and the pearl opacity ladder. They read the code that draws: the Kit library and the app target. The
// snapshot and desk tools, test support and tests may use system faces and colours for their own chrome. One shell
// rule rides along: the session token lives in a file (D3 a), so the Keychain store is built nowhere until Q4 changes.
//
// A rule is { id, about, applies(rel) -> bool, check(file, ctx) -> [{ line, message }] } (see rules-core.mjs). Each
// rule reads `bare` (comments and string contents blanked), so a comment or a string that names a banned call is not
// a finding. Patterns that would name what they ban are built from pieces, so this file passes its own rules.

const KIT = 'StillburnKit/Sources/StillburnKit/';
const FACES = KIT + 'Theme/Faces.swift';
const PALETTE = KIT + 'Theme/Palette.swift';
const draws = (rel) => /\.swift$/.test(rel) && (rel.startsWith(KIT) || rel.startsWith('Stillburn/'));
const KEYCHAIN = KIT + 'Platform/KeychainTokenStore.swift';

/** The pearl opacities the web uses (map-look 1.1), and no others. 0 is allowed too: a gradient's clear end. */
export const LADDER = [1, 0.8, 0.7, 0.66, 0.6, 0.55, 0.5, 0.4, 0.35, 0.32, 0.3, 0.28, 0.22, 0.2, 0.16, 0.13, 0.06, 0.035, 0.03];
const onLadder = (x) => x === 0 || LADDER.some((s) => Math.abs(s - x) < 1e-9);

/** Every match of `re` in `s`, with its 1-based line. */
function each(re, s) {
  const out = [];
  const g = new RegExp(re.source, re.flags.includes('g') ? re.flags : re.flags + 'g');
  for (let m = g.exec(s); m; m = g.exec(s)) {
    out.push({ m, line: s.slice(0, m.index).split('\n').length });
    if (m[0] === '') g.lastIndex++;
  }
  return out;
}

const SYS = 'sys' + 'tem';
const STYLES = ['largeTitle', 'title', 'title2', 'title3', 'headline', 'subheadline', 'body', 'callout', 'footnote', 'caption', 'caption2'];
/** The bundled faces' family and file names (Resources/Fonts): a font made by name must name one of them. */
const BRAND = /^(?:Cormorant ?Garamond|Inter|JetBrains ?Mono|Noto ?Serif ?Devanagari)(?:$|[- ])/;
const HUES = ['red', 'green', 'blue', 'gray', 'grey', 'yellow', 'orange', 'pink', 'purple', 'brown', 'cyan', 'mint', 'indigo', 'teal',
  'primary', 'secondary', 'tertiary', 'quaternary', 'accentColor'].join('|');
/** Where a colour is painted as such: text, grounds, borders, fills, shadows. Black and white are tones elsewhere (masks,
 *  cuts, gradients of alpha, colorMultiply) and are allowed there. */
const PAINT = 'foregroundStyle|foregroundColor|background|tint|border|stroke|strokeBorder|fill';

const FACE_CALLS = [
  [new RegExp(`\\bFont\\.${SYS}\\b|\\.font\\(\\s*\\.${SYS}\\b|\\.${SYS}\\(\\s*size:`), 'a system face'],
  [new RegExp(`\\bFont\\.(?:${STYLES.join('|')})\\b|\\.font\\(\\s*\\.(?:${STYLES.join('|')})\\b`), 'a system text style'],
  [new RegExp(`\\b(?:UI|NS)Font\\.(?:\\w*${SYS[0].toUpperCase() + SYS.slice(1)}Font|${SYS}Font|preferredFont)\\b|\\bCTFontCreateUIFontForLanguage\\(`),
    'a system face'],
];
/** Fonts made by name (read in `code`, where the strings are kept): the name must be a bundled face. */
const NAMED_FACES = [
  new RegExp(`(?:\\bFont|\\.font\\(\\s*)\\.cus` + `tom\\(\\s*"([^"]*)"`),
  /\bCTFontCreateWithName\(\s*"([^"]*)"/,
  /\b(?:UI|NS)Font\(\s*name:\s*"([^"]*)"/,
];

const COLOUR_CALLS = [
  [/\bColor\(\s*(?:red:|hue:|\.sRGB|\.displayP3|\.linearSRGB|\.sRGBLinear|uiColor:|nsColor:|cgColor:|")/, 'a colour literal'],
  [/\b(?:UI|NS)Color\(\s*(?:red:|hue:|displayP3Red:|srgbRed:|calibratedRed:|deviceRed:|named:|cgColor:|")/, 'a colour literal'],
  [/\b(?:UI|NS)Color\.(?!init\b|white\b|black\b|clear\b)[a-z]\w*/, 'a platform colour'],
  [/\bCGColor\(\s*(?:srgbRed:|red:|genericRGBRed:|colorSpace:)|#colorLiteral/, 'a colour literal'],
  [/\brgb\(\s*0x/, 'a colour literal'],
  [new RegExp(`\\bColor\\.(?:${HUES})\\b`), 'a system colour'],
  [new RegExp(`\\.(?:${PAINT}|color|colorMultiply)\\(\\s*\\.(?:${HUES})\\b|\\bcolor:\\s*\\.(?:${HUES})\\b`), 'a system colour'],
  [new RegExp(`\\.(?:${PAINT})\\(\\s*(?:Color\\.|\\.)?(?:white|black)\\b|\\.(?:${PAINT})\\(\\s*Color\\(\\s*white:|\\bcolor:\\s*(?:Color\\.|\\.)(?:white|black)\\b`),
    'black or white painted where the night or the pearl belongs'],
];

export const rules = [
  {
    id: 'brand-faces',
    about: 'text is set only in the bundled faces, through Faces (map-look 1.2; no system face or text style)',
    applies: (rel) => draws(rel) && rel !== FACES,
    check(file) {
      const out = [];
      const hint = 'set text with Faces (Cormorant Garamond, Inter, JetBrains Mono, Noto Serif Devanagari) or a TextRole';
      for (const [re, what] of FACE_CALLS) {
        for (const { line } of each(re, file.bare)) out.push({ line, message: `${what}: ${hint}` });
      }
      for (const re of NAMED_FACES) {
        for (const { m, line } of each(re, file.code)) {
          if (!BRAND.test(m[1])) out.push({ line, message: `"${m[1]}" is not one of the bundled faces: ${hint}` });
        }
      }
      return out;
    },
  },
  {
    id: 'palette-only',
    about: 'every colour is a named constant of Theme/Palette.swift (map-look 1.1)',
    applies: (rel) => draws(rel) && rel !== PALETTE,
    check(file) {
      const out = [];
      for (const [re, what] of COLOUR_CALLS) {
        for (const { line } of each(re, file.bare)) {
          out.push({ line, message: `${what}: name it in Theme/Palette.swift (map-look 1.1) and draw with the name (Palette.cg and Palette.mix for Core Graphics and blends)` });
        }
      }
      return out;
    },
  },
  {
    id: 'pearl-ladder',
    about: "every literal pearl alpha is a step of map-look 1.1's ladder; no literal alpha is stacked on a step",
    applies: draws,
    check(file) {
      const out = [];
      const num = '([0-9]*\\.?[0-9]+)';
      const literal = [
        new RegExp(`\\brgb\\(\\s*0x[Ee][Aa][Ee]6[Dd][Dd]\\s*,\\s*${num}\\s*\\)`),
        new RegExp(`\\bpearl\\.opacity\\(\\s*${num}\\s*\\)`),
        new RegExp(`\\bPalette\\.pearl\\(\\s*${num}\\s*\\)`),
      ];
      for (const re of literal) {
        for (const { m, line } of each(re, file.bare)) {
          const x = Number(m[1]);
          if (!onLadder(x)) out.push({ line, message: `pearl at ${m[1]}: not on the ladder of map-look 1.1 (${LADDER.join(', ')})` });
        }
      }
      for (const { m, line } of each(new RegExp(`\\b(pearlDim|pearlFaint|hair)\\.opacity\\(\\s*${num}\\s*\\)`), file.bare)) {
        const x = Number(m[2]);
        if (x !== 0 && x !== 1) out.push({ line, message: `${m[1]} at ${m[2]}: a literal alpha on a step makes a value off the ladder; use Palette.pearl(<step>)` });
      }
      if (file.rel === PALETTE) {
        const decl = /pearlLadder\s*:\s*\[Double\]\s*=\s*\[([^\]]*)\]/.exec(file.bare);
        const listed = decl ? decl[1].split(',').map((s) => Number(s.trim())) : [];
        const same = listed.length === LADDER.length && listed.every((x, i) => Math.abs(x - LADDER[i]) < 1e-9);
        if (!same) {
          const line = decl ? file.bare.slice(0, decl.index).split('\n').length : 1;
          out.push({ line, message: "Palette.pearlLadder differs from map-look 1.1's ladder, which rules-look.mjs holds" });
        }
      }
      return out;
    },
  },
  {
    id: 'token-file',
    about: 'the session token is kept in a file (D3 a, Q4): the Keychain store is written but built nowhere, as the privacy page says',
    applies: (rel) => draws(rel) && rel !== KEYCHAIN,
    check(file) {
      const out = [];
      for (const { line } of each(new RegExp('\\bKeychain' + 'TokenStore\\s*\\('), file.bare)) {
        out.push({ line, message: 'the Keychain outlives the app (D3 b): keep FileTokenStore until Q4 changes and the privacy page and terms say so' });
      }
      return out;
    },
  },
];
