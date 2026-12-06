"""CPython comparator for bench/json_web: standard library only (json, hmac, hashlib, base64, re).

Usage: python3 -I baseline.py WORK INPUT [VERIFY_FILE]. Python has no Ed25519 in its standard library,
so jwt-eddsa is not implemented here.
"""
import base64
import hashlib
import hmac
import json
import re
import sys
import time

NOW = 1767226000


def signature(buf):
    n = len(buf)
    acc = 0
    if n == 0:
        return 0
    for i in range(64):
        acc = (acc * 33 + buf[(i * (n - 1)) // 63]) % 2147483648
    return acc


def dumps(v):
    return json.dumps(v, ensure_ascii=False, separators=(",", ":"))


def json_roundtrip(text):
    return dumps(json.loads(text))


def keep_log(r):
    http = r.get("http")
    status = http.get("status", 0) if isinstance(http, dict) else 0
    lat = r.get("latency_ms")
    return (r.get("level") in ("warn", "error") or (isinstance(status, int) and status >= 500)
            or (isinstance(lat, float) and lat >= 950.0))


def jsonl_filter(text):
    out = []
    loads = json.loads
    for line in text.split("\n"):
        if line:
            rec = loads(line)
            if keep_log(rec):
                out.append(dumps(rec))
    return "\n".join(out) + "\n" if out else ""


VERSION_MSG = 'invalid or missing jsonrpc version (expected "2.0")'


def rpc_error(rid, code, message):
    return dumps({"jsonrpc": "2.0", "id": rid, "error": {"code": code, "message": message}})


def rpc_one(frame):
    """exp.jsonrpc frame validation for the fixture's shapes, then the method handler."""
    if not isinstance(frame, dict):
        return rpc_error(None, -32600, "JSON-RPC frame must be a JSON object")
    has_id = "id" in frame
    rid = frame.get("id")
    id_ok = rid is None or isinstance(rid, str) or (isinstance(rid, (int, float)) and not isinstance(rid, bool))
    safe = rid if id_ok else None
    if frame.get("jsonrpc") != "2.0":
        return rpc_error(safe, -32600, VERSION_MSG)
    if not id_ok:
        return rpc_error(None, -32600, "invalid id type (expected number, string, or null)")
    method = frame.get("method")
    if not isinstance(method, str):
        return rpc_error(safe, -32600, "method must be a string")
    p = frame.get("params")
    if method == "sum":
        reply = {"jsonrpc": "2.0", "id": safe, "result": sum(p)}
    elif method == "echo":
        reply = {"jsonrpc": "2.0", "id": safe, "result": p}
    elif method == "lower":
        reply = {"jsonrpc": "2.0", "id": safe, "result": p[0].lower()}
    elif method == "log":
        return None
    else:
        reply = {"jsonrpc": "2.0", "id": safe, "error": {"code": -32601, "message": "Method not found"}}
    return dumps(reply) if has_id else None


def rpc_lines(text):
    out = []
    for line in text.split("\n"):
        if not line:
            continue
        v = json.loads(line)
        if isinstance(v, list):
            rs = [r for r in (rpc_one(item) for item in v) if r is not None]
            if rs:
                out.append("[" + ",".join(rs) + "]")
        else:
            r = rpc_one(v)
            if r is not None:
                out.append(r)
    return "\n".join(out) + "\n" if out else ""


def sse_accumulate(text):
    """WHATWG SSE over LF-terminated lines, then OpenAI delta and tool-call accumulation."""
    content = []
    calls = {}
    done = False
    data = None
    events = []
    lines = text.split("\n")
    for line in lines[:-1]:
        if not line:
            if data is not None:
                events.append(data)
                data = None
            continue
        if line[0] == ":":
            continue
        c = line.find(":")
        field = line if c < 0 else line[:c]
        val = "" if c < 0 else line[c + 1:]
        if val[:1] == " ":
            val = val[1:]
        if field == "data":
            data = val if data is None else data + "\n" + val
    for d in events:
        if done:
            break
        if d.strip() == "[DONE]":
            done = True
            continue
        obj = json.loads(d)
        for ch in obj.get("choices") or []:
            delta = ch.get("delta")
            if not delta:
                continue
            piece = delta.get("content")
            if isinstance(piece, str):
                content.append(piece)
            for tc in delta.get("tool_calls") or []:
                idx = tc.get("index")
                idx = 0 if idx is None else idx
                slot = calls.get(idx)
                if slot is None:
                    slot = calls[idx] = {"id": "", "type": "function", "name": [], "args": []}
                if tc.get("id"):
                    slot["id"] = tc["id"]
                if tc.get("type"):
                    slot["type"] = tc["type"]
                fn = tc.get("function")
                if fn:
                    if fn.get("name"):
                        slot["name"].append(fn["name"])
                    if fn.get("arguments"):
                        slot["args"].append(fn["arguments"])
    if not done:
        raise ValueError("missing [DONE]")
    tools = []
    for i in sorted(calls):
        s = calls[i]
        name, args = "".join(s["name"]), "".join(s["args"])
        tools.append({"arguments": args, "function": {"arguments": args, "name": name}, "id": s["id"],
                      "index": i, "name": name, "type": s["type"]})
    return json.dumps({"content": "".join(content), "tool_calls": tools}, ensure_ascii=False,
                      separators=(",", ":"), sort_keys=True)


def b64u(b):
    return base64.urlsafe_b64encode(b).rstrip(b"=").decode("ascii")


def unb64u(s):
    return base64.urlsafe_b64decode(s + "=" * (-len(s) % 4))


def date_ok(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and abs(v) < 9007199254740992


def claims_ok(c):
    if not isinstance(c, dict):
        return False
    if "iss" in c and not isinstance(c["iss"], str):
        return False
    if "sub" in c and not isinstance(c["sub"], str):
        return False
    if "aud" in c and not (isinstance(c["aud"], str) or
                           (isinstance(c["aud"], list) and all(isinstance(x, str) for x in c["aud"]))):
        return False
    return all(date_ok(c[k]) for k in ("exp", "nbf", "iat") if k in c)


def jwt_hs256(text):
    lines = text.split("\n")
    key = bytes.fromhex(lines[0])
    header = b64u(b'{"alg":"HS256","typ":"JWT"}')
    out = []
    ok = 0
    for c in lines[2:20002]:
        if not c:
            continue
        if not claims_ok(json.loads(c)):
            raise ValueError("bad claims")
        signing = header + "." + b64u(c.encode())
        token = signing + "." + b64u(hmac.new(key, signing.encode(), hashlib.sha256).digest())
        out.append(token)
        parts = token.split(".")
        if len(parts) != 3:
            raise ValueError("segments")
        hdr = json.loads(unb64u(parts[0]))
        if hdr.get("alg") != "HS256" or "crit" in hdr or "b64" in hdr:
            raise ValueError("header")
        sig = unb64u(parts[2])
        mac = hmac.new(key, (parts[0] + "." + parts[1]).encode(), hashlib.sha256).digest()
        if not hmac.compare_digest(sig, mac):
            raise ValueError("signature")
        body = unb64u(parts[1]).decode()
        cl = json.loads(body)
        if not claims_ok(cl) or ("exp" in cl and not cl["exp"] > NOW) or ("nbf" in cl and cl["nbf"] > NOW):
            raise ValueError("claims")
        if body == c:
            ok += 1
    return "\n".join(out) + "\nverified " + str(ok) + "\n"


SEMVER = re.compile(r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)"
                    r"(?:-((?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*)(?:\.(?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*))*))?"
                    r"(?:\+([0-9a-zA-Z-]+(?:\.[0-9a-zA-Z-]+)*))?$")


def ident_key(s):
    """Numeric identifiers sort numerically and before alphanumerics, which sort by ASCII bytes."""
    return (0, len(s), s) if s.isdigit() else (1, 0, s)


def semver_key(v):
    if v[1] is None:
        return (v[0], 1, ())
    return (v[0], 0, tuple(ident_key(p) for p in v[1]))


def semver_sort(text):
    vs = []
    for line in text.split("\n"):
        if not line:
            continue
        m = SEMVER.match(line)
        if m is None or len(line) > 256:
            raise ValueError("bad version " + line)
        vs.append(((int(m.group(1)), int(m.group(2)), int(m.group(3))),
                   m.group(4).split(".") if m.group(4) else None, line))
    vs.sort(key=semver_key)
    return "\n".join(v[2] for v in vs) + "\n"


def glob_regex(p):
    """Glob to anchored regex: ** spans segments, * and ? stay inside one, braces alternate."""
    out = []
    i = 0
    depth = 0
    n = len(p)
    while i < n:
        c = p[i]
        if c == "*":
            if p[i + 1:i + 2] == "*":
                start = i == 0 or p[i - 1] == "/"
                if start and p[i + 2:i + 3] == "/":
                    out.append("(?:.*/)?")
                    i += 3
                    continue
                if start and i + 2 == n:
                    out.append(".*")
                    i += 2
                    continue
            out.append("[^/]*")
            i += 1
        elif c == "?":
            out.append("[^/]")
            i += 1
        elif c == "[":
            j = p.index("]", i + 2)
            body = p[i + 1:j]
            out.append("[" + ("^" + body[1:] if body.startswith("!") else body) + "]")
            i = j + 1
        elif c == "{":
            out.append("(?:")
            depth += 1
            i += 1
        elif c == "}" and depth:
            out.append(")")
            depth -= 1
            i += 1
        elif c == "," and depth:
            out.append("|")
            i += 1
        else:
            out.append(re.escape(c))
            i += 1
    return re.compile("".join(out) + r"\Z")


def glob_match(text):
    blank = text.index("\n\n")
    pats = text[:blank].split("\n")
    paths = [p for p in text[blank + 2:].split("\n") if p]
    out = []
    for p in pats:
        m = glob_regex(p).match
        out.append("".join("1" if m(x) else "0" for x in paths))
    return "\n".join(out) + "\n"


WORK = {"json": json_roundtrip, "sjson": json_roundtrip, "jsonl": jsonl_filter, "jsonrpc": rpc_lines, "sse": sse_accumulate,
        "jwt-hs256": jwt_hs256, "semver": semver_sort, "glob": glob_match}


def main():
    work, path = sys.argv[1], sys.argv[2]
    with open(path, encoding="utf-8") as f:
        text = f.read()
    t0 = time.perf_counter_ns()
    out = WORK[work](text).encode("utf-8")
    ns = time.perf_counter_ns() - t0
    if len(sys.argv) > 3:
        with open(sys.argv[3], "wb") as f:
            f.write(out)
    else:
        sys.stdout.write("%d:%d %d\n" % (len(out), signature(out), ns))


main()
