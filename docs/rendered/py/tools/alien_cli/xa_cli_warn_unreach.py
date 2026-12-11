# [Alien pure view (python) | 43 fns, 0 structs | 1 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# True when byte `c` is a Lisp delimiter matching `xa-std-is-delim` in `src/xa_stdlib.aln`.
# local
def xac_wu_delim_p(c: int) -> bool:
    return (
        al_bool(al_num_eq(c, 9)) or
        (
            al_bool(al_num_eq(c, 10)) or
            (
                al_bool(al_num_eq(c, 13)) or
                (
                    al_bool(al_num_eq(c, 32)) or
                    (
                        al_bool(al_num_eq(c, 34)) or
                        (
                            al_bool(al_num_eq(c, 39)) or
                            (
                                al_bool(al_num_eq(c, 40)) or
                                (
                                    al_bool(al_num_eq(c, 41)) or
                                    (al_bool(al_num_eq(c, 44)) or (al_bool(al_num_eq(c, 59)) or al_bool(al_num_eq(c, 96))))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Advance to the end of a bare atom starting at `i` in `s`, matching `xa-std-scan-atom`.
# local
def xac_wu_tok_end(s: str, i: int, n: int) -> int:
    if ((i < n) and (not al_truthy(xac_wu_delim_p(al_at(s, i))))):
        return xac_wu_tok_end(s, al_wrap((i + 1)), n)
    else:
        return i

# Skip a double-quoted string literal starting right after `"`, returning `(vec next-i next-ln next-ls)` or nil on EOF.
# local
def xac_wu_skip_str(s: str, i: int, n: int, ln: int, ls: int) -> Any:
    if (i >= n):
        return None
    elif al_num_eq(al_at(s, i), 92):
        if (al_wrap((i + 1)) >= n):
            return None
        else:
            nc = al_at(s, al_wrap((i + 1)))
            return xac_wu_skip_str(s, al_wrap((i + 2)), n, (al_wrap((ln + 1)) if al_num_eq(nc, 10) else ln), (al_wrap((i + 2)) if al_num_eq(nc, 10) else ls))
    elif al_num_eq(al_at(s, i), 34):
        return [al_wrap((i + 1)), ln, ls]
    elif al_num_eq(al_at(s, i), 10):
        return xac_wu_skip_str(s, al_wrap((i + 1)), n, al_wrap((ln + 1)), al_wrap((i + 1)))
    else:
        return xac_wu_skip_str(s, al_wrap((i + 1)), n, ln, ls)

# Decode a single backslash escape character inside a `|...|` bar-quoted symbol, matching `xa-std-unesc`.
# local
def xac_wu_unesc(c: int) -> str:
    if al_num_eq(c, 110):
        return "\n"
    elif al_num_eq(c, 116):
        return "\t"
    elif al_num_eq(c, 114):
        return "\r"
    elif al_num_eq(c, 34):
        return "\""
    elif al_num_eq(c, 92):
        return "\\"
    else:
        return bytes_byte(c)

# Scan a `|...|` bar-quoted symbol starting right after `|`, returning `(vec next-i next-ln next-ls text)` or nil on EOF.
# local
def xac_wu_read_bar(s: str, i: int, n: int, ln: int, ls: int, acc: XacStrlist) -> Any:
    if (i >= n):
        return None
    else:
        c = al_at(s, i)
        if al_num_eq(c, 92):
            if (al_wrap((i + 1)) >= n):
                return None
            else:
                nc = al_at(s, al_wrap((i + 1)))
                nln = (al_wrap((ln + 1)) if al_num_eq(nc, 10) else ln)
                nls = (al_wrap((i + 2)) if al_num_eq(nc, 10) else ls)
                return xac_wu_read_bar(s, al_wrap((i + 2)), n, nln, nls, cons(xac_wu_unesc(nc), acc))
        elif al_num_eq(c, 124):
            return [al_wrap((i + 1)), ln, ls, bytes_concat(reverse(acc))]
        elif al_num_eq(c, 10):
            return xac_wu_read_bar(s, al_wrap((i + 1)), n, al_wrap((ln + 1)), al_wrap((i + 1)), cons("\n", acc))
        else:
            return xac_wu_read_bar(s, al_wrap((i + 1)), n, ln, ls, cons(bytes_byte(c), acc))

# Advance past contiguous ASCII decimal digits in `s` starting at `i`.
# local
def xac_wu_scan_digits(s: str, i: int, n: int) -> int:
    if ((i < n) and (al_at(s, i) >= 48) and (al_at(s, i) <= 57)):
        return xac_wu_scan_digits(s, al_wrap((i + 1)), n)
    else:
        return i

# True when bare token `tok` matches Alien's base-10 integer or f64 literal grammar (`xa-std-parse-atom`).
# local
def xac_wu_num_tok_p(tok: str) -> bool:
    n = al_len(tok)
    if al_num_eq(n, 0):
        return None
    else:
        c0 = al_at(tok, 0)
        signed = (al_bool(al_num_eq(c0, 45)) or al_bool(al_num_eq(c0, 43)))
        i1 = (1 if al_truthy(signed) else 0)
        e1 = xac_wu_scan_digits(tok, i1, n)
        if al_num_eq(e1, i1):
            return None
        elif al_num_eq(e1, n):
            return al_bool((not al_num_eq(c0, 43)))
        else:
            dot = (al_bool((e1 < n)) and al_bool(al_num_eq(al_at(tok, e1), 46)))
            e2 = (xac_wu_scan_digits(tok, al_wrap((e1 + 1)), n) if al_truthy(dot) else e1)
            if (al_truthy(dot) and al_num_eq(e2, al_wrap((e1 + 1)))):
                return None
            else:
                e3 = (
                    (
                        lambda j:
                            (lambda k: (-1 if al_num_eq(k, j) else k))(xac_wu_scan_digits(tok, j, n))
                    )((
                            al_wrap((e2 + 2))
                            if ((al_wrap((e2 + 1)) < n) and
                                (al_num_eq(al_at(tok, al_wrap((e2 + 1))), 45) or al_num_eq(al_at(tok, al_wrap((e2 + 1))), 43)))
                            else al_wrap((e2 + 1))
                        ))
                    if ((e2 < n) and (al_num_eq(al_at(tok, e2), 101) or al_num_eq(al_at(tok, e2), 69)))
                    else e2
                )
                return ((dot if al_truthy(dot) else al_bool((e3 > e2))) if al_num_eq(e3, n) else None)

# Convert any stray `'dot` marker node back to an ordinary `'sym` `"."` node.
# local
def xac_wu_undot(nd: list[Any]) -> list[Any]:
    if al_eq(al_at(nd, 0), sym("dot")):
        return [sym("sym"), ".", al_at(nd, 2), al_at(nd, 3), al_at(nd, 4), al_at(nd, 5)]
    else:
        return nd

# Reverse accumulated frame elements while normalizing any stray `'dot` markers to `'sym` `"."`.
# local
def xac_wu_fix_dots(rxs: list[list[Any]], acc: list[list[Any]]) -> list[list[Any]]:
    if (rxs is None):
        return acc
    else:
        return xac_wu_fix_dots(tail(rxs), cons(xac_wu_undot(head(rxs)), acc))

# True when reversed frame elements `rxs` have a bare `'dot` marker in penultimate position.
# local
def xac_wu_dot_penult_p(rxs: list[list[Any]]) -> bool:
    return (
        pairp(rxs) and
        (pairp(tail(rxs)) and (pairp(tail(tail(rxs))) and al_eq(al_at(nth(1, rxs), 0), sym("dot"))))
    )

# Attach finished spanned node `nd` onto pending prefix frames and the enclosing list/vector or top-level list.
# local
def xac_wu_attach(nd: list[Any], open: list[list[Any]], tops: list[list[Any]]) -> tuple[list[list[Any]], list[list[Any]]]:
    if (open is None):
        return cons(None, cons(nd, tops))
    elif al_eq(al_at(head(open), 0), sym("pfx")):
        pf = head(open)
        return xac_wu_attach([al_at(pf, 1), nd, al_at(pf, 2), al_at(pf, 3), al_at(pf, 4), al_at(nd, 5)], tail(open), tops)
    else:
        fr = head(open)
        return cons(
            cons([al_at(fr, 0), cons(nd, al_at(fr, 1)), al_at(fr, 2), al_at(fr, 3), al_at(fr, 4)], tail(open)),
            tops
        )

# Close the active `'list` or `'vec` frame on `)` at byte `i`, returning `(cons open tops)` or nil on syntax error.
# local
def xac_wu_close_paren(i: int, open: list[list[Any]], tops: list[list[Any]]) -> Any:
    if ((open is None) or al_eq(al_at(head(open), 0), sym("pfx"))):
        return None
    else:
        fr = head(open)
        fkind = al_at(fr, 0)
        ritems = al_at(fr, 1)
        ln = al_at(fr, 2)
        col = al_at(fr, 3)
        s0 = al_at(fr, 4)
        if al_eq(fkind, sym("vec")):
            if al_truthy(xac_wu_dot_penult_p(ritems)):
                return None
            else:
                return xac_wu_attach([sym("vec"), xac_wu_fix_dots(ritems, None), ln, col, s0, al_wrap((i + 1))], tail(open), tops)
        elif al_truthy(xac_wu_dot_penult_p(ritems)):
            nd = [
                sym("dlist"),
                cons(xac_wu_fix_dots(tail(tail(ritems)), None), xac_wu_undot(head(ritems))),
                ln,
                col,
                s0,
                al_wrap((i + 1))
            ]
            return xac_wu_attach(nd, tail(open), tops)
        else:
            return xac_wu_attach([sym("list"), xac_wu_fix_dots(ritems, None), ln, col, s0, al_wrap((i + 1))], tail(open), tops)

# Explicit-stack spanned S-expression reader matching `xa-std-parse-lisp` (shebang, `#(...)`, `|...|`, dotted pairs).
# local
def xac_wu_parse_loop(s: str, i: int, n: int, ln: int, ls: int, open: list[list[Any]], tops: list[list[Any]]) -> list[list[Any]]:
    if (i >= n):
        if (open is None):
            return xac_wu_fix_dots(tops, None)
        else:
            return None
    else:
        c = al_at(s, i)
        if (al_num_eq(i, 0) and al_num_eq(c, 35) and (1 < n) and al_num_eq(al_at(s, 1), 33)):
            nl = string_find(s, "\n", 0)
            if (nl < 0):
                return None
            else:
                return xac_wu_parse_loop(s, al_wrap((nl + 1)), n, 2, al_wrap((nl + 1)), open, tops)
        elif al_num_eq(c, 10):
            return xac_wu_parse_loop(s, al_wrap((i + 1)), n, al_wrap((ln + 1)), al_wrap((i + 1)), open, tops)
        elif (al_num_eq(c, 32) or al_num_eq(c, 9) or al_num_eq(c, 13)):
            return xac_wu_parse_loop(s, al_wrap((i + 1)), n, ln, ls, open, tops)
        elif al_num_eq(c, 59):
            nl = string_find(s, "\n", i)
            if (nl < 0):
                if (open is None):
                    return xac_wu_fix_dots(tops, None)
                else:
                    return None
            else:
                return xac_wu_parse_loop(s, al_wrap((nl + 1)), n, al_wrap((ln + 1)), al_wrap((nl + 1)), open, tops)
        elif al_num_eq(c, 40):
            return xac_wu_parse_loop(s, al_wrap((i + 1)), n, ln, ls, cons([sym("list"), None, ln, al_wrap((al_wrap((i - ls)) + 1)), i], open), tops)
        elif (al_num_eq(c, 35) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 40)):
            return xac_wu_parse_loop(s, al_wrap((i + 2)), n, ln, ls, cons([sym("vec"), None, ln, al_wrap((al_wrap((i - ls)) + 1)), i], open), tops)
        elif al_num_eq(c, 41):
            at_r = xac_wu_close_paren(i, open, tops)
            if (at_r is None):
                return None
            else:
                return xac_wu_parse_loop(s, al_wrap((i + 1)), n, ln, ls, head(at_r), tail(at_r))
        elif al_num_eq(c, 39):
            return xac_wu_parse_loop(s, al_wrap((i + 1)), n, ln, ls, cons([sym("pfx"), sym("quote"), ln, al_wrap((al_wrap((i - ls)) + 1)), i], open), tops)
        elif al_num_eq(c, 96):
            return xac_wu_parse_loop(s, al_wrap((i + 1)), n, ln, ls, cons([sym("pfx"), sym("qq"), ln, al_wrap((al_wrap((i - ls)) + 1)), i], open), tops)
        elif al_num_eq(c, 44):
            sp = (al_bool((al_wrap((i + 1)) < n)) and al_bool(al_num_eq(al_at(s, al_wrap((i + 1))), 64)))
            return xac_wu_parse_loop(s, al_wrap((i + (2 if al_truthy(sp) else 1))), n, ln, ls, cons(
                [
                    sym("pfx"),
                    (sym("unqs") if al_truthy(sp) else sym("unq")),
                    ln,
                    al_wrap((al_wrap((i - ls)) + 1)),
                    i
                ],
                open
            ), tops)
        elif al_num_eq(c, 34):
            r = xac_wu_skip_str(s, al_wrap((i + 1)), n, ln, ls)
            if (r is None):
                return None
            else:
                at_r = xac_wu_attach([sym("str"), "", ln, al_wrap((al_wrap((i - ls)) + 1)), i, al_at(r, 0)], open, tops)
                return xac_wu_parse_loop(s, al_at(r, 0), n, al_at(r, 1), al_at(r, 2), head(at_r), tail(at_r))
        elif al_num_eq(c, 124):
            r = xac_wu_read_bar(s, al_wrap((i + 1)), n, ln, ls, None)
            if (r is None):
                return None
            else:
                at_r = xac_wu_attach([sym("bsym"), al_at(r, 3), ln, al_wrap((al_wrap((i - ls)) + 1)), i, al_at(r, 0)], open, tops)
                return xac_wu_parse_loop(s, al_at(r, 0), n, al_at(r, 1), al_at(r, 2), head(at_r), tail(at_r))
        else:
            e = xac_wu_tok_end(s, al_wrap((i + 1)), n)
            tok = al_sub(s, i, e)
            pfx_p = (pairp(open) and al_eq(al_at(head(open), 0), sym("pfx")))
            kind = (sym("dot") if ((not al_truthy(pfx_p)) and al_equal(tok, ".")) else (sym("num") if al_truthy(xac_wu_num_tok_p(tok)) else sym("sym")))
            at_r = xac_wu_attach([kind, tok, ln, al_wrap((al_wrap((i - ls)) + 1)), i, e], open, tops)
            return xac_wu_parse_loop(s, e, n, ln, ls, head(at_r), tail(at_r))

# Push paired `(cons span-elem real-elem)` entries for a proper list, returning updated worklist or nil on mismatch.
# local
def xac_wu_pair_list(ses: list[list[Any]], r: Any, stk: list[Any]) -> Any:
    if (ses is None):
        if (r is None):
            return cons(True, stk)
        else:
            return None
    elif (not pairp(r)):
        return None
    else:
        return xac_wu_pair_list(tail(ses), tail(r), cons(cons(head(ses), head(r)), stk))

# Push paired `(cons span-elem real-elem)` entries for a dotted list, returning `(cons t stk)` or nil on mismatch.
# local
def xac_wu_pair_dlist(ses: list[list[Any]], tl: list[Any], r: Any, stk: list[Any]) -> Any:
    if (ses is None):
        return cons(True, cons(cons(tl, r), stk))
    elif (not pairp(r)):
        return None
    else:
        return xac_wu_pair_dlist(tail(ses), tl, tail(r), cons(cons(head(ses), head(r)), stk))

# Push paired `(cons span-elem real-elem)` entries for a vector literal, returning `(cons t stk)` or nil on mismatch.
# local
def xac_wu_pair_vec(ses: list[list[Any]], rv: Any, idx: int, stk: list[Any]) -> Any:
    if (ses is None):
        return cons(True, stk)
    else:
        return xac_wu_pair_vec(tail(ses), rv, al_wrap((idx + 1)), cons(cons(head(ses), al_vec_ref(rv, idx)), stk))

# Iterative fail-closed structural parity check verifying a spanned AST matches `xa-std-parse-lisp` output exactly.
# local
def xac_wu_parity_stk(stk: list[Any]) -> bool:
    if (stk is None):
        return True
    else:
        it = head(stk)
        nd = head(it)
        r = tail(it)
        rest = tail(stk)
        k = al_at(nd, 0)
        if al_eq(k, sym("sym")):
            low = string_downcase(al_at(nd, 1))
            if al_equal(low, "nil"):
                return (xac_wu_parity_stk(rest) if (r is None) else None)
            else:
                return (
                    (
                        (xac_wu_parity_stk(rest) if al_equal(symbol_to_string(r), low) else None)
                        if (not (r is None))
                        else None
                    )
                    if symbolp(r)
                    else None
                )
        elif al_eq(k, sym("bsym")):
            low = string_downcase(al_at(nd, 1))
            return (
                (
                    (xac_wu_parity_stk(rest) if al_equal(symbol_to_string(r), low) else None)
                    if (not (r is None))
                    else None
                )
                if symbolp(r)
                else None
            )
        elif al_eq(k, sym("str")):
            return (xac_wu_parity_stk(rest) if stringp(r) else None)
        elif al_eq(k, sym("num")):
            return (xac_wu_parity_stk(rest) if (numberp(r) or f64p(r)) else None)
        elif (al_eq(k, sym("quote")) or al_eq(k, sym("qq")) or al_eq(k, sym("unq")) or al_eq(k, sym("unqs"))):
            qsym = (sym("quote") if al_eq(k, sym("quote")) else (sym("quasiquote") if al_eq(k, sym("qq")) else (sym("unquote") if al_eq(k, sym("unq")) else sym("unquote-splicing"))))
            return (
                (
                    (
                        (
                            xac_wu_parity_stk(cons(cons(al_at(nd, 1), nth(1, r)), rest))
                            if (tail(tail(r)) is None)
                            else None
                        )
                        if pairp(tail(r))
                        else None
                    )
                    if al_eq(head(r), qsym)
                    else None
                )
                if pairp(r)
                else None
            )
        elif al_eq(k, sym("vec")):
            return (
                (
                    (
                        lambda pr:
                            (xac_wu_parity_stk(tail(pr)) if (not (pr is None)) else None)
                    )(xac_wu_pair_vec(al_at(nd, 1), r, 0, rest))
                    if al_num_eq(al_len(al_at(nd, 1)), al_len(r))
                    else None
                )
                if vecp(r)
                else None
            )
        elif al_eq(k, sym("list")):
            pr = xac_wu_pair_list(al_at(nd, 1), r, rest)
            return (xac_wu_parity_stk(tail(pr)) if (not (pr is None)) else None)
        elif al_eq(k, sym("dlist")):
            pr = xac_wu_pair_dlist(head(al_at(nd, 1)), tail(al_at(nd, 1)), r, rest)
            return (xac_wu_parity_stk(tail(pr)) if (not (pr is None)) else None)
        else:
            return None

# Keep only top-level spanned forms whose structure agrees 100% with the corresponding `xa-std-parse-lisp` form.
# local
def xac_wu_filter_parity(sfs: list[list[Any]], rfs: list[Any], acc: list[list[Any]]) -> list[list[Any]]:
    if ((sfs is None) and (rfs is None)):
        return reverse(acc)
    elif ((sfs is None) or (rfs is None)):
        return None
    elif al_truthy(xac_wu_parity_stk([cons(head(sfs), head(rfs))])):
        return xac_wu_filter_parity(tail(sfs), tail(rfs), cons(head(sfs), acc))
    else:
        return xac_wu_filter_parity(tail(sfs), tail(rfs), acc)

# Back up byte index `e` past any UTF-8 continuation bytes (`0x80..0xBF`) so truncation never splits a character.
# local
def xac_wu_trim_utf8(src: str, s0: int, e: int) -> int:
    if ((e > s0) and (al_at(src, e) >= 128) and (al_at(src, e) < 192)):
        return xac_wu_trim_utf8(src, s0, al_wrap((e - 1)))
    else:
        return e

# Extract a UTF-8-safe single-line source snippet (at most 64 bytes) for spanned node `nd`.
# local
def xac_wu_snippet(src: str, nd: list[Any]) -> str:
    s0 = al_at(nd, 4)
    e0 = al_at(nd, 5)
    nl = string_find(src, "\n", s0)
    e1 = (nl if ((nl >= 0) and (nl < e0)) else e0)
    e2 = (al_wrap((e1 - 1)) if ((e1 > s0) and al_num_eq(al_at(src, al_wrap((e1 - 1))), 13)) else e1)
    e3 = (xac_wu_trim_utf8(src, s0, al_wrap((s0 + 64))) if (al_wrap((e2 - s0)) > 64) else e2)
    if (e3 > s0):
        return al_sub(src, s0, e3)
    else:
        return ""

# Lowercased symbol name of spanned node `nd`, or "" if not a `'sym` or `'bsym` node.
# local
def xac_wu_sym_low(nd: list[Any]) -> str:
    if (al_eq(al_at(nd, 0), sym("sym")) or al_eq(al_at(nd, 0), sym("bsym"))):
        return string_downcase(al_at(nd, 1))
    else:
        return ""

# Lowercased head symbol of spanned `'list` node `nd`, or "".
# local
def xac_wu_head(nd: list[Any]) -> str:
    if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
        return xac_wu_sym_low(head(al_at(nd, 1)))
    else:
        return ""

# Extract lowercased binder name from a spanned parameter or let-binding LHS node.
# local
def xac_wu_binder_name(nd: list[Any]) -> str:
    if (al_eq(al_at(nd, 0), sym("sym")) or al_eq(al_at(nd, 0), sym("bsym"))):
        return string_downcase(al_at(nd, 1))
    elif (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
        return xac_wu_sym_low(head(al_at(nd, 1)))
    else:
        return ""

# Bind all parameter names of a spanned parameter list node into `env`.
# local
def xac_wu_bind_params(ps: Any, env: XacStrset) -> XacStrset:
    if (not pairp(ps)):
        return env
    else:
        nm = xac_wu_binder_name(head(ps))
        return xac_wu_bind_params(tail(ps), (env if (al_equal(nm, "") or al_equal(nm, "_")) else map_put(env, nm, True)))

# Skip optional `-> Type` and effect tag clauses at the start of a spanned body list.
# local
def xac_wu_skip_ret_eff(body: list[list[Any]]) -> list[list[Any]]:
    b1 = (
        tail(tail(body))
        if (pairp(body) and al_equal(xac_wu_sym_low(head(body)), "->") and pairp(tail(body)))
        else body
    )
    h = (head(b1) if pairp(b1) else None)
    hs = (xac_wu_sym_low(h) if al_truthy(h) else "")
    hcs = (xac_wu_head(h) if al_truthy(h) else "")
    if (pairp(b1) and
        pairp(tail(b1)) and
        (al_truthy(xac_starts_with_p(hs, "!")) or al_truthy(xac_starts_with_p(hcs, "!")))):
        return tail(b1)
    else:
        return b1

# Insert variant constructor names from one `(data ...)` variant list into `acc`.
# local
def xac_wu_add_data_variants(vs: list[list[Any]], acc: XacStrset) -> XacStrset:
    if (vs is None):
        return acc
    else:
        v = head(vs)
        nm = (string_downcase(al_at(v, 1)) if (al_eq(al_at(v, 0), sym("sym")) or al_eq(al_at(v, 0), sym("bsym"))) else (xac_wu_sym_low(head(al_at(v, 1))) if (al_eq(al_at(v, 0), sym("list")) and pairp(al_at(v, 1))) else ""))
        return xac_wu_add_data_variants(tail(vs), (acc if al_equal(nm, "") else map_put(acc, nm, True)))

# Insert symbol names from an `(import mod :only (...))` list into `acc`.
# local
def xac_wu_add_only_syms(xs: list[list[Any]], acc: XacStrset) -> XacStrset:
    if (xs is None):
        return acc
    else:
        nm = xac_wu_sym_low(head(xs))
        return xac_wu_add_only_syms(tail(xs), (acc if al_equal(nm, "") else map_put(acc, nm, True)))

# Scan `(import mod opts...)` clauses, adding `:only` names to `dvars` and flagging unqualified imports.
# local
def xac_wu_scan_import_opts(opts: list[list[Any]], dvars: XacStrset, has_as: bool, has_only: bool) -> tuple[XacStrset, bool]:
    if (opts is None):
        return cons(dvars, al_bool((not (al_truthy(has_as) or al_truthy(has_only)))))
    else:
        kw = xac_wu_sym_low(head(opts))
        if (al_equal(kw, ":as") and pairp(tail(opts))):
            return xac_wu_scan_import_opts(tail(tail(opts)), dvars, True, has_only)
        elif (al_equal(kw, ":only") and pairp(tail(opts)) and al_eq(al_at(nth(1, opts), 0), sym("list"))):
            return xac_wu_scan_import_opts(tail(tail(opts)), xac_wu_add_only_syms(al_at(nth(1, opts), 1), dvars), has_as, True)
        else:
            return cons(dvars, True)

# Collect `(vec dvars has-unqual-imp macs)` across top-level and `(module ...)` forms.
# local
def xac_wu_collect_top_info(forms: list[list[Any]], dvars: XacStrset, unqual: bool, macs: XacStrset) -> list[Any]:
    if (forms is None):
        return [dvars, unqual, macs]
    else:
        f = head(forms)
        h = xac_wu_head(f)
        if (al_equal(h, "module") and pairp(al_at(f, 1)) and pairp(tail(al_at(f, 1)))):
            return xac_wu_collect_top_info(append(tail(tail(al_at(f, 1))), tail(forms)), dvars, unqual, macs)
        elif (al_equal(h, "data") and pairp(al_at(f, 1)) and pairp(tail(al_at(f, 1)))):
            return xac_wu_collect_top_info(tail(forms), xac_wu_add_data_variants(tail(tail(al_at(f, 1))), dvars), unqual, macs)
        elif (al_equal(h, "import") and pairp(al_at(f, 1)) and pairp(tail(al_at(f, 1)))):
            ir = xac_wu_scan_import_opts(tail(tail(al_at(f, 1))), dvars, None, None)
            return xac_wu_collect_top_info(tail(forms), head(ir), (unqual if al_truthy(unqual) else tail(ir)), macs)
        elif (al_equal(h, "defmacro") and pairp(al_at(f, 1)) and pairp(tail(al_at(f, 1)))):
            mn = xac_wu_sym_low(nth(1, al_at(f, 1)))
            return xac_wu_collect_top_info(tail(forms), dvars, unqual, (macs if al_equal(mn, "") else map_put(macs, mn, True)))
        else:
            return xac_wu_collect_top_info(tail(forms), dvars, unqual, macs)

# Bind pattern variables from a spanned `match` pattern (list, dotted pair, or vector) into `env`.
# local
def xac_wu_bind_pat_stk(stk: list[list[Any]], env: XacStrset) -> XacStrset:
    if (stk is None):
        return env
    else:
        p = head(stk)
        rest = tail(stk)
        if (al_eq(al_at(p, 0), sym("sym")) or al_eq(al_at(p, 0), sym("bsym"))):
            nm = string_downcase(al_at(p, 1))
            return xac_wu_bind_pat_stk(rest, (
                env
                if (al_equal(nm, "_") or
                    al_equal(nm, "nil") or
                    al_equal(nm, "t") or
                    al_equal(nm, ".") or
                    al_truthy(xac_starts_with_p(nm, ":")))
                else map_put(env, nm, True)
            ))
        elif al_eq(al_at(p, 0), sym("list")):
            h = xac_wu_head(p)
            if (al_equal(h, "quote") or al_equal(h, "quasiquote")):
                return xac_wu_bind_pat_stk(rest, env)
            else:
                return xac_wu_bind_pat_stk((append(tail(al_at(p, 1)), rest) if pairp(al_at(p, 1)) else rest), env)
        elif al_eq(al_at(p, 0), sym("dlist")):
            return xac_wu_bind_pat_stk(append(head(al_at(p, 1)), cons(tail(al_at(p, 1)), rest)), env)
        elif al_eq(al_at(p, 0), sym("vec")):
            return xac_wu_bind_pat_stk(append(al_at(p, 1), rest), env)
        else:
            return xac_wu_bind_pat_stk(rest, env)

# True when spanned `cond` test node `tst` is an unshadowed unconditional catch-all (`t`, `else`, or `otherwise`).
# local
def xac_wu_cond_catchall_p(tst: list[Any], env: XacStrset) -> bool:
    if (not (al_eq(al_at(tst, 0), sym("sym")) or al_eq(al_at(tst, 0), sym("bsym")))):
        return None
    else:
        nm = string_downcase(al_at(tst, 1))
        return (
            (al_equal(nm, "t") or (al_equal(nm, "else") or al_equal(nm, "otherwise"))) and
            al_bool((not (nm in env)))
        )

# True when a spanned `match` pattern is an unconditional catch-all (`_`, `else`, safe bare variable, or `or` with one).
# local
def xac_wu_match_catchall_p(pat: list[Any], dvars: XacStrset, unqual: bool) -> bool:
    if (al_eq(al_at(pat, 0), sym("sym")) or al_eq(al_at(pat, 0), sym("bsym"))):
        raw = al_at(pat, 1)
        low = string_downcase(raw)
        c0 = (al_at(raw, 0) if (al_len(raw) > 0) else 0)
        if (al_equal(low, "_") or al_equal(low, "else")):
            return True
        elif (al_equal(low, "nil") or al_equal(low, "t") or al_equal(low, ".")):
            return None
        elif (al_truthy(xac_starts_with_p(low, ":")) or (string_find(raw, "/", 0) >= 0)):
            return None
        elif (low in dvars):
            return None
        elif ((c0 >= 65) and (c0 <= 90)):
            return None
        elif al_truthy(unqual):
            return None
        else:
            return True
    elif (al_eq(al_at(pat, 0), sym("list")) and al_equal(xac_wu_head(pat), "or")):
        return xac_wu_any_catchall_p(tail(al_at(pat, 1)), dvars, unqual)
    else:
        return None

# True when any pattern in `ps` is an unconditional catch-all.
# local
def xac_wu_any_catchall_p(ps: list[list[Any]], dvars: XacStrset, unqual: bool) -> bool:
    if (ps is None):
        return None
    elif al_truthy(xac_wu_match_catchall_p(head(ps), dvars, unqual)):
        return True
    else:
        return xac_wu_any_catchall_p(tail(ps), dvars, unqual)

# Push `(vec node env qq)` frames for reversed spanned nodes `rxs` onto `stk`.
# local
def xac_wu_push_nodes_rev(rxs: list[list[Any]], env: XacStrset, qq: int, stk: list[list[Any]]) -> list[list[Any]]:
    if (rxs is None):
        return stk
    else:
        return xac_wu_push_nodes_rev(tail(rxs), env, qq, cons([head(rxs), env, qq], stk))

# Push `(vec node env qq)` frames for spanned nodes `xs` onto `stk` preserving source order.
# local
def xac_wu_push_nodes(xs: list[list[Any]], env: XacStrset, qq: int, stk: list[list[Any]]) -> list[list[Any]]:
    return xac_wu_push_nodes_rev(reverse(xs), env, qq, stk)

# Check `cond` clauses for arms after an unconditional catch-all, pushing reachable arms onto `stk`.
# local
def xac_wu_check_cond(cls: list[list[Any]], seen: bool, src: str, env: XacStrset, stk: list[list[Any]], ws: list[list[Any]]) -> list[Any]:
    if (cls is None):
        return [stk, ws]
    else:
        cl = head(cls)
        if al_truthy(seen):
            w = [
                "unreachable",
                xac_wu_snippet(src, cl),
                "unreachable cond arm after unconditional catch-all",
                al_at(cl, 2),
                al_at(cl, 3)
            ]
            return xac_wu_check_cond(tail(cls), True, src, env, stk, cons(w, ws))
        elif (al_eq(al_at(cl, 0), sym("list")) and pairp(al_at(cl, 1))):
            elems = al_at(cl, 1)
            tst = head(elems)
            ca = xac_wu_cond_catchall_p(tst, env)
            stk2 = xac_wu_push_nodes(elems, env, 0, stk)
            return xac_wu_check_cond(tail(cls), ca, src, env, stk2, ws)
        else:
            return xac_wu_check_cond(tail(cls), None, src, env, stk, ws)

# Check `match` clauses for arms after an unguarded catch-all, pushing reachable guards/bodies onto `stk`.
# local
def xac_wu_check_match(cls: list[list[Any]], seen: bool, src: str, env: XacStrset, dvars: XacStrset, unqual: bool, stk: list[list[Any]], ws: list[list[Any]]) -> list[Any]:
    if (cls is None):
        return [stk, ws]
    else:
        cl = head(cls)
        if al_truthy(seen):
            w = [
                "unreachable",
                xac_wu_snippet(src, cl),
                "unreachable match arm after unguarded catch-all pattern",
                al_at(cl, 2),
                al_at(cl, 3)
            ]
            return xac_wu_check_match(tail(cls), True, src, env, dvars, unqual, stk, cons(w, ws))
        elif (al_eq(al_at(cl, 0), sym("list")) and pairp(al_at(cl, 1))):
            elems = al_at(cl, 1)
            pat = head(elems)
            crest = tail(elems)
            guarded = (pairp(crest) and al_equal(xac_wu_sym_low(head(crest)), ":when"))
            env2 = (env if al_equal(xac_wu_sym_low(pat), "else") else xac_wu_bind_pat_stk([pat], env))
            body_nodes = (tail(crest) if al_truthy(guarded) else crest)
            stk2 = xac_wu_push_nodes(body_nodes, env2, 0, stk)
            ca = (xac_wu_match_catchall_p(pat, dvars, unqual) if (not al_truthy(guarded)) else None)
            return xac_wu_check_match(tail(cls), ca, src, env, dvars, unqual, stk2, ws)
        else:
            return xac_wu_check_match(tail(cls), None, src, env, dvars, unqual, stk, ws)

# Check `(if test then [else])` for constant `nil`/`t` conditions with dead branches.
# local
def xac_wu_check_if(args: list[list[Any]], src: str, env: XacStrset, stk: list[list[Any]], ws: list[list[Any]]) -> list[Any]:
    if ((args is None) or (tail(args) is None)):
        return [xac_wu_push_nodes(args, env, 0, stk), ws]
    else:
        tst = head(args)
        thn = nth(1, args)
        has_els = pairp(tail(tail(args)))
        els = (nth(2, args) if al_truthy(has_els) else None)
        tlow = xac_wu_sym_low(tst)
        if (al_eq(al_at(tst, 0), sym("sym")) and al_equal(tlow, "nil") and (not ("nil" in env))):
            w = [
                "unreachable",
                xac_wu_snippet(src, thn),
                "dead then-branch in constant (if nil ...)",
                al_at(thn, 2),
                al_at(thn, 3)
            ]
            return [(cons([els, env, 0], stk) if al_truthy(has_els) else stk), cons(w, ws)]
        elif ((al_eq(al_at(tst, 0), sym("sym")) or al_eq(al_at(tst, 0), sym("bsym"))) and
            al_equal(tlow, "t") and
            (not ("t" in env))):
            stk2 = cons([thn, env, 0], stk)
            if al_truthy(has_els):
                return [
                    stk2,
                    cons(
                        [
                            "unreachable",
                            xac_wu_snippet(src, els),
                            "dead else-branch in constant (if t ...)",
                            al_at(els, 2),
                            al_at(els, 3)
                        ],
                        ws
                    )
                ]
            else:
                return [stk2, ws]
        else:
            return [xac_wu_push_nodes(args, env, 0, stk), ws]

# Push `let` binding init expressions and body onto `stk` with bound names added to `benv`.
# local
def xac_wu_push_let(bnds: list[list[Any]], body: list[list[Any]], env: XacStrset, benv: XacStrset, stk: list[list[Any]]) -> list[list[Any]]:
    if (bnds is None):
        return xac_wu_push_nodes(body, benv, 0, stk)
    else:
        b = head(bnds)
        if (al_eq(al_at(b, 0), sym("list")) and pairp(al_at(b, 1)) and pairp(tail(al_at(b, 1)))):
            nm = xac_wu_binder_name(head(al_at(b, 1)))
            benv2 = (benv if (al_equal(nm, "") or al_equal(nm, "_")) else map_put(benv, nm, True))
            return xac_wu_push_let(tail(bnds), body, env, benv2, cons([nth(1, al_at(b, 1)), env, 0], stk))
        else:
            return xac_wu_push_let(tail(bnds), body, env, benv, stk)

# Push `let*` (or `let-some`/`let-result`) binding init expressions sequentially and body onto `stk`.
# local
def xac_wu_push_letstar(bnds: list[list[Any]], body: list[list[Any]], env: XacStrset, stk: list[list[Any]]) -> list[list[Any]]:
    if (bnds is None):
        return xac_wu_push_nodes(body, env, 0, stk)
    else:
        b = head(bnds)
        if (al_eq(al_at(b, 0), sym("list")) and pairp(al_at(b, 1)) and pairp(tail(al_at(b, 1)))):
            nm = xac_wu_binder_name(head(al_at(b, 1)))
            env2 = (env if (al_equal(nm, "") or al_equal(nm, "_")) else map_put(env, nm, True))
            return xac_wu_push_letstar(tail(bnds), body, env2, cons([nth(1, al_at(b, 1)), env, 0], stk))
        else:
            return xac_wu_push_letstar(tail(bnds), body, env, stk)

# Dispatch one live (`qq == 0`) spanned `'list` node for unreachable-branch analysis.
# local
def xac_wu_step_list(nd: list[Any], src: str, env: XacStrset, info: list[Any], rest: list[list[Any]], ws: list[list[Any]]) -> list[Any]:
    elems = al_at(nd, 1)
    h = (xac_wu_sym_low(head(elems)) if pairp(elems) else "")
    args = (tail(elems) if pairp(elems) else None)
    dvars = al_at(info, 0)
    unqual = al_at(info, 1)
    macs = al_at(info, 2)
    if (al_equal(h, "quote") or
        al_equal(h, "type") or
        al_equal(h, "struct") or
        al_equal(h, "data") or
        al_equal(h, "import") or
        al_equal(h, "export") or
        al_equal(h, "trait") or
        (h in macs)):
        return [rest, ws]
    elif al_equal(h, "quasiquote"):
        return [xac_wu_push_nodes(args, env, 1, rest), ws]
    elif al_equal(h, "cond"):
        return xac_wu_check_cond(args, None, src, env, rest, ws)
    elif (al_equal(h, "match") and pairp(args)):
        return xac_wu_check_match(tail(args), None, src, env, dvars, unqual, cons([head(args), env, 0], rest), ws)
    elif al_equal(h, "if"):
        return xac_wu_check_if(args, src, env, rest, ws)
    elif (al_equal(h, "module") and pairp(args)):
        return [xac_wu_push_nodes(tail(args), env, 0, rest), ws]
    elif (al_equal(h, "impl") and pairp(args)):
        return [xac_wu_push_nodes(tail(args), env, 0, rest), ws]
    elif ((al_equal(h, "def") or
            al_equal(h, "def-") or
            al_equal(h, "defun") or
            al_equal(h, "defun-local") or
            al_equal(h, "defmacro")) and
        pairp(args) and
        pairp(tail(args)) and
        al_eq(al_at(nth(1, args), 0), sym("list"))):
        env2 = xac_wu_bind_params(al_at(nth(1, args), 1), {})
        body = xac_wu_skip_ret_eff(tail(tail(args)))
        return [xac_wu_push_nodes(body, env2, 0, rest), ws]
    elif (al_equal(h, "lambda") and pairp(args) and al_eq(al_at(head(args), 0), sym("list"))):
        env2 = xac_wu_bind_params(al_at(head(args), 1), env)
        body = xac_wu_skip_ret_eff(tail(args))
        return [xac_wu_push_nodes(body, env2, 0, rest), ws]
    elif (al_equal(h, "let") and pairp(args)):
        named = (
            (al_eq(al_at(head(args), 0), sym("sym")) or al_eq(al_at(head(args), 0), sym("bsym"))) and
            (pairp(tail(args)) and al_eq(al_at(nth(1, args), 0), sym("list")))
        )
        bnds_nd = (nth(1, args) if al_truthy(named) else head(args))
        body = (tail(tail(args)) if al_truthy(named) else tail(args))
        benv0 = (map_put(env, xac_wu_sym_low(head(args)), True) if al_truthy(named) else env)
        if al_eq(al_at(bnds_nd, 0), sym("list")):
            return [xac_wu_push_let(al_at(bnds_nd, 1), body, env, benv0, rest), ws]
        else:
            return [xac_wu_push_nodes(args, env, 0, rest), ws]
    elif ((al_equal(h, "let*") or al_equal(h, "and-let*")) and
        pairp(args) and
        al_eq(al_at(head(args), 0), sym("list"))):
        return [xac_wu_push_letstar(al_at(head(args), 1), tail(args), env, rest), ws]
    elif ((al_equal(h, "let-some") or al_equal(h, "let-result")) and
        pairp(args) and
        al_eq(al_at(head(args), 0), sym("list"))):
        a0 = al_at(head(args), 1)
        has_ctors = (
            pairp(a0) and
            (
                al_bool((not al_eq(al_at(head(a0), 0), sym("list")))) and
                (pairp(tail(args)) and al_eq(al_at(nth(1, args), 0), sym("list")))
            )
        )
        bnds = (al_at(nth(1, args), 1) if al_truthy(has_ctors) else a0)
        body = (tail(tail(args)) if al_truthy(has_ctors) else tail(args))
        return [xac_wu_push_letstar(bnds, body, env, rest), ws]
    elif ((al_equal(h, "if-some") or al_equal(h, "if-let") or al_equal(h, "when-let")) and
        pairp(args) and
        pairp(tail(args)) and
        al_eq(al_at(head(args), 0), sym("list")) and
        pairp(al_at(head(args), 1)) and
        pairp(tail(al_at(head(args), 1)))):
        spec = al_at(head(args), 1)
        nm = xac_wu_binder_name(head(spec))
        env2 = (env if (al_equal(nm, "") or al_equal(nm, "_")) else map_put(env, nm, True))
        s1 = (cons([nth(2, args), env, 0], rest) if pairp(tail(tail(args))) else rest)
        return [cons([nth(1, spec), env, 0], cons([nth(1, args), env2, 0], s1)), ws]
    elif ((al_equal(h, "dolist") or al_equal(h, "dotimes")) and
        pairp(args) and
        al_eq(al_at(head(args), 0), sym("list")) and
        pairp(al_at(head(args), 1)) and
        pairp(tail(al_at(head(args), 1)))):
        spec = al_at(head(args), 1)
        nm = xac_wu_binder_name(head(spec))
        env2 = (env if (al_equal(nm, "") or al_equal(nm, "_")) else map_put(env, nm, True))
        return [cons([nth(1, spec), env, 0], xac_wu_push_nodes(tail(args), env2, 0, rest)), ws]
    elif ((al_equal(h, "bind") or al_equal(h, "mv-let")) and
        pairp(args) and
        pairp(tail(args)) and
        al_eq(al_at(head(args), 0), sym("list"))):
        env2 = xac_wu_bind_params(al_at(head(args), 1), env)
        return [cons([nth(1, args), env, 0], xac_wu_push_nodes(tail(tail(args)), env2, 0, rest)), ws]
    else:
        return [xac_wu_push_nodes(elems, env, 0, rest), ws]

# Explicit-stack walker collecting located unreachable warnings across spanned AST nodes.
# local
def xac_wu_walk(stk: list[list[Any]], src: str, info: list[Any], ws: list[list[Any]]) -> list[list[Any]]:
    if (stk is None):
        return reverse(ws)
    else:
        fr = head(stk)
        nd = al_at(fr, 0)
        env = al_at(fr, 1)
        qq = al_at(fr, 2)
        rest = tail(stk)
        k = al_at(nd, 0)
        if (al_eq(k, sym("sym")) or
            al_eq(k, sym("bsym")) or
            al_eq(k, sym("str")) or
            al_eq(k, sym("num")) or
            al_eq(k, sym("quote"))):
            return xac_wu_walk(rest, src, info, ws)
        elif al_eq(k, sym("vec")):
            if (qq > 0):
                return xac_wu_walk(xac_wu_push_nodes(al_at(nd, 1), env, qq, rest), src, info, ws)
            else:
                return xac_wu_walk(rest, src, info, ws)
        elif al_eq(k, sym("dlist")):
            if (qq > 0):
                return xac_wu_walk(xac_wu_push_nodes(head(al_at(nd, 1)), env, qq, cons([tail(al_at(nd, 1)), env, qq], rest)), src, info, ws)
            else:
                return xac_wu_walk(rest, src, info, ws)
        elif al_eq(k, sym("qq")):
            return xac_wu_walk(cons([al_at(nd, 1), env, al_wrap((qq + 1))], rest), src, info, ws)
        elif (al_eq(k, sym("unq")) or al_eq(k, sym("unqs"))):
            if (qq > 0):
                return xac_wu_walk(cons([al_at(nd, 1), env, al_wrap((qq - 1))], rest), src, info, ws)
            else:
                return xac_wu_walk(rest, src, info, ws)
        elif (qq > 0):
            h = xac_wu_head(nd)
            if al_equal(h, "quasiquote"):
                return xac_wu_walk(xac_wu_push_nodes(tail(al_at(nd, 1)), env, al_wrap((qq + 1)), rest), src, info, ws)
            elif (al_equal(h, "unquote") or al_equal(h, "unquote-splicing")):
                return xac_wu_walk(xac_wu_push_nodes(tail(al_at(nd, 1)), env, al_wrap((qq - 1)), rest), src, info, ws)
            else:
                return xac_wu_walk(xac_wu_push_nodes(al_at(nd, 1), env, qq, rest), src, info, ws)
        else:
            r = xac_wu_step_list(nd, src, env, info, rest, ws)
            return xac_wu_walk(al_at(r, 0), src, info, al_at(r, 1))

# Run `--warn=unreachable` analysis directly on user source `src` with fail-closed `xa-std-parse-lisp` parity checking.
# !caps: !try
def xac_warn_analyze_unreachable(src: str) -> list[list[Any]]:
    pr = xa_try((lambda : xa_std_parse_lisp(src)))
    if (not al_eq(al_at(pr, 0), sym("ok"))):
        return None
    else:
        rtops = al_at(pr, 1)
        stops = xac_wu_parse_loop(src, 0, al_len(src), 1, 0, None, None)
        verified = (
            None
            if ((stops is None) or (not al_num_eq(al_len(stops), al_len(rtops))))
            else xac_wu_filter_parity(stops, rtops, None)
        )
        if (verified is None):
            return None
        else:
            info = xac_wu_collect_top_info(stops, {}, None, {})
            return xac_wu_walk(xac_wu_push_nodes(verified, {}, 0, None), src, info, None)

