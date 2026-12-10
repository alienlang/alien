#!/usr/bin/env python3
"""Python stdlib RFC 9535 JSONPath comparator (json.loads + real query parser & AST evaluator)."""
import json
import os
import sys

NOTHING = object()


class Parser:
    def __init__(self, src: str):
        self.s = src
        self.n = len(src)
        self.i = 0

    def skip_ws(self):
        s, n, i = self.s, self.n, self.i
        while i < n and s[i] in " \t\n\r":
            i += 1
        self.i = i

    def peek(self):
        return self.s[self.i] if self.i < self.n else ""

    def parse_name(self):
        start = self.i
        s, n = self.s, self.n
        while self.i < n and (s[self.i].isalnum() or s[self.i] == "_"):
            self.i += 1
        return s[start:self.i]

    def parse_str(self):
        q = self.s[self.i]
        self.i += 1
        out = []
        while self.i < self.n and self.s[self.i] != q:
            if self.s[self.i] == "\\":
                self.i += 1
            out.append(self.s[self.i])
            self.i += 1
        self.i += 1
        return "".join(out)

    def parse_num(self):
        start = self.i
        if self.peek() == "-":
            self.i += 1
        while self.i < self.n and self.s[self.i].isdigit():
            self.i += 1
        is_f = False
        if self.peek() == ".":
            is_f = True
            self.i += 1
            while self.i < self.n and self.s[self.i].isdigit():
                self.i += 1
        txt = self.s[start:self.i]
        return float(txt) if is_f else int(txt)

    def parse_primary(self):
        self.skip_ws()
        c = self.peek()
        if c in "@$":
            rel = c == "@"
            self.i += 1
            return ("q", rel, self.parse_segs())
        if c in "'\"":
            return ("lit", self.parse_str())
        if c == "-" or c.isdigit():
            return ("lit", self.parse_num())
        if self.s.startswith("true", self.i):
            self.i += 4
            return ("lit", True)
        if self.s.startswith("false", self.i):
            self.i += 5
            return ("lit", False)
        if self.s.startswith("null", self.i):
            self.i += 4
            return ("lit", None)
        raise ValueError(f"bad primary at {self.i}")

    def parse_basic(self):
        self.skip_ws()
        if self.peek() == "!":
            self.i += 1
            return ("not", self.parse_basic())
        if self.peek() == "(":
            self.i += 1
            e = self.parse_or()
            self.skip_ws()
            self.i += 1
            return e
        l = self.parse_primary()
        self.skip_ws()
        for op in ("==", "!=", "<=", ">=", "<", ">"):
            if self.s.startswith(op, self.i):
                self.i += len(op)
                return ("cmp", op, l, self.parse_primary())
        return ("exists", l)

    def parse_and(self):
        xs = [self.parse_basic()]
        while True:
            self.skip_ws()
            if self.s.startswith("&&", self.i):
                self.i += 2
                xs.append(self.parse_basic())
            else:
                break
        return xs[0] if len(xs) == 1 else ("and", xs)

    def parse_or(self):
        xs = [self.parse_and()]
        while True:
            self.skip_ws()
            if self.s.startswith("||", self.i):
                self.i += 2
                xs.append(self.parse_and())
            else:
                break
        return xs[0] if len(xs) == 1 else ("or", xs)

    def parse_int_opt(self):
        self.skip_ws()
        c = self.peek()
        if c == "-" or c.isdigit():
            return self.parse_num()
        return None

    def parse_bracket(self):
        self.i += 1
        sels = []
        while True:
            self.skip_ws()
            c = self.peek()
            if c in "'\"":
                sels.append(("name", self.parse_str()))
            elif c == "*":
                self.i += 1
                sels.append(("wild",))
            elif c == "?":
                self.i += 1
                sels.append(("filter", self.parse_or()))
            else:
                st = self.parse_int_opt()
                self.skip_ws()
                if self.peek() == ":":
                    self.i += 1
                    en = self.parse_int_opt()
                    self.skip_ws()
                    sp = 1
                    if self.peek() == ":":
                        self.i += 1
                        v = self.parse_int_opt()
                        if v is not None:
                            sp = v
                    sels.append(("slice", st, en, sp))
                else:
                    sels.append(("idx", st))
            self.skip_ws()
            if self.peek() == ",":
                self.i += 1
                continue
            if self.peek() == "]":
                self.i += 1
                break
            raise ValueError(f"bad bracket at {self.i}")
        return sels

    def parse_segs(self):
        segs = []
        while self.i < self.n:
            if self.s.startswith("..", self.i):
                self.i += 2
                if self.peek() == "[":
                    segs.append((True, self.parse_bracket()))
                elif self.peek() == "*":
                    self.i += 1
                    segs.append((True, [("wild",)]))
                else:
                    segs.append((True, [("name", self.parse_name())]))
            elif self.peek() == ".":
                self.i += 1
                if self.peek() == "*":
                    self.i += 1
                    segs.append((False, [("wild",)]))
                else:
                    segs.append((False, [("name", self.parse_name())]))
            elif self.peek() == "[":
                segs.append((False, self.parse_bracket()))
            else:
                break
        return segs

    def parse(self):
        assert self.s[self.i] == "$"
        self.i += 1
        return self.parse_segs()


