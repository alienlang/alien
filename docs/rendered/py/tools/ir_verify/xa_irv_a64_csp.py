# [Alien pure view (python) | 265 fns, 0 structs | 0 effectful]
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
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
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
def al_int(x):  # int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
    if type(x) is int: return x
    if type(x) is float:
        if x != x or x == float("inf") or x == float("-inf"): raise ValueError("int of a non-finite float")
        return int(x)
    if type(x) is str:
        i, n = 0, len(x)
        while i < n and x[i] in " \t\n\r": i += 1
        j = i + 1 if i < n and x[i] in "+-" else i
        k = j
        while k < n and "0" <= x[k] <= "9": k += 1
        return int(x[i:k]) if k > j else 0
    raise TypeError("int: unsupported operand")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_map_fold(fn, init, m):  # unordered fold calling fn(acc, k, v) for each entry
    if not callable(fn): raise TypeError("map-fold: expected function")
    if not isinstance(m, dict): raise TypeError("map-fold: expected map")
    acc = init
    for k, v in m.items(): acc = fn(acc, k, v)
    return acc
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Symbol or string name of evidence head `x` ("" for anything else).
# local
def xav_a64_csp_head(x: Any) -> str:
    if pairp(x):
        h = head(x)
        if (symbolp(h) or stringp(h)):
            return str(h)
        else:
            return ""
    else:
        return ""

# Name of an atom (symbol or string), else "".
# local
def xav_a64_csp_atom(x: Any) -> str:
    if (symbolp(x) or stringp(x)):
        return str(x)
    else:
        return ""

# The unique `(csp-v1 ...)` section of evidence sections `secs`, or a diagnostic string (unknown or duplicate section).
# local
def xav_a64_csp_find_sec(secs: Any, found: Any) -> Any:
    if (secs is None):
        if (found is None):
            return "evidence lacks its (csp-v1 ...) section"
        else:
            return found
    elif (not pairp(secs)):
        return "malformed evidence section list"
    elif al_equal(xav_a64_csp_head(head(secs)), "csp-v1"):
        if (found is None):
            return xav_a64_csp_find_sec(tail(secs), head(secs))
        else:
            return "duplicate (csp-v1 ...) evidence section"
    elif al_truthy((
        lambda h:
            (al_equal(h, "tier2-v1") or (al_equal(h, "air-fn") or al_equal(h, "rodata")))
    )(xav_a64_csp_head(head(secs)))):
        return xav_a64_csp_find_sec(tail(secs), found)
    else:
        return ("unknown evidence section: " + xav_a64_csp_head(head(secs)))

# Canonical path name of an imap / def / origin path form: "main", "fast", "slow", "rt-cold", "dup" (`(dup K)`, the
# K-th duplicate of an instruction's hot code a pass copied, K >= 1) or "pro" (`(pro)`, a shrink-wrapped frame push
# between a prefix and the body), else "".
# local
def xav_a64_csp_path(p: Any) -> str:
    s = (xav_a64_csp_head(p) if pairp(p) else xav_a64_csp_atom(p))
    if (pairp(p) and
        al_equal(s, "rt-cold") and
        al_num_eq(xav_list_len(p), 2) and
        al_truthy(fixnump(nth(1, p)))):
        return "rt-cold"
    elif (pairp(p) and
        al_equal(s, "dup") and
        al_num_eq(xav_list_len(p), 2) and
        al_truthy(fixnump(nth(1, p))) and
        (nth(1, p) >= 1)):
        return "dup"
    elif (pairp(p) and al_equal(s, "pro") and (tail(p) is None)):
        return "pro"
    elif pairp(p):
        return ""
    elif (al_equal(s, "main") or al_equal(s, "fast") or al_equal(s, "slow")):
        return s
    else:
        return ""

# True for a fixnum list of length `k`.
# local
def xav_a64_csp_fx_list_p(xs: Any, k: int) -> bool:
    if al_num_eq(k, 0):
        return al_bool((xs is None))
    elif (not pairp(xs)):
        return None
    elif (not al_truthy(fixnump(head(xs)))):
        return None
    else:
        return xav_a64_csp_fx_list_p(tail(xs), al_wrap((k - 1)))

# Diagnostic for a malformed `(BLK IDX PATH START END)` imap entry list, or nil.
# local
def xav_a64_csp_imap_shape_err(es: Any) -> str | None:
    if (es is None):
        return None
    elif (not pairp(es)):
        return "malformed (imap ...) section"
    elif al_truthy((
        lambda e:
            al_bool((not (pairp(e) and
                al_num_eq(xav_list_len(e), 5) and
                al_truthy(fixnump(nth(0, e))) and
                al_truthy(fixnump(nth(1, e))) and
                (not al_equal(xav_a64_csp_path(nth(2, e)), "")) and
                al_truthy(fixnump(nth(3, e))) and
                al_truthy(fixnump(nth(4, e))))))
    )(head(es))):
        return ("malformed imap range: " + str(head(es)))
    else:
        return xav_a64_csp_imap_shape_err(tail(es))

# True when `as` is a non-empty list of `(PATH MACH-IDX RES-POS)` anchors.
# local
def xav_a64_csp_anchors_p(as_: Any) -> bool:
    return (
        xav_list_fold(
            (lambda ok, a: (
                (
                    (
                        (fixnump(nth(2, a)) if al_truthy(fixnump(nth(1, a))) else None)
                        if al_truthy((
                            True
                            if (al_num_eq(xav_list_len(a), 3) and (not al_equal(xav_a64_csp_path(nth(0, a)), "")))
                            else (
                                (stringp(nth(3, a)) if al_truthy(xav_a64_csp_dup_anchor_p(a)) else None)
                                if al_num_eq(xav_list_len(a), 4)
                                else None
                            )
                        ))
                        else None
                    )
                    if pairp(a)
                    else None
                )
                if al_truthy(ok)
                else None
            )),
            True,
            as_
        )
        if pairp(as_)
        else None
    )

# True for a duplicate-range anchor `(dup J POS LOC)` (the value computed again by a copy of its position's code, in
# register LOC of its own).
# local
def xav_a64_csp_dup_anchor_p(a: Any) -> bool:
    return (
        pairp(a) and
        (al_bool(al_num_eq(xav_list_len(a), 4)) and al_equal(xav_a64_csp_atom(nth(0, a)), "dup"))
    )

# Location of anchor `a` of a def record of location `loc`: its own for a duplicate-range anchor.
# local
def xav_a64_csp_anchor_loc(a: list[Any], loc: str) -> str:
    if al_truthy(xav_a64_csp_dup_anchor_p(a)):
        return nth(3, a)
    else:
        return loc

# Diagnostic for a malformed `(VID ((PATH J RES) | (dup J RES LOC) ...) LOC)` def list, or nil.
# local
def xav_a64_csp_def_shape_err(ds: Any) -> str | None:
    if (ds is None):
        return None
    elif (not pairp(ds)):
        return "malformed (def ...) section"
    elif al_truthy((
        lambda d:
            al_bool((not (pairp(d) and
                al_num_eq(xav_list_len(d), 3) and
                stringp(nth(0, d)) and
                al_truthy(xav_a64_csp_anchors_p(nth(1, d))) and
                stringp(nth(2, d)))))
    )(head(ds))):
        return ("malformed def record: " + str(head(ds)))
    else:
        return xav_a64_csp_def_shape_err(tail(ds))

# Diagnostic for a malformed `(IDX ORIGIN SP)` call record list, or nil.
# local
def xav_a64_csp_calls_shape_err(recs: Any) -> str | None:
    if (recs is None):
        return None
    elif (not pairp(recs)):
        return "malformed (calls ...) section"
    elif al_truthy((
        lambda r:
            al_bool((not (pairp(r) and
                al_num_eq(xav_list_len(r), 3) and
                al_truthy(fixnump(nth(0, r))) and
                pairp(nth(1, r)) and
                al_truthy(fixnump(nth(2, r))))))
    )(head(recs))):
        return ("malformed call record: " + str(head(recs)))
    else:
        return xav_a64_csp_calls_shape_err(tail(recs))

# Diagnostic for a malformed `(site IDX (plan (REG CLASS OFF) ...))` record list, or nil (an empty plan is legal: a
# converted call with nothing live in caller-saved registers).
# local
def xav_a64_csp_sites_shape_err(sites: Any) -> str | None:
    if (sites is None):
        return None
    elif (not pairp(sites)):
        return "malformed site list"
    elif al_truthy((
        lambda s:
            al_bool((not (al_equal(xav_a64_csp_head(s), "site") and
                al_num_eq(xav_list_len(s), 3) and
                al_truthy(fixnump(nth(1, s))) and
                al_equal(xav_a64_csp_head(nth(2, s)), "plan") and
                al_truthy(xav_a64_csp_plan_shape_p(tail(nth(2, s)))))))
    )(head(sites))):
        return ("malformed site record: " + str(head(sites)))
    else:
        return xav_a64_csp_sites_shape_err(tail(sites))

# True when every plan entry is `("xN"|"dN" val|raw|fp OFF)`.
# local
def xav_a64_csp_plan_shape_p(ents: Any) -> bool:
    if (ents is None):
        return True
    elif (not pairp(ents)):
        return None
    elif al_truthy((
        lambda e:
            (
                (
                    (
                        (
                            (
                                lambda c:
                                    (al_equal(c, "val") or (al_equal(c, "raw") or al_equal(c, "fp")))
                            )(xav_a64_csp_atom(nth(1, e)))
                            if al_truthy(fixnump(nth(2, e)))
                            else None
                        )
                        if stringp(nth(0, e))
                        else None
                    )
                    if al_num_eq(xav_list_len(e), 3)
                    else None
                )
                if pairp(e)
                else None
            )
    )(head(ents))):
        return xav_a64_csp_plan_shape_p(tail(ents))
    else:
        return None

# `xs` without its first `k` elements.
# local
def xav_a64_csp_drop(xs: Any, k: int) -> Any:
    if ((k <= 0) or (not pairp(xs))):
        return xs
    else:
        return xav_a64_csp_drop(tail(xs), al_wrap((k - 1)))

# True for an instruction that ends a straight-line run: a label, branch, call, return or trap.
# local
def xav_a64_csp_cut_p(ins: list[Any]) -> bool:
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("lbl")) or al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("b-far")) or al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("bcond-far")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbz-far")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("cbnz-far")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbz-far")) or al_equal(__xar_case_k, sym("tbnz")) or al_equal(__xar_case_k, sym("tbnz-far")) or al_equal(__xar_case_k, sym("ret")) or al_equal(__xar_case_k, sym("br")) or al_equal(__xar_case_k, sym("bl")) or al_equal(__xar_case_k, sym("blr")) or al_equal(__xar_case_k, sym("brk")):
        return True
    else:
        return None

# True for a branch or return that ends a machine basic block (calls do not).
# local
def xav_a64_csp_br_p(ins: list[Any]) -> bool:
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("b-far")) or al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("bcond-far")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbz-far")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("cbnz-far")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbz-far")) or al_equal(__xar_case_k, sym("tbnz")) or al_equal(__xar_case_k, sym("tbnz-far")) or al_equal(__xar_case_k, sym("ret")) or al_equal(__xar_case_k, sym("br")) or al_equal(__xar_case_k, sym("brk")):
        return True
    else:
        return None

# True for an unconditional transfer (no fallthrough successor).
# local
def xav_a64_csp_uncond_p(ins: list[Any]) -> bool:
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("b-far")) or al_equal(__xar_case_k, sym("ret")) or al_equal(__xar_case_k, sym("br")) or al_equal(__xar_case_k, sym("brk")):
        return True
    else:
        return None

# Branch target label of `ins` (the last label-like operand of a branch), or nil.
# local
def xav_a64_csp_br_tgt(ins: list[Any]) -> Any:
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("b-far")):
        return xav_i1(ins)
    elif al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("bcond-far")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbz-far")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("cbnz-far")):
        return xav_i2(ins)
    elif al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbz-far")) or al_equal(__xar_case_k, sym("tbnz")) or al_equal(__xar_case_k, sym("tbnz-far")):
        return xav_i3(ins)
    else:
        return None

# Verifier noreturn routine set (`bl` of one is followed by `brk #0`): every `rt_err_*`, the bounds, divide, stack,
# fuel, capability and out-of-memory traps.
def xav_a64_csp_noreturn_p(lbl: Any) -> bool:
    return (
        al_or(
            xav_str_starts_with_p(lbl, "rt_err_"),
            lambda: (
                al_equal(lbl, "rt_prim_oob") or
                (
                    al_equal(lbl, "rt_prim_oob_val") or
                    (
                        al_equal(lbl, "rt_div_zero") or
                        (
                            al_equal(lbl, "rt_sb_stack_err") or
                            (
                                al_equal(lbl, "rt_sandbox_fuel_err") or
                                (
                                    al_equal(lbl, "rt_sb_cap_err") or
                                    (al_equal(lbl, "rt_gc_oom") or al_equal(lbl, "rt_fatal_str"))
                                )
                            )
                        )
                    )
                )
            )
        )
        if stringp(lbl)
        else None
    )

# GPR read mask of `ins`: value sources plus the base (and index) register of every memory access.
# local
def xav_a64_csp_gpr_reads(ins: list[Any]) -> int:
    base = (lambda __xar_k: (xav_i2(ins) if al_equal(__xar_k, sym("ldur-x")) or al_equal(__xar_k, sym("ldr-x")) or al_equal(__xar_k, sym("ldur-w")) or al_equal(__xar_k, sym("ldr-w")) or al_equal(__xar_k, sym("ldur-h")) or al_equal(__xar_k, sym("ldr-h")) or al_equal(__xar_k, sym("ldur-b")) or al_equal(__xar_k, sym("ldr-b")) or al_equal(__xar_k, sym("ldursw-x")) or al_equal(__xar_k, sym("ldrsw-x")) or al_equal(__xar_k, sym("ldursh-x")) or al_equal(__xar_k, sym("ldrsh-x")) or al_equal(__xar_k, sym("ldursb-x")) or al_equal(__xar_k, sym("ldrsb-x")) or al_equal(__xar_k, sym("ldur-d")) or al_equal(__xar_k, sym("ldr-d")) or al_equal(__xar_k, sym("ldur-s")) or al_equal(__xar_k, sym("ldr-s")) or al_equal(__xar_k, sym("ldur-q")) or al_equal(__xar_k, sym("ldr-q")) or al_equal(__xar_k, sym("stur-x")) or al_equal(__xar_k, sym("str-x")) or al_equal(__xar_k, sym("stur-w")) or al_equal(__xar_k, sym("str-w")) or al_equal(__xar_k, sym("stur-h")) or al_equal(__xar_k, sym("str-h")) or al_equal(__xar_k, sym("stur-b")) or al_equal(__xar_k, sym("str-b")) or al_equal(__xar_k, sym("stur-d")) or al_equal(__xar_k, sym("str-d")) or al_equal(__xar_k, sym("stur-s")) or al_equal(__xar_k, sym("str-s")) or al_equal(__xar_k, sym("stur-q")) or al_equal(__xar_k, sym("str-q")) or al_equal(__xar_k, sym("ldr-rx")) or al_equal(__xar_k, sym("ldr-rd")) or al_equal(__xar_k, sym("str-rx")) or al_equal(__xar_k, sym("str-rd")) or al_equal(__xar_k, sym("ldar-x")) or al_equal(__xar_k, sym("ldar-w")) or al_equal(__xar_k, sym("ldaxr-x")) or al_equal(__xar_k, sym("ldaxr-w")) else (xav_i3(ins) if al_equal(__xar_k, sym("ldp-off")) or al_equal(__xar_k, sym("ldp-d-off")) or al_equal(__xar_k, sym("ldp-q-off")) or al_equal(__xar_k, sym("stp-off")) or al_equal(__xar_k, sym("stp-d-off")) or al_equal(__xar_k, sym("stp-q-off")) or al_equal(__xar_k, sym("ldp-post")) or al_equal(__xar_k, sym("stp-pre")) else -1)))(head(ins))
    dyn = xav_a64_dyn_index(ins)
    return ((xav_a64_gpr_val_read_mask(ins) | (xav_bit(base) if (al_truthy(fixnump(base)) and (base >= 0) and (base < 31)) else 0)) | (
        xav_bit(dyn)
        if (al_truthy(fixnump(dyn)) and (dyn >= 0) and (dyn < 31) and (not al_equal(dyn, base)))
        else 0
    ))

# FP/SIMD read mask of `ins`: compute sources plus the stored registers of FP and Q stores.
# local
def xav_a64_csp_fp_reads(ins: list[Any]) -> int:
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("str-d")) or al_equal(__xar_case_k, sym("stur-s")) or al_equal(__xar_case_k, sym("str-s")) or al_equal(__xar_case_k, sym("stur-q")) or al_equal(__xar_case_k, sym("str-q")) or al_equal(__xar_case_k, sym("str-rd")):
        return xav_a64_vbit(xav_i1(ins))
    elif al_equal(__xar_case_k, sym("stp-d-off")) or al_equal(__xar_case_k, sym("stp-q-off")):
        return (xav_a64_vbit(xav_i1(ins)) | xav_a64_vbit(xav_i2(ins)))
    else:
        return xav_a64_fp_src_mask(ins)

# `(base . (lo . hi))` of a store to `[base + off]` (single, pair, partial or FP), or nil.
# local
def xav_a64_csp_store_span(ins: list[Any]) -> Any:
    is_st, base, lo, hi = xav_a64_store_span(ins)
    if (al_truthy(is_st) and (not al_eq(head(ins), sym("stp-pre")))):
        return cons(base, cons(lo, hi))
    else:
        return None

# `(base . (lo . width))` of an immediate-offset load (single or pair), or nil.
# local
def xav_a64_csp_load_span(ins: list[Any]) -> Any:
    op = head(ins)
    w = xav_a64_load_width(op)
    pair_p = member(op, [sym("ldp-off"), sym("ldp-d-off"), sym("ldp-q-off")])
    if (al_num_eq(w, 0) or al_eq(op, sym("ldp-post")) or (xav_a64_dyn_index(ins) >= 0)):
        return None
    else:
        return cons((xav_i3(ins) if al_truthy(pair_p) else xav_i2(ins)), cons(xav_a64_load_off(ins), w))

# True when op stores a full 8-byte X register word (single or pair).
# local
def xav_a64_csp_xstore_p(op) -> bool:
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("stp-off")):
        return True
    else:
        return None

# Constant held by GPR `r` at index `k` from a `movz`/`movk` chain in v[i, k), or -1 when unknown (xzr counts as 0).
# local
def xav_a64_csp_const(v: list[Any], i: int, k: int, r: int, acc: int) -> int:
    if al_num_eq(r, 31):
        return 0
    elif (i >= k):
        return acc
    else:
        ins = al_at(v, i)
        return xav_a64_csp_const(v, al_wrap((i + 1)), k, r, (al_wrap((xav_i2(ins) << (al_wrap((16 * xav_i3(ins))) & 63))) if (al_eq(head(ins), sym("movz")) and al_equal(xav_i1(ins), r)) else ((al_wrap((acc - (acc & al_wrap((65535 << (al_wrap((16 * xav_i3(ins))) & 63)))))) | al_wrap((xav_i2(ins) << (al_wrap((16 * xav_i3(ins))) & 63)))) if (al_eq(head(ins), sym("movk")) and al_equal(xav_i1(ins), r) and (acc >= 0)) else (-1 if (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(r)), 0)) else acc))))

# First index of the frame push `(stp-pre 29 30 31 -2)` in v[i, n), or -1.
# local
def xav_a64_csp_push(v: list[Any], i: int, n: int) -> int:
    if (i >= n):
        return -1
    elif al_equal(al_at(v, i), [sym("stp-pre"), 29, 30, 31, -2]):
        return i
    else:
        return xav_a64_csp_push(v, al_wrap((i + 1)), n)

# Association lookup of `k` in alist `xs`, or nil.
# local
def xav_a64_csp_alist(k: Any, xs: Any) -> Any:
    if (xs is None):
        return None
    elif al_equal(head(head(xs)), k):
        return head(xs)
    else:
        return xav_a64_csp_alist(k, tail(xs))

# `xb` without register `r` when the write mask `wm` (-1: unconditionally) covers it.
# local
def xav_a64_csp_xb_drop(r: int, xb: Any, wm: int) -> Any:
    if al_num_eq((wm & xav_bit(r)), 0):
        return xb
    else:
        return xav_list_fold((lambda acc, e: (acc if al_equal(head(e), r) else append(acc, [e]))), None, xb)

# Straight-line x29-relative address registers `xb` (`(reg . off)`, `off` nil when x29-derived with an unknown
# offset) after `ins`, over every GPR: moves, `add`/`sub` immediates (`i12` forms shifted by 12) and register adds of
# a known `movz` constant (`kb`: constant registers) keep exact offsets; any other write of an x29-derived source makes
# the destination unknown; other writes drop the register.
# local
def xav_a64_csp_xb_step(ins: list[Any], xb: Any, kb: Any) -> Any:
    op = head(ins)
    wm = xav_a64_gpr_write_mask(ins)
    d = xav_i1(ins)
    src = xav_a64_gpr_val_read_mask(ins)
    b2 = xav_a64_csp_fb(xav_i2(ins), xb)
    b3 = xav_a64_csp_fb(xav_i3(ins), xb)
    sub_p = member(op, [sym("sub-i"), sym("sub-i12"), sym("sub-r")])
    off = (lambda __xar_k: (b2 if al_equal(__xar_k, sym("mov-rr")) else ((
        (
            lambda k:
                (al_wrap((b2 - k)) if al_truthy(sub_p) else al_wrap((b2 + k)))
        )((
                al_wrap((xav_i3(ins) * 4096))
                if al_truthy(member(op, [sym("add-i12"), sym("sub-i12")]))
                else xav_i3(ins)
            ))
        if al_truthy(fixnump(b2))
        else b2
    ) if al_equal(__xar_k, sym("add-i")) or al_equal(__xar_k, sym("sub-i")) or al_equal(__xar_k, sym("add-i12")) or al_equal(__xar_k, sym("sub-i12")) else ((
        lambda c3:
            ((al_wrap((b2 - tail(c3))) if al_truthy(sub_p) else al_wrap((b2 + tail(c3)))) if (al_truthy(fixnump(b2)) and pairp(c3)) else (sym("unk") if ((not (b2 is None)) or (not (b3 is None))) else None))
    )(xav_a64_csp_alist(xav_i3(ins), kb)) if al_equal(__xar_k, sym("add-r")) or al_equal(__xar_k, sym("sub-r")) else (sym("unk") if al_truthy(xav_a64_csp_any_fb_p(src, xb)) else None)))))(op)
    if (al_eq(op, sym("bl")) or al_eq(op, sym("blr"))):
        return xav_a64_csp_xb_drop_mask(xb, wm)
    elif (al_num_eq(wm, 0) or (not al_truthy(fixnump(d))) or (d >= 31)):
        return xb
    elif (off is None):
        return xav_a64_csp_xb_drop(d, xb, -1)
    else:
        return cons(cons(d, (None if al_eq(off, sym("unk")) else off)), xav_a64_csp_xb_drop(d, xb, -1))

# x29 offset of address register `r` under `xb`: 0 for x29 itself, the recorded offset, `unk` for an x29-derived
# register of unknown offset, else nil.
# local
def xav_a64_csp_fb(r: Any, xb: Any) -> Any:
    if al_equal(r, 29):
        return 0
    elif (not al_truthy(fixnump(r))):
        return None
    elif pairp(xav_a64_csp_alist(r, xb)):
        o = tail(xav_a64_csp_alist(r, xb))
        if (o is None):
            return sym("unk")
        else:
            return o
    else:
        return None

# True when a register of read mask `m` is x29 or x29-derived under `xb`.
# local
def xav_a64_csp_any_fb_p(m: int, xb: Any) -> bool:
    return (
        True
        if (not al_num_eq((m & xav_bit(29)), 0))
        else xav_list_fold(
            (lambda acc, e: (acc if al_truthy(acc) else al_bool((not al_num_eq((m & xav_bit(head(e))), 0))))),
            None,
            xb
        )
    )

# `xb` without the registers of write mask `wm`.
# local
def xav_a64_csp_xb_drop_mask(xb: Any, wm: int) -> Any:
    return xav_list_fold(
        (lambda acc, e: (append(acc, [e]) if al_num_eq((wm & xav_bit(head(e))), 0) else acc)),
        None,
        xb
    )

# Constant registers `kb` (`(reg . value)`) after `ins`: `movz` defines, `movk` updates, any other write drops.
# local
def xav_a64_csp_kb_step(ins: list[Any], kb: Any) -> Any:
    op = head(ins)
    d = xav_i1(ins)
    wm = xav_a64_gpr_write_mask(ins)
    old = (xav_a64_csp_alist(d, kb) if al_truthy(fixnump(d)) else None)
    kb1 = xav_a64_csp_xb_drop_mask(kb, wm)
    if al_eq(op, sym("movz")):
        return cons(cons(d, al_wrap((xav_i2(ins) << (al_wrap((16 * xav_i3(ins))) & 63)))), kb1)
    elif (al_eq(op, sym("movk")) and pairp(old)):
        acc = tail(old)
        return cons(
            cons(
                d,
                (al_wrap((acc - (acc & al_wrap((65535 << (al_wrap((16 * xav_i3(ins))) & 63)))))) | al_wrap((xav_i2(ins) << (al_wrap((16 * xav_i3(ins))) & 63))))
            ),
            kb1
        )
    else:
        return kb1

# `(lo . hi)` x29-relative byte span of store `ins` under the address registers `xb`, `unk` for a store through an
# x29-derived register of unknown offset, or nil for a non-frame store.
# local
def xav_a64_csp_fspan(ins: list[Any], xb: Any) -> Any:
    sp = xav_a64_csp_store_span(ins)
    adj = (xav_a64_csp_fb(head(sp), xb) if pairp(sp) else None)
    if (adj is None):
        return None
    elif al_eq(adj, sym("unk")):
        return sym("unk")
    else:
        return cons(al_wrap((adj + head(tail(sp)))), al_wrap((adj + tail(tail(sp)))))

# True when vector register `r` holds a nil vector at `j`: its last write in v(p, j] is `v-dup-gpr` of a GPR holding 7.
# local
def xav_a64_csp_vnil_p(v: list[Any], p: int, j: int, r: Any) -> bool:
    if (j <= p):
        return None
    elif (not al_num_eq((xav_a64_fp_dest_mask(al_at(v, j)) & xav_a64_vbit(r)), 0)):
        ins = al_at(v, j)
        return (
            al_eq(head(ins), sym("v-dup-gpr")) and
            al_bool(al_num_eq(xav_a64_csp_const(v, al_wrap((p + 1)), j, xav_i3(ins), -1), 7))
        )
    else:
        return xav_a64_csp_vnil_p(v, p, al_wrap((j - 1)), r)

# True when GPR `r` may source the prologue word at x29 offset `woff` (nil when unknown) at index `i` (push at `p`):
# `xzr`, a callee-saved GPR `x19..x25`, or `x16`/`x17` holding nil (7), or any known constant for the header word.
# The GC footprint words are restricted further by xav-a64-csp-pro-store-err.
# local
def xav_a64_csp_pro_src_ok(v: list[Any], p: int, i: int, r: Any, woff: Any) -> bool:
    if (not al_truthy(fixnump(r))):
        return None
    elif (al_num_eq(r, 31) or ((r >= 19) and (r <= 25))):
        return True
    elif (al_num_eq(r, 16) or al_num_eq(r, 17)):
        c = xav_a64_csp_const(v, al_wrap((p + 1)), i, r, -1)
        if al_equal(woff, -8):
            return al_bool((c >= 0))
        else:
            return al_bool(al_num_eq(c, 7))
    else:
        return None

# True for the instruction at `i` of the frame-setup sequence after the push at `p` (`xb`: x29-derived address
# registers): frame pointer and stack adjustments, `x16`/`x17` constants and frame addresses, the nil vector, stores of
# prologue sources (xav-a64-csp-pro-src-ok, `d8..d15`, nil vectors) and the uncounted `stp Rt, xzr, [x29, #-16]` raw
# save with its zero count. The first other instruction ends it.
def xav_a64_csp_pro_p(v: list[Any], p: int, i: int, xb: Any) -> bool:
    ins = al_at(v, i)
    op = head(ins)
    fs = xav_a64_csp_fspan(ins, xb)
    w0 = (head(fs) if pairp(fs) else None)
    w1 = (al_wrap((head(fs) + 8)) if pairp(fs) else None)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("mov-rr")):
        return al_equal(ins, [sym("mov-rr"), 29, 31])
    elif al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("sub-i12")):
        return (
            (al_equal(xav_i1(ins), 31) and al_equal(xav_i2(ins), 31)) or
            ((al_equal(xav_i1(ins), 16) or al_equal(xav_i1(ins), 17)) and al_equal(xav_i2(ins), 29))
        )
    elif al_equal(__xar_case_k, sym("add-i")):
        return ((al_equal(xav_i1(ins), 16) or al_equal(xav_i1(ins), 17)) and al_equal(xav_i2(ins), 29))
    elif al_equal(__xar_case_k, sym("sub-ext")):
        return (al_equal(xav_i1(ins), 31) and al_equal(xav_i2(ins), 31))
    elif al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movk")):
        return (al_equal(xav_i1(ins), 16) or al_equal(xav_i1(ins), 17))
    elif al_equal(__xar_case_k, sym("v-dup-gpr")):
        return (al_equal(xav_i3(ins), 16) or al_equal(xav_i3(ins), 17))
    elif al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("str-x")):
        return (xav_a64_csp_pro_src_ok(v, p, i, xav_i1(ins), w0) if pairp(fs) else None)
    elif al_equal(__xar_case_k, sym("stp-off")):
        return (
            (
                True
                if (al_equal(xav_i2(ins), 31) and al_equal(xav_i3(ins), 29) and al_equal(xav_i4(ins), -2))
                else (
                    xav_a64_csp_pro_src_ok(v, p, i, xav_i2(ins), w1)
                    if al_truthy(xav_a64_csp_pro_src_ok(v, p, i, xav_i1(ins), w0))
                    else None
                )
            )
            if pairp(fs)
            else None
        )
    elif al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("str-d")):
        return (
            (
                (al_bool((xav_i1(ins) >= 8)) and al_bool((xav_i1(ins) <= 15)))
                if al_truthy(fixnump(xav_i1(ins)))
                else None
            )
            if pairp(fs)
            else None
        )
    elif al_equal(__xar_case_k, sym("stp-d-off")):
        return (
            (
                (
                    (
                        (
                            (al_bool((xav_i2(ins) >= 8)) and al_bool((xav_i2(ins) <= 15)))
                            if al_truthy(fixnump(xav_i2(ins)))
                            else None
                        )
                        if (xav_i1(ins) <= 15)
                        else None
                    )
                    if (xav_i1(ins) >= 8)
                    else None
                )
                if al_truthy(fixnump(xav_i1(ins)))
                else None
            )
            if pairp(fs)
            else None
        )
    elif al_equal(__xar_case_k, sym("stur-q")) or al_equal(__xar_case_k, sym("str-q")):
        return (xav_a64_csp_vnil_p(v, p, al_wrap((i - 1)), xav_i1(ins)) if pairp(fs) else None)
    elif al_equal(__xar_case_k, sym("stp-q-off")):
        return (
            (
                xav_a64_csp_vnil_p(v, p, al_wrap((i - 1)), xav_i2(ins))
                if al_truthy(xav_a64_csp_vnil_p(v, p, al_wrap((i - 1)), xav_i1(ins)))
                else None
            )
            if pairp(fs)
            else None
        )
    else:
        return None

# First index at or after `i` outside the prologue region of the push at `p`, or n.
def xav_a64_csp_pro_end(v: list[Any], p: int, i: int, n: int, xb: Any) -> int:
    if (i >= n):
        return n
    elif al_truthy(xav_a64_csp_pro_p(v, p, i, xb)):
        return xav_a64_csp_pro_end(v, p, al_wrap((i + 1)), n, xav_a64_csp_xb_step(al_at(v, i), xb, None))
    else:
        return i

# Index of the count-header store (span covering `[x29 - 8, x29)`) in the region v[i, e), or -1.
# local
def xav_a64_csp_hdr(v: list[Any], i: int, e: int, xb: Any) -> int:
    if (i >= e):
        return -1
    else:
        fs = xav_a64_csp_fspan(al_at(v, i), xb)
        if (pairp(fs) and (head(fs) < 0) and (tail(fs) > -8)):
            return i
        else:
            return xav_a64_csp_hdr(v, al_wrap((i + 1)), e, xav_a64_csp_xb_step(al_at(v, i), xb, None))

# Last index in the region v[i, e) of a store overlapping `[x29 - 8*(N+1), x29)`, at least `last`.
# local
def xav_a64_csp_last_fp_store(v: list[Any], i: int, e: int, nn: int, last: int, xb: Any) -> int:
    if (i >= e):
        return last
    else:
        fs = xav_a64_csp_fspan(al_at(v, i), xb)
        return xav_a64_csp_last_fp_store(v, al_wrap((i + 1)), e, nn, (
            i
            if (pairp(fs) and (head(fs) < 0) and (tail(fs) > al_wrap((-8 * al_wrap((nn + 1))))))
            else last
        ), xav_a64_csp_xb_step(al_at(v, i), xb, None))

