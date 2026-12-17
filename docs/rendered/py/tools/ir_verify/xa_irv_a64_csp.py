# [Alien pure view (python) | 225 fns, 0 structs | 0 effectful]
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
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

# Verifier noreturn routine set (`bl` of one is followed by `brk #0`): every `rt_err_*` except returning `rt_err_i64_msg`,
# plus the bounds, divide, stack, fuel, capability and out-of-memory traps.
def xav_a64_csp_noreturn_p(lbl: Any) -> bool:
    return (
        (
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
                                        (
                                            al_equal(lbl, "rt_gc_oom") or
                                            (al_equal(lbl, "rt_fatal_str") or al_equal(lbl, "rt_b_error_str"))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
            if (not al_equal(lbl, "rt_err_i64_msg"))
            else None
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
        return xav_a64_csp_const(v, al_wrap((i + 1)), k, r, ((
            lambda nv:
                (nv if (al_truthy(fixnump(nv)) and (nv >= 0)) else -1)
        )(xav_a64_movw_k48(sym("movz"), xav_i2(ins), xav_i3(ins))) if (al_eq(head(ins), sym("movz")) and
            al_equal(xav_i1(ins), r) and
            al_truthy(fixnump(xav_i2(ins))) and
            al_truthy(fixnump(xav_i3(ins)))) else ((
            lambda nv:
                (nv if (al_truthy(fixnump(nv)) and (nv >= 0)) else -1)
        )(xav_a64_movk_k48(acc, xav_i2(ins), xav_i3(ins))) if (al_eq(head(ins), sym("movk")) and
            al_equal(xav_i1(ins), r) and
            (acc >= 0) and
            al_truthy(fixnump(xav_i2(ins))) and
            al_truthy(fixnump(xav_i3(ins)))) else (-1 if (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(r)), 0)) else acc))))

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
        return reverse(xav_list_fold((lambda acc, e: (acc if al_equal(head(e), r) else cons(e, acc))), None, xb))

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
    return reverse(
        xav_list_fold(
            (lambda acc, e: (cons(e, acc) if al_num_eq((wm & xav_bit(head(e))), 0) else acc)),
            None,
            xb
        )
    )

# Constant registers `kb` (`(reg . value)`) after `ins`: `movz` defines, `movk` updates, any other write drops.
# local
def xav_a64_csp_kb_step(ins: list[Any], kb: Any) -> Any:
    op = head(ins)
    d = xav_i1(ins)
    wm = xav_a64_gpr_write_mask(ins)
    old = (xav_a64_csp_alist(d, kb) if al_truthy(fixnump(d)) else None)
    kb1 = xav_a64_csp_xb_drop_mask(kb, wm)
    if (al_eq(op, sym("movz")) and al_truthy(fixnump(xav_i2(ins))) and al_truthy(fixnump(xav_i3(ins)))):
        nv = xav_a64_movw_k48(sym("movz"), xav_i2(ins), xav_i3(ins))
        if al_truthy(fixnump(nv)):
            return cons(cons(d, nv), kb1)
        else:
            return kb1
    elif (al_eq(op, sym("movk")) and
        pairp(old) and
        al_truthy(fixnump(tail(old))) and
        al_truthy(fixnump(xav_i2(ins))) and
        al_truthy(fixnump(xav_i3(ins)))):
        nv = xav_a64_movk_k48(tail(old), xav_i2(ins), xav_i3(ins))
        if al_truthy(fixnump(nv)):
            return cons(cons(d, nv), kb1)
        else:
            return kb1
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

# True when vector register `r` holds a nil vector at `j`: its last write in v(p, j] is `v-dup-gpr d2` of a GPR holding 7.
# local
def xav_a64_csp_vnil_p(v: list[Any], p: int, j: int, r: Any) -> bool:
    if (j <= p):
        return None
    elif (not al_num_eq((xav_a64_fp_dest_mask(al_at(v, j)) & xav_a64_vbit(r)), 0)):
        ins = al_at(v, j)
        return (
            al_eq(head(ins), sym("v-dup-gpr")) and
            (
                al_eq(xav_i1(ins), sym("d2")) and
                al_bool(al_num_eq(xav_a64_csp_const(v, al_wrap((p + 1)), j, xav_i3(ins), -1), 7))
            )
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
        return (al_eq(xav_i1(ins), sym("d2")) and (al_equal(xav_i3(ins), 16) or al_equal(xav_i3(ins), 17)))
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
        "rt_f64_from_i64_u",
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
        "rt_w1f_u8_copy_fast",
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
        "rt_aead_aes256_ecb_hw",
        "rt_aead_aes_ecb_hw",
        "rt_aead_aes128_cbcmac_hw",
        "rt_aead_aes128_ctr_hw",
        "rt_aead_chacha20_block_hw",
        "rt_aead_chacha20_xor_hw",
        "rt_aead_aes128_gcm_hw",
        "rt_aead_aes256_gcm_hw",
        "rt_aead_aes128_gcm_fast_hw",
        "rt_aead_aes256_gcm_fast_hw",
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
        "rt_mut_bytes_len",
        "rt_mut_bytes_u8_at",
        "rt_mut_bytes_u16_at",
        "rt_mut_bytes_u32_at",
        "rt_mut_bytes_set_u8",
        "rt_mut_bytes_set_u16",
        "rt_mut_bytes_set_u32",
        "rt_mut_bytes_set_i64",
        "rt_mut_bytes_fill",
        "rt_mut_bytes_copy_from",
        "rt_mut_bytes_swizzle4",
        "rt_mut_bytes_color_conv",
        "rt_mut_bytes_png_unfilter",
        "rt_mut_bytes_yuv420_to_rgba",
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
        "rt_ffi_read_u16",
        "rt_ffi_write_u16",
        "rt_ffi_write_i64",
        "rt_ffi_write_f64",
        "rt_ffi_write_f32",
        "rt_ffi_read_f64_u",
        "rt_ffi_read_f32_u",
        "rt_ffi_write_f64_u",
        "rt_ffi_write_f32_u",
        "rt_ffi_err_int_ovf",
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
        "rt_ffi_write_i64_dec",
        "rt_ffi_crc32",
        "rt_ffi_crc32c",
        "rt_ffi_find_byte",
        "rt_ffi_write_i32_vec",
        "rt_ffi_zc_aes128_gcm_seal",
        "rt_ffi_zc_aes128_gcm_open",
        "rt_ffi_zc_aes128_gcm_open_noclobb",
        "rt_ffi_zc_aes256_gcm_seal",
        "rt_ffi_zc_aes256_gcm_open",
        "rt_ffi_zc_aes256_gcm_open_noclobb",
        "rt_ffi_zc_chacha20_poly1305_seal",
        "rt_ffi_zc_chacha20_poly1305_open",
        "rt_ffi_zc_chacha20_poly1305_open_noclobb",
        "rt_ffi_zc_sha256",
        "rt_ffi_zc_hmac_sha256",
        "rt_ffi_zc_hmac_sha256_trunc",
        "rt_ffi_zc_aes128_ecb_block",
        "rt_ffi_zc_aes256_ecb_block",
        "rt_ffi_zc_chacha20_block",
        "rt_ffi_zc_chacha20_hp_mask",
        "rt_ffi_zc_chacha20_xor",
        "rt_ffi_zc_aes128_ecb_ctx_init",
        "rt_ffi_zc_aes128_ecb_ctx_encrypt_block",
        "rt_ffi_zc_aes128_ecb_ctx_hp_mask",
        "rt_ffi_zc_aes128_ecb_ctx_wipe",
        "rt_ffi_zc_aes256_ecb_ctx_init",
        "rt_ffi_zc_aes256_ecb_ctx_encrypt_block",
        "rt_ffi_zc_aes256_ecb_ctx_hp_mask",
        "rt_ffi_zc_aes256_ecb_ctx_wipe",
        "rt_ffi_zc_aes128_gcm_ctx_init",
        "rt_ffi_zc_aes128_gcm_ctx_seal",
        "rt_ffi_zc_aes128_gcm_ctx_open",
        "rt_ffi_zc_aes128_gcm_ctx_open_noclobb",
        "rt_ffi_zc_aes128_gcm_ctx_wipe",
        "rt_ffi_zc_aes256_gcm_ctx_init",
        "rt_ffi_zc_aes256_gcm_ctx_seal",
        "rt_ffi_zc_aes256_gcm_ctx_open",
        "rt_ffi_zc_aes256_gcm_ctx_open_noclobb",
        "rt_ffi_zc_aes256_gcm_ctx_wipe",
        "rt_ffi_zc_hkdf_sha256_extract",
        "rt_ffi_zc_hkdf_sha256_expand",
        "rt_ffi_zc_hkdf_sha256_expand_label",
        "rt_ext_bytes_f32_dot_at_u",
        "rt_ext_bytes_f32_l2_at_u",
        "rt_r5_fdct8x8_hw",
        "rt_r5_idct8x8_hw",
        "rt_r5_png_unfilter_hw",
        "rt_r5_media_ext_hw",
        "rt_r5_inflate_hw",
        "rt_r5_color_hw",
        "rt_r5_jdec_hw",
        "rt_r5_jenc_hw",
        "rt_r5_vp8_lpf_hw",
        "rt_r5_vp8l_xform_hw",
        "rt_simd_batch_hw",
        "rt_ffi_memcpy_raw",
        "rt_b_secret_slot_aes128_hp_mask5"
    ]

# nogc runtime routines that are still no no-heap-regs callees (arena, variadic argv, GC metadata, `rt_w1d_has_nan_mmap`-
# reaching equality/map helpers that read `x27`, and the fixnum helpers), the verifier's copy of `xa-be-a64-rt-nhr-p`'s exclusions.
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
                "rt_b_error_str",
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
                "rt_b_equal",
                "rt_equal_bool",
                "rt_b_assoc",
                "rt_b_member",
                "rt_b_map_get",
                "rt_b_map_has",
                "rt_b_map_get_raw",
                "rt_b_map_has_raw",
                "rt_b_map_get_sym_raw",
                "rt_b_map_has_sym_raw",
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

# True when every element of constant vector `v` in `[i, n)` is a tagged fixnum (no heap pointers).
# local
def xav_a64_csp_vec_all_fix_p(v: list[Any], i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif (not al_truthy(fixnump(al_at(v, i)))):
        return None
    else:
        return xav_a64_csp_vec_all_fix_p(v, al_wrap((i + 1)), n)

# Map `data-name -> elem-count` for unique all-fixnum `(data NAME vec #(...))` literals, blacklisting any duplicate `data` name.
# local
def xav_a64_csp_fix_vecs_raw(items) -> dict[Any, Any]:
    return head(xav_list_fold(
        (lambda st, it: (
            (
                lambda nm:
                    (
                        lambda m:
                            (
                                lambda seen:
                                    (cons((map_del(m, nm) if (nm in m) else m), seen) if (nm in seen) else (cons(map_put(m, nm, al_len(nth(3, it))), map_put(seen, nm, True)) if (al_num_eq(xav_list_len(it), 4) and
                                        al_equal(xav_a64_csp_atom(nth(2, it)), "vec") and
                                        vecp(nth(3, it)) and
                                        al_truthy(xav_a64_csp_vec_all_fix_p(nth(3, it), 0, al_len(nth(3, it))))) else cons(m, map_put(seen, nm, True))))
                            )(tail(st))
                    )(head(st))
            )(xav_a64_csp_atom(nth(1, it)))
            if (pairp(it) and al_equal(xav_a64_csp_head(it), "data") and (xav_list_len(it) >= 2))
            else st
        )),
        cons({}, {}),
        (items if (pairp(items) and (xav_list_len(items) >= 0)) else None)
    ))

# Return the candidate data name when `af` is a 0-param, 1-block pure getter `(= (v0 val) (h.const (data dn))) (ret v0)`.
# local
def xav_a64_csp_fv_getter_dn(af: list[Any], cands: dict[Any, Any]) -> str:
    nm = al_at(af, 0)
    if ((not al_num_eq(xav_list_len(al_at(af, 4)), 0)) or
        (not al_num_eq(al_at(af, 6), 1)) or
        al_truthy(member(nm, ["main", "__main", "__init", "xa-cli-main"]))):
        return ""
    else:
        b = al_at(al_at(af, 10), 0)
        is_ = al_at(b, 3)
        tm = al_at(b, 4)
        if (pairp(is_) and
            (tail(is_) is None) and
            pairp(tm) and
            al_equal(nth(1, tm), "ret") and
            al_num_eq(xav_list_len(nth(2, tm)), 1) and
            symbolp(nth(0, nth(2, tm)))):
            pi = head(is_)
            ds = nth(0, pi)
            args = nth(2, pi)
            if (al_equal(nth(1, pi), "h.const") and
                pairp(ds) and
                (tail(ds) is None) and
                pairp(head(ds)) and
                al_equal(head(head(ds)), str(nth(0, nth(2, tm)))) and
                al_num_eq(xav_list_len(args), 1) and
                pairp(head(args)) and
                al_equal(xav_a64_csp_head(head(args)), "data") and
                al_num_eq(xav_list_len(head(args)), 2)):
                dn = xav_a64_csp_atom(nth(1, head(args)))
                if (dn in cands):
                    return dn
                else:
                    return ""
            else:
                return ""
        else:
            return ""

# Collect any atom in nested form `x` whose string form is a key of `keys` into `acc`.
# local
def xav_a64_csp_fv_collect_keys(x, keys: dict[Any, Any], acc: dict[Any, Any]) -> dict[Any, Any]:
    if pairp(x):
        return xav_a64_csp_fv_collect_keys(tail(x), keys, xav_a64_csp_fv_collect_keys(head(x), keys, acc))
    elif (symbolp(x) or stringp(x)):
        s = xav_a64_csp_atom(x)
        if (s in keys):
            return map_put(acc, s, True)
        else:
            return acc
    else:
        return acc

# Find dead pure 0-arg fixvec getters in `fns` that have zero callers or address references in AIR `fns` and MIR `mir-fns`.
# local
def xav_a64_csp_fv_dead_getters(fns: dict[Any, Any], labels: dict[Any, Any], mir_fns: list[Any], cands: dict[Any, Any]) -> dict[Any, Any]:
    gt = al_map_fold((lambda m, k, af: (lambda dn: (m if al_equal(dn, "") else map_put(m, k, dn)))(xav_a64_csp_fv_getter_dn(af, cands))), {}, fns)
    if al_num_eq(al_len(gt), 0):
        return {}
    else:
        l2g = al_map_fold((lambda m, k, _dn: (lambda lb: (m if al_equal(lb, "") else map_put(m, lb, k)))(al_map_get_or(labels, k, ""))), {}, gt)
        r1 = al_map_fold((lambda acc, k, af: (
            acc
            if (k in gt)
            else xav_list_fold(
                (lambda m2, b: xav_a64_csp_fv_collect_keys(nth(2, al_at(b, 4)), gt, xav_list_fold((lambda m3, pi: xav_a64_csp_fv_collect_keys(nth(2, pi), gt, m3)), m2, al_at(b, 3)))),
                acc,
                al_at(af, 1)
            )
        )), {}, fns)
        r2 = xav_list_fold(
            (lambda acc, fe: (
                acc
                if ((not pairp(fe)) or (xav_list_len(fe) < 5) or (str(nth(0, fe)) in l2g))
                else (
                    lambda a1:
                        (
                            lambda jts:
                                xav_a64_csp_fv_collect_keys(jts, l2g, a1)
                        )((nth(5, fe) if (xav_list_len(fe) >= 6) else None))
                )(xav_list_fold(
                        (lambda m2, ins: (
                            xav_a64_csp_fv_collect_keys(tail(ins), l2g, m2)
                            if (pairp(ins) and (not al_eq(head(ins), sym("lbl"))))
                            else m2
                        )),
                        acc,
                        nth(4, fe)
                    ))
            )),
            r1,
            mir_fns
        )
        return al_map_fold((lambda m, k, dn: (
            lambda lb:
                (m if ((k in r1) or ((not al_equal(lb, "")) and (lb in r2))) else map_put(m, k, dn))
        )(al_map_get_or(labels, k, ""))), {}, gt)

# Merge candidate data name `dn` into `fvars[v]`, returning `(cons fvars' bad')` (marking conflicts in `bad`).
# local
def xav_a64_csp_fv_bind_var(v: str, dn: str, fvars: dict[Any, Any], bad: dict[Any, Any]) -> tuple[Any, Any]:
    if (not (v in fvars)):
        return cons(map_put(fvars, v, dn), bad)
    elif al_equal(fvars.get(v), dn):
        return cons(fvars, bad)
    else:
        return cons(fvars, map_put(map_put(bad, dn, True), fvars.get(v), True))

# True when nested form `x` contains symbol/string atom matching `v`.
# local
def xav_a64_csp_fv_form_uses_var(x, v: str) -> bool:
    if pairp(x):
        return al_or(
            xav_a64_csp_fv_form_uses_var(head(x), v),
            lambda: xav_a64_csp_fv_form_uses_var(tail(x), v)
        )
    elif (symbolp(x) or stringp(x)):
        return al_equal(xav_a64_csp_atom(x), v)
    else:
        return None

# Seed `fvars` (var -> dn) and immediate `bad` disqualifications for one AIR function `af` against `cands`.
# local
def xav_a64_csp_fv_seed_fn(af: list[Any], cands: dict[Any, Any]) -> tuple[Any, Any]:
    return xav_list_fold(
        (lambda st, b: (
            lambda st1:
                (
                    lambda thits:
                        (
                            st1
                            if al_num_eq(al_len(thits), 0)
                            else cons(head(st1), al_map_fold((lambda m, k, _v: map_put(m, k, True)), tail(st1), thits))
                        )
                )(xav_a64_csp_fv_collect_keys(nth(2, al_at(b, 4)), cands, {}))
        )(xav_list_fold(
                (lambda s, pi: (
                    lambda ds:
                        (
                            lambda op:
                                (
                                    lambda args:
                                        (
                                            lambda hits:
                                                (
                                                    s
                                                    if al_num_eq(al_len(hits), 0)
                                                    else (
                                                        lambda s1:
                                                            s1
                                                    )((
                                                            xav_a64_csp_fv_bind_var(head(head(ds)), head(map_keys(hits)), head(s), tail(s))
                                                            if ((al_equal(op, "h.const") or al_equal(op, "l.const-sym") or al_equal(op, "l.global")) and
                                                                pairp(ds) and
                                                                (tail(ds) is None) and
                                                                pairp(head(ds)) and
                                                                al_num_eq(al_len(hits), 1))
                                                            else cons(head(s), al_map_fold((lambda m, k, _v: map_put(m, k, True)), tail(s), hits))
                                                        ))
                                                )
                                        )(xav_a64_csp_fv_collect_keys(args, cands, {}))
                                )(nth(2, pi))
                        )(nth(1, pi))
                )(nth(0, pi))),
                st,
                al_at(b, 3)
            ))),
        cons({}, {}),
        al_at(af, 1)
    )

# Propagate `fvars` across copies/refines/selects and block-parameter edges in `af` up to `rem` iterations.
# local
def xav_a64_csp_fv_prop_edges(ps: list[Any], es: list[Any], fvars: dict[Any, Any], bad: dict[Any, Any]) -> tuple[Any, Any]:
    if ((ps is None) or (es is None)):
        return cons(fvars, bad)
    else:
        a = head(es)
        an = (str(a) if symbolp(a) else "")
        st1 = (
            xav_a64_csp_fv_bind_var(head(head(ps)), fvars.get(an), fvars, bad)
            if ((not al_equal(an, "")) and (an in fvars))
            else cons(fvars, bad)
        )
        return xav_a64_csp_fv_prop_edges(tail(ps), tail(es), head(st1), tail(st1))

# One propagation sweep over `af`'s blocks for `xav-a64-csp-fv-prop-fn`.
# local
def xav_a64_csp_fv_prop_step(af: list[Any], fvars: dict[Any, Any], bad: dict[Any, Any], strict_esc: bool) -> tuple[Any, Any]:
    bvec = al_at(af, 10)
    succs = al_at(af, 7)
    return xav_list_fold(
        (lambda st, b: (
            lambda st1:
                xav_list_fold(
                    (lambda s, e: xav_a64_csp_fv_prop_edges(al_at(al_at(bvec, head(e)), 2), tail(e), head(s), tail(s))),
                    st1,
                    al_at(succs, al_at(b, 0))
                )
        )(xav_list_fold(
                (lambda s, pi: (
                    lambda ds:
                        (
                            lambda op:
                                (
                                    lambda us:
                                        (
                                            lambda prop_op:
                                                (
                                                    xav_list_fold(
                                                        (lambda s2, u: (
                                                            xav_a64_csp_fv_bind_var(head(head(ds)), head(s2).get(u), head(s2), tail(s2))
                                                            if (u in head(s2))
                                                            else s2
                                                        )),
                                                        s,
                                                        us
                                                    )
                                                    if (al_truthy(prop_op) and pairp(ds) and (tail(ds) is None) and pairp(head(ds)))
                                                    else s
                                                )
                                        )(al_or(
                                                member(op, ["h.check", "h.refine", "l.copy", "h.copy", "l.mov", "l.select"]),
                                                lambda: (
                                                    member(
                                                        op,
                                                        [
                                                            "l.cast",
                                                            "l.val.bits",
                                                            "l.fix.word",
                                                            "l.int.to.ptr",
                                                            "l.ptr.to.int",
                                                            "l.add",
                                                            "l.sub",
                                                            "l.or",
                                                            "l.and"
                                                        ]
                                                    )
                                                    if (not al_truthy(strict_esc))
                                                    else None
                                                )
                                            ))
                                )(xav_a64_csp_uses(pi, None))
                        )(nth(1, pi))
                )(nth(0, pi))),
                st,
                al_at(b, 3)
            ))),
        cons(fvars, bad),
        al_at(af, 1)
    )

# Repeat `xav-a64-csp-fv-prop-step` until `fvars` stabilizes (at most `rem` sweeps); fail closed by marking all `cands` bad on exhaustion.
# local
def xav_a64_csp_fv_prop_fn(af: list[Any], fvars: dict[Any, Any], bad: dict[Any, Any], cands: dict[Any, Any], strict_esc: bool, rem: int) -> tuple[Any, Any]:
    if (rem <= 0):
        return cons(fvars, al_map_fold((lambda m, k, _v: map_put(m, k, True)), bad, cands))
    else:
        nx = xav_a64_csp_fv_prop_step(af, fvars, bad, strict_esc)
        if (al_num_eq(al_len(head(nx)), al_len(fvars)) and al_num_eq(al_len(tail(nx)), al_len(bad))):
            return nx
        else:
            return xav_a64_csp_fv_prop_fn(af, head(nx), tail(nx), cands, strict_esc, al_wrap((rem - 1)))

# True when using fixvec variable `v` in AIR instruction `pi = (dsts op args clauses)` is provably read-only / non-escaping.
# local
def xav_a64_csp_fv_use_ok_p(pi: list[Any], v: str, strict_esc: bool) -> bool:
    op = nth(1, pi)
    args = nth(2, pi)
    if (al_equal(op, "l.load") and
        al_num_eq(xav_list_len(args), 3) and
        symbolp(nth(1, args)) and
        al_equal(str(nth(1, args)), v) and
        (not al_truthy(xav_a64_csp_fv_form_uses_var(nth(0, args), v))) and
        (not al_truthy(xav_a64_csp_fv_form_uses_var(nth(2, args), v)))):
        return True
    elif (al_equal(op, "l.loadx") and
        al_num_eq(xav_list_len(args), 5) and
        symbolp(nth(1, args)) and
        al_equal(str(nth(1, args)), v) and
        (not al_truthy(xav_a64_csp_fv_form_uses_var(nth(2, args), v)))):
        return True
    elif (al_equal(op, "call.rt") and
        al_equal(xav_a64_csp_callee(args), "rt_b_vec_ref") and
        al_num_eq(xav_list_len(args), 3) and
        symbolp(nth(1, args)) and
        al_equal(str(nth(1, args)), v) and
        (not al_truthy(xav_a64_csp_fv_form_uses_var(nth(2, args), v)))):
        return True
    elif al_truthy(member(op, ["h.check", "h.refine", "l.copy", "h.copy", "l.mov"])):
        return True
    elif (al_equal(op, "l.select") and
        al_num_eq(xav_list_len(args), 3) and
        (not al_truthy(xav_a64_csp_fv_form_uses_var(nth(0, args), v)))):
        return True
    elif ((not al_truthy(strict_esc)) and
        ((al_equal(op, "call.rt") and al_equal(xav_a64_csp_callee(args), "rt_b_cons")) or
            al_truthy(member(
                op,
                [
                    "l.cast",
                    "l.val.bits",
                    "l.fix.word",
                    "l.int.to.ptr",
                    "l.ptr.to.int",
                    "l.add",
                    "l.sub",
                    "l.or",
                    "l.and"
                ]
            )))):
        return True
    else:
        return None

# Whole-module AIR immutability filter: remove any `cands` entry ever stored through or escaping in any AIR function.
# local
def xav_a64_csp_fv_air_filter(fns: dict[Any, Any], cands: dict[Any, Any], dead_getters: dict[Any, Any], strict_esc: bool) -> dict[Any, Any]:
    if al_num_eq(al_len(cands), 0):
        return cands
    else:
        bad = al_map_fold((lambda bmap, fnm, af: (
            bmap
            if (fnm in dead_getters)
            else (
                lambda s0:
                    (
                        bmap
                        if (al_num_eq(al_len(head(s0)), 0) and al_num_eq(al_len(tail(s0)), 0))
                        else (
                            lambda sp:
                                (
                                    lambda fvars:
                                        (
                                            lambda b1:
                                                xav_list_fold(
                                                    (lambda bm, blk: (
                                                        lambda bm1:
                                                            (
                                                                lambda tm:
                                                                    (
                                                                        lambda top:
                                                                            (
                                                                                bm1
                                                                                if (al_equal(top, "jump") or ((not al_truthy(strict_esc)) and al_equal(top, "ret")))
                                                                                else xav_list_fold(
                                                                                    (lambda m2, u: (map_put(m2, fvars.get(u), True) if (u in fvars) else m2)),
                                                                                    bm1,
                                                                                    xav_a64_csp_uses(tm, True)
                                                                                )
                                                                            )
                                                                    )((nth(1, tm) if pairp(tm) else ""))
                                                            )(al_at(blk, 4))
                                                    )(xav_list_fold(
                                                            (lambda m2, pi: xav_list_fold(
                                                                (lambda m3, u: (
                                                                    map_put(m3, fvars.get(u), True)
                                                                    if ((u in fvars) and (not al_truthy(xav_a64_csp_fv_use_ok_p(pi, u, strict_esc))))
                                                                    else m3
                                                                )),
                                                                m2,
                                                                xav_a64_csp_uses(pi, None)
                                                            )),
                                                            bm,
                                                            al_at(blk, 3)
                                                        ))),
                                                    b1,
                                                    al_at(af, 1)
                                                )
                                        )(al_map_fold((lambda m, k, _v: map_put(m, k, True)), bmap, tail(sp)))
                                )(head(sp))
                        )(xav_a64_csp_fv_prop_fn(af, head(s0), tail(s0), cands, strict_esc, 16))
                    )
            )(xav_a64_csp_fv_seed_fn(af, cands))
        )), {}, fns)
        if al_num_eq(al_len(bad), 0):
            return cands
        else:
            return al_map_fold((lambda m, k, v: (m if (k in bad) else map_put(m, k, v))), {}, cands)

# Verified immutable all-fixnum `(data NAME vec #(...))` map for `items` (`strict-esc`: require AIR uses be strictly
# `l.load`/`l.loadx`/`rt_b_vec_ref` only; always rejects duplicate `(data ...)` names and any AIR/MIR mutation or MIR leak).
def xav_a64_csp_fix_vecs_safe(items, fns: dict[Any, Any], labels: dict[Any, Any], mir_fns: list[Any], strict_esc: bool) -> dict[Any, Any]:
    c0 = xav_a64_csp_fix_vecs_raw(items)
    if al_num_eq(al_len(c0), 0):
        return c0
    else:
        dg = xav_a64_csp_fv_dead_getters(fns, labels, mir_fns, c0)
        c1 = xav_a64_csp_fv_air_filter(fns, c0, dg, strict_esc)
        return xav_a64_csp_fv_mir_filter(mir_fns, fns, labels, c1, dg, items, strict_esc)

# Shared helper for `xav-a64-gc-add-fixvecs`: verified-immutable `data -> len` map from raw `lmod` + `mir-fns`.
def xav_a64_csp_fix_vecs_gc(lmod, mir_fns: list[Any]) -> dict[Any, Any]:
    items = (tail(tail(lmod)) if (pairp(lmod) and pairp(tail(lmod))) else None)
    c0 = xav_a64_csp_fix_vecs_raw(items)
    if al_num_eq(al_len(c0), 0):
        return c0
    else:
        fns = xav_list_fold(
            (lambda m, it: (
                (lambda af: (map_put(m, al_at(af, 0), af) if vecp(af) else m))(xav_a64_csp_air_fn(it))
                if (pairp(it) and al_equal(xav_a64_csp_head(it), "func") and (xav_list_len(it) >= 6))
                else m
            )),
            {},
            (items if (xav_list_len(items) >= 0) else None)
        )
        return xav_a64_csp_fix_vecs_safe(items, fns, xav_a64_csp_labels(mir_fns, {}), mir_fns, True)

# Prepared module of a dump for the csp shard: `(vec 'csp-prep lmod fns nhr legacy-p labels nogc rpfix fix-vecs apfix clofix)`
# with `fns` the parsed AIR function models by name, `nhr` the no-heap-regs function set, `labels` AIR name -> entry
# label, `fix-vecs` the verified-immutable all-fixnum static `(data NAME vec #(...))` map, and MIR-verified `(rpfix, apfix, clofix)`
# maps (empty by default, fail-closed). A nil `lmod` prepares an AIR-free dump.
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
    labels = xav_a64_csp_labels(mir_fns, {})
    cands = al_map_fold((lambda m, k, af: (lambda d: (m if (d is None) else map_put(m, k, d)))(xav_a64_csp_nhr_fn_deps(af, nogc))), {}, fns)
    return [
        sym("csp-prep"),
        lmod,
        fns,
        xav_a64_csp_nhr_fix(cands),
        xav_a64_csp_legacy_p(rt_tbls),
        labels,
        nogc,
        {},
        xav_a64_csp_fix_vecs_safe(items, fns, labels, mir_fns, True),
        {},
        {}
    ]

# Like xav-a64-csp-prep, recording whether `form` uses a historical `-v1` root under `--legacy-dump`.
def xav_a64_csp_prep_form(form, lmod, mir_fns, rt_tbls: list[Any]) -> list[Any]:
    p = xav_a64_csp_prep(lmod, mir_fns, rt_tbls)
    return map_put(p, 4, (al_equal(nth(1, xav_mir_dump_root_of(form, "a64")), 1) if al_truthy(al_at(p, 4)) else None))

# Like xav-a64-csp-prep-form, attaching MIR-verified inter-procedural `(rpfix, apfix, clofix)` maps to slots 7, 9, 10.
def xav_a64_csp_prep_form_fix(form, lmod, mir_fns, rt_tbls: list[Any], rpfix: XaiStrIntMap, apfix: dict[Any, Any], clofix: XaiStrIntMap) -> list[Any]:
    return map_put(map_put(map_put(xav_a64_csp_prep_form(form, lmod, mir_fns, rt_tbls), 7, rpfix), 9, apfix), 10, clofix)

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
        return xav_a64_csp_air_fn_mk(name, blks, bforms, b2i, fparams, (tail(head(body0)) if al_truthy(has_a) else None), xav_a64_csp_bparam_fix((tail(bforms) if pairp(bforms) else None), {}))

# Collect block-parameter names carrying a `(fix)` annotation in `bforms` (used strictly fail-closed to downgrade
# non-`tag0` incoming edges to `gcok` on rename, never to grant `tag0` provenance).
# local
def xav_a64_csp_bparam_fix(bforms: list[Any], m: dict[Any, Any]) -> dict[Any, Any]:
    if (not pairp(bforms)):
        return m
    else:
        b = head(bforms)
        __th_1 = (nth(2, b) if (pairp(b) and (xav_list_len(b) >= 3) and pairp(nth(2, b))) else None)
        __th_2 = xav_list_fold(
            (lambda acc, p: (
                map_put(acc, xav_a64_csp_atom(nth(0, p)), True)
                if (pairp(p) and
                    al_num_eq(xav_list_len(p), 3) and
                    (symbolp(nth(0, p)) or stringp(nth(0, p))) and
                    al_equal(xav_a64_csp_atom(nth(1, p)), "val") and
                    pairp(nth(2, p)) and
                    al_truthy(xav_list_fold(
                        (lambda a, f: (a if al_truthy(a) else al_equal(xav_a64_csp_atom(f), "fix"))),
                        None,
                        nth(2, p)
                    )))
                else acc
            )),
            m,
            __th_1
        )
        return xav_a64_csp_bparam_fix(tail(bforms), __th_2)

# Assemble the model of xav-a64-csp-air-fn from its parsed blocks.
# local
def xav_a64_csp_air_fn_mk(name: str, blks: list[Any], bforms: list[Any], b2i: dict[Any, Any], fparams: list[Any], fattrs: list[Any], fixp: dict[Any, Any]) -> list[Any]:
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
        fixp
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
                lambda op_edges:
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
                    )((xav_append_fast(tg, op_edges) if al_truthy(ok) else op_edges))
            )(reverse(
                    xav_list_fold(
                        (lambda a, pi: xav_list_fold((lambda r, e: cons(e, r)), a, xav_air_collect_blk_opnds_loop(nth(2, pi), None))),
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
    return member(op, ["call", "call.u", "call.rt", "call.clo", "h.mv.call", "call.ext", "call.ext.raw"])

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
        inter = xav_a64_csp_tinter(xav_a64_csp_tnames(a), xav_a64_csp_tnames(b))
        res = xav_a64_csp_tmk((sym("f0") if (al_truthy(xav_a64_csp_tag0_p(a, gcs)) and
            al_truthy(xav_a64_csp_tag0_p(b, gcs)) and
            (al_eq(head(a), sym("f0")) or
                al_eq(head(b), sym("f0")) or
                (not al_truthy(xav_a64_csp_tag0_p(xav_a64_csp_tmk(sym("w"), inter), gcs))))) else (sym("v") if (al_eq(head(a), sym("v")) and al_eq(head(b), sym("v"))) else sym("w"))), inter)
        if ((al_truthy(xav_a64_csp_dp_join_p(a, gcs)) or al_truthy(xav_a64_csp_dp_join_p(b, gcs))) and
            (not al_truthy(xav_a64_csp_dp_join_p(res, gcs)))):
            if (al_truthy(xav_a64_csp_gc_safe_p(a, gcs)) and al_truthy(xav_a64_csp_gc_safe_p(b, gcs))):
                return sym("gcok")
            else:
                return sym("dp")
        else:
            return res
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
        ns = xav_a64_csp_tnames(x)
        return (
            (
                xav_list_fold(
                    (lambda acc, nm: (al_bool((not al_eq(al_map_get_or(gcs, nm, None), True))) if al_truthy(acc) else None)),
                    True,
                    ns
                )
                if al_truthy(xav_list_fold(
                    (lambda acc, nm: (
                        acc
                        if al_truthy(acc)
                        else al_bool((not (member(al_map_get_or(gcs, nm, None), [sym("b1"), sym("tag0")]) is None)))
                    )),
                    None,
                    ns
                ))
                else None
            )
            if pairp(ns)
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
    return xav_a64_csp_st_fill(0, [{}, sym("undef"), {}, xav_a64_csp_tmap_entry(0, {})], (lambda r: (cons(sym("f"), 0) if al_num_eq(r, 29) else (cons(sym("tc"), 0) if al_num_eq(r, 28) else (sym("unk") if al_num_eq(r, 31) else cons(sym("e"), r))))))

# State of a block reached only by the unwinder or an address (no CFG predecessor): every token unknown.
# local
def xav_a64_csp_st_unknown() -> list[Any]:
    return xav_a64_csp_st_fill(0, [{}, sym("unk"), {}, {}], (lambda r: (cons(sym("f"), 0) if al_num_eq(r, 29) else (cons(sym("tc"), 0) if al_num_eq(r, 28) else sym("unk")))))

# 68-slot state with register `r < 64` set by `f` and the four trailing slots `tail`, built from index `r`.
# local
def xav_a64_csp_st_fill(r: int, tail_2: list[Any], f) -> list[Any]:
    return vec(*(append(xav_a64_csp_st_regs(63, f, None), tail_2)))

# Register tokens `f(0) .. f(r)` as a list.
# local
def xav_a64_csp_st_regs(r: int, f, acc: list[Any]) -> list[Any]:
    if (r < 0):
        return acc
    else:
        return xav_a64_csp_st_regs(al_wrap((r - 1)), f, cons(f(r), acc))

# Join of two states (slot by slot; frame words absent on one side read as its absent-word token; `kmap`/`tmap` intersected).
# local
def xav_a64_csp_st_join(a: list[Any], b: list[Any], gcs: dict[Any, Any]) -> list[Any]:
    da = al_at(a, 65)
    db = al_at(b, 65)
    fa = al_at(a, 64)
    fb = al_at(b, 64)
    ka = al_at(a, 66)
    kb = al_at(b, 66)
    tm = xav_a64_csp_tmap_join(al_at(a, 67), al_at(b, 67))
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
    km = (ka if al_eq(ka, kb) else ({} if (al_num_eq(al_len(ka), 0) or al_num_eq(al_len(kb), 0)) else al_map_fold((lambda m, r, c1: (map_put(m, r, c1) if ((r in kb) and al_num_eq(c1, kb.get(r))) else m)), {}, ka)))
    return map_put(map_put(map_put(map_put(xav_a64_csp_reg_join(a, b, 0, a, gcs), 64, fm), 65, xav_a64_csp_tjoin(da, db, gcs)), 66, km), 67, tm)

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
                (
                    (
                        (
                            (
                                al_map_fold((lambda ok, k, v1: (
                                    (al_bool((k in al_at(b, 67))) and al_bool(al_num_eq(v1, (al_at(b, 67)).get(k))))
                                    if al_truthy(ok)
                                    else None
                                )), True, al_at(a, 67))
                                if al_truthy(al_map_fold((lambda ok, r, c1: (
                                    (al_bool((r in al_at(b, 66))) and al_bool(al_num_eq(c1, (al_at(b, 66)).get(r))))
                                    if al_truthy(ok)
                                    else None
                                )), True, al_at(a, 66)))
                                else None
                            )
                            if al_truthy(al_map_fold((lambda ok, k, t1: (al_equal(t1, al_map_get_or(al_at(b, 64), k, sym("none"))) if al_truthy(ok) else None)), True, al_at(a, 64)))
                            else None
                        )
                        if al_num_eq(al_len(al_at(a, 67)), al_len(al_at(b, 67)))
                        else None
                    )
                    if al_num_eq(al_len(al_at(a, 66)), al_len(al_at(b, 66)))
                    else None
                )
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
                        al_truthy(xav_a64_csp_tok_has_p(x, head(xav_a64_csp_tnames(fr))))) else (map_put(m, head(pr), tn(pr)) if (pairp(fr) and al_eq(head(fr), sym("k")) and al_equal(x, fr)) else (map_put(m, head(pr), tn(pr)) if (pairp(fr) and al_eq(head(fr), sym("c")) and al_truthy(xav_a64_csp_gc_safe_p(x, tail(fr)))) else (map_put(m, head(pr), tn(pr)) if (pairp(fr) and al_eq(head(fr), sym("c0")) and al_truthy(xav_a64_csp_tag0_p(x, tail(fr)))) else (map_put(m, head(pr), tn(pr)) if (pairp(fr) and al_eq(head(fr), sym("cf")) and al_truthy(xav_a64_csp_fxk_p(x, tail(fr)))) else (map_put(m, head(pr), tn(pr)) if (pairp(fr) and
                        al_eq(head(fr), sym("sel")) and
                        al_truthy(xav_a64_csp_sel_match_p(x, tail(fr), gcs))) else m)))))))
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
                                    ((
                                        lambda tm:
                                            (
                                                lambda t1:
                                                    [al_at(acc, 0), map_put(tm, fr, t1), al_at(acc, 2)]
                                            )((
                                                    xav_a64_csp_tok_add(tm.get(fr), tail(to))
                                                    if ((fr in tm) and pairp(to) and stringp(tail(to)))
                                                    else to
                                                ))
                                    )(al_at(acc, 1)) if ((not al_truthy(fixnump(head(pr)))) and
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
            lambda cur:
                (
                    lambda t1:
                        (
                            lambda t2:
                                (map_put(s2, k, t2) if (k >= 0) else map_put(s2, 64, map_put(al_at(s2, 64), k, t2)))
                        )((
                                cons(sym("f0"), tail(t1))
                                if (pairp(t1) and
                                    al_truthy(xav_a64_csp_tag0_p(cur, gcs)) and
                                    (not al_truthy(xav_a64_csp_tag0_p(t1, gcs))))
                                else t1
                            ))
                )(xav_a64_csp_tok_add(cur, nm))
        )((al_at(s2, k) if (k >= 0) else al_map_get_or(al_at(s2, 64), k, sym("unk"))))), s1, hits)

