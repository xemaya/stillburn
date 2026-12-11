#!/usr/bin/env node
// The source lint (S0; architecture.md 9.1). Node 22 only: no python3, no Xcode.
//
//   node ios/tools/lint/index.mjs [<ios dir>] [--release] [--list]
//
// Walks ios/ (not docs/, build output, snapshots or live-test files), loads rules-core.mjs (S0) and, when they exist,
// rules-words.mjs (A) and rules-look.mjs (D), and runs every rule over the files it applies to. A finding prints as
// `ios/<path>:<line>: [<rule>] <message>`; any finding fails the run (exit 1). `--release` also fails on COPY-PENDING.
// Swift files are seen three ways: as written; with comments blanked (strings kept); and bare, with comments and
// string contents blanked, so a rule about code is not tripped by a comment or a string that names what it bans.

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const release = args.includes('--release');
const root = path.resolve(args.find((a) => !a.startsWith('--')) ?? path.join(here, '..', '..'));

/** Folders never linted: the design docs (they quote what the rules ban), build output, local test output. */
const SKIP_TOP = new Set(['docs', '.snapshots', '.live']);
const SKIP_ANY = new Set(['.build', '.swiftpm', 'node_modules', 'xcuserdata', 'DerivedData', '.git']);
const TEXT = /\.(swift|mjs|js|cjs|json|md|sh|txt|plist|xcprivacy|entitlements|storekit|pbxproj|xcscheme|xcconfig|ya?ml|strings|xcstrings|stringsdict)$/;

function files(dir, rel = '') {
  const out = [];
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const r = rel ? rel + '/' + e.name : e.name;
    if (e.isDirectory()) {
      if (SKIP_ANY.has(e.name) || (!rel && SKIP_TOP.has(e.name))) continue;
      out.push(...files(path.join(dir, e.name), r));
    } else if (e.isFile() && TEXT.test(e.name)) {
      out.push(r);
    }
  }
  return out;
}

/** Swift source with every comment blanked to spaces (newlines kept); with `strings`, string contents too (the quotes
 *  stay). Strings, interpolations and raw strings are followed, so `//` inside a string is not a comment and a
 *  comment inside an interpolation is. */
export function stripComments(src, { strings = false } = {}) {
  const out = src.split('');
  const n = src.length;
  const stack = [{ kind: 'code', parens: 0 }];
  let i = 0;
  while (i < n) {
    const top = stack[stack.length - 1];
    if (top.kind === 'code') {
      const c = src[i];
      if (c === '/' && src[i + 1] === '/') {
        while (i < n && src[i] !== '\n') out[i++] = ' ';
        continue;
      }
      if (c === '/' && src[i + 1] === '*') {
        let depth = 0;
        while (i < n) {
          if (src[i] === '/' && src[i + 1] === '*') { depth++; out[i] = out[i + 1] = ' '; i += 2; continue; }
          if (src[i] === '*' && src[i + 1] === '/') { depth--; out[i] = out[i + 1] = ' '; i += 2; if (depth === 0) break; continue; }
          if (src[i] !== '\n') out[i] = ' ';
          i++;
        }
        continue;
      }
      if (c === '#' || c === '"') {
        let j = i;
        while (src[j] === '#') j++;
        if (src[j] === '"') {
          const multi = src.startsWith('"""', j);
          stack.push({ kind: 'str', hashes: j - i, multi });
          i = j + (multi ? 3 : 1);
          continue;
        }
        i = Math.max(j, i + 1);
        continue;
      }
      if (c === '(') top.parens++;
      else if (c === ')') {
        if (top.parens === 0 && stack.length > 1) { stack.pop(); i++; continue; }
        top.parens = Math.max(0, top.parens - 1);
      }
      i++;
      continue;
    }
    // Inside a string literal.
    const hashes = '#'.repeat(top.hashes);
    if (src[i] === '\\' && src.startsWith(hashes, i + 1)) {
      const k = i + 1 + top.hashes;
      if (src[k] === '(') { stack.push({ kind: 'code', parens: 0 }); i = k + 1; continue; }
      if (strings) for (let x = i; x <= k && x < n; x++) if (src[x] !== '\n') out[x] = ' ';
      i = k + 1;
      continue;
    }
    const close = (top.multi ? '"""' : '"') + hashes;
    if (src.startsWith(close, i)) { stack.pop(); i += close.length; continue; }
    if (!top.multi && src[i] === '\n') { stack.pop(); i++; continue; }
    if (strings && src[i] !== '\n') out[i] = ' ';
    i++;
  }
  return out.join('');
}

