# Stillburn for iOS

SwiftUI, iOS 17+, fully on-device. Scope and decisions: [`../docs/v1-core-framework.md`](../docs/v1-core-framework.md).

## Layout

```
ios/
  Stillburn.xcodeproj      the app project
  Stillburn/               the app target: one file that shows StillburnRoot, the asset catalog,
                           and the privacy manifest (PrivacyInfo.xcprivacy)
  StillburnKit/            a Swift package holding everything else
    Sources/StillburnKit/
      Core/                Almanac (calendar math), Guardian (data), AppStore (state), SafetyCheck
      Design/              palette, typography, shared small views
      Shell/               root view, three-screen shell, index bar
      Onboarding/          birth -> one question -> reveal -> offer
      Compass/             the zodiac wheel and the day's reading
      Ward/                the sheet of paper: write on it, hold it, it burns
      Sanctuary/           shrine card, dust, smoke, speech, the screen itself
      Resources/           guardians.json (canonical; ../../data/guardians.json is a symlink to it),
                           Plates/ (the eight Guardian images), Compass/ (the wheel's rubbings), Ward/ (the paper),
                           Fonts/ (brand fonts and their licenses)
    Sources/StillburnSnapshots/   renders the main states to PNG without a simulator, at two sizes:
                                  a current phone and the smallest one iOS 17 runs on (iPhone SE)
    Tests/StillburnKitTests/
  test.sh                  runs the unit tests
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
| I · Compass | Built in the stone-rubbing direction (`../docs/design/compass-directions/A-stone-rubbing.png`): the wheel of twelve signs with the user's own at the top, a pearl bead on the rim at the sign whose day it is, a slowly turning star disc, and one reading. The reading copy in `Core/Readings.swift` is placeholder: one per relation, where the final set is four |
| III · Sanctuary | Built: card front and back, dust, vow making and keeping (picked, typed or spoken), seal with hold progress, smoke, replace-vow, grounding view with helplines that can be pressed, VoiceOver actions for every gesture |
| Onboarding (birth, question, reveal) | Built |
| Offer screen | Layout only. No purchasing; the button enters the app. RevenueCat goes here |
| II · Ward | Built: one sheet of paper under the Guardian's seal, asking one question that follows from the day's reading. Tap the paper to write on it (up to 80 characters, keyboard only); hold it and it burns from the bottom up, with a scorched band, an ember line and sparks; lifting the finger pauses the burn and it never goes back. Burned through, the screen says "It is set down." and leads on to the Guardian. The six questions in `Core/Readings.swift` are placeholder copy |
| Settings, evening notification | Not built |

**Verified on the iOS Simulator** (Xcode 26.6, iPhone 17 Pro, iOS 26.5), by hand:

- First run: birth date, the one question, wiping the dust, turning the card, the offer.
- First night: wipe, write a vow in the sheet (keyboard up, Return finishes), leave for another screen and come back with the draft and the clean card intact, a short press ("Keep holding a little longer"), a hold abandoned by sliding off, a full hold that seals, stamp and smoke.
- Second night (last ritual backdated, see below): dust back, wipe, add a few words, hold to keep, the words under the vow and on the card back.
- Words on the safety list open the grounding view full-screen; "Return" comes back to a dark screen.
- Letting a vow go from the card back.
- Ward: writing on the paper (Return and a touch off the paper both finish), a hold that burns part of the sheet, leaving for another screen and coming back to the same part-burned sheet, holding again to the end, "It is set down." with the link to the Sanctuary, and words on the safety list opening the grounding view as soon as writing ends. Not done on the simulator: "Another paper", the on-screen keyboard over the sheet (the simulator used the Mac's keyboard), and the small-phone layout.
- Compass: the wheel with the stored sign at the top, the bead sliding to the day's sign, the sky turning, "Set it down" leading on to the Ward. The six readings were checked as headless renders, not on the simulator.

**Not verified**, because it needs a person or a device: speech recognition (the in-app explanation was seen, the system prompts were not answered), haptics, VoiceOver in use, dialling from the grounding view. The small-phone layouts were checked as headless renders only.

## Art and fonts

Both live under `StillburnKit/Sources/StillburnKit/Resources/` and are found by name at run time.

- **Guardian plates** (`Resources/Plates/`): one 3:4 image per Guardian, named by key — `sahasrabhuja.jpg`, `akasagarbha.jpg`, `manjushri.jpg`, `samantabhadra.jpg`, `mahasthamaprapta.jpg`, `vairocana.jpg`, `acala.jpg`, `amitabha.jpg` (`.png` also works). All eight are in. If one is missing, a line-engraving placeholder is drawn. `../assets/guardians/` holds symlinks to these files and a table of which is which.
- **Compass rubbings** (`Resources/Compass/`): `zodiac-<sign>.png` for the twelve roundels, `wheel-band.png` for the ring they sit on, `star-disc.png` for the sky inside it. Each is paper-coloured with the rubbing's brightness as its alpha, so it lies on the lacquer ground. They were generated with an image model and cut by `../assets/compass/process_compass.py`; the untouched originals and the prompts are in `../assets/compass/`. The wheel's proportions in `ZodiacWheel` (inner rim, band middle, outer rim) are measured from `wheel-band.png`, so a new band needs them measured again. If an image is missing the wheel draws plain circles and the sign's first letters.
- **Ward paper** (`Resources/Ward/ward-paper.png`): a photograph of a blank sheet with its torn edge as alpha, 0.46 : 1. Generated with an image model and cut by `../assets/ward/process_ward.py`; the originals are in `../assets/ward/`. If the file is missing a plain paper-coloured rectangle is drawn.
- **Fonts** (`Resources/Fonts/`): Cormorant Garamond (roman and italic), Inter, JetBrains Mono, Noto Serif Devanagari, as variable fonts from the Google Fonts repository, each under the SIL Open Font License (the `OFL-*.txt` files beside them must ship with the fonts). They are registered at launch from the package bundle, so the app's Info.plist needs no font entries. If a file is missing, that role falls back to a system face.

## Things to know

- **Zodiac year** uses the system's Chinese calendar, so Lunar New Year is right for every year without a lookup table.
- **Lodge of the day** is unverified (see the framework doc, section 6).
- **Speech** is forced on-device (`requiresOnDeviceRecognition`). Nothing is asked for until the user taps "Speak it instead"; an in-app explanation comes first, then the system prompts. Declined or unavailable, the screen never mentions speaking: vows and nightly words are picked or typed.
- **"Tonight"** is a ritual day that turns at 04:00, not at midnight (`AppStore.rolloverHour`). A vow kept at 00:30 belongs to the evening before. The shell calls `AppStore.refresh()` when the app comes forward, when the calendar day changes and at each rollover.
- **State** is seven `UserDefaults` keys prefixed `sb.`. There is no history of vows or of nightly words, by design. An unsealed draft, words typed for tonight and "the dust is wiped" live in memory only: they survive moving between screens, not a relaunch. The same goes for everything about the Ward (the words on the paper, how far it has burned, that one was burned tonight): none of it is ever written to disk, and an unburned paper is gone when the ritual day turns.
- **To see the second night on a simulator**, launch with the last ritual backdated; launch arguments override stored defaults:

  ```bash
  xcrun simctl launch booted app.stillburn.ios -sb.lastRitualAt $(( $(date +%s) - 93600 ))
  ```

- **The safety check** (`SafetyCheck`) is a phrase list plus negated wishes ("don't / dot / never ... want to live"), matched after stripping apostrophes and punctuation. It errs toward showing the grounding view. It still wants review by whoever owns safety before launch.
- **Type sizes are fixed.** Dynamic Type is not supported yet; that is a decision still to make, not an oversight to discover.
- **Offer screen**: Restore, Terms and Privacy are drawn but do nothing until purchasing is wired.
- **Bundle identifier** `app.stillburn.ios` is a placeholder; set the real one and the team before the first device build.
