# [Alien pure view (python) | 46 fns, 0 structs | 0 effectful]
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
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Test whether static data label `lbl` names an immutable startup-initialized `.data` constant safe to read speculatively.
# local
def xa_be_a64_peep_const_data_lbl_p(lbl):
    return (
        al_or(
            (
                (
                    lambda p5:
                        (al_equal(p5, "xsym_") or (al_equal(p5, "xstr_") or al_equal(p5, "xbig_")))
                )(al_sub(lbl, 0, 5))
                if (al_len(lbl) >= 5)
                else None
            ),
            lambda: (al_bool((al_len(lbl) >= 3)) and al_equal(al_sub(lbl, 0, 3), "xq_"))
        )
        if stringp(lbl)
        else None
    )

# Return the destination GPR `d` (`0..28`, `d != 16`) if `ins` is a pure non-faulting non-flag-setting op reading no `x16`, else `-1`.
# local
def xa_be_a64_peep_csel_op_dst(ins):
    op = head(ins)
    d = nth(1, ins)
    if (not (numberp(d) and (d >= 0) and (d <= 28) and (not al_num_eq(d, 16)))):
        return -1
    else:
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("adr-lbl-add")):
            return d
        elif al_equal(__xar_case_k, sym("adr-ldr-x")):
            if al_truthy(xa_be_a64_peep_const_data_lbl_p(nth(2, ins))):
                return d
            else:
                return -1
        elif al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("mvn-r")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")):
            s = nth(2, ins)
            if ((s >= 0) and (s < 31) and (not al_num_eq(s, 16))):
                return d
            else:
                return -1
        elif al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("bic-r")) or al_equal(__xar_case_k, sym("orn-r")) or al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsl")):
            a = nth(2, ins)
            b = nth(3, ins)
            if ((a >= 0) and
                (a < 31) and
                (not al_num_eq(a, 16)) and
                (b >= 0) and
                (b < 31) and
                (not al_num_eq(b, 16))):
                return d
            else:
                return -1
        else:
            return -1

# Classify a pure `csel` diamond arm as `'zero`, `'one`, `'neg1`, `(cons 'reg s)`, or `'op`.
# local
def xa_be_a64_peep_csel_kind(ins):
    op = head(ins)
    if (al_eq(op, sym("movz")) and al_num_eq(nth(3, ins), 0) and al_num_eq(nth(2, ins), 0)):
        return sym("zero")
    elif (al_eq(op, sym("movz")) and al_num_eq(nth(3, ins), 0) and al_num_eq(nth(2, ins), 1)):
        return sym("one")
    elif (al_eq(op, sym("movn")) and al_num_eq(nth(3, ins), 0) and al_num_eq(nth(2, ins), 0)):
        return sym("neg1")
    elif al_eq(op, sym("mov-rr")):
        return cons(sym("reg"), nth(2, ins))
    else:
        return sym("op")

# Rewrite the destination GPR of a `csel-op-dst`-verified instruction to `nd` (`16`).
# local
def xa_be_a64_peep_csel_retgt(ins, nd):
    return cons(head(ins), cons(nd, tail(tail(ins))))

# Build a branchless `csel`/`csinc`/`csinv`/`cset` sequence computing `ins-t` when `cc` holds else `ins-f` into `d`, or nil.
# local
def xa_be_a64_peep_csel_pair(d, ins_t, ins_f, cc, x16_dead):
    kt = xa_be_a64_peep_csel_kind(ins_t)
    kf = xa_be_a64_peep_csel_kind(ins_f)
    inv = xa_be_a64_invert_cc(cc)
    if (inv is None):
        return None
    elif (al_eq(kt, sym("one")) and al_eq(kf, sym("zero"))):
        return [[sym("cset"), d, cc]]
    elif (al_eq(kt, sym("zero")) and al_eq(kf, sym("one"))):
        return [[sym("cset"), d, inv]]
    elif (al_eq(kt, sym("neg1")) and al_eq(kf, sym("zero"))):
        return [[sym("csinv"), d, 31, 31, inv]]
    elif (al_eq(kt, sym("zero")) and al_eq(kf, sym("neg1"))):
        return [[sym("csinv"), d, 31, 31, cc]]
    elif (pairp(kt) and pairp(kf)):
        return [[sym("csel"), d, tail(kt), tail(kf), cc]]
    elif (pairp(kt) and al_eq(kf, sym("zero"))):
        return [[sym("csel"), d, tail(kt), 31, cc]]
    elif (al_eq(kt, sym("zero")) and pairp(kf)):
        return [[sym("csel"), d, 31, tail(kf), cc]]
    elif (pairp(kt) and al_eq(kf, sym("one"))):
        return [[sym("csinc"), d, tail(kt), 31, cc]]
    elif (al_eq(kt, sym("one")) and pairp(kf)):
        return [[sym("csinc"), d, tail(kf), 31, inv]]
    elif (pairp(kt) and al_eq(kf, sym("neg1"))):
        return [[sym("csinv"), d, tail(kt), 31, cc]]
    elif (al_eq(kt, sym("neg1")) and pairp(kf)):
        return [[sym("csinv"), d, tail(kf), 31, inv]]
    elif al_eq(kf, sym("zero")):
        return [ins_t, [sym("csel"), d, d, 31, cc]]
    elif al_eq(kt, sym("zero")):
        return [ins_f, [sym("csel"), d, 31, d, cc]]
    elif al_eq(kf, sym("one")):
        return [ins_t, [sym("csinc"), d, d, 31, cc]]
    elif al_eq(kt, sym("one")):
        return [ins_f, [sym("csinc"), d, d, 31, inv]]
    elif al_eq(kf, sym("neg1")):
        return [ins_t, [sym("csinv"), d, d, 31, cc]]
    elif al_eq(kt, sym("neg1")):
        return [ins_f, [sym("csinv"), d, d, 31, inv]]
    elif pairp(kf):
        if (not al_num_eq(tail(kf), d)):
            return [ins_t, [sym("csel"), d, d, tail(kf), cc]]
        elif al_truthy(x16_dead):
            return [xa_be_a64_peep_csel_retgt(ins_t, 16), [sym("csel"), d, 16, tail(kf), cc]]
        else:
            return None
    elif pairp(kt):
        if (not al_num_eq(tail(kt), d)):
            return [ins_f, [sym("csel"), d, tail(kt), d, cc]]
        elif al_truthy(x16_dead):
            return [xa_be_a64_peep_csel_retgt(ins_f, 16), [sym("csel"), d, tail(kt), 16, cc]]
        else:
            return None
    elif al_truthy(x16_dead):
        return [xa_be_a64_peep_csel_retgt(ins_t, 16), ins_f, [sym("csel"), d, 16, d, cc]]
    else:
        return None

