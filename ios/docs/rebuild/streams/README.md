# The five streams of the native rebuild

The skeleton (S0) is committed on `ios-rebuild`. Five streams now run at once, one session each, each in its own git
worktree cut from `ios-rebuild`. Each stream's brief is in this folder; this README holds what every stream shares.

| Stream | Brief | Size (rough) |
|---|---|---|
| A Rules & Words | [a-rules-words.md](a-rules-words.md) | 3–4 days |
| B Flow & web oracle (the critical path) | [b-flow-oracle.md](b-flow-oracle.md) | 6–8 days |
| C Platform, server & store | [c-platform-server.md](c-platform-server.md) | 3–4 days |
| C, part 2: the back scripts (from B, 2026-12-10) | [c-back-scripts.md](c-back-scripts.md) | 4–5 days |
| D Look & shell | [d-look-shell.md](d-look-shell.md) | 4–6 days |
| E Scenes, effects & gestures | [e-scenes-fx.md](e-scenes-fx.md) | 4–6 days |

## What this is

Stillburn is an iOS app for English speakers aged 20–35. One matter becomes one lamp: the person names what weighs on
them, gets a reading from the stars and a lot, does a clearing act, then keeps a seven-night lamp. Lamps are paid per
lamp (the first is free), never a subscription.

The web prototype in `web/` (branch `move-star`, commit `10ea427`) is finished. It is the oracle for behaviour, copy and
timing, and the product owner tests it themselves. The app is rebuilt natively in Swift and SwiftUI, not wrapped.

The design is in `ios/docs/rebuild/`: start with `architecture.md`; `s0-report.md` says what the skeleton built. Only
the lead merges, in the order of architecture §9.7, with B last.

## Rules for every stream

1. **Toolchain.**
   - Build and test with the Command Line Tools. Xcode 27.2 is installed; the product owner accepted its licence on
     2026-12-10, but its first-launch install is not done, so `xcodebuild` does not run.
   - `ios/test.sh --ios-build` compiles the app library for iOS devices with Xcode's toolchain and the iPhoneOS SDK.
     Run it at every milestone and before you ask for a merge: it catches macOS-only code in the library targets.
   - Every other shell command that runs swift, git, python3 or xcrun needs
     `export DEVELOPER_DIR=/Library/Developer/CommandLineTools SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk`.
     `ios/test.sh` sets both itself.
   - zsh does not word-split `$VAR`: use arrays or `sh`.
   - Never run sudo, `xcodebuild` or `xcodebuild -runFirstLaunch`, and never download a simulator runtime. Those wait
     for the product owner (architecture §10). The iPhoneOS SDK is used only through `ios/test.sh --ios-build`.
   - Four other streams build on this Mac at the same time. Use `swift build --target …` and `swift test --filter …`
     for inner loops, and the full `ios/test.sh` at milestones.
2. **Ownership.**
   - Edit only your stream's files (the architecture §9 table, as amended for S0) and the stubs S0 put in your folders.
   - Never edit `web/`, `server/`, `docs/` or `AGENTS.md`. AGENTS.md describes the old v1 product; the architecture
     header says which of its rules still hold.
   - Lead-owned files change only through the lead. They are, from §9.8: `Package.swift`, `Keys.swift`,
     `Contract.swift`, `StillburnAPI.swift`, `Stage/*`, `Flow.swift`, `Services.swift`, `PhoneState.swift`,
     `PhoneStore.swift`, `StageView.swift`, `StageTime.swift`, `WalkRunner`, `Walk`, `WalkPolicy`, `WalkDayClock`,
     `MemoryStores`, `Nulls`, `WalkWorld` and `WalkWorldTests.swift`, `DEVIATIONS.json`, `SignatureTests.swift`,
     `ios/test.sh`, `ios/tools/sync.mjs` and `ios/tools/lint/{index,rules-core}.mjs`.
   - To change one, write the exact change (file, diff, reason) under "LEAD REQUESTS" in your report, and carry on
     with other work. The lead commits it on `ios-rebuild` and tells you to rebase.
3. **Copy.** The web is the only source of copy; words come from A's generated `Words`. Copy the web lacks goes in A's
   `NativeWords.swift`, marked `// native: <id>` and `// COPY-PENDING`.
4. **Hard product rules.**
   - No Chinese characters in any Swift source, UI string, generated file or fixture. The lint's `han` rule enforces
     this, and allows escapes only where it says.
   - The zodiac animal is never shown or named.
   - The app never calls a model. Its only network client is `HTTPStillburnAPI`, to `<API_BASE_URL>`.
   - 18+ only.
   - Her words go to the server only after AI consent. The night's gift words and the birth date never leave the phone.
5. **The repository is public.**
   - No hostnames, IP addresses other than 127.0.0.1, keys, emails, model-provider or deploy names, or local absolute
     paths in any committed file or commit message.
   - Never commit the local agent folder; it is listed in `.git/info/exclude`. Stage explicit paths.
6. **Git.**
   - Commit locally on your own branch, in small steps. Never push, and never merge other branches.
   - When the lead says `ios-rebuild` moved, run `git rebase ios-rebuild`.
   - Commit messages are in English and end with the attribution line your harness gives.
7. **Done means shown.** A test, a walk or a snapshot proves it, never code reading alone. Before you report a
   milestone, run `ios/test.sh` with your stream's flags and quote the result.
8. **Reports.**
   - The product owner reads Chinese: write your reports and messages to them in Chinese. Code, comments and commit
     messages stay in English.
   - The lead sees only the first 400 characters of each turn's report. Open it with one line: the milestone
     reached, the test counts, and the number of lead requests.
   - Work through your whole acceptance without stopping to ask. Where a product question blocks you, take the default
     in `ios/docs/rebuild/open-questions.md`, record it, and go on.

## The web reference screenshots

The 68 JSON layouts of the web reference are in git at `ios/docs/rebuild/ref/`. The 68 PNG screenshots beside them are
git-ignored (about 90 MB), so a worktree does not have them. They live in the lead's main checkout, the first entry
of `git worktree list`, under `ios/docs/rebuild/ref/`. Read them there and never write there, or regenerate them with
`ios/docs/rebuild/ref-src/shoot.mjs`.
