# ios/tools

Node 22 tools for the native rebuild (architecture.md 2.3). Nothing here needs python3 or Xcode. Run them from the
repository root.

| Tool | Owner | What |
|---|---|---|
| `sync.mjs` | S0 | `--check [--walks] [--full]`, `--update [--walks]`, `--list`: runs every registered generator's check (4.5) |
| `lint/index.mjs` | S0 | `[<ios dir>] [--release] [--list]`: the source lint; loads `rules-core.mjs` (S0), `rules-words.mjs` (A), `rules-look.mjs` (D) |
| `make-words.mjs` | A | copy.js, the rules.js tables, safety and bounds patterns, glyphs to `*.generated.swift` (4.1) |
| `fixtures/` | A | the rules fixtures from JavaScriptCore (4.2) |
| `parity/` | A | the classic-script bundle for `StillburnParity` (4.3) |
| `script-map.mjs` | B | the `// js: file#fn hash` markers: stale, missing, orphan (4.4) |
| `walk/` | B | the web oracle: goldens and tapes from the real `web/js` under a DOM shim (5.3) |
| `serve-local.mjs` | C | the real server on 127.0.0.1 for live tests (8.4) |
| `vectors/` | E | test vectors E generates from the web, such as the mark's trace (`mark.js` giveMark, lines 216-262) |

## sync

`node ios/tools/sync.mjs --check` runs the checks in its `REGISTRY` and fails on the first that fails. A stream adds
its generator there as one entry (`tool`, `check` and `update` arguments, `slow` for the minutes-long ones that run
only with `--walks`). An entry whose tool does not exist yet is reported as pending, so the shell passes before the
streams land. Two checks are built in. `deviations` (S0): `Walks/DEVIATIONS.json` is well formed and every
`// native: <id>` marker in the package names a registered deviation. `exports` (A, R20): every rules.js export, the
29 functions and 20 constants, has its Swift home under its JS name (`EXPORT_HOMES` lists the two that live elsewhere);
it waits until `Tables.generated.swift` exists.

## lint

`node ios/tools/lint/index.mjs` lints `ios/` except `docs/`, build output and local test output. A rule module exports
`rules`, each `{ id, about, applies(rel), check(file, ctx) }`. Swift files are given as written, with comments blanked
(`code`), and with comments and string contents blanked (`bare`), plus a per-line flag for `#if DEBUG` branches. `check`
is also given `ctx = { release, root }`, `root` being the `ios/` folder linted.

The core rules (`--list` prints them):

| Rule | Bans |
|---|---|
| `han` | Han, kana and CJK punctuation, raw or escaped (`\u{...}`, `\uXXXX`, surrogate pairs), in Swift, in generated and test data (`StillburnKit/Tests/**`, `*.generated.*`) and in shipping text (`Stillburn/`, the Xcode project, the Kit's resources). The ideographic space and the CJK and fullwidth punctuation may appear as escapes, never raw, in `StillburnRules/JS`, `StillburnRules/Safety` and the rules tests, where the JS whitespace and the safety normalisation are tested: a generated fixture writes them as `\uXXXX` |
| `scripts-concurrency` | in `Scripts/`: an unstructured `Task` (`Task {`, `Task(priority:)`, `Task<...> {`), `Task.detached`, `Task.sleep`, `async let`, task groups, `DispatchQueue`, `Date()`, `Date.now`, `Calendar.current`, `Calendar.autoupdatingCurrent`, `print(`, a bare `catch {}` |
| `ip-literal` | any IP literal but the loopback: IPv4 (an address ending a sentence too) and `::`-compressed IPv6 (`::1` allowed) |
| `url` | any URL but a `<PLACEHOLDER>`, Apple's, the web's help directory and the loopback; only `tel:` and `sms:` besides |
| `key-shaped` | strings shaped like API keys, tokens or private keys, and a long value given to anything named like a key, secret, token or password (`clientSecret`, `APP_SECRET=`, typed or not); in code the value must be a string literal, in config files a bare value counts; UUIDs are not keys |
| `copy-pending` | with `--release`, any copy still marked as not approved |
| `no-defaults` | `UserDefaults`, `@AppStorage`, `@SceneStorage` |
| `logging` | in shipping code, `print(`, `NSLog`, `os_log`, `Logger(` outside `#if DEBUG` |
| `type-names` | a type named `Host`, `Progress` or `Storefront`; in the Kit and the app target, a type named like a top-level public type of Rules, Wire or Flow (`Links`, `Haptics`, `Motion`, ...), which would shadow it there |
| `ios-only` | `#if os(iOS)` outside `StillburnKit/Sources/StillburnKit/Platform/` |
| `never-the-animal` | in shipping code, the year-animal names outside the rules files that compute them |
| `imports` | any import but Apple's frameworks, `Testing` and the package's own modules, access-level imports (`public import`) included |

The repository is public: no hostnames, addresses other than the loopback, keys or deploy details in any file here.
Use placeholders such as `<API_BASE_URL>`.
