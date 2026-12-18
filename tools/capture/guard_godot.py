"""Claude Code PreToolUse guard for direct graphical Godot commands."""
import json
import re
import sys


def unsafe(command):
    # Check each launch separately, including "$GODOT" inside shell loops.
    for part in re.split(r'[;\n|&]', command.lower()):
        if re.search(r'(?<!\S)--(?:headless|version|help)(?:\s|$)', part):
            continue
        if re.search(r'(?:--script|-s)\s+[^;\n]*?(?:test_save|test_story|capture)\.gd\b', part):
            return True
        if re.search(r'(?:^|\s|[/\\])["\x27]?\$?godot(?:4|_v[\w.-]+)?(?:\.exe|\.cmd)?["\x27]?\s+.*?--(?:path|script|editor|project-manager)\b', part):
            return True
        if re.match(r'^\s*(?:start-process\s+)?["\x27]?(?:[^\s="]+[/\\])?\$?godot(?:4|_v[\w.-]+)?(?:\.exe|\.cmd)?["\x27]?\s*$', part):
            return True
    return False


if __name__ == '__main__':
    if unsafe(json.load(sys.stdin.buffer)['tool_input']['command']):
        print('Foreground Godot blocked. From the repo root use powershell -NoProfile -File '
              'tools/capture/capture.ps1 -Regression all (or save/story). '
              'For GPU screenshots use capture.ps1 -Scenario scenarios/ui.json. '
              'Do not run test scripts directly.', file=sys.stderr)
        sys.exit(2)
