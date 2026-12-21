"""Reject decorative separators in game strings before visual acceptance."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2] / "godot-lakeside"
TOKEN = re.compile(r"""#.*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'""")
BANNED = re.compile(r"[·•‧▸►▶▷｜|]|[一-龥](?: +/ +| *[—／]+ *)[一-龥]|\\u(?:00b7|2022|2027|25b8|25ba|25b6|25b7|ff5c|007c)", re.I)


def violations(root=ROOT):
    for folder in ("scripts", "data", "scenes"):
        for path in (root / folder).rglob("*"):
            if path.suffix not in {".gd", ".json", ".tscn", ".tres"}:
                continue
            for n, line in enumerate(path.read_text(encoding="utf8").splitlines(), 1):
                for token in TOKEN.findall(line):
                    if not token.startswith("#") and BANNED.search(token):
                        yield f"{path.relative_to(root)}:{n} {token}"


if __name__ == "__main__":
    errors = list(violations())
    if errors:
        raise SystemExit("\n".join(errors))
    print("Player text separator check passed")
