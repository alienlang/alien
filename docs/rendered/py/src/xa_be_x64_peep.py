# [Alien pure view (python) | 157 fns, 0 structs | 0 effectful]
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Lookup integer key `k` in peephole alist `al`, returning its cdr or nil.
def xa_be_x64_peep_al_get(k, al):
    if (al is None):
        return None
    elif al_num_eq(head(head(al)), k):
        return tail(head(al))
    else:
        return xa_be_x64_peep_al_get(k, tail(al))

# Return true if GPR `r` appears as destination or source in register-copy alist `al`.
def xa_be_x64_peep_al_has_copy_p(r, al):
    if (al is None):
        return None
    elif (al_num_eq(head(head(al)), r) or al_num_eq(tail(head(al)), r)):
        return True
    else:
        return xa_be_x64_peep_al_has_copy_p(r, tail(al))

# Tail-recursively filter register-copy cache entries involving GPR `r`.
def xa_be_x64_peep_al_del_copy_loop(r, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        return xa_be_x64_peep_al_del_copy_loop(r, tail(al), (acc if (al_num_eq(head(p), r) or al_num_eq(tail(p), r)) else cons(p, acc)))

# Remove all register-copy cache entries involving GPR `r` (zero-alloc when absent).
def xa_be_x64_peep_al_del_copy(r, al, acc):
    if ((acc is None) and (not al_truthy(xa_be_x64_peep_al_has_copy_p(r, al)))):
        return al
    else:
        return xa_be_x64_peep_al_del_copy_loop(r, al, acc)

# Return true if GPR `r` appears as result or input in cached `and`-mask alist `al`.
def xa_be_x64_peep_al_has_and_p(r, al):
    if (al is None):
        return None
    elif (al_num_eq(head(head(al)), r) or al_num_eq(head(tail(head(al))), r)):
        return True
    else:
        return xa_be_x64_peep_al_has_and_p(r, tail(al))

# Tail-recursively filter cached `and`-mask facts involving GPR `r`.
def xa_be_x64_peep_al_del_and_loop(r, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        return xa_be_x64_peep_al_del_and_loop(r, tail(al), (acc if (al_num_eq(head(p), r) or al_num_eq(head(tail(p)), r)) else cons(p, acc)))

# Remove all cached `and`-mask facts involving GPR `r` (zero-alloc when absent).
def xa_be_x64_peep_al_del_and(r, al, acc):
    if ((acc is None) and (not al_truthy(xa_be_x64_peep_al_has_and_p(r, al)))):
        return al
    else:
        return xa_be_x64_peep_al_del_and_loop(r, al, acc)

# Return true if any stack-slot cache entry currently maps to GPR `r`.
def xa_be_x64_peep_al_has_slot_reg_p(r, al):
    if (al is None):
        return None
    elif al_num_eq(tail(head(al)), r):
        return True
    else:
        return xa_be_x64_peep_al_has_slot_reg_p(r, tail(al))

# Tail-recursively filter stack-slot cache entries whose cached value resides in GPR `r`.
def xa_be_x64_peep_al_del_slot_reg_loop(r, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        return xa_be_x64_peep_al_del_slot_reg_loop(r, tail(al), (acc if al_num_eq(tail(p), r) else cons(p, acc)))

# Find another live GPR aliased to `r` in copy alist `cm`, or -1.
# local
def xa_be_x64_peep_copy_peer(r, cm):
    if (cm is None):
        return -1
    elif al_num_eq(head(head(cm)), r):
        return tail(head(cm))
    elif al_num_eq(tail(head(cm)), r):
        return head(head(cm))
    else:
        return xa_be_x64_peep_copy_peer(r, tail(cm))

# Rewrite stack-slot entries cached in `r` to peer GPR `p`.
# local
def xa_be_x64_peep_al_xfer_slot_loop(r, p, al, acc):
    if (al is None):
        return acc
    else:
        e = head(al)
        return xa_be_x64_peep_al_xfer_slot_loop(r, p, tail(al), cons((cons(head(e), p) if al_num_eq(tail(e), r) else e), acc))

# Transfer stack-slot entries cached in `r` to a live copy peer in `cm`, else drop them (zero-alloc when absent).
# local
def xa_be_x64_peep_al_xfer_slot_reg(r, cm, sm):
    if ((sm is None) or (not al_truthy(xa_be_x64_peep_al_has_slot_reg_p(r, sm)))):
        return sm
    else:
        p = (-1 if (cm is None) else xa_be_x64_peep_copy_peer(r, cm))
        if ((p >= 0) and (not al_num_eq(p, 4)) and (not al_num_eq(p, 5))):
            return xa_be_x64_peep_al_xfer_slot_loop(r, p, sm, None)
        else:
            return xa_be_x64_peep_al_del_slot_reg_loop(r, sm, None)

# Invalidate stack-slot cache entries whose cached value resides in GPR `r` (zero-alloc when absent).
def xa_be_x64_peep_al_del_slot_reg(r, al, acc):
    if ((acc is None) and (not al_truthy(xa_be_x64_peep_al_has_slot_reg_p(r, al)))):
        return al
    else:
        return xa_be_x64_peep_al_del_slot_reg_loop(r, al, acc)

# Return true if frame offset `off` is present in stack-slot cache `al`.
def xa_be_x64_peep_al_has_slot_off_p(off, al):
    if (al is None):
        return None
    elif al_num_eq(head(head(al)), off):
        return True
    else:
        return xa_be_x64_peep_al_has_slot_off_p(off, tail(al))

# Tail-recursively filter the stack-slot cache entry for frame offset `off`.
def xa_be_x64_peep_al_del_slot_off_loop(off, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        return xa_be_x64_peep_al_del_slot_off_loop(off, tail(al), (acc if al_num_eq(head(p), off) else cons(p, acc)))

# Invalidate the stack-slot cache entry for frame offset `off` (zero-alloc when absent).
def xa_be_x64_peep_al_del_slot_off(off, al, acc):
    if ((acc is None) and (not al_truthy(xa_be_x64_peep_al_has_slot_off_p(off, al)))):
        return al
    else:
        return xa_be_x64_peep_al_del_slot_off_loop(off, al, acc)

# Invalidate cached stack-slot entries whose `[k, k+w)` byte range overlaps `[off, off+w)`.
def xa_be_x64_peep_al_del_slot_overlap(off, w, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        k = head(p)
        if ((al_wrap((k + w)) > off) and (k < al_wrap((off + w)))):
            return xa_be_x64_peep_al_del_slot_overlap(off, w, tail(al), acc)
        else:
            return xa_be_x64_peep_al_del_slot_overlap(off, w, tail(al), cons(p, acc))

# Drops leading local labels that no jump references (fallthrough-only block entries) from an IR suffix
# (`ref-m` is the `(referenced-labels . flag-users)` pair of `xa-be-x64-peep-label-info`).
def xa_be_x64_peep_skip_unref_lbls(xs, ref_m):
    if (pairp(xs) and
        al_num_eq(head(head(xs)), 0) and
        al_truthy(xa_be_x64_peep_local_lbl_p(nth(1, head(xs)))) and
        (not (nth(1, head(xs)) in head(ref_m)))):
        return xa_be_x64_peep_skip_unref_lbls(tail(xs), ref_m)
    else:
        return xs

# Return true if `lbl` is a function-local label (numeric ID or `.L`-prefixed string).
def xa_be_x64_peep_local_lbl_p(lbl):
    return (
        numberp(lbl) or
        (
            stringp(lbl) and
            (
                al_bool((al_len(lbl) >= 2)) and
                (al_bool(al_num_eq(al_at(lbl, 0), 46)) and al_bool(al_num_eq(al_at(lbl, 1), 76)))
            )
        )
    )

# Record a predecessor fact once. Any disagreement (including an unknown input) is absorbing.
# local
def xa_be_x64_peep_note_pred(m, lbl, fact):
    old = m.get(lbl)
    if al_eq(old, sym("bad")):
        return m
    elif (old is None):
        return map_put(m, lbl, fact)
    elif al_equal(old, fact):
        return m
    else:
        return map_put(m, lbl, sym("bad"))

# A single predecessor can supply either a slot store or a register copy, never both.
# local
def xa_be_x64_peep_pred_fact(ins):
    if (ins is None):
        return sym("bad")
    elif (al_num_eq(head(ins), 3) and
        al_num_eq(head(tail(ins)), 5) and
        (nth(2, ins) < 0) and
        (not al_num_eq(nth(3, ins), 5))):
        return cons(sym("slot"), cons(nth(2, ins), nth(3, ins)))
    elif al_num_eq(head(ins), 1):
        d = head(tail(ins))
        src = nth(2, ins)
        if (al_num_eq(d, src) or
            al_num_eq(d, 4) or
            al_num_eq(d, 5) or
            al_num_eq(src, 4) or
            al_num_eq(src, 5)):
            return sym("bad")
        else:
            return cons(sym("copy"), cons(d, src))
    else:
        return sym("bad")

# Collect refs, flags, back edges, and a uniform predecessor fact for each local target.
# A target with mixed or unknown inputs gets no fact, just as with separate store/copy tables.
# The labels already passed live in a bit table over the span of the fixnum labels `xs` defines when `seen` starts
# empty and the span is at most 65536 (`xa-be-x64-peep-label-info-bs`), else in the `seen` map.
def xa_be_x64_peep_label_info_r2(xs, ref_m, flag_m, seen, back_m, pred_m, prev_ins):
    rg = (xa_be_x64_peep_def_lbl_span(xs, 0, 0, None) if al_num_eq(al_len(seen), 0) else None)
    if ((rg is None) or (al_wrap((tail(rg) - head(rg))) > 65535)):
        return xa_be_x64_peep_label_info_m(xs, ref_m, flag_m, seen, back_m, pred_m, prev_ins)
    else:
        return xa_be_x64_peep_label_info_bs(xs, ref_m, flag_m, ([0] * (al_wrap((al_wrap((tail(rg) - head(rg))) + 1)))), head(rg), tail(rg), seen, back_m, pred_m, prev_ins)

# `(lo . hi)` of the fixnum labels that label instructions of `xs` define, or nil when there are none.
def xa_be_x64_peep_def_lbl_span(xs, lo, hi, found):
    if (xs is None):
        if al_truthy(found):
            return cons(lo, hi)
        else:
            return None
    else:
        ins = head(xs)
        if (al_num_eq(head(ins), 0) and numberp(head(tail(ins)))):
            l = head(tail(ins))
            if al_truthy(found):
                return xa_be_x64_peep_def_lbl_span(tail(xs), (l if (l < lo) else lo), (l if (l > hi) else hi), True)
            else:
                return xa_be_x64_peep_def_lbl_span(tail(xs), l, l, True)
        else:
            return xa_be_x64_peep_def_lbl_span(tail(xs), lo, hi, found)

# xa-be-x64-peep-label-info-m with the passed fixnum labels `lo..hi` marked in slot `l - lo` of `sb`, filled in place
# (other labels go to the `seen` map).
# local
# !unique: sb: !i64-vec
def xa_be_x64_peep_label_info_bs(xs, ref_m, flag_m, sb: list[int], lo: int, hi: int, seen, back_m, pred_m, prev_ins):
    if (xs is None):
        return [ref_m, flag_m, back_m, pred_m]
    else:
        ins = head(xs)
        rest = tail(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            l = head(tail(ins))
            in_p = (numberp(l) and (al_bool((l >= lo)) and al_bool((l <= hi))))
            return xa_be_x64_peep_label_info_bs(rest, ref_m, (
                map_put(flag_m, l, True)
                if al_truthy(xa_be_x64_peep_flags_dead_next_p(rest, None, 8))
                else flag_m
            ), (i64_vec_set(sb, al_wrap((l - lo)), 1) if al_truthy(in_p) else sb), lo, hi, (seen if al_truthy(in_p) else map_put(seen, l, True)), back_m, pred_m, None)
        elif al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 191):
            return xa_be_x64_peep_label_info_bs(rest, ref_m, flag_m, sb, lo, hi, seen, back_m, pred_m, prev_ins)
        elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
            jcc = al_bool((op <= 6))
            l = (nth(2, ins) if al_truthy(jcc) else head(tail(ins)))
            pred1 = (
                xa_be_x64_peep_note_pred(pred_m, l, (sym("bad") if al_truthy(jcc) else xa_be_x64_peep_pred_fact(prev_ins)))
                if al_truthy(xa_be_x64_peep_local_lbl_p(l))
                else pred_m
            )
            seen_p = (
                al_bool(al_num_eq(al_vec_ref(sb, al_wrap((l - lo))), 1))
                if (numberp(l) and (l >= lo) and (l <= hi))
                else al_bool((l in seen))
            )
            return xa_be_x64_peep_label_info_bs(rest, (ref_m if (l in ref_m) else map_put(ref_m, l, True)), flag_m, sb, lo, hi, seen, (map_put(back_m, l, True) if al_truthy(seen_p) else back_m), pred1, None)
        elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 47):
            l = (nth(2, ins) if (op <= 16) else head(tail(ins)))
            pred1 = (
                xa_be_x64_peep_note_pred(pred_m, l, sym("bad"))
                if al_truthy(xa_be_x64_peep_local_lbl_p(l))
                else pred_m
            )
            return xa_be_x64_peep_label_info_bs(rest, (ref_m if (l in ref_m) else map_put(ref_m, l, True)), flag_m, sb, lo, hi, seen, map_put(back_m, l, True), pred1, None)
        else:
            return xa_be_x64_peep_label_info_bs(rest, ref_m, flag_m, sb, lo, hi, seen, back_m, pred_m, ins)

# xa-be-x64-peep-label-info-r2 with every passed label in the `seen` map.
# local
def xa_be_x64_peep_label_info_m(xs, ref_m, flag_m, seen, back_m, pred_m, prev_ins):
    if (xs is None):
        return [ref_m, flag_m, back_m, pred_m]
    else:
        ins = head(xs)
        rest = tail(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            l = head(tail(ins))
            return xa_be_x64_peep_label_info_m(rest, ref_m, (
                map_put(flag_m, l, True)
                if al_truthy(xa_be_x64_peep_flags_dead_next_p(rest, None, 8))
                else flag_m
            ), map_put(seen, l, True), back_m, pred_m, None)
        elif al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 191):
            return xa_be_x64_peep_label_info_m(rest, ref_m, flag_m, seen, back_m, pred_m, prev_ins)
        elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
            jcc = al_bool((op <= 6))
            l = (nth(2, ins) if al_truthy(jcc) else head(tail(ins)))
            pred1 = (
                xa_be_x64_peep_note_pred(pred_m, l, (sym("bad") if al_truthy(jcc) else xa_be_x64_peep_pred_fact(prev_ins)))
                if al_truthy(xa_be_x64_peep_local_lbl_p(l))
                else pred_m
            )
            return xa_be_x64_peep_label_info_m(rest, (ref_m if (l in ref_m) else map_put(ref_m, l, True)), flag_m, seen, (map_put(back_m, l, True) if (l in seen) else back_m), pred1, None)
        elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 47):
            l = (nth(2, ins) if (op <= 16) else head(tail(ins)))
            pred1 = (
                xa_be_x64_peep_note_pred(pred_m, l, sym("bad"))
                if al_truthy(xa_be_x64_peep_local_lbl_p(l))
                else pred_m
            )
            return xa_be_x64_peep_label_info_m(rest, (ref_m if (l in ref_m) else map_put(ref_m, l, True)), flag_m, seen, map_put(back_m, l, True), pred1, None)
        else:
            return xa_be_x64_peep_label_info_m(rest, ref_m, flag_m, seen, back_m, pred_m, ins)

# Single-pass IR label scan collecting referenced labels, flag-discarding label entries, and backward/indirect
# targets (`back-m`), returning `(list ref-m flag-m back-m)` so forward-only labels can safely intersect `copy-m`.
def xa_be_x64_peep_label_info_ex(xs, ref_m, flag_m, seen, back_m):
    r = xa_be_x64_peep_label_info_r2(xs, ref_m, flag_m, seen, back_m, {}, None)
    return [nth(0, r), nth(1, r), nth(2, r)]

# Collect referenced labels and independently prove which label entries discard incoming flags.
def xa_be_x64_peep_label_info(xs, ref_m, flag_m):
    r = xa_be_x64_peep_label_info_ex(xs, ref_m, flag_m, {}, {})
    return cons(nth(0, r), nth(1, r))

# Follow copy-m chains (max 4 hops) to find the canonical GPR holding the same value as r.
def xa_be_x64_peep_copy_root(r, copy_m, fuel):
    if ((copy_m is None) or (fuel <= 0)):
        return r
    else:
        hit = xa_be_x64_peep_al_get(r, copy_m)
        if (hit is None):
            return r
        else:
            return xa_be_x64_peep_copy_root(hit, copy_m, al_wrap((fuel - 1)))

# Substitute READ-ONLY GPR source operands of `ins` using `copy-m` so redundant copies become dead.
# Never substitutes into destination/RMW operands, never places rsp/r12 in a SIB index, never substitutes rbp
# (copy-m excludes rsp/rbp), and never rewrites `mov-ripr` to source r11 (far JIT invariant).
def xa_be_x64_peep_subst_ins(ins, copy_m):
    if (copy_m is None):
        return ins
    else:
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 1):
            d = nth(1, ins)
            s = nth(2, ins)
            s1 = xa_be_x64_peep_copy_root(s, copy_m, 4)
            if al_num_eq(s1, s):
                return ins
            else:
                return [1, d, s1]
        elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13):
            r = nth(1, ins)
            r1 = xa_be_x64_peep_copy_root(r, copy_m, 4)
            if al_num_eq(r1, r):
                return ins
            else:
                return [op, r1, nth(2, ins)]
        elif al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28):
            a = nth(1, ins)
            b = nth(2, ins)
            a1 = xa_be_x64_peep_copy_root(a, copy_m, 4)
            b1 = xa_be_x64_peep_copy_root(b, copy_m, 4)
            if (al_num_eq(a1, a) and al_num_eq(b1, b)):
                return ins
            else:
                return [op, a1, b1]
        elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245):
            b = nth(2, ins)
            b1 = (5 if al_num_eq(b, 5) else xa_be_x64_peep_copy_root(b, copy_m, 4))
            if al_num_eq(b1, b):
                return ins
            else:
                return [op, nth(1, ins), b1, nth(3, ins)]
        elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144):
            b = nth(1, ins)
            v = nth(3, ins)
            b1 = (5 if al_num_eq(b, 5) else xa_be_x64_peep_copy_root(b, copy_m, 4))
            v1 = xa_be_x64_peep_copy_root(v, copy_m, 4)
            if (al_num_eq(b1, b) and al_num_eq(v1, v)):
                return ins
            else:
                return [op, b1, nth(2, ins), v1]
        elif al_equal(__xar_case_k, 148):
            b = nth(2, ins)
            idx = nth(3, ins)
            b1 = (5 if al_num_eq(b, 5) else xa_be_x64_peep_copy_root(b, copy_m, 4))
            i0 = xa_be_x64_peep_copy_root(idx, copy_m, 4)
            i1 = (idx if al_num_eq((i0 & 7), 4) else i0)
            if (al_num_eq(b1, b) and al_num_eq(i1, idx)):
                return ins
            else:
                return [148, nth(1, ins), b1, i1, nth(4, ins), nth(5, ins)]
        elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247):
            b = nth(2, ins)
            idx = nth(3, ins)
            b1 = (5 if al_num_eq(b, 5) else xa_be_x64_peep_copy_root(b, copy_m, 4))
            i0 = xa_be_x64_peep_copy_root(idx, copy_m, 4)
            i1 = (idx if al_num_eq((i0 & 7), 4) else i0)
            if (al_num_eq(b1, b) and al_num_eq(i1, idx)):
                return ins
            else:
                t4 = tail(tail(tail(tail(ins))))
                if pairp(t4):
                    return [op, nth(1, ins), b1, i1, head(t4)]
                else:
                    return [op, nth(1, ins), b1, i1]
        elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 248):
            b = nth(1, ins)
            idx = nth(2, ins)
            v = nth(3, ins)
            b1 = (5 if al_num_eq(b, 5) else xa_be_x64_peep_copy_root(b, copy_m, 4))
            i0 = xa_be_x64_peep_copy_root(idx, copy_m, 4)
            i1 = (idx if al_num_eq((i0 & 7), 4) else i0)
            v1 = xa_be_x64_peep_copy_root(v, copy_m, 4)
            if (al_num_eq(b1, b) and al_num_eq(i1, idx) and al_num_eq(v1, v)):
                return ins
            else:
                t4 = tail(tail(tail(tail(ins))))
                if pairp(t4):
                    return [op, b1, i1, v1, head(t4)]
                else:
                    return [op, b1, i1, v1]
        elif al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 189) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 139):
            d = nth(1, ins)
            s = nth(2, ins)
            if (al_num_eq(op, 27) and al_num_eq(d, s)):
                return ins
            else:
                s1 = xa_be_x64_peep_copy_root(s, copy_m, 4)
                if al_num_eq(s1, s):
                    return ins
                else:
                    return [op, d, s1]
        elif al_equal(__xar_case_k, 77):
            s = nth(2, ins)
            s1 = xa_be_x64_peep_copy_root(s, copy_m, 4)
            if al_num_eq(s1, s):
                return ins
            else:
                return [77, nth(1, ins), s1, nth(3, ins)]
        elif al_equal(__xar_case_k, 76):
            s = nth(3, ins)
            s1 = xa_be_x64_peep_copy_root(s, copy_m, 4)
            if al_num_eq(s1, s):
                return ins
            else:
                return [76, nth(1, ins), nth(2, ins), s1]
        elif al_equal(__xar_case_k, 145):
            s = nth(3, ins)
            s1 = xa_be_x64_peep_copy_root(s, copy_m, 4)
            if al_num_eq(s1, s):
                return ins
            else:
                return [145, nth(1, ins), nth(2, ins), s1]
        elif al_equal(__xar_case_k, 71):
            v = nth(2, ins)
            v1 = xa_be_x64_peep_copy_root(v, copy_m, 4)
            if al_num_eq(v1, v):
                return ins
            else:
                return [71, nth(1, ins), v1]
        elif al_equal(__xar_case_k, 17):
            v = nth(2, ins)
            v0 = xa_be_x64_peep_copy_root(v, copy_m, 4)
            v1 = (v if al_num_eq(v0, 11) else v0)
            if al_num_eq(v1, v):
                return ins
            else:
                return [17, nth(1, ins), v1]
        else:
            return ins

# Preserve a non-nested base flag fact (`cmp-ri`/`cmp-rr`/`test-ri`/`test-rr`) across a flag-free def of GPR `d`.
def xa_be_x64_peep_base_flags_on_def(lf, d):
    if ((lf is None) or al_eq(head(lf), sym("logic"))):
        return None
    else:
        __xar_case_k = head(lf)
        if al_equal(__xar_case_k, sym("cmp-ri")) or al_equal(__xar_case_k, sym("test-ri")):
            if al_num_eq(nth(1, lf), d):
                return None
            else:
                return lf
        elif al_equal(__xar_case_k, sym("cmp-rr")) or al_equal(__xar_case_k, sym("test-rr")):
            if (al_num_eq(nth(1, lf), d) or al_num_eq(nth(2, lf), d)):
                return None
            else:
                return lf
        else:
            return None

# Preserve non-logic `last-flags` (`cmp-ri`/`cmp-rr`/`test-ri`/`test-rr`/`setcc`) across flag-free defs that do not
# modify any compared register; `'logic` is invalidated to preserve existing `test`-after-`mov` expectations.
def xa_be_x64_peep_flags_on_def(last_flags, d):
    if ((last_flags is None) or al_eq(head(last_flags), sym("logic"))):
        return None
    elif al_eq(head(last_flags), sym("setcc")):
        b1 = xa_be_x64_peep_base_flags_on_def(nth(1, last_flags), d)
        if al_num_eq(nth(2, last_flags), d):
            return b1
        else:
            return [sym("setcc"), b1, nth(2, last_flags), nth(3, last_flags)]
    else:
        return xa_be_x64_peep_base_flags_on_def(last_flags, d)

# Upsert `(r . v)` into `const-m`, removing any prior binding for `r` (and skipping rsp/rbp).
def xa_be_x64_peep_const_set(r, v, const_m):
    if (al_num_eq(r, 4) or al_num_eq(r, 5)):
        return const_m
    else:
        return cons(cons(r, v), (None if (const_m is None) else xa_be_x64_peep_al_del_const(r, const_m, None)))

# Statically evaluate `(5 cc tgt)` against `last-flags` and `const-m`; returns `'taken`, `'not-taken`, or nil.
def xa_be_x64_peep_static_jcc(cc, last_flags, const_m):
    lf = (None if ((last_flags is None) or (const_m is None)) else (nth(1, last_flags) if al_eq(head(last_flags), sym("setcc")) else last_flags))
    if (lf is None):
        return None
    else:
        tag = head(lf)
        if ((al_eq(tag, sym("test-rr")) and al_num_eq(nth(1, lf), nth(2, lf))) or al_eq(tag, sym("logic"))):
            k = xa_be_x64_peep_al_get((tail(lf) if al_eq(tag, sym("logic")) else nth(1, lf)), const_m)
            if (k is None):
                return None
            elif al_equal(k, 0):
                match cc:
                    case "e":
                        return sym("taken")
                    case "ne":
                        return sym("not-taken")
                    case _:
                        return None
            elif (al_eq(k, sym("nz")) or (numberp(k) and (not al_equal(k, 0)))):
                match cc:
                    case "e":
                        return sym("not-taken")
                    case "ne":
                        return sym("taken")
                    case _:
                        return None
            else:
                return None
        elif al_eq(tag, sym("cmp-ri")):
            imm = nth(2, lf)
            k = xa_be_x64_peep_al_get(nth(1, lf), const_m)
            if (al_eq(k, sym("nz")) and al_equal(imm, 0)):
                match cc:
                    case "e":
                        return sym("not-taken")
                    case "ne":
                        return sym("taken")
                    case _:
                        return None
            elif (numberp(k) and al_truthy(xa_be_x64_i32_fits(k)) and al_truthy(xa_be_x64_i32_fits(imm))):
                match cc:
                    case "e":
                        if al_equal(k, imm):
                            return sym("taken")
                        else:
                            return sym("not-taken")
                    case "ne":
                        if al_equal(k, imm):
                            return sym("not-taken")
                        else:
                            return sym("taken")
                    case "l":
                        if (k < imm):
                            return sym("taken")
                        else:
                            return sym("not-taken")
                    case "le":
                        if (k <= imm):
                            return sym("taken")
                        else:
                            return sym("not-taken")
                    case "g":
                        if (k > imm):
                            return sym("taken")
                        else:
                            return sym("not-taken")
                    case "ge":
                        if (k >= imm):
                            return sym("taken")
                        else:
                            return sym("not-taken")
                    case _:
                        return None
            else:
                return None
        else:
            return None

# Refine `const-m` along the taken and fallthrough edges of `(5 cc tgt)` using `last-flags` (`cmp-ri`, `test-rr`,
# `logic`, and `setcc+movzx` boolean flags); returns `(cons taken-const-m fall-const-m)`.
def xa_be_x64_peep_branch_consts(cc, last_flags, const_m):
    if (last_flags is None):
        return cons(const_m, const_m)
    else:
        is_sc = al_eq(head(last_flags), sym("setcc"))
        base_lf = (nth(1, last_flags) if al_truthy(is_sc) else last_flags)
        inv = xa_be_x64_invert_cc(cc)
        tk0 = (
            (
                lambda sr, scc:
                    (xa_be_x64_peep_const_set(sr, 1, const_m) if al_equal(cc, scc) else (xa_be_x64_peep_const_set(sr, 0, const_m) if al_equal(inv, scc) else const_m))
            )(nth(2, last_flags), nth(3, last_flags))
            if al_truthy(is_sc)
            else const_m
        )
        fl0 = (
            (
                lambda sr, scc:
                    (xa_be_x64_peep_const_set(sr, 0, const_m) if al_equal(cc, scc) else (xa_be_x64_peep_const_set(sr, 1, const_m) if al_equal(inv, scc) else const_m))
            )(nth(2, last_flags), nth(3, last_flags))
            if al_truthy(is_sc)
            else const_m
        )
        if (base_lf is None):
            return cons(tk0, fl0)
        else:
            tag = head(base_lf)
            if al_eq(tag, sym("cmp-ri")):
                r = nth(1, base_lf)
                imm = nth(2, base_lf)
                if al_equal(cc, "e"):
                    return cons(
                        xa_be_x64_peep_const_set(r, imm, tk0),
                        (xa_be_x64_peep_const_set(r, sym("nz"), fl0) if al_equal(imm, 0) else fl0)
                    )
                elif al_equal(cc, "ne"):
                    return cons(
                        (xa_be_x64_peep_const_set(r, sym("nz"), tk0) if al_equal(imm, 0) else tk0),
                        xa_be_x64_peep_const_set(r, imm, fl0)
                    )
                else:
                    return cons(tk0, fl0)
            elif ((al_eq(tag, sym("test-rr")) and al_num_eq(nth(1, base_lf), nth(2, base_lf))) or
                al_eq(tag, sym("logic"))):
                r = (tail(base_lf) if al_eq(tag, sym("logic")) else nth(1, base_lf))
                if al_equal(cc, "e"):
                    return cons(xa_be_x64_peep_const_set(r, 0, tk0), xa_be_x64_peep_const_set(r, sym("nz"), fl0))
                elif al_equal(cc, "ne"):
                    return cons(xa_be_x64_peep_const_set(r, sym("nz"), tk0), xa_be_x64_peep_const_set(r, 0, fl0))
                else:
                    return cons(tk0, fl0)
            else:
                return cons(tk0, fl0)

