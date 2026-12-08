# Stillburn for iOS

SwiftUI, iOS 17+, fully on-device. Scope and decisions: [`../docs/v1-core-framework.md`](../docs/v1-core-framework.md).

## Layout

```
ios/
  Stillburn.xcodeproj      the app project
  Stillburn/               the app target: one file that shows StillburnRoot, the asset catalog,
                           the privacy manifest (PrivacyInfo.xcprivacy), and Stillburn.storekit (the two
                           subscriptions, for testing purchases locally; the shared scheme points at it)
  StillburnKit/            a Swift package holding everything else
    Sources/StillburnKit/
      Core/                Mansions (the 27 lunar mansions and the day's reckoning), Readings (copy), Almanac (dates,
                           the year that picks the Guardian), Guardian (data), AppStore (state), SafetyCheck,
                           Membership (whether the pages are open; plans) over a SubscriptionStore:
                           AppStoreSubscriptions (StoreKit 2) in the app, SampleSubscriptions in tests
      Design/              palette, typography, shared small views
      Shell/               root view (closed book -> open book), the three leaves
      Book/                cover, opening, page surface and folio, page-curl turning, Sign in with Apple
      Keeper/              the last leaf, the book's colophon: whose it is, their sign, close it, erase it
      Onboarding/          birth -> one question -> reveal; then the offer (OfferScreen)
      Compass/             the star chart (SkyChart), the sign and the day's reading
      Ward/                the sheet of paper: write on it, hold it, it burns. Opened over the Compass, not a page
      Sanctuary/           shrine card, dust, smoke, speech, the screen itself
      Resources/           guardians.json (canonical; ../../data/guardians.json is a symlink to it),
                           Plates/ (the eight Guardian images), Compass/ (the chart's two rubbings), Ward/ (the paper),
                           Fonts/ (brand fonts and their licenses)
    Sources/StillburnSnapshots/   renders the main states to PNG without a simulator, at two sizes:
                                  a current phone and the smallest one iOS 17 runs on (iPhone SE)
    Tests/StillburnKitTests/
  check-screens.py         the mechanical half of ../docs/design/screen-checker.md
  test.sh                  runs check-screens.py, then the unit tests
  make-icon.sh             renders the app icon into Stillburn/Assets.xcassets
```

All logic and UI live in the package so they build and test on macOS with only the Command Line Tools. The app target stays a thin shell.

## Commands

```bash
./test.sh
```

```bash
cd StillburnKit && swift run StillburnSnapshots ./snapshots
```

To run the app: open `Stillburn.xcodeproj` in Xcode and run the `Stillburn` scheme on a simulator. Needs Xcode 26 or later.

## Status

