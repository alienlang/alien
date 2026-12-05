#!/usr/bin/env python3
"""Mini-Alien 4-workload benchmark implementation (Python 3.12 stdlib only).

CLI:
  mini_alien.py parse-audit <aln-file>
  mini_alien.py eval-symbolic <bench/workload_eval.aln>
  mini_alien.py parallel-batch <repo-root> <workers>
  mini_alien.py live-codegen <n-funcs> <iters-per-func>
"""

from __future__ import annotations

import concurrent.futures
import os
import re
import sys
from typing import Any


# ---------------------------------------------------------------------------
# Core S-Expression Representation & Interned Symbols
# ---------------------------------------------------------------------------

class Sym:
    """Interned case-insensitive Lisp symbol (identity-compared/hashed)."""
    __slots__ = ("name",)

    def __init__(self, name: str) -> None:
        self.name = name

    def __repr__(self) -> str:
        return self.name


class Vec:
    """Lisp vector literal #(...)."""
    __slots__ = ("elems",)

    def __init__(self, elems: list[Any]) -> None:
        self.elems = elems


class DottedList:
    """Improper dotted list (e1 ... ek . tail) with tail != nil."""
    __slots__ = ("elems", "tail")

    def __init__(self, elems: list[Any], tail: Any) -> None:
        self.elems = elems
        self.tail = tail


class Cons:
    """Runtime cons cell for O(1) car/cdr/cons in eval-symbolic."""
    __slots__ = ("car", "cdr")

    def __init__(self, car: Any, cdr: Any) -> None:
        self.car = car
        self.cdr = cdr


_SYM_TABLE: dict[str, Sym] = {}


def intern(name: str) -> Sym:
    sym = _SYM_TABLE.get(name)
    if sym is None:
        sym = Sym(name)
        _SYM_TABLE[name] = sym
    return sym


SYM_T = intern("t")
SYM_QUOTE = intern("quote")
SYM_DOT = intern(".")
SYM_DEFUN = intern("defun")
SYM_DEFUN_LOCAL = intern("defun-local")
SYM_DEF = intern("def")
SYM_DEF_LOCAL = intern("def-")
SYM_DEFVAR = intern("defvar")
SYM_EXPORT = intern("export")
SYM_IF = intern("if")
SYM_LET = intern("let")
SYM_LETSTAR = intern("let*")
SYM_AND = intern("and")
SYM_OR = intern("or")
SYM_COND = intern("cond")
SYM_CASE = intern("case")
SYM_LAMBDA = intern("lambda")
SYM_PROGN = intern("progn")
SYM_SETQ = intern("setq")
SYM_WHILE = intern("while")
SYM_CATCH_RETURN = intern("catch-return")
SYM_RETURN_VAL = intern("return-val")
SYM_VALUES = intern("values")
SYM_MV_LET = intern("mv-let")
SYM_BIND = intern("bind")
SYM_FUNCALL = intern("funcall")

# Exact Alien builtin table from SPEC.md
_BUILTIN_NAMES = (
    "cons car cdr cadr cddr caar cdar list null not pairp symbolp stringp "
    "numberp functionp eq equal append reverse length nth elt assoc member "
    "+ - * / mod < > <= >= = string-length string-ref substring "
    "string-append string-downcase char-code symbol-to-string "
    "string-to-symbol string-to-number number-to-string format-sexp "
    "parse-lisp format-program print print-err read-file write-file cli-args "
    "apply funcall error vec vec-ref vec-set vec-len vecp make-map map-get "
    "map-put map-del map-has map-len map-keys mapp bytes-byte bytes-u32 "
    "bytes-u64 bytes-concat bytes-patch-u32 bytes-write-file bytes-u32-at "
    "bytes-u64-at char-code-at string-eq-at string-find string-join "
    "xa-jit-call fx+ fx- fx* fx/ fxmod fx< fx> fx<= fx>= fx= fxand fxor "
    "fxxor fxshl fxshr spawn self pidp send recv recv-timeout monitor "
    "node-listen node-connect make-pid sys-argv sys-stat sys-mkdir "
    "sys-rename sys-unlink sys-time-ns sys-readdir sys-exec "
    "len at put str sym int cat sub byte get has del map"
).split()

AUDIT_BUILTINS: frozenset[Sym] = frozenset(intern(n) for n in _BUILTIN_NAMES)

_SPECIAL_NAMES = (
    "quote if let let* and or cond case lambda progn setq while "
    "catch-return return-val values mv-let bind defun defun-local def def- "
    "struct defvar export"
).split()

AUDIT_SPECIALS: frozenset[Sym] = frozenset(intern(n) for n in _SPECIAL_NAMES)


# ---------------------------------------------------------------------------
# Fast Iterative S-Expression Tokenizer, Parser, Node Counter & Formatter
# ---------------------------------------------------------------------------

_TOK_RE = re.compile(
    r'[ \t\n\r]+|;[^\n]*|(#\(|\(|\)|\'|"[^"\\]*(?:\\.[^"\\]*)*"|[^ \t\n\r();"\']+)',
    re.DOTALL,
)
_INT_RE = re.compile(r"-?[0-9]+")
_ESC_RE = re.compile(r"\\(.)", re.DOTALL)
_ESC_MAP = {"n": "\n", "t": "\t", "r": "\r", '"': '"', "\\": "\\"}
_MISSING = object()


def _unescape_match(m: re.Match[str]) -> str:
    ch = m.group(1)
    return _ESC_MAP.get(ch, ch)


