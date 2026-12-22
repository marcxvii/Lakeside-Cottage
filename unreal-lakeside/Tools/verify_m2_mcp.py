#!/usr/bin/env python3
"""Run M2 Before/Half/After 1920x1080 offscreen captures via UE 5.9 MCP.

Editor must be running with -ModelContextProtocolPort=8090.
"""

from __future__ import annotations

import base64
import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from mcp_test import Mcp, unwrap  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parents[2]
OUTDIR = REPO_ROOT / "unreal-lakeside" / "docs" / "verification" / "m2_renovation"


def main() -> int:
    OUTDIR.mkdir(parents=True, exist_ok=True)
    m = Mcp()
    init_res = m.initialize()
    print("MCP init:", json.dumps(init_res, ensure_ascii=False)[:300])

    def call(toolset: str, tool: str, args: dict):
        return m.call_tool(
            "call_tool",
            {"toolset_name": toolset, "tool_name": tool, "arguments": args},
        )

    def is_not_ready(u) -> bool:
        s = json.dumps(u, ensure_ascii=False)
        return ("running a slow task" in s) or ("not found" in s and "PythonScriptingTools" in s)

    def exec_py(code: str) -> str:
        payload = {"script": {"content": code, "language": "Python"}}
        for attempt in range(10):
            res = call("editor_toolset.toolsets.python_scripting.PythonScriptingTools", "execute_python", payload)
            u = unwrap(res)
            if is_not_ready(u):
                print(f"PY waiting ({attempt + 1}/10): {str(u)[:180]}")
                time.sleep(3)
                continue
            text_dump = json.dumps(u, ensure_ascii=False)
            print("PY:", text_dump[:1400])
            if "Traceback" in text_dump or "RuntimeError:" in text_dump or "SyntaxError:" in text_dump:
                raise RuntimeError(f"execute_python failed: {text_dump[:600]}")
            return text_dump
        raise RuntimeError("execute_python remained unavailable after retries")

    def is_slow_task(u) -> bool:
        s = json.dumps(u, ensure_ascii=False)
        return "running a slow task" in s

    # 1. Check the saved map without rebuilding gameplay actors.
    exec_py(r'''
import unreal
p = unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir()).replace("\\", "/")
print("PROJECT_DIR=", p)
assert "unreal-lakeside" in p, f"Bad project dir: {p}"
world = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_editor_world()
if not world or world.get_name() != "Lakeside_Main" or unreal.EditorLoadingAndSavingUtils.get_dirty_map_packages():
    raise RuntimeError("Verification requires a clean Lakeside_Main")
for a in unreal.get_editor_subsystem(unreal.EditorActorSubsystem).get_all_level_actors():
    label = a.get_actor_label()
    if label.startswith("M2_") and not a.actor_has_tag(label):
        raise RuntimeError(f"Missing task tag: {label}")

''')

    # 2. Helper to capture a list of (filename, camera_label)
    def capture_set(pairs: list[tuple[str, str]]):
        worlds = None
        for attempt in range(50):
            w = unwrap(call("SceneCaptureToolset.SceneCaptureToolset", "ListWorlds", {}))
            if is_slow_task(w) or not (isinstance(w, dict) and "returnValue" in w):
                print(f"ListWorlds waiting ({attempt + 1}/50)...")
                time.sleep(3)
                continue
            worlds = w
            break
        if worlds is None:
            raise RuntimeError("ListWorlds failed after retries")
        world = next(w for w in worlds["returnValue"] if w["worldType"] == "Editor")["world"]
        views = unwrap(call("SceneCaptureToolset.SceneCaptureToolset", "ListViews", {"world": world}))["returnValue"]
        by_name = {v["name"]: v["camera"] for v in views}
        for fname, cam_name in pairs:
            if cam_name not in by_name:
                raise RuntimeError(f"Camera {cam_name} missing! Available: {sorted(by_name)}")
            for attempt in range(30):
                res = m.rpc(
                    "tools/call",
                    {
                        "name": "call_tool",
                        "arguments": {
                            "toolset_name": "SceneCaptureToolset.SceneCaptureToolset",
                            "tool_name": "Capture",
                            "arguments": {
                                "world": world,
                                "camera": by_name[cam_name],
                                "mode": "Lit",
                                "options": {
                                    "width": 1920,
                                    "height": 1080,
                                    "screenPercentage": 1,
                                    "visualizationSubMode": "",
                                },
                            },
                        },
                    },
                )
                if is_slow_task(res):
                    print(f"Capture {fname} waiting on slow task ({attempt + 1}/30)...")
                    time.sleep(3)
                    continue
                result = (res.get("result") or {}) if isinstance(res, dict) else {}
                saved = None
                for item in result.get("content") or []:
                    if item.get("type") == "image" and item.get("data"):
                        saved = OUTDIR / f"{fname}.png"
                        saved.write_bytes(base64.b64decode(item["data"]))
                meta = (result.get("structuredContent") or {}).get("returnValue", {})
                print(json.dumps({"shot": fname, "saved": str(saved) if saved else None, "w": meta.get("width"), "h": meta.get("height")}, ensure_ascii=False))
                if saved is None or meta.get("width") != 1920 or meta.get("height") != 1080:
                    raise RuntimeError(f"Failed to capture {fname}: {str(res)[:400]}")
                break

    # 3. Capture BEFORE state
    capture_set([
        ("before_overview", "Cam_M2_Overview"),
        ("before_paintwall", "Cam_M2_PaintWall"),
        ("before_porch", "Cam_M2_PorchRepair"),
    ])

    # 4. Paint HALF the wall to verify vertical roller strip visual feedback
    exec_py(r'''
import unreal
eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
for a in eas.get_all_level_actors():
    if a.get_actor_label() == "M2_PaintWall_Living":
        loc = a.get_actor_location()
        # Paint 3 strips on the south side to sage green
        sage = unreal.LinearColor(0.11, 0.24, 0.14, 1.0)
        for dy in (-75.0, -45.0, -15.0):
            pt = unreal.Vector(loc.x, loc.y + dy, loc.z + 100.0)
            for _ in range(10):
                a.call_method("PaintAtWorldPoint", (pt, sage, 0.15))
        print("Painted half wall strips:", a.call_method("GetPaintedStripCount"), "/", a.call_method("GetTotalStripCount"))
''')
    capture_set([("half_paintwall", "Cam_M2_PaintWall")])

    # 5. Apply full AFTER state (in memory only) & verify counts
    exec_py(r'''
import unreal
eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
actors = {a.get_actor_label(): a for a in eas.get_all_level_actors()}
sage = unreal.LinearColor(0.11, 0.24, 0.14, 1.0)
for lbl, a in actors.items():
    if lbl.startswith("M2_Trash_"):
        a.set_actor_hidden_in_game(True)
        a.set_is_temporarily_hidden_in_editor(True)
    elif lbl.startswith("M2_Dirt_"):
        a.call_method("SetCleanedInstant", (True,))
    elif lbl.startswith("M2_Repair_"):
        a.call_method("SetRepairedInstant", (True,))
    elif lbl == "M2_PaintWall_Living":
        a.call_method("PaintWholeWallInstant", (sage, True))
slot = actors.get("M2_CarrySlot_Firewood")
carry = actors.get("M2_Carry_Firewood")
if slot and carry:
    carry.call_method("SnapInstallToSlot", (slot, True))
print("Applied AFTER preview state in memory")
''')
    capture_set([
        ("after_overview", "Cam_M2_Overview"),
        ("after_paintwall", "Cam_M2_PaintWall"),
        ("after_porch", "Cam_M2_PorchRepair"),
    ])

    # 6. Reload saved Lakeside_Main so the map stays in clean unrenovated initial state for PIE play!
    exec_py(r'''
import unreal
les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
les.load_level("/Game/Maps/Lakeside_Main")
print("Reloaded clean Lakeside_Main.umap (initial unrenovated M2 state preserved on disk)")
''')

    # 7. Exit editor gracefully
    exit_res = call("EditorToolset.EditorAppToolset", "ExitEditor", {})
    print("ExitEditor:", json.dumps(unwrap(exit_res), ensure_ascii=False)[:200])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