# Token `x` renamed (xav-a64-csp-rename): a replaced entry token, or a value token without the redefined names `tos`
# and with every name `gm` maps one of its names to (preserving `f0` when an already-proven `tag0` word gains an alias
# of wider type, and `tag0`/`fxk`/`gcok` if the last name of a GC-safe word is dropped); any other token unchanged.
# local
def xav_a64_csp_ren_tok(x, gm: dict[Any, Any], tm: dict[Any, Any], tos: dict[Any, Any], gcs: dict[Any, Any]) -> Any:
    ns = xav_a64_csp_tnames(x)
    if (pairp(x) and (x in tm)):
        r = tm.get(x)
        if (pairp(r) and
            al_truthy(member(head(r), [sym("v"), sym("w")])) and
            al_truthy(xav_a64_csp_tag0_p(x, gcs)) and
            (not al_truthy(xav_a64_csp_tag0_p(r, gcs)))):
            return cons(sym("f0"), tail(r))
        else:
            return r
    elif (ns is None):
        return x
    else:
        r0 = xav_a64_csp_tmk(head(x), xav_list_fold(
            (lambda acc, nm: append(al_map_get_or(gm, nm, None), (acc if (nm in tos) else cons(nm, acc)))),
            None,
            ns
        ))
        r = (
            cons(sym("f0"), tail(r0))
            if (pairp(r0) and
                al_truthy(xav_a64_csp_tag0_p(x, gcs)) and
                (not al_truthy(xav_a64_csp_tag0_p(r0, gcs))))
            else r0
        )
        if ((not al_eq(r, sym("unk"))) and
            ((not al_truthy(xav_a64_csp_dp_join_p(x, gcs))) or al_truthy(xav_a64_csp_dp_join_p(r, gcs)))):
            return r
        elif al_truthy(xav_a64_csp_tag0_p(x, gcs)):
            return sym("tag0")
        elif al_truthy(xav_a64_csp_fxk_p(x, gcs)):
            return sym("fxk")
        elif al_truthy(xav_a64_csp_gc_safe_p(x, gcs)):
            return sym("gcok")
        else:
            return sym("unk")

