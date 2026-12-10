# Stillburn iOS (SwiftUI) rebuild: requirements map

- 2026-12-10. Read-only pass over `docs/review-2026-12-08/` (00 to 14a), `web/`, `server/` and `ios/`. The repository was not changed.
- Written in English for the Swift sub-sessions. The user reads Chinese: translate section 5 when it goes to the user.
- The repository is public. Nothing below names a host, address, key, AI vendor or deployment. Placeholders: `<API_BASE_URL>`, `<SITE>`, `[PROVIDER]`, `[PRICE_1]`, `[PRICE_3]`, `<BUNDLE_ID>`, `<TEAM_ID>`.
- "Doc 11 §9.4" means `docs/review-2026-12-08/11-*.md`, section 9.4. D-numbers are open decisions for the user (5.A). E-numbers are engineering defaults (5.B).

## Read first

### What the app copies from the web prototype

The flow, the words and the rules already exist in the web prototype the user is testing. The app is a native SwiftUI rebuild of it. It must not be a WebView around `web/` (guideline 4.2; doc 14 §6.1). On top of that come the things only an iPhone app has (sections 1 to 3).

- **Flow** (`web/js/main.js`):
  1. Account. The web needs an invite; the app cannot have one (2.2, D2).
  2. If a lamp is kept on the phone, go to that night (`lamp.js`).
  3. First run (doc 09 §1–2):
     - warm-up: arrive, breathe, take one object;
     - birth date on three wheels;
     - `POST /api/profile`, which sends only the mansion (0–26) and a guardian key;
     - invite the guardian: wipe the haze, open both eyes, the name, first words, press the seal.
  4. Each matter:
     - `/api/me` (wallet);
     - doors (a later matter is told "A new matter takes a new lamp.");
     - shadows;
     - consent, the first time and only while the model is on;
     - Tell (crisis and decline are checked on the phone);
     - the restatement: "This is it" / "Not quite";
     - the lamp gate (`paywall.js lampFor`);
     - plan ahead;
     - their star (between);
     - turn the sky and read;
     - the clearing (one of six acts);
     - the mark;
     - light the lamp.
  5. No lamp lit: the sanctuary ("Bring it what weighs on you"). A crisis at any step goes to the crisis screen.
  6. Nights 2–7 (doc 12 §7; `lamp.js`):
     - the opener;
     - one question with three answers, and the reply;
     - the act again at half the hold, if the matter pressed and the night is not a still one;
     - give the lamp one thing (90 characters; it stays on the phone);
     - tend (hold 1.4 s).
  7. Night 7. "It has": return the vow (hold 2.4 s), then the shop. "Not yet": the lamp is tied and nothing is owed (doc 10 §8).
  8. While the lamp burns, the mark can be reopened (doc 11 §9.5).
- **Source of truth.** Words and rules live in `web/js/rules.js`, `copy.js`, `safety.js` (`flagsCrisis`), `bounds.js` (`declineOf`, six declines) and `where.js`.
  - The server imports these files (`server/src/app.js:21-26`). It checks the enums the phone sends (block, grade, guardian, remedy, `shadowOf`) and runs crisis and decline checks on any text it receives.
  - The phone computes the chart, the lot, the grade, the block, the remedy, the loosening night and the nights by itself. Nothing on the server would catch a Swift port that drifts.
  - So a Node script (Node 22 is on this Mac) generates the Swift tables from the JS, and every rule function is tested against fixtures that Node writes. No line of copy is ever retyped. This is the same rule as for the bija syllables, which come only from `guardians.json`.
  - Parity watch points:
    - `lunarOf` reads ICU's Chinese calendar at noon in Asia/Shanghai. A leap month counts as the month it repeats, and the year is the related Gregorian year (`rules.js:70-92`).
    - `civilOf` turns the day at 04:00 local time (`rules.js:41`).
- **Server contract** (`server/README.md`, `server/src/app.js`):
  - `Authorization: Bearer` works as well as the cookie (doc 11 §3). The Origin check runs only when an Origin header is sent, so native requests pass.
  - Timing (doc 11 §5): "Listening" shows for at least 1.8 s; the sky turns for 6–8 s; after 16 s the prewritten lines are used.
  - Limits (doc 11 §3):
    - restate: 40 a day, and 3 per matter;
    - reading: 12 a day, and 1 per matter;
    - one request in flight;
    - 600 model calls a day across the site.
  - Past a limit the flow goes on with prewritten lines.

### Hard rules (unchanged)

- No Chinese characters anywhere in the UI, including accessibility labels, notifications and images.
- Never show the zodiac animal. The birth year only picks the guardian.
- The model is never called from the app. All model work goes through the authenticated server, and no provider key is in the binary.
- 18+ only.
- AI consent comes before her words are sent.
- Words given to the lamp at night never leave the phone.
- The birth date stays on the phone. Only the mansion number and the guardian go to the server.
- A second person's birthday (between) is used once on the phone and then dropped (privacy page).
- English renderings, never pinyin.
- Modern skin over traditional bones (doc 09 §9): light, line, stars and paper. No lot tubes, censers, shrines, yellow paper or brushes.
- Palette: lacquer, paper, cinnabar, raden. Ember appears only while something burns.

### Decided product rules (do not reopen)

