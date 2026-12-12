# [Alien pure view (python) | 63 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
class AlienError(RuntimeError): pass
def raise_err(message): raise AlienError(message)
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

# Regression: GPR moves to or from the 16-byte FP parcopy temps (`mem-16tmp`/`mem-simd`) lower to 8-byte `ldur`/`stur`
# instead of being dropped, so mixed GPR/FP cycles closed through shared raw slots deliver every value.
def xa_be_a64_parcopy_mixed_selftest():
    fr = [
        sym("a64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        None,
        None,
        None,
        None,
        map_put(map_put({}, 0, -96), 1, -104),
        -32,
        -48,
        -64,
        -80,
        112,
        {},
        None,
        {},
        None,
        None,
        None,
        None,
        None,
        {}
    ]
    s0 = [None, None, None]
    c1 = [cons("d3", [sym("raw-slot"), 0]), cons([sym("raw-slot"), 0], "x5"), cons("x5", "d3")]
    c2 = [cons("x5", [sym("raw-slot"), 0]), cons([sym("raw-slot"), 0], "d3"), cons("d3", "x5")]
    c3 = [
        cons("x5", [sym("raw-slot"), 1]),
        cons([sym("raw-slot"), 1], "d2"),
        cons("d2", [sym("raw-slot"), 0]),
        cons([sym("raw-slot"), 0], "x5"),
        cons("x6", "x7"),
        cons("x7", "x6")
    ]
    return (
        (
            (
                (
                    (
                        (xa_be_a64_pcmix_run(c3, fr) if al_truthy(xa_be_a64_pcmix_run(c2, fr)) else None)
                        if al_truthy(xa_be_a64_pcmix_run(c1, fr))
                        else None
                    )
                    if al_equal(head(xa_be_a64_mov_xloc(cons(sym("mem-simd"), -80), cons(sym("gpr"), 8), fr, s0)), [[sym("stur-x"), 8, 29, -80]])
                    else None
                )
                if al_equal(head(xa_be_a64_mov_xloc(cons(sym("gpr"), 7), cons(sym("mem-simd"), -64), fr, s0)), [[sym("ldur-x"), 7, 29, -64]])
                else None
            )
            if al_equal(head(xa_be_a64_mov_xloc(cons(sym("mem-16tmp"), -48), cons(sym("gpr"), 6), fr, s0)), [[sym("stur-x"), 6, 29, -48]])
            else None
        )
        if al_equal(head(xa_be_a64_mov_xloc(cons(sym("gpr"), 5), cons(sym("mem-16tmp"), -32), fr, s0)), [[sym("ldur-x"), 5, 29, -32]])
        else None
    )

# Peephole a single `and-bm x9, x10, #1; cmp x9, #0` test followed by `tail` (and a `.Lc0` flag-dead exit).
def xa_be_a64_cmp0_tst_case(tail_2):
    return xa_be_a64_peephole(append([[sym("lbl"), "cmp0_fn"], [sym("and-bm"), 9, 10, 0, 0], [sym("cmp-i"), 9, 0]], tail_2))

# Regression: the forward pass drops label 34's repeated `cmp x9, x23` (its only edge already set those flags), so
# the backward pass must keep `lsl + cmp + b.le 34` unfused: a swapped `cmp-r-lsl` would invert what 34's reader sees.
def xa_be_a64_shcmp_reuse_selftest():
    out = xa_be_a64_peephole(
        [
            [sym("lbl"), "shcmp_reuse"],
            [sym("ldur-x"), 4, 19, 3],
            [sym("ubfm"), 9, 4, 61, 60],
            [sym("cmp-r"), 9, 23],
            [sym("bcond"), "le", 34],
            [sym("movn"), 0, 63, 0],
            [sym("b"), 44],
            [sym("lbl"), 34],
            [sym("cmp-r"), 9, 23],
            [sym("bcond"), "lt", 35],
            [sym("movn"), 0, 31, 0],
            [sym("b"), 44],
            [sym("lbl"), 35],
            [sym("movz"), 0, 8, 0],
            [sym("lbl"), 44],
            [sym("ret")]
        ]
    )
    if ((not al_truthy(xa_be_a64_ir_has_op_p(out, sym("cmp-r-lsl")))) and
        al_truthy(xa_be_a64_ir_has_exact_op_p(out, [sym("cmp-r"), 9, 23])) and
        al_truthy(xa_be_a64_ir_has_exact_op_p(out, [sym("bcond"), "le", 34]))):
        return True
    else:
        raise RuntimeError(("a64 shifted-compare flag-reuse selftest failed: " + format_sexp(out)))

# Regression: `and-bm d; cmp-i d 0` -> `tst-bm` clears C (cmp #0 leaves C=1), so it must not fire before a
# carry-dependent reader (b.hi/b.ls/b.hs/b.lo, cset/csel) or a branch whose local target reads the flags.
def xa_be_a64_cmp0_tst_selftest():
    exit_tail = [[sym("movz"), 0, 1, 0], [sym("ret")], [sym("lbl"), ".Lc0"], [sym("movz"), 0, 2, 0], [sym("ret")]]
    r_hi = xa_be_a64_cmp0_tst_case(cons([sym("bcond"), "hi", ".Lc0"], exit_tail))
    r_ls = xa_be_a64_cmp0_tst_case(cons([sym("bcond"), "ls", ".Lc0"], exit_tail))
    r_hs = xa_be_a64_cmp0_tst_case(cons([sym("bcond"), "hs", ".Lc0"], exit_tail))
    r_lo = xa_be_a64_cmp0_tst_case(cons([sym("bcond"), "lo", ".Lc0"], exit_tail))
    r_cset = xa_be_a64_cmp0_tst_case([[sym("cset"), 0, "hs"], [sym("ret")]])
    r_csel = xa_be_a64_cmp0_tst_case([[sym("csel"), 0, 1, 2, "hi"], [sym("ret")]])
    r_tgt = xa_be_a64_cmp0_tst_case([
        [sym("bcond"), "gt", ".Lc1"],
        [sym("movz"), 0, 1, 0],
        [sym("ret")],
        [sym("lbl"), ".Lc1"],
        [sym("cset"), 0, "hi"],
        [sym("ret")]
    ])
    r_gt = xa_be_a64_cmp0_tst_case(cons([sym("bcond"), "gt", ".Lc0"], exit_tail))
    r_cs_ne = xa_be_a64_cmp0_tst_case([[sym("cset"), 0, "ne"], [sym("ret")]])
    bad = (sym("hi") if al_truthy(xa_be_a64_ir_has_op_p(r_hi, sym("tst-bm"))) else (sym("ls") if al_truthy(xa_be_a64_ir_has_op_p(r_ls, sym("tst-bm"))) else (sym("hs") if al_truthy(xa_be_a64_ir_has_op_p(r_hs, sym("tst-bm"))) else (sym("lo") if al_truthy(xa_be_a64_ir_has_op_p(r_lo, sym("tst-bm"))) else (sym("cset-hs") if al_truthy(xa_be_a64_ir_has_op_p(r_cset, sym("tst-bm"))) else (sym("csel-hi") if al_truthy(xa_be_a64_ir_has_op_p(r_csel, sym("tst-bm"))) else (sym("target-hi") if al_truthy(xa_be_a64_ir_has_op_p(r_tgt, sym("tst-bm"))) else (sym("gt-fold") if (not al_truthy(xa_be_a64_ir_has_exact_op_p(r_gt, [sym("tst-bm"), 10, 0, 0]))) else (sym("cset-ne-fold") if (not al_equal(r_cs_ne, [[sym("lbl"), "cmp0_fn"], [sym("and-bm"), 0, 10, 0, 0], [sym("ret")]])) else None)))))))))
    if (bad is None):
        return True
    else:
        raise RuntimeError(("a64 cmp0->tst carry selftest failed: " + format_sexp([bad, r_hi, r_ls, r_hs, r_lo, r_cset, r_csel, r_tgt, r_gt, r_cs_ne])))

# Add one write to each of `k` consecutive 8-byte frame slots starting at offset `off` in the write-count map `m`.
def xa_be_a64_r11_nil_bump(m, off, k):
    if (k <= 0):
        return m
    else:
        c = m.get(off)
        return xa_be_a64_r11_nil_bump(map_put(m, off, (1 if (c is None) else al_wrap((c + 1)))), al_wrap((off + 8)), al_wrap((k - 1)))

# Record the slots one entry nil-init store writes for nil GPR `nreg` and address scratch `areg` (`16`/`17`);
# returns `(cons m abase)`, or nil for a form, register or out-of-range immediate the prologue must never emit.
# local
def xa_be_a64_r11_nil_mark_reg(ins, m, abase, nreg, areg):
    op = head(ins)
    if (al_eq(op, sym("stur-x")) and
        al_equal(nth(1, ins), nreg) and
        al_equal(nth(2, ins), 29) and
        (nth(3, ins) >= -256) and
        (nth(3, ins) <= 255)):
        return cons(xa_be_a64_r11_nil_bump(m, nth(3, ins), 1), abase)
    elif (al_eq(op, sym("stp-off")) and
        al_equal(nth(1, ins), nreg) and
        al_equal(nth(2, ins), nreg) and
        al_equal(nth(3, ins), 29) and
        (nth(4, ins) >= -64) and
        (nth(4, ins) <= 63)):
        return cons(xa_be_a64_r11_nil_bump(m, al_wrap((nth(4, ins) * 8)), 2), abase)
    elif (al_eq(op, sym("stp-q-off")) and
        al_equal(nth(1, ins), 31) and
        al_equal(nth(2, ins), 31) and
        al_equal(nth(3, ins), 29) and
        (nth(4, ins) >= -64) and
        (nth(4, ins) <= 63)):
        return cons(xa_be_a64_r11_nil_bump(m, al_wrap((nth(4, ins) * 16)), 4), abase)
    elif (al_eq(op, sym("sub-i")) and al_equal(nth(1, ins), areg) and al_equal(nth(2, ins), 29)):
        return cons(m, al_wrap((0 - nth(3, ins))))
    elif (al_eq(op, sym("str-x")) and
        al_equal(nth(1, ins), nreg) and
        al_equal(nth(2, ins), areg) and
        (not (abase is None))):
        return cons(xa_be_a64_r11_nil_bump(m, al_wrap((abase + nth(3, ins))), 1), abase)
    else:
        return None

# Record the slots one entry nil-init store writes, tracking the `x17 = x29 - k` base of large offsets; returns
# `(cons m x17)`, or nil for a form, register or out-of-range immediate the prologue must never emit.
def xa_be_a64_r11_nil_mark(ins, m, x17):
    return xa_be_a64_r11_nil_mark_reg(ins, m, x17, 16, 17)

# Walk emitted nil-init instructions for nil GPR `nreg` and address scratch `areg`, requiring broadcast before `stp-q`.
# local
def xa_be_a64_r11_nil_walk_reg(xs, m, abase, dup, nreg, areg):
    if (xs is None):
        return m
    elif al_equal(head(xs), [sym("v-dup-gpr"), sym("d2"), 31, nreg]):
        return xa_be_a64_r11_nil_walk_reg(tail(xs), m, abase, True, nreg, areg)
    elif (al_eq(head(head(xs)), sym("stp-q-off")) and (not al_truthy(dup))):
        return None
    else:
        r = xa_be_a64_r11_nil_mark_reg(head(xs), m, abase, nreg, areg)
        if (r is None):
            return None
        else:
            return xa_be_a64_r11_nil_walk_reg(tail(xs), head(r), tail(r), dup, nreg, areg)

# Walk emitted nil-init instructions in order, requiring the nil broadcast before any vector pair store.
# Returns the slot write-count map, or nil when any instruction is rejected.
def xa_be_a64_r11_nil_walk(xs, m, x17, dup):
    return xa_be_a64_r11_nil_walk_reg(xs, m, x17, dup, 16, 17)

# True when counted slots `idx..lim-1` each have exactly one write in `m`.
def xa_be_a64_r11_nil_once_p(m, idx, lim):
    if (idx >= lim):
        return True
    elif al_equal(m.get(xa_be_a64_gc_slot_off(idx)), 1):
        return xa_be_a64_r11_nil_once_p(m, al_wrap((idx + 1)), lim)
    else:
        return None

# True when nil initialization of slots `idx..lim-1` (both `x16` and `x17` nil-register paths) writes each slot once
# and nothing else: no `N % 4` tail is missed and no store lands past the counted frame.
def xa_be_a64_r11_nil_exact_p(idx, lim):
    m16 = xa_be_a64_r11_nil_walk_reg(reverse(nth(0, xa_be_a64_init_nil_slots(idx, lim, [None, None, None]))), {}, None, None, 16, 17)
    m17 = xa_be_a64_r11_nil_walk_reg(reverse(nth(0, xa_be_a64_init_nil_slots_reg(17, idx, lim, [None, None, None]))), {}, None, None, 17, 16)
    return (
        (
            (
                (
                    (
                        xa_be_a64_r11_nil_once_p(m17, idx, lim)
                        if al_num_eq(al_len(m17), al_wrap((lim - idx)))
                        else None
                    )
                    if (not (m17 is None))
                    else None
                )
                if al_truthy(xa_be_a64_r11_nil_once_p(m16, idx, lim))
                else None
            )
            if al_num_eq(al_len(m16), al_wrap((lim - idx)))
            else None
        )
        if (not (m16 is None))
        else None
    )

# Check every root-slot start `idx..9` against every frame size from `lim` through 140 (past the 127-slot imm7 edge).
def xa_be_a64_r11_nil_sweep(idx, lim):
    if (idx > 9):
        return True
    elif (lim > 140):
        return xa_be_a64_r11_nil_sweep(al_wrap((idx + 1)), al_wrap((idx + 1)))
    elif al_truthy(xa_be_a64_r11_nil_exact_p(idx, lim)):
        return xa_be_a64_r11_nil_sweep(idx, al_wrap((lim + 1)))
    else:
        return None

# Build `n` placeholder instructions so latch-search bounds can be exercised.
def xa_be_a64_r11_nops(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_be_a64_r11_nops(al_wrap((n - 1)), cons([sym("nop")], acc))

# Exercise branch-to-select acceptance for every arm form and each rejection guard (al/nv, cbz, non-unit or SP
# adds, shifted or wide constants, SP destinations and arms longer than one instruction).
def xa_be_a64_r11_select_edge_p():
    j = [[sym("lbl"), 12]]
    return (
        al_equal(xa_be_a64_peep_branch_select([sym("bcond"), "lt", 12], cons([sym("mov-rr"), 3, 4], j), 12), [sym("csel"), 3, 3, 4, "lt"]) and
        (
            al_equal(xa_be_a64_peep_branch_select([sym("bcond"), "hi", 12], cons([sym("neg-r"), 3, 4], j), 12), [sym("csneg"), 3, 3, 4, "hi"]) and
            (
                al_equal(xa_be_a64_peep_branch_select([sym("bcond"), "vs", 12], cons([sym("mvn-r"), 3, 3], j), 12), [sym("csinv"), 3, 3, 3, "vs"]) and
                (
                    al_equal(xa_be_a64_peep_branch_select([sym("bcond"), "mi", 12], cons([sym("movz"), 5, 0, 0], j), 12), [sym("csel"), 5, 5, 31, "mi"]) and
                    (
                        al_equal(xa_be_a64_peep_branch_select([sym("bcond"), "pl", 12], cons([sym("movz"), 5, 1, 0], j), 12), [sym("csinc"), 5, 5, 31, "pl"]) and
                        (
                            al_equal(xa_be_a64_peep_branch_select(
                                [sym("bcond"), "ne", 12],
                                [[sym("mov-rr"), 3, 4], [sym("lbl"), 13], [sym("lbl"), 12]],
                                12
                            ), [sym("csel"), 3, 3, 4, "ne"]) and
                            (
                                al_bool((xa_be_a64_peep_branch_select([sym("bcond"), "al", 12], cons([sym("mov-rr"), 3, 4], j), 12) is None)) and
                                (
                                    al_bool((xa_be_a64_peep_branch_select([sym("bcond"), "nv", 12], cons([sym("mov-rr"), 3, 4], j), 12) is None)) and
                                    (
                                        al_bool((xa_be_a64_peep_branch_select([sym("cbz"), 3, 12], cons([sym("mov-rr"), 3, 4], j), 12) is None)) and
                                        (
                                            al_bool((xa_be_a64_peep_branch_select([sym("bcond"), "eq", 12], cons([sym("add-i"), 3, 4, 2], j), 12) is None)) and
                                            (
                                                al_bool((xa_be_a64_peep_branch_select([sym("bcond"), "eq", 12], cons([sym("add-i"), 3, 31, 1], j), 12) is None)) and
                                                (
                                                    al_bool((xa_be_a64_peep_branch_select([sym("bcond"), "eq", 12], cons([sym("mov-rr"), 31, 4], j), 12) is None)) and
                                                    (
                                                        al_bool((xa_be_a64_peep_branch_select([sym("bcond"), "eq", 12], cons([sym("movz"), 3, 1, 1], j), 12) is None)) and
                                                        (
                                                            al_bool((xa_be_a64_peep_branch_select([sym("bcond"), "eq", 12], cons([sym("movz"), 3, 2, 0], j), 12) is None)) and
                                                            (
                                                                al_bool((xa_be_a64_peep_branch_select([sym("bcond"), "eq", 12], cons([sym("movn"), 3, 1, 0], j), 12) is None)) and
                                                                (
                                                                    al_bool((xa_be_a64_peep_branch_select([sym("bcond"), "eq", 12], cons([sym("sub-i"), 3, 4, 1], j), 12) is None)) and
                                                                    al_bool((xa_be_a64_peep_branch_select(
                                                                        [sym("bcond"), "eq", 12],
                                                                        [[sym("mov-rr"), 3, 4], [sym("add-i"), 3, 3, 1], [sym("lbl"), 12]],
                                                                        12
                                                                    ) is None))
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

# Exercise loop rotation for cbz tests and terminator predecessors, and its al, compare-fuel, foreign-label,
# latch-adjacency and latch-distance guards.
def xa_be_a64_r11_rotate_edge_p():
    cbz_ir = [
        [sym("lbl"), "f"],
        [sym("movz"), 0, 3, 0],
        [sym("lbl"), 10],
        [sym("cbz"), 0, 12],
        [sym("lbl"), 11],
        [sym("sub-i"), 0, 0, 1],
        [sym("b"), 10],
        [sym("lbl"), 12],
        [sym("ret")]
    ]
    cbz_out = [
        [sym("lbl"), "f"],
        [sym("movz"), 0, 3, 0],
        [sym("b"), 10],
        [sym("lbl"), 11],
        [sym("sub-i"), 0, 0, 1],
        [sym("lbl"), 10],
        [sym("cbnz"), 0, 11],
        [sym("lbl"), 12],
        [sym("ret")]
    ]
    ret_ir = [
        [sym("lbl"), "f"],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("cmp-i"), 0, 3],
        [sym("bcond"), "ge", 12],
        [sym("lbl"), 11],
        [sym("add-i"), 0, 0, 1],
        [sym("b"), 10],
        [sym("lbl"), 12],
        [sym("ret")]
    ]
    ret_out = [
        [sym("lbl"), "f"],
        [sym("ret")],
        [sym("lbl"), 11],
        [sym("add-i"), 0, 0, 1],
        [sym("lbl"), 10],
        [sym("cmp-i"), 0, 3],
        [sym("bcond"), "lt", 11],
        [sym("lbl"), 12],
        [sym("ret")]
    ]
    al_ir = [
        [sym("lbl"), "f"],
        [sym("lbl"), 10],
        [sym("cmp-i"), 0, 3],
        [sym("bcond"), "al", 12],
        [sym("lbl"), 11],
        [sym("add-i"), 0, 0, 1],
        [sym("b"), 10],
        [sym("lbl"), 12],
        [sym("ret")]
    ]
    fuel_ir = [
        [sym("lbl"), "f"],
        [sym("lbl"), 10],
        [sym("cmp-i"), 0, 3],
        [sym("cmp-i"), 1, 3],
        [sym("tst-r"), 0, 1],
        [sym("bcond"), "ge", 12],
        [sym("lbl"), 11],
        [sym("b"), 10],
        [sym("lbl"), 12],
        [sym("ret")]
    ]
    ext_ir = [
        [sym("lbl"), "f"],
        [sym("lbl"), 10],
        [sym("cmp-i"), 0, 3],
        [sym("bcond"), "ge", 12],
        [sym("lbl"), 11],
        [sym("lbl"), "g"],
        [sym("b"), 10],
        [sym("lbl"), 12],
        [sym("ret")]
    ]
    gap_ir = [
        [sym("lbl"), "f"],
        [sym("lbl"), 10],
        [sym("cmp-i"), 0, 3],
        [sym("bcond"), "ge", 12],
        [sym("lbl"), 11],
        [sym("b"), 10],
        [sym("nop")],
        [sym("lbl"), 12],
        [sym("ret")]
    ]
    far_ir = cons(
        [sym("lbl"), "f"],
        cons(
            [sym("lbl"), 10],
            cons(
                [sym("cbz"), 0, 12],
                cons([sym("lbl"), 11], xa_be_a64_r11_nops(96, [[sym("b"), 10], [sym("lbl"), 12], [sym("ret")]]))
            )
        )
    )
    return (
        al_equal(xa_be_a64_peep_rotate_loops(cbz_ir, None), cbz_out) and
        (
            al_equal(xa_be_a64_peep_rotate_loops(ret_ir, None), ret_out) and
            (
                al_equal(xa_be_a64_peep_rotate_loops(al_ir, None), al_ir) and
                (
                    al_equal(xa_be_a64_peep_rotate_loops(fuel_ir, None), fuel_ir) and
                    (
                        al_equal(xa_be_a64_peep_rotate_loops(ext_ir, None), ext_ir) and
                        (
                            al_equal(xa_be_a64_peep_rotate_loops(gap_ir, None), gap_ir) and
                            al_equal(xa_be_a64_peep_rotate_loops(far_ir, None), far_ir)
                        )
                    )
                )
            )
        )
    )

# Exercise address folding across an independent load against aliasing middles (writes to an address component,
# index reads of the temporary, stores), a stored address, nonzero displacements and a shift/width mismatch.
def xa_be_a64_r11_addr_edge_p():
    adr = [sym("add-r"), 13, 8, 12]
    mem = [sym("ldur-x"), 15, 13, 0]
    return (
        al_equal(xa_be_a64_peep_bwd_fold_addr_middle(adr, [sym("ldur-x"), 14, 9, 8], mem, 0), [sym("ldr-rx"), 15, 8, 12, 0]) and
        (
            al_bool((xa_be_a64_peep_bwd_fold_addr_middle(adr, [sym("ldur-x"), 12, 9, 8], mem, 0) is None)) and
            (
                al_bool((xa_be_a64_peep_bwd_fold_addr_middle(adr, [sym("ldur-x"), 13, 9, 8], mem, 0) is None)) and
                (
                    al_bool((xa_be_a64_peep_bwd_fold_addr_middle(adr, [sym("ldr-rx"), 14, 9, 13, 1], mem, 0) is None)) and
                    (
                        al_bool((xa_be_a64_peep_bwd_fold_addr_middle(adr, [sym("str-x"), 14, 9, 8], mem, 0) is None)) and
                        (
                            al_bool((xa_be_a64_peep_bwd_fold_addr_middle(adr, [sym("ldur-x"), 14, 9, 8], [sym("stur-x"), 13, 13, 0], 0) is None)) and
                            (
                                al_bool((xa_be_a64_peep_bwd_fold_addr_middle(adr, [sym("ldur-x"), 14, 9, 8], [sym("ldur-x"), 15, 13, 8], 0) is None)) and
                                al_bool((xa_be_a64_peep_bwd_fold_addr_middle(
                                    [sym("add-r-lsl"), 13, 8, 12, 2],
                                    [sym("ldur-x"), 14, 9, 8],
                                    mem,
                                    0
                                ) is None))
                            )
                        )
                    )
                )
            )
        )
    )

# Exercise adjacent frame reload removal against register, width, pair-slot, header-word and alloca-floor mismatches.
def xa_be_a64_r11_reload_edge_p():
    keep = [
        [sym("stur-x"), 0, 29, -24],
        [sym("ldur-x"), 1, 29, -24],
        [sym("stur-w"), 2, 29, -32],
        [sym("ldur-x"), 2, 29, -32],
        [sym("stp-off"), 3, 4, 29, -6],
        [sym("ldur-x"), 3, 29, -40],
        [sym("stur-x"), 5, 29, -8],
        [sym("ldur-x"), 5, 29, -8],
        [sym("stur-x"), 6, 29, -72],
        [sym("ldur-x"), 6, 29, -72],
        [sym("ret")]
    ]
    drop = [
        [sym("stp-off"), 3, 3, 29, -6],
        [sym("ldur-x"), 3, 29, -40],
        [sym("ldur-x"), 3, 29, -48],
        [sym("ret")]
    ]
    return (
        al_equal(xa_be_a64_peep_final_reloads(keep, -64, None), keep) and
        al_equal(xa_be_a64_peep_final_reloads(drop, -64, None), [[sym("stp-off"), 3, 3, 29, -6], [sym("ret")]])
    )

# Exhaustive and edge-case checks for the R5 late peepholes; returns the name of the first failing family, or nil.
def xa_be_a64_r11_peep_edge_selftest():
    if (not al_truthy(xa_be_a64_r11_nil_sweep(0, 0))):
        return "nil-init sweep"
    elif (not (al_truthy(xa_be_a64_r11_nil_exact_p(0, 257)) and
        al_truthy(xa_be_a64_r11_nil_exact_p(3, 300)) and
        al_truthy(xa_be_a64_r11_nil_exact_p(119, 127)) and
        al_truthy(xa_be_a64_r11_nil_exact_p(122, 140)) and
        al_truthy(xa_be_a64_r11_nil_exact_p(126, 131)) and
        al_truthy(xa_be_a64_r11_nil_exact_p(127, 135)))):
        return "nil-init edges"
    elif (not al_truthy(xa_be_a64_r11_select_edge_p())):
        return "branch-select"
    elif (not al_truthy(xa_be_a64_r11_rotate_edge_p())):
        return "loop rotation"
    elif (not al_truthy(xa_be_a64_r11_addr_edge_p())):
        return "address folding"
    elif (not al_truthy(xa_be_a64_r11_reload_edge_p())):
        return "frame reloads"
    else:
        return None

# Round 6 AArch64 selftest covering branch-sensitive const/tag propagation, signed range-check fusion,
# 3-insn mul+pure+add -> madd, movz sinking, CFG [x28+224] MV-clear DSE, sibling TCO, and cold-call shrink-wrapping.
def xa_be_a64_r6_codegen_selftest():
    _branch_sensitive_const_tag_vals = xa_be_a64_r6_codegen_selftest_branch_sensitive_const_tag()
    kt_out = head(_branch_sensitive_const_tag_vals)
    tag_out = nth(1, _branch_sensitive_const_tag_vals)
    rng_out = nth(2, _branch_sensitive_const_tag_vals)
    rng2_out = nth(3, _branch_sensitive_const_tag_vals)
    rng_bad_out = nth(4, _branch_sensitive_const_tag_vals)
    madd_out = nth(5, _branch_sensitive_const_tag_vals)
    sink_out = nth(6, _branch_sensitive_const_tag_vals)
    mv_fwd_out = nth(7, _branch_sensitive_const_tag_vals)
    mv_bwd_out = nth(8, _branch_sensitive_const_tag_vals)
    mv_keep_out = nth(9, _branch_sensitive_const_tag_vals)
    fr_tco = nth(10, _branch_sensitive_const_tag_vals)
    tco_out = nth(11, _branch_sensitive_const_tag_vals)
    tco_esc_out = xa_be_a64_r6_codegen_selftest_tco_esc_out(fr_tco)
    _cold_call_shrink_wrap_vals = xa_be_a64_r6_codegen_selftest_cold_call_shrink_wrap(kt_out, tag_out, rng_out, rng2_out, rng_bad_out, madd_out, sink_out, mv_fwd_out, mv_bwd_out, mv_keep_out, fr_tco, tco_out, tco_esc_out)
    ok_kt = head(_cold_call_shrink_wrap_vals)
    ok_tag = nth(1, _cold_call_shrink_wrap_vals)
    ok_rng = nth(2, _cold_call_shrink_wrap_vals)
    ok_rng2 = nth(3, _cold_call_shrink_wrap_vals)
    ok_rng_bad = nth(4, _cold_call_shrink_wrap_vals)
    ok_madd = nth(5, _cold_call_shrink_wrap_vals)
    ok_sink = nth(6, _cold_call_shrink_wrap_vals)
    ok_mv = nth(7, _cold_call_shrink_wrap_vals)
    ok_tco = nth(8, _cold_call_shrink_wrap_vals)
    ok_cc = nth(9, _cold_call_shrink_wrap_vals)
    ok_adv = nth(10, _cold_call_shrink_wrap_vals)
    if (al_truthy(ok_kt) and
        al_truthy(ok_tag) and
        al_truthy(ok_rng) and
        al_truthy(ok_rng2) and
        al_truthy(ok_rng_bad) and
        al_truthy(ok_madd) and
        al_truthy(ok_sink) and
        al_truthy(ok_mv) and
        al_truthy(ok_tco) and
        al_truthy(ok_cc) and
        al_truthy(ok_adv)):
        return True
    else:
        raise RuntimeError(("a64 R6 codegen selftest failed: " + format_sexp(
    [
        sym("kt"),
        ok_kt,
        sym("tag"),
        ok_tag,
        sym("rng"),
        ok_rng,
        sym("rng2"),
        ok_rng2,
        sym("rbad"),
        ok_rng_bad,
        sym("madd"),
        ok_madd,
        sym("sink"),
        ok_sink,
        sym("mv"),
        ok_mv,
        sym("tco"),
        ok_tco,
        sym("cc"),
        ok_cc,
        sym("adv"),
        ok_adv
    ]
)))

# Check segment of `xa-be-a64-r6-codegen-selftest`: Branch-sensitive const/tag folding + negative back-edge check
# Evaluates bindings `kt-ir` through `tco-out` in order and returns the list (kt-out tag-out rng-out rng2-out rng-bad-out madd-out sink-out mv-fwd-out mv-bwd-out mv-keep-out fr-tco tco-out) consumed by later checks.
# local
def xa_be_a64_r6_codegen_selftest_branch_sensitive_const_tag():
    kt_ir = [
        [sym("lbl"), "r6_kt"],
        [sym("cbz"), 0, 10],
        [sym("cmp-i"), 0, 0],
        [sym("bcond"), "eq", 20],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("movz"), 0, 0, 0],
        [sym("cbz"), 0, 20],
        [sym("movz"), 0, 9, 0],
        [sym("lbl"), 20],
        [sym("ret")]
    ]
    kt_out = xa_be_a64_peephole(kt_ir)
    tag_ir = [
        [sym("lbl"), "r6_tag"],
        [sym("and-bm"), 1, 19, 0, 2],
        [sym("cmp-i"), 1, 1],
        [sym("bcond"), "ne", 10],
        [sym("bl"), "rt_b_cons"],
        [sym("cmp-i"), 19, 7],
        [sym("bcond"), "eq", 10],
        [sym("movz"), 0, 1, 0],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("movz"), 0, 7, 0],
        [sym("ret")]
    ]
    tag_out = xa_be_a64_peephole(tag_ir)
    rng_ir = [
        [sym("lbl"), "r6_rng"],
        [sym("cmp-i"), 0, 384],
        [sym("bcond"), "lt", 20],
        [sym("cmp-i"), 0, 456],
        [sym("bcond"), "le", 30],
        [sym("lbl"), 20],
        [sym("movz"), 0, 7, 0],
        [sym("ret")],
        [sym("lbl"), 30],
        [sym("movz"), 0, 8, 0],
        [sym("ret")]
    ]
    rng_out = xa_be_a64_peephole(rng_ir)
    rng2_ir = [
        [sym("lbl"), "r6_rng2"],
        [sym("cmp-i"), 2, 776],
        [sym("bcond"), "ge", 10],
        [sym("b"), 20],
        [sym("lbl"), 10],
        [sym("cmp-i"), 2, 976],
        [sym("bcond"), "le", 30],
        [sym("lbl"), 20],
        [sym("movz"), 0, 7, 0],
        [sym("ret")],
        [sym("lbl"), 30],
        [sym("movz"), 0, 8, 0],
        [sym("ret")]
    ]
    rng2_out = xa_be_a64_peephole(rng2_ir)
    rng_bad_ir = [
        [sym("lbl"), "r6_rng_bad"],
        [sym("movz"), 16, 99, 0],
        [sym("cmp-i"), 0, 384],
        [sym("bcond"), "lt", 20],
        [sym("cmp-i"), 0, 456],
        [sym("bcond"), "le", 30],
        [sym("lbl"), 20],
        [sym("mov-rr"), 0, 16],
        [sym("ret")],
        [sym("lbl"), 30],
        [sym("mov-rr"), 0, 16],
        [sym("ret")]
    ]
    rng_bad_out = xa_be_a64_peephole(rng_bad_ir)
    madd_ir = [
        [sym("lbl"), "r6_madd"],
        [sym("mul"), 9, 2, 3],
        [sym("sub-i"), 10, 10, 384],
        [sym("add-r"), 0, 9, 10],
        [sym("str-x"), 31, 28, 224],
        [sym("ret")]
    ]
    madd_out = xa_be_a64_peephole(madd_ir)
    sink_ir = [
        [sym("lbl"), "r6_sink"],
        [sym("movz"), 0, 16, 0],
        [sym("cbz"), 1, 10],
        [sym("mov-rr"), 0, 2],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("mov-rr"), 1, 0],
        [sym("mov-rr"), 0, 2],
        [sym("bl"), "rt_b_vec_ref"],
        [sym("ret")]
    ]
    sink_out = xa_be_a64_peephole(sink_ir)
    mv_fwd_ir = [
        [sym("lbl"), "r6_mvf"],
        [sym("cbz"), 0, 10],
        [sym("str-x"), 31, 28, 224],
        [sym("b"), 20],
        [sym("lbl"), 10],
        [sym("bl"), "rt_b_cons"],
        [sym("lbl"), 20],
        [sym("str-x"), 31, 28, 224],
        [sym("ret")]
    ]
    mv_fwd_out = xa_be_a64_peep_mvclr_opt(mv_fwd_ir, None)
    mv_bwd_ir = [
        [sym("lbl"), "r6_mvb"],
        [sym("bl"), "xfn_foo"],
        [sym("str-x"), 31, 28, 224],
        [sym("bl"), "xfn_bar"],
        [sym("str-x"), 31, 28, 224],
        [sym("ret")]
    ]
    mv_bwd_out = xa_be_a64_peep_mvclr_opt(mv_bwd_ir, None)
    mv_keep_ir = [
        [sym("lbl"), "r6_mvk"],
        [sym("str-x"), 31, 28, 224],
        [sym("bl"), "xfn_mv"],
        [sym("ldr-x"), 16, 28, 224],
        [sym("ret")]
    ]
    mv_keep_out = xa_be_a64_peep_mvclr_opt(mv_keep_ir, None)
    fr_tco = [
        sym("fr"),
        True,
        None,
        1,
        0,
        1,
        0,
        None,
        [cons("x19", -16)],
        None,
        None,
        None,
        0,
        0,
        0,
        0,
        16,
        None,
        None,
        None,
        None,
        0,
        0,
        None,
        0,
        None
    ]
    tco_ir = [
        [sym("lbl"), "r6_tco"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("bl"), "rt_b_cons"],
        [sym("str-x"), 31, 28, 224],
        [sym("ldur-x"), 19, 29, -16],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")]
    ]
    tco_out = xa_be_a64_peep_sibling_tco(tco_ir, fr_tco, None, None)
    return [
        kt_out,
        tag_out,
        rng_out,
        rng2_out,
        rng_bad_out,
        madd_out,
        sink_out,
        mv_fwd_out,
        mv_bwd_out,
        mv_keep_out,
        fr_tco,
        tco_out
    ]

# Runs `tco-esc-ir` (an escaping `x29`) and `tco-raise-ir` (a runtime callee that can raise, whose backtrace needs the
# caller's frame) through the sibling TCO for `xa-be-a64-r6-codegen-selftest`, returning both outputs appended.
# local
def xa_be_a64_r6_codegen_selftest_tco_esc_out(fr_tco):
    tco_esc_ir = [
        [sym("lbl"), "r6_tco_esc"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("add-i"), 0, 29, 16],
        [sym("bl"), "rt_b_cons"],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")]
    ]
    tco_raise_ir = [
        [sym("lbl"), "r6_tco_raise"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("bl"), "rt_b_vec_ref"],
        [sym("str-x"), 31, 28, 224],
        [sym("ldur-x"), 19, 29, -16],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")]
    ]
    tco_esc_out = xa_be_a64_peep_sibling_tco(tco_esc_ir, fr_tco, None, None)
    return xa_append_fast(tco_esc_out, xa_be_a64_peep_sibling_tco(tco_raise_ir, fr_tco, None, None))

# Check segment of `xa-be-a64-r6-codegen-selftest`: Cold-call shrink-wrap (positive frameless hot path + negative cold-setup cs-write guard)
# Evaluates bindings `cc-ok-ir` through `ok-adv` in order and returns the list (ok-kt ok-tag ok-rng ok-rng2 ok-rng-bad ok-madd ok-sink ok-mv ok-tco ok-cc ok-adv) consumed by later checks.
# local
def xa_be_a64_r6_codegen_selftest_cold_call_shrink_wrap(kt_out, tag_out, rng_out, rng2_out, rng_bad_out, madd_out, sink_out, mv_fwd_out, mv_bwd_out, mv_keep_out, fr_tco, tco_out, tco_esc_out):
    cc_ok_ir = [
        [sym("lbl"), "r6_cc_ok"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("sub-i"), 31, 31, 16],
        [sym("movz"), 16, 1, 0],
        [sym("stur-x"), 16, 29, -8],
        [sym("stur-x"), 19, 29, -16],
        [sym("mov-rr"), 19, 0],
        [sym("cbz"), 1, 10],
        [sym("mov-rr"), 0, 19],
        [sym("str-x"), 31, 28, 224],
        [sym("ldur-x"), 19, 29, -16],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("mov-rr"), 0, 19],
        [sym("bl"), "rt_b_char_code_at"],
        [sym("add-r"), 0, 0, 19],
        [sym("str-x"), 31, 28, 224],
        [sym("ldur-x"), 19, 29, -16],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")]
    ]
    cc_ok_out = xa_be_a64_cold_call_sw(cc_ok_ir, fr_tco, None, None, None, xa_cmod_new())
    cc_bad_ir = [
        [sym("lbl"), "r6_cc_bad"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("sub-i"), 31, 31, 16],
        [sym("movz"), 16, 1, 0],
        [sym("stur-x"), 16, 29, -8],
        [sym("stur-x"), 19, 29, -16],
        [sym("mov-rr"), 19, 0],
        [sym("cbz"), 1, 10],
        [sym("mov-rr"), 0, 19],
        [sym("ldur-x"), 19, 29, -16],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("add-i"), 19, 19, 8],
        [sym("mov-rr"), 0, 19],
        [sym("bl"), "rt_b_char_code_at"],
        [sym("mov-rr"), 0, 19],
        [sym("ldur-x"), 19, 29, -16],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")]
    ]
    cc_bad_out = xa_be_a64_cold_call_sw(cc_bad_ir, fr_tco, None, None, None, xa_cmod_new())
    x16_edge_ir = [
        [sym("lbl"), "r6_x16e"],
        [sym("movz"), 16, 7, 0],
        [sym("cbz"), 0, 10],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("movz"), 16, 7, 0],
        [sym("mov-rr"), 0, 16],
        [sym("ret")]
    ]
    x16_edge_out = xa_be_a64_peephole(x16_edge_ir)
    cc_x16_ir = [
        [sym("lbl"), "r6_cc_x16"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("sub-i"), 31, 31, 16],
        [sym("movz"), 16, 7, 0],
        [sym("stur-x"), 16, 29, -8],
        [sym("mul"), 0, 0, 16],
        [sym("cbz"), 1, 10],
        [sym("str-x"), 31, 28, 224],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("bl"), "rt_b_char_code_at"],
        [sym("str-x"), 31, 28, 224],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")]
    ]
    cc_x16_out = xa_be_a64_cold_call_sw(cc_x16_ir, fr_tco, None, None, None, xa_cmod_new())
    inv_flag_m = map_put({}, 20, [sym("ret"), None, None, True, None])
    inv_flag_bad = xa_be_a64_sw_parse_inv_split(
        10,
        [[sym("bcond"), "le", 20], [sym("cmp-i"), 0, 5], [sym("bcond"), "eq", 20]],
        0,
        None,
        None,
        0,
        inv_flag_m
    )
    mv_ft_ir = [
        [sym("lbl"), "r6_mvft"],
        [sym("cbz"), 0, 10],
        [sym("bl"), "xfn_maybe_mv"],
        [sym("lbl"), 10],
        [sym("str-x"), 31, 28, 224],
        [sym("ret")]
    ]
    mv_ft_out = xa_be_a64_peep_mvclr_opt(mv_ft_ir, None)
    ren0 = map_put(map_put({}, 0, 10), 3, 11)
    st_ret = xa_be_a64_sw_build_direct_stub([sym("ret"), None, None, True, None], {}, ren0, 0, None)
    st_tail = xa_be_a64_sw_build_direct_stub([sym("tail"), None, "xfn_g", None, None], {}, ren0, 0, None)
    ok_kt = (
        (
            xa_be_a64_ir_has_exact_op_p(kt_out, [sym("b"), 20])
            if (not al_truthy(xa_be_a64_ir_has_exact_op_p(kt_out, [sym("movz"), 0, 0, 0])))
            else None
        )
        if (not al_truthy(xa_be_a64_ir_has_exact_op_p(kt_out, [sym("cmp-i"), 0, 0])))
        else None
    )
    ok_tag = al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(tag_out, [sym("cmp-i"), 19, 7]))))
    ok_rng = (
        xa_be_a64_ir_has_exact_op_p(rng_out, [sym("cmp-i"), 16, 72])
        if al_truthy(xa_be_a64_ir_has_exact_op_p(rng_out, [sym("sub-i"), 16, 0, 384]))
        else None
    )
    ok_rng2 = (
        xa_be_a64_ir_has_exact_op_p(rng2_out, [sym("cmp-i"), 16, 200])
        if al_truthy(xa_be_a64_ir_has_exact_op_p(rng2_out, [sym("sub-i"), 16, 2, 776]))
        else None
    )
    ok_rng_bad = al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(rng_bad_out, [sym("sub-i"), 16, 0, 384]))))
    ok_madd = xa_be_a64_ir_has_exact_op_p(madd_out, [sym("madd"), 0, 2, 3, 10])
    ok_sink = (
        al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(sink_out, [sym("movz"), 0, 16, 0]))))
        if al_truthy(xa_be_a64_ir_has_exact_op_p(sink_out, [sym("movz"), 1, 16, 0]))
        else None
    )
    ok_mv = (
        al_bool(al_num_eq(xa_be_a64_ir_count_op_loop(mv_fwd_out, sym("str-x"), 0), 1)) and
        (
            al_bool(al_num_eq(xa_be_a64_ir_count_op_loop(mv_bwd_out, sym("str-x"), 0), 1)) and
            al_bool(al_num_eq(xa_be_a64_ir_count_op_loop(mv_keep_out, sym("str-x"), 0), 1))
        )
    )
    ok_tco = (
        (
            (
                (
                    al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(tco_esc_out, [sym("b"), "rt_b_vec_ref"]))))
                    if al_truthy(xa_be_a64_ir_has_exact_op_p(tco_esc_out, [sym("bl"), "rt_b_vec_ref"]))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_exact_op_p(tco_esc_out, [sym("bl"), "rt_b_cons"]))
                else None
            )
            if (not al_truthy(xa_be_a64_ir_has_op_p(tco_out, sym("bl"))))
            else None
        )
        if al_truthy(xa_be_a64_ir_has_exact_op_p(tco_out, [sym("b"), "rt_b_cons"]))
        else None
    )
    ok_cc = (
        (
            al_equal(cc_bad_out, cc_bad_ir)
            if al_truthy(xa_be_a64_ir_has_op_p(cc_ok_out, sym("stp-pre")))
            else None
        )
        if (not al_equal(nth(1, cc_ok_out), [sym("stp-pre"), 29, 30, 31, -2]))
        else None
    )
    ok_adv = (
        (
            (
                (
                    (
                        (
                            (
                                xa_be_a64_ir_has_exact_op_p(st_tail, [sym("mov-rr"), 3, 11])
                                if al_truthy(xa_be_a64_ir_has_exact_op_p(st_tail, [sym("mov-rr"), 0, 10]))
                                else None
                            )
                            if (not al_truthy(xa_be_a64_ir_has_exact_op_p(st_ret, [sym("mov-rr"), 3, 11])))
                            else None
                        )
                        if al_truthy(xa_be_a64_ir_has_exact_op_p(st_ret, [sym("mov-rr"), 0, 10]))
                        else None
                    )
                    if al_num_eq(xa_be_a64_ir_count_op_loop(mv_ft_out, sym("str-x"), 0), 1)
                    else None
                )
                if (inv_flag_bad is None)
                else None
            )
            if al_equal(cc_x16_out, cc_x16_ir)
            else None
        )
        if al_truthy(xa_be_a64_ir_has_exact_op_p(x16_edge_out, [sym("movz"), 0, 7, 0]))
        else None
    )
    return [ok_kt, ok_tag, ok_rng, ok_rng2, ok_rng_bad, ok_madd, ok_sink, ok_mv, ok_tco, ok_cc, ok_adv]