# Token `x` with the name `nm` added (preserving `f0` for unnamed proven `tag0` / fixnum-constant words, else weak `w`).
# local
def xav_a64_csp_tok_add(x, nm) -> Any:
    if pairp(xav_a64_csp_tnames(x)):
        return xav_a64_csp_tmk(head(x), cons(nm, xav_a64_csp_tnames(x)))
    elif (al_eq(x, sym("tag0")) or
        (pairp(x) and al_eq(head(x), sym("k")) and al_num_eq((tail(x) & 7), 0))):
        return cons(sym("f0"), nm)
    else:
        return cons(sym("w"), nm)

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

# Exact signed 48-bit result `(k . v)` for `a + k` or `a - b` without 61-bit wrap; falls back to `'tag0` when low 3
# bits stay zero, else `fresh`.
# local
def xav_a64_csp_kadd_tok(a: int, b: int, sub_p: bool, fresh):
    if (al_truthy(xav_a64_k48_p(a)) and al_truthy(xav_a64_k48_p(b))):
        nv = (al_wrap((a - b)) if al_truthy(sub_p) else al_wrap((a + b)))
        if al_truthy(xav_a64_k48_p(nv)):
            return cons(sym("k"), nv)
        elif al_num_eq((nv & 7), 0):
            return sym("tag0")
        else:
            return fresh
    elif (al_num_eq((a & 7), 0) and al_num_eq((b & 7), 0)):
        return sym("tag0")
    else:
        return fresh

# Exact signed 48-bit result for `a +/- (b << sh)` without 61-bit `fxshl`/`fx+` wrap, or nil when any intermediate
# or result leaves `[-2^48, 2^48 - 1]`.
# local
def xav_a64_csp_lsl_k48(a: int, b: int, sh: int, sub_p: bool) -> int | None:
    if (not (al_truthy(xav_a64_k48_p(a)) and al_truthy(xav_a64_k48_p(b)) and (sh >= 0) and (sh <= 48))):
        return None
    else:
        lim = (281474976710656 if al_num_eq(sh, 0) else (281474976710656 >> (sh & 63)))
        if ((b >= al_wrap((0 - lim))) and (b < lim)):
            term = al_wrap((b << (sh & 63)))
            nv = (al_wrap((a - term)) if al_truthy(sub_p) else al_wrap((a + term)))
            if al_truthy(xav_a64_k48_p(nv)):
                return nv
            else:
                return None
        else:
            return None

# Token of `a + k` for a token `a`: bounded frame/TC addresses and exact signed 48-bit constants offset without 61-bit
# wrap, overflowed frame/TC offsets widen to `fpu`/`tcu`, tag-000 words plus a multiple of 8 stay `tag0`, else `fresh`.
# local
def xav_a64_csp_tadd(a, k: int, fresh):
    if (pairp(a) and al_eq(head(a), sym("f"))):
        no = xav_a64_off_add(tail(a), k)
        if al_truthy(fixnump(no)):
            return cons(sym("f"), no)
        else:
            return sym("fpu")
    elif al_eq(a, sym("fpu")):
        return sym("fpu")
    elif (pairp(a) and al_eq(head(a), sym("tc"))):
        no = xav_a64_off_add(tail(a), k)
        if al_truthy(fixnump(no)):
            return cons(sym("tc"), no)
        else:
            return sym("tcu")
    elif al_eq(a, sym("tcu")):
        return sym("tcu")
    elif (pairp(a) and al_eq(head(a), sym("k"))):
        return xav_a64_csp_kadd_tok(tail(a), k, None, fresh)
    elif ((al_eq(a, sym("tag0")) or (pairp(a) and al_eq(head(a), sym("f0")))) and al_num_eq((k & 7), 0)):
        return sym("tag0")
    else:
        return fresh

# Token of a register add / subtract of tokens `a` and `b`: frame/TC address plus bounded constant exact, any other mix
# with a frame/TC address `fpu`/`tcu`, two signed 48-bit constants folded without 61-bit wrap, two tag-000 words stay `tag0`, else `fresh`.
# local
def xav_a64_csp_tadd_r(a, b, sub_p: bool, fresh, gcs: dict[Any, Any]):
    kc = (lambda x: (pairp(x) and al_eq(head(x), sym("k"))))
    if (al_truthy(kc(b)) and (not al_truthy(kc(a)))):
        return xav_a64_csp_tadd(a, (al_wrap((0 - tail(b))) if al_truthy(sub_p) else tail(b)), (sym("fpu") if al_truthy(xav_a64_csp_frame_tok_p(a)) else (sym("tcu") if al_truthy(xav_a64_csp_tc_tok_p(a)) else (sym("tag0") if (al_num_eq((tail(b) & 7), 0) and al_truthy(xav_a64_csp_tag0_p(a, gcs))) else fresh))))
    elif (al_truthy(kc(a)) and
        (not al_truthy(sub_p)) and
        (al_truthy(xav_a64_csp_frame_tok_p(b)) or al_truthy(xav_a64_csp_tc_tok_p(b)))):
        return xav_a64_csp_tadd(b, tail(a), (sym("fpu") if al_truthy(xav_a64_csp_frame_tok_p(b)) else sym("tcu")))
    elif (al_truthy(kc(a)) and
        (not al_truthy(kc(b))) and
        al_num_eq((tail(a) & 7), 0) and
        al_truthy(xav_a64_csp_tag0_p(b, gcs))):
        return sym("tag0")
    elif (al_truthy(kc(a)) and al_truthy(kc(b))):
        return xav_a64_csp_kadd_tok(tail(a), tail(b), sub_p, fresh)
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

# Low 64-bit scalar view of FP register token `x`: unwraps a 128-bit splat constant `(qk . v)` to `(k . v)`.
def xav_a64_csp_ftok(x):
    if (pairp(x) and al_eq(head(x), sym("qk"))):
        return cons(sym("k"), tail(x))
    else:
        return x