def parse_lisp(src: str) -> list[Any]:
    """Iteratively parse all top-level S-expressions from Lisp source text."""
    sym_table = _SYM_TABLE
    sym_quote = SYM_QUOTE
    sym_dot = SYM_DOT
    int_fullmatch = _INT_RE.fullmatch
    esc_sub = _ESC_RE.sub
    unescape = _unescape_match
    missing = _MISSING

    # Local token cache for repeated atoms/integers/strings in this parse pass
    atom_cache: dict[str, Any] = {"nil": None, "NIL": None, "t": SYM_T, "T": SYM_T}
    cache_get = atom_cache.get

    cur_frame: list[Any] = []
    frames: list[list[Any]] = [cur_frame]
    kinds: list[int] = [0]
    quotes: list[int] = [0]
    qc = 0

    for tok in _TOK_RE.findall(src):
        if not tok:
            continue
        if tok == "(":
            quotes[-1] = qc
            cur_frame = []
            frames.append(cur_frame)
            kinds.append(0)
            quotes.append(0)
            qc = 0
            continue
        if tok == ")":
            if len(frames) == 1:
                raise ValueError("Unmatched ')'")
            items = frames.pop()
            kind = kinds.pop()
            quotes.pop()
            cur_frame = frames[-1]
            qc = quotes[-1]
            if kind == 1:
                val: Any = Vec(items)
            elif not items:
                val = None
            elif len(items) >= 3 and items[-2] is sym_dot:
                head_items = items[:-2]
                tail = items[-1]
                if tail is None:
                    val = head_items
                elif type(tail) is list:
                    val = head_items + tail
                elif type(tail) is DottedList:
                    val = DottedList(head_items + tail.elems, tail.tail)
                else:
                    val = DottedList(head_items, tail)
            else:
                val = items
        elif tok == "#(":
            quotes[-1] = qc
            cur_frame = []
            frames.append(cur_frame)
            kinds.append(1)
            quotes.append(0)
            qc = 0
            continue
        elif tok == "'":
            qc += 1
            continue
        else:
            val = cache_get(tok, missing)
            if val is missing:
                c0 = tok[0]
                if c0 == '"':
                    raw = tok[1:-1]
                    val = esc_sub(unescape, raw) if "\\" in raw else raw
                elif ("0" <= c0 <= "9" or (c0 == "-" and len(tok) > 1)) and int_fullmatch(tok):
                    val = int(tok)
                else:
                    low = tok.lower()
                    if low == "nil":
                        val = None
                    else:
                        val = sym_table.get(low)
                        if val is None:
                            val = Sym(low)
                            sym_table[low] = val
                atom_cache[tok] = val

        if qc:
            while qc:
                val = [sym_quote, val]
                qc -= 1
            quotes[-1] = 0
        cur_frame.append(val)

    if len(frames) != 1:
        raise ValueError("Unclosed '('")
    return cur_frame


def count_nodes(forms: list[Any]) -> int:
    """Representation-independent iterative AST node count (SPEC.md)."""
    total = 0
    stack: list[Any] = list(forms)
    pop = stack.pop
    extend = stack.extend
    append = stack.append
    while stack:
        node = pop()
        total += 1
        t = type(node)
        if t is list:
            extend(node)
        elif t is DottedList:
            extend(node.elems)
            append(node.tail)
        elif t is Vec:
            extend(node.elems)
    return total


def _escape_str(s: str) -> str:
    out = ['"']
    for ch in s:
        if ch == "\\":
            out.append("\\\\")
        elif ch == '"':
            out.append('\\"')
        elif ch == "\n":
            out.append("\\n")
        elif ch == "\t":
            out.append("\\t")
        elif ch == "\r":
            out.append("\\r")
        else:
            out.append(ch)
    out.append('"')
    return "".join(out)


def format_sexp(val: Any) -> str:
    """Format a runtime Lisp value to canonical S-expression text."""
    if val is None:
        return "nil"
    t = type(val)
    if t is Sym:
        return val.name
    if t is int:
        return str(val)
    if t is str:
        return _escape_str(val)
    if t is Cons:
        parts: list[str] = []
        cur: Any = val
        while type(cur) is Cons:
            parts.append(format_sexp(cur.car))
            cur = cur.cdr
        if cur is None:
            return "(" + " ".join(parts) + ")"
        return "(" + " ".join(parts) + " . " + format_sexp(cur) + ")"
    if t is Vec:
        return "#(" + " ".join(format_sexp(e) for e in val.elems) + ")"
    if t is list:
        return "(" + " ".join(format_sexp(e) for e in val) + ")"
    if t is DottedList:
        elems = " ".join(format_sexp(e) for e in val.elems)
        return f"({elems} . {format_sexp(val.tail)})"
    return str(val)


# ---------------------------------------------------------------------------
# Workload 1: Static Auditor (parse-audit)
# ---------------------------------------------------------------------------

_OP_BIND = 1
_OP_BIND_ONE = 2
_OP_UNBIND = 3


