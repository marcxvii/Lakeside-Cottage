#!/usr/bin/env python3
"""Direct HTTP smoke client for the official Unreal MCP server (UE 5.9).

Usage (system Python; editor must be running with MCP on :8090):
  python Tools/mcp_test.py discovery
  python Tools/mcp_test.py call <Toolset.Tool> '<json arguments>'

Implements Streamable HTTP JSON-RPC: initialize -> notifications/initialized
-> tools/list / tools/call. Handles both JSON and SSE response bodies.
Discovery output is saved to Tools/mcp_discovery.json as evidence.
"""

import json
import sys
import urllib.request
from pathlib import Path

URL = "http://127.0.0.1:8090/mcp"
ROOT = Path(__file__).resolve().parent


def parse_body(raw: bytes, content_type: str):
    text = raw.decode("utf-8", errors="replace")
    if (
        "text/event-stream" in content_type
        or text.lstrip().startswith("data:")
        or "\ndata:" in text
    ):
        payloads = []
        for line in text.splitlines():
            line = line.strip()
            if line.startswith("data:"):
                try:
                    payloads.append(json.loads(line[5:].strip()))
                except json.JSONDecodeError:
                    pass
        return payloads[-1] if payloads else {"raw_sse": text[:4000]}
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        return {"raw": text[:4000]}


class Mcp:
    def __init__(self):
        self.session_id = None
        self.next_id = 1

    def rpc(self, method, params=None, notify=False):
        body = {"jsonrpc": "2.0", "method": method}
        if not notify:
            body["id"] = self.next_id
            self.next_id += 1
        if params is not None:
            body["params"] = params
        data = json.dumps(body).encode()
        headers = {
            "Content-Type": "application/json",
            "Accept": "application/json, text/event-stream",
            "Origin": "http://127.0.0.1",
        }
        if self.session_id:
            headers["Mcp-Session-Id"] = self.session_id
        req = urllib.request.Request(URL, data=data, headers=headers, method="POST")
        try:
            with urllib.request.urlopen(req, timeout=180) as resp:
                sid = resp.headers.get("Mcp-Session-Id")
                if sid:
                    self.session_id = sid
                raw = resp.read()
                if resp.status == 202 or not raw:
                    return {"accepted": True, "status": resp.status}
                return parse_body(raw, resp.headers.get_content_type() or "")
        except urllib.error.HTTPError as e:
            raw = e.read()
            return {"http_error": e.code, "body": parse_body(raw, "application/json")}

    def initialize(self):
        res = self.rpc(
            "initialize",
            {
                "protocolVersion": "2025-03-26",
                "capabilities": {},
                "clientInfo": {"name": "lakeside-mcp-smoke", "version": "1.0"},
            },
        )
        self.rpc("notifications/initialized", {}, notify=True)
        return res

    def tools_list(self):
        return self.rpc("tools/list", {"cursor": ""} if False else {})

    def call_tool(self, name, arguments):
        return self.rpc("tools/call", {"name": name, "arguments": arguments})

    def call_meta(self, tool, arguments):
        """Call a tool through the call_tool meta-tool."""
        return self.rpc(
            "tools/call",
            {
                "name": "call_tool",
                "arguments": {"tool_name": tool, "arguments": arguments},
            },
        )


def unwrap(res):
    """Extract result payload from JSON-RPC / MCP envelopes."""
    if not isinstance(res, dict):
        return res
    if "error" in res:
        return res
    result = res.get("result", res)
    if isinstance(result, dict) and "content" in result:
        texts = []
        for item in result.get("content", []):
            if isinstance(item, dict) and item.get("type") == "text":
                texts.append(item.get("text", ""))
            elif isinstance(item, dict):
                texts.append(json.dumps(item)[:2000])
        joined = "\n".join(texts)
        try:
            return json.loads(joined)
        except json.JSONDecodeError:
            return {
                "text": joined[:8000],
                "structured": result.get("structuredContent"),
            }
    if isinstance(result, dict) and "structuredContent" in result:
        return result["structuredContent"]
    return result


