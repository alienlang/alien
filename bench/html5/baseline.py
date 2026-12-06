#!/usr/bin/env python3
"""Python 3 baseline for bench/html5: parse, 200 querySelectorAll queries, and allowlist sanitize + serialize.

Tokenizes with the standard library html.parser (character references decoded by convert_charrefs) and builds the
same arena DOM as baseline.c over the benchmark document profile, with a right-to-left CSS selector matcher and
the allowlist rules of exp.html5_sanitize. Usage: baseline.py <dir> <parse|query|sanitize> <verify|time>
"""
import re
import sys
import time
from html.parser import HTMLParser

K_DOC, K_ELEM, K_TEXT, K_COMMENT, K_DOCTYPE = range(5)
VOIDS = set("area base br col embed hr img input link meta source track wbr param keygen".split())
RAWTEXT = {"script", "style", "iframe"}
ALLOW_TAGS = set(("a abbr acronym address article aside b bdi bdo big blockquote br caption center cite code col "
                  "colgroup data dd del details dfn div dl dt em figcaption figure footer h1 h2 h3 h4 h5 h6 header "
                  "hgroup hr i img ins kbd li main mark nav ol p picture pre q rp rt ruby s samp section small span "
                  "strike strong sub summary sup table tbody td tfoot th thead time tr tt u ul var wbr").split())
FORBID_TAGS = set(("script style iframe frame frameset object embed applet noscript noembed noframes template svg "
                   "math xmp plaintext title textarea select head base link meta param").split())
ALLOW_ATTRS = set(("abbr align alt cite class colspan datetime dir headers height href hreflang id lang rel reversed "
                   "rowspan scope span src start title type valign value width").split())
URL_ATTRS = set(("href src cite action formaction background poster longdesc lowsrc data codebase xlink:href ping "
                 "manifest dynsrc").split())
WS = " \t\n\r\f"


class Node:
    __slots__ = ("kind", "tag", "parent", "children", "attrs", "data", "esib", "nelem")

    def __init__(self, kind, tag=None, attrs=None, data=None):
        self.kind, self.tag, self.parent, self.children = kind, tag, None, []
        self.attrs, self.data, self.esib, self.nelem = attrs, data, 0, 0


class Builder(HTMLParser):
    """Tree builder for the benchmark profile: void elements, explicit end tags, raw text from html.parser."""

    def __init__(self, frag):
        super().__init__(convert_charrefs=True)
        self.frag = frag
        self.root = Node(K_DOC)
        self.stack = [self.root]

    def handle_decl(self, decl):
        if not self.frag:
            parts = decl.split()
            name = parts[1].lower() if len(parts) > 1 else ""
            self._append(self.root, Node(K_DOCTYPE, data=name))

    def _append(self, parent, node):
        node.parent = parent
        parent.children.append(node)

    def handle_starttag(self, tag, attrs):
        if self.frag and tag in ("html", "head", "body"):
            return
        seen = {}
        for name, value in attrs:
            if name not in seen:
                seen[name] = "" if value is None else value
        el = Node(K_ELEM, tag, list(seen.items()))
        self._append(self.stack[-1], el)
        if tag not in VOIDS:
            self.stack.append(el)

    def handle_startendtag(self, tag, attrs):
        self.handle_starttag(tag, attrs)
        if tag not in VOIDS and not (self.frag and tag in ("html", "head", "body")):
            self.handle_endtag(tag)

    def handle_endtag(self, tag):
        if self.frag and tag in ("html", "head", "body"):
            return
        for q in range(len(self.stack) - 1, 0, -1):
            if self.stack[q].tag == tag:
                del self.stack[q:]
                break

    def handle_data(self, data):
        if not data:
            return
        parent = self.stack[-1]
        if parent.children and parent.children[-1].kind == K_TEXT:
            parent.children[-1].data += data
        else:
            self._append(parent, Node(K_TEXT, data=data))

    def handle_comment(self, data):
        self._append(self.stack[-1], Node(K_COMMENT, data=data))