# Slot count written by the header store `h` of the region of the push at `p`: the constant of `Rt2` of
# `stp Rt1, Rt2, [x29, #-16]` or of `Rt` of `stur Rt, [x29, #-8]`; 0 for any other shape.
# local
def xav_a64_csp_hdr_count(v: list[Any], p: int, h: int) -> int:
    ins = al_at(v, h)
    if (al_eq(head(ins), sym("stp-off")) and al_equal(xav_i3(ins), 29) and al_equal(xav_i4(ins), -2)):
        return xav_a64_csp_const(v, al_wrap((p + 1)), h, xav_i2(ins), -1)
    elif (al_eq(head(ins), sym("stur-x")) and al_equal(xav_i2(ins), 29) and al_equal(xav_i3(ins), -8)):
        return xav_a64_csp_const(v, al_wrap((p + 1)), h, xav_i1(ins), -1)
    else:
        return 0

# `(N . PEND)` of the first counted prologue region of v[i, n): the count its header writes and the index of its last
# footprint store, or `(0 . -1)` when no frame-push region writes a count (frameless, uncounted, bare trap pads).
# local
def xav_a64_csp_frame_from(v: list[Any], i: int, n: int) -> Any:
    p = xav_a64_csp_push(v, i, n)
    e = (-1 if (p < 0) else xav_a64_csp_pro_end(v, p, al_wrap((p + 1)), n, None))
    h = (-1 if (p < 0) else xav_a64_csp_hdr(v, al_wrap((p + 1)), e, None))
    nn = (0 if (h < 0) else xav_a64_csp_hdr_count(v, p, h))
    if (p < 0):
        return cons(0, -1)
    elif (nn > 0):
        return cons(nn, xav_a64_csp_last_fp_store(v, al_wrap((p + 1)), e, nn, h, None))
    else:
        return xav_a64_csp_frame_from(v, al_wrap((p + 1)), n)

# `(N . PEND)` re-derived from the prologue regions of `v` (xav-a64-csp-frame-from).
def xav_a64_csp_frame(v: list[Any]) -> Any:
    return xav_a64_csp_frame_from(v, 0, al_len(v))

# Prologue-region map of `v`: a vector holding, at every index inside a frame-push region, the index of its push
# (-1 elsewhere).
# local
def xav_a64_csp_pro_map(v: list[Any], i: int, n: int, acc: list[Any], p: int, pe: int) -> list[Any]:
    if (i >= n):
        return vec(*reverse(acc))
    else:
        push_p = al_equal(al_at(v, i), [sym("stp-pre"), 29, 30, 31, -2])
        p1 = (i if al_truthy(push_p) else p)
        pe1 = (xav_a64_csp_pro_end(v, i, al_wrap((i + 1)), n, None) if al_truthy(push_p) else (-1 if (i >= pe) else pe))
        return xav_a64_csp_pro_map(v, al_wrap((i + 1)), n, cons((p1 if ((not al_truthy(push_p)) and (pe1 >= 0) and (i < pe1)) else -1), acc), p1, pe1)

# True when GPR `r` holds `7` at index `i` (region from `p`) or is a root register `x19..x22`.
# local
def xav_a64_csp_root_or_nil_p(v: list[Any], p: int, i: int, r: Any) -> bool:
    return (
        (
            (al_bool((r >= 19)) and al_bool((r <= 22))) or
            al_bool(al_num_eq(xav_a64_csp_const(v, al_wrap((p + 1)), i, r, -1), 7))
        )
        if al_truthy(fixnump(r))
        else None
    )

# Diagnostic for a prologue-region store `ins` at `i` writing the count header (count `nn`, push at `p`), or nil:
# `stp Rt1, Rt2, [x29, #-16]` with `Rt2` the count and `Rt1` nil or a root register, `stur Rt, [x29, #-8]` with the
# count, or a zero count in an uncounted frame.
# local
def xav_a64_csp_pro_hdr_err(v: list[Any], p: int, i: int, nn: int, ins: list[Any]) -> str | None:
    stp_p = (al_eq(head(ins), sym("stp-off")) and (al_equal(xav_i3(ins), 29) and al_equal(xav_i4(ins), -2)))
    stur_p = (al_eq(head(ins), sym("stur-x")) and (al_equal(xav_i2(ins), 29) and al_equal(xav_i3(ins), -8)))
    if (not (al_truthy(stp_p) or al_truthy(stur_p))):
        return ("@" + str(i) + ": count header written by a store that is no counted header shape")
    elif (not al_num_eq(xav_a64_csp_hdr_count(v, p, i), nn)):
        return ("@" + str(i) + ": prologue count header does not store the slot count " + str(nn))
    elif (al_truthy(stp_p) and
        (nn > 0) and
        (not al_truthy(xav_a64_csp_root_or_nil_p(v, p, i, xav_i1(ins))))):
        return ("@" + str(i) + ": counted prologue stp slot 0 holds neither nil nor a root register")
    else:
        return None

# True when the word at x29 offset `w` lies in the GC slot footprint `[x29 - 8*(N+1), x29 - 8)`.
# local
def xav_a64_csp_in_fp_p(w: int, nn: int) -> bool:
    return (
        al_bool((nn > 0)) and
        (al_bool((w < -8)) and al_bool((w >= al_wrap((-8 * al_wrap((nn + 1)))))))
    )

# Diagnostic for one prologue-region store at `i` (fs its x29 span, count `nn`, push at `p`), or nil: a header store
# must have a counted header shape (xav-a64-csp-pro-hdr-err); every GC slot word is written by an aligned 8-byte X
# store of nil or a root register `x19..x22` (never a D register, a raw callee-saved `x23..x25` or `xzr`) or by a
# nil Q vector.
# local
def xav_a64_csp_pro_store_err(v: list[Any], p: int, i: int, nn: int, fs: Any) -> str | None:
    ins = al_at(v, i)
    op = head(ins)
    w0 = (head(fs) if pairp(fs) else 0)
    if (not (pairp(fs) and (head(fs) < 0) and (tail(fs) > al_wrap((-8 * al_wrap((nn + 1))))))):
        return None
    elif (tail(fs) > -8):
        return xav_a64_csp_pro_hdr_err(v, p, i, nn, ins)
    elif (not al_num_eq((al_wrap((0 - w0)) & 7), 0)):
        return ("@" + str(i) + ": prologue stores a misaligned word into a GC slot")
    elif al_truthy((lambda __xar_k: (xav_a64_csp_pro_word_ok_p(v, p, i, nn, xav_i1(ins), w0) if al_equal(__xar_k, sym("stur-x")) or al_equal(__xar_k, sym("str-x")) else ((
        xav_a64_csp_pro_word_ok_p(v, p, i, nn, xav_i2(ins), al_wrap((w0 + 8)))
        if al_truthy(xav_a64_csp_pro_word_ok_p(v, p, i, nn, xav_i1(ins), w0))
        else None
    ) if al_equal(__xar_k, sym("stp-off")) else (True if al_equal(__xar_k, sym("stur-q")) or al_equal(__xar_k, sym("str-q")) else (True if al_equal(__xar_k, sym("stp-q-off")) else None)))))(op)):
        return None
    else:
        return ("@" + str(i) + ": prologue " + str(op) + " writes a raw, FP or non-root word into the GC slot footprint")

# True when GPR `r` may source the prologue word at x29 offset `w`: any prologue source outside the GC footprint, nil or
# a root register `x19..x22` inside it.
# local
def xav_a64_csp_pro_word_ok_p(v: list[Any], p: int, i: int, nn: int, r: Any, w: int) -> bool:
    return (True if (not al_truthy(xav_a64_csp_in_fp_p(w, nn))) else xav_a64_csp_root_or_nil_p(v, p, i, r))

# Runtime routines the compiler lowers as non-safepoint `call.rt` (the verifier's copy of xa-be-a64-rt-nogc-p, its word
# builtins and the portable FFI helpers).
# local
def xav_a64_csp_rt_nogc_names() -> list[Any]:
    return [
        "rt_cmp",
        "rt_b_eq",
        "rt_b_lt",
        "rt_b_gt",
        "rt_b_le",
        "rt_b_ge",
        "rt_b_not",
        "rt_cmp_i",
        "rt_b_len",
        "rt_b_nth",
        "rt_b_fxor",
        "rt_b_null",
        "rt_b_vecp",
        "rt_b_mapp",
        "rt_b_pidp",
        "rt_b_f64p",
        "rt_b_fx_lt",
        "rt_b_fx_gt",
        "rt_b_fx_le",
        "rt_b_fx_ge",
        "rt_b_fx_eq",
        "rt_b_fxand",
        "rt_b_fxxor",
        "rt_b_fxshl",
        "rt_b_fxshr",
        "rt_b_pairp",
        "rt_b_equal",
        "rt_el_core",
        "rt_b_fx_add",
        "rt_b_fx_sub",
        "rt_b_fx_mul",
        "rt_b_fx_div",
        "rt_b_fx_mod",
        "rt_b_slicep",
        "rt_b_length",
        "rt_b_f64_lt",
        "rt_b_f64_gt",
        "rt_b_f64_eq",
        "rt_rem_slot",
        "rt_b_num_eq",
        "rt_f64_both",
        "rt_b_symbolp",
        "rt_b_stringp",
        "rt_b_numberp",
        "rt_b_futurep",
        "rt_b_u8_vecp",
        "rt_b_vec_len",
        "rt_b_map_len",
        "rt_slice_chk",
        "rt_b_map_has",
        "rt_b_map_get",
        "rt_f64_unbox",
        "rt_crc32c_hw",
        "rt_b_fx_sub_v",
        "rt_b_f64_vecp",
        "rt_b_i64_vecp",
        "rt_b_f32_vecp",
        "rt_b_i32_vecp",
        "rt_equal_bool",
        "rt_b_slice_eq",
        "rt_val_to_i64",
        "rt_ryu_ent_mv",
        "rt_ryu_format",
        "rt_err_u8_rng",
        "rt_err_i32_rng",
        "rt_b_functionp",
        "rt_b_slice_len",
        "rt_b_char_code",
        "rt_b_slice_ref",
        "rt_arena_enter",
        "rt_big_cmp_abs",
        "rt_b_u8_vec_len",
        "rt_b_u8_vec_ref",
        "rt_b_u8_vec_sum",
        "rt_str_range_eq",
        "rt_b_bytes_byte",
        "rt_b_unix_close",
        "rt_b_f64_vec_len",
        "rt_b_i64_vec_len",
        "rt_b_f32_vec_len",
        "rt_b_i32_vec_len",
        "rt_b_string_find",
        "rt_b_i32_vec_ref",
        "rt_b_u8_vec_find",
        "rt_b_map_get_raw",
        "rt_b_map_has_raw",
        "rt_arena_exit_mv",
        "rt_b_char_code_at",
        "rt_b_string_eq_at",
        "rt_b_bytes_u32_at",
        "rt_val_to_raw_i64",
        "rt_w1d_in_nursery",
        "rt_b_string_length",
        "rt_b_bytes_skip_ws",
        "rt_arena_unwind_to",
        "rt_b_recv_deadline",
        "rt_b_f64_vec_sum_u",
        "rt_b_f64_vec_dot_u",
        "rt_b_recv_stash_put",
        "rt_b_shm_ring_close",
        "rt_w1d_vec_writable",
        "rt_w1d_hash_seed",
        "rt_map_get_str_range",
        "rt_b_map_get_sym_raw",
        "rt_b_map_has_sym_raw",
        "rt_b_map_get_id_sub",
        "rt_b_map_get_str_sub",
        "rt_b_bytes_find_byte",
        "rt_b_recv_stash_take",
        "rt_b_shm_ring_attach",
        "rt_sha1_blocks_shani",
        "rt_sha256_blocks_shani",
        "rt_arena_unwind_to_depth",
        "rt_b_bytes_find_non_ascii",
        "rt_b_bytes_find_html_special",
        "rt_b_i64_popcnt",
        "rt_b_i64_ctz",
        "rt_b_i64_clz",
        "rt_b_bytes_u16_at",
        "rt_b_bytes_u56_at",
        "rt_b_bytes_u16be_at",
        "rt_b_bytes_u32be_at",
        "rt_b_u8_vec_u16_at",
        "rt_b_u8_vec_u32_at",
        "rt_b_u8_vec_u56_at",
        "rt_b_fxmulhi",
        "rt_b_i64_bit_raw",
        "rt_w1d_strbuf_writable",
        "rt_aead_hw_probe",
        "rt_w1d_val_to_low_u64",
        "rt_b_u64_add_carry",
        "rt_b_u64_sub_borrow",
        "rt_b_u64_eq",
        "rt_b_u64_lt",
        "rt_b_u64_le",
        "rt_b_u64_gt",
        "rt_b_u64_ge",
        "rt_aead_aes128_ecb_hw",
        "rt_aead_aes128_gcm_hw",
        "rt_aead_aes256_gcm_hw",
        "rt_aead_chacha20_avx2",
        "rt_aead_chacha20_avx512",
        "rt_aead_aes256_gcm_siv_hw",
        "rt_argon2_fill_block_avx512",
        "rt_argon2_fill_block_avx2",
        "rt_media_hw_probe",
        "rt_crc32_ieee_hw",
        "rt_adler32_hw",
        "rt_r4_byte_op_hw",
        "rt_r4_swizzle4_hw",
        "rt_r4_deinterleave_hw",
        "rt_r4_interleave_hw",
        "rt_r4_macc_u8_hw",
        "rt_r4_resample_h_hw",
        "rt_r4_resample_v16_hw",
        "rt_b_crc32_ieee_str",
        "rt_b_crc32_ieee_u8_vec",
        "rt_b_adler32_update",
        "rt_b_adler32_combine",
        "rt_ext_bytes_len",
        "rt_ext_bytes_u8_at",
        "rt_ext_bytes_u16_at",
        "rt_ext_bytes_u32_at",
        "rt_ext_bytes_eq",
        "rt_ext_bytes_eq_str_at",
        "rt_ext_bytes_cmp_str_range",
        "rt_ext_bytes_crc32c",
        "rt_ffi_find_json_special",
        "rt_ffi_skip_json_ws",
        "rt_ffi_span_eq",
        "rt_ffi_memeq",
        "rt_ffi_copy_at",
        "rt_ffi_memcpy",
        "rt_ffi_memset",
        "rt_ffi_read_u8",
        "rt_ffi_write_u8",
        "rt_ffi_read_i64_fx",
        "rt_ffi_read_i32",
        "rt_ffi_read_u32",
        "rt_ffi_write_i32",
        "rt_ffi_write_i64",
        "rt_ffi_write_f64",
        "rt_ffi_write_f32",
        "rt_ffi_read_u32_be",
        "rt_ffi_write_u32_be",
        "rt_ffi_write_u64_be",
        "rt_ffi_f64_dot_ptr_u",
        "rt_ffi_scan_copy_json_str",
        "rt_ffi_parse_i64_to",
        "rt_ffi_parse_f64_to",
        "rt_ffi_read_leb128_to",
        "rt_ffi_read_zigzag_to",
        "rt_ffi_read_zigzag_array",
        "rt_ffi_write_leb128",
        "rt_ffi_write_zigzag",
        "rt_ffi_write_zigzag_from",
        "rt_ffi_write_zigzag_array",
        "rt_ffi_write_bytes",
        "rt_ffi_write_i64_dec"
    ]

# nogc runtime routines that are still no no-heap-regs callees (arena, variadic argv, GC metadata and the fixnum
# helpers that may promote), the verifier's copy of xa-be-a64-rt-nhr-p's exclusions.
# local
def xav_a64_csp_rt_nhr_excl_p(c: str) -> bool:
    return al_or(
        xav_str_starts_with_p(c, "rt_arena_"),
        lambda: member(
            c,
            [
                "rt_b_vec",
                "rt_b_add",
                "rt_b_sub",
                "rt_b_mul",
                "rt_b_list",
                "rt_b_print",
                "rt_b_apply",
                "rt_b_error",
                "rt_b_append",
                "rt_b_funcall",
                "rt_b_map_new",
                "rt_b_fx_sub_v",
                "rt_b_print_err",
                "rt_b_string_append",
                "rt_b_xa_jit_sandbox",
                "rt_b_xa_jit_sandbox_stats",
                "rt_b_xa_jit_sandbox_isolated",
                "rt_rem_slot",
                "rt_b_recv_stash_put",
                "rt_ffi_memset",
                "rt_fatal_str",
                "rt_w1d_in_nursery",
                "rt_w1d_vec_writable",
                "rt_w1d_hash_seed",
                "rt_w1d_strbuf_writable",
                "rt_b_fx_add",
                "rt_b_fx_sub",
                "rt_b_fx_mul",
                "rt_b_fx_div",
                "rt_b_fx_mod"
            ]
        )
    )

# AIR-L `l.*` opcodes no no-heap-regs function may contain (allocation, polls, syscalls, barriers, heap and
# thread-context registers, arenas).
# local
def xav_a64_csp_nhr_l_bad_p(op: str) -> bool:
    return al_or(
        member(
            op,
            [
                "l.alloc",
                "l.alloc.fill",
                "l.gc.poll",
                "l.sys",
                "l.store.wb",
                "l.fp.get",
                "l.hp.get",
                "l.hp.set",
                "l.hl.get",
                "l.hl.set",
                "l.tc.load",
                "l.tc.store"
            ]
        ),
        lambda: xav_str_starts_with_p(op, "l.arena")
    )

# Callee name of a call's operands (`(sym NAME)`, a string or a symbol first operand), or "".
# local
def xav_a64_csp_callee(args: Any) -> str:
    if (not pairp(args)):
        return ""
    else:
        a0 = head(args)
        if (pairp(a0) and al_truthy(member(xav_a64_csp_head(a0), ["sym", "str"])) and pairp(tail(a0))):
            return xav_a64_csp_atom(nth(1, a0))
        else:
            return xav_a64_csp_atom(a0)

# No-heap-regs dependency state after one call (the verifier's copy of xa-be-a64-nhr-call-deps): `deps` (t: none yet,
# a list: module callees) or nil when the call is not provably heap-register free.
# local
def xav_a64_csp_nhr_call(op: str, args: Any, cls: Any, deps: Any, nogc: dict[Any, Any]) -> Any:
    c = xav_a64_csp_callee(args)
    if (al_equal(c, "") or al_truthy(xav_air_clauses_has_attr_p(cls, "safepoint"))):
        return None
    elif al_truthy(member(op, ["call", "call.u", "tailcall", "tailcall.u"])):
        return cons(c, (None if al_eq(deps, True) else deps))
    elif ((c in nogc) and (not al_truthy(xav_a64_csp_rt_nhr_excl_p(c)))):
        return deps
    else:
        return None

# Dependency state of one parsed instruction `pi` = `(dsts op args clauses)`.
# local
def xav_a64_csp_nhr_inst(pi: list[Any], deps: Any, nogc: dict[Any, Any]) -> Any:
    op = nth(1, pi)
    if (deps is None):
        return None
    elif (al_truthy(member(op, ["call", "call.u", "tailcall", "tailcall.u"])) or
        al_equal(op, "call.rt") or
        al_equal(op, "tailcall.rt")):
        return xav_a64_csp_nhr_call(op, nth(2, pi), nth(3, pi), deps, nogc)
    elif (al_equal(op, "h.const") or
        al_equal(op, "h.refine") or
        al_truthy(xav_str_starts_with_p(op, "v."))):
        return deps
    elif (al_truthy(xav_str_starts_with_p(op, "l.")) and (not al_truthy(xav_a64_csp_nhr_l_bad_p(op)))):
        return deps
    elif al_truthy(member(op, ["ret", "jump", "br", "switch", "unreachable"])):
        return deps
    elif (al_equal(op, "trap") and (not al_equal(xav_a64_csp_callee(nth(2, pi)), "user"))):
        return deps
    else:
        return None

# No-heap-regs dependency state of the parsed AIR function model `af` (xav-a64-csp-air-fn).
# local
def xav_a64_csp_nhr_fn_deps(af: list[Any], nogc: dict[Any, Any]) -> Any:
    if al_truthy(al_at(af, 9)):
        return None
    else:
        return xav_list_fold(
            (lambda deps, b: xav_a64_csp_nhr_inst(al_at(b, 4), xav_list_fold((lambda d, pi: xav_a64_csp_nhr_inst(pi, d, nogc)), deps, al_at(b, 3)), nogc)),
            True,
            al_at(af, 1)
        )

# Greatest no-heap-regs fixpoint over `cands` (name -> deps): drop every candidate with a callee outside the set.
# local
def xav_a64_csp_nhr_fix(cands: dict[Any, Any]) -> dict[Any, Any]:
    next = al_map_fold((lambda acc, k, deps: (
        acc
        if (pairp(deps) and
            (not al_truthy(xav_list_fold((lambda ok, c: (al_bool((c in cands)) if al_truthy(ok) else None)), True, deps))))
        else map_put(acc, k, deps)
    )), {}, cands)
    if al_num_eq(al_len(next), al_len(cands)):
        return cands
    else:
        return xav_a64_csp_nhr_fix(next)

# Prepared module of a dump for the csp shard: `(vec 'csp-prep lmod fns nhr legacy-p labels nogc)` with `fns` the parsed
# AIR function models by name, `nhr` the no-heap-regs function set, `labels` AIR name -> entry label from the entries'
# `(imap (fn NAME))` claims. A nil `lmod` prepares an AIR-free dump.
def xav_a64_csp_prep(lmod, mir_fns, rt_tbls: list[Any]) -> list[Any]:
    nogc = xav_list_fold((lambda m, s: map_put(m, s, True)), {}, xav_a64_csp_rt_nogc_names())
    items = (tail(tail(lmod)) if (pairp(lmod) and pairp(tail(lmod))) else None)
    fns = xav_list_fold(
        (lambda m, it: (
            (lambda af: (map_put(m, al_at(af, 0), af) if vecp(af) else m))(xav_a64_csp_air_fn(it))
            if (pairp(it) and al_equal(xav_a64_csp_head(it), "func") and (xav_list_len(it) >= 6))
            else m
        )),
        {},
        (items if (xav_list_len(items) >= 0) else None)
    )
    cands = al_map_fold((lambda m, k, af: (lambda d: (m if (d is None) else map_put(m, k, d)))(xav_a64_csp_nhr_fn_deps(af, nogc))), {}, fns)
    return [
        sym("csp-prep"),
        lmod,
        fns,
        xav_a64_csp_nhr_fix(cands),
        xav_a64_csp_legacy_p(rt_tbls),
        xav_a64_csp_labels(mir_fns, {}),
        nogc
    ]

# Like xav-a64-csp-prep, recording whether `form` uses a historical `-v1` root under `--legacy-dump`.
def xav_a64_csp_prep_form(form, lmod, mir_fns, rt_tbls: list[Any]) -> list[Any]:
    p = xav_a64_csp_prep(lmod, mir_fns, rt_tbls)
    return map_put(p, 4, (al_equal(nth(1, xav_mir_dump_root_of(form, "a64")), 1) if al_truthy(al_at(p, 4)) else None))

# `rt-tbls` for `--strict-binding`, kept for command-line compatibility: every binding inconsistency is fatal by default.
def xav_a64_csp_strict_tbls(rt_tbls: list[Any]) -> list[Any]:
    return rt_tbls

# AIR name -> entry label map of the entries `fents` (their `(imap (fn NAME) ...)` claims).
# local
def xav_a64_csp_labels(fents: Any, m: dict[Any, Any]) -> dict[Any, Any]:
    if (not pairp(fents)):
        return m
    else:
        fe = head(fents)
        sec = (
            xav_a64_csp_find_sec(tail(tail(nth(6, fe))), None)
            if (pairp(fe) and al_num_eq(xav_list_len(fe), 7) and pairp(nth(6, fe)))
            else None
        )
        im = (nth(3, sec) if (pairp(sec) and (xav_list_len(sec) >= 4)) else None)
        fnf = (nth(1, im) if (pairp(im) and pairp(tail(im))) else None)
        return xav_a64_csp_labels(tail(fents), (
            map_put(m, xav_a64_csp_atom(nth(1, fnf)), nth(0, fe))
            if (pairp(fnf) and
                al_equal(xav_a64_csp_head(fnf), "fn") and
                pairp(tail(fnf)) and
                stringp(nth(0, fe)))
            else m
        ))

# The raw AIR-L module behind a prepared module (or `x` itself), for shards that read the dump's own AIR-L.
def xav_a64_csp_raw_lmod(x) -> Any:
    if (vecp(x) and (al_len(x) > 1) and al_eq(al_at(x, 0), sym("csp-prep"))):
        return al_at(x, 1)
    else:
        return x

# `rt-tbls` marked to accept historical `-v1` dump roots (`--legacy-dump`).
def xav_a64_csp_legacy_tbls(rt_tbls: list[Any]) -> list[Any]:
    return append(rt_tbls, [sym("legacy-dump")])

# True when `rt-tbls` carries the `--legacy-dump` mark.
def xav_a64_csp_legacy_p(rt_tbls: list[Any]) -> bool:
    return xav_list_fold(
        (lambda acc, x: (acc if al_truthy(acc) else al_eq(x, sym("legacy-dump")))),
        None,
        rt_tbls
    )

# Raw `(attrs ...)` clause list of a raw block form (its 4th element when it is an attrs form), else nil.
# local
def xav_a64_csp_battrs(bf: Any) -> Any:
    b0 = xav_a64_csp_drop(bf, 3)
    if (pairp(b0) and pairp(head(b0)) and al_equal(xav_a64_csp_head(head(b0)), "attrs")):
        return tail(head(b0))
    else:
        return None

# Parsed model of a `(func NAME PARAMS -> RETS [attrs] blocks...)` form, or a diagnostic string:
# `(vec name blocks b2i val-ty fparams fattrs nblk succs fn-ok handler-p bvec fix-names)` with each block
# `(vec bid bname bparams insts term battrs insts-vec cold-p)` (instructions parsed `(dsts op args clauses)`).
def xav_a64_csp_air_fn(form) -> Any:
    name = xav_a64_csp_atom(nth(1, form))
    body0 = xav_a64_csp_drop(form, 5)
    has_a = (pairp(body0) and (pairp(head(body0)) and al_equal(xav_a64_csp_head(head(body0)), "attrs")))
    bforms = (tail(body0) if al_truthy(has_a) else body0)
    ok_p, fparams, err_p = (
    (True, None, None)
    if (nth(2, form) is None)
    else xav_air_parse_params_loop(nth(2, form), None)
)
    ok_b, blks, b2i, b2a, b2h, err_b = (
    xav_air_parse_blocks_loop(bforms, 0, None, {}, {}, {}, name)
    if al_truthy(ok_p)
    else (None, None, None, None, None, err_p)
)
    if (not al_truthy(ok_b)):
        return ("unparsable AIR-L function " + name + ": " + str(err_b))
    else:
        return xav_a64_csp_air_fn_mk(name, blks, bforms, b2i, fparams, (tail(head(body0)) if al_truthy(has_a) else None), xav_a64_csp_fix_names(form, {}))

# Set of the value names form `x` (a raw AIR-L function) declares fixnums: a parameter `(NAME val (... fix ...))` and the
# single destination of an instruction carrying `(facts ... fix ...)` (the facts the register allocator keeps a value
# out of the roots by: a fixnum is no heap pointer).
# local
def xav_a64_csp_fix_names(x, m: dict[Any, Any]) -> dict[Any, Any]:
    if (not pairp(x)):
        return m
    elif (al_num_eq(xav_list_len(x), 3) and
        (symbolp(nth(0, x)) or stringp(nth(0, x))) and
        al_equal(xav_a64_csp_atom(nth(1, x)), "val") and
        pairp(nth(2, x)) and
        al_truthy(xav_list_fold(
            (lambda a, f: (a if al_truthy(a) else al_equal(xav_a64_csp_atom(f), "fix"))),
            None,
            nth(2, x)
        ))):
        return map_put(m, xav_a64_csp_atom(nth(0, x)), True)
    elif (al_equal(xav_a64_csp_head(x), "=") and
        pairp(tail(x)) and
        pairp(nth(1, x)) and
        al_num_eq(xav_list_len(nth(1, x)), 2) and
        al_truthy(xav_list_fold(
            (lambda acc, c: (
                acc
                if al_truthy(acc)
                else (
                    (
                        xav_list_fold(
                            (lambda a, f: (a if al_truthy(a) else al_equal(xav_a64_csp_atom(f), "fix"))),
                            None,
                            tail(c)
                        )
                        if al_equal(xav_a64_csp_head(c), "facts")
                        else None
                    )
                    if pairp(c)
                    else None
                )
            )),
            None,
            xav_a64_csp_drop(x, 3)
        ))):
        return map_put(m, xav_a64_csp_atom(nth(0, nth(1, x))), True)
    else:
        return xav_list_fold((lambda acc, y: xav_a64_csp_fix_names(y, acc)), m, x)

# Assemble the model of xav-a64-csp-air-fn from its parsed blocks.
# local
def xav_a64_csp_air_fn_mk(name: str, blks: list[Any], bforms: list[Any], b2i: dict[Any, Any], fparams: list[Any], fattrs: Any, fixm: dict[Any, Any]) -> list[Any]:
    bl = xav_a64_csp_blk_models(blks, bforms, None)
    vt = xav_list_fold(
        (lambda m, b: xav_a64_csp_blk_types(b, m)),
        xav_list_fold((lambda m, p: map_put(m, head(p), tail(p))), {}, fparams),
        bl
    )
    hp = xav_list_fold(
        (lambda acc, b: (acc if al_truthy(acc) else xav_air_list_has_id_p(al_at(b, 5), "handler"))),
        None,
        bl
    )
    bad = xav_list_fold(
        (lambda acc, b: (
            acc
            if al_truthy(acc)
            else xav_list_fold(
                (lambda a, pi: (a if al_truthy(a) else member(nth(1, pi), ["h.catch.enter", "h.arena.enter", "h.arena.exit"]))),
                None,
                al_at(b, 3)
            )
        )),
        None,
        bl
    )
    ok = (
        al_bool((not al_truthy(hp))) and
        (
            al_bool((not al_truthy(bad))) and
            (
                al_bool((not al_truthy(xav_air_list_has_id_p(fattrs, "isr")))) and
                al_bool((not al_truthy(xav_air_list_has_id_p(fattrs, "acr-preempt"))))
            )
        )
    )
    return [
        name,
        bl,
        b2i,
        vt,
        fparams,
        fattrs,
        xav_list_len(bl),
        xav_a64_csp_succs(bl, b2i),
        ok,
        hp,
        vec(*bl),
        fixm
    ]

# Block models of the parsed blocks `blks` with their raw forms `bfs`, on `acc`.
# local
def xav_a64_csp_blk_models(blks: list[Any], bfs: list[Any], acc: list[Any]) -> list[Any]:
    if ((blks is None) or (not pairp(bfs))):
        return reverse(acc)
    else:
        b = head(blks)
        ba = xav_a64_csp_battrs(head(bfs))
        return xav_a64_csp_blk_models(tail(blks), tail(bfs), cons(
            [
                nth(0, b),
                nth(1, b),
                nth(2, b),
                nth(3, b),
                nth(4, b),
                ba,
                vec(*(nth(3, b))),
                xav_air_list_has_id_p(ba, "cold")
            ],
            acc
        ))

# `val-ty` extended with the types of block model `b`'s parameters and destinations.
# local
def xav_a64_csp_blk_types(b: list[Any], m: dict[Any, Any]) -> dict[Any, Any]:
    return xav_list_fold(
        (lambda acc, pi: xav_list_fold((lambda a, d: map_put(a, head(d), tail(d))), acc, nth(0, pi))),
        xav_list_fold((lambda acc, p: map_put(acc, head(p), tail(p))), m, al_at(b, 2)),
        al_at(b, 3)
    )

# Successor vector of the block models `bl`: per block the `(target-bid . args)` edges of its terminator and of the
# `(blk ...)` operands of its instructions.
# local
def xav_a64_csp_succs(bl: list[Any], b2i: dict[Any, Any]) -> list[Any]:
    return vec(*(xav_a64_csp_rev_fold((lambda acc, b: (
        lambda ok, tg, vs, er:
            (
                lambda edges:
                    cons(
                        reverse(
                            xav_list_fold(
                                (lambda a, e: (cons(cons(b2i.get(head(e)), tail(e)), a) if (head(e) in b2i) else a)),
                                None,
                                edges
                            )
                        ),
                        acc
                    )
            )(append(
                    (tg if al_truthy(ok) else None),
                    xav_list_fold(
                        (lambda a, pi: append(a, xav_air_collect_blk_opnds_loop(nth(2, pi), None))),
                        None,
                        al_at(b, 3)
                    )
                ))
    )(*(xav_air_term_info(al_at(b, 4))))), None, bl)))

# Value names an instruction or terminator `pi` reads (its operands, edge arguments included).
# local
def xav_a64_csp_uses(pi: list[Any], term_p: bool) -> list[Any]:
    if al_truthy(term_p):
        ok, tg, vs, er = xav_air_term_info(pi)
        if al_truthy(ok):
            return vs
        else:
            return xav_air_opnds_vars_loop(nth(2, pi), None)
    else:
        return xav_air_opnds_vars_loop(nth(2, pi), None)

# `fold` of `f` over `xs` consing onto a list, reversed at the end (linear in the length of `xs`).
# local
def xav_a64_csp_rev_fold(f: Any, acc: list[Any], xs: list[Any]) -> list[Any]:
    return reverse(xav_list_fold(f, acc, xs))

# Live-in sets (vector of maps) of the AIR blocks of `af`, each block's live parameters included: backward SSA
# liveness to a fixpoint (an edge argument is a use of the predecessor's terminator when its target parameter is live,
# block parameters are definitions of the successor). The sweeps keep the sets in a `bid -> set` map, so one sweep is
# linear in the function size.
# local
def xav_a64_csp_live_in(af: list[Any]) -> list[Any]:
    m = xav_a64_csp_live_iter(af, {}, 0)
    return vec(*(xav_a64_csp_map_list(m, al_wrap((al_at(af, 6) - 1)), {}, None)))

