#!/usr/bin/env python3
"""Python comparator for bench/jsonschema: stdlib-only JSON Schema subset validator, RFC 6902 diff/apply and the ten
benchmark queries as native code.

Usage: baseline.py <verify|validate|patch|query|validate-lib|patch-lib> <fixture-dir>

The validator compiles the schema into closures (type, enum, const, numeric bounds, multipleOf, string lengths in code
points, pattern, array and object keywords, oneOf/anyOf/allOf/not and local $ref). The -lib actions run the optional
third-party jsonschema (Draft7Validator) and jsonpatch packages instead, when they are importable.
"""
import hashlib
import json
import re
import sys
import time

QUERIES = 10


def is_num(x):
    return isinstance(x, (int, float)) and not isinstance(x, bool)


def same(a, b):
    """JSON equality: numbers by value, booleans never equal numbers."""
    if is_num(a) and is_num(b):
        return a == b
    if type(a) is not type(b):
        return False
    if isinstance(a, dict):
        return len(a) == len(b) and all(k in b and same(v, b[k]) for k, v in a.items())
    if isinstance(a, list):
        return len(a) == len(b) and all(same(x, y) for x, y in zip(a, b))
    return a == b


def exact(a, b):
    """Exact equality for round-trip checks: also separates int from float."""
    if type(a) is not type(b):
        return False
    if isinstance(a, dict):
        return len(a) == len(b) and all(k in b and exact(v, b[k]) for k, v in a.items())
    if isinstance(a, list):
        return len(a) == len(b) and all(exact(x, y) for x, y in zip(a, b))
    return a == b


TYPES = {
    "null": lambda x: x is None,
    "boolean": lambda x: isinstance(x, bool),
    "integer": lambda x: (isinstance(x, int) and not isinstance(x, bool)) or (isinstance(x, float) and x.is_integer()),
    "number": is_num,
    "string": lambda x: isinstance(x, str),
    "array": lambda x: isinstance(x, list),
    "object": lambda x: isinstance(x, dict),
}


class Compiler:
    def __init__(self, root):
        self.root = root
        self.refs = {}

    def ref(self, r):
        if r not in self.refs:
            self.refs[r] = None
            node = self.root
            for tok in r[2:].split("/"):
                node = node[tok.replace("~1", "/").replace("~0", "~")]
            self.refs[r] = self.compile(node)
        return self.refs[r]

    def compile(self, s):
        if s is True:
            return lambda x: True
        if s is False:
            return lambda x: False
        checks = []
        add = checks.append
        if "$ref" in s:
            r = s["$ref"]
            add(lambda x, r=r: self.ref(r)(x))
        if "type" in s:
            ts = [TYPES[t] for t in (s["type"] if isinstance(s["type"], list) else [s["type"]])]
            add(lambda x, ts=ts: any(t(x) for t in ts))
        if "enum" in s:
            vals = s["enum"]
            add(lambda x, vals=vals: any(same(x, v) for v in vals))
        if "const" in s:
            c = s["const"]
            add(lambda x, c=c: same(x, c))
        if "minimum" in s:
            m = s["minimum"]
            add(lambda x, m=m: not is_num(x) or x >= m)
        if "maximum" in s:
            m = s["maximum"]
            add(lambda x, m=m: not is_num(x) or x <= m)
        if "exclusiveMinimum" in s:
            m = s["exclusiveMinimum"]
            add(lambda x, m=m: not is_num(x) or x > m)
        if "exclusiveMaximum" in s:
            m = s["exclusiveMaximum"]
            add(lambda x, m=m: not is_num(x) or x < m)
        if "multipleOf" in s:
            m = s["multipleOf"]
            add(lambda x, m=m: not is_num(x) or float(x / m).is_integer())
        if "minLength" in s:
            n = s["minLength"]
            add(lambda x, n=n: not isinstance(x, str) or len(x) >= n)
        if "maxLength" in s:
            n = s["maxLength"]
            add(lambda x, n=n: not isinstance(x, str) or len(x) <= n)
        if "pattern" in s:
            rx = re.compile(s["pattern"])
            add(lambda x, rx=rx: not isinstance(x, str) or rx.search(x) is not None)
        if "minItems" in s:
            n = s["minItems"]
            add(lambda x, n=n: not isinstance(x, list) or len(x) >= n)
        if "maxItems" in s:
            n = s["maxItems"]
            add(lambda x, n=n: not isinstance(x, list) or len(x) <= n)
        if s.get("uniqueItems") is True:
            add(lambda x: not isinstance(x, list) or all(not same(x[i], x[j]) for i in range(len(x)) for j in range(i + 1, len(x))))
        if "items" in s:
            f = self.compile(s["items"])
            add(lambda x, f=f: not isinstance(x, list) or all(f(e) for e in x))
        if "required" in s:
            req = s["required"]
            add(lambda x, req=req: not isinstance(x, dict) or all(k in x for k in req))
        if "properties" in s or "additionalProperties" in s:
            props = {k: self.compile(v) for k, v in s.get("properties", {}).items()}
            addl = self.compile(s["additionalProperties"]) if "additionalProperties" in s else None

            def obj(x, props=props, addl=addl):
                if not isinstance(x, dict):
                    return True
                for k, v in x.items():
                    f = props.get(k)
                    if f is not None:
                        if not f(v):
                            return False
                    elif addl is not None and not addl(v):
                        return False
                return True
            add(obj)
        for kw, mode in (("allOf", 0), ("anyOf", 1), ("oneOf", 2)):
            if kw in s:
                fs = [self.compile(t) for t in s[kw]]
                if mode == 0:
                    add(lambda x, fs=fs: all(f(x) for f in fs))
                elif mode == 1:
                    add(lambda x, fs=fs: any(f(x) for f in fs))
                else:
                    add(lambda x, fs=fs: sum(1 for f in fs if f(x)) == 1)
        if "not" in s:
            f = self.compile(s["not"])
            add(lambda x, f=f: not f(x))

        def run(x):
            for c in checks:
                if not c(x):
                    return False
            return True
        return run


