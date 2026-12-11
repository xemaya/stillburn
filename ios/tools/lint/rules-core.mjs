// The core lint rules (S0; architecture.md 9.1, with R2, R12, R16 and the hard-rule table of 1.x).
// A adds rules-words.mjs, D adds rules-look.mjs; index.mjs loads whichever exist.
//
// A rule is { id, about, applies(rel) -> bool, check(file, ctx) -> [{ line, message }] }.
//   rel   the path relative to ios/, with forward slashes (e.g. "StillburnKit/Sources/StillburnFlow/Flow.swift")
//   file  { rel, text, lines, code, bare, codeLines, debug }
//         code: the text with comments blanked (strings kept); bare: comments and string contents blanked;
//         debug[i]: line i+1 sits inside an `#if DEBUG` branch. Non-Swift files: code = bare = text.
//   ctx   { release, root }   root: the ios/ folder being linted
// Patterns that would name what they ban are built from pieces, so this file passes its own rules.

import fs from 'node:fs';
import path from 'node:path';

const SWIFT = /\.swift$/;
const KIT = 'StillburnKit/';
const SRC = KIT + 'Sources/';

/** The code that ships in the app: the four library targets and the app target. Tools, test support and tests don't. */
const SHIPPING = [SRC + 'StillburnRules/', SRC + 'StillburnWire/', SRC + 'StillburnFlow/', SRC + 'StillburnKit/', 'Stillburn/'];
const shipping = (rel) => SWIFT.test(rel) && SHIPPING.some((p) => rel.startsWith(p));
const swift = (rel) => SWIFT.test(rel);
/** Third-party licence texts are kept verbatim. */
const licence = (rel) => /\/OFL-[^/]*\.txt$/.test(rel);
const text = (rel) => !licence(rel);
/** Generated or test data (fixtures, goldens, tapes, walks, contract copies) and anything named *.generated.*. */
const generated = (rel) => rel.startsWith(KIT + 'Tests/') || /\.generated\.[^/]+$/.test(rel);
/** Text that ships besides Swift: the app target, the Xcode project, the Kit's resources (S0 review H7). */
const shippingText = (rel) => !licence(rel) && (rel.startsWith('Stillburn/') || rel.startsWith('Stillburn.xcodeproj/')
  || rel.startsWith(SRC + 'StillburnKit/Resources/'));

/** Every match of `re` (global) in `s`, with its 1-based line. */
function matches(re, s) {
  const out = [];
  const g = new RegExp(re.source, re.flags.includes('g') ? re.flags : re.flags + 'g');
  for (let m = g.exec(s); m; m = g.exec(s)) {
    out.push({ index: m.index, text: m[0], groups: m, line: s.slice(0, m.index).split('\n').length });
    if (m[0] === '') g.lastIndex++;
  }
  return out;
}

// Ideographs, radicals and kana: U+2E80-2FDF, 3040-30FF, 3400-4DBF, 4E00-9FFF, F900-FAFF, 20000-3FFFF (5.5).
const IDEO = [[0x2E80, 0x2FDF], [0x3040, 0x30FF], [0x3400, 0x4DBF], [0x4E00, 0x9FFF], [0xF900, 0xFAFF], [0x20000, 0x3FFFF]];
// CJK punctuation, the ideographic space and the fullwidth forms: U+3000-303F, FE30-FE4F, FF00-FFEF. Never raw; as an
// escape only where the JS whitespace and the safety normalisation are ported and tested (S0 review A5).
const PUNCT = [[0x3000, 0x303F], [0xFE30, 0xFE4F], [0xFF00, 0xFFEF]];
const within = (ranges) => (cp) => ranges.some(([lo, hi]) => cp >= lo && cp <= hi);
const isIdeo = within(IDEO);
const isPunct = within(PUNCT);
const isHan = (cp) => isIdeo(cp) || isPunct(cp);
const ESCAPES_OK = [SRC + 'StillburnRules/JS/', SRC + 'StillburnRules/Safety/', KIT + 'Tests/StillburnRulesTests/'];

/** Every \u{...} (Swift, JS) and \uXXXX (JSON, JS; a surrogate pair read as one) escape in `s`, with its code point. */
function escapes(s) {
  const out = [];
  for (const m of matches(/\\u\{([0-9A-Fa-f]{1,6})\}|\\u([dD][89abAB][0-9A-Fa-f]{2})\\u([dD][c-fC-F][0-9A-Fa-f]{2})|\\u([0-9A-Fa-f]{4})/, s)) {
    const g = m.groups;
    let cp;
    if (g[1]) cp = parseInt(g[1], 16);
    else if (g[2]) cp = 0x10000 + ((parseInt(g[2], 16) - 0xD800) << 10) + (parseInt(g[3], 16) - 0xDC00);
    else cp = parseInt(g[4], 16);
    out.push({ line: m.line, cp });
  }
  return out;
}

