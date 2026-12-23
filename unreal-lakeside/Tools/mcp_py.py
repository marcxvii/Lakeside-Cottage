#!/usr/bin/env python3
"""Run a Python snippet inside the running UE editor via official MCP execute_python.

Usage (system Python, editor on :8090):
  python Tools/mcp_py.py script.py
  python Tools/mcp_py.py -c "print(unreal.SystemLibrary.get_engine_version())"
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from mcp_test import Mcp, unwrap  # noqa: E402

PY_TOOLSET = "editor_toolset.toolsets.python_scripting.PythonScriptingTools"


def run_py(script: str):
    m = Mcp()
    m.initialize()
    res = m.call_tool("call_tool", {
        "toolset_name": PY_TOOLSET,
        "tool_name": "execute_python",
        "arguments": {"script": {"content": script, "language": "Python"}},
    })
    return unwrap(res)


if __name__ == "__main__":
    if len(sys.argv) >= 3 and sys.argv[1] == "-c":
        out = run_py(sys.argv[2])
    elif len(sys.argv) >= 2:
        out = run_py(Path(sys.argv[1]).read_text(encoding="utf-8"))
    else:
        print(__doc__)
        sys.exit(2)
    if isinstance(out, dict):
        val = out.get("returnValue")
        if isinstance(val, str):
            print(val)
        else:
            import json
            print(json.dumps(val if val is not None else out, ensure_ascii=False, indent=1))
    else:
        print(out)
