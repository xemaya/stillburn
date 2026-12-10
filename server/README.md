# Stillburn server

The server behind the web prototype (`../web/`), and later the iOS app. It does four things:

1. **Lets people in** by invitation, and gives each one an anonymous account, which she can erase.
2. **Talks to the model** for them, so the model's key never reaches a browser, and only once she has agreed to the notice that names the provider.
3. **Keeps the lamps**: which nights were tended, how each one ended, and a few counts for the funnel.
4. **Counts the lamps bought in the app**: StoreKit 2 transactions, checked against Apple's signature, and refunds.

No dependencies: Node 22 or later (`node:sqlite`, `node:http`, `node:test`). No build step.

## Run it

```bash
cd server
npm start
```

The model's settings come from the environment (see Settings). If `~/.zshrc` sets `OPENAIROUTER_BASE_URL` and `OPENAIROUTER_API_KEY` without exporting them, export them first, or the server runs without the model and uses only the written lines:

```bash
export OPENAIROUTER_BASE_URL OPENAIROUTER_API_KEY && npm start
```

It listens on `127.0.0.1:5280` and prints an invitation link. Open the link; the invitation is used once and the browser keeps a session cookie from then on.

To try it on a phone on the same Wi-Fi, listen on every interface:

```bash
HOST=0.0.0.0 npm start
```

The printed links then include the Mac's LAN address.

In the Claude app, the preview `stillburn-web` starts it with the model variables loaded from `~/.zshrc` and `HOST=0.0.0.0`.

Useful address flags for the web page:

| Flag | What it does |
| :--- | :--- |
| `?i=CODE` | Use an invitation (removed from the address bar once used) |
| `?reset` | Forget everything this browser kept (birth date, chart, lamp); the session stays |
| `?fast` | Speed everything up and turn holds into taps, for walking the flow while building it |

## Settings

Read from the environment, or from `server/.env` (ignored by git). Values already in the environment win.

| Variable | Default | What it is |
| :--- | :--- | :--- |
| `PORT` | `5280` | |
| `HOST` | `127.0.0.1` | `0.0.0.0` to reach it from a phone |
| `DB_PATH` | `server/data/stillburn.db` | SQLite file (ignored by git) |
| `COOKIE_SECURE` | off | Set `1` behind HTTPS |
| `TRUST_PROXY` | off | Set `1` behind a proxy that sets `X-Forwarded-For` |
| `PRINT_INVITE` | on | `0` to stop printing a dev invitation at start |
| `LLM_BASE_URL` | `OPENAIROUTER_BASE_URL` | Any OpenAI-compatible base URL, including `/v1` |
| `LLM_API_KEY` | `OPENAIROUTER_API_KEY` | |
| `LLM_MODEL` | `gpt-6.2-sol` | Fastest of the models tried on 2026-12-08 |
| `LLM_REASONING_EFFORT` | `low` | Sent as `reasoning_effort`. `low` took a restatement from 7.7 s to 2.8 s; empty sends nothing. If a model turns it down, the server stops sending it |
| `LLM_TIMEOUT_MS` | `15000` | After this the reading falls back to the prewritten lines |
| `LLM_DAILY_CAP` | `600` | Model calls a day for everyone together; prewritten lines after that |
| `LLM_PROVIDER_NAME` | none | **To decide.** The company named on the notice she agrees to before her words go to the model ("A model from … reads it"). Unset, the notice shows `[LLM_PROVIDER_NAME]` and the server says so at start. Changing it asks everyone again |
| `APPLE_BUNDLE_ID` | none | **To decide.** The app's Bundle ID. With `APPLE_ROOT_CA_PATH` it turns purchases on; a transaction for any other bundle is refused |
| `APPLE_ROOT_CA_PATH` | none | Path to Apple Root CA - G3 (PEM or DER), or several, comma-separated. See "Lamps bought in the app" |
| `APPLE_ENVIRONMENTS` | `Production,Sandbox` | App Store environments accepted. App Review buys in the sandbox, so keep `Sandbox` through review |
| `PREVIEW_FREE_LAMPS` | off | `1` in the web preview only: when she has no lamp left, "Light it" gives the next one. **Never in production** |
| `LIMIT_RESTATE` | `40` | Restatements a day per person |
| `LIMIT_READING` | `12` | Readings a day per person |
| `LIMIT_SESSIONS` | `20` | New sessions an hour per IP address |

With no model configured the whole flow still works on the prewritten lines.

## Invitations and the funnel

```bash
npm run invite -- --uses 30 --label tiktok-1     # a new invitation for 30 people
npm run invite -- --list
npm run invite -- --revoke ABCD-EFGH
BASE_URL=https://example.com npm run invite -- --uses 5   # print links for another host
npm run report                                    # people per step, lamps lit, tends per night, how lamps ended,
                                                  # lamps bought, given, refunded and used, the paywall, marks, erased accounts
```