def audit_forms(forms: list[Any]) -> tuple[int, int, int, int]:
    """Run SPEC.md static audit over parsed top-level forms.

    Returns (defuns, forms_count, nodes_count, issues_count).
    """
    arities: dict[Sym, int] = {}
    globals_set: set[Sym] = set()
    defun_forms: list[list[Any]] = []

    sym_defun = SYM_DEFUN
    sym_defun_local = SYM_DEFUN_LOCAL
    sym_def = SYM_DEF
    sym_def_local = SYM_DEF_LOCAL
    sym_defvar = SYM_DEFVAR

    for form in forms:
        if type(form) is list and form:
            head = form[0]
            if head is sym_defun or head is sym_defun_local or head is sym_def or head is sym_def_local:
                if len(form) >= 3 and type(form[1]) is Sym:
                    params = form[2]
                    plen = len(params) if type(params) is list else 0
                    arities[form[1]] = plen
                    defun_forms.append(form)
            elif head is sym_defvar and len(form) >= 2 and type(form[1]) is Sym:
                globals_set.add(form[1])

    builtins = AUDIT_BUILTINS
    specials = AUDIT_SPECIALS
    sym_t = SYM_T
    sym_quote = SYM_QUOTE
    sym_let = SYM_LET
    sym_letstar = SYM_LETSTAR
    sym_lambda = SYM_LAMBDA
    sym_mv_let = SYM_MV_LET
    sym_bind = SYM_BIND
    sym_case = SYM_CASE
    sym_cond = SYM_COND
    sym_setq = SYM_SETQ

    issues = 0
    for df in defun_forms:
        params = df[2]
        bound: set[Sym] = set()
        if type(params) is list:
            for p in params:
                if type(p) is Sym:
                    bound.add(p)

        # Stack holds either an AST node or an internal (op, payload) tuple.
        stack: list[Any] = []
        body = df[3:]
        for i in range(len(body) - 1, -1, -1):
            stack.append(body[i])

        pop = stack.pop
        append = stack.append

        while stack:
            item = pop()
            t = type(item)
            if t is tuple:
                op, payload = item
                if op == _OP_BIND:
                    bound.update(payload)
                elif op == _OP_BIND_ONE:
                    bound.add(payload)
                else:
                    bound.difference_update(payload)
                continue

            if t is Sym:
                if (
                    item not in bound
                    and item not in arities
                    and item not in globals_set
                    and item not in builtins
                    and item is not sym_t
                ):
                    issues += 1
                continue

            if t is not list:
                continue

            head = item[0]
            if type(head) is not Sym:
                for i in range(len(item) - 1, -1, -1):
                    append(item[i])
                continue

            if head is sym_quote:
                continue

            if head is sym_let:
                bindings = item[1] if len(item) >= 2 else None
                b_body = item[2:]
                new_vars: list[Sym] = []
                rhss: list[Any] = []
                if type(bindings) is list:
                    seen_new: set[Sym] = set()
                    for b in bindings:
                        if type(b) is list and b:
                            v = b[0]
                            if len(b) >= 2:
                                rhss.append(b[1])
                            if type(v) is Sym and v not in bound and v not in seen_new:
                                seen_new.add(v)
                                new_vars.append(v)
                        elif type(b) is Sym and b not in bound and b not in seen_new:
                            seen_new.add(b)
                            new_vars.append(b)
                if new_vars:
                    append((_OP_UNBIND, new_vars))
                for i in range(len(b_body) - 1, -1, -1):
                    append(b_body[i])
                if new_vars:
                    append((_OP_BIND, new_vars))
                for i in range(len(rhss) - 1, -1, -1):
                    append(rhss[i])
                continue

            if head is sym_letstar:
                bindings = item[1] if len(item) >= 2 else None
                b_body = item[2:]
                steps: list[tuple[Sym | None, Any, bool]] = []
                all_new: list[Sym] = []
                if type(bindings) is list:
                    seen_new = set()
                    for b in bindings:
                        if type(b) is list and b:
                            v = b[0] if type(b[0]) is Sym else None
                            has_rhs = len(b) >= 2
                            rhs = b[1] if has_rhs else None
                            is_new = v is not None and v not in bound and v not in seen_new
                            if is_new:
                                seen_new.add(v)
                                all_new.append(v)
                            steps.append((v if is_new else None, rhs, has_rhs))
                        elif type(b) is Sym:
                            is_new = b not in bound and b not in seen_new
                            if is_new:
                                seen_new.add(b)
                                all_new.append(b)
                            steps.append((b if is_new else None, None, False))
                if all_new:
                    append((_OP_UNBIND, all_new))
                for i in range(len(b_body) - 1, -1, -1):
                    append(b_body[i])
                for i in range(len(steps) - 1, -1, -1):
                    nv, rhs, has_rhs = steps[i]
                    if nv is not None:
                        append((_OP_BIND_ONE, nv))
                    if has_rhs:
                        append(rhs)
                continue

            if head is sym_lambda:
                lparams = item[1] if len(item) >= 2 else None
                lbody = item[2:]
                new_vars = []
                if type(lparams) is list:
                    seen_new = set()
                    for p in lparams:
                        if type(p) is Sym and p not in bound and p not in seen_new:
                            seen_new.add(p)
                            new_vars.append(p)
                if new_vars:
                    append((_OP_UNBIND, new_vars))
                    bound.update(new_vars)
                for i in range(len(lbody) - 1, -1, -1):
                    append(lbody[i])
                continue

            if head is sym_mv_let or head is sym_bind:
                mvars = item[1] if len(item) >= 2 else None
                has_prod = len(item) >= 3
                prod = item[2] if has_prod else None
                mbody = item[3:]
                new_vars = []
                if type(mvars) is list:
                    seen_new = set()
                    for v in mvars:
                        if type(v) is Sym and v not in bound and v not in seen_new:
                            seen_new.add(v)
                            new_vars.append(v)
                if new_vars:
                    append((_OP_UNBIND, new_vars))
                for i in range(len(mbody) - 1, -1, -1):
                    append(mbody[i])
                if new_vars:
                    append((_OP_BIND, new_vars))
                if has_prod:
                    append(prod)
                continue

            if head is sym_case:
                for i in range(len(item) - 1, 1, -1):
                    clause = item[i]
                    if type(clause) is list:
                        for j in range(len(clause) - 1, 0, -1):
                            append(clause[j])
                if len(item) >= 2:
                    append(item[1])
                continue

            if head is sym_cond:
                for i in range(len(item) - 1, 0, -1):
                    clause = item[i]
                    if type(clause) is list:
                        for j in range(len(clause) - 1, -1, -1):
                            append(clause[j])
                continue

            if head is sym_setq:
                for i in range(len(item) - 1, 0, -1):
                    append(item[i])
                continue

            if head in specials:
                for i in range(len(item) - 1, 0, -1):
                    append(item[i])
                continue

            if head in bound:
                issues += 1
            elif head in arities:
                if len(item) - 1 != arities[head]:
                    issues += 1
            elif head not in builtins:
                issues += 1

            for i in range(len(item) - 1, 0, -1):
                append(item[i])

    return len(defun_forms), len(forms), count_nodes(forms), issues


def cmd_parse_audit(path: str) -> None:
    with open(path, "r", encoding="utf-8") as f:
        src = f.read()
    forms = parse_lisp(src)
    defuns, nforms, nodes, issues = audit_forms(forms)
    print(f"AUDIT defuns={defuns} forms={nforms} nodes={nodes} issues={issues}")


# ---------------------------------------------------------------------------
# Workload 2: TCO Symbolic Evaluator (eval-symbolic)
# ---------------------------------------------------------------------------

class PMap:
    """Persistent map using Baker's rerootable versioned dict (O(1) linear put/get/len)."""
    __slots__ = ("_data", "_diff", "_size")

    def __init__(self, data: dict[Any, Any], size: int) -> None:
        self._data: dict[Any, Any] | None = data
        self._diff: tuple[Any, Any, PMap] | None = None
        self._size = size

    def _reroot(self) -> dict[Any, Any]:
        if self._data is not None:
            return self._data
        path: list[PMap] = []
        cur: PMap = self
        while cur._data is None:
            path.append(cur)
            assert cur._diff is not None
            cur = cur._diff[2]
        data = cur._data
        for node in reversed(path):
            assert node._diff is not None
            key, old_val, parent = node._diff
            cur_val = data.get(key, _MISSING)
            if old_val is _MISSING:
                data.pop(key, None)
            else:
                data[key] = old_val
            parent._data = None
            parent._diff = (key, cur_val, node)
        self._data = data
        self._diff = None
        return data

    def get(self, key: Any) -> Any:
        data = self._data if self._data is not None else self._reroot()
        return data.get(key, None)

    def has(self, key: Any) -> bool:
        data = self._data if self._data is not None else self._reroot()
        return key in data

    def put(self, key: Any, val: Any) -> PMap:
        data = self._data if self._data is not None else self._reroot()
        old = data.get(key, _MISSING)
        data[key] = val
        new_size = self._size + (1 if old is _MISSING else 0)
        child = PMap(data, new_size)
        self._data = None
        self._diff = (key, old, child)
        return child

    def delete(self, key: Any) -> PMap:
        data = self._data if self._data is not None else self._reroot()
        if key not in data:
            return self
        old = data.pop(key)
        child = PMap(data, self._size - 1)
        self._data = None
        self._diff = (key, old, child)
        return child

    def keys_cons(self) -> Any:
        data = self._data if self._data is not None else self._reroot()
        res: Any = None
        for k in reversed(list(data.keys())):
            res = Cons(k, res)
        return res