# Scan instructions after an AArch64 unwind landing pad to confirm `x19..x22` are reloaded from
# `[x29, -16..-40]` before the first `bl` call.
def xa_be_a64_pad_reloads_roots_scan(xs, mask):
    if (xs is None):
        return al_bool(al_num_eq(mask, 15))
    elif al_eq(head(head(xs)), sym("bl")):
        return al_bool(al_num_eq(mask, 15))
    elif al_equal(head(xs), [sym("ldur-x"), 19, 29, -16]):
        return xa_be_a64_pad_reloads_roots_scan(tail(xs), (mask | 1))
    elif al_equal(head(xs), [sym("ldur-x"), 20, 29, -24]):
        return xa_be_a64_pad_reloads_roots_scan(tail(xs), (mask | 2))
    elif al_equal(head(xs), [sym("ldur-x"), 21, 29, -32]):
        return xa_be_a64_pad_reloads_roots_scan(tail(xs), (mask | 4))
    elif al_equal(head(xs), [sym("ldur-x"), 22, 29, -40]):
        return xa_be_a64_pad_reloads_roots_scan(tail(xs), (mask | 8))
    else:
        return xa_be_a64_pad_reloads_roots_scan(tail(xs), mask)

# Locate unwind landing pad `lbl` in trampoline IR and verify `x19..x22` reload before any `bl`.
def xa_be_a64_pad_reloads_roots_p(ir, lbl):
    if (ir is None):
        return None
    elif al_equal(head(ir), [sym("lbl"), lbl]):
        return xa_be_a64_pad_reloads_roots_scan(tail(ir), 0)
    else:
        return xa_be_a64_pad_reloads_roots_p(tail(ir), lbl)

# Verify Round-12 AArch64 codegen wins (`ccmp-i` encoding/checker, monotonic `ccmp-i`/`csel` MV receive,
# non-faulting diamond-to-`csel` folding with RAW/`x16`/NZCV/refcount guards, and known-condition jump threading).
def xa_be_a64_r12_selftest():
    w_ccmp_eq = xa_be_a64_inst_word([sym("ccmp-i"), 17, 1, 4, "eq"], 0, {})
    w_ccmp_gt = xa_be_a64_inst_word([sym("ccmp-i"), 17, 2, 4, "gt"], 0, {})
    chk_ok = head(xa_be_a64_check_ir_full(
        [[sym("lbl"), "f"], [sym("ccmp-i"), 17, 1, 4, "eq"], [sym("ret")]],
        None,
        0,
        True,
        0
    ))
    chk_bad_imm = al_bool((head(xa_be_a64_check_ir_full(
        [[sym("lbl"), "f"], [sym("ccmp-i"), 17, 32, 4, "eq"], [sym("ret")]],
        None,
        0,
        True,
        0
    )) is None))
    chk_bad_nzcv = al_bool((head(xa_be_a64_check_ir_full(
        [[sym("lbl"), "f"], [sym("ccmp-i"), 17, 1, 16, "eq"], [sym("ret")]],
        None,
        0,
        True,
        0
    )) is None))
    fr_mv = [
        sym("a64-frame"),
        True,
        None,
        2,
        0,
        3,
        2,
        ["x19", "x20"],
        None,
        None,
        None,
        {},
        -48,
        -64,
        -80,
        -96,
        96,
        {},
        None,
        {},
        None,
        0,
        0,
        {},
        32,
        {}
    ]
    mv3_ir = reverse(
        nth(
            0,
            xa_be_a64_emit_mv_gpr_recv_core(
                ["x0", "x1", "x2"],
                [cons(sym("gpr"), 0), cons(sym("gpr"), 1), cons(sym("gpr"), 2)],
                [True, True, True],
                fr_mv,
                None,
                [None, None, xa_cmod_new()]
            )
        )
    )
    mv4s_ir = reverse(
        nth(
            0,
            xa_be_a64_emit_mv_gpr_recv_core(
                ["x0", "x1", "x2", "x3"],
                [cons(sym("gpr"), 0), cons(sym("gpr"), 1), cons(sym("gpr"), 2), cons(sym("gpr"), 3)],
                [True, None, True, True],
                fr_mv,
                None,
                [None, None, xa_cmod_new()]
            )
        )
    )
    mv3_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        al_bool(al_num_eq(xa_be_a64_ir_count_op_loop(mv4s_ir, sym("csel"), 0), 2)) and
                                        al_bool((not al_truthy(xa_be_a64_ir_has_op_p(mv4s_ir, sym("bcond")))))
                                    )
                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(mv4s_ir, [sym("ccmp-i"), 17, 3, 4, "gt"]))
                                    else None
                                )
                                if al_truthy(xa_be_a64_ir_has_exact_op_p(mv4s_ir, [sym("ccmp-i"), 17, 2, 4, "eq"]))
                                else None
                            )
                            if al_truthy(xa_be_a64_ir_has_exact_op_p(mv4s_ir, [sym("ldp-off"), 17, 16, 28, 27]))
                            else None
                        )
                        if (not al_truthy(xa_be_a64_ir_has_op_p(mv3_ir, sym("bcond"))))
                        else None
                    )
                    if al_num_eq(xa_be_a64_ir_count_op_loop(mv3_ir, sym("csel"), 0), 2)
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_exact_op_p(mv3_ir, [sym("ccmp-i"), 17, 2, 4, "gt"]))
                else None
            )
            if al_truthy(xa_be_a64_ir_has_exact_op_p(mv3_ir, [sym("ccmp-i"), 17, 1, 4, "eq"]))
            else None
        )
        if al_truthy(xa_be_a64_ir_has_exact_op_p(mv3_ir, [sym("ldp-off"), 17, 16, 28, 27]))
        else None
    )
    dia_bool = xa_be_a64_peephole(
        [
            [sym("cmp-r"), 1, 2],
            [sym("bcond"), "eq", 10],
            [sym("movz"), 0, 7, 0],
            [sym("b"), 11],
            [sym("lbl"), 10],
            [sym("adr-ldr-x"), 0, "xsym_t"],
            [sym("lbl"), 11],
            [sym("ret")]
        ]
    )
    dia_alu = xa_be_a64_peephole(
        [
            [sym("cmp-i"), 1, 0],
            [sym("bcond"), "gt", 10],
            [sym("add-i"), 0, 0, 8],
            [sym("b"), 11],
            [sym("lbl"), 10],
            [sym("sub-i"), 0, 0, 8],
            [sym("lbl"), 11],
            [sym("ret")]
        ]
    )
    dia_cbz = xa_be_a64_peephole(
        [
            [sym("cbz"), 1, 10],
            [sym("mov-rr"), 0, 2],
            [sym("b"), 11],
            [sym("lbl"), 10],
            [sym("mov-rr"), 0, 3],
            [sym("lbl"), 11],
            [sym("ret")]
        ]
    )
    dia_heap_no = xa_be_a64_peephole(
        [
            [sym("cmp-i"), 1, 0],
            [sym("bcond"), "eq", 10],
            [sym("movz"), 0, 7, 0],
            [sym("b"), 11],
            [sym("lbl"), 10],
            [sym("ldur-x"), 0, 2, 7],
            [sym("lbl"), 11],
            [sym("ret")]
        ]
    )
    dia_nzcv_no = xa_be_a64_peephole(
        [
            [sym("cmp-i"), 4, 5],
            [sym("cbz"), 1, 10],
            [sym("mov-rr"), 0, 2],
            [sym("b"), 11],
            [sym("lbl"), 10],
            [sym("mov-rr"), 0, 3],
            [sym("lbl"), 11],
            [sym("csel"), 0, 0, 4, "eq"],
            [sym("ret")]
        ]
    )
    dia_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    xa_be_a64_ir_has_op_p(dia_nzcv_no, sym("cbz"))
                                    if al_truthy(xa_be_a64_ir_has_op_p(dia_heap_no, sym("cbz")))
                                    else None
                                )
                                if (not al_truthy(xa_be_a64_ir_has_op_p(dia_heap_no, sym("csel"))))
                                else None
                            )
                            if (not al_truthy(xa_be_a64_ir_has_op_p(dia_cbz, sym("cbz"))))
                            else None
                        )
                        if al_truthy(xa_be_a64_ir_has_exact_op_p(dia_cbz, [sym("csel"), 0, 3, 2, "eq"]))
                        else None
                    )
                    if (not al_truthy(xa_be_a64_ir_has_op_p(dia_alu, sym("bcond"))))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_op_p(dia_alu, sym("csel")))
                else None
            )
            if (not al_truthy(xa_be_a64_ir_has_op_p(dia_bool, sym("bcond"))))
            else None
        )
        if al_truthy(xa_be_a64_ir_has_op_p(dia_bool, sym("csel")))
        else None
    )
    thr_ir = xa_be_a64_peep_thread_jmps(
        [
            [sym("cbnz"), 0, 10],
            [sym("cbz"), 0, 10],
            [sym("ret")],
            [sym("lbl"), 10],
            [sym("cbz"), 0, 20],
            [sym("lbl"), 11],
            [sym("movz"), 0, 1, 0],
            [sym("ret")],
            [sym("lbl"), 20],
            [sym("movz"), 0, 2, 0],
            [sym("ret")]
        ]
    )
    thr_bp_ir = xa_be_a64_peep_thread_jmps_bp(
        [
            [sym("tbnz"), 23, 63, 10],
            [sym("tbnz"), 23, 63, 30],
            [sym("tbnz"), 23, 63, 40],
            [sym("ret")],
            [sym("lbl"), 10],
            [sym("tbnz"), 23, 63, 20],
            [sym("ret")],
            [sym("lbl"), 30],
            [sym("tbnz"), 23, 63, 20],
            [sym("ret")],
            [sym("lbl"), 40],
            [sym("tbnz"), 23, 63, 10],
            [sym("ret")],
            [sym("lbl"), 20],
            [sym("ret")]
        ],
        map_put({}, 10, True)
    )
    thr_ok = (
        (
            (
                (
                    xa_be_a64_ir_has_exact_op_p(thr_bp_ir, [sym("tbnz"), 23, 63, 40])
                    if al_truthy(xa_be_a64_ir_has_exact_op_p(thr_bp_ir, [sym("tbnz"), 23, 63, 20]))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_exact_op_p(thr_bp_ir, [sym("tbnz"), 23, 63, 10]))
                else None
            )
            if al_truthy(xa_be_a64_ir_has_exact_op_p(thr_ir, [sym("cbz"), 0, 20]))
            else None
        )
        if al_truthy(xa_be_a64_ir_has_exact_op_p(thr_ir, [sym("cbnz"), 0, 11]))
        else None
    )
    sm_out = xa_be_a64_peephole(
        [
            [sym("movz"), 5, 7, 0],
            [sym("cbnz"), 9, 11],
            [sym("and-r"), 5, 8, 19],
            [sym("b"), 12],
            [sym("lbl"), 13],
            [sym("sub-i"), 5, 0, 1],
            [sym("lbl"), 11],
            [sym("lbl"), 12],
            [sym("ret")]
        ]
    )
    sm_rev = xa_be_a64_peephole(
        [
            [sym("movz"), 5, 7, 0],
            [sym("cbnz"), 9, 11],
            [sym("and-r"), 5, 8, 19],
            [sym("b"), 12],
            [sym("lbl"), 13],
            [sym("sub-i"), 5, 0, 1],
            [sym("lbl"), 12],
            [sym("lbl"), 11],
            [sym("ret")]
        ]
    )
    sm_ent = xa_be_a64_peephole(
        [
            [sym("lbl"), 11],
            [sym("add-r"), 0, 0, 5],
            [sym("cbz"), 0, 12],
            [sym("movz"), 5, 7, 0],
            [sym("cbnz"), 9, 11],
            [sym("movz"), 5, 9, 0],
            [sym("lbl"), 12],
            [sym("ret")]
        ]
    )
    sm_ok = (
        al_bool((xa_be_a64_ir_index_exact(sm_out, [sym("movz"), 5, 7, 0], 0) >= 0)) and
        (
            al_bool((xa_be_a64_ir_index_exact(sm_out, [sym("movz"), 5, 7, 0], 0) < xa_be_a64_ir_index_exact(sm_out, [sym("cbnz"), 9, 12], 0))) and
            (
                al_bool((xa_be_a64_ir_index_exact(sm_rev, [sym("movz"), 5, 7, 0], 0) >= 0)) and
                (
                    al_bool((xa_be_a64_ir_index_exact(sm_rev, [sym("movz"), 5, 7, 0], 0) < xa_be_a64_ir_index_exact(sm_rev, [sym("cbnz"), 9, 11], 0))) and
                    al_bool((xa_be_a64_ir_index_exact(sm_ent, [sym("movz"), 5, 7, 0], 0) > xa_be_a64_ir_index_exact(sm_ent, [sym("add-r"), 0, 0, 5], 0)))
                )
            )
        )
    )
    if (al_equal(w_ccmp_eq, 4198566436) and
        al_equal(w_ccmp_gt, 4198681124) and
        al_truthy(chk_ok) and
        al_truthy(chk_bad_imm) and
        al_truthy(chk_bad_nzcv) and
        al_truthy(mv3_ok) and
        al_truthy(dia_ok) and
        al_truthy(thr_ok) and
        al_truthy(sm_ok)):
        return True
    else:
        raise RuntimeError(("a64 r12 selftest failed: " + format_sexp(
    [
        sym("weq"),
        w_ccmp_eq,
        sym("wgt"),
        w_ccmp_gt,
        sym("chk"),
        chk_ok,
        sym("bimm"),
        chk_bad_imm,
        sym("bnzcv"),
        chk_bad_nzcv,
        sym("mv3"),
        mv3_ok,
        sym("dia"),
        dia_ok,
        sym("thr"),
        thr_ok,
        sym("sm"),
        sm_ok,
        sym("dbool"),
        dia_bool,
        sym("dalu"),
        dia_alu,
        sym("dcbz"),
        dia_cbz,
        sym("dheap"),
        dia_heap_no,
        sym("dnzcv"),
        dia_nzcv_no,
        sym("smout"),
        sm_out,
        sym("smrev"),
        sm_rev,
        sym("sment"),
        sm_ent
    ]
)))