## Endpoints

All JSON. Every `POST` must come from the page's own origin.

| Route | Needs a session | What it does |
| :--- | :--- | :--- |
| `GET /api/health` | no | `{ ok, model }` |
| `POST /api/session` | no | `{ invite }` → creates an anonymous account and sets the session cookie |
| `GET /api/me` | yes | The account, its lamps, whether a model is on and the provider the notice names (`ai`), her last answer to the notice (`consent`), her lamps (`wallet`: balance, free, bought, refunded, given, used) and her `appAccountToken` |
| `POST /api/consent` | yes | `{ version, ai, health }`: her answer to the notice, both agreements or not. Only the current version (409 otherwise). Each answer is a new row |
| `POST /api/account/delete` | yes | `{ confirm: "delete" }`: erases the account and every row kept for it, in every table, and clears the cookie. 429 while one of her model jobs is running |
| `POST /api/logout` | yes | Ends the session |
| `POST /api/profile` | yes | `{ mansion, guardian }`: only what was derived from the birth date, never the date |
| `POST /api/restate` | yes | Her words → one line for her to confirm, or one follow-up question with three answers |
| `POST /api/reading` | yes | The model's two slots of the reading (`focus`, `line`) and its pick of the remedy. 402 `lamp` when she has no lamp left (after the crisis and turn-away checks, never before them) |
| `POST /api/lamp` | yes | Lights a lamp: door, shadow, block, remedy, lot, grade, the night it gives. No words. 409 `lit` while another burns (one untended for 14 days lapses), 402 `lamp` with none left |
| `POST /api/lamp/tend` | yes | Tends it once a night; says which night it is and whether one was missed |
| `POST /api/lamp/close` | yes | `{ id, outcome, day }`: closes a lamp after its seventh night, `returned` (on a later night) or `tied`. Once only |
| `POST /api/lamp/gift` | yes | Only with `PREVIEW_FREE_LAMPS=1` (404 otherwise): one lamp, given, when she has none |
| `POST /api/iap/verify` | yes | `{ signedTransaction }`: a StoreKit 2 transaction (its `jwsRepresentation`), checked and counted once. 403 if its `appAccountToken` is not hers, 400 with a `reason` if it is not the App Store's, 503 while purchases are off |
| `POST /api/apple/notifications` | no, signed by Apple | App Store Server Notifications V2 (`{ signedPayload }`). `REFUND` takes back that purchase's unlit lamps, `REFUND_REVERSED` gives them back, anything else is acknowledged |
| `POST /api/event` | yes | One funnel event, from a fixed list, with fixed property names |

Everything else is the web page (`../web/`), plus the guardian plates and fonts read straight from the iOS package's resources.

## Before her words go to the model

The first time she is about to tell a matter, and only if a model is on, one page says which company's model reads her words (`LLM_PROVIDER_NAME`), what it writes (the restatement, and the words of the reading that speak of her matter; it also helps choose the remedy), that it is a model and not a person, and that Stillburn passes her words on and keeps none of them. It asks two separate things: her words sent to that provider, and what she writes, which may touch on her health, used for this alone (App Review 5.1.2(i); Washington MHMDA; UK GDPR art. 9). It links `/privacy.html`, `/health-data.html` and `/terms.html`.

- Both, or her words stay on the phone: the restatement and the reading come from the prewritten lines, and nothing is sent. The server's two model endpoints answer with prewritten lines for any account that has not agreed to the current notice (`AI_NOTICE.version` in `../web/js/copy.js`) naming the current provider.
- Each answer is kept: version, provider, both agreements, time. A new version or a new provider asks again.
- She can change her answer at any time under **Privacy & help**, the quiet word in the top corner of the resting screens.

## Erasing an account

**Privacy & help → Erase everything**, then a second view that says what goes and that it cannot be undone. The server deletes her rows in every table (account, sessions, matters, lamps and their nights, consents, purchases, usage, events) in one transaction, with `secure_delete` on, and clears the cookie; the page clears what the browser kept and goes back to the door. Bought lamps not yet lit are lost, and the page says so first. Only an anonymous count that an account was erased stays.

## Lamps bought in the app

The first lamp is free. After it, each new matter needs a lamp: `stillburn.lamp.one` (one) or `stillburn.lamp.three` (three), consumables whose prices are set in App Store Connect, not here. Only one lamp burns at a time.

**Where it is offered** (doc 07 §9.1, doc 10 §7-8): once she has been heard and has said "This is it", before the lot is cast. The doors say first that a new matter takes a new lamp; the restatement stays free; nothing is offered at the tying of a lamp, or between a reading and its lamp. The shop after a returned vow shows the packs too.

