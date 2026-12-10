# Stillburn server: the contract for the native iOS client

Read from `server/src/app.js`, `iap.js`, `store.js`, `oracle.js`, `config.js`, `llm.js`, `server.js` and `server/test/*.test.js` at commit `10ea427` (branch `move-star`), 2026-12-10. The shared modules the server imports (`web/js/rules.js`, `copy.js`, `safety.js`, `bounds.js`) were read where they shape a request or a response.

Everything below marked **verified** was run, not just read. The real `createApp` handler was run in-process with an in-memory store, a scripted stand-in model, and the repo's own stand-in App Store (`server/test/helpers/apple.js`). Every response shape was captured to `contract-fixtures/` and decoded by the Swift types in `swift/StillburnAPIContract.swift`, built under Swift 6 and Swift 5. A URLSession client (`swift/live_client.swift`) ran the whole flow against the handler on a local port. Appendix B lists the files and how to rerun them.

Placeholders: `<API_BASE_URL>`, `<BUNDLE_ID>`, `<PROVIDER>`. No host, address, key or deploy detail appears here.

---

## 0. The short version

- JSON over HTTPS. Every POST that carries a body needs `Content-Type: application/json`, or the server returns 415. URLSession labels a bare body `application/x-www-form-urlencoded` (**verified**).
- **Auth.** Send `Authorization: Bearer <token>`. The token arrives only once: in the `Set-Cookie: sb_session=…` header of the 201 from `POST /api/session`. Keep it in the Keychain and turn URLSession's cookies off. URLSession still shows the header with cookie storage off (**verified**).
- **No `Origin` header.** URLSession sends none (**verified**). A POST whose Origin names another host gets 403.
- **Errors** are `{"error": "<code>"}`. A 400 `purchase` also carries `"reason"`.
- **Her words.** The phone sends them only to `/api/restate` and `/api/reading`, and only when `ai.on && consent.granted`. Nothing else she types ever leaves the phone. That includes her words at night, the birth date and the other person's birthday.
- **Days** are `"YYYY-MM-DD"` civil days with a 04:00 boundary, worked out on the phone. The server checks two of them against its own clock:
  - lighting a lamp: within ±2 days;
  - the restatement's "today": within ±1 day, or it silently uses its own day.

  Tend and close are checked only against days the phone sent before (§3).
- **Lamps.** The wallet comes from `GET /api/me`. Lighting a lamp uses one (201). Only one burns at a time: another one is 409 `lit`. No lamp left is 402 `lamp`.
- **Purchases.** StoreKit 2 consumables `stillburn.lamp.one` (1 lamp) and `stillburn.lamp.three` (3 lamps).
  - Buy with `.appAccountToken(UUID(from /api/me))`.
  - Send the transaction's `jwsRepresentation` to `/api/iap/verify`.
  - Call `finish()` after the server answers 200 (§4.5).
- **The core flow needs no server change.** Every step of the web flow maps to a route that exists today. §6.5 lists what would make the native client sturdier, and what is needed before an App Store build.

---

## 1. Sessions

### 1.1 Creating an account: the invitation

`POST /api/session` with `{"invite": "ABCD-EFGH"}`.

- **Normalisation** (`normalizeInvite`): uppercase, drop every character that is not A–Z or 0–9, and keep the code only if exactly 8 remain, stored as `XXXX-XXXX`. So `"abcd efgh"` and `"ABCD-EFGH"` are the same code (**verified**). Generated codes use `ABCDEFGHJKMNPQRSTUVWXYZ23456789`, with no I, L, O, 0 or 1. The app can take free text and leave the normalising to the server.
- **Order of checks:**
  1. read the body (415, 400, 413);
  2. already authenticated? Then 200 with the current user. No seat is used, no cookie is set, and the `invite` field is ignored;
  3. per-IP limit: 20 new-session attempts an hour (`LIMIT_SESSIONS`). Failed codes count too. Over the limit: 429 `busy`;
  4. the invitation must exist, not be revoked, and have a seat left (`uses < max_uses`). Otherwise 403 `invite`;
  5. create.
- **201** `{"user": {"id": "<uuid>", "since": <ms>, "guardian": null, "mansion": null}}`, plus the `Set-Cookie` below.
- **Side effects:**
  - the invitation's `uses` goes up by one;
  - an anonymous user row is created (UUID, creation time, the invitation used);
  - a session row is created: SHA-256 of the token, expiring 365 days after creation;
  - a `join` event is recorded, tied to her.
- **Not retry-safe.** If the 201 is lost on the way, the seat is spent and the account can't be reached. A retry with a one-seat invitation then gets 403 `invite`. See S3 in §6.5.
- **The per-IP limit** is in memory and per process. It keys on the socket address, or on the first `X-Forwarded-For` hop if `TRUST_PROXY=1`. Behind a reverse proxy without that switch, the limit becomes one shared limit for everyone.

### 1.2 The token, and how the server reads it

- **The cookie:** `Set-Cookie: sb_session=<token>; Path=/; HttpOnly; SameSite=Lax; Max-Age=31536000`, with `; Secure` added when `COOKIE_SECURE=1`.
  - The token is 32 random bytes as base64url: 43 characters from `A–Z a–z 0–9 - _` (**verified**).
  - The server keeps only its SHA-256.
- **`authenticate()`** looks for `Authorization: Bearer <token>` first and falls back to the cookie.
  - If a Bearer header is present and wrong, the cookie is **not** consulted: the result is 401 (**verified**). On `POST /api/session` a wrong Bearer just counts as no session, and an account is created.
  - A token over 200 characters is 401.
  - Every authenticated request updates the user's `last_seen`.
- **What the native app does:**
  - Read the token once, from the 201: `SessionToken.from(_: HTTPURLResponse)` in the Swift file. It ignores the empty clearing cookie.
  - Store it in the Keychain with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, not synchronisable.
  - Send `Authorization: Bearer <token>` on every call.
  - Use `URLSessionConfiguration.ephemeral` with `httpCookieStorage = nil`, `httpShouldSetCookies = false` and `httpCookieAcceptPolicy = .never`. Then there is one copy of the token, and no cookie jar on disk.
- **Keychain items outlive the app on iOS.**
  - A reinstall keeps the account: its lamps and its bought lamps.
  - What only the phone kept is gone: the birth date, the chart, the matter's words and the reading.
  - The app must handle "the server knows me, the phone knows nothing" (Appendix A.3).
  - If a reinstall should start fresh instead, keep the token in the app container rather than the Keychain. That is a product decision.

### 1.3 Expiry, resuming, logging out

- **Expiry.** A session ends 365 days after it was **created**. Use does not extend it: `store.session()` deletes the row once `expires_at` has passed. From then on every call is 401, and only a new invitation gets back in. Bought lamps not yet lit stay on the old account. See S5.
- **Resuming.** At launch, call `GET /api/me`. 200 means carry on; 401 means the door. `POST /api/session` with a valid Bearer also answers 200 `{user}`, but there's no need for it.
- **`POST /api/logout`** deletes this session's row and sends the clearing cookie: `sb_session=; …; Max-Age=0`. It answers `{"ok": true}`. It reads no body, so it needs no Content-Type.
  - The account is anonymous with no sign-in, so logging out loses it. The web has no logout button.
  - The native UI should not offer one. Keep the route for tests and debug.

### 1.4 Deleting the account (App Review 5.1.1(v))

`POST /api/account/delete` with `{"confirm": "delete"}`.

- **Validation:** the value must be exactly the string `"delete"`. Anything else is 400 `input` (`{}` and `{"confirm": true}` are both refused).
- **Busy:** 429 `busy` while one of her model jobs is running. Retry after a moment.
- **200** `{"ok": true}`, plus the clearing `Set-Cookie`.
- **Side effects:**
  - in one transaction, with `secure_delete` on, her rows go from purchases, tends, lamps, matters, consents, usage, events, sessions and users;
  - an untied `deleted` event is added (no account, no props).
- **After deleting:**
  - the token is 401 everywhere, including a second delete. Treat 401 from this route as "already gone", as the web does;
  - clear the Keychain token and everything the phone keeps, and go back to the door. The door needs an invitation again while invitations are on.
- **The screen** (KEEPING copy) asks twice. It says that the lamp she is keeping goes out, that bought lamps not yet lit are lost, and that it cannot be undone.