# Drop a dead `cmp`/`test` immediately at the head of reversed `acc` after folding a statically not-taken `jcc`,
# provided RFLAGS is dead in `r1`.
def xa_be_x64_peep_trim_dead_cmp(acc, r1, flag_m):
    if (pairp(acc) and
        al_truthy((
            lambda op0:
                (
                    al_bool(al_num_eq(op0, 10)) or
                    (al_bool(al_num_eq(op0, 13)) or (al_bool(al_num_eq(op0, 22)) or al_bool(al_num_eq(op0, 28))))
                )
        )(head(head(acc)))) and
        al_truthy(xa_be_x64_peep_flags_dead_next_p(r1, flag_m, 12))):
        return tail(acc)
    else:
        return acc

# Skip unreachable straight-line non-label instructions immediately following a statically folded unconditional jump.
def xa_be_x64_peep_skip_dead_to_lbl(xs):
    if (xs is None):
        return None
    elif al_num_eq(head(head(xs)), 0):
        return xs
    else:
        return xa_be_x64_peep_skip_dead_to_lbl(tail(xs))

# Recognize complete arithmetic flag overwrites and AIR ABI calls/returns/indirect tailcalls, which pass no flags.
# Return true if `op` overwrites RFLAGS without reading it (O(1) jump-table dispatch).
def xa_be_x64_peep_flag_sink_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 59) or al_equal(__xar_case_k, 60) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 163):
        return True
    else:
        return None

# Allow straight-line copies and address calculations between a zero and its flag overwrite.
def xa_be_x64_peep_flag_transp_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 20) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 191) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 245) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247) or al_equal(__xar_case_k, 248) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 145) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 150) or al_equal(__xar_case_k, 151) or al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 168) or al_equal(__xar_case_k, 180) or al_equal(__xar_case_k, 181) or al_equal(__xar_case_k, 192) or al_equal(__xar_case_k, 193) or al_equal(__xar_case_k, 194) or al_equal(__xar_case_k, 195) or al_equal(__xar_case_k, 196) or al_equal(__xar_case_k, 197) or al_equal(__xar_case_k, 198) or al_equal(__xar_case_k, 199) or al_equal(__xar_case_k, 200) or al_equal(__xar_case_k, 201) or al_equal(__xar_case_k, 202) or al_equal(__xar_case_k, 203) or al_equal(__xar_case_k, 204) or al_equal(__xar_case_k, 205) or al_equal(__xar_case_k, 206) or al_equal(__xar_case_k, 208) or al_equal(__xar_case_k, 209) or al_equal(__xar_case_k, 210) or al_equal(__xar_case_k, 211) or al_equal(__xar_case_k, 212) or al_equal(__xar_case_k, 213) or al_equal(__xar_case_k, 214) or al_equal(__xar_case_k, 215) or al_equal(__xar_case_k, 216) or al_equal(__xar_case_k, 217) or al_equal(__xar_case_k, 218) or al_equal(__xar_case_k, 219) or al_equal(__xar_case_k, 220) or al_equal(__xar_case_k, 221) or al_equal(__xar_case_k, 222) or al_equal(__xar_case_k, 223) or al_equal(__xar_case_k, 224) or al_equal(__xar_case_k, 225) or al_equal(__xar_case_k, 226):
        return True
    else:
        return None

# Look through a bounded run of transparent instructions or to a separately proven jump target or non-local tailcall.
def xa_be_x64_peep_flags_dead_next_p(rest, flag_m, fuel):
    if ((rest is None) or (fuel <= 0)):
        return None
    else:
        ins = head(rest)
        op = head(ins)
        if al_truthy(xa_be_x64_peep_flag_sink_p(op)):
            return al_bool((not al_truthy(xa_peep_nop_p(ins))))
        elif (al_num_eq(op, 7) or al_num_eq(op, 8)):
            tgt = nth(1, ins)
            return (
                al_bool((not al_truthy(xa_be_x64_peep_local_lbl_p(tgt)))) or
                (al_bool((not (flag_m is None))) and al_bool((tgt in flag_m)))
            )
        elif al_truthy(xa_be_x64_peep_flag_transp_p(op)):
            return xa_be_x64_peep_flags_dead_next_p(tail(rest), flag_m, al_wrap((fuel - 1)))
        else:
            return None

# Check whether target-lbl appears among consecutive leading labels or align16 NOPs of xs.
def xa_be_x64_peep_leading_lbl_p(xs, target_lbl):
    if (xs is None):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if al_num_eq(op, 0):
            if al_equal(nth(1, ins), target_lbl):
                return True
            else:
                return xa_be_x64_peep_leading_lbl_p(tail(xs), target_lbl)
        elif (al_num_eq(op, 51) or al_num_eq(op, 191)):
            return xa_be_x64_peep_leading_lbl_p(tail(xs), target_lbl)
        else:
            return None

# Strictly check whether ins1 unconditionally overwrites GPR d without reading d.
def xa_be_x64_peep_overwrites_gpr_p(ins1, d):
    op1 = head(ins1)
    if al_num_eq(op1, 1):
        return (al_bool(al_num_eq(nth(1, ins1), d)) and al_bool((not al_num_eq(nth(2, ins1), d))))
    elif al_num_eq(op1, 4):
        return al_bool(al_num_eq(nth(1, ins1), d))
    elif al_num_eq(op1, 2):
        return (al_bool(al_num_eq(nth(1, ins1), d)) and al_bool((not al_num_eq(nth(2, ins1), d))))
    elif al_num_eq(op1, 14):
        return (al_bool(al_num_eq(nth(1, ins1), d)) and al_bool((not al_num_eq(nth(2, ins1), d))))
    elif (al_num_eq(op1, 27) or al_num_eq(op1, 163)):
        return (al_bool(al_num_eq(nth(1, ins1), d)) and al_bool(al_num_eq(nth(2, ins1), d)))
    else:
        return None

# Clean up fallthrough jmp/jcc or jcc-over-jmp at the tail of acc immediately before label lbl.
def xa_be_x64_peep_trim_acc_lbl(acc, lbl):
    if (acc is None):
        return acc
    else:
        p0 = head(acc)
        op0 = head(p0)
        if (al_num_eq(op0, 7) and al_equal(nth(1, p0), lbl)):
            return xa_be_x64_peep_trim_acc_lbl(tail(acc), lbl)
        elif (al_num_eq(op0, 5) and al_equal(nth(2, p0), lbl)):
            return xa_be_x64_peep_trim_acc_lbl(tail(acc), lbl)
        elif (al_num_eq(op0, 7) and
            pairp(tail(acc)) and
            al_num_eq(head(head(tail(acc))), 5) and
            al_equal(nth(2, head(tail(acc))), lbl) and
            al_truthy(xa_be_x64_peep_local_lbl_p(nth(1, p0)))):
            return cons([5, xa_be_x64_invert_cc(nth(1, head(tail(acc)))), nth(1, p0)], tail(tail(acc)))
        else:
            return acc

# Return true if `op` defines a single destination GPR in operand slot 1 (O(1) jump-table dispatch).
def xa_be_x64_peep_single_gpr_def_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 245) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 189) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 183) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 207) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 148):
        return True
    else:
        return None

# Return true if an x86-64 IR opcode is a bitwise logic op (`and`/`or`/`xor` reg or imm) that sets ZF/SF on its result.
def xa_be_x64_peep_logic_op_p(op):
    return (
        al_bool(al_num_eq(op, 25)) or
        (
            al_bool(al_num_eq(op, 26)) or
            (
                al_bool(al_num_eq(op, 27)) or
                (al_bool(al_num_eq(op, 31)) or (al_bool(al_num_eq(op, 32)) or al_bool(al_num_eq(op, 33))))
            )
        )
    )

# Return true if an x86-64 IR opcode is an `add`/`sub` reg or imm op that sets flags on its result.
def xa_be_x64_peep_addsub_op_p(op):
    return (
        al_bool(al_num_eq(op, 11)) or
        (al_bool(al_num_eq(op, 12)) or (al_bool(al_num_eq(op, 23)) or al_bool(al_num_eq(op, 24))))
    )

# Fold `(14 r base disp)` + load OR scale-0 `lea-sib` consuming `r` and overwriting `r`.
def xa_be_x64_peep_fold_lea_load(ins, ins1):
    r = nth(1, ins)
    base = nth(2, ins)
    disp = nth(3, ins)
    op1 = head(ins1)
    if ((al_num_eq(op1, 40) or
            al_num_eq(op1, 42) or
            al_num_eq(op1, 44) or
            al_num_eq(op1, 187) or
            al_num_eq(op1, 120) or
            al_num_eq(op1, 246) or
            al_num_eq(op1, 247)) and
        al_num_eq(nth(1, ins1), r) and
        al_num_eq(nth(2, ins1), r) and
        (not al_num_eq(nth(3, ins1), r)) and
        al_truthy(xa_be_x64_sib_regs_ok_p(base, nth(3, ins1)))):
        t4 = tail(tail(tail(tail(ins1))))
        disp2 = (head(t4) if pairp(t4) else 0)
        sum_2 = (disp + disp2)
        if (al_truthy(xa_be_x64_i32_fits(sum_2)) and (not (al_num_eq(base, 5) and (sum_2 < 0)))):
            if al_num_eq(sum_2, 0):
                return [op1, r, base, nth(3, ins1)]
            else:
                return [op1, r, base, nth(3, ins1), sum_2]
        else:
            return None
    elif ((al_num_eq(op1, 2) or
            al_num_eq(op1, 38) or
            al_num_eq(op1, 135) or
            al_num_eq(op1, 143) or
            al_num_eq(op1, 245)) and
        al_num_eq(nth(1, ins1), r) and
        al_num_eq(nth(2, ins1), r)):
        sum_2 = (disp + nth(3, ins1))
        if (al_truthy(xa_be_x64_i32_fits(sum_2)) and (not (al_num_eq(base, 5) and (sum_2 < 0)))):
            return [op1, r, base, sum_2]
        else:
            return None
    elif (al_num_eq(op1, 148) and al_num_eq(nth(1, ins1), r) and al_num_eq(nth(4, ins1), 0)):
        b2 = nth(2, ins1)
        i2 = nth(3, ins1)
        sum_2 = (disp + nth(5, ins1))
        if (not al_truthy(xa_be_x64_i32_fits(sum_2))):
            return None
        elif (al_num_eq(i2, r) and
            (not al_num_eq(b2, r)) and
            (not al_num_eq((base & 7), 4)) and
            (not ((al_num_eq(b2, 5) or al_num_eq(base, 5)) and (sum_2 < 0)))):
            return [148, r, b2, base, 0, sum_2]
        elif (al_num_eq(b2, r) and
            (not al_num_eq(i2, r)) and
            (not al_num_eq((i2 & 7), 4)) and
            (not ((al_num_eq(base, 5) or al_num_eq(i2, 5)) and (sum_2 < 0)))):
            return [148, r, base, i2, 0, sum_2]
        else:
            return None
    else:
        return None

# Retarget an address calculation copied back to its base when the next instruction kills the temporary.
def xa_be_x64_peep_fold_lea_copy(ins, rest):
    mv = head(rest)
    tmp = nth(1, ins)
    base = nth(2, ins)
    if (al_num_eq(head(mv), 1) and
        al_num_eq(nth(1, mv), base) and
        al_num_eq(nth(2, mv), tmp) and
        (not al_num_eq(base, tmp)) and
        (not (al_num_eq(base, 4) or al_num_eq(base, 5) or al_num_eq(tmp, 4) or al_num_eq(tmp, 5))) and
        pairp(tail(rest))):
        kill = head(tail(rest))
        k_op = head(kill)
        if ((al_num_eq(k_op, 1) or al_num_eq(k_op, 4) or al_num_eq(k_op, 14)) and
            al_num_eq(nth(1, kill), tmp) and
            (al_num_eq(k_op, 4) or (not al_num_eq(nth(2, kill), tmp)))):
            return [14, base, base, nth(3, ins)]
        else:
            return None
    else:
        return None

# Intersect two alists keyed by integer, keeping only exact `(k . v)` pairs equal in both (`copy-m`/`slot-m`/`const-m`).
def xa_be_x64_peep_al_isect(a1, a2, acc):
    if ((a1 is None) or (a2 is None)):
        return acc
    else:
        p = head(a1)
        hit = xa_be_x64_peep_al_get(head(p), a2)
        if ((not (hit is None)) and al_equal(hit, tail(p))):
            return xa_be_x64_peep_al_isect(tail(a1), a2, cons(p, acc))
        else:
            return xa_be_x64_peep_al_isect(tail(a1), a2, acc)

# Intersect two `copy-m` alists, keeping only exact `(dst . src)` register equalities present in both.
def xa_be_x64_peep_copy_isect(cm1, cm2, acc):
    return xa_be_x64_peep_al_isect(cm1, cm2, acc)

# Extract the back-edge map from a bare map/nil or the peephole configuration vector.
def xa_be_x64_peep_cfg_bm(cfg):
    if vecp(cfg):
        return cfg[0]
    else:
        return cfg

# Record `(list copy-m slot-m const-m)` along a forward local edge to `tgt` into `edge-cm` (intersecting on join).
def xa_be_x64_peep_record_edge_ex(tgt, copy_m, slot_m, const_m, back_m, edge_cm):
    bm = xa_be_x64_peep_cfg_bm(back_m)
    if ((bm is None) or (not al_truthy(xa_be_x64_peep_local_lbl_p(tgt))) or (tgt in bm)):
        return edge_cm
    else:
        prev = edge_cm.get(tgt)
        if (prev is None):
            return map_put(edge_cm, tgt, [copy_m, slot_m, const_m])
        elif ((head(prev) is None) and (head(tail(prev)) is None) and (nth(2, prev) is None)):
            return edge_cm
        else:
            return map_put(edge_cm, tgt, [
                xa_be_x64_peep_al_isect(head(prev), copy_m, None),
                xa_be_x64_peep_al_isect(head(tail(prev)), slot_m, None),
                xa_be_x64_peep_al_isect(nth(2, prev), const_m, None)
            ])

# Backwards-compatible forward-edge recorder carrying `copy-m` only.
def xa_be_x64_peep_record_edge(tgt, copy_m, back_m, edge_cm):
    return xa_be_x64_peep_record_edge_ex(tgt, copy_m, None, None, back_m, edge_cm)

# Return true if key `r` is bound in constant-reg alist `al`.
def xa_be_x64_peep_al_has_const_p(r, al):
    if (al is None):
        return None
    elif al_num_eq(head(head(al)), r):
        return True
    else:
        return xa_be_x64_peep_al_has_const_p(r, tail(al))

