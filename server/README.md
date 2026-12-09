# Stillburn server

The server behind the web prototype (`../web/`). It does three things:

1. **Lets people in** by invitation, and gives each one an anonymous account.
2. **Talks to the model** for them, so the model's key never reaches a browser.
3. **Keeps the lamps**: which nights were tended, how each one ended, and a few counts for the funnel.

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
npm run report                                    # people per step, lamps lit, tends per night, how lamps ended
```

## Endpoints

All JSON. Every `POST` must come from the page's own origin.

| Route | Needs a session | What it does |
| :--- | :--- | :--- |
| `GET /api/health` | no | `{ ok, model }` |
| `POST /api/session` | no | `{ invite }` → creates an anonymous account and sets the session cookie |
| `GET /api/me` | yes | The account, its lamps, and whether a model is configured |
| `POST /api/logout` | yes | Ends the session |
| `POST /api/profile` | yes | `{ mansion, guardian }`: only what was derived from the birth date, never the date |
| `POST /api/restate` | yes | Her words → one line for her to confirm, or one follow-up question with three answers |
| `POST /api/reading` | yes | The model's two slots of the reading (`focus`, `line`) and its pick of the remedy |
| `POST /api/lamp` | yes | Lights a lamp: door, shadow, block, remedy, lot, grade, the night it gives. No words |
| `POST /api/lamp/tend` | yes | Tends it once a night; says which night it is and whether one was missed |
| `POST /api/lamp/close` | yes | `{ id, outcome, day }`: closes a lamp after its seventh night, `returned` (on a later night) or `tied`. Once only |
| `POST /api/event` | yes | One funnel event, from a fixed list, with fixed property names |

Everything else is the web page (`../web/`), plus the guardian plates and fonts read straight from the iOS package's resources.

## What is kept, and what is not

- **Kept:** invitations; accounts (an id, the invitation used, the mansion and guardian); sessions, as a SHA-256 hash of the token only; lamps (enumerated fields only, and how and when each one closed); tends; daily usage counts; funnel events (whitelisted fields only).
- **Never kept:** her words, the restated line, the model's output, the birth date, the other person's birthday, what she gives to the lamp at night, names. Logs carry the model name, status and time of each call, never the text.
- The birth date, the matter in her own words and the reading stay in the browser's `localStorage`.

## Security notes

- **The model is only reachable through `/api/restate` and `/api/reading`**, and only with a session. Each takes a fixed shape of input (door, shadow and her words, at most 800 characters) and builds the prompt itself, so the server cannot be used as a general model proxy.
- **Limits:** per person per day, per matter (3 restatements, 1 reading), a global cap on model calls a day, one request at a time per person, a 16 KB body limit, and new sessions per IP per hour.
- **Crisis words are checked before anything reaches the model** (`../web/js/safety.js`, shared with the page). The model's own `is_crisis` is checked too. Either one sends her to the help page.
- **Session cookie:** `HttpOnly`, `SameSite=Lax`, `Secure` when `COOKIE_SECURE=1`, 365 days. A `Bearer` header works too, for the iOS app later.
- **Headers:** a strict Content-Security-Policy (`script-src 'self'`, no inline scripts), `nosniff`, `no-referrer`, `frame-ancestors 'none'`.
- **Before anyone outside the team uses it:** serve it over HTTPS (and set `COOKIE_SECURE=1`), and move the model to a provider account meant for serving an app.

## Tests

```bash
npm test
```

The rules (mansions, the lot, the night it gives, the night to act, the current between two stars, the remedies, the later nights' questions and lines), the copy (complete, no Chinese characters), the crisis check, and the API (sessions, origin, limits, what is and is not stored), with a stand-in model.
