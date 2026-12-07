#!/usr/bin/env python3
"""The mechanical half of docs/design/screen-checker.md.

Reads the Swift source of the book's pages and fails on the things a reader
of the page should never meet: text too faint to read, an animal's name they
would have to look up, a date the phone already shows, a second control for
turning the page, a bare stroked circle, a syllable set off-centre. One rule
is read across the whole package, pages audited or not: no Chinese character
anywhere in the source, so none can reach a screen.

The half that needs eyes (why the page exists, what each line gives, whether
anything jumps or lies dead under a finger) is the checklist in that document.

A line that breaks a rule on purpose says why, at its end:   // checker: <why>

    python3 check-screens.py            # the audited pages
    python3 check-screens.py <dir>...   # other folders of Swift source
"""
import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE / "StillburnKit/Sources/StillburnKit"
# Pages that have been through the checklist. Add a page here once it has.
AUDITED = ["Compass", "Ward", "Sanctuary", "Keeper"]

ANIMALS = "Rat|Ox|Tiger|Rabbit|Dragon|Snake|Horse|Goat|Monkey|Rooster|Dog|Pig"
STRING = r'"(?:[^"\\]|\\.)*"'

RULES = [
    ("faint text",
     "text below 0.7 opacity cannot be read on lacquer or paper; 0.8 and up for a line someone must read",
     lambda line: any(float(m) < 0.7 for m in re.findall(
         r"(?:foregroundStyle\(|metaStyle\([^)]*color:\s*)Palette\.\w+\.opacity\((0?\.\d+)\)", line))),
    ("animal name",
     "the reader's sign is a mansion of the moon; a zodiac animal is something to look up",
     lambda line: any(re.search(rf"\b({ANIMALS})\b", s) or re.search(r"\\\([^)]*\b(natalBranch|branch|signsLabel)\b", s, re.I)
                      for s in re.findall(STRING, line))),
    ("date line",
     "the phone already shows the date; a page says 'Tonight' at most",
     lambda line: "stillburnDateLine(" in line or "MetaRow(" in line),
    ("second way on",
     "the turn buttons carry the reader on; a link that does the same is said twice",
     lambda line: "QuietLink(" in line),
    ("bare circle",
     "a circle that frames something is a GiltRim, never a plain stroke",
     lambda line: re.search(r"Circle\(\)\s*\.(stroke|strokeBorder)\(", line) is not None),
    ("loose syllable",
     "a syllable inside a shape is a CentredGlyph, placed by its ink",
     lambda line: "SBFont.deva(" in line),
]


HAN = re.compile("[\u2e80-\u2fdf\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]")


def check_han(folder: pathlib.Path) -> list[str]:
    """AGENTS.md, rule 1: English and Sanskrit only. Comments count too, so the rule stays simple."""
    found = []
    for path in sorted(folder.resolve().rglob("*.swift")):
        for number, line in enumerate(path.read_text().splitlines(), 1):
            if HAN.search(line):
                found.append(f"{path.relative_to(HERE)}:{number}: Chinese character: the book is set in English and "
                             f"Sanskrit only\n    {line.strip()}")
    return found


def check(folder: pathlib.Path) -> list[str]:
    found = []
    for path in sorted(folder.resolve().rglob("*.swift")):
        for number, line in enumerate(path.read_text().splitlines(), 1):
            code = line.strip()
            if code.startswith("//") or "// checker:" in line:
                continue
            for name, why, breaks in RULES:
                if breaks(line):
                    found.append(f"{path.relative_to(HERE) if path.is_relative_to(HERE) else path}:{number}: {name}: {why}\n    {code}")
    return found


def main() -> int:
    folders = [pathlib.Path(a) for a in sys.argv[1:]] or [ROOT / name for name in AUDITED]
    found = [problem for folder in folders for problem in check(folder)]
    if not sys.argv[1:]:
        found += check_han(HERE / "StillburnKit")
    for problem in found:
        print(problem)
    print(f"check-screens: {len(found)} to fix" if found else f"check-screens: {len(folders)} pages clean")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
