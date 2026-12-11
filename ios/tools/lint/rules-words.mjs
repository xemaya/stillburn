// The lint rules of stream A, Rules & Words (architecture.md 4.1, 9.2). index.mjs loads this module when it exists.
//
// Besides `rules`, this module exports the JS reader the rules and make-words share: `tokens` (strings, templates,
// regexes, comments skipped), `jsUnits` (the functions of a web module: top-level functions, `const` functions and the
// function members of `const` objects) and `unitHash` (the marker hash: the first 8 hex of the sha256 of the unit's
// source, `export ` dropped, whitespace collapsed; for a top-level function exactly as script-map hashes it).
//
//   node ios/tools/lint/rules-words.mjs --hash <file.js>[#<name>]   print the units of web/js/<file> and their hashes
//
// Patterns that would name what they ban are built from pieces, so this file passes its own rules.

import fs from 'node:fs';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { fileURLToPath, pathToFileURL } from 'node:url';

const KIT = 'StillburnKit/';
const RULES = KIT + 'Sources/StillburnRules/';
const swift = (rel) => /\.swift$/.test(rel);
const inRules = (rel) => rel.startsWith(RULES) && swift(rel);

// ---------------------------------------------------------------- the JS reader

/** Tokens of a JS module: string, template (cooked parts, expression sources), regex, word, number, punct. */
export function tokens(src) {
  const out = [];
  let i = 0;
  const n = src.length;
  let prev = null;
  const regexOK = () => {
    if (!prev) return true;
    if (prev.type === 'punct') return !/^[)\]}]$/.test(prev.value);
    if (prev.type === 'word') return /^(return|typeof|instanceof|in|of|new|delete|void|throw|case|do|else|yield|await)$/.test(prev.value);
    return false;
  };
  const readTemplate = (start) => {
    let j = start + 1;
    let raw = '';
    while (j < n) {
      const c = src[j];
      if (c === '\\') { raw += src.slice(j, j + 2); j += 2; continue; }
      if (c === '`') return { end: j + 1, raw, closed: true };
      if (c === '$' && src[j + 1] === '{') return { end: j + 2, raw, closed: false };
      raw += c; j++;
    }
    throw new Error('unterminated template');
  };
  const cooked = (raw) => (0, eval)('`' + raw.replace(/`/g, '\\`') + '`');
  let depth = 0;
  const tplStack = [];
  while (i < n) {
    const c = src[i];
    if (c === '/' && src[i + 1] === '/') { const e = src.indexOf('\n', i); i = e < 0 ? n : e; continue; }
    if (c === '/' && src[i + 1] === '*') { const e = src.indexOf('*/', i + 2); if (e < 0) throw new Error('unterminated comment'); i = e + 2; continue; }
    if (/\s/.test(c)) { i++; continue; }
    if (c === "'" || c === '"') {
      let j = i + 1;
      while (j < n && src[j] !== c) j += src[j] === '\\' ? 2 : 1;
      if (j >= n) throw new Error('unterminated string');
      const t = { type: 'string', value: (0, eval)(src.slice(i, j + 1)), at: i, end: j + 1, depth };
      out.push(t); prev = t; i = j + 1; continue;
    }
    if (c === '`') {
      const r = readTemplate(i);
      const t = { type: 'template', parts: [cooked(r.raw)], exprs: [], at: i, depth };
      if (r.closed) { t.end = r.end; out.push(t); prev = t; i = r.end; continue; }
      tplStack.push({ t, depth, exprStart: r.end }); depth++; i = r.end; continue;
    }
    if (c === '}' && tplStack.length && tplStack[tplStack.length - 1].depth === depth - 1) {
      const top = tplStack[tplStack.length - 1];
      top.t.exprs.push(src.slice(top.exprStart, i).trim());
      depth--;
      const r = readTemplate(i);
      top.t.parts.push(cooked(r.raw));
      if (r.closed) { tplStack.pop(); top.t.end = r.end; out.push(top.t); prev = top.t; i = r.end; continue; }
      top.exprStart = r.end; depth++; i = r.end; continue;
    }
    if (c === '/' && regexOK()) {
      let j = i + 1; let cls = false;
      while (j < n) { const d = src[j]; if (d === '\\') { j += 2; continue; } if (d === '[') cls = true; else if (d === ']') cls = false; else if (d === '/' && !cls) break; j++; }
      j++;
      while (j < n && /[a-z]/.test(src[j])) j++;
      const t = { type: 'regex', value: src.slice(i, j), at: i, end: j, depth }; out.push(t); prev = t; i = j; continue;
    }
    if (/[A-Za-z_$]/.test(c)) {
      let j = i; while (j < n && /[\w$]/.test(src[j])) j++;
      const t = { type: 'word', value: src.slice(i, j), at: i, end: j, depth }; out.push(t); prev = t; i = j; continue;
    }
    if (/[0-9]/.test(c)) {
      let j = i; while (j < n && /[\w.]/.test(src[j])) j++;
      const t = { type: 'number', value: src.slice(i, j), at: i, end: j, depth }; out.push(t); prev = t; i = j; continue;
    }
    if (c === '}' || c === ')' || c === ']') depth--;
    const t = { type: 'punct', value: c, at: i, end: i + 1, depth };
    if (c === '{' || c === '(' || c === '[') depth++;
    out.push(t); prev = t; i++;
  }
  // The literals inside template expressions count too ("Call ${sos.join(' or ')}").
  for (const t of [...out]) {
    if (t.type !== 'template') continue;
    for (const e of t.exprs) for (const x of tokens(e)) if (x.type === 'string' || x.type === 'template') out.push({ ...x, at: t.at, end: t.end, nested: true });
  }
  return out;
}

