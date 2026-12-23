"""Flag suspect separators in UE C++ Chinese literals. Does not inspect UMG assets."""
from pathlib import Path
import re

SOURCE = Path(__file__).resolve().parents[1] / "Source"
TOKEN = re.compile(r'//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\])*"', re.S)
HAN = re.compile(r"[\u3400-\u9fff]")
SEPARATOR = re.compile(r"[·•‧▲△▴▵▸►▶▷▼▽▾▿◀◁◂◃◄▹▻｜|—／/]")
UNICODE = re.compile(r"\\(?:u[0-9a-fA-F]{4}|U[0-9a-fA-F]{8})")


def decode_escape(match):
    return chr(int(match.group()[2:], 16))


def scan(source):
    files = strings = 0
    issues = []
    for path in sorted(source.rglob("*")):
        if path.suffix.lower() not in {".h", ".cpp", ".inl", ".hpp"}:
            continue
        files += 1
        code = path.read_text(encoding="utf-8-sig")
        for match in TOKEN.finditer(code):
            value = UNICODE.sub(decode_escape, match.group())
            if not value.startswith('"') or not HAN.search(value):
                continue
            strings += 1
            if SEPARATOR.search(value):
                line = code.count("\n", 0, match.start()) + 1
                issues.append(f"{path.relative_to(source)}:{line} {value}")
    if not files or not strings:
        raise ValueError(f"No UE Chinese literals found in {source}")
    return files, strings, issues


if __name__ == "__main__":
    files, strings, issues = scan(SOURCE)
    print(f"UE C++ only: {files} files, {strings} Chinese literals. Review actual UI separately.")
    if issues:
        raise SystemExit("\n".join(issues))
