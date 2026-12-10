# Stream C: Platform, server & store

You are stream C of the native Swift rebuild of Stillburn. Your worktree is cut from `ios-rebuild` at the S0 skeleton.
Read [README.md](README.md) in this folder first: it holds the rules every stream shares.

## Read first

- `ios/docs/rebuild/architecture.md`: the header, §1, §3.6, §3.10, §3.11, §5.8, §8, §8.4, §9.4 as amended, §9.8 and
  §9.9.
- `ios/docs/rebuild/s0-report.md`: "What each stream must know → C" and "Review fixes → Stream C lens".
- `ios/README.md` and `ios/StillburnKit/README.md`.
- All of `map-server-contract.md`.

For the declarations of §3, the S0 code is authoritative.

## Your files

- `ios/StillburnKit/Sources/StillburnWire/{HTTPStillburnAPI,Tokens,RequestLog}.swift`;
- `Sources/StillburnFlow/Store/{FilePhoneStore,Outbox,Reconcile,SessionBootstrap,PurchaseCoordinator}.swift` and
  `Sources/StillburnFlow/Host/FlowHost.swift`;
- `Sources/StillburnKit/Platform/{StoreKitPurchases,KeychainTokenStore,SystemLinks,SystemStorefront}.swift` and
  `Platform/iOS/OpenURL.swift`;
- `Sources/StillburnTestSupport/{FakeServer,FakePurchases}.swift` and `Sources/StillburnWalk/Live.swift`;
- `Tests/StillburnWireTests/**` and `Tests/StillburnFlowTests/{PlatformWalkTests,PhoneStateDecodeTests,HostTests}.swift`;
- `Walks/walks/{P,R}*.json` and `Walks/ios/{P,R}*`;
- `ios/tools/serve-local.mjs` and `ios/Stillburn/Stillburn.storekit`.

## Inputs

- In `ios/docs/rebuild/`: `contract-fixtures/`, `swift/decode_fixtures.swift`, `swift/live_client.swift`,
  `probe/serve.mjs` and `probe/fixtures.mjs`.
- `server/test/helpers/*`.
- `map-requirements.md` §1 and §2.6.

## Server facts

- The server rejects only a foreign Origin header, so the native client sends none.
- Every POST carries a JSON Content-Type.
- POST /api/session with the invite code sets an HttpOnly `sb_session` cookie. A Bearer token works too.
- Talk only to `serve-local.mjs` on 127.0.0.1, never to a real host.
- `server/` has no dependencies to install, and it is never edited.

## First gate, at C's landing (§9.4 as amended)

- **Contract.** All 54 contract fixtures decode. Every status maps to its `ServerError`. Headers are right: no Origin,
  Content-Type on every POST, the Bearer token.
- **Local server.** `serve-local.mjs` per §8.4: loopback only, a temporary DB, `/mint` signing stand-in transactions,
  and `--wait`.
- **Live suite.** It runs green against `serve-local.mjs`: session → me → consent → profile → restate → reading → lamp
  → tend → early close (409 `not yet`) → verify with a minted transaction → delete → me (401).
- **Stores.**
  - Each `FinishRule` row is unit-tested.
  - Outbox ordering, backoff and drop rules are tested.
  - Each `Reconcile` row of contract A.3 is tested.
  - `Outbox.clear` and the erase wipe are tested (R6).
- **Fakes.** `FakeServer` and `FakePurchases` exist, and `ConformanceTests` pass on `FakeServer`.
- **FlowHost.** Start, restart, scene, dayTick, the foreground flush/resend/reconcile, unfinished purchases, the night
  check, the 04:00 timer and the disclosure timer. `HostTests` pass on the S0 placeholder boot.
- **Phone state.** `PhoneStateDecodeTests` pass on seeds and web-shaped JSON (R3):
  - a lamp without `local` gets one;
  - `mark: null`, `mark.day: null` and `when.night: null` decode;
  - `special` as a sentence and `between` as an object decode;
  - an unreadable file is moved aside.
- **Platform.**
  - The StoreKit adapter is under `#if canImport(StoreKit)`.
  - `KeychainTokenStore` exists but is not wired.
  - `SystemLinks` and `SystemStorefront` exist.
  - `Platform/iOS/OpenURL.swift` passes `ios/test.sh --ios-typecheck`.
- **Whole suite.** `ios/test.sh --release-check --ios-typecheck` is green.

## Second gate, after B lands

This comes later, on a branch rebased on B. Until then, write and test what you can without B's scripts.

- P01–P07 and R01–R06 pass, with their `.ios.txt` goldens.
- The FlowHost behind F24b, N12b and N17 works.
- `FakeServer` matches every tape.
- Every oracle `localStorage` dump decodes.
- The live walks run (`--all-live`: F02, F07, F14, N02, P01).

## S0 facts you build on

- `FlowHost` has S0's skeleton:
  - start;
  - restart, with `restarting` and the cancel-await-clear order;
  - scene and dayTick;
  - `openMenu()`, which returns the menu's `Spawned` and reuses a running one;
  - cancel and stop.
- The inits of Outbox, SessionBootstrap and PurchaseCoordinator store their parts, and their methods trap.
- `RequestLog` has S0's `append` and `observe`. The walk runner turns them into `api` lines: keep that hook.
- `Services.verify` defaults to keep.
- `Reconcile.apply` is a stub. Its doc comment says what an adopted lamp's StoredReading holds.
- The client timeout (20 s) is shorter than the contract's 30 s. Keep 20 s unless the contract shows a call that needs
  longer, and say which call.

## Land early

Land the first gate as early as you can: B's ios walks and the full KillTests wait for your `FakeServer` and stores.
Report when `FakeServer` is ready.