/** The marker hash of a unit's source: export dropped, whitespace collapsed, first 8 hex of sha256. */
export const unitHash = (text) => createHash('sha256').update(text.replace(/\s+/g, ' ')).digest('hex').slice(0, 8);

/**
 * The functions of a web module, each { name, text }:
 *  - `function f() {...}` and `export (async) function f() {...}`: from `async`/`function` to the closing brace;
 *  - `const f = (...) => ...` at the top level: from `const` to the end of the initializer (before `;`);
 *  - the function members of a top-level `const O = { ... }`: `O.m`, from the key to the end of the member.
 */
export function jsUnits(src) {
  const toks = tokens(src).filter((t) => !t.nested);
  const units = [];
  /** Index of the token closing the bracket opened at toks[k]. */
  const closeOf = (k) => {
    const open = toks[k].value; const close = { '{': '}', '(': ')', '[': ']' }[open];
    let d = 0;
    for (let j = k; j < toks.length; j++) {
      if (toks[j].type !== 'punct') continue;
      if (toks[j].value === open) d++;
      else if (toks[j].value === close) { d--; if (d === 0) return j; }
    }
    throw new Error('unbalanced');
  };
  /** The end of an expression starting at toks[k]: the token before a `,` `;` or closing bracket at its depth. */
  const exprEnd = (k) => {
    let j = k;
    for (; j < toks.length; j++) {
      const t = toks[j];
      if (t.type === 'punct' && '([{'.includes(t.value)) { j = closeOf(j); continue; }
      if (t.type === 'punct' && (t.value === ',' || t.value === ';' || ')]}'.includes(t.value))) return j - 1;
      // A new top-level statement on the next line ends an arrow body without a semicolon.
      if (j > k && t.type === 'word' && t.depth === 0 && /^(export|const|let|function|async|class|import)$/.test(t.value)) {
        const before = src.slice(toks[j - 1].end, t.at);
        if (before.includes('\n')) return j - 1;
      }
    }
    return j - 1;
  };
  const isFunctionValue = (k) => {
    const t = toks[k];
    if (t.type === 'word' && (t.value === 'function' || t.value === 'async')) return true;
    if (t.type === 'punct' && t.value === '(') { const c = closeOf(k); return toks[c + 1]?.value === '=' && toks[c + 2]?.value === '>'; }
    if (t.type === 'word' && toks[k + 1]?.value === '=' && toks[k + 2]?.value === '>') return true;
    return false;
  };
  for (let k = 0; k < toks.length; k++) {
    const t = toks[k];
    if (t.depth !== 0 || t.type !== 'word') continue;
    // function f(...) { ... }, async function, function*
    if (t.value === 'function' || (t.value === 'async' && toks[k + 1]?.value === 'function')) {
      const prevTok = toks[k - 1];
      if (prevTok && prevTok.depth === 0 && prevTok.type === 'punct' && prevTok.value === '=') continue;
      let j = t.value === 'async' ? k + 2 : k + 1;
      if (toks[j]?.value === '*') j++;
      const name = toks[j]?.value;
      const paren = j + 1;
      if (toks[paren]?.value !== '(') continue;
      const brace = closeOf(paren) + 1;
      if (toks[brace]?.value !== '{') continue;
      const end = closeOf(brace);
      units.push({ name, text: src.slice(t.at, toks[end].end) });
      k = end;
      continue;
    }
    if (t.value === 'const' && toks[k + 1]?.type === 'word' && toks[k + 2]?.value === '=') {
      const name = toks[k + 1].value;
      const v = k + 3;
      if (isFunctionValue(v)) {
        const end = exprEnd(v);
        units.push({ name, text: src.slice(t.at, toks[end].end) });
        k = end;
        continue;
      }
      if (toks[v]?.value === '{') {
        const close = closeOf(v);
        // Members at depth 1 inside the object: `key: value` or `key(...) {...}`.
        let m = v + 1;
        while (m < close) {
          const key = toks[m];
          if (key.type !== 'word' && key.type !== 'string' && key.type !== 'number') { m++; continue; }
          const keyName = key.type === 'string' ? key.value : key.value;
          if (key.type === 'word' && (key.value === 'async' || key.value === 'get' || key.value === 'set') && toks[m + 1]?.type === 'word' && toks[m + 2]?.value === '(') {
            const brace = closeOf(m + 2) + 1;
            const end = closeOf(brace);
            units.push({ name: `${name}.${toks[m + 1].value}`, text: src.slice(key.at, toks[end].end) });
            m = end + 1; continue;
          }
          if (toks[m + 1]?.value === '(') {
            const brace = closeOf(m + 1) + 1;
            const end = closeOf(brace);
            units.push({ name: `${name}.${keyName}`, text: src.slice(key.at, toks[end].end) });
            m = end + 1; continue;
          }
          if (toks[m + 1]?.value === ':') {
            const valueStart = m + 2;
            const end = exprEnd(valueStart);
            if (isFunctionValue(valueStart)) units.push({ name: `${name}.${keyName}`, text: src.slice(key.at, toks[end].end) });
            m = end + 1;
            continue;
          }
          m++;
        }
        k = close;
      }
    }
  }
  return units;
}