# Tail-recursively filter constant-reg binding `r` from `const-m`.
def xa_be_x64_peep_al_del_const_loop(r, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        return xa_be_x64_peep_al_del_const_loop(r, tail(al), (acc if al_num_eq(head(p), r) else cons(p, acc)))

# Remove any constant-reg binding for `r` from `const-m` (zero-alloc when absent).
def xa_be_x64_peep_al_del_const(r, al, acc):
    if ((acc is None) and (not al_truthy(xa_be_x64_peep_al_has_const_p(r, al)))):
        return al
    else:
        return xa_be_x64_peep_al_del_const_loop(r, al, acc)

# Return true for single-value AIR runtime helpers guaranteed to return with `gs:[224] == 0`.
def xa_be_x64_peep_rt_sv_p(lbl):
    return (
        (
            (
                (
                    (
                        (lambda __xar_k: ((al_equal(lbl, "rt_add2") or al_equal(lbl, "rt_add2_fold")) if al_equal(__xar_k, 97) else ((
                            al_equal(lbl, "rt_b_vec_ref") or
                            (
                                al_equal(lbl, "rt_b_at") or
                                (
                                    al_equal(lbl, "rt_b_cons") or
                                    (
                                        al_equal(lbl, "rt_b_equal") or
                                        (
                                            al_equal(lbl, "rt_b_bytes_skip_ws") or
                                            (
                                                al_equal(lbl, "rt_b_bytes_find_html_special") or
                                                (
                                                    al_equal(lbl, "rt_b_bytes_scan_atom") or
                                                    (
                                                        al_equal(lbl, "rt_b_bytes_find_byte") or
                                                        (
                                                            al_equal(lbl, "rt_b_map_get") or
                                                            (
                                                                al_equal(lbl, "rt_b_map_put") or
                                                                (al_equal(lbl, "rt_b_reverse") or al_equal(lbl, "rt_b_substring"))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        ) if al_equal(__xar_k, 98) else (al_equal(lbl, "rt_cmp") if al_equal(__xar_k, 99) else (al_equal(lbl, "rt_div2") if al_equal(__xar_k, 100) else (al_equal(lbl, "rt_equal_bool") if al_equal(__xar_k, 101) else (al_equal(lbl, "rt_fbip_reverse") if al_equal(__xar_k, 102) else ((al_equal(lbl, "rt_mul2") or (al_equal(lbl, "rt_mod2") or al_equal(lbl, "rt_mul2_fold"))) if al_equal(__xar_k, 109) else (al_equal(lbl, "rt_neg") if al_equal(__xar_k, 110) else ((
                            al_equal(lbl, "rt_sub2") or
                            (
                                al_equal(lbl, "rt_str_append2") or
                                (
                                    al_equal(lbl, "rt_sub2_fold") or
                                    (al_equal(lbl, "rt_str_range_to_sym") or al_equal(lbl, "rt_str_range_to_str"))
                                )
                            )
                        ) if al_equal(__xar_k, 115) else None))))))))))(al_at(lbl, 3))
                        if al_num_eq(al_at(lbl, 2), 95)
                        else None
                    )
                    if al_num_eq(al_at(lbl, 1), 116)
                    else None
                )
                if al_num_eq(al_at(lbl, 0), 114)
                else None
            )
            if (al_len(lbl) >= 6)
            else None
        )
        if stringp(lbl)
        else None
    )

# Fold `(148 r base idx sc disp)` (`lea-sib`) + following load `(2/38/135 r r disp2)` into one direct SIB load.
def xa_be_x64_peep_fold_leasib_load(ins, ins1):
    r = nth(1, ins)
    base = nth(2, ins)
    idx = nth(3, ins)
    sc = nth(4, ins)
    op1 = head(ins1)
    sop = (44 if (al_num_eq(op1, 2) and al_num_eq(sc, 3)) else (187 if (al_num_eq(op1, 2) and al_num_eq(sc, 0)) else (42 if (al_num_eq(op1, 135) and al_num_eq(sc, 2)) else (247 if (al_num_eq(op1, 135) and al_num_eq(sc, 0)) else (246 if (al_num_eq(op1, 245) and al_num_eq(sc, 0)) else (40 if (al_num_eq(op1, 38) and al_num_eq(sc, 0)) else 0))))))
    if ((not al_num_eq(sop, 0)) and
        al_num_eq(nth(1, ins1), r) and
        al_num_eq(nth(2, ins1), r) and
        al_truthy(xa_be_x64_sib_regs_ok_p(base, idx))):
        sum_2 = (nth(5, ins) + nth(3, ins1))
        if (al_truthy(xa_be_x64_i32_fits(sum_2)) and
            (not ((al_num_eq(base, 5) or al_num_eq(idx, 5)) and (sum_2 < 0)))):
            if al_num_eq(sum_2, 0):
                return [sop, r, base, idx]
            else:
                return [sop, r, base, idx, sum_2]
        else:
            return None
    else:
        return None

# Return true when `(1 d s)` immediately precedes `(7 tgt)`, `(8 tgt)`, or `(0 tgt)` (past markers) whose
# precomputed `pred-m` entry relies on that copy edge (including post-`subst-ins` `copy-root` sources), so
# rewriting `(1 d s)` to `(4 d sc)` would break R1 copy tracking.
# local
def xa_be_x64_peep_pred_copy_p(d: int, s: int, xs, copy_m, back_m):
    if ((xs is None) or (not vecp(back_m)) or (al_len(back_m) <= 1)):
        return None
    elif al_truthy((lambda op: (al_bool(al_num_eq(op, 51)) or al_bool(al_num_eq(op, 191))))(head(head(xs)))):
        return xa_be_x64_peep_pred_copy_p(d, s, tail(xs), copy_m, back_m)
    else:
        ins = head(xs)
        op = head(ins)
        pm = back_m[1]
        return (
            (
                (
                    lambda fact:
                        (
                            (
                                (
                                    lambda fd, fs:
                                        (
                                            (
                                                al_bool(al_num_eq(fd, d)) and
                                                (al_bool(al_num_eq(fs, s)) or al_bool(al_num_eq(xa_be_x64_peep_copy_root(fs, copy_m, 4), s)))
                                            ) or
                                            (
                                                al_bool(al_num_eq(op, 0)) and
                                                (
                                                    al_bool(al_num_eq(fs, d)) and
                                                    (al_bool(al_num_eq(fd, s)) or al_bool(al_num_eq(xa_be_x64_peep_copy_root(fd, copy_m, 4), s)))
                                                )
                                            )
                                        )
                                )(head(tail(fact)), tail(tail(fact)))
                                if al_eq(head(fact), sym("copy"))
                                else None
                            )
                            if pairp(fact)
                            else None
                        )
                )(pm.get(head(tail(ins))))
                if (al_num_eq(op, 7) or al_num_eq(op, 8) or al_num_eq(op, 0))
                else None
            )
            if (not (pm is None))
            else None
        )

# Return true when register `d` feeds a nearby fixnum tag guard (`or`/`test`/`and` with 7) before being
# overwritten or crossing control flow, so `(1 d s)` keeps its copy link for R1 verification.
# local
def xa_be_x64_peep_feeds_fx_guard_p(d: int, xs, fuel: int):
    if ((xs is None) or (fuel <= 0)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 25) and (al_num_eq(nth(1, ins), d) or al_num_eq(nth(2, ins), d))):
            return True
        elif ((al_num_eq(op, 13) or al_num_eq(op, 31)) and
            al_num_eq(nth(1, ins), d) and
            al_equal(nth(2, ins), 7)):
            return True
        elif (al_num_eq(op, 0) or
            al_num_eq(op, 5) or
            al_num_eq(op, 6) or
            al_num_eq(op, 7) or
            al_num_eq(op, 8) or
            al_num_eq(op, 9) or
            al_num_eq(op, 21) or
            al_num_eq(op, 75) or
            al_num_eq(op, 186)):
            return None
        elif al_truthy(xa_be_x64_peep_overwrites_gpr_p(ins, d)):
            return None
        else:
            return xa_be_x64_peep_feeds_fx_guard_p(d, tail(xs), al_wrap((fuel - 1)))

# Forward streaming x86-64 peephole with constant-reg propagation (`const-m`), copy propagation (including
# exact intersection across forward-only local CFG edges via `back-m`/`edge-cm`), redundant cmp/test/mov/reload/store
# elimination, 3-op mov+add/lea+add -> lea/lea-sib, lea-sib+load -> SIB load, lea-rip+mov-rm -> mov-rrip, and branch cleanup.
def xa_be_x64_peep_run_ex(xs, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins0 = head(xs)
        ins = xa_be_x64_peep_subst_ins(ins0, copy_m)
        r1 = tail(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            return xa_be_x64_peep_arm_0(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        elif al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 191):
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
        elif al_equal(__xar_case_k, 1):
            return xa_be_x64_peep_arm_1(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        elif al_equal(__xar_case_k, 2):
            return xa_be_x64_peep_arm_2(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        else:
            return xa_be_x64_peep_run_ex_tail(ins, op, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)

# Dispatch remaining (less-common) opcode arms of `xa-be-x64-peep-run-ex` to keep the main dispatcher under 150 LOC.
def xa_be_x64_peep_run_ex_tail(ins, op, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc):
    __xar_case_k = op
    if al_equal(__xar_case_k, 3):
        base = head(tail(ins))
        off = nth(2, ins)
        r = nth(3, ins)
        if (not al_num_eq(base, 5)):
            rc = (None if (const_m is None) else xa_be_x64_peep_al_get(r, const_m))
            km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(-1, const_m, None))
            if (numberp(rc) and al_truthy(xa_be_x64_i32_fits(rc))):
                return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons([142, base, off, rc], acc))
            else:
                return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(ins, acc))
        elif ((off < 0) and (off >= safe_slot_min)):
            cached = (None if (slot_m is None) else xa_be_x64_peep_al_get(off, slot_m))
            if ((not (cached is None)) and al_num_eq(cached, r)):
                return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            else:
                sm0 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_overlap(off, 8, slot_m, None))
                sm1 = (sm0 if al_num_eq(r, 5) else cons(cons(off, r), sm0))
                return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, sm1, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
        else:
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 4):
        r = head(tail(ins))
        imm = nth(2, ins)
        cur_k = (None if (const_m is None) else xa_be_x64_peep_al_get(r, const_m))
        if ((not (cur_k is None)) and al_equal(cur_k, imm)):
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        else:
            cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(r, copy_m, None))
            am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(r, and_m, None))
            sm1 = xa_be_x64_peep_al_xfer_slot_reg(r, copy_m, slot_m)
            km0 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(r, const_m, None))
            km1 = (km0 if (al_num_eq(r, 4) or al_num_eq(r, 5)) else cons(cons(r, imm), km0))
            if (al_equal(imm, 0) and al_truthy(xa_be_x64_peep_flags_dead_next_p(r1, tail(ref_m), 8))):
                return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, cons(sym("logic"), r), back_m, edge_cm, cons([163, r, r], acc))
            else:
                return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, xa_be_x64_peep_flags_on_def(last_flags, r), back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 5):
        return xa_be_x64_peep_arm_5(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif al_equal(__xar_case_k, 6):
        ecm1 = xa_be_x64_peep_record_edge_ex(nth(2, ins), copy_m, slot_m, const_m, back_m, edge_cm)
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, ecm1, cons(ins, acc))
    elif al_equal(__xar_case_k, 7):
        if al_truthy(xa_be_x64_peep_leading_lbl_p(r1, head(tail(ins)))):
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        elif (pairp(acc) and
            al_num_eq(head(head(acc)), 5) and
            al_truthy(xa_be_x64_peep_local_lbl_p(head(tail(ins)))) and
            al_truthy(xa_be_x64_peep_leading_lbl_p(r1, nth(2, head(acc))))):
            inv = [5, xa_be_x64_invert_cc(nth(1, head(acc))), head(tail(ins))]
            ecm1 = xa_be_x64_peep_record_edge_ex(head(tail(ins)), copy_m, slot_m, const_m, back_m, edge_cm)
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None, back_m, ecm1, cons(inv, tail(acc)))
        else:
            ecm1 = xa_be_x64_peep_record_edge_ex(head(tail(ins)), copy_m, slot_m, const_m, back_m, edge_cm)
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None, back_m, ecm1, cons(ins, acc))
    elif al_equal(__xar_case_k, 8):
        ecm1 = xa_be_x64_peep_record_edge_ex(head(tail(ins)), copy_m, slot_m, const_m, back_m, edge_cm)
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None, back_m, ecm1, cons(ins, acc))
    elif al_equal(__xar_case_k, 10):
        r = head(tail(ins))
        imm = nth(2, ins)
        if ((not (last_flags is None)) and
            al_eq(head(last_flags), sym("cmp-ri")) and
            al_num_eq(nth(1, last_flags), r) and
            al_equal(nth(2, last_flags), imm)):
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        else:
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, [sym("cmp-ri"), r, imm], back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 13):
        r = head(tail(ins))
        imm = nth(2, ins)
        if ((not (last_flags is None)) and
            al_eq(head(last_flags), sym("test-ri")) and
            al_num_eq(nth(1, last_flags), r) and
            al_equal(nth(2, last_flags), imm)):
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        else:
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, [sym("test-ri"), r, imm], back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 22):
        a = head(tail(ins))
        b = nth(2, ins)
        bc = (None if (const_m is None) else xa_be_x64_peep_al_get(b, const_m))
        if (numberp(bc) and al_truthy(xa_be_x64_i32_fits(bc))):
            return xa_be_x64_peep_run_ex(cons([10, a, bc], r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        elif ((not (last_flags is None)) and
            al_eq(head(last_flags), sym("cmp-rr")) and
            al_num_eq(nth(1, last_flags), a) and
            al_num_eq(nth(2, last_flags), b)):
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        else:
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, [sym("cmp-rr"), a, b], back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 28):
        a = head(tail(ins))
        b = nth(2, ins)
        if ((not (last_flags is None)) and
            al_num_eq(a, b) and
            al_eq(head(last_flags), sym("logic")) and
            al_num_eq(tail(last_flags), a)):
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        elif ((not (last_flags is None)) and
            al_eq(head(last_flags), sym("test-rr")) and
            ((al_num_eq(nth(1, last_flags), a) and al_num_eq(nth(2, last_flags), b)) or
                (al_num_eq(nth(1, last_flags), b) and al_num_eq(nth(2, last_flags), a)))):
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        else:
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, [sym("test-rr"), a, b], back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 15):
        r = head(tail(ins))
        lbl = nth(2, ins)
        fold = (
            pairp(r1) and
            (
                al_bool(al_num_eq(head(head(r1)), 2)) and
                (
                    al_bool(al_num_eq(nth(1, head(r1)), r)) and
                    (al_bool(al_num_eq(nth(2, head(r1)), r)) and al_bool(al_num_eq(nth(3, head(r1)), 0)))
                )
            )
        )
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(r, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(r, and_m, None))
        sm1 = xa_be_x64_peep_al_xfer_slot_reg(r, copy_m, slot_m)
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(r, const_m, None))
        lf1 = xa_be_x64_peep_flags_on_def(last_flags, r)
        return xa_be_x64_peep_run_ex((tail(r1) if al_truthy(fold) else r1), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(([16, r, lbl] if al_truthy(fold) else ins), acc))
    elif al_equal(__xar_case_k, 14):
        return xa_be_x64_peep_arm_14(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif al_equal(__xar_case_k, 148):
        fls = (xa_be_x64_peep_fold_leasib_load(ins, head(r1)) if pairp(r1) else None)
        d = (head(tail(ins)) if (fls is None) else nth(1, fls))
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
        sm1 = (
            None
            if ((fls is None) and (al_num_eq(nth(2, ins), 5) or al_num_eq(nth(3, ins), 5)))
            else xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m)
        )
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
        lf1 = xa_be_x64_peep_flags_on_def(last_flags, d)
        return xa_be_x64_peep_run_ex((r1 if (fls is None) else tail(r1)), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons((ins if (fls is None) else fls), acc))
    elif al_equal(__xar_case_k, 145):
        return xa_be_x64_peep_arm_145(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    else:
        return xa_be_x64_peep_run_ex_tail_b(ins, op, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)

# Sign-extend an integer immediate `v` to sub-64-bit AIR width `wty` ("i8"/"i16"/"i32"), matching `movsx`
# (normalizes negative `mod` remainders so negative fixnums and BigInts match 2's-complement bit truncation).
def xa_be_x64_fold_trunc_imm(v, wty):
    if al_equal(wty, "i8"):
        b = (v % 256)
        u = ((b + 256) if (b < 0) else b)
        if (u >= 128):
            return (u - 256)
        else:
            return u
    elif al_equal(wty, "i16"):
        b = (v % 65536)
        u = ((b + 65536) if (b < 0) else b)
        if (u >= 32768):
            return (u - 65536)
        else:
            return u
    elif al_equal(wty, "i32"):
        b = (v % 4294967296)
        u = ((b + 4294967296) if (b < 0) else b)
        if (u >= 2147483648):
            return (u - 4294967296)
        else:
            return u
    else:
        return v

# True when `op` is a narrow memory store whose width (8/16/32) is at most `w`, so it only reads the low bits.
# local
def xa_be_x64_peep_narrow_store_p(op, w):
    return (
        (al_bool(al_num_eq(op, 39)) and al_bool((w >= 8))) or
        (
            (al_bool(al_num_eq(op, 144)) and al_bool((w >= 16))) or
            (al_bool(al_num_eq(op, 136)) and al_bool((w >= 32)))
        )
    )

# True when GPR `d` is neither a multi-value return register (rax/rcx/rdx/r8) nor callee-saved/frame/stack reg.
# local
def xa_be_x64_peep_dead_at_ret_p(d):
    return (
        al_bool((not al_num_eq(d, 0))) and
        (
            al_bool((not al_num_eq(d, 1))) and
            (
                al_bool((not al_num_eq(d, 2))) and
                (
                    al_bool((not al_num_eq(d, 8))) and
                    (
                        al_bool((not al_num_eq(d, 3))) and
                        (
                            al_bool((not al_num_eq(d, 4))) and
                            (
                                al_bool((not al_num_eq(d, 5))) and
                                (
                                    al_bool((not al_num_eq(d, 12))) and
                                    (
                                        al_bool((not al_num_eq(d, 13))) and
                                        (al_bool((not al_num_eq(d, 14))) and al_bool((not al_num_eq(d, 15))))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# True when GPR `d` is immediately dead (overwritten without being read, or function returns with d dead) in `xs`.
# local
def xa_be_x64_peep_dead_after_p(d, xs, fuel: int):
    if ((xs is None) or (fuel <= 0)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if al_num_eq(op, 21):
            return xa_be_x64_peep_dead_at_ret_p(d)
        elif al_num_eq(op, 4):
            if al_num_eq(head(tail(ins)), d):
                return True
            else:
                return xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
        elif ((al_num_eq(op, 27) or al_num_eq(op, 163)) and al_num_eq(head(tail(ins)), nth(2, ins))):
            if al_num_eq(head(tail(ins)), d):
                return True
            else:
                return xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
        elif (al_num_eq(op, 1) or
            al_num_eq(op, 2) or
            al_num_eq(op, 14) or
            al_num_eq(op, 38) or
            al_num_eq(op, 135) or
            al_num_eq(op, 143) or
            al_num_eq(op, 245)):
            if (al_num_eq(head(tail(ins)), d) and (not al_num_eq(nth(2, ins), d))):
                return True
            elif al_num_eq(nth(2, ins), d):
                return None
            else:
                return xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
        elif (al_num_eq(op, 40) or
            al_num_eq(op, 42) or
            al_num_eq(op, 44) or
            al_num_eq(op, 148) or
            al_num_eq(op, 187) or
            al_num_eq(op, 246) or
            al_num_eq(op, 247)):
            if (al_num_eq(head(tail(ins)), d) and
                (not al_num_eq(nth(2, ins), d)) and
                (not al_num_eq(nth(3, ins), d))):
                return True
            elif (al_num_eq(nth(2, ins), d) or al_num_eq(nth(3, ins), d)):
                return None
            else:
                return xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
        elif (al_num_eq(op, 10) or
            al_num_eq(op, 11) or
            al_num_eq(op, 12) or
            al_num_eq(op, 13) or
            al_num_eq(op, 31) or
            al_num_eq(op, 32) or
            al_num_eq(op, 33) or
            al_num_eq(op, 34) or
            al_num_eq(op, 35) or
            al_num_eq(op, 36)):
            if (al_num_eq(head(tail(ins)), d) or (not numberp(nth(2, ins)))):
                return None
            else:
                return xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
        elif (al_num_eq(op, 39) or al_num_eq(op, 136) or al_num_eq(op, 144) or al_num_eq(op, 3)):
            if (al_num_eq(head(tail(ins)), d) or al_num_eq(nth(3, ins), d)):
                return None
            else:
                return xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
        elif al_num_eq(op, 150):
            return xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
        elif al_num_eq(op, 142):
            if al_num_eq(head(tail(ins)), d):
                return None
            else:
                return xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
        else:
            return None

# Try to eliminate `(189 d s)` + `(1 r d)` (e.g. `tzcnt rsi, rcx; mov rcx, rsi`) by targeting `r` directly and
# substituting straight-line uses of `d` -> `r` until `d` dies (ret/overwrite) before `r` is modified.
# Returns the rewritten tail `(cons (list 189 r s) rest')` or nil.
# local
def xa_be_x64_peep_tzcnt_coal(d, s, r, rest, fuel: int, acc):
    if ((rest is None) or (fuel <= 0)):
        return None
    else:
        ins = head(rest)
        op = head(ins)
        if (al_num_eq(op, 21) and al_truthy(xa_be_x64_peep_dead_at_ret_p(d))):
            return xa_rev_prepend(cons(ins, acc), tail(rest))
        elif (al_num_eq(op, 0) or
            al_num_eq(op, 5) or
            al_num_eq(op, 6) or
            al_num_eq(op, 7) or
            al_num_eq(op, 8) or
            al_num_eq(op, 9) or
            al_num_eq(op, 59) or
            al_num_eq(op, 60)):
            return None
        elif (al_num_eq(op, 4) and (not al_num_eq(head(tail(ins)), r))):
            if al_num_eq(head(tail(ins)), d):
                return xa_rev_prepend(acc, rest)
            else:
                return xa_be_x64_peep_tzcnt_coal(d, s, r, tail(rest), al_wrap((fuel - 1)), cons(ins, acc))
        elif ((al_num_eq(op, 57) or al_num_eq(op, 58) or al_num_eq(op, 67)) and
            (not al_num_eq(d, 1)) and
            (not al_num_eq(r, 1)) and
            (not al_num_eq(head(tail(ins)), r)) and
            (not al_num_eq(head(tail(ins)), d))):
            return xa_be_x64_peep_tzcnt_coal(d, s, r, tail(rest), al_wrap((fuel - 1)), cons(ins, acc))
        elif ((al_num_eq(op, 34) or
                al_num_eq(op, 35) or
                al_num_eq(op, 36) or
                al_num_eq(op, 11) or
                al_num_eq(op, 12)) and
            (not al_num_eq(head(tail(ins)), r)) and
            (not al_num_eq(head(tail(ins)), d))):
            return xa_be_x64_peep_tzcnt_coal(d, s, r, tail(rest), al_wrap((fuel - 1)), cons(ins, acc))
        elif (al_num_eq(op, 1) and
            (not al_num_eq(head(tail(ins)), r)) and
            (not al_num_eq(head(tail(ins)), d))):
            s2 = (r if al_num_eq(nth(2, ins), d) else nth(2, ins))
            return xa_be_x64_peep_tzcnt_coal(d, s, r, tail(rest), al_wrap((fuel - 1)), cons([1, head(tail(ins)), s2], acc))
        elif ((al_num_eq(op, 23) or
                al_num_eq(op, 24) or
                al_num_eq(op, 25) or
                al_num_eq(op, 26) or
                al_num_eq(op, 27)) and
            (not al_num_eq(head(tail(ins)), r)) and
            (not al_num_eq(head(tail(ins)), d))):
            s2 = (r if al_num_eq(nth(2, ins), d) else nth(2, ins))
            return xa_be_x64_peep_tzcnt_coal(d, s, r, tail(rest), al_wrap((fuel - 1)), cons([op, head(tail(ins)), s2], acc))
        elif ((al_num_eq(op, 188) or al_num_eq(op, 45)) and
            (not al_num_eq(nth(1, ins), d)) and
            (not al_num_eq(nth(2, ins), d))):
            sv = (r if al_num_eq(nth(3, ins), d) else nth(3, ins))
            nins = (
                [op, nth(1, ins), nth(2, ins), sv, nth(4, ins)]
                if pairp(tail(tail(tail(tail(ins)))))
                else [op, nth(1, ins), nth(2, ins), sv]
            )
            return xa_be_x64_peep_tzcnt_coal(d, s, r, tail(rest), al_wrap((fuel - 1)), cons(nins, acc))
        elif (al_num_eq(op, 148) and
            (not al_num_eq(head(tail(ins)), r)) and
            (not al_num_eq(head(tail(ins)), d))):
            b = (r if al_num_eq(nth(2, ins), d) else nth(2, ins))
            ix = (r if al_num_eq(nth(3, ins), d) else nth(3, ins))
            if al_num_eq(ix, 4):
                return None
            else:
                return xa_be_x64_peep_tzcnt_coal(d, s, r, tail(rest), al_wrap((fuel - 1)), cons([148, head(tail(ins)), b, ix, nth(4, ins), nth(5, ins)], acc))
        else:
            return None

# `(145 w d s)` arm: drop redundant movsx before narrow stores (or 8-bit `and 255`) by forwarding `s` directly.
def xa_be_x64_peep_arm_145(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc):
    w = head(tail(ins))
    d = nth(2, ins)
    s = nth(3, ins)
    sk = xa_be_x64_peep_145_skip(w, d, s, r1, acc, ref_m)
    if (not (sk is None)):
        return xa_be_x64_peep_run_ex((tail(r1) if al_eq(sk, sym("drop2")) else r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif (pairp(r1) and
        (not al_num_eq(s, 4)) and
        (not al_num_eq(s, 5)) and
        al_truthy(xa_be_x64_peep_narrow_store_p(head(head(r1)), w)) and
        al_num_eq(nth(3, head(r1)), d) and
        (not al_num_eq(nth(1, head(r1)), d))):
        st_ins = head(r1)
        nst = [head(st_ins), nth(1, st_ins), nth(2, st_ins), s]
        if al_truthy(xa_be_x64_peep_dead_after_p(d, tail(r1), 4)):
            return xa_be_x64_peep_run_ex(cons(nst, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        else:
            cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
            am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
            sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m)
            km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
            lf1 = xa_be_x64_peep_flags_on_def(last_flags, d)
            return xa_be_x64_peep_run_ex(cons(nst, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))
    else:
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
        sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m)
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
        lf1 = xa_be_x64_peep_flags_on_def(last_flags, d)
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))

# `(189 d s)` arm: coalesce `(189 d s)` + `(1 r d)` into `(189 r s)` when `d` dies before `r` changes.
def xa_be_x64_peep_arm_189(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc):
    d = head(tail(ins))
    s = nth(2, ins)
    coal = (
        xa_be_x64_peep_tzcnt_coal(d, s, head(tail(head(r1))), tail(r1), 12, None)
        if (pairp(r1) and
            al_num_eq(head(head(r1)), 1) and
            al_num_eq(nth(2, head(r1)), d) and
            al_truthy((
                lambda r:
                    (
                        al_bool((not al_num_eq(r, d))) and
                        (al_bool((not al_num_eq(r, 4))) and al_bool((not al_num_eq(r, 5))))
                    )
            )(head(tail(head(r1))))))
        else None
    )
    if (not (coal is None)):
        r = head(tail(head(r1)))
        acc0 = (
            tail(acc)
            if (pairp(acc) and
                al_num_eq(head(head(acc)), 163) and
                al_num_eq(head(tail(head(acc))), d) and
                al_num_eq(nth(2, head(acc)), d))
            else acc
        )
        acc1 = (acc0 if al_num_eq(r, s) else cons([163, r, r], acc0))
        cm1 = (
            None
            if (copy_m is None)
            else xa_be_x64_peep_al_del_copy(r, xa_be_x64_peep_al_del_copy(d, copy_m, None), None)
        )
        am1 = (
            None
            if (and_m is None)
            else xa_be_x64_peep_al_del_and(r, xa_be_x64_peep_al_del_and(d, and_m, None), None)
        )
        sm1 = (
            None
            if (slot_m is None)
            else xa_be_x64_peep_al_del_slot_reg(r, xa_be_x64_peep_al_del_slot_reg(d, slot_m, None), None)
        )
        km1 = (
            None
            if (const_m is None)
            else xa_be_x64_peep_al_del_const(r, xa_be_x64_peep_al_del_const(d, const_m, None), None)
        )
        return xa_be_x64_peep_run_ex(coal, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, None, back_m, edge_cm, cons([189, r, s], acc1))
    else:
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
        sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, None, back_m, edge_cm, cons(ins, acc))

# Fold `(34 d k)` (`shl d, k`, k in 1..3) + optional `(11 d imm)` / `(14 t d imm)` + optional independent
# stack reload `(2 tmp 5 off)` + `(148 dst b idx 0 disp2)` into one scaled `lea-sib` `(148 dst b d k disp)`
# when `d` (and `t`) and flags are dead after the `lea-sib`. Returns `(cons emitted-list rest)` or nil.
# local
def xa_be_x64_peep_fold_shl_leasib(ins, r1, ref_m):
    d = head(tail(ins))
    k = nth(2, ins)
    if ((r1 is None) or (not numberp(k)) or (k < 1) or (k > 3) or al_num_eq(d, 4) or al_num_eq(d, 5)):
        return None
    else:
        ins1 = head(r1)
        op1 = head(ins1)
        if (al_num_eq(op1, 148) and al_num_eq(nth(4, ins1), 0)):
            dst = nth(1, ins1)
            b = nth(2, ins1)
            i = nth(3, ins1)
            disp = nth(5, ins1)
            other = (b if (al_num_eq(i, d) and (not al_num_eq(b, d))) else (i if (al_num_eq(b, d) and (not al_num_eq(i, d))) else -1))
            r2 = tail(r1)
            if ((other >= 0) and
                (not (al_num_eq(other, 5) and (disp < 0))) and
                (al_num_eq(dst, d) or al_truthy(xa_be_x64_peep_dead_after_p(d, r2, 8))) and
                al_truthy(xa_be_x64_peep_flags_dead_next_p(r2, tail(ref_m), 16))):
                return cons([[148, dst, other, d, k, disp]], r2)
            else:
                return None
        elif (pairp(tail(r1)) and
            ((al_num_eq(op1, 11) and al_num_eq(head(tail(ins1)), d)) or
                (al_num_eq(op1, 14) and
                    al_num_eq(nth(2, ins1), d) and
                    (not al_num_eq(head(tail(ins1)), 4)) and
                    (not al_num_eq(head(tail(ins1)), 5))))):
            treg = head(tail(ins1))
            imm = (nth(2, ins1) if al_num_eq(op1, 11) else nth(3, ins1))
            m1 = head(tail(r1))
            skip_ld = (
                al_bool(al_num_eq(head(m1), 2)) and
                (
                    al_bool(al_num_eq(nth(2, m1), 5)) and
                    (
                        al_bool((not al_num_eq(head(tail(m1)), d))) and
                        (
                            al_bool((not al_num_eq(head(tail(m1)), treg))) and
                            (pairp(tail(tail(r1))) and al_bool(al_num_eq(head(head(tail(tail(r1)))), 148)))
                        )
                    )
                )
            )
            ins2 = (head(tail(tail(r1))) if al_truthy(skip_ld) else m1)
            r3 = (tail(tail(tail(r1))) if al_truthy(skip_ld) else tail(tail(r1)))
            if (not (al_num_eq(head(ins2), 148) and al_num_eq(nth(4, ins2), 0))):
                return None
            else:
                dst = nth(1, ins2)
                b = nth(2, ins2)
                i = nth(3, ins2)
                sum_2 = (imm + nth(5, ins2))
                other = (b if (al_num_eq(i, treg) and (not al_num_eq(b, treg)) and (not al_num_eq(b, d))) else (i if (al_num_eq(b, treg) and (not al_num_eq(i, treg)) and (not al_num_eq(i, d))) else -1))
                if ((other >= 0) and
                    al_truthy(xa_be_x64_i32_fits(sum_2)) and
                    (not (al_num_eq(other, 5) and (sum_2 < 0))) and
                    ((not al_truthy(skip_ld)) or
                        ((not al_num_eq(head(tail(m1)), other)) and (not al_num_eq(head(tail(m1)), dst)))) and
                    (al_num_eq(dst, d) or al_truthy(xa_be_x64_peep_dead_after_p(d, r3, 8))) and
                    (al_num_eq(treg, d) or
                        al_num_eq(dst, treg) or
                        al_truthy(xa_be_x64_peep_dead_after_p(treg, r3, 8))) and
                    al_truthy(xa_be_x64_peep_flags_dead_next_p(r3, tail(ref_m), 16))):
                    return cons(
                        (
                            [m1, [148, dst, other, d, k, sum_2]]
                            if al_truthy(skip_ld)
                            else [[148, dst, other, d, k, sum_2]]
                        ),
                        r3
                    )
                else:
                    return None
        else:
            return None

# True when `(31 d 65535)` immediately after `(143 d base disp)` is dead because `d` only feeds a 16-bit/8-bit
# store `(144/39 sb sd d)` (with `sb != d`) across up to 2 pure address instructions, then `d` and flags are dead.
# local
def xa_be_x64_peep_u16_store_dead_mask_p(d, xs, ref_m, fuel: int):
    if ((xs is None) or (fuel <= 0)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if ((al_num_eq(op, 144) or al_num_eq(op, 39)) and
            al_num_eq(nth(3, ins), d) and
            (not al_num_eq(nth(1, ins), d))):
            return (
                xa_be_x64_peep_flags_dead_next_p(tail(xs), tail(ref_m), 32)
                if al_truthy(xa_be_x64_peep_dead_after_p(d, tail(xs), 10))
                else None
            )
        elif ((al_num_eq(op, 14) or al_num_eq(op, 148)) and
            (not al_num_eq(nth(1, ins), d)) and
            (not al_num_eq(nth(2, ins), d)) and
            (al_num_eq(op, 14) or (not al_num_eq(nth(3, ins), d)))):
            return xa_be_x64_peep_u16_store_dead_mask_p(d, tail(xs), ref_m, al_wrap((fuel - 1)))
        else:
            return None

# `(143 d base disp)` arm: drop dead `(31 d 65535)` mask when `d` only feeds a 16-bit/8-bit store.
# local
def xa_be_x64_peep_arm_143(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc):
    d = head(tail(ins))
    drop_mask = (
        (
            (
                (
                    (
                        (
                            xa_be_x64_peep_u16_store_dead_mask_p(d, tail(r1), ref_m, 3)
                            if al_equal(nth(2, head(r1)), 65535)
                            else None
                        )
                        if al_num_eq(head(tail(head(r1))), d)
                        else None
                    )
                    if al_num_eq(head(head(r1)), 31)
                    else None
                )
                if pairp(r1)
                else None
            )
            if (not al_num_eq(d, 5))
            else None
        )
        if (not al_num_eq(d, 4))
        else None
    )
    cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
    am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
    sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
    km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
    lf1 = xa_be_x64_peep_flags_on_def(last_flags, d)
    return xa_be_x64_peep_run_ex((tail(r1) if al_truthy(drop_mask) else r1), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))

# `(34 d k)` arm: fold shift + optional add/lea + optional stack reload + scale-0 `lea-sib` into one scaled `lea-sib`.
# local
def xa_be_x64_peep_arm_34(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc):
    fl = xa_be_x64_peep_fold_shl_leasib(ins, r1, ref_m)
    if (not (fl is None)):
        return xa_be_x64_peep_run_ex(xa_append_fast(head(fl), tail(fl)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    else:
        d = head(tail(ins))
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
        sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, None, back_m, edge_cm, cons(ins, acc))

# Continuation of `xa-be-x64-peep-run-ex-tail`: remaining opcode arms.
def xa_be_x64_peep_run_ex_tail_b(ins, op, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc):
    __xar_case_k = op
    if al_equal(__xar_case_k, 76):
        d = nth(2, ins)
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
        sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
        lf1 = xa_be_x64_peep_flags_on_def(last_flags, d)
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 140):
        d = nth(2, ins)
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
        sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
        lf0 = xa_be_x64_peep_flags_on_def(last_flags, d)
        if (pairp(r1) and
            al_num_eq(head(head(r1)), 141) and
            al_num_eq(nth(1, head(r1)), d) and
            (not al_num_eq(d, 4)) and
            (not al_num_eq(d, 5))):
            return xa_be_x64_peep_run_ex(tail(r1), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, [sym("setcc"), lf0, d, head(tail(ins))], back_m, edge_cm, cons(head(r1), cons(ins, acc)))
        else:
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf0, back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 150):
        off = head(tail(ins))
        imm = nth(2, ins)
        if (al_num_eq(off, 224) and al_equal(imm, 0)):
            if (not (xa_be_x64_peep_al_get(-1, const_m) is None)):
                return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            else:
                return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(cons(-1, True), const_m), last_flags, back_m, edge_cm, cons(ins, acc))
        elif ((off >= 217) and (off <= 231)):
            km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(-1, const_m, None))
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(ins, acc))
        else:
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 71):
        off = head(tail(ins))
        r = nth(2, ins)
        if (al_num_eq(off, 224) and
            (not (const_m is None)) and
            al_equal(xa_be_x64_peep_al_get(r, const_m), 0)):
            km1 = (
                const_m
                if (not (xa_be_x64_peep_al_get(-1, const_m) is None))
                else cons(cons(-1, True), const_m)
            )
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(ins, acc))
        elif ((off >= 217) and (off <= 231)):
            km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(-1, const_m, None))
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(ins, acc))
        else:
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 17):
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(11, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(11, and_m, None))
        sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(11, slot_m, None))
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(11, const_m, None))
        lf1 = xa_be_x64_peep_flags_on_def(last_flags, 11)
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 168) or al_equal(__xar_case_k, 196) or al_equal(__xar_case_k, 197) or al_equal(__xar_case_k, 210):
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 211) or al_equal(__xar_case_k, 248):
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(-1, const_m, None))
        if (al_num_eq(head(tail(ins)), 5) or al_num_eq(nth(2, ins), 5)):
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, km1, last_flags, back_m, edge_cm, cons(ins, acc))
        else:
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 142):
        base = head(tail(ins))
        off = nth(2, ins)
        if (not al_num_eq(base, 5)):
            km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(-1, const_m, None))
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(ins, acc))
        elif ((off < 0) and (off >= safe_slot_min)):
            sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_overlap(off, 8, slot_m, None))
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, sm1, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
        else:
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 115):
        if (not al_num_eq(head(tail(ins)), 5)):
            km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(-1, const_m, None))
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(ins, acc))
        else:
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
        d = head(tail(ins))
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
        sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
        zself = (al_bool(al_num_eq(op, 27)) and al_bool(al_num_eq(d, nth(2, ins))))
        km0 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
        km1 = (
            cons(cons(d, 0), km0)
            if (al_truthy(zself) and (not al_num_eq(d, 4)) and (not al_num_eq(d, 5)))
            else km0
        )
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, (None if al_truthy(xa_peep_nop_p(ins)) else cons(sym("logic"), d)), back_m, edge_cm, cons(([163, d, d] if al_truthy(zself) else ins), acc))
    elif al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12):
        return xa_be_x64_peep_arm_11_12(ins, op, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif al_equal(__xar_case_k, 143):
        return xa_be_x64_peep_arm_143(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 245) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 141):
        d = head(tail(ins))
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
        sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
        lf1 = xa_be_x64_peep_flags_on_def(last_flags, d)
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 77):
        d = head(tail(ins))
        s = nth(2, ins)
        imm = nth(3, ins)
        sc = (
            xa_be_x64_mul_lea_sc(imm)
            if ((not al_num_eq(d, 4)) and
                (not al_num_eq(d, 5)) and
                (not al_num_eq(s, 4)) and
                (not al_num_eq(s, 5)) and
                (not al_num_eq((s & 7), 4)) and
                al_truthy(xa_be_x64_peep_flags_dead_next_p(r1, tail(ref_m), 8)))
            else 0
        )
        if (sc > 0):
            return xa_be_x64_peep_run_ex(cons([148, d, s, s, sc, 0], r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        else:
            cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
            am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
            sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m)
            km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, None, back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 189):
        return xa_be_x64_peep_arm_189(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif al_equal(__xar_case_k, 34):
        return xa_be_x64_peep_arm_34(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 183) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 207) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 163):
        d = head(tail(ins))
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
        sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m)
        km0 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
        km1 = (
            cons(cons(d, 0), km0)
            if (al_num_eq(op, 163) and
                al_num_eq(d, nth(2, ins)) and
                (not al_num_eq(d, 4)) and
                (not al_num_eq(d, 5)))
            else km0
        )
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, None, back_m, edge_cm, cons(ins, acc))
    elif al_equal(__xar_case_k, 9):
        tgt = head(tail(ins))
        sv_hit = al_or(
            xa_be_x64_peep_rt_sv_p(tgt),
            lambda: (
                (
                    (lambda svm: (al_bool((not (svm is None))) and al_bool((tgt in svm))))(back_m[3])
                    if (al_len(back_m) > 3)
                    else None
                )
                if vecp(back_m)
                else None
            )
        )
        km1 = ([cons(-1, True)] if al_truthy(sv_hit) else None)
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, km1, None, back_m, edge_cm, cons(ins, acc))
    else:
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None, back_m, edge_cm, cons(ins, acc))

# `(0 lbl)` arm: drop unreferenced local labels and refresh alias/const/slot state at join points from edge records.
def xa_be_x64_peep_arm_0(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc):
    lbl = head(tail(ins))
    fall_p = (
        (
            lambda pop:
                al_bool((not (al_num_eq(pop, 7) or al_num_eq(pop, 8) or al_num_eq(pop, 21) or al_num_eq(pop, 60))))
        )(head(head(acc)))
        if pairp(acc)
        else None
    )
    acc1 = xa_be_x64_peep_trim_acc_lbl(acc, lbl)
    bm = xa_be_x64_peep_cfg_bm(back_m)
    if ((not al_truthy(has_jtbl_p)) and
        al_truthy(xa_be_x64_peep_local_lbl_p(lbl)) and
        (not (lbl in head(ref_m)))):
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, cons(ins, acc1))
    elif ((not (bm is None)) and
        (not (lbl in bm)) and
        al_truthy(xa_be_x64_peep_local_lbl_p(lbl)) and
        (lbl in edge_cm)):
        ec = edge_cm.get(lbl)
        ec_cm = nth(0, ec)
        ec_sm = nth(1, ec)
        ec_km = nth(2, ec)
        cm_in = (xa_be_x64_peep_al_isect(copy_m, ec_cm, None) if al_truthy(fall_p) else ec_cm)
        sm_in = (xa_be_x64_peep_al_isect(slot_m, ec_sm, None) if al_truthy(fall_p) else ec_sm)
        km_in = (xa_be_x64_peep_al_isect(const_m, ec_km, None) if al_truthy(fall_p) else ec_km)
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm_in, None, sm_in, km_in, None, back_m, edge_cm, cons(ins, acc1))
    elif (vecp(back_m) and al_truthy(xa_be_x64_peep_local_lbl_p(lbl)) and (not (lbl in back_m[2]))):
        fact = back_m[1].get(lbl)
        ps = (tail(fact) if (pairp(fact) and al_eq(head(fact), sym("slot"))) else None)
        sm_in = (
            [ps]
            if (pairp(ps) and
                (head(ps) >= safe_slot_min) and
                ((not al_truthy(fall_p)) or
                    al_truthy((
                        lambda h:
                            (al_bool((not (h is None))) and al_bool(al_num_eq(h, tail(ps))))
                    )(xa_be_x64_peep_al_get(head(ps), slot_m)))))
            else None
        )
        pc = (tail(fact) if (pairp(fact) and al_eq(head(fact), sym("copy"))) else None)
        cm_in = (
            [pc]
            if (pairp(pc) and
                ((not al_truthy(fall_p)) or
                    al_truthy((
                        lambda h1, h2:
                            (
                                (al_bool((not (h1 is None))) and al_bool(al_num_eq(h1, tail(pc)))) or
                                (al_bool((not (h2 is None))) and al_bool(al_num_eq(h2, head(pc))))
                            )
                    )(xa_be_x64_peep_al_get(head(pc), copy_m), xa_be_x64_peep_al_get(tail(pc), copy_m)))))
            else None
        )
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm_in, None, sm_in, None, None, back_m, edge_cm, cons(ins, acc1))
    else:
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None, back_m, edge_cm, cons(ins, acc1))

