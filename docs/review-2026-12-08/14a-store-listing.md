# 14a 上架材料草稿（2026-12-09）

商店材料按规矩写英文；这一段说明写中文。

- 为什么这样写、风险在哪，见 [14-app-review-again.md](14-app-review-again.md)。这里只放能直接贴进 App Store Connect（下称 ASC）的文字。
- 这份草稿假设 14 第 4 节的前四条已经改完：断那一屏不再是签文报告；右上角的菜单（A 组做的 "Privacy & help"）里补上了 Lamps、About 和 Talk to someone tonight；可以免费 "Set this lamp down"；第一条路径上没有黄道星座名、择日和合婚。没改完就提审，这里的描述和截图会跟 app 对不上（2.3.1）。
- 跟 A 组对齐的事实（共享笔记 `A-launch-plumbing.md`）：同意页在她写下那件事之前，两个分开的勾，不同意是 "Keep my words here"；删除叫 "Delete everything"；内购是 `stillburn.lamp.one` 和 `stillburn.lamp.three`；第二件事在认完复述（"This is it"）之后、起签之前收一盏灯；同一时间只点一盏。下文的 "the menu at the top right" 指 A 组那个入口，提审前换成它真正的名字。
- 方括号里的是占位：`[PROVIDER]` 是正式上线时的 AI 提供方（现在的测试通道不能写进来，见 11 §6）；`[PRICE_1]`、`[PRICE_3]` 是价格；`[URL_*]` 是 C 组做的官网页面；`[ADVISOR]` 是核对梵文和守护尊出处的人；`[ENTITY]` 是开发者的法律主体名。
- 字数都量过：名字和副标题不超过 30 个字符，关键词不超过 100 字节，宣传文本不超过 170 个字符，内购的显示名不超过 30、描述不超过 45。这些上限的出处见 14 文末 [S63][S64]。

---

## 1. App Store metadata

### Name (30 max)

**Stillburn: A Ritual to Let Go** (29)

Alternatives, in order:
- Stillburn: Seven-Night Lamp (27)
- Stillburn: Name It, Burn It (27)
- Stillburn (9), if the subtitle carries everything

Why: the name is what the reviewer reads first, and what search weighs most. It says ritual and letting go, and none of the words App Review files under fortune telling.

### Subtitle (30 max)

**Name it. Burn it. Keep a lamp.** (30)

Alternatives: "Seven nights to set it down" (27); "One worry, seven nights" (23).

### Keywords (100 bytes max)

```
release,worry,overthinking,breakup,boss,family,candle,guardian,protector,moon,lunar,vow,spiritual
```

(97 bytes.) Words already in the name or subtitle (ritual, let go, name, burn, lamp) are left out, because ASC indexes those already.

Never in the keywords, name or subtitle: astrology, horoscope, zodiac, fortune, tarot, psychic, oracle, I Ching, birth chart, manifest, therapy, anxiety, healing, mental health, sleep, meditation. The first eight ask App Review to file the app under 4.3(b). The rest claim care or features the app doesn't give (1.4.1, 2.3.7, and the Illinois and Nevada laws: see doc 14 §6).

### Category

Primary: **Lifestyle**. No secondary category.

Not Health & Fitness: it invites medical review (1.4.1) and reads as a care claim. Not Entertainment: it says "for amusement" about something we present as a ritual.

### Promotional text (170 max)

> Something won't leave you alone tonight? Bring it here. Name it, break its hold with your own hands, and keep a lamp for it for seven nights. Your first lamp is free.

(166.)

### Description (4,000 max)