- The reading gives definite answers, including timing (doc 07 §9.1). How the timing is worded is still open (D6).
- No daily reading. With no matter open, the app rests at the sanctuary.
- One lamp at a time (doc 07 §9.1; doc 12).
- Pay per lamp, never a subscription. One matter is one lamp: the reading, the remedy and seven nights. The first lamp is free.
- Returning the vow is a free closing ritual, and the shop appears only then. Answering "Not yet" on night 7 is a free closing with no shop.
- The stars and the lot give the verdict, never the guardian. The guardian presides, keeps company and protects (doc 12).
- The guardian is never used to sell lamps (doc 14 §6.3 #7).

## 1. Purchases

### 1.1 Products (decided)

| Product ID | Lamps | Display name | Description (14a §1) | Price |
| --- | --- | --- | --- | --- |
| `stillburn.lamp.one` | 1 | One lamp | One matter, kept for seven nights. | [PRICE_1] |
| `stillburn.lamp.three` | 3 | Three lamps | Your next three matters, seven nights each. | [PRICE_3] |

- **Consumables only.** No subscription, trial, intro offer or non-consumable (`server/src/iap.js` PRODUCTS; doc 11 §9.3).
- **Prices.**
  - Prices live only in App Store Connect; the code holds none (doc 11 §9.3). The app shows `Product.displayPrice`.
  - Doc 07 §9.1 suggests about $4.99–6.99 a lamp plus a three-pack, tested after launch. The final prices are the user's call (D13).
- **Submission.** Both products are created in ASC and submitted with 1.0. Each needs a review screenshot showing where it is bought, and a review note (doc 04 §2; doc 14 §8 #5; 14a §1).
- **In-app pack copy** comes from `copy.js VOW.packs`.
- **Expiry.** Unlit lamps never expire (guideline 3.1.1; doc 14 §6.1). Only a lit lamp left untended for 14 days lapses.

### 1.2 The ledger belongs to the server (decided, doc 11 §9.3)

- **Balance** = 1 free + bought − refunded + given − used (`server/src/store.js`).
  - A refund takes back only unlit lamps.
  - The balance never goes below zero.
  - A reversed refund gives the lamp back.
- **One lamp lit at a time.** A lit lamp left untended for 14 days lapses and stops blocking the next one.
- **The phone never counts lamps.** It shows `/api/me` `wallet` and reacts to:
  - 402 (no lamp) from `/api/reading` and `/api/lamp`;
  - 409 (a lamp is already lit) from `/api/lamp`.
- **`given` is the web preview's free lamp** (`PREVIEW_FREE_LAMPS`, `POST /api/lamp/gift`; off in production, doc 11 §6 #5).
  - The app never calls the gift route, never shows the preview "Light it" button, and ignores `wallet.gift`.
  - Any unlock outside in-app purchase breaks guideline 3.1.1.
- **Declined AI.** If she declines the AI for a matter, the reading is made on the phone and `/api/reading` is never called. The real gate is then `/api/lamp` (doc 11 §9.3).

### 1.3 Where a price may appear, and where it must not

May appear (decided):
- **The second-lamp paywall.**
  - It comes after she confirms the restatement ("This is it") and before the lot is cast.
  - It appears only when her balance is below 1 (doc 11 §9.4; `paywall.js lampFor`).
  - The doors have already told her "A new matter takes a new lamp."
- **The shop.**
  - It appears only right after a returned vow on night 7 (doc 07 §9.1; `lamp.js shop()`).
  - It shows the packs, "Bring something" and "Not now". It does not press.
- **A Lamps page in the menu.** Doc 14 §4.3 proposes it and 14a assumes it, but it conflicts with "the shop appears only then". Open (D4).

Must not appear:
- **On the first matter.** The first lamp is free, and the first run never shows a price (doc 07 §9.1).
- **At the doors**, before she has been heard (doc 11 §9.4).
- **Between the reading and its lamp** (doc 10 §7).
- **On a tied lamp**: night 7 "Not yet" (doc 10 §8), or "Set this lamp down" if that is built (doc 14 §4.3).
- **On the crisis or decline screens.** Help is never behind a paywall. The server checks crisis and decline before it answers 402 (doc 11 §9.3).
- **In a notification, a widget, or the guardian's words** (doc 14 §6.3 #7).
- **In App Store screenshots** (14a §2).

### 1.4 StoreKit 2 flow (doc 11 §6 #6; server/README, iOS step)

1. The buy buttons stay disabled until the app has `appAccountToken` from `/api/me`. It is a UUID, compared lowercased. A purchase made without it can never be credited.
2. Buy with `product.purchase(options: [.appAccountToken(uuid)])`.
3. On `.success(result)`, send `POST /api/iap/verify` with `{ "signedTransaction": result.jwsRepresentation }` (`app.js:236-252`). The server is the authority, so send it even if local verification failed.

   | Server answer | Meaning | App does |
   | --- | --- | --- |
   | 200 | Counted. A resend gives 200 with `added: false`. | `finish()`, then take the wallet from the response |
   | 409 `owned` | Already counted for another account | `finish()` |
   | 403 `account` | The token is not this account's, e.g. bought before an Erase | Keep it unfinished (E6) |
   | 400 `purchase` + reason | The server refused the transaction | Keep it unfinished so a server fix can still credit it; show a purchase-state line (D8) |
   | 503 `purchases off`, or no network | Purchases can't be counted now | Keep it unfinished; tell her the lamp will arrive; retry |

4. `.pending` (Ask to Buy, or bank approval): say the purchase is waiting. She can leave with "Not now"; the lamp arrives through `Transaction.updates`.
5. `.userCancelled`: back to the paywall, no message.
6. At every launch, and whenever the app returns to the foreground, resend everything in `Transaction.unfinished`. Listen to `Transaction.updates` for the app's whole lifetime.
7. No Restore button. Consumables cannot be restored, and the server README says restore isn't needed.
8. If `AppStore.canMakePayments` is false: no buy buttons, one line saying purchases are off on this phone, and "Not now".
9. A 402 is never treated as "offline". `web/js/reading.js:26` turns every error into null, so on the web a 402 falls back to the prewritten reading. The app must show the paywall instead.

### 1.5 States App Review will hit (guideline 2.1; doc 04 §2; doc 14 §6.1)

- **Products fail to load.** Never leave a dead end with only "Try again". Offer "Try again" and "Not now"; "Not now" goes to the sanctuary.
- **The reviewer buys in Sandbox.**
  - The server accepts Production and Sandbox by default (`APPLE_ENVIRONMENTS`).
  - It needs the real bundle ID and Apple's root certificate (D20).
- **One sitting must reach a purchase.** Either through the Lamps page, or through "Set this lamp down" followed by a second matter (D4; 14a §3).
- **The server and the model stay on during review.**

### 1.6 Refunds

- **Apple gives refunds.** Terms §07 links Apple's Report a Problem page.
  - The menu may link the same page.
  - No doc asks for an in-app refund sheet (`Transaction.beginRefundRequest`), so there is none in 1.0 (E15).
- **Server notifications.** The server takes REFUND and REFUND_REVERSED from App Store Server Notifications V2 (doc 11 §9.3). The notification URL needs a domain (D20).
- **CONSUMPTION_REQUEST** gets only a 200 today (doc 11 §8; doc 12 §13). Answering needs an App Store Server API key. Apple's consumption data also says whether the customer agreed to share it, which would mean one more consent in the app. Open (D18).
- **Erase everything loses bought, unlit lamps.** The erase screen says so (doc 11 §9.2; terms §07).

### 1.7 What the old subscription code and StoreKit file become

- **Delete:**
  - `Core/Membership.swift`, `Core/AppStoreSubscriptions.swift`, `Onboarding/OfferScreen.swift`;
  - `Tests/StillburnKitTests/MembershipTests.swift`;
  - the `SubscriptionStore` seam (it was there for RevenueCat, which is out: doc 13 §7 #8; doc 00);
  - Keeper's Restore button.
- **`ios/Stillburn/Stillburn.storekit`:**
  - Remove the subscription group (yearly at 49.99 with a 3-day trial; weekly at 6.99).
  - Add two Consumable products with the IDs above, with test prices only. These are not store prices.
  - Keep the en_US / USA storefront and the scheme's reference to the file.
- **Xcode's local StoreKit testing.** It signs transactions with a local certificate and environment "Xcode", which the server refuses. To test that way, a development server needs:
  - the local root in `APPLE_ROOT_CA_PATH` (it takes several comma-separated paths);
  - "Xcode" added to `APPLE_ENVIRONMENTS`.

  Otherwise test in Sandbox on a device.
- **`ios/README.md`.** Rewrite its subscription sections.

### 1.8 Testing purchases on this Mac (no Xcode)

- **Wrap StoreKit in a small protocol:** load products, buy, list unfinished transactions, stream updates, finish.
  - The real implementation wraps StoreKit 2. StoreKit 2 exists on macOS too, so it type-checks here.
  - A fake drives the tests.
- **End-to-end tests without Apple.** The server tests already mint App Store transactions with their own CA (`server/test/helpers/apple.js`).
  - Start the local server with `APPLE_ROOT_CA_PATH` pointing at that test root and a test `APPLE_BUNDLE_ID`.
  - Feed the fake those JWS strings.
  - This runs verify, the ledger, 402/409 and refunds end to end.

## 2. App Review and compliance (the app itself)

### 2.1 Guideline 4.3(b): doc 14 §4, item by item

- Doc 14 rates the 4.3(b) risk as high. 14a is written for a build in which §4.1–4.4 are done.
- Doc 14 §8 #2 asks the user to decide only four things: 4.2, 4.3 (the menu and set-down), 4.4 and the app name.
- None of the doc 14 copy changes are in `copy.js` yet.

| § | Change | Status | What the app does |
| --- | --- | --- | --- |
| 4.1 | The reading screen becomes "give it a name". The block name is the title ("The Hidden Hand on your work"), with the verdict under it. The lot shrinks to a small seal (hexagram and number) that opens to its name, grade and poem. The grade clause leaves the first screen. The remedy button is visible on the first screen | Not flagged for the user; not done | Build the new layout. The forecast lines to delete are copy (D8) |
| 4.2 | Timing, one of three:<br>A. as it is<br>B. "Keep the lamp seven nights. The seventh, an Ease night, is the night to set it down." (the doc's pick)<br>C. no night named in the review build | **Waits for the user** (D6) | Copy only: the screen shows whatever `copy.js` says |
| 4.3 | A menu at the top right of every screen with Lamps, About and Talk to someone tonight, plus a free "Set this lamp down" | Partly done in the web: Privacy & help has the AI switch, Erase everything, legal links and Talk to someone tonight. Lamps and set-down **wait for the user** (D4). About is required anyway (2.3, 2.5) | Show the menu on every screen after the first run. The web shows it only on some screens (`asking.js`, `lamp.js`) |
| 4.4 | Drop three astrology-report markers from the review build:<br>1. Western constellation names (14 of the 27 in `MANSION_STARS`)<br>2. choosing days (`KEPT_FOR`, `NIGHTS`, `TONIGHT`)<br>3. compatibility (`BETWEEN`) | **Waits for the user** (D7) | Anything cut is cut in the binary, never by a server flag. Hidden or dormant features break guideline 2.5.19 |
| 4.5 | Remove efficacy claims (§5 group B) | Not flagged; not done | Copy (D8) |
| 4.6 | Replace divination words:<br>"Your reading" → "What holds you"<br>"We'll cast your lot" → "We'll ask the lot"<br>"Cast from…" → "From the night, your star, and your words" | Not flagged; not done | Copy (D8) |
| 4.7 | AI notice and consent; a small "Report" beside each of the two AI lines; an About page saying the model does the listening and the restatement, and that the guardian's words are prewritten | Consent: done in the web. Report and About: not done | Report needs a design and a server route (D9) |
| 4.8 | 18+ checked to the day | Checked by year only (`web/js/opening.js:190`) | Day-precise gate and a stop screen (2.4) |
| 4.9 | Health and trauma cards: "A tired body" → "Running on empty", with no "My body" opener. The Startled Soul lines stop saying part of her has not come back | Not flagged; not done | Copy. If the shadow key changes too (not just the label), the server sees it (appendix #11) |
| 4.10 | Sky Vault's "I keep everything" contradicts the no-keeping promise. Religious review. Wording of the server prompt | Not flagged; not done. The review is a user action (D21) | Copy |
| §5 A–H | Line-by-line copy list | Not done | Copy (D8) |
| §6.3 #2 | A small line on the first screen of each night saying no person is on the other side | Wording **waits for the user** (doc 13 §4 #5; doc 12 §13) | Build the slot now (2.3) |
| §6.4 | Banned words in the app and in marketing | No check enforces them | Add them to the screen check (4.2) |

### 2.2 Guideline 5.1.1: no login wall, deletion in the app

- **No sign-in, no invite code, no email** (5.1.1(v); doc 07 §9.1 "an anonymous device ID, but no account"; 14a §3 "No sign-in").
  - The web's invite gate cannot ship.
  - `POST /api/session` requires an invite today, so the server must change (D2; appendix #1).
- **Account creation is silent, on first launch** (default).
  - If it fails, the warm-up and the guardian still run.
  - The account is created before the first step that needs the server: `/api/profile`, consent or restate.
- **Deletion** (doc 11 §9.2): menu → "Erase everything" (or "Delete everything", D11).
  - A second screen says:
    - what the server deletes and what the phone clears;
    - that a lit lamp goes out;
    - that bought, unlit lamps are lost;
    - that it cannot be undone.
  - "Keep it" is the prominent button.
  - The app sends `POST /api/account/delete {"confirm":"delete"}`. On a 429 `busy` (a model job is still running), it waits a moment and retries.
  - Then it wipes the phone and returns to first launch: the app's files, UserDefaults, any Keychain item, cookies, the URL cache, and pending and delivered notifications.
  - If the server can't be reached, nothing is erased, and the screen says so (the web's `KEEPING.forgetFailed` line). Wiping the key on the phone while the account stays on the server would orphan the account.
- **Privacy policy.** Linked in the menu and in ASC (5.1.1(i)).
- **Submitting account.** Submit from an organization developer account (5.1.1(ix); doc 14 §6.1, §8 #5).

### 2.3 AI notice, consent, disclosure, Report

**Consent** (doc 11 §9.1; `consent.js`; `copy.js AI_NOTICE`, version `ai-2026-12-09`):
- **When.** Before she writes her first matter: after the door and the shadow, before Tell. Only when `/api/me` says `ai.on`.
- **Asking again.** Compare `/api/me` `ai` with her `consent`, and ask again when the version or the provider changes. `/api/consent` answers 409 `version` to a stale version.
- **The provider's name** comes from `/api/me` `ai.provider` and is never hardcoded. When none is set, the placeholder shows, as on the web.
- **What it says:**
  - what the model writes: the restatement, the words in the naming that speak of her matter, and help choosing the remedy;
  - that everything else is written ahead of time;
  - that it is a model, not a person;
  - that Stillburn passes her words on and keeps nothing;
  - the minors line: "Stillburn is for adults. Companion chatbots may not be suitable for some minors."
  - Links: privacy, terms, and health data when health comes up (doc 13 §8 #1).
- **Two separate ticks.** "Agree" works only when both are ticked.
- **"Keep my words here" declines.** No model request is made at all; the restatement and the reading use prewritten lines.
- **Sending.** `POST /api/consent`. If it fails, her words stay on the phone and she is asked next time.
- **Changing it.** It can be switched off or reread in the menu at any time.

**Disclosure each time she writes:**
- "An AI model reads this, not a person." sits under the box at body brightness, never faint (NY GBL §1702; doc 11 §9.1).
- It must stay visible above the keyboard.

**Not built yet:**
- **A line at the start of each night** (doc 14 §6.3 #2; doc 13 §4 #5).
  - Suggested wording: "Your guardian's words were written ahead. Two lines come from an AI model. No one is on the other side."
  - The final wording is the user's (D8).
- **A 3-hour timer** (doc 12 §9): if one sitting runs 3 hours, show the disclosure again. The web has none.
- **About** (doc 12 §9; doc 14 §4.3, §4.7, §6.3 #3–4; doc 04 §4). No About copy exists in `copy.js` yet. It covers:
  - what Stillburn is;
  - which two lines the model writes, naming [PROVIDER];
  - that the guardian's words are prewritten;
  - the sources: Japanese birth-year protector Buddhas and the Sukuyo-kyo;
  - a summary of the crisis protocol;
  - that it is not for minors.
- **Report** beside the restatement and beside the model's sentence in the naming (guideline 1.2; doc 14 §4.7; doc 12 §13). What it sends is open (D9).

**`emotion`:** the reading response still carries this field (`server/src/oracle.js:178-190`). The app ignores it and never shows or stores it (doc 13 §7 #4).

### 2.4 18+ (doc 14 §4.8, §7)

- **The gate.** The birth-date wheels check the full date. Anyone under 18 today gets a stop screen saying Stillburn is for adults, and the date is not stored (doc 14 §7.3).
  - The web checks only the year (`opening.js:190`, `getFullYear() - 18`; doc 11 §8).
- **The terms** state 18 as the minimum age.
- **ASC age-rating questionnaire** (doc 14 §7.1). The answers come to about 9+; override the rating to 18+.
  - Horror/Fear and Mature/Suggestive themes: Infrequent.
  - Health or Wellness Topics: yes.
  - Unrestricted Web Access: none.
  - Age Assurance: "yes" only if the Declared Age Range API is used.
- **Stronger age checks: the lawyer decides; engineering follows (D10).** The laws in question:
  - the Declared Age Range API;
  - NY GBL Art 48 (from 2027-01-01): self-declaration does not count, and at least two methods are needed (doc 13 §7 #1);
  - Colorado HB 26-1263;
  - California SB 1119 and AB 1043 (an age signal requested at first launch, from 2027-01-01).

### 2.5 Crisis protocol and help lines

**Checks:**
- **On the phone, before anything is sent.** `safety.js flagsCrisis` runs on the matter, the "your way" box and the night's gift. The gift is checked only on the phone.
- **On the server.** The server runs its own check, and the model returns `is_crisis` (doc 08; doc 12).
- **On any hit** the ritual stops and the crisis screen shows (`copy.js CRISIS`). No model call is made and no paywall appears.
- **The crisis screen and the help lines work with no account and no network** (E12).
- **SB 243 §22603(d)** asks for an evidence-based way to measure suicidal ideation. Today the check is a word list plus the model. The server's eval set should follow a sourced method (doc 13 §7 #2). The phone's word list is the first layer of that check.

**Help lines on iOS** (doc 13 §8 #2; doc 04 §6 #6):
- **Country.** Use `await Storefront.current?.countryCode` (alpha-3) and map it: USA→US, GBR→GB, CAN→CA, AUS→AU, IRL→IE, NZL→NZ. If there is no storefront, use the phone's region.
- **The screen follows `web/js/help.js`:**
  - that country's lines, or the Find A Helpline directory (`CRISIS.lines.other`) for a country with none;
  - the emergency number (`CRISIS.emergency`);
  - always a link to the public page with every country's lines (`<SITE>/crisis.html`).
- **With no country at all,** doc 13 §8 says to give the US lines; the web gives the directory (E16).
- **Calls and texts** use the `tel:` and `sms:` URLs exactly as `copy.js` writes them.
- **Tests.** Reuse the web's country cases in `server/test/where.test.js` for the Swift mapping.
- **"Talk to someone tonight"** is always one tap away in the menu, not only after a crisis word (doc 14 §4.3; 14a shot 21).

**What the laws ask** (doc 14 §6.2–6.3):
- **Publishing the protocol.** CA SB 243, Georgia, Connecticut and Oregon want the crisis protocol published on the website. Washington wants it on the website and in the app, so its summary goes in About.
- **Counting.** Crisis-screen openings are counted without any link to an account (`app.js UNTIED`). The app sends the `crisis` event with `where` only.
  - Washington publishes the previous year's count.
  - California, Oregon, Colorado and Rhode Island want annual reports built from the same count.
- **Saying it is not a person.**
  - NY GBL Art 47: at the start of an interaction (no more than once a day is needed).
  - Washington, Rhode Island, Colorado and Connecticut: at the start, then every 3 hours.
  - This is why the app has the nightly line and the 3-hour timer (2.3).
- **NY Art 48** (from 2027-01-01) is the widest of these laws; the lawyer decides (D10).
- **Placeholders.** The public pages still have placeholders for who reviews the crisis list and how often (doc 13; D19).

### 2.6 What leaves the phone; health data; privacy manifest; App Privacy

**What goes where** (privacy page; doc 11 §4):

| Where | What | When |
| --- | --- | --- |
| Our server | The anonymous account and a hashed session key | Always |
| Our server | Mansion and guardian | Always |
| Our server | Consent records | Always |
| Our server | Matters: route and counts | Always |
| Our server | Lamps: sealed day, door, shadow, block, remedy, lot, grade, loosening night, status, tends | Always |
| Our server | Purchases | Always |
| Our server | Events from the whitelist (`app.js EVENTS`: enums and counts only) | Always |
| Our server | Crisis counts, not linked to any account | Always |
| [PROVIDER], through our server | The matter text, for the restatement and the reading | Only with consent. Stillburn keeps none of it |
| Nowhere: stays on the phone | The birth date, a second person's birthday, the night's gift, the mark image | Never sent |

- **Cleared from the phone when the lamp closes:** the matter and its reading. `lamp.js archive` keeps only the day and the outcome.
- **Kept on the phone** (privacy page §08) until she erases them or deletes the app: the birth date, the star and the guardian. Storage defaults: E3.

**Health data:**
- Shadow keys such as "A tired body" and "A fear" are stored on the server and may count as health inferences (doc 14 §4.9).
- The Washington MHMDA page exists (`web/health-data.html`; doc 13 §7 #5). Link it in the menu next to Privacy.

**`PrivacyInfo.xcprivacy`.** A proposal for the lawyer to confirm (D17; doc 04 §5–6; doc 13 §7 #8):
- **No tracking.** `NSPrivacyTracking` is false, there are no tracking domains and no ATT. No third-party SDK: no RevenueCat, no TikTok SDK, no analytics SDK.
- **Collected data types** (all linked to her account, none used for tracking):

  | Data type | What it is here | Purposes |
  | --- | --- | --- |
  | User ID | The anonymous account | App Functionality |
  | Purchase History | Lamps bought | App Functionality |
  | Product Interaction | Events from the whitelist | Analytics, App Functionality |
  | Other Data | Mansion, guardian, lamp enums, consent | App Functionality |

- **Other User Content** (the matter text sent to [PROVIDER]). Apple counts data as collected when it is kept longer than the request needs, so the answer depends on the provider's retention (D14). Declare it unless zero retention is signed.
- **Health or Sensitive Info:** for the lawyer.
- **Accessed APIs.** UserDefaults (reason CA92.1). Add file timestamps (C617.1) or others only if the code uses them.

**App Privacy answers in ASC** must match the manifest and the privacy page. Voice, reminders, RevenueCat or TikTok would each change them (doc 13 §7 #8).

**Permissions.** None at launch.
- **Photos, add-only** (`NSPhotoLibraryAddUsageDescription`), if the mark can be saved. The share sheet's "Save Image" needs it.
- **Notifications**, only if reminders are adopted (D23). Ask when she picks an hour.
- **Microphone and speech**, only if voice is adopted (D24). The old strings say "Nothing is sent anywhere", which becomes false once her words go to the AI (doc 04 §5).

**Doc 09 §6:**
- no location, contacts, photo reading or health data;
- never read text she deleted: send only what she submits.

### 2.7 Export compliance, Info.plist, entitlements, network

- **Export compliance.** Set `ITSAppUsesNonExemptEncryption` to NO: the app uses only the system's HTTPS (doc 04 §5). The old project lacks this key (doc 01 §3).
- **HTTPS only, to `<API_BASE_URL>`.**
  - The privacy page says everything between phone and server is encrypted.
  - Server HTTPS is not done yet (doc 13 §4 #9; doc 11 §6 #2).
  - Allow local networking in Debug builds only.
- **Entitlements.** Consumables and local notifications need none. App Attest would add one (D2).
- **Project settings:**
  - the real bundle ID and team (D15);
  - version 1.0;
  - the display name (D16);
  - portrait, dark, iPhone only (D26).
- **No debug clock or time travel in the submitted build** (guideline 2.5.19; doc 14 §6.1). The web's `?fast` becomes a Debug-only switch (E8).

### 2.8 Other guideline points the build must meet (doc 14 §6.1)

| Guideline | What the build must do |
| --- | --- |
| 4.2 | Native SwiftUI, more than a repackaged website. After a relaunch the app must not be just one lamp and one line; the menu, About, and Lamps or the set-down fix this |
| 1.2 | A filter (the phone's checks and the server's), Report on the AI lines, and a public contact (a support page and a contact in the app) |
| 1.1.5 | The Sanskrit names, seed syllables and the eye-opening step get a religious review (D21) |
| 1.1.6 | "For entertainment" in the app does not help. The New York fortune-telling sentence goes only in the terms, as the lawyer words it |
| 1.4.1 | Health questions are declined ("This one belongs to a doctor"). The category is not Health & Fitness |
| 2.3.1(a), 2.3.7, 2.5.19 | Store text and screenshots match the build. No hidden or dormant features, and nothing switched on from the server after review |
| 3.1.1 | In-app purchase is the only unlock. Bought lamps never expire. The review note says the lot is computed, not drawn at random, so it is not a loot box |
| 4.7 | The model's two lines are ours to police: output checks, `is_crisis`, and a prewritten fallback (server side) |
| 5.1.2(i) | Consent comes before any data goes to a third-party AI (2.3) |

### 2.9 What 14a needs from the build

- **Listing.** Name and subtitle (D16). Category: Lifestyle. 1.0 is US only (14a; D12).
- **Screenshots.** Eight at 6.9 inches (1320 × 2868), each a real screen of the submitted build:
  1. Burn, mid-hold;
  2. "Is this the matter?";
  3. the naming (after 4.1);
  4. the eyes opening;
  5. night 3 of 7;
  6. night 7, "Not yet";
  7. turning the sky, with no Western constellation names;
  8. the mark.
  - Keep out of every screenshot:
    - "Your reading";
    - grades;
    - "When it gives";
    - constellation names;
    - "Go on Monday / Not on Friday";
    - "Between your stars";
    - prices.
  - iPad screenshots are needed only if the build runs on iPad.
  - `StillburnSnapshots` (ImageRenderer) can render these screens at 440 × 956 pt @3x for checking on this Mac. The final shots come from the built app.
- **Review Notes** (14a §3). Each of the following must be true in the build, or its sentence comes out of the notes:
  - the menu at the top right;
  - Lamps;
  - Set this lamp down;
  - "Delete everything";
  - consent with two ticks;
  - Report links;
  - the nightly no-person line;
  - crisis handling;
  - 18+ by birth date;
  - no hidden features.
- **IAP review screenshots.** Each product needs one taken where it is bought, with the price showing.
- **Demo video** (14a §4, 24 shots).
  - It needs real nights 1, 2, 7 and 8 on a device, so start at least 8 days before submission.
  - TestFlight needs a Mac with Xcode (doc 14 §8 #8; D1).
- **URLs.** A support URL with a real contact, and a privacy policy URL. The contact goes only into ASC, never into the repository.

## 3. Platform features: what the docs decide

### Reminder notification

- **Status:** no doc decides it. Open (D23).
- **Docs and code:**
  - The old app had `EveningReminder`: off by default, permission asked when she picks an hour, alert only (no sound), 30 nights laid out, titled "Tonight: <kind>".
  - Docs 00, 02, 05 and 06 (older routes) wanted to ask after the first vow.
  - Doc 11 §8: the web has no reminder, and the second-night return without one is the baseline to measure.
  - Doc 13 §7 #8: a reminder changes the privacy page and the labels.
  - The user says whether people come back is a GTM matter.
- **If built:**
  - local notifications only;
  - asked at the end of night 1;
  - silent;
  - generic text: never her words, the block, or the guardian asking for anything;
  - only for the nights of a lit lamp;
  - removed on close, set-down and erase.

### Haptics

- **Status:** no doc decides it.
- **Docs and code:**
  - The old `Theme.swift` has `enum Haptics`: a soft impact on tap, a success on the seal.
  - Doc 01: never checked on a device.
  - Nothing in docs 07–14. The web has none.
- **Default (D26):**
  - light ticks while a hold fills;
  - one success at the seal, at the end of a burn, at a tend and at the vow;
  - follows the system setting.

### Sound

- **Status:** no doc decides it.
- **Docs and code:** nothing in any doc. Neither the web nor the old app has sound, and there are no audio assets.
- **Default:** none.

### Widgets, lock screen, Live Activities

- **Status:** no doc decides them.
- **Docs and code:** doc 07 §4 (an old idea) had the guardian's charm as a lock screen, or shared. Nothing later.
- **Default:** none. A lock screen can show her matter to other people.

### Sharing the mark

- **Status:**
  - The mark: decided, as the web does it.
  - The guardian card: no (D25).
- **Docs and code:**
  - `web/js/mark.js` makes a wordless PNG, 1080 px wide, sent through the share sheet or downloaded.
  - The mark can be reopened while the lamp burns (doc 11 §9.5).
  - Privacy page: the image goes wherever she chooses, and we never receive it.
  - The guardian card (doc 09 step 6) is not built (doc 11 §8).
  - Doc 04 §4: no playful stickers or share templates of the guardians.
- **For 1.0:**
  - `ShareLink` with the rendered image, labelled "Keep the mark";
  - the add-only Photos permission string.

### Keyboard

- **Status:**
  - Typing: yes.
  - Voice: open (D24).
- **Docs and code:**
  - Doc 08 step 3: she types, or holds the seal and speaks. The web only types.
  - Length limits:
    - Tell: 600 characters, with a minimum of the starter words plus 2;
    - "your way": 240;
    - the gift: 90.
  - Esc closes the reopened mark (doc 11 §9.5).
- **For 1.0:**
  - the system keyboard;
  - the AI line stays visible above it;
  - a hardware Esc closes sheets and the mark.

### Offline

- **Status:**
  - Nights offline: yes.
  - The paid gate when offline: open (D5).
- **Docs and code:**
  - On the web, a lamp the server missed is kept on the phone.
  - The reading falls back to prewritten lines after 16 s.
  - When `/api/me` fails, the paywall lets her go on (`paywall.js:26`).
  - Tend and close are fire-and-forget.
  - Doc 12: no model at night.
- **For 1.0:**
  - The nights work fully offline. Tends, closes and events are queued and retried.
  - `/api/lamp` accepts a sealed day only within 2 days of the server's date (`app.js:376`), so a queued lamp must reach the server soon or it is refused.

### Accessibility

- **Status:**
  - VoiceOver and Reduce Motion: carried over.
  - Dynamic Type: open (D26).
- **Docs and code:**
  - The old app has a VoiceOver action for each hold and handles Reduce Motion. It has no Dynamic Type, and meta text is 9.5 pt (doc 01 §3 #6).
  - Doc 04: legal links at least 11 pt and 85% opacity.
  - Doc 11 §9.1: the AI line at body brightness.
  - On the web, holds work only with a pointer.
- **For 1.0:**
  - An accessibility action (VoiceOver, Switch Control, Voice Control) for every hold: breath, wipe, eyes, seal, burn, untie, call back, send-off, tend, vow.
  - Reduce Motion slows the motion as the web does.
  - Dynamic Type at least in the menu, About, legal and crisis screens.

### Localisation

- **Status:** English only, decided.
- **Docs and code:**
  - English only; English renderings, never pinyin; no Chinese characters.
  - The old app was English with a British date format (doc 01 §3 #7).
  - 14a: US only for 1.0.
  - Help lines exist for six countries.
- **For 1.0:**
  - en-US;
  - dates through `copy.js dayLabel`, as the web writes them, not locale formats;
  - Devanagari through the bundled font.

### Devices and orientation

- **Status:** not restated in the later docs. Default (D26).
- **Docs and code:**
  - The old project: portrait, dark, iPhone only.
  - Doc 04 §2: reviewers may run the app on iPad in compatibility mode.
  - 14a: iPad screenshots are needed if the app runs on iPad.
- **Default:**
  - iPhone only, portrait, dark;
  - check the layout in iPad compatibility mode.

### Review prompt

- **Status:** no doc decides it.
- **Docs and code:** none in the old app (doc 01 §3 #5).
- **Default (D26):** none in 1.0.

### Voice input

- **Status:** open (D24).
- **Docs and code:**
  - Doc 08 step 3 describes it.
  - Doc 11 §8: not built.
  - The old `SpeechListener` worked on the device.
- **Default:** no. Keyboard dictation already exists.

## 4. The old ios/ app: what goes, what stays

### 4.1 Goes, or is rewritten

- **The book shell.** `Book/` (`BookCover`, `BookPage`, `PageCurlBook`), the book-opening animation and `Resources/Book/*` (doc 01 §4; doc 02: three unlabelled pages).
- **The daily product.** No daily reading (doc 07 §9.1), so these go:
  - `Compass/CompassScreen.swift`, the daily sky page;
  - `Core/Readings.swift`, the daily lines such as "nineteen mansions on from yours" (doc 02);
  - `Core/Evenings.swift` and `EveningReminder.swift`, 30 daily evenings.

  Reminders come back only if D23 says so, rewritten for lamp nights.
- **Subscriptions.**
  - `Core/Membership.swift`, `Core/AppStoreSubscriptions.swift`, `Onboarding/OfferScreen.swift`, `MembershipTests.swift`;
  - the subscription group in the StoreKit file;
  - Restore (1.7).
- **`Onboarding/OnboardingFlow.swift`.** Its flow was birth date → a three-way question → dust and card → the paywall. It is replaced by the warm-up and the invite (doc 09 §1–2). Per doc 09 §8, the paywall no longer follows the opening.
- **`Keeper/`** (`KeeperScreen`, `KeeperSheets`): the colophon page, the hidden reminder switch, and the Restore button that did nothing (doc 01; doc 02). Replaced by the menu sheet (`keeping.js`).
- **Shrine imagery.** It conflicts with the modern skin (doc 09 §9):
  - `Sanctuary/ShrineArt.swift`, `ShrineCard.swift`, `Smoke.swift`;
  - `Resources/Sanctuary/censer.png`.
- **The old core, rewritten around the web flow:**
  - `Core/AppStore.swift` (417 lines: state, vow, `lastSpoken`, `SafetyCheck`);
  - `Shell/AppShell.swift`;
  - `Sanctuary/SanctuaryScreen.swift` (668 lines).

  `SafetyCheck` had gaps (doc 01 §2). It is replaced by a port of `safety.js` with parity tests.
- **`Ward/WardScreen.swift`** as a screen (the daily talisman). Its burn gesture survives (4.2).
- **`Sanctuary/SpeechListener.swift`** and the microphone and speech strings, unless voice is adopted (D24).
- **Project placeholders.** The bundle ID, version 0.1.0 and the missing team; add the missing export-compliance key.
- **Stale documents.** `ios/README.md`, `AGENTS.md` and `docs/v1-core-framework.md` describe the book and the subscriptions. Rewrite them, keeping the rules listed at the end of 4.2.

### 4.2 Stays, with changes

- **Resources, at the same paths:**
  - `guardians.json` (canonical; `data/guardians.json` links to it);
  - `Plates/*.jpg` (8 guardians at 896 × 1200; eye positions in `copy.js GUARDIANS.eyes`);
  - `Fonts/*` with their OFL licences.

  `server/src/config.js IOS_RESOURCES` serves `/assets/plates/` and `/assets/fonts/` to the web from `ios/StillburnKit/Sources/StillburnKit/Resources`. Moving or renaming these files breaks the web the user is testing, unless the server changes with them.
- **Gestures doc 09 §8 names for reuse:**
  - `Sanctuary/DustField.swift`: wipe the haze.
  - The Ward burn: re-skinned as the web's line of paper that burns from the bottom up into embers.
  - The press-and-hold seal: the web draws it in `glyphs.js`, with the bija syllable.

  `Resources/Sanctuary/seal.png`, `Ward/ward-paper.png` and `Compass/*.png` stay only if they fit the modern skin (doc 09 §9).
- **`Sanctuary/GuardianPlate.swift`**, with the two eyes added.
- **`Core/Guardian.swift`**, with its fields matched to `copy.js GUARDIANS`: name, deva, bija, iast, own, stand, eyes.
- **`Compass/SkyChart.swift`.** A starting point for turning the sky, redrawn from `rules.js` (doc 09 §9; 14a shot 7):
  - the ring of 27 mansions;
  - her star;
  - tonight's mansion at the top;
  - six lines rising.
- **`Core/Mansions.swift` and `Almanac.swift`**, only if they pass the Node fixtures. Otherwise port `rules.js`. The old 04:00 day bug (doc 01 §2) becomes a test.
- **`Design/Theme.swift`:**
  - The palette from `AGENTS.md`:
    - Urushi #0B0C0E to #111215;
    - Xuan #F3EFE6 / #EBE5D8;
    - ink #18191C;
    - cinnabar #C8372D / #B32821;
    - raden #C9E7E2 / #DDD1EB / #EAE6DD;
    - ember #D96B27 fading to ash #2A2A2E.
  - The fonts: Cormorant Garamond, Noto Serif Devanagari, Inter, JetBrains Mono.
  - `Haptics`, if D26 keeps haptics.
- **`Design/Ornaments.swift`, `AppIconArt.swift` and `make-icon.sh`**, if the icon fits the modern skin.
- **Accessibility patterns.** An `accessibilityAction` for each hold, and Reduce Motion handling.
- **The package layout:**
  - `StillburnKit` holds all the code and still compiles for macOS 14.
  - The app target is a thin shell.
  - `StillburnSnapshots` renders screens to PNG.
  - `test.sh` runs swift-testing with the Command Line Tools flags.
- **`check-screens.py`:**
  - Keep the Han check, the zodiac animal names and the faint-text rule.
  - Drop the book-specific rules (doc 01 §4).
  - Add the doc 14 §6.4 banned words, plus the Western constellation names if D7 cuts them.
- **New content in old files.** `PrivacyInfo.xcprivacy` (2.6) and the scheme's StoreKit configuration (1.7).
- **Rules from `AGENTS.md` that still hold:**
  - no Chinese characters;
  - bija only from `guardians.json`;
  - no streaks. The seven points under the lamp are the lamp's nights, not a streak (doc 09 §9).

## 5. Open decisions

### 5.A Needs the user

"Default" is what the sub-sessions build against until the user answers.

#### Blocks building or running parts of the app

**D1. A Mac with Xcode.**
- Refs: doc 14 §8 #8; doc 00.
- This Mac has only the Command Line Tools: no iOS SDK, no simulator, no TestFlight upload. Code under `#if os(iOS)` is never compiled here.
- Options:
  - (a) install Xcode on this Mac;
  - (b) use another Mac;
  - (c) Xcode Cloud, which needs the ASC app record (D15).
- Default: build and test `StillburnKit` for macOS, render screens with `StillburnSnapshots`, and keep the iOS-only code thin (E9).

**D2. How the app gets an account without an invite.**
- Refs: doc 07 §9.1; doc 11 §3; 14a §3.
- Today `POST /api/session` needs an invite. Every reinstall would be a new account with a new free lamp. Each IP may open 20 new sessions an hour.
- Options:
  - (a) app sessions need no invite; rate limits only;
  - (b) require App Attest: an entitlement plus server verification (doc 05 had this);
  - (c) (b) plus a DeviceCheck bit marking "free lamp used" on the device.
- Default: (a) during development. Decide before TestFlight.

**D3. Where the session key lives.**
- Refs:
  - the privacy page: the key is "kept on your phone", and deleting the app removes what is on the phone;
  - terms §06–07;
  - doc 13 §4 #4;
  - 14a §5 Q6.
- Options:
  - (a) A file in the app's container, excluded from backups. This matches the pages. A reinstall loses unlit lamps.
  - (b) The Keychain, this device only. The key survives a reinstall, which stops free-lamp farming on one phone, but the pages must change.
  - (c) Later, Sign in with Apple, to carry lamps to a new phone.
- Default: (a).

**D4. The menu, a Lamps page, and "Set this lamp down".**
- Refs: doc 14 §4.3, §8 #2; 14a §1 (the IAP review screenshot), §3 and shot 21; doc 07 §9.1 (the shop appears only after a returned vow).
- Options:
  - (a) As doc 14 proposes: a Lamps page that sells one or three lamps at any time, plus a free set-down.
  - (b) A Lamps page that shows the balance and explains lamps but sells nothing, plus the free set-down. The reviewer reaches the paywall by setting the first lamp down and bringing a second matter (to confirm with Apple: 14a §5 Q5).
  - (c) Neither. This risks guideline 2.1: the reviewer can't reach a purchase in one sitting.
- Also to decide: the menu's name, "Privacy & help" or a neutral mark.
- The set-down needs a server change: closing a lamp requires night 7 or later today.
- Default: (b), which keeps the decided shop rule. Build the menu in any case.

**D5. The paid gate when the server can't be reached.**
- Refs: `web/js/paywall.js:26`; doc 11 §9.3.
- Options:
  - (a) As the web: she goes on and the lamp is kept on the phone, which gives away a free lamp.
  - (b) The first lamp may start offline; later lamps need the server.
  - (c) Every lamp needs the server.
- Default: (b).

#### Blocks submission

**D6. The timing sentence.**
- Ref: doc 14 §4.2.
- Options:
  - (A) as it is;
  - (B) the lamp's schedule (the doc's pick);
  - (C) no night named in the review build.
- C conflicts with the decided rule "definite answers, including timing" (doc 07 §9.1). B keeps a definite night.
- Copy only.

**D7. What the review build leaves out.**
- Refs: doc 14 §4.4; doc 12 §11, which decided to build both the nights and between.
- Options:
  - (1) Western constellation names: replace with star names or positions in the sky.
  - (2) The nights (choosing days): on; on with only "which night to act"; or off.
  - (3) Between (compatibility): on; on without "good" and "uphill"; or off.
- Whatever is off is off in the binary (2.5.19) and comes back only through a new review.
- Default: build both, behind compile-time switches.

**D8. Copy.**
- Refs: doc 14 §4.1, §4.5–4.10, §5 A–H and §6.3 #2.
- Apply doc 14's changes in `copy.js`. This also changes the web the user is testing.
- Write the copy that does not exist yet:
  - About;
  - Report;
  - the nightly not-a-person line;
  - Lamps and set-down, if D4 adds them;
  - the under-18 stop screen;
  - purchase states: pending, unavailable, failed, purchases off, waiting for the lamp;
  - reminders, if D23 adds them.
- Options: doc 14's lines as written, or the user's edits.
- Default: the Swift copy is generated from `copy.js`; missing lines show as marked placeholders.

**D9. What Report sends.**
- Refs: doc 14 §4.7; doc 12 §13; guideline 1.2.
- Options:
  - (a) The reported line and a reason, sent to a new server route and kept for a set time. The privacy page then says Stillburn keeps reported lines.
  - (b) Only which line it was and the lamp's enums, with no text.
  - (c) An email draft she sends herself.
- Default: (a), with the sheet saying what is sent.

**D10. Age assurance.**
- Refs: doc 14 §7.1, §7.3, §8 #3; doc 11 §8; doc 13 §7 #1.
- The day-precise gate gets built whatever the answer.
- The open question: use the Declared Age Range API or not. This bears on NY Art 48, Colorado HB 26-1263, and CA SB 1119 and AB 1043, all from 2027-01-01. The lawyer decides.
- Default: no API in 1.0, and the questionnaire answers "Age Assurance: No".

**D11. "Erase everything" or "Delete everything".**
- Refs: doc 11 §9.2 (one name across the pages and iOS); doc 14 §4.3 and 14a use the other name.
- Default: "Erase everything", with 14a following it.

**D12. Territories for 1.0.**
- Refs: 14a (US only); doc 04 §5 (US, or US/UK/CA/AU).
- Help lines ship for six countries either way.
- Default: US only.

**D13. Prices.**
- Refs: doc 07 §9.1; doc 11 §9.6 #2; 14a [PRICE_1] and [PRICE_3].
- Set in ASC only.

**D14. The AI provider, its data processing agreement, and zero retention.**
- Refs: doc 11 §6 #1 and #3, §9.6 #1; doc 14 §8 #6.
- The app shows whatever `/api/me` names.
- This decides the "Other User Content" answer (2.6).

**D15. Bundle ID, team, organization account (D-U-N-S), ASC app record, minimum iOS.**
- Refs: doc 11 §9.6 #3; doc 14 §6.1, §8 #5.
- The old project targets iOS 17.
- Default: iOS 17, with newer APIs behind availability checks.

**D16. App name.**
- Ref: 14a §1. The options:
  - "Stillburn: A Ritual to Let Go" (recommended);
  - "Stillburn: Seven-Night Lamp";
  - "Stillburn: Name It, Burn It";
  - "Stillburn".
- The home-screen name stays "Stillburn".

**D17. The App Privacy answers and the manifest proposed in 2.6.**
- For the lawyer, especially Other User Content and Health (doc 14 §4.9; MHMDA).

**D18. CONSUMPTION_REQUEST.**
- Refs: doc 11 §8; doc 12 §13.
- Options: answer it (this needs an App Store Server API key and her consent to share consumption data), or not.
- Default: not in 1.0.

**D19. Legal placeholders and retention.**
- Ref: doc 13 §3 lists the placeholders:
  - company, address, contact email, effective date;
  - the AI provider's region and retention;
  - hosting region, log retention, backup retention;
  - transfer mechanism, UK/EU representative;
  - how an account is identified;
  - governing law;
  - who reviews the crisis list, and how often.
- Doc 13 §7 #6–7 adds a deletion period for inactive accounts and how long transactions are kept.
- The app links to these pages.

**D20. Server operations for TestFlight purchases.**
- Refs: doc 11 §6, §9.6 #4–5; doc 13 §4 #9.
- What is needed:
  - HTTPS for `<API_BASE_URL>`;
  - Apple's root certificate (`APPLE_ROOT_CA_PATH`);
  - the real `APPLE_BUNDLE_ID`;
  - a domain for the notification URL;
  - the preview gift switched off.

**D21. People and appointments** (doc 14 §8):
- the App Review consultation (#1);
- a US lawyer (#3), on:
  - companion-chatbot laws;
  - NY Art 48;
  - therapy laws;
  - age laws;
  - MHMDA;
  - the NY fortune-telling law;
  - consumables tied to anonymous accounts;
  - efficacy claims;
- religious reviewers (#4);
- the support page (#7);
- the demo video (#8);
- a trademark search (#9).

#### Product choices with a default (each can wait; the default ships if there is no answer)

**D22. "Not now" at the paywall loses her words.**
- Ref: doc 11 §8.
- Options:
  - (a) as the web;
  - (b) keep the confirmed matter on the phone until she lights a lamp, brings another matter, or erases. The privacy page's "on your phone" row would change.
- Default: (a).

**D23. Reminder.** See section 3.
- Default: none in 1.0.
- Option: opt-in at the end of night 1; local, silent and generic; only while a lamp is lit.

**D24. Voice input.**
- Refs: doc 08 step 3; doc 11 §8; doc 04 §5; doc 13 §7 #8.
- Default: no.
- If yes: on-device recognition only, new permission strings, and changes to the privacy page and the App Privacy labels.

**D25. The guardian card.**
- Refs: doc 09 step 6; doc 11 §8; doc 04 §4.
- Default: the mark only.

**D26. Platform polish.** No doc decides these. Defaults:
- haptics: light;
- sound: none;
- widgets: none;
- Dynamic Type: everywhere except the ritual art;
- review prompt: none;
- devices: iPhone only, portrait, dark.

**D27. Changing the birth date.**
- No doc covers it. The web offers only Erase everything.
- Options: re-enter it from the menu while no lamp is lit (the guardian may change), or Erase only.
- Default: Erase only.

**D28. An account code in the menu, for data requests.**
- Refs: doc 11 §9.6 #6; the privacy page placeholder.
- Default: show a short code.

### 5.B Defaults the sub-sessions take unless the user objects

- **E1. Parity by generation.**
  - A Node script writes Swift tables (or JSON resources) from `copy.js`, `rules.js`, `safety.js`, `bounds.js` and `where.js`, plus fixture files.
  - Swift tests compare every rule function with the fixtures.
  - A test fails when the generated files are stale.
- **E2. Session.**
  - Take the token from `Set-Cookie` on `POST /api/session`, or from the response body once the server changes, and send it as `Authorization: Bearer`.
  - Use an ephemeral `URLSession` with no cookie store and no URL cache, so the restatement and the reading never land in the Caches folder.
- **E3. Storage.**
  - One file in Application Support, with complete file protection, excluded from backups.
  - Nothing sensitive in UserDefaults.
  - No `@SceneStorage` or `@AppStorage` for her words.
  - The night's gift is never written to disk.
  - Mark her words `.privacySensitive()` and blur the screen in the app switcher.
- **E4. Logging.** Never log her text, the birth date or the token. Mark `OSLog` values private.
- **E5. `<API_BASE_URL>`.**
  - It comes from an untracked build setting, because the repository is public.
  - Debug builds point at the local server.
- **E6. A queued transaction answered with 403 `account`** (bought under an erased account).
  - Keep it unfinished.
  - Ask for a server change: credit the current account when no live account holds that token (appendix #6).
- **E7. Days.**
  - `civilOf` with the 04:00 turn, as the web does.
  - Refresh when the app becomes active, and at 04:00.
  - Respect the server's windows: restate within 1 day, lamp within 2 days.
- **E8. Time travel** exists only in Debug and is compiled out of Release (2.5.19).
- **E9. iOS-only APIs sit behind protocols with macOS stand-ins.**
  - `swift build` on this Mac then type-checks nearly everything.
  - StoreKit 2, UserNotifications and SwiftUI `sensoryFeedback` exist on macOS too.
- **E10. Events.**
  - Keep the same whitelist.
  - New iOS events (purchase result, report, reminder) need the server's `EVENTS` extended.
  - `crisis` stays unlinked to any account.
- **E11. Links open in Safari, not in an in-app browser** (doc 14 §7.1: Unrestricted Web Access is "none"). This covers:
  - privacy, terms and health data;
  - the crisis page and the help directory;
  - Apple's refund page.
- **E12. The menu is on every screen after the first run** (doc 14 §4.3). The crisis screen and help lines work with no account and no network.
- **E13. `emotion`** in reading responses is ignored (doc 13 §7 #4).
- **E14. Third-party keyboards are allowed.**
  - Blocking them would apply to the whole app.
  - The promise is that Stillburn never sends the night's gift, and it doesn't.
- **E15. No in-app refund sheet in 1.0.** Link to Apple's page instead (terms §07).
- **E16. No country at all.** Show the US lines, as doc 13 §8 says (1.0 is US only), plus the public page with every country's lines.

## Appendix: server changes the app implies

1. `POST /api/session` without an invite for the app (D2), with App Attest if that is chosen. Optionally return the token in the body.
2. The per-IP limit of 20 new sessions an hour, against carrier NAT. Watch it, and raise it for app sessions if needed.
3. A Report route and its retention (D9).
4. "Set this lamp down": allow a close before night 7 (D4).
5. New event names in `EVENTS` (E10).
6. Credit a transaction whose token no longer belongs to any account (E6).
7. App Attest verification (D2, options b or c).
8. Answers to CONSUMPTION_REQUEST (D18).
9. Production settings (doc 11 §6, §9.6; doc 13 §4 #9):
   - HTTPS;
   - `APPLE_BUNDLE_ID`;
   - `APPLE_ROOT_CA_PATH`;
   - the notification URL;
   - `PREVIEW_FREE_LAMPS` off;
   - `LLM_PROVIDER_NAME`.
10. Drop `emotion` from the reading schema, and reword the prompts that call the app fortune-telling (`oracle.js`; doc 13 §7 #4; doc 14 §4.10).
11. A renamed shadow key for "Running on empty", if 4.9 renames the key and not just the label.
12. For Xcode StoreKit testing, on a development server only: the local test root and the "Xcode" environment.