class Closure:
    """First-class lexical closure (lambda or top-level defun)."""
    __slots__ = ("arity", "body", "env")

    def __init__(self, arity: int, body: Any, env: Any) -> None:
        self.arity = arity
        self.body = body
        self.env = env


def _to_runtime_val(node: Any) -> Any:
    """Convert a parsed S-expression datum into runtime Cons/atom representation."""
    t = type(node)
    if t is list:
        res: Any = None
        for i in range(len(node) - 1, -1, -1):
            res = Cons(_to_runtime_val(node[i]), res)
        return res
    if t is DottedList:
        res = _to_runtime_val(node.tail)
        for i in range(len(node.elems) - 1, -1, -1):
            res = Cons(_to_runtime_val(node.elems[i]), res)
        return res
    if t is Vec:
        return Vec([_to_runtime_val(e) for e in node.elems])
    return node


def _lisp_equal(a: Any, b: Any) -> bool:
    if a is b:
        return True
    ta = type(a)
    if ta is not type(b):
        return False
    if ta is int or ta is str:
        return a == b
    if ta is Cons:
        stack = [(a, b)]
        while stack:
            x, y = stack.pop()
            if x is y:
                continue
            tx = type(x)
            if tx is not type(y):
                return False
            if tx is Cons:
                stack.append((x.cdr, y.cdr))
                stack.append((x.car, y.car))
            elif tx is int or tx is str:
                if x != y:
                    return False
            elif tx is Vec:
                if len(x.elems) != len(y.elems):
                    return False
                for e1, e2 in zip(x.elems, y.elems):
                    stack.append((e1, e2))
            else:
                return False
        return True
    if ta is Vec:
        return len(a.elems) == len(b.elems) and all(
            _lisp_equal(e1, e2) for e1, e2 in zip(a.elems, b.elems)
        )
    return False


def _reverse_cons(xs: Any) -> Any:
    acc: Any = None
    cur = xs
    while type(cur) is Cons:
        acc = Cons(cur.car, acc)
        cur = cur.cdr
    return acc


def _append_cons(args: list[Any]) -> Any:
    if not args:
        return None
    res = args[-1]
    for i in range(len(args) - 2, -1, -1):
        items: list[Any] = []
        cur = args[i]
        while type(cur) is Cons:
            items.append(cur.car)
            cur = cur.cdr
        for j in range(len(items) - 1, -1, -1):
            res = Cons(items[j], res)
    return res


def _int_div(a: int, b: int) -> int:
    q, _ = divmod(abs(a), abs(b))
    return -q if (a < 0) ^ (b < 0) else q


def _int_mod(a: int, b: int) -> int:
    return a - _int_div(a, b) * b