| Piece | State |
| :--- | :--- |
| Core (almanac, guardians, store, safety check) | Built, unit-tested |
| Compass | Rebuilt 8 Dec 2026 on the Sukuyō mansions (see "The sky" below). The star chart: the turning star disc, and round it the 27 mansions, each drawn in code with its own stars and its Sanskrit mark, the reader's own at the top under a cinnabar mark, a pearl on the rim where the moon is and an arc running to it. Under it, two faces chosen by the key: "Your sign" (name, where it is in the Western sky, a portrait) and "Tonight" (one of eleven day names and two sentences). "Your sign" opens first only on the first visit (`sb.metSign`). At the foot, "Burn what weighs on you" opens the Ward. No zodiac animal is shown or named anywhere. **All mansion, portrait and day copy in `Core/Mansions.swift` and `Core/Readings.swift` is placeholder** |
| Sanctuary | Built: card front and back, dust, vow making and keeping (picked, typed or spoken), seal with hold progress, smoke, replace-vow, grounding view with helplines that can be pressed, VoiceOver actions for every gesture |
| Onboarding (birth, question, reveal) | Built |
| Offer screen | Wired 8 Dec 2026 to StoreKit 2: the store's own prices, the trial only for an Apple Account that may still have it, purchase, Restore, Terms (Apple's standard EULA), Privacy (an in-app sheet). A hard paywall: the reveal and the mirror are free, then nothing opens without a subscription or trial, and a lapsed subscription brings the offer back. RevenueCat is not in yet |
| The Ward | No longer a page: a full-screen cover opened from the Compass and closed back to it ("Close", "Done" once a paper is burned). One sheet of paper under the Guardian's stamp, asking one question that follows from the day's reading, with one line under it for the next touch ("Touch the paper to write. Nothing is saved.", "Hold the paper to burn it", "Keep holding", "Hold again until it is gone"). Touch the paper to write on it (up to 80 characters, keyboard only); hold it and it burns from the bottom up; lifting the finger pauses the burn and it never goes back; a tap on a part-burned sheet makes the ember glow. Burned through: "It is set down." and "Another paper". The eleven questions in `Core/Readings.swift` are placeholder copy |
| Keeper | Rebuilt 8 Dec 2026 as the book's colophon: the sign's stars in a medallion, "This book is kept by", the name, the sign's one-line essence, rows for Born (touch to correct the date in a sheet), Sign, Guardian and Reminder (touch to choose the hour or turn it off), "Talk to someone tonight" (the grounding view with 988 and 741741), "Where this comes from" (the origin of the Guardians and the stars, what the book keeps, Restore purchases through StoreKit 2, the version), "Close the book", "Erase everything" (confirmed first). There is no Terms page yet |
| Settings | No separate sheet: the last page holds them (see Keeper) |
| Evening reminder | Built 8 Dec 2026 (`Core/Evenings.swift` plans it, `Core/EveningReminder.swift` hands it to the system). Off until the keeper picks an hour on the last page; permission is asked only on Done. One banner a night, no sound: "Tonight: Bloom" and where the moon is. Not on a night already kept. Thirty nights are laid out at a time, again each time the book opens or comes forward, tonight is kept, or the birth date or hour changes; a closed book has none. Opening one turns to the Compass |
| App icon | Drawn in code (`Design/AppIconArt.swift`: a gilt ring over the star disc, the cinnabar mark, the pearl). `./make-icon.sh` renders it and writes an opaque 1024 px PNG into the asset catalog |

**Verified on the iOS Simulator** (Xcode 26.6, iPhone 17 Pro, iOS 26.5), by hand:

- First run: birth date, the one question, wiping the dust, turning the card, the offer.
- First night: wipe, write a vow in the sheet (keyboard up, Return finishes), leave for another screen and come back with the draft and the clean card intact, a short press ("Keep holding a little longer"), a hold abandoned by sliding off, a full hold that seals, stamp and smoke.
- Second night (last ritual backdated, see below): dust back, wipe, add a few words, hold to keep, the words under the vow and on the card back.
- Words on the safety list open the grounding view full-screen; "Return" comes back to a dark screen.
- Letting a vow go from the card back.
- **After the 8 Dec 2026 rebuild** (three leaves, Sukuyō chart, Ward as a cover, new last page), with the keeper's saved vow left untouched: the Compass on both faces with no movement of the layout between them, the pearl and its arc running to the day's mansion; "Burn what weighs on you" opening the paper; writing (Mac keyboard, Return finishes), a hold that burns part of the sheet, a second hold to the end, "It is set down.", "Done" back to the Compass; turning to the Sanctuary and to the last page with the turn buttons; the birth sheet opened and cancelled. Not done on the simulator: the first-visit "Your sign" opening (the flag was already set), correcting the birth date ("Done" would change saved data), the on-screen keyboard over the sheet, the closed cover with the new chart (signing out was not done), and the eleven day kinds (headless renders, one each).