# Values of map `m` at keys 0 .. `i` in order (`dflt` for an absent key), onto `acc`.
# local
def xav_a64_csp_map_list(m: dict[Any, Any], i: int, dflt, acc: list[Any]) -> list[Any]:
    if (i < 0):
        return acc
    else:
        return xav_a64_csp_map_list(m, al_wrap((i - 1)), dflt, cons(al_map_get_or(m, i, dflt), acc))

# One backward sweep of xav-a64-csp-live-in, repeated until no set grows (bounded by the block count plus 2).
# local
def xav_a64_csp_live_iter(af: list[Any], li: dict[Any, Any], it: int) -> dict[Any, Any]:
    nl = xav_a64_csp_live_sweep(af, li, al_wrap((al_at(af, 6) - 1)))
    if ((it > al_wrap((al_at(af, 6) + 2))) or
        al_truthy(xav_a64_csp_live_same_p(nl, li, al_wrap((al_at(af, 6) - 1))))):
        return nl
    else:
        return xav_a64_csp_live_iter(af, nl, al_wrap((it + 1)))

# True when the live-in maps `a` and `b` hold sets of equal sizes for blocks `i` down to 0 (sets only grow).
# local
def xav_a64_csp_live_same_p(a: dict[Any, Any], b: dict[Any, Any], i: int) -> bool:
    if (i < 0):
        return True
    elif (not al_num_eq(al_len(al_map_get_or(a, i, {})), al_len(al_map_get_or(b, i, {})))):
        return None
    else:
        return xav_a64_csp_live_same_p(a, b, al_wrap((i - 1)))

# Backward sweep over blocks `i` down to 0 updating their live-in sets.
# local
def xav_a64_csp_live_sweep(af: list[Any], li: dict[Any, Any], i: int) -> dict[Any, Any]:
    if (i < 0):
        return li
    else:
        return xav_a64_csp_live_sweep(af, map_put(li, i, xav_a64_csp_live_entry(af, li, i)), al_wrap((i - 1)))

# Values live at the entry of block `bid`, its live parameters included.
# local
def xav_a64_csp_live_entry(af: list[Any], li, bid: int) -> dict[Any, Any]:
    iv = al_at(al_at(al_at(af, 10), bid), 6)
    return xav_a64_csp_live_back(iv, al_wrap((al_len(iv) - 1)), -1, xav_a64_csp_live_term(af, li, bid))

# Values live just before the terminator of block `bid`: its live-out set and the terminator's reads.
# local
def xav_a64_csp_live_term(af: list[Any], li, bid: int) -> dict[Any, Any]:
    return xav_list_fold(
        (lambda m, u: map_put(m, u, True)),
        xav_a64_csp_live_out(af, li, bid),
        xav_a64_csp_term_uses(af, li, al_at(al_at(al_at(af, 10), bid), 4))
    )

# Value names terminator `term` reads under the live-in sets `li`: its operands outside its edges and every edge
# argument whose target parameter is live (an argument of a dead parameter is no use, the register allocator drops it).
# local
def xav_a64_csp_term_uses(af: list[Any], li, term: list[Any]) -> list[Any]:
    ok, tg, vs, er = xav_air_term_info(term)
    if (not al_truthy(ok)):
        return xav_air_opnds_vars_loop(nth(2, term), None)
    else:
        return xav_list_fold(
            (lambda acc, e: (
                lambda sb:
                    (
                        lambda ps:
                            (
                                lambda lv:
                                    xav_a64_csp_edge_uses(tail(e), ps, lv, al_bool((sb < 0)), acc)
                            )((xav_a64_csp_li_at(li, sb) if (sb >= 0) else {}))
                    )((al_at(al_at(al_at(af, 10), sb), 2) if (sb >= 0) else None))
            )(al_map_get_or(al_at(af, 2), head(e), -1))),
            xav_list_fold(
                (lambda acc, e: xav_a64_csp_msub(acc, xav_air_opnds_vars_loop(tail(e), None))),
                vs,
                tg
            ),
            tg
        )

# `acc` with the variables of the edge arguments `as` whose parameter of `ps` is live in `lv` (all when `all-p`).
# local
def xav_a64_csp_edge_uses(as_, ps: list[Any], lv: dict[Any, Any], all_p: bool, acc: list[Any]) -> list[Any]:
    if (not pairp(as_)):
        return acc
    else:
        return xav_a64_csp_edge_uses(tail(as_), (tail(ps) if pairp(ps) else None), lv, all_p, (
            append(xav_air_opnd_vars(head(as_), None), acc)
            if (al_truthy(all_p) or (not pairp(ps)) or (head(head(ps)) in lv))
            else acc
        ))

# `xs` without one occurrence of each element of `ys`.
# local
def xav_a64_csp_msub(xs: list[Any], ys: list[Any]) -> list[Any]:
    if (ys is None):
        return xs
    else:
        return xav_a64_csp_msub(xav_a64_csp_del1(xs, head(ys)), tail(ys))

# `xs` without its first occurrence of `y`.
# local
def xav_a64_csp_del1(xs: list[Any], y) -> list[Any]:
    if (xs is None):
        return None
    elif al_equal(head(xs), y):
        return tail(xs)
    else:
        return cons(head(xs), xav_a64_csp_del1(tail(xs), y))

# Live-in set of block `i` from the live-in sets `li` (the final vector, or the sweep's map).
# local
def xav_a64_csp_li_at(li, i: int) -> dict[Any, Any]:
    if vecp(li):
        return al_at(li, i)
    else:
        return al_map_get_or(li, i, {})

# Live-out set of block `bid`: the union of its successors' live-in sets without their parameters.
# local
def xav_a64_csp_live_out(af: list[Any], li, bid: int) -> dict[Any, Any]:
    return xav_list_fold(
        (lambda m, e: (
            lambda ps:
                al_map_fold((lambda a, k, v: (a if al_truthy(xav_a64_csp_alist(k, ps)) else map_put(a, k, True))), m, xav_a64_csp_li_at(li, head(e)))
        )(al_at(al_at(al_at(af, 10), head(e)), 2))),
        {},
        al_at(al_at(af, 7), bid)
    )

# Values live just after instruction `idx` of block `bid` (-1: the block entry, block parameters removed).
# local
def xav_a64_csp_live_before(af: list[Any], li, bid: int, idx: int) -> dict[Any, Any]:
    b = al_at(al_at(af, 10), bid)
    iv = al_at(b, 6)
    l0 = xav_a64_csp_live_term(af, li, bid)
    l1 = xav_a64_csp_live_back(iv, al_wrap((al_len(iv) - 1)), idx, l0)
    if (idx < 0):
        return xav_list_fold((lambda m, p: map_del(m, head(p))), l1, al_at(b, 2))
    else:
        return l1

# Backward liveness over instructions iv[k] down to (excluding) `stop`.
# local
def xav_a64_csp_live_back(iv: list[Any], k: int, stop: int, live: dict[Any, Any]) -> dict[Any, Any]:
    if (k <= stop):
        return live
    else:
        pi = al_at(iv, k)
        l1 = xav_list_fold((lambda m, d: map_del(m, head(d))), live, nth(0, pi))
        return xav_a64_csp_live_back(iv, al_wrap((k - 1)), stop, xav_list_fold((lambda m, u: map_put(m, u, True)), l1, xav_a64_csp_uses(pi, None)))

# `L(c)`: names of the values live across instruction `idx` of block `bid` (live after it, its own results removed).
def xav_a64_csp_live_across(af: list[Any], li: list[Any], bid: int, idx: int) -> list[Any]:
    if ((bid < 0) or (idx < 0) or (idx >= al_len(al_at(al_at(al_at(af, 10), bid), 6)))):
        return None
    else:
        return xav_a64_csp_live_across_ins(af, li, bid, idx)

# xav-a64-csp-live-across of an instruction (not a terminator) position.
# local
def xav_a64_csp_live_across_ins(af: list[Any], li: list[Any], bid: int, idx: int) -> list[Any]:
    b = al_at(al_at(af, 10), bid)
    pi = al_at(al_at(b, 6), idx)
    l = xav_list_fold(
        (lambda m, d: map_del(m, head(d))),
        xav_a64_csp_live_before(af, li, bid, idx),
        nth(0, pi)
    )
    return map_keys(l)

# Parsed AIR instruction `idx` of block `bid` (the terminator when `idx` is the instruction count), or nil.
# local
def xav_a64_csp_air_ins(af: list[Any], bid: int, idx: int) -> Any:
    if ((bid < 0) or (bid >= al_at(af, 6))):
        return None
    else:
        b = al_at(al_at(af, 10), bid)
        if (idx < 0):
            return None
        elif (idx < al_len(al_at(b, 6))):
            return al_at(al_at(b, 6), idx)
        elif al_num_eq(idx, al_len(al_at(b, 6))):
            return al_at(b, 4)
        else:
            return None

# True for the AIR call opcodes with a machine call per lowering path.
# local
def xav_a64_csp_call_op_p(op: Any) -> bool:
    return member(op, ["call", "call.u", "call.rt", "call.clo", "call.ext", "call.ext.raw"])

# Recomputed safepoint bit of AIR call `pi` (the verifier's copy of the MIR rules): `call.ext*` none; `call.rt` none
# for a nogc routine or a pure `(nogc ...)` attribute without `safepoint`; `call` / `call.u` none for a no-heap-regs
# callee without `safepoint`; every other call one.
def xav_a64_csp_air_sp(prep: list[Any], pi: list[Any]) -> int:
    op = nth(1, pi)
    c = xav_a64_csp_callee(nth(2, pi))
    sp_attr = xav_air_clauses_has_attr_p(nth(3, pi), "safepoint")
    if al_truthy(member(op, ["call.ext", "call.ext.raw"])):
        return 0
    elif al_equal(op, "call.rt"):
        if ((not al_truthy(sp_attr)) and
            ((c in al_at(prep, 6)) or al_truthy(xav_a64_csp_pure_nogc_p(nth(3, pi))))):
            return 0
        else:
            return 1
    elif al_truthy(member(op, ["call", "call.u"])):
        if ((not al_truthy(sp_attr)) and (c in al_at(prep, 3))):
            return 0
        else:
            return 1
    else:
        return 1

# True when the instruction clauses `cls` carry a non-empty `(attr nogc ...)` whose effect masks clear alloc, move
# and hp (bits 4, 8 and 16, as xa-air-v-attr-eff-mask reads them).
# local
def xav_a64_csp_pure_nogc_p(cls: Any) -> bool:
    ng = xav_list_fold(
        (lambda acc, c: (
            tail(tail(c))
            if ((acc is None) and
                pairp(c) and
                al_equal(xav_a64_csp_head(c), "attr") and
                pairp(tail(c)) and
                al_equal(xav_a64_csp_atom(nth(1, c)), "nogc") and
                pairp(tail(tail(c))))
            else acc
        )),
        None,
        (cls if pairp(cls) else None)
    )
    return (
        pairp(ng) and
        (
            al_bool((not (head(ng) is None))) and
            al_bool(al_num_eq((xav_a64_csp_eff_mask(cls, 0) & 28), 0))
        )
    )

# Union of the numeric effect masks of an attribute list: `(eff N)` / `(effects N)` and `(attr eff N)` clauses.
# local
def xav_a64_csp_eff_mask(xs: Any, acc: int) -> int:
    if (not pairp(xs)):
        return acc
    elif al_truthy((
        lambda c:
            (
                (
                    (fixnump(nth(1, c)) if pairp(tail(c)) else None)
                    if al_truthy(member(xav_a64_csp_head(c), ["eff", "effects"]))
                    else None
                )
                if pairp(c)
                else None
            )
    )(head(xs))):
        return xav_a64_csp_eff_mask(tail(xs), (acc | nth(1, head(xs))))
    elif al_truthy((
        lambda c:
            (
                (
                    (
                        (
                            fixnump(nth(2, c))
                            if al_truthy(member(xav_a64_csp_atom(nth(1, c)), ["eff", "effects"]))
                            else None
                        )
                        if al_num_eq(xav_list_len(c), 3)
                        else None
                    )
                    if al_equal(xav_a64_csp_head(c), "attr")
                    else None
                )
                if pairp(c)
                else None
            )
    )(head(xs))):
        return xav_a64_csp_eff_mask(tail(xs), (acc | nth(2, head(xs))))
    else:
        return xav_a64_csp_eff_mask(tail(xs), acc)

# True when AIR instruction `(bid, idx)` of `af` is an eligible A1 cold safepoint call: `call`, `call.u` or `call.rt`
# with a recomputed safepoint, in a cold block of a function without handler, catch or arena region (or `isr` /
# `acr-preempt` attribute).
def xav_a64_csp_eligible_p(prep: list[Any], af: list[Any], bid: int, idx: int) -> bool:
    pi = xav_a64_csp_air_ins(af, bid, idx)
    return (
        (
            (
                (
                    (
                        al_bool(al_num_eq(xav_a64_csp_air_sp(prep, pi), 1))
                        if al_truthy(al_at(al_at(al_at(af, 10), bid), 7))
                        else None
                    )
                    if al_truthy(member(nth(1, pi), ["call", "call.u", "call.rt"]))
                    else None
                )
                if (idx < al_len(al_at(al_at(al_at(af, 10), bid), 6)))
                else None
            )
            if pairp(pi)
            else None
        )
        if al_truthy(al_at(af, 8))
        else None
    )

# True for a frame address token `(f . OFF)` or `fpu`.
# local
def xav_a64_csp_frame_tok_p(x) -> bool:
    return (al_eq(x, sym("fpu")) or (pairp(x) and al_eq(head(x), sym("f"))))

# Join of two tokens: equal tokens stay, two value tokens keep the names they share (weak unless both are strong), `clob` and
# `undef` dominate, mixing a frame address with anything else gives `fpu` (a store through it fails closed), two
# different words no path makes a heap pointer (xav-a64-csp-fxk-p) join to `fxk`, two other GC-safe words
# (xav-a64-csp-gc-safe-p over the GC-safe value names `gcs`) join to `gcok` (a word the
# collector may scan, of no known value), any other mix `unk`.
# local
def xav_a64_csp_tjoin(a, b, gcs: dict[Any, Any]) -> Any:
    if al_equal(a, b):
        return a
    elif (pairp(xav_a64_csp_tnames(a)) and
        pairp(xav_a64_csp_tnames(b)) and
        pairp(xav_a64_csp_tinter(xav_a64_csp_tnames(a), xav_a64_csp_tnames(b)))):
        return xav_a64_csp_tmk((sym("f0") if (al_eq(head(a), sym("f0")) and al_eq(head(b), sym("f0"))) else (sym("v") if (al_eq(head(a), sym("v")) and al_eq(head(b), sym("v"))) else sym("w"))), xav_a64_csp_tinter(xav_a64_csp_tnames(a), xav_a64_csp_tnames(b)))
    elif (al_eq(a, sym("clob")) or al_eq(b, sym("clob"))):
        return sym("clob")
    elif (al_eq(a, sym("stale")) or al_eq(b, sym("stale"))):
        return sym("stale")
    elif (al_eq(a, sym("undef")) or al_eq(b, sym("undef"))):
        return sym("undef")
    elif (al_truthy(xav_a64_csp_frame_tok_p(a)) or al_truthy(xav_a64_csp_frame_tok_p(b))):
        return sym("fpu")
    elif (al_truthy(xav_a64_csp_tc_tok_p(a)) or al_truthy(xav_a64_csp_tc_tok_p(b))):
        return sym("tcu")
    elif (al_truthy(xav_a64_csp_tag0_p(a, gcs)) and al_truthy(xav_a64_csp_tag0_p(b, gcs))):
        return sym("tag0")
    elif (al_truthy(xav_a64_csp_fxk_p(a, gcs)) and al_truthy(xav_a64_csp_fxk_p(b, gcs))):
        return sym("fxk")
    elif (al_truthy(xav_a64_csp_gc_safe_p(a, gcs)) and al_truthy(xav_a64_csp_gc_safe_p(b, gcs))):
        return sym("gcok")
    elif ((al_truthy(xav_a64_csp_gc_safe_p(a, gcs)) or
            al_eq(a, sym("eroot")) or
            (pairp(a) and al_eq(head(a), sym("e")) and (tail(a) >= 19) and (tail(a) <= 22))) and
        (al_truthy(xav_a64_csp_gc_safe_p(b, gcs)) or
            al_eq(b, sym("eroot")) or
            (pairp(b) and al_eq(head(b), sym("e")) and (tail(b) >= 19) and (tail(b) <= 22)))):
        return sym("eroot")
    elif (al_truthy(xav_a64_csp_dp_join_p(a, gcs)) or al_truthy(xav_a64_csp_dp_join_p(b, gcs))):
        return sym("dp")
    else:
        return sym("unk")

# True for a word no path makes a heap pointer: nil, t, a fixnum constant, a `b1` value or tag-0 fixnum (`gcs` maps
# their names to `b1`/`tag0`, xav-a64-csp-gc-names), `tag0`, or `fxk` (a join of such words).
# local
def xav_a64_csp_fxk_p(x, gcs: dict[Any, Any]) -> bool:
    if (al_eq(x, sym("fxk")) or al_eq(x, sym("tag0"))):
        return True
    elif (not pairp(x)):
        return None
    elif al_eq(head(x), sym("f0")):
        return True
    elif al_eq(head(x), sym("csel")):
        return (xav_a64_csp_fxk_p(nth(2, x), gcs) if al_truthy(xav_a64_csp_fxk_p(nth(1, x), gcs)) else None)
    elif al_eq(head(x), sym("k")):
        return (
            al_bool(al_num_eq(tail(x), 7)) or
            (al_bool(al_num_eq(tail(x), 15)) or al_bool(al_num_eq((tail(x) & 7), 0)))
        )
    elif al_truthy(member(head(x), [sym("v"), sym("w")])):
        return (
            xav_list_fold(
                (lambda acc, nm: (
                    al_bool((not (member(al_map_get_or(gcs, nm, None), [sym("b1"), sym("tag0")]) is None)))
                    if al_truthy(acc)
                    else None
                )),
                True,
                xav_a64_csp_tnames(x)
            )
            if pairp(xav_a64_csp_tnames(x))
            else None
        )
    else:
        return None

# True for a token a GC slot may hold: nil or a fixnum constant, `gcok`, `fxk`, `tag0`, or a value whose name is in `gcs`
# (`val`, `b1`, and `tag0` values by identity class, xav-a64-csp-gc-names).
# local
def xav_a64_csp_gc_safe_p(x, gcs: dict[Any, Any]) -> bool:
    if (al_eq(x, sym("gcok")) or al_eq(x, sym("fxk")) or al_eq(x, sym("tag0"))):
        return True
    elif (not pairp(x)):
        return None
    elif al_eq(head(x), sym("f0")):
        return True
    elif al_eq(head(x), sym("csel")):
        return (
            xav_a64_csp_gc_safe_p(nth(2, x), gcs)
            if al_truthy(xav_a64_csp_gc_safe_p(nth(1, x), gcs))
            else None
        )
    elif al_eq(head(x), sym("k")):
        return (
            al_bool(al_num_eq(tail(x), 7)) or
            (al_bool(al_num_eq(tail(x), 15)) or al_bool(al_num_eq((tail(x) & 7), 0)))
        )
    elif al_truthy(member(head(x), [sym("v"), sym("w")])):
        return xav_list_fold(
            (lambda acc, nm: (acc if al_truthy(acc) else al_bool((nm in gcs)))),
            None,
            xav_a64_csp_tnames(x)
        )
    else:
        return None

# Value names of a value token: `(v . NAME)` / `(w . NAME)` / `(f0 . NAME)` (strong / weak / tag-000), or
# `(kind . (NAME ...))` for the several SSA values whose bits one word holds; nil for any other token.
# local
def xav_a64_csp_tnames(x) -> list[Any]:
    if (not (pairp(x) and
        (al_eq(head(x), sym("v")) or al_eq(head(x), sym("w")) or al_eq(head(x), sym("f0"))))):
        return None
    elif stringp(tail(x)):
        return [tail(x)]
    else:
        return tail(x)

# Value token of kind `kind` over the names `ns` (deduplicated and sorted, so equal sets are equal tokens), `unk` when
# empty.
# local
def xav_a64_csp_tmk(kind, ns: list[Any]) -> Any:
    ss = xav_list_fold((lambda acc, nm: xav_a64_csp_sins(acc, nm)), None, ns)
    if (ss is None):
        return sym("unk")
    elif (tail(ss) is None):
        return cons(kind, head(ss))
    else:
        return cons(kind, ss)

# Sorted string list `xs` with `nm` inserted once.
# local
def xav_a64_csp_sins(xs: list[Any], nm) -> list[Any]:
    if (xs is None):
        return [nm]
    elif al_equal(head(xs), nm):
        return xs
    elif al_truthy(xav_a64_csp_str_lt(nm, head(xs), 0)):
        return cons(nm, xs)
    else:
        return cons(head(xs), xav_a64_csp_sins(tail(xs), nm))

# True when string `a` sorts before `b` (bytewise from `i`, a prefix first).
# local
def xav_a64_csp_str_lt(a: str, b: str, i: int) -> bool:
    if (i >= al_len(b)):
        return None
    elif (i >= al_len(a)):
        return True
    elif (al_at(a, i) < al_at(b, i)):
        return True
    elif (al_at(a, i) > al_at(b, i)):
        return None
    else:
        return xav_a64_csp_str_lt(a, b, al_wrap((i + 1)))

# Names of `a` also in `b`.
# local
def xav_a64_csp_tinter(a: list[Any], b: list[Any]) -> list[Any]:
    return xav_list_fold((lambda acc, nm: (cons(nm, acc) if al_truthy(member(nm, b)) else acc)), None, a)

# True when value token `x` names `nm`.
# local
def xav_a64_csp_tok_has_p(x, nm) -> bool:
    return al_bool((not (member(nm, xav_a64_csp_tnames(x)) is None)))

# Entry state of a function: registers hold their entry values, x28 the TC base, x29 the frame base, frame unwritten.
# local
def xav_a64_csp_st_entry() -> list[Any]:
    return xav_a64_csp_st_fill(0, [{}, sym("undef")], (lambda r: (cons(sym("f"), 0) if al_num_eq(r, 29) else (cons(sym("tc"), 0) if al_num_eq(r, 28) else (sym("unk") if al_num_eq(r, 31) else cons(sym("e"), r))))))

# State of a block reached only by the unwinder or an address (no CFG predecessor): every token unknown.
# local
def xav_a64_csp_st_unknown() -> list[Any]:
    return xav_a64_csp_st_fill(0, [{}, sym("unk")], (lambda r: (cons(sym("f"), 0) if al_num_eq(r, 29) else (cons(sym("tc"), 0) if al_num_eq(r, 28) else sym("unk")))))

# 66-slot state with register `r < 64` set by `f` and the two frame slots `tail`, built from index `r`.
# local
def xav_a64_csp_st_fill(r: int, tail_2: list[Any], f: Callable[[int], Any]) -> list[Any]:
    return vec(*(append(xav_a64_csp_st_regs(63, f, None), tail_2)))

# Register tokens `f(0) .. f(r)` as a list.
# local
def xav_a64_csp_st_regs(r: int, f: Callable[[int], Any], acc: list[Any]) -> list[Any]:
    if (r < 0):
        return acc
    else:
        return xav_a64_csp_st_regs(al_wrap((r - 1)), f, cons(f(r), acc))

# Join of two states (slot by slot; frame words absent on one side read as its absent-word token).
# local
def xav_a64_csp_st_join(a: list[Any], b: list[Any], gcs: dict[Any, Any]) -> list[Any]:
    da = al_at(a, 65)
    db = al_at(b, 65)
    fa = al_at(a, 64)
    fb = al_at(b, 64)
    tda = al_map_get_or(fa, 1000000, sym("unk"))
    tdb = al_map_get_or(fb, 1000000, sym("unk"))
    fm = (fa if (al_eq(fa, fb) and al_equal(da, db)) else al_map_fold((lambda m, k, t1: (
        m
        if (k in fb)
        else (
            lambda j1:
                (m if al_equal(j1, t1) else map_put(m, k, j1))
        )(xav_a64_csp_tjoin(t1, (tdb if (k >= 1000000) else db), gcs))
    )), al_map_fold((lambda m, k, t2: (
        lambda t1:
            (
                lambda j1:
                    (m if ((k in fa) and al_equal(j1, t1)) else map_put(m, k, j1))
            )(xav_a64_csp_tjoin(t1, t2, gcs))
    )(al_map_get_or(fa, k, (tda if (k >= 1000000) else da)))), fa, fb), fa))
    return map_put(map_put(xav_a64_csp_reg_join(a, b, 0, a, gcs), 64, fm), 65, xav_a64_csp_tjoin(da, db, gcs))

# `acc` with registers [r, 64) joined from `a` and `b`.
# local
def xav_a64_csp_reg_join(a: list[Any], b: list[Any], r: int, acc: list[Any], gcs: dict[Any, Any]) -> list[Any]:
    if (r >= 64):
        return acc
    elif al_equal(al_at(a, r), al_at(b, r)):
        return xav_a64_csp_reg_join(a, b, al_wrap((r + 1)), acc, gcs)
    else:
        return xav_a64_csp_reg_join(a, b, al_wrap((r + 1)), map_put(acc, r, xav_a64_csp_tjoin(al_at(a, r), al_at(b, r), gcs)), gcs)

# True when states `a` and `b` are equal.
# local
def xav_a64_csp_st_eq_p(a: list[Any], b: list[Any]) -> bool:
    return (
        (
            (
                al_map_fold((lambda ok, k, t1: (al_equal(t1, al_map_get_or(al_at(b, 64), k, sym("none"))) if al_truthy(ok) else None)), True, al_at(a, 64))
                if al_num_eq(al_len(al_at(a, 64)), al_len(al_at(b, 64)))
                else None
            )
            if al_equal(al_at(a, 65), al_at(b, 65))
            else None
        )
        if al_truthy(xav_a64_csp_reg_eq_p(a, b, 0))
        else None
    )

# True when the register slots [r, 64) of `a` and `b` are equal.
# local
def xav_a64_csp_reg_eq_p(a: list[Any], b: list[Any], r: int) -> bool:
    if (r >= 64):
        return True
    elif (not al_equal(al_at(a, r), al_at(b, r))):
        return None
    else:
        return xav_a64_csp_reg_eq_p(a, b, al_wrap((r + 1)))

# State `st` renamed by the alist `pairs`, all at once. A `(from . to)` entry of value tokens adds the name of `to` to
# every word holding `from`'s name (the edge argument keeps its own: it may still be live); a token entry (`(e . r)`,
# the entry registers) replaces the token. A `(slot from . to)` entry names only register `slot`, when it holds
# `from`'s name or, for `from` = `(c . gc-names)` (a constant `val` argument, which the allocator may take from any
# register known to hold it), any GC-safe word, or, for `(sel . 0)`, a fresh word (the branchless select of two edges);
# else, the parameter not in its register, it acts like a plain entry. Every parameter name is first dropped from
# every word (it is redefined on this edge).
# local
def xav_a64_csp_rename(st: list[Any], pairs: list[Any], gcs: dict[Any, Any]) -> list[Any]:
    if (pairs is None):
        return st
    else:
        tn = (lambda pr: (tail(tail(tail(pr))) if al_truthy(fixnump(head(pr))) else tail(tail(pr))))
        hits = xav_list_fold(
            (lambda m, pr: (
                lambda x, fr:
                    (m if (not al_truthy(fixnump(head(pr)))) else (map_put(m, head(pr), tn(pr)) if (pairp(xav_a64_csp_tnames(fr)) and
                        al_truthy(xav_a64_csp_tok_has_p(x, head(xav_a64_csp_tnames(fr))))) else (map_put(m, head(pr), tn(pr)) if (pairp(fr) and al_eq(head(fr), sym("c")) and al_truthy(xav_a64_csp_gc_safe_p(x, tail(fr)))) else (map_put(m, head(pr), tn(pr)) if (pairp(fr) and
                        al_eq(head(fr), sym("sel")) and
                        al_truthy(xav_a64_csp_sel_match_p(x, tail(fr), gcs))) else m))))
            )((None if (not al_truthy(fixnump(head(pr)))) else (al_at(st, head(pr)) if (head(pr) >= 0) else al_map_get_or(al_at(st, 64), head(pr), al_at(st, 65)))), (head(tail(pr)) if al_truthy(fixnump(head(pr))) else None))),
            {},
            pairs
        )
        ph = al_map_fold((lambda m, k, x: map_put(m, x, True)), {}, hits)
        ent = xav_list_fold(
            (lambda acc, pr: (
                lambda fr:
                    (
                        lambda to:
                            (
                                lambda fn:
                                    ([al_at(acc, 0), map_put(al_at(acc, 1), fr, to), al_at(acc, 2)] if ((not al_truthy(fixnump(head(pr)))) and
                                        pairp(fr) and
                                        al_truthy(member(head(fr), [sym("e"), sym("k")]))) else ([
                                        al_at(acc, 0),
                                        al_at(acc, 1),
                                        (map_put(al_at(acc, 2), tail(to), True) if pairp(to) else al_at(acc, 2))
                                    ] if (fn is None) else ([al_at(acc, 0), al_at(acc, 1), map_put(al_at(acc, 2), tail(to), True)] if (al_truthy(fixnump(head(pr))) and (tail(to) in ph)) else [
                                        map_put(al_at(acc, 0), head(fn), xav_a64_csp_sins(al_map_get_or(al_at(acc, 0), head(fn), None), tail(to))),
                                        al_at(acc, 1),
                                        map_put(al_at(acc, 2), tail(to), True)
                                    ])))
                            )(xav_a64_csp_tnames(fr))
                    )((tail(tail(pr)) if al_truthy(fixnump(head(pr))) else tail(pr)))
            )((head(tail(pr)) if al_truthy(fixnump(head(pr))) else head(pr)))),
            [{}, {}, {}],
            pairs
        )
        rn = (lambda x: xav_a64_csp_ren_tok(x, al_at(ent, 0), al_at(ent, 1), al_at(ent, 2), gcs))
        s1 = map_put(xav_a64_csp_st_map_regs(st, 0, rn), 64, al_map_fold((lambda m, k, t1: map_put(m, k, rn(t1))), {}, al_at(st, 64)))
        return al_map_fold((lambda s2, k, nm: (
            map_put(s2, k, xav_a64_csp_tok_add(al_at(s2, k), nm))
            if (k >= 0)
            else map_put(s2, 64, map_put(al_at(s2, 64), k, xav_a64_csp_tok_add(al_map_get_or(al_at(s2, 64), k, sym("unk")), nm)))
        )), s1, hits)

# Token `x` renamed (xav-a64-csp-rename): a replaced entry token, or a value token without the redefined names `tos`
# and with every name `gm` maps one of its names to (preserving `fxk`/`gcok` if the last name of a GC-safe word is
# dropped); any other token unchanged.
# local
def xav_a64_csp_ren_tok(x, gm: dict[Any, Any], tm: dict[Any, Any], tos: dict[Any, Any], gcs: dict[Any, Any]) -> Any:
    ns = xav_a64_csp_tnames(x)
    if (pairp(x) and (x in tm)):
        return tm.get(x)
    elif (ns is None):
        return x
    else:
        r = xav_a64_csp_tmk(head(x), xav_list_fold(
            (lambda acc, nm: append(al_map_get_or(gm, nm, None), (acc if (nm in tos) else cons(nm, acc)))),
            None,
            ns
        ))
        if (not al_eq(r, sym("unk"))):
            return r
        elif al_truthy(xav_a64_csp_gc_safe_p(x, gcs)):
            return sym("gcok")
        else:
            return sym("unk")

# Token `x` with the name `nm` added (a weak token of `nm` when `x` names no value).
# local
def xav_a64_csp_tok_add(x, nm) -> Any:
    if pairp(xav_a64_csp_tnames(x)):
        return xav_a64_csp_tmk(head(x), cons(nm, xav_a64_csp_tnames(x)))
    else:
        return cons(sym("w"), nm)

# True when tokens `a` and `b` share a value name.
# local
def xav_a64_csp_same_val_p(a, b) -> bool:
    return pairp(xav_a64_csp_tinter(xav_a64_csp_tnames(a), xav_a64_csp_tnames(b)))

# `st` with every register token [r, 64) mapped through `f`, skipping vector copy when unchanged.
# local
def xav_a64_csp_st_map_regs(st: list[Any], r: int, f: Callable[[Any], Any]) -> list[Any]:
    if (r >= 64):
        return st
    else:
        v = al_at(st, r)
        nv = f(v)
        return xav_a64_csp_st_map_regs((st if al_eq(nv, v) else map_put(st, r, nv)), al_wrap((r + 1)), f)

# Token of GPR operand `r` (`sp-p`: register 31 is sp, else the zero register).
# local
def xav_a64_csp_gtok(st: list[Any], r: Any, sp_p: bool) -> Any:
    if (not al_truthy(fixnump(r))):
        return sym("unk")
    elif al_num_eq(r, 31):
        if al_truthy(sp_p):
            return al_at(st, 31)
        else:
            return cons(sym("k"), 0)
    elif (r < 0):
        return sym("unk")
    else:
        return al_at(st, r)

# `st` with GPR `r` set to `x` (writes to register 31 as the zero register are dropped).
# local
def xav_a64_csp_gset(st: list[Any], r: Any, x: Any) -> list[Any]:
    if (al_truthy(fixnump(r)) and (r >= 0) and (r < 31)):
        return map_put(st, r, x)
    else:
        return st