# State after store `ins` at `j` through a frame base of offset `o` (its span from xav-a64-csp-store-span): 8-byte X
# and D words take their source tokens, nil-vector Q words the vector's constant, partial and other words fresh.
# local
def xav_a64_csp_step_store(st: list[Any], ins: list[Any], j: int, o: int, cx: list[Any]) -> list[Any]:
    sp = xav_a64_csp_store_span(ins)
    lo = al_wrap((o + head(tail(sp))))
    hi = al_wrap((o + tail(tail(sp))))
    op = head(ins)
    fr = cons(sym("i"), al_wrap((al_wrap((j * 64)) + 62)))
    ws = (lambda __xar_k: ([cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), None))] if al_equal(__xar_k, sym("stur-x")) or al_equal(__xar_k, sym("str-x")) else ([cons(lo, xav_a64_csp_ftok(al_at(st, al_wrap((32 + xav_i1(ins))))))] if al_equal(__xar_k, sym("stur-d")) or al_equal(__xar_k, sym("str-d")) else ([
        cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), None)),
        cons(al_wrap((lo + 8)), xav_a64_csp_gtok(st, xav_i2(ins), None))
    ] if al_equal(__xar_k, sym("stp-off")) else ([
        cons(lo, xav_a64_csp_ftok(al_at(st, al_wrap((32 + xav_i1(ins)))))),
        cons(al_wrap((lo + 8)), xav_a64_csp_ftok(al_at(st, al_wrap((32 + xav_i2(ins))))))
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

# Narrow FP register slots `[r, e)` to their low 64-bit scalar view (AAPCS64 callees preserve `d8..d15`, not `q8..q15`).
# local
def xav_a64_csp_q_narrow(st: list[Any], r: int, e: int) -> list[Any]:
    if (r >= e):
        return st
    else:
        x = al_at(st, r)
        nx = xav_a64_csp_ftok(x)
        return xav_a64_csp_q_narrow((st if al_eq(nx, x) else map_put(st, r, nx)), al_wrap((r + 1)), e)

# State after a call at `j`: the result registers `x0 .. x(g-1)` and `d0 .. d(f-1)` fresh, every other caller-saved
# register (`x0..x18`, `x30`, `d0..d7`, `d16..d31`) clobbered, callee-saved `v8..v15` narrowed to low 64-bit `d8..d15`;
# at a safepoint (`sp-p`) every `val` token outside the root registers and the GC footprint (`nn` slots) turns stale.
# local
def xav_a64_csp_step_call(st: list[Any], j: int, g: int, f: int, sp_p: bool, vt: Any, nn: int, raw: dict[Any, Any]) -> list[Any]:
    s1 = xav_a64_csp_clob_range(st, 0, 19, g, j)
    s2c = xav_a64_csp_clob_range(xav_a64_csp_clob_range(s1, 32, 40, al_wrap((32 + f)), j), 48, 64, 0, j)
    s2a = map_put(xav_a64_csp_q_narrow(s2c, 40, 48), 30, sym("clob"))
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
        xav_list_fold(
            (lambda acc, nm: (
                acc
                if al_truthy(acc)
                else (al_equal(al_map_get_or(vt, nm, "val"), "val") and al_bool((not (nm in raw))))
            )),
            None,
            xav_a64_csp_tnames(x)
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

# Step `csinc`/`csinv` in A-CSP using either an explicit `(k . C)` token or exact machine-computed `kmap` entry (slot 66).
# local
def xav_a64_csp_step_csop(op: str, st: list[Any], ins: list[Any], d: Any, j: int, cx: list[Any]) -> list[Any]:
    a = xav_a64_csp_gtok(st, xav_i2(ins), None)
    r2 = xav_i3(ins)
    b = xav_a64_csp_gtok(st, r2, None)
    kb = (tail(b) if (pairp(b) and al_eq(head(b), sym("k")) and al_truthy(fixnump(tail(b)))) else ((al_at(st, 66)).get(r2) if (al_truthy(fixnump(r2)) and (r2 >= 0) and (r2 < 31) and (r2 in al_at(st, 66))) else None))
    if (al_truthy(fixnump(kb)) and (kb >= -140737488355328) and (kb < 140737488355327)):
        return xav_a64_csp_gset(st, d, xav_a64_csp_csel_tok(
            a,
            cons(sym("k"), (al_wrap((kb + 1)) if al_eq(op, sym("csinc")) else (kb ^ -1))),
            al_at(cx, 6)
        ))
    else:
        return xav_a64_csp_step_mem(st, ins, j, cx)

# Token after `movz`/`movn` (`op`, 16-bit `imm`, halfword `hw`): exact signed 48-bit `(k . v)`, `tag0` for a wider
# fixnum (low 3 bits clear), else fresh `fr`.
# local
def xav_a64_csp_movw_tok(op, imm, hw, fr):
    if (not (al_truthy(fixnump(imm)) and al_truthy(fixnump(hw)) and (hw >= 0) and (hw <= 3))):
        return fr
    else:
        nv = xav_a64_movw_k48(op, imm, hw)
        if al_truthy(fixnump(nv)):
            return cons(sym("k"), nv)
        elif al_truthy((
            (al_bool((hw > 0)) or al_bool(al_num_eq((imm & 7), 0)))
            if al_eq(op, sym("movz"))
            else (al_bool(al_num_eq(hw, 0)) and al_bool(al_num_eq((imm & 7), 7)))
        )):
            return sym("tag0")
        else:
            return fr

# Token after `movk` (`imm`, halfword `hw`) on prior token `c`: updates exact signed 48-bit `(k . v)`, keeps `tag0`
# when upper halfwords (`hw > 0`) preserve low-3-bit zero provenance, keeps frame/TC/pointer taint, else `fr`.
# local
def xav_a64_csp_movk_tok(c, imm, hw, cx: list[Any], fr):
    if (pairp(c) and
        al_eq(head(c), sym("k")) and
        al_truthy(fixnump(tail(c))) and
        al_truthy(fixnump(imm)) and
        al_truthy(fixnump(hw))):
        nv = xav_a64_movk_k48(tail(c), imm, hw)
        if al_truthy(fixnump(nv)):
            return cons(sym("k"), nv)
        elif ((hw > 0) and (hw <= 3) and al_num_eq((tail(c) & 7), 0)):
            return sym("tag0")
        else:
            return fr
    elif (al_eq(c, sym("tag0")) and al_truthy(fixnump(hw)) and (hw > 0) and (hw <= 3)):
        return sym("tag0")
    elif al_truthy(xav_a64_csp_frame_tok_p(c)):
        return sym("fpu")
    elif al_truthy(xav_a64_csp_tc_tok_p(c)):
        return sym("tcu")
    elif al_truthy(xav_a64_csp_ptr_src_p(c, al_at(cx, 2), al_at(cx, 6))):
        return cons(sym("dp"), tail(fr))
    else:
        return fr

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
    elif al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")):
        return xav_a64_csp_gset(st, d, xav_a64_csp_movw_tok(op, xav_i2(ins), xav_i3(ins), fr))
    elif al_equal(__xar_case_k, sym("ubfm")):
        c = xav_a64_csp_gtok(st, xav_i2(ins), None)
        if ((not al_truthy(xav_a64_csp_frame_tok_p(c))) and
            (not al_truthy(xav_a64_csp_tc_tok_p(c))) and
            (not al_truthy(xav_a64_csp_ptr_src_p(c, al_at(cx, 2), al_at(cx, 6)))) and
            al_truthy(fixnump(xav_i3(ins))) and
            al_truthy(fixnump(xav_i4(ins))) and
            (xav_i4(ins) >= 0) and
            (xav_i4(ins) < xav_i3(ins)) and
            (((xav_i3(ins) >= 1) and (xav_i3(ins) <= 61)) or
                ((xav_i3(ins) >= 1) and (xav_i3(ins) <= 63) and al_truthy(xav_a64_csp_tag0_p(c, al_at(cx, 6)))))):
            return xav_a64_csp_gset(st, d, sym("tag0"))
        else:
            return xav_a64_csp_step_mem(st, ins, j, cx)
    elif al_equal(__xar_case_k, sym("csel")):
        return xav_a64_csp_step_csel(st, ins, d, cx)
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
    elif al_equal(__xar_case_k, sym("csinc")) or al_equal(__xar_case_k, sym("csinv")):
        return xav_a64_csp_step_csop(op, st, ins, d, j, cx)
    elif al_equal(__xar_case_k, sym("orr-r-lsl")) or al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsl")) or al_equal(__xar_case_k, sym("eor-r-lsl")) or al_equal(__xar_case_k, sym("and-r-lsl")):
        a = xav_a64_csp_gtok(st, xav_i2(ins), None)
        b = xav_a64_csp_gtok(st, xav_i3(ins), None)
        sh = xav_i4(ins)
        if ((not al_truthy(xav_a64_csp_frame_tok_p(a))) and
            (not al_truthy(xav_a64_csp_frame_tok_p(b))) and
            (not al_truthy(xav_a64_csp_tc_tok_p(a))) and
            (not al_truthy(xav_a64_csp_tc_tok_p(b))) and
            al_truthy(fixnump(sh)) and
            (sh >= 0) and
            (sh < 64)):
            if ((al_eq(op, sym("add-r-lsl")) or al_eq(op, sym("sub-r-lsl"))) and
                pairp(a) and
                al_eq(head(a), sym("k")) and
                pairp(b) and
                al_eq(head(b), sym("k")) and
                al_truthy(fixnump(xav_a64_csp_lsl_k48(tail(a), tail(b), sh, al_eq(op, sym("sub-r-lsl")))))):
                return xav_a64_csp_gset(st, d, cons(sym("k"), xav_a64_csp_lsl_k48(tail(a), tail(b), sh, al_eq(op, sym("sub-r-lsl")))))
            elif ((not al_truthy(xav_a64_csp_ptr_src_p(a, al_at(cx, 2), al_at(cx, 6)))) and
                (not al_truthy(xav_a64_csp_ptr_src_p(b, al_at(cx, 2), al_at(cx, 6)))) and
                al_truthy((
                    lambda a_t0, b_t0:
                        (
                            (a_t0 if al_truthy(a_t0) else b_t0)
                            if al_eq(op, sym("and-r-lsl"))
                            else (b_t0 if al_truthy(a_t0) else None)
                        )
                )(xav_a64_csp_tag0_p(a, al_at(cx, 6)), (True if (sh >= 3) else xav_a64_csp_tag0_p(b, al_at(cx, 6)))))):
                return xav_a64_csp_gset(st, d, sym("tag0"))
            else:
                return xav_a64_csp_step_mem(st, ins, j, cx)
        else:
            return xav_a64_csp_step_mem(st, ins, j, cx)
    elif al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("eor-bm")):
        c = xav_a64_csp_gtok(st, xav_i2(ins), None)
        m8 = (
            (
                (
                    al_bool((xav_i3(ins) > 0)) and
                    (
                        al_bool((xav_i3(ins) <= 61)) and
                        (al_bool((xav_i4(ins) >= 0)) and al_bool((xav_i4(ins) < xav_i3(ins))))
                    )
                )
                if al_truthy(fixnump(xav_i4(ins)))
                else None
            )
            if al_truthy(fixnump(xav_i3(ins)))
            else None
        )
        if (al_truthy(m8) and
            (not al_truthy(xav_a64_csp_frame_tok_p(c))) and
            (not al_truthy(xav_a64_csp_tc_tok_p(c))) and
            (not al_truthy(xav_a64_csp_ptr_src_p(c, al_at(cx, 2), al_at(cx, 6)))) and
            (al_eq(op, sym("and-bm")) or al_truthy(xav_a64_csp_tag0_p(c, al_at(cx, 6))))):
            return xav_a64_csp_gset(st, d, sym("tag0"))
        elif (pairp(c) and
            al_eq(head(c), sym("k")) and
            al_truthy(fixnump(tail(c))) and
            al_equal(xav_i3(ins), 0) and
            al_truthy(fixnump(xav_i4(ins))) and
            (xav_i4(ins) >= 0) and
            (xav_i4(ins) < 59)):
            m = al_wrap((al_wrap((1 << (al_wrap((xav_i4(ins) + 1)) & 63))) - 1))
            return xav_a64_csp_gset(st, d, cons(
                sym("k"),
                (lambda __xar_k: ((tail(c) & m) if al_equal(__xar_k, sym("and-bm")) else (((tail(c) & al_wrap((-1 - m))) | m) if al_equal(__xar_k, sym("orr-bm")) else (tail(c) ^ m))))(op)
            ))
        else:
            return xav_a64_csp_step_mem(st, ins, j, cx)
    elif al_equal(__xar_case_k, sym("and-bm0")) or al_equal(__xar_case_k, sym("orr-bm0")) or al_equal(__xar_case_k, sym("eor-bm0")):
        c = xav_a64_csp_gtok(st, xav_i2(ins), None)
        if (al_truthy(fixnump(xav_i3(ins))) and
            al_truthy(fixnump(xav_i4(ins))) and
            al_truthy(xav_a64_gc_bm0_fix_p(xav_i3(ins), xav_i4(ins))) and
            (not al_truthy(xav_a64_csp_frame_tok_p(c))) and
            (not al_truthy(xav_a64_csp_tc_tok_p(c))) and
            (not al_truthy(xav_a64_csp_ptr_src_p(c, al_at(cx, 2), al_at(cx, 6)))) and
            (al_eq(op, sym("and-bm0")) or al_truthy(xav_a64_csp_tag0_p(c, al_at(cx, 6))))):
            return xav_a64_csp_gset(st, d, sym("tag0"))
        else:
            return xav_a64_csp_step_mem(st, ins, j, cx)
    elif al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("madd")) or al_equal(__xar_case_k, sym("msub")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("lslv")):
        s1 = xav_a64_csp_step_tag0(st, ins, d, al_at(cx, 2), al_at(cx, 6))
        if (s1 is None):
            return xav_a64_csp_step_mem(st, ins, j, cx)
        else:
            return s1
    elif al_equal(__xar_case_k, sym("movk")):
        return xav_a64_csp_gset(st, d, xav_a64_csp_movk_tok(xav_a64_csp_gtok(st, d, None), xav_i2(ins), xav_i3(ins), cx, fr))
    elif al_equal(__xar_case_k, sym("v-mov")):
        return map_put(st, al_wrap((32 + d)), al_at(st, al_wrap((32 + xav_i2(ins)))))
    elif al_equal(__xar_case_k, sym("fmov-dd")):
        return map_put(st, al_wrap((32 + d)), xav_a64_csp_ftok(al_at(st, al_wrap((32 + xav_i2(ins))))))
    elif al_equal(__xar_case_k, sym("fmov-xd")):
        return xav_a64_csp_gset(st, d, xav_a64_csp_ftok(al_at(st, al_wrap((32 + xav_i2(ins))))))
    elif al_equal(__xar_case_k, sym("fmov-dx")):
        return map_put(st, al_wrap((32 + d)), xav_a64_csp_gtok(st, xav_i2(ins), None))
    elif al_equal(__xar_case_k, sym("v-dup-gpr")):
        return map_put(st, al_wrap((32 + xav_i2(ins))), (
            lambda c:
                (cons(sym("qk"), tail(c)) if (pairp(c) and
                    al_eq(head(c), sym("k")) and
                    (al_eq(xav_i1(ins), sym("d2")) or al_num_eq(tail(c), 0))) else (sym("fpu") if al_truthy(xav_a64_csp_frame_tok_p(c)) else (sym("tcu") if al_truthy(xav_a64_csp_tc_tok_p(c)) else (cons(sym("dp"), tail(fr)) if al_truthy(xav_a64_csp_ptr_src_p(c, al_at(cx, 2), al_at(cx, 6))) else fr))))
        )(xav_a64_csp_gtok(st, xav_i3(ins), None)))
    elif al_equal(__xar_case_k, sym("bl")) or al_equal(__xar_case_k, sym("blr")):
        ci = al_map_get_or(al_at(cx, 1), j, [8, 8, True])
        s3 = xav_a64_csp_step_call(st, j, nth(0, ci), nth(1, ci), nth(2, ci), al_at(cx, 2), al_at(cx, 3), al_map_get_or(al_at(cx, 5), j, {}))
        rfm = (
            ((
                1
                if (al_truthy(xav_a64_gc_rt_fix_ret_p(xav_i1(ins))) or
                    (al_equal(xav_i1(ins), "rt_arena_exit") and
                        al_truthy(xav_a64_csp_tag0_p(al_at(st, 0), al_at(cx, 6)))))
                else 0
            ) | ((al_map_get_or(al_at(cx, 8), xav_i1(ins), 0) & 255) if (al_len(cx) > 8) else 0))
            if (al_eq(op, sym("bl")) and stringp(xav_i1(ins)))
            else 0
        )
        if (rfm > 0):
            return xav_a64_csp_mark_tag0_lanes(s3, 0, rfm)
        elif (al_eq(op, sym("bl")) and al_truthy(xav_a64_csp_rt_val_ret_p(xav_i1(ins)))):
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

# Apply one checked `l.select` def anchor `(sl tk)` onto `s` using `s0[sl]` and arm `specs`: accepts a matching `csel`
# or valid arm copy, clobbers a pure-variable heap-`val` `csel` with a definite wrong operand, and drops non-selects.
# local
def xav_a64_csp_apply_lsel(s: list[Any], s0: list[Any], sl: int, tk, src, specs: list[Any], gcs: dict[Any, Any], nm, kill_p) -> list[Any]:
    cur = al_at(s0, sl)
    s1 = xav_a64_csp_kill_if(s, nm, kill_p, gcs)
    if (pairp(cur) and al_eq(head(cur), sym("csel"))):
        if al_truthy(xav_a64_csp_sel_match_p(cur, specs, gcs)):
            return map_put(s1, sl, tk)
        elif ((not al_truthy(xav_a64_csp_specs_has_k_p(specs))) and
            (al_truthy(xav_a64_csp_def_wrong_sel_op_p(nth(1, cur), specs, gcs)) or
                al_truthy(xav_a64_csp_def_wrong_sel_op_p(nth(2, cur), specs, gcs)))):
            return map_put(s1, sl, sym("clob"))
        else:
            return s1
    elif ((not (src is None)) and al_truthy(xav_a64_csp_sel_op_ok_p(cur, specs, gcs))):
        return map_put(s1, sl, tk)
    elif ((not al_truthy(xav_a64_csp_specs_has_k_p(specs))) and
        ((pairp(cur) and al_eq(head(cur), sym("i"))) or al_truthy(xav_a64_csp_dp_tok_p(cur)))):
        return map_put(s1, sl, sym("clob"))
    else:
        return s1

# State after instruction `ins` at `j` with its checked def anchors applied: each `(token slot . root-p)` writes the token
# into the slot (the anchor of an identity-class root first drops the name from every older copy).
# An anchor on a register move or frame reload (xav-a64-csp-copy-src) also names the copied bits: when the source held a fresh word `(i . J)`, every copy of
# that word takes the value's token (a pass may compute a value into a scratch register and move it to the RA's
# register later, keeping a copy); when the source holds another AIR value, the move copies that value and the anchor
# claim is dropped (conservative: the claimed value is then just not held there).
# Exact machine-computed constant map `kmap` (GPR 0..30 -> 64-bit constant) after `ins` stepped `st` -> `s0`.
# Clears every GPR written by `ins` (plus x0..x18/x30 on calls and x16/x17 on labels), then records exact `(k . c)`
# constants computed by `xav-a64-csp-step-raw` or copied via `mov-rr`.
# local
def xav_a64_csp_step_kmap(st: list[Any], s0: list[Any], ins: list[Any]) -> dict[Any, Any]:
    km0 = al_at(st, 66)
    op = head(ins)
    wm = (1074266111 if al_truthy(member(op, [sym("bl"), sym("blr")])) else (196608 if al_eq(op, sym("lbl")) else xav_a64_gpr_write_mask(ins)))
    km1 = (
        km0
        if (al_num_eq(al_len(km0), 0) or al_num_eq(wm, 0))
        else al_map_fold((lambda m, r, c: (m if (not al_num_eq((wm & xav_bit(r)), 0)) else map_put(m, r, c))), {}, km0)
    )
    d = xav_i1(ins)
    if (al_truthy(fixnump(d)) and
        (d >= 0) and
        (d < 31) and
        (not al_truthy(member(op, [sym("bl"), sym("blr"), sym("lbl")]))) and
        (not al_num_eq((wm & xav_bit(d)), 0))):
        t0 = al_at(s0, d)
        if (pairp(t0) and al_eq(head(t0), sym("k")) and al_truthy(fixnump(tail(t0)))):
            return map_put(km1, d, tail(t0))
        elif (al_eq(op, sym("mov-rr")) and al_truthy(fixnump(xav_i2(ins))) and (xav_i2(ins) in km0)):
            return map_put(km1, d, km0.get(xav_i2(ins)))
        else:
            return km1
    else:
        return km1

# local
def xav_a64_csp_step(st: list[Any], ins: list[Any], j: int, cx: list[Any]) -> list[Any]:
    s0a = xav_a64_csp_step_raw(st, ins, j, cx)
    sp_p = (
        nth(2, al_map_get_or(al_at(cx, 1), j, [8, 8, True]))
        if al_truthy(member(head(ins), [sym("bl"), sym("blr")]))
        else None
    )
    tm = xav_a64_csp_step_tmap(st, ins, j, sp_p, al_at(cx, 6), (al_at(cx, 8) if (al_len(cx) > 8) else {}))
    s0 = (s0a if al_eq(tm, al_at(s0a, 67)) else map_put(s0a, 67, tm))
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
    s2 = xav_list_fold(
        (lambda s, d: (
            lambda sl:
                (
                    lambda src:
                        (
                            lambda tk:
                                (
                                    lambda specs:
                                        (s if (al_truthy(xav_a64_csp_frame_tok_p(al_at(s0, sl))) or
                                            al_truthy(xav_a64_csp_tc_tok_p(al_at(s0, sl)))) else (xav_a64_csp_apply_lsel(s, s0, sl, tk, src, specs, al_at(cx, 6), tail(head(d)), tail(tail(d))) if pairp(specs) else (s if pairp(xav_a64_csp_tnames(src)) else (xav_a64_csp_subst_tok(map_put(xav_a64_csp_kill_if(s, tail(head(d)), tail(tail(d)), al_at(cx, 6)), sl, tk), src, tk) if (pairp(src) and al_eq(head(src), sym("i"))) else map_put(xav_a64_csp_kill_if(s, tail(head(d)), tail(tail(d)), al_at(cx, 6)), sl, tk)))))
                                )((
                                        al_map_get_or(al_at(cx, 7), tail(head(d)), None)
                                        if ((al_len(cx) > 7) and pairp(head(d)))
                                        else None
                                    ))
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
    km = xav_a64_csp_step_kmap(st, s0, ins)
    if al_eq(km, al_at(s2, 66)):
        return s2
    else:
        return map_put(s2, 66, km)

# `st` with the value name `nm` dropped from every word (a def anchor of `nm` redefines it: older copies hold an older
# instance's bits, preserving `fxk`/`gcok` GC-safety when the last name of a GC-safe token is dropped).
# local
def xav_a64_csp_kill(st: list[Any], nm, gcs: dict[Any, Any]) -> list[Any]:
    rn = (lambda x: (
        (
            lambda r:
                (r if ((not al_eq(r, sym("unk"))) and
                    ((not al_truthy(xav_a64_csp_dp_join_p(x, gcs))) or al_truthy(xav_a64_csp_dp_join_p(r, gcs)))) else (sym("tag0") if al_truthy(xav_a64_csp_tag0_p(x, gcs)) else (sym("fxk") if al_truthy(xav_a64_csp_fxk_p(x, gcs)) else (sym("gcok") if al_truthy(xav_a64_csp_gc_safe_p(x, gcs)) else sym("unk")))))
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
        return xav_a64_csp_ftok(al_at(st, al_wrap((32 + xav_i2(ins)))))
    elif al_equal(__xar_case_k, sym("v-mov")):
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

# True when runtime helper `tgt` always returns a tagged fixnum (`(w & 7) == 0`) in `x0`.
def xav_a64_gc_rt_fix_ret_p(tgt: str) -> bool:
    return (
        al_equal(tgt, "rt_b_len") or
        (
            al_equal(tgt, "rt_b_length") or
            (
                al_equal(tgt, "rt_b_string_length") or
                (
                    al_equal(tgt, "rt_b_vec_len") or
                    (
                        al_equal(tgt, "rt_b_u8_vec_len") or
                        (
                            al_equal(tgt, "rt_b_i64_vec_len") or
                            (
                                al_equal(tgt, "rt_b_f64_vec_len") or
                                (
                                    al_equal(tgt, "rt_b_i32_vec_len") or
                                    (
                                        al_equal(tgt, "rt_b_f32_vec_len") or
                                        (
                                            al_equal(tgt, "rt_b_map_len") or
                                            (
                                                al_equal(tgt, "rt_b_slice_len") or
                                                (
                                                    al_equal(tgt, "rt_b_strbuf_len") or
                                                    (
                                                        al_equal(tgt, "rt_b_u8_vec_ref") or
                                                        (
                                                            al_equal(tgt, "rt_b_i32_vec_ref") or
                                                            (
                                                                al_equal(tgt, "rt_b_char_code") or
                                                                (
                                                                    al_equal(tgt, "rt_b_char_code_at") or
                                                                    (
                                                                        al_equal(tgt, "rt_b_bytes_u16_at") or
                                                                        (
                                                                            al_equal(tgt, "rt_b_bytes_u32_at") or
                                                                            (
                                                                                al_equal(tgt, "rt_b_bytes_find_byte") or
                                                                                (
                                                                                    al_equal(tgt, "rt_b_bytes_find_byte_in") or
                                                                                    (
                                                                                        al_equal(tgt, "rt_b_bytes_find_json_special") or
                                                                                        (
                                                                                            al_equal(tgt, "rt_b_bytes_find_html_special") or
                                                                                            (
                                                                                                al_equal(tgt, "rt_b_bytes_find_non_ascii") or
                                                                                                (
                                                                                                    al_equal(tgt, "rt_b_bytes_skip_ws") or
                                                                                                    (
                                                                                                        al_equal(tgt, "rt_b_bytes_skip_json_ws") or
                                                                                                        (
                                                                                                            al_equal(tgt, "rt_b_bytes_scan_atom") or
                                                                                                            (
                                                                                                                al_equal(tgt, "rt_b_bytes_crc32c") or
                                                                                                                (
                                                                                                                    al_equal(tgt, "rt_b_bytes_xxh32") or
                                                                                                                    (
                                                                                                                        al_equal(tgt, "rt_b_bytes_xxh64_low") or
                                                                                                                        (
                                                                                                                            al_equal(tgt, "rt_b_string_find") or
                                                                                                                            (
                                                                                                                                al_equal(tgt, "rt_ext_bytes_len") or
                                                                                                                                (
                                                                                                                                    al_equal(tgt, "rt_ext_bytes_u8_at") or
                                                                                                                                    (
                                                                                                                                        al_equal(tgt, "rt_ext_bytes_u16_at") or
                                                                                                                                        (
                                                                                                                                            al_equal(tgt, "rt_ext_bytes_u32_at") or
                                                                                                                                            (
                                                                                                                                                al_equal(tgt, "rt_ext_bytes_crc32c") or
                                                                                                                                                (
                                                                                                                                                    al_equal(tgt, "rt_ext_bytes_cmp_str_range") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(tgt, "rt_mut_bytes_len") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(tgt, "rt_mut_bytes_u8_at") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(tgt, "rt_mut_bytes_u16_at") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(tgt, "rt_mut_bytes_u32_at") or
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(tgt, "rt_b_i64_popcnt") or
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(tgt, "rt_b_i64_ctz") or
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(tgt, "rt_b_i64_clz") or
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(tgt, "rt_b_fx_add") or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(tgt, "rt_b_fx_sub") or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(tgt, "rt_b_fx_sub_v") or
                                                                                                                                                                                            (
                                                                                                                                                                                                al_equal(tgt, "rt_b_fx_mul") or
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(tgt, "rt_b_fx_div") or
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_equal(tgt, "rt_b_fx_mod") or
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_equal(tgt, "rt_ffi_read_i64_fx") or
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_equal(tgt, "rt_ffi_read_u8") or
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    al_equal(tgt, "rt_ffi_read_i32") or
                                                                                                                                                                                                                    (al_equal(tgt, "rt_ffi_read_u32") or al_equal(tgt, "rt_ffi_read_u32_be"))
                                                                                                                                                                                                                )
                                                                                                                                                                                                            )
                                                                                                                                                                                                        )
                                                                                                                                                                                                    )
                                                                                                                                                                                                )
                                                                                                                                                                                            )
                                                                                                                                                                                        )
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Mark multi-value `call`/`call.u` destinations `dsts[i]` whose lane `i < 8` is set in callee fixnum mask `cm`.
def xav_a64_gc_mv_call_fix(dsts, i: int, cm: int, acc: XaiStrSet) -> XaiStrSet:
    if ((not pairp(dsts)) or (i >= 8) or al_num_eq(cm, 0)):
        return acc
    else:
        d = head(dsts)
        dnm = (xav_air_id(head(d)) if pairp(d) else None)
        dty = (xav_air_id(nth(1, d)) if (pairp(d) and pairp(tail(d))) else "")
        hit = (stringp(dnm) and (al_equal(dty, "val") and al_bool((not al_num_eq((cm & xav_bit(i)), 0)))))
        return xav_a64_gc_mv_call_fix(tail(dsts), al_wrap((i + 1)), cm, (map_put(acc, dnm, True) if al_truthy(hit) else acc))

# Find index of `(lbl lbl)` in `imap[k..n)` matching label key `lbl` (`-1` if not found).
# local
def xav_a64_bcs_find_lbl(imap: list[Any], k: int, n: int, lbl: str) -> int:
    if (k >= n):
        return -1
    elif (al_eq(head(al_at(imap, k)), sym("lbl")) and al_equal(xav_lbl_key(xav_i1(al_at(imap, k))), lbl)):
        return k
    else:
        return xav_a64_bcs_find_lbl(imap, al_wrap((k + 1)), n, lbl)

# Extract normalized label key of control-transfer instruction `ins`, or nil.
# local
def xav_a64_bcs_br_tgt(ins: list[Any]) -> str | None:
    tg = (lambda __xar_k: (xav_i1(ins) if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) else (xav_i2(ins) if al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) else (xav_i3(ins) if al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) else None))))(head(ins))
    if (tg is None):
        return None
    else:
        k = xav_lbl_key(tg)
        if stringp(k):
            return k
        else:
            return None

# Build `(values ok lbl-to-bstart)` over `imap[k..n)`; returns `ok = nil` (fail closed) on any indirect `br`.
# local
def xav_a64_bcs_lbl_map(imap: list[Any], k: int, n: int, acc: XaiStrIntMap) -> tuple[bool, XaiStrIntMap]:
    if (k >= n):
        return (True, acc)
    else:
        ins = al_at(imap, k)
        op = head(ins)
        if al_eq(op, sym("br")):
            return (None, acc)
        elif al_eq(op, sym("lbl")):
            return xav_a64_bcs_lbl_map(imap, al_wrap((k + 1)), n, map_put(acc, xav_lbl_key(xav_i1(ins)), al_wrap((k + 1))))
        else:
            return xav_a64_bcs_lbl_map(imap, al_wrap((k + 1)), n, acc)

# True when any `(adr-lbl|adr-lbl-add _ lbl ...)` in `imap[k..n)` takes the address of a local label in `lmap`.
# local
def xav_a64_bcs_has_ataken_p(imap: list[Any], k: int, n: int, lmap: XaiStrIntMap) -> bool:
    if (k >= n):
        return None
    else:
        ins = al_at(imap, k)
        op = head(ins)
        if (al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("adr-lbl")) or al_equal(__xar_k, sym("adr-lbl-add")) else None))(op)) and
            (xav_lbl_key(xav_i2(ins)) in lmap)):
            return True
        else:
            return xav_a64_bcs_has_ataken_p(imap, al_wrap((k + 1)), n, lmap)

# One backward reachability sweep over `imap[k..n)`, adding block start `s` to `reach` whenever it can reach `reach`.
# local
def xav_a64_bcs_reach_sweep(imap: list[Any], k: int, n: int, s: int, lmap: XaiStrIntMap, reach: XaiIntIntMap, chg: bool) -> tuple[XaiIntIntMap, bool]:
    if (k >= n):
        return (reach, chg)
    else:
        ins = al_at(imap, k)
        op = head(ins)
        tg = xav_a64_bcs_br_tgt(ins)
        hit_br = (
            (
                (lambda ts: (al_bool((ts >= 0)) and al_bool((ts in reach))))(al_map_get_or(lmap, tg, -1))
                if (not (s in reach))
                else None
            )
            if (not (tg is None))
            else None
        )
        hit_ft = (
            al_eq(op, sym("lbl")) and
            (al_bool((not (s in reach))) and al_bool((al_wrap((k + 1)) in reach)))
        )
        hit = (hit_br if al_truthy(hit_br) else hit_ft)
        r1 = (map_put(reach, s, 1) if al_truthy(hit) else reach)
        c1 = (chg if al_truthy(chg) else hit)
        ns = (
            al_wrap((k + 1))
            if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op))
            else s
        )
        return xav_a64_bcs_reach_sweep(imap, al_wrap((k + 1)), n, ns, lmap, r1, c1)

# Fixed-point backward reachability to `bstart`: returns set of block starts that can reach `bstart`, or `nil` (all blocks).
# local
def xav_a64_bcs_reach_fp(imap: list[Any], n: int, lmap: XaiStrIntMap, reach: XaiIntIntMap, fuel: int) -> XaiIntIntMap | None:
    if (fuel <= 0):
        return None
    else:
        r1, chg = xav_a64_bcs_reach_sweep(imap, 0, n, 0, lmap, reach, None)
        if (not al_truthy(chg)):
            return r1
        else:
            return xav_a64_bcs_reach_fp(imap, n, lmap, r1, al_wrap((fuel - 1)))

# Compute `(values lmap reach)` of local labels and block starts able to reach `bstart` (`reach = nil` fails closed to all).
# local
def xav_a64_bcs_reach_info(imap: list[Any], n: int, bstart: int) -> tuple[XaiStrIntMap, XaiIntIntMap | None]:
    ok, lmap = xav_a64_bcs_lbl_map(imap, 0, n, {})
    if ((not al_truthy(ok)) or al_truthy(xav_a64_bcs_has_ataken_p(imap, 0, n, lmap))):
        return (lmap, None)
    else:
        return (lmap, xav_a64_bcs_reach_fp(imap, n, lmap, map_put({}, bstart, 1), 64))

# First CFG cut (`lbl`, `b`, `b-far`, `ret`, `br`, `brk`, or conditional branch whose target can reach `idx`) at or
# after `k` in `imap` (`n` if none), ensuring `[1..ecut)` strictly dominates `idx`.
# local
def xav_a64_bcs_entry_cut(imap: list[Any], k: int, n: int, lmap: XaiStrIntMap, reach: XaiIntIntMap | None) -> int:
    if (k >= n):
        return n
    else:
        ins = al_at(imap, k)
        op = head(ins)
        if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)):
            return k
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) else None))(op)):
            tg = xav_a64_bcs_br_tgt(ins)
            if (stringp(tg) and al_truthy(xav_a64_trap_lbl_p(tg))):
                return xav_a64_bcs_entry_cut(imap, al_wrap((k + 1)), n, lmap, reach)
            elif ((reach is None) or (tg is None)):
                return k
            else:
                ts = al_map_get_or(lmap, tg, -1)
                if ((ts >= 0) and (not (ts in reach))):
                    return xav_a64_bcs_entry_cut(imap, al_wrap((k + 1)), n, lmap, reach)
                else:
                    return k
        else:
            return xav_a64_bcs_entry_cut(imap, al_wrap((k + 1)), n, lmap, reach)

# First instruction of the basic block containing `idx` (right after nearest prior CFG cut, or `0`).
# local
def xav_a64_bcs_blk_start(imap: list[Any], k: int) -> int:
    if (k <= 0):
        return 0
    elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(head(al_at(imap, al_wrap((k - 1)))))):
        return k
    else:
        return xav_a64_bcs_blk_start(imap, al_wrap((k - 1)))

# True when any instruction in `imap[k..lim)` writes GPR `r` (or calls `bl`/`blr` when `r < 19`).
# local
def xav_a64_bcs_reg_written_p(imap: list[Any], k: int, lim: int, r: int) -> bool:
    if (k >= lim):
        return None
    else:
        ins = al_at(imap, k)
        op = head(ins)
        if ((r < 19) and
            al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) else None))(op))):
            return True
        elif (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(r)), 0)):
            return True
        else:
            return xav_a64_bcs_reg_written_p(imap, al_wrap((k + 1)), lim, r)

# True when any instruction in `imap[k..lim)` inside a block in `reach` writes GPR `r` (or calls when `r < 19`).
# local
def xav_a64_bcs_reg_written_reach_p(imap: list[Any], k: int, lim: int, s: int, reach, r: int) -> bool:
    if (k >= lim):
        return None
    else:
        ins = al_at(imap, k)
        op = head(ins)
        ns = (
            al_wrap((k + 1))
            if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op))
            else s
        )
        live = (al_bool((reach is None)) or al_bool((s in reach)))
        if (al_truthy(live) and
            (r < 19) and
            al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) else None))(op))):
            return True
        elif (al_truthy(live) and (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(r)), 0))):
            return True
        else:
            return xav_a64_bcs_reg_written_reach_p(imap, al_wrap((k + 1)), lim, ns, reach, r)

# Compute transitive bitmask of GPRs (`0..30`, plus bit 31 = `sp`) that may ever hold a frame/stack pointer alias in `imap`.
# local
def xav_a64_bcs_fa_sweep(imap: list[Any], k: int, n: int, fm: int) -> int:
    if (k >= n):
        return fm
    else:
        ins = al_at(imap, k)
        rm = xav_a64_gpr_val_read_mask(ins)
        wm = xav_a64_gpr_write_mask(ins)
        nf = ((fm | wm) if ((not al_num_eq(wm, 0)) and (not al_num_eq((rm & fm), 0))) else fm)
        return xav_a64_bcs_fa_sweep(imap, al_wrap((k + 1)), n, nf)

# Fixed-point closure of `{x29, sp}` frame/stack pointer alias GPRs in `imap` (used so heap stores never wipe frame slots).
# local
def xav_a64_bcs_fa_mask(imap: list[Any], n: int, fm: int, fuel: int) -> int:
    if (fuel <= 0):
        return 4294967295
    else:
        nf = xav_a64_bcs_fa_sweep(imap, 1, n, fm)
        if al_num_eq(nf, fm):
            return fm
        else:
            return xav_a64_bcs_fa_mask(imap, n, nf, al_wrap((fuel - 1)))

# True when any frame/stack-aliased store in `imap[k..lim)` may overwrite frame slot `[x29 + off .. off + 8)`.
# local
def xav_a64_bcs_slot_written_p(imap: list[Any], k: int, lim: int, off: int, fm: int) -> bool:
    if (k >= lim):
        return None
    else:
        ins = al_at(imap, k)
        sp = xav_a64_csp_store_span(ins)
        if (pairp(sp) and al_equal(head(sp), 29)):
            if ((head(tail(sp)) < al_wrap((off + 8))) and (tail(tail(sp)) > off)):
                return True
            else:
                return xav_a64_bcs_slot_written_p(imap, al_wrap((k + 1)), lim, off, fm)
        elif (pairp(sp) and
            al_truthy(fixnump(head(sp))) and
            (head(sp) >= 0) and
            (head(sp) <= 31) and
            (not al_num_eq((fm & xav_bit(head(sp))), 0))):
            return True
        else:
            return xav_a64_bcs_slot_written_p(imap, al_wrap((k + 1)), lim, off, fm)

# Delete all stack-slot keys (`k >= 1000`) from `m` (zero `map-keys` sort).
# local
def xav_a64_bcs_del_slots(m: XaiIntIntMap) -> XaiIntIntMap:
    if al_num_eq(al_len(m), 0):
        return m
    else:
        return al_map_fold((lambda acc, k, _v: (map_del(acc, k) if (k >= 1000) else acc)), m, m)

# Delete stack-slot keys in `m` overlapping `[lo, hi)` (where key `1000 - off` tracks `[x29 + off .. off + 8)`).
# local
def xav_a64_bcs_del_slot_ov(m: XaiIntIntMap, lo: int, hi: int) -> XaiIntIntMap:
    if al_num_eq(al_len(m), 0):
        return m
    else:
        return al_map_fold((lambda acc, k, _v: (
            map_del(acc, k)
            if ((k >= 1000) and
                al_truthy((lambda off: (al_bool((off < hi)) and al_bool((al_wrap((off + 8)) > lo))))(al_wrap((1000 - k)))))
            else acc
        )), m, m)

# Invalidate any `m` entry overwritten by a frame/stack store `ins` (exact overlap on `x29`, drop all slots on `fm` alias).
# local
def xav_a64_bcs_kill_store(ins: list[Any], fm: int, m: XaiIntIntMap) -> XaiIntIntMap:
    sp = xav_a64_csp_store_span(ins)
    if (pairp(sp) and al_equal(head(sp), 29)):
        return xav_a64_bcs_del_slot_ov(m, head(tail(sp)), tail(tail(sp)))
    elif (pairp(sp) and
        al_truthy(fixnump(head(sp))) and
        (head(sp) >= 0) and
        (head(sp) <= 31) and
        (not al_num_eq((fm & xav_bit(head(sp))), 0))):
        return xav_a64_bcs_del_slots(m)
    else:
        return m

# Intersect two `sp` or `lm` maps (keeping keys present in both with `min` slack, zero `map-keys` sort).
# local
def xav_a64_bcs_map_inter(a: XaiIntIntMap, b: XaiIntIntMap) -> XaiIntIntMap:
    if (al_num_eq(al_len(a), 0) or al_num_eq(al_len(b), 0)):
        return {}
    else:
        return al_map_fold((lambda acc, k, va: (acc if (not (k in b)) else (lambda vb: map_put(acc, k, (va if (va < vb) else vb)))(b.get(k)))), {}, a)

# Scan end `e` of a straight-line shrink-wrapped prologue branch starting at `k` (`-1` if it hits `idx`, a non-dead
# branch, or doesn't end in `b`/`b-far`).
# local
def xav_a64_bcs_sw_end(imap: list[Any], k: int, n: int, idx: int, lmap: XaiStrIntMap, reach: XaiIntIntMap | None) -> int:
    if ((k >= n) or al_num_eq(k, idx)):
        return -1
    else:
        ins = al_at(imap, k)
        op = head(ins)
        if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) else None))(op)):
            return k
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) or al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) else None))(op)):
            return -1
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) else None))(op)):
            tg = xav_a64_bcs_br_tgt(ins)
            if (stringp(tg) and al_truthy(xav_a64_trap_lbl_p(tg))):
                return xav_a64_bcs_sw_end(imap, al_wrap((k + 1)), n, idx, lmap, reach)
            elif ((reach is None) or (tg is None)):
                return -1
            else:
                ts = al_map_get_or(lmap, tg, -1)
                if ((ts >= 0) and (not (ts in reach))):
                    return xav_a64_bcs_sw_end(imap, al_wrap((k + 1)), n, idx, lmap, reach)
                else:
                    return -1
        else:
            return xav_a64_bcs_sw_end(imap, al_wrap((k + 1)), n, idx, lmap, reach)