# `(1 d s)` mov-rr arm: see earlier commit for full behavior comment.
def xa_be_x64_peep_arm_1(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc):
    d = head(tail(ins))
    s = nth(2, ins)
    sc = (None if (const_m is None) else xa_be_x64_peep_al_get(s, const_m))
    fcl = (
        xa_be_x64_peep_fold_lea_load([14, d, s, 0], head(r1))
        if (pairp(r1) and (not al_num_eq(d, 4)) and (not al_num_eq(d, 5)) and (not al_num_eq(d, s)))
        else None
    )
    cs = (xa_be_x64_peep_try_comm_swap(d, s, r1, ref_m) if (fcl is None) else None)
    if al_num_eq(d, s):
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif (not (fcl is None)):
        return xa_be_x64_peep_run_ex(cons(fcl, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif (not (cs is None)):
        return xa_be_x64_peep_run_ex(cons(cs, tail(tail(r1))), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif ((not al_num_eq(d, 4)) and
        (not al_num_eq(d, 5)) and
        (not al_num_eq(d, 11)) and
        (not al_num_eq(s, 4)) and
        (not al_num_eq(s, 5)) and
        (not al_num_eq(s, 11)) and
        (not al_num_eq(d, s)) and
        pairp(r1) and
        al_num_eq(head(head(r1)), 2) and
        al_num_eq(head(tail(head(r1))), 11) and
        al_num_eq(nth(2, head(r1)), 5) and
        pairp(tail(r1)) and
        al_truthy((
            lambda i2:
                (
                    (
                        (xa_be_x64_peep_dead_after_p(11, tail(tail(r1)), 10) if al_num_eq(nth(2, i2), 11) else None)
                        if al_num_eq(head(tail(i2)), d)
                        else None
                    )
                    if (al_num_eq(head(i2), 23) or
                        al_num_eq(head(i2), 25) or
                        al_num_eq(head(i2), 26) or
                        al_num_eq(head(i2), 27) or
                        al_num_eq(head(i2), 37))
                    else None
                )
        )(head(tail(r1))))):
        ld = head(r1)
        alu = head(tail(r1))
        r3 = tail(tail(r1))
        return xa_be_x64_peep_run_ex(cons([2, d, 5, nth(3, ld)], cons([head(alu), d, s], r3)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif (al_num_eq(s, 11) and
        (not al_num_eq(d, 4)) and
        (not al_num_eq(d, 5)) and
        (not al_num_eq(d, 11)) and
        pairp(r1) and
        al_num_eq(head(head(r1)), 33) and
        al_num_eq(nth(1, head(r1)), d) and
        pairp(tail(r1)) and
        al_num_eq(head(head(tail(r1))), 190) and
        al_truthy((
            lambda rmw:
                (
                    (
                        (
                            (
                                (
                                    (
                                        xa_be_x64_peep_dead_after_p(11, tail(tail(r1)), 6)
                                        if al_truthy(xa_be_x64_peep_dead_after_p(d, tail(tail(r1)), 6))
                                        else None
                                    )
                                    if (not al_num_eq(nth(2, rmw), 11))
                                    else None
                                )
                                if (not al_num_eq(nth(1, rmw), 11))
                                else None
                            )
                            if (not al_num_eq(nth(2, rmw), d))
                            else None
                        )
                        if (not al_num_eq(nth(1, rmw), d))
                        else None
                    )
                    if al_num_eq(nth(3, rmw), d)
                    else None
                )
        )(head(tail(r1))))):
        xor_i = head(r1)
        rmw = head(tail(r1))
        nxor = [33, 11, nth(2, xor_i)]
        nrmw = [190, nth(1, rmw), nth(2, rmw), 11, nth(4, rmw), nth(5, rmw)]
        return xa_be_x64_peep_run_ex(cons(nxor, cons(nrmw, tail(tail(r1)))), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif ((not al_num_eq(d, 4)) and
        (not al_num_eq(d, 5)) and
        pairp(r1) and
        al_truthy(xa_be_x64_peep_overwrites_gpr_p(head(r1), d))):
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif (pairp(r1) and al_num_eq(head(head(r1)), 31) and al_num_eq(nth(1, head(r1)), d)):
        ins1 = head(r1)
        imm = nth(2, ins1)
        r2 = tail(r1)
        cur_and = (None if (and_m is None) else xa_be_x64_peep_al_get(d, and_m))
        next_cmp_p = (
            (
                (
                    (
                        (
                            lambda op2:
                                (
                                    (al_bool(al_num_eq(op2, 10)) and al_bool(al_num_eq(nth(1, head(r2)), d))) or
                                    (
                                        al_bool(al_num_eq(op2, 22)) and
                                        (al_bool(al_num_eq(nth(1, head(r2)), d)) or al_bool(al_num_eq(nth(2, head(r2)), d)))
                                    )
                                )
                        )(head(head(r2)))
                        if pairp(r2)
                        else None
                    )
                    if al_num_eq(tail(cur_and), imm)
                    else None
                )
                if al_num_eq(head(cur_and), s)
                else None
            )
            if (not (cur_and is None))
            else None
        )
        if al_truthy(next_cmp_p):
            return xa_be_x64_peep_run_ex(r2, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, None, back_m, edge_cm, acc)
        else:
            cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
            am1 = cons(
                cons(d, cons(s, imm)),
                (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
            )
            sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m)
            km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
            return xa_be_x64_peep_run_ex(r2, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, cons(sym("logic"), d), back_m, edge_cm, cons(ins1, cons(ins, acc)))
    elif ((not (copy_m is None)) and
        al_truthy((
            lambda c1, c2:
                (
                    (al_bool((not (c1 is None))) and al_bool(al_num_eq(c1, s))) or
                    (al_bool((not (c2 is None))) and al_bool(al_num_eq(c2, d)))
                )
        )(xa_be_x64_peep_al_get(d, copy_m), xa_be_x64_peep_al_get(s, copy_m)))):
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif ((not al_num_eq(d, 4)) and
        (not al_num_eq(d, 5)) and
        numberp(sc) and
        al_truthy(xa_be_x64_i32_fits(sc)) and
        (not al_truthy(xa_be_x64_peep_feeds_fx_guard_p(d, r1, 4))) and
        (not al_truthy(xa_be_x64_peep_pred_copy_p(d, s, r1, copy_m, back_m)))):
        return xa_be_x64_peep_run_ex(cons([4, d, sc], r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif ((not al_num_eq(d, 4)) and
        (not al_num_eq(s, 4)) and
        (not al_num_eq(d, 5)) and
        (not al_num_eq(s, 5)) and
        pairp(r1) and
        (al_num_eq(head(head(r1)), 11) or al_num_eq(head(head(r1)), 12)) and
        al_num_eq(nth(1, head(r1)), d) and
        al_truthy((
            lambda disp:
                (
                    xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 16)
                    if al_truthy(xa_be_x64_i32_fits(disp))
                    else None
                )
        )((nth(2, head(r1)) if al_num_eq(head(head(r1)), 11) else al_wrap((0 - nth(2, head(r1)))))))):
        disp = (nth(2, head(r1)) if al_num_eq(head(head(r1)), 11) else al_wrap((0 - nth(2, head(r1)))))
        if al_num_eq(disp, 0):
            return xa_be_x64_peep_run_ex(cons(ins, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        else:
            cm_post = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
            return xa_be_x64_peep_run_ex(cons([14, d, s, disp], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, cm_post, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif ((not al_num_eq(d, 4)) and
        (not al_num_eq(s, 4)) and
        (not al_num_eq(d, 5)) and
        (not al_num_eq(s, 5)) and
        pairp(r1) and
        al_num_eq(head(head(r1)), 23) and
        al_num_eq(nth(1, head(r1)), d) and
        al_truthy((
            lambda raw_r2:
                (
                    lambda cm_d:
                        (
                            lambda r2:
                                (
                                    (
                                        (
                                            (
                                                (
                                                    xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8)
                                                    if ((not al_num_eq((r2 & 7), 4)) or (not al_num_eq((s & 7), 4)))
                                                    else None
                                                )
                                                if (not al_num_eq(r2, 5))
                                                else None
                                            )
                                            if (not al_num_eq(r2, 4))
                                            else None
                                        )
                                        if (not al_num_eq(r2, d))
                                        else None
                                    )
                                    if (not al_num_eq(raw_r2, d))
                                    else None
                                )
                        )(xa_be_x64_peep_copy_root(raw_r2, cm_d, 4))
                )((None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None)))
        )(nth(2, head(r1))))):
        cm_d = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        r2 = xa_be_x64_peep_copy_root(nth(2, head(r1)), cm_d, 4)
        swp = al_bool(al_num_eq((r2 & 7), 4))
        lb = (r2 if al_truthy(swp) else s)
        li = (s if al_truthy(swp) else r2)
        return xa_be_x64_peep_run_ex(cons([148, d, lb, li, 0, 0], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif ((not al_num_eq(d, 4)) and
        (not al_num_eq(s, 4)) and
        (not al_num_eq(d, 5)) and
        (not al_num_eq(s, 5)) and
        (not al_num_eq((s & 7), 4)) and
        pairp(r1) and
        al_num_eq(head(head(r1)), 34) and
        al_num_eq(nth(1, head(r1)), d) and
        al_num_eq(nth(2, head(r1)), 1) and
        al_truthy(xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8))):
        return xa_be_x64_peep_run_ex(cons([148, d, s, s, 0, 0], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    else:
        cm0 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        cm1 = (
            cm0
            if (al_num_eq(d, 4) or al_num_eq(d, 5) or al_num_eq(s, 4) or al_num_eq(s, 5))
            else cons(cons(d, s), cm0)
        )
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
        sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m)
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
        lf1 = xa_be_x64_peep_flags_on_def(last_flags, d)
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))

# `(2 r base off)` load arm.
def xa_be_x64_peep_arm_2(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc):
    r = head(tail(ins))
    base = nth(2, ins)
    off = nth(3, ins)
    sp_p = (al_bool(al_num_eq(base, 5)) and (al_bool((off < 0)) and al_bool((off >= safe_slot_min))))
    cached = (xa_be_x64_peep_al_get(off, slot_m) if (al_truthy(sp_p) and (not (slot_m is None))) else None)
    if ((not (cached is None)) and al_num_eq(cached, r)):
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    elif (not (cached is None)):
        return xa_be_x64_peep_run_ex(cons([1, r, cached], r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    else:
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(r, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(r, and_m, None))
        sm0 = xa_be_x64_peep_al_xfer_slot_reg(r, copy_m, (
            xa_be_x64_peep_al_del_slot_off(off, slot_m, None)
            if (al_truthy(sp_p) and (not (slot_m is None)))
            else slot_m
        ))
        sm1 = (cons(cons(off, r), sm0) if (al_truthy(sp_p) and (not al_num_eq(r, 5))) else sm0)
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(r, const_m, None))
        lf1 = xa_be_x64_peep_flags_on_def(last_flags, r)
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))

# `(5 cc tgt)` jcc arm.
def xa_be_x64_peep_arm_5(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc):
    cc = head(tail(ins))
    tgt = nth(2, ins)
    jtbl_fn_p = (
        has_jtbl_p
        if al_truthy(has_jtbl_p)
        else al_or(
            (
                (
                    (lambda r0: (al_bool((not (r0 is None))) and al_bool((al_len(r0) > 0))))(back_m[2])
                    if (al_len(back_m) > 2)
                    else None
                )
                if vecp(back_m)
                else None
            ),
            lambda: (vecp(back_m) and (al_bool((al_len(back_m) > 4)) and al_bool((not (back_m[4] is None)))))
        )
    )
    st_jcc = (
        xa_be_x64_peep_static_jcc(cc, last_flags, const_m)
        if ((not al_truthy(jtbl_fn_p)) and al_truthy(xa_be_x64_peep_local_lbl_p(tgt)))
        else None
    )
    if al_eq(st_jcc, sym("not-taken")):
        acc1 = xa_be_x64_peep_trim_dead_cmp(acc, r1, tail(ref_m))
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, (last_flags if al_eq(acc1, acc) else None), back_m, edge_cm, acc1)
    elif al_eq(st_jcc, sym("taken")):
        if al_truthy(xa_be_x64_peep_leading_lbl_p(r1, tgt)):
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        else:
            ecm1 = xa_be_x64_peep_record_edge_ex(tgt, copy_m, slot_m, const_m, back_m, edge_cm)
            return xa_be_x64_peep_run_ex(xa_be_x64_peep_skip_dead_to_lbl(r1), ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None, back_m, ecm1, cons([7, tgt], acc))
    else:
        r1s = (r1 if al_truthy(has_jtbl_p) else xa_be_x64_peep_skip_unref_lbls(r1, ref_m))
        if al_truthy(xa_be_x64_peep_leading_lbl_p(r1, tgt)):
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        elif (pairp(r1s) and
            al_num_eq(head(head(r1s)), 7) and
            al_truthy(xa_be_x64_peep_local_lbl_p(nth(1, head(r1s)))) and
            al_truthy(xa_be_x64_peep_leading_lbl_p(tail(r1s), tgt))):
            bc = xa_be_x64_peep_branch_consts(cc, last_flags, const_m)
            tk_km = head(bc)
            fl_km = tail(bc)
            tgt2 = nth(1, head(r1s))
            inv = [5, xa_be_x64_invert_cc(cc), tgt2]
            drop_inv = xa_be_x64_peep_leading_lbl_p(tail(r1s), tgt2)
            ecm1 = (
                edge_cm
                if al_truthy(drop_inv)
                else xa_be_x64_peep_record_edge_ex(tgt2, copy_m, slot_m, fl_km, back_m, edge_cm)
            )
            return xa_be_x64_peep_run_ex(tail(r1s), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, (const_m if al_truthy(drop_inv) else tk_km), last_flags, back_m, ecm1, (acc if al_truthy(drop_inv) else cons(inv, acc)))
        else:
            bc = xa_be_x64_peep_branch_consts(cc, last_flags, const_m)
            tk_km = head(bc)
            fl_km = tail(bc)
            ecm1 = xa_be_x64_peep_record_edge_ex(tgt, copy_m, slot_m, tk_km, back_m, edge_cm)
            return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, fl_km, last_flags, back_m, ecm1, cons(ins, acc))

# `(14 d base disp)` lea-disp arm.
def xa_be_x64_peep_arm_14(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc):
    folded = (
        al_or(
            xa_be_x64_peep_fold_lea_copy(ins, r1),
            lambda: xa_be_x64_peep_fold_lea_load(ins, head(r1))
        )
        if pairp(r1)
        else None
    )
    if (not (folded is None)):
        r = nth(1, folded)
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(r, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(r, and_m, None))
        fp_esc = (
            al_bool(al_num_eq(head(folded), 148)) and
            (al_bool(al_num_eq(nth(2, folded), 5)) or al_bool(al_num_eq(nth(3, folded), 5)))
        )
        sm1 = (None if al_truthy(fp_esc) else xa_be_x64_peep_al_xfer_slot_reg(r, copy_m, slot_m))
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(r, const_m, None))
        lf1 = xa_be_x64_peep_flags_on_def(last_flags, r)
        return xa_be_x64_peep_run_ex(tail(r1), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(folded, acc))
    elif (pairp(r1) and
        al_truthy((
            lambda d, base, ins1:
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            lambda sum_2:
                                                (
                                                    xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8)
                                                    if al_truthy(xa_be_x64_i32_fits(sum_2))
                                                    else None
                                                )
                                        )((nth(3, ins) + (nth(2, ins1) if al_num_eq(head(ins1), 11) else al_wrap((0 - nth(2, ins1))))))
                                        if al_num_eq(nth(1, ins1), d)
                                        else None
                                    )
                                    if (al_num_eq(head(ins1), 11) or al_num_eq(head(ins1), 12))
                                    else None
                                )
                                if (not al_num_eq(base, 5))
                                else None
                            )
                            if (not al_num_eq(base, 4))
                            else None
                        )
                        if (not al_num_eq(d, 5))
                        else None
                    )
                    if (not al_num_eq(d, 4))
                    else None
                )
        )(head(tail(ins)), nth(2, ins), head(r1)))):
        d = head(tail(ins))
        base = nth(2, ins)
        ins1 = head(r1)
        sum_2 = (nth(3, ins) + (nth(2, ins1) if al_num_eq(head(ins1), 11) else al_wrap((0 - nth(2, ins1)))))
        if (al_num_eq(sum_2, 0) and al_num_eq(d, base)):
            return xa_be_x64_peep_run_ex(tail(r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, None, back_m, edge_cm, acc)
        elif al_num_eq(sum_2, 0):
            cm_post = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
            return xa_be_x64_peep_run_ex(cons([1, d, base], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, cm_post, and_m, slot_m, const_m, None, back_m, edge_cm, acc)
        else:
            cm_post = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
            return xa_be_x64_peep_run_ex(cons([14, d, base, sum_2], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, cm_post, and_m, slot_m, const_m, None, back_m, edge_cm, acc)
    elif (pairp(r1) and
        al_num_eq(head(head(r1)), 23) and
        al_num_eq(nth(1, head(r1)), head(tail(ins))) and
        al_truthy((
            lambda d:
                (
                    lambda base:
                        (
                            lambda raw_r2:
                                (
                                    lambda cm_d:
                                        (
                                            lambda r2:
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8)
                                                                                    if ((not al_num_eq((r2 & 7), 4)) or (not al_num_eq((base & 7), 4)))
                                                                                    else None
                                                                                )
                                                                                if (not al_num_eq(r2, 5))
                                                                                else None
                                                                            )
                                                                            if (not al_num_eq(r2, 4))
                                                                            else None
                                                                        )
                                                                        if (not al_num_eq(r2, d))
                                                                        else None
                                                                    )
                                                                    if (not al_num_eq(raw_r2, d))
                                                                    else None
                                                                )
                                                                if (not al_num_eq(base, 5))
                                                                else None
                                                            )
                                                            if (not al_num_eq(base, 4))
                                                            else None
                                                        )
                                                        if (not al_num_eq(d, 5))
                                                        else None
                                                    )
                                                    if (not al_num_eq(d, 4))
                                                    else None
                                                )
                                        )(xa_be_x64_peep_copy_root(raw_r2, cm_d, 4))
                                )((None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None)))
                        )(nth(2, head(r1)))
                )(nth(2, ins))
        )(head(tail(ins))))):
        d = head(tail(ins))
        base = nth(2, ins)
        cm_d = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        r2 = xa_be_x64_peep_copy_root(nth(2, head(r1)), cm_d, 4)
        swp = al_bool(al_num_eq((r2 & 7), 4))
        lb = (r2 if al_truthy(swp) else base)
        li = (base if al_truthy(swp) else r2)
        return xa_be_x64_peep_run_ex(cons([148, d, lb, li, 0, nth(3, ins)], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, cm_d, and_m, slot_m, const_m, None, back_m, edge_cm, acc)
    else:
        d = head(tail(ins))
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
        sm1 = (
            None
            if (al_num_eq(nth(2, ins), 5) and (nth(3, ins) < 0))
            else xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m)
        )
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
        lf1 = xa_be_x64_peep_flags_on_def(last_flags, d)
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))

# `(11 d k)` / `(12 d k)` add-ri/sub-ri arm.
def xa_be_x64_peep_arm_11_12(ins, op, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc):
    d = head(tail(ins))
    d_root = (
        d
        if ((copy_m is None) or al_num_eq(d, 4) or al_num_eq(d, 5))
        else xa_be_x64_peep_copy_root(d, copy_m, 4)
    )
    disp0 = (nth(2, ins) if al_num_eq(op, 11) else al_wrap((0 - nth(2, ins))))
    if ((not al_num_eq(d, 4)) and
        (not al_num_eq(d, 5)) and
        pairp(r1) and
        (al_num_eq(head(head(r1)), 11) or al_num_eq(head(head(r1)), 12)) and
        al_num_eq(nth(1, head(r1)), d) and
        al_truthy((
            lambda op1:
                (
                    lambda d2:
                        (
                            lambda delta:
                                (
                                    (xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8) if (delta <= 2147483647) else None)
                                    if (delta >= -2147483647)
                                    else None
                                )
                        )(al_wrap((disp0 + d2)))
                )((nth(2, head(r1)) if al_num_eq(op1, 11) else al_wrap((0 - nth(2, head(r1))))))
        )(head(head(r1))))):
        op1 = head(head(r1))
        d2 = (nth(2, head(r1)) if al_num_eq(op1, 11) else al_wrap((0 - nth(2, head(r1)))))
        delta = al_wrap((disp0 + d2))
        if al_num_eq(delta, 0):
            return xa_be_x64_peep_run_ex(tail(r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, None, back_m, edge_cm, acc)
        else:
            folded = ([11, d, delta] if (delta > 0) else [12, d, al_wrap((0 - delta))])
            return xa_be_x64_peep_run_ex(cons(folded, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, None, back_m, edge_cm, acc)
    elif ((not al_num_eq(d_root, d)) and
        (not al_num_eq(d_root, 4)) and
        (not al_num_eq(d_root, 5)) and
        (not al_num_eq(disp0, 0)) and
        al_truthy(xa_be_x64_i32_fits(disp0)) and
        al_truthy(xa_be_x64_peep_flags_dead_next_p(r1, tail(ref_m), 8))):
        cm_post = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        return xa_be_x64_peep_run_ex(cons([14, d, d_root, disp0], r1), ref_m, safe_slot_min, has_jtbl_p, cm_post, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    else:
        cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
        am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
        sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m)
        km1 = (None if (const_m is None) else xa_be_x64_peep_al_del_const(d, const_m, None))
        return xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, None, back_m, edge_cm, cons(ins, acc))

# Backwards-compatible 9-argument entry point for direct selftests and callers without an initial `const-m`.
def xa_be_x64_peep_run(xs, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc):
    return xa_be_x64_peep_run_ex(xs, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, last_flags, None, None, acc)

# Scan all blocks of an AIR function and return `(has-switch-p . has-fp-get-p)` for peephole safety bounds.
def xa_be_x64_fn_has_jtbl_or_fp_p(blks, i, n, has_sw, has_fp):
    if (i >= n):
        return cons(has_sw, has_fp)
    else:
        blk = xa_air_v_blk_at(blks, i)
        tm = xa_air_blk_term(blk)
        sw1 = (
            has_sw
            if al_truthy(has_sw)
            else (al_bool((not (tm is None))) and al_equal(str(xa_air_term_op(tm)), "switch"))
        )
        fp1 = (
            has_fp
            if al_truthy(has_fp)
            else xa_be_x64_blk_has_fp_get_p(xa_air_blk_insts(blk), 0, xa_air_v_ninsts(xa_air_blk_insts(blk)))
        )
        return xa_be_x64_fn_has_jtbl_or_fp_p(blks, al_wrap((i + 1)), n, sw1, fp1)

# Return true if any instruction in a block is `l.fp.get`, which may alias stack slots via raw frame pointers.
def xa_be_x64_blk_has_fp_get_p(insts, i, n):
    if (i >= n):
        return None
    elif al_truthy((
        lambda op:
            (al_eq(op, sym("l.fp.get")) or al_equal(op, "l.fp.get"))
    )(xa_air_inst_op(xa_air_v_inst_at(insts, i)))):
        return True
    else:
        return xa_be_x64_blk_has_fp_get_p(insts, al_wrap((i + 1)), n)

# Collect `(47 lbl)` data-table relocation labels appended between `d-old` and `d-new` into `ref-m`.
def xa_be_x64_peep_collect_data_lbls(d_new, d_old, ref_m):
    if ((d_new is None) or al_eq(d_new, d_old)):
        return ref_m
    else:
        it = head(d_new)
        if (pairp(it) and al_num_eq(head(it), 47)):
            l = nth(1, it)
            return xa_be_x64_peep_collect_data_lbls(tail(d_new), d_old, (ref_m if (l in ref_m) else map_put(ref_m, l, True)))
        else:
            return xa_be_x64_peep_collect_data_lbls(tail(d_new), d_old, ref_m)

# Scan a block's instructions for direct user calls and record `flbl -> declared-arity` (0..5) in `m`.
def xa_be_x64_collect_blk_arities(insts, i, n, fn_lbl_map, m):
    if (i >= n):
        return m
    else:
        ins = xa_air_v_inst_at(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else (symbol_to_string(op0) if symbolp(op0) else str(op0)))
        if ((al_len(op) > 0) and
            al_num_eq(al_at(op, 0), 99) and
            (al_equal(op, "call") or al_equal(op, "call.u"))):
            cname = xa_air_v_callee_name(xa_air_inst_args(ins))
            h = (None if ((cname is None) or (fn_lbl_map is None)) else fn_lbl_map.get(cname))
            if ((not (h is None)) and numberp(nth(2, h)) and (nth(2, h) >= 0) and (nth(2, h) <= 5)):
                return xa_be_x64_collect_blk_arities(insts, al_wrap((i + 1)), n, fn_lbl_map, map_put(m, nth(0, h), nth(2, h)))
            else:
                return xa_be_x64_collect_blk_arities(insts, al_wrap((i + 1)), n, fn_lbl_map, m)
        else:
            return xa_be_x64_collect_blk_arities(insts, al_wrap((i + 1)), n, fn_lbl_map, m)

# Collect declared fixed arities (0..5) of direct user callees/tailcallees referenced by one function.
def xa_be_x64_collect_fn_arities(blks, i, n, fn_lbl_map, m):
    if ((i >= n) or (fn_lbl_map is None)):
        return m
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        m1 = xa_be_x64_collect_blk_arities(insts, 0, xa_air_v_ninsts(insts), fn_lbl_map, m)
        tm = xa_air_blk_term(blk)
        if (tm is None):
            return xa_be_x64_collect_fn_arities(blks, al_wrap((i + 1)), n, fn_lbl_map, m1)
        else:
            top0 = xa_air_term_op(tm)
            top = (top0 if stringp(top0) else (symbol_to_string(top0) if symbolp(top0) else str(top0)))
            if ((al_len(top) > 0) and
                al_num_eq(al_at(top, 0), 116) and
                (al_equal(top, "tailcall") or al_equal(top, "tailcall.u"))):
                cname = xa_air_v_callee_name(xa_air_term_args(tm))
                h = (None if (cname is None) else fn_lbl_map.get(cname))
                if ((not (h is None)) and numberp(nth(2, h)) and (nth(2, h) >= 0) and (nth(2, h) <= 5)):
                    return xa_be_x64_collect_fn_arities(blks, al_wrap((i + 1)), n, fn_lbl_map, map_put(m1, nth(0, h), nth(2, h)))
                else:
                    return xa_be_x64_collect_fn_arities(blks, al_wrap((i + 1)), n, fn_lbl_map, m1)
            else:
                return xa_be_x64_collect_fn_arities(blks, al_wrap((i + 1)), n, fn_lbl_map, m1)

# Frame facts `fr` for xa-air-ra-resolve-parcopy-fp: nil when the function has SIMD values (their 16-byte XMM moves
# go through the frame scratch), else `(list "xmm15")` when the RA target reserves the free FP scratch `xmm15` (SysV
# and Android x86-64), or `(list nil)` (Win64, where `xmm15` is callee-saved and only `r11` may break FP cycles).
def xa_be_x64_parcopy_fpo(fr):
    if al_truthy(xa_be_x64_fr_has_simd(fr)):
        return None
    elif al_truthy(xa_be_x64_xmm_free_p(fr, 15)):
        return ["xmm15"]
    else:
        return [None]

# Resolves the x86-64 parallel copy `pairs` of a call, entry, result or syscall setup with the frame facts of `fr`, so
# its cycles break through registers instead of frame scratch slots (xa-air-ra-resolve-parcopy-fp).
def xa_be_x64_resolve_parcopy_fr(pairs, fr):
    return xa_air_ra_resolve_parcopy_fp(pairs, "r11", xa_be_x64_parcopy_fpo(fr))

# Count all references (branches, jumps, calls, RIP-relative loads/stores, jump-table `.quad`) to each label.
# local
def xa_be_x64_ext_lbl_refs(xs, m):
    if (xs is None):
        return m
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 5) or
            al_num_eq(op, 6) or
            al_num_eq(op, 15) or
            al_num_eq(op, 16) or
            al_num_eq(op, 180)):
            l = nth(2, ins)
            return xa_be_x64_ext_lbl_refs(tail(xs), map_put(m, l, al_wrap(((m.get(l) if (l in m) else 0) + 1))))
        elif (al_num_eq(op, 7) or
            al_num_eq(op, 8) or
            al_num_eq(op, 9) or
            al_num_eq(op, 17) or
            al_num_eq(op, 47)):
            l = nth(1, ins)
            return xa_be_x64_ext_lbl_refs(tail(xs), map_put(m, l, al_wrap(((m.get(l) if (l in m) else 0) + 1))))
        else:
            return xa_be_x64_ext_lbl_refs(tail(xs), m)

# True when `xs` contains an indirect register jump (`op 60` `jmp-r`), so CFG/label passes fail closed.
# local
def xa_be_x64_ext_has_indirect_p(xs):
    if (xs is None):
        return None
    elif al_num_eq(head(head(xs)), 60):
        return True
    else:
        return xa_be_x64_ext_has_indirect_p(tail(xs))

# Convert unsigned 16-bit constant `k` (`0..65535`) to its sign-extended 64-bit value.
# local
def xa_be_x64_ext_sext16(k):
    if (k >= 32768):
        return (k - 65536)
    else:
        return k