# Token of `a + k` for a token `a`: frame addresses and constants offset exactly, `fpu` stays, tag-000 words plus a
# multiple of 8 stay `tag0`, others become fresh.
# local
def xav_a64_csp_tadd(a, k: int, fresh: Any) -> Any:
    if (pairp(a) and al_eq(head(a), sym("f"))):
        return cons(sym("f"), al_wrap((tail(a) + k)))
    elif al_eq(a, sym("fpu")):
        return sym("fpu")
    elif (pairp(a) and al_eq(head(a), sym("tc"))):
        return cons(sym("tc"), al_wrap((tail(a) + k)))
    elif al_eq(a, sym("tcu")):
        return sym("tcu")
    elif (pairp(a) and al_eq(head(a), sym("k"))):
        return cons(sym("k"), al_wrap((tail(a) + k)))
    elif (al_eq(a, sym("tag0")) and al_num_eq((k & 7), 0)):
        return sym("tag0")
    else:
        return fresh

# Token of a register add / subtract of tokens `a` and `b`: frame/TC address plus constant exact, any other mix with a
# frame/TC address `fpu`/`tcu`, two constants folded, two tag-000 words stay `tag0`, anything else fresh.
# local
def xav_a64_csp_tadd_r(a, b, sub_p: bool, fresh: Any, gcs: dict[Any, Any]) -> Any:
    kc = (lambda x: (pairp(x) and al_eq(head(x), sym("k"))))
    if (al_truthy(kc(b)) and (not al_truthy(kc(a)))):
        return xav_a64_csp_tadd(a, (al_wrap((0 - tail(b))) if al_truthy(sub_p) else tail(b)), (sym("fpu") if al_truthy(xav_a64_csp_frame_tok_p(a)) else (sym("tcu") if al_truthy(xav_a64_csp_tc_tok_p(a)) else fresh)))
    elif (al_truthy(kc(a)) and
        (not al_truthy(sub_p)) and
        (al_truthy(xav_a64_csp_frame_tok_p(b)) or al_truthy(xav_a64_csp_tc_tok_p(b)))):
        return xav_a64_csp_tadd(b, tail(a), (sym("fpu") if al_truthy(xav_a64_csp_frame_tok_p(b)) else sym("tcu")))
    elif (al_truthy(kc(a)) and al_truthy(kc(b))):
        return cons(sym("k"), (al_wrap((tail(a) - tail(b))) if al_truthy(sub_p) else al_wrap((tail(a) + tail(b)))))
    elif (al_truthy(xav_a64_csp_frame_tok_p(a)) or al_truthy(xav_a64_csp_frame_tok_p(b))):
        return sym("fpu")
    elif (al_truthy(xav_a64_csp_tc_tok_p(a)) or al_truthy(xav_a64_csp_tc_tok_p(b))):
        return sym("tcu")
    elif (al_truthy(xav_a64_csp_tag0_p(a, gcs)) and al_truthy(xav_a64_csp_tag0_p(b, gcs))):
        return sym("tag0")
    else:
        return fresh

# State after a fresh write of every GPR of mask `wm` and FP register of mask `fm` by instruction `j`, fresh tokens
# becoming `fpu`/`tcu` when a source operand (`src` GPR mask) is a frame/TC address or `(dp . j)` when `dp-p` holds.
# local
def xav_a64_csp_write_fresh(st: list[Any], wm: int, fm: int, j: int, src: int, dp_p: bool) -> list[Any]:
    x = (sym("fpu") if al_truthy(xav_a64_csp_mask_frame_p(st, src, 0)) else (sym("tcu") if al_truthy(xav_a64_csp_mask_tc_p(st, src, 0)) else (cons(sym("dp"), j) if al_truthy(dp_p) else cons(sym("i"), j))))
    return xav_a64_csp_fresh_loop(xav_a64_csp_fresh_loop(st, wm, 0, 31, 0, x), fm, 0, 32, 32, (cons(sym("dp"), j) if al_truthy(dp_p) else cons(sym("i"), j)))

# True when a GPR of mask `m` (from `r`) holds a frame address token.
# local
def xav_a64_csp_mask_frame_p(st: list[Any], m: int, r: int) -> bool:
    if (r >= 31):
        return None
    elif ((not al_num_eq((m & xav_bit(r)), 0)) and al_truthy(xav_a64_csp_frame_tok_p(al_at(st, r)))):
        return True
    else:
        return xav_a64_csp_mask_frame_p(st, m, al_wrap((r + 1)))

# `st` with slot `base + r` set to `x` for every bit `r < lim` of mask `m` (a fresh `(i . J)` / `(dp . J)` made
# distinct per slot, `(tag . 64 J + slot)`, since the written registers hold different words).
# local
def xav_a64_csp_fresh_loop(st: list[Any], m: int, r: int, lim: int, base: int, x) -> list[Any]:
    if ((r >= lim) or al_num_eq(m, 0)):
        return st
    elif al_num_eq((m & xav_bit(r)), 0):
        return xav_a64_csp_fresh_loop(st, m, al_wrap((r + 1)), lim, base, x)
    else:
        return xav_a64_csp_fresh_loop(map_put(st, al_wrap((base + r)), (
            cons(head(x), al_wrap((al_wrap((tail(x) * 64)) + al_wrap((base + r)))))
            if (pairp(x) and (al_eq(head(x), sym("i")) or al_eq(head(x), sym("dp"))))
            else x
        )), al_wrap((m - xav_bit(r))), al_wrap((r + 1)), lim, base, x)

# Frame word map `fm` after a store of bytes [lo, hi): every overlapped word dropped, then the aligned 8-byte words
# of `ws` (`(off . token)`) written.
# local
def xav_a64_csp_fm_store(fm: dict[Any, Any], lo: int, hi: int, ws: list[Any]) -> dict[Any, Any]:
    m1 = (
        al_map_fold((lambda m, k, t1: (m if ((k < hi) and (al_wrap((k + 8)) > lo)) else map_put(m, k, t1))), {}, fm)
        if (al_len(fm) < al_wrap((hi - lo)))
        else xav_a64_csp_fm_del(fm, al_wrap((lo - 7)), hi)
    )
    return xav_list_fold((lambda m, w: map_put(m, head(w), tail(w))), m1, ws)

# `m` without the word keys [k, hi) (the words a store of [k + 7, hi) overlaps).
# local
def xav_a64_csp_fm_del(m: dict[Any, Any], k: int, hi: int) -> dict[Any, Any]:
    if (k >= hi):
        return m
    else:
        return xav_a64_csp_fm_del((map_del(m, k) if (k in m) else m), al_wrap((k + 1)), hi)

# State after store `ins` at `j` through a frame base of offset `o` (its span from xav-a64-csp-store-span): 8-byte X
# and D words take their source tokens, nil-vector Q words the vector's constant, partial and other words fresh.
# local
def xav_a64_csp_step_store(st: list[Any], ins: list[Any], j: int, o: int, cx: list[Any]) -> list[Any]:
    sp = xav_a64_csp_store_span(ins)
    lo = al_wrap((o + head(tail(sp))))
    hi = al_wrap((o + tail(tail(sp))))
    op = head(ins)
    fr = cons(sym("i"), al_wrap((al_wrap((j * 64)) + 62)))
    ws = (lambda __xar_k: ([cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), None))] if al_equal(__xar_k, sym("stur-x")) or al_equal(__xar_k, sym("str-x")) else ([cons(lo, al_at(st, al_wrap((32 + xav_i1(ins)))))] if al_equal(__xar_k, sym("stur-d")) or al_equal(__xar_k, sym("str-d")) else ([
        cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), None)),
        cons(al_wrap((lo + 8)), xav_a64_csp_gtok(st, xav_i2(ins), None))
    ] if al_equal(__xar_k, sym("stp-off")) else ([
        cons(lo, al_at(st, al_wrap((32 + xav_i1(ins))))),
        cons(al_wrap((lo + 8)), al_at(st, al_wrap((32 + xav_i2(ins)))))
    ] if al_equal(__xar_k, sym("stp-d-off")) else ((
        lambda q:
            [cons(lo, q), cons(al_wrap((lo + 8)), q)]
    )(xav_a64_csp_qtok(al_at(st, al_wrap((32 + xav_i1(ins)))), fr, al_at(cx, 2), al_at(cx, 6))) if al_equal(__xar_k, sym("stur-q")) or al_equal(__xar_k, sym("str-q")) else ((
        lambda q1, q2:
            [
                cons(lo, q1),
                cons(al_wrap((lo + 8)), q1),
                cons(al_wrap((lo + 16)), q2),
                cons(al_wrap((lo + 24)), q2)
            ]
    )(xav_a64_csp_qtok(al_at(st, al_wrap((32 + xav_i1(ins)))), fr, al_at(cx, 2), al_at(cx, 6)), xav_a64_csp_qtok(al_at(st, al_wrap((32 + xav_i2(ins)))), fr, al_at(cx, 2), al_at(cx, 6))) if al_equal(__xar_k, sym("stp-q-off")) else xav_a64_csp_fresh_words(lo, hi, fr))))))))(op)
    return map_put(st, 64, xav_a64_csp_fm_store(al_at(st, 64), lo, hi, ws))

# Fresh tokens for the aligned words of a partial store of [lo, hi) that lie fully inside it (none for a sub-word).
# local
def xav_a64_csp_fresh_words(lo: int, hi: int, fr) -> list[Any]:
    if (al_num_eq((al_wrap((0 - lo)) & 7), 0) and (al_wrap((hi - lo)) >= 8)):
        return [cons(lo, fr)]
    else:
        return None

# State after a call at `j`: the result registers `x0 .. x(g-1)` and `d0 .. d(f-1)` fresh, every other caller-saved
# register (`x0..x18`, `x30`, `d0..d7`, `d16..d31`) clobbered; at a safepoint (`sp-p`) every `val` token outside the
# root registers and the GC footprint (`nn` slots) turns stale.
# local
def xav_a64_csp_step_call(st: list[Any], j: int, g: int, f: int, sp_p: bool, vt: Any, nn: int, raw: dict[Any, Any]) -> list[Any]:
    s1 = xav_a64_csp_clob_range(st, 0, 19, g, j)
    s2a = map_put(xav_a64_csp_clob_range(xav_a64_csp_clob_range(s1, 32, 40, al_wrap((32 + f)), j), 48, 64, 0, j), 30, sym("clob"))
    td = (sym("stale") if (al_truthy(sp_p) and mapp(vt)) else sym("clob"))
    s2 = map_put(s2a, 64, map_put(al_map_fold((lambda m, k, t1: map_put(m, k, (td if (k >= 1000000) else t1))), {}, al_at(s2a, 64)), 1000000, td))
    if (al_truthy(sp_p) and mapp(vt)):
        return xav_a64_csp_stale(s2, vt, nn, raw)
    else:
        return s2

# `st` with slots [r, e) clobbered, except the slots below `keep`, which become fresh results of `j` (one distinct
# token per result register).
# local
def xav_a64_csp_clob_range(st: list[Any], r: int, e: int, keep: int, j: int) -> list[Any]:
    if (r >= e):
        return st
    else:
        return xav_a64_csp_clob_range(map_put(st, r, (cons(sym("i"), al_wrap((al_wrap((j * 64)) + r))) if (r < keep) else sym("clob"))), al_wrap((r + 1)), e, keep, j)

# True for a value token naming a value whose AIR type (`vt`) is `val`, unless a name of it is in `raw` (an identity
# class only raw members of which, `l.val.bits` copies, live across the call, or a pointer-free one: the token's bits,
# which all its names share, stay a raw word).
# local
def xav_a64_csp_val_tok_p(x, vt: dict[Any, Any], raw: dict[Any, Any]) -> bool:
    return (
        (
            al_bool((not al_truthy(xav_list_fold(
                (lambda acc, nm: (acc if al_truthy(acc) else al_bool((nm in raw)))),
                None,
                xav_a64_csp_tnames(x)
            ))))
            if al_truthy(xav_list_fold(
                (lambda acc, nm: (acc if al_truthy(acc) else al_equal(al_map_get_or(vt, nm, "val"), "val"))),
                None,
                xav_a64_csp_tnames(x)
            ))
            else None
        )
        if (not (pairp(x) and al_eq(head(x), sym("f0"))))
        else None
    )

# Safepoint invalidation: `val` tokens and GC-safe words of unknown value (`gcok`, a `val` a join lost the name of) in
# `x23..x25`, FP registers and frame words outside the GC footprint become `stale` (the collector moves the object and
# updates only roots and GC slots); reading a stale word is rejected like a clobbered one (xav-a64-csp-clob-read-err).
# local
def xav_a64_csp_stale(st: list[Any], vt: dict[Any, Any], nn: int, raw: dict[Any, Any]) -> list[Any]:
    s1 = xav_a64_csp_stale_regs(st, vt, 23, 26, raw)
    s2 = xav_a64_csp_stale_dp_regs(xav_a64_csp_stale_regs(s1, vt, 32, 64, raw), 19, 23)
    return map_put(s2, 64, al_map_fold((lambda m, k, t1: map_put(m, k, (
        sym("stale")
        if (al_truthy(xav_a64_csp_stale_tok_p(t1, vt, raw)) and
            (not al_truthy(xav_a64_csp_in_fp_p(k, nn))) and
            (k < 1000000))
        else t1
    ))), {}, al_at(s2, 64)))

# `st` with the `val`, `gcok`, and entry-root tokens of slots [r, e) stale.
# local
def xav_a64_csp_stale_regs(st: list[Any], vt: dict[Any, Any], r: int, e: int, raw: dict[Any, Any]) -> list[Any]:
    if (r >= e):
        return st
    elif al_truthy(xav_a64_csp_stale_tok_p(al_at(st, r), vt, raw)):
        return xav_a64_csp_stale_regs(map_put(st, r, sym("stale")), vt, al_wrap((r + 1)), e, raw)
    else:
        return xav_a64_csp_stale_regs(st, vt, al_wrap((r + 1)), e, raw)

# State after instruction `ins` at `j` (`cx` = `(vec defs calls vt nn names raw)`: def anchors `j -> ((name . slot)
# ...)`, call facts `j -> (g f sp-p)`, fresh-word names of xav-a64-csp-move-names, the raw roots of each safepoint call,
# xav-a64-csp-raw-roots), before its def anchors are applied (xav-a64-csp-step).
# local
def xav_a64_csp_step_raw(st: list[Any], ins: list[Any], j: int, cx: list[Any]) -> list[Any]:
    op = head(ins)
    d = xav_i1(ins)
    fr = cons(sym("i"), al_wrap((al_wrap((j * 64)) + 63)))
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("lbl")):
        if (al_at(cx, 2) is None):
            return st
        else:
            return map_put(map_put(st, 16, sym("clob")), 17, sym("clob"))
    elif al_equal(__xar_case_k, sym("mov-rr")):
        if (al_equal(d, 29) and al_equal(xav_i2(ins), 31)):
            return map_put(map_put(st, 29, cons(sym("f"), 0)), 31, cons(sym("f"), 0))
        elif al_equal(d, 31):
            return map_put(st, 31, xav_a64_csp_gtok(st, xav_i2(ins), True))
        else:
            return xav_a64_csp_gset(st, d, xav_a64_csp_gtok(st, xav_i2(ins), True))
    elif al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("subs-i")):
        k = (
            al_wrap((xav_i3(ins) * 4096))
            if al_truthy(member(op, [sym("add-i12"), sym("sub-i12")]))
            else xav_i3(ins)
        )
        src = xav_a64_csp_gtok(st, xav_i2(ins), True)
        x0 = xav_a64_csp_tadd(src, (
            al_wrap((0 - k))
            if al_truthy(member(op, [sym("sub-i"), sym("sub-i12"), sym("subs-i")]))
            else k
        ), fr)
        x = (sym("tag0") if (al_equal(x0, fr) and
            al_num_eq((k & 7), 0) and
            al_truthy(xav_a64_csp_tag0_p(src, al_at(cx, 6)))) else (cons(sym("dp"), tail(fr)) if (al_equal(x0, fr) and al_truthy(xav_a64_csp_ptr_src_p(src, al_at(cx, 2), al_at(cx, 6)))) else x0))
        if al_equal(d, 31):
            return map_put(st, 31, x)
        else:
            return xav_a64_csp_gset(st, d, x)
    elif al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("adds-r")) or al_equal(__xar_case_k, sym("subs-r")):
        a = xav_a64_csp_gtok(st, xav_i2(ins), None)
        b = xav_a64_csp_gtok(st, xav_i3(ins), None)
        x0 = xav_a64_csp_tadd_r(a, b, member(op, [sym("sub-r"), sym("subs-r")]), fr, al_at(cx, 6))
        x = (
            cons(sym("dp"), tail(fr))
            if (al_equal(x0, fr) and
                (al_truthy(xav_a64_csp_ptr_src_p(a, al_at(cx, 2), al_at(cx, 6))) or
                    al_truthy(xav_a64_csp_ptr_src_p(b, al_at(cx, 2), al_at(cx, 6)))))
            else x0
        )
        return xav_a64_csp_gset(st, d, x)
    elif al_equal(__xar_case_k, sym("mul")):
        a = xav_a64_csp_gtok(st, xav_i2(ins), None)
        b = xav_a64_csp_gtok(st, xav_i3(ins), None)
        if ((not al_truthy(xav_a64_csp_frame_tok_p(a))) and
            (not al_truthy(xav_a64_csp_frame_tok_p(b))) and
            (not al_truthy(xav_a64_csp_tc_tok_p(a))) and
            (not al_truthy(xav_a64_csp_tc_tok_p(b))) and
            (not al_truthy(xav_a64_csp_ptr_src_p(a, al_at(cx, 2), al_at(cx, 6)))) and
            (not al_truthy(xav_a64_csp_ptr_src_p(b, al_at(cx, 2), al_at(cx, 6)))) and
            (al_truthy(xav_a64_csp_tag0_p(a, al_at(cx, 6))) or
                al_truthy(xav_a64_csp_tag0_p(b, al_at(cx, 6))))):
            return xav_a64_csp_gset(st, d, sym("tag0"))
        else:
            return xav_a64_csp_step_mem(st, ins, j, cx)
    elif al_equal(__xar_case_k, sym("adr-ldr-x")):
        sym_2 = xav_i2(ins)
        if al_equal(sym_2, "rt_val_t"):
            return xav_a64_csp_gset(st, d, cons(sym("k"), 15))
        elif (stringp(sym_2) and
            (al_equal(sym_2, "rt_val_empty_str") or
                al_truthy(xav_str_starts_with_p(sym_2, "xsym_")) or
                al_truthy(xav_str_starts_with_p(sym_2, "xq_")) or
                al_truthy(xav_str_starts_with_p(sym_2, "xbig_")))):
            return xav_a64_csp_gset(st, d, sym("gcok"))
        else:
            return xav_a64_csp_step_mem(st, ins, j, cx)
    elif al_equal(__xar_case_k, sym("adr-lbl-add")):
        sym_2 = xav_i2(ins)
        if (stringp(sym_2) and
            al_truthy(xav_str_starts_with_p(sym_2, "xstr_")) and
            al_equal(xav_i3(ins), 2)):
            return xav_a64_csp_gset(st, d, sym("gcok"))
        else:
            return xav_a64_csp_step_mem(st, ins, j, cx)
    elif al_equal(__xar_case_k, sym("movz")):
        return xav_a64_csp_gset(st, d, cons(sym("k"), al_wrap((xav_i2(ins) << (al_wrap((16 * xav_i3(ins))) & 63)))))
    elif al_equal(__xar_case_k, sym("movn")):
        return xav_a64_csp_gset(st, d, cons(sym("k"), al_wrap((-1 - al_wrap((xav_i2(ins) << (al_wrap((16 * xav_i3(ins))) & 63)))))))
    elif al_equal(__xar_case_k, sym("ubfm")):
        c = xav_a64_csp_gtok(st, xav_i2(ins), None)
        if ((not al_truthy(xav_a64_csp_frame_tok_p(c))) and
            (not al_truthy(xav_a64_csp_tc_tok_p(c))) and
            (not al_truthy(xav_a64_csp_ptr_src_p(c, al_at(cx, 2), al_at(cx, 6)))) and
            al_truthy(fixnump(xav_i3(ins))) and
            al_truthy(fixnump(xav_i4(ins))) and
            al_num_eq(xav_i3(ins), al_wrap((xav_i4(ins) + 1))) and
            (xav_i4(ins) <= 60)):
            return xav_a64_csp_gset(st, d, sym("tag0"))
        else:
            return xav_a64_csp_step_mem(st, ins, j, cx)
    elif al_equal(__xar_case_k, sym("csel")):
        return xav_a64_csp_gset(st, d, xav_a64_csp_csel_tok(
            xav_a64_csp_gtok(st, xav_i2(ins), None),
            xav_a64_csp_gtok(st, xav_i3(ins), None),
            al_at(cx, 6)
        ))
    elif al_equal(__xar_case_k, sym("csneg")):
        a = xav_a64_csp_gtok(st, xav_i2(ins), None)
        b = xav_a64_csp_gtok(st, xav_i3(ins), None)
        if ((not al_truthy(xav_a64_csp_frame_tok_p(b))) and
            (not al_truthy(xav_a64_csp_tc_tok_p(b))) and
            (not al_truthy(xav_a64_csp_ptr_src_p(b, al_at(cx, 2), al_at(cx, 6)))) and
            al_truthy(xav_a64_csp_tag0_p(b, al_at(cx, 6)))):
            return xav_a64_csp_gset(st, d, xav_a64_csp_csel_tok(a, sym("tag0"), al_at(cx, 6)))
        else:
            return xav_a64_csp_step_mem(st, ins, j, cx)
    elif al_equal(__xar_case_k, sym("orr-r-lsl")) or al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsl")) or al_equal(__xar_case_k, sym("eor-r-lsl")) or al_equal(__xar_case_k, sym("and-r-lsl")):
        a = xav_a64_csp_gtok(st, xav_i2(ins), None)
        b = xav_a64_csp_gtok(st, xav_i3(ins), None)
        sh = xav_i4(ins)
        if ((not al_truthy(xav_a64_csp_frame_tok_p(a))) and
            (not al_truthy(xav_a64_csp_frame_tok_p(b))) and
            (not al_truthy(xav_a64_csp_tc_tok_p(a))) and
            (not al_truthy(xav_a64_csp_tc_tok_p(b))) and
            (not al_truthy(xav_a64_csp_ptr_src_p(a, al_at(cx, 2), al_at(cx, 6)))) and
            (not al_truthy(xav_a64_csp_ptr_src_p(b, al_at(cx, 2), al_at(cx, 6)))) and
            al_truthy(fixnump(sh)) and
            (sh >= 0) and
            (sh < 64)):
            if ((al_eq(op, sym("add-r-lsl")) or al_eq(op, sym("sub-r-lsl"))) and
                pairp(a) and
                al_eq(head(a), sym("k")) and
                pairp(b) and
                al_eq(head(b), sym("k")) and
                (sh < 60)):
                return xav_a64_csp_gset(st, d, cons(
                    sym("k"),
                    (
                        al_wrap((tail(a) + al_wrap((tail(b) << (sh & 63)))))
                        if al_eq(op, sym("add-r-lsl"))
                        else al_wrap((tail(a) - al_wrap((tail(b) << (sh & 63)))))
                    )
                ))
            elif (((sh >= 3) or al_truthy(xav_a64_csp_tag0_p(b, al_at(cx, 6)))) and
                (al_eq(op, sym("and-r-lsl")) or al_truthy(xav_a64_csp_tag0_p(a, al_at(cx, 6))))):
                return xav_a64_csp_gset(st, d, sym("tag0"))
            else:
                return xav_a64_csp_step_mem(st, ins, j, cx)
        else:
            return xav_a64_csp_step_mem(st, ins, j, cx)
    elif al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("eor-bm")):
        c = xav_a64_csp_gtok(st, xav_i2(ins), None)
        if (al_eq(op, sym("and-bm")) and
            (not al_truthy(xav_a64_csp_frame_tok_p(c))) and
            (not al_truthy(xav_a64_csp_tc_tok_p(c))) and
            (not al_truthy(xav_a64_csp_ptr_src_p(c, al_at(cx, 2), al_at(cx, 6)))) and
            al_truthy(fixnump(xav_i3(ins))) and
            al_truthy(fixnump(xav_i4(ins))) and
            (xav_i3(ins) > 0) and
            (xav_i3(ins) <= 61) and
            (xav_i4(ins) < xav_i3(ins))):
            return xav_a64_csp_gset(st, d, sym("tag0"))
        elif (pairp(c) and
            al_eq(head(c), sym("k")) and
            al_equal(xav_i3(ins), 0) and
            al_truthy(fixnump(xav_i4(ins))) and
            (xav_i4(ins) >= 0) and
            (xav_i4(ins) < 60)):
            m = al_wrap((al_wrap((1 << (al_wrap((xav_i4(ins) + 1)) & 63))) - 1))
            return xav_a64_csp_gset(st, d, cons(
                sym("k"),
                (lambda __xar_k: ((tail(c) & m) if al_equal(__xar_k, sym("and-bm")) else (((tail(c) & al_wrap((-1 - m))) | m) if al_equal(__xar_k, sym("orr-bm")) else (tail(c) ^ m))))(op)
            ))
        else:
            return xav_a64_csp_step_mem(st, ins, j, cx)
    elif al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("madd")) or al_equal(__xar_case_k, sym("msub")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("lslv")):
        s1 = xav_a64_csp_step_tag0(st, ins, d, al_at(cx, 2), al_at(cx, 6))
        if (s1 is None):
            return xav_a64_csp_step_mem(st, ins, j, cx)
        else:
            return s1
    elif al_equal(__xar_case_k, sym("movk")):
        c = xav_a64_csp_gtok(st, d, None)
        return xav_a64_csp_gset(st, d, (cons(
            sym("k"),
            (al_wrap((tail(c) - (tail(c) & al_wrap((65535 << (al_wrap((16 * xav_i3(ins))) & 63)))))) | al_wrap((xav_i2(ins) << (al_wrap((16 * xav_i3(ins))) & 63))))
        ) if (pairp(c) and al_eq(head(c), sym("k"))) else (sym("fpu") if al_truthy(xav_a64_csp_frame_tok_p(c)) else (sym("tcu") if al_truthy(xav_a64_csp_tc_tok_p(c)) else (cons(sym("dp"), tail(fr)) if al_truthy(xav_a64_csp_ptr_src_p(c, al_at(cx, 2), al_at(cx, 6))) else fr)))))
    elif al_equal(__xar_case_k, sym("fmov-dd")):
        return map_put(st, al_wrap((32 + d)), al_at(st, al_wrap((32 + xav_i2(ins)))))
    elif al_equal(__xar_case_k, sym("fmov-xd")):
        return xav_a64_csp_gset(st, d, al_at(st, al_wrap((32 + xav_i2(ins)))))
    elif al_equal(__xar_case_k, sym("fmov-dx")):
        return map_put(st, al_wrap((32 + d)), xav_a64_csp_gtok(st, xav_i2(ins), None))
    elif al_equal(__xar_case_k, sym("v-dup-gpr")):
        return map_put(st, al_wrap((32 + xav_i2(ins))), (
            lambda c:
                (c if (pairp(c) and al_eq(head(c), sym("k"))) else (sym("fpu") if al_truthy(xav_a64_csp_frame_tok_p(c)) else (sym("tcu") if al_truthy(xav_a64_csp_tc_tok_p(c)) else (cons(sym("dp"), tail(fr)) if al_truthy(xav_a64_csp_ptr_src_p(c, al_at(cx, 2), al_at(cx, 6))) else fr))))
        )(xav_a64_csp_gtok(st, xav_i3(ins), None)))
    elif al_equal(__xar_case_k, sym("bl")) or al_equal(__xar_case_k, sym("blr")):
        ci = al_map_get_or(al_at(cx, 1), j, [8, 8, True])
        s3 = xav_a64_csp_step_call(st, j, nth(0, ci), nth(1, ci), nth(2, ci), al_at(cx, 2), al_at(cx, 3), al_map_get_or(al_at(cx, 5), j, {}))
        if (al_eq(op, sym("bl")) and al_truthy(xav_a64_csp_rt_val_ret_p(xav_i1(ins)))):
            return map_put(s3, 0, sym("gcok"))
        else:
            return s3
    elif al_equal(__xar_case_k, sym("stp-pre")):
        return xav_a64_csp_step_stp_pre(st, ins)
    elif al_equal(__xar_case_k, sym("ldp-post")):
        return xav_a64_csp_step_ldp_post(st, ins, j, cx)
    elif al_equal(__xar_case_k, sym("add-ext")) or al_equal(__xar_case_k, sym("sub-ext")):
        if al_equal(d, 31):
            return map_put(st, 31, xav_a64_csp_tadd_r(xav_a64_csp_gtok(st, xav_i2(ins), True), xav_a64_csp_gtok(st, xav_i3(ins), None), al_eq(op, sym("sub-ext")), sym("unk"), al_at(cx, 6)))
        else:
            src = xav_a64_gpr_val_read_mask(ins)
            return xav_a64_csp_write_fresh(st, xav_a64_gpr_write_mask(ins), 0, j, src, xav_a64_csp_mask_ptr_p(st, src, 0, al_at(cx, 2), al_at(cx, 6)))
    else:
        return xav_a64_csp_step_mem(st, ins, j, cx)

# State after instruction `ins` at `j` with its checked def anchors applied: each `(token slot . root-p)` writes the token
# into the slot (the anchor of an identity-class root first drops the name from every older copy).
# An anchor on a register move or frame reload (xav-a64-csp-copy-src) also names the copied bits: when the source held a fresh word `(i . J)`, every copy of
# that word takes the value's token (a pass may compute a value into a scratch register and move it to the RA's
# register later, keeping a copy); when the source holds another AIR value, the move copies that value and the anchor
# claim is dropped (conservative: the claimed value is then just not held there).
# local
def xav_a64_csp_step(st: list[Any], ins: list[Any], j: int, cx: list[Any]) -> list[Any]:
    s0 = xav_a64_csp_step_raw(st, ins, j, cx)
    nm = al_map_get_or(al_at(cx, 4), j, None)
    s1 = (
        s0
        if (nm is None)
        else xav_list_fold(
            (lambda s, pr: xav_a64_csp_subst_tok(xav_a64_csp_kill(s, tail(tail(pr)), al_at(cx, 6)), head(pr), tail(pr))),
            s0,
            nm
        )
    )
    return xav_list_fold(
        (lambda s, d: (
            lambda sl:
                (
                    lambda src:
                        (
                            lambda tk:
                                (s if (al_truthy(xav_a64_csp_frame_tok_p(al_at(s0, sl))) or
                                    al_truthy(xav_a64_csp_tc_tok_p(al_at(s0, sl)))) else (s if pairp(xav_a64_csp_tnames(src)) else (xav_a64_csp_subst_tok(map_put(xav_a64_csp_kill_if(s, tail(head(d)), tail(tail(d)), al_at(cx, 6)), sl, tk), src, tk) if (pairp(src) and al_eq(head(src), sym("i"))) else map_put(xav_a64_csp_kill_if(s, tail(head(d)), tail(tail(d)), al_at(cx, 6)), sl, tk))))
                        )((
                                cons(sym("f0"), tail(head(d)))
                                if (al_truthy(xav_a64_csp_tag0_p(al_at(s0, sl), al_at(cx, 6))) and
                                    pairp(head(d)) and
                                    al_truthy(member(head(head(d)), [sym("v"), sym("w")])))
                                else head(d)
                            ))
                )(xav_a64_csp_copy_src(st, ins, sl))
        )(head(tail(d)))),
        s1,
        al_map_get_or(al_at(cx, 0), j, None)
    )

# `st` with the value name `nm` dropped from every word (a def anchor of `nm` redefines it: older copies hold an older
# instance's bits, preserving `fxk`/`gcok` GC-safety when the last name of a GC-safe token is dropped).
# local
def xav_a64_csp_kill(st: list[Any], nm, gcs: dict[Any, Any]) -> list[Any]:
    rn = (lambda x: (
        (
            lambda r:
                (r if (not al_eq(r, sym("unk"))) else (sym("gcok") if al_truthy(xav_a64_csp_gc_safe_p(x, gcs)) else sym("unk")))
        )(xav_a64_csp_tmk(head(x), xav_list_fold((lambda a, n: (a if al_equal(n, nm) else cons(n, a))), None, xav_a64_csp_tnames(x))))
        if al_truthy(xav_a64_csp_tok_has_p(x, nm))
        else x
    ))
    s1 = xav_a64_csp_st_map_regs(st, 0, rn)
    m0 = al_at(s1, 64)
    m1 = al_map_fold((lambda m, k, t1: (lambda t2: (m if al_eq(t2, t1) else map_put(m, k, t2)))(rn(t1))), m0, m0)
    if al_eq(m1, m0):
        return s1
    else:
        return map_put(s1, 64, m1)

# `st` with `nm` dropped (xav-a64-csp-kill) when `kill-p` (an anchor of the identity class's root itself; a copy's
# anchor names the same bits).
# local
def xav_a64_csp_kill_if(st: list[Any], nm, kill_p, gcs: dict[Any, Any]) -> list[Any]:
    if al_truthy(kill_p):
        return xav_a64_csp_kill(st, nm, gcs)
    else:
        return st

