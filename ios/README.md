# Stillburn for iOS

The native app is being rebuilt as a port of the web app (`web/js`), with the same screens, words and walk
transcripts. The design is [`docs/rebuild/architecture.md`](docs/rebuild/architecture.md); everything about building
and testing the package is in [`StillburnKit/README.md`](StillburnKit/README.md).

Everything builds and tests on a Mac with only the Command Line Tools: no Xcode licence, no simulator, no python3.

## Layout

```
ios/
  StillburnKit/            the Swift package: rules and words, the wire, the stage and the ported scripts, the look,
                           the walk runner and its tools (see StillburnKit/README.md)
  Stillburn/               the app target: one file showing StillburnRoot, the asset catalog, the privacy manifest,
                           the StoreKit configuration. A thin shell, rewritten by stream D
  Stillburn.xcodeproj      the app project (edited as text until Xcode is usable here)
  tools/                   Node 22 tools: sync, lint, and the generators and oracle the streams add (tools/README.md)
  docs/rebuild/            the rebuild's design, maps and probes
  test.sh                  every check on this Mac (architecture.md 8.3)
  make-icon.sh             renders the app icon (stream D points it at `StillburnSnapshots --icon`)
```

## Commands

```sh
ios/test.sh                       # sync --check, lint, swift build, swift test
ios/test.sh --release-check       # also the Release build of StillburnDesk: no DEBUG-only code in it
ios/test.sh --ship                # no COPY-PENDING copy left (lint --release); fails until all native copy is approved
ios/test.sh --walks               # also regenerates the web goldens and tapes and diffs them (slow)
ios/test.sh --snapshots           # also renders every walk and the catalogue and checks them; the pictures (about 37 GB) are deleted when it passes
ios/test.sh --keep-snapshots      # the same, the pictures kept in ios/.snapshots/latest to look at; delete them afterwards
ios/test.sh --ios-typecheck       # also type-checks Platform/iOS for the iOS 17 API surface
ios/test.sh -- --filter StillburnFlowTests
```

`test.sh` is POSIX sh on purpose: its test flags must word-split, which zsh does not do. Run it as `ios/test.sh`
(or `sh ios/test.sh`), never with `zsh`.

The app itself runs from `Stillburn.xcodeproj` in Xcode once Xcode is usable on this Mac; nothing in this folder
needs it.