# True when `ins` is a straight-line op that neither reads nor writes GPR `r` (safe inside a u16-skip prefix).
# local
def xa_be_x64_ext_indep_ins_p(ins, r):
    op = head(ins)
    if (al_num_eq(op, 51) or al_num_eq(op, 191)):
        return True
    elif (al_num_eq(op, 1) or
        al_num_eq(op, 2) or
        al_num_eq(op, 14) or
        al_num_eq(op, 22) or
        al_num_eq(op, 26) or
        al_num_eq(op, 28) or
        al_num_eq(op, 38) or
        al_num_eq(op, 135) or
        al_num_eq(op, 143) or
        al_num_eq(op, 245)):
        return (al_bool((not al_num_eq(head(tail(ins)), r))) and al_bool((not al_num_eq(nth(2, ins), r))))
    elif (al_num_eq(op, 4) or al_num_eq(op, 10) or al_num_eq(op, 31) or al_num_eq(op, 141)):
        return al_bool((not al_num_eq(head(tail(ins)), r)))
    elif al_num_eq(op, 140):
        return al_bool((not al_num_eq(nth(2, ins), r)))
    else:
        return None

# Skip an `r`-independent prefix before `(10 r K)` allowing forward join labels `(0 L)` whose every reference in
# `lrc-m` originates inside the skipped prefix (zero external predecessors). Returns `(cons rev-prefix tail)` or nil.
# local
def xa_be_x64_ext_skip_u16(r, xs, lt_m, lrc_m, in_m, pend_m, fuel: int, acc):
    if ((xs is None) or (fuel <= 0)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 10) and al_num_eq(head(tail(ins)), r)):
            if al_num_eq(al_len(pend_m), 0):
                return cons(acc, xs)
            else:
                return None
        elif al_num_eq(op, 0):
            l = nth(1, ins)
            if ((l in in_m) and al_num_eq(in_m.get(l), (lrc_m.get(l) if (l in lrc_m) else 0))):
                return xa_be_x64_ext_skip_u16(r, tail(xs), lt_m, lrc_m, in_m, (map_del(pend_m, l) if (l in pend_m) else pend_m), al_wrap((fuel - 1)), cons(ins, acc))
            else:
                return None
        elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
            l = nth(2, ins)
            in1 = map_put(in_m, l, al_wrap(((in_m.get(l) if (l in in_m) else 0) + 1)))
            dead_p = xa_be_x64_pp_dead_at_tgt_p(r, l, lt_m, True)
            p1 = (pend_m if al_truthy(dead_p) else map_put(pend_m, l, True))
            return xa_be_x64_ext_skip_u16(r, tail(xs), lt_m, lrc_m, in1, p1, al_wrap((fuel - 1)), cons(ins, acc))
        elif al_truthy(xa_be_x64_ext_indep_ins_p(ins, r)):
            return xa_be_x64_ext_skip_u16(r, tail(xs), lt_m, lrc_m, in_m, pend_m, al_wrap((fuel - 1)), cons(ins, acc))
        else:
            return None

# Fold `(143 r b d) (31 r 65535)` across an internal-only join prefix into signed 16-bit equality `cmp`s.
# local
def xa_be_x64_ext_try_u16_join(ins, r1, lt_m, lrc_m):
    r = head(tail(ins))
    if (al_num_eq(r, 4) or
        al_num_eq(r, 5) or
        (r1 is None) or
        (not al_num_eq(head(head(r1)), 31)) or
        (not al_num_eq(head(tail(head(r1))), r)) or
        (not al_equal(nth(2, head(r1)), 65535)) or
        (tail(r1) is None) or
        (not al_truthy(xa_be_x64_pp_flags_dead_p(tail(r1), 16)))):
        return None
    else:
        sk = xa_be_x64_ext_skip_u16(r, tail(r1), lt_m, lrc_m, {}, {}, 28, None)
        if (sk is None):
            return None
        else:
            pre_rev = head(sk)
            c2 = tail(sk)
            ci = head(c2)
            if (not (al_num_eq(head(ci), 10) and
                al_num_eq(head(tail(ci)), r) and
                numberp(nth(2, ci)) and
                (nth(2, ci) >= 0) and
                (nth(2, ci) <= 65535) and
                pairp(tail(c2)) and
                (al_num_eq(head(head(tail(c2))), 5) or al_num_eq(head(head(tail(c2))), 6)) and
                (al_equal(head(tail(head(tail(c2)))), "e") or al_equal(head(tail(head(tail(c2)))), "ne")) and
                al_truthy(xa_be_x64_pp_dead_at_tgt_p(r, nth(2, head(tail(c2))), lt_m, True)) and
                al_truthy(xa_be_x64_pp_flags_dead_p(lt_m.get(nth(2, head(tail(c2)))), 16)))):
                return None
            else:
                sk1 = xa_be_x64_ext_sext16(nth(2, ci))
                j1 = head(tail(c2))
                r3 = tail(tail(c2))
                mid = xa_append_fast(pre_rev, [ins])
                if (al_truthy(xa_be_x64_pp_overwrites_soon_p(r, r3, lt_m, 12)) and
                    al_truthy(xa_be_x64_pp_flags_dead_p(r3, 16))):
                    return cons(cons(j1, cons([10, r, sk1], mid)), r3)
                elif (pairp(r3) and
                    al_num_eq(head(head(r3)), 10) and
                    al_num_eq(head(tail(head(r3))), r) and
                    numberp(nth(2, head(r3))) and
                    (nth(2, head(r3)) >= 0) and
                    (nth(2, head(r3)) <= 65535) and
                    pairp(tail(r3)) and
                    (al_num_eq(head(head(tail(r3))), 5) or al_num_eq(head(head(tail(r3))), 6)) and
                    (al_equal(head(tail(head(tail(r3)))), "e") or al_equal(head(tail(head(tail(r3)))), "ne")) and
                    al_truthy(xa_be_x64_pp_dead_at_tgt_p(r, nth(2, head(tail(r3))), lt_m, True)) and
                    al_truthy(xa_be_x64_pp_flags_dead_p(lt_m.get(nth(2, head(tail(r3)))), 16)) and
                    al_truthy(xa_be_x64_pp_flags_dead_p(tail(tail(r3)), 16)) and
                    al_truthy(xa_be_x64_pp_overwrites_soon_p(r, tail(tail(r3)), lt_m, 16))):
                    return cons(
                        cons(
                            head(tail(r3)),
                            cons([10, r, xa_be_x64_ext_sext16(nth(2, head(r3)))], cons(j1, cons([10, r, sk1], mid)))
                        ),
                        tail(tail(r3))
                    )
                else:
                    return None

# Scan from `(143 r1 b1 d1) (31 r1 65535)` to a matching `(143 r2 b2 d2) (31 r2 65535) (22 r1/r2) (jcc e/ne)`
# rewriting any intermediate `(10 r1 K) (140 e/ne t)` to signed `sext16(K)` and dropping both `and 0xffff` masks.
# local
def xa_be_x64_ext_scan_u16_pair(r1, xs, lt_m, fuel: int, acc):
    if ((xs is None) or (fuel <= 0)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        rest = tail(xs)
        if (al_num_eq(op, 143) and
            (not al_num_eq(head(tail(ins)), r1)) and
            (not al_num_eq(head(tail(ins)), 4)) and
            (not al_num_eq(head(tail(ins)), 5)) and
            (not al_num_eq(nth(2, ins), r1)) and
            pairp(rest) and
            al_num_eq(head(head(rest)), 31) and
            al_num_eq(head(tail(head(rest))), head(tail(ins))) and
            al_equal(nth(2, head(rest)), 65535) and
            pairp(tail(rest)) and
            al_num_eq(head(head(tail(rest))), 22) and
            pairp(tail(tail(rest))) and
            (al_num_eq(head(head(tail(tail(rest)))), 5) or al_num_eq(head(head(tail(tail(rest)))), 6)) and
            (al_equal(head(tail(head(tail(tail(rest))))), "e") or
                al_equal(head(tail(head(tail(tail(rest))))), "ne"))):
            r2 = head(tail(ins))
            cmpi = head(tail(rest))
            jcc = head(tail(tail(rest)))
            tail_2 = tail(tail(tail(rest)))
            ca = head(tail(cmpi))
            cb = nth(2, cmpi)
            if (((al_num_eq(ca, r1) and al_num_eq(cb, r2)) or (al_num_eq(ca, r2) and al_num_eq(cb, r1))) and
                al_truthy(xa_be_x64_pp_flags_dead_p(tail_2, 16)) and
                al_truthy(xa_be_x64_pp_flags_dead_p(lt_m.get(nth(2, jcc)), 16)) and
                al_truthy(xa_be_x64_pp_dead_at_tgt_p(r1, nth(2, jcc), lt_m, True)) and
                al_truthy(xa_be_x64_pp_dead_at_tgt_p(r2, nth(2, jcc), lt_m, True)) and
                al_truthy(xa_be_x64_pp_overwrites_soon_p(r1, tail_2, lt_m, 16)) and
                al_truthy(xa_be_x64_pp_overwrites_soon_p(r2, tail_2, lt_m, 16))):
                return cons(cons(jcc, cons(cmpi, cons(ins, acc))), tail_2)
            else:
                return None
        elif (al_num_eq(op, 10) and
            al_num_eq(head(tail(ins)), r1) and
            numberp(nth(2, ins)) and
            (nth(2, ins) >= 0) and
            (nth(2, ins) <= 65535) and
            pairp(rest) and
            al_num_eq(head(head(rest)), 140) and
            (al_equal(head(tail(head(rest))), "e") or al_equal(head(tail(head(rest))), "ne")) and
            (not al_num_eq(nth(2, head(rest)), r1)) and
            al_truthy(xa_be_x64_pp_flags_dead_p(tail(rest), 16))):
            return xa_be_x64_ext_scan_u16_pair(r1, tail(rest), lt_m, al_wrap((fuel - 2)), cons(head(rest), cons([10, r1, xa_be_x64_ext_sext16(nth(2, ins))], acc)))
        elif ((al_num_eq(op, 5) or al_num_eq(op, 6)) and
            al_truthy(xa_be_x64_pp_dead_at_tgt_p(r1, nth(2, ins), lt_m, True))):
            return xa_be_x64_ext_scan_u16_pair(r1, rest, lt_m, al_wrap((fuel - 1)), cons(ins, acc))
        elif al_truthy(xa_be_x64_ext_indep_ins_p(ins, r1)):
            return xa_be_x64_ext_scan_u16_pair(r1, rest, lt_m, al_wrap((fuel - 1)), cons(ins, acc))
        else:
            return None

# Try folding paired `movswq + and 65535` equality comparisons (`r1 == r2`) without either 65535 mask.
# local
def xa_be_x64_ext_try_u16_pair(ins, r1, lt_m):
    r = head(tail(ins))
    if (al_num_eq(r, 4) or
        al_num_eq(r, 5) or
        (r1 is None) or
        (not al_num_eq(head(head(r1)), 31)) or
        (not al_num_eq(head(tail(head(r1))), r)) or
        (not al_equal(nth(2, head(r1)), 65535)) or
        (tail(r1) is None) or
        (not al_truthy(xa_be_x64_pp_flags_dead_p(tail(r1), 16)))):
        return None
    else:
        return xa_be_x64_ext_scan_u16_pair(r, tail(r1), lt_m, 24, [ins])

# Fold `(148 tmp b i 0 d0)` (`lea [b+i+d0]`) into indexed 64-bit/8-bit load/store `(187/188/40/41)` when `tmp` dies.
# local
def xa_be_x64_ext_try_lea_mem(ins, r1, lt_m):
    if ((r1 is None) or (not al_num_eq(nth(4, ins), 0))):
        return None
    else:
        tmp = nth(1, ins)
        b = nth(2, ins)
        ix = nth(3, ins)
        d0 = nth(5, ins)
        i1 = head(r1)
        op1 = head(i1)
        r2 = tail(r1)
        if (al_num_eq(tmp, 4) or al_num_eq(tmp, 5) or al_num_eq(ix, 4)):
            return None
        elif (al_num_eq(op1, 38) and
            al_num_eq(nth(2, i1), tmp) and
            (not al_num_eq(tmp, b)) and
            (not al_num_eq(tmp, ix)) and
            (not al_num_eq(head(tail(i1)), tmp)) and
            (not al_num_eq(head(tail(i1)), b)) and
            (not al_num_eq(head(tail(i1)), ix)) and
            pairp(r2) and
            al_num_eq(head(head(r2)), 34) and
            al_num_eq(head(tail(head(r2))), head(tail(i1))) and
            pairp(tail(r2)) and
            al_num_eq(head(head(tail(r2))), 38) and
            al_num_eq(head(tail(head(tail(r2)))), tmp) and
            al_num_eq(nth(2, head(tail(r2))), tmp) and
            al_truthy(xa_be_x64_i32_fits((d0 + nth(3, i1)))) and
            al_truthy(xa_be_x64_i32_fits((d0 + nth(3, head(tail(r2)))))) and
            (not (al_num_eq(b, 5) and (((d0 + nth(3, i1)) < 0) or ((d0 + nth(3, head(tail(r2)))) < 0))))):
            return cons(
                [
                    [40, tmp, b, ix, (d0 + nth(3, head(tail(r2))))],
                    head(r2),
                    [40, head(tail(i1)), b, ix, (d0 + nth(3, i1))]
                ],
                tail(tail(r2))
            )
        elif ((al_num_eq(op1, 2) or al_num_eq(op1, 38)) and
            al_num_eq(nth(2, i1), tmp) and
            al_truthy(xa_be_x64_i32_fits((d0 + nth(3, i1)))) and
            (not (al_num_eq(b, 5) and ((d0 + nth(3, i1)) < 0))) and
            (al_num_eq(head(tail(i1)), tmp) or al_truthy(xa_be_x64_pp_overwrites_soon_p(tmp, r2, lt_m, 12)))):
            return cons([[(187 if al_num_eq(op1, 2) else 40), head(tail(i1)), b, ix, (d0 + nth(3, i1))]], r2)
        elif ((al_num_eq(op1, 3) or al_num_eq(op1, 39)) and
            al_num_eq(nth(1, i1), tmp) and
            (not al_num_eq(nth(3, i1), tmp)) and
            al_truthy(xa_be_x64_i32_fits((d0 + nth(2, i1)))) and
            (not (al_num_eq(b, 5) and ((d0 + nth(2, i1)) < 0))) and
            al_truthy(xa_be_x64_pp_overwrites_soon_p(tmp, r2, lt_m, 12))):
            return cons([[(188 if al_num_eq(op1, 3) else 41), b, ix, nth(3, i1), (d0 + nth(2, i1))]], r2)
        else:
            return None

# Linear pass for extended u16-mask elision and `lea` + indexed load/store folding.
# local
def xa_be_x64_ext_u16_lea_loop(xs, lt_m, lrc_m, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        r1 = tail(xs)
        if (al_num_eq(op, 143) and (not (xa_be_x64_ext_try_u16_join(ins, r1, lt_m, lrc_m) is None))):
            m = xa_be_x64_ext_try_u16_join(ins, r1, lt_m, lrc_m)
            return xa_be_x64_ext_u16_lea_loop(tail(m), lt_m, lrc_m, append(head(m), acc))
        elif (al_num_eq(op, 148) and (not (xa_be_x64_ext_try_lea_mem(ins, r1, lt_m) is None))):
            m = xa_be_x64_ext_try_lea_mem(ins, r1, lt_m)
            return xa_be_x64_ext_u16_lea_loop(tail(m), lt_m, lrc_m, append(head(m), acc))
        else:
            return xa_be_x64_ext_u16_lea_loop(r1, lt_m, lrc_m, cons(ins, acc))

# Second linear pass for paired `movswq + and 65535` equality comparisons (after internal-join u16 folding).
# local
def xa_be_x64_ext_u16_pair_loop(xs, lt_m, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        r1 = tail(xs)
        if (al_num_eq(op, 143) and (not (xa_be_x64_ext_try_u16_pair(ins, r1, lt_m) is None))):
            m = xa_be_x64_ext_try_u16_pair(ins, r1, lt_m)
            return xa_be_x64_ext_u16_pair_loop(tail(m), lt_m, append(head(m), acc))
        else:
            return xa_be_x64_ext_u16_pair_loop(r1, lt_m, cons(ins, acc))

# Bitmask of GPRs overwritten by `ins` (65535 for calls/unknown ops so range facts stay conservative).
# local
def xa_be_x64_ext_def_mask(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 20) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 50) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 186) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 190) or al_equal(__xar_case_k, 191) or al_equal(__xar_case_k, 210) or al_equal(__xar_case_k, 211) or al_equal(__xar_case_k, 248):
        return 0
    elif al_equal(__xar_case_k, 17):
        return 2048
    elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 207) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 163) or al_equal(__xar_case_k, 183) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 189) or al_equal(__xar_case_k, 245) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247):
        return al_wrap((1 << (nth(1, ins) & 63)))
    elif al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 140) or al_equal(__xar_case_k, 145):
        return al_wrap((1 << (nth(2, ins) & 63)))
    elif al_equal(__xar_case_k, 52):
        return 4
    elif al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64) or al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66) or al_equal(__xar_case_k, 238):
        return 5
    else:
        return 65535

# Clear bit `r` from a 16-bit GPR mask.
# local
def xa_be_x64_ext_clr(m, r):
    return (m & (65535 ^ al_wrap((1 << (r & 63)))))

# Update straight-line `(u8 . (u16 . lo))` value-range bitmasks across `ins` (reset at labels/calls).
# local
def xa_be_x64_ext_step_u16m(ins, u8, u16, lo):
    op = head(ins)
    if (al_num_eq(op, 0) or al_num_eq(op, 9) or al_num_eq(op, 59) or al_num_eq(op, 60)):
        return [0, 0, 0]
    elif (al_num_eq(op, 38) or al_num_eq(op, 40)):
        b = al_wrap((1 << (head(tail(ins)) & 63)))
        return [(u8 | b), (u16 | b), (lo | b)]
    elif (al_num_eq(op, 31) and numberp(nth(2, ins)) and (nth(2, ins) >= 0) and (nth(2, ins) <= 65535)):
        d = head(tail(ins))
        b = al_wrap((1 << (d & 63)))
        k = nth(2, ins)
        return [
            ((u8 | b) if (k <= 255) else xa_be_x64_ext_clr(u8, d)),
            (u16 | b),
            ((lo | b) if (k <= 60000) else xa_be_x64_ext_clr(lo, d))
        ]
    elif (al_num_eq(op, 34) and
        al_equal(nth(2, ins), 8) and
        (not al_num_eq((u8 & al_wrap((1 << (head(tail(ins)) & 63)))), 0))):
        d = head(tail(ins))
        b = al_wrap((1 << (d & 63)))
        return [xa_be_x64_ext_clr(u8, d), (u16 | b), xa_be_x64_ext_clr(lo, d)]
    elif (al_num_eq(op, 25) and
        (not al_num_eq((u16 & al_wrap((1 << (head(tail(ins)) & 63)))), 0)) and
        (not al_num_eq((u16 & al_wrap((1 << (nth(2, ins) & 63)))), 0))):
        d = head(tail(ins))
        return [xa_be_x64_ext_clr(u8, d), (u16 | al_wrap((1 << (d & 63)))), xa_be_x64_ext_clr(lo, d)]
    elif (al_num_eq(op, 33) and
        al_equal(nth(2, ins), 65535) and
        (not al_num_eq((u16 & al_wrap((1 << (head(tail(ins)) & 63)))), 0))):
        d = head(tail(ins))
        return [xa_be_x64_ext_clr(u8, d), (u16 | al_wrap((1 << (d & 63)))), xa_be_x64_ext_clr(lo, d)]
    elif (al_num_eq(op, 32) and
        numberp(nth(2, ins)) and
        (nth(2, ins) >= 0) and
        (nth(2, ins) <= 65535) and
        (not al_num_eq((u16 & al_wrap((1 << (head(tail(ins)) & 63)))), 0))):
        d = head(tail(ins))
        return [xa_be_x64_ext_clr(u8, d), (u16 | al_wrap((1 << (d & 63)))), xa_be_x64_ext_clr(lo, d)]
    elif al_num_eq(op, 1):
        d = head(tail(ins))
        s = nth(2, ins)
        bd = al_wrap((1 << (d & 63)))
        bs = al_wrap((1 << (s & 63)))
        return [
            (xa_be_x64_ext_clr(u8, d) if al_num_eq((u8 & bs), 0) else (u8 | bd)),
            (xa_be_x64_ext_clr(u16, d) if al_num_eq((u16 & bs), 0) else (u16 | bd)),
            (xa_be_x64_ext_clr(lo, d) if al_num_eq((lo & bs), 0) else (lo | bd))
        ]
    elif (al_num_eq(op, 14) and
        numberp(nth(3, ins)) and
        (nth(3, ins) >= 0) and
        (nth(3, ins) <= 4096) and
        (not al_num_eq((lo & al_wrap((1 << (nth(2, ins) & 63)))), 0))):
        d = head(tail(ins))
        b = al_wrap((1 << (d & 63)))
        return [xa_be_x64_ext_clr(u8, d), (u16 | b), xa_be_x64_ext_clr(lo, d)]
    else:
        km = (65535 ^ xa_be_x64_ext_def_mask(ins))
        return [(u8 & km), (u16 & km), (lo & km)]

# Fold 16-bit byte-swap `(shr v 8) | ((shl v 8) & 0xff00)` into `(1 a v) (138 a) (35 a 16)` when `v` is proven u16.
# local
def xa_be_x64_ext_bs16_loop(xs, lt_m, lrc, u8, u16, lo, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        r1 = tail(xs)
        if (al_num_eq(op, 28) and
            al_num_eq(head(tail(ins)), nth(2, ins)) and
            pairp(r1) and
            (al_num_eq(head(head(r1)), 5) or al_num_eq(head(head(r1)), 6)) and
            al_equal(head(tail(head(r1))), "s") and
            pairp(tail(r1)) and
            al_num_eq(head(head(tail(r1))), 10) and
            al_num_eq(head(tail(head(tail(r1)))), head(tail(ins))) and
            numberp(nth(2, head(tail(r1)))) and
            (nth(2, head(tail(r1))) >= 0) and
            (nth(2, head(tail(r1))) <= 60000) and
            pairp(tail(tail(r1))) and
            (al_num_eq(head(head(tail(tail(r1)))), 5) or al_num_eq(head(head(tail(tail(r1)))), 6)) and
            al_equal(head(tail(head(tail(tail(r1))))), "g")):
            b = al_wrap((1 << (head(tail(ins)) & 63)))
            return xa_be_x64_ext_bs16_loop(tail(tail(tail(r1))), lt_m, lrc, u8, (u16 | b), (lo | b), cons(head(tail(tail(r1))), cons(head(tail(r1)), cons(head(r1), cons(ins, acc)))))
        elif (al_num_eq(op, 10) and
            numberp(nth(2, ins)) and
            (nth(2, ins) >= 65535) and
            (not al_num_eq((u16 & al_wrap((1 << (head(tail(ins)) & 63)))), 0)) and
            pairp(r1) and
            (al_num_eq(head(head(r1)), 5) or al_num_eq(head(head(r1)), 6)) and
            al_equal(head(tail(head(r1))), "a") and
            al_truthy(xa_be_x64_pp_flags_dead_p(tail(r1), 16))):
            return xa_be_x64_ext_bs16_loop(tail(r1), lt_m, lrc, u8, u16, lo, acc)
        elif (al_num_eq(op, 56) and
            (not al_num_eq(head(tail(ins)), nth(2, ins))) and
            (not (xa_be_x64_ext_match_csum_fold(ins, r1, lrc) is None))):
            mf = xa_be_x64_ext_match_csum_fold(ins, r1, lrc)
            res = nth(0, mf)
            oth = nth(1, mf)
            has_cl = nth(4, mf)
            return xa_be_x64_ext_bs16_loop(nth(2, mf), lt_m, lrc, (0 if al_truthy(has_cl) else xa_be_x64_ext_clr(xa_be_x64_ext_clr(u8, res), oth)), (
                al_wrap((1 << (res & 63)))
                if al_truthy(has_cl)
                else (xa_be_x64_ext_clr(u16, oth) | al_wrap((1 << (res & 63))))
            ), (0 if al_truthy(has_cl) else xa_be_x64_ext_clr(xa_be_x64_ext_clr(lo, res), oth)), append(nth(3, mf), acc))
        elif (al_num_eq(op, 1) and
            (not al_num_eq(head(tail(ins)), nth(2, ins))) and
            (not al_num_eq(head(tail(ins)), 4)) and
            (not al_num_eq(head(tail(ins)), 5)) and
            (not al_num_eq((u16 & al_wrap((1 << (nth(2, ins) & 63)))), 0)) and
            pairp(r1) and
            al_equal(head(r1), [35, head(tail(ins)), 8]) and
            pairp(tail(r1)) and
            al_equal(head(tail(r1)), [34, nth(2, ins), 8]) and
            pairp(tail(tail(r1))) and
            al_equal(head(tail(tail(r1))), [31, nth(2, ins), 65280]) and
            pairp(tail(tail(tail(r1)))) and
            al_equal(head(tail(tail(tail(r1)))), [25, head(tail(ins)), nth(2, ins)]) and
            al_truthy(xa_be_x64_pp_overwrites_soon_p(nth(2, ins), tail(tail(tail(tail(r1)))), lt_m, 20)) and
            al_truthy(xa_be_x64_pp_flags_dead_p(tail(tail(tail(tail(r1)))), 16))):
            a = head(tail(ins))
            v = nth(2, ins)
            return xa_be_x64_ext_bs16_loop(tail(tail(tail(tail(r1)))), lt_m, lrc, xa_be_x64_ext_clr(u8, a), (u16 | al_wrap((1 << (a & 63)))), xa_be_x64_ext_clr(lo, a), cons([35, a, 16], cons([138, a], cons([1, a, v], acc))))
        elif (al_num_eq(op, 1) and
            (not al_num_eq(head(tail(ins)), nth(2, ins))) and
            (not al_num_eq(head(tail(ins)), 4)) and
            (not al_num_eq(head(tail(ins)), 5)) and
            (not al_num_eq((u16 & al_wrap((1 << (nth(2, ins) & 63)))), 0)) and
            pairp(r1) and
            al_equal(head(r1), [35, head(tail(ins)), 8]) and
            pairp(tail(r1)) and
            al_num_eq(head(head(tail(r1))), 1) and
            al_num_eq(nth(2, head(tail(r1))), nth(2, ins)) and
            al_truthy((
                lambda a, v, b, r3:
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                xa_be_x64_pp_flags_dead_p(tail(tail(tail(r3))), 16)
                                                                if al_truthy(xa_be_x64_pp_overwrites_soon_p(b, tail(tail(tail(r3))), lt_m, 20))
                                                                else None
                                                            )
                                                            if al_equal(head(tail(tail(r3))), [25, a, b])
                                                            else None
                                                        )
                                                        if pairp(tail(tail(r3)))
                                                        else None
                                                    )
                                                    if al_equal(head(tail(r3)), [31, b, 65280])
                                                    else None
                                                )
                                                if pairp(tail(r3))
                                                else None
                                            )
                                            if al_equal(head(r3), [34, b, 8])
                                            else None
                                        )
                                        if pairp(r3)
                                        else None
                                    )
                                    if (not al_num_eq(b, 5))
                                    else None
                                )
                                if (not al_num_eq(b, 4))
                                else None
                            )
                            if (not al_num_eq(b, v))
                            else None
                        )
                        if (not al_num_eq(b, a))
                        else None
                    )
            )(head(tail(ins)), nth(2, ins), head(tail(head(tail(r1)))), tail(tail(r1))))):
            a = head(tail(ins))
            v = nth(2, ins)
            tail_2 = tail(tail(tail(tail(tail(r1)))))
            return xa_be_x64_ext_bs16_loop(tail_2, lt_m, lrc, xa_be_x64_ext_clr(u8, a), (u16 | al_wrap((1 << (a & 63)))), xa_be_x64_ext_clr(lo, a), cons([35, a, 16], cons([138, a], cons([1, a, v], acc))))
        else:
            st = xa_be_x64_ext_step_u16m(ins, u8, u16, lo)
            return xa_be_x64_ext_bs16_loop(r1, lt_m, lrc, nth(0, st), nth(1, st), nth(2, st), cons(ins, acc))

# Match 4-instruction 16-bit fold step `(1 dst src) (31 dst 65535) (35 src 16) (23 dst src)`; returns `(rev-4 . tail)`.
# local
def xa_be_x64_ext_match_f16(xs, dst, src):
    if (pairp(xs) and
        al_equal(head(xs), [1, dst, src]) and
        pairp(tail(xs)) and
        al_equal(head(tail(xs)), [31, dst, 65535]) and
        pairp(tail(tail(xs))) and
        al_equal(head(tail(tail(xs))), [35, src, 16]) and
        pairp(tail(tail(tail(xs)))) and
        al_equal(head(tail(tail(tail(xs)))), [23, dst, src])):
        return cons(
            [head(tail(tail(tail(xs)))), head(tail(tail(xs))), head(tail(xs)), head(xs)],
            tail(tail(tail(tail(xs))))
        )
    else:
        return None