def _make_builtins() -> dict[Sym, Any]:
    sym_t = SYM_T

    def b_cons(args: list[Any]) -> Any:
        return Cons(args[0], args[1])

    def b_car(args: list[Any]) -> Any:
        x = args[0]
        return None if x is None else x.car

    def b_cdr(args: list[Any]) -> Any:
        x = args[0]
        return None if x is None else x.cdr

    def b_cadr(args: list[Any]) -> Any:
        return args[0].cdr.car

    def b_cddr(args: list[Any]) -> Any:
        return args[0].cdr.cdr

    def b_caar(args: list[Any]) -> Any:
        return args[0].car.car

    def b_cdar(args: list[Any]) -> Any:
        return args[0].car.cdr

    def b_list(args: list[Any]) -> Any:
        res: Any = None
        for i in range(len(args) - 1, -1, -1):
            res = Cons(args[i], res)
        return res

    def b_null(args: list[Any]) -> Any:
        return sym_t if args[0] is None else None

    def b_pairp(args: list[Any]) -> Any:
        return sym_t if type(args[0]) is Cons else None

    def b_symbolp(args: list[Any]) -> Any:
        return sym_t if type(args[0]) is Sym else None

    def b_stringp(args: list[Any]) -> Any:
        return sym_t if type(args[0]) is str else None

    def b_numberp(args: list[Any]) -> Any:
        return sym_t if type(args[0]) is int else None

    def b_functionp(args: list[Any]) -> Any:
        a = args[0]
        return sym_t if (type(a) is Closure or callable(a)) else None

    def b_eq(args: list[Any]) -> Any:
        a, b = args[0], args[1]
        if a is b:
            return sym_t
        if type(a) is int and type(b) is int and a == b:
            return sym_t
        return None

    def b_equal(args: list[Any]) -> Any:
        return sym_t if _lisp_equal(args[0], args[1]) else None

    def b_reverse(args: list[Any]) -> Any:
        return _reverse_cons(args[0])

    def b_length(args: list[Any]) -> Any:
        cur = args[0]
        n = 0
        while type(cur) is Cons:
            n += 1
            cur = cur.cdr
        return n

    def b_nth(args: list[Any]) -> Any:
        idx = args[0]
        cur = args[1]
        while idx > 0 and type(cur) is Cons:
            cur = cur.cdr
            idx -= 1
        return cur.car if type(cur) is Cons else None

    def b_elt(args: list[Any]) -> Any:
        cur = args[0]
        idx = args[1]
        while idx > 0 and type(cur) is Cons:
            cur = cur.cdr
            idx -= 1
        return cur.car if type(cur) is Cons else None

    def b_assoc(args: list[Any]) -> Any:
        key, cur = args[0], args[1]
        while type(cur) is Cons:
            pair = cur.car
            if type(pair) is Cons and _lisp_equal(pair.car, key):
                return pair
            cur = cur.cdr
        return None

    def b_member(args: list[Any]) -> Any:
        key, cur = args[0], args[1]
        while type(cur) is Cons:
            if _lisp_equal(cur.car, key):
                return cur
            cur = cur.cdr
        return None

    def b_add(args: list[Any]) -> int:
        s = 0
        for x in args:
            s += x
        return s

    def b_sub(args: list[Any]) -> int:
        if len(args) == 1:
            return -args[0]
        r = args[0]
        for i in range(1, len(args)):
            r -= args[i]
        return r

    def b_mul(args: list[Any]) -> int:
        p = 1
        for x in args:
            p *= x
        return p

    def b_div(args: list[Any]) -> int:
        return _int_div(args[0], args[1])

    def b_mod(args: list[Any]) -> int:
        a, b = args[0], args[1]
        return a % b if a >= 0 and b > 0 else _int_mod(a, b)

    def b_lt(args: list[Any]) -> Any:
        return sym_t if args[0] < args[1] else None

    def b_gt(args: list[Any]) -> Any:
        return sym_t if args[0] > args[1] else None

    def b_le(args: list[Any]) -> Any:
        return sym_t if args[0] <= args[1] else None

    def b_ge(args: list[Any]) -> Any:
        return sym_t if args[0] >= args[1] else None

    def b_num_eq(args: list[Any]) -> Any:
        return sym_t if args[0] == args[1] else None

    def b_str_len(args: list[Any]) -> int:
        return len(args[0])

    def b_str_ref(args: list[Any]) -> str:
        return args[0][args[1]]

    def b_substr(args: list[Any]) -> str:
        return args[0][args[1]:args[2]]

    def b_str_append(args: list[Any]) -> str:
        return "".join(args)

    def b_str_down(args: list[Any]) -> str:
        return args[0].lower()

    def b_char_code(args: list[Any]) -> int:
        return ord(args[0][0])

    def b_sym_to_str(args: list[Any]) -> str:
        return args[0].name

    def b_str_to_sym(args: list[Any]) -> Any:
        low = args[0].lower()
        return None if low == "nil" else intern(low)

    def b_str_to_num(args: list[Any]) -> int:
        return int(args[0])

    def b_num_to_str(args: list[Any]) -> str:
        return str(args[0])

    def b_make_map(args: list[Any]) -> PMap:
        return PMap({}, 0)

    def b_map_get(args: list[Any]) -> Any:
        return args[0].get(args[1])

    def b_map_put(args: list[Any]) -> PMap:
        return args[0].put(args[1], args[2])

    def b_map_del(args: list[Any]) -> PMap:
        return args[0].delete(args[1])

    def b_map_has(args: list[Any]) -> Any:
        return sym_t if args[0].has(args[1]) else None

    def b_map_len(args: list[Any]) -> int:
        return args[0]._size

    def b_map_keys(args: list[Any]) -> Any:
        return args[0].keys_cons()

    def b_mapp(args: list[Any]) -> Any:
        return sym_t if type(args[0]) is PMap else None

    def b_format_sexp(args: list[Any]) -> str:
        return format_sexp(args[0])

    def b_print(args: list[Any]) -> Any:
        print(args[0] if type(args[0]) is str else format_sexp(args[0]))
        return None

    def b_error(args: list[Any]) -> Any:
        raise RuntimeError(str(args[0]))

    def b_vec(args: list[Any]) -> Vec:
        return Vec(list(args))

    def b_vec_ref(args: list[Any]) -> Any:
        return args[0].elems[args[1]]

    def b_vec_len(args: list[Any]) -> int:
        return len(args[0].elems)

    def b_vecp(args: list[Any]) -> Any:
        return sym_t if type(args[0]) is Vec else None

    raw = {
        "cons": b_cons,
        "car": b_car,
        "cdr": b_cdr,
        "cadr": b_cadr,
        "cddr": b_cddr,
        "caar": b_caar,
        "cdar": b_cdar,
        "list": b_list,
        "null": b_null,
        "not": b_null,
        "pairp": b_pairp,
        "symbolp": b_symbolp,
        "stringp": b_stringp,
        "numberp": b_numberp,
        "functionp": b_functionp,
        "eq": b_eq,
        "equal": b_equal,
        "append": _append_cons,
        "reverse": b_reverse,
        "length": b_length,
        "nth": b_nth,
        "elt": b_elt,
        "assoc": b_assoc,
        "member": b_member,
        "+": b_add,
        "-": b_sub,
        "*": b_mul,
        "/": b_div,
        "mod": b_mod,
        "<": b_lt,
        ">": b_gt,
        "<=": b_le,
        ">=": b_ge,
        "=": b_num_eq,
        "fx+": b_add,
        "fx-": b_sub,
        "fx*": b_mul,
        "fx/": b_div,
        "fxmod": b_mod,
        "fx<": b_lt,
        "fx>": b_gt,
        "fx<=": b_le,
        "fx>=": b_ge,
        "fx=": b_num_eq,
        "string-length": b_str_len,
        "string-ref": b_str_ref,
        "substring": b_substr,
        "string-append": b_str_append,
        "string-downcase": b_str_down,
        "char-code": b_char_code,
        "symbol-to-string": b_sym_to_str,
        "string-to-symbol": b_str_to_sym,
        "string-to-number": b_str_to_num,
        "number-to-string": b_num_to_str,
        "make-map": b_make_map,
        "map-get": b_map_get,
        "map-put": b_map_put,
        "map-del": b_map_del,
        "map-has": b_map_has,
        "map-len": b_map_len,
        "map-keys": b_map_keys,
        "mapp": b_mapp,
        "format-sexp": b_format_sexp,
        "print": b_print,
        "error": b_error,
        "vec": b_vec,
        "vec-ref": b_vec_ref,
        "vec-len": b_vec_len,
        "vecp": b_vecp,
    }
    return {intern(k): v for k, v in raw.items()}


# AST tags for lexical-slot TCO symbolic interpreter
_K_LOCAL0 = 0
_K_LOCAL = 1
_K_GLOBAL = 2
_K_QUOTE = 3
_K_IF = 4
_K_LET = 5
_K_LETSTAR = 6
_K_AND = 7
_K_OR = 8
_K_COND = 9
_K_LAMBDA = 10
_K_PROGN = 11
_K_FUNCALL = 12
_K_USERCALL = 13
_K_BUILTIN = 14
_K_DYN_CALL = 15
# Direct primitive tags for core Lisp operations (no arg-list alloc)
_K_ADD2 = 16
_K_ADD3 = 17
_K_SUB2 = 18
_K_MUL2 = 19
_K_MOD2 = 20
_K_GE2 = 21
_K_LE2 = 22
_K_NUMEQ2 = 23
_K_CONS = 24
_K_CAR = 25
_K_CDR = 26
_K_CADR = 27
_K_NULL = 28
_K_NUMP = 29
_K_SYMP = 30
_K_EQ = 31
_K_EQUAL = 32
_K_NTH = 33
_K_MAP_GET = 34
_K_MAP_PUT = 35