# Detect a dual shrink-wrapped prologue split at `ecut`: returns `(values ok ti te fe)` where `[ti..te)` and
# `[ecut+1..fe)` are the two exclusive prologue copies (neither containing `idx` nor reachable from any loop).
# local
def xav_a64_bcs_sw_pro(imap: list[Any], ecut: int, n: int, idx: int, lmap: XaiStrIntMap, reach: XaiIntIntMap | None, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> tuple[bool, int, int, int]:
    if ((ecut >= n) or (idx < ecut)):
        return (None, -1, -1, -1)
    else:
        ins = al_at(imap, ecut)
        op = head(ins)
        if (not al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) else None))(op))):
            return (None, -1, -1, -1)
        else:
            tg = xav_a64_bcs_br_tgt(ins)
            ti = (-1 if (tg is None) else al_map_get_or(lmap, tg, -1))
            if ((ti < 2) or
                (al_wrap((ti - 1)) <= ecut) or
                (tg is None) or
                (not al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(head(al_at(imap, al_wrap((ti - 2))))))) or
                (not al_num_eq(xav_a64_bcs_sole_br(imap, 0, n, tg, -1, l2b, ind_blks), ecut))):
                return (None, -1, -1, -1)
            else:
                te = xav_a64_bcs_sw_end(imap, ti, n, idx, lmap, reach)
                fe = xav_a64_bcs_sw_end(imap, al_wrap((ecut + 1)), n, idx, lmap, reach)
                if ((te > ti) and (fe > al_wrap((ecut + 1)))):
                    return (True, ti, te, fe)
                else:
                    return (None, -1, -1, -1)

# Global kill pass over `imap[k..n)`: removes any GPR or stack slot from `lm` written in any block able to reach `idx`
# outside shrink-wrapped prologue copy `[sw-ti..sw-te)`.
# local
def xav_a64_bcs_kill_after(imap: list[Any], k: int, n: int, s: int, reach, sw_ti: int, sw_te: int, fm: int, lm: XaiIntIntMap) -> XaiIntIntMap:
    if ((k >= n) or al_num_eq(al_len(lm), 0)):
        return lm
    else:
        ins = al_at(imap, k)
        op = head(ins)
        ns = (
            al_wrap((k + 1))
            if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op))
            else s
        )
        if (((sw_ti >= 0) and (k >= sw_ti) and (k <= sw_te)) or
            ((not (reach is None)) and (not (s in reach)))):
            return xav_a64_bcs_kill_after(imap, al_wrap((k + 1)), n, ns, reach, sw_ti, sw_te, fm, lm)
        else:
            __th_1 = (xav_a64_bcs_del_caller(lm, 0) if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) else None))(op)) else xav_a64_bcs_del_mask(lm, xav_a64_gpr_write_mask(ins), 0))
            __th_2 = xav_a64_bcs_kill_store(ins, fm, __th_1)
            return xav_a64_bcs_kill_after(imap, al_wrap((k + 1)), n, ns, reach, sw_ti, sw_te, fm, __th_2)

# Scan straight-line range `imap[k..lim)` (must contain no CFG cuts) tracking regs/slots holding `rstr` (`sp`)
# and `sat_sub([rstr + 6], slack)` (`lm`). When `keep-slots` is nil, only register keys `< 30` are recorded in `lm`.
# local
def xav_a64_bcs_scan_len(imap: list[Any], k: int, lim: int, sp: XaiIntIntMap, lm: XaiIntIntMap, keep_slots: bool, fm: int) -> tuple[XaiIntIntMap, XaiIntIntMap]:
    if (k >= lim):
        return (sp, lm)
    else:
        ins = al_at(imap, k)
        op = head(ins)
        if (al_eq(op, sym("ldur-x")) and
            al_equal(xav_i3(ins), 6) and
            al_truthy(fixnump(xav_i1(ins))) and
            al_truthy(fixnump(xav_i2(ins))) and
            (xav_i2(ins) in sp)):
            return xav_a64_bcs_scan_len(imap, al_wrap((k + 1)), lim, map_del(sp, xav_i1(ins)), map_put(lm, xav_i1(ins), 0), keep_slots, fm)
        elif (al_eq(op, sym("ldur-x")) and
            al_equal(xav_i2(ins), 29) and
            al_truthy(fixnump(xav_i1(ins))) and
            al_truthy(fixnump(xav_i3(ins))) and
            (xav_i3(ins) < 0)):
            d = xav_i1(ins)
            sk = al_wrap((1000 - xav_i3(ins)))
            sp1 = (map_put(sp, d, 1) if (sk in sp) else map_del(sp, d))
            lm1 = (map_put(lm, d, lm.get(sk)) if (sk in lm) else map_del(lm, d))
            return xav_a64_bcs_scan_len(imap, al_wrap((k + 1)), lim, sp1, lm1, keep_slots, fm)
        elif (al_eq(op, sym("stur-x")) and
            al_equal(xav_i2(ins), 29) and
            al_truthy(fixnump(xav_i1(ins))) and
            al_truthy(fixnump(xav_i3(ins))) and
            (xav_i3(ins) < 0)):
            s = xav_i1(ins)
            o = xav_i3(ins)
            sk = al_wrap((1000 - o))
            sp0 = xav_a64_bcs_del_slot_ov(sp, o, al_wrap((o + 8)))
            lm0 = xav_a64_bcs_del_slot_ov(lm, o, al_wrap((o + 8)))
            sp1 = (map_put(sp0, sk, 1) if (al_truthy(keep_slots) and (s in sp0)) else sp0)
            lm1 = (map_put(lm0, sk, lm0.get(s)) if (al_truthy(keep_slots) and (s in lm0)) else lm0)
            return xav_a64_bcs_scan_len(imap, al_wrap((k + 1)), lim, sp1, lm1, keep_slots, fm)
        elif (al_eq(op, sym("ldp-off")) and
            al_equal(xav_i3(ins), 29) and
            al_truthy(fixnump(xav_i4(ins))) and
            (xav_i4(ins) < 0)):
            r0 = xav_i1(ins)
            r1 = xav_i2(ins)
            o0 = al_wrap((8 * xav_i4(ins)))
            k0 = al_wrap((1000 - o0))
            k1 = al_wrap((1000 - al_wrap((o0 + 8))))
            sp0 = (map_put(sp, r0, 1) if (k0 in sp) else map_del(sp, r0))
            sp1 = (map_put(sp0, r1, 1) if (k1 in sp) else map_del(sp0, r1))
            lm0 = (map_put(lm, r0, lm.get(k0)) if (k0 in lm) else map_del(lm, r0))
            lm1 = (map_put(lm0, r1, lm.get(k1)) if (k1 in lm) else map_del(lm0, r1))
            return xav_a64_bcs_scan_len(imap, al_wrap((k + 1)), lim, sp1, lm1, keep_slots, fm)
        elif (al_eq(op, sym("stp-off")) and
            al_equal(xav_i3(ins), 29) and
            al_truthy(fixnump(xav_i4(ins))) and
            (xav_i4(ins) < 0)):
            r0 = xav_i1(ins)
            r1 = xav_i2(ins)
            o0 = al_wrap((8 * xav_i4(ins)))
            k0 = al_wrap((1000 - o0))
            k1 = al_wrap((1000 - al_wrap((o0 + 8))))
            sp0a = xav_a64_bcs_del_slot_ov(sp, o0, al_wrap((o0 + 16)))
            lm0a = xav_a64_bcs_del_slot_ov(lm, o0, al_wrap((o0 + 16)))
            sp0 = (map_put(sp0a, k0, 1) if (al_truthy(keep_slots) and (r0 in sp0a)) else sp0a)
            sp1 = (map_put(sp0, k1, 1) if (al_truthy(keep_slots) and (r1 in sp0a)) else sp0)
            lm0 = (map_put(lm0a, k0, lm0a.get(r0)) if (al_truthy(keep_slots) and (r0 in lm0a)) else lm0a)
            lm1 = (map_put(lm0, k1, lm0a.get(r1)) if (al_truthy(keep_slots) and (r1 in lm0a)) else lm0)
            return xav_a64_bcs_scan_len(imap, al_wrap((k + 1)), lim, sp1, lm1, keep_slots, fm)
        elif (al_eq(op, sym("mov-rr")) and
            al_truthy(fixnump(xav_i1(ins))) and
            al_truthy(fixnump(xav_i2(ins)))):
            d = xav_i1(ins)
            s = xav_i2(ins)
            sp1 = (map_put(sp, d, 1) if (s in sp) else map_del(sp, d))
            lm1 = (map_put(lm, d, lm.get(s)) if (s in lm) else map_del(lm, d))
            return xav_a64_bcs_scan_len(imap, al_wrap((k + 1)), lim, sp1, lm1, keep_slots, fm)
        elif (al_eq(op, sym("csel")) and
            al_equal(xav_i3(ins), 31) and
            ((al_equal(xav_i4(ins), "cs") and
                    (k >= 2) and
                    al_truthy((
                        lambda i1:
                            (
                                lambda i2:
                                    (
                                        (
                                            (
                                                (
                                                    al_bool((xav_i3(i1) > 0)) and
                                                    (
                                                        al_eq(head(i2), sym("cmp-i")) and
                                                        (
                                                            al_equal(xav_i1(i2), xav_i2(i1)) and
                                                            (al_equal(xav_i2(i2), xav_i3(i1)) and al_bool((xav_i2(i1) in lm)))
                                                        )
                                                    )
                                                )
                                                if al_truthy(fixnump(xav_i3(i1)))
                                                else None
                                            )
                                            if al_equal(xav_i1(i1), xav_i2(ins))
                                            else None
                                        )
                                        if al_eq(head(i1), sym("sub-i"))
                                        else None
                                    )
                            )(al_at(imap, al_wrap((k - 2))))
                    )(al_at(imap, al_wrap((k - 1)))))) or
                (al_equal(xav_i4(ins), "ne") and
                    (k >= 4) and
                    al_truthy((
                        lambda i1:
                            (
                                lambda i2:
                                    (
                                        lambda i3:
                                            (
                                                lambda i4:
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        al_bool((xav_i3(i2) > 0)) and
                                                                                        (
                                                                                            al_eq(head(i4), sym("cmp-i")) and
                                                                                            (
                                                                                                al_equal(xav_i1(i4), xav_i2(i2)) and
                                                                                                (al_equal(xav_i2(i4), xav_i3(i2)) and al_bool((xav_i2(i2) in lm)))
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                    if al_truthy(fixnump(xav_i3(i2)))
                                                                                    else None
                                                                                )
                                                                                if al_equal(xav_i1(i2), xav_i2(ins))
                                                                                else None
                                                                            )
                                                                            if al_eq(head(i2), sym("sub-i"))
                                                                            else None
                                                                        )
                                                                        if al_equal(xav_i2(i3), "cs")
                                                                        else None
                                                                    )
                                                                    if al_equal(xav_i1(i3), xav_i1(i1))
                                                                    else None
                                                                )
                                                                if al_eq(head(i3), sym("cset"))
                                                                else None
                                                            )
                                                            if al_equal(xav_i2(i1), 0)
                                                            else None
                                                        )
                                                        if al_eq(head(i1), sym("cmp-i"))
                                                        else None
                                                    )
                                            )(al_at(imap, al_wrap((k - 4))))
                                    )(al_at(imap, al_wrap((k - 3))))
                            )(al_at(imap, al_wrap((k - 2))))
                    )(al_at(imap, al_wrap((k - 1)))))))):
            d = xav_i1(ins)
            subi = al_at(imap, (al_wrap((k - 1)) if al_equal(xav_i4(ins), "cs") else al_wrap((k - 2))))
            sl = al_wrap((lm.get(xav_i2(subi)) + xav_i3(subi)))
            return xav_a64_bcs_scan_len(imap, al_wrap((k + 1)), lim, map_del(sp, d), map_put(lm, d, sl), keep_slots, fm)
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) else None))(op)):
            return xav_a64_bcs_scan_len(imap, al_wrap((k + 1)), lim, xav_a64_bcs_del_caller(sp, 0), xav_a64_bcs_del_caller(lm, 0), keep_slots, fm)
        else:
            wm = xav_a64_gpr_write_mask(ins)
            sp1 = xav_a64_bcs_kill_store(ins, fm, xav_a64_bcs_del_mask(sp, wm, 0))
            lm1 = xav_a64_bcs_kill_store(ins, fm, xav_a64_bcs_del_mask(lm, wm, 0))
            return xav_a64_bcs_scan_len(imap, al_wrap((k + 1)), lim, sp1, lm1, keep_slots, fm)

# Delete caller-saved GPR keys `0..18` from `m`.
# local
def xav_a64_bcs_del_caller(m: XaiIntIntMap, r: int) -> XaiIntIntMap:
    if (r >= 19):
        return m
    else:
        return xav_a64_bcs_del_caller((map_del(m, r) if (r in m) else m), al_wrap((r + 1)))

# Delete GPR keys `0..29` set in bitmask `wm` from `m`.
# local
def xav_a64_bcs_del_mask(m: XaiIntIntMap, wm: int, r: int) -> XaiIntIntMap:
    if (al_num_eq(wm, 0) or (r >= 30)):
        return m
    elif (not al_num_eq((wm & xav_bit(r)), 0)):
        return xav_a64_bcs_del_mask((map_del(m, r) if (r in m) else m), wm, al_wrap((r + 1)))
    else:
        return xav_a64_bcs_del_mask(m, wm, al_wrap((r + 1)))

# Scan backward `imap[j..lim)` (stopping on any write to `rlen`, label, or call) for `(ldur-x rlen 29 off)` in `lm`
# whose slot `[x29 + off]` is never overwritten in `[j + 1 .. chk-end)`.
# local
def xav_a64_bcs_find_rlen_ld(imap: list[Any], j: int, lim: int, chk_end: int, rlen: int, fm: int, lm: XaiIntIntMap) -> int:
    if (j < lim):
        return -1
    else:
        p = al_at(imap, j)
        op = head(p)
        if (al_eq(op, sym("ldur-x")) and
            al_equal(xav_i1(p), rlen) and
            al_equal(xav_i2(p), 29) and
            al_truthy(fixnump(xav_i3(p))) and
            (xav_i3(p) < 0) and
            (al_wrap((1000 - xav_i3(p))) in lm)):
            if al_truthy(xav_a64_bcs_slot_written_p(imap, al_wrap((j + 1)), chk_end, xav_i3(p), fm)):
                return -1
            else:
                return lm.get(al_wrap((1000 - xav_i3(p))))
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)):
            return -1
        elif (not al_num_eq((xav_a64_gpr_write_mask(p) & xav_bit(rlen)), 0)):
            return -1
        else:
            return xav_a64_bcs_find_rlen_ld(imap, al_wrap((j - 1)), lim, chk_end, rlen, fm, lm)

