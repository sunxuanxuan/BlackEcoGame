#!/usr/bin/env python3
"""Build the embedded UI font from every runtime GDScript string."""

from pathlib import Path
import re
import sys

from fontTools import subset
from fontTools.ttLib import TTFont


ROOT = Path(__file__).resolve().parents[1]
DEV_ONLY = {
    "art_test.gd",
    "art_walk.gd",
    "cave_test.gd",
    "check.gd",
    "echo_preview.gd",
    "eye_preview.gd",
    "pack_demo.gd",
    "poses.gd",
    "smoke.gd",
}
PUNCTUATION = "…—–·←→↑↓×•「」『』《》〈〉【】（）〔〕：；，。！？、“”‘’￥％＋－＝"
STRING = re.compile(r'"((?:[^"\\]|\\.)*)"')


def runtime_text() -> str:
    chars = {chr(code) for code in range(32, 127)}
    chars.update(PUNCTUATION)
    for path in sorted(ROOT.glob("*.gd")):
        if path.name in DEV_ONLY or path.name.endswith("_test.gd"):
            continue
        for match in STRING.finditer(path.read_text(encoding="utf-8")):
            chars.update(match.group(1))
    return "".join(sorted(chars))


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: rebuild_web_font.py SOURCE.otf OUTPUT.otf", file=sys.stderr)
        return 2
    source = Path(sys.argv[1]).resolve()
    output = Path(sys.argv[2]).resolve()
    if not source.is_file():
        print(f"source font not found: {source}", file=sys.stderr)
        return 1
    output.parent.mkdir(parents=True, exist_ok=True)
    text = runtime_text()
    subset.main([
        str(source),
        f"--output-file={output}",
        f"--text={text}",
        "--layout-features=*",
        "--name-IDs=*",
        "--name-languages=*",
        "--notdef-outline",
        "--recommended-glyphs",
    ])
    cmap = set()
    for table in TTFont(output)["cmap"].tables:
        cmap.update(table.cmap)
    missing = sorted(char for char in text if ord(char) not in cmap)
    if missing:
        print("generated font is missing: " + "".join(missing), file=sys.stderr)
        return 1
    print(f"wrote {output} with {len(text)} requested characters")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