_SYM_ADD = intern("+")
_SYM_SUB = intern("-")
_SYM_MUL = intern("*")
_SYM_MOD = intern("mod")
_SYM_GE = intern(">=")
_SYM_LE = intern("<=")
_SYM_NUMEQ = intern("=")
_SYM_CONS = intern("cons")
_SYM_CAR = intern("car")
_SYM_CDR = intern("cdr")
_SYM_CADR = intern("cadr")
_SYM_NULL = intern("null")
_SYM_NOT = intern("not")
_SYM_NUMP = intern("numberp")
_SYM_SYMP = intern("symbolp")
_SYM_EQ = intern("eq")
_SYM_EQUAL = intern("equal")
_SYM_NTH = intern("nth")
_SYM_MAP_GET = intern("map-get")
_SYM_MAP_PUT = intern("map-put")


class Evaluator:
    """Tail-call-optimizing Lisp evaluator with lexical closures."""

    def __init__(self) -> None:
        self.builtins: dict[Sym, Any] = _make_builtins()
        self.fns: dict[Sym, Closure] = {}
        self.globals: dict[Sym, Any] = {}

    def _prep_body(self, exprs: list[Any], lex: tuple[tuple[Sym, ...], ...]) -> Any:
        if not exprs:
            return None
        if len(exprs) == 1:
            return self._prep_expr(exprs[0], lex)
        return (_K_PROGN, tuple(self._prep_expr(e, lex) for e in exprs))

    def _prep_expr(self, expr: Any, lex: tuple[tuple[Sym, ...], ...]) -> Any:
        t = type(expr)
        if t is Sym:
            if expr is SYM_T:
                return SYM_T
            for depth, frame_syms in enumerate(lex):
                if expr in frame_syms:
                    slot = frame_syms.index(expr)
                    return (_K_LOCAL0, slot) if depth == 0 else (_K_LOCAL, depth, slot)
            return (_K_GLOBAL, expr)
        if t is not list:
            if t is Vec:
                return (_K_QUOTE, _to_runtime_val(expr))
            return expr

        head = expr[0]
        if head is SYM_QUOTE:
            return (_K_QUOTE, _to_runtime_val(expr[1]))
        if head is SYM_IF:
            else_e = self._prep_expr(expr[3], lex) if len(expr) >= 4 else None
            return (
                _K_IF,
                self._prep_expr(expr[1], lex),
                self._prep_expr(expr[2], lex),
                else_e,
            )
        if head is SYM_LET:
            raw_b = expr[1] if type(expr[1]) is list else []
            vars_t = tuple(b[0] for b in raw_b)
            rhss = tuple(self._prep_expr(b[1], lex) for b in raw_b)
            return (_K_LET, rhss, self._prep_body(expr[2:], (vars_t,) + lex))
        if head is SYM_LETSTAR:
            raw_b = expr[1] if type(expr[1]) is list else []
            rhss_list: list[Any] = []
            cur_lex = lex
            for b in raw_b:
                rhss_list.append(self._prep_expr(b[1], cur_lex))
                cur_lex = ((b[0],),) + cur_lex
            return (_K_LETSTAR, tuple(rhss_list), self._prep_body(expr[2:], cur_lex))
        if head is SYM_AND:
            return (_K_AND, tuple(self._prep_expr(e, lex) for e in expr[1:]))
        if head is SYM_OR:
            return (_K_OR, tuple(self._prep_expr(e, lex) for e in expr[1:]))
        if head is SYM_COND:
            clauses = []
            for cl in expr[1:]:
                test = self._prep_expr(cl[0], lex)
                if len(cl) > 1:
                    clauses.append((test, True, self._prep_body(cl[1:], lex)))
                else:
                    clauses.append((test, False, None))
            return (_K_COND, tuple(clauses))
        if head is SYM_LAMBDA:
            params = tuple(expr[1]) if type(expr[1]) is list else ()
            return (_K_LAMBDA, len(params), self._prep_body(expr[2:], (params,) + lex))
        if head is SYM_PROGN:
            return self._prep_body(expr[1:], lex)
        if head is SYM_FUNCALL:
            return (
                _K_FUNCALL,
                self._prep_expr(expr[1], lex),
                tuple(self._prep_expr(a, lex) for a in expr[2:]),
            )

        args = tuple(self._prep_expr(a, lex) for a in expr[1:])
        fn = self.fns.get(head)
        if fn is not None:
            return (_K_USERCALL, fn, args)

        n = len(args)
        if n == 2:
            if head is _SYM_ADD:
                return (_K_ADD2, args[0], args[1])
            if head is _SYM_SUB:
                return (_K_SUB2, args[0], args[1])
            if head is _SYM_MUL:
                return (_K_MUL2, args[0], args[1])
            if head is _SYM_MOD:
                return (_K_MOD2, args[0], args[1])
            if head is _SYM_GE:
                return (_K_GE2, args[0], args[1])
            if head is _SYM_LE:
                return (_K_LE2, args[0], args[1])
            if head is _SYM_NUMEQ:
                return (_K_NUMEQ2, args[0], args[1])
            if head is _SYM_CONS:
                return (_K_CONS, args[0], args[1])
            if head is _SYM_EQ:
                return (_K_EQ, args[0], args[1])
            if head is _SYM_EQUAL:
                return (_K_EQUAL, args[0], args[1])
            if head is _SYM_NTH:
                return (_K_NTH, args[0], args[1])
            if head is _SYM_MAP_GET:
                return (_K_MAP_GET, args[0], args[1])
        elif n == 1:
            if head is _SYM_CAR:
                return (_K_CAR, args[0])
            if head is _SYM_CDR:
                return (_K_CDR, args[0])
            if head is _SYM_CADR:
                return (_K_CADR, args[0])
            if head is _SYM_NULL or head is _SYM_NOT:
                return (_K_NULL, args[0])
            if head is _SYM_NUMP:
                return (_K_NUMP, args[0])
            if head is _SYM_SYMP:
                return (_K_SYMP, args[0])
        elif n == 3:
            if head is _SYM_ADD:
                return (_K_ADD3, args[0], args[1], args[2])
            if head is _SYM_MAP_PUT:
                return (_K_MAP_PUT, args[0], args[1], args[2])

        bi = self.builtins.get(head)
        if bi is not None:
            return (_K_BUILTIN, bi, args)
        return (_K_DYN_CALL, head, args)

    def eval_expr(self, expr: Any, frame: list[Any] | None, parent: Any) -> Any:
        """Evaluate expr using an explicit TCO while-loop and lexical frames."""
        builtins = self.builtins
        fns = self.fns
        globs = self.globals
        sym_t = SYM_T
        rec = self.eval_expr

        while True:
            if type(expr) is not tuple:
                return expr

            kind = expr[0]

            if kind == _K_LOCAL0:
                return frame[expr[1]]  # type: ignore[index]

            if kind == _K_USERCALL:
                fn = expr[1]
                arg_exprs = expr[2]
                n = len(arg_exprs)
                if n == 0:
                    frame = None
                elif n == 1:
                    frame = [rec(arg_exprs[0], frame, parent)]
                elif n == 2:
                    frame = [rec(arg_exprs[0], frame, parent), rec(arg_exprs[1], frame, parent)]
                elif n == 3:
                    frame = [
                        rec(arg_exprs[0], frame, parent),
                        rec(arg_exprs[1], frame, parent),
                        rec(arg_exprs[2], frame, parent),
                    ]
                else:
                    frame = [rec(a, frame, parent) for a in arg_exprs]
                parent = None
                expr = fn.body
                continue

            if kind == _K_IF:
                expr = expr[2] if rec(expr[1], frame, parent) is not None else expr[3]
                continue

            if kind == _K_ADD2:
                return rec(expr[1], frame, parent) + rec(expr[2], frame, parent)

            if kind == _K_ADD3:
                return (
                    rec(expr[1], frame, parent)
                    + rec(expr[2], frame, parent)
                    + rec(expr[3], frame, parent)
                )

            if kind == _K_SUB2:
                return rec(expr[1], frame, parent) - rec(expr[2], frame, parent)

            if kind == _K_MUL2:
                return rec(expr[1], frame, parent) * rec(expr[2], frame, parent)

            if kind == _K_MOD2:
                a = rec(expr[1], frame, parent)
                b = rec(expr[2], frame, parent)
                return a % b if a >= 0 and b > 0 else _int_mod(a, b)

            if kind == _K_GE2:
                return sym_t if rec(expr[1], frame, parent) >= rec(expr[2], frame, parent) else None

            if kind == _K_LE2:
                return sym_t if rec(expr[1], frame, parent) <= rec(expr[2], frame, parent) else None

            if kind == _K_NUMEQ2:
                return sym_t if rec(expr[1], frame, parent) == rec(expr[2], frame, parent) else None

            if kind == _K_CONS:
                return Cons(rec(expr[1], frame, parent), rec(expr[2], frame, parent))

            if kind == _K_CAR:
                x = rec(expr[1], frame, parent)
                return None if x is None else x.car

            if kind == _K_CDR:
                x = rec(expr[1], frame, parent)
                return None if x is None else x.cdr

            if kind == _K_CADR:
                return rec(expr[1], frame, parent).cdr.car

            if kind == _K_NULL:
                return sym_t if rec(expr[1], frame, parent) is None else None

            if kind == _K_NUMP:
                return sym_t if type(rec(expr[1], frame, parent)) is int else None

            if kind == _K_SYMP:
                return sym_t if type(rec(expr[1], frame, parent)) is Sym else None

            if kind == _K_EQ:
                a = rec(expr[1], frame, parent)
                b = rec(expr[2], frame, parent)
                if a is b:
                    return sym_t
                return sym_t if (type(a) is int and type(b) is int and a == b) else None

            if kind == _K_EQUAL:
                a = rec(expr[1], frame, parent)
                b = rec(expr[2], frame, parent)
                return sym_t if _lisp_equal(a, b) else None

            if kind == _K_NTH:
                idx = rec(expr[1], frame, parent)
                cur = rec(expr[2], frame, parent)
                while idx > 0 and type(cur) is Cons:
                    cur = cur.cdr
                    idx -= 1
                return cur.car if type(cur) is Cons else None

            if kind == _K_MAP_GET:
                return rec(expr[1], frame, parent).get(rec(expr[2], frame, parent))

            if kind == _K_MAP_PUT:
                return rec(expr[1], frame, parent).put(
                    rec(expr[2], frame, parent),
                    rec(expr[3], frame, parent),
                )

            if kind == _K_QUOTE:
                return expr[1]

            if kind == _K_COND:
                matched = False
                for test_e, has_body, body_e in expr[1]:
                    val = rec(test_e, frame, parent)
                    if val is not None:
                        if has_body:
                            expr = body_e
                            matched = True
                            break
                        return val
                if matched:
                    continue
                return None

            if kind == _K_LOCAL:
                d = expr[1]
                cur = parent
                while d > 1:
                    cur = cur[1]
                    d -= 1
                return cur[0][expr[2]]

            if kind == _K_FUNCALL:
                callee = rec(expr[1], frame, parent)
                arg_exprs = expr[2]
                args = [rec(a, frame, parent) for a in arg_exprs]
                if type(callee) is Closure:
                    frame = args
                    parent = callee.env
                    expr = callee.body
                    continue
                return callee(args)

            if kind == _K_BUILTIN:
                return expr[1]([rec(a, frame, parent) for a in expr[2]])

            if kind == _K_LET:
                new_frame = [rec(rhs, frame, parent) for rhs in expr[1]]
                parent = (frame, parent)
                frame = new_frame
                expr = expr[2]
                continue

            if kind == _K_LETSTAR:
                for rhs in expr[1]:
                    val = rec(rhs, frame, parent)
                    parent = (frame, parent)
                    frame = [val]
                expr = expr[2]
                continue

            if kind == _K_AND:
                sub = expr[1]
                if not sub:
                    return sym_t
                for i in range(len(sub) - 1):
                    if rec(sub[i], frame, parent) is None:
                        return None
                expr = sub[-1]
                continue

            if kind == _K_OR:
                sub = expr[1]
                if not sub:
                    return None
                for i in range(len(sub) - 1):
                    val = rec(sub[i], frame, parent)
                    if val is not None:
                        return val
                expr = sub[-1]
                continue

            if kind == _K_LAMBDA:
                return Closure(expr[1], expr[2], (frame, parent))

            if kind == _K_PROGN:
                sub = expr[1]
                for i in range(len(sub) - 1):
                    rec(sub[i], frame, parent)
                expr = sub[-1]
                continue

            if kind == _K_GLOBAL:
                sym = expr[1]
                val = globs.get(sym, _MISSING)
                if val is not _MISSING:
                    return val
                fn = fns.get(sym)
                if fn is not None:
                    return fn
                bi = builtins.get(sym)
                if bi is not None:
                    return bi
                raise NameError(f"Unbound symbol: {sym.name}")

            if kind == _K_DYN_CALL:
                head = expr[1]
                args = [rec(a, frame, parent) for a in expr[2]]
                fn = fns.get(head)
                if fn is not None:
                    frame = args
                    parent = None
                    expr = fn.body
                    continue
                bi = builtins.get(head)
                if bi is not None:
                    return bi(args)
                raise NameError(f"Unknown function: {head}")

            raise RuntimeError(f"Unsupported AST kind: {kind}")

    def load_forms(self, forms: list[Any]) -> None:
        # Pass 1: register all top-level defun shells (supports mutual recursion)
        defun_defs: list[tuple[Closure, tuple[Sym, ...], list[Any]]] = []
        other_forms: list[Any] = []
        for form in forms:
            if type(form) is list and form:
                head = form[0]
                if head is SYM_DEFUN or head is SYM_DEFUN_LOCAL:
                    name = form[1]
                    params = tuple(form[2]) if type(form[2]) is list else ()
                    clo = Closure(len(params), None, None)
                    self.fns[name] = clo
                    defun_defs.append((clo, params, form[3:]))
                    continue
            other_forms.append(form)

        # Pass 2: prepare defun bodies with lexical slots & direct targets
        for clo, params, body in defun_defs:
            clo.body = self._prep_body(body, (params,))

        for form in other_forms:
            if type(form) is list and form and form[0] is SYM_DEFVAR:
                name = form[1]
                val = (
                    self.eval_expr(self._prep_expr(form[2], ()), None, None)
                    if len(form) >= 3
                    else None
                )
                self.globals[name] = val
            else:
                self.eval_expr(self._prep_expr(form, ()), None, None)