# Resolve string-length slack (`>= 0`) of register `rlen` at `imap[k]` using `lm` (requiring `rlen` unwritten in `[k..chk-end)`
# for register hits, or a reload from an unwritten slot `[x29 + off]` in `lm`).
# local
def xav_a64_bcs_rlen_slack(imap: list[Any], k: int, chk_end: int, rlen: int, fm: int, lm: XaiIntIntMap) -> int:
    if (rlen in lm):
        if al_truthy(xav_a64_bcs_reg_written_p(imap, k, chk_end, rlen)):
            return -1
        else:
            return lm.get(rlen)
    else:
        return xav_a64_bcs_find_rlen_ld(imap, al_wrap((k - 1)), (al_wrap((k - 10)) if (al_wrap((k - 10)) > 0) else 0), chk_end, rlen, fm, lm)

# Find the tagged fixnum source register `rfix` of `(sbfm didx rfix 3 63)` in `imap[j..lim)` without overwriting `didx`.
# local
def xav_a64_bcs_fix_src(imap: list[Any], j: int, lim: int, didx: int) -> int:
    if (j < lim):
        return -1
    else:
        ins = al_at(imap, j)
        op = head(ins)
        if (al_eq(op, sym("sbfm")) and
            al_equal(xav_i1(ins), didx) and
            al_equal(xav_i3(ins), 3) and
            al_equal(xav_i4(ins), 63) and
            al_truthy(fixnump(xav_i2(ins))) and
            (xav_i2(ins) >= 0) and
            (xav_i2(ins) < 28)):
            return xav_i2(ins)
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)):
            return -1
        elif (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(didx)), 0)):
            return -1
        else:
            return xav_a64_bcs_fix_src(imap, al_wrap((j - 1)), lim, didx)

# True when `imap[i..n)` contains any indirect branch `br`.
# local
def xav_a64_bcs_has_br_p(imap: list[Any], i: int, n: int) -> bool:
    if (i >= n):
        return None
    elif al_eq(head(al_at(imap, i)), sym("br")):
        return True
    else:
        return xav_a64_bcs_has_br_p(imap, al_wrap((i + 1)), n)

# True when normalized label `lbl-k` may be entered indirectly via any jump-table slot, `adr-lbl`/`adr-lbl-add`, or an unmatched `br`.
# local
def xav_a64_bcs_ind_hit_p(imap: list[Any], lbl_k: str, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> bool:
    bi = al_map_get_or(l2b, lbl_k, -1)
    return (
        True
        if (bi < 0)
        else (
            True
            if (not (member(bi, head(ind_blks)) is None))
            else (
                True
                if (not (member(bi, tail(ind_blks)) is None))
                else (xav_a64_bcs_has_br_p(imap, 0, al_len(imap)) if (tail(ind_blks) is None) else None)
            )
        )
    )

# Find sole branch targeting normalized label `lbl` in `imap[k..n)` (`-1` if none, `-2` if multiple, address-taken, or indirectly targeted).
# local
def xav_a64_bcs_sole_br(imap: list[Any], k: int, n: int, lbl: str, found: int, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> int:
    if (al_num_eq(k, 0) and al_truthy(xav_a64_bcs_ind_hit_p(imap, lbl, l2b, ind_blks))):
        return -2
    elif (k >= n):
        return found
    else:
        ins = al_at(imap, k)
        op = head(ins)
        adr = (
            al_equal(xav_lbl_key(xav_i2(ins)), lbl)
            if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("adr-lbl")) or al_equal(__xar_k, sym("adr-lbl-add")) else None))(op))
            else None
        )
        tg = xav_a64_bcs_br_tgt(ins)
        if al_truthy(adr):
            return -2
        elif ((not (tg is None)) and al_equal(tg, lbl)):
            if (found >= 0):
                return -2
            else:
                return xav_a64_bcs_sole_br(imap, al_wrap((k + 1)), n, lbl, k, l2b, ind_blks)
        else:
            return xav_a64_bcs_sole_br(imap, al_wrap((k + 1)), n, lbl, found, l2b, ind_blks)

# True when `imap[k..lim)` contains no control-flow or call instruction.
# local
def xav_a64_bcs_straight_p(imap: list[Any], k: int, lim: int) -> bool:
    if (k >= lim):
        return True
    elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) or al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(head(al_at(imap, k)))):
        return None
    else:
        return xav_a64_bcs_straight_p(imap, al_wrap((k + 1)), lim)

# Match the negative-index wrap-around diamond at `(lbl M)` (`imap[k]`): fallthrough `(cmp-r r0 rlen); (bcond "cs" S)`
# (with optional `(mov-rr didx r0)` before `(lbl M)`) and sole branch `pj` `(cmp-r didx rlen); (bcond "cc" M)` from
# straight-line block `S`. Returns `(values didx rlen si pj ck)` where `ck` is the fallthrough `cmp-r` index.
# local
def xav_a64_bcs_neg_idx_merge(imap: list[Any], k: int, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> tuple[int, int, int, int, int]:
    if ((k < 2) or (not al_eq(head(al_at(imap, k)), sym("lbl")))):
        return (-1, -1, -1, -1, -1)
    else:
        mk = xav_lbl_key(xav_i1(al_at(imap, k)))
        m1 = al_at(imap, al_wrap((k - 1)))
        has_mv = (
            (
                (
                    (
                        (
                            al_bool((xav_i1(m1) >= 0)) and
                            (
                                al_bool((xav_i1(m1) < 28)) and
                                (
                                    al_bool((xav_i2(m1) >= 0)) and
                                    (al_bool((xav_i2(m1) < 28)) and al_bool((not al_num_eq(xav_i1(m1), xav_i2(m1)))))
                                )
                            )
                        )
                        if al_truthy(fixnump(xav_i2(m1)))
                        else None
                    )
                    if al_truthy(fixnump(xav_i1(m1)))
                    else None
                )
                if al_eq(head(m1), sym("mov-rr"))
                else None
            )
            if (k >= 3)
            else None
        )
        bi = (al_wrap((k - 2)) if al_truthy(has_mv) else al_wrap((k - 1)))
        ck = al_wrap((bi - 1))
        b1 = al_at(imap, bi)
        c1 = al_at(imap, ck)
        n = al_len(imap)
        if (not (stringp(mk) and
            al_eq(head(b1), sym("bcond")) and
            al_equal(xav_i1(b1), "cs") and
            (not al_equal(xav_lbl_key(xav_i2(b1)), mk)) and
            al_eq(head(c1), sym("cmp-r")) and
            al_truthy(fixnump(xav_i1(c1))) and
            al_truthy(fixnump(xav_i2(c1))) and
            (not al_equal(xav_i1(c1), xav_i2(c1))) and
            ((not al_truthy(has_mv)) or al_equal(xav_i2(m1), xav_i1(c1))))):
            return (-1, -1, -1, -1, -1)
        else:
            didx = (xav_i1(m1) if al_truthy(has_mv) else xav_i1(c1))
            rlen = xav_i2(c1)
            sk = xav_lbl_key(xav_i2(b1))
            pj = xav_a64_bcs_sole_br(imap, 0, n, mk, -1, l2b, ind_blks)
            if (not (stringp(sk) and
                (not al_num_eq(didx, rlen)) and
                (pj >= 2) and
                al_eq(head(al_at(imap, pj)), sym("bcond")) and
                al_equal(xav_i1(al_at(imap, pj)), "cc") and
                al_eq(head(al_at(imap, al_wrap((pj - 1)))), sym("cmp-r")) and
                al_equal(xav_i1(al_at(imap, al_wrap((pj - 1)))), didx) and
                al_equal(xav_i2(al_at(imap, al_wrap((pj - 1)))), rlen))):
                return (-1, -1, -1, -1, -1)
            else:
                si = xav_a64_bcs_find_lbl(imap, 0, n, sk)
                if ((si >= 1) and
                    (si < pj) and
                    (al_wrap((pj - si)) <= 8) and
                    al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(head(al_at(imap, al_wrap((si - 1)))))) and
                    al_num_eq(xav_a64_bcs_sole_br(imap, 0, n, sk, -1, l2b, ind_blks), bi) and
                    al_truthy(xav_a64_bcs_straight_p(imap, al_wrap((si + 1)), pj))):
                    return (didx, rlen, si, pj, ck)
                else:
                    return (-1, -1, -1, -1, -1)

# Scan backward `j..lim` for `(cmp-r didx rlen); (bcond "cs" _)` (and optional `+M` high-byte check) proving
# `0 <= didx` and `didx + req < len(rstr)`. Requires `rlen` unwritten up to `idx` and never crosses arbitrary labels.
# local
def xav_a64_bcs_find_chk(imap: list[Any], j: int, lim: int, idx: int, ecut: int, didx: int, rfix: int, req: int, fm: int, lm: XaiIntIntMap, lm_ent: XaiIntIntMap, sp_ent: XaiIntIntMap, has_lo: bool, max_m: int, allow_lbl: bool, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> bool:
    if (al_truthy(has_lo) and (max_m >= req)):
        return True
    elif (j < lim):
        return None
    else:
        ins = al_at(imap, j)
        op = head(ins)
        if (al_eq(op, sym("bcond")) and
            al_equal(xav_i1(ins), "cs") and
            (j > 0) and
            al_eq(head(al_at(imap, al_wrap((j - 1)))), sym("cmp-r")) and
            al_truthy(fixnump(xav_i2(al_at(imap, al_wrap((j - 1)))))) and
            (not al_equal(xav_i1(al_at(imap, al_wrap((j - 1)))), xav_i2(al_at(imap, al_wrap((j - 1))))))):
            ci = al_at(imap, al_wrap((j - 1)))
            r1 = xav_i1(ci)
            sl = xav_a64_bcs_rlen_slack(imap, al_wrap((j - 1)), idx, xav_i2(ci), fm, lm)
            ak = (
                al_wrap((j - 3))
                if ((j >= 3) and
                    al_eq(head(al_at(imap, al_wrap((j - 2)))), sym("ldur-x")) and
                    al_equal(xav_i1(al_at(imap, al_wrap((j - 2)))), xav_i2(ci)))
                else al_wrap((j - 2))
            )
            if ((sl >= 0) and al_equal(r1, didx)):
                return xav_a64_bcs_find_chk(imap, al_wrap((j - 2)), lim, idx, ecut, didx, rfix, req, fm, lm, lm_ent, sp_ent, True, (sl if (sl > max_m) else max_m), allow_lbl, l2b, ind_blks)
            elif ((sl >= 0) and
                (ak >= 0) and
                al_eq(head(al_at(imap, ak)), sym("add-i")) and
                al_equal(xav_i1(al_at(imap, ak)), r1) and
                al_equal(xav_i2(al_at(imap, ak)), didx) and
                al_truthy(fixnump(xav_i3(al_at(imap, ak)))) and
                (xav_i3(al_at(imap, ak)) > 0)):
                m1 = al_wrap((sl + xav_i3(al_at(imap, ak))))
                return xav_a64_bcs_find_chk(imap, al_wrap((ak - 1)), lim, idx, ecut, didx, rfix, req, fm, lm, lm_ent, sp_ent, has_lo, (m1 if (m1 > max_m) else max_m), allow_lbl, l2b, ind_blks)
            elif ((sl >= 0) and
                (rfix >= 0) and
                (j >= 3) and
                al_eq(head(al_at(imap, al_wrap((j - 2)))), sym("sbfm")) and
                al_equal(xav_i1(al_at(imap, al_wrap((j - 2)))), r1) and
                al_equal(xav_i3(al_at(imap, al_wrap((j - 2)))), 3) and
                al_equal(xav_i4(al_at(imap, al_wrap((j - 2)))), 63) and
                al_eq(head(al_at(imap, al_wrap((j - 3)))), sym("add-i")) and
                al_equal(xav_i1(al_at(imap, al_wrap((j - 3)))), xav_i2(al_at(imap, al_wrap((j - 2))))) and
                al_equal(xav_i2(al_at(imap, al_wrap((j - 3)))), rfix) and
                al_truthy(fixnump(xav_i3(al_at(imap, al_wrap((j - 3)))))) and
                (xav_i3(al_at(imap, al_wrap((j - 3)))) > 0) and
                al_num_eq((xav_i3(al_at(imap, al_wrap((j - 3)))) & 7), 0) and
                (not al_truthy(xav_a64_bcs_reg_written_p(imap, al_wrap((j - 2)), idx, rfix)))):
                m1 = al_wrap((sl + (xav_i3(al_at(imap, al_wrap((j - 3)))) >> 3)))
                return xav_a64_bcs_find_chk(imap, al_wrap((j - 4)), lim, idx, ecut, didx, rfix, req, fm, lm, lm_ent, sp_ent, has_lo, (m1 if (m1 > max_m) else max_m), allow_lbl, l2b, ind_blks)
            else:
                return xav_a64_bcs_find_chk(imap, al_wrap((j - 1)), lim, idx, ecut, didx, rfix, req, fm, lm, lm_ent, sp_ent, has_lo, max_m, allow_lbl, l2b, ind_blks)
        elif (al_eq(op, sym("lbl")) and al_truthy(allow_lbl) and (not al_truthy(has_lo))):
            md, mr, si, pj, ck = (
    xav_a64_bcs_neg_idx_merge(imap, j, l2b, ind_blks)
    if al_num_eq(req, 0)
    else (-1, -1, -1, -1, -1)
)
            if ((si >= 0) and
                al_num_eq(md, didx) and
                al_truthy((
                    lambda _sp1, lm_pre:
                        (
                            (
                                lambda _sp2, lm_sl:
                                    al_bool((mr in lm_sl))
                            )(*(xav_a64_bcs_scan_len(imap, al_wrap((si + 1)), al_wrap((pj - 1)), sp_ent, lm_pre, None, fm)))
                            if (mr in lm_pre)
                            else None
                        )
                )(*((
                        (sp_ent, lm_ent)
                        if ((mr in lm_ent) and (not al_truthy(xav_a64_bcs_reg_written_p(imap, ck, idx, mr))))
                        else xav_a64_bcs_scan_len(imap, xav_a64_bcs_blk_start(imap, ck), ck, sp_ent, lm_ent, None, fm)
                    ))))):
                return True
            elif ((max_m >= req) and
                (j > 0) and
                al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(head(al_at(imap, al_wrap((j - 1))))))):
                lk = xav_lbl_key(xav_i1(ins))
                pj2 = (xav_a64_bcs_sole_br(imap, 0, al_len(imap), lk, -1, l2b, ind_blks) if stringp(lk) else -1)
                return (
                    xav_a64_bcs_find_chk(imap, al_wrap((pj2 - 1)), (al_wrap((pj2 - 12)) if (al_wrap((pj2 - 12)) > 0) else 0), (ecut if (pj2 <= ecut) else pj2), ecut, didx, -1, 0, fm, lm_ent, lm_ent, sp_ent, None, -1, None, l2b, ind_blks)
                    if (pj2 > 0)
                    else None
                )
            else:
                return None
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)):
            return None
        elif (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(didx)), 0)):
            if (al_num_eq(req, 0) and
                al_eq(op, sym("add-i")) and
                al_equal(xav_i1(ins), didx) and
                al_truthy(fixnump(xav_i2(ins))) and
                al_truthy(fixnump(xav_i3(ins))) and
                (xav_i3(ins) >= 1) and
                (xav_i3(ins) <= 8)):
                return xav_a64_bcs_find_chk(imap, al_wrap((j - 1)), lim, idx, ecut, xav_i2(ins), -1, xav_i3(ins), fm, lm, lm_ent, sp_ent, None, -1, None, l2b, ind_blks)
            else:
                return None
        else:
            return xav_a64_bcs_find_chk(imap, al_wrap((j - 1)), lim, idx, ecut, didx, rfix, req, fm, lm, lm_ent, sp_ent, has_lo, max_m, allow_lbl, l2b, ind_blks)

# Scan straight-line backward `[lim..j]` (crossing only a verified negative-index diamond where `base` is unwritten)
# for `(add-i base rstr 13/14)`.
# local
def xav_a64_bcs_find_base_blk(imap: list[Any], j: int, lim: int, base: int, w: int, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> tuple[int, int, int]:
    if (j < lim):
        return (-1, -1, 0)
    else:
        ins = al_at(imap, j)
        op = head(ins)
        if (al_eq(op, sym("add-i")) and
            al_equal(xav_i1(ins), base) and
            al_truthy(fixnump(xav_i2(ins))) and
            (xav_i2(ins) >= 0) and
            (xav_i2(ins) < 28) and
            (al_equal(xav_i3(ins), 14) or (al_equal(xav_i3(ins), 13) and al_num_eq(w, 8)))):
            return (j, xav_i2(ins), xav_i3(ins))
        elif al_eq(op, sym("lbl")):
            md, _r, si, pj, ck = xav_a64_bcs_neg_idx_merge(imap, j, l2b, ind_blks)
            if ((si >= 0) and
                (al_num_eq(ck, al_wrap((j - 2))) or (not al_num_eq(md, base))) and
                (not al_truthy(xav_a64_bcs_reg_written_p(imap, al_wrap((si + 1)), pj, base)))):
                return xav_a64_bcs_find_base_blk(imap, ck, lim, base, w, l2b, ind_blks)
            else:
                return (-1, -1, 0)
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)):
            return (-1, -1, 0)
        elif (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(base)), 0)):
            return (-1, -1, 0)
        else:
            return xav_a64_bcs_find_base_blk(imap, al_wrap((j - 1)), lim, base, w, l2b, ind_blks)