def eval_singular(q, cur, root):
    v = cur if q[1] else root
    for _, sels in q[2]:
        sel = sels[0]
        if sel[0] == "name":
            if isinstance(v, dict) and sel[1] in v:
                v = v[sel[1]]
            else:
                return NOTHING
        elif sel[0] == "idx":
            if isinstance(v, list):
                k = sel[1] + len(v) if sel[1] < 0 else sel[1]
                if 0 <= k < len(v):
                    v = v[k]
                else:
                    return NOTHING
            else:
                return NOTHING
    return v


def is_num(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def jp_eq(a, b):
    if a is NOTHING or b is NOTHING:
        return a is NOTHING and b is NOTHING
    if isinstance(a, bool) or isinstance(b, bool):
        return isinstance(a, bool) and isinstance(b, bool) and a == b
    if is_num(a) and is_num(b):
        return a == b
    return type(a) is type(b) and a == b


def eval_expr(e, cur, root):
    t = e[0]
    if t == "and":
        return all(eval_expr(x, cur, root) for x in e[1])
    if t == "or":
        return any(eval_expr(x, cur, root) for x in e[1])
    if t == "not":
        return not eval_expr(e[1], cur, root)
    if t == "exists":
        return eval_singular(e[1], cur, root) is not NOTHING
    if t == "cmp":
        _, op, l, r = e
        a = l[1] if l[0] == "lit" else eval_singular(l, cur, root)
        b = r[1] if r[0] == "lit" else eval_singular(r, cur, root)
        if op == "==":
            return jp_eq(a, b)
        if op == "!=":
            return not jp_eq(a, b)
        if a is NOTHING or b is NOTHING:
            return False
        if (is_num(a) and is_num(b)) or (isinstance(a, str) and isinstance(b, str)):
            if op == "<":
                return a < b
            if op == "<=":
                return a <= b
            if op == ">":
                return a > b
            if op == ">=":
                return a >= b
    return False


def apply_sel(sel, v, root, out):
    t = sel[0]
    if t == "name":
        if isinstance(v, dict) and sel[1] in v:
            out.append(v[sel[1]])
    elif t == "wild":
        if isinstance(v, list):
            out.extend(v)
        elif isinstance(v, dict):
            for k in sorted(v.keys()):
                out.append(v[k])
    elif t == "idx":
        if isinstance(v, list):
            k = sel[1] + len(v) if sel[1] < 0 else sel[1]
            if 0 <= k < len(v):
                out.append(v[k])
    elif t == "slice":
        if isinstance(v, list) and sel[3] != 0:
            out.extend(v[sel[1]:sel[2]:sel[3]])
    elif t == "filter":
        e = sel[1]
        if isinstance(v, list):
            for item in v:
                if eval_expr(e, item, root):
                    out.append(item)
        elif isinstance(v, dict):
            for k in sorted(v.keys()):
                if eval_expr(e, v[k], root):
                    out.append(v[k])


def visit_desc(sels, v, root, out):
    for sel in sels:
        apply_sel(sel, v, root, out)
    if isinstance(v, list):
        for item in v:
            visit_desc(sels, item, root, out)
    elif isinstance(v, dict):
        for k in sorted(v.keys()):
            visit_desc(sels, v[k], root, out)


def eval_query(segs, root):
    nodes = [root]
    for desc, sels in segs:
        nxt = []
        if desc:
            for nd in nodes:
                visit_desc(sels, nd, root, nxt)
        else:
            for nd in nodes:
                for sel in sels:
                    apply_sel(sel, nd, root, nxt)
        nodes = nxt
    return nodes


def emit_result(payload: bytes, verify_path):
    if verify_path is not None:
        with open(verify_path, "wb") as f:
            f.write(payload)
        return
    n = len(payload)
    sample = bytes(payload[(i * (n - 1)) // 63] for i in range(64)).hex()
    sys.stdout.write(f"{n}:{sample}\n")


def main():
    if len(sys.argv) < 3 or sys.argv[1] != "jsonpath":
        sys.stderr.write("usage: bench_jsonpath.py jsonpath DIR [VERIFY_PATH]\n")
        sys.exit(1)
    d = sys.argv[2]
    with open(os.path.join(d, "catalog.json"), "r", encoding="utf-8") as f:
        doc = json.load(f)
    with open(os.path.join(d, "jsonpath_queries.txt"), "r", encoding="utf-8") as f:
        qs = [ln.strip() for ln in f if ln.strip()]
    results = [eval_query(Parser(q).parse(), doc) for q in qs]
    out = json.dumps(results, separators=(",", ":"), sort_keys=True).encode("utf-8")
    emit_result(out, sys.argv[3] if len(sys.argv) > 3 else None)


if __name__ == "__main__":
    main()
