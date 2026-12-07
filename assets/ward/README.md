# Ward paper

Source material for the second screen's sheet of paper.

| Here | What |
| :--- | :--- |
| `raw/` | Two generated photographs of a blank sheet on black (kept as JPEG). `paper-2`, the older-looking sheet with laid lines and bark flecks, is the one the app uses |
| `prompts.json` | The prompts they were generated from (model `gpt-image-2.5`, quality high) |
| `process_ward.py` | Cuts a raw image into what the app ships |

To rebuild the shipped file:

```bash
python3 -I assets/ward/process_ward.py assets/ward/raw/paper-2.jpg ios/StillburnKit/Sources/StillburnKit/Resources/Ward/ward-paper.png
```

The script crops to the sheet, makes the black around it transparent, pulls the sheet's colour part of the way toward the palette's paper (`#F3EFE6`), and fits it to 0.46 : 1, the ratio `WardScreen` lays the sheet out at.

This is a generated image, not commissioned art. Whether it ships or is replaced by a scan of real paper is undecided.