// ---------------------------------------------------------------- what is ported where

/** The web modules ported in StillburnRules, and the units of theirs the port leaves out, with the reason. */
const PORTED = {
  'rules.js': {},
  'copy.js': {},
  'safety.js': {},
  'bounds.js': { re: 'new RegExp(s): the patterns are JSRegex sources' },
  'where.js': { timeZone: 'the zone is passed in (Intl in the browser)' },
};
/** Units of other modules that StillburnRules ports (Compose): these must have a marker; the rest are B's. */
const PORTED_ELSEWHERE = { 'asking.js': ['markFor'], 'reading.js': ['actNight', 'compose'], 'mark.js': ['markOf', 'markOfLamp', 'stampOf'],
  'lines.js': ['lineFor', 'gcd'], 'dust.js': ['dustLevel'] };

function unitsOf(root, file) {
  const p = path.join(root, '..', 'web/js', file);
  if (!fs.existsSync(p)) return null;
  return jsUnits(fs.readFileSync(p, 'utf8'));
}

function rulesFiles(root) {
  const base = path.join(root, RULES);
  const out = [];
  const walk = (d) => {
    for (const e of fs.readdirSync(d, { withFileTypes: true })) {
      const p = path.join(d, e.name);
      if (e.isDirectory()) walk(p);
      else if (e.name.endsWith('.swift')) out.push(p);
    }
  };
  if (fs.existsSync(base)) walk(base);
  return out;
}