# Match full 64->16-bit 1's-complement fold `(56 d s) (35 s 32) (23 d s)` + 3x `f16` steps (+ optional `xor 0xffff`
# and single-reference `jne L; mov s, 65535; (0 L)` clamp). Returns `(list res other tail rev has-cl)` or nil.
# local
def xa_be_x64_ext_match_csum_fold(ins, r1, lrc):
    d = head(tail(ins))
    s = nth(2, ins)
    if (not (pairp(r1) and
        al_equal(head(r1), [35, s, 32]) and
        pairp(tail(r1)) and
        al_equal(head(tail(r1)), [23, d, s]))):
        return None
    else:
        p0 = [head(tail(r1)), head(r1), ins]
        m1 = xa_be_x64_ext_match_f16(tail(tail(r1)), s, d)
        if (m1 is None):
            return None
        else:
            m2 = xa_be_x64_ext_match_f16(tail(m1), d, s)
            if (m2 is None):
                return None
            else:
                m3 = xa_be_x64_ext_match_f16(tail(m2), s, d)
                if (m3 is None):
                    return None
                else:
                    acc0 = append(head(m3), append(head(m2), append(head(m1), p0)))
                    t0 = tail(m3)
                    has_x = (pairp(t0) and al_equal(head(t0), [33, s, 65535]))
                    acc1 = (cons(head(t0), acc0) if al_truthy(has_x) else acc0)
                    t1 = (tail(t0) if al_truthy(has_x) else t0)
                    has_cl = (
                        (
                            pairp(t1) and
                            (
                                (al_bool(al_num_eq(head(head(t1)), 5)) or al_bool(al_num_eq(head(head(t1)), 6))) and
                                (
                                    al_equal(head(tail(head(t1))), "ne") and
                                    (
                                        pairp(tail(t1)) and
                                        (
                                            al_equal(head(tail(t1)), [4, s, 65535]) and
                                            (
                                                pairp(tail(tail(t1))) and
                                                (
                                                    al_equal(head(tail(tail(t1))), [0, nth(2, head(t1))]) and
                                                    al_bool(al_num_eq((lrc.get(nth(2, head(t1))) if (nth(2, head(t1)) in lrc) else 0), 1))
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                        if al_truthy(has_x)
                        else None
                    )
                    if al_truthy(has_cl):
                        return [
                            s,
                            d,
                            tail(tail(tail(t1))),
                            cons(head(tail(tail(t1))), cons(head(tail(t1)), cons(head(t1), acc1))),
                            True
                        ]
                    else:
                        return [s, d, t1, acc1, None]

# Fold `(4 m 4294967295)` (`0xffffffff`) followed by 1..2 32-bit zero-extension masks (`(1 d s) (26 d m)` and/or
# `(26 m s2)`) into zero-extending 32-bit `mov r32, r32` (`56`), dropping `(4 m 0xffffffff)` when `m` dies.
# local
def xa_be_x64_ext_try_zext32(ins, r1, lt_m):
    m = head(tail(ins))
    if (al_num_eq(m, 4) or al_num_eq(m, 5) or (not al_equal(nth(2, ins), 4294967295)) or (r1 is None)):
        return None
    else:
        i1 = head(r1)
        r2 = tail(r1)
        if (al_num_eq(head(i1), 1) and
            (not al_num_eq(head(tail(i1)), m)) and
            (not al_num_eq(nth(2, i1), m)) and
            (not al_num_eq(head(tail(i1)), 4)) and
            (not al_num_eq(head(tail(i1)), 5)) and
            pairp(r2) and
            al_num_eq(head(head(r2)), 26) and
            al_num_eq(head(tail(head(r2))), head(tail(i1))) and
            al_num_eq(nth(2, head(r2)), m) and
            al_truthy(xa_be_x64_pp_flags_dead_p(tail(r2), 16))):
            d = head(tail(i1))
            s = nth(2, i1)
            tail_2 = tail(r2)
            p2 = xa_be_x64_ext_scan_zext32_second(m, tail_2, lt_m, 4, None)
            if (not (p2 is None)):
                return cons(xa_append_fast(head(p2), [[56, d, s]]), tail(p2))
            elif al_truthy(xa_be_x64_pp_overwrites_soon_p(m, tail_2, lt_m, 12)):
                return cons([[56, d, s]], tail_2)
            else:
                return None
        elif (al_num_eq(head(i1), 26) and
            al_num_eq(head(tail(i1)), m) and
            (not al_num_eq(nth(2, i1), m)) and
            al_truthy(xa_be_x64_pp_flags_dead_p(r2, 16))):
            return cons([[56, m, nth(2, i1)]], r2)
        else:
            return None

# Scan up to `fuel` `m`-free instructions for `(26 m s2)` (flags dead afterward) to replace with `(56 m s2)`.
# local
def xa_be_x64_ext_scan_zext32_second(m, xs, lt_m, fuel: int, acc):
    if ((xs is None) or (fuel <= 0)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        rest = tail(xs)
        if (al_num_eq(op, 26) and
            al_num_eq(head(tail(ins)), m) and
            (not al_num_eq(nth(2, ins), m)) and
            al_truthy(xa_be_x64_pp_flags_dead_p(rest, 16))):
            return cons(cons([56, m, nth(2, ins)], acc), rest)
        elif ((al_num_eq(op, 35) or
                al_num_eq(op, 34) or
                al_num_eq(op, 36) or
                al_num_eq(op, 11) or
                al_num_eq(op, 12)) and
            (not al_num_eq(head(tail(ins)), m))):
            return xa_be_x64_ext_scan_zext32_second(m, rest, lt_m, al_wrap((fuel - 1)), cons(ins, acc))
        elif ((al_num_eq(op, 23) or
                al_num_eq(op, 24) or
                al_num_eq(op, 25) or
                al_num_eq(op, 27) or
                al_num_eq(op, 1)) and
            (not al_num_eq(head(tail(ins)), m)) and
            (not al_num_eq(nth(2, ins), m))):
            return xa_be_x64_ext_scan_zext32_second(m, rest, lt_m, al_wrap((fuel - 1)), cons(ins, acc))
        else:
            return None

# Fold `(4 m 0xffffffff)` + `and` into `(56 d s)` and drop local duplicate `(22 a b) (5/6 cc trap)` bounds checks.
# local
def xa_be_x64_ext_zext_dup_loop(xs, lt_m, p_a, p_b, p_cc, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        r1 = tail(xs)
        if (al_num_eq(op, 4) and (not (xa_be_x64_ext_try_zext32(ins, r1, lt_m) is None))):
            m = xa_be_x64_ext_try_zext32(ins, r1, lt_m)
            return xa_be_x64_ext_zext_dup_loop(tail(m), lt_m, -1, -1, "", append(head(m), acc))
        elif (al_num_eq(op, 22) and
            pairp(r1) and
            (al_num_eq(head(head(r1)), 5) or al_num_eq(head(head(r1)), 6)) and
            al_truthy(xa_be_x64_sp_trap_lbl_p(nth(2, head(r1)), lt_m))):
            a = head(tail(ins))
            b = nth(2, ins)
            cc = head(tail(head(r1)))
            if (al_num_eq(a, p_a) and
                al_num_eq(b, p_b) and
                al_equal(cc, p_cc) and
                al_truthy(xa_be_x64_pp_flags_dead_p(tail(r1), 16))):
                return xa_be_x64_ext_zext_dup_loop(tail(r1), lt_m, p_a, p_b, p_cc, acc)
            else:
                return xa_be_x64_ext_zext_dup_loop(tail(r1), lt_m, a, b, cc, cons(head(r1), cons(ins, acc)))
        elif (al_num_eq(op, 0) or
            al_num_eq(op, 5) or
            al_num_eq(op, 6) or
            al_num_eq(op, 7) or
            al_num_eq(op, 8) or
            al_num_eq(op, 9) or
            al_num_eq(op, 21) or
            al_num_eq(op, 59) or
            al_num_eq(op, 60)):
            return xa_be_x64_ext_zext_dup_loop(r1, lt_m, -1, -1, "", cons(ins, acc))
        else:
            dm = xa_be_x64_ext_def_mask(ins)
            keep = (
                al_bool((p_a >= 0)) and
                (
                    al_bool(al_num_eq((dm & al_wrap((1 << (p_a & 63)))), 0)) and
                    al_bool(al_num_eq((dm & al_wrap((1 << (p_b & 63)))), 0))
                )
            )
            return xa_be_x64_ext_zext_dup_loop(r1, lt_m, (p_a if al_truthy(keep) else -1), (p_b if al_truthy(keep) else -1), (p_cc if al_truthy(keep) else ""), cons(ins, acc))

# Extended post-liveness micro-peepholes for `single-ret-p` functions (u16-join/pair, lea+mem, bs16, zext32, dup-cmp).
# Fails closed if the function contains any indirect register jump (`op 60`).
def xa_be_x64_pp_ext_pass(ir):
    if ((ir is None) or al_truthy(xa_be_x64_ext_has_indirect_p(ir))):
        return ir
    else:
        lt1 = xa_be_x64_pp_lbl_tails(ir, {})
        lrc1 = xa_be_x64_ext_lbl_refs(ir, {})
        ir1 = xa_be_x64_ext_u16_lea_loop(ir, lt1, lrc1, None)
        lt2 = xa_be_x64_pp_lbl_tails(ir1, {})
        ir2 = xa_be_x64_ext_u16_pair_loop(ir1, lt2, None)
        lt3 = xa_be_x64_pp_lbl_tails(ir2, {})
        lrc3 = xa_be_x64_ext_lbl_refs(ir2, {})
        ir3 = xa_be_x64_ext_bs16_loop(ir2, lt3, lrc3, 0, 0, 0, None)
        lt4 = xa_be_x64_pp_lbl_tails(ir3, {})
        return xa_be_x64_ext_zext_dup_loop(ir3, lt4, -1, -1, "", None)

# Mark every `[rbp+off]` slot touched by non-64-bit, address-taking, or overlapping accesses as ineligible.
# Fails closed (`nil`) if any body op writes `rbp`/`rsp` or reads/escapes `rbp` (5) or `rsp` (4) outside epilogue.
# local
def xa_be_x64_sp_scan_rbp(xs, bad_m, offs_m):
    if (xs is None):
        return cons(bad_m, offs_m)
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 2) and al_num_eq(nth(2, ins), 5)):
            if (al_num_eq(head(tail(ins)), 5) or al_num_eq(head(tail(ins)), 4)):
                return None
            else:
                off = nth(3, ins)
                return xa_be_x64_sp_scan_rbp(tail(xs), (map_put(bad_m, off, True) if ((off >= -8) or (not al_num_eq((off & 7), 0))) else bad_m), map_put(offs_m, off, al_wrap(((offs_m.get(off) if (off in offs_m) else 0) + 1))))
        elif ((al_num_eq(op, 3) or al_num_eq(op, 142)) and al_num_eq(nth(1, ins), 5)):
            if (al_num_eq(op, 3) and (al_num_eq(nth(3, ins), 5) or al_num_eq(nth(3, ins), 4))):
                return None
            else:
                off = nth(2, ins)
                return xa_be_x64_sp_scan_rbp(tail(xs), (map_put(bad_m, off, True) if ((off >= -8) or (not al_num_eq((off & 7), 0))) else bad_m), map_put(offs_m, off, al_wrap(((offs_m.get(off) if (off in offs_m) else 0) + 1))))
        elif (al_equal(ins, [18, 5]) or
            al_equal(ins, [19, 5]) or
            al_equal(ins, [1, 5, 4]) or
            al_equal(ins, [1, 4, 5])):
            return xa_be_x64_sp_scan_rbp(tail(xs), bad_m, offs_m)
        elif (al_truthy(xa_be_x64_sp_mentions_reg_p(ins, 5)) or
            al_truthy(xa_be_x64_sp_mentions_reg_p(ins, 4))):
            return None
        else:
            return xa_be_x64_sp_scan_rbp(tail(xs), bad_m, offs_m)

# True when `ins` uses GPR `r` in any explicit operand position (conservative `t` on unknown ops).
# local
def xa_be_x64_sp_mentions_reg_p(ins, r):
    op = head(ins)
    if (al_num_eq(op, 0) or
        al_num_eq(op, 5) or
        al_num_eq(op, 6) or
        al_num_eq(op, 7) or
        al_num_eq(op, 8) or
        al_num_eq(op, 9) or
        al_num_eq(op, 20) or
        al_num_eq(op, 21) or
        al_num_eq(op, 50) or
        al_num_eq(op, 51) or
        al_num_eq(op, 52) or
        al_num_eq(op, 75) or
        al_num_eq(op, 186) or
        al_num_eq(op, 191)):
        return None
    elif (al_num_eq(op, 1) or
        al_num_eq(op, 2) or
        al_num_eq(op, 14) or
        al_num_eq(op, 22) or
        al_num_eq(op, 23) or
        al_num_eq(op, 24) or
        al_num_eq(op, 25) or
        al_num_eq(op, 26) or
        al_num_eq(op, 27) or
        al_num_eq(op, 28) or
        al_num_eq(op, 29) or
        al_num_eq(op, 30) or
        al_num_eq(op, 37) or
        al_num_eq(op, 38) or
        al_num_eq(op, 56) or
        al_num_eq(op, 69) or
        al_num_eq(op, 77) or
        al_num_eq(op, 78) or
        al_num_eq(op, 135) or
        al_num_eq(op, 139) or
        al_num_eq(op, 143) or
        al_num_eq(op, 245) or
        al_num_eq(op, 163) or
        al_num_eq(op, 189)):
        return (al_bool(al_num_eq(nth(1, ins), r)) or al_bool(al_num_eq(nth(2, ins), r)))
    elif (al_num_eq(op, 3) or
        al_num_eq(op, 39) or
        al_num_eq(op, 72) or
        al_num_eq(op, 73) or
        al_num_eq(op, 74) or
        al_num_eq(op, 136) or
        al_num_eq(op, 144)):
        return (al_bool(al_num_eq(nth(1, ins), r)) or al_bool(al_num_eq(nth(3, ins), r)))
    elif (al_num_eq(op, 4) or
        al_num_eq(op, 10) or
        al_num_eq(op, 11) or
        al_num_eq(op, 12) or
        al_num_eq(op, 13) or
        al_num_eq(op, 15) or
        al_num_eq(op, 16) or
        al_num_eq(op, 18) or
        al_num_eq(op, 19) or
        al_num_eq(op, 31) or
        al_num_eq(op, 32) or
        al_num_eq(op, 33) or
        al_num_eq(op, 34) or
        al_num_eq(op, 35) or
        al_num_eq(op, 36) or
        al_num_eq(op, 57) or
        al_num_eq(op, 58) or
        al_num_eq(op, 61) or
        al_num_eq(op, 62) or
        al_num_eq(op, 63) or
        al_num_eq(op, 64) or
        al_num_eq(op, 65) or
        al_num_eq(op, 66) or
        al_num_eq(op, 238) or
        al_num_eq(op, 67) or
        al_num_eq(op, 70) or
        al_num_eq(op, 137) or
        al_num_eq(op, 138) or
        al_num_eq(op, 207) or
        al_num_eq(op, 141) or
        al_num_eq(op, 142) or
        al_num_eq(op, 183)):
        return al_bool(al_num_eq(nth(1, ins), r))
    elif (al_num_eq(op, 40) or
        al_num_eq(op, 41) or
        al_num_eq(op, 42) or
        al_num_eq(op, 43) or
        al_num_eq(op, 44) or
        al_num_eq(op, 45) or
        al_num_eq(op, 120) or
        al_num_eq(op, 148) or
        al_num_eq(op, 187) or
        al_num_eq(op, 188) or
        al_num_eq(op, 190) or
        al_num_eq(op, 246) or
        al_num_eq(op, 247) or
        al_num_eq(op, 248)):
        return (
            al_bool(al_num_eq(nth(1, ins), r)) or
            (al_bool(al_num_eq(nth(2, ins), r)) or al_bool(al_num_eq(nth(3, ins), r)))
        )
    elif (al_num_eq(op, 76) or al_num_eq(op, 145)):
        return (al_bool(al_num_eq(nth(2, ins), r)) or al_bool(al_num_eq(nth(3, ins), r)))
    elif (al_num_eq(op, 17) or al_num_eq(op, 140)):
        return al_bool(al_num_eq(nth(2, ins), r))
    else:
        return True

# Index instructions into a vector and map each local label `(0 L)` to its vector index.
# local
def xa_be_x64_sp_index_ir(xs, idx, lbl_m, acc):
    if (xs is None):
        return cons(vec(*reverse(acc)), lbl_m)
    else:
        ins = head(xs)
        lm1 = (map_put(lbl_m, nth(1, ins), idx) if al_num_eq(head(ins), 0) else lbl_m)
        return xa_be_x64_sp_index_ir(tail(xs), al_wrap((idx + 1)), lm1, cons(ins, acc))

# Count definitions of each callee-saved GPR (`3, 12, 13, 14, 15`) across `v` (outside prologue/epilogue saves and direct calls).
# local
def xa_be_x64_sp_cs_defs(v, i, n, save_off_m, cnt_m, idx_m):
    if (i >= n):
        return cons(cnt_m, idx_m)
    else:
        ins = al_vec_ref(v, i)
        op = head(ins)
        if (al_num_eq(op, 9) or
            (al_num_eq(op, 2) and al_num_eq(nth(2, ins), 5) and (nth(3, ins) in save_off_m))):
            return xa_be_x64_sp_cs_defs(v, al_wrap((i + 1)), n, save_off_m, cnt_m, idx_m)
        else:
            dm = (xa_be_x64_ext_def_mask(ins) & 61448)
            if al_num_eq(dm, 0):
                return xa_be_x64_sp_cs_defs(v, al_wrap((i + 1)), n, save_off_m, cnt_m, idx_m)
            else:
                c1 = xa_be_x64_sp_add_cs_bits(dm, cnt_m, [3, 12, 13, 14, 15])
                ix1 = xa_be_x64_sp_set_cs_idx(dm, i, idx_m, [3, 12, 13, 14, 15])
                return xa_be_x64_sp_cs_defs(v, al_wrap((i + 1)), n, save_off_m, c1, ix1)

# Increment def counts for callee-saved regs set in bitmask `dm`.
# local
def xa_be_x64_sp_add_cs_bits(dm, m, rs):
    if (rs is None):
        return m
    else:
        r = head(rs)
        return xa_be_x64_sp_add_cs_bits(dm, (
            m
            if al_num_eq((dm & al_wrap((1 << (r & 63)))), 0)
            else map_put(m, r, al_wrap(((m.get(r) if (r in m) else 0) + 1)))
        ), tail(rs))

# Record instruction index `i` for callee-saved regs set in bitmask `dm`.
# local
def xa_be_x64_sp_set_cs_idx(dm, i, m, rs):
    if (rs is None):
        return m
    else:
        r = head(rs)
        return xa_be_x64_sp_set_cs_idx(dm, i, (m if al_num_eq((dm & al_wrap((1 << (r & 63)))), 0) else map_put(m, r, i)), tail(rs))

# Exact 2-state `(idx . dirty)` BFS from `store-idx + 1` proving zero writes to callee-saved reg `xreg` occur on
# any CFG path from `store-idx` to any load `(2 _ 5 off)` (stopping at re-definition `store-idx`, `ret`, or traps).
# local
def xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, work, vis):
    if (work is None):
        return True
    else:
        st = head(work)
        i = head(st)
        dirty = tail(st)
        key = (al_wrap((i << 1)) | dirty)
        rest = tail(work)
        if ((i < 0) or (i >= n) or al_num_eq(i, store_idx) or (key in vis)):
            return xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, rest, vis)
        else:
            vis1 = map_put(vis, key, True)
            ins = al_vec_ref(v, i)
            op = head(ins)
            if (al_num_eq(dirty, 1) and
                al_num_eq(op, 2) and
                al_num_eq(nth(2, ins), 5) and
                al_num_eq(nth(3, ins), off)):
                return None
            elif (al_num_eq(op, 60) or
                al_num_eq(op, 59) or
                al_num_eq(op, 46) or
                al_num_eq(op, 47) or
                al_num_eq(op, 48) or
                al_num_eq(op, 49)):
                return None
            elif al_num_eq(op, 21):
                return xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, rest, vis1)
            elif ((al_num_eq(op, 7) or al_num_eq(op, 8)) and al_truthy(xa_be_x64_noreturn_rt_p(nth(1, ins)))):
                return xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, rest, vis1)
            elif (al_num_eq(op, 9) and al_truthy(xa_be_x64_noreturn_rt_p(nth(1, ins)))):
                return xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, rest, vis1)
            elif (al_num_eq(op, 7) or al_num_eq(op, 8)):
                tgt = (lbl_m.get(nth(1, ins)) if (nth(1, ins) in lbl_m) else -1)
                if (tgt < 0):
                    return None
                else:
                    return xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, cons(cons(tgt, dirty), rest), vis1)
            elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
                tgt = nth(2, ins)
                if al_truthy(xa_be_x64_noreturn_rt_p(tgt)):
                    return xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, cons(cons(al_wrap((i + 1)), dirty), rest), vis1)
                elif (tgt in lbl_m):
                    return xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, cons(cons(lbl_m.get(tgt), dirty), cons(cons(al_wrap((i + 1)), dirty), rest)), vis1)
                else:
                    return None
            else:
                writes_x = (
                    al_bool((not al_num_eq(op, 9))) and
                    al_bool((not al_num_eq((xa_be_x64_ext_def_mask(ins) & al_wrap((1 << (xreg & 63)))), 0)))
                )
                d1 = (1 if al_truthy(writes_x) else dirty)
                return xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, cons(cons(al_wrap((i + 1)), d1), rest), vis1)

# Inspect spill slot `off` in body vector `v`: returns `(list kind store-idx base-r x-r disp)` where `kind` is
# `'remat` (delete store, emit `lea disp(base-r, x-r, 1)`) or `'fold` (fold `base-r` into store), or nil.
# local
def xa_be_x64_sp_check_add_slot(v, n, lbl_m, lt_m, off, cs_cnt, cs_idx):
    st = xa_be_x64_sp_scan_slot_uses(v, 0, n, lt_m, off, -1, 0, -1, 0)
    if ((st is None) or (not al_num_eq(nth(1, st), 1)) or (nth(3, st) <= 0) or (nth(2, st) < 0)):
        return None
    else:
        sidx = nth(0, st)
        base_r = nth(2, st)
        if ((sidx <= 0) or
            (not al_num_eq((cs_cnt.get(base_r) if (base_r in cs_cnt) else 0), 1)) or
            (cs_idx.get(base_r) >= sidx)):
            return None
        else:
            sins = al_vec_ref(v, sidx)
            pins = al_vec_ref(v, al_wrap((sidx - 1)))
            if (not (al_num_eq(head(sins), 3) and
                al_num_eq(nth(1, sins), 5) and
                al_num_eq(nth(2, sins), off) and
                al_num_eq(head(pins), 14) and
                al_num_eq(head(tail(pins)), nth(3, sins)) and
                (not al_num_eq(nth(2, pins), 4)) and
                (not al_num_eq(nth(2, pins), 5)) and
                (not al_num_eq(nth(2, pins), base_r)) and
                (not al_num_eq(head(tail(pins)), 4)) and
                (not al_num_eq(head(tail(pins)), 5)) and
                al_truthy(xa_be_x64_i32_fits(nth(3, pins))) and
                al_truthy(xa_be_x64_pp_overwrites_soon_p(
                    nth(3, sins),
                    xa_be_x64_sp_vec_tail(v, al_wrap((sidx + 1)), n, None),
                    lt_m,
                    32
                )))):
                return None
            else:
                xr = nth(2, pins)
                disp = nth(3, pins)
                if ((al_num_eq(xr, 3) or
                        al_num_eq(xr, 12) or
                        al_num_eq(xr, 13) or
                        al_num_eq(xr, 14) or
                        al_num_eq(xr, 15)) and
                    al_truthy(xa_be_x64_sp_x_clean_p(v, n, lbl_m, sidx, off, xr, [cons(al_wrap((sidx + 1)), 0)], {}))):
                    return [sym("remat"), sidx, base_r, xr, disp]
                elif (nth(3, st) >= 2):
                    return [sym("fold"), sidx, base_r, xr, disp]
                else:
                    return None

# Build a short tail list of up to 40 instructions from `v` starting at `i` for dead-register/flag checks.
# local
def xa_be_x64_sp_vec_tail(v, i, n, acc):
    if ((i >= n) or (xa_list_len(acc) >= 40)):
        return reverse(acc)
    else:
        return xa_be_x64_sp_vec_tail(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), acc))

# Scan all stores and loads of `[rbp+off]` in `v`, verifying every load is `(2 d 5 off) (23 d B)` with same `B`.
# local
def xa_be_x64_sp_scan_slot_uses(v, i, n, lt_m, off, sidx, scnt, base_r, lcnt):
    if (i >= n):
        return [sidx, scnt, base_r, lcnt]
    else:
        ins = al_vec_ref(v, i)
        op = head(ins)
        if (al_num_eq(op, 3) and al_num_eq(nth(1, ins), 5) and al_num_eq(nth(2, ins), off)):
            return xa_be_x64_sp_scan_slot_uses(v, al_wrap((i + 1)), n, lt_m, off, i, al_wrap((scnt + 1)), base_r, lcnt)
        elif (al_num_eq(op, 142) and al_num_eq(nth(1, ins), 5) and al_num_eq(nth(2, ins), off)):
            return None
        elif (al_num_eq(op, 2) and al_num_eq(nth(2, ins), 5) and al_num_eq(nth(3, ins), off)):
            if (al_wrap((i + 1)) >= n):
                return None
            else:
                nxt = al_vec_ref(v, al_wrap((i + 1)))
                d = head(tail(ins))
                b = nth(2, nxt)
                if (al_num_eq(head(nxt), 23) and
                    al_num_eq(head(tail(nxt)), d) and
                    (not al_num_eq(b, d)) and
                    (al_num_eq(b, 3) or
                        al_num_eq(b, 12) or
                        al_num_eq(b, 13) or
                        al_num_eq(b, 14) or
                        al_num_eq(b, 15)) and
                    ((base_r < 0) or al_num_eq(base_r, b)) and
                    al_truthy(xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(v, al_wrap((i + 2)), n, None), 40))):
                    return xa_be_x64_sp_scan_slot_uses(v, al_wrap((i + 2)), n, lt_m, off, sidx, scnt, b, al_wrap((lcnt + 1)))
                else:
                    return None
        else:
            return xa_be_x64_sp_scan_slot_uses(v, al_wrap((i + 1)), n, lt_m, off, sidx, scnt, base_r, lcnt)

# Collect eligible `'remat` / `'fold` plans across candidate spill offsets `ks` (`off -> plan`).
# local
def xa_be_x64_sp_collect_add_plans(ks, bad_m, cs_floor, v, n, lbl_m, lt_m, cs_cnt, cs_idx, acc):
    if (ks is None):
        return acc
    else:
        off = head(ks)
        if ((off >= cs_floor) or (off in bad_m)):
            return xa_be_x64_sp_collect_add_plans(tail(ks), bad_m, cs_floor, v, n, lbl_m, lt_m, cs_cnt, cs_idx, acc)
        else:
            pl = xa_be_x64_sp_check_add_slot(v, n, lbl_m, lt_m, off, cs_cnt, cs_idx)
            return xa_be_x64_sp_collect_add_plans(tail(ks), bad_m, cs_floor, v, n, lbl_m, lt_m, cs_cnt, cs_idx, (acc if (pl is None) else map_put(acc, off, pl)))

# Apply `'remat` and `'fold` plans (`off -> (list kind sidx base-r xr disp)`) to `v`, returning rewritten IR list.
# local
def xa_be_x64_sp_apply_add_plans(v, i, n, plans, sidx_m, acc):
    if (i >= n):
        return reverse(acc)
    else:
        ins = al_vec_ref(v, i)
        op = head(ins)
        if (al_wrap((i + 1)) in sidx_m):
            pl = sidx_m.get(al_wrap((i + 1)))
            kind = nth(0, pl)
            sins = al_vec_ref(v, al_wrap((i + 1)))
            if al_eq(kind, sym("remat")):
                return xa_be_x64_sp_apply_add_plans(v, al_wrap((i + 2)), n, plans, sidx_m, acc)
            else:
                return xa_be_x64_sp_apply_add_plans(v, al_wrap((i + 2)), n, plans, sidx_m, cons(sins, cons([148, head(tail(ins)), nth(2, pl), nth(3, pl), 0, nth(4, pl)], acc)))
        elif (al_num_eq(op, 2) and al_num_eq(nth(2, ins), 5) and (nth(3, ins) in plans)):
            pl = plans.get(nth(3, ins))
            kind = nth(0, pl)
            d = head(tail(ins))
            if al_eq(kind, sym("remat")):
                return xa_be_x64_sp_apply_add_plans(v, al_wrap((i + 2)), n, plans, sidx_m, cons([148, d, nth(2, pl), nth(3, pl), 0, nth(4, pl)], acc))
            else:
                return xa_be_x64_sp_apply_add_plans(v, al_wrap((i + 2)), n, plans, sidx_m, cons(ins, acc))
        else:
            return xa_be_x64_sp_apply_add_plans(v, al_wrap((i + 1)), n, plans, sidx_m, cons(ins, acc))

# Index `plans` by `sidx -> plan` for O(1) lookup at `(sidx - 1)`.
# local
def xa_be_x64_sp_plans_by_sidx(ks, plans, acc):
    if (ks is None):
        return acc
    else:
        pl = plans.get(head(ks))
        return xa_be_x64_sp_plans_by_sidx(tail(ks), plans, map_put(acc, nth(1, pl), pl))