# Decode the low word of a small ELF fixture's 64-bit header field using the Stage-0 reader primitives.
# local
def xa_be_a64_test_read_u32(s, i):
    return (al_at(s, i) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | (al_wrap((al_at(s, al_wrap((i + 2))) << 16)) | al_wrap((al_at(s, al_wrap((i + 3))) << 24)))))

# Exercise file/memory sizes and a data relocation to a moved standalone buffer.
# local
def xa_be_a64_acr_bss_selftest():
    forms = [[sym("lbl"), "_start"]]
    ch = xa_be_a64_stream_finish_chunk(xa_be_a64_stream_add_fn_ir(forms, 0, xa_be_a64_stream_new(0, None)))
    rt_data = [[sym("lbl"), "rt_unix_fd_tab"], [sym("zeros"), 32768]]
    user_data = [[sym("lbl"), "ptr"], [sym("addr"), "rt_unix_fd_tab"]]
    elf = xa_be_a64_link_acr_packed([ch], rt_data, user_data)
    s = xa_chunks_to_bytes(tail(elf))
    data_off = xa_be_a64_test_read_u32(s, 128)
    data_va = xa_be_a64_test_read_u32(s, 136)
    return (
        al_bool(al_num_eq(xa_be_a64_test_read_u32(s, 152), 8)) and
        (
            al_bool(al_num_eq(xa_be_a64_test_read_u32(s, 160), 32784)) and
            (
                al_bool(al_num_eq(al_len(s), al_wrap((data_off + 8)))) and
                al_bool(al_num_eq(xa_be_a64_test_read_u32(s, data_off), al_wrap((data_va + 16))))
            )
        )
    )

# Exercise a split pair, both GPR dependencies, and the signed scaled offset limits.
# local
def xa_be_a64_r16_pair_selftest():
    split = [
        [sym("ldur-x"), 1, 29, -16],
        [sym("add-i"), 5, 2, 1],
        [sym("add-i"), 6, 1, 2],
        [sym("ldur-x"), 2, 29, -8]
    ]
    blocked = [
        [sym("ldur-x"), 1, 29, -16],
        [sym("add-i"), 5, 1, 1],
        [sym("add-i"), 6, 2, 2],
        [sym("ldur-x"), 2, 29, -8]
    ]
    out_of_range = [
        [sym("ldr-x"), 1, 0, 512],
        [sym("movz"), 4, 1, 0],
        [sym("movz"), 5, 1, 0],
        [sym("ldr-x"), 2, 0, 520]
    ]
    base_changed = [[sym("str-x"), 1, 3, 0], [sym("add-i"), 3, 3, 8], [sym("movz"), 4, 1, 0], [sym("str-x"), 2, 3, 8]]
    return (
        al_equal(xa_be_a64_peep_pair_ldst(split, None), [[sym("add-i"), 5, 2, 1], [sym("ldp-off"), 1, 2, 29, -2], [sym("add-i"), 6, 1, 2]]) and
        (
            al_equal(xa_be_a64_peep_pair_ldst(blocked, None), blocked) and
            (
                al_equal(xa_be_a64_peep_pair_ldst(base_changed, None), base_changed) and
                (
                    al_equal(xa_be_a64_peep_pair_ldst(out_of_range, None), out_of_range) and
                    al_equal(xa_be_a64_peep_pair_ldst(
                        [
                            [sym("ldr-x"), 1, 0, 512],
                            [sym("movz"), 4, 1, 0],
                            [sym("movz"), 5, 1, 0],
                            [sym("ldr-x"), 2, 0, 504]
                        ],
                        None
                    ), [[sym("movz"), 4, 1, 0], [sym("movz"), 5, 1, 0], [sym("ldp-off"), 2, 1, 0, 63]])
                )
            )
        )
    )

# Place one branch at an exact signed displacement and check both streaming and non-streaming layout.
# local
def xa_be_a64_r16_branch_limit(op, far_op, limit, delta):
    bit_p = al_eq(op, sym("tbz"))
    br = ([op, 0, 63, 2] if al_truthy(bit_p) else [op, 0, 2])
    forms = (
        [
            [sym("lbl"), 2],
            [sym("ret")],
            [sym("zeros"), al_wrap((al_wrap((0 - delta)) - 4))],
            br,
            [sym("ret")]
        ]
        if (delta < 0)
        else [br, [sym("zeros"), al_wrap((delta - 4))], [sym("lbl"), 2], [sym("ret")]]
    )
    layout = xa_be_a64_fn_layout_fixpoint(forms, 0, 4194304, {}, None)
    raw = xa_be_a64_layout_code_fixpoint(forms, 0, 4194304)
    expected = (op if ((delta >= al_wrap((0 - limit))) and (delta < limit)) else far_op)
    pos = (3 if (delta < 0) else 0)
    return (
        al_eq(head(nth(pos, nth(4, layout))), expected) and
        al_eq(head(nth(pos, nth(2, raw))), expected)
    )

# Check both endpoints, and require a second layout round when a long CBZ pushes TBZ out of range.
# local
def xa_be_a64_r16_branch_selftest():
    cascade = [
        [sym("tbz"), 0, 63, 1],
        [sym("cbnz"), 1, 2],
        [sym("zeros"), 32756],
        [sym("lbl"), 1],
        [sym("ret")],
        [sym("zeros"), 1048576],
        [sym("lbl"), 2],
        [sym("ret")]
    ]
    wide = nth(4, xa_be_a64_fn_layout_fixpoint(cascade, 0, 4194304, {}, None))
    wide_raw = nth(2, xa_be_a64_layout_code_fixpoint(cascade, 0, 4194304))
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        al_equal(head(wide), [sym("tbz-far"), 0, 63, 1]) and
                                        (al_equal(head(tail(wide)), [sym("cbnz-far"), 1, 2]) and al_equal(wide_raw, wide))
                                    )
                                    if al_truthy(xa_be_a64_r16_branch_limit(sym("cbnz"), sym("cbnz-far"), 1048576, -1048580))
                                    else None
                                )
                                if al_truthy(xa_be_a64_r16_branch_limit(sym("cbnz"), sym("cbnz-far"), 1048576, -1048576))
                                else None
                            )
                            if al_truthy(xa_be_a64_r16_branch_limit(sym("cbnz"), sym("cbnz-far"), 1048576, 1048576))
                            else None
                        )
                        if al_truthy(xa_be_a64_r16_branch_limit(sym("cbnz"), sym("cbnz-far"), 1048576, 1048572))
                        else None
                    )
                    if al_truthy(xa_be_a64_r16_branch_limit(sym("tbz"), sym("tbz-far"), 32768, -32772))
                    else None
                )
                if al_truthy(xa_be_a64_r16_branch_limit(sym("tbz"), sym("tbz-far"), 32768, -32768))
                else None
            )
            if al_truthy(xa_be_a64_r16_branch_limit(sym("tbz"), sym("tbz-far"), 32768, 32768))
            else None
        )
        if al_truthy(xa_be_a64_r16_branch_limit(sym("tbz"), sym("tbz-far"), 32768, 32764))
        else None
    )

# Verify `xa-be-a64-cold-call-sw` never clobbers a later entry-copy source register (`x1..x7`)
# when remapping an earlier callee-saved register (e.g. `(mov-rr 19 0) (mov-rr 20 7)`).
def xa_be_a64_ccsw_ec_clobber_selftest():
    fr2 = [
        sym("a64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        None,
        [cons("x19", -16), cons("x20", -24)],
        None,
        None,
        None,
        -48,
        -64,
        -80,
        -96,
        32,
        None,
        None,
        None,
        None,
        0,
        0,
        None,
        24,
        None,
        0,
        None
    ]
    fr3 = [
        sym("a64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        None,
        [cons("x19", -16), cons("x20", -24), cons("x21", -32)],
        None,
        None,
        None,
        -48,
        -64,
        -80,
        -96,
        32,
        None,
        None,
        None,
        None,
        0,
        0,
        None,
        32,
        None,
        0,
        None
    ]
    body = [
        [sym("add-i"), 8, 1, 1],
        [sym("add-i"), 9, 2, 1],
        [sym("add-i"), 10, 3, 1],
        [sym("add-i"), 11, 4, 1],
        [sym("add-i"), 12, 4, 2],
        [sym("add-r"), 13, 8, 9],
        [sym("add-r"), 14, 10, 11],
        [sym("add-r"), 15, 12, 13],
        [sym("add-r"), 0, 14, 15],
        [sym("cbnz"), 1, 99]
    ]
    ir2 = xa_append_fast(
        [
            [sym("lbl"), "ccsw_ec2"],
            [sym("stp-pre"), 29, 30, 31, -2],
            [sym("mov-rr"), 29, 31],
            [sym("sub-i"), 31, 31, 32],
            [sym("stur-x"), 31, 29, -8],
            [sym("stur-x"), 19, 29, -16],
            [sym("stur-x"), 20, 29, -24],
            [sym("mov-rr"), 19, 0],
            [sym("mov-rr"), 20, 7]
        ],
        xa_append_fast(
            body,
            [
                [sym("add-r"), 0, 19, 20],
                [sym("str-x"), 31, 28, 224],
                [sym("ldur-x"), 19, 29, -16],
                [sym("ldur-x"), 20, 29, -24],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")],
                [sym("lbl"), 99],
                [sym("mov-rr"), 0, 19],
                [sym("mov-rr"), 1, 20],
                [sym("bl"), "rt_add2"],
                [sym("add-r"), 0, 0, 19],
                [sym("add-r"), 0, 0, 20],
                [sym("str-x"), 31, 28, 224],
                [sym("ldur-x"), 19, 29, -16],
                [sym("ldur-x"), 20, 29, -24],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]
        )
    )
    out2 = xa_be_a64_cold_call_sw(ir2, fr2, None, None, None, xa_cmod_new())
    ok2 = (
        (
            (
                xa_be_a64_ir_has_exact_op_p(out2, [sym("add-r"), 0, 6, 7])
                if (not al_truthy(xa_be_a64_ir_has_exact_op_p(out2, [sym("mov-rr"), 6, 7])))
                else None
            )
            if (not al_truthy(xa_be_a64_ir_has_exact_op_p(out2, [sym("mov-rr"), 7, 0])))
            else None
        )
        if al_truthy(xa_be_a64_ir_has_exact_op_p(out2, [sym("mov-rr"), 6, 0]))
        else None
    )
    ir3 = xa_append_fast(
        [
            [sym("lbl"), "ccsw_ec3"],
            [sym("stp-pre"), 29, 30, 31, -2],
            [sym("mov-rr"), 29, 31],
            [sym("sub-i"), 31, 31, 32],
            [sym("stur-x"), 31, 29, -8],
            [sym("stur-x"), 19, 29, -16],
            [sym("stur-x"), 20, 29, -24],
            [sym("stur-x"), 21, 29, -32],
            [sym("mov-rr"), 19, 0],
            [sym("mov-rr"), 20, 7],
            [sym("mov-rr"), 21, 7]
        ],
        xa_append_fast(
            body,
            [
                [sym("add-r"), 0, 19, 20],
                [sym("add-r"), 0, 0, 21],
                [sym("str-x"), 31, 28, 224],
                [sym("ldur-x"), 19, 29, -16],
                [sym("ldur-x"), 20, 29, -24],
                [sym("ldur-x"), 21, 29, -32],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")],
                [sym("lbl"), 99],
                [sym("mov-rr"), 0, 19],
                [sym("mov-rr"), 1, 20],
                [sym("bl"), "rt_add2"],
                [sym("add-r"), 0, 0, 21],
                [sym("str-x"), 31, 28, 224],
                [sym("ldur-x"), 19, 29, -16],
                [sym("ldur-x"), 20, 29, -24],
                [sym("ldur-x"), 21, 29, -32],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]
        )
    )
    out3 = xa_be_a64_cold_call_sw(ir3, fr3, None, None, None, xa_cmod_new())
    ok3 = (
        (
            xa_be_a64_ir_has_exact_op_p(out3, [sym("mov-rr"), 5, 7])
            if al_truthy(xa_be_a64_ir_has_exact_op_p(out3, [sym("mov-rr"), 6, 0]))
            else None
        )
        if (not al_truthy(xa_be_a64_ir_has_exact_op_p(out3, [sym("mov-rr"), 7, 0])))
        else None
    )
    return (ok3 if al_truthy(ok2) else None)

# Comprehensive AArch64 backend self-test covering ARMv8 word encodings, 2-segment & packed ELF64,
# full/fast RA, peephole, bitmask N=0, branch widening/fusion, atomics, trampolines, and runtime shaker.
def xa_be_a64_selftest():
    _encoder_bit_pattern_spot_vals = xa_be_a64_selftest_encoder_bit_pattern_spot()
    lmod = head(_encoder_bit_pattern_spot_vals)
    cmod0 = nth(1, _encoder_bit_pattern_spot_vals)
    fmap = nth(2, _encoder_bit_pattern_spot_vals)
    irs = nth(3, _encoder_bit_pattern_spot_vals)
    ir_arith = nth(4, _encoder_bit_pattern_spot_vals)
    ir_reg = nth(5, _encoder_bit_pattern_spot_vals)
    mfr = nth(6, _encoder_bit_pattern_spot_vals)
    mfn = nth(7, _encoder_bit_pattern_spot_vals)
    cas_ir = nth(8, _encoder_bit_pattern_spot_vals)
    _raw_string_data_records_vals = xa_be_a64_selftest_raw_string_data_records(cmod0, fmap, cas_ir)
    bad_chk = head(_raw_string_data_records_vals)
    bad_big = nth(1, _raw_string_data_records_vals)
    bad_stl = nth(2, _raw_string_data_records_vals)
    bad_ord = nth(3, _raw_string_data_records_vals)
    m4b_sys_ok = nth(4, _raw_string_data_records_vals)
    ir_al = nth(5, _raw_string_data_records_vals)
    ir_fl = nth(6, _raw_string_data_records_vals)
    ir_sy = nth(7, _raw_string_data_records_vals)
    tr_ir = nth(8, _raw_string_data_records_vals)
    tr_stubs = nth(9, _raw_string_data_records_vals)
    _audit_backstops_root_gating_vals = xa_be_a64_selftest_audit_backstops_root_gating(cmod0, fmap, mfr, m4b_sys_ok, ir_al, ir_fl, ir_sy, tr_ir, tr_stubs)
    shk_u = head(_audit_backstops_root_gating_vals)
    m4b_ok = nth(1, _audit_backstops_root_gating_vals)
    lim_ok = nth(2, _audit_backstops_root_gating_vals)
    er_nojit = nth(3, _audit_backstops_root_gating_vals)
    gate_ok = nth(4, _audit_backstops_root_gating_vals)
    rx_vm = nth(5, _audit_backstops_root_gating_vals)
    rx_lm = nth(6, _audit_backstops_root_gating_vals)
    rx_l64 = nth(7, _audit_backstops_root_gating_vals)
    rx_l32 = nth(8, _audit_backstops_root_gating_vals)
    rx_l1 = nth(9, _audit_backstops_root_gating_vals)
    rx_lf64 = nth(10, _audit_backstops_root_gating_vals)
    rx_s64 = nth(11, _audit_backstops_root_gating_vals)
    rx_s32 = nth(12, _audit_backstops_root_gating_vals)
    rx_d16 = nth(13, _audit_backstops_root_gating_vals)
    rx_sc3 = nth(14, _audit_backstops_root_gating_vals)
    shift_ok = nth(15, _audit_backstops_root_gating_vals)
    _r3_checks_combined_rt_vals = xa_be_a64_selftest_r3_checks_combined_rt(shk_u, rx_l64, rx_l32, rx_l1, rx_lf64, rx_s64, rx_s32, rx_d16, rx_sc3)
    rx_ok = head(_r3_checks_combined_rt_vals)
    cbz_lbls = nth(1, _r3_checks_combined_rt_vals)
    w_cbz = nth(2, _r3_checks_combined_rt_vals)
    w_cbnz = nth(3, _r3_checks_combined_rt_vals)
    w_cbz_far = nth(4, _r3_checks_combined_rt_vals)
    bad_cbz = nth(5, _r3_checks_combined_rt_vals)
    widen_cbz = nth(6, _r3_checks_combined_rt_vals)
    rt_full_pr = nth(7, _r3_checks_combined_rt_vals)
    rt_shk_pr = nth(8, _r3_checks_combined_rt_vals)
    r3_mod = nth(9, _r3_checks_combined_rt_vals)
    _r4_perf_codegen_checks_vals = xa_be_a64_selftest_r4_perf_codegen_checks(lmod, cmod0, fmap, irs, ir_arith, ir_reg, mfn, tr_ir, cbz_lbls, w_cbz, w_cbnz, w_cbz_far, bad_cbz, widen_cbz, rt_full_pr, rt_shk_pr, r3_mod)
    ir_leaf_ok = head(_r4_perf_codegen_checks_vals)
    ir_leaf_fr = nth(1, _r4_perf_codegen_checks_vals)
    ir_mem = nth(2, _r4_perf_codegen_checks_vals)
    lf_id_2p = nth(3, _r4_perf_codegen_checks_vals)
    r4_ok = nth(4, _r4_perf_codegen_checks_vals)
    r3_ok = nth(5, _r4_perf_codegen_checks_vals)
    sb_tr_ir = nth(6, _r4_perf_codegen_checks_vals)
    ir_clo = nth(4, irs)
    abi_f64str = xa_be_a64_rt_abi("rt_f64_to_str_raw")
    bm0 = xa_be_a64_encode_bitmask(6148914691236517205)
    imm_bm0 = reverse(xa_be_a64_emit_imm64_onto(0, 6148914691236517205, None))
    _r5_irs_vals = xa_be_a64_selftest_r5_irs(cmod0, mfr, rx_vm, rx_lm)
    peep_out = head(_r5_irs_vals)
    sd16_ir = nth(1, _r5_irs_vals)
    ovf_add_r = nth(2, _r5_irs_vals)
    addc_neg_r = nth(3, _r5_irs_vals)
    fma_ir = nth(4, _r5_irs_vals)
    r5_mod = nth(5, _r5_irs_vals)
    r5_irs = nth(6, _r5_irs_vals)
    ir_r5_tst = nth(0, r5_irs)
    r5_ok = xa_be_a64_selftest_r5_ok(cmod0, er_nojit, sb_tr_ir, ir_clo, abi_f64str, bm0, imm_bm0, peep_out, sd16_ir, ovf_add_r, addc_neg_r, fma_ir, r5_mod, r5_irs, ir_r5_tst)
    _adversarial_audit_regressions_bjoin_vals = xa_be_a64_selftest_adversarial_audit_regressions_bjoin(cmod0, sb_tr_ir)
    r15_ok = head(_adversarial_audit_regressions_bjoin_vals)
    adv_ok = nth(1, _adversarial_audit_regressions_bjoin_vals)
    if (al_truthy(xa_be_a64_far_unconditional_selftest()) and
        al_truthy(xa_be_a64_neon_selftest()) and
        al_truthy(xa_be_a64_w256_selftest()) and
        al_truthy(xa_be_a64_scalar_dens_selftest()) and
        al_truthy(xa_be_a64_opt_codegen_selftest()) and
        al_truthy(xa_be_a64_p4_codegen_selftest()) and
        al_truthy(xa_be_a64_r2_codegen_selftest()) and
        al_truthy(xa_be_a64_r3_codegen_selftest()) and
        al_truthy(xa_be_a64_cmp0_tst_selftest()) and
        al_truthy(xa_be_a64_shcmp_reuse_selftest()) and
        al_truthy(xa_be_a64_r12_selftest()) and
        al_truthy(xa_be_a64_ccsw_ec_clobber_selftest()) and
        stringp(xa_be_a64_leaf_selftest()) and
        (head(bad_chk) is None) and
        (head(bad_big) is None) and
        (head(bad_stl) is None) and
        (head(bad_ord) is None) and
        al_truthy(m4b_ok) and
        al_truthy(lim_ok) and
        al_truthy(gate_ok) and
        al_truthy(rx_ok) and
        al_truthy(shift_ok) and
        al_truthy(r3_ok) and
        al_truthy(r4_ok) and
        al_truthy(r5_ok) and
        al_truthy(adv_ok)):
        return True
    else:
        raise RuntimeError(("a64 selftest failed: " + format_sexp(
    [
        sym("m4b"),
        m4b_ok,
        sym("lim"),
        lim_ok,
        sym("gate"),
        gate_ok,
        sym("rx"),
        rx_ok,
        sym("shift"),
        shift_ok,
        sym("r3"),
        r3_ok,
        sym("r4"),
        r4_ok,
        sym("r5"),
        r5_ok,
        sym("r15"),
        r15_ok,
        sym("wcbz"),
        w_cbz,
        sym("wcbnz"),
        w_cbnz,
        sym("wcfar"),
        w_cbz_far,
        sym("badcbz"),
        head(bad_cbz),
        sym("widen"),
        xa_be_a64_ir_has_op_p(nth(2, widen_cbz), sym("cbz-far")),
        sym("reg-stp"),
        xa_be_a64_ir_has_op_p(ir_reg, sym("stp-pre")),
        sym("leaf-stp"),
        xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("stp-pre")),
        sym("lfr-stp"),
        xa_be_a64_ir_has_op_p(ir_leaf_fr, sym("stp-pre")),
        sym("lfid"),
        lf_id_2p,
        sym("c0id"),
        xa_cmod_xcmid(cmod0),
        sym("arith-csel"),
        xa_be_a64_ir_has_op_p(ir_arith, sym("csel")),
        sym("leaf-csel"),
        xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("csel")),
        sym("leaf-ir"),
        ir_leaf_ok,
        sym("mem-ir"),
        ir_mem,
        sym("w64"),
        xa_be_a64_inst_word([sym("ldr-rx"), 0, 1, 2, 1], 0, {}),
        sym("w32"),
        xa_be_a64_inst_word([sym("ldrsw-rx"), 0, 1, 2, 1], 0, {}),
        sym("ws64"),
        xa_be_a64_inst_word([sym("str-rx"), 0, 1, 2, 0], 0, {}),
        sym("l64"),
        rx_l64,
        sym("l32"),
        rx_l32,
        sym("l1"),
        rx_l1,
        sym("lf64"),
        rx_lf64,
        sym("s64"),
        rx_s64,
        sym("s32"),
        rx_s32,
        sym("d16"),
        rx_d16,
        sym("sc3"),
        rx_sc3
    ]
)))

# Verify AArch64 `raw-mv` peephole/liveness/RCS invariants: `(str-x 31 28 224)` after an unknown call must NEVER kill
# live `x1..x7` return lanes, enable `ret1-m` `fold-mov-cmp-br`, or narrow the RCS/peephole `ret` exit-live masks.
# Every case also runs the legacy (`raw-mv-p = nil`) path and requires it to differ, so no check passes vacuously.
def xa_be_a64_raw_mv_peep_selftest():
    dce_ir = [
        [sym("lbl"), "rmv_dce"],
        [sym("bl"), "xfn_rmv_callee"],
        [sym("str-x"), 31, 28, 224],
        [sym("movz"), 1, 5, 0],
        [sym("movz"), 2, 7, 0],
        [sym("ret")]
    ]
    dce_rmv = xa_be_a64_peephole_core_sv_ex(dce_ir, -1000000000, True, None, None, True)
    dce_sv = xa_be_a64_peephole_core_sv_ex(dce_ir, -1000000000, True, None, None, None)
    r1_ir = [
        [sym("lbl"), "rmv_ret1"],
        [sym("mov-rr"), 1, 0],
        [sym("cmp-i"), 1, 0],
        [sym("bcond"), "eq", 10],
        [sym("movz"), 1, 9, 0],
        [sym("ret")],
        [sym("lbl"), 10],
        [sym("str-x"), 31, 28, 224],
        [sym("ret")]
    ]
    r1_rmv = xa_be_a64_peephole_core_sv_ex(r1_ir, -1000000000, True, None, None, True)
    r1_sv = xa_be_a64_peephole_core_sv_ex(r1_ir, -1000000000, True, None, None, None)
    ex_ir = [[sym("lbl"), "rmv_ex"], [sym("bl"), "xfn_rmv_callee"], [sym("str-x"), 31, 28, 224], [sym("ret")]]
    pb_rmv = head(nth(
        0,
        xa_be_a64_peep_split_blks_ex(
            ex_ir,
            0,
            None,
            None,
            None,
            0,
            0,
            477630463,
            477626369,
            None,
            True,
            None,
            {},
            None
        )
    ))
    pb_sv = head(nth(
        0,
        xa_be_a64_peep_split_blks_ex(
            ex_ir,
            0,
            None,
            None,
            None,
            0,
            0,
            477630463,
            477626369,
            None,
            None,
            None,
            {},
            None
        )
    ))
    rb_rmv = head(head(xa_be_a64_rcs_split_blks_ex(ex_ir, 0, None, None, None, 0, 0, 0, None, True, {}, None)))
    rb_sv = head(head(xa_be_a64_rcs_split_blks_ex(ex_ir, 0, None, None, None, 0, 0, 0, None, None, {}, None)))
    return (
        (
            (
                (
                    (
                        al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(r1_sv, [sym("mov-rr"), 1, 0])))) and
                        (
                            al_bool(al_num_eq(nth(5, pb_rmv), 536346879)) and
                            (
                                al_bool(al_num_eq(nth(5, pb_sv), 536346625)) and
                                (al_bool(al_num_eq(nth(5, rb_rmv), 536346879)) and al_bool(al_num_eq(nth(5, rb_sv), 536346625)))
                            )
                        )
                    )
                    if al_truthy(xa_be_a64_ir_has_exact_op_p(r1_rmv, [sym("mov-rr"), 1, 0]))
                    else None
                )
                if (not al_truthy(xa_be_a64_ir_has_exact_op_p(dce_sv, [sym("movz"), 1, 5, 0])))
                else None
            )
            if al_truthy(xa_be_a64_ir_has_exact_op_p(dce_rmv, [sym("movz"), 2, 7, 0]))
            else None
        )
        if al_truthy(xa_be_a64_ir_has_exact_op_p(dce_rmv, [sym("movz"), 1, 5, 0]))
        else None
    )

