#!/usr/bin/env python3
"""Один вызов инструмента Redot MCP с честным JSON (для строковых value).

Запуск: python3 tools/mcp_call.py <tool> '<json-аргументы>'
Пример: python3 tools/mcp_call.py resource_action '{"action":"modify","path":"res://a.tres","property":"shader","value":"res://b.gdshader"}'
Пакет: python3 tools/mcp_call.py --batch calls.json   (файл: [["scene_action", {...}], ...]; "-" — stdin)
Поднимает отдельный headless MCP-сервер, делает вызовы по порядку, на первой ошибке останавливается.
--each calls.json — то же, но каждый вызов в своём сервере. Нужно для уже существующих сцен:
в одном сервере вторая правка той же сцены берёт её из кеша, и выживает только последняя.
"""
import json
import subprocess
import sys

REDOT = "/home/wildbober/Redot/26.3/redot.linuxbsd.editor.x86_64"
PROJECT = "/home/wildbober/ForDanikProd"


def send(proc, msg):
    proc.stdin.write(json.dumps(msg, ensure_ascii=False) + "\n")
    proc.stdin.flush()


def read_response(proc, msg_id):
    for line in proc.stdout:
        line = line.strip()
        if not line.startswith("{"):
            continue
        try:
            data = json.loads(line)
        except json.JSONDecodeError:
            continue
        if data.get("id") == msg_id:
            return data
    raise RuntimeError("MCP-сервер закрылся без ответа")


def main():
    if len(sys.argv) != 3:
        print(__doc__)
        sys.exit(2)
    if sys.argv[1] in ("--batch", "--each"):
        src = sys.stdin.read() if sys.argv[2] == "-" else open(sys.argv[2], encoding="utf-8").read()
        calls = json.loads(src)
    else:
        calls = [[sys.argv[1], json.loads(sys.argv[2])]]
    if sys.argv[1] == "--each":
        for call in calls:
            run([call])
    else:
        run(calls)


def run(calls):
    proc = subprocess.Popen(
        [REDOT, "--headless", "--mcp-server", "--path", PROJECT],
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
        text=True, encoding="utf-8",
    )
    try:
        send(proc, {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
            "protocolVersion": "2024-11-05", "capabilities": {},
            "clientInfo": {"name": "mcp_call", "version": "1"}}})
        read_response(proc, 1)
        send(proc, {"jsonrpc": "2.0", "method": "notifications/initialized"})
        for msg_id, (tool, args) in enumerate(calls, start=2):
            send(proc, {"jsonrpc": "2.0", "id": msg_id, "method": "tools/call",
                        "params": {"name": tool, "arguments": args}})
            result = read_response(proc, msg_id)
            text = " | ".join(str(i.get("text", i)) for i in result.get("result", {}).get("content", []))
            label = f"{args.get('action', '')} {args.get('node_path', args.get('path', ''))} {args.get('property', args.get('node_name', ''))}"
            if "error" in result or result.get("result", {}).get("isError"):
                print(f"ERROR [{label}]:", result.get("error", text))
                sys.exit(1)
            print(f"[{label}] {text}")
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            proc.kill()


if __name__ == "__main__":
    main()