/** The top-level public types of StillburnRules, StillburnWire and StillburnFlow, read once per run (S0 review D5). */
let shared = null;
function sharedTypes(root) {
  if (shared) return shared;
  shared = new Map();
  const decl = /^(?:@[A-Za-z_]+(?:\([^)]*\))?[ \t]+)*(?:nonisolated[ \t]+)?(?:public|open)[ \t]+(?:final[ \t]+)?(?:indirect[ \t]+)?(?:class|struct|enum|protocol|actor|typealias)[ \t]+([A-Za-z_][A-Za-z0-9_]*)/gm;
  const walk = (dir) => {
    if (!fs.existsSync(dir)) return;
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
      const p = path.join(dir, e.name);
      if (e.isDirectory()) walk(p);
      else if (SWIFT.test(e.name)) {
        for (const m of fs.readFileSync(p, 'utf8').matchAll(decl)) if (!shared.has(m[1])) shared.set(m[1], path.relative(root, p));
      }
    }
  };
  for (const t of ['StillburnRules', 'StillburnWire', 'StillburnFlow']) walk(path.join(root, SRC + t));
  return shared;
}

/** The import allowlist: Apple's frameworks, the test framework, the package's own modules (no other SDK). */
const IMPORTS = new Set([
  'Swift', '_Concurrency', 'Foundation', 'Dispatch', 'Darwin', 'Observation', 'Synchronization', 'RegexBuilder',
  'os', 'OSLog', 'SwiftUI', 'UIKit', 'AppKit', 'Combine', 'StoreKit', 'CryptoKit', 'Security', 'DeviceCheck',
  'CoreGraphics', 'CoreText', 'CoreImage', 'ImageIO', 'QuartzCore', 'UniformTypeIdentifiers', 'LinkPresentation',
  'Photos', 'CoreHaptics', 'AudioToolbox', 'Accelerate', 'simd', 'Metal', 'MetalKit', 'GameplayKit', 'Vision',
  'JavaScriptCore', 'AVFoundation', 'Testing', 'PackageDescription',
  'StillburnRules', 'StillburnWire', 'StillburnFlow', 'StillburnKit', 'StillburnTestSupport',
]);

/** Hosts a URL literal may name: Apple's, the web's help directory (copy.js HELP), the loopback for live tests. */
const HOSTS = [/(^|\.)apple\.com$/, /^findahelpline\.com$/, /^127\.0\.0\.1$/, /^localhost$/];

const KEYS = [
  ['a secret-key token', new RegExp('\\b' + 's' + 'k-[A-Za-z0-9_-]{16,}')],
  ['a cloud access key id', new RegExp('\\b' + 'AK' + 'IA[0-9A-Z]{16}\\b')],
  ['a source-host token', new RegExp('\\b' + 'gh' + '[pousr]_[A-Za-z0-9]{30,}')],
  ['a chat-bot token', new RegExp('\\b' + 'xo' + 'x[abprs]-[A-Za-z0-9-]{10,}')],
  ['a browser API key', new RegExp('\\b' + 'AI' + 'za[0-9A-Za-z_-]{35}\\b')],
  ['a private key', new RegExp('-----' + 'BEGIN [A-Z ]*PRIVATE ' + 'KEY-----')],
];
/** A long value given to anything named like a key, secret, token or password: `clientSecret`, `APP_SECRET=`, `authToken:`
 *  (S0 review H4), typed or not (`let authToken: String = "..."`). In code the value must be a string literal, so
 *  `token = decoder.singleValueContainer()` is not one; in config and data files a bare value counts too. UUIDs
 *  (account tokens in tests) are not keys. */