# Check segment of `xa-be-a64-selftest`: Encoder bit-pattern spot checks
# Evaluates bindings `_r16-pair` through `_e4d` in order and returns the list (lmod cmod0 fmap irs ir-arith ir-reg mfr mfn cas-ir) consumed by later checks.
# local
def xa_be_a64_selftest_encoder_bit_pattern_spot():
    _r16_pair = (
        True
        if al_truthy(xa_be_a64_r16_pair_selftest())
        else raise_err("a64 R16 pairing selftest failed")
    )
    _r16_branch = (
        True
        if al_truthy(xa_be_a64_r16_branch_selftest())
        else raise_err("a64 R16 branch range selftest failed")
    )
    _raw_mv_peep = (
        True
        if al_truthy(xa_be_a64_raw_mv_peep_selftest())
        else raise_err("a64 raw-mv peephole selftest failed")
    )
    _acr_bss_check = (
        True
        if al_truthy(xa_be_a64_acr_bss_selftest())
        else raise_err("a64 ACR BSS layout selftest failed")
    )
    _tail_frame_check = xa_be_x64_tail_frame_selftest(True)
    _local_peep_check = (
        True
        if al_truthy(xa_be_a64_r5_local_peep_selftest())
        else raise_err("a64 R5 local peephole selftest failed")
    )
    _pc_mixed_check = (
        True
        if al_truthy(xa_be_a64_parcopy_mixed_selftest())
        else raise_err("a64 mixed GPR/FP parcopy selftest failed")
    )
    _cmp0_tst_check = xa_be_a64_cmp0_tst_selftest()
    _p9_peep_check = xa_be_a64_p9_peep_selftest()
    _rotate_check = xa_be_a64_rotate_selftest()
    _mmio_check = xa_be_a64_mmio_selftest()
    _r11_peep_fail = xa_be_a64_r11_peep_edge_selftest()
    _r11_peep_check = (
        True
        if (_r11_peep_fail is None)
        else raise_err(("a64 R11 peephole edge selftest failed: " + _r11_peep_fail))
    )
    _r6_check = (
        True
        if al_truthy(xa_be_a64_r6_codegen_selftest())
        else raise_err("a64 R6 codegen selftest failed")
    )
    w_ret = xa_be_a64_inst_word([sym("ret")], 4194480, None)
    w_svc = xa_be_a64_inst_word([sym("svc"), 0], 4194480, None)
    w_cmp_asr63 = xa_be_a64_inst_word([sym("cmp-r-asr63"), 16, 0], 4194480, None)
    w_cmpsp = xa_be_a64_inst_word([sym("cmp-sp"), 31, 16], 4194480, None)
    w_cnt = xa_be_a64_inst_word([sym("cnt-8b"), 31, 31], 4194480, None)
    w_addext = xa_be_a64_inst_word([sym("add-ext"), 31, 31, 16], 4194480, None)
    w_subext = xa_be_a64_inst_word([sym("sub-ext"), 31, 31, 16], 4194480, None)
    w_brk = xa_be_a64_inst_word([sym("brk"), 1], 4194480, None)
    w_dccvau = xa_be_a64_inst_word([sym("dc-cvau"), 16], 4194480, None)
    w_icivau = xa_be_a64_inst_word([sym("ic-ivau"), 16], 4194480, None)
    w_ctr = xa_be_a64_inst_word([sym("mrs-ctr-el0"), 11], 4194480, None)
    lbls_t = map_put({}, "t", cons(4259840, None))
    w_adrp = xa_be_a64_adrp_words(0, "t", 4194480, lbls_t)
    enc_ok = (
        al_bool(al_num_eq(w_ret, 3596551104)) and
        (
            al_bool(al_num_eq(w_svc, 3556769793)) and
            (
                al_bool(al_num_eq(w_cmp_asr63, 3951099423)) and
                (
                    al_bool(al_num_eq(w_cmpsp, 3945817087)) and
                    (
                        al_bool(al_num_eq(w_cnt, 237001727)) and
                        (
                            al_bool(al_num_eq(w_addext, 2335204351)) and
                            (
                                al_bool(al_num_eq(w_subext, 3408946175)) and
                                (
                                    al_bool(al_num_eq(w_brk, 3558866976)) and
                                    (
                                        al_bool(al_num_eq(w_dccvau, 3574299440)) and
                                        (
                                            al_bool(al_num_eq(w_icivau, 3574297904)) and
                                            (
                                                al_bool(al_num_eq(w_ctr, 3577413675)) and
                                                (al_bool(al_num_eq(head(w_adrp), 2415919232)) and al_bool(al_num_eq(tail(w_adrp), 2432696320)))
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
    _e1 = (None if al_truthy(enc_ok) else raise_err(("enc-ok failed: cmp-asr63=" + str(w_cmp_asr63))))
    raw_elf = xa_be_a64_emit_raw_elf(
        [
            [sym("label"), "_start"],
            [sym("movz"), 0, 42, 0],
            [sym("movz"), 8, 93, 0],
            [sym("svc"), 0],
            [sym("ret")]
        ]
    )
    seg2_elf = xa_be_a64_emit_elf(
        [
            [sym("lbl"), "_start"],
            [sym("adr-lbl"), 0, "msg"],
            [sym("movz"), 0, 0, 0],
            [sym("movz"), 8, 94, 0],
            [sym("svc"), 0]
        ],
        [[sym("lbl"), "msg"], [sym("bytes"), "ok"], [sym("zeros"), 6]],
        0
    )
    _e2 = (
        None
        if ((head(raw_elf) > 120) and
            (head(seg2_elf) > 176) and
            (head(seg2_elf) < 65536) and
            al_equal(xa_be_a64_data_seg_layout(290001, 4194304), cons(290016, 4549856)) and
            al_equal(xa_be_a64_data_seg_layout(65536, 4194304), cons(65536, 4259840)))
        else raise_err("elf size check failed")
    )
    pr = xa_air_parse_str(xa_be_a64_selftest_src())
    hmod = (tail(pr) if al_truthy(head(pr)) else raise_err(("selftest parse error: " + tail(pr))))
    lr = xa_air_h2l_mod(hmod)
    lmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    cmod0 = xa_cmod_new()
    fmap = map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put({}, "reg_fixes", ["xfn_reg_fixes", "xclo_reg_fixes", 3]), "m3_features", ["xfn_m3_features", "xclo_m3_features", 2]), "tail_fp_swap", ["xfn_tail_fp_swap", "xclo_tail_fp_swap", 2]), "tail_fp_target", ["xfn_tail_fp_target", "xclo_tail_fp_target", 2]), "sys_demo", ["xfn_sys_demo", "xclo_sys_demo", 3]), "arena_catch_mv", ["xfn_arena_catch_mv", "xclo_arena_catch_mv", 2]), "simd_mem", ["xfn_simd_mem", "xclo_simd_mem", 2]), "fp10_mix", ["xfn_fp10_mix", "xclo_fp10_mix", 11]), "arith_ops", ["xfn_arith_ops", "xclo_arith_ops", 4]), "helper", ["xfn_helper", "xclo_helper", 7])
    cr_full = xa_be_a64_compile_mod_opts(lmod, fmap, cmod0, None, None)
    cr_fast = xa_be_a64_compile_mod_opts(lmod, fmap, cmod0, True, None)
    _full_chk = (raise_err(tail(cr_full)) if al_truthy(xa_air_err_p(cr_full)) else None)
    _fast_chk = (raise_err(tail(cr_fast)) if al_truthy(xa_air_err_p(cr_fast)) else None)
    pr_priv = xa_air_parse_str(xa_be_a64_selftest_priv_src())
    priv_mod = (
        tail(pr_priv)
        if al_truthy(head(pr_priv))
        else raise_err(("priv parse error: " + tail(pr_priv)))
    )
    cr_priv = xa_be_a64_compile_mod_opts(priv_mod, fmap, cmod0, None, True)
    _priv_chk = (raise_err(tail(cr_priv)) if al_truthy(xa_air_err_p(cr_priv)) else None)
    irs = nth(0, tail(cr_full))
    pirs = nth(0, tail(cr_priv))
    ir_arith = nth(1, irs)
    ir_reg = nth(8, irs)
    ir_sys = nth(0, pirs)
    ir_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(ir_reg, [sym("fmov-dx"), 30, 16])))) and
                                            al_bool(al_num_eq(xa_be_a64_ir_count_op_loop(ir_reg, sym("fcvt-ds"), 0), 1))
                                        )
                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_reg, [sym("fmov-dx"), 30, 17]))
                                        else None
                                    )
                                    if (not al_truthy(xa_be_a64_ir_has_lbl_ref_p(ir_sys, "rt_sb_stack_err")))
                                    else None
                                )
                                if al_truthy(xa_be_a64_ir_has_lbl_def_p(ir_sys, "my_sys_alias"))
                                else None
                            )
                            if al_truthy(xa_be_a64_ir_has_op_p(ir_sys, sym("svc")))
                            else None
                        )
                        if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("fcvtzs-xd")))
                        else None
                    )
                    if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("fadd-d")))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_lbl_ref_p(ir_arith, "rt_sb_stack_err"))
                else None
            )
            if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("cmp-r-asr63")))
            else None
        )
        if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("smulh")))
        else None
    )
    _e3 = (None if al_truthy(ir_ok) else raise_err("ir-ok check failed"))
    mfr = [
        sym("a64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        None,
        None,
        None,
        None,
        map_put({}, 0, -32),
        -48,
        -64,
        -80,
        -96,
        96,
        {},
        None,
        {},
        None,
        0,
        0,
        {},
        None,
        {}
    ]
    mfn = xa_air_mk_fn("m", None, None, None, None, None, {}, None, {}, None)
    cvt_vm = map_put(map_put({}, "fx", 1), "d", 0)
    cvt_lm = map_put(map_put({}, 1, "d0"), 0, [sym("raw-slot"), 0])
    cvt_ctx = [fmap, {}, cvt_lm, cvt_vm, mfr, None, {}, {}, {}, None]
    cvt_ins = xa_air_mk_inst([["d", "i64"]], "l.cvt.i64.f64", [[sym("var"), "fx"]], None, None, None)
    cvt_ir = reverse(nth(0, xa_be_a64_lower_inst(cvt_ins, 0, mfn, cvt_ctx, [None, None, cmod0])))
    cvt_ok = (
        al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(cvt_ir, [sym("adds-i"), 17, 17, 1]))))
        if al_truthy(xa_be_a64_ir_has_exact_op_p(cvt_ir, [sym("adds-i"), 31, 17, 1]))
        else None
    )
    _e4a = (None if al_truthy(cvt_ok) else raise_err("l.cvt.i64.f64 spilled dst check failed"))
    cas_vm = map_put(map_put(map_put(map_put(map_put({}, "n", 4), "o", 3), "p", 2), "ok", 1), "d", 0)
    cas_lm = map_put(map_put(map_put(map_put(map_put({}, 4, "x3"), 3, "x2"), 2, "x11"), 1, "x1"), 0, "x0")
    cas_ir = reverse(
        nth(
            0,
            xa_be_a64_emit_atomic(
                "cas",
                "i64",
                [["d", "i64"], ["ok", "b1"]],
                [[sym("var"), "p"], [sym("i"), 0], [sym("var"), "o"], [sym("var"), "n"]],
                cas_lm,
                cas_vm,
                mfr,
                {},
                [None, None, cmod0]
            )
        )
    )
    cas_ok = (
        al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, [sym("stur-x"), 11, 29, -48])))) and
        (
            al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, [sym("stur-x"), 11, 29, -64])))) and
            (
                al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, [sym("stur-x"), 11, 29, -80])))) and
                al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, [sym("str-x"), 11, 31, 0]))))
            )
        )
    )
    _e4b = (None if al_truthy(cas_ok) else raise_err("l.cas x11 preservation check failed"))
    lep_st = xa_be_a64_load_extra_params(True, None, mfr, [None, None, cmod0])
    _e4c = (
        None
        if al_truthy(xa_be_a64_ir_has_exact_op_p(nth(0, lep_st), [sym("str-x"), 31, 28, 200]))
        else raise_err("load-extra-params stale [x28+200] check failed")
    )
    qf_r = xa_be_a64_init_qval(f64(1.5), 0, 0, cmod0, None)
    qv_r = xa_be_a64_init_qval(xa_be_a64_norm_qval([10, [20, 30]]), 0, 0, cmod0, None)
    _e4d = (
        None
        if (pairp(nth(2, qf_r)) and
            al_truthy((
                lambda qfi:
                    (
                        al_eq(head(qfi), sym("adr-lbl-add")) and
                        (al_equal(nth(1, qfi), 0) and al_equal(nth(3, qfi), 5))
                    )
            )(head(nth(2, qf_r)))) and
            (nth(0, qv_r) >= 4))
        else raise_err("init-qval f64/nested-vec check failed")
    )
    return [lmod, cmod0, fmap, irs, ir_arith, ir_reg, mfr, mfn, cas_ir]

# Check segment of `xa-be-a64-selftest`: Raw string .data records (rt_d_w2p_proc_task "/proc/self/task/" is 16 bytes) must end 8...
# Evaluates bindings `sg17-ir` through `tr-stubs` in order and returns the list (bad-chk bad-big bad-stl bad-ord m4b-sys-ok ir-al ir-fl ir-sy tr-ir tr-stubs) consumed by later checks.
# local
def xa_be_a64_selftest_raw_string_data_records(cmod0, fmap, cas_ir):
    sg17_ir = reverse(nth(0, xa_be_a64_store_gpr(cons(sym("mem"), -300), 17, [None, None, cmod0])))
    _e4e = (
        None
        if (al_truthy(xa_be_a64_ir_has_exact_op_p(sg17_ir, [sym("str-x"), 16, 31, 0])) and
            al_truthy(xa_be_a64_ir_has_exact_op_p(sg17_ir, [sym("ldr-x"), 16, 31, 0])) and
            al_truthy(xa_be_a64_ir_has_exact_op_p(sg17_ir, [sym("str-x"), 17, 16, 0])))
        else raise_err("store-gpr x17 deep-slot x16 save/restore check failed")
    )
    _e4f = (
        None
        if (al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, [sym("stp-pre"), 14, 15, 31, -2])) and
            al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, [sym("ldp-post"), 14, 15, 31, 2])) and
            (not al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, [sym("stur-x"), 14, 29, -80]))))
        else raise_err("emit-atomic t2/t3 stack save check failed")
    )
    sp_off_ir = reverse(xa_be_a64_emit_store_off_onto(sym("x"), 17, 31, -300, 31, None))
    _e4g = (
        None
        if al_truthy(xa_be_a64_ir_has_exact_op_p(sp_off_ir, [sym("sub-i"), 15, 31, 284]))
        else raise_err("emit-store-off-onto rn=31 offset adjust check failed")
    )
    _e4h = (
        None
        if (al_truthy(xa_be_a64_raw_str_align_ok_p(24)) and al_truthy(xa_be_a64_bclo_align_ok_p()))
        else raise_err("raw string / static closure .data 8-byte alignment check failed")
    )
    bad_chk = xa_be_a64_check_ir_opts([[sym("lbl"), "f"], [sym("ret")]], None, 0, None)
    bad_big = xa_be_a64_check_ir_opts(
        [[sym("lbl"), "f"], [sym("movz"), 0, 184467440737095516160, 0], [sym("ret")]],
        None,
        0,
        True
    )
    bad_stl = xa_be_a64_check_ir_opts([[sym("lbl"), "f"], [sym("stlxr-x"), 8, 8, 9], [sym("ret")]], None, 0, True)
    bad_ord = xa_be_a64_check_ir_opts(
        [[sym("lbl"), "f"], [sym("mov-rr"), 29, 31], [sym("stp-pre"), 29, 30, 31, -2], [sym("ret")]],
        True,
        0,
        True
    )
    m4b_sys_ok = (
        al_equal(xa_be_a64_sys_num("fchmod"), 52) and
        (
            al_equal(xa_be_a64_sys_num("fchmodat"), 53) and
            (
                al_equal(xa_be_a64_sys_num("prctl"), 167) and
                (
                    al_equal(xa_be_a64_sys_num("accept4"), 242) and
                    (
                        al_equal(xa_be_a64_sys_num("prlimit64"), 261) and
                        (
                            al_equal(xa_be_a64_sys_num("seccomp"), 277) and
                            (al_equal(xa_be_a64_sys_num("statx"), 291) and al_equal(xa_be_a64_sys_num("close_range"), 436))
                        )
                    )
                )
            )
        )
    )
    m4b_src = "(air-module m4b_a64_mod (attrs privileged)\n              (func m4b_alloca_fn ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 9))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_fn ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys_fn ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))"
    m4b_pr = xa_air_parse_str(m4b_src)
    m4b_mod = (tail(m4b_pr) if al_truthy(head(m4b_pr)) else raise_err(("m4b a64 parse: " + tail(m4b_pr))))
    m4b_cr = xa_be_a64_compile_mod_opts(m4b_mod, fmap, cmod0, None, True)
    _m4b_chk = (raise_err(tail(m4b_cr)) if al_truthy(xa_air_err_p(m4b_cr)) else None)
    m4b_irs = nth(0, tail(m4b_cr))
    ir_al = nth(0, m4b_irs)
    ir_fl = nth(1, m4b_irs)
    ir_sy = nth(2, m4b_irs)
    tr_ir = xa_be_a64_trampoline_ir()
    tr_stubs = [
        [sym("lbl"), "rt_sigaction_ign_pipe"],
        [sym("ret")],
        [sym("lbl"), "rt_init_main_stk"],
        [sym("ret")],
        [sym("lbl"), "rt_w1s_init_heap"],
        [sym("ret")],
        [sym("lbl"), "rt_intern_buf"],
        [sym("ret")],
        [sym("lbl"), "xa_init_program"],
        [sym("ret")],
        [sym("lbl"), "rt_freeze_const_globals"],
        [sym("ret")],
        [sym("lbl"), "rt_w1s_str_from_cstr"],
        [sym("ret")],
        [sym("lbl"), "rt_b_cons"],
        [sym("ret")],
        [sym("lbl"), "rt_sandbox_worker_main"],
        [sym("ret")],
        [sym("lbl"), "rt_find_export"],
        [sym("ret")],
        [sym("lbl"), "rt_b_string_to_number"],
        [sym("ret")],
        [sym("lbl"), "rt_b_parse_lisp"],
        [sym("ret")],
        [sym("lbl"), "rt_cli_args_list"],
        [sym("ret")],
        [sym("lbl"), "rt_b_car"],
        [sym("ret")],
        [sym("lbl"), "rt_b_cdr"],
        [sym("ret")],
        [sym("lbl"), "rt_b_reverse"],
        [sym("ret")],
        [sym("lbl"), "rt_apply_list"],
        [sym("ret")],
        [sym("lbl"), "rt_b_format_sexp"],
        [sym("ret")],
        [sym("lbl"), "rt_write_cstr"],
        [sym("ret")],
        [sym("lbl"), "rt_gc_run"],
        [sym("ret")],
        [sym("lbl"), "rt_err_notfn"],
        [sym("ret")],
        [sym("lbl"), "rt_err_arity"],
        [sym("ret")],
        [sym("lbl"), "rt_err_arity_clo"],
        [sym("ret")],
        [sym("lbl"), "rt_err_type"],
        [sym("ret")],
        [sym("lbl"), "rt_err_i64_val"],
        [sym("ret")],
        [sym("lbl"), "rt_err_not_vec"],
        [sym("ret")],
        [sym("lbl"), "rt_sb_stack_err"],
        [sym("ret")],
        [sym("lbl"), "rt_err_catch_depth"],
        [sym("ret")],
        [sym("lbl"), "rt_arena_unwind_to"],
        [sym("ret")],
        [sym("lbl"), "rt_arena_unwind_to_depth"],
        [sym("ret")],
        [sym("lbl"), "rt_b_vec"],
        [sym("ret")],
        [sym("lbl"), "rt_fatal_str"],
        [sym("ret")],
        [sym("lbl"), "rt_cli_file_arg"],
        [sym("ret")],
        [sym("lbl"), "rt_cli_aln_file_arg"],
        [sym("ret")],
        [sym("lbl"), "rt_cli_aln_manifest"],
        [sym("ret")],
        [sym("lbl"), "rt_cli_env_telemetry"],
        [sym("ret")],
        [sym("lbl"), "rt_cli_validate_flags"],
        [sym("ret")],
        [sym("lbl"), "rt_cli_run_repl"],
        [sym("ret")],
        [sym("lbl"), "rt_cli_run_comp_daemon"],
        [sym("ret")],
        [sym("lbl"), "rt_cli_emit_result"],
        [sym("ret")],
        [sym("lbl"), "rt_print_profile"],
        [sym("ret")],
        [sym("lbl"), "rt_w2s_jit_cli_exec"],
        [sym("ret")],
        [sym("lbl"), "rt_w2s_jit_cli_cleanup"],
        [sym("ret")]
    ]
    return [bad_chk, bad_big, bad_stl, bad_ord, m4b_sys_ok, ir_al, ir_fl, ir_sy, tr_ir, tr_stubs]