def esc(tok):
    return tok.replace("~", "~0").replace("/", "~1")


def diff(a, b, path, ops):
    if isinstance(a, dict) and isinstance(b, dict):
        for k in a:
            if k not in b:
                ops.append({"op": "remove", "path": path + "/" + esc(k)})
        for k, v in b.items():
            if k not in a:
                ops.append({"op": "add", "path": path + "/" + esc(k), "value": v})
            else:
                diff(a[k], v, path + "/" + esc(k), ops)
    elif isinstance(a, list) and isinstance(b, list):
        n = min(len(a), len(b))
        for i in range(n):
            diff(a[i], b[i], path + "/" + str(i), ops)
        for i in range(n, len(b)):
            ops.append({"op": "add", "path": path + "/" + str(i), "value": b[i]})
        for i in range(len(a) - 1, n - 1, -1):
            ops.append({"op": "remove", "path": path + "/" + str(i)})
    elif not exact(a, b):
        ops.append({"op": "replace", "path": path, "value": b})


def deep_copy(x):
    if isinstance(x, dict):
        return {k: deep_copy(v) for k, v in x.items()}
    if isinstance(x, list):
        return [deep_copy(v) for v in x]
    return x


def walk(doc, toks):
    for t in toks:
        doc = doc[int(t)] if isinstance(doc, list) else doc[t]
    return doc


def apply_patch(doc, ops):
    doc = deep_copy(doc)
    for op in ops:
        toks = [t.replace("~1", "/").replace("~0", "~") for t in op["path"].split("/")[1:]]
        kind = op["op"]
        if kind in ("move", "copy"):
            ftoks = [t.replace("~1", "/").replace("~0", "~") for t in op["from"].split("/")[1:]]
            val = deep_copy(walk(doc, ftoks))
            if kind == "move":
                parent = walk(doc, ftoks[:-1])
                del parent[int(ftoks[-1]) if isinstance(parent, list) else ftoks[-1]]
            kind, op = "add", {"value": val}
        if kind == "test":
            if not same(walk(doc, toks), op["value"]):
                raise ValueError("test failed")
            continue
        if not toks:
            if kind == "remove":
                raise ValueError("cannot remove the root")
            doc = deep_copy(op["value"])
            continue
        parent = walk(doc, toks[:-1])
        last = toks[-1]
        if isinstance(parent, list):
            if kind == "add":
                parent.insert(len(parent) if last == "-" else int(last), deep_copy(op["value"]))
            elif kind == "remove":
                del parent[int(last)]
            else:
                parent[int(last)] = deep_copy(op["value"])
        else:
            if kind == "remove":
                del parent[last]
            elif kind == "replace" and last not in parent:
                raise KeyError(last)
            else:
                parent[last] = deep_copy(op["value"])
    return doc


def field(x, k):
    return x.get(k) if isinstance(x, dict) else None