### 1.5 The AI notice, and consent versions

- **`GET /api/me` → `ai`:** `{"on": bool, "provider": string|null, "version": "ai-2026-12-09"}`.
  - `on`: a model is configured (`LLM_BASE_URL` and a key). The top-level `model` field says the same thing.
  - `provider`: `LLM_PROVIDER_NAME`, or null while unset. Unset, the notice shows the placeholder `[LLM_PROVIDER_NAME]`, which must never ship.
  - `version`: `AI_NOTICE.version` in `web/js/copy.js`.
- **`GET /api/me` → `consent`:** null, or her latest answer: `{"version", "provider" (string|null), "ai": bool, "health": bool, "at": <ms>, "current": bool, "granted": bool}`.
  - `current`: her answer was to this version, naming this provider.
  - `granted`: `current && ai && health`.
- **When to show the notice:**
  - `noticeDue = ai.on && !consent.current`. Show the notice before she first tells a matter.
  - `aiAllowed = ai.on && consent.granted`. Only then do her words go to `/api/restate` and `/api/reading`.
  - When the model is off (`ai.on` false), never show the notice and never send her words.
- **`POST /api/consent`** with `{"version": "<the version of the text she saw>", "ai": bool, "health": bool}`.
  - Checks in order: `ai` and `health` must be booleans (400 `input`); `version` must equal the server's current version (409 `version`).
  - 200 `{"consent": {…as above…}}`.
  - Every answer adds a row; none is overwritten. The provider stored is the one configured at that moment (`""` while unset; the response shows it as null).
  - "Agree" sends true/true. "Keep my words here" and "Keep my words here from now on" (Privacy & help) send false/false.
- **Native caveat (see S1).**
  - The app shows the notice text bundled into its build, and must send the version of that text. The web sends `me.ai.version` (`consent.js`), which is right only because its text ships with the server.
  - The server's version moves whenever the web copy changes, but App Store builds lag behind. When the server's version changes:
    - every installed build gets 409 on consent;
    - every earlier consent stops being `current`, so her words stop reaching the model (silently, with template lines) until she updates the app.
  - So treat the AI as available only when `me.ai.version` equals the bundled text's version. If they differ, behave as if `ai.on` were false: show no notice and keep her words on the phone. That is the honest fallback.

### 1.6 Profile

`POST /api/profile` with `{"mansion": 0…26 (integer; the Cluster is 0), "guardian": "<one of 8 keys>"}` returns 200 `{"ok": true}`.

- Anything else is 400 `input`, for example a string `"3"` or 27 (**verified**). Other fields are ignored, but never send one: the birth date never goes.
- The guardian keys are `sahasrabhuja akasagarbha manjushri samantabhadra mahasthamaprapta vairocana acala amitabha`. They are internal keys, never shown.
- Send it once the birth date is entered. Send it again whenever `/api/me` shows `user.mansion == null` but the phone has a chart: that happens when the first call failed (the web fires it and forgets), and with a new account after a lost or expired session. The web does not cover this case.
- The birth date and the birth year never go. Only the derived mansion and guardian do.

### 1.7 What a native client does differently from the browser

| | Browser (`web/js/api.js`) | Native |
| :--- | :--- | :--- |
| Token | httpOnly cookie, sent by the browser | Bearer from the Keychain; read once from the 201's `Set-Cookie` |
| `Origin` | sent by the browser; must match `Host` | URLSession sends none (**verified**). Never add one. A WKWebView calling the API would send its page's origin and get 403 |
| Content-Type | set in `post()` | set it on every POST with a body. Without it: 415 (**verified**) |
| User-Agent | the browser's | the default, `"<CFBundleName>/<build> CFNetwork/… Darwin/…"`, is fine. The server neither checks nor logs it (it logs method, path, status and ms). Add no device identifiers |
| Cookie jar | the browser's | none (ephemeral configuration, cookies off) |
| Transport security | the page's origin | release builds: HTTPS only. A DEBUG build talking to a local dev server over http needs an ATS exception (`NSAllowsLocalNetworking`) in the DEBUG Info.plist only |
| Caching | `Cache-Control: no-store` | the same; URLSession honours it |
| Success codes | `res.ok` | treat 200 and 201 as success (`/api/session` and `/api/lamp` answer 201) |
| Waiting | ≥1.8 s "Listening"; the reading waits at most 16 s, then uses the written lines | request timeout 30 s on `/api/restate` and `/api/reading`, 15 s elsewhere. The server's model timeout is 15 s, retries included. Race the reading against 16 s as the web does |
| Offline | goes on; the lamp is kept on the phone without a server id | the same, by default (Appendix A.3) |

### 1.8 Request conventions

- **Base and paths.** Base `<API_BASE_URL>`; every route is under `/api/`.
- **Body.** A JSON object; an array or a primitive is read as `{}`, and then fails validation.
  - Limit: 16 KB, or 64 KB for `/api/iap/verify` and `/api/apple/notifications`. Over the limit: 413 `too large`. Past 1 MB the server drops the connection.
  - Bad JSON: 400 `bad json`. A body cut off: 400 `aborted`.
  - Content-Type must start with `application/json`, or 415 `json only`.
  - Routes that read no body (GET, `/api/logout`, `/api/lamp/gift`) do not care. When purchases are off, `/api/iap/verify` answers 503 before reading the body.
- **No session.** Every `/api/*` path except `/api/health`, `/api/session` and `/api/apple/notifications` is 401 `auth`, including paths that don't exist. With a session, an unknown path or method is 404 `not found`.
- **Server errors.** An uncaught error is 500 `{"error": "server"}`. Every API response carries `Cache-Control: no-store` and `Content-Type: application/json; charset=utf-8`.
- **String lengths** are JavaScript lengths: UTF-16 code units, after `trim()`. In Swift, check `s.trimmingCharacters(in: .whitespacesAndNewlines).utf16.count`, not `count`. One emoji is 2.
- **Retry safety:**