# `st` with every word holding token `from` set to `to`.
# local
def xav_a64_csp_subst_tok(st: list[Any], from_, to) -> list[Any]:
    rn = (lambda x: (to if al_equal(x, from_) else x))
    s1 = xav_a64_csp_st_map_regs(st, 0, rn)
    m0 = al_at(s1, 64)
    m1 = al_map_fold((lambda m, k, t1: (lambda t2: (m if al_eq(t2, t1) else map_put(m, k, t2)))(rn(t1))), m0, m0)
    if al_eq(m1, m0):
        return s1
    else:
        return map_put(s1, 64, m1)

# Token a copying instruction `ins` copies in state `st`: the source of a register move, or the frame word of an 8-byte
# load through a frame address (a reload); nil for any other instruction.
# local
def xav_a64_csp_copy_src(st: list[Any], ins: list[Any], sl: int) -> Any:
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("mov-rr")):
        return xav_a64_csp_gtok(st, xav_i2(ins), True)
    elif al_equal(__xar_case_k, sym("fmov-xd")) or al_equal(__xar_case_k, sym("fmov-dd")):
        return al_at(st, al_wrap((32 + xav_i2(ins))))
    elif al_equal(__xar_case_k, sym("fmov-dx")):
        return xav_a64_csp_gtok(st, xav_i2(ins), None)
    elif al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("ldr-d")):
        b = xav_a64_csp_gtok(st, xav_i2(ins), True)
        if (pairp(b) and al_eq(head(b), sym("f")) and al_truthy(fixnump(xav_i3(ins)))):
            return al_map_get_or(al_at(st, 64), al_wrap((tail(b) + head(tail(xav_a64_csp_load_span(ins))))), al_at(st, 65))
        else:
            return None
    elif al_equal(__xar_case_k, sym("ldp-off")):
        b = xav_a64_csp_gtok(st, xav_i3(ins), True)
        if (pairp(b) and al_eq(head(b), sym("f")) and al_truthy(fixnump(xav_i4(ins)))):
            lo = al_wrap((tail(b) + head(tail(xav_a64_csp_load_span(ins)))))
            if al_equal(sl, xav_i1(ins)):
                return al_map_get_or(al_at(st, 64), lo, al_at(st, 65))
            elif al_equal(sl, xav_i2(ins)):
                return al_map_get_or(al_at(st, 64), al_wrap((lo + 8)), al_at(st, 65))
            else:
                return None
        else:
            return None
    else:
        return None

# Leader flags of v[i, n): index 0, every label and every instruction after a branch, return or trap.
# local
def xav_a64_csp_leaders(v: list[Any], i: int, n: int, prev_br: bool, acc: list[Any]) -> list[Any]:
    if (i >= n):
        return reverse(acc)
    else:
        ld = (
            True
            if al_num_eq(i, 0)
            else (prev_br if al_truthy(prev_br) else al_eq(head(al_at(v, i)), sym("lbl")))
        )
        return xav_a64_csp_leaders(v, al_wrap((i + 1)), n, xav_a64_csp_br_p(al_at(v, i)), (cons(i, acc) if al_truthy(ld) else acc))

# Machine CFG of `v`: `(vec starts ends block-of-index succs preds refs)` over the basic blocks starting at the leaders
# (successors: fallthrough, local branch targets, and for `br` the arm labels of its jump table among the entry's
# manifests `jl`, xav-a64-csp-br-table); `refs` is the set of every atom an instruction operand or a jump table names
# (the labels a block without predecessors may still be entered through).
# local
def xav_a64_csp_cfg(v: list[Any], jl: Any) -> list[Any]:
    n = al_len(v)
    sv = vec(*(xav_a64_csp_leaders(v, 0, n, None, None)))
    nb = al_len(sv)
    ev = vec(*(xav_a64_csp_ends(sv, 1, nb, n, None)))
    bo = xav_a64_csp_range_vec(xav_a64_csp_blk_ranges(sv, ev, al_wrap((nb - 1)), None), n)
    lm = xav_a64_csp_lbl_map(v, 0, n, {})
    su = vec(*(xav_a64_csp_succ_list(v, sv, ev, bo, lm, jl, 0, nb, None)))
    return [
        sv,
        ev,
        bo,
        su,
        vec(*(xav_a64_csp_map_list(xav_a64_csp_preds(su, 0, nb, {}), al_wrap((nb - 1)), None, None))),
        xav_a64_csp_atoms(jl, xav_a64_csp_op_atoms(v, 0, n, {}))
    ]

# `m` with every atom of the operands of the non-label instructions of v[i, n).
# local
def xav_a64_csp_op_atoms(v: list[Any], i: int, n: int, m: dict[Any, Any]) -> dict[Any, Any]:
    if (i >= n):
        return m
    elif al_eq(head(al_at(v, i)), sym("lbl")):
        return xav_a64_csp_op_atoms(v, al_wrap((i + 1)), n, m)
    else:
        return xav_a64_csp_op_atoms(v, al_wrap((i + 1)), n, xav_a64_csp_atoms(tail(al_at(v, i)), m))

# `m` with every string and fixnum atom of the tree `x`.
# local
def xav_a64_csp_atoms(x, m: dict[Any, Any]) -> dict[Any, Any]:
    if (stringp(x) or al_truthy(fixnump(x))):
        return map_put(m, x, True)
    elif pairp(x):
        return xav_a64_csp_atoms(tail(x), xav_a64_csp_atoms(head(x), m))
    else:
        return m

# Block end indices (exclusive): the next leader, `n` for the last block.
# local
def xav_a64_csp_ends(sv: list[Any], i: int, nb: int, n: int, acc: list[Any]) -> list[Any]:
    if (i > nb):
        return reverse(acc)
    else:
        return xav_a64_csp_ends(sv, al_wrap((i + 1)), nb, n, cons((al_at(sv, i) if (i < nb) else n), acc))

# Ascending `(start end bid)` ranges of the blocks 0 .. `b`, onto `acc` (for the block-of-index vector).
# local
def xav_a64_csp_blk_ranges(sv: list[Any], ev: list[Any], b: int, acc: list[Any]) -> list[Any]:
    if (b < 0):
        return acc
    else:
        return xav_a64_csp_blk_ranges(sv, ev, al_wrap((b - 1)), cons([al_at(sv, b), al_at(ev, b), b], acc))

# Successor lists of blocks [b, nb).
# local
def xav_a64_csp_succ_list(v: list[Any], sv: list[Any], ev: list[Any], bo: list[Any], lm: dict[Any, Any], jl: Any, b: int, nb: int, acc: list[Any]) -> list[Any]:
    if (b >= nb):
        return reverse(acc)
    else:
        li = al_at(v, al_wrap((al_at(ev, b) - 1)))
        tgt = xav_a64_csp_br_tgt(li)
        ti = (-1 if (tgt is None) else al_map_get_or(lm, tgt, -1))
        s1 = (
            None
            if (al_truthy(xav_a64_csp_uncond_p(li)) or (al_wrap((b + 1)) >= nb))
            else [al_wrap((b + 1))]
        )
        s2 = (cons(al_at(bo, ti), s1) if (ti >= 0) else s1)
        s3 = (
            xav_list_fold(
                (lambda a, l: (cons(al_at(bo, lm.get(l)), a) if (l in lm) else a)),
                s2,
                xav_a64_csp_br_table(v, al_wrap((al_at(ev, b) - 2)), al_at(sv, b), jl)
            )
            if al_eq(head(li), sym("br"))
            else s2
        )
        return xav_a64_csp_succ_list(v, sv, ev, bo, lm, jl, al_wrap((b + 1)), nb, cons(s3, acc))

# Arm labels of the jump table a `br` dispatches through: the table named by the nearest `adr-lbl` of a jump-table
# label in its block (v[j] back to the block start `s`), every label of every table `jl` when none is found.
# local
def xav_a64_csp_br_table(v: list[Any], j: int, s: int, jl: Any) -> list[Any]:
    if (j < s):
        return xav_a64_csp_jt_lbls(jl, None)
    elif (al_truthy(member(head(al_at(v, j)), [sym("adr-lbl"), sym("adr-lbl-add")])) and
        stringp(xav_i2(al_at(v, j)))):
        t1 = xav_list_fold(
            (lambda acc, tb: (tb if ((acc is None) and pairp(tb) and al_equal(head(tb), xav_i2(al_at(v, j)))) else acc)),
            None,
            (jl if pairp(jl) else None)
        )
        if pairp(t1):
            return xav_a64_csp_jt_lbls(tail(t1), None)
        else:
            return xav_a64_csp_jt_lbls(jl, None)
    else:
        return xav_a64_csp_br_table(v, al_wrap((j - 1)), s, jl)

# Predecessor lists (a `bid -> list` map) from the successor lists.
# local
def xav_a64_csp_preds(su: list[Any], b: int, nb: int, pm: dict[Any, Any]) -> dict[Any, Any]:
    if (b >= nb):
        return pm
    else:
        return xav_a64_csp_preds(su, al_wrap((b + 1)), nb, xav_list_fold((lambda p, s: map_put(p, s, cons(b, al_map_get_or(p, s, None)))), pm, al_at(su, b)))

# Local labels named by the entry's jump-table manifests (any string inside them).
# local
def xav_a64_csp_jt_lbls(x: Any, acc: list[Any]) -> list[Any]:
    if stringp(x):
        return cons(x, acc)
    elif pairp(x):
        return xav_a64_csp_jt_lbls(tail(x), xav_a64_csp_jt_lbls(head(x), acc))
    else:
        return acc

# Rename alists, in application order, for the CFG edge ending at index `j - 1` (owner `o`) into the start of AIR block
# `bid` (`ax` = `(vec af fparams-layout owners aliases hot-map machine-vector param-registers tc-params gc-names consts)`): the edge
# arguments of the owner block's edge to `bid`
# become the block's parameters when the owner is its terminator or the last of its instructions with code, through a
# chain of codeless blocks when the owner block reaches `bid` only through them (their code fused away, so the machine
# edge skips them). When the owner block reaches `bid` by no such path but has a single successor and the edge leaves the
# owner's range (target owner `tw`), the edge goes to that successor (a pass may own its entry label by another block,
# such as a shrink-wrapped loop header). From the prologue into the entry block the function parameters' entry
# registers become the parameters.
# local
def xav_a64_csp_edge_ren(ax: list[Any], o: Any, bid: int, tw) -> list[Any]:
    af = al_at(ax, 0)
    if ((o is None) and al_num_eq(bid, 0)):
        return [al_at(ax, 1)]
    elif (o is None):
        ch = xav_a64_csp_edge_path(ax, 0, bid, 4)
        if al_eq(ch, sym("none")):
            return None
        else:
            return ch
    elif (not (vecp(o) and
        (not al_truthy(al_at(o, 3))) and
        al_truthy((
            lambda ni:
                (
                    True
                    if (not al_num_eq(al_at(o, 0), bid))
                    else (
                        True
                        if al_num_eq(al_at(o, 1), ni)
                        else xav_a64_csp_empty_between_p(al_at(ax, 4), al_at(o, 0), al_wrap((al_at(o, 1) + 1)), al_wrap((ni + 1)))
                    )
                )
        )(al_len(al_at(al_at(al_at(af, 10), al_at(o, 0)), 6)))))):
        return None
    else:
        ch = xav_a64_csp_edge_path(ax, al_at(o, 0), bid, 4)
        es = al_at(al_at(af, 7), al_at(o, 0))
        one = (
            al_eq(ch, sym("none")) and
            (pairp(es) and (al_bool((tail(es) is None)) and al_bool((not al_equal(tw, o)))))
        )
        if (not al_eq(ch, sym("none"))):
            return ch
        elif al_truthy(one):
            c2 = xav_a64_csp_edge_path(ax, al_at(o, 0), head(head(es)), 4)
            if al_eq(c2, sym("none")):
                return None
            else:
                return c2
        else:
            return xav_a64_csp_pred_edge_ren(ax, al_at(o, 0), bid)

# Rename alists of the AIR path from block `x` to block `bid`: the direct edge, else the shortest path through codeless
# blocks (breadth first, each block once), or `none`.
# local
def xav_a64_csp_edge_path(ax: list[Any], x: int, bid: int, fuel: int) -> Any:
    return xav_a64_csp_edge_paths(ax, x, bid)

# Breadth-first search of xav-a64-csp-edge-path over the frontier `cur` (next frontier `nxt`, `par` mapping each reached
# block to `(parent . edge-args)`, `k` blocks visited).
# local
def xav_a64_csp_edge_bfs(ax: list[Any], bid: int, cur: list[Any], nxt: list[Any], par: dict[Any, Any], k: int) -> Any:
    if ((cur is None) and (nxt is None)):
        return sym("none")
    elif (cur is None):
        return xav_a64_csp_edge_bfs(ax, bid, reverse(nxt), None, par, k)
    elif (k > 256):
        return sym("none")
    else:
        af = al_at(ax, 0)
        u = head(cur)
        es = al_at(al_at(af, 7), u)
        hit = xav_a64_csp_alist(bid, es)
        if pairp(hit):
            return xav_a64_csp_edge_chain(ax, par, u, [xav_a64_csp_edges_ren(ax, es, bid)])
        else:
            r = xav_list_fold(
                (lambda acc, e2: (
                    acc
                    if ((head(e2) in head(acc)) or (not al_truthy(xav_a64_csp_codeless_p(ax, head(e2), 0))))
                    else cons(map_put(head(acc), head(e2), cons(u, tail(e2))), cons(head(e2), tail(acc)))
                )),
                cons(par, nxt),
                es
            )
            return xav_a64_csp_edge_bfs(ax, bid, tail(cur), tail(r), head(r), al_wrap((k + 1)))

# True when the hot ranges of block `bid` from position `i` through its terminator hold labels and unconditional
# branches only (`ax` slot 5: the machine vector): a block whose code a pass threaded or fused away, or whose only code
# is the jump a threaded branch skips (no data effect lies on the skipped path).
# local
def xav_a64_csp_codeless_p(ax: list[Any], bid: int, i: int) -> bool:
    ni = al_len(al_at(al_at(al_at(al_at(ax, 0), 10), bid), 6))
    h = al_map_get_or(al_at(ax, 4), xav_a64_csp_pk(bid, i), None)
    if (i > ni):
        return True
    elif (pairp(h) and (not al_truthy(xav_a64_csp_lbls_only_p(al_at(ax, 5), nth(0, h), nth(1, h))))):
        return None
    else:
        return xav_a64_csp_codeless_p(ax, bid, al_wrap((i + 1)))

# True when v[s, e) holds labels and unconditional `b` branches only.
# local
def xav_a64_csp_lbls_only_p(v: list[Any], s: int, e: int) -> bool:
    if (s >= e):
        return True
    elif (not al_truthy(member(head(al_at(v, s)), [sym("lbl"), sym("b")]))):
        return None
    else:
        return xav_a64_csp_lbls_only_p(v, al_wrap((s + 1)), e)

# Rename alist of the edges `es` into block `bid`: the first edge's, plus the register-specific pairs of every further
# edge to `bid` (a two-way branch into one block with different arguments: the register holding an argument decides, or
# a fresh word there, the branchless select of the two, `(sel . 0)`).
# local
def xav_a64_csp_edges_ren(ax: list[Any], es: list[Any], bid: int) -> list[Any]:
    ps = al_at(al_at(al_at(al_at(ax, 0), 10), bid), 2)
    n = xav_a64_csp_edges_to(es, bid, 0)
    al = head(xav_list_fold(
        (lambda acc, e: (acc if (not al_num_eq(head(e), bid)) else (cons(xav_a64_csp_arg_ren(tail(e), ps, head(acc), ax, al_bool(al_num_eq(n, 1))), True) if (not al_truthy(tail(acc))) else cons(xav_a64_csp_arg_ren(tail(e), ps, head(acc), ax, None), True)))),
        cons(None, None),
        es
    ))
    if (n > 1):
        return xav_a64_csp_add_sel_pairs(al)
    else:
        return al

# Number of the edges of `es` into block `bid`, plus `k`.
# local
def xav_a64_csp_edges_to(es: list[Any], bid: int, k: int) -> int:
    if (es is None):
        return k
    elif al_num_eq(head(head(es)), bid):
        return xav_a64_csp_edges_to(tail(es), bid, al_wrap((k + 1)))
    else:
        return xav_a64_csp_edges_to(tail(es), bid, k)

# Rename chain from the search root to block `u` (parents `par`), followed by the alists `tail`.
# local
def xav_a64_csp_edge_chain(ax: list[Any], par: dict[Any, Any], u: int, tail_2: list[Any]) -> list[Any]:
    p = al_map_get_or(par, u, cons(-1, None))
    if (head(p) < 0):
        return tail_2
    else:
        return xav_a64_csp_edge_chain(ax, par, head(p), cons(xav_a64_csp_edges_ren(ax, al_at(al_at(al_at(ax, 0), 7), head(p)), u), tail_2))

# `st` renamed by each alist of `chain` in turn (xav-a64-csp-rename).
# local
def xav_a64_csp_rename_chain(st: list[Any], chain: list[Any], gcs: dict[Any, Any]) -> list[Any]:
    return xav_list_fold((lambda s1, pairs: xav_a64_csp_rename(s1, pairs, gcs)), st, chain)

# `((v . arg) . (v . param))` pairs of edge arguments `as` and block parameters `ps` (variable arguments only, each
# argument through the alias map, `ax` slot 3), as `(slot . pair)` for a parameter whose entry register the binding
# records (`ax` slot 6, xav-a64-csp-param-locs): that register takes the parameter's name, and every other copy of the
# argument too when the edge is the only one from its block into the target (`uniq`; of a two-way branch into one
# block with different arguments only the register can tell which edge ran); a constant argument (`ax` slot 9) of a
# GC-safe parameter (slot 8) also matches a register holding any GC-safe word.
# local
def xav_a64_csp_arg_ren(as_: Any, ps: list[Any], acc: list[Any], ax: list[Any], uniq: bool) -> list[Any]:
    if ((not pairp(as_)) or (ps is None)):
        return acc
    else:
        return xav_a64_csp_arg_ren(tail(as_), tail(ps), (
            (
                lambda al:
                    (
                        lambda fa:
                            (
                                lambda tp:
                                    (
                                        lambda sl:
                                            (
                                                lambda kw:
                                                    (
                                                        lambda acc0:
                                                            ((
                                                                lambda a1:
                                                                    (
                                                                        cons(
                                                                            cons(cons(sym("v"), fa), cons(sym("v"), tp)),
                                                                            cons(cons(cons(sym("w"), fa), cons(sym("w"), tp)), a1)
                                                                        )
                                                                        if al_truthy(uniq)
                                                                        else a1
                                                                    )
                                                            )(cons(
                                                                    cons(sl, cons(cons(sym("c"), al_at(ax, 8)), cons(sym("w"), tp))),
                                                                    cons(
                                                                        cons(sl, cons(cons(sym("v"), fa), cons(sym("v"), tp))),
                                                                        cons(cons(sl, cons(cons(sym("w"), fa), cons(sym("w"), tp))), acc0)
                                                                    )
                                                                )) if ((not al_num_eq(sl, -1)) and (tp in al_at(ax, 8))) else ((
                                                                lambda a1:
                                                                    (
                                                                        cons(
                                                                            cons(cons(sym("v"), fa), cons(sym("v"), tp)),
                                                                            cons(cons(cons(sym("w"), fa), cons(sym("w"), tp)), a1)
                                                                        )
                                                                        if al_truthy(uniq)
                                                                        else a1
                                                                    )
                                                            )(cons(
                                                                    cons(sl, cons(cons(sym("v"), fa), cons(sym("v"), tp))),
                                                                    cons(cons(sl, cons(cons(sym("w"), fa), cons(sym("w"), tp))), acc0)
                                                                )) if (not al_num_eq(sl, -1)) else cons(
                                                                cons(cons(sym("v"), fa), cons(sym("v"), tp)),
                                                                cons(cons(cons(sym("w"), fa), cons(sym("w"), tp)), acc0)
                                                            )))
                                                    )((cons(cons(cons(sym("k"), kw), cons(sym("w"), tp)), acc) if al_truthy(fixnump(kw)) else acc))
                                            )(al_map_get_or(al_at(ax, 9), fa, None))
                                    )(al_map_get_or(al_at(ax, 6), head(head(ps)), -1))
                            )(xav_a64_csp_root(al, head(head(ps)), 16))
                    )(xav_a64_csp_root(al, str(head(as_)), 16))
            )(al_at(ax, 3))
            if symbolp(head(as_))
            else acc
        ), ax, uniq)

# Entry rename of the function parameters `fparams`: GPR-class parameters arrive in `x0..x7`, `f64`/`f32` ones in
# `d0..d7` (0..7) and `d16..d23` (8..15, raw-f64-v2 ABI), in order (others stay unbound or on the caller stack).
# local
def xav_a64_csp_param_ren(ps: list[Any], g: int, f: int, acc: list[Any], eqv: dict[Any, Any]) -> list[Any]:
    if (ps is None):
        return acc
    else:
        ty = tail(head(ps))
        fp_p = member(ty, ["f64", "f32"])
        vec_p = al_equal(ty, "vec")
        slot = (-1 if al_truthy(vec_p) else ((al_wrap((32 + f)) if (f < 8) else (al_wrap((40 + f)) if (f < 16) else -1)) if al_truthy(fp_p) else (g if (g < 8) else -1)))
        return xav_a64_csp_param_ren(tail(ps), (g if (al_truthy(fp_p) or al_truthy(vec_p)) else al_wrap((g + 1))), (al_wrap((f + 1)) if (al_truthy(fp_p) or al_truthy(vec_p)) else f), (
            cons(cons(cons(sym("e"), slot), cons(sym("v"), xav_a64_csp_root(eqv, head(head(ps)), 16))), acc)
            if (slot >= 0)
            else acc
        ), eqv)

# Thread-context and Tier-2 stack words `(key . token)` of the overflow parameters `ps`: GPR parameters past the eighth
# travel in `[x28 + 512 + 8 eidx]` (xav-a64-csp-tc-key); `f64`/`f32` parameters past the sixteenth travel on the caller
# stack at `[x29 + 16 + 8*(f - 16)]`.
# local
def xav_a64_csp_param_tc(ps: list[Any], g: int, f: int, e: int, acc: list[Any], eqv: dict[Any, Any]) -> list[Any]:
    if (ps is None):
        return acc
    else:
        ty = tail(head(ps))
        fp_p = member(ty, ["f64", "f32"])
        vec_p = al_equal(ty, "vec")
        fpv = (fp_p if al_truthy(fp_p) else vec_p)
        over_tc = (None if al_truthy(fp_p) else (al_bool((f >= 8)) if al_truthy(vec_p) else al_bool((g >= 8))))
        tk = cons(sym("v"), xav_a64_csp_root(eqv, head(head(ps)), 16))
        acc1 = (cons(cons(al_wrap((16 + al_wrap((8 * al_wrap((f - 16)))))), tk), acc) if (al_truthy(fp_p) and (f >= 16)) else (cons(cons(xav_a64_csp_tc_key(al_wrap((512 + al_wrap((8 * e))))), tk), acc) if (al_truthy(over_tc) and (not al_truthy(vec_p))) else acc))
        return xav_a64_csp_param_tc(tail(ps), (g if al_truthy(fpv) else al_wrap((g + 1))), (al_wrap((f + 1)) if al_truthy(fpv) else f), (al_wrap((e + (2 if al_truthy(vec_p) else 1))) if al_truthy(over_tc) else e), acc1, eqv)

# The thread-context and caller incoming stack-argument words of frame map `fm` (a frame push or pop starts a new frame,
# while the thread context and caller Tier-2 stack-argument window `[x29 + 16 ..)` stay).
# local
def xav_a64_csp_tc_words(fm: dict[Any, Any]) -> dict[Any, Any]:
    return al_map_fold((lambda m, k, t1: (map_put(m, k, t1) if ((k >= 1000000) or (k >= 16)) else m)), {}, fm)

# Frame-map key of the thread-context word `[x28 + off]` of the extra-argument area (offsets 512 up to 8704; a call
# clobbers them), or -1.
# local
def xav_a64_csp_tc_key(off: int) -> int:
    if ((off >= 512) and (off < 8704) and al_num_eq((off & 7), 0)):
        return al_wrap((1000000 + off))
    else:
        return -1

# In-state of machine block `b`: the join of its predecessors' out-states (each renamed on an edge into the AIR block
# that `b` starts or lies in, xav-a64-csp-edge-ren: a pass may place a block's entry label, such as a shrink-wrapped
# loop header, inside its range), the entry state for block 0 (its parameter registers already holding the parameters' tokens,
# so a prologue spill of a parameter stores its token), nil while no predecessor has a state.
# local
def xav_a64_csp_in_state(b: int, cfg: list[Any], outs: dict[Any, Any], ax: list[Any], bstart: dict[Any, Any], v: list[Any]) -> Any:
    s = al_at(al_at(cfg, 0), b)
    e = al_at(al_at(cfg, 1), b)
    ov = al_at(ax, 2)
    tw = al_at(ov, s)
    bid = (bstart.get(s) if (s in bstart) else (bstart.get(e) if (al_num_eq(e, al_wrap((s + 1))) and al_eq(head(al_at(v, s)), sym("lbl")) and (e in bstart)) else (al_at(tw, 0) if vecp(tw) else -1)))
    return xav_list_fold(
        (lambda acc, p: (
            lambda o:
                (
                    acc
                    if (o is None)
                    else (
                        lambda o1:
                            (
                                lambda ps:
                                    (
                                        lambda pe:
                                            (
                                                lambda dup_lbl:
                                                    (
                                                        lambda ch:
                                                            (
                                                                lambda r0:
                                                                    (
                                                                        lambda r:
                                                                            (r if (acc is None) else xav_a64_csp_st_join(acc, r, al_at(ax, 8)))
                                                                    )((xav_a64_csp_edge_mov_sync(r0, v, cfg, p) if (bid >= 0) else r0))
                                                            )((
                                                                    xav_a64_csp_bad_sel_clob(
                                                                        o1,
                                                                        xav_a64_csp_rename_chain(o1, ch, al_at(ax, 8)),
                                                                        v,
                                                                        cfg,
                                                                        p,
                                                                        ch,
                                                                        al_at(ax, 8)
                                                                    )
                                                                    if pairp(ch)
                                                                    else o1
                                                                ))
                                                    )((
                                                            xav_a64_csp_edge_ren(ax, xav_a64_csp_edge_owner(cfg, ov, p, 4), bid, tw)
                                                            if ((bid >= 0) and (not al_truthy(dup_lbl)))
                                                            else None
                                                        ))
                                            )((
                                                    al_bool((s in bstart)) and
                                                    (
                                                        al_bool((not (ps in bstart))) and
                                                        (
                                                            al_bool(al_num_eq(pe, s)) and
                                                            (al_bool(al_num_eq(pe, al_wrap((ps + 1)))) and al_eq(head(al_at(v, ps)), sym("lbl")))
                                                        )
                                                    )
                                                ))
                                    )(al_at(al_at(cfg, 1), p))
                            )(al_at(al_at(cfg, 0), p))
                    )(xav_a64_csp_edge_refine(o, v, cfg, p, b, ax, bid))
                )
        )(al_map_get_or(outs, p, None))),
        (
            (
                lambda s0:
                    map_put(s0, 64, xav_list_fold((lambda m, kt: map_put(m, head(kt), tail(kt))), al_at(s0, 64), al_at(ax, 7)))
            )(xav_a64_csp_rename(xav_a64_csp_st_entry(), al_at(ax, 1), al_at(ax, 8)))
            if al_num_eq(b, 0)
            else None
        ),
        al_at(al_at(cfg, 4), b)
    )

# AIR owner of the edge leaving machine block `p`: the owner of its last instruction with one, else (a block of prologue
# code only, such as a shrink-wrap bridge pushing the frame) the edge owner of its single predecessor (`k` such steps at
# most), else nil (the prologue).
# local
def xav_a64_csp_edge_owner(cfg: list[Any], ov: list[Any], p: int, k: int) -> Any:
    o = xav_a64_csp_last_owner(ov, al_wrap((al_at(al_at(cfg, 1), p) - 1)), al_at(al_at(cfg, 0), p))
    ps = al_at(al_at(cfg, 4), p)
    if vecp(o):
        return o
    elif ((k > 0) and pairp(ps) and (tail(ps) is None)):
        return xav_a64_csp_edge_owner(cfg, ov, head(ps), al_wrap((k - 1)))
    else:
        return None

# The owner of the last instruction of ov[s, j] with an AIR owner, or nil.
# local
def xav_a64_csp_last_owner(ov: list[Any], j: int, s: int) -> Any:
    if (j < s):
        return None
    elif vecp(al_at(ov, j)):
        return al_at(ov, j)
    else:
        return xav_a64_csp_last_owner(ov, al_wrap((j - 1)), s)

# Apply a mid-block AIR edge rename from `j - 1` into AIR block `bid` at `j`, clobbering any wrong-operand `csel`.
# local
def xav_a64_csp_mid_ren(st: list[Any], v: list[Any], j: int, bid: int, ax: list[Any]) -> list[Any]:
    ch = xav_a64_csp_edge_ren(ax, al_at(al_at(ax, 2), al_wrap((j - 1))), bid, al_at(al_at(ax, 2), j))
    if pairp(ch):
        return xav_a64_csp_bad_sel_clob_ins(
            st,
            xav_a64_csp_rename_chain(st, ch, al_at(ax, 8)),
            al_at(v, al_wrap((j - 1))),
            ch,
            al_at(ax, 8)
        )
    else:
        return st

# Out-state of block `b` from in-state `st` (mid-block AIR block starts renamed from the previous owner, a wrong-operand
# `csel` before the start clobbered on both arms, including the `csneg` arm that renames after its step).
# local
def xav_a64_csp_run_blk(v: list[Any], j: int, e: int, st: list[Any], cx: list[Any], ax: list[Any], bstart: dict[Any, Any], s: int) -> list[Any]:
    if (j >= e):
        return st
    else:
        bid = (al_map_get_or(bstart, j, -1) if (j > s) else -1)
        ins = al_at(v, j)
        if ((bid >= 0) and al_eq(head(ins), sym("csneg"))):
            st1 = xav_a64_csp_step(st, ins, j, cx)
            ch = xav_a64_csp_edge_ren(ax, al_at(al_at(ax, 2), al_wrap((j - 1))), bid, al_at(al_at(ax, 2), j))
            st2 = xav_a64_csp_rename_chain(st1, ch, al_at(ax, 8))
            st3 = (
                xav_a64_csp_bad_sel_clob_ins(st1, st2, al_at(v, al_wrap((j - 1))), ch, al_at(ax, 8))
                if pairp(ch)
                else st2
            )
            return xav_a64_csp_run_blk(v, al_wrap((j + 1)), e, st3, cx, ax, bstart, s)
        else:
            st1 = (xav_a64_csp_mid_ren(st, v, j, bid, ax) if (bid >= 0) else st)
            return xav_a64_csp_run_blk(v, al_wrap((j + 1)), e, xav_a64_csp_step(st1, ins, j, cx), cx, ax, bstart, s)

# Sweep budget of the token fixpoint: far above the loop nesting depth plus the lattice height that bound the sweeps
# of a monotone run.
# local
def xav_a64_csp_fix_sweeps() -> int:
    return 4096

# Worklist fixpoint of block in/out states: `(vec ins outs)` (vectors over the blocks), nil when it needs more than
# `fuel` sweeps; blocks without a reaching predecessor get the unknown state (handler and address-taken entries) once
# the worklist drains. The states live in `bid -> state` maps and the pending blocks in a set swept in block order
# (the emission order, close to a reverse postorder), so each step costs no copy of the block table.
# local
def xav_a64_csp_fix(v: list[Any], cfg: list[Any], cx: list[Any], ax: list[Any], bstart: dict[Any, Any], wl: list[Any], ins: dict[Any, Any], outs: dict[Any, Any], fuel: int) -> Any:
    nb = al_len(al_at(cfg, 0))
    return xav_a64_csp_fix_run(v, cfg, cx, ax, bstart, xav_a64_csp_set_of(wl), 0, ins, outs, fuel, nb, 0)

# Set of the elements of `xs`.
# local
def xav_a64_csp_set_of(xs: list[Any]) -> dict[Any, Any]:
    return xav_list_fold((lambda m, x: map_put(m, x, True)), {}, xs)

# First pending block of `pend` in [b, nb), or -1.
# local
def xav_a64_csp_next_pend(pend: dict[Any, Any], b: int, nb: int) -> int:
    if (b >= nb):
        return -1
    elif (b in pend):
        return b
    else:
        return xav_a64_csp_next_pend(pend, al_wrap((b + 1)), nb)