# Check segment of `xa-be-a64-selftest`: Audit backstops, root gating, and reg-offset loadx/storex checks
# Evaluates bindings `tr-elf` through `shift-ok` in order and returns the list (shk-u m4b-ok lim-ok er-nojit gate-ok rx-vm rx-lm rx-l64 rx-l32 rx-l1 rx-lf64 rx-s64 rx-s32 rx-d16 rx-sc3 shift-ok) consumed by later checks.
# local
def xa_be_a64_selftest_audit_backstops_root_gating(cmod0, fmap, mfr, m4b_sys_ok, ir_al, ir_fl, ir_sy, tr_ir, tr_stubs):
    tr_elf = xa_be_a64_emit_elf(
        xa_append_fast(tr_ir, tr_stubs),
        xa_append_fast(
            xa_be_a64_rt_data_for(None),
            [
                [sym("lbl"), "xa_exports_table"],
                [sym("u64"), 0],
                [sym("u64"), 0],
                [sym("u64"), 0],
                [sym("lbl"), "xa_prof_table"],
                [sym("u64"), 0]
            ]
        ),
        0
    )
    shk_u_pr = xa_air_parse_str("(air-module shk_u (func f ((a val) (b val)) -> (val) (attrs (effects read write alloc) (caps)) (block entry ((a val) (b val)) (= (p val) (call.rt (sym rt_b_cons) a b)) (ret p))))")
    shk_u = (tail(shk_u_pr) if al_truthy(head(shk_u_pr)) else raise_err("shk_u parse"))
    shk_rt = xa_be_a64_shake_rt_fns(shk_u, xa_air_rt_core_mod("aarch64"), None)
    shk_fns = xa_air_mod_funcs(shk_rt)
    m4b_ok = (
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
                                                                                                                                                                        xa_be_a64_ir_has_exact_op_p(
                                                                                                                                                                            tail(xa_be_a64_init_program_ir(cmod0, "helper", fmap)),
                                                                                                                                                                            [sym("bcond"), "ne", ".La_skip_top"]
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(xa_be_a64_ir_has_lbl_def_p(xa_be_a64_rt_data_for(None), "rt_opt_sbworker"))
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_cli_chk_raw"))
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_ccv_stk_ok"))
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_ccv_nomv"))
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if (not al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, [sym("cmp-r"), 16, 31])))
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, [sym("cmp-r"), 16, 17]))
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, [sym("mov-rr"), 17, 31]))
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, [sym("str-x"), 17, 16, 4040]))
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, [sym("movk"), 17, 253, 1]))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, [sym("movz"), 17, 65520, 0]))
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if (xa_air_rt_find_fn(shk_fns, "rt_b_reverse") is None)
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if (not (xa_air_rt_find_fn(shk_fns, "rt_gc_run") is None))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if (not (xa_air_rt_find_fn(shk_fns, "rt_b_cons") is None))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_equal(nth(1, xa_be_a64_rt_abi("rt_sb_longjmp")), 1)
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_equal(nth(1, xa_be_a64_rt_abi("rt_jit_invoke_tramp")), 7)
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_equal(nth(1, xa_be_a64_rt_abi("rt_clone_thread")), 4)
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_equal(nth(1, xa_be_a64_rt_abi("rt_call_clo_vec")), 2)
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(nth(3, xa_be_a64_rt_abi("rt_b_i64_vec_ref")))
                                                                                                    else None
                                                                                                )
                                                                                                if (head(tr_elf) > 176)
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_unwind_return"))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_try_catch"))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_b_xa_try"))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_sb_longjmp"))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_jit_invoke_tramp"))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_clone_thread"))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_call_clo_vec"))
                                                                    else None
                                                                )
                                                                if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_tail_guard_chk"))
                                                                else None
                                                            )
                                                            if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_tail_guard"))
                                                            else None
                                                        )
                                                        if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_call_clo"))
                                                        else None
                                                    )
                                                    if al_truthy(head(xa_be_a64_check_ir_opts(ir_sy, None, 0, None)))
                                                    else None
                                                )
                                                if al_truthy(xa_be_a64_ir_has_op_p(ir_sy, sym("svc")))
                                                else None
                                            )
                                            if al_truthy(head(xa_be_a64_check_ir_opts(ir_fl, None, 0, None)))
                                            else None
                                        )
                                        if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("isb")))
                                        else None
                                    )
                                    if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("ic-ivau")))
                                    else None
                                )
                                if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("dsb-ish")))
                                else None
                            )
                            if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("dc-cvau")))
                            else None
                        )
                        if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("mrs-ctr-el0")))
                        else None
                    )
                    if al_truthy(head(xa_be_a64_check_ir_opts(ir_al, None, 0, None)))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_op_p(ir_al, sym("sub-i")))
                else None
            )
            if al_truthy(xa_be_a64_ir_has_op_p(ir_al, sym("stp-pre")))
            else None
        )
        if al_truthy(m4b_sys_ok)
        else None
    )
    lim_ok = (
        (
            (
                (
                    (
                        (
                            (
                                al_bool((not al_truthy(xa_be_a64_extra_arg_slot_ok_p(1023, sym("simd")))))
                                if al_truthy(xa_be_a64_extra_arg_slot_ok_p(1022, sym("simd")))
                                else None
                            )
                            if (not al_truthy(xa_be_a64_extra_arg_slot_ok_p(1024, sym("gpr"))))
                            else None
                        )
                        if al_truthy(xa_be_a64_extra_arg_slot_ok_p(1023, sym("gpr")))
                        else None
                    )
                    if (not al_truthy(xa_be_a64_fp_ret_count_ok_p(9)))
                    else None
                )
                if al_truthy(xa_be_a64_fp_ret_count_ok_p(8))
                else None
            )
            if (not al_truthy(xa_be_a64_mv_off_ok_p(12)))
            else None
        )
        if al_truthy(xa_be_a64_mv_off_ok_p(11))
        else None
    )
    er_nojit = xa_be_a64_extra_roots(cmod0, None, None)
    er_jit = xa_be_a64_extra_roots(cmod0, None, True)
    stubs_nj = xa_be_a64_unused_jit_cli_stubs(shk_rt)
    gate_ok = (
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
                                                            xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_w2s_jit_cli_cleanup")
                                                            if al_truthy(xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_w2s_jit_cli_exec"))
                                                            else None
                                                        )
                                                        if al_truthy(xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_sandbox_worker_main"))
                                                        else None
                                                    )
                                                    if al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_cleanup", er_jit))
                                                    else None
                                                )
                                                if al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_exec", er_jit))
                                                else None
                                            )
                                            if al_truthy(xa_be_a64_in_list_p("rt_sandbox_worker_main", er_jit))
                                            else None
                                        )
                                        if al_truthy(xa_be_a64_in_list_p("rt_cli_args_list", er_nojit))
                                        else None
                                    )
                                    if al_truthy(xa_be_a64_in_list_p("rt_b_parse_lisp", er_nojit))
                                    else None
                                )
                                if al_truthy(xa_be_a64_in_list_p("rt_b_format_sexp", er_nojit))
                                else None
                            )
                            if al_truthy(xa_be_a64_in_list_p("rt_cli_emit_result", er_nojit))
                            else None
                        )
                        if al_truthy(xa_be_a64_in_list_p("rt_cli_aln_file_arg", er_nojit))
                        else None
                    )
                    if al_truthy(xa_be_a64_in_list_p("rt_cli_file_arg", er_nojit))
                    else None
                )
                if (not al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_cleanup", er_nojit)))
                else None
            )
            if (not al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_exec", er_nojit)))
            else None
        )
        if (not al_truthy(xa_be_a64_in_list_p("rt_sandbox_worker_main", er_nojit)))
        else None
    )
    rx_vm = map_put(map_put(map_put({}, "v", 2), "i", 1), "b", 0)
    rx_lm = map_put(map_put(map_put({}, 2, "x2"), 1, "x1"), 0, "x0")
    rx_l64 = reverse(
        nth(
            0,
            xa_be_a64_emit_loadx(
                cons(sym("gpr"), 2),
                [
                    [sym("imm-type"), "i64"],
                    [sym("var"), "b"],
                    [sym("var"), "i"],
                    [sym("imm-i"), 8],
                    [sym("imm-i"), 0]
                ],
                "i64",
                rx_lm,
                rx_vm,
                mfr,
                {},
                [None, None, cmod0]
            )
        )
    )
    rx_l32 = reverse(
        nth(
            0,
            xa_be_a64_emit_loadx(
                cons(sym("gpr"), 2),
                [
                    [sym("imm-type"), "i32"],
                    [sym("var"), "b"],
                    [sym("var"), "i"],
                    [sym("imm-i"), 4],
                    [sym("imm-i"), 0]
                ],
                "i32",
                rx_lm,
                rx_vm,
                mfr,
                {},
                [None, None, cmod0]
            )
        )
    )
    rx_l1 = reverse(
        nth(
            0,
            xa_be_a64_emit_loadx(
                cons(sym("gpr"), 2),
                [
                    [sym("imm-type"), "i64"],
                    [sym("var"), "b"],
                    [sym("var"), "i"],
                    [sym("imm-i"), 1],
                    [sym("imm-i"), 0]
                ],
                "i64",
                rx_lm,
                rx_vm,
                mfr,
                {},
                [None, None, cmod0]
            )
        )
    )
    rx_lf64 = reverse(
        nth(
            0,
            xa_be_a64_emit_loadx(
                cons(sym("fpr"), 0),
                [
                    [sym("imm-type"), "f64"],
                    [sym("var"), "b"],
                    [sym("var"), "i"],
                    [sym("imm-i"), 8],
                    [sym("imm-i"), 0]
                ],
                "f64",
                rx_lm,
                rx_vm,
                mfr,
                {},
                [None, None, cmod0]
            )
        )
    )
    rx_s64 = reverse(
        nth(
            0,
            xa_be_a64_emit_storex(
                [
                    [sym("imm-type"), "i64"],
                    [sym("var"), "b"],
                    [sym("var"), "i"],
                    [sym("imm-i"), 8],
                    [sym("imm-i"), 0],
                    [sym("var"), "v"]
                ],
                {},
                rx_lm,
                rx_vm,
                mfr,
                {},
                [None, None, cmod0]
            )
        )
    )
    rx_s32 = reverse(
        nth(
            0,
            xa_be_a64_emit_storex(
                [
                    [sym("imm-type"), "i32"],
                    [sym("var"), "b"],
                    [sym("var"), "i"],
                    [sym("imm-i"), 4],
                    [sym("imm-i"), 0],
                    [sym("var"), "v"]
                ],
                {},
                rx_lm,
                rx_vm,
                mfr,
                {},
                [None, None, cmod0]
            )
        )
    )
    rx_d16 = reverse(
        nth(
            0,
            xa_be_a64_emit_loadx(
                cons(sym("gpr"), 2),
                [
                    [sym("imm-type"), "i64"],
                    [sym("var"), "b"],
                    [sym("var"), "i"],
                    [sym("imm-i"), 8],
                    [sym("imm-i"), 16]
                ],
                "i64",
                rx_lm,
                rx_vm,
                mfr,
                {},
                [None, None, cmod0]
            )
        )
    )
    rx_sc3 = reverse(
        nth(
            0,
            xa_be_a64_emit_loadx(
                cons(sym("gpr"), 2),
                [
                    [sym("imm-type"), "i64"],
                    [sym("var"), "b"],
                    [sym("var"), "i"],
                    [sym("imm-i"), 3],
                    [sym("imm-i"), 0]
                ],
                "i64",
                rx_lm,
                rx_vm,
                mfr,
                {},
                [None, None, cmod0]
            )
        )
    )
    shift_b = [sym("var"), "b"]
    shift_d = cons(sym("gpr"), 2)
    shift_5 = [sym("imm-i"), 5]
    shift_st = [None, None, cmod0]
    shift_ok = (
        al_equal(head(xa_be_a64_emit_shift("shl", "i64", shift_d, shift_b, shift_5, rx_lm, rx_vm, mfr, {}, shift_st)), [[sym("ubfm"), 2, 0, 59, 58]]) and
        (
            al_equal(head(xa_be_a64_emit_shift("shr", "i64", shift_d, shift_b, shift_5, rx_lm, rx_vm, mfr, {}, shift_st)), [[sym("ubfm"), 2, 0, 5, 63]]) and
            (
                al_equal(head(xa_be_a64_emit_shift("sar", "i64", shift_d, shift_b, shift_5, rx_lm, rx_vm, mfr, {}, shift_st)), [[sym("sbfm"), 2, 0, 5, 63]]) and
                (
                    al_equal(head(xa_be_a64_emit_shift("sar", "i8", shift_d, shift_b, shift_5, rx_lm, rx_vm, mfr, {}, shift_st)), [
                        [sym("sbfm"), 2, 2, 0, 7],
                        [sym("sbfm"), 2, 2, 5, 63],
                        [sym("sbfm"), 2, 2, 0, 7],
                        [sym("mov-rr"), 2, 0]
                    ]) and
                    al_equal(head(xa_be_a64_emit_shift(
                        "shl",
                        "i64",
                        shift_d,
                        shift_b,
                        [sym("imm-i"), 64],
                        rx_lm,
                        rx_vm,
                        mfr,
                        {},
                        shift_st
                    )), [[sym("mov-rr"), 2, 0]])
                )
            )
        )
    )
    return [
        shk_u,
        m4b_ok,
        lim_ok,
        er_nojit,
        gate_ok,
        rx_vm,
        rx_lm,
        rx_l64,
        rx_l32,
        rx_l1,
        rx_lf64,
        rx_s64,
        rx_s32,
        rx_d16,
        rx_sc3,
        shift_ok
    ]

# Check segment of `xa-be-a64-selftest`: R3 checks: combined rt APIs, 2-pass frameless leaf, cbz/cbnz + far, csel, 8B memcpy/mem...
# Evaluates bindings `rx-ok` through `r3-mod` in order and returns the list (rx-ok cbz-lbls w-cbz w-cbnz w-cbz-far bad-cbz widen-cbz rt-full-pr rt-shk-pr r3-mod) consumed by later checks.
# local
def xa_be_a64_selftest_r3_checks_combined_rt(shk_u, rx_l64, rx_l32, rx_l1, rx_lf64, rx_s64, rx_s32, rx_d16, rx_sc3):
    rx_ok = (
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
                                                                            head(xa_be_a64_check_ir_opts(
                                                                                cons([sym("lbl"), "f"], xa_append_fast(rx_s64, [[sym("ret")]])),
                                                                                None,
                                                                                0,
                                                                                True
                                                                            ))
                                                                            if al_truthy(head(xa_be_a64_check_ir_opts(
                                                                                cons([sym("lbl"), "f"], xa_append_fast(rx_l32, [[sym("ret")]])),
                                                                                None,
                                                                                0,
                                                                                True
                                                                            )))
                                                                            else None
                                                                        )
                                                                        if al_truthy(head(xa_be_a64_check_ir_opts(
                                                                            cons([sym("lbl"), "f"], xa_append_fast(rx_l64, [[sym("ret")]])),
                                                                            None,
                                                                            0,
                                                                            True
                                                                        )))
                                                                        else None
                                                                    )
                                                                    if (not al_truthy(xa_be_a64_ir_has_op_p(rx_sc3, sym("ldr-rx"))))
                                                                    else None
                                                                )
                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_d16, [sym("ldr-rx"), 2, 16, 1, 1]))
                                                                else None
                                                            )
                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_d16, [sym("add-i"), 16, 0, 16]))
                                                            else None
                                                        )
                                                        if al_num_eq(xa_list_len(rx_s32), 1)
                                                        else None
                                                    )
                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_s32, [sym("str-rw"), 2, 0, 1, 1]))
                                                    else None
                                                )
                                                if al_num_eq(xa_list_len(rx_s64), 1)
                                                else None
                                            )
                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_s64, [sym("str-rx"), 2, 0, 1, 1]))
                                            else None
                                        )
                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_lf64, [sym("ldr-rd"), 0, 0, 1, 1]))
                                        else None
                                    )
                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_l1, [sym("ldr-rx"), 2, 0, 1, 0]))
                                    else None
                                )
                                if al_num_eq(xa_be_a64_ir_count_op_loop(rx_l32, sym("sbfm"), 0), 0)
                                else None
                            )
                            if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_l32, [sym("ldrsw-rx"), 2, 0, 1, 1]))
                            else None
                        )
                        if al_num_eq(xa_list_len(rx_l64), 1)
                        else None
                    )
                    if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_l64, [sym("ldr-rx"), 2, 0, 1, 1]))
                    else None
                )
                if al_equal(xa_be_a64_inst_word([sym("str-rx"), 0, 1, 2, 0], 0, {}), 4163004448)
                else None
            )
            if al_equal(xa_be_a64_inst_word([sym("ldrsw-rx"), 0, 1, 2, 1], 0, {}), 3097655328)
            else None
        )
        if al_equal(xa_be_a64_inst_word([sym("ldr-rx"), 0, 1, 2, 1], 0, {}), 4167202848)
        else None
    )
    cbz_lbls = map_put({}, "t", cons(4194488, True))
    w_cbz = xa_be_a64_inst_word([sym("cbz"), 0, "t"], 4194480, cbz_lbls)
    w_cbnz = xa_be_a64_inst_word([sym("cbnz"), 1, "t"], 4194480, cbz_lbls)
    w_cbz_far = xa_be_a64_cbz_far_words(None, 0, "t", 4194480, cbz_lbls)
    bad_cbz = xa_be_a64_check_ir_opts([[sym("lbl"), "f"], [sym("cbz"), 31, "f"], [sym("ret")]], None, 0, True)
    widen_cbz = xa_be_a64_layout_code_fixpoint(
        [
            [sym("lbl"), "s"],
            [sym("cbz"), 0, "far"],
            [sym("zeros"), 1048580],
            [sym("lbl"), "far"],
            [sym("ret")]
        ],
        0,
        0
    )
    rt_full_pr = xa_air_rt_full_mod_and_lbl_map("aarch64")
    rt_shk_pr = xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", shk_u, None, None)
    r3_src = "(air-module r3_test (attrs privileged)\n              (func leaf_ok ((x i64) (y i64) (flag b1)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64) (flag b1))\n                  (br flag (bt) (bf)))\n                (block bt ()\n                  (= (z i64) (l.add x y))\n                  (= (c b1) (l.eq z (i 0)))\n                  (br c (bz) (bnz)))\n                (block bf ()\n                  (= (s i64) (l.select flag (i 42) (i 0)))\n                  (ret s))\n                (block bz ()\n                  (ret (i 1)))\n                (block bnz ()\n                  (ret z)))\n              (func leaf_need_frame ((x ptr) (y i64)) -> (i64)\n                (attrs (effects read) (caps))\n                (block entry ((x ptr) (y i64))\n                  (= (h i64) (l.loadx (type i64) x y (i 3) (i 0)))\n                  (= (c b1) (l.eq h (i 0)))\n                  (br c (bt) (bf)))\n                (block bt ()\n                  (ret (i 7)))\n                (block bf ()\n                  (ret h)))\n              (func leaf_mulh ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (h0 i64) (l.mulh x y))\n                  (= (h1 i64) (l.umulh x y))\n                  (= (s i64) (l.add h0 h1))\n                  (ret s)))\n              (func tbz_demo ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (m0 i64) (l.and x (i 8)))\n                  (= (c0 b1) (l.ne m0 (i 0)))\n                  (br c0 (bset) (bclr)))\n                (block bset ()\n                  (= (m1 i64) (l.and y (i 16)))\n                  (= (c1 b1) (l.eq m1 (i 0)))\n                  (br c1 (b1set) (b1clr)))\n                (block bclr ()\n                  (ret (i 0)))\n                (block b1set ()\n                  (ret (i 1)))\n                (block b1clr ()\n                  (ret (i 2))))\n              (func mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memcpy d s n)\n                  (l.memset d (i 65) n)\n                  (ret n))))"
    r3_pr = xa_air_parse_str(r3_src)
    r3_mod = (tail(r3_pr) if al_truthy(head(r3_pr)) else raise_err(("r3 parse: " + tail(r3_pr))))
    return [rx_ok, cbz_lbls, w_cbz, w_cbnz, w_cbz_far, bad_cbz, widen_cbz, rt_full_pr, rt_shk_pr, r3_mod]

# Check segment of `xa-be-a64-selftest`: R4 perf & codegen checks:
# Evaluates bindings `r3-fmap` through `sb-tr-ir` in order and returns the list (ir-leaf-ok ir-leaf-fr ir-mem lf-id-2p r4-ok r3-ok sb-tr-ir) consumed by later checks.
# local
def xa_be_a64_selftest_r4_perf_codegen_checks(lmod, cmod0, fmap, irs, ir_arith, ir_reg, mfn, tr_ir, cbz_lbls, w_cbz, w_cbnz, w_cbz_far, bad_cbz, widen_cbz, rt_full_pr, rt_shk_pr, r3_mod):
    r3_fmap = map_put(map_put(map_put(map_put(map_put({}, "mem_ops", ["xfn_mem_ops", "xclo_mem_ops", 3]), "tbz_demo", ["xfn_tbz_demo", "xclo_tbz_demo", 2]), "leaf_mulh", ["xfn_leaf_mulh", "xclo_leaf_mulh", 2]), "leaf_need_frame", ["xfn_leaf_need_frame", "xclo_leaf_need_frame", 2]), "leaf_ok", ["xfn_leaf_ok", "xclo_leaf_ok", 3])
    r3_cr = xa_be_a64_compile_mod_opts(r3_mod, r3_fmap, cmod0, None, True)
    _r3_chk = (raise_err(tail(r3_cr)) if al_truthy(xa_air_err_p(r3_cr)) else None)
    r3_irs = nth(0, tail(r3_cr))
    ir_leaf_ok = nth(0, r3_irs)
    ir_leaf_fr = nth(1, r3_irs)
    ir_leaf_mulh = nth(2, r3_irs)
    ir_tbz = nth(3, r3_irs)
    ir_mem = nth(4, r3_irs)
    lf_fn = nth(1, xa_air_mod_funcs(r3_mod))
    lf_2p = xa_be_a64_compile_fn_opts(lf_fn, r3_fmap, {}, cmod0, None, True)
    lf_id_2p = xa_cmod_xcmid(nth(1, tail(lf_2p)))
    ir_helper = nth(0, irs)
    skip_forms = [
        [sym("lbl"), "s"],
        [sym("bcond"), "eq", "e"],
        [sym("zeros"), 4096],
        [sym("lbl"), "e"],
        [sym("ret")]
    ]
    skip_lay = xa_be_a64_layout_code_fixpoint(skip_forms, 0, 0)
    w_tbz = xa_be_a64_inst_word([sym("tbz"), 0, 3, "t"], 4194480, cbz_lbls)
    w_tbnz = xa_be_a64_inst_word([sym("tbnz"), 1, 35, "t"], 4194480, cbz_lbls)
    w_tbz_far = xa_be_a64_tbz_far_words(None, 0, 3, "t", 4194480, cbz_lbls)
    bad_tbz = xa_be_a64_check_ir_opts([[sym("lbl"), "f"], [sym("tbz"), 0, 64, "f"], [sym("ret")]], None, 0, True)
    bad_numlbl = xa_be_a64_check_ir_opts([[sym("lbl"), "f"], [sym("b"), 999999], [sym("ret")]], None, 0, True)
    widen_tbz = xa_be_a64_layout_code_fixpoint(
        [
            [sym("lbl"), "s"],
            [sym("tbz"), 0, 3, "far"],
            [sym("zeros"), 32772],
            [sym("lbl"), "far"],
            [sym("ret")]
        ],
        0,
        0
    )
    lbl_new_r = xa_be_a64_new_lbl(".Ltst_", [None, None, cmod0])
    blk_lbl_r = xa_be_a64_alloc_blk_lbls(0, 2, {}, cmod0)
    xao_tbz_loc = xa_be_a64_enc_text_xao([[sym("lbl"), "fn_t"], [sym("lbl"), 12345], [sym("tbz"), 0, 3, 12345], [sym("ret")]])
    xao_tbz_ext = xa_be_a64_enc_text_xao([[sym("lbl"), "fn_e"], [sym("tbnz"), 1, 33, "ext_tgt"], [sym("ret")]])
    mh_vm = map_put(map_put(map_put({}, "b", 2), "a", 1), "d", 0)
    mh_lm = map_put(map_put(map_put({}, 2, [sym("raw-slot"), 2]), 1, [sym("raw-slot"), 1]), 0, [sym("raw-slot"), 0])
    mh_fr = [
        sym("a64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        None,
        None,
        None,
        None,
        map_put(map_put(map_put({}, 2, -32), 1, -24), 0, -16),
        -48,
        -64,
        -80,
        -96,
        96,
        {},
        None,
        {},
        None,
        0,
        0,
        {},
        None,
        {}
    ]
    mh_ctx = [fmap, {}, mh_lm, mh_vm, mh_fr, None, {}, {}, {}, None]
    mh_ins = xa_air_mk_inst([["d", "i64"]], "l.umulh", [[sym("var"), "a"], [sym("var"), "b"]], None, None, None)
    mh_ir = reverse(nth(0, xa_be_a64_lower_inst(mh_ins, 0, mfn, mh_ctx, [None, None, cmod0])))
    mir_no_hnd = xa_be_a64_build_mir(nth(0, xa_air_mod_funcs(r3_mod)), xa_air_ra_target_a64())
    mir_w_hnd = xa_be_a64_build_mir(nth(4, xa_air_mod_funcs(lmod)), xa_air_ra_target_a64())
    r4_ok = (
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
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                (
                                                                                                                                    (al_bool((not (nth(0, mir_no_hnd) is None))) and al_bool((not (nth(0, mir_w_hnd) is None))))
                                                                                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, [sym("movz"), 21, 64, 1]))
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_truthy(xa_be_a64_ir_has_op_p(ir_tbz, sym("tbz")))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_truthy(xa_be_a64_ir_has_op_p(ir_tbz, sym("tbnz")))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if (not al_truthy(xa_be_a64_ir_has_op_p(ir_tbz, sym("and-bm"))))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(xa_be_a64_ir_has_op_p(ir_helper, sym("ldp-off")))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(xa_be_a64_ir_has_op_p(ir_helper, sym("stp-off")))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_helper, [sym("str-x"), 16, 28, 224]))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_leaf_ok, [sym("str-x"), 31, 28, 224]))
                                                                                                        else None
                                                                                                    )
                                                                                                    if (not al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, [sym("stur-x"), 11, 29, -48])))
                                                                                                    else None
                                                                                                )
                                                                                                if al_num_eq(xa_list_len(mh_ir), 4)
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, [sym("stur-x"), 16, 29, -16]))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, [sym("umulh"), 16, 16, 17]))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, [sym("ldur-x"), 17, 29, -32]))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, [sym("ldur-x"), 16, 29, -24]))
                                                                                else None
                                                                            )
                                                                            if (not al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("stur-x"))))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("umulh")))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("smulh")))
                                                                    else None
                                                                )
                                                                if (not al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("stp-pre"))))
                                                                else None
                                                            )
                                                            if al_truthy(xa_be_a64_ir_has_op_p(nth(2, widen_tbz), sym("tbz-far")))
                                                            else None
                                                        )
                                                        if al_num_eq(tail(w_tbz_far), 335544321)
                                                        else None
                                                    )
                                                    if al_num_eq(head(w_tbz_far), 924319808)
                                                    else None
                                                )
                                                if al_num_eq(w_tbnz, 3071803457)
                                                else None
                                            )
                                            if al_num_eq(w_tbz, 907542592)
                                            else None
                                        )
                                        if (head(bad_numlbl) is None)
                                        else None
                                    )
                                    if (head(bad_tbz) is None)
                                    else None
                                )
                                if al_equal(nth(3, xao_tbz_ext), [["TEXT_REL_A64_JUMP26", 4, "ext_tgt"]])
                                else None
                            )
                            if (nth(3, xao_tbz_loc) is None)
                            else None
                        )
                        if al_equal(nth(2, xao_tbz_loc), [cons("fn_t", 0)])
                        else None
                    )
                    if numberp(head(blk_lbl_r).get(1))
                    else None
                )
                if numberp(head(blk_lbl_r).get(0))
                else None
            )
            if numberp(head(lbl_new_r))
            else None
        )
        if al_eq(nth(2, skip_lay), skip_forms)
        else None
    )
    r3_ok = (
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
                                                                                                                                                            al_bool((not al_truthy(xa_be_a64_rt_nogc_p("rt_fbip_f64_vec_axpy_u")))) and
                                                                                                                                                            (
                                                                                                                                                                al_bool((not al_truthy(xa_be_a64_rt_nogc_p("rt_b_int")))) and
                                                                                                                                                                (
                                                                                                                                                                    al_bool((not al_truthy(xa_be_a64_rt_nogc_p("rt_b_f64_to_int")))) and
                                                                                                                                                                    (
                                                                                                                                                                        al_bool((not al_truthy(xa_be_a64_rt_nogc_p("rt_b_string_to_number")))) and
                                                                                                                                                                        (
                                                                                                                                                                            al_bool((not al_truthy(xa_be_a64_rt_nogc_p("rt_b_string_ref")))) and
                                                                                                                                                                            al_bool((not al_truthy(xa_be_a64_rt_nogc_p("rt_b_elt"))))
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                        if al_truthy(xa_be_a64_rt_nogc_p("rt_b_f64_vec_sum_u"))
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(xa_be_a64_rt_nogc_p("rt_b_f64_vec_dot_u"))
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(xa_be_a64_rt_nogc_p("rt_ffi_read_leb128_to"))
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_truthy(xa_be_a64_rt_nogc_p("rt_ffi_read_i64_fx"))
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if al_truthy(xa_be_a64_rt_nogc_p("rt_ryu_ent_mv"))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_truthy(xa_be_a64_rt_nogc_p("rt_el_core"))
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_truthy(xa_be_a64_rt_nogc_p("rt_big_cmp_abs"))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_truthy(xa_be_a64_rt_nogc_p("rt_f64_both"))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_truthy(xa_be_a64_rt_nogc_p("rt_b_nth"))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(xa_be_a64_rt_nogc_p("rt_b_num_eq"))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(xa_be_a64_rt_nogc_p("rt_b_ge"))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(xa_be_a64_rt_nogc_p("rt_b_le"))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(xa_be_a64_rt_nogc_p("rt_b_gt"))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(xa_be_a64_rt_nogc_p("rt_b_lt"))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("str-b")))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("ldr-b")))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("subs-i")))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("cbz")))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("str-x")))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("ldr-x")))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_leaf_ok, [sym("csel"), 0, 16, 31, "ne"]))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("csel")))
                                                                    else None
                                                                )
                                                                if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("csel")))
                                                                else None
                                                            )
                                                            if al_truthy(al_or(
                                                                xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("cbz")),
                                                                lambda: xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("cbnz"))
                                                            ))
                                                            else None
                                                        )
                                                        if al_num_eq(lf_id_2p, (xa_cmod_xcmid(cmod0) + 3))
                                                        else None
                                                    )
                                                    if al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_fr, sym("stp-pre")))
                                                    else None
                                                )
                                                if (not al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("stp-pre"))))
                                                else None
                                            )
                                            if (not al_truthy(xa_be_a64_ir_has_op_p(ir_reg, sym("stp-pre"))))
                                            else None
                                        )
                                        if ("rt_gc_entry" in tail(rt_shk_pr))
                                        else None
                                    )
                                    if (not (xa_air_rt_find_fn(xa_air_mod_funcs(head(rt_shk_pr)), "rt_b_cons") is None))
                                    else None
                                )
                                if ("rt_call_clo_vec" in tail(rt_full_pr))
                                else None
                            )
                            if al_truthy(xa_be_a64_ir_has_op_p(nth(2, widen_cbz), sym("cbz-far")))
                            else None
                        )
                        if (head(bad_cbz) is None)
                        else None
                    )
                    if al_num_eq(tail(w_cbz_far), 335544321)
                    else None
                )
                if al_num_eq(head(w_cbz_far), 3036676160)
                else None
            )
            if al_num_eq(w_cbnz, 3036676161)
            else None
        )
        if al_num_eq(w_cbz, 3019898944)
        else None
    )
    sb_tr_ir = xa_be_a64_tramp_sb_ir()
    return [ir_leaf_ok, ir_leaf_fr, ir_mem, lf_id_2p, r4_ok, r3_ok, sb_tr_ir]

