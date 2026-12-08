# Screen checker

Every page of the book goes through this before it is called done. It is the
Sanctuary rework written down: each item is something that was wrong there
once and had to be put right.

The reader it is checked against: young, Western, a little anxious, opening
the app in the evening. They know they have a sign and a Guardian. They do
not know the almanac and will not learn it. To them this is a zodiac and a
guardian with an older, stranger accent, and nothing more.

Two halves:

- **By eye**: the checklist below, answered in the page's ledger (further down).
- **By machine**: `python3 ios/check-screens.py`, which `ios/test.sh` runs
  first. It reads the Swift of the audited pages and fails on the mechanical
  items (marked ⚙). A line that breaks a rule on purpose ends with
  `// checker: <why>`.

## The checklist

### 1. Why the page exists

- [ ] One sentence says why someone turns to this page and what they leave
      with. It is the first line of the screen's doc comment.
- [ ] Everything on the page serves that sentence. What does not is removed,
      not shrunk.

### 2. Every line of copy

For each piece of text, fill in the ledger: *what it gives the reader*. A line
that gives nothing goes.

- [ ] It says one thing, once. No two lines carry the same message, and no
      line repeats what an object on the page already shows.
- [ ] The first line is the reader's own: their day, their words, their vow.
      The second is where things stand or what the next touch does. There is
      no third.
- [ ] Nothing to decode. "Your sign", "tonight", "your Guardian". No
      animal names, no almanac words. ⚙
- [ ] English and Sanskrit only. No Chinese character anywhere, drawn or
      written. ⚙ (read across the whole package, not only the audited pages)
- [ ] No date line: the phone shows the date. "Tonight" at most. ⚙
- [ ] It says how to stand, never what will happen.
- [ ] A reassurance the reader needs before they will act (nothing is saved)
      is on the page, in the line they read before acting.

### 3. Every control

For each thing that can be touched, fill in the ledger: *what it does for the
reader*.

- [ ] It does one thing, and no second control on the page does the same.
      The turn buttons carry the reader on; no link repeats them. ⚙
- [ ] It earns its place. A simple act is not given a page of its own: it
      opens from the page it belongs to and closes back to it.
- [ ] It answers every touch in every state. A control that has done its work
      still gives under the finger. Nothing lies dead.
- [ ] Its label says what will happen, in words the reader would use.
- [ ] A gesture changes only its own object. Turning the card turns the card.

### 4. Reading it

- [ ] A line someone must read is at 0.8 opacity or more; nothing is below
      0.7. ⚙ Sixteen points or more for italic.
- [ ] One voice: Cormorant italic for the page's lines (`QuietLine`), pearl
      for words that can be touched (`TextLink`), mono only for a small key
      or label, Inter for a paragraph.
- [ ] Nothing covers text, and no text runs under the turn buttons
      (`TurnMarks.foot(in:)` is kept clear).

### 5. Nothing jumps

- [ ] The layout is fixed. A state change cross-fades in place; nothing moves
      to make room.
- [ ] A line stays where it was while the thing above it changes.

### 6. Craft

- [ ] A circle that frames something is a `GiltRim`. ⚙
- [ ] A syllable inside a shape is a `CentredGlyph`, placed by its ink. ⚙
- [ ] Motion is unhurried, and stops for Reduce Motion.
- [ ] A ritual is never a chore: nothing nags, counts or punishes.

### 7. Seen, not assumed

- [ ] Rendered headlessly at 402 × 778 and on the small phone (375 × 647).
- [ ] Every state walked through on the simulator, without touching the
      keeper's saved words.

## Ledgers

### Compass

**Why**: to see who they are in the old sky, and what kind of day it is for them.

