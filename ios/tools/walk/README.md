# ios/tools/walk: the web oracle

The real `web/js` runs here under Node, on a shim of the DOM, against the real server running in the same process.
Each walk produces two files, the web's golden transcript and the tape of the server's answers. These are what the
Swift runner is held to (architecture.md 5.3–5.5). Node 22, nothing else.

```bash
node ios/tools/walk/run.mjs F02            # one walk (or several ids); writes golden/F02.txt and tapes/F02.json
node ios/tools/walk/run.mjs --all          # every walk whose oracle is "web"
node ios/tools/walk/run.mjs --check        # run each stale walk twice into temporary folders: the two runs, and what is committed, must be equal
node ios/tools/walk/run.mjs --check --full # the same, but every walk, fresh or not
```

The default output folder is `ios/StillburnKit/Tests/StillburnFlowTests/Walks`; `--out <dir>` picks another. A
walk is *fresh* when its tape header still names the sha256 of everything it was made from (`sources.mjs`): web/js,
server/src, the server's test helpers, this folder, the calendar table and the walk file. Goldens and tapes are made
here only, never edited by hand.

## How a walk runs

`run.mjs` starts one `walk.mjs` per walk, in a process of its own with `TZ` set to the walk's zone. `walk.mjs`
then works through these steps:

1. It wraps `Intl.DateTimeFormat` for the Chinese calendar (`lunar-shim.mjs`, R14). The months come from the
   JavaScriptCore table the app ships, so Node's ICU never decides a lot.
2. It makes the virtual clock (`clock.mjs`): the walk's `Date`, timers, frames and `performance`, all in stage
   milliseconds. Node's own globals are never replaced, because Node's `fetch` uses them.
3. It registers the module hooks (`loader.mjs`):
   - each launch imports `web/js/main.js?launch=N`, a fresh module graph;
   - a one-line prologue gives the web modules the walk's browser bindings;
   - `fx.js` is swapped for `fx-stub.mjs`;
   - the `ui.js` primitives are wrapped, so every prompt and hint is seen;
   - `home.js` asks the walk once tonight's line is said: a click on the ask button, or on the lamp row when the
     lamp is due; with neither (a lamp lit tonight), that moment is the park. Its dust hint writes the line a
     `ui.js` hint writes, and is not put up once she has learned it;
   - `dust.js` `dustOn` is the walk's: thick dust is a `dust` prompt, done when the policy answers it, and a few
     specks fall by themselves when their drift runs out;
   - the server's modules read the walk's `Date`.
4. It starts the server (`server.mjs`): `createApp` on 127.0.0.1, an in-memory store, a stand-in model or none, the
   stand-in App Store, and one invite with 10,000 seats. The provider is the neutral "Example Model Co". The walk's
   `server` object means what it means to FakeServer: `model` is null (none), "fake" (`fakeLlm()`), "down", "crisis"
   or "probe"; `freeLamps` is the starting balance. A web walk may add `script`, fields by model job merged over the
   stand-in's answers (a route, an act, a remedy the fake model never gives); FakeServer has none, so an ios walk
   carries none.
5. It wires the network (`tape.mjs`). The web's `fetch` goes to that server with a cookie jar of its own, one request
   at a time in the order the web makes them. It writes the `event` and `api` lines, counts the requests in flight
   and records the tape.
6. It loads the page (`shim.mjs`): the DOM, `localStorage` seeded from `walk.phone`, and the transcript lines the
   Swift Stage writes for the same moments (5.4).
7. It answers each prompt by the walk policy (`policy/index.mjs`, the same times as `WalkPolicy.swift`), using the
   DOM events the web listens for.
8. It moves time only when nothing is in flight and the microtasks are done.

## What a tape holds

```json
{ "id": "F02", "sources": "<sha256>", "server": { ...the walk's server object... },
  "calls": [ { "method": "POST", "path": "/api/restate", "body": "<canonical JSON>", "status": 200, "response": { } } ] }
```

- **`body`** is the JSON the web sent, written canonically: keys sorted at every level, null members left out.
- **`response`** is the answer, written the same way.
- **Placeholders.** Ids are `<id:n>` and signed transactions `<jws:n>`, numbered by first appearance over the tape.
  The account token is `<acct>` and the invite `<invite>`.
- **Offline.** A call the walk's fault took offline has `status: 0` and `"offline": true`.

`TapeAPI` (Swift) replays the tape. A request matches when its method, path and canonical body are the web's.
Events may arrive late. Every other request keeps the tape's order, and an unmatched request is a failure.

## Walk policy

`policy/index.mjs` holds the dwell times and gestures. Change it together with `WalkPolicy.swift` and
`WalkPolicy+Gestures.swift`.

The back half's gestures (reading, clearing, mark, lamp and keeping) go in `policy/back.mjs`, which belongs to the
back scripts' stream. `policy/index.mjs` loads it when the file exists, so the back never edits the front's files.
It may export any of these hooks:

- `steps`: plans an answer the front cannot plan;
- `listen`: claims a listener the web adds;
- `control`: applies a control answer;
- `fx`: stands in for an effect of `fx-stub.mjs`.

The comment at the top of `policy/index.mjs` gives each hook's arguments.

A gesture the shim cannot drive makes its walk `oracle: "ios"`. Its golden is then reviewed by hand, and the walk is
listed as an `oracle-gap`.