# Locate dominating `(add-i base rstr 13/14)` in `idx`'s basic block (or across a verified negative-index diamond)
# or the dominating entry block `[1..ecut)` (requiring `base` never written on any path able to reach `idx`).
# local
def xav_a64_bcs_find_base(imap: list[Any], idx: int, ecut: int, bstart: int, reach, base: int, w: int, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> tuple[int, int, int]:
    lim = (al_wrap((idx - 80)) if (al_wrap((idx - 80)) > 1) else 1)
    jb, rstr, off = xav_a64_bcs_find_base_blk(imap, al_wrap((idx - 1)), lim, base, w, l2b, ind_blks)
    if (jb >= 1):
        return (jb, rstr, off)
    elif (bstart >= ecut):
        jb2, rstr2, off2 = xav_a64_bcs_find_base_blk(imap, al_wrap((ecut - 1)), 1, base, w, l2b, ind_blks)
        if ((jb2 >= 1) and
            (not al_truthy(xav_a64_bcs_reg_written_reach_p(imap, al_wrap((jb2 + 1)), al_len(imap), xav_a64_bcs_blk_start(imap, al_wrap((jb2 + 1))), reach, base)))):
            return (jb2, rstr2, off2)
        else:
            return (-1, -1, 0)
    else:
        return (-1, -1, 0)

# Find the unmodified entry register `s < 8` copied into `rstr` (or frame slot `ssl`) inside straight-line prologue
# segment `[k..lim)` (starting at `seg0`, preceded by `[1..pre)` when `seg0 > 1`), failing closed (`-1`) if overwritten.
# local
def xav_a64_bcs_orig_reg(imap: list[Any], seg0: int, pre: int, k: int, lim: int, rstr: int, ssl: int, fm: int, cur: int) -> int:
    if (k >= lim):
        return cur
    else:
        ins = al_at(imap, k)
        op = head(ins)
        if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)):
            return -1
        elif (al_num_eq(ssl, 0) and al_eq(op, sym("mov-rr")) and al_equal(xav_i1(ins), rstr)):
            s = xav_i2(ins)
            ok = (
                (
                    al_bool((s >= 0)) and
                    (
                        al_bool((s < 8)) and
                        (
                            al_bool((not al_truthy(xav_a64_bcs_reg_written_p(imap, seg0, k, s)))) and
                            (al_bool((seg0 <= 1)) or al_bool((not al_truthy(xav_a64_bcs_reg_written_p(imap, 1, pre, s)))))
                        )
                    )
                )
                if al_truthy(fixnump(s))
                else None
            )
            return xav_a64_bcs_orig_reg(imap, seg0, pre, al_wrap((k + 1)), lim, rstr, ssl, fm, (s if al_truthy(ok) else -1))
        elif (al_num_eq(ssl, 0) and (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(rstr)), 0))):
            return xav_a64_bcs_orig_reg(imap, seg0, pre, al_wrap((k + 1)), lim, rstr, ssl, fm, -1)
        elif ((ssl < 0) and
            al_eq(op, sym("stur-x")) and
            al_equal(xav_i2(ins), 29) and
            al_equal(xav_i3(ins), ssl)):
            s = xav_i1(ins)
            ok = (
                (
                    al_bool((s >= 0)) and
                    (
                        al_bool((s < 8)) and
                        (
                            al_bool((not al_truthy(xav_a64_bcs_reg_written_p(imap, seg0, k, s)))) and
                            (al_bool((seg0 <= 1)) or al_bool((not al_truthy(xav_a64_bcs_reg_written_p(imap, 1, pre, s)))))
                        )
                    )
                )
                if al_truthy(fixnump(s))
                else None
            )
            return xav_a64_bcs_orig_reg(imap, seg0, pre, al_wrap((k + 1)), lim, rstr, ssl, fm, (s if al_truthy(ok) else -1))
        elif ((ssl < 0) and
            al_eq(op, sym("stp-off")) and
            al_equal(xav_i3(ins), 29) and
            al_truthy(fixnump(xav_i4(ins)))):
            o0 = al_wrap((8 * xav_i4(ins)))
            sr = (xav_i1(ins) if al_num_eq(o0, ssl) else (xav_i2(ins) if al_num_eq(al_wrap((o0 + 8)), ssl) else -2))
            if al_num_eq(sr, -2):
                return xav_a64_bcs_orig_reg(imap, seg0, pre, al_wrap((k + 1)), lim, rstr, ssl, fm, cur)
            elif (al_truthy(fixnump(sr)) and
                (sr >= 0) and
                (sr < 8) and
                (not al_truthy(xav_a64_bcs_reg_written_p(imap, seg0, k, sr))) and
                ((seg0 <= 1) or (not al_truthy(xav_a64_bcs_reg_written_p(imap, 1, pre, sr))))):
                return xav_a64_bcs_orig_reg(imap, seg0, pre, al_wrap((k + 1)), lim, rstr, ssl, fm, sr)
            elif (al_truthy(fixnump(sr)) and
                (sr >= 8) and
                (k > 0) and
                al_eq(head(al_at(imap, al_wrap((k - 1)))), sym("ldur-x")) and
                al_equal(xav_i1(al_at(imap, al_wrap((k - 1)))), sr) and
                al_equal(xav_i2(al_at(imap, al_wrap((k - 1)))), 29) and
                al_truthy(fixnump(xav_i3(al_at(imap, al_wrap((k - 1)))))) and
                (xav_i3(al_at(imap, al_wrap((k - 1)))) < 0)):
                o2 = xav_a64_bcs_orig_reg(imap, seg0, pre, seg0, k, rstr, xav_i3(al_at(imap, al_wrap((k - 1)))), fm, -1)
                return xav_a64_bcs_orig_reg(imap, seg0, pre, al_wrap((k + 1)), lim, rstr, ssl, fm, o2)
            else:
                return xav_a64_bcs_orig_reg(imap, seg0, pre, al_wrap((k + 1)), lim, rstr, ssl, fm, -1)
        elif ((ssl < 0) and
            al_truthy((
                lambda sp, db:
                    (
                        True
                        if (pairp(sp) and
                            al_equal(head(sp), 29) and
                            (head(tail(sp)) < al_wrap((ssl + 8))) and
                            (tail(tail(sp)) > ssl))
                        else al_or(
                            (
                                (
                                    (
                                        (
                                            al_bool((head(sp) >= 0)) and
                                            (al_bool((head(sp) <= 31)) and al_bool((not al_num_eq((fm & xav_bit(head(sp))), 0))))
                                        )
                                        if al_truthy(fixnump(head(sp)))
                                        else None
                                    )
                                    if (not al_equal(head(sp), 29))
                                    else None
                                )
                                if pairp(sp)
                                else None
                            ),
                            lambda: (
                                al_bool((db >= 0)) and
                                (al_bool((db <= 31)) and al_bool((not al_num_eq((fm & xav_bit(db)), 0))))
                            )
                        )
                    )
            )(xav_a64_csp_store_span(ins), xav_a64_dyn_store_base(ins)))):
            return xav_a64_bcs_orig_reg(imap, seg0, pre, al_wrap((k + 1)), lim, rstr, ssl, fm, -1)
        else:
            return xav_a64_bcs_orig_reg(imap, seg0, pre, al_wrap((k + 1)), lim, rstr, ssl, fm, cur)

# True when `sub` is a tag-5 vector subtype whose `[rb + 3]` word is an immutable 64-bit integer element count.
# local
def xav_a64_sa_vec_sub_p(sub: Any) -> bool:
    return (
        (
            al_bool(al_num_eq(sub, 56)) or
            (
                al_bool(al_num_eq(sub, 88)) or
                (
                    al_bool(al_num_eq(sub, 104)) or
                    (al_bool(al_num_eq(sub, 136)) or (al_bool(al_num_eq(sub, 184)) or al_bool(al_num_eq(sub, 248))))
                )
            )
        )
        if al_truthy(fixnump(sub))
        else None
    )