| On the page | What it gives the reader |
| --- | --- |
| The star chart: the turning stars, and round them twenty-seven mansions, each with its stars and its mark | The grand thing: an old sky, whole, that they have a place in. Nothing on it has to be read |
| Their mansion at the top, larger, under a cinnabar mark | "This one is mine." |
| The pearl on the rim, the glow on its mansion, the arc from theirs to it | Where the moon is tonight, and how far that is from them. The arc *is* the reading |
| Key: `● Your sign  ● Tonight` | Names the two marks, and chooses what the words below are about. Touching one answers at once |
| "Your sign": the mansion's name | A name for themselves they have not had before |
| "Your sign": the paragraph | One sentence of where this comes from, where their stars are in the sky they know, then themselves: the gift and the thing to watch |
| "Tonight": the day's name ("Bloom") | One word to carry the day by |
| "Tonight": two sentences | Where the moon is from theirs; then how to stand in it |
| "Burn what weighs on you" | The one thing to do about the day, said as what it does |
| Turn button | On to the Guardian |

"Your sign" opens first only the first time the page is seen; after that the
page opens on tonight, and the sign is one touch away.

Removed: every zodiac animal, drawn or named (the reader would have to look
it up); the wheel of twelve; the date line; the Ward as a page of its own.

### The Ward (an act on the Compass, not a page)

**Why**: something from the day will not leave them, and they want it out of
their head.

| On the cover | What it gives the reader |
| --- | --- |
| "Close" / "Done" | The way back to where they were. It says "Done" once a paper is burned |
| The paper under the Guardian's stamp | A place to put it that is not their own head |
| The question on the paper | A way in. It follows from the day's reading |
| Their words, in ink | The thing itself, seen outside them |
| The line under the paper | Only what the next touch does: "Touch the paper to write. Nothing is saved." → "Hold the paper to burn it" → "Keep holding" → "Hold again until it is gone" |
| Touch the paper | Blank or unburned: write. Part burned: the ember glows in answer |
| Hold the paper | It burns; lifting pauses it; it never un-burns |
| "It is set down." | It is over |
| "Another paper" | For the second thing |

Removed: its own page and its turn buttons (a simple act, not a place to
stay); the date line. Added: "Nothing is saved", because nobody writes the
true thing without it.

### Sanctuary

**Why**: to be with their Guardian for a moment, read the one sentence they
promised themselves, and close the day.

| On the page | What it gives the reader |
| --- | --- |
| The Guardian's plate | Company |
| The vow | Their own sentence. Touch it to reword it |
| The line under it | Where tonight stands, or what the seal will do |
| The seal | Hold to keep the vow tonight. Kept, it still gives under the finger and tends the incense |
| The censers and smoke | The evening has been marked |
| Dust | Only after three days away, never opaque; wiped, it is gone |
| The card's back | Who the Guardian is. Nothing of the reader's |

### Keeper (the last leaf)

**Why**: to see whose book this is and what it knows of them, to correct the
one thing it was told, or to erase it.

| On the page | What it gives the reader |
| --- | --- |
| The medallion with their sign's stars | Their sign as an emblem, the way the Guardian has a seal |
| "The book of" and the sign's name | It is theirs: written for their sign. There is no account, so no name |
| The line under the sign | Their sign in one breath |
| Born (pearl: it can be touched) | The one thing the book was told, and the way to correct it. The sheet says what follows from it |
| Guardian | What the book worked out from it (the sign is the heading) |
| Reminder (pearl) | The one thing the book does unasked, and only once asked: the hour it calls, or Off. The sheet says what will come and what never will, and asks the system's permission only on Done |
| "Talk to someone tonight" | A person to reach, on any night, not only when the safety list catches a word |
| "Where this comes from" | That this was not made up, and what happens to what they tell it. The origin is told there and not on the page |
| "Erase everything" | Remove it all and close the book. Asked twice, because it cannot be undone |
| Turn button | Back to the Guardian |

Removed: the keeper's name and "Close the book" (with Sign in with Apple, 8 Dec 2026: without an account, closing kept nothing from anyone); the animal names; a page that was only two buttons; the provenance line on the page itself (AGENTS.md keeps the origin off the pages; it is one touch away). The settings a separate sheet would hold live here instead.

### Not yet through the checker

The cover and onboarding. `check-screens.py` run on them by hand lists what it
would stop: date lines and second links in onboarding, and a faint label on
each. Neither shows or names an animal any more.
