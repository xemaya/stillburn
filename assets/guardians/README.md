# Guardian Woodblock Plates

The eight plates, one per Guardian. Each is a 3:4 image (896 × 1200) on near-black, named by the Guardian's key:

| File | Guardian | Zodiac year | How to tell it apart |
| :--- | :--- | :--- | :--- |
| `sahasrabhuja.jpg` | Sahasrabhuja | Rat | Fan of many arms, hands in prayer |
| `akasagarbha.jpg` | Ākāśagarbha | Ox & Tiger | Crowned, hands in meditation, nothing held |
| `manjushri.jpg` | Mañjuśrī | Rabbit | Flaming sword, seated on a lion |
| `samantabhadra.jpg` | Samantabhadra | Dragon & Snake | Seated on an elephant |
| `mahasthamaprapta.jpg` | Mahāsthāmaprāpta | Horse | Crowned, holding a lotus bud |
| `vairocana.jpg` | Vairocana | Goat & Monkey | Wisdom-fist mudra, sun-ray halo |
| `acala.jpg` | Acala | Rooster | Wrathful, sword and rope, flames, rock seat |
| `amitabha.jpg` | Amitābha | Dog & Pig | Uncrowned Buddha, plain robe, lotus in the lap |

**Where the files live:** `ios/StillburnKit/Sources/StillburnKit/Resources/Plates/`. The entries in this folder are symlinks to them, so there is one copy. The app loads a plate by its key; replacing a file there (same name, `.jpg` or `.png`) replaces it in the app with no code change.

**To check the filing by eye:** `cd ios/StillburnKit && swift run StillburnSnapshots ./snapshots` writes `plates-all.png`, all eight with their names.

These files are 896 px wide, slightly under 3x for the largest card (312 pt, 936 px). If larger masters exist, drop them in under the same names.

The art-direction prompt and each Guardian's iconography are in `data/guardians.json` (`art_style_prompt_base`, `iconography`).