# Rematerialize or base-fold single-def `[rbp+off]` spills whose every load immediately adds an entry-constant GPR.
# local
def xa_be_x64_remat_add_spills(ir):
    sp = xa_be_x64_fcs_split_pro(ir, None)
    if (sp is None):
        return ir
    else:
        saves = nth(1, sp)
        sm = xa_be_x64_fcs_save_maps(saves, {}, {})
        cs_floor = xa_be_x64_sp_min_off(saves, -8)
        scan = xa_be_x64_sp_scan_rbp(nth(2, sp), {}, {})
        if (scan is None):
            return ir
        else:
            ix = xa_be_x64_sp_index_ir(nth(2, sp), 0, {}, None)
            v = head(ix)
            lbl_m = tail(ix)
            n = al_len(v)
            lt_m = xa_be_x64_pp_lbl_tails(nth(2, sp), {})
            cd = xa_be_x64_sp_cs_defs(v, 0, n, tail(sm), {}, {})
            plans = xa_be_x64_sp_collect_add_plans(map_keys(tail(scan)), head(scan), cs_floor, v, n, lbl_m, lt_m, head(cd), tail(cd), {})
            if al_num_eq(al_len(plans), 0):
                return ir
            else:
                sidx_m = xa_be_x64_sp_plans_by_sidx(map_keys(plans), plans, {})
                nb = xa_be_x64_sp_apply_add_plans(v, 0, n, plans, sidx_m, None)
                return xa_rev_prepend(nth(0, sp), nb)

# Minimum negative rbp offset among prologue `saves`, or `cur` when empty.
# local
def xa_be_x64_sp_min_off(saves, cur):
    if (saves is None):
        return cur
    else:
        o = head(head(saves))
        return xa_be_x64_sp_min_off(tail(saves), (o if (o < cur) else cur))

# Extract `(hdr . sub-k)` from reversed prologue prefix `pro-rev`, or nil when not an NHR `sub rsp, K` prologue.
# local
def xa_be_x64_sp_pro_nhr_info(pro_rev, hdr, sub_k):
    if (pro_rev is None):
        if (numberp(hdr) and al_num_eq((hdr & -256), 1515870720) and numberp(sub_k) and (sub_k >= 48)):
            return cons(hdr, sub_k)
        else:
            return None
    else:
        ins = head(pro_rev)
        op = head(ins)
        if al_num_eq(op, 20):
            return xa_be_x64_sp_pro_nhr_info(tail(pro_rev), nth(1, ins), sub_k)
        elif (al_num_eq(op, 12) and al_num_eq(nth(1, ins), 4) and numberp(nth(2, ins))):
            return xa_be_x64_sp_pro_nhr_info(tail(pro_rev), hdr, nth(2, ins))
        else:
            return xa_be_x64_sp_pro_nhr_info(tail(pro_rev), hdr, sub_k)

# Verify every `(21)` (`ret`) in framed body `xs` is directly preceded by `(1 4 5) (19 5)`, with zero indirect jumps
# (`op 60`) and zero external non-noreturn `op 7`/`8` tail-jumps.
# local
def xa_be_x64_sp_all_framed_rets_p(xs, lbl_m, prev2, prev1):
    if (xs is None):
        return True
    else:
        ins = head(xs)
        op = head(ins)
        if al_num_eq(op, 60):
            return None
        elif ((al_num_eq(op, 7) or al_num_eq(op, 8)) and
            (not (nth(1, ins) in lbl_m)) and
            (not al_truthy(xa_be_x64_noreturn_rt_p(nth(1, ins))))):
            return None
        elif (al_num_eq(op, 21) and (not (al_equal(prev2, [1, 4, 5]) and al_equal(prev1, [19, 5])))):
            return None
        else:
            return xa_be_x64_sp_all_framed_rets_p(tail(xs), lbl_m, prev1, ins)

# BFS from index 0 proving zero load `(2 _ 5 off)` is reachable before a store `(3/142 5 off _)`.
# Fails closed on indirect control flow (`op 59`/`60`) or inline data (`46..49`).
# local
def xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, work, vis):
    if (work is None):
        return True
    else:
        i = head(work)
        rest = tail(work)
        if ((i < 0) or (i >= n) or (i in vis)):
            return xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, rest, vis)
        else:
            vis1 = map_put(vis, i, True)
            ins = al_vec_ref(v, i)
            op = head(ins)
            if (al_num_eq(op, 2) and al_num_eq(nth(2, ins), 5) and al_num_eq(nth(3, ins), off)):
                return None
            elif (al_num_eq(op, 60) or
                al_num_eq(op, 59) or
                al_num_eq(op, 46) or
                al_num_eq(op, 47) or
                al_num_eq(op, 48) or
                al_num_eq(op, 49)):
                return None
            elif ((al_num_eq(op, 3) or al_num_eq(op, 142)) and
                al_num_eq(nth(1, ins), 5) and
                al_num_eq(nth(2, ins), off)):
                return xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, rest, vis1)
            elif al_num_eq(op, 21):
                return xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, rest, vis1)
            elif ((al_num_eq(op, 7) or al_num_eq(op, 8) or al_num_eq(op, 9)) and
                al_truthy(xa_be_x64_noreturn_rt_p(nth(1, ins)))):
                return xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, rest, vis1)
            elif (al_num_eq(op, 7) or al_num_eq(op, 8)):
                tgt = (lbl_m.get(nth(1, ins)) if (nth(1, ins) in lbl_m) else -1)
                if (tgt < 0):
                    return None
                else:
                    return xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, cons(tgt, rest), vis1)
            elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
                tgt = nth(2, ins)
                if al_truthy(xa_be_x64_noreturn_rt_p(tgt)):
                    return xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, cons(al_wrap((i + 1)), rest), vis1)
                elif (tgt in lbl_m):
                    return xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, cons(lbl_m.get(tgt), cons(al_wrap((i + 1)), rest)), vis1)
                else:
                    return None
            else:
                return xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, cons(al_wrap((i + 1)), rest), vis1)

# First unused 8-byte save slot in `(-16 -24 -32 -40 -48)` absent from `used-offs` and within `sub-k`.
# local
def xa_be_x64_sp_free_save_slot(cands, used_offs, min_off):
    if (cands is None):
        return None
    elif ((head(cands) >= min_off) and (not (head(cands) in used_offs))):
        return head(cands)
    else:
        return xa_be_x64_sp_free_save_slot(tail(cands), used_offs, min_off)

# Pick the highest-access clean spill slot `off < -48` with `>= 4` accesses and def-before-use proven.
# local
def xa_be_x64_sp_pick_hot_slot(ks, bad_m, offs_m, v, n, lbl_m, best_off, best_cnt):
    if (ks is None):
        return best_off
    else:
        off = head(ks)
        cnt = offs_m.get(off)
        if ((off < -48) and
            (not (off in bad_m)) and
            (cnt >= 4) and
            (cnt > best_cnt) and
            al_truthy(xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, [0], {}))):
            return xa_be_x64_sp_pick_hot_slot(tail(ks), bad_m, offs_m, v, n, lbl_m, off, cnt)
        else:
            return xa_be_x64_sp_pick_hot_slot(tail(ks), bad_m, offs_m, v, n, lbl_m, best_off, best_cnt)

# Rewrite body replacing `[rbp+off]` accesses with free callee-saved GPR `reg` and inserting `(2 reg 5 save-off)`
# before every `(1 4 5) (19 5) (21)` epilogue.
# local
def xa_be_x64_sp_rewrite_body(xs, off, reg, save_off, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        if (al_equal(ins, [1, 4, 5]) and
            pairp(tail(xs)) and
            al_equal(head(tail(xs)), [19, 5]) and
            pairp(tail(tail(xs))) and
            al_equal(head(tail(tail(xs))), [21])):
            return xa_be_x64_sp_rewrite_body(tail(tail(tail(xs))), off, reg, save_off, cons([21], cons([19, 5], cons([1, 4, 5], cons([2, reg, 5, save_off], acc)))))
        elif (al_num_eq(op, 2) and al_num_eq(nth(2, ins), 5) and al_num_eq(nth(3, ins), off)):
            d = head(tail(ins))
            return xa_be_x64_sp_rewrite_body(tail(xs), off, reg, save_off, (acc if al_num_eq(d, reg) else cons([1, d, reg], acc)))
        elif (al_num_eq(op, 3) and al_num_eq(nth(1, ins), 5) and al_num_eq(nth(2, ins), off)):
            s = nth(3, ins)
            return xa_be_x64_sp_rewrite_body(tail(xs), off, reg, save_off, (acc if al_num_eq(s, reg) else cons([1, reg, s], acc)))
        elif (al_num_eq(op, 142) and al_num_eq(nth(1, ins), 5) and al_num_eq(nth(2, ins), off)):
            k = nth(3, ins)
            return xa_be_x64_sp_rewrite_body(tail(xs), off, reg, save_off, cons(
                (
                    [163, reg, reg]
                    if (al_equal(k, 0) and al_truthy(xa_be_x64_pp_flags_dead_p(tail(xs), 16)))
                    else [4, reg, k]
                ),
                acc
            ))
        else:
            return xa_be_x64_sp_rewrite_body(tail(xs), off, reg, save_off, cons(ins, acc))

# Patch reversed prologue prefix updating `(20 hdr)` to `new-hdr` and appending `(3 5 save-off reg)`.
# local
def xa_be_x64_sp_patch_pro(pro_rev, new_hdr, save_off, reg, acc):
    if (pro_rev is None):
        return cons([3, 5, save_off, reg], reverse(acc))
    else:
        ins = head(pro_rev)
        return xa_be_x64_sp_patch_pro(tail(pro_rev), new_hdr, save_off, reg, cons(([20, new_hdr] if al_num_eq(head(ins), 20) else ins), acc))

# Map GPR id in `{3, 12, 13, 14, 15}` to its NHR name string.
# local
def xa_be_x64_sp_cs_name(r):
    if al_num_eq(r, 3):
        return "rbx"
    elif al_num_eq(r, 12):
        return "r12"
    elif al_num_eq(r, 13):
        return "r13"
    elif al_num_eq(r, 14):
        return "r14"
    elif al_num_eq(r, 15):
        return "r15"
    else:
        return None

# Convert prologue `(off . r)` saves plus `(save-off . reg)` to `(reg-name . off)` pairs for `xa-be-x64-nhr-hdr-tag`.
# local
def xa_be_x64_sp_saves_to_named(saves, acc):
    if (saves is None):
        return acc
    else:
        sv = head(saves)
        return xa_be_x64_sp_saves_to_named(tail(saves), cons(cons(xa_be_x64_sp_cs_name(tail(sv)), head(sv)), acc))

# Cleanup immediate register copies introduced by spill promotion into `reg` (e.g. `mov reg, r11; mov [b+d], r11`).
# local
def xa_be_x64_sp_cleanup_reg(xs, reg, lt_m, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        r1 = tail(xs)
        if (al_num_eq(op, 2) and
            (not al_num_eq(head(tail(ins)), reg)) and
            (not al_num_eq(head(tail(ins)), 4)) and
            (not al_num_eq(head(tail(ins)), 5)) and
            pairp(r1) and
            al_equal(head(r1), [1, reg, head(tail(ins))]) and
            al_truthy(xa_be_x64_pp_overwrites_soon_p(head(tail(ins)), tail(r1), lt_m, 12))):
            return xa_be_x64_sp_cleanup_reg(tail(r1), reg, lt_m, cons([2, reg, nth(2, ins), nth(3, ins)], acc))
        elif (al_equal(ins, [1, 11, reg]) and
            pairp(r1) and
            al_num_eq(head(head(r1)), 3) and
            al_num_eq(nth(3, head(r1)), 11) and
            (not al_num_eq(nth(1, head(r1)), 11)) and
            al_truthy(xa_be_x64_pp_overwrites_soon_p(11, tail(r1), lt_m, 12))):
            return xa_be_x64_sp_cleanup_reg(tail(r1), reg, lt_m, cons([3, nth(1, head(r1)), nth(2, head(r1)), reg], acc))
        elif (al_num_eq(op, 1) and
            al_num_eq(nth(2, ins), reg) and
            (not al_num_eq(head(tail(ins)), reg)) and
            (not al_num_eq(head(tail(ins)), 4)) and
            (not al_num_eq(head(tail(ins)), 5)) and
            pairp(r1) and
            (al_num_eq(head(head(r1)), 23) or al_num_eq(head(head(r1)), 11)) and
            al_num_eq(head(tail(head(r1))), head(tail(ins))) and
            (al_num_eq(head(head(r1)), 11) or (not al_num_eq(nth(2, head(r1)), head(tail(ins))))) and
            pairp(tail(r1)) and
            al_equal(head(tail(r1)), [1, reg, head(tail(ins))]) and
            al_truthy(xa_be_x64_pp_overwrites_soon_p(head(tail(ins)), tail(tail(r1)), lt_m, 12))):
            return xa_be_x64_sp_cleanup_reg(tail(tail(r1)), reg, lt_m, cons([head(head(r1)), reg, nth(2, head(r1))], acc))
        else:
            return xa_be_x64_sp_cleanup_reg(r1, reg, lt_m, cons(ins, acc))

# Find the first completely unused callee-saved GPR in `cands` absent from `used-mask`.
# local
def xa_be_x64_sp_find_free_cs(cands, used_mask):
    if (cands is None):
        return None
    elif al_num_eq((used_mask & al_wrap((1 << (head(cands) & 63)))), 0):
        return head(cands)
    else:
        return xa_be_x64_sp_find_free_cs(tail(cands), used_mask)

# Collect bitmask of callee-saved GPRs referenced in framed body `xs` (ignoring frame-pointer push/pop/mov).
# local
def xa_be_x64_sp_used_cs_mask(xs, acc):
    if (xs is None):
        return acc
    else:
        ins = head(xs)
        if (al_equal(ins, [18, 5]) or
            al_equal(ins, [19, 5]) or
            al_equal(ins, [1, 5, 4]) or
            al_equal(ins, [1, 4, 5]) or
            al_num_eq(head(ins), 20)):
            return xa_be_x64_sp_used_cs_mask(tail(xs), acc)
        else:
            return xa_be_x64_sp_used_cs_mask(tail(xs), (acc | xa_be_x64_crf_ins_cs_mask(ins)))

# Collect bitmask of callee-saved GPRs already saved in prologue `saves` (`(off . reg)` pairs).
# local
def xa_be_x64_sp_saves_mask(saves, acc):
    if (saves is None):
        return acc
    else:
        return xa_be_x64_sp_saves_mask(tail(saves), (acc | al_wrap((1 << (tail(head(saves)) & 63)))))

# Promote the hottest clean def-before-use `[rbp+off]` spill slot into a completely unused NHR callee-saved GPR.
# local
def xa_be_x64_promote_one_spill(ir):
    sp = xa_be_x64_fcs_split_pro(ir, None)
    if (sp is None):
        return ir
    else:
        pro_rev = nth(0, sp)
        saves = nth(1, sp)
        body = nth(2, sp)
        nhr_info = xa_be_x64_sp_pro_nhr_info(pro_rev, None, None)
        ix = xa_be_x64_sp_index_ir(body, 0, {}, None)
        if ((nhr_info is None) or
            (not al_truthy(xa_be_x64_sp_all_framed_rets_p(body, tail(ix), None, None)))):
            return ir
        else:
            used_cs = xa_be_x64_sp_used_cs_mask(body, xa_be_x64_sp_saves_mask(saves, 0))
            free_r = xa_be_x64_sp_find_free_cs([13, 12, 3, 14, 15], used_cs)
            if (free_r is None):
                return ir
            else:
                scan = xa_be_x64_sp_scan_rbp(body, {}, {})
                if (scan is None):
                    return ir
                else:
                    sm = xa_be_x64_fcs_save_maps(saves, {}, {})
                    used_offs = xa_be_x64_sp_merge_keys(map_keys(tail(scan)), tail(sm))
                    save_off = xa_be_x64_sp_free_save_slot([-16, -24, -32, -40, -48], used_offs, al_wrap((-8 - tail(nhr_info))))
                    if (save_off is None):
                        return ir
                    else:
                        hot_off = xa_be_x64_sp_pick_hot_slot(map_keys(tail(scan)), head(scan), tail(scan), head(ix), al_len(head(ix)), tail(ix), None, 0)
                        if (hot_off is None):
                            return ir
                        else:
                            nsaves = cons(cons(save_off, free_r), saves)
                            new_hdr = xa_be_x64_nhr_hdr_tag(xa_be_x64_sp_saves_to_named(nsaves, None))
                            npro_rev = xa_be_x64_sp_patch_pro(pro_rev, new_hdr, save_off, free_r, None)
                            nb0 = xa_be_x64_sp_rewrite_body(body, hot_off, free_r, save_off, None)
                            nb1 = xa_be_x64_sp_cleanup_reg(nb0, free_r, xa_be_x64_pp_lbl_tails(nb0, {}), None)
                            return xa_rev_prepend(npro_rev, nb1)

# Insert every key of list `ks` into map `m` with value `t`.
# local
def xa_be_x64_sp_merge_keys(ks, m):
    if (ks is None):
        return m
    else:
        return xa_be_x64_sp_merge_keys(tail(ks), map_put(m, head(ks), True))

# Maximum numeric local label in `xs` (used to mint guaranteed-fresh local labels without `cmod`).
# local
def xa_be_x64_sp_max_lbl(xs, cur):
    if (xs is None):
        return cur
    else:
        ins = head(xs)
        return xa_be_x64_sp_max_lbl(tail(xs), (
            nth(1, ins)
            if (al_num_eq(head(ins), 0) and numberp(nth(1, ins)) and (nth(1, ins) > cur))
            else cur
        ))

# True when `xs` starts with a straight-line noreturn trap jump/call `(5/6 "ne" L_trap)` where `L_trap` jumps
# directly to a noreturn runtime trap (`rt_prim_oob`, etc.).
# local
def xa_be_x64_sp_trap_lbl_p(lbl, lt_m):
    if al_truthy(xa_be_x64_noreturn_rt_p(lbl)):
        return True
    elif (not (lbl in lt_m)):
        return None
    else:
        tail_2 = lt_m.get(lbl)
        return (
            (
                xa_be_x64_noreturn_rt_p(nth(1, head(tail_2)))
                if (al_num_eq(head(head(tail_2)), 7) or al_num_eq(head(head(tail_2)), 9))
                else None
            )
            if pairp(tail_2)
            else None
        )

# Bitmask of callee-saved GPRs in `rs` whose total non-epilogue def count in `cs-cnt` is exactly 1.
# local
def xa_be_x64_sp_single_cs_mask(cs_cnt, rs, acc):
    if (rs is None):
        return acc
    else:
        r = head(rs)
        return xa_be_x64_sp_single_cs_mask(cs_cnt, tail(rs), ((acc | al_wrap((1 << (r & 63)))) if ((r in cs_cnt) and al_num_eq(cs_cnt.get(r), 1)) else acc))

# Collect `(cs . mask)` alignment checks `(13 r K) (5/6 "ne" L_trap)` proven in the straight-line entry block
# ONLY after `cs`'s unique def (`single-m`) has already executed (`seen-def`), or via an unmodified `src -> cs` copy.
# local
def xa_be_x64_sp_entry_tests(xs, lt_m, single_m, seen_def, src_of_cs, acc):
    if (xs is None):
        return acc
    else:
        ins = head(xs)
        op = head(ins)
        r1 = tail(xs)
        if al_num_eq(op, 0):
            return acc
        elif (al_num_eq(op, 1) and
            (not al_num_eq(head(tail(ins)), nth(2, ins))) and
            (not al_num_eq((single_m & al_wrap((1 << (head(tail(ins)) & 63)))), 0))):
            cs = head(tail(ins))
            src = nth(2, ins)
            cb = al_wrap((1 << (cs & 63)))
            sm1 = map_put(xa_be_x64_sp_drop_src_map(map_keys(src_of_cs), cb, src_of_cs), src, cs)
            return xa_be_x64_sp_entry_tests(r1, lt_m, single_m, (seen_def | cb), sm1, acc)
        elif (al_num_eq(op, 13) and
            numberp(nth(2, ins)) and
            pairp(r1) and
            (al_num_eq(head(head(r1)), 5) or al_num_eq(head(head(r1)), 6)) and
            al_equal(head(tail(head(r1))), "ne") and
            al_truthy(xa_be_x64_sp_trap_lbl_p(nth(2, head(r1)), lt_m))):
            r = head(tail(ins))
            k = nth(2, ins)
            cs = (r if (not al_num_eq((seen_def & al_wrap((1 << (r & 63)))), 0)) else (src_of_cs.get(r) if (r in src_of_cs) else -1))
            return xa_be_x64_sp_entry_tests(tail(r1), lt_m, single_m, seen_def, src_of_cs, (map_put(acc, cs, ((acc.get(cs) if (cs in acc) else 0) | k)) if (cs >= 0) else acc))
        elif (al_num_eq(op, 7) or
            al_num_eq(op, 8) or
            al_num_eq(op, 9) or
            al_num_eq(op, 21) or
            al_num_eq(op, 59) or
            al_num_eq(op, 60)):
            return acc
        elif ((al_num_eq(op, 5) or al_num_eq(op, 6)) and
            (not al_truthy(xa_be_x64_sp_trap_lbl_p(nth(2, ins), lt_m)))):
            return acc
        else:
            dm = xa_be_x64_ext_def_mask(ins)
            return xa_be_x64_sp_entry_tests(r1, lt_m, single_m, (seen_def | (dm & single_m)), xa_be_x64_sp_drop_src_map(map_keys(src_of_cs), dm, src_of_cs), acc)

# Drop any `src -> cs` entry in `m` whose `src` register is overwritten by `dm`.
# local
def xa_be_x64_sp_drop_src_map(ks, dm, m):
    if (ks is None):
        return m
    else:
        k = head(ks)
        return xa_be_x64_sp_drop_src_map(tail(ks), dm, (m if al_num_eq((dm & al_wrap((1 << (k & 63)))), 0) else map_del(m, k)))

# Drop dominated redundant `(13 cs K) (5/6 "ne" L_trap)` alignment checks after entry when `(proven & K) == K`.
# local
def xa_be_x64_sp_drop_dom_tests(xs, lt_m, proven, seen_lbl, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        r1 = tail(xs)
        if al_num_eq(op, 0):
            return xa_be_x64_sp_drop_dom_tests(r1, lt_m, proven, True, cons(ins, acc))
        elif (al_truthy(seen_lbl) and
            al_num_eq(op, 13) and
            (head(tail(ins)) in proven) and
            numberp(nth(2, ins)) and
            al_num_eq((proven.get(head(tail(ins))) & nth(2, ins)), nth(2, ins)) and
            pairp(r1) and
            (al_num_eq(head(head(r1)), 5) or al_num_eq(head(head(r1)), 6)) and
            al_equal(head(tail(head(r1))), "ne") and
            al_truthy(xa_be_x64_sp_trap_lbl_p(nth(2, head(r1)), lt_m)) and
            al_truthy(xa_be_x64_pp_flags_dead_p(tail(r1), 16))):
            return xa_be_x64_sp_drop_dom_tests(tail(r1), lt_m, proven, seen_lbl, acc)
        else:
            return xa_be_x64_sp_drop_dom_tests(r1, lt_m, proven, seen_lbl, cons(ins, acc))

# Eliminate redundant post-entry `(test cs, K; jne trap)` checks already proved in the straight-line entry block.
# local
def xa_be_x64_drop_entry_dom_tests(ir):
    sp = xa_be_x64_fcs_split_pro(ir, None)
    if (sp is None):
        return ir
    else:
        body = nth(2, sp)
        sm = xa_be_x64_fcs_save_maps(nth(1, sp), {}, {})
        ix = xa_be_x64_sp_index_ir(body, 0, {}, None)
        cd = xa_be_x64_sp_cs_defs(head(ix), 0, al_len(head(ix)), tail(sm), {}, {})
        single_m = xa_be_x64_sp_single_cs_mask(head(cd), [3, 12, 13, 14, 15], 0)
        lt_m = xa_be_x64_pp_lbl_tails(body, {})
        proven = xa_be_x64_sp_entry_tests(body, lt_m, single_m, 0, {}, {})
        if al_num_eq(al_len(proven), 0):
            return ir
        else:
            return xa_rev_prepend(nth(0, sp), xa_be_x64_sp_drop_dom_tests(body, lt_m, proven, None, None))

# True when `(0 lbl)` appears somewhere ahead in `xs` (ensures forward-only diamond threading).
# local
def xa_be_x64_sp_lbl_ahead_p(lbl, xs):
    if (xs is None):
        return None
    elif (al_num_eq(head(head(xs)), 0) and al_equal(nth(1, head(xs)), lbl)):
        return True
    else:
        return xa_be_x64_sp_lbl_ahead_p(lbl, tail(xs))

# Thread a fast-path diamond branch `(1 d1 A) (24 d1 B) (31 d1 M) (3 5 off B) (10 d1 K) (5 "l" L_join)` past
# `L_join`'s identical re-test `(0 L_join) (1 d2 A) (2 tmp 5 off) (24 d2 tmp) (31 d2 M) (10 d2 K) (5 "ge" L_full)`
# directly to a fresh label right after `(5 "ge" L_full)` when `d2`, `tmp`, and flags die afterward.
# local
def xa_be_x64_sp_thread_diamond(xs, lt_m, next_lbl, ins_m, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        r1 = tail(xs)
        if (al_num_eq(op, 0) and (nth(1, ins) in ins_m)):
            nlbl = ins_m.get(nth(1, ins))
            i1 = head(r1)
            i2 = head(tail(r1))
            i3 = head(tail(tail(r1)))
            i4 = head(tail(tail(tail(r1))))
            i5 = head(tail(tail(tail(tail(r1)))))
            i6 = head(tail(tail(tail(tail(tail(r1))))))
            tail_2 = tail(tail(tail(tail(tail(tail(r1))))))
            return xa_be_x64_sp_thread_diamond(tail_2, lt_m, next_lbl, map_del(ins_m, nth(1, ins)), cons([0, nlbl], cons(i6, cons(i5, cons(i4, cons(i3, cons(i2, cons(i1, cons(ins, acc)))))))))
        elif (al_num_eq(op, 1) and
            pairp(r1) and
            al_num_eq(head(head(r1)), 24) and
            al_num_eq(head(tail(head(r1))), head(tail(ins))) and
            pairp(tail(r1)) and
            al_num_eq(head(head(tail(r1))), 31) and
            al_num_eq(head(tail(head(tail(r1)))), head(tail(ins))) and
            pairp(tail(tail(r1))) and
            al_num_eq(head(head(tail(tail(r1)))), 3) and
            al_num_eq(nth(1, head(tail(tail(r1)))), 5) and
            al_num_eq(nth(3, head(tail(tail(r1)))), nth(2, head(r1))) and
            pairp(tail(tail(tail(r1)))) and
            al_num_eq(head(head(tail(tail(tail(r1))))), 10) and
            al_num_eq(head(tail(head(tail(tail(tail(r1)))))), head(tail(ins))) and
            pairp(tail(tail(tail(tail(r1))))) and
            (al_num_eq(head(head(tail(tail(tail(tail(r1)))))), 5) or
                al_num_eq(head(head(tail(tail(tail(tail(r1)))))), 6)) and
            al_equal(head(tail(head(tail(tail(tail(tail(r1))))))), "l")):
            a = nth(2, ins)
            b = nth(2, head(r1))
            m = nth(2, head(tail(r1)))
            off = nth(2, head(tail(tail(r1))))
            k = nth(2, head(tail(tail(tail(r1)))))
            jcc = head(tail(tail(tail(tail(r1)))))
            ljoin = nth(2, jcc)
            jt = (
                lt_m.get(ljoin)
                if ((not al_num_eq(a, b)) and
                    (not al_num_eq(a, head(tail(ins)))) and
                    (not al_num_eq(b, head(tail(ins)))) and
                    (not al_num_eq(a, 5)) and
                    (not al_num_eq(b, 5)) and
                    (not (ljoin in ins_m)) and
                    (ljoin in lt_m) and
                    al_truthy(xa_be_x64_sp_lbl_ahead_p(ljoin, tail(tail(tail(tail(tail(r1))))))))
                else None
            )
            if (pairp(jt) and
                pairp(tail(jt)) and
                pairp(tail(tail(jt))) and
                pairp(tail(tail(tail(jt)))) and
                pairp(tail(tail(tail(tail(jt))))) and
                pairp(tail(tail(tail(tail(tail(jt)))))) and
                al_truthy((
                    lambda t1:
                        (
                            lambda t2:
                                (
                                    lambda t3:
                                        (
                                            lambda t4:
                                                (
                                                    lambda t5:
                                                        (
                                                            lambda t6:
                                                                (
                                                                    lambda after:
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                (
                                                                                                                                    (
                                                                                                                                        (
                                                                                                                                            (
                                                                                                                                                (
                                                                                                                                                    xa_be_x64_pp_flags_dead_p(after, 16)
                                                                                                                                                    if al_truthy(xa_be_x64_pp_overwrites_soon_p(head(tail(t2)), after, lt_m, 16))
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(xa_be_x64_pp_overwrites_soon_p(head(tail(t1)), after, lt_m, 16))
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_equal(head(tail(t6)), "ge")
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if (al_num_eq(head(t6), 5) or al_num_eq(head(t6), 6))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_equal(nth(2, t5), k)
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_num_eq(head(tail(t5)), head(tail(t1)))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_num_eq(head(t5), 10)
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_equal(nth(2, t4), m)
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_num_eq(head(tail(t4)), head(tail(t1)))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_num_eq(head(t4), 31)
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_num_eq(nth(2, t3), head(tail(t2)))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_num_eq(head(tail(t3)), head(tail(t1)))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_num_eq(head(t3), 24)
                                                                                                    else None
                                                                                                )
                                                                                                if (not al_num_eq(head(tail(t2)), head(tail(t1))))
                                                                                                else None
                                                                                            )
                                                                                            if al_num_eq(nth(3, t2), off)
                                                                                            else None
                                                                                        )
                                                                                        if al_num_eq(nth(2, t2), 5)
                                                                                        else None
                                                                                    )
                                                                                    if al_num_eq(head(t2), 2)
                                                                                    else None
                                                                                )
                                                                                if al_num_eq(nth(2, t1), a)
                                                                                else None
                                                                            )
                                                                            if al_num_eq(head(t1), 1)
                                                                            else None
                                                                        )
                                                                )(tail(tail(tail(tail(tail(tail(jt)))))))
                                                        )(head(tail(tail(tail(tail(tail(jt)))))))
                                                )(head(tail(tail(tail(tail(jt))))))
                                        )(head(tail(tail(tail(jt)))))
                                )(head(tail(tail(jt))))
                        )(head(tail(jt)))
                )(head(jt)))):
                nlbl = next_lbl
                return xa_be_x64_sp_thread_diamond(tail(tail(tail(tail(tail(r1))))), lt_m, al_wrap((next_lbl + 1)), map_put(ins_m, ljoin, nlbl), cons(
                    [head(jcc), "l", nlbl],
                    cons(
                        head(tail(tail(tail(r1)))),
                        cons(head(tail(tail(r1))), cons(head(tail(r1)), cons(head(r1), cons(ins, acc))))
                    )
                ))
            else:
                return xa_be_x64_sp_thread_diamond(r1, lt_m, next_lbl, ins_m, cons(ins, acc))
        else:
            return xa_be_x64_sp_thread_diamond(r1, lt_m, next_lbl, ins_m, cons(ins, acc))

# Exact CFG BFS proving GPR `r` is never read before being overwritten or returned from index `start` in `v`.
# Fails closed on indirect control flow (`op 59`/`60`), inline data (`46..49`), and non-scratch regs at `ret`.
# local
def xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, work, vis):
    if (work is None):
        return True
    else:
        i = head(work)
        rest = tail(work)
        if ((i < 0) or (i >= n) or (i in vis)):
            return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis)
        else:
            vis1 = map_put(vis, i, True)
            ins = al_vec_ref(v, i)
            op = head(ins)
            if (al_num_eq(op, 60) or
                al_num_eq(op, 59) or
                al_num_eq(op, 46) or
                al_num_eq(op, 47) or
                al_num_eq(op, 48) or
                al_num_eq(op, 49)):
                return None
            elif al_num_eq(op, 21):
                if (al_num_eq(r, 10) or al_num_eq(r, 11)):
                    return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1)
                else:
                    return None
            elif ((al_num_eq(op, 7) or al_num_eq(op, 8) or al_num_eq(op, 9)) and
                al_truthy(xa_be_x64_noreturn_rt_p(nth(1, ins)))):
                return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1)
            elif (al_num_eq(op, 7) or al_num_eq(op, 8)):
                tgt = (lbl_m.get(nth(1, ins)) if (nth(1, ins) in lbl_m) else -1)
                if (tgt < 0):
                    return None
                else:
                    return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, cons(tgt, rest), vis1)
            elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
                tgt = nth(2, ins)
                if al_truthy(xa_be_x64_noreturn_rt_p(tgt)):
                    return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, cons(al_wrap((i + 1)), rest), vis1)
                elif (tgt in lbl_m):
                    return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, cons(lbl_m.get(tgt), cons(al_wrap((i + 1)), rest)), vis1)
                else:
                    return None
            elif al_num_eq(op, 9):
                if (al_num_eq(r, 3) or
                    al_num_eq(r, 12) or
                    al_num_eq(r, 13) or
                    al_num_eq(r, 14) or
                    al_num_eq(r, 15)):
                    return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, cons(al_wrap((i + 1)), rest), vis1)
                else:
                    return None
            elif ((al_num_eq(op, 1) or
                    al_num_eq(op, 2) or
                    al_num_eq(op, 14) or
                    al_num_eq(op, 38) or
                    al_num_eq(op, 135) or
                    al_num_eq(op, 143) or
                    al_num_eq(op, 245)) and
                al_num_eq(head(tail(ins)), r) and
                (not al_num_eq(nth(2, ins), r))):
                return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1)
            elif ((al_num_eq(op, 40) or
                    al_num_eq(op, 42) or
                    al_num_eq(op, 44) or
                    al_num_eq(op, 120) or
                    al_num_eq(op, 148) or
                    al_num_eq(op, 187) or
                    al_num_eq(op, 246) or
                    al_num_eq(op, 247)) and
                al_num_eq(head(tail(ins)), r) and
                (not al_num_eq(nth(2, ins), r)) and
                (not al_num_eq(nth(3, ins), r))):
                return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1)
            elif (al_num_eq(op, 4) and al_num_eq(head(tail(ins)), r)):
                return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1)
            elif ((al_num_eq(op, 27) or al_num_eq(op, 163)) and
                al_num_eq(head(tail(ins)), r) and
                al_num_eq(nth(2, ins), r)):
                return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1)
            elif (al_equal(ins, [1, 4, 5]) or al_equal(ins, [19, 5])):
                return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, cons(al_wrap((i + 1)), rest), vis1)
            elif (not al_num_eq((xa_be_x64_crf_ins_cs_mask(ins) & al_wrap((1 << (r & 63)))), 0)):
                return None
            else:
                return xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, cons(al_wrap((i + 1)), rest), vis1)