- **The last page's settings** (8 Dec 2026): the Reminder sheet opened and cancelled, "Talk to someone tonight" opening the grounding view and "Return", "Where this comes from" scrolled to the end and closed, the icon on the home screen. Not done on the simulator, because each needs the keeper's own answer: choosing a reminder (the system's permission prompt), a reminder arriving and opening the Compass, and "Restore purchases" (the App Store sign-in). The plan of reminders is unit-tested (`ReminderTests`).

**Not verified**, because it needs a person or a device: speech recognition (the in-app explanation was seen, the system prompts were not answered), haptics, VoiceOver in use, dialling from the grounding view. The small-phone layouts were checked as headless renders only.

## The book

The whole app is one book (decided 7 Dec 2026, replacing the bottom index bar).

- **Closed**: the book lies askew on the desk with the star chart tooled in gold on its cover (the keeper's own mansion at the head once it is known), one line of copy and Sign in with Apple. Nothing else is reachable.
- **Opening**: on sign-in, and on every launch while signed in, the book rises to fill the screen and the front board swings open (about two seconds; a cross-fade under Reduce Motion).
- **Open**: one page at a time, spine at the left edge. Pages turn with the system page curl (`UIPageViewController`, two-sided so the leaf's reverse is dark paper). The curl's gestures live on a 24 pt strip at each edge, so drags in the middle of the page still belong to the page (wiping dust, holding the paper). A gilt ring with an arrow in each lower corner turns the leaf; pages carry no name or number, and no page has a link that turns it. There are three leaves: Compass, Sanctuary, Keeper.
- **Account**: Sign in with Apple, first name only. The store keeps the opaque identifier and name in `UserDefaults`; nothing is sent anywhere and there is no server. "Close the book" signs out and keeps the book's contents for the same person; a different person signing in starts blank; "Erase everything" removes it all.

Verified on the iPhone 17 Pro simulator: closed book, opening, turning by edge drag, by folio mark (both directions) and by the link on I, the Keeper page, closing the book (before the 8 Dec 2026 rebuild; see the note under Status for what was re-run after it). 29 unit tests.

Not verified / open:
- **Real Sign in with Apple.** The simulator has no Apple Account, so the system sheet could not complete; a `DEBUG` simulator build falls back to a stand-in keeper (`local-simulator`) so the book can be opened there. Device builds need a development team with the Sign in with Apple capability (`Stillburn/Stillburn.entitlements` is in place).
- **Account deletion** only erases the device. Revoking the Apple token needs a server call; App Review expects deletion to be complete (guideline 5.1.1(v)), and may also question a sign-in wall on an app with no account-based features.
- After the redesign, the Ward hold-to-burn and Sanctuary dust wipe were not re-run on the simulator; onboarding inside the book and "Erase everything" were not run either. Small-phone layout of the cover is from a headless render only.

## Sanctuary page (reworked 7 Dec 2026)

- The Guardian's plate is the page: nothing above it, nearly full width, two thirds of the screen's height (583 of 874 pt on iPhone 17 Pro). The label on it reads "Your Guardian"; no sign is shown here.
- A censer (generated image, full-length stick, the ember's glow drawn by the app) stands at each lower corner of the card, clear of the Guardian's name; each gives off one slow thread of smoke that widens and fades as it drifts (`Smoke.swift`), for three minutes after the page appears kept or the seal lands. Both hide when the card is turned.
- **Reworked 8 Dec 2026 around one question: why does someone open this page?** To be with their Guardian, read their one sentence, and close the day. So: plate, vow, one quiet line, seal.
- **Dust** settles only after `AppStore.dustAfterDays` (3) ritual days without a visit (`tendedAt`, persisted; `visitSanctuary()` on appear). It is an uneven veil (`DustField.paint`), 0.3 deepening to 0.8, and lifts once about a third of it is wiped. To see it on the simulator without touching saved data, pass launch arguments: `xcrun simctl launch <udid> app.stillburn.ios -sb.tendedAt <unix seconds, 6 days ago> -sb.lastRitualAt <same>`.
- **The card's back** introduces the Guardian and nothing else (medallion, name, epithet, mirror, heart mantra), scaled with the card (`kb`, up to 1.25x). Turning the card changes nothing around it: censers, smoke, vow and seal stay put.
- **The vow** is touched to reword it (`reviseVow`); emptying it lets it go. "Add a few words" and the typed nightly note are gone; with listening allowed, words spoken during the hold are shown live and stored for v2 only.
- **Copy under the card**, one meaning per line. Line 1 is always the user's own sentence. Line 2 by state: dusty "Wipe the dust away"; drafting "Hold the seal to make it yours"; before tonight's keeping "Hold the seal to keep your vow tonight" (or "Hold the seal and say how today went" with listening on); kept "Kept tonight. The seal rests until tomorrow". With no vow: two suggestions, "Write your own", and "Say it aloud" until the microphone has been asked for.
- Cut for brevity: tonight's spoken words no longer show on the front after keeping (they are still on the back of the card), and "Speak them instead" is offered only before a vow exists.
- Verified on the simulator: the no-vow state after wiping the dust (which also confirms drags in the middle of the page still reach the page). Draft, ready and kept are from headless renders at the same page size (`page-sanctuary-*`).

## Art and fonts

- **Censer and seal** (`Resources/Sanctuary/`): `censer.png`, `seal.png`, generated; raws, prompts and `process_shrine.py` are in `../assets/shrine/`.

- **Book** (`Resources/Book/`): `book-cover.jpg` (front board, generated) and `page-paper.jpg` (the pages' dyed paper, generated). Raws, prompts and `process_book.py` are in `../assets/book/`. The gold chart on the cover is the Compass ring and its mansions tinted (`GiltWheel`), not part of the image.


Both live under `StillburnKit/Sources/StillburnKit/Resources/` and are found by name at run time.

- **Guardian plates** (`Resources/Plates/`): one 3:4 image per Guardian, named by key — `sahasrabhuja.jpg`, `akasagarbha.jpg`, `manjushri.jpg`, `samantabhadra.jpg`, `mahasthamaprapta.jpg`, `vairocana.jpg`, `acala.jpg`, `amitabha.jpg` (`.png` also works). All eight are in. If one is missing, a line-engraving placeholder is drawn. `../assets/guardians/` holds symlinks to these files and a table of which is which.
- **Compass rubbings** (`Resources/Compass/`): `wheel-band.png` for the stone ring and `star-disc.png` for the sky inside it. Each is paper-coloured with the rubbing's brightness as its alpha, so it lies on the lacquer ground. Generated with an image model and cut by `../assets/compass/process_compass.py`; the originals and prompts are in `../assets/compass/`. Everything else on the chart is drawn in code (`Compass/SkyChart.swift`): the 27 asterisms (`MansionFigure`, simplified from the traditional figures by hand), the Sanskrit marks (Noto Serif Devanagari through Core Text), the pearl and its arc. The ring's radii are measured from `wheel-band.png`, so a new band needs them measured again. The twelve zodiac roundels are no longer in the bundle.
- **Ward paper** (`Resources/Ward/ward-paper.png`): a photograph of a blank sheet with its torn edge as alpha, 0.46 : 1. Generated with an image model and cut by `../assets/ward/process_ward.py`; the originals are in `../assets/ward/`. If the file is missing a plain paper-coloured rectangle is drawn.
- **Fonts** (`Resources/Fonts/`): Cormorant Garamond (roman and italic), Inter, JetBrains Mono, Noto Serif Devanagari, as variable fonts from the Google Fonts repository, each under the SIL Open Font License (the `OFL-*.txt` files beside them must ship with the fonts). They are registered at launch from the package bundle, so the app's Info.plist needs no font entries. If a file is missing, that role falls back to a system face.

## Things to know

- **The sky** (`Core/Mansions.swift`). The sign is one of the 27 lunar mansions of the Sukuyō-kyō; the Chinese twenty-eight less the Ox, in the sutra's order from the Pleiades. A day's mansion comes from its date in the old lunar calendar: the first of each month has a fixed mansion (first month the Hall, then the Stride, the Granary, the Net, the Three, the Ghost, the Bow, the Horn, the Root, the Heart, the Ladle, the Void) and each day after it moves one on, so a mansion is skipped or repeated where months meet. This is the "old method" of the Japanese tradition; the table was checked on 8 Dec 2026 against the Japanese Wikipedia article on the twenty-seven mansions, and one day (8 Dec 2026, the Basket) against a published almanac page. The reader's sign is the mansion of their birth date; a day is read by how many mansions on from it the moon stands, in the sutra's three rounds of nine (`DayKind`: Return, Bloom, Ebb, Ease, Edge, Ripen, Break, Friend, Kin, with Echo and Seed opening the second and third rounds).
- **Known limits of the reckoning**: the lunar date comes from the system's Chinese calendar on China time, so on the rare day where the Japanese and Chinese lunar calendars disagree the mansion follows the Chinese one; a leap month is counted as the month whose number it repeats; the time of birth and the place are not asked for, so a birth near midnight in a far time zone can be a mansion off. No traditional leap-month table was found to check against.
- **Zodiac year** uses the same calendar, so Lunar New Year is right for every year without a lookup table. It picks the Guardian and nothing else; the animal is never shown.
- **Sanskrit marks** on the chart are the opening syllable of each mansion's nakṣatra name, or the two-syllable almanac abbreviation where one syllable would not tell two apart. They were typed by hand and need the same expert review as the mantras.
- **Speech** is forced on-device (`requiresOnDeviceRecognition`). Nothing is asked for until the user taps "Speak it instead"; an in-app explanation comes first, then the system prompts. Declined or unavailable, the screen never mentions speaking: vows and nightly words are picked or typed.
- **"Tonight"** is a ritual day that turns at 04:00, not at midnight (`AppStore.rolloverHour`). A vow kept at 00:30 belongs to the evening before. The shell calls `AppStore.refresh()` when the app comes forward, when the calendar day changes and at each rollover.
- **State** is a dozen `UserDefaults` keys prefixed `sb.` (`AppStore.Key`), among them `sb.metSign` (the Compass has shown the sign once) and `sb.reminder` (the reminder's hour, "21:00", absent when off). There is no history of vows or of nightly words, by design. An unsealed draft, words typed for tonight and "the dust is wiped" live in memory only: they survive moving between screens, not a relaunch. The same goes for everything about the Ward (the words on the paper, how far it has burned, that one was burned tonight): none of it is ever written to disk, and an unburned paper is gone when the ritual day turns.
- **To see the second night on a simulator**, launch with the last ritual backdated; launch arguments override stored defaults:

  ```bash
  xcrun simctl launch booted app.stillburn.ios -sb.lastRitualAt $(( $(date +%s) - 93600 ))
  ```

- **The safety check** (`SafetyCheck`) is a phrase list plus negated wishes ("don't / dot / never ... want to live"), matched after stripping apostrophes and punctuation. It errs toward showing the grounding view. It still wants review by whoever owns safety before launch.
- **Type sizes are fixed.** Dynamic Type is not supported yet; that is a decision still to make, not an oversight to discover.
- **Purchases** go through `SubscriptionStore`. `AppStoreSubscriptions` asks StoreKit 2 directly: `Transaction.currentEntitlements` says whether the pages are open (it answers from the device, offline too), `Transaction.updates` is listened to from launch, and the app looks again whenever it comes forward. Product IDs: `app.stillburn.ios.yearly` ($49.99, 3 days free) and `app.stillburn.ios.weekly` ($6.99), one group. `sb.onboarded` now means only that the reveal is done.
- **To try purchases on a simulator**, run from Xcode (the shared scheme loads `Stillburn/Stillburn.storekit`); Debug → StoreKit → Manage Transactions shows, refunds and expires them. Installed with `simctl` instead, the app has no products and shows "The App Store could not be reached."
- **Before sale**: the products, the group and the 3-day introductory offer in App Store Connect with these IDs; a hosted privacy policy URL for App Store Connect. With RevenueCat, its SDK goes in as a second `SubscriptionStore`, and the privacy text, `PrivacyInfo.xcprivacy` and the App Store privacy labels change with it.
- **Bundle identifier** `app.stillburn.ios` is a placeholder; set the real one and the team before the first device build.