def discovery():
    m = Mcp()
    init = m.initialize()
    print("=== initialize ===")
    print(json.dumps(init, ensure_ascii=False)[:3000])
    print(f"session: {m.session_id}")
    print("=== tools/list ===")
    tools = m.tools_list()
    print(json.dumps(tools, ensure_ascii=False)[:6000])
    print("=== list_toolsets ===")
    ts = unwrap(m.call_tool("list_toolsets", {}))
    print(json.dumps(ts, ensure_ascii=False)[:12000])
    names = []
    if isinstance(ts, dict):
        for key in ("toolsets", "result", "tools"):
            v = ts.get(key)
            if isinstance(v, list):
                names = v
                break
    print("=== describe known toolsets (schemas) ===")
    wanted = [
        "EditorToolset",
        "AgentSkillToolset",
        "SceneCaptureToolset",
        "PerfToolset",
        "AutomationTestToolset",
    ]
    described = {}
    for w in wanted:
        d = unwrap(
            m.call_tool(
                "describe_toolsets", {"toolset_names": [w], "include_schemas": True}
            )
        )
        described[w] = d
        s = json.dumps(d, ensure_ascii=False)
        print(f"--- {w} ({len(s)} chars) ---")
        print(s[:8000])
    out = {
        "initialize": init,
        "tools_list": tools,
        "list_toolsets": ts,
        "described": described,
    }
    p = ROOT / "mcp_discovery.json"
    p.write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"saved {p}")


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    cmd = sys.argv[1]
    m = Mcp()
    init = m.initialize()
    print("session:", m.session_id)
    print(
        "init serverInfo:",
        json.dumps((init.get("result") or {}).get("serverInfo"), ensure_ascii=False),
    )
    meta = (init.get("result") or {}).get("_meta")
    if meta:
        print("init _meta:", json.dumps(meta, ensure_ascii=False)[:1500])
    if cmd == "discovery":
        discovery()
    elif cmd == "call":
        tool = sys.argv[2]
        args = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
        # Names like Toolset.Tool go through the call_tool meta-tool when tool search is on.
        if "." in tool:
            ts_name, _, tn = tool.rpartition(".")
            payload = {"toolset_name": ts_name, "tool_name": tn, "arguments": args}
        else:
            payload = {"tool_name": tool, "arguments": args}
        res = m.call_tool("call_tool", payload)
        print(json.dumps(unwrap(res), ensure_ascii=False, indent=1)[:20000])
    elif cmd == "names":
        res2 = unwrap(m.call_tool("list_toolsets", {}))
        text = res2.get("text", "") if isinstance(res2, dict) else str(res2)
        names = [
            ln[2:].split(":", 1)[0].strip()
            for ln in text.splitlines()
            if ln.startswith("- ")
        ]
        print(f"TOOLSET COUNT: {len(names)}")
        for n in names:
            print(n)
    elif cmd == "describe":
        keys = [a.lower() for a in sys.argv[2:]]
        res2 = unwrap(m.call_tool("list_toolsets", {}))
        text = res2.get("text", "") if isinstance(res2, dict) else str(res2)
        all_names = [
            ln[2:].split(":", 1)[0].strip()
            for ln in text.splitlines()
            if ln.startswith("- ")
        ]
        wanted = [n for n in all_names if any(k in n.lower() for k in keys)]
        print(f"MATCHED {len(wanted)}: {wanted}")
        d = unwrap(
            m.call_tool(
                "describe_toolsets", {"toolset_names": wanted, "include_schemas": True}
            )
        )
        p = ROOT / "mcp_describe.json"
        p.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")
        print(f"saved {p}")

        def walk_tools(node):
            if isinstance(node, dict):
                if isinstance(node.get("name"), str) and (
                    "inputSchema" in node or "description" in node
                ):
                    yield node
                for v in node.values():
                    yield from walk_tools(v)
            elif isinstance(node, list):
                for item in node:
                    yield from walk_tools(item)

        seen = set()
        for tool in walk_tools(d):
            nm = tool.get("name", "")
            if nm in seen:
                continue
            seen.add(nm)
            schema = tool.get("inputSchema") or {}
            props = (
                list((schema.get("properties") or {}).keys())
                if isinstance(schema, dict)
                else []
            )
            req = (schema.get("required") or []) if isinstance(schema, dict) else []
            desc = str(tool.get("description", ""))[:90].replace(chr(10), " ")
            print(f"TOOL {nm} | required={req} | props={props} | {desc}")
        if not seen:
            print(json.dumps(d, ensure_ascii=False)[:10000])
    elif cmd == "tools":
        wanted = sys.argv[2:]
        d = unwrap(
            m.call_tool(
                "describe_toolsets", {"toolset_names": wanted, "include_schemas": True}
            )
        )
        p = ROOT / "mcp_tools.json"
        p.write_text(json.dumps(d, ensure_ascii=False, indent=1), encoding="utf-8")
        print(f"saved {p}")

        def walk_tools(node):
            if isinstance(node, dict):
                if isinstance(node.get("name"), str) and (
                    "inputSchema" in node or "description" in node
                ):
                    yield node
                for v in node.values():
                    yield from walk_tools(v)
            elif isinstance(node, list):
                for item in node:
                    yield from walk_tools(item)

        seen = set()
        for tool in walk_tools(d):
            nm = tool.get("name", "")
            if nm in seen:
                continue
            seen.add(nm)
            schema = tool.get("inputSchema") or {}
            props = (
                list((schema.get("properties") or {}).keys())
                if isinstance(schema, dict)
                else []
            )
            req = (schema.get("required") or []) if isinstance(schema, dict) else []
            desc = str(tool.get("description", ""))[:80].replace(chr(10), " ")
            print(f"TOOL {nm} | required={req} | props={props} | {desc}")
        errs = d.get("errors") if isinstance(d, dict) else None
        if errs:
            print(f"ERRORS: {json.dumps(errs, ensure_ascii=False)[:1500]}")
        if not seen:
            print(json.dumps(d, ensure_ascii=False)[:8000])
    elif cmd == "shot":
        import base64

        tool = sys.argv[2]
        args = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
        label = sys.argv[4] if len(sys.argv) > 4 else "shot"
        if "." in tool:
            ts_name, _, tn = tool.rpartition(".")
            payload = {"toolset_name": ts_name, "tool_name": tn, "arguments": args}
        else:
            payload = {"tool_name": tool, "arguments": args}
        res = m.rpc(
            "tools/call",
            {"name": "call_tool", "arguments": payload},
        )
        result = (res.get("result") or {}) if isinstance(res, dict) else {}
        saved = []
        for item in result.get("content", []) or []:
            if (
                isinstance(item, dict)
                and item.get("type") == "image"
                and item.get("data")
            ):
                out = ROOT / f"smoke_{label}.png"
                out.write_bytes(base64.b64decode(item["data"]))
                saved.append(str(out))
        print(
            json.dumps(
                {
                    "saved": saved,
                    "content_types": [
                        i.get("type")
                        for i in (result.get("content") or [])
                        if isinstance(i, dict)
                    ],
                },
                ensure_ascii=False,
            )
        )
        print(json.dumps(unwrap(res), ensure_ascii=False)[:3000])
    elif cmd == "raw":
        print(
            json.dumps(
                m.rpc(
                    sys.argv[2], json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
                ),
                ensure_ascii=False,
            )[:12000]
        )
    else:
        print(f"unknown command: {cmd}")
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