# Fold `(148 r B X 0 D1) (142 r 0 0) (11 X D2) (163 c c) (148 r X B 0 0) (136 r 0 c)` into `(136 r (D2-D1) c)`
# using exact CFG deadness for callee-saved `X`, plus local duplicate `[rbp+off]` reload and `add+lea` folding.
# Clause (b) requires non-nil `bad-m` (proving zero `rbp`/`rsp` escapes) and `off` absent from `bad-m`.
# local
def xa_be_x64_sp_post_polish(v, i, n, lbl_m, lt_m, bad_m, acc):
    if (i >= n):
        return reverse(acc)
    else:
        ins = al_vec_ref(v, i)
        op = head(ins)
        if (al_num_eq(op, 148) and
            al_num_eq(nth(4, ins), 0) and
            (al_wrap((i + 5)) < n) and
            al_truthy((
                lambda r:
                    (
                        lambda b:
                            (
                                lambda x:
                                    (
                                        lambda d1:
                                            (
                                                lambda st1:
                                                    (
                                                        lambda addi:
                                                            (
                                                                lambda zro:
                                                                    (
                                                                        lambda lea2:
                                                                            (
                                                                                lambda st2:
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                (
                                                                                                                                    (
                                                                                                                                        (
                                                                                                                                            (
                                                                                                                                                (
                                                                                                                                                    (
                                                                                                                                                        (
                                                                                                                                                            (
                                                                                                                                                                (
                                                                                                                                                                    (
                                                                                                                                                                        (
                                                                                                                                                                            xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(v, al_wrap((i + 6)), n, None), 16)
                                                                                                                                                                            if al_truthy(xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, x, None, [al_wrap((i + 6))], {}))
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(xa_be_x64_i32_fits((nth(2, addi) - d1)))
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if (al_num_eq(x, 3) or
                                                                                                                                                                        al_num_eq(x, 12) or
                                                                                                                                                                        al_num_eq(x, 13) or
                                                                                                                                                                        al_num_eq(x, 14) or
                                                                                                                                                                        al_num_eq(x, 15))
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if (not al_num_eq(r, x))
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if (not al_num_eq(r, b))
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if al_num_eq(nth(3, st2), head(tail(zro)))
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_equal(nth(2, st2), 0)
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_num_eq(nth(1, st2), r)
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_num_eq(head(st2), 136)
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if ((al_num_eq(nth(2, lea2), x) and al_num_eq(nth(3, lea2), b)) or
                                                                                                                                            (al_num_eq(nth(2, lea2), b) and al_num_eq(nth(3, lea2), x)))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_equal(nth(5, lea2), 0)
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_num_eq(nth(4, lea2), 0)
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_num_eq(head(tail(lea2)), r)
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_num_eq(head(lea2), 148)
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if (not al_num_eq(head(tail(zro)), r))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_num_eq(head(tail(zro)), nth(2, zro))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_num_eq(head(zro), 163)
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_num_eq(head(tail(addi)), x)
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_num_eq(head(addi), 11)
                                                                                                    else None
                                                                                                )
                                                                                                if al_equal(nth(2, st1), 0)
                                                                                                else None
                                                                                            )
                                                                                            if al_num_eq(nth(1, st1), r)
                                                                                            else None
                                                                                        )
                                                                                        if al_num_eq(head(st1), 142)
                                                                                        else None
                                                                                    )
                                                                            )(al_vec_ref(v, al_wrap((i + 5))))
                                                                    )(al_vec_ref(v, al_wrap((i + 4))))
                                                            )(al_vec_ref(v, al_wrap((i + 3))))
                                                    )(al_vec_ref(v, al_wrap((i + 2))))
                                            )(al_vec_ref(v, al_wrap((i + 1))))
                                    )(nth(5, ins))
                            )(nth(3, ins))
                    )(nth(2, ins))
            )(head(tail(ins))))):
            r = head(tail(ins))
            d1 = nth(5, ins)
            st1 = al_vec_ref(v, al_wrap((i + 1)))
            d2 = nth(2, al_vec_ref(v, al_wrap((i + 2))))
            zro = al_vec_ref(v, al_wrap((i + 3)))
            return xa_be_x64_sp_post_polish(v, al_wrap((i + 6)), n, lbl_m, lt_m, bad_m, cons([136, r, (d2 - d1), head(tail(zro))], cons(zro, cons(st1, cons(ins, acc)))))
        elif ((not (bad_m is None)) and
            al_num_eq(op, 2) and
            al_num_eq(nth(2, ins), 5) and
            (al_wrap((i + 5)) < n) and
            al_truthy((
                lambda d:
                    (
                        lambda off:
                            (
                                lambda i1:
                                    (
                                        lambda i2:
                                            (
                                                lambda i3:
                                                    (
                                                        lambda i4:
                                                            (
                                                                lambda i5:
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                (
                                                                                                                                    (
                                                                                                                                        (
                                                                                                                                            (
                                                                                                                                                (
                                                                                                                                                    (
                                                                                                                                                        xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(v, al_wrap((i + 6)), n, None), 16)
                                                                                                                                                        if al_equal(i5, ins)
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_num_eq(nth(3, i4), head(tail(i2)))
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_num_eq(nth(1, i4), 11)
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_num_eq(head(i4), 144)
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if (not al_num_eq(nth(2, i3), 11))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if (not al_num_eq(nth(2, i3), 5))
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if (not al_num_eq(nth(2, i3), 4))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if (not al_num_eq(nth(2, i3), d))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_num_eq(nth(3, i3), d)
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_num_eq(head(tail(i3)), 11)
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_num_eq(head(i3), 148)
                                                                                                                else None
                                                                                                            )
                                                                                                            if (not al_num_eq(head(tail(i2)), 11))
                                                                                                            else None
                                                                                                        )
                                                                                                        if (not al_num_eq(head(tail(i2)), d))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_num_eq(nth(2, i2), 5)
                                                                                                    else None
                                                                                                )
                                                                                                if al_num_eq(head(i2), 2)
                                                                                                else None
                                                                                            )
                                                                                            if al_num_eq(head(tail(i1)), d)
                                                                                            else None
                                                                                        )
                                                                                        if al_num_eq(head(i1), 31)
                                                                                        else None
                                                                                    )
                                                                                    if (not al_num_eq(d, 5))
                                                                                    else None
                                                                                )
                                                                                if (not al_num_eq(d, 4))
                                                                                else None
                                                                            )
                                                                            if (not al_num_eq(d, 11))
                                                                            else None
                                                                        )
                                                                        if (not (off in bad_m))
                                                                        else None
                                                                    )
                                                            )(al_vec_ref(v, al_wrap((i + 5))))
                                                    )(al_vec_ref(v, al_wrap((i + 4))))
                                            )(al_vec_ref(v, al_wrap((i + 3))))
                                    )(al_vec_ref(v, al_wrap((i + 2))))
                            )(al_vec_ref(v, al_wrap((i + 1))))
                    )(nth(3, ins))
            )(head(tail(ins))))):
            d = head(tail(ins))
            i1 = al_vec_ref(v, al_wrap((i + 1)))
            i2 = al_vec_ref(v, al_wrap((i + 2)))
            i3 = al_vec_ref(v, al_wrap((i + 3)))
            i4 = al_vec_ref(v, al_wrap((i + 4)))
            return xa_be_x64_sp_post_polish(v, al_wrap((i + 6)), n, lbl_m, lt_m, bad_m, cons(
                i4,
                cons(
                    [148, 11, nth(2, i3), 11, nth(4, i3), nth(5, i3)],
                    cons(i2, cons([31, 11, nth(2, i1)], cons([1, 11, d], cons(ins, acc))))
                )
            ))
        elif (al_num_eq(op, 11) and
            (not al_num_eq(head(tail(ins)), 4)) and
            (not al_num_eq(head(tail(ins)), 5)) and
            (not (xa_be_x64_sp_try_add_lea_fold(v, i, n, lt_m) is None))):
            m = xa_be_x64_sp_try_add_lea_fold(v, i, n, lt_m)
            return xa_be_x64_sp_post_polish(v, tail(m), n, lbl_m, lt_m, bad_m, append(head(m), acc))
        else:
            return xa_be_x64_sp_post_polish(v, al_wrap((i + 1)), n, lbl_m, lt_m, bad_m, cons(ins, acc))

# Scan up to 5 `r`-free ops after `(11 r imm1)` for `(148 r b r 0 imm2)` (folding `imm1` into the `lea` disp).
# local
def xa_be_x64_sp_try_add_lea_fold(v, i, n, lt_m):
    ins = al_vec_ref(v, i)
    r = head(tail(ins))
    imm1 = nth(2, ins)
    if (not al_truthy(xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(v, al_wrap((i + 1)), n, None), 16))):
        return None
    else:
        return xa_be_x64_sp_scan_add_lea(v, al_wrap((i + 1)), n, r, imm1, lt_m, 5, None)

# Helper walk for `xa-be-x64-sp-try-add-lea-fold`.
# local
def xa_be_x64_sp_scan_add_lea(v, j, n, r, imm1, lt_m, fuel: int, acc):
    if ((j >= n) or (fuel <= 0)):
        return None
    else:
        ins = al_vec_ref(v, j)
        op = head(ins)
        if (al_num_eq(op, 148) and
            al_num_eq(head(tail(ins)), r) and
            al_num_eq(nth(4, ins), 0) and
            ((al_num_eq(nth(3, ins), r) and (not al_num_eq(nth(2, ins), r))) or
                (al_num_eq(nth(2, ins), r) and (not al_num_eq(nth(3, ins), r)))) and
            al_truthy((
                lambda b, d2:
                    (al_bool((not (al_num_eq(b, 5) and (d2 < 0)))) if al_truthy(xa_be_x64_i32_fits(d2)) else None)
            )((nth(2, ins) if al_num_eq(nth(3, ins), r) else nth(3, ins)), (imm1 + nth(5, ins))))):
            b = (nth(2, ins) if al_num_eq(nth(3, ins), r) else nth(3, ins))
            return cons(cons([148, r, b, r, 0, (imm1 + nth(5, ins))], acc), al_wrap((j + 1)))
        elif ((al_num_eq(op, 4) or al_num_eq(op, 10) or al_num_eq(op, 11) or al_num_eq(op, 12)) and
            (not al_num_eq(head(tail(ins)), r))):
            return xa_be_x64_sp_scan_add_lea(v, al_wrap((j + 1)), n, r, imm1, lt_m, al_wrap((fuel - 1)), cons(ins, acc))
        elif (al_num_eq(op, 22) and (not al_num_eq(head(tail(ins)), r)) and (not al_num_eq(nth(2, ins), r))):
            return xa_be_x64_sp_scan_add_lea(v, al_wrap((j + 1)), n, r, imm1, lt_m, al_wrap((fuel - 1)), cons(ins, acc))
        elif ((al_num_eq(op, 5) or al_num_eq(op, 6)) and
            al_truthy(xa_be_x64_sp_trap_lbl_p(nth(2, ins), lt_m))):
            return xa_be_x64_sp_scan_add_lea(v, al_wrap((j + 1)), n, r, imm1, lt_m, al_wrap((fuel - 1)), cons(ins, acc))
        else:
            return None

# Framed `no-tc`+`noguard` spill optimization: base-add remat/fold, free NHR cs promotion, redundant diamond threading,
# entry-dominated alignment-check elision, and post-polish (dead-cs lea-delta, dup-reload, add+lea).
# Fails closed if `ir` contains any indirect register jump (`op 60`).
def xa_be_x64_framed_raw_opt(ir, allow_p):
    if ((ir is None) or (not al_truthy(allow_p)) or al_truthy(xa_be_x64_ext_has_indirect_p(ir))):
        return ir
    else:
        ir1 = xa_be_x64_remat_add_spills(ir)
        ir2 = xa_be_x64_promote_one_spill(ir1)
        ir3 = xa_be_x64_drop_entry_dom_tests(ir2)
        lt = xa_be_x64_pp_lbl_tails(ir3, {})
        mx = al_wrap((xa_be_x64_sp_max_lbl(ir3, 100000) + 1))
        ir4 = xa_be_x64_sp_thread_diamond(ir3, lt, mx, {}, None)
        sp4 = xa_be_x64_fcs_split_pro(ir4, None)
        sc4 = (None if (sp4 is None) else xa_be_x64_sp_scan_rbp(nth(2, sp4), {}, {}))
        bad4 = (None if (sc4 is None) else head(sc4))
        ix = xa_be_x64_sp_index_ir(ir4, 0, {}, None)
        lt4 = xa_be_x64_pp_lbl_tails(ir4, {})
        return xa_be_x64_sp_post_polish(head(ix), 0, al_len(head(ix)), tail(ix), lt4, bad4, None)

# Fold `(23 d s)` (`add d, s`) into a directly following `[d+disp]` load or store as a scale-1 SIB op when `d` and flags die.
def xa_be_x64_lv_fold_add_sib(d, s, o0, l0):
    if (al_num_eq(d, 4) or
        al_num_eq(d, 5) or
        al_num_eq(s, 4) or
        al_num_eq(s, 5) or
        (not al_num_eq((l0 & 65536), 0))):
        return None
    else:
        op0 = head(o0)
        d_dead = al_bool(al_num_eq((l0 & al_wrap((1 << (d & 63)))), 0))
        if ((al_num_eq(op0, 11) or al_num_eq(op0, 12)) and
            al_num_eq(nth(1, o0), d) and
            al_truthy((
                lambda dp:
                    xa_be_x64_i32_fits(dp)
            )((nth(2, o0) if al_num_eq(op0, 11) else al_wrap((0 - nth(2, o0))))))):
            return [148, d, d, s, 0, (nth(2, o0) if al_num_eq(op0, 11) else al_wrap((0 - nth(2, o0))))]
        elif (al_num_eq(op0, 14) and
            al_num_eq(nth(2, o0), d) and
            (al_num_eq(nth(1, o0), d) or al_truthy(d_dead)) and
            (not al_num_eq(nth(1, o0), 4)) and
            (not al_num_eq(nth(1, o0), 5)) and
            al_truthy(xa_be_x64_i32_fits(nth(3, o0)))):
            return [148, nth(1, o0), d, s, 0, nth(3, o0)]
        elif ((al_num_eq(op0, 2) or al_num_eq(op0, 38)) and
            al_num_eq(nth(2, o0), d) and
            (al_num_eq(nth(1, o0), d) or al_truthy(d_dead)) and
            al_truthy(xa_be_x64_i32_fits(nth(3, o0)))):
            nop = (187 if al_num_eq(op0, 2) else 40)
            dp = nth(3, o0)
            if al_num_eq(dp, 0):
                return [nop, nth(1, o0), d, s]
            else:
                return [nop, nth(1, o0), d, s, dp]
        elif ((al_num_eq(op0, 3) or al_num_eq(op0, 39)) and
            al_num_eq(nth(1, o0), d) and
            al_truthy(d_dead) and
            (not al_num_eq(nth(3, o0), d)) and
            al_truthy(xa_be_x64_i32_fits(nth(2, o0)))):
            nop = (188 if al_num_eq(op0, 3) else 41)
            dp = nth(2, o0)
            if al_num_eq(dp, 0):
                return [nop, d, s, nth(3, o0)]
            else:
                return [nop, d, s, nth(3, o0), dp]
        else:
            return None

# Fold `(34 a k)` (k in 1..3) into following `(23 d b)`, `(148 d b i 0 disp)`, or (k=3) `(187/188)` scaled SIB op.
def xa_be_x64_lv_fold_shl_add(a, k, o0, l0):
    if ((not numberp(k)) or
        (k < 1) or
        (k > 3) or
        al_num_eq(a, 4) or
        al_num_eq(a, 5) or
        (not al_num_eq((l0 & 65536), 0))):
        return None
    else:
        op0 = head(o0)
        ad = al_bool(al_num_eq((l0 & al_wrap((1 << (a & 63)))), 0))
        if al_num_eq(op0, 23):
            d = nth(1, o0)
            b = nth(2, o0)
            if (al_num_eq(d, 4) or al_num_eq(d, 5) or al_num_eq(b, 4) or al_num_eq(b, 5) or al_num_eq(d, b)):
                return None
            elif al_num_eq(d, a):
                return [148, a, b, a, k, 0]
            elif (al_num_eq(b, a) and al_truthy(ad)):
                return [148, d, d, a, k, 0]
            else:
                return None
        elif (al_num_eq(op0, 148) and
            al_num_eq(nth(4, o0), 0) and
            (al_num_eq(nth(1, o0), a) or al_truthy(ad))):
            b = nth(2, o0)
            ix = nth(3, o0)
            other = (b if (al_num_eq(ix, a) and (not al_num_eq(b, a))) else (ix if (al_num_eq(b, a) and (not al_num_eq(ix, a))) else -1))
            if ((other < 0) or al_num_eq(other, 5)):
                return None
            else:
                return [148, nth(1, o0), other, a, k, nth(5, o0)]
        elif (al_num_eq(k, 3) and al_num_eq(op0, 187) and (al_num_eq(nth(1, o0), a) or al_truthy(ad))):
            b = nth(2, o0)
            ix = nth(3, o0)
            dp = xa_idx_disp(o0)
            other = (b if (al_num_eq(ix, a) and (not al_num_eq(b, a))) else (ix if (al_num_eq(b, a) and (not al_num_eq(ix, a))) else -1))
            if ((other < 0) or al_num_eq(other, 5)):
                return None
            elif al_num_eq(dp, 0):
                return [44, nth(1, o0), other, a]
            else:
                return [44, nth(1, o0), other, a, dp]
        elif (al_num_eq(k, 3) and al_num_eq(op0, 188) and al_truthy(ad) and (not al_num_eq(nth(3, o0), a))):
            b = nth(1, o0)
            ix = nth(2, o0)
            dp = xa_idx_disp(o0)
            other = (b if (al_num_eq(ix, a) and (not al_num_eq(b, a))) else (ix if (al_num_eq(b, a) and (not al_num_eq(ix, a))) else -1))
            if ((other < 0) or al_num_eq(other, 5)):
                return None
            elif al_num_eq(dp, 0):
                return [45, other, a, nth(3, o0)]
            else:
                return [45, other, a, nth(3, o0), dp]
        else:
            return None

# Fold `(148 d b idx sc disp1)` into a directly following displacement add/lea or matching-scale SIB load/store.
def xa_be_x64_lv_fold_leasib(ins, o0, l0):
    d = nth(1, ins)
    b = nth(2, ins)
    ix = nth(3, ins)
    sc = nth(4, ins)
    dp1 = nth(5, ins)
    op0 = head(o0)
    d_dead = al_bool(al_num_eq((l0 & al_wrap((1 << (d & 63)))), 0))
    if (al_num_eq(b, 5) or al_num_eq(ix, 4) or al_num_eq(ix, 5)):
        return None
    elif ((al_num_eq(op0, 11) or al_num_eq(op0, 12)) and
        al_num_eq(nth(1, o0), d) and
        al_num_eq((l0 & 65536), 0)):
        sum_2 = (dp1 + (nth(2, o0) if al_num_eq(op0, 11) else al_wrap((0 - nth(2, o0)))))
        if al_truthy(xa_be_x64_i32_fits(sum_2)):
            return [148, d, b, ix, sc, sum_2]
        else:
            return None
    elif (al_num_eq(op0, 14) and
        al_num_eq(nth(2, o0), d) and
        (al_num_eq(nth(1, o0), d) or al_truthy(d_dead)) and
        (not al_num_eq(nth(1, o0), 4)) and
        (not al_num_eq(nth(1, o0), 5)) and
        al_truthy(xa_be_x64_i32_fits((dp1 + nth(3, o0))))):
        return [148, nth(1, o0), b, ix, sc, (dp1 + nth(3, o0))]
    elif ((al_num_eq(op0, 2) or al_num_eq(op0, 38) or al_num_eq(op0, 135) or al_num_eq(op0, 245)) and
        al_num_eq(nth(2, o0), d) and
        (al_num_eq(nth(1, o0), d) or al_truthy(d_dead)) and
        al_truthy(xa_be_x64_i32_fits((dp1 + nth(3, o0))))):
        sum_2 = (dp1 + nth(3, o0))
        nop = (44 if (al_num_eq(op0, 2) and al_num_eq(sc, 3)) else (187 if (al_num_eq(op0, 2) and al_num_eq(sc, 0)) else (40 if (al_num_eq(op0, 38) and al_num_eq(sc, 0)) else (246 if (al_num_eq(op0, 245) and al_num_eq(sc, 0)) else (42 if (al_num_eq(op0, 135) and al_num_eq(sc, 2)) else (247 if (al_num_eq(op0, 135) and al_num_eq(sc, 0)) else 0))))))
        if al_num_eq(nop, 0):
            return None
        elif al_num_eq(sum_2, 0):
            return [nop, nth(1, o0), b, ix]
        else:
            return [nop, nth(1, o0), b, ix, sum_2]
    elif ((al_num_eq(op0, 3) or al_num_eq(op0, 39) or al_num_eq(op0, 136)) and
        al_num_eq(nth(1, o0), d) and
        al_truthy(d_dead) and
        (not al_num_eq(nth(3, o0), d)) and
        al_truthy(xa_be_x64_i32_fits((dp1 + nth(2, o0))))):
        sum_2 = (dp1 + nth(2, o0))
        nop = (45 if (al_num_eq(op0, 3) and al_num_eq(sc, 3)) else (188 if (al_num_eq(op0, 3) and al_num_eq(sc, 0)) else (41 if (al_num_eq(op0, 39) and al_num_eq(sc, 0)) else (43 if (al_num_eq(op0, 136) and al_num_eq(sc, 2)) else (248 if (al_num_eq(op0, 136) and al_num_eq(sc, 0)) else 0)))))
        if al_num_eq(nop, 0):
            return None
        elif al_num_eq(sum_2, 0):
            return [nop, b, ix, nth(3, o0)]
        else:
            return [nop, b, ix, nth(3, o0), sum_2]
    else:
        return None

# Match 1..2 consecutive integer `jcc` ops whose targets keep `r` dead for `shl`+`cmp` chain elision.
# local
def xa_be_x64_lv_shl_cmp_jccs(r, xs, ls, lbl_to_bid, live_in_m, jn, acc):
    if ((jn > 0) and
        pairp(xs) and
        al_truthy((
            lambda x:
                (
                    (
                        (
                            lambda tin:
                                (al_bool((tin >= 0)) and al_bool(al_num_eq((tin & al_wrap((1 << (r & 63)))), 0)))
                        )(xa_be_x64_lv_tgt_in(nth(2, x), lbl_to_bid, live_in_m))
                        if al_truthy(xa_be_x64_invertible_cc_p(nth(1, x)))
                        else None
                    )
                    if (al_num_eq(head(x), 5) or al_num_eq(head(x), 6))
                    else None
                )
        )(head(xs)))):
        return xa_be_x64_lv_shl_cmp_jccs(r, tail(xs), tail(ls), lbl_to_bid, live_in_m, al_wrap((jn - 1)), cons(head(xs), acc))
    else:
        return [acc, xs, ls]

# Match 1..8 `(10 r K_i)` + `jcc` comparisons right after zero-extended load + `shl r, k` (k in 1..3) with `r` dead at
# every exit, returning `(list rev-rewritten live-after tail-out tail-lives)` or nil.
def xa_be_x64_lv_shl_cmp_chain(r, k, mask, xs, ls, lbl_to_bid, live_in_m, n, acc):
    if ((n <= 0) or (xs is None)):
        return None
    else:
        x = head(xs)
        lx = head(ls)
        if (al_num_eq(head(x), 10) and
            al_num_eq(nth(1, x), r) and
            al_truthy((
                lambda imm:
                    (numberp(imm) and (al_bool((imm >= 0)) and al_bool(al_num_eq((imm & mask), 0))))
            )(nth(2, x)))):
            ncmp = [10, r, (nth(2, x) >> (k & 63))]
            if al_num_eq((lx & al_wrap((1 << (r & 63)))), 0):
                if ((tail(xs) is None) or
                    (not (al_num_eq(head(head(tail(xs))), 5) or al_num_eq(head(head(tail(xs))), 6))) or
                    al_truthy(xa_be_x64_invertible_cc_p(nth(1, head(tail(xs)))))):
                    return [cons(ncmp, acc), lx, tail(xs), tail(ls)]
                else:
                    return None
            else:
                jr = xa_be_x64_lv_shl_cmp_jccs(r, tail(xs), tail(ls), lbl_to_bid, live_in_m, 2, cons(ncmp, acc))
                if al_eq(nth(1, jr), tail(xs)):
                    return None
                else:
                    return xa_be_x64_lv_shl_cmp_chain(r, k, mask, nth(1, jr), nth(2, jr), lbl_to_bid, live_in_m, al_wrap((n - 1)), nth(0, jr))
        else:
            return None

