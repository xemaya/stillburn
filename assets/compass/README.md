# Compass rubbings

Source material for the first page's star chart: the stone ring and the star disc it is drawn on. The mansions themselves (their stars and Sanskrit marks) are drawn in code, in `ios/StillburnKit/Sources/StillburnKit/Compass/SkyChart.swift`.

| Here | What |
| :--- | :--- |
| `raw/` | The sixteen generated images as they came (off-white on black, 1254 px, kept as JPEG): two `star-disc` and two `wheel-band` candidates, and twelve `zodiac-<sign>` roundels that are **no longer used** (the app never shows a zodiac animal; kept only as a record) |
| `prompts.json` | The prompts they were generated from (model `gpt-image-2.5`, quality high) |
| `process_compass.py` | Cuts the raw images into what the app ships |

The app uses `star-disc-1` and `wheel-band-2`. To rebuild the shipped files:

```bash
python3 -I assets/compass/process_compass.py assets/compass/raw ios/StillburnKit/Sources/StillburnKit/Resources/Compass
```

The script turns brightness into alpha on a paper-coloured image, removes the star disc's own rim, and widens the ring band by moving its inner rim inward. It prints the band's rim positions as fractions of the chart's radius; `SkyChart.innerRim` and the ring radii in `MansionRing` are written from those numbers, so a new band needs them measured again.

These are generated images, not commissioned art. Whether they ship or are redrawn by an illustrator is undecided.
