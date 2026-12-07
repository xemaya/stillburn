# Book art

The cover of the closed book and the paper its pages are laid on. Both are
generated images (gpt-image-2.5, 7 Dec 2026); the prompts are in `prompts.json`.

| Raw | Used as |
|---|---|
| `raw/cover-1.jpg` | `book-cover.jpg` — leather (oxblood in the raw, re-dyed black by the script), brass corners, an empty lacquer circle |
| `raw/cover-2.jpg` | not used — indigo cloth with gold star trails, kept as the alternative |
| `raw/page-1.jpg` | `page-paper.jpg` — blue-black handmade paper, rotated to portrait |

Rebuild the bundled files:

    python3 -I assets/book/process_book.py assets/book/raw ios/StillburnKit/Sources/StillburnKit/Resources/Book

The script prints where the cover's lacquer circle sits; those numbers are the
constants in `BookArt` (`Book/BookPage.swift`), which place the gold wheel.