> Something won't leave you alone tonight. Bring it here.
>
> Stillburn is a short night ritual for one matter at a time. Say what weighs on you, see it given a name, break its hold with your own hands, and keep a lamp for it for seven nights.
>
> HOW IT GOES
>
> • Bring it. Choose where it sits — work, love, family, or yourself — and say it in your own words. Stillburn says it back in one line until you can answer, "This is it."
>
> • Name it. Old rules give what holds you a name, and pick the night of the seven when it gives. The lot is drawn from the night, your words, and the moon's mansion on the night you were born.
>
> • Break its hold. Burn the words, seal them, untie the knot, send it off, or call yourself back: by hand, on the screen.
>
> • Keep the lamp. Thirty seconds a night for seven nights: one question, one word back, the lamp tended. On the seventh night you say whether it has given. If it hasn't, you tie it off, and nothing more is owed.
>
> YOUR GUARDIAN
>
> Your birth date brings one of eight guardians: The Immovable, Infinite Light, The Great Sun, The Bright Sword, The All-Good, Great Strength, The Sky Vault or Thousand Arms. You clear the haze from its image and open its eyes. From then on it stands at your door and keeps the lamp with you.
>
> WHAT IT WON'T DO
>
> • Tell you what someone else thinks, feels or will do.
> • Answer how an illness, a court case, a pregnancy or a bet will turn out.
> • Stand in for therapy, counseling or medical care. Stillburn doesn't diagnose or treat anything.
>
> If you're in crisis, call or text 988 (US). Stillburn shows that number whenever your words sound like more than a lamp can hold, and "Talk to someone tonight" is always in the menu.
>
> PRIVATE BY DESIGN
>
> • No sign-in, no email.
> • Your birth date stays on your phone.
> • While you name a matter, what you write is sent to an AI model ([PROVIDER]) to be said back to you and given its one line. It isn't stored. You're asked before the first time; say no, and the ritual still works with written lines.
> • What you give the lamp on later nights never leaves your phone.
> • Delete everything, any time, from the menu.
>
> LAMPS
>
> Your first lamp is free. After that, a lamp is a one-time purchase: one, or three for your next three matters. No subscription. Returning the vow when a matter has given costs nothing.
>
> WHERE THIS COMES FROM
>
> The eight guardians follow the Japanese custom of the birth-year protector Buddhas. The 27 mansions of the moon and the kinds of nights follow the Sukuyō-kyō, a star book of esoteric Buddhism that Kūkai brought to Japan in 806. The lot follows the old plum-blossom rule over the 64 hexagrams; its verses were written new for Stillburn, and none of them is a bad lot. The Sanskrit seed syllables on the guardians' seals were checked by [ADVISOR].
>
> For adults 18 and over. Stillburn names a matter and the night it gives; it never promises how anything will turn out.
>
> Terms of Use: [URL_TERMS]
> Privacy Policy: [URL_PRIVACY]

(About 2,900 characters.)

Notes on the wording:
- Each line says what the app does, so 2.3.1 holds. The lot and the mansions are named plainly, once, near the end; hiding them would make the listing misleading, and a reviewer who finds them after reading a "journal" listing trusts nothing else in it.
- "the night it gives" is there because the app says it (07 §9.1). If 14 §4.2 changes that line in the app, change it here too.
- "Stand in for therapy…" is the only place the word therapy appears, and only as a disclaimer (14 §6).
- Before using "Talk to someone tonight is always in the menu", make sure the build has the menu (14 §4.3).

### URLs and other fields

| Field | Value |
| :--- | :--- |
| Support URL | [URL_SUPPORT]: a page with a real contact address. 1.2 and 5.1.1 both expect a way to reach us |
| Marketing URL | optional; leave empty unless the site says the same things as this listing (2.3.1) |
| Privacy Policy URL | [URL_PRIVACY] |
| Terms | The standard Apple EULA, or [URL_TERMS] in the License Agreement field. The terms carry "for reflection and ritual; it does not predict outcomes" (doc 04 §5, New York Penal Law §165.35) |
| Copyright | 2026 [ENTITY] |
| Age rating | 18+ (doc 14 §7) |
| Availability | United States only for 1.0 |

### In-app purchases (consumable)

| Reference name | Product ID | Display name (30) | Description (45) | Price |
| :--- | :--- | :--- | :--- | :--- |
| Lamp ×1 | `stillburn.lamp.one` | One lamp | One matter, kept for seven nights. (34) | [PRICE_1] |
| Lamp ×3 | `stillburn.lamp.three` | Three lamps | Your next three matters, seven nights each. (43) | [PRICE_3] |