# Fold zero-scratch skip-1 conditional updates and full 4/5-instruction non-faulting diamonds (`bcond`, `cbz`/`cbnz`,
# `tbz`/`tbnz`) into branchless `csel`/`csinc`/`csinv`/`cset` sequences while strictly preserving NZCV, `x16` hygiene, and refcounts.
# local
def xa_be_a64_peep_fold_select_ex(br, r1, tgt, ref_m, back_m, flag_m, x16_ok_p):
    op = head(br)
    if (r1 is None):
        return None
    elif (al_eq(op, sym("bcond")) and al_truthy(xa_be_a64_peep_leading_lbl_p(tail(r1), tgt))):
        sel0 = xa_be_a64_peep_branch_select(br, r1, tgt)
        if (sel0 is None):
            return None
        else:
            return cons([sel0], tail(r1))
    elif (al_truthy(xa_be_a64_peep_local_lbl_p(tgt)) and
        al_equal(ref_m.get(tgt), 1) and
        (not (tgt in back_m)) and
        pairp(tail(r1)) and
        al_eq(head(head(tail(r1))), sym("b")) and
        pairp(tail(tail(r1))) and
        al_eq(head(head(tail(tail(r1)))), sym("lbl")) and
        al_equal(nth(1, head(tail(tail(r1)))), tgt) and
        pairp(tail(tail(tail(r1))))):
        ins_f = head(r1)
        lj = nth(1, head(tail(r1)))
        r3 = tail(tail(tail(r1)))
        ins_t = head(r3)
        tail_2 = tail(r3)
        if (al_equal(tgt, lj) or (not al_truthy(xa_be_a64_peep_leading_lbl_p(tail_2, lj)))):
            return None
        else:
            d = xa_be_a64_peep_csel_op_dst(ins_f)
            if ((d < 0) or (not al_num_eq(xa_be_a64_peep_csel_op_dst(ins_t), d))):
                return None
            else:
                cond_ok = ((cons(None, nth(1, br)) if (xa_be_a64_cc_code(nth(1, br)) < 14) else None) if al_eq(op, sym("bcond")) else ((
                    lambda r:
                        (
                            cons([sym("cmp-i"), r, 0], ("eq" if al_eq(op, sym("cbz")) else "ne"))
                            if ((r >= 0) and
                                (r <= 28) and
                                (not al_num_eq(r, 16)) and
                                al_truthy(xa_be_a64_peep_flags_dead_next_p(tail_2, flag_m, 16)))
                            else None
                        )
                )(nth(1, br)) if (al_eq(op, sym("cbz")) or al_eq(op, sym("cbnz"))) else ((
                    lambda r, bit:
                        (
                            cons([sym("tst-bm"), r, (al_wrap((64 - bit)) & 63), 0], ("eq" if al_eq(op, sym("tbz")) else "ne"))
                            if ((r >= 0) and
                                (r <= 28) and
                                (not al_num_eq(r, 16)) and
                                (bit >= 0) and
                                (bit <= 63) and
                                al_truthy(xa_be_a64_peep_flags_dead_next_p(tail_2, flag_m, 16)))
                            else None
                        )
                )(nth(1, br), nth(2, br)) if (al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz"))) else None)))
                if (cond_ok is None):
                    return None
                else:
                    pre_cmp = head(cond_ok)
                    cc = tail(cond_ok)
                    x16_dead = xa_be_a64_peep_x16_dead_tail_p(tail_2, x16_ok_p, 12)
                    seq = xa_be_a64_peep_csel_pair(d, ins_t, ins_f, cc, x16_dead)
                    if (seq is None):
                        return None
                    else:
                        return cons((seq if (pre_cmp is None) else cons(pre_cmp, seq)), tail_2)
    else:
        return None

# Replace a branch over one register-only assignment with the corresponding conditional select.
# The fallthrough assignment is not an independent entry point; the join label and NZCV stay intact.
def xa_be_a64_peep_branch_select(br, rest, tgt):
    if (al_eq(head(br), sym("bcond")) and
        pairp(rest) and
        al_truthy(xa_be_a64_peep_leading_lbl_p(tail(rest), tgt)) and
        (xa_be_a64_cc_code(nth(1, br)) < 14)):
        ins = head(rest)
        op = head(ins)
        d = nth(1, ins)
        s = nth(2, ins)
        cc = nth(1, br)
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("mvn-r")) or al_equal(__xar_case_k, sym("add-i")):
            if ((d < 31) and (s < 31) and ((not al_eq(op, sym("add-i"))) or al_equal(nth(3, ins), 1))):
                return [
                    (lambda __xar_k: (sym("csel") if al_equal(__xar_k, sym("mov-rr")) else (sym("csneg") if al_equal(__xar_k, sym("neg-r")) else (sym("csinv") if al_equal(__xar_k, sym("mvn-r")) else sym("csinc")))))(op),
                    d,
                    d,
                    s,
                    cc
                ]
            else:
                return None
        elif al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("movz")):
            if ((d < 31) and
                al_num_eq(nth(3, ins), 0) and
                (al_num_eq(s, 0) or (al_eq(op, sym("movz")) and al_num_eq(s, 1)))):
                return [
                    (sym("csinv") if al_eq(op, sym("movn")) else (sym("csinc") if al_num_eq(s, 1) else sym("csel"))),
                    d,
                    d,
                    31,
                    cc
                ]
            else:
                return None
        else:
            return None
    else:
        return None

# Exact key-value intersection of two association lists `a1` and `a2`.
def xa_be_a64_peep_al_isect(a1, a2, acc):
    if ((a1 is None) or (a2 is None)):
        return acc
    else:
        p = head(a1)
        hit = xa_be_a64_peep_al_get(head(p), a2)
        if ((not (hit is None)) and al_equal(hit, tail(p))):
            return xa_be_a64_peep_al_isect(tail(a1), a2, cons(p, acc))
        else:
            return xa_be_a64_peep_al_isect(tail(a1), a2, acc)

# Intersect two constant-fact alists `(reg . int|'nz)`, preserving exact constants and joining distinct non-zero facts to `'nz`.
def xa_be_a64_peep_const_isect(c1, c2, acc):
    if ((c1 is None) or (c2 is None)):
        return acc
    else:
        p = head(c1)
        k = head(p)
        v1 = tail(p)
        v2 = xa_be_a64_peep_al_get(k, c2)
        if (v2 is None):
            return xa_be_a64_peep_const_isect(tail(c1), c2, acc)
        elif al_equal(v1, v2):
            return xa_be_a64_peep_const_isect(tail(c1), c2, cons(p, acc))
        elif ((al_eq(v1, sym("nz")) or (numberp(v1) and (not al_num_eq(v1, 0)))) and
            (al_eq(v2, sym("nz")) or (numberp(v2) and (not al_num_eq(v2, 0))))):
            return xa_be_a64_peep_const_isect(tail(c1), c2, cons(cons(k, sym("nz")), acc))
        else:
            return xa_be_a64_peep_const_isect(tail(c1), c2, acc)

# Read-only key presence check for single-key alists (`const-m`, `tag-m`).
def xa_be_a64_peep_al_has_key_p(k, al):
    if (al is None):
        return None
    elif al_num_eq(head(head(al)), k):
        return True
    else:
        return xa_be_a64_peep_al_has_key_p(k, tail(al))

# Tail-recursive single-key filter for `const-m`/`tag-m`.
def xa_be_a64_peep_al_del_key_loop(k, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        if al_num_eq(head(p), k):
            return xa_be_a64_peep_al_del_key_loop(k, tail(al), acc)
        else:
            return xa_be_a64_peep_al_del_key_loop(k, tail(al), cons(p, acc))

# Remove key `k` from a single-key alist without allocating when `k` is absent.
def xa_be_a64_peep_al_del_key(k, al):
    if ((al is None) or (not al_truthy(xa_be_a64_peep_al_has_key_p(k, al)))):
        return al
    else:
        return xa_be_a64_peep_al_del_key_loop(k, al, None)

# Kill GPR `d` from `(const-m . tag-m)` pair `kt`.
def xa_be_a64_peep_kt_kill(d, kt):
    if ((d >= 31) or ((head(kt) is None) and (tail(kt) is None))):
        return kt
    else:
        return cons(xa_be_a64_peep_al_del_key(d, head(kt)), xa_be_a64_peep_al_del_key(d, tail(kt)))

# Kill `d` and optionally bind `(d . cval)` in `const-m` and `(d . tval)` in `tag-m`.
def xa_be_a64_peep_kt_set(d, cval, tval, kt):
    if (d >= 31):
        return kt
    else:
        c0 = xa_be_a64_peep_al_del_key(d, head(kt))
        t0 = xa_be_a64_peep_al_del_key(d, tail(kt))
        c1 = (c0 if (cval is None) else cons(cons(d, cval), c0))
        t1 = (t0 if (tval is None) else cons(cons(d, tval), t0))
        return cons(c1, t1)

# Filter `tag-m` across a call (`bl`): callee-saved `x19..x25` preserve their low 3 tag bits even across copying GC.
def xa_be_a64_peep_tag_keep_cs(tm, acc):
    if (tm is None):
        return acc
    else:
        p = head(tm)
        r = head(p)
        if ((r >= 19) and (r <= 25)):
            return xa_be_a64_peep_tag_keep_cs(tail(tm), cons(p, acc))
        else:
            return xa_be_a64_peep_tag_keep_cs(tail(tm), acc)

# Update `(const-m . tag-m)` across a `bl` call (clearing `const-m` and caller-saved `tag-m`, preserving callee-saved `tag-m`).
def xa_be_a64_peep_kt_bl(kt):
    if (tail(kt) is None):
        return cons(None, None)
    else:
        return cons(None, xa_be_a64_peep_tag_keep_cs(tail(kt), None))

# Single-pass check returning bitmask of whether `x16` (bit 0) and/or `x17` (bit 1) are upward-exposed after any label in `xs`.
def xa_be_a64_peep_regs1617_ue_loop(xs, in16, in17, ue):
    if ((xs is None) or al_num_eq(ue, 3)):
        return ue
    else:
        ins = head(xs)
        op = head(ins)
        if al_eq(op, sym("lbl")):
            return xa_be_a64_peep_regs1617_ue_loop(tail(xs), al_bool(al_num_eq((ue & 1), 0)), al_bool(al_num_eq((ue & 2), 0)), ue)
        elif ((not al_truthy(in16)) and (not al_truthy(in17))):
            return xa_be_a64_peep_regs1617_ue_loop(tail(xs), None, None, ue)
        elif (al_eq(op, sym("bl")) or al_eq(op, sym("ret")) or al_eq(op, sym("brk"))):
            return xa_be_a64_peep_regs1617_ue_loop(tail(xs), None, None, ue)
        elif (al_eq(op, sym("b")) or
            al_eq(op, sym("b-far")) or
            al_eq(op, sym("bcond")) or
            al_eq(op, sym("bcond-far")) or
            al_eq(op, sym("stp-pre")) or
            al_eq(op, sym("ldp-post")) or
            al_eq(op, sym("nop"))):
            return xa_be_a64_peep_regs1617_ue_loop(tail(xs), in16, in17, ue)
        elif (al_eq(op, sym("cbz")) or
            al_eq(op, sym("cbnz")) or
            al_eq(op, sym("cbz-far")) or
            al_eq(op, sym("cbnz-far")) or
            al_eq(op, sym("tbz")) or
            al_eq(op, sym("tbnz")) or
            al_eq(op, sym("tbz-far")) or
            al_eq(op, sym("tbnz-far"))):
            r = head(tail(ins))
            u16 = (al_equal(r, 16) if al_truthy(in16) else None)
            u17 = (al_equal(r, 17) if al_truthy(in17) else None)
            ue1 = (ue | ((1 if al_truthy(u16) else 0) | (2 if al_truthy(u17) else 0)))
            return xa_be_a64_peep_regs1617_ue_loop(tail(xs), (al_bool((not al_truthy(u16))) if al_truthy(in16) else None), (al_bool((not al_truthy(u17))) if al_truthy(in17) else None), ue1)
        else:
            n16 = (None if (not al_truthy(in16)) else (None if al_truthy(xa_be_a64_peep_kills_gpr_p(ins, 16)) else (True if al_truthy(xa_be_a64_peep_not_reads_gpr_p(ins, 16)) else sym("ue"))))
            n17 = (None if (not al_truthy(in17)) else (None if al_truthy(xa_be_a64_peep_kills_gpr_p(ins, 17)) else (True if al_truthy(xa_be_a64_peep_not_reads_gpr_p(ins, 17)) else sym("ue"))))
            ue1 = (ue | ((1 if al_eq(n16, sym("ue")) else 0) | (2 if al_eq(n17, sym("ue")) else 0)))
            return xa_be_a64_peep_regs1617_ue_loop(tail(xs), al_eq(n16, True), al_eq(n17, True), ue1)

# Check whether GPR `reg` (`16` or `17`) is ever upward-exposed (read before written) after any label in `xs`.
def xa_be_a64_peep_reg_ue_p(xs, reg, in_blk):
    if (xs is None):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if al_eq(op, sym("lbl")):
            return xa_be_a64_peep_reg_ue_p(tail(xs), reg, True)
        elif (not al_truthy(in_blk)):
            return xa_be_a64_peep_reg_ue_p(tail(xs), reg, None)
        elif (al_truthy(xa_be_a64_peep_kills_gpr_p(ins, reg)) or
            al_eq(op, sym("bl")) or
            al_eq(op, sym("ret")) or
            al_eq(op, sym("brk"))):
            return xa_be_a64_peep_reg_ue_p(tail(xs), reg, None)
        elif (al_eq(op, sym("b")) or
            al_eq(op, sym("b-far")) or
            al_eq(op, sym("bcond")) or
            al_eq(op, sym("bcond-far")) or
            al_eq(op, sym("stp-pre")) or
            al_eq(op, sym("ldp-post")) or
            al_eq(op, sym("nop"))):
            return xa_be_a64_peep_reg_ue_p(tail(xs), reg, in_blk)
        elif (al_eq(op, sym("cbz")) or
            al_eq(op, sym("cbnz")) or
            al_eq(op, sym("cbz-far")) or
            al_eq(op, sym("cbnz-far")) or
            al_eq(op, sym("tbz")) or
            al_eq(op, sym("tbnz")) or
            al_eq(op, sym("tbz-far")) or
            al_eq(op, sym("tbnz-far"))):
            if al_equal(nth(1, ins), reg):
                return True
            else:
                return xa_be_a64_peep_reg_ue_p(tail(xs), reg, in_blk)
        elif al_truthy(xa_be_a64_peep_not_reads_gpr_p(ins, reg)):
            return xa_be_a64_peep_reg_ue_p(tail(xs), reg, in_blk)
        else:
            return True

# Check whether `x16` is ever upward-exposed (read before written) after any label in `xs`.
def xa_be_a64_peep_x16_ue_p(xs, in_blk):
    return xa_be_a64_peep_reg_ue_p(xs, 16, in_blk)

# Prove `x16` is dead in straight-line `tail` (assuming `x16-ok-p` proves `x16` is never upward-exposed at any label).
def xa_be_a64_peep_x16_dead_tail_p(xs, x16_ok_p, fuel):
    if (not al_truthy(x16_ok_p)):
        return None
    elif ((xs is None) or (fuel <= 0)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if (al_truthy(xa_be_a64_peep_kills_gpr_p(ins, 16)) or
            al_eq(op, sym("lbl")) or
            al_eq(op, sym("b")) or
            al_eq(op, sym("b-far")) or
            al_eq(op, sym("bl")) or
            al_eq(op, sym("ret")) or
            al_eq(op, sym("brk"))):
            return True
        elif (al_eq(op, sym("bcond")) or
            al_eq(op, sym("bcond-far")) or
            al_eq(op, sym("stp-pre")) or
            al_eq(op, sym("ldp-post")) or
            al_eq(op, sym("nop"))):
            return xa_be_a64_peep_x16_dead_tail_p(tail(xs), x16_ok_p, al_wrap((fuel - 1)))
        elif (al_eq(op, sym("cbz")) or
            al_eq(op, sym("cbnz")) or
            al_eq(op, sym("cbz-far")) or
            al_eq(op, sym("cbnz-far")) or
            al_eq(op, sym("tbz")) or
            al_eq(op, sym("tbnz")) or
            al_eq(op, sym("tbz-far")) or
            al_eq(op, sym("tbnz-far"))):
            if al_equal(nth(1, ins), 16):
                return None
            else:
                return xa_be_a64_peep_x16_dead_tail_p(tail(xs), x16_ok_p, al_wrap((fuel - 1)))
        elif al_truthy(xa_be_a64_peep_not_reads_gpr_p(ins, 16)):
            return xa_be_a64_peep_x16_dead_tail_p(tail(xs), x16_ok_p, al_wrap((fuel - 1)))
        else:
            return None

# Statically evaluate `cmp c, imm` (`0 <= imm <= 4095`, signed fixnum `c`) under ARMv8 condition `cc`; returns `'t`, `'f`, or `'unk`.
def xa_be_a64_peep_eval_cmp_cc(cc, c, imm):
    if (al_equal(cc, "eq") or al_equal(cc, "e")):
        if al_num_eq(c, imm):
            return True
        else:
            return sym("f")
    elif al_equal(cc, "ne"):
        if (not al_num_eq(c, imm)):
            return True
        else:
            return sym("f")
    elif (al_equal(cc, "lt") or al_equal(cc, "l")):
        if (c < imm):
            return True
        else:
            return sym("f")
    elif al_equal(cc, "ge"):
        if (c >= imm):
            return True
        else:
            return sym("f")
    elif al_equal(cc, "le"):
        if (c <= imm):
            return True
        else:
            return sym("f")
    elif (al_equal(cc, "gt") or al_equal(cc, "g")):
        if (c > imm):
            return True
        else:
            return sym("f")
    elif (al_equal(cc, "cc") or al_equal(cc, "lo") or al_equal(cc, "b")):
        if ((c >= 0) and (c < imm)):
            return True
        else:
            return sym("f")
    elif (al_equal(cc, "cs") or al_equal(cc, "hs") or al_equal(cc, "ae")):
        if ((c < 0) or (c >= imm)):
            return True
        else:
            return sym("f")
    elif (al_equal(cc, "ls") or al_equal(cc, "be")):
        if ((c >= 0) and (c <= imm)):
            return True
        else:
            return sym("f")
    elif (al_equal(cc, "hi") or al_equal(cc, "a")):
        if ((c < 0) or (c > imm)):
            return True
        else:
            return sym("f")
    else:
        return sym("unk")

# Skip an optional `(b L_out)` before leading `(lbl L_out)` so un-inverted `b.le L_in; b L_out; L_out:` matches range fusion.
def xa_be_a64_peep_range_skip_b(tail_2, l_out):
    if (pairp(tail_2) and
        al_eq(head(head(tail_2)), sym("b")) and
        al_equal(nth(1, head(tail_2)), l_out) and
        al_truthy(xa_be_a64_peep_leading_lbl_p(tail(tail_2), l_out))):
        return tail(tail_2)
    else:
        return tail_2

# Try signed range-check fusion on `(cmp-i r lo)` + `r1` with active `copy-m` substitution on the second compare
# (handling direct `b.lt L_out`, un-inverted `b.ge L_mid; b L_out; L_mid:`, closed `[lo, hi]`, and half-open `[lo, hi)`):
# 1) `cmp r, lo; b.lt L_out; cmp r, hi; b.le L_in; [b L_out]; L_out:` -> `sub x16, r, lo; cmp x16, hi-lo; b.ls L_in`
# 2) `cmp r, lo; b.lt L_out; cmp r, hi; b.gt L_out`                   -> `sub x16, r, lo; cmp x16, hi-lo; b.hi L_out`
# 3) `cmp r, lo; b.lt L_out; cmp r, hi; b.lt L_in; [b L_out]; L_out:` -> `sub x16, r, lo; cmp x16, hi-lo; b.cc L_in`
# 4) `cmp r, lo; b.lt L_out; cmp r, hi; b.ge L_out`                   -> `sub x16, r, lo; cmp x16, hi-lo; b.cs L_out`
# Valid for all 64-bit signed `r` when `0 <= lo <= hi <= 4095` (`lo < hi` for half-open), NZCV flags and `x16` are dead.
# local
def xa_be_a64_peep_fold_range_cm(r, lo, r1, ref_m, flag_m, x16_ok_p, copy_m):
    if ((not al_truthy(x16_ok_p)) or
        (r < 0) or
        (r > 28) or
        al_num_eq(r, 16) or
        (lo < 0) or
        (lo > 4095) or
        (not (pairp(r1) and pairp(tail(r1)) and pairp(tail(tail(r1)))))):
        return None
    else:
        b1 = head(r1)
        s1 = (cons(nth(2, b1), tail(r1)) if (al_eq(head(b1), sym("bcond")) and (al_equal(nth(1, b1), "lt") or al_equal(nth(1, b1), "l"))) else (cons(nth(1, nth(1, r1)), tail(tail(tail(r1)))) if (al_eq(head(b1), sym("bcond")) and
            al_equal(nth(1, b1), "ge") and
            al_eq(head(nth(1, r1)), sym("b")) and
            al_eq(head(nth(2, r1)), sym("lbl")) and
            al_equal(nth(1, nth(2, r1)), nth(2, b1)) and
            al_equal(ref_m.get(nth(2, b1)), 1)) else None))
        if ((s1 is None) or (not (pairp(tail(s1)) and pairp(tail(tail(s1)))))):
            return None
        else:
            l_out = head(s1)
            after1 = tail(s1)
            c2 = head(after1)
            b2 = nth(1, after1)
            tail0 = tail(tail(after1))
            if (al_eq(head(c2), sym("cmp-i")) and
                al_num_eq(xa_be_a64_peep_cp_reg(nth(1, c2), copy_m), r) and
                al_truthy((lambda hi: (al_bool((hi >= lo)) and al_bool((hi <= 4095))))(nth(2, c2))) and
                al_eq(head(b2), sym("bcond"))):
                hi = nth(2, c2)
                cc2 = nth(1, b2)
                l_tgt = nth(2, b2)
                tail1 = xa_be_a64_peep_range_skip_b(tail0, l_out)
                if (al_equal(cc2, "le") and
                    al_truthy(xa_be_a64_peep_leading_lbl_p(tail1, l_out)) and
                    al_truthy(xa_be_a64_peep_flags_dead_both_p(tail1, l_tgt, flag_m)) and
                    al_truthy(xa_be_a64_peep_x16_dead_tail_p(tail1, x16_ok_p, 12))):
                    return cons(
                        [sym("sub-i"), 16, r, lo],
                        cons([sym("cmp-i"), 16, al_wrap((hi - lo))], cons([sym("bcond"), "ls", l_tgt], tail1))
                    )
                elif ((al_equal(cc2, "gt") or al_equal(cc2, "g")) and
                    al_equal(l_tgt, l_out) and
                    al_truthy(xa_be_a64_peep_flags_dead_both_p(tail0, l_out, flag_m)) and
                    al_truthy(xa_be_a64_peep_x16_dead_tail_p(tail0, x16_ok_p, 12))):
                    return cons(
                        [sym("sub-i"), 16, r, lo],
                        cons([sym("cmp-i"), 16, al_wrap((hi - lo))], cons([sym("bcond"), "hi", l_out], tail0))
                    )
                elif ((hi > lo) and
                    (al_equal(cc2, "lt") or al_equal(cc2, "l")) and
                    al_truthy(xa_be_a64_peep_leading_lbl_p(tail1, l_out)) and
                    al_truthy(xa_be_a64_peep_flags_dead_both_p(tail1, l_tgt, flag_m)) and
                    al_truthy(xa_be_a64_peep_x16_dead_tail_p(tail1, x16_ok_p, 12))):
                    return cons(
                        [sym("sub-i"), 16, r, lo],
                        cons([sym("cmp-i"), 16, al_wrap((hi - lo))], cons([sym("bcond"), "cc", l_tgt], tail1))
                    )
                elif ((hi > lo) and
                    al_equal(cc2, "ge") and
                    al_equal(l_tgt, l_out) and
                    al_truthy(xa_be_a64_peep_flags_dead_both_p(tail0, l_out, flag_m)) and
                    al_truthy(xa_be_a64_peep_x16_dead_tail_p(tail0, x16_ok_p, 12))):
                    return cons(
                        [sym("sub-i"), 16, r, lo],
                        cons([sym("cmp-i"), 16, al_wrap((hi - lo))], cons([sym("bcond"), "cs", l_out], tail0))
                    )
                else:
                    return None
            else:
                return None

# Public wrapper for signed range-check fusion with empty `copy-m`.
def xa_be_a64_peep_fold_range(r, lo, r1, ref_m, flag_m, x16_ok_p):
    return xa_be_a64_peep_fold_range_cm(r, lo, r1, ref_m, flag_m, x16_ok_p, None)

# Record/intersect forward-only incoming edge state `(copy and slot ext const tag csig mvclr)` at local label `tgt`.
# Strip `x16`/`x17` from every register-tracked map to preserve strict intra-block scratch register discipline.
def xa_be_a64_peep_record_edge(tgt, copy_m, and_m, slot_m, ext_m, kt, cmp_sig, mvclr_p, back_m, edge_m):
    if ((not al_truthy(xa_be_a64_peep_local_lbl_p(tgt))) or (tgt in back_m)):
        return edge_m
    else:
        cm0 = (
            None
            if (copy_m is None)
            else xa_be_a64_peep_al_del_copy(17, xa_be_a64_peep_al_del_copy(16, copy_m, None), None)
        )
        am0 = (
            None
            if (and_m is None)
            else xa_be_a64_peep_al_del_and(17, xa_be_a64_peep_al_del_and(16, and_m, None), None)
        )
        sm0 = (
            None
            if (slot_m is None)
            else xa_be_a64_peep_al_del_slot_reg(17, xa_be_a64_peep_al_del_slot_reg(16, slot_m, None), None)
        )
        em0 = (
            None
            if (ext_m is None)
            else xa_be_a64_peep_al_del_ext(17, xa_be_a64_peep_al_del_ext(16, ext_m, None), None)
        )
        kc0 = xa_be_a64_peep_al_del_key(17, xa_be_a64_peep_al_del_key(16, head(kt)))
        kt0 = xa_be_a64_peep_al_del_key(17, xa_be_a64_peep_al_del_key(16, tail(kt)))
        cs0 = xa_be_a64_peep_csig_kill(17, xa_be_a64_peep_csig_kill(16, cmp_sig))
        if (not (tgt in edge_m)):
            return map_put(edge_m, tgt, [cm0, am0, sm0, em0, kc0, kt0, cs0, mvclr_p])
        else:
            prev = edge_m.get(tgt)
            return map_put(edge_m, tgt, [
                xa_be_a64_peep_al_isect(nth(0, prev), cm0, None),
                xa_be_a64_peep_al_isect(nth(1, prev), am0, None),
                xa_be_a64_peep_al_isect(nth(2, prev), sm0, None),
                xa_be_a64_peep_al_isect(nth(3, prev), em0, None),
                xa_be_a64_peep_const_isect(nth(4, prev), kc0, None),
                xa_be_a64_peep_al_isect(nth(5, prev), kt0, None),
                (cs0 if al_equal(nth(6, prev), cs0) else None),
                (mvclr_p if al_truthy(nth(7, prev)) else None)
            ])

# Derive branch-sensitive `(taken-kt . fall-kt)` for `(bcond cc tgt)` using `cmp-sig` and `and-m`.
def xa_be_a64_peep_refine_bcond(cc, cmp_sig, and_m, kt):
    if (cmp_sig is None):
        return cons(kt, kt)
    else:
        ci = nth(0, cmp_sig)
        cop = head(ci)
        if (al_eq(cop, sym("cmp-i")) and (nth(1, ci) < 31)):
            r = nth(1, ci)
            imm = nth(2, ci)
            am_hit = (
                xa_be_a64_peep_al_get(r, and_m)
                if ((imm >= 0) and (imm <= 7) and (not (and_m is None)))
                else None
            )
            tag_base = (
                nth(0, am_hit)
                if (pairp(am_hit) and
                    al_eq(nth(1, am_hit), sym("and-bm")) and
                    al_equal(nth(2, am_hit), 0) and
                    al_equal(nth(3, am_hit), 2))
                else -1
            )
            eq_kt0 = xa_be_a64_peep_kt_set(r, imm, (imm & 7), kt)
            eq_kt = (
                xa_be_a64_peep_kt_set(tag_base, xa_be_a64_peep_al_get(tag_base, head(eq_kt0)), imm, eq_kt0)
                if (tag_base >= 0)
                else eq_kt0
            )
            ne_kt = (
                xa_be_a64_peep_kt_set(r, sym("nz"), xa_be_a64_peep_al_get(r, tail(kt)), kt)
                if (al_num_eq(imm, 0) and (xa_be_a64_peep_al_get(r, head(kt)) is None))
                else kt
            )
            if (al_equal(cc, "eq") or al_equal(cc, "e")):
                return cons(eq_kt, ne_kt)
            elif al_equal(cc, "ne"):
                return cons(ne_kt, eq_kt)
            else:
                return cons(kt, kt)
        elif (al_eq(cop, sym("tst-bm")) and
            (nth(1, ci) < 31) and
            al_equal(nth(2, ci), 0) and
            al_equal(nth(3, ci), 2)):
            r = nth(1, ci)
            z_kt = xa_be_a64_peep_kt_set(r, xa_be_a64_peep_al_get(r, head(kt)), 0, kt)
            if (al_equal(cc, "eq") or al_equal(cc, "e")):
                return cons(z_kt, kt)
            elif al_equal(cc, "ne"):
                return cons(kt, z_kt)
            else:
                return cons(kt, kt)
        else:
            return cons(kt, kt)

# Single-pass O(n) forward AArch64 peephole optimizer with forward-edge state intersection (`edge-m`),
# branch-sensitive `const-m`/`tag-m` propagation, static branch folding, signed range-check fusion,
# `[x28+224]` clear tracking, and `fpd-env` x29-derived alias tracking.
# `cfg` is `(vec ref-m flag-m ret1-m back-m sv-m x16-ok-p)`.
def xa_be_a64_peep_run_r6(xs, cfg, safe_slot_min, fpd_env, fpd, copy_m, and_m, slot_m0, qslot_m0, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins0 = head(xs)
        ins = (ins0 if (copy_m is None) else xa_be_a64_peep_copy_prop(ins0, copy_m))
        r1 = tail(xs)
        op = head(ins)
        fpd_hit = (xa_be_a64_peep_fpd_store_hit_p(ins, fpd) if (not al_num_eq(fpd, 0)) else None)
        slot_m = (None if al_truthy(fpd_hit) else slot_m0)
        qslot_m = (None if al_truthy(fpd_hit) else qslot_m0)
        fpd1 = (0 if (fpd_env is None) else xa_be_a64_peep_fpd_step(ins, fpd, fpd_env, safe_slot_min))
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("lbl")):
            lbl = head(tail(ins))
            ref_m = cfg[0]
            back_m = cfg[3]
            fall_p = (
                al_bool((acc is None)) or
                al_bool((not al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("brk")) or al_equal(__xar_k, sym("br")) else None))(head(head(acc))))))
            )
            acc1 = xa_be_a64_peep_trim_acc_lbl(acc, lbl)
            if (al_truthy(xa_be_a64_peep_local_lbl_p(lbl)) and (not (lbl in ref_m))):
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc1)
            elif (al_truthy(xa_be_a64_peep_local_lbl_p(lbl)) and (not (lbl in back_m)) and (lbl in edge_m)):
                ec = edge_m.get(lbl)
                cm_in = (xa_be_a64_peep_al_isect(copy_m, nth(0, ec), None) if al_truthy(fall_p) else nth(0, ec))
                am_in = (xa_be_a64_peep_al_isect(and_m, nth(1, ec), None) if al_truthy(fall_p) else nth(1, ec))
                sm_in = (xa_be_a64_peep_al_isect(slot_m, nth(2, ec), None) if al_truthy(fall_p) else nth(2, ec))
                em_in = (xa_be_a64_peep_al_isect(ext_m, nth(3, ec), None) if al_truthy(fall_p) else nth(3, ec))
                kc_in = (xa_be_a64_peep_const_isect(head(kt), nth(4, ec), None) if al_truthy(fall_p) else nth(4, ec))
                kt_in = (xa_be_a64_peep_al_isect(tail(kt), nth(5, ec), None) if al_truthy(fall_p) else nth(5, ec))
                cs_in = ((cmp_sig if al_equal(cmp_sig, nth(6, ec)) else None) if al_truthy(fall_p) else nth(6, ec))
                mv_in = ((nth(7, ec) if al_truthy(mvclr_p) else None) if al_truthy(fall_p) else nth(7, ec))
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm_in, am_in, sm_in, None, em_in, cons(kc_in, kt_in), cs_in, mv_in, edge_m, cons(ins, acc1))
            else:
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, None, None, None, None, None, cons(None, None), None, None, edge_m, cons(ins, acc1))
        elif al_equal(__xar_case_k, sym("mov-rr")):
            d = head(tail(ins))
            s = nth(2, ins)
            fmo = (
                (
                    lambda f0:
                        (f0 if (not (f0 is None)) else xa_be_a64_peep_fold_mov_mem(d, s, head(r1), tail(r1)))
                )(xa_be_a64_peep_fold_mov_op(d, s, head(r1)))
                if ((d < 31) and (s < 31) and (not al_num_eq(d, 29)) and (not al_num_eq(d, s)) and pairp(r1))
                else None
            )
            fmc = (
                xa_be_a64_peep_fold_mov_cmp_br(d, s, r1, cfg[2])
                if ((fmo is None) and (d < 31) and (s < 31) and (not al_num_eq(d, 29)) and (not al_num_eq(d, s)))
                else None
            )
            if al_equal(d, s):
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            elif (not (fmo is None)):
                return xa_be_a64_peep_run_r6(cons(fmo, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            elif (not (fmc is None)):
                return xa_be_a64_peep_run_r6(fmc, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            elif ((d < 31) and
                (not al_num_eq(d, 29)) and
                pairp(r1) and
                al_truthy(xa_be_a64_peep_kills_gpr_p(head(r1), d))):
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            elif ((d < 31) and
                (s < 31) and
                (not (copy_m is None)) and
                al_truthy((
                    lambda c1, c2:
                        (
                            (al_bool((not (c1 is None))) and al_bool(al_num_eq(c1, s))) or
                            (al_bool((not (c2 is None))) and al_bool(al_num_eq(c2, d)))
                        )
                )(xa_be_a64_peep_al_get(d, copy_m), xa_be_a64_peep_al_get(s, copy_m)))):
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            elif ((d < 31) and (s < 31)):
                cm1 = cons(cons(d, s), (None if (copy_m is None) else xa_be_a64_peep_al_del_copy(d, copy_m, None)))
                am1 = (None if (and_m is None) else xa_be_a64_peep_al_del_and(d, and_m, None))
                fp_ref = al_bool(al_num_eq(s, 29))
                sm1 = (None if al_truthy(fp_ref) else (None if (slot_m is None) else xa_be_a64_peep_al_del_slot_reg(d, slot_m, None)))
                qsm1 = (None if al_truthy(fp_ref) else qslot_m)
                sext = (None if (ext_m is None) else xa_be_a64_peep_al_get(s, ext_m))
                em0 = (None if (ext_m is None) else xa_be_a64_peep_al_del_ext(d, ext_m, None))
                em1 = (em0 if (sext is None) else cons(cons(d, sext), em0))
                sc = (None if (head(kt) is None) else xa_be_a64_peep_al_get(s, head(kt)))
                st = (None if (tail(kt) is None) else xa_be_a64_peep_al_get(s, tail(kt)))
                kt1 = xa_be_a64_peep_kt_set(d, sc, st, kt)
                cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig)
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qsm1, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
            else:
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, None, None, None, None, None, cons(None, None), None, None, edge_m, cons(ins, acc))
        elif al_equal(__xar_case_k, sym("b")):
            tgt = head(tail(ins))
            back_m = cfg[3]
            if al_truthy(xa_be_a64_peep_leading_lbl_p(r1, tgt)):
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            elif (pairp(acc) and
                al_truthy((
                    lambda op0:
                        (
                            xa_be_a64_peep_leading_lbl_p(r1, xa_be_a64_peep_br_tgt(head(acc)))
                            if (al_eq(op0, sym("bcond")) or
                                al_eq(op0, sym("cbz")) or
                                al_eq(op0, sym("cbnz")) or
                                al_eq(op0, sym("tbz")) or
                                al_eq(op0, sym("tbnz")))
                            else None
                        )
                )(head(head(acc))))):
                inv = xa_be_a64_peep_invert_br(head(acc), tgt)
                em1 = xa_be_a64_peep_record_edge(tgt, copy_m, and_m, slot_m, ext_m, kt, cmp_sig, mvclr_p, back_m, edge_m)
                if (not (inv is None)):
                    return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, None, None, None, None, None, cons(None, None), None, None, em1, cons(inv, tail(acc)))
                else:
                    return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, None, None, None, None, None, cons(None, None), None, None, em1, cons(ins, acc))
            else:
                em1 = xa_be_a64_peep_record_edge(tgt, copy_m, and_m, slot_m, ext_m, kt, cmp_sig, mvclr_p, back_m, edge_m)
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, None, None, None, None, None, cons(None, None), None, None, em1, cons(ins, acc))
        else:
            return xa_be_a64_peep_run_r6_g2(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1)