# Runs bindings `peep-in` through `r5-irs` of `xa-be-a64-selftest` in order and returns the list (peep-out sd16-ir ovf-add-r addc-neg-r fma-ir r5-mod r5-irs) consumed by later checks.
# local
def xa_be_a64_selftest_r5_irs(cmod0, mfr, rx_vm, rx_lm):
    peep_in = [
        [sym("lbl"), "fn"],
        [sym("mov-rr"), 0, 0],
        [sym("add-i"), 1, 1, 0],
        [sym("sub-i"), 2, 2, 0],
        [sym("b"), 10],
        [sym("lbl"), 10],
        [sym("stur-x"), 2, 29, -16],
        [sym("ldur-x"), 3, 29, -16],
        [sym("mov-rr"), 3, 2],
        [sym("mov-rr"), 2, 3],
        [sym("stur-x"), 4, 29, -24],
        [sym("ldur-x"), 4, 29, -24],
        [sym("stur-x"), 31, 29, -16],
        [sym("ldur-x"), 0, 29, -16],
        [sym("ret")]
    ]
    peep_out = xa_be_a64_peephole(peep_in)
    sd16_ir = reverse(
        nth(
            0,
            xa_be_a64_emit_storex(
                [
                    [sym("imm-type"), "i64"],
                    [sym("var"), "b"],
                    [sym("var"), "i"],
                    [sym("imm-i"), 8],
                    [sym("imm-i"), 16],
                    [sym("var"), "v"]
                ],
                {},
                rx_lm,
                rx_vm,
                mfr,
                {},
                [None, None, cmod0]
            )
        )
    )
    ovf_add_r = xa_be_a64_emit_alu_ovf_core(
        sym("add-ovf"),
        cons(sym("gpr"), 0),
        None,
        None,
        [sym("var"), "b"],
        [sym("imm-i"), 42],
        rx_lm,
        rx_vm,
        mfr,
        {},
        [None, None, cmod0]
    )
    addc_neg_r = xa_be_a64_emit_alu_ovf_core(
        sym("add-c"),
        cons(sym("gpr"), 0),
        None,
        None,
        [sym("var"), "b"],
        [sym("imm-i"), -1],
        rx_lm,
        rx_vm,
        mfr,
        {},
        [None, None, cmod0]
    )
    fma_vm = map_put(map_put(map_put(map_put({}, "c", 3), "b", 2), "a", 1), "d", 0)
    fma_lm = map_put(map_put(map_put(map_put({}, 3, [sym("raw-slot"), 0]), 2, "d2"), 1, "d1"), 0, "d0")
    fma_ir = reverse(
        nth(
            0,
            xa_be_a64_emit_fma(
                cons(sym("gpr"), -1),
                "f64",
                [sym("var"), "a"],
                [sym("var"), "b"],
                [sym("var"), "c"],
                fma_lm,
                fma_vm,
                mfr,
                {},
                [None, None, cmod0]
            )
        )
    )
    r5_src = "(air-module r5_mod (attrs privileged)\n              (func r5_tst ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (m i64) (l.and x (i 255)))\n                  (= (c b1) (l.eq m (i 0)))\n                  (br c (bz) (bnz)))\n                (block bz () (ret (i 1)))\n                (block bnz () (ret (i 2))))\n              (func r5_mcp24 ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 24))\n                  (ret (i 24))))\n              (func r5_mcp_big ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 1152921504606846976))\n                  (ret (i 0))))\n              (func r5_f64str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_trap_leaf ((x val)) -> (val)\n                (attrs (effects trap noreturn) (caps))\n                (block entry ((x val))\n                  (= (ok b1) (l.eq (i 1) (i 0)))\n                  (br ok (bok) (btp)))\n                (block bok () (ret x))\n                (block btp () (attrs cold) (trap (sym i64) x))))"
    r5_pr = xa_air_parse_str(r5_src)
    r5_mod = (tail(r5_pr) if al_truthy(head(r5_pr)) else raise_err(("r5 parse: " + tail(r5_pr))))
    r5_fmap = map_put(map_put(map_put(map_put(map_put({}, "r5_trap_leaf", ["xfn_r5_trap_leaf", "xclo_r5_trap_leaf", 1]), "r5_f64str", ["xfn_r5_f64str", "xclo_r5_f64str", 1]), "r5_mcp_big", ["xfn_r5_mcp_big", "xclo_r5_mcp_big", 2]), "r5_mcp24", ["xfn_r5_mcp24", "xclo_r5_mcp24", 2]), "r5_tst", ["xfn_r5_tst", "xclo_r5_tst", 1])
    r5_cr = xa_be_a64_compile_mod_opts(r5_mod, r5_fmap, cmod0, None, True)
    _r5_chk = (raise_err(tail(r5_cr)) if al_truthy(xa_air_err_p(r5_cr)) else None)
    r5_irs = nth(0, tail(r5_cr))
    return [peep_out, sd16_ir, ovf_add_r, addc_neg_r, fma_ir, r5_mod, r5_irs]

# Check segment of `xa-be-a64-selftest`: The packed writer leaves no zero padding between the code and data segments.
# Evaluates bindings `ir-r5-mcp` through `r5-ok` in order and returns `r5-ok`.
# local
def xa_be_a64_selftest_r5_ok(cmod0, er_nojit, sb_tr_ir, ir_clo, abi_f64str, bm0, imm_bm0, peep_out, sd16_ir, ovf_add_r, addc_neg_r, fma_ir, r5_mod, r5_irs, ir_r5_tst):
    ir_r5_mcp = nth(1, r5_irs)
    ir_r5_mcp_big = nth(2, r5_irs)
    ir_r5_f64 = nth(3, r5_irs)
    ir_r5_trap = nth(4, r5_irs)
    shk_f64 = xa_be_a64_shake_rt_fns(r5_mod, xa_air_rt_full_mod("aarch64"), None)
    r1_src = "(air-module a64_r1_fixes\n              (func r1_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1)))\n              (func r1_udiv8 ((a i8) (b i8)) -> (i8)\n                (attrs (effects trap) (caps))\n                (block entry ((a i8) (b i8))\n                  (= (q i8) (l.udiv a b))\n                  (ret q)))\n              (func r1_urem16 ((a i16) (b i16)) -> (i16)\n                (attrs (effects trap) (caps))\n                (block entry ((a i16) (b i16))\n                  (= (r i16) (l.urem a b))\n                  (ret r)))\n              (func r1_udiv32 ((a i32) (b i32)) -> (i32)\n                (attrs (effects trap) (caps))\n                (block entry ((a i32) (b i32))\n                  (= (q i32) (l.udiv a b))\n                  (ret q))))"
    r1_pr = xa_air_parse_str(r1_src)
    r1_mod = (tail(r1_pr) if al_truthy(head(r1_pr)) else raise_err(("r1 parse: " + tail(r1_pr))))
    r1_fmap = map_put(map_put(map_put(map_put({}, "r1_udiv32", ["xfn_r1_udiv32", "xclo_r1_udiv32", 2]), "r1_urem16", ["xfn_r1_urem16", "xclo_r1_urem16", 2]), "r1_udiv8", ["xfn_r1_udiv8", "xclo_r1_udiv8", 2]), "r1_cret", ["xfn_r1_cret", "xclo_r1_cret", 2])
    r1_cr = xa_be_a64_compile_mod_opts(r1_mod, r1_fmap, cmod0, None, True)
    _r1_chk = (raise_err(tail(r1_cr)) if al_truthy(xa_air_err_p(r1_cr)) else None)
    r1_irs = nth(0, tail(r1_cr))
    ir_r1_cr = nth(0, r1_irs)
    ir_r1_u8 = nth(1, r1_irs)
    ir_r1_r16 = nth(2, r1_irs)
    ir_r1_u32 = nth(3, r1_irs)
    r1_auw_idx = xa_be_a64_ir_index_exact(ir_r1_cr, [sym("bl"), "rt_arena_unwind_to"], 0)
    r1_mvc_idx = xa_be_a64_ir_index_exact(ir_r1_cr, [sym("str-x"), 16, 28, 216], 0)
    r1_mvm_idx = xa_be_a64_ir_index_exact(ir_r1_cr, [sym("str-x"), 16, 28, 224], 0)
    wb_only_pr = xa_air_parse_str("(air-module wb_only_a64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))")
    wb_only_mod = (
        tail(wb_only_pr)
        if al_truthy(head(wb_only_pr))
        else raise_err(("wb parse: " + tail(wb_only_pr)))
    )
    wb_only_refs = xa_be_a64_shake_scan_mod_fns(xa_air_mod_funcs(wb_only_mod), None)
    r1_ok = (
        (
            (
                (
                    (
                        al_bool((xa_be_a64_ir_index_op(ir_r1_u8, sym("udiv"), 0) >= 0)) and
                        (
                            al_bool((xa_be_a64_ir_index_op(ir_r1_u8, sym("udiv"), 0) < xa_be_a64_ir_index_op(ir_r1_u8, sym("sbfm"), 0))) and
                            (
                                al_bool((xa_be_a64_ir_index_op(ir_r1_r16, sym("msub"), 0) >= 0)) and
                                (
                                    al_bool((xa_be_a64_ir_index_op(ir_r1_r16, sym("msub"), 0) < xa_be_a64_ir_index_op(ir_r1_r16, sym("sbfm"), 0))) and
                                    (
                                        al_bool((xa_be_a64_ir_index_op(ir_r1_u32, sym("udiv"), 0) >= 0)) and
                                        al_bool((xa_be_a64_ir_index_op(ir_r1_u32, sym("udiv"), 0) < xa_be_a64_ir_index_op(ir_r1_u32, sym("sbfm"), 0)))
                                    )
                                )
                            )
                        )
                    )
                    if al_truthy(xa_be_a64_in_list_p("rt_rem_slot", wb_only_refs))
                    else None
                )
                if (r1_auw_idx < r1_mvm_idx)
                else None
            )
            if (r1_auw_idx < r1_mvc_idx)
            else None
        )
        if (r1_auw_idx >= 0)
        else None
    )
    btbl_a64 = xa_be_a64_x86data_to_a64_loop([[0, "xa_exports_table"], [46, 0], [46, 1112817986], [46, 0]], None)
    pk_sst = xa_be_a64_stream_add_fn_ir(
        [
            [sym("lbl"), "_start"],
            [sym("lbl"), 1],
            [sym("adr-lbl"), 0, "msg"],
            [sym("cbz"), 0, 1],
            [sym("bcond"), "eq", "ext_miss"],
            [sym("movz"), 8, 93, 0],
            [sym("svc"), 0]
        ],
        0,
        xa_be_a64_stream_new(0, None)
    )
    pk_ch0 = xa_be_a64_stream_finish_chunk(pk_sst)
    pk_ch1 = xa_be_a64_stream_finish_chunk(
        xa_be_a64_stream_add_fn_ir(
            [[sym("lbl"), "ext_miss"], [sym("ret")]],
            0,
            xa_be_a64_stream_new(0, None)
        )
    )
    pk_elf = xa_be_a64_par_merge_packed(
        [pk_ch0, pk_ch1],
        [[sym("lbl"), "msg"], [sym("bytes"), "ok"], [sym("zeros"), 6]],
        0
    )
    r5_ok = (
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
                                                                                                                                                                                        (
                                                                                                                                                                                            (
                                                                                                                                                                                                (
                                                                                                                                                                                                    ((r1_ok if (head(pk_elf) < 65536) else None) if (head(pk_elf) > 176) else None)
                                                                                                                                                                                                    if al_equal(nth(2, btbl_a64), [sym("u64"), 1112817986])
                                                                                                                                                                                                    else None
                                                                                                                                                                                                )
                                                                                                                                                                                                if (not (xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_bt_scan_tbl") is None))
                                                                                                                                                                                                else None
                                                                                                                                                                                            )
                                                                                                                                                                                            if (not (xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_bt_scan_any") is None))
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if (not (xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_print_backtrace") is None))
                                                                                                                                                                                        else None
                                                                                                                                                                                    )
                                                                                                                                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, [sym("brk"), 0]))
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, [sym("bl"), "rt_err_i64_val"]))
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, [sym("mov-rr"), 29, 31]))
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, [sym("stp-pre"), 29, 30, 31, -2]))
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_f64, [sym("bl"), "rt_f64_to_str_raw"]))
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp_big, sym("cmp-i")))
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if (not al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("cmp-i"))))
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("str-x")))
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("ldr-x")))
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("stp-off")))
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("ldp-off")))
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if (not al_truthy(xa_be_a64_ir_has_op_p(ir_r5_tst, sym("and-bm"))))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_tst, sym("tst-bm")))
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(fma_ir, [sym("fmadd-d"), 30, 1, 2, 30]))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if (not al_truthy(xa_be_a64_ir_has_op_p(fma_ir, sym("stur-d"))))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if (not al_truthy(xa_be_a64_ir_has_op_p(reverse(nth(0, tail(addc_neg_r))), sym("subs-i"))))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(xa_be_a64_ir_has_op_p(reverse(nth(0, tail(ovf_add_r))), sym("adds-i")))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(sd16_ir, [sym("str-rx"), 2, 16, 1, 1]))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(sd16_ir, [sym("add-i"), 16, 0, 16]))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("ldur-x"), 0, 29, -16]))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("stur-x"), 31, 29, -16]))
                                                                                                    else None
                                                                                                )
                                                                                                if (not al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("ldur-x"), 4, 29, -24])))
                                                                                                else None
                                                                                            )
                                                                                            if (not al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("b"), 10])))
                                                                                            else None
                                                                                        )
                                                                                        if (not al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("add-i"), 1, 1, 0])))
                                                                                        else None
                                                                                    )
                                                                                    if (not al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("mov-rr"), 2, 3])))
                                                                                    else None
                                                                                )
                                                                                if (not al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("mov-rr"), 0, 0])))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("mov-rr"), 3, 2]))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xa_be_a64_ir_has_op_p(imm_bm0, sym("orr-bm0")))
                                                                        else None
                                                                    )
                                                                    if al_num_eq(xa_list_len(imm_bm0), 1)
                                                                    else None
                                                                )
                                                                if al_num_eq(nth(0, bm0), 0)
                                                                else None
                                                            )
                                                            if (not (bm0 is None))
                                                            else None
                                                        )
                                                        if al_equal(xa_be_a64_inst_word([sym("madd"), 0, 1, 2, 3], 0, {}), 2600602656)
                                                        else None
                                                    )
                                                    if (not (xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_ryu_format") is None))
                                                    else None
                                                )
                                                if (not (xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_f64_to_str_raw") is None))
                                                else None
                                            )
                                            if al_equal(nth(3, abi_f64str), True)
                                            else None
                                        )
                                        if (nth(2, abi_f64str) is None)
                                        else None
                                    )
                                    if al_equal(nth(1, abi_f64str), 1)
                                    else None
                                )
                                if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_clo, [sym("bl"), "rt_call_clo"]))
                                else None
                            )
                            if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_clo, [sym("blr"), 16]))
                            else None
                        )
                        if al_truthy(xa_be_a64_in_list_p("rt_arena_unwind_to_depth", er_nojit))
                        else None
                    )
                    if (not al_truthy(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, [sym("bl"), "rt_arena_unwind_to"])))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, [sym("bl"), "rt_arena_unwind_to_depth"]))
                else None
            )
            if al_truthy(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, [sym("ldur-x"), 0, 29, -240]))
            else None
        )
        if al_truthy(xa_be_a64_packed_far_unconditional_selftest())
        else None
    )
    return r5_ok

# Check segment of `xa-be-a64-selftest`: Adversarial audit regressions (bjoin live-edge fusion, cmp-i 0 flag lookahead)
# Evaluates bindings `bj-pr` through `adv-ok` in order and returns the list (r15-ok adv-ok) consumed by later checks.
# local
def xa_be_a64_selftest_adversarial_audit_regressions_bjoin(cmod0, sb_tr_ir):
    bj_pr = xa_air_parse_str("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))")
    bj_mod = (tail(bj_pr) if al_truthy(head(bj_pr)) else raise_err(("a64 bj parse: " + tail(bj_pr))))
    bj_fmap = map_put({}, "bj_bug", ["xfn_bj_bug", "xclo_bj_bug", 2])
    bj_cr = xa_be_a64_compile_mod_opts(bj_mod, bj_fmap, cmod0, None, True)
    bj_ir = (None if al_truthy(xa_air_err_p(bj_cr)) else nth(0, nth(0, tail(bj_cr))))
    fl_peep = xa_be_a64_peephole(
        [
            [sym("cmp-i"), 0, 0],
            [sym("bcond"), "eq", 10],
            [sym("mov-rr"), 2, 3],
            [sym("csel"), 2, 1, 0, "eq"],
            [sym("lbl"), 10]
        ]
    )
    bigf_pr = xa_air_parse_str("(air-module bigf_mod (attrs privileged)\n                       (func bigf_alloca ((x i64)) -> (i64)\n                         (attrs (effects read write) (caps))\n                         (block entry ((x i64))\n                           (= (buf ptr) (l.alloca (i 8192)))\n                           (l.store (type i64) buf (i 0) x)\n                           (= (v i64) (l.load (type i64) buf (i 0)))\n                           (ret v))))")
    bigf_mod = (tail(bigf_pr) if al_truthy(head(bigf_pr)) else raise_err(("a64 bigf parse: " + tail(bigf_pr))))
    bigf_fmap = map_put({}, "bigf_alloca", ["xfn_bigf_alloca", "xclo_bigf_alloca", 1])
    bigf_cr = xa_be_a64_compile_mod_opts(bigf_mod, bigf_fmap, cmod0, None, True)
    bigf_ir = (None if al_truthy(xa_air_err_p(bigf_cr)) else nth(0, nth(0, tail(bigf_cr))))
    try_tr_ir = xa_be_a64_tramp_try_ir()
    bad_sg_fast = xa_be_a64_check_ir_full(
        [
            [sym("lbl"), "f"],
            [sym("ldr-x"), 16, 28, 504],
            [sym("cmp-sp"), 31, 16],
            [sym("bcond"), "ls", "rt_sb_stack_err"],
            [sym("ret")]
        ],
        None,
        0,
        None,
        8208
    )
    bad_sg_small = xa_be_a64_check_ir_full(
        [
            [sym("lbl"), "f"],
            [sym("ldr-x"), 16, 28, 504],
            [sym("cbz"), 16, ".Lsg_0"],
            [sym("movz"), 17, 4112, 0],
            [sym("adds-r"), 16, 16, 17],
            [sym("bcond"), "cs", "rt_sb_stack_err"],
            [sym("cmp-sp"), 31, 16],
            [sym("bcond"), "ls", "rt_sb_stack_err"],
            [sym("lbl"), ".Lsg_0"],
            [sym("ret")]
        ],
        None,
        0,
        None,
        8208
    )
    bad_sg_skip = xa_be_a64_check_ir_full(
        [
            [sym("lbl"), "f"],
            [sym("ldr-x"), 16, 28, 504],
            [sym("cbz"), 16, ".Lwrong"],
            [sym("movz"), 17, 8208, 0],
            [sym("adds-r"), 16, 16, 17],
            [sym("bcond"), "cs", "rt_sb_stack_err"],
            [sym("cmp-sp"), 31, 16],
            [sym("bcond"), "ls", "rt_sb_stack_err"],
            [sym("lbl"), ".Lsg_0"],
            [sym("ret")]
        ],
        None,
        0,
        None,
        8208
    )
    ok_sg_big = xa_be_a64_check_ir_full(
        [
            [sym("lbl"), "f"],
            [sym("ldr-x"), 16, 28, 504],
            [sym("cbz"), 16, ".Lsg_0"],
            [sym("movz"), 17, 8208, 0],
            [sym("adds-r"), 16, 16, 17],
            [sym("bcond"), "cs", "rt_sb_stack_err"],
            [sym("cmp-sp"), 31, 16],
            [sym("bcond"), "ls", "rt_sb_stack_err"],
            [sym("lbl"), ".Lsg_0"],
            [sym("ret")]
        ],
        None,
        0,
        None,
        8208
    )
    r15_ok = (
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
                                                    (head(ok_sg_big) if (head(bad_sg_skip) is None) else None)
                                                    if (head(bad_sg_small) is None)
                                                    else None
                                                )
                                                if (head(bad_sg_fast) is None)
                                                else None
                                            )
                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(bigf_ir, [sym("bcond"), "ls", "rt_sb_stack_err"]))
                                            else None
                                        )
                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(bigf_ir, [sym("cmp-sp"), 31, 16]))
                                        else None
                                    )
                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(bigf_ir, [sym("bcond"), "cs", "rt_sb_stack_err"]))
                                    else None
                                )
                                if al_truthy(xa_be_a64_ir_has_exact_op_p(bigf_ir, [sym("adds-r"), 16, 16, 17]))
                                else None
                            )
                            if (not al_truthy(xa_air_err_p(bigf_cr)))
                            else None
                        )
                        if al_truthy(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, [sym("add-i12"), 11, 28, 17]))
                        else None
                    )
                    if al_truthy(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, [sym("add-i"), 10, 10, 1088]))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, [sym("add-i12"), 10, 28, 16]))
                else None
            )
            if al_truthy(xa_be_a64_pad_reloads_roots_p(sb_tr_ir, "rt_sb_catch_a64"))
            else None
        )
        if al_truthy(xa_be_a64_pad_reloads_roots_p(try_tr_ir, "rt_try_catch"))
        else None
    )
    adv_ok = (
        (
            (r15_ok if al_truthy(xa_be_a64_ir_has_exact_op_p(fl_peep, [sym("cmp-i"), 0, 0])) else None)
            if al_truthy(xa_be_a64_ir_has_op_p(bj_ir, sym("cset")))
            else None
        )
        if (not al_truthy(xa_air_err_p(bj_cr)))
        else None
    )
    return [r15_ok, adv_ok]

# Counts of the 64-bit rotates `(ror-i64 rd rn k)` in an AArch64 IR list, in order.
# local
def xa_be_a64_st_ror64_cnts(ir, acc):
    if (ir is None):
        return reverse(acc)
    elif (pairp(head(ir)) and al_eq(head(head(ir)), sym("ror-i64"))):
        return xa_be_a64_st_ror64_cnts(tail(ir), cons(nth(3, head(ir)), acc))
    else:
        return xa_be_a64_st_ror64_cnts(tail(ir), acc)

# The rotate idiom of `xa-be-x64-rot-selftest-src` lowers to one `ror xd, xn, #(64-k)` (EXTR, full and fast RA)
# and the near misses (BigInt shift counts included, Neon 98cef53d MEDIUM-1) get none; the EXTR words match GNU
# objdump and clang for sample registers and counts.
def xa_be_a64_rotate_selftest():
    pr = xa_air_parse_str(xa_be_x64_rot_selftest_src())
    full = (
        xa_be_a64_compile_mod_opts(tail(pr), {}, xa_cmod_new(), None, True)
        if al_truthy(head(pr))
        else xa_air_err("rot parse")
    )
    fast = (
        xa_be_a64_compile_mod_opts(tail(pr), {}, xa_cmod_new(), True, True)
        if al_truthy(head(pr))
        else xa_air_err("rot parse")
    )
    fi = (None if al_truthy(xa_air_err_p(full)) else nth(0, tail(full)))
    ai = (None if al_truthy(xa_air_err_p(fast)) else nth(0, tail(fast)))
    if ((not al_truthy(xa_air_err_p(full))) and
        (not al_truthy(xa_air_err_p(fast))) and
        al_equal(xa_be_a64_st_ror64_cnts(nth(0, fi), None), [33]) and
        al_equal(xa_be_a64_st_ror64_cnts(nth(1, fi), None), [1]) and
        al_equal(xa_be_a64_st_ror64_cnts(nth(2, fi), None), [57]) and
        al_equal(xa_be_a64_st_ror64_cnts(nth(0, ai), None), [33]) and
        al_equal(xa_be_a64_st_ror64_cnts(nth(2, ai), None), [57]) and
        (xa_be_a64_st_ror64_cnts(nth(3, fi), None) is None) and
        (xa_be_a64_st_ror64_cnts(nth(4, fi), None) is None) and
        (xa_be_a64_st_ror64_cnts(nth(5, fi), None) is None) and
        (xa_be_a64_st_ror64_cnts(nth(6, fi), None) is None) and
        (xa_be_a64_st_ror64_cnts(nth(7, fi), None) is None) and
        (xa_be_a64_st_ror64_cnts(nth(8, fi), None) is None) and
        (xa_be_a64_st_ror64_cnts(nth(9, fi), None) is None) and
        (xa_be_a64_st_ror64_cnts(nth(8, ai), None) is None) and
        (xa_be_a64_st_ror64_cnts(nth(9, ai), None) is None) and
        al_num_eq(xa_be_a64_inst_word([sym("ror-i64"), 0, 1, 33], 0, None), 2478933024) and
        al_num_eq(xa_be_a64_inst_word([sym("ror-i64"), 28, 28, 1], 0, None), 2480670620) and
        al_num_eq(xa_be_a64_inst_word([sym("ror-i64"), 5, 30, 63], 0, None), 2480865221) and
        al_num_eq(xa_be_a64_inst_word([sym("ror-i64"), 17, 16, 32], 0, None), 2479915537)):
        return True
    else:
        raise RuntimeError("a64 selftest: 64-bit rotate idiom (ror/EXTR) regression")

# Count non-x29/non-x28 64-bit loads (`ldr-x`/`ldur-x`) or stores (`str-x`/`stur-x`) in an AArch64 IR list.
# local
def xa_be_a64_st_nonfp_mem_cnt(ir, store_p, n):
    if (ir is None):
        return n
    else:
        ins = head(ir)
        op = head(ins)
        rn = (nth(2, ins) if (pairp(tail(ins)) and pairp(tail(tail(ins)))) else -1)
        hit = (
            (al_bool((not al_equal(rn, 29))) and al_bool((not al_equal(rn, 28))))
            if al_truthy((
                (al_eq(op, sym("str-x")) or al_eq(op, sym("stur-x")))
                if al_truthy(store_p)
                else (al_eq(op, sym("ldr-x")) or al_eq(op, sym("ldur-x")))
            ))
            else None
        )
        return xa_be_a64_st_nonfp_mem_cnt(tail(ir), store_p, (al_wrap((n + 1)) if al_truthy(hit) else n))

# Verify AArch64 lowering, non-pairing volatile guard, and barrier encodings for MMIO ops and hardware I/O fences.
def xa_be_a64_mmio_selftest():
    pr = xa_air_parse_str(xa_be_x64_mmio_selftest_src())
    full = (
        xa_be_a64_compile_mod_opts(tail(pr), {}, xa_cmod_new(), None, True)
        if al_truthy(head(pr))
        else xa_air_err("mmio parse")
    )
    fast = (
        xa_be_a64_compile_mod_opts(tail(pr), {}, xa_cmod_new(), True, True)
        if al_truthy(head(pr))
        else xa_air_err("mmio parse")
    )
    fi = (None if al_truthy(xa_air_err_p(full)) else nth(0, tail(full)))
    ai = (None if al_truthy(xa_air_err_p(fast)) else nth(0, tail(fast)))
    rw32 = (None if (fi is None) else nth(0, fi))
    rw64 = (None if (fi is None) else nth(1, fi))
    pair64 = (None if (fi is None) else nth(2, fi))
    leg = (None if (fi is None) else nth(3, fi))
    rw32_f = (None if (ai is None) else nth(0, ai))
    rw64_f = (None if (ai is None) else nth(1, ai))
    if ((not al_truthy(xa_air_err_p(full))) and
        (not al_truthy(xa_air_err_p(fast))) and
        (al_truthy(xa_be_a64_ir_has_op_p(rw32, sym("str-w"))) or
            al_truthy(xa_be_a64_ir_has_op_p(rw32, sym("stur-w")))) and
        (al_truthy(xa_be_a64_ir_has_op_p(rw32, sym("ldr-w"))) or
            al_truthy(xa_be_a64_ir_has_op_p(rw32, sym("ldur-w")))) and
        al_truthy(xa_be_a64_ir_has_op_p(rw32, sym("dmb-osh"))) and
        al_truthy(xa_be_a64_ir_has_op_p(rw32, sym("dmb-oshld"))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(rw32, sym("dmb-ish")))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(rw32, sym("dmb-ishld")))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(rw32, sym("dsb-sy")))) and
        al_truthy(xa_be_a64_ir_has_op_p(rw32_f, sym("dmb-osh"))) and
        al_truthy(xa_be_a64_ir_has_op_p(rw32_f, sym("dmb-oshld"))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(rw32_f, sym("dmb-ish")))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(rw32_f, sym("dmb-ishld")))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(rw32_f, sym("dsb-sy")))) and
        al_truthy(xa_be_a64_ir_has_op_p(rw64, sym("dsb-sy"))) and
        al_truthy(xa_be_a64_ir_has_op_p(rw64_f, sym("dsb-sy"))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(rw64, sym("dmb-osh")))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(rw64, sym("dmb-oshld")))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(rw64, sym("dmb-ish")))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(rw64, sym("dmb-ishld")))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(rw64, sym("stp-off")))) and
        al_num_eq(xa_be_a64_st_nonfp_mem_cnt(rw64, True, 0), 2) and
        al_num_eq(xa_be_a64_st_nonfp_mem_cnt(rw64, None, 0), 2) and
        (not al_truthy(xa_be_a64_ir_has_op_p(pair64, sym("ldp-off")))) and
        al_num_eq(xa_be_a64_st_nonfp_mem_cnt(pair64, None, 0), 2) and
        al_truthy(xa_be_a64_ir_has_op_p(leg, sym("dmb-ish"))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(leg, sym("dmb-osh")))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(leg, sym("dmb-oshld")))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(leg, sym("dmb-ishld")))) and
        (not al_truthy(xa_be_a64_ir_has_op_p(leg, sym("dsb-sy")))) and
        al_truthy(xa_be_a64_rcs_known_op_p(sym("dmb-oshld"))) and
        al_truthy(xa_be_a64_rcs_known_op_p(sym("dmb-osh"))) and
        (xa_be_a64_chk_one_inst([sym("dmb-oshld")], 0, None) is None) and
        (xa_be_a64_chk_one_inst([sym("dmb-osh")], 0, None) is None) and
        (xa_be_a64_chk_one_inst([sym("dsb-sy")], 0, None) is None) and
        al_num_eq(xa_be_a64_inst_word([sym("dmb-oshld")], 0, None), 3573756351) and
        al_num_eq(xa_be_a64_inst_word([sym("dmb-osh")], 0, None), 3573756863) and
        al_num_eq(xa_be_a64_inst_word([sym("dmb-ishld")], 0, None), 3573758399) and
        al_num_eq(xa_be_a64_inst_word([sym("dmb-ish")], 0, None), 3573758911) and
        al_num_eq(xa_be_a64_inst_word([sym("dsb-sy")], 0, None), 3573759903)):
        return True
    else:
        raise RuntimeError("a64 selftest: MMIO volatile load/store and hardware I/O fence regression")

