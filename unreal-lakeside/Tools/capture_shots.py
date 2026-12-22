#!/usr/bin/env python3
"""Save SceneCaptureToolset Lit-mode PNGs for named CineCameraActors.

Usage (system Python; editor running with MCP on :8090):
  python Tools/capture_shots.py outdir hero_day:Cam_HeroExterior interior:Cam_Interior
Each arg after outdir is label:CameraActorLabel. Writes <outdir>/<label>.png
(1920x1080) by decoding the MCP image content returned by Capture.
"""

import base64
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from mcp_test import Mcp, unwrap  # noqa: E402


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    outdir = Path(sys.argv[1])
    outdir.mkdir(parents=True, exist_ok=True)
    wanted = []
    for a in sys.argv[2:]:
        label, _, cam = a.partition(":")
        wanted.append((label, cam))

    m = Mcp()
    m.initialize()

    def call(toolset, tool, args):
        return m.call_tool(
            "call_tool",
            {"toolset_name": toolset, "tool_name": tool, "arguments": args},
        )

    worlds = unwrap(call("SceneCaptureToolset.SceneCaptureToolset", "ListWorlds", {}))
    world = next(w for w in worlds["returnValue"] if w["worldType"] == "Editor")[
        "world"
    ]
    views = unwrap(
        call("SceneCaptureToolset.SceneCaptureToolset", "ListViews", {"world": world})
    )["returnValue"]
    by_name = {v["name"]: v["camera"] for v in views}

    fails = 0
    for label, cam_name in wanted:
        if cam_name not in by_name:
            print(f"MISS {label}: camera {cam_name} not in {sorted(by_name)}")
            fails += 1
            continue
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
        result = (res.get("result") or {}) if isinstance(res, dict) else {}
        saved = None
        for item in result.get("content") or []:
            if item.get("type") == "image" and item.get("data"):
                saved = outdir / f"{label}.png"
                saved.write_bytes(base64.b64decode(item["data"]))
        meta = (result.get("structuredContent") or {}).get("returnValue", {})
        if saved is None or meta.get("width") != 1920 or meta.get("height") != 1080:
            fails += 1
        print(
            json.dumps(
                {
                    "label": label,
                    "saved": str(saved) if saved else None,
                    "width": meta.get("width"),
                    "warnings": (meta.get("metadata") or {}).get("warnings"),
                },
                ensure_ascii=False,
            )
        )
    if fails:
        print(f"FAIL: {fails} capture(s) failed", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
