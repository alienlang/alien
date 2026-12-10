#!/usr/bin/env python3
"""Python stdlib GraphQL October 2021 parser + 12-rule validator + canonical printer comparator."""
import json
import os
import sys


def is_name_start(c: str) -> bool:
    return ("A" <= c <= "Z") or ("a" <= c <= "z") or c == "_"


def is_name_cont(c: str) -> bool:
    return is_name_start(c) or ("0" <= c <= "9")


class GqlParser:
    def __init__(self, src: str):
        self.s = src
        self.n = len(src)
        self.pos = 0

    def skip_ignored(self):
        s, n, pos = self.s, self.n, self.pos
        while pos < n:
            c = s[pos]
            if c in " \t\n\r,\ufeff":
                pos += 1
            elif c == "#":
                pos += 1
                while pos < n and s[pos] not in "\n\r":
                    pos += 1
            else:
                break
        self.pos = pos

    def peek(self):
        return self.s[self.pos] if self.pos < self.n else ""

    def kw(self, w: str) -> bool:
        if not self.s.startswith(w, self.pos):
            return False
        e = self.pos + len(w)
        return e >= self.n or not is_name_cont(self.s[e])

    def expect_ch(self, ch: str):
        assert self.peek() == ch, f"expected {ch} at {self.pos}"
        self.pos += 1
        self.skip_ignored()

    def expect_kw(self, w: str):
        assert self.kw(w), f"expected {w} at {self.pos}"
        self.pos += len(w)
        self.skip_ignored()

    def p_name(self) -> str:
        s, n = self.s, self.n
        start = self.pos
        assert start < n and is_name_start(s[start])
        pos = start + 1
        while pos < n and is_name_cont(s[pos]):
            pos += 1
        self.pos = pos
        self.skip_ignored()
        return s[start:pos]

    def p_string(self):
        s, n = self.s, self.n
        if s.startswith('"""', self.pos):
            self.pos += 3
            start = self.pos
            esc = False
            while self.pos < n:
                if s.startswith('\\"""', self.pos):
                    esc = True
                    self.pos += 4
                elif s.startswith('"""', self.pos):
                    break
                else:
                    self.pos += 1
            raw = s[start:self.pos]
            self.pos += 3
            self.skip_ignored()
            if esc:
                raw = raw.replace('\\"""', '"""')
            lines = raw.replace("\r\n", "\n").replace("\r", "\n").split("\n")
            cmin = None
            for ln in lines[1:]:
                ind = 0
                while ind < len(ln) and ln[ind] in " \t":
                    ind += 1
                if ind < len(ln) and (cmin is None or ind < cmin):
                    cmin = ind
            if cmin is not None:
                for i in range(1, len(lines)):
                    lines[i] = lines[i][cmin:]
            f, l = 0, len(lines) - 1
            while f <= l and all(ch in " \t" for ch in lines[f]):
                f += 1
            while l >= f and all(ch in " \t" for ch in lines[l]):
                l -= 1
            val = "" if f > l else "\n".join(lines[f:l + 1])
            return ("str", val, True)
        self.pos += 1
        start = self.pos
        esc = False
        while self.pos < n and s[self.pos] != '"':
            if s[self.pos] == "\\":
                esc = True
                self.pos += 2
            else:
                self.pos += 1
        val = json.loads(s[start - 1:self.pos + 1]) if esc else s[start:self.pos]
        self.pos += 1
        self.skip_ignored()
        return ("str", val, False)

    def p_number(self):
        s, n = self.s, self.n
        start = self.pos
        if s[self.pos] == "-":
            self.pos += 1
        while self.pos < n and s[self.pos].isdigit():
            self.pos += 1
        fl = False
        if self.pos < n and s[self.pos] == ".":
            fl = True
            self.pos += 1
            while self.pos < n and s[self.pos].isdigit():
                self.pos += 1
        if self.pos < n and s[self.pos] in "eE":
            fl = True
            self.pos += 1
            if self.pos < n and s[self.pos] in "+-":
                self.pos += 1
            while self.pos < n and s[self.pos].isdigit():
                self.pos += 1
        raw = s[start:self.pos]
        self.skip_ignored()
        return ("float" if fl else "int", raw)

    def p_value(self, is_const: bool):
        c = self.peek()
        if c == "[":
            self.pos += 1
            self.skip_ignored()
            items = []
            while self.peek() != "]":
                items.append(self.p_value(is_const))
            self.pos += 1
            self.skip_ignored()
            return ("list", items)
        if c == "{":
            self.pos += 1
            self.skip_ignored()
            fields = []
            while self.peek() != "}":
                nm = self.p_name()
                self.expect_ch(":")
                fields.append((nm, self.p_value(is_const)))
            self.pos += 1
            self.skip_ignored()
            return ("obj", fields)
        if c == "$":
            self.pos += 1
            self.skip_ignored()
            return ("var", self.p_name())
        if c == '"':
            return self.p_string()
        if c == "-" or (c and c.isdigit()):
            return self.p_number()
        nm = self.p_name()
        if nm == "true":
            return ("bool", True)
        if nm == "false":
            return ("bool", False)
        if nm == "null":
            return ("null",)
        return ("enum", nm)

    def p_args(self, is_const: bool):
        if self.peek() != "(":
            return []
        self.pos += 1
        self.skip_ignored()
        args = []
        while True:
            nm = self.p_name()
            self.expect_ch(":")
            args.append((nm, self.p_value(is_const)))
            if self.peek() == ")":
                self.pos += 1
                self.skip_ignored()
                return args

    def p_dirs(self, is_const: bool):
        dirs = []
        while self.peek() == "@":
            self.pos += 1
            self.skip_ignored()
            dirs.append((self.p_name(), self.p_args(is_const)))
        return dirs

    def p_type(self):
        if self.peek() == "[":
            self.pos += 1
            self.skip_ignored()
            t = ("list", self.p_type())
            self.expect_ch("]")
        else:
            t = ("named", self.p_name())
        if self.peek() == "!":
            self.pos += 1
            self.skip_ignored()
            t = ("nn", t)
        return t

    def p_selset(self):
        self.expect_ch("{")
        sels = []
        while True:
            if self.s.startswith("...", self.pos):
                self.pos += 3
                self.skip_ignored()
                if self.kw("on"):
                    self.pos += 2
                    self.skip_ignored()
                    on = self.p_name()
                    sels.append(("inline", on, self.p_dirs(False), self.p_selset()))
                elif self.peek() and is_name_start(self.peek()):
                    sels.append(("spread", self.p_name(), self.p_dirs(False)))
                else:
                    sels.append(("inline", "", self.p_dirs(False), self.p_selset()))
            else:
                n1 = self.p_name()
                if self.peek() == ":":
                    self.pos += 1
                    self.skip_ignored()
                    alias, name = n1, self.p_name()
                else:
                    alias, name = "", n1
                args = self.p_args(False)
                dirs = self.p_dirs(False)
                sub = self.p_selset() if self.peek() == "{" else None
                sels.append(("field", alias, name, args, dirs, sub))
            if self.peek() == "}":
                self.pos += 1
                self.skip_ignored()
                return sels

    def p_vardefs(self):
        if self.peek() != "(":
            return []
        self.pos += 1
        self.skip_ignored()
        vs = []
        while True:
            self.expect_ch("$")
            nm = self.p_name()
            self.expect_ch(":")
            ty = self.p_type()
            dv = None
            if self.peek() == "=":
                self.pos += 1
                self.skip_ignored()
                dv = self.p_value(True)
            vs.append((nm, ty, dv, self.p_dirs(True)))
            if self.peek() == ")":
                self.pos += 1
                self.skip_ignored()
                return vs

    def p_desc(self):
        return self.p_string() if self.peek() == '"' else None

    def p_input_block(self, ob: str, cb: str):
        if self.peek() != ob:
            return []
        self.pos += 1
        self.skip_ignored()
        items = []
        while True:
            desc = self.p_desc()
            nm = self.p_name()
            self.expect_ch(":")
            ty = self.p_type()
            dv = None
            if self.peek() == "=":
                self.pos += 1
                self.skip_ignored()
                dv = self.p_value(True)
            items.append((desc, nm, ty, dv, self.p_dirs(True)))
            if self.peek() == cb:
                self.pos += 1
                self.skip_ignored()
                return items

    def p_delimited(self, ch: str):
        if self.peek() == ch:
            self.pos += 1
            self.skip_ignored()
        out = [self.p_name()]
        while self.peek() == ch:
            self.pos += 1
            self.skip_ignored()
            out.append(self.p_name())
        return out

    def p_def(self):
        if self.peek() == "{":
            return ("op", "query", "", [], [], self.p_selset())
        desc = self.p_desc()
        ext = False
        if desc is None and self.kw("extend"):
            ext = True
            self.pos += 6
            self.skip_ignored()
        if desc is None and not ext and (self.kw("query") or self.kw("mutation") or self.kw("subscription")):
            op = self.p_name()
            nm = self.p_name() if (self.peek() and is_name_start(self.peek())) else ""
            return ("op", op, nm, self.p_vardefs(), self.p_dirs(False), self.p_selset())
        if desc is None and not ext and self.kw("fragment"):
            self.pos += 8
            self.skip_ignored()
            nm = self.p_name()
            self.expect_kw("on")
            return ("frag", nm, self.p_name(), self.p_dirs(False), self.p_selset())
        if self.kw("schema"):
            self.pos += 6
            self.skip_ignored()
            dirs = self.p_dirs(True)
            ops = []
            if self.peek() == "{":
                self.pos += 1
                self.skip_ignored()
                while True:
                    op = self.p_name()
                    self.expect_ch(":")
                    ops.append((op, self.p_name()))
                    if self.peek() == "}":
                        self.pos += 1
                        self.skip_ignored()
                        break
            return ("schema", ext, desc, dirs, ops)
        if self.kw("scalar"):
            self.pos += 6
            self.skip_ignored()
            return ("scalar", ext, desc, self.p_name(), self.p_dirs(True))
        if self.kw("type") or self.kw("interface"):
            iface = self.kw("interface")
            self.pos += 9 if iface else 4
            self.skip_ignored()
            nm = self.p_name()
            ifs = []
            if self.kw("implements"):
                self.pos += 10
                self.skip_ignored()
                ifs = self.p_delimited("&")
            dirs = self.p_dirs(True)
            fields = []
            if self.peek() == "{":
                self.pos += 1
                self.skip_ignored()
                while True:
                    fd = self.p_desc()
                    fn = self.p_name()
                    fa = self.p_input_block("(", ")")
                    self.expect_ch(":")
                    ft = self.p_type()
                    fields.append((fd, fn, fa, ft, self.p_dirs(True)))
                    if self.peek() == "}":
                        self.pos += 1
                        self.skip_ignored()
                        break
            return ("obj", ext, iface, desc, nm, ifs, dirs, fields)
        if self.kw("union"):
            self.pos += 5
            self.skip_ignored()
            nm = self.p_name()
            dirs = self.p_dirs(True)
            tys = []
            if self.peek() == "=":
                self.pos += 1
                self.skip_ignored()
                tys = self.p_delimited("|")
            return ("union", ext, desc, nm, dirs, tys)
        if self.kw("enum"):
            self.pos += 4
            self.skip_ignored()
            nm = self.p_name()
            dirs = self.p_dirs(True)
            vals = []
            if self.peek() == "{":
                self.pos += 1
                self.skip_ignored()
                while True:
                    vals.append((self.p_desc(), self.p_name(), self.p_dirs(True)))
                    if self.peek() == "}":
                        self.pos += 1
                        self.skip_ignored()
                        break
            return ("enum", ext, desc, nm, dirs, vals)
        if self.kw("input"):
            self.pos += 5
            self.skip_ignored()
            nm = self.p_name()
            return ("input", ext, desc, nm, self.p_dirs(True), self.p_input_block("{", "}"))
        if self.kw("directive"):
            self.pos += 9
            self.skip_ignored()
            self.expect_ch("@")
            nm = self.p_name()
            args = self.p_input_block("(", ")")
            rep = False
            if self.kw("repeatable"):
                rep = True
                self.pos += 10
                self.skip_ignored()
            self.expect_kw("on")
            return ("dir", desc, nm, args, rep, self.p_delimited("|"))
        raise ValueError(f"unexpected token at {self.pos}")

    def parse(self):
        self.skip_ignored()
        defs = []
        while self.pos < self.n:
            defs.append(self.p_def())
        return defs