# Sweep loop of xav-a64-csp-fix from block `c` over the pending set `pend`; `u0` is the first block that may still
# lack an in-state, `fuel` the sweeps left.
# local
def xav_a64_csp_fix_run(v: list[Any], cfg: list[Any], cx: list[Any], ax: list[Any], bstart: dict[Any, Any], pend: dict[Any, Any], c: int, ins: dict[Any, Any], outs: dict[Any, Any], fuel: int, nb: int, u0: int) -> Any:
    b = (-1 if al_num_eq(al_len(pend), 0) else xav_a64_csp_next_pend(pend, c, nb))
    if (fuel <= 0):
        return None
    elif ((b < 0) and (al_len(pend) > 0)):
        return xav_a64_csp_fix_run(v, cfg, cx, ax, bstart, pend, 0, ins, outs, al_wrap((fuel - 1)), nb, u0)
    elif (b < 0):
        u = xav_a64_csp_first_null(ins, u0, nb, v, cfg)
        if (u < 0):
            return [
                vec(*(xav_a64_csp_map_list(ins, al_wrap((nb - 1)), None, None))),
                vec(*(xav_a64_csp_map_list(outs, al_wrap((nb - 1)), None, None)))
            ]
        else:
            return xav_a64_csp_fix_run(v, cfg, cx, ax, bstart, map_put({}, u, True), u, map_put(ins, u, xav_a64_csp_st_unknown()), outs, fuel, nb, al_wrap((u + 1)))
    else:
        rest = map_del(pend, b)
        in0 = (
            al_map_get_or(ins, b, None)
            if ((b > 0) and (al_at(al_at(cfg, 4), b) is None))
            else xav_a64_csp_in_state(b, cfg, outs, ax, bstart, v)
        )
        if (in0 is None):
            return xav_a64_csp_fix_run(v, cfg, cx, ax, bstart, rest, b, ins, outs, fuel, nb, u0)
        else:
            o1 = xav_a64_csp_run_blk(v, al_at(al_at(cfg, 0), b), al_at(al_at(cfg, 1), b), in0, cx, ax, bstart, al_at(al_at(cfg, 0), b))
            o0 = al_map_get_or(outs, b, None)
            o = (o1 if (o0 is None) else xav_a64_csp_st_join(o0, o1, al_at(ax, 8)))
            if ((not (o0 is None)) and al_truthy(xav_a64_csp_st_eq_p(o, o0))):
                return xav_a64_csp_fix_run(v, cfg, cx, ax, bstart, rest, b, map_put(ins, b, in0), outs, fuel, nb, u0)
            else:
                return xav_a64_csp_fix_run(v, cfg, cx, ax, bstart, xav_list_fold((lambda m, s: map_put(m, s, True)), rest, al_at(al_at(cfg, 3), b)), b, map_put(ins, b, in0), map_put(outs, b, o), fuel, nb, u0)

# First block in [i, nb) of `ins` without an in-state that may still be entered (it begins with a label some operand or
# jump table names), or -1: a block nothing reaches (code a pass left behind an unconditional branch) gets no state
# and is never checked, since it never runs.
# local
def xav_a64_csp_first_null(ins: dict[Any, Any], i: int, nb: int, v: list[Any], cfg: list[Any]) -> int:
    if (i >= nb):
        return -1
    elif ((not (i in ins)) and
        (al_at(al_at(cfg, 4), i) is None) and
        al_truthy((
            lambda l0:
                (
                    al_eq(head(l0), sym("lbl")) and
                    (stringp(xav_i1(l0)) and al_bool((xav_i1(l0) in al_at(cfg, 5))))
                )
        )(al_at(v, al_at(al_at(cfg, 0), i))))):
        return i
    else:
        return xav_a64_csp_first_null(ins, al_wrap((i + 1)), nb, v, cfg)

# Slot of a register location name ("x3" -> 3, "d5" -> 37), or -1.
# local
def xav_a64_csp_loc_slot(s: str) -> int:
    rg = xav_a64_csp_reg(s)
    if (rg is None):
        return -1
    elif al_equal(head(rg), "x"):
        if (tail(rg) < 31):
            return tail(rg)
        else:
            return -1
    else:
        return al_wrap((32 + tail(rg)))

# `(kind . num)` of a register name ("x3" -> (x . 3), "d16" -> (d . 16)), or nil.
# local
def xav_a64_csp_reg(s: str) -> Any:
    if (al_len(s) < 2):
        return None
    else:
        k = al_sub(s, 0, 1)
        ds = al_sub(s, 1, al_len(s))
        if ((al_equal(k, "x") or al_equal(k, "d")) and
            (al_len(ds) <= 2) and
            al_truthy(xav_a64_csp_digits_p(ds, 0))):
            return cons(k, al_int(ds))
        else:
            return None

# True when `s` from `i` holds only decimal digits.
# local
def xav_a64_csp_digits_p(s: str, i: int) -> bool:
    if (i >= al_len(s)):
        return True
    elif ((al_at(s, i) >= 48) and (al_at(s, i) <= 57)):
        return xav_a64_csp_digits_p(s, al_wrap((i + 1)))
    else:
        return None

# Diagnostic for a store outside every prologue region at `i` (frame span `fs`, count `nn`) whose bytes touch the count
# header or the GC footprint, or nil: no store writes the header; a footprint store is an aligned 8-byte X store whose
# every footprint word receives nil, a `val` token or a value of unknown provenance, never a raw AIR value, a frame
# address or a clobbered register.
# local
def xav_a64_csp_body_store_err(st: list[Any], ins: list[Any], i: int, nn: int, fs: Any, vt: Any, vr: dict[Any, Any]) -> str | None:
    op = head(ins)
    if ((head(fs) < 0) and (tail(fs) > -8)):
        return ("@" + str(i) + ": store to the count header [x29 - 8] outside the prologue")
    elif (not ((nn > 0) and (head(fs) < -8) and (tail(fs) > al_wrap((-8 * al_wrap((nn + 1))))))):
        return None
    elif (not (al_truthy(xav_a64_csp_xstore_p(op)) and al_num_eq((al_wrap((0 - head(fs))) & 7), 0))):
        return ("@" + str(i) + ": " + str(op) + " writes a raw, partial or misaligned word into the GC slot footprint")
    else:
        bad = xav_list_fold(
            (lambda acc, w: (
                acc
                if ((not (acc is None)) or (not al_truthy(xav_a64_csp_in_fp_p(head(w), nn))))
                else xav_a64_csp_gc_word_bad(tail(w), vt, vr)
            )),
            None,
            xav_a64_csp_xstore_words(st, ins, head(fs))
        )
        if (bad is None):
            return None
        else:
            return ("@" + str(i) + ": " + str(op) + " stores " + bad + " into a GC slot")

# `(off . token)` words an aligned X store `ins` of span start `lo` writes.
# local
def xav_a64_csp_xstore_words(st: list[Any], ins: list[Any], lo: int) -> list[Any]:
    if al_eq(head(ins), sym("stp-off")):
        return [
            cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), None)),
            cons(al_wrap((lo + 8)), xav_a64_csp_gtok(st, xav_i2(ins), None))
        ]
    else:
        return [cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), None))]

# Description of a token no GC slot may hold, or nil. A GC slot word is nil or a fixnum constant (low 3 bits clear),
# the token of a `val` value (strong or weak, by its identity class, xav-a64-csp-val-roots), or a `b1` value (0, or 1,
# whose tag-1 word points into page 0, outside every heap, so the collector skips it); any other token (a raw `i64`,
# `ptr`, `f64` or vector value, a frame address, a fresh or unknown word, an entry or clobbered register, a raw
# constant) is rejected. An AIR-free dump (`vt` nil) has no value tokens: only constants, frame addresses and
# clobbered registers are judged.
# local
def xav_a64_csp_gc_word_bad(x, vt, vr: dict[Any, Any]) -> str | None:
    ty = (
        al_map_get_or(vt, head(xav_a64_csp_tnames(x)), "?")
        if (pairp(xav_a64_csp_tnames(x)) and mapp(vt))
        else ""
    )
    if al_truthy(xav_a64_csp_frame_tok_p(x)):
        return "a frame address"
    elif al_eq(x, sym("clob")):
        return "a clobbered register"
    elif (al_eq(x, sym("gcok")) or
        al_eq(x, sym("fxk")) or
        al_eq(x, sym("tag0")) or
        al_eq(x, sym("eroot"))):
        return None
    elif (pairp(x) and al_eq(head(x), sym("f0"))):
        return None
    elif (pairp(x) and al_eq(head(x), sym("e")) and (tail(x) >= 19) and (tail(x) <= 22)):
        return None
    elif (pairp(x) and al_eq(head(x), sym("csel"))):
        return al_or(
            xav_a64_csp_gc_word_bad(nth(1, x), vt, vr),
            lambda: xav_a64_csp_gc_word_bad(nth(2, x), vt, vr)
        )
    elif (pairp(x) and al_eq(head(x), sym("k"))):
        if (al_num_eq(tail(x), 7) or al_num_eq(tail(x), 15) or al_num_eq((tail(x) & 7), 0)):
            return None
        else:
            return ("the raw constant " + str(tail(x)))
    elif (not mapp(vt)):
        return None
    elif pairp(xav_a64_csp_tnames(x)):
        if al_truthy(xav_list_fold(
            (lambda acc, nm: (
                acc
                if al_truthy(acc)
                else al_or(member(al_map_get_or(vt, nm, "?"), ["val", "b1"]), lambda: al_bool((nm in vr)))
            )),
            None,
            xav_a64_csp_tnames(x)
        )):
            return None
        else:
            return ("the raw " + ty + " value " + head(xav_a64_csp_tnames(x)))
    else:
        return ("a word of unproven type " + str(x))

# True when a register of `regs` or a frame word of `st` admitted by `ok-w` holds a token naming `name`.
# local
def xav_a64_csp_held_p(st: list[Any], name: str, regs: list[Any], ok_w: Callable[[int], bool]) -> bool:
    return al_or(
        xav_list_fold(
            (lambda acc, r: (acc if al_truthy(acc) else xav_a64_csp_tok_has_p(al_at(st, r), name))),
            None,
            regs
        ),
        lambda: al_map_fold((lambda acc, k, t1: (acc if al_truthy(acc) else (ok_w(k) if al_truthy(xav_a64_csp_tok_has_p(t1, name)) else None))), None, al_at(st, 64))
    )

# Register slot lists of xav-a64-csp-held-p: every slot, the root registers, the raw callee-saved ones.
# local
def xav_a64_csp_all_slots(r: int, acc: list[Any]) -> list[Any]:
    if (r < 0):
        return acc
    else:
        return xav_a64_csp_all_slots(al_wrap((r - 1)), (acc if al_num_eq(r, 31) else cons(r, acc)))

# A-CSP-2/3: diagnostic for the values `L(c)` (`(name . type)`) at a safepoint call `j` (pre-state `st`), or nil: no
# `ptr` or vector is live across it (P1); every `val` of `L(c)` that some location holds by name is held in a root
# register `x19..x22` or a counted GC slot (never only in a raw callee-saved register, a raw slot or a caller-saved
# register). The call's token semantics then make every other copy, and every GC-relevant word of unknown name outside
# the roots (`gcok`), stale, so no later instruction may read them (xav-a64-csp-stale).
# local
def xav_a64_csp_r1_err(st: list[Any], j: int, lc: list[Any], nn: int, pl: dict[Any, Any], gcs: dict[Any, Any], fp: dict[Any, Any]) -> str | None:
    return al_or(
        xav_list_fold(
            (lambda acc, nt: (
                lambda sl:
                    (acc if (not (acc is None)) else (("@" + str(j) + ": " + tail(nt) + " value " + head(nt) + " is live across a cold safepoint") if al_truthy(member(tail(nt), ["ptr", "vec"])) else (("@" + str(j) + ": val " + head(nt) + " live across a cold safepoint is in no root register or GC slot") if (al_equal(tail(nt), "val") and
                        (al_truthy(xav_a64_csp_held_p(st, head(nt), xav_a64_csp_all_slots(63, None), (lambda k: True))) or
                            ((head(nt) in fp) and
                                (sl >= 19) and
                                (sl <= 22) and
                                (not al_truthy(xav_a64_csp_gc_safe_p(al_at(st, sl), gcs))))) and
                        (not al_truthy(xav_a64_csp_held_p(st, head(nt), [19, 20, 21, 22], (lambda k: xav_a64_csp_in_fp_p(k, nn)))))) else None)))
            )(al_map_get_or(pl, head(nt), -1))),
            None,
            lc
        ),
        lambda: None
    )

# A-CSP-5: diagnostic for a value of `names` whose token no register or frame word holds at `j`, or nil.
# local
def xav_a64_csp_avail_err(st: list[Any], j: int, names: list[Any]) -> str | None:
    return xav_list_fold(
        (lambda acc, nm: (acc if (not (acc is None)) else (None if al_truthy(xav_a64_csp_held_p(st, nm, xav_a64_csp_all_slots(63, None), (lambda k: True))) else ("@" + str(j) + ": AIR value " + nm + " used after a cold safepoint is no longer held anywhere (missing or wrong" + " reload)")))),
        None,
        names
    )

# Address-index mask of a frame store `ins` (the stored registers themselves may hold anything: a store of a clobbered
# register into the frame is caught where its word is used, the GC footprint rejecting it outright).
# local
def xav_a64_csp_store_src_mask(ins: list[Any]) -> int:
    d = xav_a64_dyn_index(ins)
    if (al_truthy(fixnump(d)) and (d >= 0) and (d < 31)):
        return xav_bit(d)
    else:
        return 0

# Diagnostic for a read of a clobbered or stale register by `ins` at `j` (pre-state `st`), or nil: a value source of a
# computation, compare, branch or call, an address base, or the stored register of any store outside the x29 frame
# (only a frame store's token travels into a word the checks follow). A push through `sp` of a clobbered scratch
# register (the Typed Alien-S `l.cas` lowering) is exempt only in an AIR-free dump (`air-p` nil).
# local
def xav_a64_csp_clob_read_err(st: list[Any], ins: list[Any], j: int, air_p: bool, v: list[Any]) -> str | None:
    ss = xav_a64_csp_store_span(ins)
    frame_p = (
        pairp(ss) and
        (
            pairp(xav_a64_csp_gtok(st, head(ss), True)) and
            al_eq(head(xav_a64_csp_gtok(st, head(ss), True)), sym("f"))
        )
    )
    gm0 = (xav_a64_csp_gpr_reads(ins) | ((xav_bit(30) | al_wrap((127 << 19))) if al_eq(head(ins), sym("ret")) else 0))
    gm = ((xav_a64_csp_store_src_mask(ins) | (xav_bit(head(ss)) if (head(ss) < 31) else 0)) if al_truthy(frame_p) else (0 if ((not al_truthy(air_p)) and al_truthy(xav_a64_csp_sp_push_p(ins))) else (0 if al_truthy(xav_a64_csp_far_x16_save_p(v, j)) else gm0)))
    fm = (0 if al_truthy(frame_p) else xav_a64_csp_fp_reads(ins))
    g = xav_a64_csp_first_clob(st, gm, 0, 31, 0)
    f = xav_a64_csp_first_clob(st, fm, 0, 32, 32)
    if (g >= 0):
        return ("@" + str(j) + ": x" + str(g) + " read after a call clobbered it (live across the call or a label)")
    elif (f >= 0):
        return ("@" + str(j) + ": d" + str(f) + " read after a call clobbered it")
    elif (xav_a64_csp_first_stale(st, gm, 0, 31, 0) >= 0):
        return ("@" + str(j) + ": x" + str(xav_a64_csp_first_stale(st, gm, 0, 31, 0)) + " read after a safepoint left it stale (a GC word outside the roots)")
    elif (xav_a64_csp_first_stale(st, fm, 0, 32, 32) >= 0):
        return ("@" + str(j) + ": d" + str(xav_a64_csp_first_stale(st, fm, 0, 32, 32)) + " read after a safepoint left it stale (a GC word outside the roots)")
    else:
        return None

# True for an X store or pair store through `sp` (a register push below the frame, as the Typed Alien-S `l.cas`
# lowering saves its scratch registers): the pushed registers' values travel into the stack, not into a computation.
# local
def xav_a64_csp_sp_push_p(ins: list[Any]) -> bool:
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("stp-pre")) or al_equal(__xar_case_k, sym("stp-off")):
        return al_equal(xav_i3(ins), 31)
    elif al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("str-pre")):
        return al_equal(xav_i2(ins), 31)
    else:
        return None

# First register `r < lim` of mask `m` whose slot `base + r` is stale (a GC word a safepoint left outside the roots),
# or -1.
# local
def xav_a64_csp_first_stale(st: list[Any], m: int, r: int, lim: int, base: int) -> int:
    if ((r >= lim) or al_num_eq(m, 0)):
        return -1
    elif ((not al_num_eq((m & xav_bit(r)), 0)) and al_eq(al_at(st, al_wrap((base + r))), sym("stale"))):
        return r
    else:
        return xav_a64_csp_first_stale(st, m, al_wrap((r + 1)), lim, base)

# First register `r < lim` of mask `m` whose slot `base + r` is clobbered, or -1.
# local
def xav_a64_csp_first_clob(st: list[Any], m: int, r: int, lim: int, base: int) -> int:
    if ((r >= lim) or al_num_eq(m, 0)):
        return -1
    elif ((not al_num_eq((m & xav_bit(r)), 0)) and al_eq(al_at(st, al_wrap((base + r))), sym("clob"))):
        return r
    else:
        return xav_a64_csp_first_clob(st, m, al_wrap((r + 1)), lim, base)

# Diagnostic for instruction `ins` at `j` in pre-state `st`, or nil (`k` = `(vec nn pro-map v vt watch gc-names)`, `vt`
# nil for an AIR-free dump): clobbered reads, stores through an unknown x29-derived address, prologue and body
# footprint stores, loads of a frame word below x29 that no path to the load wrote (GC or raw slot), and the root and
# availability watches of the safepoint calls.
# local
def xav_a64_csp_ins_err(st: list[Any], ins: list[Any], j: int, k: list[Any]) -> str | None:
    nn = al_at(k, 0)
    ss = xav_a64_csp_store_span(ins)
    bt = (xav_a64_csp_gtok(st, head(ss), True) if pairp(ss) else None)
    fs = (
        cons(al_wrap((tail(bt) + head(tail(ss)))), al_wrap((tail(bt) + tail(tail(ss)))))
        if (pairp(bt) and al_eq(head(bt), sym("f")))
        else None
    )
    ls = (None if pairp(ss) else xav_a64_csp_load_span(ins))
    lt = (xav_a64_csp_gtok(st, head(ls), True) if pairp(ls) else None)
    lw = (al_wrap((tail(lt) + head(tail(ls)))) if (pairp(lt) and al_eq(head(lt), sym("f"))) else None)
    pro = al_at(al_at(k, 1), j)
    return al_or(
        xav_a64_csp_clob_read_err(st, ins, j, al_bool((not (al_at(k, 3) is None))), al_at(k, 2)),
        lambda: al_or(
            xav_a64_csp_dyn_addr_err(st, ins, j),
            lambda: al_or(
                xav_a64_csp_pp_err(st, ins, j, nn),
                lambda: al_or(
                    (("@" + str(j) + ": store through an x29-derived register of unknown offset") if (al_eq(bt, sym("fpu")) and (not al_truthy(xav_a64_csp_far_x16_save_p(al_at(k, 2), j)))) else (("@" + str(j) + ": load through an x29-derived register of unknown offset") if (al_eq(lt, sym("fpu")) and (not al_truthy(xav_a64_csp_far_x16_reload_p(al_at(k, 2), j)))) else (("@" + str(j) + ": load through a thread-context register of unknown offset") if al_eq(lt, sym("tcu")) else (xav_a64_csp_pro_store_err(al_at(k, 2), pro, j, nn, fs) if (pairp(fs) and (pro >= 0)) else (xav_a64_csp_body_store_err(st, ins, j, nn, fs, al_at(k, 3), al_at(k, 5)) if pairp(fs) else (("@" + str(j) + ": load of " + ("a GC" if al_truthy(xav_a64_csp_in_fp_p(lw, nn)) else "a raw") + " frame slot [x29 - " + str(al_wrap((0 - lw))) + "] that no store on some path to it writes") if (al_truthy(fixnump(lw)) and
                        (lw < 0) and
                        al_eq(al_map_get_or(al_at(st, 64), lw, al_at(st, 65)), sym("undef"))) else None)))))),
                    lambda: xav_list_fold(
                        (lambda acc, w: (acc if (not (acc is None)) else (xav_a64_csp_r1_err(st, j, tail(w), nn, al_at(k, 6), al_at(k, 5), al_at(k, 7)) if al_eq(head(w), sym("r1")) else xav_a64_csp_avail_err(st, j, tail(w))))),
                        None,
                        al_map_get_or(al_at(k, 4), j, None)
                    )
                )
            )
        )
    )

# Check pass over blocks [b, nb) from their fixpoint in-states: the first diagnostic, or nil; records the x29 frame
# span of every store and load on `spans` (`j -> (lo . hi)` / `j -> (lo . w)`).
# local
def xav_a64_csp_check_blks(v: list[Any], cfg: list[Any], ins_v: list[Any], cx: list[Any], ax: list[Any], bstart: dict[Any, Any], k: list[Any], b: int, nb: int) -> str | None:
    if (b >= nb):
        return None
    else:
        st = al_at(ins_v, b)
        if (st is None):
            return xav_a64_csp_check_blks(v, cfg, ins_v, cx, ax, bstart, k, al_wrap((b + 1)), nb)
        else:
            e = xav_a64_csp_check_run(v, al_at(al_at(cfg, 0), b), al_at(al_at(cfg, 1), b), st, cx, ax, bstart, k, al_at(al_at(cfg, 0), b))
            if (not (e is None)):
                return e
            else:
                return xav_a64_csp_check_blks(v, cfg, ins_v, cx, ax, bstart, k, al_wrap((b + 1)), nb)

# xav-a64-csp-check-blks over one block's instructions v[j, e) (block start `s`): each instruction's pre-state checks,
# then the post-instruction availability watches of xav-a64-csp-watches on its post-state.
# local
def xav_a64_csp_check_run(v: list[Any], j: int, e: int, st: list[Any], cx: list[Any], ax: list[Any], bstart: dict[Any, Any], k: list[Any], s: int) -> str | None:
    if (j >= e):
        return None
    else:
        bid = (al_map_get_or(bstart, j, -1) if (j > s) else -1)
        st1 = (xav_a64_csp_mid_ren(st, v, j, bid, ax) if (bid >= 0) else st)
        err = xav_a64_csp_ins_err(st1, al_at(v, j), j, k)
        st2 = (xav_a64_csp_step(st1, al_at(v, j), j, cx) if (err is None) else st1)
        pw = (al_map_get_or(al_at(k, 4), al_wrap((-2 - j)), None) if (err is None) else None)
        err2 = (
            None
            if (pw is None)
            else xav_list_fold(
                (lambda acc, w: (xav_a64_csp_avail_err(st2, j, tail(w)) if (acc is None) else acc)),
                None,
                pw
            )
        )
        if (not (err is None)):
            return err
        elif (not (err2 is None)):
            return err2
        else:
            return xav_a64_csp_check_run(v, al_wrap((j + 1)), e, st2, cx, ax, bstart, k, s)

# Straight-line x29 span vectors of `v`: `(vec stores loads)` with `stores[j] = (lo . hi)` and `loads[j] = (lo . w)`
# for frame accesses through x29 or an adjacent x29-derived address register (xav-a64-csp-xb-step, reset at labels).
# local
def xav_a64_csp_spans(v: list[Any], j: int, n: int, xb: Any, kb: Any, sa: list[Any], la: list[Any]) -> list[Any]:
    if (j >= n):
        return [vec(*reverse(sa)), vec(*reverse(la))]
    else:
        ins = al_at(v, j)
        fs = xav_a64_csp_fspan(ins, xb)
        ls = xav_a64_csp_load_span(ins)
        lb = (xav_a64_csp_fb(head(ls), xb) if pairp(ls) else None)
        lsp = (cons(al_wrap((lb + head(tail(ls)))), tail(tail(ls))) if al_truthy(fixnump(lb)) else None)
        lbl_p = al_eq(head(ins), sym("lbl"))
        return xav_a64_csp_spans(v, al_wrap((j + 1)), n, (None if al_truthy(lbl_p) else xav_a64_csp_xb_step(ins, xb, kb)), (None if al_truthy(lbl_p) else xav_a64_csp_kb_step(ins, kb)), cons((fs if pairp(fs) else None), sa), cons(lsp, la))

# True for a multi-value receiver label or branch (`.Lmvsng_`, `.Lmvdon_`, `.Lmv8n_`), which a site scan walks across.
# local
def xav_a64_csp_mv_cut_p(ins: list[Any]) -> bool:
    l = (xav_i1(ins) if al_eq(head(ins), sym("lbl")) else xav_a64_csp_br_tgt(ins))
    return (
        al_or(
            xav_str_starts_with_p(l, ".Lmvsng_"),
            lambda: al_or(xav_str_starts_with_p(l, ".Lmvdon_"), lambda: xav_str_starts_with_p(l, ".Lmv8n_"))
        )
        if stringp(l)
        else None
    )

# True for an instruction that ends a site scan: a cut other than a multi-value receiver label or branch, or an
# epilogue callee-saved restore `(ldp-off 20 19 29 -3)`.
# local
def xav_a64_csp_site_cut_p(ins: list[Any]) -> bool:
    return al_or(
        (
            al_bool((not al_truthy(xav_a64_csp_mv_cut_p(ins))))
            if al_truthy(xav_a64_csp_cut_p(ins))
            else None
        ),
        lambda: al_equal(ins, [sym("ldp-off"), 20, 19, 29, -3])
    )

# True for a caller-saved register a cold-safepoint plan may hold (`x0..x15`, `d0..d7`, `d16..d31`).
# local
def xav_a64_csp_cs_reg_p(rg: Any) -> bool:
    return (
        (
            (
                (
                    al_bool((tail(rg) <= 15))
                    if al_equal(head(rg), "x")
                    else (al_bool((tail(rg) <= 31)) and (al_bool((tail(rg) <= 7)) or al_bool((tail(rg) >= 16))))
                )
                if (tail(rg) >= 0)
                else None
            )
            if al_truthy(fixnump(tail(rg)))
            else None
        )
        if pairp(rg)
        else None
    )

# `(rg off)` entries of the 8-byte caller-saved register frame access at `j` (`ld-p`: loads, else stores), from the
# span vectors `sp`.
# local
def xav_a64_csp_acc_ents(v: list[Any], sp: list[Any], j: int, ld_p: bool) -> list[Any]:
    ins = al_at(v, j)
    op = head(ins)
    s = (al_at(al_at(sp, 1), j) if al_truthy(ld_p) else al_at(al_at(sp, 0), j))
    lo = (head(s) if pairp(s) else 0)
    raw = (None if (not pairp(s)) else ([[cons("x", xav_i1(ins)), lo]] if al_truthy(member(op, ([sym("ldur-x"), sym("ldr-x")] if al_truthy(ld_p) else [sym("stur-x"), sym("str-x")]))) else ([[cons("d", xav_i1(ins)), lo]] if al_truthy(member(op, ([sym("ldur-d"), sym("ldr-d")] if al_truthy(ld_p) else [sym("stur-d"), sym("str-d")]))) else ([[cons("x", xav_i1(ins)), lo], [cons("x", xav_i2(ins)), al_wrap((lo + 8))]] if al_eq(op, (sym("ldp-off") if al_truthy(ld_p) else sym("stp-off"))) else ([[cons("d", xav_i1(ins)), lo], [cons("d", xav_i2(ins)), al_wrap((lo + 8))]] if al_eq(op, (sym("ldp-d-off") if al_truthy(ld_p) else sym("stp-d-off"))) else None)))))
    return xav_list_fold(
        (lambda acc, e: (cons(e, acc) if al_truthy(xav_a64_csp_cs_reg_p(nth(0, e))) else acc)),
        None,
        raw
    )

# First index of the run containing `k` (just after the previous site cut).
# local
def xav_a64_csp_run_start(v: list[Any], k: int) -> int:
    if ((k < 0) or al_truthy(xav_a64_csp_site_cut_p(al_at(v, k)))):
        return al_wrap((k + 1))
    else:
        return xav_a64_csp_run_start(v, al_wrap((k - 1)))

# First index at or after `i` ending the site scan (a site cut), or `n`.
# local
def xav_a64_csp_run_end(v: list[Any], i: int, n: int) -> int:
    if (i >= n):
        return n
    elif al_truthy(xav_a64_csp_site_cut_p(al_at(v, i))):
        return i
    else:
        return xav_a64_csp_run_end(v, al_wrap((i + 1)), n)

# True when the span `s` (`(lo . hi)` or `(lo . w)` when `w-p`) overlaps the word `[off, off + 8)`.
# local
def xav_a64_csp_span_hits_p(s, off: int, w_p: bool) -> bool:
    return (
        pairp(s) and
        (
            al_bool((head(s) < al_wrap((off + 8)))) and
            al_bool(((al_wrap((head(s) + tail(s))) if al_truthy(w_p) else tail(s)) > off))
        )
    )

# Index of the last store to the word `off` in v[s, j], or -1 (scanning back from `j`).
# local
def xav_a64_csp_last_store(sp: list[Any], j: int, s: int, off: int) -> int:
    if (j < s):
        return -1
    elif al_truthy(xav_a64_csp_span_hits_p(al_at(al_at(sp, 0), j), off, None)):
        return j
    else:
        return xav_a64_csp_last_store(sp, al_wrap((j - 1)), s, off)

# True when no load in v(i, k) reads the word `off`.
# local
def xav_a64_csp_no_load_p(sp: list[Any], i: int, k: int, off: int) -> bool:
    if (i >= k):
        return True
    elif al_truthy(xav_a64_csp_span_hits_p(al_at(al_at(sp, 1), i), off, True)):
        return None
    else:
        return xav_a64_csp_no_load_p(sp, al_wrap((i + 1)), k, off)

# Index of the first instruction from `j` in its site scan that loads (`any-p`) or stores the word `off`, or -1.
# local
def xav_a64_csp_first_touch(v: list[Any], sp: list[Any], j: int, n: int, off: int, any_p: bool) -> int:
    if ((j >= n) or al_truthy(xav_a64_csp_site_cut_p(al_at(v, j)))):
        return -1
    elif ((al_truthy(any_p) and al_truthy(xav_a64_csp_span_hits_p(al_at(al_at(sp, 1), j), off, True))) or
        al_truthy(xav_a64_csp_span_hits_p(al_at(al_at(sp, 0), j), off, None))):
        return j
    else:
        return xav_a64_csp_first_touch(v, sp, al_wrap((j + 1)), n, off, any_p)

# Register stored to the frame word `off` by the X store at `j` (single or either half of a pair), or -1.
# local
def xav_a64_csp_word_src(v: list[Any], sp: list[Any], j: int, off: int) -> int:
    ins = al_at(v, j)
    s = al_at(al_at(sp, 0), j)
    if (not pairp(s)):
        return -1
    elif (al_truthy(member(head(ins), [sym("stur-x"), sym("str-x")])) and al_num_eq(head(s), off)):
        return xav_i1(ins)
    elif (al_eq(head(ins), sym("stp-off")) and al_num_eq(head(s), off)):
        return xav_i1(ins)
    elif (al_eq(head(ins), sym("stp-off")) and al_num_eq(al_wrap((head(s) + 8)), off)):
        return xav_i2(ins)
    else:
        return -1

# True when GPR `r` holds nil at the scrub store after `lo`: scanning back from `j`, a `(movz r 7 0)` comes before any
# instruction other than a store or a frame address computation that names `r`.
# local
def xav_a64_csp_nil_src_p(v: list[Any], j: int, lo: int, r: int) -> bool:
    if (j <= lo):
        return None
    elif al_equal(al_at(v, j), [sym("movz"), r, 7, 0]):
        return True
    elif pairp(xav_a64_csp_store_span(al_at(v, j))):
        return xav_a64_csp_nil_src_p(v, al_wrap((j - 1)), lo, r)
    elif (not al_num_eq((xav_a64_gpr_write_mask(al_at(v, j)) & xav_bit(r)), 0)):
        return None
    else:
        return xav_a64_csp_nil_src_p(v, al_wrap((j - 1)), lo, r)

# Reload index of save entry `e` = `(rg off)` of the `bl` at `k` (run start `s`), or -1 when it is no save/reload pair:
# the word's last store before the call is the save of `rg` and no load reads it before the call, and the first access
# after the call is the reload of `rg`.
# local
def xav_a64_csp_save_reload(v: list[Any], sp: list[Any], k: int, s: int, e: list[Any]) -> int:
    off = nth(1, e)
    si = xav_a64_csp_last_store(sp, al_wrap((k - 1)), s, off)
    ri = (
        xav_a64_csp_first_touch(v, sp, al_wrap((k + 1)), al_len(v), off, True)
        if ((si >= 0) and
            (not (member(e, xav_a64_csp_acc_ents(v, sp, si, None)) is None)) and
            al_truthy(xav_a64_csp_no_load_p(sp, al_wrap((si + 1)), k, off)))
        else -1
    )
    if ((ri >= 0) and (not (member(e, xav_a64_csp_acc_ents(v, sp, ri, True)) is None))):
        return ri
    else:
        return -1

# True when the GC slot `off` reloaded at `ri` is next stored with the nil scrub from `x16` / `x17` (set to nil after the
# call at `k`).
# local
def xav_a64_csp_scrubbed_p(v: list[Any], sp: list[Any], ri: int, off: int, k: int) -> bool:
    sc = xav_a64_csp_first_touch(v, sp, al_wrap((ri + 1)), al_len(v), off, None)
    return (
        (
            lambda r:
                (
                    xav_a64_csp_nil_src_p(v, al_wrap((sc - 1)), k, r)
                    if (al_num_eq(r, 16) or al_num_eq(r, 17))
                    else None
                )
        )(xav_a64_csp_word_src(v, sp, sc, off))
        if (sc >= 0)
        else None
    )

# Class of a plan entry: `fp` for a D register, `val` for a GC slot, `raw` otherwise.
# local
def xav_a64_csp_class(rg: Any, off: int, nn: int) -> str:
    if al_equal(head(rg), "d"):
        return "fp"
    elif al_truthy(xav_a64_csp_in_fp_p(off, nn)):
        return "val"
    else:
        return "raw"