# Dispatch group 2 of `xa-be-a64-peep-run-r6` covering the `bcond cbz cbnz tbz tbnz` arm, split out to
# respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g3`.
# local
def xa_be_a64_peep_run_r6_g2(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")):
        tgt = xa_be_a64_peep_br_tgt(ins)
        ref_m = cfg[0]
        flag_m = cfg[1]
        r1s = xa_be_a64_peep_skip_unref_lbls(r1, ref_m)
        back_m = cfg[3]
        select_ex = xa_be_a64_peep_fold_select_ex(ins, r1, tgt, ref_m, back_m, flag_m, cfg[5])
        stat = ((
            lambda cv:
                (sym("unk") if (cv is None) else ((True if al_eq(op, sym("cbz")) else sym("f")) if al_equal(cv, 0) else (sym("f") if al_eq(op, sym("cbz")) else True)))
        )((None if (head(kt) is None) else xa_be_a64_peep_al_get(nth(1, ins), head(kt)))) if (al_eq(op, sym("cbz")) or al_eq(op, sym("cbnz"))) else ((
            lambda r:
                (
                    lambda bit:
                        (
                            lambda cv:
                                (
                                    lambda tv:
                                        ((
                                            lambda set_p:
                                                ((True if al_truthy(set_p) else sym("f")) if al_eq(op, sym("tbnz")) else (sym("f") if al_truthy(set_p) else True))
                                        )((
                                                al_bool((cv < 0))
                                                if al_num_eq(bit, 63)
                                                else al_bool((not al_num_eq((cv & al_wrap((1 << (bit & 63)))), 0)))
                                            )) if (numberp(cv) and ((bit <= 59) or al_num_eq(bit, 63))) else ((
                                            lambda set_p:
                                                ((True if al_truthy(set_p) else sym("f")) if al_eq(op, sym("tbnz")) else (sym("f") if al_truthy(set_p) else True))
                                        )(al_bool((not al_num_eq((tv & al_wrap((1 << (bit & 63)))), 0)))) if (not (tv is None)) else sym("unk")))
                                )((xa_be_a64_peep_al_get(r, tail(kt)) if ((bit <= 2) and (not (tail(kt) is None))) else None))
                        )((None if (head(kt) is None) else xa_be_a64_peep_al_get(r, head(kt))))
                )(nth(2, ins))
        )(nth(1, ins)) if (al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz"))) else ((
            lambda ci:
                (
                    lambda r:
                        (
                            lambda imm:
                                (
                                    lambda cc:
                                        (
                                            lambda cv:
                                                (
                                                    lambda tv:
                                                        (xa_be_a64_peep_eval_cmp_cc(cc, cv, imm) if numberp(cv) else (sym("f") if (al_eq(cv, sym("nz")) and al_num_eq(imm, 0) and (al_equal(cc, "eq") or al_equal(cc, "e"))) else (True if (al_eq(cv, sym("nz")) and al_num_eq(imm, 0) and al_equal(cc, "ne")) else (sym("f") if ((not (tv is None)) and
                                                            (not al_num_eq((imm & 7), tv)) and
                                                            (al_equal(cc, "eq") or al_equal(cc, "e"))) else (True if ((not (tv is None)) and (not al_num_eq((imm & 7), tv)) and al_equal(cc, "ne")) else sym("unk"))))))
                                                )((None if (tail(kt) is None) else xa_be_a64_peep_al_get(r, tail(kt))))
                                        )((None if (head(kt) is None) else xa_be_a64_peep_al_get(r, head(kt))))
                                )(nth(1, ins))
                        )(nth(2, ci))
                )(nth(1, ci))
        )(nth(0, cmp_sig)) if (al_eq(op, sym("bcond")) and
            (not (cmp_sig is None)) and
            al_eq(head(nth(0, cmp_sig)), sym("cmp-i"))) else sym("unk"))))
        if al_eq(stat, sym("f")):
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif al_eq(stat, True):
            return xa_be_a64_peep_run_r6(cons([sym("b"), tgt], r1), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif (not (select_ex is None)):
            return xa_be_a64_peep_run_r6(xa_append_fast(head(select_ex), tail(select_ex)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif al_truthy(xa_be_a64_peep_leading_lbl_p(r1, tgt)):
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif (pairp(r1s) and
            al_eq(head(head(r1s)), sym("b")) and
            al_truthy(xa_be_a64_peep_leading_lbl_p(tail(r1s), tgt))):
            tgt2 = nth(1, head(r1s))
            inv = xa_be_a64_peep_invert_br(ins, tgt2)
            if (not (inv is None)):
                if al_truthy(xa_be_a64_peep_leading_lbl_p(tail(r1s), tgt2)):
                    return xa_be_a64_peep_run_r6(tail(r1s), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                else:
                    return xa_be_a64_peep_run_r6(cons(inv, tail(r1s)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            else:
                em1 = xa_be_a64_peep_record_edge(tgt, copy_m, and_m, slot_m, ext_m, kt, cmp_sig, mvclr_p, back_m, edge_m)
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, em1, cons(ins, acc))
        else:
            ref_pr = ((
                lambda r:
                    cons(
                        xa_be_a64_peep_kt_set(r, 0, 0, kt),
                        (
                            xa_be_a64_peep_kt_set(r, sym("nz"), xa_be_a64_peep_al_get(r, tail(kt)), kt)
                            if (xa_be_a64_peep_al_get(r, head(kt)) is None)
                            else kt
                        )
                    )
            )(nth(1, ins)) if al_eq(op, sym("cbz")) else ((
                lambda r:
                    cons(
                        (
                            xa_be_a64_peep_kt_set(r, sym("nz"), xa_be_a64_peep_al_get(r, tail(kt)), kt)
                            if (xa_be_a64_peep_al_get(r, head(kt)) is None)
                            else kt
                        ),
                        xa_be_a64_peep_kt_set(r, 0, 0, kt)
                    )
            )(nth(1, ins)) if al_eq(op, sym("cbnz")) else (xa_be_a64_peep_refine_bcond(nth(1, ins), cmp_sig, and_m, kt) if al_eq(op, sym("bcond")) else cons(kt, kt))))
            em1 = xa_be_a64_peep_record_edge(tgt, copy_m, and_m, slot_m, ext_m, head(ref_pr), cmp_sig, mvclr_p, back_m, edge_m)
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, tail(ref_pr), cmp_sig, mvclr_p, em1, cons(ins, acc))
    else:
        return xa_be_a64_peep_run_r6_g3(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1)

# Dispatch group 3 of `xa-be-a64-peep-run-r6` covering the `cmp-i` through `cmp-r tst-r cmp-r-lsl cmp-r-lsr cmp-r...` arms, split out to
# respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g4`.
# local
def xa_be_a64_peep_run_r6_g3(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("cmp-i")):
        r = head(tail(ins))
        imm = nth(2, ins)
        flag_m = cfg[1]
        next_bcond = (pairp(r1) and al_eq(head(head(r1)), sym("bcond")))
        st_br = (
            (
                lambda cv, tv:
                    (
                        (
                            lambda cc1:
                                (
                                    lambda raw:
                                        (sym("f") if (al_eq(raw, sym("f")) and al_truthy(xa_be_a64_peep_flags_dead_next_p(tail(r1), flag_m, 16))) else (True if (al_eq(raw, True) and
                                            al_truthy((
                                                lambda btgt:
                                                    (al_bool((not al_truthy(xa_be_a64_peep_local_lbl_p(btgt)))) or al_bool((btgt in flag_m)))
                                            )(nth(2, head(r1))))) else sym("unk")))
                                )((xa_be_a64_peep_eval_cmp_cc(cc1, cv, imm) if numberp(cv) else (sym("f") if (al_eq(cv, sym("nz")) and al_num_eq(imm, 0) and (al_equal(cc1, "eq") or al_equal(cc1, "e"))) else (True if (al_eq(cv, sym("nz")) and al_num_eq(imm, 0) and al_equal(cc1, "ne")) else (sym("f") if ((not (tv is None)) and
                                        (not al_num_eq((imm & 7), tv)) and
                                        (al_equal(cc1, "eq") or al_equal(cc1, "e"))) else (True if ((not (tv is None)) and (not al_num_eq((imm & 7), tv)) and al_equal(cc1, "ne")) else sym("unk")))))))
                        )(nth(1, head(r1)))
                        if ((not (cv is None)) or (not (tv is None)))
                        else sym("unk")
                    )
            )((None if (head(kt) is None) else xa_be_a64_peep_al_get(r, head(kt))), (None if (tail(kt) is None) else xa_be_a64_peep_al_get(r, tail(kt))))
            if (al_truthy(next_bcond) and (r < 31) and ((not (head(kt) is None)) or (not (tail(kt) is None))))
            else sym("unk")
        )
        rng = (
            xa_be_a64_peep_fold_range_cm(r, imm, r1, cfg[0], flag_m, cfg[5], copy_m)
            if (al_truthy(next_bcond) and al_eq(st_br, sym("unk")))
            else None
        )
        if al_eq(st_br, sym("f")):
            return xa_be_a64_peep_run_r6(tail(r1), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif al_eq(st_br, True):
            return xa_be_a64_peep_run_r6(cons([sym("b"), nth(2, head(r1))], tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif (not (rng is None)):
            return xa_be_a64_peep_run_r6(rng, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif (al_equal(imm, 0) and
            (r < 31) and
            pairp(r1) and
            al_eq(head(head(r1)), sym("bcond")) and
            al_truthy((
                lambda cc1:
                    (
                        al_equal(cc1, "eq") or
                        (
                            al_equal(cc1, "e") or
                            (
                                al_equal(cc1, "ne") or
                                (
                                    al_equal(cc1, "lt") or
                                    (
                                        al_equal(cc1, "l") or
                                        (
                                            al_equal(cc1, "ge") or
                                            (
                                                al_equal(cc1, "ls") or
                                                (
                                                    al_equal(cc1, "be") or
                                                    (
                                                        al_equal(cc1, "hi") or
                                                        (
                                                            al_equal(cc1, "a") or
                                                            (
                                                                al_equal(cc1, "cc") or
                                                                (
                                                                    al_equal(cc1, "lo") or
                                                                    (al_equal(cc1, "b") or (al_equal(cc1, "cs") or (al_equal(cc1, "hs") or al_equal(cc1, "ae"))))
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
            )(nth(1, head(r1))))):
            cc1 = nth(1, head(r1))
            tgt1 = nth(2, head(r1))
            if (al_equal(cc1, "cc") or al_equal(cc1, "lo") or al_equal(cc1, "b")):
                if al_truthy(xa_be_a64_peep_flags_dead_next_p(tail(r1), flag_m, 16)):
                    return xa_be_a64_peep_run_r6(tail(r1), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                else:
                    return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, [ins, r, -1], mvclr_p, edge_m, cons(ins, acc))
            elif (al_equal(cc1, "cs") or al_equal(cc1, "hs") or al_equal(cc1, "ae")):
                if ((not al_truthy(xa_be_a64_peep_local_lbl_p(tgt1))) or (tgt1 in flag_m)):
                    return xa_be_a64_peep_run_r6(cons([sym("b"), tgt1], tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                else:
                    return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, [ins, r, -1], mvclr_p, edge_m, cons(ins, acc))
            elif al_truthy(xa_be_a64_peep_flags_dead_both_p(tail(r1), tgt1, flag_m)):
                br1 = ([sym("cbz"), r, tgt1] if (al_equal(cc1, "eq") or al_equal(cc1, "e") or al_equal(cc1, "ls") or al_equal(cc1, "be")) else ([sym("cbnz"), r, tgt1] if (al_equal(cc1, "ne") or al_equal(cc1, "hi") or al_equal(cc1, "a")) else ([sym("tbnz"), r, 63, tgt1] if (al_equal(cc1, "lt") or al_equal(cc1, "l")) else [sym("tbz"), r, 63, tgt1])))
                return xa_be_a64_peep_run_r6(cons(br1, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            else:
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, [ins, r, -1], mvclr_p, edge_m, cons(ins, acc))
        elif ((not (cmp_sig is None)) and al_equal(nth(0, cmp_sig), ins)):
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        else:
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, [ins, r, -1], mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("tst-bm")):
        if (al_equal(nth(3, ins), 0) and
            (head(tail(ins)) < 31) and
            pairp(r1) and
            al_eq(head(head(r1)), sym("bcond")) and
            (al_equal(nth(1, head(r1)), "eq") or al_equal(nth(1, head(r1)), "ne")) and
            al_truthy(xa_be_a64_peep_flags_dead_both_p(tail(r1), nth(2, head(r1)), cfg[1]))):
            tb = [
                (sym("tbz") if al_equal(nth(1, head(r1)), "eq") else sym("tbnz")),
                nth(1, ins),
                (al_wrap((64 - nth(2, ins))) & 63),
                nth(2, head(r1))
            ]
            return xa_be_a64_peep_run_r6(cons(tb, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif ((not (cmp_sig is None)) and al_equal(nth(0, cmp_sig), ins)):
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        else:
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, [ins, nth(1, ins), -1], mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("cmn-i")) or al_equal(__xar_case_k, sym("cmp-i12")) or al_equal(__xar_case_k, sym("cmn-i12")) or al_equal(__xar_case_k, sym("tst-bm0")):
        if ((not (cmp_sig is None)) and al_equal(nth(0, cmp_sig), ins)):
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        else:
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, [ins, nth(1, ins), -1], mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("cmp-r")) or al_equal(__xar_case_k, sym("tst-r")) or al_equal(__xar_case_k, sym("cmp-r-lsl")) or al_equal(__xar_case_k, sym("cmp-r-lsr")) or al_equal(__xar_case_k, sym("cmp-r-asr")) or al_equal(__xar_case_k, sym("tst-r-lsl")) or al_equal(__xar_case_k, sym("tst-r-lsr")) or al_equal(__xar_case_k, sym("tst-r-asr")):
        if ((not (cmp_sig is None)) and al_equal(nth(0, cmp_sig), ins)):
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        else:
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, [ins, nth(1, ins), nth(2, ins)], mvclr_p, edge_m, cons(ins, acc))
    else:
        return xa_be_a64_peep_run_r6_g4(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1)

# Dispatch group 4 of `xa-be-a64-peep-run-r6` covering the `add-i sub-i` through `ubfm sbfm` arms, split out to
# respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g5`.
# local
def xa_be_a64_peep_run_r6_g4(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")):
        retgt = xa_be_a64_peep_try_retarget(ins, r1)
        if (al_equal(nth(1, ins), nth(2, ins)) and al_equal(nth(3, ins), 0)):
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif (not (retgt is None)):
            return xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        else:
            aa = (xa_be_a64_peep_fold_add_add(ins, head(r1)) if pairp(r1) else None)
            if al_eq(aa, sym("nop")):
                return xa_be_a64_peep_run_r6(tail(r1), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            elif (not (aa is None)):
                return xa_be_a64_peep_run_r6(cons(aa, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            else:
                folded = (xa_be_a64_peep_fold_add_load(ins, head(r1)) if pairp(r1) else None)
                if (not (folded is None)):
                    return xa_be_a64_peep_run_r6(cons(folded, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                else:
                    d = nth(1, ins)
                    rn = nth(2, ins)
                    imm = nth(3, ins)
                    sig = (
                        [rn, op, imm]
                        if ((d < 31) and (rn < 31) and (not al_num_eq(d, rn)) and (not al_num_eq(rn, 29)))
                        else None
                    )
                    cur = (None if ((sig is None) or (and_m is None)) else xa_be_a64_peep_al_get(d, and_m))
                    if ((not (sig is None)) and al_equal(cur, sig)):
                        return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                    else:
                        cm1 = (
                            xa_be_a64_peep_al_del_copy(d, copy_m, None)
                            if ((d < 31) and (not (copy_m is None)))
                            else copy_m
                        )
                        am0 = (xa_be_a64_peep_al_del_and(d, and_m, None) if ((d < 31) and (not (and_m is None))) else and_m)
                        am1 = (am0 if (sig is None) else cons(cons(d, sig), am0))
                        em1 = (xa_be_a64_peep_al_del_ext(d, ext_m, None) if ((d < 31) and (not (ext_m is None))) else ext_m)
                        fp_ref = al_equal(rn, 29)
                        sm1 = (None if al_truthy(fp_ref) else (xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) if ((d < 31) and (not (slot_m is None))) else slot_m))
                        qsm1 = (None if al_truthy(fp_ref) else qslot_m)
                        kt1 = xa_be_a64_peep_kt_kill(d, kt)
                        cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig)
                        return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qsm1, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")):
        d = nth(1, ins)
        rn = nth(2, ins)
        immr = nth(3, ins)
        imms = nth(4, ins)
        is_lsl = (
            al_eq(op, sym("ubfm")) and
            (al_bool((immr >= 1)) and al_bool(al_num_eq(imms, al_wrap((immr - 1)))))
        )
        lsl_k = (al_wrap((64 - immr)) if al_truthy(is_lsl) else 0)
        retgt = xa_be_a64_peep_try_retarget(ins, r1)
        sh_alu = (
            xa_be_a64_peep_fold_shift_alu_ex(ins, head(r1), tail(r1))
            if ((retgt is None) and pairp(r1))
            else None
        )
        if (not (retgt is None)):
            return xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif (al_num_eq(immr, 0) and
            (d < 31) and
            (rn < 31) and
            (not (ext_m is None)) and
            al_truthy(xa_be_a64_peep_ext_redundant_p(xa_be_a64_peep_al_get(rn, ext_m), al_eq(op, sym("sbfm")), imms))):
            if al_num_eq(d, rn):
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            else:
                return xa_be_a64_peep_run_r6(cons([sym("mov-rr"), d, rn], r1), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif (al_truthy(is_lsl) and
            (d < 31) and
            (rn < 31) and
            pairp(r1) and
            al_eq(head(head(r1)), sym("and-bm")) and
            (nth(1, head(r1)) < 31) and
            al_equal(nth(2, head(r1)), d) and
            (nth(3, head(r1)) >= 1) and
            al_num_eq(nth(4, head(r1)), al_wrap((nth(3, head(r1)) - 1))) and
            (al_wrap((64 - nth(3, head(r1)))) <= lsl_k)):
            d2 = nth(1, head(r1))
            return xa_be_a64_peep_run_r6((cons(ins, tail(r1)) if al_equal(d2, d) else cons(ins, cons([sym("mov-rr"), d2, d], tail(r1)))), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif (al_truthy(is_lsl) and
            (d < 31) and
            (rn < 31) and
            pairp(r1) and
            (al_eq(head(head(r1)), sym("sbfm")) or al_eq(head(head(r1)), sym("ubfm"))) and
            al_equal(nth(1, head(r1)), d) and
            al_equal(nth(2, head(r1)), d) and
            (nth(3, head(r1)) >= lsl_k) and
            al_equal(nth(4, head(r1)), 63)):
            return xa_be_a64_peep_run_r6(cons([head(head(r1)), d, rn, al_wrap((nth(3, head(r1)) - lsl_k)), al_wrap((63 - lsl_k))], tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif (al_eq(op, sym("sbfm")) and
            al_num_eq(imms, 63) and
            (d < 31) and
            (rn < 31) and
            pairp(r1) and
            al_eq(head(head(r1)), sym("sbfm")) and
            al_equal(nth(1, head(r1)), d) and
            al_equal(nth(2, head(r1)), d) and
            al_equal(nth(3, head(r1)), 0) and
            (al_wrap((immr + nth(4, head(r1)))) <= 63)):
            return xa_be_a64_peep_run_r6(cons([sym("sbfm"), d, rn, immr, al_wrap((immr + nth(4, head(r1))))], tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif ((al_eq(op, sym("ubfm")) or al_eq(op, sym("sbfm"))) and
            al_num_eq(imms, 63) and
            (d < 31) and
            (rn < 31) and
            pairp(r1) and
            al_eq(head(head(r1)), sym("and-bm")) and
            al_equal(nth(1, head(r1)), d) and
            al_equal(nth(2, head(r1)), d) and
            al_equal(nth(3, head(r1)), 0) and
            (al_wrap((immr + nth(4, head(r1)))) <= 63)):
            return xa_be_a64_peep_run_r6(cons([sym("ubfm"), d, rn, immr, al_wrap((immr + nth(4, head(r1))))], tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif (not (sh_alu is None)):
            return xa_be_a64_peep_run_r6(cons(sh_alu, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        else:
            cm1 = (
                xa_be_a64_peep_al_del_copy(d, copy_m, None)
                if ((d < 31) and (not (copy_m is None)))
                else copy_m
            )
            am1 = (xa_be_a64_peep_al_del_and(d, and_m, None) if ((d < 31) and (not (and_m is None))) else and_m)
            sm1 = (
                xa_be_a64_peep_al_del_slot_reg(d, slot_m, None)
                if ((d < 31) and (not (slot_m is None)))
                else slot_m
            )
            em0 = (xa_be_a64_peep_al_del_ext(d, ext_m, None) if ((d < 31) and (not (ext_m is None))) else ext_m)
            em1 = (
                cons(cons(d, cons((sym("sext") if al_eq(op, sym("sbfm")) else sym("zext")), imms)), em0)
                if (al_num_eq(immr, 0) and (d < 31))
                else em0
            )
            kt1 = (
                xa_be_a64_peep_kt_set(d, None, 0, kt)
                if (al_truthy(is_lsl) and (lsl_k >= 3))
                else xa_be_a64_peep_kt_kill(d, kt)
            )
            cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig)
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
    else:
        return xa_be_a64_peep_run_r6_g5(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1)

# Dispatch group 5 of `xa-be-a64-peep-run-r6` covering the `and-bm and-bm0` through `cmp-sp cmp-r-asr63 ccmp-i fcmp-d fcmp-s` arms, split out to
# respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g6`.
# local
def xa_be_a64_peep_run_r6_g5(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("and-bm0")):
        d = nth(1, ins)
        rn = nth(2, ins)
        immr = nth(3, ins)
        imms = nth(4, ins)
        retgt = xa_be_a64_peep_try_retarget(ins, r1)
        if (not (retgt is None)):
            return xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif (al_eq(op, sym("and-bm")) and
            al_num_eq(immr, 0) and
            (d < 31) and
            (rn < 31) and
            (not (ext_m is None)) and
            al_truthy(xa_be_a64_peep_ext_redundant_p(xa_be_a64_peep_al_get(rn, ext_m), None, imms))):
            if al_num_eq(d, rn):
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            else:
                return xa_be_a64_peep_run_r6(cons([sym("mov-rr"), d, rn], r1), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif ((d < 31) and (rn < 31)):
            sig = [rn, op, immr, imms]
            cur = (None if (and_m is None) else xa_be_a64_peep_al_get(d, and_m))
            if al_equal(cur, sig):
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            else:
                cm1 = (None if (copy_m is None) else xa_be_a64_peep_al_del_copy(d, copy_m, None))
                am0 = (None if (and_m is None) else xa_be_a64_peep_al_del_and(d, and_m, None))
                am1 = (am0 if al_num_eq(d, rn) else cons(cons(d, sig), am0))
                sm1 = (None if (slot_m is None) else xa_be_a64_peep_al_del_slot_reg(d, slot_m, None))
                em0 = (None if (ext_m is None) else xa_be_a64_peep_al_del_ext(d, ext_m, None))
                em1 = (
                    cons(cons(d, cons(sym("zext"), imms)), em0)
                    if (al_eq(op, sym("and-bm")) and al_num_eq(immr, 0))
                    else em0
                )
                rt = (
                    xa_be_a64_peep_al_get(rn, tail(kt))
                    if (al_eq(op, sym("and-bm")) and
                        al_num_eq(immr, 0) and
                        al_num_eq(imms, 2) and
                        (not (tail(kt) is None)))
                    else None
                )
                kt1 = (xa_be_a64_peep_kt_set(d, rt, rt, kt) if (not (rt is None)) else xa_be_a64_peep_kt_kill(d, kt))
                cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig)
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
        elif (d < 31):
            cm1 = (None if (copy_m is None) else xa_be_a64_peep_al_del_copy(d, copy_m, None))
            am1 = (None if (and_m is None) else xa_be_a64_peep_al_del_and(d, and_m, None))
            sm1 = (None if (slot_m is None) else xa_be_a64_peep_al_del_slot_reg(d, slot_m, None))
            em0 = (None if (ext_m is None) else xa_be_a64_peep_al_del_ext(d, ext_m, None))
            em1 = (
                cons(cons(d, cons(sym("zext"), imms)), em0)
                if (al_eq(op, sym("and-bm")) and al_num_eq(immr, 0))
                else em0
            )
            kt1 = xa_be_a64_peep_kt_kill(d, kt)
            cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig)
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
        else:
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("mul")):
        retgt = xa_be_a64_peep_try_retarget(ins, r1)
        ma = (xa_be_a64_peep_fold_mul_add(ins, head(r1)) if ((retgt is None) and pairp(r1)) else None)
        if (not (retgt is None)):
            return xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        elif (not (ma is None)):
            return xa_be_a64_peep_run_r6(cons(ma, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        else:
            d = nth(1, ins)
            cm1 = (
                xa_be_a64_peep_al_del_copy(d, copy_m, None)
                if ((d < 31) and (not (copy_m is None)))
                else copy_m
            )
            am1 = (xa_be_a64_peep_al_del_and(d, and_m, None) if ((d < 31) and (not (and_m is None))) else and_m)
            sm1 = (
                xa_be_a64_peep_al_del_slot_reg(d, slot_m, None)
                if ((d < 31) and (not (slot_m is None)))
                else slot_m
            )
            em1 = (xa_be_a64_peep_al_del_ext(d, ext_m, None) if ((d < 31) and (not (ext_m is None))) else ext_m)
            kt1 = xa_be_a64_peep_kt_kill(d, kt)
            cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig)
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("ldur-x")):
        retgt = xa_be_a64_peep_try_retarget(ins, r1)
        if (not (retgt is None)):
            return xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        else:
            rt = nth(1, ins)
            rn = nth(2, ins)
            off = nth(3, ins)
            if (al_equal(rn, 29) and (rt < 31) and (off < 0) and (off >= safe_slot_min)):
                cached = (None if (slot_m is None) else xa_be_a64_peep_al_get(off, slot_m))
                if ((not (cached is None)) and al_num_eq(cached, rt)):
                    return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                elif (not (cached is None)):
                    return xa_be_a64_peep_run_r6(cons([sym("mov-rr"), rt, cached], r1), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                else:
                    cm1 = (None if (copy_m is None) else xa_be_a64_peep_al_del_copy(rt, copy_m, None))
                    am1 = (None if (and_m is None) else xa_be_a64_peep_al_del_and(rt, and_m, None))
                    sm0 = (
                        None
                        if (slot_m is None)
                        else xa_be_a64_peep_al_del_slot_reg(rt, xa_be_a64_peep_al_del_slot_off(off, slot_m, None), None)
                    )
                    sm1 = (sm0 if al_num_eq(rt, 29) else cons(cons(off, rt), sm0))
                    em1 = (None if (ext_m is None) else xa_be_a64_peep_al_del_ext(rt, ext_m, None))
                    kt1 = xa_be_a64_peep_kt_kill(rt, kt)
                    cs1 = xa_be_a64_peep_csig_kill(rt, cmp_sig)
                    return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
            else:
                cm1 = (
                    xa_be_a64_peep_al_del_copy(rt, copy_m, None)
                    if ((rt < 31) and (not (copy_m is None)))
                    else copy_m
                )
                am1 = (xa_be_a64_peep_al_del_and(rt, and_m, None) if ((rt < 31) and (not (and_m is None))) else and_m)
                sm1 = (
                    xa_be_a64_peep_al_del_slot_reg(rt, slot_m, None)
                    if ((rt < 31) and (not (slot_m is None)))
                    else slot_m
                )
                em1 = (xa_be_a64_peep_al_del_ext(rt, ext_m, None) if ((rt < 31) and (not (ext_m is None))) else ext_m)
                kt1 = xa_be_a64_peep_kt_kill(rt, kt)
                cs1 = xa_be_a64_peep_csig_kill(rt, cmp_sig)
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("stur-x")):
        rt = nth(1, ins)
        rn = nth(2, ins)
        off = nth(3, ins)
        if (not al_equal(rn, 29)):
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, None, edge_m, cons(ins, acc))
        elif ((off < 0) and (off >= safe_slot_min)):
            cached = (None if (slot_m is None) else xa_be_a64_peep_al_get(off, slot_m))
            if ((rt < 31) and (not (cached is None)) and al_num_eq(cached, rt)):
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            else:
                sm0 = (None if (slot_m is None) else xa_be_a64_peep_al_del_slot_overlap(off, 8, slot_m, None))
                sm1 = (cons(cons(off, rt), sm0) if ((rt < 31) and (not al_num_eq(rt, 29))) else sm0)
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, sm1, None, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
        else:
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, None, None, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("ldur-q")):
        rt = nth(1, ins)
        rn = nth(2, ins)
        off = nth(3, ins)
        if (al_equal(rn, 29) and (off < 0) and (off >= safe_slot_min)):
            cached = (None if (qslot_m is None) else xa_be_a64_peep_al_get(off, qslot_m))
            if ((not (cached is None)) and al_num_eq(cached, rt)):
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            elif (not (cached is None)):
                qsm1 = xa_be_a64_peep_al_del_slot_reg(rt, qslot_m, None)
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qsm1, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons([sym("v-mov"), rt, cached], acc))
            else:
                qsm0 = (
                    None
                    if (qslot_m is None)
                    else xa_be_a64_peep_al_del_slot_reg(rt, xa_be_a64_peep_al_del_slot_off(off, qslot_m, None), None)
                )
                qsm1 = cons(cons(off, rt), qsm0)
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qsm1, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
        else:
            qsm1 = (None if (qslot_m is None) else xa_be_a64_peep_al_del_slot_reg(rt, qslot_m, None))
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qsm1, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("stur-q")):
        rt = nth(1, ins)
        rn = nth(2, ins)
        off = nth(3, ins)
        if (not al_equal(rn, 29)):
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, None, edge_m, cons(ins, acc))
        elif ((off < 0) and (off >= safe_slot_min)):
            cached = (None if (qslot_m is None) else xa_be_a64_peep_al_get(off, qslot_m))
            if ((not (cached is None)) and al_num_eq(cached, rt)):
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            else:
                qsm0 = (None if (qslot_m is None) else xa_be_a64_peep_al_del_slot_overlap(off, 16, qslot_m, None))
                qsm1 = cons(cons(off, rt), qsm0)
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, None, qsm1, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
        else:
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, None, None, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("cmp-sp")) or al_equal(__xar_case_k, sym("cmp-r-asr63")) or al_equal(__xar_case_k, sym("ccmp-i")) or al_equal(__xar_case_k, sym("fcmp-d")) or al_equal(__xar_case_k, sym("fcmp-s")):
        return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, None, mvclr_p, edge_m, cons(ins, acc))
    else:
        return xa_be_a64_peep_run_r6_g6(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1)

# Dispatch group 6 of `xa-be-a64-peep-run-r6` covering the `bcond-far cbz-far cbnz-far tbz-far tb...` through `add-r add-r-lsl` arms, split out to
# respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g7`.
# local
def xa_be_a64_peep_run_r6_g6(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("bcond-far")) or al_equal(__xar_case_k, sym("cbz-far")) or al_equal(__xar_case_k, sym("cbnz-far")) or al_equal(__xar_case_k, sym("tbz-far")) or al_equal(__xar_case_k, sym("tbnz-far")):
        return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("ldur-s")) or al_equal(__xar_case_k, sym("ldr-q")) or al_equal(__xar_case_k, sym("ldr-rd")) or al_equal(__xar_case_k, sym("ldr-rs")) or al_equal(__xar_case_k, sym("ldr-rq")) or al_equal(__xar_case_k, sym("fadd-d")) or al_equal(__xar_case_k, sym("fsub-d")) or al_equal(__xar_case_k, sym("fmul-d")) or al_equal(__xar_case_k, sym("fdiv-d")) or al_equal(__xar_case_k, sym("fsqrt-d")) or al_equal(__xar_case_k, sym("fmadd-d")) or al_equal(__xar_case_k, sym("fmsub-d")) or al_equal(__xar_case_k, sym("fcsel-d")) or al_equal(__xar_case_k, sym("fmov-dd")) or al_equal(__xar_case_k, sym("fmov-dx")) or al_equal(__xar_case_k, sym("scvtf-dx")) or al_equal(__xar_case_k, sym("fadd-s")) or al_equal(__xar_case_k, sym("fsub-s")) or al_equal(__xar_case_k, sym("fmul-s")) or al_equal(__xar_case_k, sym("fdiv-s")) or al_equal(__xar_case_k, sym("fsqrt-s")) or al_equal(__xar_case_k, sym("fmadd-s")) or al_equal(__xar_case_k, sym("fmsub-s")) or al_equal(__xar_case_k, sym("fcvt-ds")) or al_equal(__xar_case_k, sym("fcvt-sd")) or al_equal(__xar_case_k, sym("fmov-ss")) or al_equal(__xar_case_k, sym("fmov-sx")) or al_equal(__xar_case_k, sym("fcvt-sh")) or al_equal(__xar_case_k, sym("fcvt-hs")) or al_equal(__xar_case_k, sym("v-fcvtl-h")) or al_equal(__xar_case_k, sym("v-fcvtl2-h")) or al_equal(__xar_case_k, sym("v-fcvtn-h")) or al_equal(__xar_case_k, sym("v-fcvtn2-h")) or al_equal(__xar_case_k, sym("cnt-8b")) or al_equal(__xar_case_k, sym("addv-8b")) or al_equal(__xar_case_k, sym("v-mov")) or al_equal(__xar_case_k, sym("v-fcvtl")) or al_equal(__xar_case_k, sym("v-fcvtl2")) or al_equal(__xar_case_k, sym("v-sxtl")) or al_equal(__xar_case_k, sym("v-addp-d")) or al_equal(__xar_case_k, sym("v-faddp-d")) or al_equal(__xar_case_k, sym("v-dup-s")) or al_equal(__xar_case_k, sym("v-dup-d")) or al_equal(__xar_case_k, sym("v-movi0")) or al_equal(__xar_case_k, sym("fmov-di")) or al_equal(__xar_case_k, sym("v-rev32")) or al_equal(__xar_case_k, sym("v-sha1c")) or al_equal(__xar_case_k, sym("v-sha1p")) or al_equal(__xar_case_k, sym("v-sha1m")) or al_equal(__xar_case_k, sym("v-sha1su0")) or al_equal(__xar_case_k, sym("v-sha1h")) or al_equal(__xar_case_k, sym("v-sha1su1")) or al_equal(__xar_case_k, sym("v-sha256h")) or al_equal(__xar_case_k, sym("v-sha256h2")) or al_equal(__xar_case_k, sym("v-sha256su0")) or al_equal(__xar_case_k, sym("v-sha256su1")) or al_equal(__xar_case_k, sym("v-smull-h8")) or al_equal(__xar_case_k, sym("v-smull2-h8")) or al_equal(__xar_case_k, sym("v-smull-s4")) or al_equal(__xar_case_k, sym("v-smull2-s4")) or al_equal(__xar_case_k, sym("v-addp-s4")) or al_equal(__xar_case_k, sym("v-saddlp-s4")):
        qsm1 = (None if (qslot_m is None) else xa_be_a64_peep_al_del_slot_reg(nth(1, ins), qslot_m, None))
        return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qsm1, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("v-add")) or al_equal(__xar_case_k, sym("v-sub")) or al_equal(__xar_case_k, sym("v-mul")) or al_equal(__xar_case_k, sym("v-mla")) or al_equal(__xar_case_k, sym("v-smin")) or al_equal(__xar_case_k, sym("v-smax")) or al_equal(__xar_case_k, sym("v-cmeq")) or al_equal(__xar_case_k, sym("v-cmgt")) or al_equal(__xar_case_k, sym("v-fadd")) or al_equal(__xar_case_k, sym("v-fsub")) or al_equal(__xar_case_k, sym("v-fmul")) or al_equal(__xar_case_k, sym("v-fdiv")) or al_equal(__xar_case_k, sym("v-fsqrt")) or al_equal(__xar_case_k, sym("v-fmla")) or al_equal(__xar_case_k, sym("v-fmls")) or al_equal(__xar_case_k, sym("v-fcmeq")) or al_equal(__xar_case_k, sym("v-fcmgt")) or al_equal(__xar_case_k, sym("v-orr")) or al_equal(__xar_case_k, sym("v-and")) or al_equal(__xar_case_k, sym("v-eor")) or al_equal(__xar_case_k, sym("v-bsl")) or al_equal(__xar_case_k, sym("v-ushr")) or al_equal(__xar_case_k, sym("v-usra")) or al_equal(__xar_case_k, sym("v-addv")) or al_equal(__xar_case_k, sym("v-sminv")) or al_equal(__xar_case_k, sym("v-smaxv")) or al_equal(__xar_case_k, sym("v-dup-gpr")) or al_equal(__xar_case_k, sym("v-dup-elt")):
        qsm1 = (None if (qslot_m is None) else xa_be_a64_peep_al_del_slot_reg(nth(2, ins), qslot_m, None))
        return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qsm1, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("ldp-d-off")) or al_equal(__xar_case_k, sym("ldp-q-off")):
        qsm0 = (None if (qslot_m is None) else xa_be_a64_peep_al_del_slot_reg(nth(1, ins), qslot_m, None))
        qsm1 = (None if (qsm0 is None) else xa_be_a64_peep_al_del_slot_reg(nth(2, ins), qsm0, None))
        return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qsm1, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("ldp-off")):
        r0 = nth(1, ins)
        r2 = nth(2, ins)
        cm0 = (
            xa_be_a64_peep_al_del_copy(r0, copy_m, None)
            if ((r0 < 31) and (not (copy_m is None)))
            else copy_m
        )
        cm1 = (xa_be_a64_peep_al_del_copy(r2, cm0, None) if ((r2 < 31) and (not (cm0 is None))) else cm0)
        am0 = (xa_be_a64_peep_al_del_and(r0, and_m, None) if ((r0 < 31) and (not (and_m is None))) else and_m)
        am1 = (xa_be_a64_peep_al_del_and(r2, am0, None) if ((r2 < 31) and (not (am0 is None))) else am0)
        sm0 = (
            xa_be_a64_peep_al_del_slot_reg(r0, slot_m, None)
            if ((r0 < 31) and (not (slot_m is None)))
            else slot_m
        )
        sm1 = (xa_be_a64_peep_al_del_slot_reg(r2, sm0, None) if ((r2 < 31) and (not (sm0 is None))) else sm0)
        em0 = (xa_be_a64_peep_al_del_ext(r0, ext_m, None) if ((r0 < 31) and (not (ext_m is None))) else ext_m)
        em1 = (xa_be_a64_peep_al_del_ext(r2, em0, None) if ((r2 < 31) and (not (em0 is None))) else em0)
        kt1 = xa_be_a64_peep_kt_kill(r2, xa_be_a64_peep_kt_kill(r0, kt))
        cs1 = xa_be_a64_peep_csig_kill(r2, xa_be_a64_peep_csig_kill(r0, cmp_sig))
        return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("adr-str-x")):
        d = nth(2, ins)
        cm1 = (
            xa_be_a64_peep_al_del_copy(d, copy_m, None)
            if ((d < 31) and (not (copy_m is None)))
            else copy_m
        )
        am1 = (xa_be_a64_peep_al_del_and(d, and_m, None) if ((d < 31) and (not (and_m is None))) else and_m)
        sm1 = (
            xa_be_a64_peep_al_del_slot_reg(d, slot_m, None)
            if ((d < 31) and (not (slot_m is None)))
            else slot_m
        )
        em1 = (xa_be_a64_peep_al_del_ext(d, ext_m, None) if ((d < 31) and (not (ext_m is None))) else ext_m)
        kt1 = xa_be_a64_peep_kt_kill(d, kt)
        cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig)
        return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, None, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("str-x")):
        rt = nth(1, ins)
        rn = nth(2, ins)
        off = nth(3, ins)
        if (al_equal(rt, 31) and al_equal(rn, 28) and al_equal(off, 224)):
            if al_truthy(mvclr_p):
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, True, edge_m, acc)
            else:
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, True, edge_m, cons(ins, acc))
        elif al_equal(rn, 29):
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, None, None, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
        else:
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, None, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("str-b")) or al_equal(__xar_case_k, sym("stur-b")) or al_equal(__xar_case_k, sym("str-d")) or al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("str-s")) or al_equal(__xar_case_k, sym("stur-s")) or al_equal(__xar_case_k, sym("str-q")):
        if (not al_equal(nth(2, ins), 29)):
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, None, edge_m, cons(ins, acc))
        else:
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, None, None, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("str-rh")) or al_equal(__xar_case_k, sym("str-rb")) or al_equal(__xar_case_k, sym("str-rd")) or al_equal(__xar_case_k, sym("str-rs")) or al_equal(__xar_case_k, sym("str-rq")):
        if (al_equal(nth(2, ins), 29) or al_equal(nth(3, ins), 29)):
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, None, None, ext_m, kt, cmp_sig, None, edge_m, cons(ins, acc))
        else:
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, None, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("stp-off")) or al_equal(__xar_case_k, sym("stp-d-off")) or al_equal(__xar_case_k, sym("stp-q-off")):
        if (not al_equal(nth(3, ins), 29)):
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, None, edge_m, cons(ins, acc))
        else:
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, None, None, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")):
        retgt = xa_be_a64_peep_try_retarget(ins, r1)
        if (not (retgt is None)):
            return xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        else:
            d = nth(1, ins)
            imm = nth(2, ins)
            hw = nth(3, ins)
            cval = ((imm if al_eq(op, sym("movz")) else al_wrap((-1 - imm))) if al_num_eq(hw, 0) else None)
            has_movk = (pairp(r1) and (al_eq(head(head(r1)), sym("movk")) and al_equal(nth(1, head(r1)), d)))
            cur_c = (
                xa_be_a64_peep_al_get(d, head(kt))
                if ((not al_truthy(has_movk)) and (not (cval is None)) and (d < 31) and (not (head(kt) is None)))
                else None
            )
            sig = ([-1, op, imm, hw] if ((d < 31) and (not al_num_eq(d, 29))) else None)
            cur = (None if ((sig is None) or (and_m is None)) else xa_be_a64_peep_al_get(d, and_m))
            if (((not (sig is None)) and al_equal(cur, sig)) or
                ((not al_truthy(has_movk)) and
                    (not (cval is None)) and
                    numberp(cur_c) and
                    al_num_eq(cur_c, cval))):
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            else:
                cm1 = (
                    xa_be_a64_peep_al_del_copy(d, copy_m, None)
                    if ((d < 31) and (not (copy_m is None)))
                    else copy_m
                )
                am0 = (xa_be_a64_peep_al_del_and(d, and_m, None) if ((d < 31) and (not (and_m is None))) else and_m)
                am1 = (am0 if (sig is None) else cons(cons(d, sig), am0))
                sm1 = (
                    xa_be_a64_peep_al_del_slot_reg(d, slot_m, None)
                    if ((d < 31) and (not (slot_m is None)))
                    else slot_m
                )
                em0 = (xa_be_a64_peep_al_del_ext(d, ext_m, None) if ((d < 31) and (not (ext_m is None))) else ext_m)
                mext = (
                    (
                        xa_be_a64_peep_movz_ext(imm, hw)
                        if al_eq(op, sym("movz"))
                        else xa_be_a64_peep_movn_ext(imm, hw)
                    )
                    if (d < 31)
                    else None
                )
                em1 = (em0 if (mext is None) else cons(cons(d, mext), em0))
                kt1 = (
                    xa_be_a64_peep_kt_set(d, cval, (cval & 7), kt)
                    if ((not al_truthy(has_movk)) and (not (cval is None)))
                    else xa_be_a64_peep_kt_kill(d, kt)
                )
                cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig)
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("add-r-lsl")):
        rx = (xa_be_a64_peep_fold_addr_rx(ins, head(r1), tail(r1)) if pairp(r1) else None)
        if (not (rx is None)):
            return xa_be_a64_peep_run_r6(cons(rx, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        else:
            retgt = xa_be_a64_peep_try_retarget(ins, r1)
            if (not (retgt is None)):
                return xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            else:
                d = nth(1, ins)
                cm1 = (
                    xa_be_a64_peep_al_del_copy(d, copy_m, None)
                    if ((d < 31) and (not (copy_m is None)))
                    else copy_m
                )
                am1 = (xa_be_a64_peep_al_del_and(d, and_m, None) if ((d < 31) and (not (and_m is None))) else and_m)
                fp_ref = (al_equal(nth(2, ins), 29) or al_equal(nth(3, ins), 29))
                sm1 = (None if al_truthy(fp_ref) else (xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) if ((d < 31) and (not (slot_m is None))) else slot_m))
                qsm1 = (None if al_truthy(fp_ref) else qslot_m)
                em1 = (xa_be_a64_peep_al_del_ext(d, ext_m, None) if ((d < 31) and (not (ext_m is None))) else ext_m)
                kt1 = xa_be_a64_peep_kt_kill(d, kt)
                cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig)
                return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qsm1, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
    else:
        return xa_be_a64_peep_run_r6_g7(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1)

# Dispatch group 7 of `xa-be-a64-peep-run-r6` covering the `movk add-i12 sub-i12 adds-i subs-i ad...` through `bl` arms, split out to
# respect the function size cap; it also holds the original fallback.
# local
def xa_be_a64_peep_run_r6_g7(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("movk")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("subs-i")) or al_equal(__xar_case_k, sym("adds-i12")) or al_equal(__xar_case_k, sym("subs-i12")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("adds-r")) or al_equal(__xar_case_k, sym("subs-r")) or al_equal(__xar_case_k, sym("add-r-lsr")) or al_equal(__xar_case_k, sym("add-r-asr")) or al_equal(__xar_case_k, sym("sub-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsr")) or al_equal(__xar_case_k, sym("sub-r-asr")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("bic-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("orn-r")) or al_equal(__xar_case_k, sym("and-r-lsl")) or al_equal(__xar_case_k, sym("and-r-lsr")) or al_equal(__xar_case_k, sym("and-r-asr")) or al_equal(__xar_case_k, sym("orr-r-lsl")) or al_equal(__xar_case_k, sym("orr-r-lsr")) or al_equal(__xar_case_k, sym("orr-r-asr")) or al_equal(__xar_case_k, sym("eor-r-lsl")) or al_equal(__xar_case_k, sym("eor-r-lsr")) or al_equal(__xar_case_k, sym("eor-r-asr")) or al_equal(__xar_case_k, sym("smulh")) or al_equal(__xar_case_k, sym("umulh")) or al_equal(__xar_case_k, sym("sdiv")) or al_equal(__xar_case_k, sym("udiv")) or al_equal(__xar_case_k, sym("udiv32")) or al_equal(__xar_case_k, sym("madd")) or al_equal(__xar_case_k, sym("msub")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("orr-bm0")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("eor-bm0")) or al_equal(__xar_case_k, sym("lslv")) or al_equal(__xar_case_k, sym("lsrv")) or al_equal(__xar_case_k, sym("asrv")) or al_equal(__xar_case_k, sym("rorv")) or al_equal(__xar_case_k, sym("rorv32")) or al_equal(__xar_case_k, sym("ror-i32")) or al_equal(__xar_case_k, sym("ror-i64")) or al_equal(__xar_case_k, sym("rbit")) or al_equal(__xar_case_k, sym("clz")) or al_equal(__xar_case_k, sym("rev")) or al_equal(__xar_case_k, sym("rev32")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("mvn-r")) or al_equal(__xar_case_k, sym("cset")) or al_equal(__xar_case_k, sym("csel")) or al_equal(__xar_case_k, sym("csinc")) or al_equal(__xar_case_k, sym("csinv")) or al_equal(__xar_case_k, sym("csneg")) or al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("adr-lbl-add")) or al_equal(__xar_case_k, sym("adr-ldr-x")) or al_equal(__xar_case_k, sym("fmov-xd")) or al_equal(__xar_case_k, sym("fmov-xs")) or al_equal(__xar_case_k, sym("fcvtzs-xd")) or al_equal(__xar_case_k, sym("v-umov-b")) or al_equal(__xar_case_k, sym("v-umov-h")) or al_equal(__xar_case_k, sym("v-umov-s")) or al_equal(__xar_case_k, sym("v-umov-d")) or al_equal(__xar_case_k, sym("v-smov-b")) or al_equal(__xar_case_k, sym("v-smov-h")) or al_equal(__xar_case_k, sym("v-smov-s")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("ldrsb-rx")):
        retgt = (None if al_eq(op, sym("movk")) else xa_be_a64_peep_try_retarget(ins, r1))
        if (not (retgt is None)):
            return xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        else:
            d = nth(1, ins)
            cm1 = (
                xa_be_a64_peep_al_del_copy(d, copy_m, None)
                if ((d < 31) and (not (copy_m is None)))
                else copy_m
            )
            am1 = (xa_be_a64_peep_al_del_and(d, and_m, None) if ((d < 31) and (not (and_m is None))) else and_m)
            fp_ref = al_or(
                (
                    al_equal(nth(2, ins), 29)
                    if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("add-i12")) or al_equal(__xar_k, sym("sub-i12")) or al_equal(__xar_k, sym("adds-i")) or al_equal(__xar_k, sym("subs-i")) or al_equal(__xar_k, sym("adds-i12")) or al_equal(__xar_k, sym("subs-i12")) or al_equal(__xar_k, sym("sub-r")) or al_equal(__xar_k, sym("adds-r")) or al_equal(__xar_k, sym("subs-r")) or al_equal(__xar_k, sym("add-r-lsr")) or al_equal(__xar_k, sym("add-r-asr")) or al_equal(__xar_k, sym("sub-r-lsl")) or al_equal(__xar_k, sym("sub-r-lsr")) or al_equal(__xar_k, sym("sub-r-asr")) else None))(op))
                    else None
                ),
                lambda: (
                    al_equal(nth(3, ins), 29)
                    if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("adds-r")) or al_equal(__xar_k, sym("subs-r")) or al_equal(__xar_k, sym("add-r-lsr")) or al_equal(__xar_k, sym("add-r-asr")) or al_equal(__xar_k, sym("sub-r-lsl")) or al_equal(__xar_k, sym("sub-r-lsr")) or al_equal(__xar_k, sym("sub-r-asr")) else None))(op))
                    else None
                )
            )
            sm1 = (None if al_truthy(fp_ref) else (xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) if ((d < 31) and (not (slot_m is None))) else slot_m))
            qsm1 = (None if al_truthy(fp_ref) else qslot_m)
            em0 = (xa_be_a64_peep_al_del_ext(d, ext_m, None) if ((d < 31) and (not (ext_m is None))) else ext_m)
            oext = (None if (not (d < 31)) else (xa_be_a64_peep_join_ext(
                xa_be_a64_peep_reg_ext(nth(2, ins), ext_m),
                xa_be_a64_peep_reg_ext(nth(3, ins), ext_m)
            ) if al_eq(op, sym("csel")) else xa_be_a64_peep_op_ext(op)))
            em1 = (em0 if (oext is None) else cons(cons(d, oext), em0))
            kt1 = xa_be_a64_peep_kt_kill(d, kt)
            cs1 = (None if al_truthy(xa_be_a64_peep_flag_sink_p(op)) else xa_be_a64_peep_csig_kill(d, cmp_sig))
            return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qsm1, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
    elif al_equal(__xar_case_k, sym("bl")):
        tgt = head(tail(ins))
        sv_m = cfg[4]
        mv1 = al_or(
            xa_be_a64_peep_rt_sv_p(tgt),
            lambda: (
                al_bool((not (sv_m is None))) and
                (al_bool((not al_eq(sv_m, True))) and al_bool((tgt in sv_m)))
            )
        )
        return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, None, None, None, None, None, xa_be_a64_peep_kt_bl(kt), None, mv1, edge_m, cons(ins, acc))
    else:
        return xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, None, None, None, None, None, cons(None, None), None, None, edge_m, cons(ins, acc))