# AIR-L fixture of one function `nm` whose cold block holds the call instruction text `call` (defining `r`), with
# `x` and `y` live across it; `blk-attr` is the cold block's attribute text (`cold`, or `handler` for the negative).
def xa_be_a64_w13a_fn_src(nm, call, blk_attr):
    return ("(func " + (nm + (" ((x val) (y val) (n i64)) -> (val) (attrs (effects read write alloc move hp trap div)) " + ("(block entry ((x val) (y val) (n i64)) (= (c b1) (l.eq n (i 0))) (br c slow fast)) " + ("(block slow () (attrs " + (blk_attr + (") " + (call + (" (jump j r)) " + ("(block fast () (jump j y)) " + "(block j ((p val)) (= (lp i64) (l.val.bits p)) (= (s i64) (l.add lp n)) (= (q val) (l.fix.word s)) (ret x)))"))))))))))

# Parsed AIR-L function of xa-be-a64-w13a-fn-src.
def xa_be_a64_w13a_fn(nm, call, blk_attr):
    return tail(xa_air_parse_func(head(xa_std_parse_lisp(xa_be_a64_w13a_fn_src(nm, call, blk_attr)))))

# MIR flags of the first instruction named `op` across the MIR blocks `blks` from block `i`, or -1.
def xa_be_a64_w13a_op_flags(blks, i, op):
    if (i >= al_len(blks)):
        return -1
    else:
        r = xa_be_a64_w13a_op_flags_insts((al_vec_ref(blks, i))[4], 0, op)
        if (r >= 0):
            return r
        else:
            return xa_be_a64_w13a_op_flags(blks, al_wrap((i + 1)), op)

# MIR flags of the first instruction named `op` in minsts from `j`, or -1.
def xa_be_a64_w13a_op_flags_insts(ms, j, op):
    if (j >= al_len(ms)):
        return -1
    elif al_equal((al_vec_ref(ms, j))[0], op):
        return (al_vec_ref(ms, j))[4]
    else:
        return xa_be_a64_w13a_op_flags_insts(ms, al_wrap((j + 1)), op)

# MIR flags of the call `op` of fixture function `f` built with NHR callee map `nhr-m`.
def xa_be_a64_w13a_call_flags(f, op, nhr_m):
    mir = xa_be_a64_build_mir_with_scan_nhr(f, xa_air_ra_target_a64(), {}, nhr_m)
    return xa_be_a64_w13a_op_flags((nth(0, mir))[3], 0, op)

# True when the call `op` of `f` is (`want-p`) or is not a MIR cold safepoint (flag 256).
def xa_be_a64_w13a_csp_is_p(f, op, nhr_m, want_p):
    fl = xa_be_a64_w13a_call_flags(f, op, nhr_m)
    return (
        (
            al_bool(al_num_eq((fl & 259), 259))
            if al_truthy(want_p)
            else al_bool(al_num_eq((fl & 256), 0))
        )
        if (fl >= 0)
        else None
    )

# MIR conversion checks: a safepoint `call.rt` / `call` in a cold block becomes a cold safepoint; a `nogc` runtime
# call, a `call.clo`, an NHR-demoted call, a hot-block call and any call of a function with a handler block stay
# ordinary. Returns nil or the first failing label.
def xa_be_a64_w13a_mir_checks():
    rt = xa_be_a64_w13a_fn("f_rt", "(= (r val) (call.rt (sym rt_add2) x y))", "cold")
    ng = xa_be_a64_w13a_fn("f_ng", "(= (r val) (call.rt (sym rt_b_ge) x y))", "cold")
    cl = xa_be_a64_w13a_fn("f_cl", "(= (r val) (call.clo y x))", "cold")
    us = xa_be_a64_w13a_fn("f_us", "(= (r val) (call (sym g) x y))", "cold")
    hd = xa_be_a64_w13a_fn("f_hd", "(= (r val) (call.rt (sym rt_add2) x y))", "handler")
    ht = xa_be_a64_w13a_fn("f_ht", "(= (r val) (call.rt (sym rt_add2) x y))", "loop-header")
    if (not al_truthy(xa_be_a64_w13a_csp_is_p(rt, "call.rt", None, True))):
        return "cold call.rt is not a cold safepoint"
    elif (not al_truthy(xa_be_a64_w13a_csp_is_p(us, "call", None, True))):
        return "cold call is not a cold safepoint"
    elif (not al_truthy(xa_be_a64_w13a_csp_is_p(ng, "call.rt", None, None))):
        return "nogc call.rt became a cold safepoint"
    elif (not al_truthy(xa_be_a64_w13a_csp_is_p(cl, "call.clo", None, None))):
        return "call.clo became a cold safepoint"
    elif (not al_truthy(xa_be_a64_w13a_csp_is_p(us, "call", map_put({}, "g", True), None))):
        return "NHR-demoted call became a cold safepoint"
    elif al_truthy(xa_be_a64_cold_csp_ok_p(hd)):
        return "handler function admitted cold safepoints"
    elif (not al_truthy(xa_be_a64_w13a_csp_is_p(ht, "call.rt", None, None))):
        return "hot-block call became a cold safepoint"
    elif (not (al_truthy(xa_air_ra_tgt_cold_calls_p(xa_air_ra_target_a64())) and
        al_truthy(xa_air_ra_tgt_cold_calls_p(xa_air_ra_target_x64())) and
        (not al_truthy(xa_air_ra_tgt_cold_calls_p(xa_air_ra_target_x64_nhr()))))):
        return "loop-exit cold-call target predicate"
    else:
        return None

# Instruction list of the compiled fixture function `f` (checked; `fast-p` selects the O(N) allocator), or nil on a
# compile error.
def xa_be_a64_w13a_compile(f, fast_p):
    r = xa_be_a64_compile_fn_with_tgt(f, {}, {}, xa_cmod_new(), fast_p, True, xa_air_ra_target_a64())
    if al_truthy(xa_air_err_p(r)):
        return None
    else:
        return nth(0, tail(r))

# Emission and evidence checks on the compiled `f_rt` fixture: the cold block saves every value live across the call,
# reloads it after the result capture and scrubs its GC slot, and the `csp-v1` evidence records the frame, every call
# and the site. Returns nil or the first failing label.
def xa_be_a64_w13a_emit_checks():
    f_rt = xa_be_a64_w13a_fn("f_rt", "(= (r val) (call.rt (sym rt_add2) x y))", "cold")
    ir = xa_be_a64_w13a_compile(f_rt, None)
    ir_fast = xa_be_a64_w13a_compile(f_rt, True)
    v = ([] if (ir is None) else xa_air_list_to_vec(ir))
    ev = ("" if (ir is None) else xa_be_a64_csp_ev_text(v))
    pr = xa_std_parse_lisp(ev)
    if (ir is None):
        return "f_rt fixture failed to compile"
    elif (ir_fast is None):
        return "f_rt fixture failed to compile (and pass the post-RA check) with the O(N) allocator"
    elif (string_find(ev, "(site ", 0) < 0):
        return ("no site record in the evidence: " + ev)
    elif (string_find(ev, "(call \"rt_add2\") 1)", 0) < 0):
        return ("rt_add2 call record missing: " + ev)
    elif (not (pairp(pr) and (xa_list_len(head(pr)) >= 7))):
        return ("evidence does not parse: " + ev)
    elif (string_find(xa_be_a64_mir_dump_ev(None, ir), " (ev 1 (csp-v1 ", 0) < 0):
        return "dump evidence element shape"
    elif (not al_equal(xa_be_a64_mir_dump_root(), "xa-air-a64-mir-dump-v2")):
        return "dump root is not -v2"
    elif (string_find(
        xa_be_a64_mir_dump_head("a64-alien-s", None, None),
        "(xa-air-a64-mir-dump-v2 \"a64-alien-s\" nil nil",
        0
    ) < 0):
        return "Typed Alien-S dump head"
    elif al_truthy(xa_be_a64_csp_mode_ok_p(xa_cmod_new(), True, None)):
        return "fast-RA / sandbox compile admitted cold safepoints"
    elif al_truthy(xa_be_a64_csp_mode_ok_p(
        xa_cmod_new(),
        None,
        xa_sb_put("__acr_b_self", ["rt_acr_self", "rt_acr_clo_self", 0], {})
    )):
        return "ACR compile admitted cold safepoints"
    elif (not al_truthy(xa_be_a64_csp_mode_ok_p(xa_cmod_new(), None, None))):
        return "stock compile refused cold safepoints"
    else:
        return None

# Evidence fixture: a counted frame (N = 3), a saved x1 around `bl rt_add2` with reload and scrub, and a noreturn trap.
def xa_be_a64_w13a_ev_fixture():
    return [
        [sym("lbl"), "f"],
        [sym("stp-pre"), 29, 30, 31, -2],
        [sym("mov-rr"), 29, 31],
        [sym("sub-i"), 31, 31, 32],
        [sym("movz"), 16, 3, 0],
        [sym("stp-off"), 19, 16, 29, -2],
        [sym("movz"), 16, 7, 0],
        [sym("stp-off"), 16, 16, 29, -4],
        [sym("cbz"), 0, 9],
        [sym("stur-x"), 1, 29, -32],
        [sym("mov-rr"), 0, 19],
        [sym("bl"), "rt_add2"],
        [sym("mov-rr"), 2, 0],
        [sym("ldur-x"), 1, 29, -32],
        [sym("movz"), 16, 7, 0],
        [sym("stur-x"), 16, 29, -32],
        [sym("mov-rr"), 0, 1],
        [sym("ldur-x"), 19, 29, -16],
        [sym("mov-rr"), 31, 29],
        [sym("ldp-post"), 29, 30, 31, 2],
        [sym("ret")],
        [sym("lbl"), 9],
        [sym("bl"), "rt_err_type"],
        [sym("brk"), 0]
    ]

# Producer checks on the hand fixture: frame `(N . PEND)`, call origins and the recognized `val` site.
def xa_be_a64_w13a_ev_checks():
    v = xa_air_list_to_vec(xa_be_a64_w13a_ev_fixture())
    ev = xa_be_a64_csp_ev_text(v)
    want = ("(csp-v1 3 7 (imap) (def) (use) (calls (11 (call \"rt_add2\") 1) (22 (rt trap) 0))" + " (site 11 (plan (\"x1\" val -32))))")
    if al_equal(ev, want):
        return None
    else:
        return ("fixture evidence " + ev + " != " + want)

# W13-A selftest: MIR conversion, emission, producer evidence and the AArch64 RA cold-safepoint group; t on success,
# else an error naming the first failing check.
def xa_be_a64_w13a_csp_selftest():
    e1 = xa_be_a64_w13a_mir_checks()
    if (not (e1 is None)):
        raise RuntimeError(("w13a csp selftest (MIR): " + e1))
    else:
        e2 = xa_be_a64_w13a_emit_checks()
        if (not (e2 is None)):
            raise RuntimeError(("w13a csp selftest (emit): " + e2))
        else:
            e3 = xa_be_a64_w13a_ev_checks()
            if (not (e3 is None)):
                raise RuntimeError(("w13a csp selftest (evidence): " + e3))
            else:
                return True

# Minimal dual-width `lv-avx2` AIR-L module (`f64` add map) for `xa-be-a64-w256-selftest`.
# local
def xa_be_a64_w256_selftest_src():
    return ("(air-module a64_w256\n" + "  (func w256_add ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n" + "    (attrs (effects read write div sync) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n" + "      (= (l4 i64) (l.sub n (i 4)))\n      (= (l2 i64) (l.sub n (i 2)))\n      (jump sel))\n" + "    (block sel () (attrs lv-avx2)\n      (= (hx b1) (l.cpu.has (sym avx2-fma)))\n      (br hx (h4 (i 0)) (h2 (i 0))))\n" + "    (block h4 ((i4 i64)) (attrs loop-header)\n      (= (c4 b1) (l.le i4 l4))\n      (br c4 b4 vz))\n" + "    (block b4 ()\n      (= (s4 i64) (l.shl i4 (i 3)))\n      (= (o4 i64) (l.add s4 (i 11)))\n" + "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4))\n      (= (vb (vec f64 4)) (v.load (type (vec f64 4)) b o4))\n" + "      (= (vr (vec f64 4)) (v.add va vb))\n      (v.store (type (vec f64 4)) d o4 vr)\n" + "      (= (n4 i64) (l.add i4 (i 4)))\n      (jump h4 n4))\n" + "    (block vz ()\n      (v.zeroupper)\n      (jump done i4))\n" + "    (block h2 ((i2 i64)) (attrs loop-header)\n      (= (c2 b1) (l.le i2 l2))\n      (br c2 b2 (done i2)))\n" + "    (block b2 ()\n      (= (s2 i64) (l.shl i2 (i 3)))\n      (= (o2 i64) (l.add s2 (i 11)))\n" + "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2))\n      (= (vb2 (vec f64 2)) (v.load (type (vec f64 2)) b o2))\n" + "      (= (vr2 (vec f64 2)) (v.add va2 vb2))\n      (v.store (type (vec f64 2)) d o2 vr2)\n" + "      (= (n2 i64) (l.add i2 (i 2)))\n      (jump h2 n2))\n" + "    (block done ((ix i64))\n      (ret d))))\n")

# Mismatched-exit `lv-avx2` fixture (vz exits to `done`, h2 exits to `done2`): must fail closed to 128-bit strip.
# local
def xa_be_a64_w256_bad_exit_src():
    return ("(air-module a64_w256_bad\n" + "  (func w256_bad ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n" + "    (attrs (effects read write div sync) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n" + "      (= (l4 i64) (l.sub n (i 4)))\n      (= (l2 i64) (l.sub n (i 2)))\n      (jump sel))\n" + "    (block sel () (attrs lv-avx2)\n      (= (hx b1) (l.cpu.has (sym avx2-fma)))\n      (br hx (h4 (i 0)) (h2 (i 0))))\n" + "    (block h4 ((i4 i64)) (attrs loop-header)\n      (= (c4 b1) (l.le i4 l4))\n      (br c4 b4 vz))\n" + "    (block b4 ()\n      (= (s4 i64) (l.shl i4 (i 3)))\n      (= (o4 i64) (l.add s4 (i 11)))\n" + "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4))\n" + "      (v.store (type (vec f64 4)) d o4 va)\n      (= (n4 i64) (l.add i4 (i 4)))\n      (jump h4 n4))\n" + "    (block vz ()\n      (v.zeroupper)\n      (jump done i4))\n" + "    (block h2 ((i2 i64)) (attrs loop-header)\n      (= (c2 b1) (l.le i2 l2))\n      (br c2 b2 (done2 i2)))\n" + "    (block b2 ()\n      (= (s2 i64) (l.shl i2 (i 3)))\n      (= (o2 i64) (l.add s2 (i 11)))\n" + "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2))\n" + "      (v.store (type (vec f64 2)) d o2 va2)\n      (= (n2 i64) (l.add i2 (i 2)))\n      (jump h2 n2))\n" + "    (block done ((ix i64))\n      (ret d))\n" + "    (block done2 ((iy i64))\n      (ret a))))\n")

# Preheader-chained `lv-avx2` fixture with intra-header `(len-of d2)` param fact and `v.div` f32 fixture.
# local
def xa_be_a64_w256_lenof_src():
    return ("(air-module a64_w256_lf\n" + "  (func w256_lf ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n" + "    (attrs (effects read write div sync) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n" + "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n" + "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx p4 p2))\n" + "    (block p4 () (jump (h4 (i 0) d)))\n" + "    (block h4 ((i4 i64 ((len-of d4))) (d4 val ((kind f64-vec)))) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n" + "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11))) (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (v.store (type (vec f64 4)) d4 o4 va) (= (n4 i64) (l.add i4 (i 4))) (jump (h4 n4 d4)))\n" + "    (block vz () (v.zeroupper) (jump (done i4)))\n" + "    (block p2 () (jump (h2 (i 0) d)))\n" + "    (block h2 ((i2 i64 ((len-of d2))) (d2 val ((kind f64-vec)))) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done i2)))\n" + "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11))) (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (v.store (type (vec f64 2)) d2 o2 va2) (= (n2 i64) (l.add i2 (i 2))) (jump (h2 n2 d2)))\n" + "    (block done ((ix i64)) (ret d)))\n" + "  (func f32_vdiv ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec)))) -> (val)\n" + "    (attrs (effects read write) loop-opt)\n" + "    (block entry ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec))))\n" + "      (= (va (vec f32 4)) (v.load (type (vec f32 4)) a (i 11))) (= (vb (vec f32 4)) (v.load (type (vec f32 4)) b (i 11)))\n" + "      (= (vr (vec f32 4)) (v.div va vb)) (v.store (type (vec f32 4)) d (i 11) vr) (ret d))))\n")

# Self-test for AArch64 dual-128-bit NEON legalization (`xa-be-a64-neon-w256-fn`), `f32` quieting, and `ldp`/`stp q`.
def xa_be_a64_w256_selftest():
    fwd = xa_be_a64_peep_pair_ldst_ex(
        [[sym("add-i"), 2, 1, 16], [sym("ldr-rq"), 0, 20, 1, 0], [sym("ldr-rq"), 1, 20, 2, 0]],
        None,
        None
    )
    rev = xa_be_a64_peep_pair_ldst_ex(
        [[sym("add-i"), 2, 1, 16], [sym("ldr-rq"), 0, 20, 2, 0], [sym("ldr-rq"), 1, 20, 1, 0]],
        None,
        None
    )
    dup_ld = xa_be_a64_peep_pair_ldst_ex(
        [[sym("add-i"), 2, 1, 16], [sym("ldr-rq"), 0, 20, 1, 0], [sym("ldr-rq"), 0, 20, 2, 0]],
        None,
        None
    )
    dup_st = xa_be_a64_peep_pair_ldst_ex(
        [[sym("add-i"), 2, 1, 16], [sym("str-rq"), 0, 19, 1, 0], [sym("str-rq"), 0, 19, 2, 0]],
        None,
        None
    )
    clob = xa_be_a64_peep_pair_ldst_ex(
        [
            [sym("add-i"), 2, 1, 16],
            [sym("add-i"), 1, 1, 8],
            [sym("ldr-rq"), 0, 20, 1, 0],
            [sym("ldr-rq"), 1, 20, 2, 0]
        ],
        None,
        None
    )
    clob_ldp = xa_be_a64_peep_pair_ldst_ex(
        [
            [sym("add-i"), 2, 1, 16],
            [sym("ldp-post"), 5, 6, 1, 16],
            [sym("ldr-rq"), 0, 20, 1, 0],
            [sym("ldr-rq"), 1, 20, 2, 0]
        ],
        None,
        None
    )
    clob_stp = xa_be_a64_peep_pair_ldst_ex(
        [
            [sym("add-i"), 2, 1, 16],
            [sym("stp-pre"), 5, 6, 1, -16],
            [sym("ldr-rq"), 0, 20, 1, 0],
            [sym("ldr-rq"), 1, 20, 2, 0]
        ],
        None,
        None
    )
    vol = xa_be_a64_peep_pair_ldst_ex(
        [[sym("add-i"), 2, 1, 16], [sym("ldr-rq"), 0, 20, 1, 0], [sym("ldr-rq"), 1, 20, 2, 0]],
        None,
        True
    )
    live16 = xa_be_a64_peep_pair_ldst_ex(
        [
            [sym("add-i"), 2, 1, 16],
            [sym("movz"), 16, 42, 0],
            [sym("ldr-rq"), 0, 20, 1, 0],
            [sym("ldr-rq"), 1, 20, 2, 0],
            [sym("add-r"), 0, 0, 16],
            [sym("ret")]
        ],
        None,
        None
    )
    live16_br = xa_be_a64_peep_pair_ldst_ex(
        [
            [sym("add-i"), 2, 1, 16],
            [sym("movz"), 16, 42, 0],
            [sym("ldr-rq"), 0, 20, 1, 0],
            [sym("ldr-rq"), 1, 20, 2, 0],
            [sym("b"), ".Luse16"],
            [sym("lbl"), ".Luse16"],
            [sym("add-r"), 0, 0, 16],
            [sym("ret")]
        ],
        None,
        None
    )
    dead16_ok = xa_be_a64_peep_pair_ldst_ex(
        [
            [sym("add-i"), 2, 1, 16],
            [sym("movz"), 16, 42, 0],
            [sym("ldr-rq"), 0, 20, 1, 0],
            [sym("ldr-rq"), 1, 20, 2, 0],
            [sym("movz"), 16, 99, 0],
            [sym("add-r"), 0, 0, 16],
            [sym("ret")]
        ],
        None,
        None
    )
    pr = xa_air_parse_str(xa_be_a64_w256_selftest_src())
    fn0 = (head(xa_air_mod_funcs(tail(pr))) if al_truthy(head(pr)) else None)
    fn1 = (None if (fn0 is None) else xa_be_a64_neon_w256_fn(fn0))
    bpr = xa_air_parse_str(xa_be_a64_w256_bad_exit_src())
    bfn0 = (head(xa_air_mod_funcs(tail(bpr))) if al_truthy(head(bpr)) else None)
    bfn1 = (None if (bfn0 is None) else xa_be_a64_neon_w256_fn(bfn0))
    b_strip = (None if (bfn1 is None) else al_equal(xa_air_blk_name(xa_air_fn_blocks(bfn1)[1]), "sel"))
    b_no_h4 = (None if (bfn1 is None) else al_bool((xa_air_fn_blkidx(bfn1).get("h4") is None)))
    lpr = xa_air_parse_str(xa_be_a64_w256_lenof_src())
    lf0 = (nth(0, xa_air_mod_funcs(tail(lpr))) if al_truthy(head(lpr)) else None)
    lf1 = (None if (lf0 is None) else xa_be_a64_neon_w256_fn(lf0))
    lp2 = (
        None
        if (lf1 is None)
        else (
            lambda pi:
                (al_vec_ref(xa_air_fn_blocks(lf1), pi) if numberp(pi) else None)
        )(xa_air_fn_blkidx(lf1).get("p2"))
    )
    lf_ok = (
        al_bool((not (lp2 is None))) and
        al_equal(xa_air_v_param_facts(head(xa_air_blk_params(lp2))), [["len-of", xa_air_v_param_name(nth(1, xa_air_blk_params(lp2)))]])
    )
    dv0 = (nth(1, xa_air_mod_funcs(tail(lpr))) if al_truthy(head(lpr)) else None)
    dv1 = (None if (dv0 is None) else xa_be_a64_neon_f32_quiet_fn(dv0))
    dv_ok = (
        al_bool((not (dv1 is None))) and
        al_bool((al_len(xa_air_blk_insts(xa_air_fn_blocks(dv1)[0])) > al_len(xa_air_blk_insts(xa_air_fn_blocks(dv0)[0]))))
    )
    cr = (
        xa_air_err("parse")
        if (fn0 is None)
        else xa_be_a64_compile_mod_opts(tail(pr), {}, xa_cmod_new(), None, True)
    )
    ir = (None if al_truthy(xa_air_err_p(cr)) else head(nth(0, tail(cr))))
    ok = (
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
                                                                                            xa_be_a64_ir_has_op_p(ir, sym("v-fadd"))
                                                                                            if al_truthy(xa_be_a64_ir_has_op_p(ir, sym("stp-q-off")))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xa_be_a64_ir_has_op_p(ir, sym("ldp-q-off")))
                                                                                        else None
                                                                                    )
                                                                                    if (not (ir is None))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(dv_ok)
                                                                                else None
                                                                            )
                                                                            if al_truthy(lf_ok)
                                                                            else None
                                                                        )
                                                                        if al_truthy(b_no_h4)
                                                                        else None
                                                                    )
                                                                    if al_truthy(b_strip)
                                                                    else None
                                                                )
                                                                if (not al_truthy(xa_air_opt_lv_avx2_p(bfn1)))
                                                                else None
                                                            )
                                                            if (not (bfn1 is None))
                                                            else None
                                                        )
                                                        if (not al_truthy(xa_air_opt_lv_avx2_p(fn1)))
                                                        else None
                                                    )
                                                    if (not (fn1 is None))
                                                    else None
                                                )
                                                if al_equal(dead16_ok, [
                                                    [sym("add-i"), 2, 1, 16],
                                                    [sym("movz"), 16, 42, 0],
                                                    [sym("add-r"), 16, 20, 1],
                                                    [sym("ldp-q-off"), 0, 1, 16, 0],
                                                    [sym("movz"), 16, 99, 0],
                                                    [sym("add-r"), 0, 0, 16],
                                                    [sym("ret")]
                                                ])
                                                else None
                                            )
                                            if al_equal(live16_br, [
                                                [sym("add-i"), 2, 1, 16],
                                                [sym("movz"), 16, 42, 0],
                                                [sym("ldr-rq"), 0, 20, 1, 0],
                                                [sym("ldr-rq"), 1, 20, 2, 0],
                                                [sym("b"), ".Luse16"],
                                                [sym("lbl"), ".Luse16"],
                                                [sym("add-r"), 0, 0, 16],
                                                [sym("ret")]
                                            ])
                                            else None
                                        )
                                        if al_equal(live16, [
                                            [sym("add-i"), 2, 1, 16],
                                            [sym("movz"), 16, 42, 0],
                                            [sym("ldr-rq"), 0, 20, 1, 0],
                                            [sym("ldr-rq"), 1, 20, 2, 0],
                                            [sym("add-r"), 0, 0, 16],
                                            [sym("ret")]
                                        ])
                                        else None
                                    )
                                    if al_equal(vol, [[sym("add-i"), 2, 1, 16], [sym("ldr-rq"), 0, 20, 1, 0], [sym("ldr-rq"), 1, 20, 2, 0]])
                                    else None
                                )
                                if al_equal(clob_stp, [
                                    [sym("add-i"), 2, 1, 16],
                                    [sym("stp-pre"), 5, 6, 1, -16],
                                    [sym("ldr-rq"), 0, 20, 1, 0],
                                    [sym("ldr-rq"), 1, 20, 2, 0]
                                ])
                                else None
                            )
                            if al_equal(clob_ldp, [
                                [sym("add-i"), 2, 1, 16],
                                [sym("ldp-post"), 5, 6, 1, 16],
                                [sym("ldr-rq"), 0, 20, 1, 0],
                                [sym("ldr-rq"), 1, 20, 2, 0]
                            ])
                            else None
                        )
                        if al_equal(clob, [
                            [sym("add-i"), 2, 1, 16],
                            [sym("add-i"), 1, 1, 8],
                            [sym("ldr-rq"), 0, 20, 1, 0],
                            [sym("ldr-rq"), 1, 20, 2, 0]
                        ])
                        else None
                    )
                    if al_equal(dup_st, [[sym("add-i"), 2, 1, 16], [sym("add-r"), 16, 19, 1], [sym("stp-q-off"), 0, 0, 16, 0]])
                    else None
                )
                if al_equal(dup_ld, [[sym("add-i"), 2, 1, 16], [sym("ldr-rq"), 0, 20, 1, 0], [sym("ldr-rq"), 0, 20, 2, 0]])
                else None
            )
            if al_equal(rev, [[sym("add-i"), 2, 1, 16], [sym("add-r"), 16, 20, 1], [sym("ldp-q-off"), 1, 0, 16, 0]])
            else None
        )
        if al_equal(fwd, [[sym("add-i"), 2, 1, 16], [sym("add-r"), 16, 20, 1], [sym("ldp-q-off"), 0, 1, 16, 0]])
        else None
    )
    if al_truthy(ok):
        return True
    else:
        raise RuntimeError(("w256 selftest: " + format_sexp(
    [
        sym("pr"),
        head(pr),
        sym("fn1"),
        al_bool((not (fn1 is None))),
        sym("avx2"),
        (xa_air_opt_lv_avx2_p(fn1) if al_truthy(fn1) else sym("no")),
        sym("bpr"),
        head(bpr),
        sym("b-no-h4"),
        b_no_h4,
        sym("lf-ok"),
        lf_ok,
        sym("dv-ok"),
        dv_ok,
        sym("clob-ldp"),
        clob_ldp,
        sym("clob-stp"),
        clob_stp,
        sym("cr"),
        (cr if al_truthy(xa_air_err_p(cr)) else sym("ok")),
        sym("ldp"),
        (xa_be_a64_ir_has_op_p(ir, sym("ldp-q-off")) if al_truthy(ir) else None),
        sym("stp"),
        (xa_be_a64_ir_has_op_p(ir, sym("stp-q-off")) if al_truthy(ir) else None),
        sym("fadd"),
        (xa_be_a64_ir_has_op_p(ir, sym("v-fadd")) if al_truthy(ir) else None)
    ]
)))