/** Per line: inside the true branch of `#if DEBUG` (or the `#else` of `#if !DEBUG`), at any depth. */
export function debugLines(codeLines) {
  const isDebug = (cond) => !cond.includes('||') && cond.split('&&').some((t) => t.trim() === 'DEBUG');
  const isRelease = (cond) => cond.trim() === '!DEBUG';
  const stack = [];
  return codeLines.map((line) => {
    const t = line.trim();
    let m;
    if ((m = /^#if\s+(.+)$/.exec(t))) {
      stack.push({ cond: m[1], branch: isDebug(m[1]) ? 'debug' : 'other' });
      return stack.some((e) => e.branch === 'debug');
    }
    const top = stack[stack.length - 1];
    if (top && /^#elseif\b/.test(t)) top.branch = 'other';
    else if (top && /^#else\b/.test(t)) top.branch = isRelease(top.cond) ? 'debug' : 'other';
    else if (top && /^#endif\b/.test(t)) { stack.pop(); return stack.some((e) => e.branch === 'debug'); }
    return stack.some((e) => e.branch === 'debug');
  });
}

async function loadRules() {
  const loaded = [];
  for (const name of ['rules-core.mjs', 'rules-words.mjs', 'rules-look.mjs']) {
    const p = path.join(here, name);
    if (!fs.existsSync(p)) continue;
    const mod = await import(pathToFileURL(p).href);
    loaded.push(...mod.rules.map((r) => ({ ...r, module: name })));
  }
  return loaded;
}

const rules = await loadRules();
if (args.includes('--list')) {
  for (const r of rules) console.log(`${r.id.padEnd(20)} ${r.module.padEnd(16)} ${r.about}`);
  process.exit(0);
}

const findings = [];
let pending = 0;
const all = files(root);
for (const rel of all) {
  const text = fs.readFileSync(path.join(root, rel), 'utf8');
  const lines = text.split('\n');
  const swift = rel.endsWith('.swift');
  const code = swift ? stripComments(text) : text;
  const bare = swift ? stripComments(text, { strings: true }) : text;
  const codeLines = code.split('\n');
  const file = { rel, text, lines, code, bare, codeLines, debug: swift ? debugLines(codeLines) : lines.map(() => false) };
  if (swift || rel.endsWith('.pbxproj')) pending += (text.match(/COPY-PENDING/g) ?? []).length;
  for (const r of rules) {
    if (!r.applies(rel)) continue;
    for (const f of r.check(file, { release, root })) findings.push({ rel, rule: r.id, ...f });
  }
}

findings.sort((a, b) => (a.rel < b.rel ? -1 : a.rel > b.rel ? 1 : a.line - b.line));
const shown = path.basename(root);
for (const f of findings) console.log(`${shown}/${f.rel}:${f.line}: [${f.rule}] ${f.message}`);
const modules = [...new Set(rules.map((r) => r.module.replace(/^rules-|\.mjs$/g, '')))].join(', ');
const note = release ? '' : `; COPY-PENDING lines: ${pending} (fail only under --release)`;
console.error(`lint: ${all.length} files, ${rules.length} rules (${modules}): ${findings.length ? findings.length + ' finding(s)' : 'clean'}${note}`);
process.exit(findings.length ? 1 : 0);