def cmd_eval_symbolic(path: str) -> None:
    with open(path, "r", encoding="utf-8") as f:
        src = f.read()
    forms = parse_lisp(src)
    ev = Evaluator()
    ev.load_forms(forms)
    entry = ev.fns[intern("bench-main")]
    result = ev.eval_expr((_K_USERCALL, entry, ()), None, None)
    print(f"EVAL {format_sexp(result)}")


# ---------------------------------------------------------------------------
# Workload 3: Parallel Multi-File Batch (parallel-batch)
# ---------------------------------------------------------------------------

BATCH_FILES: tuple[str, ...] = (
    "src/xa_ir_asm.aln",
    "src/xa_stdlib.aln",
    "src/xa_stdlib_embed.aln",
    "src/xa_air.aln",
    "src/xa_air_lower.aln",
    "src/xa_air_rt_w1_data.aln",
    "src/xa_be_x64.aln",
    "src/xa_be_a64.aln",
    "src/xa_comp_mac.aln",
    "src/xa_comp_traits.aln",
    "src/xa_comp_types.aln",
    "src/xa_comp_o2.aln",
    "src/xa_comp_caps.aln",
    "src/xa_comp_mod.aln",
    "tools/xa_cli.aln",
    "tools/xa_xao_linker.aln",
    "tools/xa_eval_ext.aln",
    "tools/xa_self_test.aln",
)


