# Compass rubbings

Source material for the first screen's zodiac wheel.

| Here | What |
| :--- | :--- |
| `raw/` | The sixteen generated images as they came (off-white on black, 1254 px, kept as JPEG): twelve `zodiac-<sign>`, two `star-disc` and two `wheel-band` candidates |
| `prompts.json` | The prompts they were generated from (model `gpt-image-2.5`, quality high) |
| `process_compass.py` | Cuts the raw images into what the app ships |

The app uses `star-disc-1` and `wheel-band-2`. To rebuild the shipped files:

```bash
python3 -I assets/compass/process_compass.py assets/compass/raw ios/StillburnKit/Sources/StillburnKit/Resources/Compass
```

The script turns brightness into alpha on a paper-coloured image, crops each roundel to its rim, removes the star disc's own rim, and widens the ring band by moving its inner rim inward (the generated band was too narrow for the roundels). It prints the band's rim positions as fractions of the wheel radius; `ZodiacWheel` in `CompassScreen.swift` has those numbers written in.

These are generated images, not commissioned art. Whether they ship or are redrawn by an illustrator is undecided.