# Single-pass O(n) local peephole optimizer core wrapper delegating to `xa-be-a64-peep-run-r6`.
def xa_be_a64_peep_run_loop(xs, ref_m, flag_m, ret1_m, safe_slot_min, has_jtbl_p, fpd_env, fpd, copy_m, and_m, slot_m0, qslot_m0, ext_m, cmp_sig, mvclr_p, acc):
    return xa_be_a64_peep_run_r6(xs, [
        ref_m,
        flag_m,
        ret1_m,
        {},
        (None if al_eq(has_jtbl_p, True) else has_jtbl_p),
        al_bool((not al_truthy(xa_be_a64_peep_x16_ue_p(xs, None))))
    ], safe_slot_min, fpd_env, fpd, copy_m, and_m, slot_m0, qslot_m0, ext_m, cons(None, None), cmp_sig, mvclr_p, {}, acc)

# Single-pass O(n) local peephole optimizer over lowered AArch64 IR tracking copies, CSE, frame slots, Q-slots, extensions, and NZCV cmp-sig.
# With slot forwarding on (`safe-slot-min < 0`) a pre-scan fixes which registers may hold x29-derived addresses at each label.
def xa_be_a64_peep_run(xs, info, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, qslot_m, ext_m, cmp_sig, acc):
    return xa_be_a64_peep_run_r6(xs, [
        nth(0, info),
        nth(1, info),
        nth(2, info),
        {},
        None,
        al_bool((not al_truthy(xa_be_a64_peep_x16_ue_p(xs, None))))
    ], safe_slot_min, xa_be_a64_peep_fpd_env(xs, safe_slot_min), 0, copy_m, and_m, slot_m, qslot_m, ext_m, cons(None, None), cmp_sig, None, {}, acc)