# Backward scan in `[lo, k]` confirming straight-line dominating `(and-bm t2 rb 0 2; cmp-i t2 5; bcond ne)` and
# `(ldur-x t rb -5; and-bm t t 61 4; cmp-i t vec-sub; bcond ne)` guards on `rb` with no intervening label, call,
# store, or write to `rb`.
# local
def xav_a64_sa_vec_len_guard_p(imap: list[Any], k: int, lo: int, rb: int, sub_ok: bool) -> bool:
    if (k < lo):
        return None
    else:
        ins = al_at(imap, k)
        op = head(ins)
        if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("brk")) or al_equal(__xar_k, sym("stur-x")) or al_equal(__xar_k, sym("str-x")) or al_equal(__xar_k, sym("stp-off")) or al_equal(__xar_k, sym("str-d")) or al_equal(__xar_k, sym("stur-d")) or al_equal(__xar_k, sym("stp-d-off")) or al_equal(__xar_k, sym("str-w")) or al_equal(__xar_k, sym("stur-w")) or al_equal(__xar_k, sym("str-b")) or al_equal(__xar_k, sym("stur-b")) or al_equal(__xar_k, sym("str-h")) or al_equal(__xar_k, sym("stur-h")) or al_equal(__xar_k, sym("str-s")) or al_equal(__xar_k, sym("stur-s")) or al_equal(__xar_k, sym("str-q")) or al_equal(__xar_k, sym("stur-q")) or al_equal(__xar_k, sym("stp-q-off")) or al_equal(__xar_k, sym("str-rx")) or al_equal(__xar_k, sym("str-rb")) or al_equal(__xar_k, sym("str-rw")) or al_equal(__xar_k, sym("str-rd")) or al_equal(__xar_k, sym("str-rh")) else None))(op)):
            return None
        elif (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(rb)), 0)):
            return None
        elif ((not al_truthy(sub_ok)) and
            (k >= 3) and
            al_eq(op, sym("bcond")) and
            al_equal(xav_i1(ins), "ne") and
            al_truthy((
                lambda i1, i2, i3:
                    (
                        (
                            (
                                lambda t1:
                                    (
                                        (
                                            al_bool((t1 >= 0)) and
                                            (
                                                al_bool((t1 < 30)) and
                                                (
                                                    al_bool((not al_num_eq(t1, rb))) and
                                                    (
                                                        al_eq(head(i2), sym("and-bm")) and
                                                        (
                                                            al_equal(xav_i1(i2), t1) and
                                                            (
                                                                al_equal(xav_i2(i2), t1) and
                                                                (
                                                                    al_equal(xav_i3(i2), 61) and
                                                                    (
                                                                        al_equal(xav_i4(i2), 4) and
                                                                        (
                                                                            al_eq(head(i3), sym("ldur-x")) and
                                                                            (al_equal(xav_i1(i3), t1) and (al_equal(xav_i2(i3), rb) and al_equal(xav_i3(i3), -5)))
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                        if al_truthy(fixnump(t1))
                                        else None
                                    )
                            )(xav_i1(i1))
                            if al_truthy(xav_a64_sa_vec_sub_p(xav_i2(i1)))
                            else None
                        )
                        if al_eq(head(i1), sym("cmp-i"))
                        else None
                    )
            )(al_at(imap, al_wrap((k - 1))), al_at(imap, al_wrap((k - 2))), al_at(imap, al_wrap((k - 3)))))):
            return xav_a64_sa_vec_len_guard_p(imap, al_wrap((k - 4)), lo, rb, True)
        elif (al_truthy(sub_ok) and
            (k >= 2) and
            al_eq(op, sym("bcond")) and
            al_equal(xav_i1(ins), "ne") and
            al_truthy((
                lambda i1, i2:
                    (
                        (
                            (
                                lambda t2:
                                    (
                                        (
                                            al_bool((t2 >= 0)) and
                                            (
                                                al_bool((t2 < 30)) and
                                                (
                                                    al_bool((not al_num_eq(t2, rb))) and
                                                    (
                                                        al_eq(head(i2), sym("and-bm")) and
                                                        (
                                                            al_equal(xav_i1(i2), t2) and
                                                            (al_equal(xav_i2(i2), rb) and (al_equal(xav_i3(i2), 0) and al_equal(xav_i4(i2), 2)))
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                        if al_truthy(fixnump(t2))
                                        else None
                                    )
                            )(xav_i1(i1))
                            if al_equal(xav_i2(i1), 5)
                            else None
                        )
                        if al_eq(head(i1), sym("cmp-i"))
                        else None
                    )
            )(al_at(imap, al_wrap((k - 1))), al_at(imap, al_wrap((k - 2)))))):
            return True
        else:
            return xav_a64_sa_vec_len_guard_p(imap, al_wrap((k - 1)), lo, rb, sub_ok)

# Compute tag-7 fixnum-proven mask for `(and-bm rd rn 0 2)`: expand live copies of `rn` before `rd` is overwritten and
# clear `rd`'s own bit.
def xav_a64_gc_andbm_t7_mask(rd: int, rn: int, om: XaiIntIntMap, exp_m: int) -> int:
    b = (exp_m | al_map_get_or(om, rn, 0))
    if ((rd >= 0) and (rd < 31)):
        return (b & (xav_bit(rd) ^ -1))
    else:
        return b

# Drop or narrow `orr-m` entries affected by GPR write mask `wm` (narrowing `700..780` tag-test bitmasks when only
# a subset of tested registers is overwritten, re-anchoring `256..286` copy peers via `om0`, and deleting killed entries).
def xav_a64_gc_orrm_kill(om0: XaiIntIntMap, wm: int) -> XaiIntIntMap:
    if (al_num_eq(al_len(om0), 0) or al_num_eq(wm, 0)):
        return om0
    else:
        return al_map_fold((lambda om, k, v: ((
            lambda r:
                (map_del(om, k) if (not al_num_eq((wm & xav_bit(r)), 0)) else ((
                    lambda p:
                        (map_put(om, k, p) if ((p >= 0) and (not al_num_eq(p, r))) else map_del(om, k))
                )(al_map_fold((lambda b, k2, v2: (
                        (lambda q: (q if (al_num_eq((wm & xav_bit(q)), 0) and (q > b)) else b))(al_wrap((k2 - 256)))
                        if ((k2 >= 256) and (k2 < 287) and al_num_eq(v2, v))
                        else b
                    )), -1, om0)) if (not al_num_eq((wm & xav_bit(v)), 0)) else om))
        )(al_wrap((k - 256))) if ((k >= 256) and (k < 287)) else ((
            lambda r:
                (map_del(om, k) if (not al_num_eq((wm & xav_bit(r)), 0)) else ((lambda nv: (map_del(om, k) if al_num_eq(nv, 0) else map_put(om, k, nv)))((v & (wm ^ -1))) if (not al_num_eq((wm & v), 0)) else om))
        )((al_wrap((k - 750)) if (k >= 750) else al_wrap((k - 700)))) if (((k >= 700) and (k < 731)) or ((k >= 750) and (k < 781))) else ((lambda nv: (map_del(om, k) if al_num_eq(nv, 0) else map_put(om, k, nv)))((v & (wm ^ -1))) if (al_num_eq(k, 134) or al_num_eq(k, 135) or al_num_eq(k, 139)) else ((map_del(om, k) if (not al_num_eq((wm & 1), 0)) else ((lambda nv: (map_del(om, k) if al_num_eq(nv, 0) else map_put(om, k, nv)))((v & (wm ^ -1))) if (not al_num_eq((wm & v), 0)) else om)) if al_num_eq(k, 862) else (
            lambda hit:
                (map_del(om, k) if al_truthy(hit) else om)
        )(((
                al_bool((not al_num_eq((wm & xav_bit(al_wrap((k - 600)))), 0))) or
                (
                    (
                        al_bool((v >= 10)) and
                        (al_bool((v <= 40)) and al_bool((not al_num_eq((wm & xav_bit(al_wrap((v - 10)))), 0))))
                    ) or
                    (
                        al_bool((v >= 50)) and
                        (al_bool((v <= 80)) and al_bool((not al_num_eq((wm & xav_bit(al_wrap((v - 50)))), 0))))
                    )
                )
            ) if ((k >= 600) and (k < 631)) else ((
                al_bool((not al_num_eq((wm & xav_bit((v >> 5))), 0))) or
                al_bool((not al_num_eq((wm & xav_bit((v & 31))), 0)))
            ) if al_num_eq(k, 640) else (al_bool((not al_num_eq((wm & xav_bit(al_wrap((k - 512)))), 0))) if ((k >= 512) and (k < 543)) else (al_bool((not al_num_eq((wm & xav_bit(al_wrap((k - 800)))), 0))) if ((k >= 800) and (k < 831)) else (al_bool((not al_num_eq((wm & xav_bit(al_wrap((k - 900)))), 0))) if ((k >= 900) and (k < 931)) else (al_bool((not al_num_eq((wm & xav_bit(al_wrap((k - 950)))), 0))) if ((k >= 950) and (k < 981)) else (al_bool((not al_num_eq((wm & xav_bit(al_wrap((k - 64)))), 0))) if ((k >= 64) and (k < 95)) else (al_bool((not al_num_eq((wm & xav_bit(29)), 0))) if (al_num_eq(k, 129) or al_num_eq(k, 131)) else (al_bool((not al_num_eq((wm & xav_bit(v)), 0))) if (al_num_eq(k, 130) or al_num_eq(k, 132)) else (al_bool((not al_num_eq((wm & 1), 0))) if (al_num_eq(k, 861) or al_num_eq(k, 137) or al_num_eq(k, 138)) else ((al_bool((v >= 0)) and (al_bool((v < 31)) and al_bool((not al_num_eq((wm & xav_bit(v)), 0))))) if (al_num_eq(k, 141) or
                al_num_eq(k, 142) or
                al_num_eq(k, 143) or
                al_num_eq(k, 147) or
                al_num_eq(k, 148) or
                al_num_eq(k, 152)) else ((al_bool((not al_num_eq((wm & xav_bit(k)), 0))) or al_bool((not al_num_eq((wm & v), 0)))) if ((k >= 0) and (k < 31)) else None)))))))))))))))))), om0, om0)

# Intersect two `orr-m` maps at a CFG join: bitmask-intersect `128`/`133`/`134`/`135`/`139`/`700..780`/`862`/`950..980` proof sets, exact-match all other keys.
def xav_a64_gc_om_inter(a: XaiIntIntMap, b: XaiIntIntMap) -> XaiIntIntMap:
    if (al_num_eq(al_len(a), 0) or al_num_eq(al_len(b), 0)):
        return {}
    else:
        return al_map_fold((lambda acc, k, va: (
            acc
            if (not (k in b))
            else (
                lambda vb:
                    ((lambda nv: (acc if al_num_eq(nv, 0) else map_put(acc, k, nv)))((va & vb)) if (al_num_eq(k, 128) or
                        al_num_eq(k, 133) or
                        al_num_eq(k, 134) or
                        al_num_eq(k, 135) or
                        al_num_eq(k, 139) or
                        al_num_eq(k, 862) or
                        ((k >= 700) and (k < 731)) or
                        ((k >= 750) and (k < 781)) or
                        ((k >= 950) and (k < 981))) else (map_put(acc, k, (va if (va < vb) else vb)) if al_num_eq(k, 150) else (map_put(acc, k, va) if al_num_eq(va, vb) else (map_put(acc, k, vb) if ((k >= 256) and
                        (k < 287) and
                        (vb >= 0) and
                        (vb < 31) and
                        al_num_eq(al_map_get_or(a, al_wrap((256 + vb)), -1), va)) else (map_put(acc, k, va) if ((k >= 256) and
                        (k < 287) and
                        (va >= 0) and
                        (va < 31) and
                        al_num_eq(al_map_get_or(b, al_wrap((256 + va)), -1), vb)) else acc)))))
            )(b.get(k))
        )), {}, a)

# Preserve callee-saved (`x19..x25`, mask `66584576`) `700..780`/`950..980` and entry-`x0` (`135`/`136`/`139`) proof entries across a call.
def xav_a64_gc_om_call_keep(om: XaiIntIntMap) -> XaiIntIntMap:
    if al_num_eq(al_len(om), 0):
        return om
    else:
        return al_map_fold((lambda acc, k, v: ((lambda nv: (acc if al_num_eq(nv, 0) else map_put(acc, k, nv)))((v & 58720256)) if al_num_eq(k, 134) else ((lambda nv: (acc if al_num_eq(nv, 0) else map_put(acc, k, nv)))((v & 66584576)) if (((k >= 719) and (k <= 725)) or
            ((k >= 769) and (k <= 775)) or
            al_num_eq(k, 135) or
            al_num_eq(k, 139)) else (map_put(acc, k, v) if (al_num_eq(k, 136) or ((k >= 969) and (k <= 975))) else (map_put(acc, k, v) if ((al_num_eq(k, 144) or al_num_eq(k, 145) or al_num_eq(k, 146)) and
            al_num_eq(al_map_get_or(om, 144, 0), 1) and
            ((145 in om) or
                al_truthy((lambda v3: (al_bool((v3 >= 19)) and al_bool((v3 <= 25))))(al_map_get_or(om, 143, -1)))) and
            ((146 in om) or
                al_truthy((lambda v2: (al_bool((v2 >= 19)) and al_bool((v2 <= 25))))(al_map_get_or(om, 142, -1))))) else (map_put(acc, k, v) if ((al_num_eq(k, 142) or al_num_eq(k, 143)) and
            al_num_eq(al_map_get_or(om, 144, 0), 1) and
            (v >= 19) and
            (v <= 25)) else acc)))))), {}, om)

# Record `cset rd eq/ne` tag-test boolean provenance in `om[750+rd]`/`om[700+rd]` (GPRs from `st0[12]`) and
# `om[900+rd]`/`om[800+rd]` (stack slot from `om[850]`).
def xav_a64_gc_cset_om(st0: list[Any], s1: list[Any], rd: int, cc: Any) -> list[Any]:
    if (not ((rd >= 0) and (rd < 31) and stringp(cc))):
        return s1
    else:
        eq_p = (al_equal(cc, "eq") or al_equal(cc, "e"))
        ne_p = al_equal(cc, "ne")
        cfxm = al_at(st0, 12)
        cinv = al_at(st0, 13)
        fm = ((cfxm & (xav_bit(rd) ^ -1)) if (al_num_eq(cinv, -1) and (not al_num_eq(cfxm, 0))) else 0)
        m0 = al_at(s1, 15)
        m1 = (m0 if al_num_eq(fm, 0) else (map_put(m0, al_wrap((750 + rd)), fm) if al_truthy(eq_p) else (map_put(m0, al_wrap((700 + rd)), fm) if al_truthy(ne_p) else m0)))
        sw = ((al_at(st0, 15)).get(850) if (850 in al_at(st0, 15)) else 0)
        m2 = (m1 if (not ((sw <= -16) and al_num_eq((sw & 7), 0))) else (map_put(m1, al_wrap((900 + rd)), sw) if al_truthy(eq_p) else (map_put(m1, al_wrap((800 + rd)), sw) if al_truthy(ne_p) else m1)))
        if al_eq(m2, m0):
            return s1
        else:
            return map_put(s1, 15, m2)

# Upgrade a proven-tagged stack slot `[x29 + w]` (`sl[w] == 1`) to `3` (`pfix`) on a proven `(slot & 7) == 0` edge.
def xav_a64_gc_refine_slot_pfix(st: list[Any], w: int) -> list[Any]:
    if ((w <= -16) and al_num_eq((w & 7), 0) and al_num_eq(al_map_get_or(al_at(st, 8), w, 2), 1)):
        return map_put(st, 8, map_put(al_at(st, 8), w, 3))
    else:
        return st

# Refine an NZCV (`om[850]`) or `cset eq` (`om[900+br]`) stack-slot tag-test to `pfix` on a matching `bcond`/`cbz`/`cbnz` edge.
def xav_a64_gc_bcond_slot_pfix(st: list[Any], top: str, ok_p: bool, br, taken_p: bool) -> list[Any]:
    s1 = (
        xav_a64_gc_refine_slot_pfix(st, (al_at(st, 15)).get(850))
        if (al_eq(top, sym("bcond")) and al_truthy(ok_p) and (850 in al_at(st, 15)))
        else st
    )
    if (al_truthy((al_eq(top, sym("cbnz")) if al_truthy(taken_p) else al_eq(top, sym("cbz")))) and
        al_truthy(fixnump(br)) and
        (br >= 0) and
        (br < 31) and
        (al_wrap((900 + br)) in al_at(s1, 15))):
        return xav_a64_gc_refine_slot_pfix(s1, (al_at(s1, 15)).get(al_wrap((900 + br))))
    else:
        return s1

# Record GPR tag-test (`om[700+rd] = fm`) and stack-slot tag-test (`om[800+rd] = w` from `om[512+rn]`) after `and-bm rd rn 0 2`.
def xav_a64_gc_andbm_slot_om(s1: list[Any], om: XaiIntIntMap, is_t7: bool, rd: int, rn: int, fm: int) -> list[Any]:
    if (not ((rd >= 0) and (rd < 31))):
        return s1
    else:
        m0 = al_at(s1, 15)
        m1 = (map_put(m0, al_wrap((700 + rd)), fm) if (not al_num_eq(fm, 0)) else m0)
        sw = (
            om.get(al_wrap((512 + rn)))
            if (al_truthy(is_t7) and (rn >= 0) and (rn < 31) and (al_wrap((512 + rn)) in om))
            else 0
        )
        m2 = (map_put(m1, al_wrap((800 + rd)), sw) if ((sw <= -16) and al_num_eq((sw & 7), 0)) else m1)
        if al_eq(m2, m0):
            return s1
        else:
            return map_put(s1, 15, m2)

# Update NZCV stack-slot tag-test `om[850]` on a flag-setting instruction: bind `om[800+r]` on `cmp-i r 0`, else clear.
def xav_a64_gc_cmp_slot_om(om: XaiIntIntMap, op: str, r: Any, imm: Any) -> XaiIntIntMap:
    if (al_eq(op, sym("cmp-i")) and
        al_equal(imm, 0) and
        al_truthy(fixnump(r)) and
        (r >= 0) and
        (r < 31) and
        (al_wrap((800 + r)) in om)):
        return map_put(om, 850, om.get(al_wrap((800 + r))))
    elif (850 in om):
        return map_del(om, 850)
    else:
        return om

# Update NZCV stack-slot tag-test `om[850]` on `(tst-bm rn 0 2)`: bind `om[512+rn]` when aligned `<= -16`, else clear.
def xav_a64_gc_tstbm_slot_om(om: XaiIntIntMap, rn: int) -> XaiIntIntMap:
    sw = (
        om.get(al_wrap((512 + rn)))
        if ((rn >= 0) and (rn < 31) and (al_wrap((512 + rn)) in om))
        else 0
    )
    if ((sw <= -16) and al_num_eq((sw & 7), 0)):
        return map_put(om, 850, sw)
    elif (850 in om):
        return map_del(om, 850)
    else:
        return om

# Classify string payload load at `imap[i]`: `1` = self-contained bounded `ro` load, `2` = CFG-sound `bcs` read, `0` = none.
def xav_a64_sa_str_pay_ld_k(op: str, ins: list[Any], imap: list[Any], i: int, sp_off, xlens: XaiStrIntMap, vbase: int, no_oc: bool, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> int:
    if (not (al_eq(op, sym("ldr-rb")) or
        al_eq(op, sym("ldr-rx")) or
        al_eq(op, sym("ldr-rw")) or
        al_eq(op, sym("ldr-rh")))):
        return 0
    elif al_truthy(xav_a64_ro_sa_load_ok_p(ins, sp_off)):
        return 1
    elif ((not al_truthy(no_oc)) and
        (al_len(xlens) > 0) and
        al_equal(xav_i4(ins), 0) and
        al_truthy(xav_a64_sa_bc_str_read_p(imap, i, xav_i2(ins), xav_i3(ins), xav_a64_load_width(op), sp_off, vbase, l2b, ind_blks))):
        return 2
    else:
        return 0

# Intersect `sp` and `lm` across both exclusive shrink-wrapped prologue copies `[sw-ti..sw-te)` and `[ecut+1..sw-fe)`.
# local
def xav_a64_bcs_sw_merge(imap: list[Any], ecut: int, sw_ti: int, sw_te: int, sw_fe: int, fm: int, sp0: XaiIntIntMap, lm0: XaiIntIntMap) -> tuple[XaiIntIntMap, XaiIntIntMap]:
    sp_a, lm_a = xav_a64_bcs_scan_len(imap, sw_ti, sw_te, sp0, lm0, True, fm)
    sp_b, lm_b = xav_a64_bcs_scan_len(imap, al_wrap((ecut + 1)), sw_fe, sp0, lm0, True, fm)
    return (xav_a64_bcs_map_inter(sp_a, sp_b), xav_a64_bcs_map_inter(lm_a, lm_b))

# True when function entry label `ek` (`imap[0]`) can be re-entered by any local branch or indirect jump in `imap[k..n)`.
# local
def xav_a64_bcs_entry_reentered_p(imap: list[Any], k: int, n: int, ek: str, has_br: bool, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> bool:
    if (al_num_eq(k, 1) and
        al_truthy(has_br) and
        al_truthy(xav_a64_bcs_ind_hit_p(imap, ek, l2b, ind_blks))):
        return True
    elif (k >= n):
        return None
    else:
        ins = al_at(imap, k)
        op = head(ins)
        tg = xav_a64_bcs_br_tgt(ins)
        if (((not (tg is None)) and al_equal(tg, ek)) or
            (al_truthy(has_br) and
                al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("adr-lbl")) or al_equal(__xar_k, sym("adr-lbl-add")) else None))(op)) and
                al_equal(xav_lbl_key(xav_i2(ins)), ek))):
            return True
        else:
            return xav_a64_bcs_entry_reentered_p(imap, al_wrap((k + 1)), n, ek, has_br, l2b, ind_blks)

# Build `(values ok lm lm-ent sp-ent)` for `xav-a64-sa-bc-str-read-p`, proving `base-src` holds the tracked entry string `sp0`
# right at `base-at` (intersecting both copies when `sw-ok` marks a dual shrink-wrapped prologue, or advancing across an
# acyclic forward-only post-entry specialization diamond `(lbl pd-m)` that strictly dominates `idx`).
# local
def xav_a64_bcs_build_lm(imap: list[Any], n: int, idx: int, ecut: int, bstart: int, jb: int, base_at: int, base_src: int, lmap: XaiStrIntMap, reach: XaiIntIntMap | None, sw_ok: bool, sw_ti: int, sw_te: int, sw_fe: int, fm: int, sp0: XaiIntIntMap, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> tuple[bool, XaiIntIntMap, XaiIntIntMap, XaiIntIntMap]:
    k0 = (al_wrap((sw_fe + 1)) if al_truthy(sw_ok) else ecut)
    es = xav_a64_bcs_blk_start(imap, k0)
    if (jb < ecut):
        elim = (ecut if (ecut < idx) else idx)
        sp_b, lm_b = xav_a64_bcs_scan_len(imap, 1, base_at, sp0, {}, True, fm)
        if (not (base_src in sp_b)):
            return (None, {}, {}, {})
        else:
            sp1a, lm0a = xav_a64_bcs_scan_len(imap, base_at, elim, sp_b, lm_b, True, fm)
            sp1, lm0 = (
    xav_a64_bcs_sw_merge(imap, ecut, sw_ti, sw_te, sw_fe, fm, sp1a, lm0a)
    if al_truthy(sw_ok)
    else (sp1a, lm0a)
)
            lm1 = (lm0 if (idx < ecut) else xav_a64_bcs_kill_after(imap, k0, n, es, reach, sw_ti, sw_te, fm, lm0))
            sp2 = (sp1 if (idx < ecut) else xav_a64_bcs_kill_after(imap, k0, n, es, reach, sw_ti, sw_te, fm, sp1))
            if (bstart >= ecut):
                _sp3, lm = xav_a64_bcs_scan_len(imap, bstart, idx, sp2, lm1, None, fm)
                return (True, lm, lm1, sp2)
            else:
                return (True, lm0, lm0, sp1)
    else:
        sp_p, lm_p = xav_a64_bcs_scan_len(imap, 1, ecut, sp0, {}, True, fm)
        pd_m, pd_e = (
    (-1, -1)
    if al_truthy(sw_ok)
    else (
        lambda plim:
            xav_a64_bcs_post_dom(
                imap,
                al_wrap((ecut + 1)),
                plim,
                ecut,
                n,
                jb,
                bstart,
                lmap,
                reach,
                l2b,
                ind_blks
            )
    )((al_wrap((ecut + 48)) if (al_wrap((ecut + 48)) < bstart) else al_wrap((bstart - 1))))
)
        sp1, lm0 = (xav_a64_bcs_sw_merge(imap, ecut, sw_ti, sw_te, sw_fe, fm, sp_p, lm_p) if al_truthy(sw_ok) else ((
    lambda sp_m, lm_m:
        xav_a64_bcs_scan_len(imap, al_wrap((pd_m + 1)), pd_e, sp_m, lm_m, True, fm)
)(xav_a64_bcs_kill_after(imap, ecut, pd_m, xav_a64_bcs_blk_start(imap, ecut), None, -1, -1, fm, sp_p), xav_a64_bcs_kill_after(imap, ecut, pd_m, xav_a64_bcs_blk_start(imap, ecut), None, -1, -1, fm, lm_p)) if (pd_m > 0) else (sp_p, lm_p)))
        k1 = (pd_e if (pd_e > 0) else k0)
        es1 = xav_a64_bcs_blk_start(imap, k1)
        lm1 = xav_a64_bcs_kill_after(imap, k1, n, es1, reach, sw_ti, sw_te, fm, lm0)
        sp2 = xav_a64_bcs_kill_after(imap, k1, n, es1, reach, sw_ti, sw_te, fm, sp1)
        jb_s = (xav_a64_bcs_blk_start(imap, jb) if (jb < bstart) else bstart)
        sp_b, lm_b = xav_a64_bcs_scan_len(imap, jb_s, base_at, sp2, lm1, None, fm)
        if (not (base_src in sp_b)):
            return (None, {}, {}, {})
        elif (jb < bstart):
            _sp3, lm = xav_a64_bcs_scan_len(imap, bstart, idx, sp2, lm1, None, fm)
            return (True, lm, lm1, sp2)
        else:
            _sp3, lm = xav_a64_bcs_scan_len(imap, base_at, idx, sp_b, lm_b, None, fm)
            return (True, lm, lm1, sp2)

# Resolve `oreg` across `[1..olim)` (or intersecting both copies of a dual shrink-wrapped prologue when `sw-ok`).
# local
def xav_a64_bcs_resolve_oreg(imap: list[Any], olim: int, ecut: int, rstr: int, ssl: int, fm: int, sw_ok: bool, sw_ti: int, sw_te: int, sw_fe: int) -> int:
    o0 = xav_a64_bcs_orig_reg(imap, 1, 1, 1, olim, rstr, ssl, fm, -1)
    if ((o0 >= 0) or (not al_truthy(sw_ok))):
        return o0
    else:
        oa = xav_a64_bcs_orig_reg(imap, sw_ti, ecut, sw_ti, sw_te, rstr, ssl, fm, -1)
        ob = xav_a64_bcs_orig_reg(imap, al_wrap((ecut + 1)), ecut, al_wrap((ecut + 1)), sw_fe, rstr, ssl, fm, -1)
        if ((oa >= 0) and al_num_eq(oa, ob)):
            return oa
        else:
            return -1

# True when `(ldr-r{b,h,w,x} d base didx 0)` at `imap[idx]` is a CFG-sound in-bounds read of an unshifted tag-2 string
# payload (`base = rstr + 14` with `didx + w - 1 < [rstr + 6]`, or `base = rstr + 13` with `w == 8` and `didx + 6 < [rstr + 6]`).
def xav_a64_sa_bc_str_read_p(imap: list[Any], idx: int, base: int, didx: int, w: int, sp_off, vbase: int, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> bool:
    if ((idx < 3) or (base < 0) or (base >= 28) or (didx < 0) or (didx >= 30) or al_num_eq(base, didx)):
        return None
    else:
        n = al_len(imap)
        e0 = al_at(imap, 0)
        ek = (xav_lbl_key(xav_i1(e0)) if al_eq(head(e0), sym("lbl")) else None)
        if (stringp(ek) and
            al_truthy(xav_a64_bcs_entry_reentered_p(imap, 1, n, ek, xav_a64_bcs_has_br_p(imap, 0, n), l2b, ind_blks))):
            return None
        else:
            bstart = xav_a64_bcs_blk_start(imap, idx)
            fm = xav_a64_bcs_fa_mask(imap, n, 2684354560, 8)
            lmap, reach = xav_a64_bcs_reach_info(imap, n, bstart)
            ecut = xav_a64_bcs_entry_cut(imap, 1, n, lmap, reach)
            sw_ok, sw_ti, sw_te, sw_fe = xav_a64_bcs_sw_pro(imap, ecut, n, idx, lmap, reach, l2b, ind_blks)
            jb, rstr, off = xav_a64_bcs_find_base(imap, idx, ecut, bstart, reach, base, w, l2b, ind_blks)
            if ((jb < 1) or
                ((not al_num_eq(rstr, base)) and al_truthy(xav_a64_sa_reg_shifted_p(sp_off, rstr))) or
                ((not al_num_eq((vbase & 1024), 0)) and
                    al_truthy((
                        lambda bb, br:
                            al_bool((not ((xav_a64_xstr_pay_rem(bb) > 0) or
                                ((not al_num_eq(rstr, base)) and al_truthy(xav_a64_sa_str_base_mark_p(br))))))
                    )((0 if (sp_off is None) else al_map_get_or(sp_off, al_wrap((300 + base)), 0)), (0 if (sp_off is None) else al_map_get_or(sp_off, al_wrap((300 + rstr)), 0)))))):
                return None
            else:
                req = (6 if al_num_eq(off, 13) else al_wrap((w - 1)))
                slim = (
                    lambda s0:
                        (s0 if (s0 > bstart) else bstart)
                )((al_wrap((jb - 8)) if (al_wrap((jb - 8)) > 1) else 1))
                base_at, ssl = xav_a64_bcs_find_ssl(imap, al_wrap((jb - 1)), slim, jb, rstr)
                base_src = (al_wrap((1000 - ssl)) if (ssl < 0) else rstr)
                elim = (ecut if (ecut < idx) else idx)
                olim = (base_at if (base_at < elim) else elim)
                oreg = xav_a64_bcs_resolve_oreg(imap, olim, ecut, rstr, ssl, fm, sw_ok, sw_ti, sw_te, sw_fe)
                rstr_ok = (al_bool((oreg >= 0)) or (al_bool(al_num_eq(ssl, 0)) and al_bool((rstr < 8))))
                if (not al_truthy(rstr_ok)):
                    return None
                else:
                    sp0 = (map_put({}, oreg, 1) if (oreg >= 0) else map_put({}, rstr, 1))
                    lm_ok, lm, lm_ent, sp_ent = xav_a64_bcs_build_lm(imap, n, idx, ecut, bstart, jb, base_at, base_src, lmap, reach, sw_ok, sw_ti, sw_te, sw_fe, fm, sp0, l2b, ind_blks)
                    if ((not al_truthy(lm_ok)) or (al_num_eq(al_len(lm), 0) and al_num_eq(al_len(sp_ent), 0))):
                        return None
                    else:
                        return al_or(
                            (
                                lambda lim, rfix:
                                    xav_a64_bcs_find_chk(imap, al_wrap((idx - 1)), lim, idx, ecut, didx, rfix, req, fm, lm, lm_ent, sp_ent, None, -1, True, l2b, ind_blks)
                            )((al_wrap((idx - 16)) if (al_wrap((idx - 16)) > 0) else 0), xav_a64_bcs_fix_src(imap, al_wrap((idx - 1)), (al_wrap((idx - 16)) if (al_wrap((idx - 16)) > bstart) else bstart), didx)),
                            lambda: (
                                xav_a64_bcs_bce_loop_p(imap, idx, jb, didx, rstr, oreg, ssl, l2b, ind_blks)
                                if al_num_eq(req, 0)
                                else None
                            )
                        )

# True when an `N=0` AArch64 logical bitmask immediate `(immr, imms)` clears all low 3 bits `(w & 7) == 0`.
def xav_a64_gc_bm0_fix_p(immr: int, imms: int) -> bool:
    if ((immr < 0) or (immr > 63) or (imms < 0) or (imms > 59)):
        return None
    else:
        es = (32 if (imms < 32) else (16 if (imms < 48) else (8 if (imms < 56) else 4)))
        m = al_wrap((es - 1))
        r = (immr & m)
        s = (imms & m)
        return (al_bool((r >= 1)) and (al_bool((r <= al_wrap((es - 3)))) and al_bool((s < r))))

# True when `(add-r rd r1 r2)` computes `v + 8*k` for verified all-fixnum quote vector `v` and bounds-checked byte offset `8*k`.
def xav_a64_gc_fxv_addr_p(om: XaiIntIntMap, r1: int, r2: int) -> bool:
    return (
        al_bool((r1 >= 0)) and
        (
            al_bool((r1 < 31)) and
            (
                al_bool((r2 >= 0)) and
                (
                    al_bool((r2 < 31)) and
                    (
                        (
                            al_bool(al_num_eq(al_map_get_or(om, al_wrap((600 + r1)), 0), 1)) and
                            al_bool(al_num_eq(al_map_get_or(om, al_wrap((600 + r2)), 0), al_wrap((50 + r1))))
                        ) or
                        (
                            al_bool(al_num_eq(al_map_get_or(om, al_wrap((600 + r2)), 0), 1)) and
                            al_bool(al_num_eq(al_map_get_or(om, al_wrap((600 + r1)), 0), al_wrap((50 + r2))))
                        )
                    )
                )
            )
        )
    )

# Update pending verified-fixvec bounds check `om[640]` on a flag-setting instruction (`cmp-r-lsl ridx rlen 3` sets `ridx*32+rv`; others clear).
def xav_a64_gc_fxv_flag_om(ins: list[Any], om: XaiIntIntMap, pfix: int) -> XaiIntIntMap:
    om0 = (map_del(om, 640) if (640 in om) else om)
    op = head(ins)
    if (al_eq(op, sym("cmp-r-lsl")) and
        al_equal(xav_i3(ins), 3) and
        al_truthy(fixnump(xav_i1(ins))) and
        al_truthy(fixnump(xav_i2(ins)))):
        ri = xav_i1(ins)
        rl = xav_i2(ins)
        lv = (al_map_get_or(om0, al_wrap((600 + rl)), 0) if ((rl >= 0) and (rl < 31)) else 0)
        if ((lv >= 10) and
            (lv <= 40) and
            (ri >= 0) and
            (ri < 31) and
            (not al_num_eq(ri, al_wrap((lv - 10)))) and
            (not al_num_eq((pfix & xav_bit(ri)), 0))):
            return map_put(om0, 640, (al_wrap((ri << 5)) | al_wrap((lv - 10))))
        else:
            return om0
    else:
        return om0

# Refine `st` on `bcond cc` (`taken-p`: branch taken vs fallthrough) using pending `om[640]` (`ridx < len(rv)*8` unsigned).
def xav_a64_gc_fxv_bcond(st: list[Any], cc: str, taken_p: bool) -> list[Any]:
    om = al_at(st, 15)
    if (not (640 in om)):
        return st
    else:
        p = om.get(640)
        ri = (p >> 5)
        rv = (p & 31)
        om0 = map_del(om, 640)
        ok = (
            (al_equal(cc, "cc") or (al_equal(cc, "lo") or al_equal(cc, "b")))
            if al_truthy(taken_p)
            else (al_equal(cc, "cs") or (al_equal(cc, "hs") or al_equal(cc, "ae")))
        )
        return map_put(st, 15, (
            map_put(om0, al_wrap((600 + ri)), al_wrap((50 + rv)))
            if (al_truthy(ok) and al_num_eq(al_map_get_or(om0, al_wrap((600 + rv)), 0), 1))
            else om0
        ))

# Evaluate AArch64 condition code `cc` against 4-bit NZCV flags (`N=8, Z=4, C=2, V=1`): 1=true, 0=false, -1=unknown.
def xav_a64_nzcv_cc_eval(cc: str, nzcv: int) -> int:
    n = al_bool((not al_num_eq((nzcv & 8), 0)))
    z = al_bool((not al_num_eq((nzcv & 4), 0)))
    c = al_bool((not al_num_eq((nzcv & 2), 0)))
    v = al_bool((not al_num_eq((nzcv & 1), 0)))
    nv = al_eq(n, v)
    if (al_equal(cc, "eq") or al_equal(cc, "e")):
        if al_truthy(z):
            return 1
        else:
            return 0
    elif al_equal(cc, "ne"):
        if al_truthy(z):
            return 0
        else:
            return 1
    elif (al_equal(cc, "cs") or al_equal(cc, "hs") or al_equal(cc, "ae")):
        if al_truthy(c):
            return 1
        else:
            return 0
    elif (al_equal(cc, "cc") or al_equal(cc, "lo") or al_equal(cc, "b")):
        if al_truthy(c):
            return 0
        else:
            return 1
    elif al_equal(cc, "mi"):
        if al_truthy(n):
            return 1
        else:
            return 0
    elif al_equal(cc, "pl"):
        if al_truthy(n):
            return 0
        else:
            return 1
    elif al_equal(cc, "vs"):
        if al_truthy(v):
            return 1
        else:
            return 0
    elif al_equal(cc, "vc"):
        if al_truthy(v):
            return 0
        else:
            return 1
    elif (al_equal(cc, "hi") or al_equal(cc, "a")):
        if (al_truthy(c) and (not al_truthy(z))):
            return 1
        else:
            return 0
    elif (al_equal(cc, "ls") or al_equal(cc, "be")):
        if ((not al_truthy(c)) or al_truthy(z)):
            return 1
        else:
            return 0
    elif al_equal(cc, "ge"):
        if al_truthy(nv):
            return 1
        else:
            return 0
    elif (al_equal(cc, "lt") or al_equal(cc, "l")):
        if al_truthy(nv):
            return 0
        else:
            return 1
    elif (al_equal(cc, "gt") or al_equal(cc, "g")):
        if ((not al_truthy(z)) and al_truthy(nv)):
            return 1
        else:
            return 0
    elif al_equal(cc, "le"):
        if (al_truthy(z) or (not al_truthy(nv))):
            return 1
        else:
            return 0
    else:
        return -1