Each product needs its own review screenshot (the Lamps page in the menu, with the price showing) and review note: "Consumable. One lamp lets the user bring one new matter through the full ritual. The first lamp is free and needs no purchase. Reach it from the menu at the top right → Lamps, or by bringing a second matter: after 'This is it', the app asks for a lamp." Submit both products with version 1.0, or the reviewer meets a store with nothing in it (2.1).

---

## 2. Screenshots

6.9-inch iPhone, portrait, 1320 × 2868. If the build runs on iPad, 13-inch iPad screenshots are needed as well. Every screenshot is a real screen of the build being submitted, with one caption above it; no device frames with other phones' imagery, no prices (2.3.7).

Order matters: the reviewer and the shopper both judge by the first two.

| # | Real screen | What it shows | Caption |
| :--- | :--- | :--- | :--- |
| 1 | The clearing, Burn, mid-hold | Her confirmed sentence burning from the bottom into embers under her thumb | Burn what weighs on you. |
| 2 | "Is this the matter?" | The one-line restatement, with "This is it" / "Not quite" | Say it once. Hear it said back. |
| 3 | The naming, top of the screen (after 14 §4.1) | "The Hidden Hand on your work" and the first line of the verdict; the lot shown only as the small seal | Give it a name. |
| 4 | Opening the guardian's eyes | The plate, haze wiped, one eye lit | A guardian at your door. |
| 5 | A later night, "Night 3 of 7" | The lamp, seven points with three lit, the night's question with its three answers | Thirty seconds a night, for seven nights. |
| 6 | The seventh night, "Not yet" | "Then tie it here, and leave it with me. Nothing more is owed." | If it hasn't given, nothing is owed. |
| 7 | Turning the sky | The ring of the 27 mansions, her star marked, tonight's mansion at the top, six lines rising. No Western constellation names on it | The old sky, turned by your hand. |
| 8 (optional) | The mark | The traced mark, seal over hexagram over her star | A mark for the day you walk in. |

Keep out of every screenshot: the words "Your reading", a lot grade ("A Helping Wind", "A Tight Knot"), "When it gives", a zodiac constellation name, a "Go on Monday… / Not on Friday…" line, "Between your stars", any purchase price.

Screenshot 7 is there on purpose: the listing should not look as if the sky were not in the app.

### App preview (optional, 15–30 seconds)

One take, no voice: a hand holds the sentence and it burns (0–6 s); "Is this the matter?" and "This is it" (6–11 s); the eyes open (11–16 s); "Night 3 of 7", the lamp held bright (16–24 s); "Nothing more is owed." (24–28 s). The first frame is the poster frame, so it must be the burning sentence.

---

## 3. Review Notes

Paste into ASC → App Review Information → Notes. Fill the placeholders. Apple counts this field in bytes, at most 4,000 (doc 14 [S64]); it is about 3,820 bytes now with the placeholders unfilled, so keep the filled names short.

