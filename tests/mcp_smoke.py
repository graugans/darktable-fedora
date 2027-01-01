#!/usr/bin/env python3
"""Drive the installed darktable-mcp over stdio and check its basic behavior."""
import json
import os
import subprocess
import sys
import tempfile

TIMEOUT = 60
REQUESTS = [
    ("initialize", {"protocolVersion": "2025-06-18", "capabilities": {},
                    "clientInfo": {"name": "smoke", "version": "0"}}),
    ("tools/list", {}),
    ("tools/call", {"name": "list_modules", "arguments": {}}),
    ("tools/call", {"name": "set_rating", "arguments": {"imgids": [1], "rating": 3}}),
]


def main():
    command = sys.argv[1:] or ["darktable-mcp", "--read-only"]
    messages = [{"jsonrpc": "2.0", "id": i, "method": m, "params": p}
                for i, (m, p) in enumerate(REQUESTS, 1)]
    messages.insert(1, {"jsonrpc": "2.0", "method": "notifications/initialized"})
    with tempfile.TemporaryDirectory() as home:
        proc = subprocess.run(
            command, input="".join(json.dumps(m) + "\n" for m in messages),
            env={**os.environ, "HOME": home}, capture_output=True, text=True, timeout=TIMEOUT)
    try:
        # Every stdout line must be JSON; json.loads raises if darktable logs there.
        replies = {r["id"]: r for r in map(json.loads, proc.stdout.splitlines())}
        assert proc.returncode == 0, f"exit status {proc.returncode}"
        assert replies[1]["result"]["serverInfo"]["name"] == "darktable-mcp"
        assert "list_modules" in [t["name"] for t in replies[2]["result"]["tools"]]
        modules = json.loads(replies[3]["result"]["content"][0]["text"])
        assert "exposure" in [m["operation"] for m in modules], "exposure module missing"
        refusal = replies[4]["result"]
        assert refusal["isError"] and "--read-only" in refusal["content"][0]["text"], refusal
    except Exception:
        print("stdout:", proc.stdout[:3000], "\nstderr:", proc.stderr[-3000:], file=sys.stderr)
        raise
    print(f"ok: MCP handshake, {len(modules)} modules, read-only refusal")


if __name__ == "__main__":
    main()