def validate_graphql(defs) -> int:
    errs = 0
    frags = {}
    op_names = set()
    frag_names = set()
    uniq_dirs = {"include": True, "skip": True, "deprecated": True, "specifiedBy": True}
    op_count = 0

    def val_uses(v, uses):
        k = v[0]
        if k == "var":
            uses.append(v[1])
        elif k == "list":
            for x in v[1]:
                val_uses(x, uses)
        elif k == "obj":
            for _, fv in v[1]:
                val_uses(fv, uses)

    def args_uses(args, uses):
        for _, av in args:
            val_uses(av, uses)

    def dirs_uses(dirs, uses):
        for _, da in dirs:
            args_uses(da, uses)

    def sel_uses_spreads(sels, uses, spreads):
        st = [sels]
        while st:
            for s in st.pop():
                if s[0] == "spread":
                    spreads.append(s[1])
                    dirs_uses(s[2], uses)
                elif s[0] == "field":
                    args_uses(s[3], uses)
                    dirs_uses(s[4], uses)
                    if s[5]:
                        st.append(s[5])
                else:
                    dirs_uses(s[2], uses)
                    st.append(s[3])

    for d in defs:
        if d[0] == "dir":
            uniq_dirs[d[2]] = not d[4]
        elif d[0] == "op":
            op_count += 1
            if d[2]:
                if d[2] in op_names:
                    errs += 1
                else:
                    op_names.add(d[2])
        elif d[0] == "frag":
            if d[1] in frag_names:
                errs += 1
            else:
                frag_names.add(d[1])
            u, sp = [], []
            dirs_uses(d[3], u)
            sel_uses_spreads(d[4], u, sp)
            frags[d[1]] = (u, sp)

    if op_count > 1:
        for d in defs:
            if d[0] == "op" and not d[2]:
                errs += 1

    used_frags = set()
    for d in defs:
        if d[0] == "op":
            own_u, sp = [], []
            dirs_uses(d[4], own_u)
            sel_uses_spreads(d[5], own_u, sp)
            seen = set()
            st = list(sp)
            while st:
                f = st.pop()
                if f in seen:
                    continue
                seen.add(f)
                used_frags.add(f)
                if f in frags:
                    own_u.extend(frags[f][0])
                    st.extend(frags[f][1])
            vm = {}
            for vn, _, _, _ in d[3]:
                vm[vn] = vm.get(vn, 0) + 1
            for c in vm.values():
                if c > 1:
                    errs += 1
            for u in own_u:
                if u not in vm:
                    errs += 1
            uset = set(own_u)
            for vn, _, _, _ in d[3]:
                if vn not in uset:
                    errs += 1

    for d in defs:
        if d[0] in ("op", "frag"):
            sp = []
            sel_uses_spreads(d[-1], [], sp)
            for f in sp:
                if f not in frags:
                    errs += 1
        if d[0] == "frag" and d[1] not in used_frags:
            errs += 1

    state = {}
    for nm in frags:
        if nm in state:
            continue
        st = [[nm, frags[nm][1], 0]]
        state[nm] = 1
        while st:
            top = st[-1]
            if top[2] >= len(top[1]):
                state[top[0]] = 2
                st.pop()
                continue
            nxt = top[1][top[2]]
            top[2] += 1
            k = state.get(nxt, 0)
            if k == 1:
                errs += 1
            elif k == 0 and nxt in frags:
                state[nxt] = 1
                st.append([nxt, frags[nxt][1], 0])

    groups = {}

    def check_val(v):
        nonlocal errs
        if v[0] == "list":
            for x in v[1]:
                check_val(x)
        elif v[0] == "obj":
            if len(v[1]) > 1:
                s = set()
                for fn, _ in v[1]:
                    if fn in s:
                        errs += 1
                    else:
                        s.add(fn)
            for _, fv in v[1]:
                check_val(fv)

    def check_args(args):
        nonlocal errs
        if len(args) > 1:
            c = {}
            for an, _ in args:
                c[an] = c.get(an, 0) + 1
            for n in c.values():
                if n > 1:
                    errs += 1
        for _, av in args:
            check_val(av)

    def check_dirs(dirs, key):
        nonlocal errs
        if not dirs:
            return
        seen = groups.setdefault(key, set()) if key else set()
        for dn, da in dirs:
            if uniq_dirs.get(dn):
                if dn in seen:
                    errs += 1
                else:
                    seen.add(dn)
            check_args(da)

    def check_sels(sels):
        for s in sels:
            if s[0] == "field":
                check_args(s[3])
                check_dirs(s[4], "")
                if s[5]:
                    check_sels(s[5])
            elif s[0] == "spread":
                check_dirs(s[2], "")
            else:
                check_dirs(s[2], "")
                check_sels(s[3])

    for d in defs:
        k = d[0]
        if k == "op":
            for _, _, dv, vd in d[3]:
                if dv is not None:
                    check_val(dv)
                check_dirs(vd, "")
            check_dirs(d[4], "")
            check_sels(d[5])
        elif k == "frag":
            check_dirs(d[3], "")
            check_sels(d[4])
        elif k == "schema":
            check_dirs(d[3], "!schema")
        elif k in ("scalar", "union"):
            check_dirs(d[4], d[3])
        elif k == "obj":
            check_dirs(d[6], d[4])
            for _, _, fa, _, fd in d[7]:
                check_dirs(fd, "")
                for _, _, _, dv, ad in fa:
                    if dv is not None:
                        check_val(dv)
                    check_dirs(ad, "")
        elif k == "enum":
            check_dirs(d[4], d[3])
            for _, _, vd in d[5]:
                check_dirs(vd, "")
        elif k == "input":
            check_dirs(d[4], d[3])
            for _, _, _, dv, fd in d[5]:
                if dv is not None:
                    check_val(dv)
                check_dirs(fd, "")
        elif k == "dir":
            for _, _, _, dv, ad in d[3]:
                if dv is not None:
                    check_val(dv)
                check_dirs(ad, "")
    return errs