# `(plan . unscrubbed)` of the `bl` at `k`: the save/reload pairs of caller-saved registers in its run (GC slots
# only when scrubbed with nil after the reload) as `(rg class off)`, and the GC slot pairs left unscrubbed.
def xav_a64_csp_recognize(v: list[Any], sp: list[Any], k: int, nn: int) -> Any:
    s = xav_a64_csp_run_start(v, al_wrap((k - 1)))
    ss = xav_list_fold(
        (lambda acc, j: append(xav_a64_csp_acc_ents(v, sp, j, None), acc)),
        None,
        xav_a64_csp_range(s, k, None)
    )
    return xav_list_fold(
        (lambda acc, e: (
            lambda cls:
                (
                    lambda ent:
                        (
                            lambda ri:
                                (acc if (ri < 0) else (cons(cons(ent, head(acc)), tail(acc)) if ((not al_equal(cls, "val")) or al_truthy(xav_a64_csp_scrubbed_p(v, sp, ri, nth(1, e), k))) else cons(head(acc), cons(ent, tail(acc)))))
                        )((-1 if al_truthy(member(ent, head(acc))) else xav_a64_csp_save_reload(v, sp, k, s, e)))
                )([nth(0, e), cls, nth(1, e)])
        )(xav_a64_csp_class(nth(0, e), nth(1, e), nn))),
        cons(None, None),
        ss
    )

# Indices [s, e) as a list.
# local
def xav_a64_csp_range(s: int, e: int, acc: list[Any]) -> list[Any]:
    if (s >= e):
        return reverse(acc)
    else:
        return xav_a64_csp_range(al_wrap((s + 1)), e, cons(s, acc))

# True when the entry lists `a` and `b` hold the same members.
# local
def xav_a64_csp_set_eq_p(a: list[Any], b: list[Any]) -> bool:
    return (
        xav_list_fold(
            (lambda ok, x: (al_bool((not (member(x, b) is None))) if al_truthy(ok) else None)),
            True,
            a
        )
        if al_num_eq(xav_list_len(a), xav_list_len(b))
        else None
    )

# True when `ins` writes plan register `rg`.
# local
def xav_a64_csp_writes_p(ins: list[Any], rg: Any) -> bool:
    if al_equal(head(rg), "x"):
        return al_bool((not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(tail(rg))), 0)))
    else:
        return al_or(
            member(head(ins), [sym("bl"), sym("blr")]),
            lambda: al_bool((not al_num_eq((xav_a64_fp_dest_mask(ins) & xav_bit(tail(rg))), 0)))
        )

# A-CSP-5: between the call at `k` and the reload at `ri`, a saved register (an ABI result register `x0..x7` / `d0..d7`
# included: a result is captured by reading it, never by writing the saved register) is never written, except by the
# far-offset address `sub Xr, x29, #k` of its own `ldr Xr, [Xr]` reload.
# local
def xav_a64_csp_reload_err(v: list[Any], j: int, ri: int, rg: Any) -> str | None:
    if (j >= ri):
        return None
    elif (al_equal(head(rg), "x") and
        al_equal(xav_i2(al_at(v, ri)), tail(rg)) and
        al_truthy(xav_a64_csp_addr_chain_p(v, j, ri, tail(rg)))):
        return None
    elif (al_equal(head(rg), "x") and
        (tail(rg) >= 1) and
        (tail(rg) <= 7) and
        al_equal(al_at(v, j), [sym("csel"), tail(rg), tail(rg), 16, "gt"]) and
        (j > 0) and
        al_eq(head(al_at(v, al_wrap((j - 1)))), sym("ccmp-i"))):
        return xav_a64_csp_reload_err(v, al_wrap((j + 1)), ri, rg)
    elif al_truthy(xav_a64_csp_writes_p(al_at(v, j), rg)):
        return ("@" + str(j) + ": saved " + head(rg) + str(tail(rg)) + " written between the call and its reload")
    else:
        return xav_a64_csp_reload_err(v, al_wrap((j + 1)), ri, rg)

# True when v[j, ri) is the far-offset address chain of register `r` for its reload at `ri`: immediate adds and
# subtracts into `r`, the first from x29, the others from `r`.
# local
def xav_a64_csp_addr_chain_p(v: list[Any], j: int, ri: int, r: int) -> bool:
    if (j >= ri):
        return True
    elif al_truthy((
        lambda ins:
            (
                (al_equal(xav_i1(ins), r) and (al_equal(xav_i2(ins), 29) or al_equal(xav_i2(ins), r)))
                if al_truthy(member(head(ins), [sym("sub-i"), sym("sub-i12"), sym("add-i"), sym("add-i12")]))
                else None
            )
    )(al_at(v, j))):
        return xav_a64_csp_addr_chain_p(v, al_wrap((j + 1)), ri, r)
    else:
        return None

# All per-entry site rules for the plan `ents` of the `bl` at `k` (`nn` the counted slot count): the save area matches
# the class and no saved register is overwritten before its reload.
# local
def xav_a64_csp_site_ents_err(v: list[Any], sp: list[Any], k: int, ents: list[Any], nn: int) -> str | None:
    if (ents is None):
        return None
    else:
        e = head(ents)
        off = nth(2, e)
        val_p = al_equal(nth(1, e), "val")
        s = xav_a64_csp_run_start(v, al_wrap((k - 1)))
        ri = xav_a64_csp_save_reload(v, sp, k, s, [nth(0, e), off])
        area_ok = (
            xav_a64_csp_in_fp_p(off, nn)
            if al_truthy(val_p)
            else al_bool((al_wrap((off + 8)) <= al_wrap((-8 * al_wrap((nn + 1))))))
        )
        re = (
            xav_a64_csp_reload_err(v, al_wrap((k + 1)), ri, nth(0, e))
            if (al_truthy(area_ok) and (ri >= 0))
            else None
        )
        if (not al_truthy(area_ok)):
            return ("plan entry " + str(e) + " save slot does not match its class")
        elif (ri < 0):
            return ("plan entry " + str(e) + " is not saved and reloaded around its call")
        elif (not (re is None)):
            return re
        else:
            return xav_a64_csp_site_ents_err(v, sp, k, tail(ents), nn)

# Normalized `(rg class off)` of a parsed plan entry, or nil when its register name is invalid.
# local
def xav_a64_csp_norm_ent(e: list[Any]) -> Any:
    rg = xav_a64_csp_reg(nth(0, e))
    if (rg is None):
        return None
    else:
        return [rg, xav_a64_csp_atom(nth(1, e)), nth(2, e)]

# Map `idx -> normalized plan` of the claimed sites, or a diagnostic (duplicate index, bad register name).
# local
def xav_a64_csp_sites_map(sites: Any, m: dict[Any, Any]) -> Any:
    if (sites is None):
        return m
    else:
        s = head(sites)
        pl = xav_list_fold(
            (lambda acc, e: (
                "bad"
                if (stringp(acc) or (xav_a64_csp_norm_ent(e) is None))
                else cons(xav_a64_csp_norm_ent(e), acc)
            )),
            None,
            tail(nth(2, s))
        )
        if (nth(1, s) in m):
            return ("duplicate site record at " + str(nth(1, s)))
        elif stringp(pl):
            return ("site " + str(nth(1, s)) + " names an invalid plan register")
        else:
            return xav_a64_csp_sites_map(tail(sites), map_put(m, nth(1, s), (sym("empty") if (pl is None) else pl)))

# True for a call origin whose cold path may carry a cold-safepoint save plan: an allocation slow path `(rt alloc)` or
# an unbound origin (a hot backend call such as a write-barrier `rt_rem_slot` keeps its spilled values in GC slots,
# which are roots, and needs no scrub).
# local
def xav_a64_csp_cold_capable_p(o: Any) -> bool:
    h = xav_a64_csp_head(o)
    return (
        al_equal(h, "none") or
        (al_equal(h, "rt") and (pairp(tail(o)) and al_equal(xav_a64_csp_atom(nth(1, o)), "alloc")))
    )

# local
def xav_a64_csp_sites_loop(v: list[Any], sp: list[Any], i: int, n: int, nn: int, sm: dict[Any, Any], k: int, cm: dict[Any, Any], skip: dict[Any, Any]) -> str | None:
    if (i >= n):
        if al_num_eq(k, al_len(sm)):
            return None
        else:
            return "site record names an instruction that is no bl"
    elif ((not al_eq(head(al_at(v, i)), sym("bl"))) or ((i in skip) and (not (i in sm)))):
        return xav_a64_csp_sites_loop(v, sp, al_wrap((i + 1)), n, nn, sm, k, cm, skip)
    else:
        rr = xav_a64_csp_recognize(v, sp, i, nn)
        rec = head(rr)
        cl0 = al_map_get_or(sm, i, None)
        cl = (None if al_eq(cl0, sym("empty")) else cl0)
        if (pairp(tail(rr)) and
            al_num_eq(nth(2, al_map_get_or(cm, i, [i, [sym("none")], 1])), 1) and
            ((not (cl0 is None)) or
                al_truthy(xav_a64_csp_cold_capable_p(nth(1, al_map_get_or(cm, i, [i, [sym("none")], 1])))))):
            return ("@" + str(i) + ": GC slot saved and reloaded around the call without a nil scrub: " + str(tail(rr)))
        elif ((rec is None) and (cl0 is None)):
            return xav_a64_csp_sites_loop(v, sp, al_wrap((i + 1)), n, nn, sm, k, cm, skip)
        elif (cl0 is None):
            return ("@" + str(i) + ": bl saves and reloads caller-saved registers but has no site record")
        elif al_num_eq(tail(xav_a64_csp_origin(v, i, n)), 0):
            return ("@" + str(i) + ": site record on a noreturn trap call")
        elif (not al_truthy(xav_a64_csp_set_eq_p(cl, rec))):
            return ("@" + str(i) + ": site plan " + str(cl) + " differs from the machine saves and reloads " + str(rec))
        else:
            ee = xav_a64_csp_site_ents_err(v, sp, i, cl, nn)
            if stringp(ee):
                return ("@" + str(i) + ": " + ee)
            else:
                return xav_a64_csp_sites_loop(v, sp, al_wrap((i + 1)), n, nn, sm, al_wrap((k + 1)), cm, skip)

# Set of the call indices whose record is an `(air ...)` origin of an AIR call that is no eligible cold safepoint: an
# ordinary call, whose frame stores and loads around it are spills, not a save plan.
# local
def xav_a64_csp_ordinary(prep: list[Any], af, cm: dict[Any, Any]) -> dict[Any, Any]:
    if (not vecp(af)):
        return {}
    else:
        return al_map_fold((lambda m, j, r: (
            lambda o:
                (
                    map_put(m, j, True)
                    if (al_equal(xav_a64_csp_head(o), "air") and
                        al_num_eq(xav_list_len(o), 4) and
                        al_truthy(fixnump(nth(1, o))) and
                        al_truthy(fixnump(nth(2, o))) and
                        (not al_truthy(xav_a64_csp_eligible_p(prep, af, nth(1, o), nth(2, o)))))
                    else m
                )
        )(nth(1, r))), {}, cm)

# A-CSP-1 eligibility in both directions: a site record on an AIR call is on the main-path call of an eligible one (a
# backend call of an AIR instruction's lowering, such as an `(rt alloc)` slow path, keeps its machine-checked save
# plan), and every eligible AIR call's machine call has a site record.
# local
def xav_a64_csp_elig_err(prep: list[Any], af: list[Any], cm: dict[Any, Any], sm: dict[Any, Any], bound: dict[Any, Any], ov: list[Any]) -> str | None:
    return al_or(
        al_map_fold((lambda acc, j, pl: (
            acc
            if (not (acc is None))
            else (
                lambda rec:
                    (
                        lambda o:
                            (
                                lambda ow:
                                    (None if (al_equal(xav_a64_csp_head(o), "air") and
                                        al_equal(xav_a64_csp_path(nth(3, o)), "main") and
                                        al_truthy(xav_a64_csp_eligible_p(prep, af, nth(1, o), nth(2, o)))) else (("@" + str(j) + ": site record on a call that is no eligible cold safepoint") if al_equal(xav_a64_csp_head(o), "air") else (None if (vecp(ow) or al_eq(ow, sym("any"))) else ("@" + str(j) + ": site record on a call outside every AIR instruction"))))
                            )((al_at(ov, j) if (j < al_len(ov)) else None))
                    )((nth(1, rec) if pairp(rec) else None))
            )(al_map_get_or(cm, j, None))
        )), None, sm),
        lambda: al_map_fold((lambda acc, key, cs: (
            acc
            if (not (acc is None))
            else (
                lambda bid:
                    (
                        lambda idx:
                            (
                                lambda m:
                                    (
                                        ("@" + str(head(m)) + ": eligible cold safepoint call (" + str(bid) + " " + str(idx) + ") has no site record")
                                        if (pairp(m) and al_truthy(xav_a64_csp_eligible_p(prep, af, bid, idx)) and (not (head(m) in sm)))
                                        else None
                                    )
                            )(xav_a64_csp_alist_v("main", cs))
                    )(al_wrap(((key & 65535) - 1)))
            )(al_wrap(((key >> 16) - 1)))
        )), None, bound)
    )

# Map `value name -> (bid idx pos)` of every instruction destination of `af`.
# local
def xav_a64_csp_def_sites(af: list[Any]) -> dict[Any, Any]:
    return xav_list_fold(
        (lambda m, b: head(xav_list_fold(
            (lambda acc, pi: cons(
                head(xav_list_fold(
                    (lambda a, d: cons(map_put(head(a), head(d), [al_at(b, 0), tail(acc), tail(a)]), al_wrap((tail(a) + 1)))),
                    cons(head(acc), 0),
                    nth(0, pi)
                )),
                al_wrap((tail(acc) + 1))
            )),
            cons(m, 0),
            al_at(b, 3)
        ))),
        {},
        al_at(af, 1)
    )

# Diagnostic for one def anchor `(path j res)` of value `nm` at `(bid idx pos)` with location `loc`, or nil: the
# anchor lies in the instruction's range for its path, carries the value's result position, and writes the location
# in a role of the op: an AIR call's result is written by its bound machine call (`x0`, `d0` for an `f64` / `f32`),
# any other result by an instruction writing the register (a backend runtime call of the op's lowering: its `x0`),
# never by the machine call of another AIR call.
# local
def xav_a64_csp_anchor_err(af: list[Any], v: list[Any], ov: list[Any], bound: dict[Any, Any], sp: list[Any], nm: str, ds: list[Any], a: list[Any], loc: str, hm: dict[Any, Any], cm: dict[Any, Any]) -> str | None:
    if al_truthy(xav_a64_csp_dup_anchor_p(a)):
        return xav_a64_csp_dup_anchor_err(af, v, ov, nm, ds, a)
    else:
        return xav_a64_csp_main_anchor_err(af, v, ov, bound, sp, nm, ds, a, loc, hm, cm)

# Diagnostic for a duplicate-range anchor `(dup J POS LOC)` of value `nm` at `(bid idx pos)`, or nil: index J lies in
# a duplicate range of the value's AIR instruction, which is no call or identity copy, result position 0, and writes
# register LOC.
# local
def xav_a64_csp_dup_anchor_err(af: list[Any], v: list[Any], ov: list[Any], nm: str, ds: list[Any], a: list[Any]) -> str | None:
    j = nth(1, a)
    ow = (al_at(ov, j) if ((j >= 0) and (j < al_len(v))) else None)
    pi = xav_a64_csp_air_ins(af, nth(0, ds), nth(1, ds))
    slot = xav_a64_csp_loc_slot(nth(3, a))
    if (not (vecp(ow) and
        al_equal(al_at(ow, 2), "dup") and
        al_num_eq(al_at(ow, 0), nth(0, ds)) and
        al_num_eq(al_at(ow, 1), nth(1, ds)))):
        return ("duplicate def anchor of " + nm + " lies outside the duplicates of its AIR instruction")
    elif ((pi is None) or
        al_truthy(xav_a64_csp_call_op_p(nth(1, pi))) or
        al_truthy(xav_a64_csp_copy_op_p(nth(1, pi))) or
        (not al_num_eq(nth(2, a), 0)) or
        (not al_num_eq(nth(2, ds), 0))):
        return ("duplicate def anchor of " + nm + " on no computed result")
    elif (slot < 0):
        return ("def location " + nth(3, a) + " of " + nm + " is no register")
    elif al_truthy((
        al_bool(al_num_eq((xav_a64_gpr_write_mask(al_at(v, j)) & xav_bit(slot)), 0))
        if (slot < 32)
        else al_bool(al_num_eq((xav_a64_fp_dest_mask(al_at(v, j)) & xav_bit(al_wrap((slot - 32)))), 0))
    )):
        return ("duplicate def anchor of " + nm + " does not write " + nth(3, a))
    else:
        return None

# xav-a64-csp-anchor-err of a main, fast, slow or cold path anchor.
# local
def xav_a64_csp_main_anchor_err(af: list[Any], v: list[Any], ov: list[Any], bound: dict[Any, Any], sp: list[Any], nm: str, ds: list[Any], a: list[Any], loc: str, hm: dict[Any, Any], cm: dict[Any, Any]) -> str | None:
    path = xav_a64_csp_path(nth(0, a))
    j = nth(1, a)
    pi = xav_a64_csp_air_ins(af, nth(0, ds), nth(1, ds))
    op = nth(1, pi)
    slot = xav_a64_csp_loc_slot(loc)
    ow = (al_at(ov, j) if ((j >= 0) and (j < al_len(v))) else None)
    ins = (al_at(v, j) if vecp(ow) else None)
    fp_p = member(al_map_get_or(al_at(af, 3), nm, "val"), ["f64", "f32"])
    if al_truthy(xav_str_starts_with_p(loc, "=")):
        return xav_a64_csp_alias_err(af, v, hm, nm, ds, a, al_sub(loc, 1, al_len(loc)))
    elif (not (vecp(ow) and
        al_num_eq(al_at(ow, 0), nth(0, ds)) and
        al_equal(al_at(ow, 2), path) and
        (al_num_eq(al_at(ow, 1), nth(1, ds)) or
            al_truthy(xav_a64_csp_fused_into_p(hm, v, nth(0, ds), nth(1, ds), al_at(ow, 1)))))):
        return ("def anchor of " + nm + " lies outside the " + path + " range of its AIR instruction")
    elif (not al_num_eq(nth(2, a), nth(2, ds))):
        return ("def anchor of " + nm + " names result position " + str(nth(2, a)))
    elif (slot < 0):
        return ("def location " + loc + " of " + nm + " is no register")
    elif (al_truthy(xav_a64_csp_call_op_p(op)) and al_num_eq(nth(2, ds), 0)):
        if (al_equal(xav_a64_csp_alist_v(path, al_map_get_or(bound, xav_a64_csp_pk(nth(0, ds), nth(1, ds)), None)), cons(j, path)) and
            al_equal(loc, ("d0" if al_truthy(fp_p) else "x0"))):
            return None
        else:
            return ("def of call result " + nm + " is not its machine call writing " + ("d0" if al_truthy(fp_p) else "x0"))
    elif (al_truthy(xav_a64_csp_call_op_p(op)) and
        al_equal(xav_a64_csp_alist_v(path, al_map_get_or(bound, xav_a64_csp_pk(nth(0, ds), nth(1, ds)), None)), cons(j, path))):
        if al_equal(loc, xav_a64_csp_abi_res(nth(0, pi), nth(2, ds), 0, 0, 0)):
            return None
        else:
            return ("def of call result " + nm + " at its call is not its ABI result register")
    elif (al_truthy(member(head(ins), [sym("bl"), sym("blr")])) and
        al_equal(xav_a64_csp_head(nth(1, al_map_get_or(cm, j, [j, [sym("air")], 0]))), "air")):
        return ("def of " + nm + " is bound to the call of another AIR instruction")
    elif (al_truthy(member(head(ins), [sym("bl"), sym("blr")])) and (not al_equal(loc, "x0"))):
        return ("def of " + nm + " at a backend call is not its result x0")
    elif al_truthy((
        al_bool(al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(slot)), 0))
        if (slot < 32)
        else al_bool(al_num_eq((xav_a64_fp_dest_mask(ins) & xav_bit(al_wrap((slot - 32)))), 0))
    )):
        return ("def anchor of " + nm + " does not write " + loc)
    else:
        return None

# ABI register of result `pos` of the destinations `ds` (`(name . type)`) of a multi-result call: `x<g>` / `d<f>` with
# `g` / `f` the GPR and FP results before it (from position `i`), "" past the eighth of its class.
# local
def xav_a64_csp_abi_res(ds: list[Any], pos: int, i: int, g: int, f: int) -> str:
    fp_p = (member(tail(head(ds)), ["f64", "f32"]) if pairp(ds) else None)
    if (ds is None):
        return ""
    elif al_num_eq(i, pos):
        if ((f if al_truthy(fp_p) else g) >= 8):
            return ""
        elif al_truthy(fp_p):
            return ("d" + str(f))
        else:
            return ("x" + str(g))
    else:
        return xav_a64_csp_abi_res(tail(ds), pos, al_wrap((i + 1)), (g if al_truthy(fp_p) else al_wrap((g + 1))), (al_wrap((f + 1)) if al_truthy(fp_p) else f))

# True for the one-operand AIR-L identity ops (same-width bit reinterpretations, moves and refinements), whose result
# holds its operand's bits (a load is no identity: it reads memory at its operand).
# local
def xav_a64_csp_copy_op_p(op: str) -> bool:
    return member(op, ["l.val.bits", "l.bits.val", "l.bitcast", "l.mov", "h.refine", "l.ptr.val", "l.val.ptr"])

# True when no instruction of v[s, e) writes a register other than the scratch `x16` / `x17` (stores and compares
# only: RA glue of a copy).
# local
def xav_a64_csp_no_reg_write_p(v: list[Any], s: int, e: int) -> bool:
    if (s >= e):
        return True
    elif al_equal(al_at(v, s), [sym("mov-rr"), 29, 31]):
        return xav_a64_csp_no_reg_write_p(v, al_wrap((s + 1)), e)
    elif (not al_num_eq((xav_a64_gpr_write_mask(al_at(v, s)) & al_wrap((al_wrap((2147483647 - 65536)) - 131072))), 0)):
        return None
    elif (not al_num_eq(xav_a64_fp_dest_mask(al_at(v, s)), 0)):
        return None
    else:
        return xav_a64_csp_no_reg_write_p(v, al_wrap((s + 1)), e)

# Diagnostic for a copy binding `(main -1 0)` / `=SRC` of value `nm` at `(bid idx pos)`, or nil: an identity AIR
# instruction (xav-a64-csp-copy-op-p, or `l.fix.word` of a tag-0 word) whose range writes no register and whose only
# operand is `src` (the result shares its operand's token).
# local
def xav_a64_csp_alias_err(af: list[Any], v: list[Any], hm: dict[Any, Any], nm: str, ds: list[Any], a: list[Any], src: str) -> str | None:
    pi = xav_a64_csp_air_ins(af, nth(0, ds), nth(1, ds))
    h = al_map_get_or(hm, xav_a64_csp_pk(nth(0, ds), nth(1, ds)), None)
    op = nth(1, pi)
    if (al_num_eq(nth(1, a), -1) and
        al_num_eq(nth(2, a), 0) and
        pairp(h) and
        al_truthy(xav_a64_csp_no_reg_write_p(v, nth(0, h), nth(1, h))) and
        al_equal(xav_a64_csp_uses(pi, None), [src]) and
        (al_truthy(xav_a64_csp_copy_op_p(op)) or
            (al_equal(op, "l.fix.word") and al_truthy(xav_air_clauses_has_attr_p(nth(3, pi), "tag0"))))):
        return None
    else:
        return ("copy binding of " + nm + " to " + src + " is no codeless identity instruction")

# True when AIR instruction `(bid, idx)` has a hot range of no code (empty, or its block's label only) and `i2` is the
# nearest instruction of its block with code after it or before it (the neighbour its lowering was merged into).
# local
def xav_a64_csp_fused_into_p(hm: dict[Any, Any], v: list[Any], bid: int, idx: int, i2: int) -> bool:
    h = al_map_get_or(hm, xav_a64_csp_pk(bid, idx), None)
    return (
        (
            al_or(
                (xav_a64_csp_nocode_between_p(hm, v, bid, al_wrap((idx + 1)), i2) if (i2 > idx) else None),
                lambda: (xav_a64_csp_nocode_between_p(hm, v, bid, al_wrap((i2 + 1)), idx) if (i2 < idx) else None)
            )
            if al_truthy(xav_a64_csp_nocode_p(v, nth(0, h), nth(1, h)))
            else None
        )
        if pairp(h)
        else None
    )

# True when v[s, e) holds no instruction but labels.
# local
def xav_a64_csp_nocode_p(v: list[Any], s: int, e: int) -> bool:
    if (s >= e):
        return True
    elif (not al_eq(head(al_at(v, s)), sym("lbl"))):
        return None
    else:
        return xav_a64_csp_nocode_p(v, al_wrap((s + 1)), e)

# True when the hot ranges of instructions [i, k) of block `bid` hold no code (xav-a64-csp-nocode-p).
# local
def xav_a64_csp_nocode_between_p(hm: dict[Any, Any], v: list[Any], bid: int, i: int, k: int) -> bool:
    if (i >= k):
        return True
    elif al_truthy((
        lambda h:
            (pairp(h) and al_bool((not al_truthy(xav_a64_csp_nocode_p(v, nth(0, h), nth(1, h))))))
    )(al_map_get_or(hm, xav_a64_csp_pk(bid, i), None))):
        return None
    else:
        return xav_a64_csp_nocode_between_p(hm, v, bid, al_wrap((i + 1)), k)

# True when the hot ranges of instructions [i, k) of block `bid` are all empty.
# local
def xav_a64_csp_empty_between_p(hm: dict[Any, Any], bid: int, i: int, k: int) -> bool:
    if (i >= k):
        return True
    elif al_truthy((
        lambda h:
            (pairp(h) and al_bool((nth(0, h) < nth(1, h))))
    )(al_map_get_or(hm, xav_a64_csp_pk(bid, i), None))):
        return None
    else:
        return xav_a64_csp_empty_between_p(hm, bid, al_wrap((i + 1)), k)

# A-CSP-0 def check: `(values err defmap aliases)` with `defmap` mapping each anchor index to its `(name . slot)` writes
# (and -2 to the parameter register map of xav-a64-csp-param-locs); every record names an AIR value once, every anchor
# checks (xav-a64-csp-anchor-err) and no two values share an anchor.
# local
def xav_a64_csp_defs_check(af: list[Any], v: list[Any], ov: list[Any], bound: dict[Any, Any], sp: list[Any], ds0: list[Any], hm: dict[Any, Any], cm: dict[Any, Any]) -> tuple[str | None, dict[Any, Any], dict[Any, Any]]:
    dsites = xav_a64_csp_def_sites(af)
    prm_p = (lambda d: al_equal(nth(1, d), [[sym("main"), -2, 0]]))
    ds = xav_list_fold((lambda a, d: (a if al_truthy(prm_p(d)) else append(a, [d]))), None, ds0)
    pl = xav_a64_csp_param_locs(af, xav_list_fold((lambda a, d: (cons(d, a) if al_truthy(prm_p(d)) else a)), None, ds0))
    r = ([pl, {}] if stringp(pl) else xav_a64_csp_defs_fold(af, v, ov, bound, sp, ds, dsites, hm, cm))
    return (nth(0, r), (nth(1, r) if stringp(pl) else map_put(nth(1, r), -2, pl)), xav_list_fold(
        (lambda m, d: (
            map_put(m, nth(0, d), al_sub((nth(2, d)), 1, al_len(nth(2, d))))
            if al_truthy(xav_str_starts_with_p(nth(2, d), "="))
            else m
        )),
        {},
        ds
    ))

# Map `parameter -> register slot` of the block-parameter records `ps` (`(NAME ((main -2 0)) LOC)`: the register a block
# parameter takes at its block's entry), or a diagnostic (no block parameter of `af`, a duplicate, no register).
# local
def xav_a64_csp_param_locs(af: list[Any], ps: list[Any]) -> Any:
    all = xav_list_fold(
        (lambda m, b: xav_list_fold((lambda m2, p: map_put(m2, head(p), True)), m, al_at(b, 2))),
        {},
        al_at(af, 1)
    )
    return xav_list_fold(
        (lambda acc, d: (acc if stringp(acc) else (("parameter record names no block parameter: " + nth(0, d)) if (not (nth(0, d) in all)) else (("duplicate parameter record of " + nth(0, d)) if (nth(0, d) in acc) else (("parameter location " + nth(2, d) + " of " + nth(0, d) + " is no register") if al_num_eq(xav_a64_csp_param_loc_slot(nth(2, d)), -1) else map_put(acc, nth(0, d), xav_a64_csp_param_loc_slot(nth(2, d)))))))),
        {},
        ps
    )

# Fold of xav-a64-csp-defs-check over the def records `ds`: `(err defmap seen)`.
# local
def xav_a64_csp_defs_fold(af: list[Any], v: list[Any], ov: list[Any], bound: dict[Any, Any], sp: list[Any], ds: list[Any], dsites: dict[Any, Any], hm: dict[Any, Any], cm: dict[Any, Any]) -> list[Any]:
    return xav_list_fold(
        (lambda acc, d: (
            lambda err, dm, seen:
                (acc if (not (err is None)) else ([("duplicate def record of " + nth(0, d)), dm, seen] if (nth(0, d) in seen) else ([("def record names no AIR-L value: " + nth(0, d)), dm, seen] if (not (nth(0, d) in dsites)) else (
                    lambda ae:
                        ([ae, dm, seen] if (not (ae is None)) else ([("two values share the def anchor of " + nth(0, d)), dm, seen] if ((not al_truthy(xav_str_starts_with_p(nth(2, d), "="))) and
                            al_truthy(xav_list_fold(
                                (lambda acc2, a: (
                                    acc2
                                    if al_truthy(acc2)
                                    else xav_list_fold(
                                        (lambda x, w: (
                                            x
                                            if al_truthy(x)
                                            else al_equal(nth(1, w), xav_a64_csp_loc_slot(xav_a64_csp_anchor_loc(a, nth(2, d))))
                                        )),
                                        None,
                                        al_map_get_or(dm, nth(1, a), None)
                                    )
                                )),
                                None,
                                nth(1, d)
                            ))) else [
                            None,
                            (
                                dm
                                if al_truthy(xav_str_starts_with_p(nth(2, d), "="))
                                else xav_list_fold(
                                    (lambda m, a: map_put(m, nth(1, a), cons(
                                        [
                                            nth(0, d),
                                            xav_a64_csp_loc_slot(xav_a64_csp_anchor_loc(a, nth(2, d))),
                                            al_or(
                                                xav_a64_csp_dup_anchor_p(a),
                                                lambda: xav_a64_csp_in_own_p(hm, dsites.get(nth(0, d)), nth(1, a))
                                            )
                                        ],
                                        al_map_get_or(m, nth(1, a), None)
                                    ))),
                                    dm,
                                    nth(1, d)
                                )
                            ),
                            map_put(seen, nth(0, d), True)
                        ]))
                )(xav_list_fold(
                        (lambda e, a: (
                            xav_a64_csp_anchor_err(af, v, ov, bound, sp, nth(0, d), dsites.get(nth(0, d)), a, nth(2, d), hm, cm)
                            if (e is None)
                            else e
                        )),
                        None,
                        nth(1, d)
                    )))))
        )(nth(0, acc), nth(1, acc), nth(2, acc))),
        [None, {}, {}],
        ds
    )

# AIR positions `(bid . idx)` of `af` reading value `nm` (operands, and terminator reads under the live-in sets `li`).
# local
def xav_a64_csp_use_pos(af: list[Any], li, nm: str) -> list[Any]:
    return xav_list_fold(
        (lambda acc, b: (
            lambda iv:
                (
                    lambda a1:
                        (
                            cons(cons(al_at(b, 0), al_len(iv)), a1)
                            if al_truthy(member(nm, xav_a64_csp_term_uses(af, li, al_at(b, 4))))
                            else a1
                        )
                )(xav_list_fold(
                        (lambda a, i: (
                            cons(cons(al_at(b, 0), i), a)
                            if al_truthy(member(nm, xav_a64_csp_uses(al_at(iv, i), None)))
                            else a
                        )),
                        acc,
                        xav_a64_csp_range(0, al_len(iv), None)
                    ))
        )(al_at(b, 6))),
        None,
        al_at(af, 1)
    )