def query(d, i):
    items = field(d, "items")
    if i == 0:
        if not isinstance(items, list):
            return None
        return [v for v in (field(it, "sku") for it in items if is_num(field(it, "qty")) and field(it, "qty") > 2) if v is not None]
    if i == 1:
        return sum(q for q in (field(it, "qty") for it in items) if q is not None)
    if i == 2:
        return field(field(d, "customer"), "email")
    if i == 3:
        ps = [p for p in (field(it, "price") for it in items) if p is not None]
        return max(ps) if ps else None
    if i == 4:
        return len(items)
    if i == 5:
        s = sorted(items, key=lambda it: field(it, "price"))
        return field(s[0], "sku") if s else None
    if i == 6:
        return {"id": field(d, "id"), "n": len(items), "vip": field(field(d, "customer"), "vip")}
    if i == 7:
        return sum(1 for it in items if is_num(field(it, "price")) and field(it, "price") >= 10
                   and is_num(field(it, "qty")) and field(it, "qty") < 5)
    if i == 8:
        tags = field(d, "tags") or []
        return any(same(t, "gift") for t in tags)
    if field(d, "status") != "paid":
        return False
    t = field(d, "total")
    return (t > 100) if is_num(t) else None


def canon(x, out):
    if x is None:
        out.append("null")
    elif x is True:
        out.append("true")
    elif x is False:
        out.append("false")
    elif isinstance(x, int):
        out.append(str(x))
    elif isinstance(x, float):
        out.append(str(int(x)) if x.is_integer() and abs(x) < 9e15 else repr(x))
    elif isinstance(x, str):
        out.append(json.dumps(x, ensure_ascii=False))
    elif isinstance(x, list):
        out.append("[")
        for i, v in enumerate(x):
            if i:
                out.append(",")
            canon(v, out)
        out.append("]")
    else:
        out.append("{")
        for i, k in enumerate(sorted(x)):
            if i:
                out.append(",")
            out.append(json.dumps(k, ensure_ascii=False))
            out.append(":")
            canon(x[k], out)
        out.append("}")


def digest(values):
    out = []
    for v in values:
        canon(v, out)
        out.append("\n")
    return hashlib.sha256("".join(out).encode()).hexdigest()


def load(path):
    with open(path, encoding="utf-8") as f:
        return [json.loads(line) for line in f if line.strip()]


def run_validate(schema, orders):
    check = Compiler(schema).compile(schema)
    return "".join("1" if check(o) else "0" for o in orders)


def run_validate_lib(schema, orders):
    import jsonschema
    v = jsonschema.Draft7Validator(schema)
    return "".join("1" if v.is_valid(o) else "0" for o in orders)


def run_patch(pairs):
    out = []
    for a, b in pairs:
        ops = []
        diff(a, b, "", ops)
        r = apply_patch(a, ops)
        if not exact(r, b):
            raise SystemExit("round trip mismatch")
        out.append(r)
    return out


def run_patch_lib(pairs):
    import jsonpatch
    out = []
    for a, b in pairs:
        r = jsonpatch.apply_patch(a, jsonpatch.make_patch(a, b))
        if not same(r, b):
            raise SystemExit("round trip mismatch")
        out.append(r)
    return out


def run_query(orders):
    return [query(d, i) for d in orders[:2000] for i in range(QUERIES)]


def main():
    action, d = sys.argv[1], sys.argv[2]
    with open(d + "/schema.json", encoding="utf-8") as f:
        schema = json.load(f)
    orders = load(d + "/orders.jsonl")
    pairs = load(d + "/pairs.jsonl") if action in ("patch", "patch-lib", "verify") else []
    t0 = time.perf_counter_ns()
    if action == "validate":
        run_validate(schema, orders)
    elif action == "validate-lib":
        run_validate_lib(schema, orders)
    elif action == "patch":
        run_patch(pairs)
    elif action == "patch-lib":
        run_patch_lib(pairs)
    elif action == "query":
        run_query(orders)
    else:
        v = run_validate(schema, orders)
        p = run_patch(pairs)
        q = run_query(orders)
        print("validate %d %s" % (v.count("1"), hashlib.sha256(v.encode()).hexdigest()))
        print("patch %d %s" % (len(p), digest(p)))
        print("query %d %s" % (len(q), digest(q)))
        return
    print("%.3f" % ((time.perf_counter_ns() - t0) / 1e6))


if __name__ == "__main__":
    main()