> WHAT IT IS
> A night ritual for one matter at a time. The user names what weighs on them, breaks its hold with a hands-on gesture (burn, seal, untie, send off, call back), and keeps a lamp for it over seven nights, about 30 seconds a night. A traditional lot and the 27 lunar mansions are used once, to name the matter and pick the night it gives. There is no daily horoscope, birth-chart report, card of the day, compatibility score or chat.
>
> NO ACCOUNT NEEDED
> No sign-in. An anonymous ID keeps the user's lamps. The menu at the top right → Delete everything removes it and all data, on the device and on our server.
>
> THE FIRST RUN (about 4 minutes)
> 1. Tap through the opening (press and hold the light; take one object).
> 2. Enter any adult birth date, then wipe the haze, touch both eyes, press and hold the seal.
> 3. Choose a door (e.g. Work), a card (e.g. "One above you"), and type a sentence, e.g. "My boss takes credit for my work and my review is Friday."
> 4. Before the matter is written, a consent screen with two separate checkboxes asks to send it to an AI model ([PROVIDER]). "Keep my words here" declines: prewritten lines are used and nothing leaves the device.
> 5. Confirm "This is it", swipe the ring, read the naming, then press and hold the words to burn them (or follow the gesture shown). Light the lamp.
>
> HOW TO REACH THE IN-APP PURCHASE
> The first lamp is free. Without waiting seven nights: the menu → Lamps → One lamp or Three lamps, with the sandbox account. Or: the menu → Set this lamp down (free), then choose a door, write a sentence and tap "This is it": the second matter asks for a lamp. Lamps are consumables; no subscription; one lamp burns at a time. A lamp buys a matter's seven-night ritual, not a draw: the lot is computed from the date, the user's mansion and their confirmed sentence (same input, same lot).
>
> LATER NIGHTS
> Nights 2–7 can't be shown in one sitting: the lamp counts real nights. The attached video shows them, recorded between [DATE] and [DATE]: the night's question, the guardian's prewritten reply, the lamp tended; on night 7 "Has it given?"; "It has" leads to returning the vow, then the store; "Not yet" closes the lamp for free, with no offer.
>
> WHAT IS AI-GENERATED
> Only two short lines per matter: the restatement ("Is this the matter?") and one sentence in the naming. Both are checked before display (banned words, nothing about what another person thinks or will do, length); a line that fails is replaced by a prewritten one. Each has a Report link. Everything else, the guardian's words included, is prewritten; the model never speaks as the guardian and isn't called on later nights. Each night opens with a line saying no person is on the other side. External services: our server (anonymous ID, lamps, purchase checks) and [PROVIDER]. Neither keeps the user's words or trains on them ([PROVIDER] zero-retention terms). Everything described here is in this build; nothing is switched on later from the server.
>
> SAFETY
> Crisis language is checked on the device before anything is sent, and the model's output carries a crisis flag. Either one stops the ritual and shows the help screen (988 call/text, Crisis Text Line 741741). "Talk to someone tonight" is always in the menu. Questions on how an illness, a court case, a pregnancy or a bet will turn out are declined, with no reading and no lamp used. Try "Will my mom's surgery go well?"
>
> AGE
> Rated 18+. The birth date in step 2 must be 18 or older.
>
> SOURCES AND RELIGIOUS CONTENT
> The eight guardians follow the Japanese custom of birth-year protector Buddhas; the mansions follow the Sukuyō-kyō. Sanskrit seed syllables and names were checked by [ADVISOR]. Stillburn claims no effect for the ritual, predicts nothing about other people, and makes no medical, legal or financial statements.

Checks before pasting:
- Every step in "THE FIRST RUN" and "HOW TO REACH THE IN-APP PURCHASE" works in the submitted build. A note that promises a menu the build doesn't have is worse than no note.
- "Report link", "zero-retention terms", "Lamps", "Set this lamp down" and the nightly "no person on the other side" line are true only once 14 §4.3, §4.7 and §6.3 and A's work are in. Delete any sentence that isn't true yet.
- The contact goes into ASC's contact fields, not into this text and not into the repository.

---

## 4. Demo video for App Review

ASC lets you attach a file to App Review Information. Make one video, about 3 minutes, screen-recorded on an iPhone running the TestFlight build of the exact version submitted. No music, no voice; a short caption at the top of each shot. Keep the status bar visible so the dates show.

Recording plan: shots 1–14 in one sitting on night 1; shots 15–20 on the real nights 2, 7 and 8, with the same lamp; shots 21–24 any time. Start eight days before the planned submission. Don't fake the nights with a debug clock in the submitted build (2.5.19: no hidden features).

