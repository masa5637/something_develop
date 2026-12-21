"""Envia um lote de comandos ao FigCraft aberto (via figcraft-cli mcp --attach)."""
import json, subprocess, sys
CLI = "/Users/mac-mini-patrick/Developer/figcraft/target/release/figcraft-cli"

def call(tool, args):
    p = subprocess.Popen([CLI, "mcp", "--attach", "7979", "--timeout", "300"],
                         stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
    def send(m): p.stdin.write(json.dumps(m, ensure_ascii=False) + "\n"); p.stdin.flush()
    def recv(i):
        while True:
            line = p.stdout.readline()
            if not line: raise SystemExit("figcraft fechou")
            m = json.loads(line)
            if m.get("id") == i: return m
    send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "fc", "version": "1"}}})
    recv(1)
    send({"jsonrpc": "2.0", "method": "notifications/initialized"})
    send({"jsonrpc": "2.0", "id": 2, "method": "tools/call", "params": {"name": tool, "arguments": args}})
    r = recv(2)
    p.stdin.close(); p.terminate()
    if "error" in r: raise SystemExit(json.dumps(r["error"], ensure_ascii=False))
    res = r["result"]
    text = "".join(c.get("text", "") for c in res.get("content", []) if c.get("type") == "text")
    if res.get("isError"): raise SystemExit("ERRO: " + text)
    return json.loads(text) if text.strip().startswith(("[", "{")) else text

def batch(cmds, label="Batch"):
    return call("batch", {"commands": cmds, "label": label})

if __name__ == "__main__":
    print(json.dumps(batch(json.load(open(sys.argv[1]))), ensure_ascii=False)[:2000])