# Watch map `j -> ((r1 . names) | (avail . names) ...)` of the site calls `sites` (`(j bid idx held)`, `held` the names
# some register or frame word holds just before the call): no `ptr` or vector live across the call and every `val` of
# `L(c)` rooted (xav-a64-csp-r1-err), and every value of `L(c)` held before the call and every result of the call still
# available after the call, at every later instruction of the call's block that reads it and,
# when it is live out, where the call's straight-line run ends or at the block's terminator, or after the block's last
# instruction when the terminator has no code of its own (key `-2 - j`, checked once instruction `j` ran) (A-CSP-5: a
# missing or wrong reload, or a reload overwriting a result before its capture, loses a token).
# local
def xav_a64_csp_watches(af: list[Any], li: list[Any], hm: dict[Any, Any], cm_cold: dict[Any, Any], sites: list[Any], w: dict[Any, Any], al: dict[Any, Any], v: list[Any], cs: dict[Any, Any], gcs: dict[Any, Any]) -> dict[Any, Any]:
    if (sites is None):
        return w
    else:
        s = head(sites)
        j = nth(0, s)
        bid = nth(1, s)
        idx = nth(2, s)
        la = xav_a64_csp_live_across(af, li, bid, idx)
        lc0 = xav_list_fold(
            (lambda a, nm: (a if (nm in cs) else cons(xav_a64_csp_root(al, nm, 16), a))),
            None,
            la
        )
        lty = xav_list_fold(
            (lambda m, nm: (
                m
                if (nm in cs)
                else (
                    lambda r:
                        (
                            lambda ty:
                                (m if al_equal(al_map_get_or(m, r, ""), "val") else map_put(m, r, ty))
                        )((
                                "i64"
                                if al_truthy(member(al_map_get_or(gcs, r, None), [sym("b1"), sym("tag0")]))
                                else al_map_get_or(al_at(af, 3), nm, "val")
                            ))
                )(xav_a64_csp_root(al, nm, 16))
            )),
            {},
            la
        )
        lc = xav_list_fold((lambda a, nm: (cons(nm, a) if (nm in nth(3, s)) else a)), None, lc0)
        pi = xav_a64_csp_air_ins(af, bid, idx)
        res = (
            xav_list_fold((lambda a, d: cons(xav_a64_csp_root(al, head(d), 16), a)), None, nth(0, pi))
            if al_truthy(xav_a64_csp_call_op_p(nth(1, pi)))
            else None
        )
        ni = al_len(al_at(al_at(al_at(af, 10), bid), 6))
        w1 = map_put(w, j, cons(
            cons(sym("r1"), al_map_fold((lambda a, nm, ty: cons(cons(nm, ty), a)), None, lty)),
            al_map_get_or(w, j, None)
        ))
        tr = al_map_get_or(hm, xav_a64_csp_pk(bid, ni), None)
        lt = xav_a64_csp_live_before(af, li, bid, al_wrap((ni - 1)))
        lco = xav_list_fold(
            (lambda a, nm: (cons(nm, a) if al_truthy(xav_a64_csp_live_root_p(lt, al, nm)) else a)),
            None,
            append(res, lc)
        )
        tj0 = (-1 if (not pairp(tr)) else (nth(0, tr) if (nth(0, tr) < nth(1, tr)) else al_wrap((xav_a64_csp_blk_last_end(hm, bid, ni, -1) - 1))))
        cut = xav_a64_csp_first_cut(v, al_wrap((j + 1)), tj0)
        lbl_cut_p = (
            (al_bool((cut >= 0)) and al_eq(head(al_at(v, cut)), sym("lbl"))) or
            (al_bool((cut < 0)) and (al_bool((tj0 > j)) and al_eq(head(al_at(v, tj0)), sym("lbl"))))
        )
        tj = (al_wrap((cut - 1)) if ((cut >= 0) and al_eq(head(al_at(v, cut)), sym("lbl"))) else (cut if (cut >= 0) else (al_wrap((tj0 - 1)) if al_truthy(lbl_cut_p) else tj0)))
        post_p = (
            lbl_cut_p
            if al_truthy(lbl_cut_p)
            else (al_bool((cut < 0)) and (pairp(tr) and al_bool((nth(0, tr) >= nth(1, tr)))))
        )
        wk = (al_wrap((-2 - tj)) if al_truthy(post_p) else tj)
        w2 = (
            map_put(w1, wk, cons(cons(sym("avail"), lco), al_map_get_or(w1, wk, None)))
            if ((tj > j) or (al_truthy(post_p) and al_num_eq(tj, j)))
            else w1
        )
        iv = al_at(al_at(al_at(af, 10), bid), 6)
        w3 = xav_a64_csp_cold_watch(v, cm_cold, bid, idx, j, lc, res, lco, iv, ni, al, w2)
        return xav_a64_csp_watches(af, li, hm, cm_cold, tail(sites), xav_a64_csp_blk_watches(
            iv,
            al_wrap((idx + 1)),
            ni,
            hm,
            bid,
            idx,
            j,
            al,
            xav_a64_csp_set_of(append(res, lc)),
            w3
        ), al, v, cs, gcs)

# Watch point of a use at position `u` of block `bid` (hot range start `s0`) after the call at `j` (position `idx`):
# `s0` when the use's range has code, else the start of the nearest earlier position's non-empty range after `j` (its
# lowering merged into that code, which may read the value first), else `s0`.
# local
def xav_a64_csp_use_point(hm: dict[Any, Any], bid: int, u: int, idx: int, j: int, s0: int) -> int:
    h = al_map_get_or(hm, xav_a64_csp_pk(bid, u), None)
    if (pairp(h) and (nth(0, h) < nth(1, h))):
        if (nth(0, h) > j):
            return nth(0, h)
        else:
            return s0
    elif (u <= al_wrap((idx + 1))):
        return s0
    else:
        p = xav_a64_csp_use_point(hm, bid, al_wrap((u - 1)), idx, j, s0)
        if (p > j):
            return p
        else:
            return s0

# Set of the constant values of `af`: `h.const` results and the one-operand identities of no variable (a constant `f64`
# bit pattern), whose words the collector never moves, so they need no root and the register allocator rebuilds them at
# their uses.
# local
def xav_a64_csp_consts(af: list[Any]) -> dict[Any, Any]:
    return xav_list_fold(
        (lambda m, b: xav_list_fold(
            (lambda m2, pi: (
                lambda ds:
                    (
                        map_put(m2, head(head(ds)), xav_a64_csp_const_word(pi))
                        if (pairp(ds) and
                            (tail(ds) is None) and
                            pairp(head(ds)) and
                            (xav_a64_csp_uses(pi, None) is None) and
                            (al_equal(nth(1, pi), "h.const") or al_truthy(xav_a64_csp_copy_op_p(nth(1, pi)))))
                        else m2
                    )
            )(nth(0, pi))),
            m,
            al_at(b, 3)
        )),
        {},
        al_at(af, 1)
    )

# Set of the value names state `st` holds (a register or frame word with its strong or weak token), nil: none.
# local
def xav_a64_csp_held_names(st) -> dict[Any, Any]:
    if (not vecp(st)):
        return {}
    else:
        add = (lambda m, x: xav_list_fold((lambda m2, nm: map_put(m2, nm, True)), m, xav_a64_csp_tnames(x)))
        return al_map_fold((lambda m, k, x: add(m, x)), xav_list_fold((lambda m, r: add(m, al_at(st, r))), {}, xav_a64_csp_all_slots(63, None)), al_at(st, 64))

# Index of the first instruction of v[i, e) that ends a site scan (xav-a64-csp-site-cut-p), or -1: where the straight
# line after a site call leaves it (code a pass duplicated after the call stays inside its owner's range).
# local
def xav_a64_csp_first_cut(v: list[Any], i: int, e: int) -> int:
    if (i >= e):
        return -1
    elif al_truthy(xav_a64_csp_site_cut_p(al_at(v, i))):
        return i
    else:
        return xav_a64_csp_first_cut(v, al_wrap((i + 1)), e)

# End of the last non-empty hot range of block `bid` among its positions [0, i] (`best`: the largest so far), or -1.
# local
def xav_a64_csp_blk_last_end(hm: dict[Any, Any], bid: int, i: int, best: int) -> int:
    if (i < 0):
        return best
    else:
        h = al_map_get_or(hm, xav_a64_csp_pk(bid, i), None)
        return xav_a64_csp_blk_last_end(hm, bid, al_wrap((i - 1)), (nth(1, h) if (pairp(h) and (nth(0, h) < nth(1, h)) and (nth(1, h) > best)) else best))

# AIR positions reading a value of identity class `nm` (xav-a64-csp-use-pos over the class members).
# local
def xav_a64_csp_use_pos_root(af: list[Any], li, nm: str, al: dict[Any, Any]) -> list[Any]:
    return al_map_fold((lambda acc, k, ty: (
        append(xav_a64_csp_use_pos(af, li, k), acc)
        if al_equal(xav_a64_csp_root(al, k, 16), nm)
        else acc
    )), xav_a64_csp_use_pos(af, li, nm), al_at(af, 3))

# `(vec af ranges)` of the imap section `im` under prepared module `prep`: the bound AIR function (nil for an AIR-free
# dump or an `a64-aead-hw` leaf) and the range entries, or a diagnostic string.
# local
def xav_a64_csp_bind_fn(prep: list[Any], im: Any, ds: Any) -> Any:
    fnf = (nth(1, im) if pairp(tail(im)) else None)
    named = (
        pairp(fnf) and
        (al_equal(xav_a64_csp_head(fnf), "fn") and al_bool(al_num_eq(xav_list_len(fnf), 2)))
    )
    nm = (xav_a64_csp_atom(nth(1, fnf)) if al_truthy(named) else "")
    af = (al_map_get_or(al_at(prep, 2), nm, None) if al_truthy(named) else None)
    if (al_at(prep, 1) is None):
        if ((tail(im) is None) and (ds is None)):
            return [None, None]
        else:
            return "imap/def bindings in a dump without AIR-L"
    elif (not al_truthy(named)):
        return "csp-v1 imap does not name its AIR-L function"
    elif (af is None):
        return ("csp-v1 imap names no AIR-L function of the dump: " + nm)
    elif al_truthy(xav_air_list_has_id_p(al_at(af, 5), "a64-aead-hw")):
        if ((tail(tail(im)) is None) and (ds is None)):
            return [None, None]
        else:
            return "an a64-aead-hw leaf carries no AIR binding"
    else:
        return [af, tail(tail(im))]

# Diagnostic for the `(ev 1 ...)` element `ev` of entry `fent` over machine vector `v` (prepared module `prep`), or nil
# when every csp-v1 record checks.
def xav_a64_csp_check_ev(prep: list[Any], fent: list[Any], ev: Any, v: list[Any]) -> str | None:
    sec = (
        xav_a64_csp_find_sec(tail(tail(ev)), None)
        if (pairp(ev) and (xav_list_len(ev) >= 3))
        else "malformed evidence"
    )
    ok_shape = (
        (
            (
                (
                    (
                        al_bool((nth(1, sec) >= 0)) and
                        (
                            al_bool((nth(2, sec) >= -1)) and
                            (
                                al_equal(xav_a64_csp_head(nth(3, sec)), "imap") and
                                (
                                    al_equal(xav_a64_csp_head(nth(4, sec)), "def") and
                                    (al_equal(nth(5, sec), [sym("use")]) and al_equal(xav_a64_csp_head(nth(6, sec)), "calls"))
                                )
                            )
                        )
                    )
                    if al_truthy(fixnump(nth(2, sec)))
                    else None
                )
                if al_truthy(fixnump(nth(1, sec)))
                else None
            )
            if (xav_list_len(sec) >= 7)
            else None
        )
        if pairp(sec)
        else None
    )
    if stringp(sec):
        return sec
    elif (not al_truthy(ok_shape)):
        return "malformed (csp-v1 N PEND (imap ...) (def ...) (use) (calls ...) site ...) section"
    elif (not (xav_a64_csp_calls_shape_err(tail(nth(6, sec))) is None)):
        return xav_a64_csp_calls_shape_err(tail(nth(6, sec)))
    elif (not (xav_a64_csp_sites_shape_err(xav_a64_csp_drop(sec, 7)) is None)):
        return xav_a64_csp_sites_shape_err(xav_a64_csp_drop(sec, 7))
    elif (not (xav_a64_csp_def_shape_err(tail(nth(4, sec))) is None)):
        return xav_a64_csp_def_shape_err(tail(nth(4, sec)))
    else:
        bf = xav_a64_csp_bind_fn(prep, nth(3, sec), tail(nth(4, sec)))
        if stringp(bf):
            return bf
        elif (not (xav_a64_csp_imap_shape_err(al_at(bf, 1)) is None)):
            return xav_a64_csp_imap_shape_err(al_at(bf, 1))
        else:
            return xav_a64_csp_check_body(prep, fent, sec, al_at(bf, 0), al_at(bf, 1), v)

# Frame, binding and call checks of a well-formed csp-v1 section `sec` bound to `af` (nil: AIR-free).
# local
def xav_a64_csp_check_body(prep: list[Any], fent: list[Any], sec: list[Any], af, es: list[Any], v: list[Any]) -> str | None:
    n = al_len(v)
    nn = nth(1, sec)
    fr = xav_a64_csp_frame(v)
    cm = xav_a64_csp_calls_map(tail(nth(6, sec)), {})
    sm = xav_a64_csp_sites_map(xav_a64_csp_drop(sec, 7), {})
    if (not (al_num_eq(head(fr), nn) and al_num_eq(tail(fr), nth(2, sec)))):
        return ("csp-v1 frame (N " + str(nn) + ", PEND " + str(nth(2, sec)) + ") differs from the prologue (N " + str(head(fr)) + ", PEND " + str(tail(fr)) + ")")
    elif ((nn > 0) and (not al_equal(nth(1, fent), nn))):
        return ("csp-v1 N " + str(nn) + " differs from the entry's counted slots " + str(nth(1, fent)))
    elif stringp(cm):
        return cm
    elif stringp(sm):
        return sm
    elif (af is None):
        return xav_a64_csp_check_full(prep, None, v, cm, sm, None, tail(nth(4, sec)), nn, fent)
    else:
        e1, b = xav_a64_csp_imap_check(es, af, v)
        if (not (e1 is None)):
            return e1
        else:
            return xav_a64_csp_check_full(prep, af, v, cm, sm, b, tail(nth(4, sec)), nn, fent)

# Call inventory, eligibility, def anchors and the site and token checks of an entry (`af` nil: AIR-free). Every
# AIR-bearing function takes the full binding (no binding-free fallback): an imap, call or def record the machine code
# does not match is a rejection.
# local
def xav_a64_csp_check_full(prep: list[Any], af, v: list[Any], cm: dict[Any, Any], sm: dict[Any, Any], b, ds: list[Any], nn: int, fent: list[Any]) -> str | None:
    n = al_len(v)
    ov = (al_at(b, 0) if vecp(b) else vec(*(xav_a64_csp_nils(n, None))))
    e2, bound = xav_a64_csp_calls_loop(prep, af, v, 0, n, cm, ov, 0, {})
    sp = xav_a64_csp_spans(v, 0, n, None, None, None, None)
    e2m = (
        xav_a64_csp_missing_calls(prep, af, v, al_at(b, 1), al_at(b, 2), bound, 0)
        if ((e2 is None) and vecp(af))
        else None
    )
    if (not (e2 is None)):
        return e2
    elif (not (e2m is None)):
        return e2m
    elif (vecp(af) and al_truthy(xav_a64_csp_elig_err(prep, af, cm, sm, bound, ov))):
        return xav_a64_csp_elig_err(prep, af, cm, sm, bound, ov)
    elif al_truthy(xav_a64_csp_sites_loop(v, sp, 0, n, nn, sm, 0, cm, xav_a64_csp_ordinary(prep, af, cm))):
        return xav_a64_csp_sites_loop(v, sp, 0, n, nn, sm, 0, cm, xav_a64_csp_ordinary(prep, af, cm))
    elif (af is None):
        return xav_a64_csp_tokens(prep, None, v, cm, sm, None, {}, {}, nn, fent, sp, {})
    else:
        e3, dm, al = xav_a64_csp_defs_check(af, v, ov, bound, sp, ds, al_at(b, 1), cm)
        if (not (e3 is None)):
            return e3
        else:
            return xav_a64_csp_tokens(prep, af, v, cm, sm, b, bound, dm, nn, fent, sp, al)

# Map `j -> raw roots` over the safepoint calls of `cm` with an AIR owner in `ov`: the identity-class roots (`eqv`)
# whose members live across the owner's instruction are all raw (an `l.val.bits` copy of a `val`, no `val` member) or
# whose class is pointer-free anywhere (a `b1` or a fixnum, mapped to `b1` in the GC names `gcs`): the call leaves
# their words alone (xav-a64-csp-stale).
# local
def xav_a64_csp_raw_roots(af: list[Any], cm: dict[Any, Any], ov: list[Any], eqv: dict[Any, Any], gcs: dict[Any, Any]) -> dict[Any, Any]:
    li = xav_a64_csp_live_in(af)
    pf = al_map_fold((lambda a, nm, ty: (
        map_put(a, nm, True)
        if al_truthy(member(al_map_get_or(gcs, xav_a64_csp_root(eqv, nm, 16), None), [sym("b1"), sym("tag0")]))
        else a
    )), {}, al_at(af, 3))
    return al_map_fold((lambda m, j, r: (
        lambda ow:
            (
                (
                    lambda ty:
                        map_put(m, j, al_map_fold((lambda a, rt, t2: (
                            a
                            if (al_equal(t2, "val") and
                                (not al_truthy(member(al_map_get_or(gcs, rt, None), [sym("b1"), sym("tag0")]))))
                            else map_put(a, rt, True)
                        )), pf, ty))
                )(xav_list_fold(
                        (lambda t1, nm: (
                            lambda rt:
                                (
                                    t1
                                    if al_equal(al_map_get_or(t1, rt, ""), "val")
                                    else map_put(t1, rt, al_map_get_or(al_at(af, 3), nm, "val"))
                                )
                        )(xav_a64_csp_root(eqv, nm, 16))),
                        {},
                        xav_a64_csp_live_across(af, li, al_at(ow, 0), al_at(ow, 1))
                    ))
                if (vecp(ow) and al_num_eq(nth(2, r), 1))
                else m
            )
    )((al_at(ov, j) if ((j >= 0) and (j < al_len(ov))) else None))), {}, cm)

# The token abstract interpretation and its check pass (A-CSP-2..6) for one entry.
# local
def xav_a64_csp_tokens(prep: list[Any], af, v: list[Any], cm: dict[Any, Any], sm: dict[Any, Any], b, bound: dict[Any, Any], dm: dict[Any, Any], nn: int, fent: list[Any], sp: list[Any], al: dict[Any, Any]) -> str | None:
    n = al_len(v)
    ov = (al_at(b, 0) if vecp(b) else vec(*(xav_a64_csp_nils(n, None))))
    cfg = xav_a64_csp_cfg(v, (nth(5, fent) if (xav_list_len(fent) >= 6) else None))
    nb = al_len(al_at(cfg, 0))
    facts = al_map_fold((lambda m, j, r: map_put(m, j, xav_a64_csp_call_fact(af, r))), {}, cm)
    eqv = xav_a64_csp_eqv(af, al)
    gcs = xav_a64_csp_gc_names(eqv, af)
    cdm0 = xav_a64_csp_canon_defs((map_del(dm, -2) if (-2 in dm) else dm), eqv)
    cdm = (xav_a64_csp_dup_val_defs(af, v, ov, eqv, cdm0, 0, n) if vecp(af) else cdm0)
    cx0 = [
        cdm,
        facts,
        (al_at(af, 3) if vecp(af) else None),
        nn,
        {},
        (xav_a64_csp_raw_roots(af, cm, ov, eqv, gcs) if vecp(af) else {}),
        gcs
    ]
    li = (xav_a64_csp_live_in(af) if vecp(af) else None)
    ax = [
        af,
        (xav_a64_csp_param_ren(al_at(af, 4), 0, 0, None, eqv) if vecp(af) else None),
        ov,
        eqv,
        (al_at(b, 1) if vecp(b) else {}),
        v,
        al_map_get_or(dm, -2, {}),
        (xav_a64_csp_param_tc(al_at(af, 4), 0, 0, 0, None, eqv) if vecp(af) else None),
        gcs,
        (xav_a64_csp_consts(af) if vecp(af) else {}),
        li
    ]
    bstart = (xav_a64_csp_dup_starts(ov, 1, n, xav_a64_csp_bstarts(af, al_at(b, 1))) if vecp(b) else {})
    fx0 = xav_a64_csp_fix(v, cfg, cx0, ax, bstart, [0], {}, {}, xav_a64_csp_fix_sweeps())
    sg = (xav_a64_csp_move_names(v, cfg, al_at(fx0, 0), cx0, ax, bstart) if vecp(fx0) else {})
    cx = (cx0 if al_num_eq(al_len(sg), 0) else map_put(cx0, 4, sg))
    fx = (
        fx0
        if al_num_eq(al_len(sg), 0)
        else xav_a64_csp_fix(v, cfg, cx, ax, bstart, [0], {}, {}, xav_a64_csp_fix_sweeps())
    )
    sites = (
        al_map_fold((lambda acc, j, r: (
            lambda ow:
                (
                    cons(
                        [
                            j,
                            al_at(ow, 0),
                            al_at(ow, 1),
                            xav_a64_csp_held_names(xav_a64_csp_state_at(v, cfg, al_at(fx, 0), cx, ax, bstart, j))
                        ],
                        acc
                    )
                    if (vecp(ow) and al_num_eq(nth(2, r), 1))
                    else acc
                )
        )(al_at(ov, j))), None, cm)
        if vecp(fx)
        else None
    )
    watch = (
        xav_a64_csp_watches(af, li, al_at(b, 1), al_at(b, 2), sites, {}, eqv, v, al_at(ax, 9), gcs)
        if vecp(af)
        else {}
    )
    k = [nn, xav_a64_csp_pro_map(v, 0, n, None, -1, -1), v, cx, watch]
    if (not vecp(fx)):
        return "the token fixpoint does not converge"
    else:
        return xav_a64_csp_check_blks(v, cfg, al_at(fx, 0), cx, ax, bstart, [
            nn,
            al_at(k, 1),
            v,
            al_at(cx, 2),
            watch,
            (al_at(ax, 8) if vecp(af) else {}),
            al_at(ax, 6),
            (
                xav_list_fold((lambda m, p: map_put(m, xav_a64_csp_root(eqv, head(p), 16), True)), {}, al_at(af, 4))
                if vecp(af)
                else {}
            )
        ], 0, nb)

# Fresh-word names `J -> ((fresh . token) ...)` from the def anchors on register moves and frame reloads (first
# fixpoint `ins`): the fresh word `(i . n)` an anchored copy copies is the anchored value's word wherever it flows (its instruction `J = n / 64`
# computes it), so the second fixpoint names it where `J` writes it (xav-a64-csp-step).
# local
def xav_a64_csp_move_names(v: list[Any], cfg: list[Any], ins: list[Any], cx: list[Any], ax: list[Any], bstart: dict[Any, Any]) -> dict[Any, Any]:
    return al_map_fold((lambda m, j, ws: (
        lambda op:
            (
                lambda st:
                    (
                        lambda t0:
                            (
                                (
                                    lambda jj:
                                        map_put(m, jj, cons(cons(t0, head(head(ws))), al_map_get_or(m, jj, None)))
                                )((tail(t0) >> 6))
                                if (pairp(t0) and al_eq(head(t0), sym("i")) and pairp(ws))
                                else m
                            )
                    )((
                            None
                            if (st is None)
                            else xav_a64_csp_copy_src(st, al_at(v, j), (head(tail(head(ws))) if pairp(ws) else -1))
                        ))
            )((
                    xav_a64_csp_state_at(v, cfg, ins, cx, ax, bstart, j)
                    if al_truthy(member(
                        op,
                        [
                            sym("mov-rr"),
                            sym("fmov-dd"),
                            sym("fmov-xd"),
                            sym("fmov-dx"),
                            sym("ldur-x"),
                            sym("ldr-x"),
                            sym("ldur-d"),
                            sym("ldr-d")
                        ]
                    ))
                    else None
                ))
    )(head(al_at(v, j)))), {}, al_at(cx, 0))

# The state just before instruction `j` (its block's fixpoint in-state run up to `j`), or nil when unreached.
# local
def xav_a64_csp_state_at(v: list[Any], cfg: list[Any], ins: list[Any], cx: list[Any], ax: list[Any], bstart: dict[Any, Any], j: int) -> Any:
    b = al_at(al_at(cfg, 2), j)
    s0 = (None if (b is None) else al_at(ins, b))
    if (s0 is None):
        return None
    else:
        return xav_a64_csp_run_blk(v, al_at(al_at(cfg, 0), b), j, s0, cx, ax, bstart, al_at(al_at(cfg, 0), b))

# GC-safe value names of xav-a64-csp-gc-safe-p: the `val` identity-class roots (xav-a64-csp-val-roots), every `b1`
# value (0, or 1: a tag-1 word into page 0, outside every heap; mapped to `b1`) and the root of every class holding an
# `l.fix.word` of a tag-0 word or a value declared a fixnum (xav-a64-csp-fix-names): no heap pointer, mapped to `b1`
# too (xav-a64-csp-fxk-p).
# local
def xav_a64_csp_gc_names(eqv: dict[Any, Any], af) -> dict[Any, Any]:
    if vecp(af):
        return xav_a64_csp_tag0_prop(
            af,
            eqv,
            xav_a64_csp_entry_fix_names(
                af,
                eqv,
                0,
                16,
                xav_list_fold(
                    (lambda m, b: xav_list_fold(
                        (lambda m2, pi: (
                            map_put(m2, xav_a64_csp_root(eqv, head(head(nth(0, pi))), 16), sym("tag0"))
                            if (pairp(nth(0, pi)) and
                                pairp(head(nth(0, pi))) and
                                ((al_equal(nth(1, pi), "l.fix.word") and
                                        al_truthy(xav_air_clauses_has_attr_p(nth(3, pi), "tag0"))) or
                                    al_truthy(xav_a64_csp_air_tag0_p(pi))))
                            else m2
                        )),
                        m,
                        al_at(b, 3)
                    )),
                    al_map_fold((lambda m, nm, x: map_put(m, xav_a64_csp_root(eqv, nm, 16), sym("tag0"))), al_map_fold((lambda m, nm, ty: (map_put(m, nm, sym("b1")) if al_equal(ty, "b1") else m)), xav_a64_csp_val_roots(eqv, al_at(af, 3)), al_at(af, 3)), al_at(af, 11)),
                    al_at(af, 1)
                )
            ),
            3
        )
    else:
        return {}

# Token names a GC slot may hold: the identity-class root (xav-a64-csp-eqv) of every `val`-typed value (an
# `l.fix.word` of a tag-0 word or a re-typing copy reuses its operand's bits).
# local
def xav_a64_csp_val_roots(eqv: dict[Any, Any], vt) -> dict[Any, Any]:
    if mapp(vt):
        return al_map_fold((lambda m, nm, ty: (map_put(m, xav_a64_csp_root(eqv, nm, 16), True) if al_equal(ty, "val") else m)), {}, vt)
    else:
        return {}

# Identity classes of `af`: every destination of a one-operand identity instruction (xav-a64-csp-copy-op-p, or
# `l.fix.word` of a tag-0 word) maps to its operand, extended with the producer's copy bindings `al`; a value's
# class root (xav-a64-csp-root) names its token.
# local
def xav_a64_csp_eqv(af, al: dict[Any, Any]) -> dict[Any, Any]:
    if (not vecp(af)):
        return al
    else:
        return xav_list_fold(
            (lambda m, b: xav_list_fold(
                (lambda m2, pi: (
                    lambda vs:
                        (
                            map_put(m2, head(head(nth(0, pi))), head(vs))
                            if (pairp(nth(0, pi)) and
                                (tail(nth(0, pi)) is None) and
                                al_num_eq(xav_list_len(vs), 1) and
                                (al_truthy(xav_a64_csp_copy_op_p(nth(1, pi))) or
                                    (al_equal(nth(1, pi), "l.fix.word") and
                                        al_truthy(xav_air_clauses_has_attr_p(nth(3, pi), "tag0")))))
                            else m2
                        )
                )(xav_a64_csp_uses(pi, None))),
                m,
                al_at(b, 3)
            )),
            al,
            al_at(af, 1)
        )

# Def map `dm` (`j -> ((name slot strong-p) ...)`) as the token writes `j -> ((token slot . root-p) ...)`: `(v . ROOT)` for an
# anchor inside its instruction's own range, the weak `(w . ROOT)` for one in a neighbour its lowering merged into (a
# weak token proves availability but carries no type), ROOT the name's identity-class root.
# local
def xav_a64_csp_canon_defs(dm: dict[Any, Any], eqv: dict[Any, Any]) -> dict[Any, Any]:
    return al_map_fold((lambda m, j, ws: map_put(m, j, xav_list_fold(
        (lambda a, w: cons(
            cons(
                cons((sym("v") if al_truthy(nth(2, w)) else sym("w")), xav_a64_csp_root(eqv, nth(0, w), 16)),
                cons(nth(1, w), al_equal(xav_a64_csp_root(eqv, nth(0, w), 16), nth(0, w)))
            ),
            a
        )),
        None,
        ws
    ))), {}, dm)

# True when anchor index `j` lies inside the own hot range of the AIR position `ds` = `(bid idx pos)` and the next
# position of the block has code of its own (an empty next range means a two-instruction fusion whose code, owned by
# this position, computes the next instruction's result: the binding is then weak).
# local
def xav_a64_csp_in_own_p(hm: dict[Any, Any], ds: list[Any], j: int) -> bool:
    h = al_map_get_or(hm, xav_a64_csp_pk(nth(0, ds), nth(1, ds)), None)
    h2 = al_map_get_or(hm, xav_a64_csp_pk(nth(0, ds), al_wrap((nth(1, ds) + 1))), None)
    return (
        pairp(h) and
        (
            al_bool((j >= nth(0, h))) and
            (al_bool((j < nth(1, h))) and al_bool((not (pairp(h2) and al_num_eq(nth(0, h2), nth(1, h2))))))
        )
    )

# True when some value of the live set `live` has `nm` as its alias root.
# local
def xav_a64_csp_live_root_p(live: dict[Any, Any], al: dict[Any, Any], nm: str) -> bool:
    return al_map_fold((lambda acc, k, x: (acc if al_truthy(acc) else al_equal(xav_a64_csp_root(al, k, 16), nm))), None, live)

# `(g f sp-p)` call fact of call record `r`: result registers kept fresh (one GPR and one FP result for a single-result
# AIR call, all eight of each otherwise) and whether the call is a safepoint.
# local
def xav_a64_csp_call_fact(af, r: list[Any]) -> list[Any]:
    o = nth(1, r)
    if (vecp(af) and al_equal(xav_a64_csp_head(o), "air")):
        pi = xav_a64_csp_air_ins(af, nth(1, o), nth(2, o))
        if (pairp(pi) and (xav_list_len(nth(0, pi)) <= 1)):
            return [1, 1, al_bool(al_num_eq(nth(2, r), 1))]
        else:
            return [8, 8, al_bool(al_num_eq(nth(2, r), 1))]
    else:
        return [8, 8, al_bool(al_num_eq(nth(2, r), 1))]

# Root of value name `nm` through the alias map `al` (at most 16 steps).
# local
def xav_a64_csp_root(al: dict[Any, Any], nm: str, k: int) -> str:
    if ((k <= 0) or (not (nm in al))):
        return nm
    else:
        return xav_a64_csp_root(al, al.get(nm), al_wrap((k - 1)))

# `m` with the start of every duplicate run of the owners ov[j, n) (an instruction owned by a `dup` range whose
# predecessor is no duplicate of the same block) mapped to its block: control entering the copy enters that block (its
# edge renames apply there, a pass placed the copy after other code without a label).
# local
def xav_a64_csp_dup_starts(ov: list[Any], j: int, n: int, m: dict[Any, Any]) -> dict[Any, Any]:
    if (j >= n):
        return m
    else:
        o = al_at(ov, j)
        p = al_at(ov, al_wrap((j - 1)))
        return xav_a64_csp_dup_starts(ov, al_wrap((j + 1)), n, (
            map_put(m, j, al_at(o, 0))
            if (vecp(o) and
                al_equal(al_at(o, 2), "dup") and
                (not (vecp(p) and al_equal(al_at(p, 2), "dup") and al_num_eq(al_at(p, 0), al_at(o, 0)))) and
                (not (j in m)))
            else m
        ))

# Map `index -> bid` of the start of every AIR block whose hot ranges hold code (the rename points of the token pass).
# local
def xav_a64_csp_bstarts(af: list[Any], hm: dict[Any, Any]) -> dict[Any, Any]:
    return xav_list_fold(
        (lambda m, b: (
            lambda bid:
                (
                    lambda h0:
                        (
                            lambda ht:
                                (
                                    map_put(m, nth(0, h0), bid)
                                    if (pairp(h0) and pairp(ht) and (nth(0, h0) < nth(1, ht)) and (not (nth(0, h0) in m)))
                                    else m
                                )
                        )(al_map_get_or(hm, xav_a64_csp_pk(bid, al_len(al_at(b, 6))), None))
                )(al_map_get_or(hm, xav_a64_csp_pk(bid, 0), None))
        )(al_at(b, 0))),
        {},
        al_at(af, 1)
    )

# Check one verified AArch64 MIR entry `fent` (instruction vector `imap`, liveness CFG `cfg` or nil) against the cold
# safepoint rules under the prepared dump module `lmod` (xav-a64-csp-prep): (values ok msg). A `-v2` dump rejects an
# entry without its 7th evidence element before this shard runs, and a `-v1` dump reaches it only with `--legacy-dump`.
def xav_a64_csp_check(fent: list[Any], imap, cfg, lmod) -> tuple[bool, str]:
    if (not al_num_eq(xav_list_len(fent), 7)):
        return (True, "OK")
    else:
        prep = (
            lmod
            if (vecp(lmod) and (al_len(lmod) > 1) and al_eq(al_at(lmod, 0), sym("csp-prep")))
            else xav_a64_csp_prep(lmod, None, None)
        )
        ev = nth(6, fent)
        if (al_truthy(al_at(prep, 4)) and
            pairp(ev) and
            (xav_list_len(ev) >= 3) and
            al_equal(xav_a64_csp_find_sec(tail(tail(ev)), None), "evidence lacks its (csp-v1 ...) section")):
            return (True, "OK")
        else:
            err = xav_a64_csp_check_ev(prep, fent, ev, (imap if vecp(imap) else vec(*(nth(4, fent)))))
            if (err is None):
                return (True, "OK")
            else:
                return (None, (str(nth(0, fent)) + ": [A-CSP] " + err))