# Self-test for branchless boolean/select compaction, tail-diamond hoisting, suffix-aware epilogue merging,
# dual-imm/x17 store pairing, 1-bit compare merging, narrow-load mask unscaling, and multi-array idx11 sharing.
def xa_be_a64_scalar_dens_selftest():
    cset_orr = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f1"],
            [sym("cmp-i"), 0, 1],
            [sym("cset"), 23, "eq"],
            [sym("adds-r"), 2, 0, 1],
            [sym("cset"), 9, "vs"],
            [sym("orr-r"), 23, 23, 9],
            [sym("mov-rr"), 0, 23],
            [sym("ret")]
        ]
    )
    cset_and_neg = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f2"],
            [sym("cmp-i"), 0, 1],
            [sym("cset"), 9, "eq"],
            [sym("and-r"), 1, 1, 9],
            [sym("mov-rr"), 0, 1],
            [sym("ret")]
        ]
    )
    cset_tst = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f3"],
            [sym("cmp-i"), 0, 1],
            [sym("cset"), 4, "eq"],
            [sym("cmp-i"), 2, 3],
            [sym("cset"), 9, "lt"],
            [sym("tst-r"), 4, 9],
            [sym("bcond"), "eq", 10],
            [sym("movz"), 0, 1, 0],
            [sym("ret")],
            [sym("lbl"), 10],
            [sym("movz"), 0, 2, 0],
            [sym("ret")]
        ]
    )
    cset_sink = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f4"],
            [sym("cmp-r"), 2, 3],
            [sym("cset"), 9, "cc"],
            [sym("ubfm"), 2, 2, 61, 60],
            [sym("cbnz"), 9, 10],
            [sym("bl"), "rt_prim_oob"],
            [sym("brk"), 0],
            [sym("lbl"), 10],
            [sym("mov-rr"), 0, 2],
            [sym("ret")]
        ]
    )
    cmp1b = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f5"],
            [sym("cmp-i"), 0, 65],
            [sym("bcond"), "eq", 10],
            [sym("cmp-i"), 0, 97],
            [sym("bcond"), "eq", 10],
            [sym("movz"), 0, 0, 0],
            [sym("ret")],
            [sym("lbl"), 10],
            [sym("movz"), 0, 1, 0],
            [sym("ret")]
        ]
    )
    cmp1b_neg = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f6"],
            [sym("cmp-i"), 0, 65],
            [sym("bcond"), "eq", 10],
            [sym("cmp-i"), 0, 68],
            [sym("bcond"), "eq", 10],
            [sym("movz"), 0, 0, 0],
            [sym("ret")],
            [sym("lbl"), 10],
            [sym("movz"), 0, 1, 0],
            [sym("ret")]
        ]
    )
    td = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f7"],
            [sym("cbz"), 0, 10],
            [sym("mov-rr"), 1, 2],
            [sym("b"), 11],
            [sym("lbl"), 10],
            [sym("neg-r"), 2, 2],
            [sym("mov-rr"), 1, 2],
            [sym("lbl"), 11],
            [sym("mov-rr"), 0, 1],
            [sym("ret")]
        ]
    )
    epi_mix = xa_be_a64_peep_pair_ldst(
        [
            [sym("lbl"), "xfn_em"],
            [sym("cbz"), 0, 10],
            [sym("str-x"), 31, 28, 224],
            [sym("mov-rr"), 31, 29],
            [sym("ldp-post"), 29, 30, 31, 2],
            [sym("ret")],
            [sym("lbl"), 10],
            [sym("movz"), 0, 7, 0],
            [sym("mov-rr"), 31, 29],
            [sym("ldp-post"), 29, 30, 31, 2],
            [sym("ret")]
        ],
        None
    )
    st2_ok = xa_be_a64_peep_pair_ldst(
        [
            [sym("lbl"), "f8"],
            [sym("movz"), 16, 1, 0],
            [sym("stur-x"), 16, 0, 0],
            [sym("movz"), 16, 2, 0],
            [sym("stur-x"), 16, 0, 8],
            [sym("movz"), 17, 0, 0],
            [sym("ret")]
        ],
        None
    )
    st2_tc_neg = xa_be_a64_peep_pair_ldst(
        [
            [sym("lbl"), "f9"],
            [sym("movz"), 16, 1, 0],
            [sym("str-x"), 16, 28, 216],
            [sym("movz"), 16, 2, 0],
            [sym("str-x"), 16, 28, 224],
            [sym("movz"), 17, 0, 0],
            [sym("ret")]
        ],
        None
    )
    idx11 = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f10"],
            [sym("add-i"), 16, 20, 11],
            [sym("ldr-rd"), 0, 16, 0, 0],
            [sym("add-i"), 16, 21, 11],
            [sym("ldr-rd"), 1, 16, 0, 0],
            [sym("fadd-d"), 0, 0, 1],
            [sym("add-i"), 16, 22, 11],
            [sym("str-rd"), 0, 16, 0, 0],
            [sym("movz"), 16, 0, 0],
            [sym("ret")]
        ]
    )
    unsc_bm = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f11"],
            [sym("ldr-rb"), 9, 2, 3, 0],
            [sym("ubfm"), 9, 9, 61, 60],
            [sym("and-bm"), 9, 9, 55, 1],
            [sym("cmp-i"), 9, 1024],
            [sym("bcond"), "ne", 10],
            [sym("movz"), 0, 1, 0],
            [sym("ret")],
            [sym("lbl"), 10],
            [sym("movz"), 0, 0, 0],
            [sym("ret")]
        ]
    )
    unsc_b63_neg = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f11b"],
            [sym("ldrsw-x"), 9, 2, 0],
            [sym("ubfm"), 9, 9, 61, 60],
            [sym("tst-bm"), 9, 1, 0],
            [sym("bcond"), "mi", 10],
            [sym("movz"), 0, 1, 0],
            [sym("ret")],
            [sym("lbl"), 10],
            [sym("movz"), 0, 0, 0],
            [sym("ret")]
        ]
    )
    mul3 = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f12"],
            [sym("ubfm"), 9, 0, 62, 61],
            [sym("sub-r"), 9, 9, 0],
            [sym("mov-rr"), 0, 9],
            [sym("movz"), 9, 0, 0],
            [sym("ret")]
        ]
    )
    cs_id = xa_be_a64_peep_post([[sym("lbl"), "f13"], [sym("csel"), 0, 2, 2, "eq"], [sym("orr-r"), 0, 0, 0], [sym("ret")]])
    movk_neg = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f14"],
            [sym("movz"), 13, 1, 0],
            [sym("movk"), 13, 1, 1],
            [sym("cmp-i"), 1, 2],
            [sym("cset"), 14, "lt"],
            [sym("and-r"), 9, 13, 14],
            [sym("mov-rr"), 0, 9],
            [sym("ret")]
        ]
    )
    unk_neg = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f15"],
            [sym("movz"), 13, 1, 0],
            [sym("crc32cx"), 13, 13, 1],
            [sym("cmp-i"), 1, 2],
            [sym("cset"), 14, "lt"],
            [sym("and-r"), 9, 13, 14],
            [sym("mov-rr"), 0, 9],
            [sym("ret")]
        ]
    )
    msr_neg = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f16"],
            [sym("cmp-r"), 2, 3],
            [sym("cset"), 9, "cc"],
            [sym("msr-sysreg"), 2, 0],
            [sym("cbnz"), 9, 10],
            [sym("bl"), "rt_prim_oob"],
            [sym("brk"), 0],
            [sym("lbl"), 10],
            [sym("mov-rr"), 0, 2],
            [sym("ret")]
        ]
    )
    x30_sink_neg = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f17"],
            [sym("and-bm"), 9, 30, 0, 0],
            [sym("mov-rr"), 30, 0],
            [sym("cbnz"), 9, 10],
            [sym("movz"), 0, 1, 0],
            [sym("ret")],
            [sym("lbl"), 10],
            [sym("movz"), 0, 2, 0],
            [sym("ret")]
        ]
    )
    x29_sink_neg = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f18"],
            [sym("and-bm"), 9, 29, 0, 0],
            [sym("ldp-post"), 29, 30, 31, 2],
            [sym("cbnz"), 9, 10],
            [sym("movz"), 0, 1, 0],
            [sym("ret")],
            [sym("lbl"), 10],
            [sym("movz"), 0, 2, 0],
            [sym("ret")]
        ]
    )
    stppre_b1_neg = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f19"],
            [sym("movz"), 1, 1, 0],
            [sym("stp-pre"), 5, 6, 1, -16],
            [sym("cmp-i"), 2, 3],
            [sym("cset"), 9, "eq"],
            [sym("orr-r"), 0, 1, 9],
            [sym("ret")]
        ]
    )
    stppre_and_neg = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f20"],
            [sym("and-bm"), 9, 1, 0, 0],
            [sym("stp-pre"), 5, 6, 1, -16],
            [sym("cbnz"), 9, 10],
            [sym("movz"), 0, 1, 0],
            [sym("ret")],
            [sym("lbl"), 10],
            [sym("movz"), 0, 2, 0],
            [sym("ret")]
        ]
    )
    stppre_idx_neg = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f21"],
            [sym("add-i"), 16, 20, 11],
            [sym("ldr-rd"), 0, 16, 1, 0],
            [sym("stp-pre"), 5, 6, 1, -16],
            [sym("add-i"), 16, 21, 11],
            [sym("ldr-rd"), 1, 16, 1, 0],
            [sym("fadd-d"), 0, 0, 1],
            [sym("movz"), 16, 0, 0],
            [sym("ret")]
        ]
    )
    c16_hdr_neg = xa_be_a64_peep_pair_ldst(
        [
            [sym("lbl"), "f22"],
            [sym("ldur-x"), 16, 29, -40],
            [sym("stur-x"), 16, 29, -16],
            [sym("ldur-x"), 16, 29, -32],
            [sym("stur-x"), 16, 29, -8],
            [sym("movz"), 16, 0, 0],
            [sym("movz"), 17, 0, 0],
            [sym("ret")]
        ],
        None
    )
    x18_bl_neg = xa_be_a64_peep_post(
        [
            [sym("lbl"), "f23"],
            [sym("movz"), 18, 1, 0],
            [sym("bl"), "foo"],
            [sym("cmp-i"), 2, 3],
            [sym("cset"), 9, "eq"],
            [sym("orr-r"), 0, 18, 9],
            [sym("ret")]
        ]
    )
    ok = (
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
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                al_bool((not al_truthy(xa_be_a64_ir_has_op_p(x30_sink_neg, sym("tbnz"))))) and
                                                                                                                (
                                                                                                                    al_bool((not al_truthy(xa_be_a64_ir_has_op_p(x29_sink_neg, sym("tbnz"))))) and
                                                                                                                    (
                                                                                                                        al_bool((not al_truthy(xa_be_a64_ir_has_op_p(stppre_b1_neg, sym("csinc"))))) and
                                                                                                                        (
                                                                                                                            al_bool((not al_truthy(xa_be_a64_ir_has_op_p(stppre_and_neg, sym("tbnz"))))) and
                                                                                                                            (
                                                                                                                                al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(stppre_idx_neg, [sym("add-i"), 16, 1, 11])))) and
                                                                                                                                (
                                                                                                                                    al_bool((not al_truthy(xa_be_a64_ir_has_op_p(c16_hdr_neg, sym("stp-off"))))) and
                                                                                                                                    al_bool((not al_truthy(xa_be_a64_ir_has_op_p(x18_bl_neg, sym("csinc")))))
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                            if al_truthy(xa_be_a64_ir_has_op_p(msr_neg, sym("cset")))
                                                                                                            else None
                                                                                                        )
                                                                                                        if (not al_truthy(xa_be_a64_ir_has_op_p(unk_neg, sym("csel"))))
                                                                                                        else None
                                                                                                    )
                                                                                                    if (not al_truthy(xa_be_a64_ir_has_op_p(movk_neg, sym("csel"))))
                                                                                                    else None
                                                                                                )
                                                                                                if al_equal(cs_id, [[sym("lbl"), "f13"], [sym("mov-rr"), 0, 2], [sym("ret")]])
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(mul3, [sym("add-r-lsl"), 0, 0, 0, 1]))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(unsc_b63_neg, [sym("tst-bm"), 9, 1, 0]))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(unsc_bm, [sym("cmp-i"), 9, 128]))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(unsc_bm, [sym("and-bm"), 9, 9, 58, 1]))
                                                                                else None
                                                                            )
                                                                            if (not al_truthy(xa_be_a64_ir_has_op_p(unsc_bm, sym("ubfm"))))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(idx11, [sym("str-rd"), 0, 22, 16, 0]))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(idx11, [sym("ldr-rd"), 1, 21, 16, 0]))
                                                                    else None
                                                                )
                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(idx11, [sym("add-i"), 16, 0, 11]))
                                                                else None
                                                            )
                                                            if (not al_truthy(xa_be_a64_ir_has_op_p(st2_tc_neg, sym("stp-off"))))
                                                            else None
                                                        )
                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(st2_ok, [sym("stp-off"), 17, 16, 0, 0]))
                                                        else None
                                                    )
                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(epi_mix, [sym("b"), ".Ltm_xfn_em_0"]))
                                                    else None
                                                )
                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(epi_mix, [sym("lbl"), ".Ltm_xfn_em_0"]))
                                                else None
                                            )
                                            if (not al_truthy(xa_be_a64_ir_has_op_p(td, sym("b"))))
                                            else None
                                        )
                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(td, [sym("cbnz"), 0, 10]))
                                        else None
                                    )
                                    if (not al_truthy(xa_be_a64_ir_has_op_p(cmp1b_neg, sym("orr-bm"))))
                                    else None
                                )
                                if al_truthy(xa_be_a64_ir_has_exact_op_p(cmp1b, [sym("cmp-i"), 16, 97]))
                                else None
                            )
                            if al_truthy(xa_be_a64_ir_has_exact_op_p(cmp1b, [sym("orr-bm"), 16, 0, 59, 0]))
                            else None
                        )
                        if al_truthy(xa_be_a64_ir_has_exact_op_p(cset_sink, [sym("bcond"), "cc", 10]))
                        else None
                    )
                    if (not al_truthy(xa_be_a64_ir_has_op_p(cset_sink, sym("cset"))))
                    else None
                )
                if al_truthy(xa_be_a64_ir_has_exact_op_p(cset_tst, [sym("ccmp-i"), 4, 0, 4, "lt"]))
                else None
            )
            if (not al_truthy(xa_be_a64_ir_has_op_p(cset_and_neg, sym("csel"))))
            else None
        )
        if al_truthy(xa_be_a64_ir_has_exact_op_p(cset_orr, [sym("csinc"), 23, 23, 31, "vc"]))
        else None
    )
    if al_truthy(ok):
        return True
    else:
        raise RuntimeError(("a64 scalar-dens selftest failed: " + format_sexp(
    [
        sym("orr"),
        cset_orr,
        sym("and-neg"),
        cset_and_neg,
        sym("tst"),
        cset_tst,
        sym("sink"),
        cset_sink,
        sym("c1b"),
        cmp1b,
        sym("c1b-neg"),
        cmp1b_neg,
        sym("td"),
        td,
        sym("epi"),
        epi_mix,
        sym("st2"),
        st2_ok,
        sym("st2-neg"),
        st2_tc_neg,
        sym("idx11"),
        idx11,
        sym("unsc"),
        unsc_bm,
        sym("mul3"),
        mul3,
        sym("cs-id"),
        cs_id
    ]
)))

# Unit & adversarial tests for AArch64 mul.ovf strength reduction, tbz/cbz loop rotation, chunk-local external
# branch veneer reuse, ubfiz/cset-csel/cset-cbz/and-cmp0/tail-merge peepholes, and NEON i64x2/f64x2 reduce.
def xa_be_a64_opt_codegen_selftest():
    src = "(air-module opt_cg\n                (func mul8_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 8)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mulm1_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i -1)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i 0)))\n                  (block bok () (ret p)))\n                (func mul0_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 0)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mul1_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 1)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mul3_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 3)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i 0)))\n                  (block bok () (ret p)))\n                (func red_v2 ((a (vec i64 2)) (b (vec f64 2))) -> (f64)\n                  (attrs (effects) (caps))\n                  (block entry ((a (vec i64 2)) (b (vec f64 2)))\n                    (= (m i64) (v.reduce (sym mul) (type (vec i64 2)) a))\n                    (= (d f64) (v.reduce (sym mul) (type (vec f64 2)) b))\n                    (= (fm f64) (l.cvt.f64.i64 m))\n                    (= (r f64) (l.fadd fm d))\n                    (ret r))))"
    pr = xa_air_parse_str(src)
    m = (tail(pr) if al_truthy(head(pr)) else raise_err(("opt-cg parse: " + tail(pr))))
    fm = map_put(map_put(map_put(map_put(map_put(map_put({}, "red_v2", ["xfn_red_v2", "xclo_red_v2", 2]), "mul3_ovf", ["xfn_mul3_ovf", "xclo_mul3_ovf", 1]), "mul1_ovf", ["xfn_mul1_ovf", "xclo_mul1_ovf", 1]), "mul0_ovf", ["xfn_mul0_ovf", "xclo_mul0_ovf", 1]), "mulm1_ovf", ["xfn_mulm1_ovf", "xclo_mulm1_ovf", 1]), "mul8_ovf", ["xfn_mul8_ovf", "xclo_mul8_ovf", 1])
    cr = xa_be_a64_compile_mod_opts(m, fm, xa_cmod_new(), None, True)
    _chk = (raise_err(tail(cr)) if al_truthy(xa_air_err_p(cr)) else None)
    irs = nth(0, tail(cr))
    ir_m8 = nth(0, irs)
    ir_mm1 = nth(1, irs)
    ir_m0 = nth(2, irs)
    ir_m1 = nth(3, irs)
    ir_m3 = nth(4, irs)
    ir_rv = nth(5, irs)
    vfn1 = [[sym("lbl"), "f1"], [sym("bcond"), "ls", "rt_sb_stack_err"], [sym("ret")]]
    vfn2 = [[sym("lbl"), "f2"], [sym("bcond"), "ls", "rt_sb_stack_err"], [sym("ret")]]
    s0 = xa_be_a64_stream_new(0, {})
    s1 = xa_be_a64_stream_add_fn_ir(vfn1, 4194304, s0)
    s2 = xa_be_a64_stream_add_fn_ir(vfn2, 4194304, s1)
    s_far0 = [950000, nth(1, s1), None, None, 0, None]
    s_far1 = xa_be_a64_stream_add_fn_ir(vfn2, 4194304, s_far0)
    ven_ok = (
        al_bool(al_num_eq(nth(0, s1), 12)) and
        (
            al_bool(al_num_eq(nth(0, s2), 20)) and
            (
                al_bool(al_num_eq(nth(0, s_far1), 950012)) and
                (
                    al_bool((".L_a64ven_rt_sb_stack_err" in nth(1, s1))) and
                    al_bool((not al_truthy(xa_be_a64_ir_has_op_p(nth(5, s1), ".L_a64ven_rt_sb_stack_err"))))
                )
            )
        )
    )
    rot_ir = xa_be_a64_rot_run(
        [
            [sym("lbl"), "rf"],
            [sym("movz"), 0, 0, 0],
            [sym("lbl"), 10],
            [sym("tbz"), 1, 63, 20],
            [sym("add-i"), 1, 1, 1],
            [sym("b"), 10],
            [sym("lbl"), 20],
            [sym("ret")]
        ]
    )
    p_ubf = xa_be_a64_peephole([[sym("lbl"), "pu"], [sym("ubfm"), 0, 0, 61, 60], [sym("and-bm"), 0, 0, 0, 7], [sym("ret")]])
    p_m17 = xa_be_a64_peephole([[sym("lbl"), "pm"], [sym("mov-rr"), 17, 16], [sym("stur-x"), 17, 29, -16], [sym("ret")]])
    p_epi = xa_be_a64_peephole(
        [
            [sym("lbl"), "pe"],
            [sym("cbz"), 0, 10],
            [sym("adr-ldr-x"), 0, "xsym_a"],
            [sym("ret")],
            [sym("lbl"), 10],
            [sym("adr-ldr-x"), 0, "xsym_a"],
            [sym("ret")]
        ]
    )
    p_xq = xa_be_a64_peephole(
        [
            [sym("lbl"), "px"],
            [sym("cbz"), 0, 10],
            [sym("adr-ldr-x"), 0, "xq_0"],
            [sym("ret")],
            [sym("lbl"), 10],
            [sym("adr-ldr-x"), 0, "xq_0"],
            [sym("ret")]
        ]
    )
    pp_cneg = xa_be_a64_post_peep(
        [
            [sym("lbl"), "pc"],
            [sym("cmp-i"), 1, 0],
            [sym("neg-r"), 4, 1],
            [sym("cset"), 3, "lt"],
            [sym("cmp-i"), 3, 0],
            [sym("csel"), 1, 4, 1, "ne"],
            [sym("mov-rr"), 0, 1],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ],
        {},
        None,
        None
    )
    pp_ubw = xa_be_a64_post_peep(
        [
            [sym("lbl"), "pw"],
            [sym("ubfm"), 2, 0, 0, 31],
            [sym("stur-w"), 2, 1, 32],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ],
        {},
        None,
        None
    )
    pp_ubw_mv = xa_be_a64_post_peep(
        [
            [sym("lbl"), "pw2"],
            [sym("ubfm"), 2, 0, 0, 31],
            [sym("stur-w"), 2, 1, 32],
            [sym("str-x"), 31, 28, 224],
            [sym("ret")]
        ],
        {},
        None,
        True
    )
    ok = (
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
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            xa_be_a64_ir_has_op_p(pp_ubw_mv, sym("ubfm"))
                                                                                                            if (not al_truthy(xa_be_a64_ir_has_op_p(pp_ubw, sym("ubfm"))))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(pp_ubw, [sym("stur-w"), 0, 1, 32]))
                                                                                                        else None
                                                                                                    )
                                                                                                    if (not al_truthy(xa_be_a64_ir_has_op_p(pp_cneg, sym("cset"))))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xa_be_a64_ir_has_exact_op_p(pp_cneg, [sym("csneg"), 1, 1, 1, "ge"]))
                                                                                                else None
                                                                                            )
                                                                                            if al_num_eq(xa_be_a64_ir_count_op_loop(p_xq, sym("adr-ldr-x"), 0), 2)
                                                                                            else None
                                                                                        )
                                                                                        if al_num_eq(xa_be_a64_ir_count_op_loop(p_epi, sym("adr-ldr-x"), 0), 1)
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xa_be_a64_ir_has_exact_op_p(p_m17, [sym("stur-x"), 16, 29, -16]))
                                                                                    else None
                                                                                )
                                                                                if (not al_truthy(xa_be_a64_ir_has_op_p(p_ubf, sym("and-bm"))))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xa_be_a64_ir_has_exact_op_p(p_ubf, [sym("ubfm"), 0, 0, 61, 4]))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xa_be_a64_ir_has_exact_op_p(rot_ir, [sym("tbnz"), 1, 63, 10]))
                                                                        else None
                                                                    )
                                                                    if al_truthy(ven_ok)
                                                                    else None
                                                                )
                                                                if (not al_truthy(xa_be_a64_ir_has_op_p(ir_rv, sym("stur-q"))))
                                                                else None
                                                            )
                                                            if al_truthy(xa_be_a64_ir_has_op_p(ir_rv, sym("v-dup-d")))
                                                            else None
                                                        )
                                                        if al_truthy(xa_be_a64_ir_has_op_p(ir_rv, sym("v-umov-d")))
                                                        else None
                                                    )
                                                    if (not al_truthy(xa_be_a64_ir_has_op_p(ir_m3, sym("stp-pre"))))
                                                    else None
                                                )
                                                if al_num_eq(xa_be_a64_ir_count_op_loop(ir_m1, sym("bcond"), 0), 1)
                                                else None
                                            )
                                            if (not al_truthy(xa_be_a64_ir_has_op_p(ir_m1, sym("smulh"))))
                                            else None
                                        )
                                        if (not al_truthy(xa_be_a64_ir_has_op_p(ir_m1, sym("cmp-r"))))
                                        else None
                                    )
                                    if al_num_eq(xa_be_a64_ir_count_op_loop(ir_m0, sym("bcond"), 0), 1)
                                    else None
                                )
                                if (not al_truthy(xa_be_a64_ir_has_op_p(ir_m0, sym("smulh"))))
                                else None
                            )
                            if (not al_truthy(xa_be_a64_ir_has_op_p(ir_m0, sym("cmp-r"))))
                            else None
                        )
                        if (not al_truthy(xa_be_a64_ir_has_op_p(ir_mm1, sym("smulh"))))
                        else None
                    )
                    if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_mm1, [sym("subs-r"), 0, 31, 0]))
                    else None
                )
                if (not al_truthy(xa_be_a64_ir_has_op_p(ir_m8, sym("stp-pre"))))
                else None
            )
            if (not al_truthy(xa_be_a64_ir_has_op_p(ir_m8, sym("smulh"))))
            else None
        )
        if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_m8, [sym("cmp-r-asr"), 0, 16, 3]))
        else None
    )
    if al_truthy(ok):
        return True
    else:
        raise RuntimeError(("a64 opt-codegen selftest failed: " + format_sexp(
    [
        sym("m8"),
        ir_m8,
        sym("mm1"),
        ir_mm1,
        sym("m3"),
        ir_m3,
        sym("rv"),
        ir_rv,
        sym("ven"),
        ven_ok,
        sym("rot"),
        rot_ir,
        sym("ubf"),
        p_ubf,
        sym("m17"),
        p_m17,
        sym("epi"),
        p_epi,
        sym("xq"),
        p_xq,
        sym("cneg"),
        pp_cneg,
        sym("ubw"),
        pp_ubw,
        sym("mv"),
        pp_ubw_mv
    ]
)))

