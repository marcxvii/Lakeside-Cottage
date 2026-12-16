"""
Rebuild godot-lakeside/assets/fonts/NotoSansSC-UI.ttf with full GB2312 (6,763 Hanzi)
+ all characters used in godot-lakeside/ + full ASCII, CJK punctuation, and UI symbols.
Uses static Medium (weight 500) Noto Sans SC so every character has uniform stroke weight.
"""
import os
import tempfile
import urllib.request
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from fontTools.subset import Subsetter, Options

ROOT = Path(__file__).resolve().parent.parent
PROJECT_DIR = ROOT / "godot-lakeside"
OUT_FONT = PROJECT_DIR / "assets" / "fonts" / "NotoSansSC-UI.ttf"

FONT_URLS = [
    "https://raw.githubusercontent.com/google/fonts/main/ofl/notosanssc/NotoSansSC%5Bwght%5D.ttf",
    "https://ghfast.top/https://raw.githubusercontent.com/google/fonts/main/ofl/notosanssc/NotoSansSC%5Bwght%5D.ttf",
    "https://gh-proxy.com/https://raw.githubusercontent.com/google/fonts/main/ofl/notosanssc/NotoSansSC%5Bwght%5D.ttf",
]


def collect_gb2312_chars() -> set[str]:
    chars: set[str] = set()
    # GB2312 Level 1 (0xB0-0xD7) and Level 2 (0xD8-0xF7) + punctuation (0xA1-0xA9)
    for high in range(0xA1, 0xF8):
        for low in range(0xA1, 0xFF):
            try:
                ch = bytes([high, low]).decode("gb2312")
                chars.add(ch)
            except UnicodeDecodeError:
                pass
    return chars


def collect_project_chars() -> set[str]:
    chars: set[str] = set()
    exts = {".gd", ".tscn", ".json", ".godot", ".cfg", ".md"}
    for path in PROJECT_DIR.rglob("*"):
        if path.is_file() and path.suffix.lower() in exts:
            if ".godot" in path.parts:
                continue
            try:
                txt = path.read_text(encoding="utf-8", errors="ignore")
                chars.update(txt)
            except Exception:
                pass
    return chars


def download_source_font(dest: Path) -> None:
    headers = {"User-Agent": "LakesideCottage-FontBuilder/1.0"}
    last_err = None
    for url in FONT_URLS:
        try:
            print(f"Downloading {url} ...")
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=60) as resp:
                dest.write_bytes(resp.read())
            print(f"Downloaded {dest.stat().st_size / 1048576:.2f} MB")
            return
        except Exception as e:
            print(f"Failed ({url}): {e}")
            last_err = e
    raise RuntimeError(f"Could not download Noto Sans SC: {last_err}")


def main() -> None:
    chars = set()
    # Full printable ASCII
    chars.update(chr(c) for c in range(0x0020, 0x007F))
    # CJK Symbols & Punctuation + Fullwidth Forms
    chars.update(chr(c) for c in range(0x3000, 0x3040))
    chars.update(chr(c) for c in range(0xFF00, 0xFF60))
    # Common UI symbols
    chars.update("✓✔✕✖★☆◆◇○●◎←→↑↓×÷±·—…℃°•")
    # All GB2312 characters (6,763 Hanzi + punctuation)
    chars.update(collect_gb2312_chars())
    # All characters used anywhere in godot-lakeside/
    project_chars = collect_project_chars()
    chars.update(project_chars)

    print(f"Total target unique characters: {len(chars)}")

    with tempfile.TemporaryDirectory() as tmpdir:
        src_path = Path(tmpdir) / "NotoSansSC-var.ttf"
        download_source_font(src_path)

        print("Instantiating static Medium (wght=500)...")
        font = TTFont(str(src_path))
        if "fvar" in font:
            font = instantiateVariableFont(font, {"wght": 500})

        print("Subsetting glyphs...")
        opts = Options()
        opts.layout_features = ["*"]
        opts.name_IDs = ["*"]
        opts.notdef_outline = True
        subsetter = Subsetter(options=opts)
        subsetter.populate(text="".join(sorted(chars)))
        subsetter.subset(font)

        OUT_FONT.parent.mkdir(parents=True, exist_ok=True)
        font.save(str(OUT_FONT))
        font.close()

    # Verify coverage against all project characters
    verify = TTFont(str(OUT_FONT))
    cmap = verify.getBestCmap()
    missing = [
        ch for ch in sorted(project_chars)
        if ord(ch) >= 0x0020 and ord(ch) not in cmap and ch not in ("\r", "\n", "\t")
    ]
    print(f"Saved {OUT_FONT} ({OUT_FONT.stat().st_size / 1048576:.2f} MB), glyphs={len(cmap)}, weight={verify['OS/2'].usWeightClass}")
    print(f"Missing project characters ({len(missing)}): {''.join(missing[:40])}")


if __name__ == "__main__":
    main()