def _batch_worker(path: str) -> tuple[int, int, int]:
    with open(path, "r", encoding="utf-8") as f:
        src = f.read()
    forms = parse_lisp(src)
    sym_defun = SYM_DEFUN
    sym_defun_local = SYM_DEFUN_LOCAL
    sym_def = SYM_DEF
    sym_def_local = SYM_DEF_LOCAL
    defuns = 0
    for form in forms:
        if type(form) is list and len(form) >= 3:
            h = form[0]
            if h is sym_defun or h is sym_defun_local or h is sym_def or h is sym_def_local:
                defuns += 1
    return defuns, len(forms), count_nodes(forms)


def cmd_parallel_batch(repo_root: str, workers: int) -> None:
    workers = max(1, workers)
    jobs = [os.path.join(repo_root, rel) for _ in range(4) for rel in BATCH_FILES]
    total_defuns = 0
    total_forms = 0
    total_nodes = 0
    with concurrent.futures.ProcessPoolExecutor(max_workers=workers) as ex:
        for d, f, n in ex.map(_batch_worker, jobs, chunksize=1):
            total_defuns += d
            total_forms += f
            total_nodes += n
    print(f"PAR files={len(jobs)} defuns={total_defuns} forms={total_forms} nodes={total_nodes}")


# ---------------------------------------------------------------------------
# Workload 4: Runtime Live Codegen (live-codegen)
# ---------------------------------------------------------------------------

def cmd_live_codegen(n_funcs: int, iters_per_func: int) -> None:
    checksum = 0
    for k in range(n_funcs):
        fn_name = f"gen_fn_{k}"
        init_acc = k + 7
        m = k * 7 + 13
        m2 = m + 2
        c = k * 11 + 31
        d = k + 3
        src = (
            f"def {fn_name}(n):\n"
            f"    acc = {init_acc}\n"
            f"    for i in range(n):\n"
            f"        if acc % {d} == 0:\n"
            f"            acc = (acc * {m} + {c} + i * 3) % 1048576\n"
            f"        else:\n"
            f"            acc = (acc * {m2} + {c} + i) % 1048576\n"
            f"    return acc\n"
        )
        ns: dict[str, Any] = {}
        exec(src, ns)
        checksum += ns[fn_name](iters_per_func)
    print(f"CODEGEN n={n_funcs} checksum={checksum}")


# ---------------------------------------------------------------------------
# CLI Entry Point
# ---------------------------------------------------------------------------

def main(argv: list[str]) -> int:
    if len(argv) < 2:
        sys.stderr.write(
            "Usage:\n"
            "  mini_alien.py parse-audit <aln-file>\n"
            "  mini_alien.py eval-symbolic <bench/workload_eval.aln>\n"
            "  mini_alien.py parallel-batch <repo-root> <workers>\n"
            "  mini_alien.py live-codegen <n-funcs> <iters-per-func>\n"
        )
        return 2

    cmd = argv[1]
    if cmd == "parse-audit" and len(argv) == 3:
        cmd_parse_audit(argv[2])
        return 0
    if cmd == "eval-symbolic" and len(argv) == 3:
        cmd_eval_symbolic(argv[2])
        return 0
    if cmd == "parallel-batch" and len(argv) == 4:
        cmd_parallel_batch(argv[2], int(argv[3]))
        return 0
    if cmd == "live-codegen" and len(argv) == 4:
        cmd_live_codegen(int(argv[2]), int(argv[3]))
        return 0

    sys.stderr.write(f"Invalid command/arguments: {' '.join(argv[1:])}\n")
    return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