**What the server checks** (`src/iap.js`, `node:crypto` only): the JWS is ES256; its `x5c` chain runs from a leaf to an intermediate issued and signed by a root we trust; the intermediate carries Apple's WWDR marker (OID 1.2.840.113635.100.6.2.1) and the leaf the App Store receipt marker (1.2.840.113635.100.6.11.1); every certificate was valid at `signedDate`; the leaf key is P-256; the signature verifies. Then: our bundle ID, one of our two products, an accepted environment. A purchase counts for an account only if its `appAccountToken` is that account's, and each `transactionId` counts once.

**To turn it on:**
1. Get **Apple Root CA - G3**. Any Mac already has it, so nothing needs downloading: `security find-certificate -c "Apple Root CA - G3" -p /System/Library/Keychains/SystemRootCertificates.keychain > AppleRootCA-G3.pem`. (Or take `AppleRootCA-G3.cer` from Apple's certificate authority page, apple.com/certificateauthority.) Check it: `openssl x509 -in AppleRootCA-G3.pem -noout -fingerprint -sha256` must print `63:34:3A:BF:B8:9A:6A:03:EB:B5:7E:9B:3F:5F:A7:BE:7C:4F:5C:75:6F:30:17:B3:A8:C4:88:C3:65:3E:91:79`. Copy it to the server, outside the repository, and set `APPLE_ROOT_CA_PATH` to it. The server never fetches it.
2. Set `APPLE_BUNDLE_ID`.
3. In App Store Connect: create the two consumables, and set the App Store Server Notifications URL (Version 2) to `https://<host>/api/apple/notifications` for production and for the sandbox.
4. In the app: pass `appAccountToken` from `/api/me` to `product.purchase(options: [.appAccountToken(uuid)])`, send the verified transaction's `jwsRepresentation` to `/api/iap/verify`, and finish the transaction once the server has answered 200. At every launch, send whatever is still in `Transaction.unfinished` the same way, and listen to `Transaction.updates`: a purchase cut off by a crash or a lost connection, or approved later (Ask to Buy), is then counted once all the same.

Not done: answering `CONSUMPTION_REQUEST` (it needs an App Store Server API key); restoring is not needed for consumables.

## What is kept, and what is not

- **Kept:** invitations; accounts (an id, the invitation used, the mansion and guardian, the `appAccountToken`); sessions, as a SHA-256 hash of the token only; lamps (enumerated fields only, and how and when each one closed); tends; daily usage counts; funnel events (whitelisted fields only; that the help page was shown is counted without the account); her answers to the notice; purchases (Apple's transaction number, the product, the lamps, the environment, the dates, what a refund took back). Never her Apple Account or payment details: the server never receives them.
- **Never kept:** her words, the restated line, the model's output, the birth date, the other person's birthday, what she gives to the lamp at night, names. Logs carry the model name, status and time of each call, never the text.
- The birth date, the matter in her own words and the reading stay in the browser's `localStorage`.

## Security notes

- **The model is only reachable through `/api/restate` and `/api/reading`**, and only with a session. Each takes a fixed shape of input (door, shadow and her words, at most 800 characters) and builds the prompt itself, so the server cannot be used as a general model proxy.
- **Limits:** per person per day, per matter (3 restatements, 1 reading), a global cap on model calls a day, one request at a time per person, a 16 KB body limit (64 KB for the two App Store routes), and new sessions per IP per hour.
- **Purchases:** only what the App Store signed counts, down a chain to a root read from a file; the notifications route needs no session because it is signed, and refuses anything that is not.
- **Crisis words are checked before anything reaches the model** (`../web/js/safety.js`, shared with the page). The model's own `is_crisis` is checked too. Either one sends her to the help page.
- **Session cookie:** `HttpOnly`, `SameSite=Lax`, `Secure` when `COOKIE_SECURE=1`, 365 days. A `Bearer` header works too, for the iOS app later.
- **Headers:** a strict Content-Security-Policy (`script-src 'self'`, no inline scripts), `nosniff`, `no-referrer`, `frame-ancestors 'none'`.
- **Before anyone outside the team uses it:** serve it over HTTPS (and set `COOKIE_SECURE=1`), and move the model to a provider account meant for serving an app.

## Tests

```bash
npm test
```

The rules (mansions, the lot, the night it gives, the night to act, the current between two stars, the remedies, the later nights' questions and lines), the copy (complete, no Chinese characters), the crisis check, and the API (sessions, origin, limits, what is and is not stored), with a stand-in model. Also: the notice and its answers (`account.test.js`), erasing an account, and purchases (`iap.test.js`), against a stand-in App Store whose root, intermediate and leaf certificates the tests make themselves (`test/helpers/apple.js`). The help lines follow the country (`where.test.js`).

The eval and red-team set lives in `server/eval/` (see its README). `node server/eval/run.js` runs the part that needs no model, which `eval.test.js` also runs with the tests. `--model` asks the model, with a cap on calls.