const ASSIGNED_QUOTED = /(?:api[_-]?key|secret|token|password|passwd)["']?(?:\s*:\s*[A-Za-z_][\w.?<>\[\]]*\s*(?==))?\s*[:=]\s*["'](?![0-9a-fA-F]{8}-[0-9a-fA-F]{4}-)[A-Za-z0-9_\-+/=.]{24,}/i;
const ASSIGNED_ANY = /(?:api[_-]?key|secret|token|password|passwd)["']?\s*[:=]\s*["']?(?![0-9a-fA-F]{8}-[0-9a-fA-F]{4}-)[A-Za-z0-9_\-+/=.]{24,}/i;
const CODE = /\.(swift|mjs|js|cjs)$/;

export const rules = [
  {
    id: 'han',
    about: 'no Han, kana or CJK punctuation in Swift, generated and test data, or shipping text; raw or escaped '
      + '(\\u{...}, \\uXXXX); CJK punctuation and fullwidth escapes only in Rules/JS, Rules/Safety and the rules tests',
    applies: (rel) => swift(rel) || generated(rel) || shippingText(rel),
    check(file) {
      const out = [];
      file.lines.forEach((l, i) => {
        for (const ch of l) if (isHan(ch.codePointAt(0))) { out.push({ line: i + 1, message: `U+${ch.codePointAt(0).toString(16).toUpperCase()}` }); break; }
      });
      const punctOK = ESCAPES_OK.some((p) => file.rel.startsWith(p));
      for (const e of escapes(file.text)) {
        if (isIdeo(e.cp) || (isPunct(e.cp) && !punctOK)) out.push({ line: e.line, message: `escaped U+${e.cp.toString(16).toUpperCase()}` });
      }
      return out;
    },
  },
  {
    id: 'scripts-concurrency',
    about: 'Scripts/: no Task { or Task(...), Task.detached, Task.sleep, async let, task groups, DispatchQueue, Date(), Date.now, '
      + 'Calendar.current or .autoupdatingCurrent, print(, bare catch {} (3.10)',
    applies: (rel) => rel.startsWith(SRC + 'StillburnFlow/Scripts/') && swift(rel),
    check(file) {
      const bans = [
        [/\bTask\s*(?:<[^>]*>)?\s*(?:\(|\{)/, 'an unstructured Task (use spawn)'], [/\bTask\.detached\b/, 'Task.detached'],
        [/\bTask\.sleep\b/, 'Task.sleep (use the Stage wait)'], [/\basync\s+let\b/, 'async let'],
        [/\bwith(?:Throwing)?(?:Discarding)?TaskGroup\b/, 'a task group'], [/\bDispatchQueue\b/, 'DispatchQueue'],
        [/\bDate\s*\(\s*\)/, 'Date() (use s.day)'], [/\bDate\.now\b/, 'Date.now (use s.day)'],
        [/\bCalendar\.(?:current|autoupdatingCurrent)\b/, 'the current calendar'],
        [/\bprint\s*\(/, 'print('], [/\bcatch\s*\{\s*\}/, 'a bare catch {}'],
      ];
      return bans.flatMap(([re, what]) => matches(re, file.bare).map((m) => ({ line: m.line, message: what })));
    },
  },
  {
    id: 'ip-literal',
    about: 'no IP literal other than 127.0.0.1 (or ::1), IPv4 or ::-compressed IPv6, at the end of a sentence too',
    applies: text,
    check(file) {
      const v4 = /(?<!\d)(?<!\d\.)(?:(?:25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)\.){3}(?:25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)(?!\.?\d)/;
      const h = '[0-9A-Fa-f]{1,4}';
      const v6 = new RegExp(`(?<![0-9A-Za-z_:.])(?:${h}(?::${h}){0,6})?::(?:${h}(?::${h}){0,6})?(?![0-9A-Za-z_:])`);
      const out = matches(v4, file.text).filter((m) => m.text !== '127.0.0.1').map((m) => ({ line: m.line, message: m.text }));
      for (const m of matches(v6, file.text)) {
        if (m.text === '::1' || m.text === '::') continue;
        out.push({ line: m.line, message: m.text });
      }
      return out;
    },
  },
  {
    id: 'url',
    about: "no URL other than a <PLACEHOLDER>, Apple's, the web's help directory, the loopback, tel: and sms:",
    applies: text,
    check(file) {
      const out = [];
      for (const m of matches(/\b([a-zA-Z][a-zA-Z0-9+.-]*):\/\/([^\s"'`<>\\)\]},;]*)/, file.text)) {
        const rest = m.groups[2];
        const after = file.text[m.index + m.text.length];
        // A placeholder host: https://<API_BASE_URL>, or one filled in at run time (${...} in JS, \(...) in Swift).
        if (rest === '' && (after === '<' || after === '$' || after === '\\')) continue;
        const host = rest.split(/[/?#]/)[0].replace(/[$\\].*$/, '').replace(/:\d*$/, '').replace(/^[^@]*@/, '').toLowerCase();
        if (HOSTS.some((h) => h.test(host))) continue;
        out.push({ line: m.line, message: m.text });
      }
      for (const m of matches(/\b(mailto|facetime|facetime-audio|skype|whatsapp):/i, file.code)) {
        out.push({ line: m.line, message: m.text + ' (only tel: and sms:)' });
      }
      return out;
    },
  },
  {
    id: 'key-shaped',
    about: 'no key-shaped strings (API keys, tokens, private keys)',
    applies: text,
    check(file) {
      const out = KEYS.flatMap(([what, re]) => matches(re, file.text).map((m) => ({ line: m.line, message: what })));
      const assigned = CODE.test(file.rel) ? ASSIGNED_QUOTED : ASSIGNED_ANY;
      for (const m of matches(assigned, file.text)) out.push({ line: m.line, message: 'a long literal assigned to a key, secret, token or password' });
      return out;
    },
  },
  {
    id: 'copy-pending',
    about: '--release: no COPY-PENDING copy left (G9), in Swift and in the project file (its Info.plist keys)',
    applies: (rel) => swift(rel) || rel.endsWith('.pbxproj'),
    check(file, ctx) {
      if (!ctx.release) return [];
      return matches(/COPY-PENDING/, file.text).map((m) => ({ line: m.line, message: 'copy not approved yet' }));
    },
  },
  {
    id: 'no-defaults',
    about: 'no UserDefaults, @AppStorage or @SceneStorage anywhere (E3, R12)',
    applies: swift,
    check(file) {
      return matches(/\bUserDefaults\b|@AppStorage\b|@SceneStorage\b/, file.bare).map((m) => ({ line: m.line, message: m.text }));
    },
  },
  {
    id: 'logging',
    about: 'shipping code: print(, NSLog, os_log and Logger( only inside #if DEBUG (E4, R12)',
    applies: shipping,
    check(file) {
      return matches(/\b(?:print|NSLog|os_log|Logger)\s*\(/, file.bare)
        .filter((m) => !file.debug[m.line - 1])
        .map((m) => ({ line: m.line, message: m.text.replace(/\s*\($/, '(') + ' outside #if DEBUG' }));
    },
  },
  {
    id: 'type-names',
    about: 'no type named Host, Progress or Storefront (R2); in the Kit and the app, no type named like a public type of '
      + 'Rules, Wire or Flow (Links, Haptics, Motion, ...), which would shadow it there (S0 review D5)',
    applies: swift,
    check(file, ctx) {
      const out = matches(/\b(?:class|struct|enum|protocol|actor|typealias|associatedtype)\s+(Host|Progress|Storefront)\b/, file.bare)
        .map((m) => ({ line: m.line, message: m.text }));
      if (ctx.root && (file.rel.startsWith(SRC + 'StillburnKit/') || file.rel.startsWith('Stillburn/'))) {
        const names = sharedTypes(ctx.root);
        for (const m of matches(/\b(?:class|struct|enum|protocol|actor|typealias)\s+([A-Za-z_][A-Za-z0-9_]*)/, file.bare)) {
          const home = names.get(m.groups[1]);
          if (home) out.push({ line: m.line, message: `${m.groups[1]} shadows the type in ${home}` });
        }
      }
      return out;
    },
  },
  {
    id: 'ios-only',
    about: '#if os(iOS) only under StillburnKit/Sources/StillburnKit/Platform/ (R16)',
    applies: (rel) => swift(rel) && !rel.startsWith(SRC + 'StillburnKit/Platform/'),
    check(file) {
      return matches(/^[ \t]*#(?:if|elseif)\b[^\n]*\bos\(\s*iOS\s*\)/m, file.bare).map((m) => ({ line: m.line, message: '#if os(iOS)' }));
    },
  },
  {
    id: 'never-the-animal',
    about: 'shipping code: no zodiac or signsLabel outside Rules/Mansions.swift; no branch outside StillburnRules/Rules/',
    applies: shipping,
    check(file) {
      const out = [];
      if (file.rel !== SRC + 'StillburnRules/Rules/Mansions.swift') {
        for (const m of matches(/zodiac|signsLabel/i, file.text)) out.push({ line: m.line, message: m.text });
      }
      if (!file.rel.startsWith(SRC + 'StillburnRules/Rules/')) {
        for (const m of matches(/branch/i, file.text)) out.push({ line: m.line, message: m.text });
      }
      return out;
    },
  },
  {
    id: 'imports',
    about: "Swift imports only Apple's frameworks, Testing and the package's modules (no model SDK)",
    applies: swift,
    check(file) {
      const re = /^[ \t]*(?:@[A-Za-z_]+(?:\([^)]*\))?[ \t]+)*(?:(?:public|package|internal|fileprivate|private)[ \t]+)?import[ \t]+(?:(?:class|struct|enum|func|var|let|typealias|protocol)[ \t]+)?([A-Za-z_][A-Za-z0-9_]*)/m;
      return matches(re, file.bare).filter((m) => !IMPORTS.has(m.groups[1])).map((m) => ({ line: m.line, message: 'import ' + m.groups[1] }));
    },
  },
];