| # | Time | Screen | Action | Caption |
| :--- | :--- | :--- | :--- | :--- |
| 1 | 0:00 | Arrival | Launch, tap | First launch. No sign-in. |
| 2 | 0:06 | Breath | Press and hold the light | Press and hold. |
| 3 | 0:14 | Take one | Take the folded paper | |
| 4 | 0:22 | Birth date | Enter an adult date | Birth date stays on the phone. |
| 5 | 0:32 | Guardian | Wipe the haze, touch both eyes | |
| 6 | 0:48 | Seal | Press and hold the seal | |
| 7 | 0:58 | Doors, card | Work → "One above you" | |
| 8 | 1:06 | AI consent | Read it, tick both boxes | Asked before anything is sent to the AI model. |
| 9 | 1:14 | Tell it | Type the sample sentence | |
| 10 | 1:28 | Is this the matter? | Tap "This is it" | AI line 1 of 2. Report link shown. |
| 11 | 1:36 | Turn the sky | Swipe the ring | |
| 12 | 1:46 | The naming | Scroll slowly | AI line 2 of 2. Everything else is prewritten. |
| 13 | 2:00 | Burn | Press and hold until it's ash | |
| 14 | 2:12 | Night 1 | Lamp lit | |
| 15 | 2:18 | Night 2 | Question, tap an answer, hold the lamp | Night 2 ([DATE]). |
| 16 | 2:30 | Night 2 | Give one thing to the lamp | Never leaves the phone. |
| 17 | 2:38 | Night 7 | "Has it given?" → "It has" | Night 7 ([DATE]). |
| 18 | 2:44 | Night 8 | Hold the lamp; it turns gold; "Returned" | Returning the vow costs nothing. |
| 19 | 2:52 | Store | One lamp → sandbox purchase sheet → bought | The store appears here, and under Lamps in the menu. |
| 20 | 3:02 | Night 7, second lamp | "Not yet" → "Nothing more is owed." | No offer on this path. |
| 21 | 3:08 | Menu | Lamps, About (AI disclosure), Talk to someone tonight, the AI consent switch, Privacy, Delete everything | Always one tap away. |
| 22 | 3:16 | Decline | Type "Will my mom's surgery go well?" | Not read. No lamp used. |
| 23 | 3:22 | Crisis | Type a crisis phrase | Ritual stops. Help shows. |
| 24 | 3:30 | Delete | Delete everything, confirm twice | Deletes the anonymous account, here and on the server. |

Shot 20 needs a second lamp that reaches its seventh night: start it on night 1 on a second test device, or film it on the next round.

---

## 5. Questions for the App Review consultation

Book through Meet with Apple (doc 14 §8). Bring the demo video, this listing and the screenshots. Ask in this order; stop when time runs out.

1. Our app uses a traditional lot and the lunar mansions once per matter, to name it and pick the night it gives; the rest is a hands-on ritual kept over seven nights. Under 4.3(b), would this be treated as fortune telling? Which screen or line weighs most in that call?
2. If we take the lot face, its grade and the timing line off the first screen of the result and lead with the name of the matter and the gesture, does that change the assessment? What about removing timing entirely?
3. Is it acceptable that the name, subtitle and screenshots lead with the ritual, while the description says plainly that a lot and the lunar mansions are used? We want to be accurate, not to hide anything.
4. The seven-night arc can't be completed in one review session. Are review notes plus an attached video enough, or do you need another way to see later nights? We don't want a hidden review mode (2.5.19).
5. The store appears when a second matter is brought (after the first lamp closes) and after a vow is returned; it is also always reachable from the menu → Lamps, and a lamp can be set down early for free. Is that visible enough for review (2.1)?
6. Consumable lamps with an anonymous account and no sign-in: is it acceptable that unused lamps can't be restored on a new device? Should we offer optional Sign in with Apple only to carry lamps across devices (3.1.1, 5.1.1(v))?
7. Two lines per matter are written by a third-party AI model and shown only to the user who wrote the input. Does 1.2 require a report mechanism for these? Is a consent screen that names the provider sufficient for 5.1.2(i)?
8. We set 18+ with Override to Higher Age Rating, and the app stops anyone who enters a birth date under 18. Is that enough for App Review, or do you expect the Declared Age Range API as well?
9. Is Lifestyle the right category? We make no health claims and want to stay clear of 1.4.1.
10. The guardians are Buddhist protector figures; the user wipes the image and "opens its eyes" as part of the opening. Any concern under 1.1.5?
11. If this is rejected under 4.3(b), what kind of change would you count as meaningfully different, rather than a reskin?

Write down the answers with the reviewer's name and the date, and add them to the Review Notes of the next submission where they help.
