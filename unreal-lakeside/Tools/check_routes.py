"""Validate active agent entry points without running either engine."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
ENTRY = ("README.md", "AGENTS.md", "CLAUDE.md", "VISION.md", "ROADMAP.md",
         "docs/README.md", "docs/HANDOFF.md")
UE = ("HANDOFF.md", "AGENTS.md", "CLAUDE.md", "docs/UE5_BLUEPRINT.md", "docs/ROADMAP.md")
LEGACY = re.compile(r"tools[/\\]capture|REBOOT_BLUEPRINT|RunUBT\.bat|godot-qa-release|"
                    r"game-visuals|\.tscn\b|\.gd\b|Play-(?:M\d+|V3|Showcase)\.cmd", re.I)


def problems(root):
    skills = root / ".agents/skills"
    docs = [root / name for name in ENTRY]
    docs.extend(root / "unreal-lakeside" / name for name in UE)
    docs.extend(skills.rglob("*.md"))
    for path in docs:
        if not path.is_file():
            yield f"Missing {path}"
            continue
        text = path.read_text(encoding="utf-8")
        if path.relative_to(root).as_posix() in ENTRY and "unreal-lakeside/HANDOFF.md" not in text:
            yield f"Missing UE handoff in {path}"
        for match in LEGACY.finditer(text):
            yield f"Legacy instruction in {path}: {match.group()}"
        for link in re.findall(r"\]\(([^)]+)\)", text):
            target = link.split("#")[0]
            if target and "://" not in target and not (path.parent / target).exists():
                yield f"Broken link in {path}: {link}"
    rules = (root / "unreal-lakeside/AGENTS.md").read_text(encoding="utf-8")
    expected = set(re.findall(r"\x60((?:ue59|gd|game)-[a-z-]+)\x60", rules))
    if not expected or not any(name.startswith("ue59-") for name in expected):
        yield "Missing UE skill routing table"
    installed = {p.parent.name for p in skills.glob("*/SKILL.md")}
    for name in installed - expected:
        yield f"Unrouted skill {name}"
    for name in expected:
        if not (skills / name / "SKILL.md").is_file():
            yield f"Missing skill {name}"
    for name in ("Play-UE-2K.cmd", "Open-UE-Editor.cmd", "unreal-lakeside/Tools/check_copy.py"):
        if not (root / name).is_file():
            yield f"Missing {name}"
    for name in ("M1", "M2", "M5", "V3", "Showcase"):
        launcher = root / "tools/capture/launchers" / f"Play-{name}.cmd"
        if not launcher.is_file() or r"%~dp0..\..\.." not in launcher.read_text():
            yield f"Check archived launcher: {launcher}"
    for path in root.glob("Play-*.cmd"):
        if LEGACY.search(path.name):
            yield f"Legacy launcher in root: {path.name}"


if __name__ == "__main__":
    errors = list(problems(ROOT))
    if errors:
        raise SystemExit("\n".join(errors))
    print("UE entry links, routing and launcher checks passed.")