const MARKER = /\/\/\s*js:\s*([\w-]+\.js)#([\w$.]+)\s+([0-9a-f]{8})\b/g;
const CAL = 'Cal' + 'endar';

// ---------------------------------------------------------------- the rules

export const rules = [
  {
    id: 'generated-header',
    about: 'StillburnRules *.generated.swift and the rules-test generated Swift start with their generator\'s header',
    applies: (rel) => /\.generated\.swift$/.test(rel) && (rel.startsWith(RULES) || rel.startsWith(KIT + 'Tests/StillburnRulesTests/')),
    check(file) {
      const ok = /^\/\/ GENERATED by ios\/tools\/(?:make-words\.mjs|fixtures\/make-fixtures\.mjs) from .*\. Do not edit\.$/m.test(file.lines[0] ?? '');
      return ok ? [] : [{ line: 1, message: 'no "// GENERATED by ios/tools/... Do not edit." header' }];
    },
  },
  {
    id: 'generated-any',
    about: 'no `Any` in generated Swift (architecture.md 4.1)',
    applies: (rel) => /\.generated\.swift$/.test(rel),
    check(file) {
      const out = [];
      file.bare.split('\n').forEach((l, i) => { if (/\bAny\b/.test(l)) out.push({ line: i + 1, message: 'Any' }); });
      return out;
    },
  },
  {
    id: 'js-markers',
    about: 'StillburnRules: every `// js: file#name hash` marker names a web unit with that hash (stale, orphan)',
    applies: inRules,
    check(file, ctx) {
      const out = [];
      const cache = new Map();
      for (const m of file.text.matchAll(MARKER)) {
        const [, jsFile, name, hash] = m;
        const line = file.text.slice(0, m.index).split('\n').length;
        if (!cache.has(jsFile)) cache.set(jsFile, unitsOf(ctx.root, jsFile));
        const units = cache.get(jsFile);
        if (!units) { out.push({ line, message: `web/js/${jsFile} does not exist` }); continue; }
        const u = units.find((x) => x.name === name);
        if (!u) out.push({ line, message: `orphan: ${jsFile}#${name} is not a function of the web module` });
        else if (unitHash(u.text) !== hash) out.push({ line, message: `stale: ${jsFile}#${name} is ${unitHash(u.text)} now (re-port it)` });
      }
      return out;
    },
  },
  {
    id: 'js-markers-missing',
    about: 'every function of rules.js, copy.js, safety.js, bounds.js and where.js (and the Compose parts) has its marker in StillburnRules',
    applies: (rel) => rel === RULES + 'Rules/Rules.swift',
    check(file, ctx) {
      const all = rulesFiles(ctx.root).map((p) => fs.readFileSync(p, 'utf8')).join('\n');
      const marked = new Set([...all.matchAll(MARKER)].map((m) => `${m[1]}#${m[2]}`));
      const out = [];
      for (const [jsFile, skip] of Object.entries(PORTED)) {
        for (const u of unitsOf(ctx.root, jsFile) ?? []) {
          if (skip[u.name] || marked.has(`${jsFile}#${u.name}`)) continue;
          out.push({ line: 1, message: `missing: ${jsFile}#${u.name} ${unitHash(u.text)} has no marker in StillburnRules` });
        }
      }
      for (const [jsFile, names] of Object.entries(PORTED_ELSEWHERE)) {
        const units = unitsOf(ctx.root, jsFile) ?? [];
        for (const name of names) {
          const u = units.find((x) => x.name === name);
          if (!u) out.push({ line: 1, message: `${jsFile}#${name} is gone from the web` });
          else if (!marked.has(`${jsFile}#${name}`)) out.push({ line: 1, message: `missing: ${jsFile}#${name} ${unitHash(u.text)} has no marker in StillburnRules` });
        }
      }
      return out;
    },
  },
  {
    id: 'native-words',
    about: 'NativeWords.swift: every entry carries `// native: <id>` (and stays COPY-PENDING until approved)',
    applies: (rel) => rel === RULES + 'Words/NativeWords.swift',
    check(file) {
      const out = [];
      const lines = file.lines;
      lines.forEach((l, i) => {
        if (!/^\s*(?:public\s+)?static\s+(?:let|func)\b/.test(l)) return;
        // The comment block right above the entry.
        let j = i - 1; const block = [];
        while (j >= 0 && /^\s*\/\//.test(lines[j])) { block.push(lines[j]); j--; }
        if (!block.some((b) => /\/\/\s*native:\s*[a-z0-9-]+/.test(b))) out.push({ line: i + 1, message: 'an entry without `// native: <id>`' });
      });
      return out;
    },
  },
  {
    id: 'rules-no-clock',
    about: 'StillburnRules is pure: no Date(), Date.now, DateFormatter, the current calendar, zone or locale; a calendar only in FoundationLunar',
    applies: inRules,
    check(file) {
      const out = [];
      const bans = [
        [new RegExp('\\bDate\\s*\\(\\s*\\)'), 'Date()'], [/\bDate\.now\b/, 'Date.now'], [/\bDateFormatter\b/, 'DateFormatter'],
        [new RegExp(`\\b${CAL}\\.(?:current|autoupdatingCurrent)\\b`), 'the current calendar'],
        [/\bTimeZone\.(?:current|autoupdatingCurrent)\b/, 'the current zone'], [/\bLocale\.(?:current|autoupdatingCurrent)\b/, 'the current locale'],
      ];
      if (!file.rel.endsWith('/Days/FoundationLunar.swift')) bans.push([new RegExp(`\\b${CAL}\\s*\\(`), 'a Foundation calendar (only FoundationLunar)']);
      file.bare.split('\n').forEach((l, i) => { for (const [re, what] of bans) if (re.test(l)) out.push({ line: i + 1, message: what }); });
      return out;
    },
  },
  {
    id: 'year-key-internal',
    about: 'the year key of the guardian (rules.js branchOf) is never public',
    applies: inRules,
    check(file) {
      const out = [];
      const word = 'bra' + 'nch';
      file.bare.split('\n').forEach((l, i) => {
        // A function or a table (static, or top level) named for it; LotInput.yearBranch is a lot input, public by design.
        const fn = new RegExp(`\\b(?:public|open)\\b[^\\n]*\\b(?:func\\s+\\w*${word}|static\\s+(?:let|var)\\s+\\w*${word})`, 'i');
        const top = new RegExp(`^(?:public|open)\\s+(?:let|var)\\s+\\w*${word}`, 'i');
        if (fn.test(l) || top.test(l)) out.push({ line: i + 1, message: 'public year key' });
      });
      return out;
    },
  },
];

// ---------------------------------------------------------------- CLI: print the units of a web module

if (process.argv[1] && import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href) {
  const i = process.argv.indexOf('--hash');
  if (i < 0) { console.error('usage: node ios/tools/lint/rules-words.mjs --hash <file.js>[#<name>]'); process.exit(2); }
  const [jsFile, only] = process.argv[i + 1].split('#');
  const repo = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..', '..');
  const units = jsUnits(fs.readFileSync(path.join(repo, 'web/js', jsFile), 'utf8'));
  for (const u of units) if (!only || u.name === only) console.log(`// js: ${jsFile}#${u.name} ${unitHash(u.text)}`);
}