def parse(src, frag):
    b = Builder(frag)
    b.feed(src)
    b.close()
    elems = []
    stack = [b.root]
    while stack:
        n = stack.pop()
        k = 0
        for c in n.children:
            if c.kind == K_ELEM:
                k += 1
                c.esib = k
        n.nelem = k
        for c in reversed(n.children):
            if c.kind == K_ELEM:
                stack.append(c)
        if n.kind == K_ELEM:
            elems.append(n)
    return b.root, elems


ESC_TEXT = str.maketrans({"&": "&amp;", "<": "&lt;", ">": "&gt;", "\u00a0": "&nbsp;"})
ESC_ATTR = str.maketrans({"&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "\u00a0": "&nbsp;"})


def serialize(root, out):
    stack = [(root, 0)]
    while stack:
        n, i = stack.pop()
        if i < len(n.children):
            stack.append((n, i + 1))
            c = n.children[i]
            if c.kind == K_ELEM:
                out.append("<" + c.tag)
                for name, value in c.attrs:
                    out.append(" " + name + '="' + value.translate(ESC_ATTR) + '"')
                out.append(">")
                if c.tag not in VOIDS:
                    stack.append((c, 0))
            elif c.kind == K_TEXT:
                out.append(c.data if n.kind == K_ELEM and n.tag in RAWTEXT else c.data.translate(ESC_TEXT))
            elif c.kind == K_COMMENT:
                out.append("<!--" + c.data + "-->")
            else:
                out.append("<!DOCTYPE " + c.data + ">")
        elif n.kind == K_ELEM:
            out.append("</" + n.tag + ">")


# ---------- selectors ----------
def ident_end(q, i):
    while i < len(q) and (q[i].isalnum() or q[i] in "-_" or ord(q[i]) >= 128):
        i += 1
    return i


def parse_anb(q, i):
    while q[i] == " ":
        i += 1
    if q.startswith("odd", i):
        return 2, 1, i + 3
    if q.startswith("even", i):
        return 2, 0, i + 4
    sign = 1
    if q[i] == "-":
        sign, i = -1, i + 1
    elif q[i] == "+":
        i += 1
    j = i
    while i < len(q) and q[i].isdigit():
        i += 1
    v = int(q[j:i]) if i > j else None
    a = b = 0
    if i < len(q) and q[i] == "n":
        a = sign * v if v is not None else sign
        i += 1
        while q[i] == " ":
            i += 1
        if q[i] in "+-":
            s2 = -1 if q[i] == "-" else 1
            i += 1
            while q[i] == " ":
                i += 1
            j = i
            while q[i].isdigit():
                i += 1
            b = s2 * int(q[j:i])
    else:
        b = sign * (v or 0)
    while q[i] == " ":
        i += 1
    return a, b, i


def parse_compound(q, i):
    out = []
    if i < len(q) and q[i] == "*":
        i += 1
    elif i < len(q) and q[i].isalpha():
        e = ident_end(q, i)
        out.append(("tag", q[i:e]))
        i = e
    while i < len(q) and q[i] in "#.[:":
        s, i = parse_simple(q, i)
        out.append(s)
    return out, i


def parse_simple(q, i):
    c = q[i]
    if c in "#.":
        e = ident_end(q, i + 1)
        return ("id" if c == "#" else "class", q[i + 1:e]), e
    if c == "[":
        e = ident_end(q, i + 1)
        name = q[i + 1:e]
        i = e
        if q[i] == "]":
            return ("attr", name, 0, ""), i + 1
        op = {"=": 1, "~": 2, "|": 3, "^": 4, "$": 5, "*": 6}[q[i]]
        i += 1 if op == 1 else 2
        qc = q[i]
        e = q.index(qc, i + 1)
        val = q[i + 1:e]
        i = e + 1
        while q[i] == " ":
            i += 1
        return ("attr", name, op, val), i + 1
    e = ident_end(q, i + 1)
    nm = q[i + 1:e]
    i = e
    if nm in ("first-child", "last-child", "only-child", "empty", "first-of-type", "last-of-type"):
        return (nm,), i
    if nm == "not":
        inner, i = parse_compound(q, i + 1)
        return ("not", inner), i + 1
    a, b, i = parse_anb(q, i + 1)
    return (nm, a, b), i + 1


def parse_selector(q):
    out = []
    i = 0
    while True:
        parts, combs = [], []
        while q[i] == " ":
            i += 1
        c, i = parse_compound(q, i)
        parts.append(c)
        while True:
            j = i
            while j < len(q) and q[j] == " ":
                j += 1
            if j >= len(q) or q[j] == ",":
                i = j
                break
            cb = 0
            if q[j] in ">+~":
                cb = ">+~".index(q[j]) + 1
                j += 1
            while q[j] == " ":
                j += 1
            combs.append(cb)
            c, i = parse_compound(q, j)
            parts.append(c)
        out.append((parts[::-1], combs[::-1]))
        if i < len(q) and q[i] == ",":
            i += 1
            continue
        return out


def attr_get(e, name):
    for n, v in e.attrs:
        if n == name:
            return v
    return None


HTML_WS = re.compile("[ \t\n\r\f]+")


def has_token(v, w):
    return w in HTML_WS.split(v)


def prev_elem(e):
    sib = e.parent.children
    k = sib.index(e) - 1
    while k >= 0 and sib[k].kind != K_ELEM:
        k -= 1
    return sib[k] if k >= 0 else None


def parent_elem(e):
    p = e.parent
    return p if p is not None and p.kind == K_ELEM else None


def nth_ok(a, b, i):
    if a == 0:
        return i == b
    if a > 0:
        return i >= b and (i - b) % a == 0
    return i <= b and (b - i) % (-a) == 0


def type_pos(e):
    sib = [c for c in e.parent.children if c.kind == K_ELEM and c.tag == e.tag]
    return sib.index(e) + 1, len(sib)


def match_simple(s, e):
    k = s[0]
    if k == "tag":
        return e.tag == s[1]
    if k == "id":
        return attr_get(e, "id") == s[1]
    if k == "class":
        v = attr_get(e, "class")
        return v is not None and has_token(v, s[1])
    if k == "attr":
        v = attr_get(e, s[1])
        if v is None:
            return False
        op, w = s[2], s[3]
        if op == 0:
            return True
        if op == 1:
            return v == w
        if op == 2:
            return bool(w) and has_token(v, w)
        if op == 3:
            return v == w or v.startswith(w + "-")
        if op == 4:
            return bool(w) and v.startswith(w)
        if op == 5:
            return bool(w) and v.endswith(w)
        return bool(w) and w in v
    cnt = e.parent.nelem
    if k == "first-child":
        return e.esib == 1
    if k == "last-child":
        return e.esib == cnt
    if k == "only-child":
        return cnt == 1
    if k == "empty":
        return not any(c.kind in (K_ELEM, K_TEXT) for c in e.children)
    if k == "first-of-type":
        return type_pos(e)[0] == 1
    if k == "last-of-type":
        i, c = type_pos(e)
        return i == c
    if k == "nth-child":
        return nth_ok(s[1], s[2], e.esib)
    if k == "nth-last-child":
        return nth_ok(s[1], s[2], cnt - e.esib + 1)
    if k == "nth-of-type":
        return nth_ok(s[1], s[2], type_pos(e)[0])
    if k == "nth-last-of-type":
        i, c = type_pos(e)
        return nth_ok(s[1], s[2], c - i + 1)
    if k == "not":
        return not all(match_simple(x, e) for x in s[1])
    return False


def match_from(cx, k, e):
    parts, combs = cx
    for s in parts[k]:
        if not match_simple(s, e):
            return False
    if k == len(parts) - 1:
        return True
    c = combs[k]
    if c == 0:
        a = parent_elem(e)
        while a is not None:
            if match_from(cx, k + 1, a):
                return True
            a = parent_elem(a)
        return False
    if c == 1:
        a = parent_elem(e)
        return a is not None and match_from(cx, k + 1, a)
    if c == 2:
        a = prev_elem(e)
        return a is not None and match_from(cx, k + 1, a)
    a = prev_elem(e)
    while a is not None:
        if match_from(cx, k + 1, a):
            return True
        a = prev_elem(a)
    return False


def query(elems, sel, lines):
    idx = [i for i, e in enumerate(elems) if any(match_from(cx, 0, e) for cx in sel)]
    if lines is not None:
        lines.append(str(len(idx)) + ":" + ",".join(map(str, idx)))
    return len(idx)


# ---------- sanitizer ----------
def url_safe(v):
    t = v.replace("\t", "").replace("\n", "").replace("\r", "")
    a = 0
    while a < len(t) and ord(t[a]) <= 32:
        a += 1
    if a >= len(t) or not ("a" <= t[a].lower() <= "z"):
        return True
    e = a
    while e < len(t) and (("a" <= t[e].lower() <= "z") or t[e].isdigit() and t[e] < "\x80" or t[e] in "+-."):
        e += 1
    if e >= len(t) or t[e] != ":":
        return True
    return t[a:e].lower() in ("http", "https", "mailto")


def sanitize(root, out):
    stack = [(root, 0)]
    while stack:
        n, i = stack.pop()
        if i < len(n.children):
            stack.append((n, i + 1))
            c = n.children[i]
            if c.kind == K_ELEM:
                if c.tag in FORBID_TAGS:
                    continue
                if c.tag in ALLOW_TAGS:
                    out.append("<" + c.tag)
                    for name, value in c.attrs:
                        if name[:2].lower() == "on" or name not in ALLOW_ATTRS:
                            continue
                        if name in URL_ATTRS and not url_safe(value):
                            continue
                        out.append(" " + name + '="' + value.translate(ESC_ATTR) + '"')
                    out.append(">")
                if c.tag not in VOIDS:
                    stack.append((c, 0))
            elif c.kind == K_TEXT:
                out.append(c.data.translate(ESC_TEXT))
        elif n.kind == K_ELEM and n.tag in ALLOW_TAGS and n.tag not in VOIDS:
            out.append("</" + n.tag + ">")


def main():
    d, wl, mode = sys.argv[1], sys.argv[2], sys.argv[3]
    with open(d + "/doc.html", encoding="utf-8") as f:
        src = f.read()
    verify = mode == "verify"
    if wl == "parse":
        if verify:
            out = []
            serialize(parse(src, False)[0], out)
            with open(d + "/python-parse.out", "w", encoding="utf-8", newline="") as f:
                f.write("".join(out))
            return
        t0 = time.perf_counter()
        acc = 0
        for _ in range(3):
            acc += len(parse(src, False)[1])
        if acc > 0:
            print("%.3f" % ((time.perf_counter() - t0) * 1000 / 3))
    elif wl == "query":
        root, elems = parse(src, False)
        with open(d + "/queries.txt", encoding="utf-8") as f:
            sels = [parse_selector(line) for line in f.read().rstrip("\n").split("\n")]
        if verify:
            lines = []
            for s in sels:
                query(elems, s, lines)
            with open(d + "/python-query.out", "w", encoding="utf-8", newline="") as f:
                f.write("\n".join(lines))
            return
        t0 = time.perf_counter()
        acc = sum(query(elems, s, None) for s in sels)
        if acc > 0:
            print("%.3f" % ((time.perf_counter() - t0) * 1000))
    else:
        if verify:
            out = []
            sanitize(parse(src, True)[0], out)
            with open(d + "/python-sanitize.out", "w", encoding="utf-8", newline="") as f:
                f.write("".join(out))
            return
        t0 = time.perf_counter()
        acc = 0
        for _ in range(3):
            out = []
            sanitize(parse(src, True)[0], out)
            acc += len("".join(out))
        if acc > 0:
            print("%.3f" % ((time.perf_counter() - t0) * 1000 / 3))


if __name__ == "__main__":
    main()
