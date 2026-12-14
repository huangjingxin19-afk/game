"""Run with Python 3 and fonttools. Rebuild after adding UI text."""
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "game"
SOURCE = Path(__file__).with_name("fusion-pixel-12px-proportional-zh_hans.otf")
OUTPUT = GAME / "ui_pixel/fonts" / SOURCE.name


def required():
    chars = set(range(32, 127))
    for path in GAME.rglob("*"):
        if path.suffix not in {".gd", ".tres", ".tscn", ".json", ".godot", ".csv"}:
            continue
        if {"tests", "tools", ".godot"}.intersection(path.relative_to(GAME).parts):
            continue
        chars.update(map(ord, path.read_text(encoding="utf-8")))
    return {c for c in chars if c >= 32 and c != 0xfeff}


def build():
    font = TTFont(SOURCE, recalcTimestamp=False)
    cmap = set(font.getBestCmap())
    used = required()
    # GB2312 common characters, Chinese punctuation and full-width ASCII.
    reserve = {ord(bytes([a,b]).decode("gb2312")) for a in range(176,216)
               for b in range(161,255) if a < 215 or b <= 249}
    reserve.update(range(0x3000, 0x3040))
    reserve.update(range(0xff01, 0xff60))
    options = subset.Options()
    options.name_IDs = ["*"]
    options.name_languages = ["*"]
    sub = subset.Subsetter(options=options)
    sub.populate(unicodes=(used | reserve) & cmap)
    sub.subset(font)
    # Give the derivative its own family name and keep copyright/license records.
    for entry in font["name"].names:
        name = {1:"Paper Fold Pixel", 2:"Regular", 3:"PaperFoldPixel-Regular",
                4:"Paper Fold Pixel Regular", 6:"PaperFoldPixel-Regular",
                16:"Paper Fold Pixel", 17:"Regular"}.get(entry.nameID)
        if name:
            entry.string = name.encode(entry.getEncoding())
    if "CFF " in font:
        cff = font["CFF "].cff
        cff.fontNames[0] = "PaperFoldPixel-Regular"
        cff.topDictIndex[0].FamilyName = "Paper Fold Pixel"
        cff.topDictIndex[0].FullName = "Paper Fold Pixel Regular"
    font.save(OUTPUT)
    actual = set(TTFont(OUTPUT).getBestCmap())
    assert (used & cmap) <= actual
    print("UI:", len(used), "subset:", len(actual), "bytes:", OUTPUT.stat().st_size)
    print("Original system fallback:", "".join(map(chr, sorted(used - cmap))))


if __name__ == "__main__":
    build()