def print_graphql(defs) -> str:
    def ind(lvl):
        return "  " * lvl

    def p_block(v, lvl):
        esc = v.replace('"""', '\\"""')
        lines = esc.split("\n")
        single = len(lines) == 1
        lead_ok = (not single) and all((not l or l[0] in " \t") for l in lines[1:])
        last = esc[-1] if esc else ""
        force_trail = (last == '"' and not esc.endswith('\\"""')) or last == "\\"
        multi = (not single) or len(v) > 70 or force_trail or lead_ok or esc.endswith('\\"""')
        skip_lead = single and bool(v) and v[0] in " \t"
        lead = (multi and not skip_lead) or lead_ok
        trail = multi or force_trail
        pad = "\n" + ind(lvl)
        return '"""' + (pad if lead else "") + pad.join(lines) + (pad if trail else "") + '"""'

    def p_val(v, lvl):
        k = v[0]
        if k == "var":
            return "$" + v[1]
        if k in ("int", "float"):
            return v[1]
        if k == "str":
            return p_block(v[1], lvl) if v[2] else json.dumps(v[1], ensure_ascii=False)
        if k == "bool":
            return "true" if v[1] else "false"
        if k == "null":
            return "null"
        if k == "enum":
            return v[1]
        if k == "list":
            return "[" + ", ".join(p_val(x, lvl) for x in v[1]) + "]"
        return "{" + ", ".join(f"{fn}: {p_val(fv, lvl)}" for fn, fv in v[1]) + "}"

    def p_type(t):
        if t[0] == "named":
            return t[1]
        if t[0] == "list":
            return "[" + p_type(t[1]) + "]"
        return p_type(t[1]) + "!"

    def p_dirs(dirs, lvl):
        if not dirs:
            return ""
        out = []
        for dn, da in dirs:
            if da:
                out.append("@" + dn + "(" + ", ".join(f"{an}: {p_val(av, lvl)}" for an, av in da) + ")")
            else:
                out.append("@" + dn)
        return " " + " ".join(out)

    def p_desc(d, lvl):
        if d is None:
            return ""
        return (p_block(d[1], lvl) if d[2] else json.dumps(d[1], ensure_ascii=False)) + "\n" + ind(lvl)

    def p_input(a, lvl):
        desc, nm, ty, dv, dirs = a
        return p_desc(desc, lvl) + nm + ": " + p_type(ty) + (" = " + p_val(dv, lvl) if dv is not None else "") + p_dirs(dirs, lvl)

    def p_argdefs(args, lvl):
        if not args:
            return ""
        multi = any(a[0] is not None or (a[3] is not None and "\n" in p_val(a[3], 0)) or "\n" in p_dirs(a[4], 0) for a in args)
        if multi:
            return "(\n" + "\n".join(ind(lvl + 1) + p_input(a, lvl + 1) for a in args) + "\n" + ind(lvl) + ")"
        return "(" + ", ".join(p_input(a, lvl) for a in args) + ")"

    def p_selset(sels, lvl):
        pad = ind(lvl + 1)
        rows = []
        for s in sels:
            if s[0] == "spread":
                rows.append(pad + "..." + s[1] + p_dirs(s[2], lvl + 1))
            elif s[0] == "inline":
                rows.append(pad + "..." + (" on " + s[1] if s[1] else "") + p_dirs(s[2], lvl + 1) + " " + p_selset(s[3], lvl + 1))
            else:
                _, alias, nm, args, dirs, sub = s
                head = (alias + ": " if alias else "") + nm
                astr = ""
                if args:
                    one = "(" + ", ".join(f"{an}: {p_val(av, lvl + 1)}" for an, av in args) + ")"
                    if len(head) + len(one) > 80:
                        astr = "(\n" + "\n".join(ind(lvl + 2) + f"{an}: {p_val(av, lvl + 2)}" for an, av in args) + "\n" + pad + ")"
                    else:
                        astr = one
                rows.append(pad + head + astr + p_dirs(dirs, lvl + 1) + (" " + p_selset(sub, lvl + 1) if sub else ""))
        return "{\n" + "\n".join(rows) + "\n" + ind(lvl) + "}"

    def p_def(d, after_open):
        k = d[0]
        if k == "op":
            _, op, nm, vs, dirs, sel = d
            if op == "query" and not nm and not vs and not dirs and not after_open:
                return p_selset(sel, 0)
            vstr = "(" + ", ".join("$" + vn + ": " + p_type(vt) + (" = " + p_val(dv, 0) if dv is not None else "") + p_dirs(vd, 0) for vn, vt, dv, vd in vs) + ")" if vs else ""
            return op + (" " + nm + vstr if (nm or vstr) else "") + p_dirs(dirs, 0) + " " + p_selset(sel, 0)
        if k == "frag":
            return f"fragment {d[1]} on {d[2]}" + p_dirs(d[3], 0) + " " + p_selset(d[4], 0)
        if k == "schema":
            _, ext, desc, dirs, ops = d
            body = " {\n" + "\n".join(f"  {o}: {t}" for o, t in ops) + "\n}" if ops else ""
            return p_desc(desc, 0) + ("extend schema" if ext else "schema") + p_dirs(dirs, 0) + body
        if k == "scalar":
            return p_desc(d[2], 0) + ("extend scalar " if d[1] else "scalar ") + d[3] + p_dirs(d[4], 0)
        if k == "obj":
            _, ext, iface, desc, nm, ifs, dirs, fields = d
            kw = ("extend " if ext else "") + ("interface " if iface else "type ")
            body = " {\n" + "\n".join("  " + p_desc(fd, 1) + fn + p_argdefs(fa, 1) + ": " + p_type(ft) + p_dirs(fdr, 1) for fd, fn, fa, ft, fdr in fields) + "\n}" if fields else ""
            return p_desc(desc, 0) + kw + nm + (" implements " + " & ".join(ifs) if ifs else "") + p_dirs(dirs, 0) + body
        if k == "union":
            return p_desc(d[2], 0) + ("extend union " if d[1] else "union ") + d[3] + p_dirs(d[4], 0) + (" = " + " | ".join(d[5]) if d[5] else "")
        if k == "enum":
            body = " {\n" + "\n".join("  " + p_desc(vd, 1) + vn + p_dirs(vdr, 1) for vd, vn, vdr in d[5]) + "\n}" if d[5] else ""
            return p_desc(d[2], 0) + ("extend enum " if d[1] else "enum ") + d[3] + p_dirs(d[4], 0) + body
        if k == "input":
            body = " {\n" + "\n".join("  " + p_input(f, 1) for f in d[5]) + "\n}" if d[5] else ""
            return p_desc(d[2], 0) + ("extend input " if d[1] else "input ") + d[3] + p_dirs(d[4], 0) + body
        return p_desc(d[1], 0) + "directive @" + d[2] + p_argdefs(d[3], 0) + (" repeatable" if d[4] else "") + " on " + " | ".join(d[5])

    parts = []
    prev_open = False
    for d in defs:
        parts.append(p_def(d, prev_open))
        prev_open = (d[0] in ("schema", "obj", "enum", "input") and not d[-1])
    return "\n\n".join(parts)


def emit_result(payload: bytes, verify_path):
    if verify_path is not None:
        with open(verify_path, "wb") as f:
            f.write(payload)
        return
    n = len(payload)
    sample = bytes(payload[(i * (n - 1)) // 63] for i in range(64)).hex()
    sys.stdout.write(f"{n}:{sample}\n")


def main():
    if len(sys.argv) < 3 or sys.argv[1] != "graphql":
        sys.stderr.write("usage: bench_graphql.py graphql DIR [VERIFY_PATH]\n")
        sys.exit(1)
    with open(os.path.join(sys.argv[2], "graphql.txt"), "r", encoding="utf-8") as f:
        bundle = f.read()
    out = []
    for chunk in bundle.split("\x1e"):
        ast = GqlParser(chunk).parse()
        errs = validate_graphql(ast)
        out.append(str(errs))
        out.append(print_graphql(ast))
    emit_result(("\n".join(out) + "\n").encode("utf-8"), sys.argv[3] if len(sys.argv) > 3 else None)


if __name__ == "__main__":
    main()