# Convert GPR index `0..28` to its 29-bit fixnum liveness bitmask (returns 0 for `x29`/`x30`/`x31`).
def xa_be_a64_peep_gbit(r: int) -> int:
    if ((r >= 0) and (r <= 28)):
        return al_wrap((1 << (r & 63)))
    else:
        return 0

# Check whether string `s` begins with ASCII prefix `pfx` without allocating substrings.
def xa_be_a64_str_pfx_loop(s, pfx, i, n):
    if (i >= n):
        return True
    elif al_num_eq(al_at(s, i), al_at(pfx, i)):
        return xa_be_a64_str_pfx_loop(s, pfx, al_wrap((i + 1)), n)
    else:
        return None

# Fast zero-alloc string prefix check used to identify 8-byte-aligned static data symbols.
def xa_be_a64_str_pfx_p(s, pfx):
    np = al_len(pfx)
    return (xa_be_a64_str_pfx_loop(s, pfx, 0, np) if (al_len(s) >= np) else None)

# Identify static `.data` labels guaranteed 8-byte aligned so `adr-lbl + ldr/str/add` can fuse safely.
# Uses exact names for `rt_*` globals (never prefix-matching code labels like `rt_gc_run` or `rt_cli_file_arg`).
def xa_be_a64_peep_aligned8_lbl_p(lbl):
    if (not stringp(lbl)):
        return None
    else:
        n = al_len(lbl)
        if (n < 3):
            return None
        else:
            __xar_case_k = al_at(lbl, 0)
            if al_equal(__xar_case_k, 120):
                __xar_case_k_2 = al_at(lbl, 1)
                if al_equal(__xar_case_k_2, 115):
                    return al_or(xa_be_a64_str_pfx_p(lbl, "xsym_"), lambda: xa_be_a64_str_pfx_p(lbl, "xstr_"))
                elif al_equal(__xar_case_k_2, 98):
                    return al_or(xa_be_a64_str_pfx_p(lbl, "xbig_"), lambda: xa_be_a64_str_pfx_p(lbl, "xba_d"))
                elif al_equal(__xar_case_k_2, 113):
                    return xa_be_a64_str_pfx_p(lbl, "xq_")
                elif al_equal(__xar_case_k_2, 112):
                    return xa_be_a64_str_pfx_p(lbl, "xpc_")
                elif al_equal(__xar_case_k_2, 99):
                    return xa_be_a64_str_pfx_p(lbl, "xclo_")
                elif al_equal(__xar_case_k_2, 97):
                    return (
                        al_equal(lbl, "xa_bss_base") or
                        (al_equal(lbl, "xa_exports_table") or al_equal(lbl, "xa_prof_table"))
                    )
                else:
                    return None
            elif al_equal(__xar_case_k, 114):
                if ((n < 8) or (not al_num_eq(al_at(lbl, 1), 116)) or (not al_num_eq(al_at(lbl, 2), 95))):
                    return None
                else:
                    __xar_case_k_2 = al_at(lbl, 3)
                    if al_equal(__xar_case_k_2, 97):
                        __xar_case_k_3 = n
                        if al_equal(__xar_case_k_3, 13):
                            return al_equal(lbl, "rt_actor_lock")
                        elif al_equal(__xar_case_k_3, 16):
                            return al_equal(lbl, "rt_actor_buckets")
                        elif al_equal(__xar_case_k_3, 18):
                            return al_equal(lbl, "rt_arena_epoch_gen")
                        else:
                            return None
                    elif al_equal(__xar_case_k_2, 99):
                        __xar_case_k_3 = n
                        if al_equal(__xar_case_k_3, 11):
                            return (al_equal(lbl, "rt_cli_argc") or (al_equal(lbl, "rt_cli_argv") or al_equal(lbl, "rt_cli_envp")))
                        elif al_equal(__xar_case_k_3, 12):
                            return al_equal(lbl, "rt_conn_pend")
                        elif al_equal(__xar_case_k_3, 13):
                            return al_equal(lbl, "rt_cpend_next")
                        elif al_equal(__xar_case_k_3, 15):
                            return al_equal(lbl, "rt_const_frozen")
                        elif al_equal(__xar_case_k_3, 16):
                            return al_equal(lbl, "rt_cli_call_args")
                        else:
                            return None
                    elif al_equal(__xar_case_k_2, 100):
                        return (
                            al_bool(al_num_eq(n, 16)) and
                            (al_equal(lbl, "rt_dead_thr_head") or al_equal(lbl, "rt_dead_thr_lock"))
                        )
                    elif al_equal(__xar_case_k_2, 102):
                        return (
                            (al_bool(al_num_eq(n, 17)) and al_equal(lbl, "rt_ffi_state_root")) or
                            (al_bool(al_num_eq(n, 22)) and al_equal(lbl, "rt_ffi_handle_next_gen"))
                        )
                    elif al_equal(__xar_case_k_2, 104):
                        __xar_case_k_3 = n
                        if al_equal(__xar_case_k_3, 10):
                            return al_equal(lbl, "rt_hs_next")
                        elif al_equal(__xar_case_k_3, 11):
                            return al_equal(lbl, "rt_hs_slots")
                        elif al_equal(__xar_case_k_3, 12):
                            return (al_equal(lbl, "rt_hash_seed") or al_equal(lbl, "rt_has_sse42"))
                        elif al_equal(__xar_case_k_3, 13):
                            return al_equal(lbl, "rt_has_sha_ni")
                        elif al_equal(__xar_case_k_3, 15):
                            return al_equal(lbl, "rt_has_avx2_fma")
                        else:
                            return None
                    elif al_equal(__xar_case_k_2, 106):
                        return (al_bool(al_num_eq(n, 13)) and al_equal(lbl, "rt_jit_symtab"))
                    elif al_equal(__xar_case_k_2, 108):
                        __xar_case_k_3 = n
                        if al_equal(__xar_case_k_3, 12):
                            return al_equal(lbl, "rt_listen_fd")
                        elif al_equal(__xar_case_k_3, 14):
                            return al_equal(lbl, "rt_listen_port")
                        else:
                            return None
                    elif al_equal(__xar_case_k_2, 109):
                        __xar_case_k_3 = n
                        if al_equal(__xar_case_k_3, 11):
                            return al_equal(lbl, "rt_mmap_tab")
                        elif al_equal(__xar_case_k_3, 14):
                            return al_equal(lbl, "rt_mon_fl_lock")
                        elif al_equal(__xar_case_k_3, 15):
                            return (al_equal(lbl, "rt_mon_freelist") or al_equal(lbl, "rt_msg_slab_cnt"))
                        elif al_equal(__xar_case_k_3, 16):
                            return (al_equal(lbl, "rt_msg_slab_head") or al_equal(lbl, "rt_msg_slab_lock"))
                        elif al_equal(__xar_case_k_3, 17):
                            return al_equal(lbl, "rt_main_stk_limit")
                        elif al_equal(__xar_case_k_3, 19):
                            return al_equal(lbl, "rt_multicore_active")
                        else:
                            return None
                    elif al_equal(__xar_case_k_2, 110):
                        __xar_case_k_3 = n
                        if al_equal(__xar_case_k_3, 10):
                            return al_equal(lbl, "rt_node_id")
                        elif al_equal(__xar_case_k_3, 14):
                            return al_equal(lbl, "rt_nur_rsv_end")
                        elif al_equal(__xar_case_k_3, 15):
                            return al_equal(lbl, "rt_nur_rsv_base")
                        elif al_equal(__xar_case_k_3, 16):
                            return al_equal(lbl, "rt_next_local_id")
                        else:
                            return None
                    elif al_equal(__xar_case_k_2, 111):
                        return (al_bool(al_num_eq(n, 15)) and al_equal(lbl, "rt_opt_sbworker"))
                    elif al_equal(__xar_case_k_2, 112):
                        __xar_case_k_3 = n
                        if al_equal(__xar_case_k_3, 11):
                            return (al_equal(lbl, "rt_perm_end") or (al_equal(lbl, "rt_perm_ptr") or al_equal(lbl, "rt_proc_tab")))
                        elif al_equal(__xar_case_k_3, 12):
                            return (
                                al_equal(lbl, "rt_peer_lock") or
                                (
                                    al_equal(lbl, "rt_perm_lock") or
                                    (al_equal(lbl, "rt_pool_lock") or al_equal(lbl, "rt_proc_lock"))
                                )
                            )
                        elif al_equal(__xar_case_k_3, 14):
                            return (
                                al_equal(lbl, "rt_pool_inited") or
                                (
                                    al_equal(lbl, "rt_pool_l0_gen") or
                                    (al_equal(lbl, "rt_pool_l0_job") or al_equal(lbl, "rt_pool_l1_job"))
                                )
                            )
                        elif al_equal(__xar_case_k_3, 15):
                            return (
                                al_equal(lbl, "rt_peer_buckets") or
                                (
                                    al_equal(lbl, "rt_pool_l0_done") or
                                    (
                                        al_equal(lbl, "rt_pool_l0_lock") or
                                        (al_equal(lbl, "rt_pool_l1_done") or al_equal(lbl, "rt_pool_l1_lock"))
                                    )
                                )
                            )
                        elif al_equal(__xar_case_k_3, 16):
                            return (
                                al_equal(lbl, "rt_pool_fut_head") or
                                (
                                    al_equal(lbl, "rt_pool_fut_lock") or
                                    (
                                        al_equal(lbl, "rt_pool_fut_ring") or
                                        (
                                            al_equal(lbl, "rt_pool_fut_tail") or
                                            (al_equal(lbl, "rt_pool_nworkers") or al_equal(lbl, "rt_pool_wake_seq"))
                                        )
                                    )
                                )
                            )
                        elif al_equal(__xar_case_k_3, 18):
                            return (
                                al_equal(lbl, "rt_pool_l0_scratch") or
                                (al_equal(lbl, "rt_pool_l1_helpers") or al_equal(lbl, "rt_proc_generation"))
                            )
                        elif al_equal(__xar_case_k_3, 21):
                            return (al_equal(lbl, "rt_pool_l0_inline_job") or al_equal(lbl, "rt_pool_l1_inline_job"))
                        else:
                            return None
                    elif al_equal(__xar_case_k_2, 114):
                        __xar_case_k_3 = n
                        if al_equal(__xar_case_k_3, 14):
                            return al_equal(lbl, "rt_remote_pend")
                        elif al_equal(__xar_case_k_3, 18):
                            return al_equal(lbl, "rt_rl_stdin_poison")
                        else:
                            return None
                    elif al_equal(__xar_case_k_2, 115):
                        __xar_case_k_3 = n
                        if al_equal(__xar_case_k_3, 10):
                            return al_equal(lbl, "rt_shm_tab")
                        elif al_equal(__xar_case_k_3, 11):
                            return al_equal(lbl, "rt_sym_lock")
                        elif al_equal(__xar_case_k_3, 12):
                            return (al_equal(lbl, "rt_semi_size") or al_equal(lbl, "rt_str_empty"))
                        elif al_equal(__xar_case_k_3, 14):
                            return al_equal(lbl, "rt_sym_buckets")
                        elif al_equal(__xar_case_k_3, 17):
                            return al_equal(lbl, "rt_shm_generation")
                        elif al_equal(__xar_case_k_3, 19):
                            return al_equal(lbl, "rt_static_roots_end")
                        elif al_equal(__xar_case_k_3, 21):
                            return al_equal(lbl, "rt_static_roots_start")
                        else:
                            return None
                    elif al_equal(__xar_case_k_2, 116):
                        return (al_bool(al_num_eq(n, 15)) and al_equal(lbl, "rt_tcp_conn_cnt"))
                    elif al_equal(__xar_case_k_2, 117):
                        __xar_case_k_3 = n
                        if al_equal(__xar_case_k_3, 12):
                            return al_equal(lbl, "rt_uring_tab")
                        elif al_equal(__xar_case_k_3, 13):
                            return al_equal(lbl, "rt_ux_fd_lock")
                        elif al_equal(__xar_case_k_3, 14):
                            return al_equal(lbl, "rt_unix_fd_tab")
                        elif al_equal(__xar_case_k_3, 16):
                            return al_equal(lbl, "rt_user_cli_list")
                        elif al_equal(__xar_case_k_3, 19):
                            return al_equal(lbl, "rt_ux_fd_generation")
                        else:
                            return None
                    elif al_equal(__xar_case_k_2, 118):
                        __xar_case_k_3 = n
                        if al_equal(__xar_case_k_3, 8):
                            return al_equal(lbl, "rt_val_t")
                        elif al_equal(__xar_case_k_3, 16):
                            return al_equal(lbl, "rt_val_empty_str")
                        else:
                            return None
                    elif al_equal(__xar_case_k_2, 119):
                        return (al_bool(al_num_eq(n, 13)) and al_equal(lbl, "rt_weak_swept"))
                    elif al_equal(__xar_case_k_2, 120):
                        __xar_case_k_3 = n
                        if al_equal(__xar_case_k_3, 13):
                            return al_equal(lbl, "rt_xf_blk_cnt")
                        elif al_equal(__xar_case_k_3, 14):
                            return (al_equal(lbl, "rt_xf_blk_head") or al_equal(lbl, "rt_xf_blk_lock"))
                        else:
                            return None
                    else:
                        return None
            else:
                return None