| Safe to resend as is | Not safe |
| :--- | :--- |
| `GET /api/me`, `/api/health` | `POST /api/session`: a second seat, or 403 `invite` if the first went through |
| `/api/lamp/tend`: the same day answers `already` | `POST /api/lamp`: a resend after a lost 201 is 409 `lit`. Recover the id from `/api/me` (Appendix A.3) |
| `/api/lamp/close`: `already` | `/api/restate`, `/api/reading`: each one uses up the daily and per-matter model allowance |
| `/api/iap/verify`: counted once per transaction | `/api/event`: a resend counts twice (harmless, but don't loop) |
| `/api/profile` | `/api/consent`: appends a row each time (harmless) |
| `/api/account/delete`: 401 means it's already gone | |

---

## 2. Routes

### 2.1 Every route at a glance

| Route | Auth | Request | 2xx | Errors |
| :--- | :--- | :--- | :--- | :--- |
| `GET /api/health` | no | none | 200 `{ok: true, model: bool}` | none |
| `POST /api/session` | no | `{invite: string}` | 201 `{user}` plus Set-Cookie; 200 `{user}` if already signed in | 400 `bad json`, 413, 415, 403 `origin`, 429 `busy`, 403 `invite` |
| `GET /api/me` | yes | none | 200: see 2.2 | 401 |
| `POST /api/consent` | yes | `{version, ai, health}` | 200 `{consent}` | 400 `input`, 409 `version` |
| `POST /api/profile` | yes | `{mansion, guardian}` | 200 `{ok: true}` | 400 `input` |
| `POST /api/restate` | yes | see 2.3 | 200, one of five shapes | 400 `input`, 429 `limit`, 429 `busy` |
| `POST /api/reading` | yes | see 2.4 | 200, one of three shapes | 400 `input`, 402 `lamp`, 429 `limit`, 429 `busy` |
| `POST /api/lamp` | yes | see 2.5 | 201 `{id, night: 1}` | 400 `input`, 409 `lit`, 402 `lamp` |
| `POST /api/lamp/tend` | yes | `{id, day}` | 200 `{night, missed}`, `{night, already: true}` or `{night: 7, done: true}` | 404 `lamp`, 400 `input` |
| `POST /api/lamp/close` | yes | `{id, outcome, day}` | 200 `{status}` or `{status, already: true}` | 404 `lamp`, 400 `input`, 409 `not yet` |
| `POST /api/iap/verify` | yes | `{signedTransaction}` | 200 `{added, lamps, wallet}` | 503 `purchases off`, 400 `{error: "purchase", reason}`, 403 `account`, 409 `owned` |
| `POST /api/lamp/gift` | yes | none | 200 `{given, wallet}` | 404 `not found` when the preview switch is off |
| `POST /api/event` | yes | `{name, props?}` | 200 `{ok: true}` | 400 `input` |
| `POST /api/logout` | yes | none | 200 `{ok: true}` plus the clearing cookie | 401 |
| `POST /api/account/delete` | yes | `{confirm: "delete"}` | 200 `{ok: true}` plus the clearing cookie | 400 `input`, 429 `busy`, 401 |
| `POST /api/apple/notifications` | no (Apple signs it) | `{signedPayload}` | 200 `{ok: true}` | 400 `notification` |

Some errors apply to every route in the table and are left out of it:

- 401 `auth` wherever "Auth" is yes;
- 403 `origin` on any POST with a foreign Origin;
- 415, 413 and 400 `bad json` on routes that read a body;
- 500 `server`.

Non-API paths are the web prototype's static files, which the app does not need. The exceptions are the public pages, `/privacy.html`, `/health-data.html`, `/terms.html` and `/crisis.html`, which doc 13 asks the app to link (open them in a Safari view, not in a WKWebView that calls the API).

### 2.2 `GET /api/me`

```json
{
  "user": { "id": "<uuid>", "since": 1796909454573, "guardian": "acala", "mansion": 17 },
  "lamps": [ { "id": "<uuid>", "sealedDay": "2026-12-10", "door": "work", "shadow": "above",
               "block": "hiddenHand", "remedy": "seal", "lot": 46, "grade": "tight", "loosenNight": 5,
               "status": "lit", "night": 1, "lastDay": "2026-12-10" } ],
  "model": true,
  "ai": { "on": true, "provider": "<PROVIDER>", "version": "ai-2026-12-09" },
  "consent": { "version": "ai-2026-12-09", "provider": "<PROVIDER>", "ai": true, "health": true,
               "at": 1796909454626, "current": true, "granted": true },
  "wallet": { "balance": 0, "free": 1, "bought": 0, "refunded": 0, "given": 0, "used": 1,
              "products": ["stillburn.lamp.one", "stillburn.lamp.three"], "purchases": true, "gift": false },
  "appAccountToken": "<lowercase uuid>"
}
```

**`lamps`** holds every lamp she ever lit, oldest first, in every status:

- `status`: `lit`, `returned`, `tied` or `lapsed`.
- `night`: the number of the last tend, 1 to 7, so the count of nights kept, not the calendar night.
- `lastDay`: the day of the last tend, or the sealed day if there has been none since.
- The lamp's matter id and its closing day are not returned.
- The server allows one `lit` lamp at a time.

**`wallet`:**

- `balance = free (1) + bought − refunded + given − used`. `used` counts every lamp ever lit, in any status.
- `purchases`: the server can verify App Store purchases (bundle ID and root configured). If false, hide buying: a purchase would only be counted later, when purchases are turned on (§4.5).
- `gift`: the preview switch is on (never in production).

**`appAccountToken`** is made the first time `/api/me` is called, then stays the same for the account. It is not the user id.

**`user.id`** could be the copyable account code that doc 13 suggests, so a privacy request by email can name the account. Never show the session token.

### 2.3 `POST /api/restate`: saying it back

**Request:**

```json
{ "door": "work", "shadow": "above", "text": "The one above me takes my work into meetings as his.",
  "probe": { "question": "Tired from what?", "answer": "Too much work" },
  "rejected": ["<a line she said Not quite to>"], "today": "2026-12-10", "matter": "<uuid from the last answer>" }
```

**Validation** (400 `input`):

- `door` and `shadow` must be a valid pair: work = above/beside/within/season; love = wontchoose/left/between/within; family = tight/wonthear/within/season; myself = habit/fear/tired/season.
- `text`: a string of 2 to 800 after trim.
- `probe` is optional, but if present both `question` and `answer` must be 1 to 160.

Read leniently, never refused:

- `rejected`: only strings up to 300 count, and only the first 3.
- `today`: used only if it is a real `YYYY-MM-DD` within 1 day of the server's day. Otherwise the server's own day is used, silently (§3).
- `matter`: used only if it is her own id, at most 64 characters. Otherwise a new matter is created.

**Order of the steps:**

1. Validate.
2. Look up the matter, or create one.
3. The server's crisis check (`safety.js flagsCrisis`) on `text` and `probe.answer`.
4. The server's decline check (`bounds.js declineOf`).
5. The daily limit (429 `limit`) and one job at a time (429 `busy`).
6. The model, if allowed: her consent is `granted`, and the matter has had fewer than 3 model restatements, and the global cap is not reached. Otherwise the written line.

**The five 200 shapes** (all **verified**; the Swift `RestateResult` maps them in this order):

| Case | Body | What the phone does |
| :--- | :--- | :--- |
| crisis | `{crisis: true, matter}` | Show the help page. The server has counted it (`crisis`, untied): send no crisis event |
| declined | `{decline: "health"…"harm", matter}`, with `source: "model"` when the model declined | Turn away (`DECLINE` copy). The server has counted it: send no decline event |
| ask | `{line: null, needMore: true, probe: {question, options: [3 strings]}, crisis: false, route, act, occasion, occasionInDays, source: "model", matter}` | Ask once. Send the answer back as `probe` (the web sends `"None of these"` for the quiet button) |
| model line | `{line, needMore: false, probe: null, crisis: false, route, act, occasion, occasionInDays, source: "model", matter}` | Show the line to recognise |
| written line | `{line, needMore: false, probe: null, crisis: false, source: "template", matter}`, sometimes with `route…occasionInDays` and with `reason` | Show the line. With no `route`, keep the plan the phone already has, or the plain knot |

**The plan fields:**

- `route`: `knot`, `when` or `between`.
- `act`: `speak`, `leave`, `mend`, `finish` or `begin` when the route is `when`; otherwise null.
- `occasion`: bool. `occasionInDays`: 0 to 30, or null.
- The server has already normalised them: `when` with no act becomes `knot`, and `occasionInDays` is null unless `occasion` is true. The Swift `Plan` normalises again, as `asking.js planFrom` does.
- `occasionInDays` is counted from the "today" the server used (see S8).

**`reason`** is present only when the model was asked and its part was not used:

- `timeout`, `network`, `http <n>`, `unparseable` or `schema`;
- `checked`, or `checked: <why>`. The why can quote the model's line, or a name she typed.
- **Debug only.** Never show it, and never put it in an event.

**Side effects:**

- the matter's model count goes up when the model is used;
- the matter's `route` is stored, and its `declined` flag when it is turned away;
- the daily `restate` usage goes up, for every request that reaches step 5;
- the global `model` usage goes up when the model is used;
- events: `crisis` (untied, `where: restate-server` or `restate-model`), and `decline` (tied, `where: server` or `model`).
- Her words, the line, and the reason for a turn-away are never stored.

### 2.4 `POST /api/reading`: the model's two slots

**Request:**

```json
{ "door": "work", "shadow": "above", "grade": "tight", "line": "<the confirmed line>",
  "text": "<her words>", "object": "key", "still": false, "matter": "<uuid>" }
```

**Validation** (400 `input`):

- `door` and `shadow`: a valid pair.
- `line`: 1 to 300. `text`: 1 to 800.
- `grade`: `helping`, `even`, `hand`, `drawn` or `tight`.
- `object`: null, absent, or one of `lamp`, `key`, `thread`, `paper`.
- `still`: a boolean, required. It is `rules.js isStillNight(natal, sealed)`.
- `matter`: optional, read as for the restatement.

**Order of the steps:**

1. Validate.
2. The crisis check on `text` and `line`.
3. Look up the matter, or create one.
4. The decline check.
5. **402 `lamp` if `wallet.balance < 1`.** This comes after the crisis and decline checks, so the help page is never behind the paywall. The reading does not use up a lamp; only `POST /api/lamp` does.
6. The daily limit (429 `limit`) and one job at a time (429 `busy`).
7. The model, if `granted` and the matter has had no model reading yet. Otherwise the written reading.

**The three 200 shapes** (**verified**):

| Case | Body |
| :--- | :--- |
| crisis | from the server's own check: `{crisis: true}`, with **no matter**. From the model: `{crisis: true, matter}` |
| declined | `{decline, matter}` |
| reading | `{block, focus: string\|null, line: string\|null, emotion, crisis: false, source: "model"\|"template", remedy, foretold: bool, matter}`. `reason` is added only when the model call failed (`timeout`, `network`, `http <n>`, `unparseable`, `schema`). A slot the checks refuse just comes back null |

What the reading fields mean:

- `block`: `rules.js blockFor(shadow, grade)`. It is `drinker` when the shadow is someone in the way and the grade is `drawn`.
- `focus`: "on your project", which follows the block's name. Null means the block's name stands alone.
- `line`: the model's verdict sentence. Null means only the written verdict lines are shown.
- `remedy`: chosen by `rules.js chooseRemedy`. On a still night it is always `lamp`. Otherwise it is the warm-up object's remedy if it is one of the candidates, then the model's pick, then the first candidate.
- `emotion`: `anger`, `fear`, `worry`, `grief`, `shame`, `tired` or `other`. It is not used on screen.
- `source` is `model` if the model filled the focus or the line.

Side effects are as for the restatement, with the `reading` usage and the matter's reading count. The crisis events use `where: reading-server` or `reading-model`.

A user who keeps her words on the phone never calls this route. The phone builds the reading from `rules.js` and the written lines, as `reading.js` does. For her, the server's only lamp check is `POST /api/lamp`.

### 2.5 `POST /api/lamp`: lighting the lamp

**Request:**

```json
{ "sealedDay": "2026-12-10", "door": "work", "shadow": "above", "block": "hiddenHand", "remedy": "seal",
  "lot": 46, "grade": "tight", "loosenNight": 5, "matter": "<uuid, optional>" }
```

**Validation** (400 `input`):

- `sealedDay`: a real day within **±2 days of the server's own day** (§3).
- `door` and `shadow`: a valid pair.
- `block`: one of the 15 keys in `BLOCK_NAMES`. `remedy`: one of `burn`, `seal`, `untie`, `lamp`, `sendoff`, `callback`.
- `lot`: an integer from 1 to 64 (the King Wen number). `grade`: one of the 5.
- `loosenNight`: an integer from 2 to 7.

The server does **not** check that `block`, `remedy` or `lot` agree with the rules; it trusts the phone's reckoning. It ignores any other field. Never send the line or her words: the test suite sends `line: "secret words"` to prove it is dropped.

**Order of the checks:**

1. **One lit lamp.** If another lamp is lit and was tended (or sealed) 14 days or fewer before the new `sealedDay`, the answer is 409 `lit`. If it is older than that, it is closed as `lapsed` on the new sealed day, and lighting goes on. The lapse is written **even if a 402 follows**.
2. **402 `lamp`** if `balance < 1`.

**201** `{"id": "<uuid>", "night": 1}`. The lamp is stored with the matter id if it is hers, and night 1 is tended on `sealedDay`. `wallet.used` goes up by one.

### 2.6 `POST /api/lamp/tend` and `POST /api/lamp/close`

**Tend:** `{"id": "<lamp id>", "day": "YYYY-MM-DD"}`, the phone's civil day.

The checks, in order:

1. 404 `lamp` if `id` is not a string or not her lamp.
2. 400 `input` if `day` is not a real day, or is outside 0 to 14 days after the lamp's `sealedDay`.
3. If `day` equals the last tended day: 200 `{night, already: true}`.
4. 400 `input` if `day` is before the last tended day.
5. If the last tended night is already 7: 200 `{night: 7, done: true}`.
6. Otherwise a new tend: 200 `{night: last + 1, missed: gap > 1}`.

There is no check against the server's clock, and **no check that the lamp is still lit**. Tending a lapsed lamp adds nights to it (**verified**; see S4). Tend only the lamp `/api/me` shows as `lit`.

**Close:** `{"id": "<lamp id>", "outcome": "returned" | "tied", "day": "YYYY-MM-DD"}`.

The checks, in order:

1. 404 `lamp`.
2. 400 `input` if the outcome is anything else.
3. If the lamp is no longer `lit`: 200 `{status: "<what it is now>", already: true}`.
4. 409 `not yet` if night 7 has not been tended.
5. 400 `input` unless `day` falls the right distance after the seventh tend's day: from the same day to 30 days later for `tied`, and from the next day to 30 days later for `returned`.
6. Otherwise 200 `{status: "returned"|"tied"}`, and `closed_day` is set.

In the flow:

- "Not yet" on the seventh night closes the lamp as `tied` that same night, for free, with no shop.
- "It has" waits for a later night. The vow is returned, the lamp closes as `returned`, and then the shop appears.
- There is no early close today. "Set this lamp down" (doc 14 §4.3) would need S9.

### 2.7 `POST /api/event`, `/api/lamp/gift`, `/api/iap/verify`, `/api/apple/notifications`

These are covered in §5 (events) and §4 (purchases and the gift).

### 2.8 Limits

| Limit | Value (setting) | Route | When it is passed |
| :--- | :--- | :--- | :--- |
| Restatements per person per **UTC** day | 40 (`LIMIT_RESTATE`) | restate | 429 `limit` |
| Readings per person per UTC day | 12 (`LIMIT_READING`) | reading | 429 `limit` |
| Model jobs running per person | 1 | restate, reading, account/delete | 429 `busy` |
| Model calls per matter | 3 restatements, 1 reading (`MATTER_LIMITS`) | restate, reading | written lines, still 200 |
| Model calls per day, everyone together | 600 (`LLM_DAILY_CAP`) | restate, reading | written lines, with no `reason` |
| Model timeout, one retry included | 15 s (`LLM_TIMEOUT_MS`) | restate, reading | written lines, `reason: "timeout"` |
| New sessions per IP per hour | 20 (`LIMIT_SESSIONS`); failed codes count | session | 429 `busy` |
| Receiving the request | headers within 20 s, the whole request within 30 s (`server.js`) | all | Node answers 408 and closes the connection |
| Body | 16 KB; 64 KB on the two App Store routes | all | 413 |
| Lighting day | ±2 days of the server's day | lamp | 400 `input` |
| Restatement "today" | ±1 day of the server's day | restate | the server's day is used |
| Tend window | 0 to 14 days after sealing | tend | 400 `input` |
| Close window | 0 to 30 days after the 7th tend (`returned` from 1) | close | 400 `input` |
| Lapse | a lit lamp untended for more than 14 days when the next is lit | lamp | the old one closes as `lapsed` |
| JWS | at most 60,000 characters; `x5c` of 2 or 3 certificates; quantity 1 to 10 | verify | 400 `purchase` |
| Event string values | `^[a-z0-9_-]{1,24}$`, case-insensitive | event | dropped silently |

The daily usage counts every restatement and reading that gets past the crisis and decline checks, whether or not the model is used. The usage day is the UTC date, so the limits reset at 00:00 UTC.

---

## 3. How the server judges days

### 3.1 The functions (`web/js/rules.js`, shared)

- **`civilOf(date, boundaryHour = 4)`**: subtract `boundaryHour` hours, then take the calendar date **in the process's local time zone**.
  - The phone calls `civilOf(now)`: a 04:00 boundary, in the phone's time zone. "After midnight it is still the night she began."
  - The server calls `civilOf(new Date(), 0)`: a midnight boundary, in the **server process's** time zone (**verified**: the same moment gives different server days under different `TZ` settings).
- **`dayKey` / `parseDayKey`**: strict `YYYY-MM-DD`, and only real dates (`2026-02-30` is refused).
- **`daysBetween(a, b)`**: the difference of the two calendar dates, b minus a.
- **The usage counters** use the UTC date (`new Date().toISOString().slice(0, 10)`).

### 3.2 What the phone sends, and what the server checks it against

| Field | The phone sends | The server checks it against | Off by too much |
| :--- | :--- | :--- | :--- |
| restate `today` | `dayKey(civilOf(now))` | its own day, ±1 | its own day is used, silently; only "Today is …" in the prompt changes, so only `occasionInDays` moves |
| lamp `sealedDay` | the civil day the lot was cast (`main.js`: `sealed = civilOf(new Date())`, taken after the paywall and before the plan) | its own day, ±2 | 400 `input` |
| tend `day` | `dayKey(civilOf(now))` | the lamp's sealed day (0 to 14) and the last tended day (later, or the same) | 400 `input`, or `already` |
| close `day` | `dayKey(civilOf(now))`. When a lamp tied on night 7 is seen again on a later night, the web resends the tied close with the last tended day (`lamp.js letGo`) | the seventh tend's day (0 or 1 to 30) | 400 `input` |
| lighting while another burns | the new `sealedDay` | that lamp's last tend or sealed day: more than 14 days means it lapses | 409 `lit` |

**Real clocks always pass.** The phone's civil day uses the 04:00 boundary in any zone from UTC−12 to UTC+14. Against a server day, its distance is at most 1 day for any server time zone a host would realistically use. Running the server with `TZ=UTC` makes it predictable.

**Two nights are different things:**

- The lamp's "Night N of 7" is the server's tend count, `night`.
- The calendar night, which decides whether tonight gives or is the night to act, is `daysBetween(sealed, today) + 1` (`rules.js tonightOf`).

A missed night still passes on the calendar; the count waits for her.

### 3.3 A DEBUG time-travel control talking to a real server

Suppose a DEBUG build moves the phone's clock by an offset of N days. Against a real server:

| Action | Works when | Breaks how |
| :--- | :--- | :--- |
| Lighting a lamp | the shifted day is within ±2 days of the server's real day; safely, \|N\| ≤ 1 | 400 `input`. A lamp can't be sealed "next week" |
| Tending nights 2 to 7 | each step moves forward, at most 14 days after sealing | going back is 400; the same day is `already`; past day 14 is 400. Nothing checks the real clock, so +1 day per step works |
| Closing | the outcome rules in 2.6, at most 30 days after the 7th tend | 400 |
| Setting the offset back to 0 with a lamp still lit | never | its last tend is in the "future": tending at the real day is 400. A new lamp at the real day is 409 `lit` (the idle days are negative) until the real date passes that day plus 14. **Finish and close the lamp, or erase the account** |
| Restating | always | with \|N\| > 1 the server uses its own "today", so `occasionInDays` is counted from the real day, not the phone's |
| Daily limits | never reset by travel | they follow the real UTC day: 40 restatements and 12 readings |
| The lapse | is measured between days the phone sent | a lamp tended at a far-future day cannot lapse until real time catches up |

How to build the control:

- Inject a `Clock` into the day logic, and only into the day logic: never into HTTP, StoreKit or the session.
- Allow only forward moves while a lamp burns.
- Show the offset in the DEBUG overlay.
- Run it against a local dev server with a fresh `DB_PATH` in a temporary folder and `PREVIEW_FREE_LAMPS=1`. The printed dev invitation has 25 seats, so erasing and rejoining is cheap.
- Light the lamp at offset 0, then step forward one night at a time.

For long runs, or for UI work, use a mock that implements the same rules (§6.1). Or add the dev-only switch S13.

---

## 4. In-app purchase

### 4.1 What the server expects from a StoreKit 2 purchase

`POST /api/iap/verify` with `{"signedTransaction": "<VerificationResult<Transaction>.jwsRepresentation>"}`. The body may be up to 64 KB; a JWS with its certificate chain is a few KB.

`iap.js` checks the JWS with `node:crypto` only, in this order. Each failure is 400 `{"error": "purchase", "reason": "<code>"}`.

| Check | Reason code |
| :--- | :--- |
| a string of at most 60,000 characters, three parts, JSON header and payload | `format` |
| `alg` is ES256 | `alg` |
| `x5c` has 2 or 3 base64 DER certificates | `chain` |
| the intermediate was issued and signed by a trusted root (Apple Root CA - G3, read from `APPLE_ROOT_CA_PATH`), and a root sent in the chain is that same root | `root` |
| leaf issued and signed by the intermediate; the intermediate is a CA and the leaf is not | `chain` |
| the intermediate carries Apple's WWDR marker, OID 1.2.840.113635.100.6.2.1 | `intermediate` |
| the leaf carries the App Store receipt marker, OID 1.2.840.113635.100.6.11.1 | `leaf` |
| every certificate was valid at the payload's `signedDate` | `expired` |
| the leaf key is EC P-256 | `key` |
| the signature verifies | `signature` |
| `bundleId` equals `APPLE_BUNDLE_ID` (`<BUNDLE_ID>`, still to be decided) | `bundle` |
| `environment` is in `APPLE_ENVIRONMENTS` (default `Production,Sandbox`) | `environment` |
| `productId` is one of the two products | `product` |
| `transactionId` is 1 to 30 digits | `format` |
| `quantity` (default 1) is an integer from 1 to 10 | `quantity` |
| a certificate that can't be parsed | `der` |

After that:

1. **403 `account`** if the payload's `appAccountToken` (lowercased) is missing or is not this account's token.
2. **409 `owned`** if this `transactionId` was already counted for another account. Through the app this can't really happen, because the token is inside Apple's signed payload and 403 comes first. It is a guard; the fixture was made by writing the row directly.
3. Otherwise the transaction is counted, once per `transactionId`. **200** `{"added": bool, "lamps": n, "wallet": {…}}`.
   - `added` is false when the transaction was counted before: a retry, a second launch, or one that arrived first as a refund.
   - `lamps` is what the transaction carries, `PRODUCTS[productId] × quantity`. It is 0 if Apple's payload has a `revocationDate`. It is **not** what was credited; read `wallet.balance`.

**503 `purchases off`** comes before the body is read, when the server has no bundle ID or no root.

What the ledger keeps: Apple's transaction id, the original transaction id, the product, the lamps, the environment, the purchase date, when it was recorded, and a refund's date and the lamps it took back. Never her Apple Account, the price, or the storefront.

### 4.2 The pieces the app supplies

- **Products:** `stillburn.lamp.one` (1 lamp) and `stillburn.lamp.three` (3 lamps).
  - Both are consumables. Prices are set only in App Store Connect.
  - `wallet.products` lists the same ids.
  - Buy with quantity 1.
- **`appAccountToken`:** from `GET /api/me`. It is a lowercase UUID string, made on the first `/api/me` and stable for the account.
  - Use `product.purchase(options: [.appAccountToken(UUID(uuidString: me.appAccountToken)!)])`.
  - Apple returns it in the signed payload; the server lowercases it before comparing.
  - **Never start a purchase without it.** A purchase without the token, or with another account's token, is 403 forever.
- **Bundle ID:** the app's must equal the server's `APPLE_BUNDLE_ID`.
- **Environments:**
  - TestFlight builds, App Review, and development builds signed in to a sandbox account all buy in **Sandbox**. Sandbox is accepted by default, and App Review needs it.
  - Store builds buy in **Production**.
  - Xcode's local StoreKit testing (a `.storekit` file) signs with Xcode's own certificate, in the `Xcode` environment. This server **can't** count those: they fail with `environment`, `chain` or `root` (**verified** for `environment`).
  - So in DEBUG, use the preview gift (4.4) or a mock for the flow, and a Sandbox purchase for the real check.
  - TestFlight purchases are free to testers and are counted as real lamps on whichever server the build talks to.

### 4.3 How lamps are credited, used and taken back

**The balance** is `1 free + bought − refunded + given − used`.

- `bought`: the lamps from purchases outside the preview, refunded or not.
- `refunded`: what refunds took back.
- `given`: preview gifts.
- `used`: every lamp ever lit.

Only `POST /api/lamp` uses a lamp, at the 201. A lamp that lapses, is tied or is returned gives nothing back.

**Refunds** arrive only through App Store Server Notifications V2, at `POST /api/apple/notifications`. Apple's servers send `{"signedPayload": "<JWS>"}` with no session and no Origin. The JWS is checked as in 4.1, plus the bundle and environment in `data`.

- **`REFUND`:**
  - if the purchase is known, it takes back `min(its lamps, her balance now)`, so never below 0;
  - if it is unknown, it is recorded for the owner of its `appAccountToken` as already refunded, so a later verify gets `added: false` and credits nothing.
- **`REFUND_REVERSED`** gives back what the refund took.
- **Any other type** is acknowledged with 200 and changes nothing. That includes `CONSUMPTION_REQUEST`, which is not answered: answering it needs an App Store Server API key.
- An invalid payload, or purchases off, is 400 `notification`.

The App Store Connect notification URL is `<API_BASE_URL>/api/apple/notifications`, set for both Production and Sandbox.

**The app's own path does not revoke.** If `/api/iap/verify` receives a revoked transaction it already counted, the answer is `{added: false, lamps: 0}` and the wallet is unchanged (**verified**). `Transaction.updates` does deliver revocations to the app, so S6 would make this path count.

### 4.4 The preview gift: `POST /api/lamp/gift`

- **Only when the server runs with `PREVIEW_FREE_LAMPS=1`.** Otherwise 404 `not found`.
- No body is needed.
- If `balance < 1`, it adds one `Preview` purchase (`preview.gift`, 1 lamp) and answers `{"given": true, "wallet": …}`. Otherwise `{"given": false, "wallet": …}`.
- `wallet.gift` says whether the switch is on.
- Never on in production. In the app, compile the "Light it" button for the gift into DEBUG and internal builds only. A release build must not have a hidden unlock (App Review).

### 4.5 The purchase flow in the app, and when to call `finish()`

1. **Before buying:** `GET /api/me`. You need `wallet.purchases == true` and a non-null `appAccountToken`. Load `Product.products(for:)` with the two ids.
2. **Buy:** `purchase(options: [.appAccountToken(token)])`.
   - `.success(.verified(t))`: send `verification.jwsRepresentation` to `/api/iap/verify`.
   - `.success(.unverified)`: StoreKit itself doubts it. Credit nothing on the phone. Send its `jwsRepresentation` like any other, and follow the server's answer below.
   - `.pending` (Ask to Buy): it arrives later through `Transaction.updates`.
   - `.userCancelled`: nothing to do.
3. **On the server's answer:**

| Answer | finish() | Then |
| :--- | :--- | :--- |
| 200 (`added` true or false) | yes | show `wallet` |
| 400 `purchase`, reason `bundle`, `environment`, `product`, `quantity` or `format` | yes | it will never count on this server; log it |
| 400 `purchase`, reason `root`, `chain`, `intermediate`, `leaf`, `expired`, `key`, `signature` or `der` | **no** | a problem of trust on the server, which a fix there resolves; retry later |
| 403 `account` | yes | bought for another account on this phone (before Erase everything); it can't be credited here |
| 409 `owned` | yes | already counted on another account |
| 401 | no | rejoin, then retry |
| 503, 429, 5xx, network | no | retry later |

4. **At every launch,** send everything in `Transaction.unfinished` the same way. Keep one `Transaction.updates` listener for the life of the app. Together they catch purchases cut off by a crash or lost connection, and Ask to Buy approvals.
5. **Never let her light a lamp on the phone's word.** `POST /api/lamp` is 402 until the server has counted the purchase.

---

## 5. Events: `POST /api/event`

**Request:** `{"name": "<event>", "props": {…}}`. `props` is optional.

- An unknown name is 400 `input`.
- Only the listed prop keys are kept, and only these values: finite numbers, booleans, and strings matching `^[a-z0-9_-]{1,24}$`, case-insensitive. Anything else is dropped silently, so a product id like `stillburn.lamp.one` is dropped because of its dots (**verified**).
- The answer is `{"ok": true}`, fire-and-forget. Ignore errors, as the web does.

| Event | Props (as the web sends them) | When |
| :--- | :--- | :--- |
| `arrive` | `hour` (0 to 23) | the opening's first beat |
| `breath` | `bucket`: `flash`, `short`, `even`, `deep` or `long` | the breath |
| `take` | `object`: `lamp`, `key`, `thread` or `paper`; `switched`: bool | taking an object |
| `birth`, `wipe`, `eyes`, `seal` | none | the birth date, then inviting the guardian |
| `door` | `door`; `hit`: bool (the guessed door was chosen) | a door |
| `shadow` | `door`; `shadow` (the key) | a shadow card |
| `tell` | `words`: number | she gave her words |
| `restate` | `source`: `model`, `template` or `local`; `attempt`: number | a line shown to recognise |
| `confirm` | `attempt`: number; `edited`: bool | "This is it", or her own wording |
| `plan` | `route`; `act` (an act, or `none`); `occasion`: bool | "Here's what we'll do" |
| `between` | `given`: bool (she knew their birthday) | their star |
| `turn` | none | the sky turned |
| `reading` | `source`: `model`, `template`, `offline` or `local`; `grade`; `lot`: number | the reading shown |
| `clear` | `remedy` | the remedy done |
| `mark`, `markAgain` | `saved`: bool | the mark given, or seen again |
| `lamp` | `night`: 1 | the lamp lit |
| `tend` | `night`: number | a night tended |
| `night` | `answer`: `worse`, `better` or `same`; `again`: bool; `gave`: bool (never what) | a later night |
| `vow` | `answer`: `yes` or `no` | "Has it given?" |
| `close` | `outcome`: `returned` or `tied` | the lamp closed |
| `shop` | `choice`: `bring` or `later` | the shop after a returned vow |
| `paywall` | `choice` (web: `gift` or `later`; native suggestion: `one`, `three`, `later`, `pending`, `cancelled`) | where the next lamp is offered |
| `crisis` | `where`: `phone` | the help page, **only when the phone caught it** |
| `decline` | `where`: `phone` | turned away, **only when the phone caught it** |

**Kept without an account:**

- `crisis`, whoever sends it (`UNTIED`): the help page being shown says something about her health.
- The server's own `crisis` events (`restate-server`, `restate-model`, `reading-server`, `reading-model`).
- `deleted`.

Everything else is kept with her account id. That includes the server's own `join`, and its `decline` with `where: server` or `model`.

**Count each crisis and each turn-away once.** The phone sends `crisis` or `decline` only for what it caught itself, before anything was sent. When the server or the model caught it, the server has already counted it (`main.js turnAway`, `lamp.js`).

`npm run report` (in `server/`) reads these events for the funnel. Keep the names and values exactly as listed, so native and web users count together.

---

## 6. Swift

### 6.1 Client setup

- **`StillburnAPI`** is a protocol of `async throws` methods (6.2). Implement it twice:
  - **`HTTPStillburnAPI`**: URLSession with an ephemeral configuration, cookies off, `timeoutIntervalForRequest` 15 s (30 s on restate and reading), and the base URL from the build configuration (`<API_BASE_URL>`). It adds `Content-Type: application/json` to every POST with a body, and `Authorization: Bearer` when a token is stored.
  - **`MockStillburnAPI`**: in memory, with the same rules as the server (wallet, one lit lamp, the tend and close windows), for UI work, snapshots and offline tests.
- **A failure** is `APIFailure`: `.server(ServerError)`, `.transport(URLError)` or `.decoding(Error)`. `ServerError(status:body:)` maps every status and code (6.3).
- **The token** sits behind a `TokenStore` protocol: the Keychain on device, memory in tests. It is cleared on 401 from `/api/me`, and after a successful delete.
- **Day logic** reads an injected `Clock` (§3.3), never the API client.
- **Build environment.** `swift/StillburnAPIContract.swift` holds the wire types below, ready to copy into the package. It is Foundation only: it builds here with the Command Line Tools and the default macOS SDK, and the same file compiles unchanged for iOS. SwiftUI code still needs the 26.5 SDK.
- **Proposed, not yet written.** `StillburnAPI`, `HTTPStillburnAPI`, `MockStillburnAPI`, `APIFailure`, `TokenStore` and `Clock` are names for the client layer. Only the wire types exist today.
- **Nothing to carry over from the old `ios/` package.** `StillburnKit` has no networking code, and its `AppStoreSubscriptions.swift` is built around subscriptions, which the product rules out.

### 6.2 The API table

| Swift method | HTTP | Request type | Success type | Errors to handle (`ServerError`) |
| :--- | :--- | :--- | :--- | :--- |
| `health()` | `GET /api/health` | none | `HealthResponse` | none (transport only) |
| `join(invite:)` | `POST /api/session` | `SessionRequest` | `SessionResponse`; the token goes to the `TokenStore` | `.invite`, `.busy`, `.badJSON`, `.tooLarge` |
| `me()` | `GET /api/me` | none | `MeResponse` (helpers `litLamp`, `noticeDue`, `aiAllowed`, `accountToken`) | `.auth` → the door |
| `answerNotice(_:)` | `POST /api/consent` | `ConsentRequest` | `ConsentResponse` | `.input`, `.staleNotice` (the bundled notice is out of date: treat AI as off) |
| `setProfile(_:)` | `POST /api/profile` | `ProfileRequest` | `OKResponse` | `.input` |
| `restate(_:)` | `POST /api/restate` | `RestateRequest` | `RestateResult` (`.crisis`, `.declined`, `.ask`, `.line`) | `.input`, `.limit`, `.busy`; on any failure, the written line (`RESTATE_FALLBACK`) on the phone |
| `reading(_:)` | `POST /api/reading` | `ReadingRequest` | `ReadingResult` (`.crisis`, `.declined`, `.slots`) | `.needsLamp`: the phone's wallet was stale, so offer the lamp again (the web falls back to its own reading here, and its lamp then stays on the phone only). `.input`, `.limit`, `.busy`, any other failure, or no answer within 16 s: the phone's own reading |
| `lightLamp(_:)` | `POST /api/lamp` | `LampRequest` | `LampLitResponse` (201) | `.lit`: a resend, or a lamp the phone didn't know was burning; recover through `/api/me`. `.needsLamp`, `.input` |
| `tend(_:)` | `POST /api/lamp/tend` | `TendRequest` | `TendResult` (`.tended`, `.already`, `.done`) | `.lampNotFound`, `.input` |
| `close(_:)` | `POST /api/lamp/close` | `CloseRequest` | `CloseResponse` | `.lampNotFound`, `.input`, `.notYet` |
| `verifyPurchase(_:)` | `POST /api/iap/verify` | `VerifyRequest` | `VerifyResponse` | `.purchase(reason:)`, `.account`, `.owned`, `.purchasesOff`; finish() as in 4.5 |
| `giftLamp()` (DEBUG only) | `POST /api/lamp/gift` | none | `GiftResponse` | `.notFound` (the switch is off) |
| `record(_:)` | `POST /api/event` | `FunnelEvent.request` → `EventRequest` | none (fire-and-forget) | ignore all |
| `deleteAccount()` | `POST /api/account/delete` | `DeleteRequest` | `OKResponse` | `.busy` (retry), `.auth` (already gone: success) |
| `logout()` (tests only) | `POST /api/logout` | none | `OKResponse` | `.auth` |

`.auth`, `.origin`, `.jsonOnly`, `.server`, `.unexpected` and transport errors apply to every method.

### 6.3 The wire types, in brief

The full code is in `swift/StillburnAPIContract.swift`. It decodes all 54 fixtures (`ALL DECODED` under `-swift-version 6` and `5`).

**Enums with the server's raw values:**

- `Door`; `ShadowKey`, with `valid(for:)`; `Block` (15 keys); `Grade`; `Remedy`; `WarmObject`; `GuardianKey`; `Route`; `Act`; `CloseOutcome`; `ProductID`.
- Enums that appear only in responses decode **leniently**, so a value a newer server adds becomes `.unknown` instead of failing the response: `LampStatus`, `Emotion`, `LineSource`, `DeclineKind`.
- `MeResponse.lamps` drops a lamp it can't read rather than failing the whole call.

**`DayKey`** is a strict `YYYY-MM-DD` that rejects impossible dates, with `daysBetween`.

**`RestateResult`** is decided in the server's order:

1. `crisis == true`: `.crisis`.
2. `decline` present: `.declined`.
3. `needMore` with a `probe`: `.ask(ProbeQuestion, plan:, matter:)`.
4. Otherwise: `.line(text, source:, plan:, matter:, reason:)`.

`plan` is nil when the server sent no `route`; then keep the phone's plan.

**`ReadingResult`:** `.crisis(matter?)`, `.declined`, or `.slots(ReadingSlots)`, where `ReadingSlots` holds `block`, `focus?`, `line?`, `emotion`, `remedy`, `foretold`, `source`, `matter` and `reason?`.

**`TendResult`:** `.done` comes first, then `.already(night:)`, then `.tended(night:, missed:)`.

**`FunnelEvent`** is one case for each row of §5. `.request` builds the exact name and props. `EventValue.isKept` tells you whether the server would keep a string.

**`ServerError(status:body:)`** cases:

- 401 → `.auth`.
- 403 → `.invite`, `.origin` or `.account`.
- 400 → `.input`, `.badJSON` (`bad json` or `aborted`), or `.purchase(reason:)`.
- 402 → `.needsLamp`.
- 404 → `.lampNotFound` (`lamp`) or `.notFound`.
- 409 → `.lit`, `.notYet`, `.staleNotice` (`version`) or `.owned`.
- 413 → `.tooLarge`; 415 → `.jsonOnly`.
- 429 → `.limit` or `.busy`.
- 500 → `.server`; 503 → `.purchasesOff`.
- Anything else → `.unexpected`.

**`SessionToken`:** `from(HTTPURLResponse)` and `parse(setCookie:)`. Both return nil for the empty clearing cookie.

Requests are encoded with the default `JSONEncoder`: nil optionals are left out, which the server reads as absent. `RestateRequest` sends `rejected: []` when there are none, and the server accepts it.

### 6.4 The checks the phone must run itself

The server checks again, but the phone checks first. These run on the phone because her words must not leave it when they don't have to:

- **`safety.js flagsCrisis(text)`** on what she tells, on her own rewording of the line, and on what she gives the lamp at night. Those last words never reach the server at all.
- **`bounds.js declineOf(text)`** on what she tells and on her rewording.
- **The shared rules (`rules.js`)** for everything the server takes on trust: the lot, the grade, the block, the remedy, still nights, the loosening night and the sealed day.

The server's enumerations and the written lines (`RESTATE_FALLBACK` and the rest of `copy.js`) must match the server's exactly. Port them, or run the shared JavaScript in JavaScriptCore so there is one source. Either way, keep a test that compares the Swift answers with the JavaScript on fixed cases (the test files in `server/test/rules.test.js`, `safety.test.js` and `bounds.test.js` list such cases).

### 6.5 Server additions a native client would need

None is needed to develop against a local server today. They are listed by when they are needed.

**Before the first App Store build**

- **S1. The notice version must survive App Store lag.** Today consent needs `version === AI_NOTICE.version`, and the web copy moves that version. After any change to the notice, every installed build gets 409, and its users' earlier consent stops counting. Their words quietly stop reaching the model until they update. Two options:
  - The server accepts consent for a list of versions, keeping the text of each.
  - Better, one source: the server sends the notice text with its version, for example in `/api/me` → `ai.notice`. The app shows that text and sends that version.
- **S2. An account without an invitation (a product decision).** 14a's Review Notes promise "No sign-in", and a first run with no invitation step. Today `POST /api/session` always needs an invitation. Two options:
  - A switch that lets `/api/session` create an anonymous account without `invite`. Keep the per-IP limit, and perhaps add App Attest so accounts (and their free lamps) can't be farmed by script. `LLM_DAILY_CAP` still bounds model cost.
  - Keep invitations, and rewrite the notes to give the reviewer a code.

  For TestFlight, invitations work as they are.

**Recommended: small changes that make the native client sturdy**

- **S3. Retry-safe account creation, and the token without Set-Cookie.** Let the app propose its own token: 32 random bytes, base64url, sent as `Authorization: Bearer` on the `/api/session` request.
  - If the token is unknown and well-formed, the server creates the session under its hash.
  - A retry after a lost 201 is then found by `authenticate()` and answered 200, instead of 403 `invite` with the seat spent.
  - The app never has to parse `Set-Cookie`. Parsing works today (**verified**); it is just indirect.
- **S4. Tend refuses a lamp that is not lit** (409). Today a lapsed lamp can be tended and gains nights (**verified**).
- **S5. Sliding session expiry.** Extend `expires_at` when a session is used, for example when less than half a year is left. Today she is locked out exactly one year after joining, and any bought lamps not yet lit are stranded.
- **S6. Revoke through the app's path too.** When `/api/iap/verify` gets a revoked transaction it already counted, take back its lamps as `REFUND` does. Apple signed the revocation, so it can be trusted. This covers a notification URL that is missing or failing; `Transaction.updates` delivers revocations to the app.
- **S7. Own-property checks on enumerations** (`Object.hasOwn`) in `GRADES`, `BLOCK_NAMES`, `SHADOWS` and `EVENTS`. Today (**verified**):
  - `grade: "toString"` and `block: "constructor"` are accepted and stored;
  - `door: "constructor"` is a 500;
  - the event name `"constructor"` is stored, and is a 500 when it has props.

  A stored junk lamp would also break a strict decoder of `/api/me`.
- **S8. `/api/restate` echoes the day it used** (`today`), so the phone knows what `occasionInDays` is counted from when its own day was more than 1 day off.

**Only if the pending decisions in doc 14 go that way**

- **S9. "Set this lamp down"** (doc 14 §4.3): a free early close, with no shop. For example, `POST /api/lamp/close` takes `outcome: "set"` before night 7, stored as its own status. Today that is 409 `not yet`. The Review Notes in 14a rely on it.
- **S10. A Report link next to the AI lines** (doc 14 §4.7): a `report` event with enumerated props (`job`: `restate` or `reading`, plus a reason code) and no words. Or a mail link, which needs no server change.
- **S11. Invitation links that open the app:** serve `/.well-known/apple-app-site-association`. Today the static server refuses every path segment that starts with a dot, so that path is 404. Not needed if the code is typed in, or if a custom URL scheme carries it.

**Optional**

- **S12. Count purchases from the `ONE_TIME_CHARGE` notification** too. Find the owner by `appAccountToken`; the `transactionId` keeps it counted once. This is a second path for a purchase the app never sent, for example when the app was deleted before it could finish.
- **S13. A dev-only switch that relaxes the ±2-day lighting check**, for DEBUG time travel against a dev server. The server should refuse to start with it when `COOKIE_SECURE=1`.
- **S14. A client and version signal** (for example `X-Stillburn-Client: ios/<build>`), so the server can answer "update the app" when an enumeration or the notice changes.
- **Operations:** behind a reverse proxy set `TRUST_PROXY=1`, or the per-IP session limit becomes one shared limit. Phones behind carrier NAT share addresses, so 20 new accounts an hour per address may turn away real people at launch.

---

## Appendix A. Where each call happens in the flow (from `web/js`)

### A.1 Launch (`main.js boot`)

1. `GET /api/me`. On 401, the door: `POST /api/session {invite}`, then `GET /api/me` again.
2. If the phone keeps a lit lamp, the later night comes first (`lamp.js nightly`):
   - **Nights 2 to 6:**
     - The night's question, the guardian's reply and "worse → clear again" all happen on the phone.
     - Then giving one thing to the lamp. Her words are checked on the phone for a crisis and never sent.
     - Then `POST /api/lamp/tend {id, day}`, and the events `night` and `tend`.
   - **Night 7:**
     - The tend, then "Has it given?" and the event `vow`.
     - "Not yet": `POST /api/lamp/close {outcome: "tied", day}` and the event `close`.
     - "It has": the vow is returned on a later night. Then `POST /api/lamp/close {outcome: "returned", day}`, the event `close`, and the shop (event `shop`).
     - When night 7 is the night to act, the question waits for the night after.
   - **A lamp tied on night 7, seen on a later night:** the web sends the tied close again with the last tended day, in case the first was lost, and keeps only the day and the outcome.
3. **First run (no chart yet):**
   - the events `arrive`, `breath` and `take`;
   - the birth date (18 or older, checked on the phone), the event `birth`, and `POST /api/profile {mansion, guardian}`;
   - the events `wipe`, `eyes` and `seal`.

### A.2 A matter (`main.js askAndRead`)

1. `GET /api/me`. Its wallet decides the line under the doors: "A new matter takes a new lamp."
2. The event `door`, then the event `shadow`.
3. If the notice is due: the notice, and `POST /api/consent`.
4. Telling it: the event `tell`. The phone checks for a crisis and a turn-away first; for what it catches itself, it sends `crisis` or `decline` with `where: phone`.
5. If `aiAllowed`: `POST /api/restate`. Repeat with `probe`, `rejected` and `matter` until she says "This is it", then the events `restate` and `confirm`. After 2 misses, or after a line that didn't come from the model, she writes it in her own words, which the phone checks again.
6. **The paywall, if `balance < 1`:** `GET /api/me`, the event `paywall`, then a purchase (§4.5) or, in the preview, the gift.
7. The event `plan`, then their star (the event `between`; their birthday never leaves the phone).
8. If `aiAllowed`: `POST /api/reading`, started while the sky turns and waited on for at most 16 s. Then the events `turn` and `reading`.
9. The clearing (the event `clear`), the mark (the event `mark`), and `POST /api/lamp` (the event `lamp`).

**Privacy & help:** `GET /api/me`; `POST /api/consent` false/false; `POST /api/account/delete`.

### A.3 Making the phone and the server agree

Read `GET /api/me` at launch and when the app returns to the foreground.

| What happened | What to do |
| :--- | :--- |
| The server shows a `lit` lamp the phone doesn't have (a reinstall, or lost phone data) | The lamp's door, shadow, block, remedy, lot, grade, sealed day and night count are all in the DTO; her words and the matter's line are gone. Decide in the product whether she tends it without its words, or lets it lapse. A new lamp is 409 `lit` until it does |
| The phone's lamp shows `lapsed`, `tied` or `returned` on the server | Close it on the phone. Never tend it |
| The phone kept a lamp without a server id (lit while offline, as the web allows) | The server never hears of it and its nights aren't sent. Decide whether to register it later: `POST /api/lamp` may then be 402 or 409, and its `sealedDay` may be past the ±2-day window |
| `POST /api/lamp` lost its 201 and the resend is 409 `lit` | Take the `lit` lamp from `/api/me` whose `sealedDay`, `door`, `shadow` and `lot` match |
| `user.mansion` is null but the phone has a chart | `POST /api/profile` again |

---

## Appendix B. Files made with this contract, and how to run them again

All under `OUT_DIR = ios/docs/rebuild`. Nothing in the repository was changed.

| File | What it is |
| :--- | :--- |
| `map-server-contract.md` | this document |
| `swift/StillburnAPIContract.swift` | the wire types, errors, events and token helper; Foundation only |
| `swift/decode_fixtures.swift` | decodes every fixture with those types and prints what each became |
| `swift/live_client.swift` | a URLSession client, ephemeral and without cookies, run against a live handler: session → me → profile (first without Content-Type: 415) → restate → reading → lamp → tend → an early close (409 `not yet`) → gift → event → delete → me (401) |
| `contract-fixtures/*.json` | 54 response bodies, named by case and status. 52 were captured from the running server code. The two 429 bodies are written in the same `{error}` shape; both statuses are reached for real in `probe2.mjs`. `INDEX.json` lists every fixture with its status |
| `probe/fixtures.mjs` | makes the fixtures: the real `createApp`, an in-memory store, a scripted model and the repo's stand-in App Store |
| `probe/serve.mjs` | the real handler on a free local port (model off, preview gift on), logging the headers each request arrived with |
| `probe/probe.mjs`, `probe/probe2.mjs` | the edge cases quoted above: origin, content type, enumeration quirks, the day windows, refunds, lapse, limits |

To run them again:

```sh
OUT=ios/docs/rebuild
REPO=<path to the stillburn checkout>
node --disable-warning=ExperimentalWarning "$OUT/probe/fixtures.mjs" "$REPO" "$OUT/contract-fixtures"
swiftc -swift-version 6 -parse-as-library "$OUT/swift/StillburnAPIContract.swift" "$OUT/swift/decode_fixtures.swift" \
  -o "$OUT/swift/build/decode_fixtures" && "$OUT/swift/build/decode_fixtures" "$OUT/contract-fixtures"
# live: start the handler, then the client (it reads the port and invitation from info.json)
node --disable-warning=ExperimentalWarning "$OUT/probe/serve.mjs" "$REPO" "$OUT/probe/headers.log" "$OUT/probe/info.json" &
swiftc -swift-version 6 -parse-as-library "$OUT/swift/StillburnAPIContract.swift" "$OUT/swift/live_client.swift" \
  -o "$OUT/swift/build/live_client" && "$OUT/swift/build/live_client" "$OUT/probe/info.json"
```

For the package's own tests:

- Copy the fixtures into `Tests/…/Fixtures` and keep `decode_fixtures` as a swift-testing suite.
- Gate the live client behind an environment variable, and start `serve.mjs` from the test script, because XCTest is not available here.