# Identify known noreturn runtime error labels (reads at most `x0`, never returns to caller).
def xa_be_a64_peep_noreturn_trap_p(lbl):
    return (
        stringp(lbl) and
        (
            al_bool((al_len(lbl) >= 9)) and
            (
                al_bool(al_num_eq(al_at(lbl, 0), 114)) and
                (
                    al_bool(al_num_eq(al_at(lbl, 1), 116)) and
                    (
                        al_equal(lbl, "rt_sb_stack_err") or
                        (
                            al_equal(lbl, "rt_sandbox_fuel_err") or
                            (
                                al_equal(lbl, "rt_err_type") or
                                (
                                    al_equal(lbl, "rt_err_pair") or
                                    (
                                        al_equal(lbl, "rt_err_not_num") or
                                        (
                                            al_equal(lbl, "rt_err_i64_val") or
                                            (
                                                al_equal(lbl, "rt_prim_oob") or
                                                (
                                                    al_equal(lbl, "rt_div_zero") or
                                                    (
                                                        al_equal(lbl, "rt_err_arity") or
                                                        (
                                                            al_equal(lbl, "rt_err_i64raw_ovf") or
                                                            (
                                                                al_equal(lbl, "rt_sb_cap_err") or
                                                                (al_equal(lbl, "rt_gc_oom") or al_equal(lbl, "rt_err_catch_depth"))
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

# Compute the 29-bit GPR use mask of `(bl lbl)`, honoring noreturn traps, `rt_tail_guard_chk` (`x0, x11`), and exact
# per-callee argument masks in `call-use-m` while always preserving GC roots `x19..x22`, `x26..x28` (`x23..x25` if `ladr-p`).
def xa_be_a64_peep_bl_use(lbl, bl_use, trap_live, call_use_m):
    if al_truthy(xa_be_a64_peep_noreturn_trap_p(lbl)):
        return trap_live
    elif ((not (call_use_m is None)) and (lbl in call_use_m)):
        v = call_use_m.get(lbl)
        return ((bl_use & 536346624) | (head(v) if pairp(v) else v))
    elif al_equal(lbl, "rt_tail_guard_chk"):
        return (trap_live | 2048)
    else:
        return bl_use

# Return packed 58-bit fixnum `(use-mask | (def-mask << 29))` for one AArch64 IR instruction (zero allocation).
def xa_be_a64_peep_live_ud(ins, bl_use, trap_live, call_use_m):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("lbl")) or al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("b-far")) or al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("bcond-far")) or al_equal(__xar_case_k, sym("ret")) or al_equal(__xar_case_k, sym("dmb-oshld")) or al_equal(__xar_case_k, sym("dmb-osh")) or al_equal(__xar_case_k, sym("dmb-ishld")) or al_equal(__xar_case_k, sym("dmb-ish")) or al_equal(__xar_case_k, sym("dsb-ish")) or al_equal(__xar_case_k, sym("dsb-ishst")) or al_equal(__xar_case_k, sym("dsb-sy")) or al_equal(__xar_case_k, sym("isb")) or al_equal(__xar_case_k, sym("wfi")) or al_equal(__xar_case_k, sym("yield")) or al_equal(__xar_case_k, sym("clrex")) or al_equal(__xar_case_k, sym("nop")) or al_equal(__xar_case_k, sym("align8")) or al_equal(__xar_case_k, sym("align16")) or al_equal(__xar_case_k, sym("align32")) or al_equal(__xar_case_k, sym("brk")) or al_equal(__xar_case_k, sym("fadd-d")) or al_equal(__xar_case_k, sym("fsub-d")) or al_equal(__xar_case_k, sym("fmul-d")) or al_equal(__xar_case_k, sym("fdiv-d")) or al_equal(__xar_case_k, sym("fsqrt-d")) or al_equal(__xar_case_k, sym("fmadd-d")) or al_equal(__xar_case_k, sym("fmsub-d")) or al_equal(__xar_case_k, sym("fcmp-d")) or al_equal(__xar_case_k, sym("fcsel-d")) or al_equal(__xar_case_k, sym("fmov-dd")) or al_equal(__xar_case_k, sym("fadd-s")) or al_equal(__xar_case_k, sym("fsub-s")) or al_equal(__xar_case_k, sym("fmul-s")) or al_equal(__xar_case_k, sym("fdiv-s")) or al_equal(__xar_case_k, sym("fsqrt-s")) or al_equal(__xar_case_k, sym("fmadd-s")) or al_equal(__xar_case_k, sym("fmsub-s")) or al_equal(__xar_case_k, sym("fcmp-s")) or al_equal(__xar_case_k, sym("fmov-ss")) or al_equal(__xar_case_k, sym("fcvt-ds")) or al_equal(__xar_case_k, sym("fcvt-sd")) or al_equal(__xar_case_k, sym("fcvt-sh")) or al_equal(__xar_case_k, sym("fcvt-hs")) or al_equal(__xar_case_k, sym("v-fcvtl-h")) or al_equal(__xar_case_k, sym("v-fcvtl2-h")) or al_equal(__xar_case_k, sym("v-fcvtn-h")) or al_equal(__xar_case_k, sym("v-fcvtn2-h")) or al_equal(__xar_case_k, sym("cnt-8b")) or al_equal(__xar_case_k, sym("addv-8b")) or al_equal(__xar_case_k, sym("v-mov")) or al_equal(__xar_case_k, sym("v-fcvtl")) or al_equal(__xar_case_k, sym("v-fcvtl2")) or al_equal(__xar_case_k, sym("v-sxtl")) or al_equal(__xar_case_k, sym("v-addp-d")) or al_equal(__xar_case_k, sym("v-faddp-d")) or al_equal(__xar_case_k, sym("v-dup-s")) or al_equal(__xar_case_k, sym("v-dup-d")) or al_equal(__xar_case_k, sym("v-movi0")) or al_equal(__xar_case_k, sym("fmov-di")) or al_equal(__xar_case_k, sym("v-add")) or al_equal(__xar_case_k, sym("v-sub")) or al_equal(__xar_case_k, sym("v-mul")) or al_equal(__xar_case_k, sym("v-mla")) or al_equal(__xar_case_k, sym("v-smin")) or al_equal(__xar_case_k, sym("v-smax")) or al_equal(__xar_case_k, sym("v-cmeq")) or al_equal(__xar_case_k, sym("v-cmgt")) or al_equal(__xar_case_k, sym("v-fadd")) or al_equal(__xar_case_k, sym("v-fsub")) or al_equal(__xar_case_k, sym("v-fmul")) or al_equal(__xar_case_k, sym("v-fdiv")) or al_equal(__xar_case_k, sym("v-fsqrt")) or al_equal(__xar_case_k, sym("v-fmla")) or al_equal(__xar_case_k, sym("v-fmls")) or al_equal(__xar_case_k, sym("v-fcmeq")) or al_equal(__xar_case_k, sym("v-fcmgt")) or al_equal(__xar_case_k, sym("v-orr")) or al_equal(__xar_case_k, sym("v-and")) or al_equal(__xar_case_k, sym("v-eor")) or al_equal(__xar_case_k, sym("v-bsl")) or al_equal(__xar_case_k, sym("v-rev32")) or al_equal(__xar_case_k, sym("v-sha1c")) or al_equal(__xar_case_k, sym("v-sha1p")) or al_equal(__xar_case_k, sym("v-sha1m")) or al_equal(__xar_case_k, sym("v-sha1su0")) or al_equal(__xar_case_k, sym("v-sha1h")) or al_equal(__xar_case_k, sym("v-sha1su1")) or al_equal(__xar_case_k, sym("v-sha256h")) or al_equal(__xar_case_k, sym("v-sha256h2")) or al_equal(__xar_case_k, sym("v-sha256su0")) or al_equal(__xar_case_k, sym("v-sha256su1")) or al_equal(__xar_case_k, sym("v-smull-h8")) or al_equal(__xar_case_k, sym("v-smull2-h8")) or al_equal(__xar_case_k, sym("v-smull-s4")) or al_equal(__xar_case_k, sym("v-smull2-s4")) or al_equal(__xar_case_k, sym("v-addp-s4")) or al_equal(__xar_case_k, sym("v-saddlp-s4")) or al_equal(__xar_case_k, sym("v-ushr")) or al_equal(__xar_case_k, sym("v-usra")) or al_equal(__xar_case_k, sym("v-addv")) or al_equal(__xar_case_k, sym("v-sminv")) or al_equal(__xar_case_k, sym("v-smaxv")) or al_equal(__xar_case_k, sym("v-dup-elt")):
        return 0
    elif al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("adr-lbl-add")) or al_equal(__xar_case_k, sym("adr-ldr-x")) or al_equal(__xar_case_k, sym("cset")) or al_equal(__xar_case_k, sym("mrs-cntvct")) or al_equal(__xar_case_k, sym("mrs-tpidr")) or al_equal(__xar_case_k, sym("mrs-ctr-el0")) or al_equal(__xar_case_k, sym("mrs-sysreg")) or al_equal(__xar_case_k, sym("fmov-xd")) or al_equal(__xar_case_k, sym("fmov-xs")) or al_equal(__xar_case_k, sym("fcvtzs-xd")) or al_equal(__xar_case_k, sym("v-umov-b")) or al_equal(__xar_case_k, sym("v-umov-h")) or al_equal(__xar_case_k, sym("v-umov-s")) or al_equal(__xar_case_k, sym("v-umov-d")) or al_equal(__xar_case_k, sym("v-smov-b")) or al_equal(__xar_case_k, sym("v-smov-h")) or al_equal(__xar_case_k, sym("v-smov-s")):
        return al_wrap((xa_be_a64_peep_gbit(head(tail(ins))) << 29))
    elif al_equal(__xar_case_k, sym("movk")):
        return xa_be_a64_peep_gbit(head(tail(ins)))
    elif al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("mvn-r")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("clz")) or al_equal(__xar_case_k, sym("rbit")) or al_equal(__xar_case_k, sym("rev")) or al_equal(__xar_case_k, sym("rev32")) or al_equal(__xar_case_k, sym("ror-i32")) or al_equal(__xar_case_k, sym("ror-i64")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("subs-i")) or al_equal(__xar_case_k, sym("adds-i12")) or al_equal(__xar_case_k, sym("subs-i12")) or al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("and-bm0")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("orr-bm0")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("eor-bm0")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldar-x")) or al_equal(__xar_case_k, sym("ldar-w")) or al_equal(__xar_case_k, sym("ldar-h")) or al_equal(__xar_case_k, sym("ldar-b")) or al_equal(__xar_case_k, sym("ldaxr-x")) or al_equal(__xar_case_k, sym("ldaxr-w")) or al_equal(__xar_case_k, sym("ldaxr-h")) or al_equal(__xar_case_k, sym("ldaxr-b")):
        return (xa_be_a64_peep_gbit(nth(2, ins)) | al_wrap((xa_be_a64_peep_gbit(head(tail(ins))) << 29)))
    elif al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("adds-r")) or al_equal(__xar_case_k, sym("subs-r")) or al_equal(__xar_case_k, sym("add-ext")) or al_equal(__xar_case_k, sym("sub-ext")) or al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("add-r-lsr")) or al_equal(__xar_case_k, sym("add-r-asr")) or al_equal(__xar_case_k, sym("sub-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsr")) or al_equal(__xar_case_k, sym("sub-r-asr")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("bic-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("orn-r")) or al_equal(__xar_case_k, sym("and-r-lsl")) or al_equal(__xar_case_k, sym("and-r-lsr")) or al_equal(__xar_case_k, sym("and-r-asr")) or al_equal(__xar_case_k, sym("orr-r-lsl")) or al_equal(__xar_case_k, sym("orr-r-lsr")) or al_equal(__xar_case_k, sym("orr-r-asr")) or al_equal(__xar_case_k, sym("eor-r-lsl")) or al_equal(__xar_case_k, sym("eor-r-lsr")) or al_equal(__xar_case_k, sym("eor-r-asr")) or al_equal(__xar_case_k, sym("mul")) or al_equal(__xar_case_k, sym("smulh")) or al_equal(__xar_case_k, sym("umulh")) or al_equal(__xar_case_k, sym("sdiv")) or al_equal(__xar_case_k, sym("udiv")) or al_equal(__xar_case_k, sym("udiv32")) or al_equal(__xar_case_k, sym("lslv")) or al_equal(__xar_case_k, sym("lsrv")) or al_equal(__xar_case_k, sym("asrv")) or al_equal(__xar_case_k, sym("rorv")) or al_equal(__xar_case_k, sym("rorv32")) or al_equal(__xar_case_k, sym("csel")) or al_equal(__xar_case_k, sym("csinc")) or al_equal(__xar_case_k, sym("csinv")) or al_equal(__xar_case_k, sym("csneg")) or al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("ldrsb-rx")) or al_equal(__xar_case_k, sym("stlxr-x")) or al_equal(__xar_case_k, sym("stlxr-w")) or al_equal(__xar_case_k, sym("stlxr-h")) or al_equal(__xar_case_k, sym("stlxr-b")):
        return ((xa_be_a64_peep_gbit(nth(2, ins)) | xa_be_a64_peep_gbit(nth(3, ins))) | al_wrap((xa_be_a64_peep_gbit(head(tail(ins))) << 29)))
    elif al_equal(__xar_case_k, sym("casal-x")) or al_equal(__xar_case_k, sym("casal-w")) or al_equal(__xar_case_k, sym("casal-h")) or al_equal(__xar_case_k, sym("casal-b")):
        return ((xa_be_a64_peep_gbit(head(tail(ins))) | (xa_be_a64_peep_gbit(nth(2, ins)) | xa_be_a64_peep_gbit(nth(3, ins)))) | al_wrap((xa_be_a64_peep_gbit(head(tail(ins))) << 29)))
    elif al_equal(__xar_case_k, sym("ldaddal-x")) or al_equal(__xar_case_k, sym("ldaddal-w")) or al_equal(__xar_case_k, sym("ldaddal-h")) or al_equal(__xar_case_k, sym("ldaddal-b")) or al_equal(__xar_case_k, sym("swpal-x")) or al_equal(__xar_case_k, sym("swpal-w")) or al_equal(__xar_case_k, sym("swpal-h")) or al_equal(__xar_case_k, sym("swpal-b")) or al_equal(__xar_case_k, sym("ldsetal-x")) or al_equal(__xar_case_k, sym("ldsetal-w")) or al_equal(__xar_case_k, sym("ldclral-x")) or al_equal(__xar_case_k, sym("ldclral-w")):
        return ((xa_be_a64_peep_gbit(head(tail(ins))) | xa_be_a64_peep_gbit(nth(3, ins))) | al_wrap((xa_be_a64_peep_gbit(nth(2, ins)) << 29)))
    elif al_equal(__xar_case_k, sym("madd")) or al_equal(__xar_case_k, sym("msub")):
        return ((xa_be_a64_peep_gbit(nth(2, ins)) | (xa_be_a64_peep_gbit(nth(3, ins)) | xa_be_a64_peep_gbit(nth(4, ins)))) | al_wrap((xa_be_a64_peep_gbit(head(tail(ins))) << 29)))
    elif al_equal(__xar_case_k, sym("cmp-i")) or al_equal(__xar_case_k, sym("cmn-i")) or al_equal(__xar_case_k, sym("cmp-i12")) or al_equal(__xar_case_k, sym("cmn-i12")) or al_equal(__xar_case_k, sym("ccmp-i")) or al_equal(__xar_case_k, sym("tst-bm")) or al_equal(__xar_case_k, sym("tst-bm0")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("cbz-far")) or al_equal(__xar_case_k, sym("cbnz-far")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")) or al_equal(__xar_case_k, sym("tbz-far")) or al_equal(__xar_case_k, sym("tbnz-far")) or al_equal(__xar_case_k, sym("dc-cvau")) or al_equal(__xar_case_k, sym("dc-cvac")) or al_equal(__xar_case_k, sym("dc-civac")) or al_equal(__xar_case_k, sym("dc-ivac")) or al_equal(__xar_case_k, sym("ic-ivau")) or al_equal(__xar_case_k, sym("msr-tpidr")) or al_equal(__xar_case_k, sym("msr-sysreg")) or al_equal(__xar_case_k, sym("br")):
        return xa_be_a64_peep_gbit(head(tail(ins)))
    elif al_equal(__xar_case_k, sym("cmp-r")) or al_equal(__xar_case_k, sym("cmp-r-asr63")) or al_equal(__xar_case_k, sym("cmp-r-lsl")) or al_equal(__xar_case_k, sym("cmp-r-lsr")) or al_equal(__xar_case_k, sym("cmp-r-asr")) or al_equal(__xar_case_k, sym("tst-r")) or al_equal(__xar_case_k, sym("tst-r-lsl")) or al_equal(__xar_case_k, sym("tst-r-lsr")) or al_equal(__xar_case_k, sym("tst-r-asr")) or al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("str-b")) or al_equal(__xar_case_k, sym("stur-b")) or al_equal(__xar_case_k, sym("stlr-x")) or al_equal(__xar_case_k, sym("stlr-w")) or al_equal(__xar_case_k, sym("stlr-h")) or al_equal(__xar_case_k, sym("stlr-b")):
        return (xa_be_a64_peep_gbit(head(tail(ins))) | xa_be_a64_peep_gbit(nth(2, ins)))
    elif al_equal(__xar_case_k, sym("cmp-sp")) or al_equal(__xar_case_k, sym("fmov-dx")) or al_equal(__xar_case_k, sym("fmov-sx")) or al_equal(__xar_case_k, sym("scvtf-dx")) or al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("ldur-s")) or al_equal(__xar_case_k, sym("ldr-q")) or al_equal(__xar_case_k, sym("ldur-q")) or al_equal(__xar_case_k, sym("str-d")) or al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("str-s")) or al_equal(__xar_case_k, sym("stur-s")) or al_equal(__xar_case_k, sym("str-q")) or al_equal(__xar_case_k, sym("stur-q")):
        return xa_be_a64_peep_gbit(nth(2, ins))
    elif al_equal(__xar_case_k, sym("ldr-rd")) or al_equal(__xar_case_k, sym("ldr-rs")) or al_equal(__xar_case_k, sym("ldr-rq")) or al_equal(__xar_case_k, sym("str-rd")) or al_equal(__xar_case_k, sym("str-rs")) or al_equal(__xar_case_k, sym("str-rq")):
        return (xa_be_a64_peep_gbit(nth(2, ins)) | xa_be_a64_peep_gbit(nth(3, ins)))
    elif al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("str-rh")) or al_equal(__xar_case_k, sym("str-rb")):
        return (xa_be_a64_peep_gbit(head(tail(ins))) | (xa_be_a64_peep_gbit(nth(2, ins)) | xa_be_a64_peep_gbit(nth(3, ins))))
    elif al_equal(__xar_case_k, sym("adr-str-x")):
        return (xa_be_a64_peep_gbit(head(tail(ins))) | al_wrap((xa_be_a64_peep_gbit(nth(2, ins)) << 29)))
    elif al_equal(__xar_case_k, sym("ldp-off")):
        return (xa_be_a64_peep_gbit(nth(3, ins)) | al_wrap(((xa_be_a64_peep_gbit(head(tail(ins))) | xa_be_a64_peep_gbit(nth(2, ins))) << 29)))
    elif al_equal(__xar_case_k, sym("ldp-post")):
        return (xa_be_a64_peep_gbit(nth(3, ins)) | al_wrap(((xa_be_a64_peep_gbit(head(tail(ins))) | (xa_be_a64_peep_gbit(nth(2, ins)) | xa_be_a64_peep_gbit(nth(3, ins)))) << 29)))
    elif al_equal(__xar_case_k, sym("stp-off")) or al_equal(__xar_case_k, sym("stp-pre")):
        return (xa_be_a64_peep_gbit(head(tail(ins))) | (xa_be_a64_peep_gbit(nth(2, ins)) | xa_be_a64_peep_gbit(nth(3, ins))))
    elif al_equal(__xar_case_k, sym("stp-d-off")) or al_equal(__xar_case_k, sym("ldp-d-off")) or al_equal(__xar_case_k, sym("stp-q-off")) or al_equal(__xar_case_k, sym("ldp-q-off")) or al_equal(__xar_case_k, sym("v-dup-gpr")):
        return xa_be_a64_peep_gbit(nth(3, ins))
    elif al_equal(__xar_case_k, sym("bl")):
        lbl = head(tail(ins))
        v = (call_use_m.get(lbl) if ((not (call_use_m is None)) and (lbl in call_use_m)) else None)
        dmask = (al_wrap((tail(v) << 29)) if pairp(v) else 140736951484416)
        return (xa_be_a64_peep_bl_use(lbl, bl_use, trap_live, call_use_m) | dmask)
    elif al_equal(__xar_case_k, sym("blr")):
        return ((bl_use | xa_be_a64_peep_gbit(head(tail(ins)))) | 140736951484416)
    elif al_equal(__xar_case_k, sym("svc")):
        return 536871231
    else:
        return 536870911

# Check whether `ins` is a pure single-GPR-defining instruction safe to delete when its destination `0..25` is dead.
def xa_be_a64_peep_pure_dce_p(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("movk")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("add-r-lsr")) or al_equal(__xar_case_k, sym("add-r-asr")) or al_equal(__xar_case_k, sym("sub-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsr")) or al_equal(__xar_case_k, sym("sub-r-asr")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("bic-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("orn-r")) or al_equal(__xar_case_k, sym("and-r-lsl")) or al_equal(__xar_case_k, sym("and-r-lsr")) or al_equal(__xar_case_k, sym("and-r-asr")) or al_equal(__xar_case_k, sym("orr-r-lsl")) or al_equal(__xar_case_k, sym("orr-r-lsr")) or al_equal(__xar_case_k, sym("orr-r-asr")) or al_equal(__xar_case_k, sym("eor-r-lsl")) or al_equal(__xar_case_k, sym("eor-r-lsr")) or al_equal(__xar_case_k, sym("eor-r-asr")) or al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("and-bm0")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("orr-bm0")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("eor-bm0")) or al_equal(__xar_case_k, sym("mul")) or al_equal(__xar_case_k, sym("smulh")) or al_equal(__xar_case_k, sym("umulh")) or al_equal(__xar_case_k, sym("madd")) or al_equal(__xar_case_k, sym("msub")) or al_equal(__xar_case_k, sym("lslv")) or al_equal(__xar_case_k, sym("lsrv")) or al_equal(__xar_case_k, sym("asrv")) or al_equal(__xar_case_k, sym("rorv")) or al_equal(__xar_case_k, sym("rorv32")) or al_equal(__xar_case_k, sym("ror-i32")) or al_equal(__xar_case_k, sym("ror-i64")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")) or al_equal(__xar_case_k, sym("rbit")) or al_equal(__xar_case_k, sym("clz")) or al_equal(__xar_case_k, sym("rev")) or al_equal(__xar_case_k, sym("rev32")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("mvn-r")) or al_equal(__xar_case_k, sym("cset")) or al_equal(__xar_case_k, sym("csel")) or al_equal(__xar_case_k, sym("csinc")) or al_equal(__xar_case_k, sym("csinv")) or al_equal(__xar_case_k, sym("csneg")) or al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("adr-lbl-add")) or al_equal(__xar_case_k, sym("fmov-xd")) or al_equal(__xar_case_k, sym("fmov-xs")) or al_equal(__xar_case_k, sym("fcvtzs-xd")) or al_equal(__xar_case_k, sym("v-umov-b")) or al_equal(__xar_case_k, sym("v-umov-h")) or al_equal(__xar_case_k, sym("v-umov-s")) or al_equal(__xar_case_k, sym("v-umov-d")) or al_equal(__xar_case_k, sym("v-smov-b")) or al_equal(__xar_case_k, sym("v-smov-h")) or al_equal(__xar_case_k, sym("v-smov-s")):
        d = nth(1, ins)
        return (al_bool((d >= 0)) and al_bool((d <= 25)))
    else:
        return None

# Check whether `ins` can be retargeted to a new destination GPR `0..25` by replacing `(nth 1 ins)` (never `x26..x28`).
def xa_be_a64_peep_retargetable_p(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("subs-i")) or al_equal(__xar_case_k, sym("adds-i12")) or al_equal(__xar_case_k, sym("subs-i12")) or al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("adds-r")) or al_equal(__xar_case_k, sym("subs-r")) or al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("add-r-lsr")) or al_equal(__xar_case_k, sym("add-r-asr")) or al_equal(__xar_case_k, sym("sub-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsr")) or al_equal(__xar_case_k, sym("sub-r-asr")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("bic-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("orn-r")) or al_equal(__xar_case_k, sym("and-r-lsl")) or al_equal(__xar_case_k, sym("and-r-lsr")) or al_equal(__xar_case_k, sym("and-r-asr")) or al_equal(__xar_case_k, sym("orr-r-lsl")) or al_equal(__xar_case_k, sym("orr-r-lsr")) or al_equal(__xar_case_k, sym("orr-r-asr")) or al_equal(__xar_case_k, sym("eor-r-lsl")) or al_equal(__xar_case_k, sym("eor-r-lsr")) or al_equal(__xar_case_k, sym("eor-r-asr")) or al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("and-bm0")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("orr-bm0")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("eor-bm0")) or al_equal(__xar_case_k, sym("mul")) or al_equal(__xar_case_k, sym("smulh")) or al_equal(__xar_case_k, sym("umulh")) or al_equal(__xar_case_k, sym("sdiv")) or al_equal(__xar_case_k, sym("udiv")) or al_equal(__xar_case_k, sym("udiv32")) or al_equal(__xar_case_k, sym("madd")) or al_equal(__xar_case_k, sym("msub")) or al_equal(__xar_case_k, sym("lslv")) or al_equal(__xar_case_k, sym("lsrv")) or al_equal(__xar_case_k, sym("asrv")) or al_equal(__xar_case_k, sym("rorv")) or al_equal(__xar_case_k, sym("rorv32")) or al_equal(__xar_case_k, sym("ror-i32")) or al_equal(__xar_case_k, sym("ror-i64")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")) or al_equal(__xar_case_k, sym("rbit")) or al_equal(__xar_case_k, sym("clz")) or al_equal(__xar_case_k, sym("rev")) or al_equal(__xar_case_k, sym("rev32")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("mvn-r")) or al_equal(__xar_case_k, sym("cset")) or al_equal(__xar_case_k, sym("csel")) or al_equal(__xar_case_k, sym("csinc")) or al_equal(__xar_case_k, sym("csinv")) or al_equal(__xar_case_k, sym("csneg")) or al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("adr-lbl-add")) or al_equal(__xar_case_k, sym("adr-ldr-x")) or al_equal(__xar_case_k, sym("fmov-xd")) or al_equal(__xar_case_k, sym("fmov-xs")) or al_equal(__xar_case_k, sym("fcvtzs-xd")) or al_equal(__xar_case_k, sym("v-umov-b")) or al_equal(__xar_case_k, sym("v-umov-h")) or al_equal(__xar_case_k, sym("v-umov-s")) or al_equal(__xar_case_k, sym("v-umov-d")) or al_equal(__xar_case_k, sym("v-smov-b")) or al_equal(__xar_case_k, sym("v-smov-h")) or al_equal(__xar_case_k, sym("v-smov-s")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("ldrsb-rx")):
        d = nth(1, ins)
        return (al_bool((d >= 0)) and al_bool((d <= 25)))
    else:
        return None

# Partition `ir` into basic blocks `(bid rev-insns buse bdef succ-lbls exit-live fallthrough-p)`,
# computing `buse`/`bdef` incrementally in one pass and tracking local `adr-lbl` (catch handlers) without a pre-scan.
# When `raw-mv-p` is true, `(ret)` always preserves `x0..x7` (`536346879`) even if `(str-x 31 28 224)` ran earlier.
def xa_be_a64_peep_split_blks_ex(xs, bid, cur_rev, cur_nonlbl, seen_clr, buse, bdef, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, lbl_m, acc):
    if (xs is None):
        acc1 = (acc if (cur_rev is None) else cons([bid, cur_rev, buse, bdef, None, 536870911, None], acc))
        return [acc1, lbl_m, has_ladr]
    else:
        ins = head(xs)
        r1 = tail(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("lbl")):
            l = nth(1, ins)
            if al_truthy(cur_nonlbl):
                nbid = al_wrap((bid + 1))
                return xa_be_a64_peep_split_blks_ex(r1, nbid, [ins], None, None, 0, 0, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, map_put(lbl_m, l, nbid), cons([bid, cur_rev, buse, bdef, None, 0, True], acc))
            else:
                return xa_be_a64_peep_split_blks_ex(r1, bid, cons(ins, cur_rev), None, seen_clr, buse, bdef, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, map_put(lbl_m, l, bid), acc)
        elif al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("b-far")):
            return xa_be_a64_peep_split_blks_ex(r1, al_wrap((bid + 1)), None, None, None, 0, 0, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, lbl_m, cons([bid, cons(ins, cur_rev), buse, bdef, [nth(1, ins)], 0, None], acc))
        elif al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("bcond-far")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbz-far")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("cbnz-far")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbz-far")) or al_equal(__xar_case_k, sym("tbnz")) or al_equal(__xar_case_k, sym("tbnz-far")):
            ud = xa_be_a64_peep_live_ud(ins, bl_use, trap_live, call_use_m)
            buse1 = (buse | ((ud & 536870911) & (536870911 ^ bdef)))
            tgt = (
                nth(3, ins)
                if (al_eq(op, sym("tbz")) or
                    al_eq(op, sym("tbz-far")) or
                    al_eq(op, sym("tbnz")) or
                    al_eq(op, sym("tbnz-far")))
                else nth(2, ins)
            )
            return xa_be_a64_peep_split_blks_ex(r1, al_wrap((bid + 1)), None, None, None, 0, 0, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, lbl_m, cons([bid, cons(ins, cur_rev), buse1, bdef, [tgt], 0, True], acc))
        elif al_equal(__xar_case_k, sym("ret")):
            ex = (536346625 if (al_truthy(seen_clr) and (not al_truthy(raw_mv_p))) else 536346879)
            return xa_be_a64_peep_split_blks_ex(r1, al_wrap((bid + 1)), None, None, None, 0, 0, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, lbl_m, cons([bid, cons(ins, cur_rev), buse, bdef, None, ex, None], acc))
        elif al_equal(__xar_case_k, sym("brk")):
            return xa_be_a64_peep_split_blks_ex(r1, al_wrap((bid + 1)), None, None, None, 0, 0, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, lbl_m, cons([bid, cons(ins, cur_rev), buse, bdef, None, 0, None], acc))
        elif al_equal(__xar_case_k, sym("br")):
            u = xa_be_a64_peep_gbit(nth(1, ins))
            buse1 = (buse | (u & (536870911 ^ bdef)))
            return xa_be_a64_peep_split_blks_ex(r1, al_wrap((bid + 1)), None, None, None, 0, 0, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, lbl_m, cons([bid, cons(ins, cur_rev), buse1, bdef, None, 536870911, None], acc))
        else:
            ud = xa_be_a64_peep_live_ud(ins, bl_use, trap_live, call_use_m)
            u = (ud & 536870911)
            d = (ud >> 29)
            buse1 = (buse | (u & (536870911 ^ bdef)))
            bdef1 = (bdef | d)
            ladr1 = (
                has_ladr
                if al_truthy(has_ladr)
                else al_or(
                    (xa_be_a64_peep_local_lbl_p(nth(2, ins)) if al_eq(op, sym("adr-lbl")) else None),
                    lambda: (
                        xa_be_a64_peep_local_lbl_p(head(tail(ins)))
                        if (al_eq(op, sym("bl")) or al_eq(op, sym("u64-lbl")) or al_eq(op, sym("addr")))
                        else None
                    )
                )
            )
            sc1 = (al_equal(nth(1, ins), 31) if (al_eq(op, sym("str-x")) and al_equal(nth(2, ins), 28) and al_equal(nth(3, ins), 224)) else (None if (al_eq(op, sym("bl")) or al_eq(op, sym("blr"))) else seen_clr))
            return xa_be_a64_peep_split_blks_ex(r1, bid, cons(ins, cur_rev), True, sc1, buse1, bdef1, bl_use, trap_live, call_use_m, raw_mv_p, ladr1, lbl_m, acc)

# Legacy single-ABI wrapper for `xa-be-a64-peep-split-blks-ex` (`raw-mv-p = nil`).
def xa_be_a64_peep_split_blks(xs, bid, cur_rev, cur_nonlbl, seen_clr, buse, bdef, bl_use, trap_live, call_use_m, has_ladr, lbl_m, acc):
    return xa_be_a64_peep_split_blks_ex(xs, bid, cur_rev, cur_nonlbl, seen_clr, buse, bdef, bl_use, trap_live, call_use_m, None, has_ladr, lbl_m, acc)

