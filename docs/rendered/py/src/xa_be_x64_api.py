# [Alien pure view (python) | 249 fns, 0 structs | 4 effectful]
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Classify a hoistable stub move as `(list kind dst read-key)`: kind 'reg (GPR destination) or 'slot (8-byte
# `[rbp + off]` destination below the GC count header), read-key the GPR id or slot offset it reads (nil for an
# immediate). Only non-faulting, flag-free moves qualify; anything else is nil.
def xa_be_x64_sh_mov_info(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 1):
        d = nth(1, ins)
        s = nth(2, ins)
        if (al_num_eq(d, 4) or
            al_num_eq(d, 5) or
            al_num_eq(d, 12) or
            al_num_eq(d, 13) or
            al_num_eq(d, s) or
            al_num_eq(s, 4) or
            al_num_eq(s, 5)):
            return None
        else:
            return [sym("reg"), d, s]
    elif al_equal(__xar_case_k, 2):
        d = nth(1, ins)
        off = nth(3, ins)
        if (al_num_eq(nth(2, ins), 5) and
            (off < -8) and
            al_num_eq((off & 7), 0) and
            (not al_num_eq(d, 4)) and
            (not al_num_eq(d, 5)) and
            (not al_num_eq(d, 12)) and
            (not al_num_eq(d, 13))):
            return [sym("reg"), d, off]
        else:
            return None
    elif al_equal(__xar_case_k, 3):
        off = nth(2, ins)
        s = nth(3, ins)
        if (al_num_eq(nth(1, ins), 5) and
            (off < -8) and
            al_num_eq((off & 7), 0) and
            (not al_num_eq(s, 4)) and
            (not al_num_eq(s, 5))):
            return [sym("slot"), off, s]
        else:
            return None
    elif al_equal(__xar_case_k, 4):
        d = nth(1, ins)
        if (al_num_eq(d, 4) or al_num_eq(d, 5) or al_num_eq(d, 12) or al_num_eq(d, 13)):
            return None
        else:
            return [sym("reg"), d, None]
    elif al_equal(__xar_case_k, 142):
        off = nth(2, ins)
        if (al_num_eq(nth(1, ins), 5) and (off < -8) and al_num_eq((off & 7), 0)):
            return [sym("slot"), off, None]
        else:
            return None
    else:
        return None

# Return `(cons moves lt)` when the instructions from index `i` are 1..2 hoistable moves then `(7 lt)` to a local
# label, else nil.
def xa_be_x64_sh_stub(iv, i, n, k, acc):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(iv, i)
        op = head(ins)
        if al_num_eq(op, 7):
            lt = nth(1, ins)
            if ((k > 0) and al_truthy(xa_be_x64_peep_local_lbl_p(lt))):
                return cons(reverse(acc), lt)
            else:
                return None
        elif (k >= 2):
            return None
        elif (xa_be_x64_sh_mov_info(ins) is None):
            return None
        else:
            return xa_be_x64_sh_stub(iv, al_wrap((i + 1)), n, al_wrap((k + 1)), cons(ins, acc))

# True when the access `[disp, disp + w)` overlaps the 8-byte slot at `off`.
def xa_be_x64_sh_overlap_p(disp, w, off):
    return (al_bool((disp < al_wrap((off + 8)))) and al_bool((al_wrap((disp + w)) > off)))

# Classify how `ins` touches the 8-byte frame slot `[rbp + off]`: 'kill (exact full overwrite, or the frame teardown
# `mov rsp, rbp` after which no slot is read), 'use (any read, partial or wide overlap, rbp-based address escape or
# copy, rbp as a SIB base or index, indirect call, arena call, or, when `groot` marks a counted GC-root slot, any
# call: every call is a GC safepoint that scans counted slots), or nil (no interaction).
def xa_be_x64_sh_slot_touch(ins, off, groot):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 1):
        if (not al_num_eq(nth(2, ins), 5)):
            return None
        elif al_num_eq(nth(1, ins), 4):
            return sym("kill")
        else:
            return sym("use")
    elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 142):
        if al_num_eq(nth(1, ins), 5):
            d = nth(2, ins)
            if al_num_eq(d, off):
                return sym("kill")
            elif al_truthy(xa_be_x64_sh_overlap_p(d, 8, off)):
                return sym("use")
            else:
                return None
        else:
            return None
    elif al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 151) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 128):
        if (al_num_eq(nth(1, ins), 5) and al_truthy(xa_be_x64_sh_overlap_p(nth(2, ins), 32, off))):
            return sym("use")
        else:
            return None
    elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 171) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 127):
        if (al_num_eq(nth(2, ins), 5) and al_truthy(xa_be_x64_sh_overlap_p(nth(3, ins), 32, off))):
            return sym("use")
        else:
            return None
    elif al_equal(__xar_case_k, 14):
        if al_num_eq(nth(2, ins), 5):
            return sym("use")
        else:
            return None
    elif al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 196) or al_equal(__xar_case_k, 197) or al_equal(__xar_case_k, 210) or al_equal(__xar_case_k, 120):
        if (al_num_eq(nth(2, ins), 5) or al_num_eq(nth(3, ins), 5)):
            return sym("use")
        else:
            return None
    elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 190) or al_equal(__xar_case_k, 211):
        if (al_num_eq(nth(1, ins), 5) or al_num_eq(nth(2, ins), 5)):
            return sym("use")
        else:
            return None
    elif al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73) or al_equal(__xar_case_k, 74):
        if al_num_eq(nth(1, ins), 5):
            return sym("use")
        else:
            return None
    elif al_equal(__xar_case_k, 9):
        tgt = nth(1, ins)
        if (al_truthy(groot) or (not stringp(tgt)) or (string_find(tgt, "arena", 0) >= 0)):
            return sym("use")
        else:
            return None
    elif al_equal(__xar_case_k, 54) or al_equal(__xar_case_k, 55) or al_equal(__xar_case_k, 59) or al_equal(__xar_case_k, 243) or al_equal(__xar_case_k, 244):
        return sym("use")
    else:
        return None

# True when the `pause` at index `i` is the unreachable tail of a noreturn trap call (any other `pause`, such as a
# spin-wait hint, falls through like an ordinary instruction).
def xa_be_x64_sh_pause_exit_p(iv, i):
    return (
        (
            lambda p:
                (xa_be_x64_gcd_noreturn_lbl_p(nth(1, p)) if al_num_eq(head(p), 9) else None)
        )(al_vec_ref(iv, al_wrap((i - 1))))
        if (i > 0)
        else None
    )

# At a function exit or noreturn transfer reading GPR mask `mask`, a raw slot is dead and a register is dead unless
# read; a counted GC-root slot ('groot) is not, since the frame may still be scanned (only the teardown kills it).
def xa_be_x64_sh_exit_ok_p(kind, dst, mask):
    if al_eq(kind, sym("slot")):
        return True
    elif al_eq(kind, sym("groot")):
        return None
    else:
        return al_bool(al_num_eq((mask & al_wrap((1 << (dst & 63)))), 0))

# Pop the next unvisited path start from `wl` and walk it, or succeed when every path is proven.
# local
# !unique: seen: !map
def xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen: dict[Any, Any], budget):
    if (wl is None):
        return True
    elif (head(wl) in seen):
        return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, tail(wl), seen, budget)
    else:
        return xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, xa_be_x64_sh_path_body(iv, n, head(wl)), tail(wl), map_put(seen, head(wl), True), budget)

# First instruction index of a path starting at `s`: a path start at a label (already marked covered) begins at the
# instruction after it.
def xa_be_x64_sh_path_body(iv, n, s):
    if ((s < n) and al_num_eq(head(al_vec_ref(iv, s)), 0)):
        return al_wrap((s + 1))
    else:
        return s

# Forward walk from index `i` proving that location `dst` ('reg GPR id or 'slot rbp offset) is overwritten before any
# read on every path or the function exits; local branch targets join the worklist `wl`. The shared instruction
# budget, unknown transfers and missing labels fail closed (nil).
# local
# !unique: seen: !map
def xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, i, wl, seen: dict[Any, Any], budget):
    if ((budget <= 0) or (i >= n)):
        return None
    else:
        ins = al_vec_ref(iv, i)
        op = head(ins)
        b1 = al_wrap((budget - 1))
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            if (i in seen):
                return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1)
            else:
                return xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, al_wrap((i + 1)), wl, map_put(seen, i, True), b1)
        elif al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 191):
            return xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, al_wrap((i + 1)), wl, seen, b1)
        elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6):
            tgt = nth(2, ins)
            ti = lbl_pos.get(tgt)
            if (not (ti is None)):
                return xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, al_wrap((i + 1)), cons(ti, wl), seen, b1)
            elif al_truthy(xa_be_x64_peep_local_lbl_p(tgt)):
                return None
            elif ((al_eq(kind, sym("slot")) or al_eq(kind, sym("groot"))) and
                (not al_equal(tgt, "rt_sb_stack_err"))):
                return None
            elif al_truthy(xa_be_x64_sh_exit_ok_p(kind, dst, (13360 if al_equal(tgt, "rt_sb_stack_err") else 65535))):
                return xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, al_wrap((i + 1)), wl, seen, b1)
            else:
                return None
        elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
            tgt = nth(1, ins)
            ti = lbl_pos.get(tgt)
            if (not (ti is None)):
                return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, cons(ti, wl), seen, b1)
            elif al_truthy(xa_be_x64_peep_local_lbl_p(tgt)):
                return None
            elif al_truthy(xa_be_x64_sh_exit_ok_p(kind, dst, (49160 | xa_be_x64_lv_call_use_mask(tgt, call_arity_m)))):
                return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1)
            else:
                return None
        elif al_equal(__xar_case_k, 21):
            if (al_eq(kind, sym("groot")) or al_truthy(xa_be_x64_sh_exit_ok_p(kind, dst, 61759))):
                return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1)
            else:
                return None
        elif al_equal(__xar_case_k, 60):
            return None
        elif al_equal(__xar_case_k, 75):
            if al_truthy(xa_be_x64_sh_pause_exit_p(iv, i)):
                return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1)
            else:
                return xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, al_wrap((i + 1)), wl, seen, b1)
        else:
            if (al_eq(kind, sym("slot")) or al_eq(kind, sym("groot"))):
                tc = xa_be_x64_sh_slot_touch(ins, dst, al_eq(kind, sym("groot")))
                if al_eq(tc, sym("use")):
                    return None
                elif al_eq(tc, sym("kill")):
                    return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1)
                else:
                    return xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, al_wrap((i + 1)), wl, seen, b1)
            else:
                bit = al_wrap((1 << (dst & 63)))
                u = xa_be_x64_lv_step(ins, 0, None, None, call_arity_m, 61759)
                a = xa_be_x64_lv_step(ins, 131071, None, None, call_arity_m, 61759)
                if (not al_num_eq((u & bit), 0)):
                    return None
                elif al_num_eq((a & bit), 0):
                    return xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1)
                else:
                    return xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, al_wrap((i + 1)), wl, seen, b1)

# True when every destination of `moves` is dead at instruction index `start`; slot destinations at or above `gc-lo`
# (the counted GC-root region) are walked as 'groot.
def xa_be_x64_sh_moves_dead_p(moves, iv, n, lbl_pos, start, call_arity_m, gc_lo):
    if (moves is None):
        return True
    else:
        mi = xa_be_x64_sh_mov_info(head(moves))
        k0 = head(mi)
        k = (sym("groot") if (al_eq(k0, sym("slot")) and (nth(1, mi) >= gc_lo)) else k0)
        return (
            xa_be_x64_sh_moves_dead_p(tail(moves), iv, n, lbl_pos, start, call_arity_m, gc_lo)
            if al_truthy(xa_be_x64_sh_dead_p(iv, n, lbl_pos, k, nth(1, mi), call_arity_m, [start], {}, 96))
            else None
        )

# Lowest offset of the counted GC-root slot region `[rbp - 8 * (count + 1), rbp - 16]` of a framed function, read from
# its prologue `push rbp; mov rbp, rsp; push count`; fail-closed (every slot counted) when no such prologue is found or
# the count header `[rbp - 8]` is ever written.
def xa_be_x64_sh_gc_lo(iv, n):
    pidx = xa_be_x64_sh_find_push(iv, 0, (n if (n < 16) else 16))
    if ((pidx < 0) or
        (al_wrap((pidx + 2)) >= n) or
        (not al_truthy(xa_be_x64_rtc_ins3_p(al_vec_ref(iv, al_wrap((pidx + 1))), 1, 5, 4))) or
        (not al_num_eq(head(al_vec_ref(iv, al_wrap((pidx + 2)))), 20)) or
        (not numberp(nth(1, al_vec_ref(iv, al_wrap((pidx + 2)))))) or
        (nth(1, al_vec_ref(iv, al_wrap((pidx + 2)))) < 0) or
        al_truthy(xa_be_x64_sh_hdr_written_p(iv, al_wrap((pidx + 3)), n))):
        return -1000000000
    else:
        return al_wrap((-8 - al_wrap((8 * nth(1, al_vec_ref(iv, al_wrap((pidx + 2))))))))

# Index of the first frame push `push rbp` in `iv` before index `lim`, or -1.
def xa_be_x64_sh_find_push(iv, i, lim):
    if (i >= lim):
        return -1
    elif al_truthy(xa_be_x64_gs_push_rbp_p(al_vec_ref(iv, i))):
        return i
    else:
        return xa_be_x64_sh_find_push(iv, al_wrap((i + 1)), lim)

# True when some instruction from index `i` stores to (any byte of) the count header `[rbp - 8]`.
def xa_be_x64_sh_hdr_written_p(iv, i, n):
    if (i >= n):
        return None
    elif al_truthy((
        lambda ins:
            (lambda __xar_k: ((xa_be_x64_sh_overlap_p(nth(2, ins), 32, -8) if al_num_eq(nth(1, ins), 5) else None) if al_equal(__xar_k, 3) or al_equal(__xar_k, 142) or al_equal(__xar_k, 39) or al_equal(__xar_k, 136) or al_equal(__xar_k, 144) or al_equal(__xar_k, 96) or al_equal(__xar_k, 115) or al_equal(__xar_k, 98) or al_equal(__xar_k, 151) or al_equal(__xar_k, 107) or al_equal(__xar_k, 122) or al_equal(__xar_k, 128) else None))(head(ins))
    )(al_vec_ref(iv, i))):
        return True
    else:
        return xa_be_x64_sh_hdr_written_p(iv, al_wrap((i + 1)), n)

# GPR read mask of a cmp/test flag setter (ops 10/13 read one register, 22/28 two), or -1 for any other op.
def xa_be_x64_sh_flag_src_mask(ins):
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13):
        return al_wrap((1 << (nth(1, ins) & 63)))
    elif al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28):
        return (al_wrap((1 << (nth(1, ins) & 63))) | al_wrap((1 << (nth(2, ins) & 63))))
    else:
        return -1

# Static branch prediction for hoisting: true when the `jcc cc` after flag setter `fs` is predicted taken. Against a
# constant (`cmp-ri`) or zero (`test r, r`), equality is predicted false (`ne` taken) and signed orderings taken; a
# tag/bit-mask test is predicted clean (`e` taken, `ne` not); sign/overflow traps are predicted clear. Register
# pair equality/ordering and unsigned range checks have no prior and are never hoisted.
def xa_be_x64_sh_hot_arm_p(fs, cc):
    op = head(fs)
    zero_test = (al_bool(al_num_eq(op, 28)) and al_bool(al_num_eq(nth(1, fs), nth(2, fs))))
    mask_test = (
        al_bool(al_num_eq(op, 13)) or
        (al_bool(al_num_eq(op, 28)) and al_bool((not al_truthy(zero_test))))
    )
    vs_const = (True if al_num_eq(op, 10) else zero_test)
    k = xa_be_x64_sh_cc_class(cc)
    if al_num_eq(k, 4):
        return True
    elif al_truthy(mask_test):
        return al_bool(al_num_eq(k, 1))
    elif (not al_truthy(vs_const)):
        return None
    else:
        return (al_bool(al_num_eq(k, 2)) or al_bool(al_num_eq(k, 3)))

# Classify a condition-code string by its bytes: 1 `e`, 2 `ne`, 3 signed ordering (`g`/`ge`/`l`/`le`), 4 `ns`/`no`,
# 0 anything else.
def xa_be_x64_sh_cc_class(cc):
    n = al_len(cc)
    if al_num_eq(n, 1):
        c0 = al_at(cc, 0)
        if al_num_eq(c0, 101):
            return 1
        elif (al_num_eq(c0, 103) or al_num_eq(c0, 108)):
            return 3
        else:
            return 0
    elif al_num_eq(n, 2):
        c0 = al_at(cc, 0)
        c1 = al_at(cc, 1)
        if (al_num_eq(c0, 110) and al_num_eq(c1, 101)):
            return 2
        elif ((al_num_eq(c0, 103) or al_num_eq(c0, 108)) and al_num_eq(c1, 101)):
            return 3
        elif (al_num_eq(c0, 110) and (al_num_eq(c1, 115) or al_num_eq(c1, 111))):
            return 4
        else:
            return 0
    else:
        return 0

# GPR write mask of hoistable `moves`.
def xa_be_x64_sh_moves_wmask(moves, acc):
    if (moves is None):
        return acc
    else:
        mi = xa_be_x64_sh_mov_info(head(moves))
        return xa_be_x64_sh_moves_wmask(tail(moves), ((acc | al_wrap((1 << (nth(1, mi) & 63)))) if al_eq(head(mi), sym("reg")) else acc))

# Location keys (GPR ids 0..15 and negative slot offsets) that `moves` read or write, prepended onto `acc`.
def xa_be_x64_sh_locs(moves, acc):
    if (moves is None):
        return acc
    else:
        mi = xa_be_x64_sh_mov_info(head(moves))
        a1 = cons(nth(1, mi), acc)
        return xa_be_x64_sh_locs(tail(moves), (a1 if (nth(2, mi) is None) else cons(nth(2, mi), a1)))

# True when any key in `ks` is in `m`.
def xa_be_x64_sh_any_key_p(ks, m):
    if (ks is None):
        return None
    elif (head(ks) in m):
        return True
    else:
        return xa_be_x64_sh_any_key_p(tail(ks), m)

# Add every key in `ks` to `m`.
def xa_be_x64_sh_put_keys(ks, m):
    if (ks is None):
        return m
    else:
        return xa_be_x64_sh_put_keys(tail(ks), map_put(m, head(ks), True))

# Map each local label to its instruction index.
# local
# !unique: m: !map
def xa_be_x64_sh_lbl_pos(iv, i, n, m: dict[Any, Any]) -> dict[Any, Any]:
    if (i >= n):
        return m
    else:
        ins = al_vec_ref(iv, i)
        return xa_be_x64_sh_lbl_pos(iv, al_wrap((i + 1)), n, (
            map_put(m, nth(1, ins), i)
            if (al_num_eq(head(ins), 0) and al_truthy(xa_be_x64_peep_local_lbl_p(nth(1, ins))))
            else m
        ))

# Map every label defined in `iv` from index `i` onward (both local labels and non-local intra-function labels such as
# switch `xjta_*` / `xjtd_*` blocks) so CFG walks never mistake an internal target for an external exit.
# local
# !unique: m: !map
def xa_be_x64_sh_body_lbl_pos(iv, i, n, m: dict[Any, Any]) -> dict[Any, Any]:
    if (i >= n):
        return m
    else:
        ins = al_vec_ref(iv, i)
        return xa_be_x64_sh_body_lbl_pos(iv, al_wrap((i + 1)), n, (map_put(m, nth(1, ins), i) if al_num_eq(head(ins), 0) else m))

# True when `iv` from index `i` contains `(140 "e" _)` (`sete`), the idiom that can seed fixnum-flag implications.
def xa_be_x64_sh_has_sete_p(iv, i, n):
    if (i >= n):
        return None
    elif al_truthy((
        lambda ins:
            (al_bool(al_num_eq(head(ins), 140)) and al_equal(nth(1, ins), "e"))
    )(al_vec_ref(iv, i))):
        return True
    else:
        return xa_be_x64_sh_has_sete_p(iv, al_wrap((i + 1)), n)

# True when any move in `moves` stores a register into a frame slot (`mov [rbp + off], r`): alien-ir-verify carries
# fixnum provenance ('fx) through every aligned rbp slot, counted GC root or raw area alike, and a reload restores
# it, so such a store must stay below the fixnum-proving `test r, 7`.
def xa_be_x64_sh_moves_reg_store_p(moves):
    if (moves is None):
        return None
    elif al_truthy((
        lambda ins:
            (al_bool(al_num_eq(head(ins), 3)) and al_bool(al_num_eq(nth(1, ins), 5)))
    )(head(moves))):
        return True
    else:
        return xa_be_x64_sh_moves_reg_store_p(tail(moves))

# True when any move in `moves` copies or stores a register (`mov-rr` / `mov-mr`): only those can read the witness
# register an implied `test f, f` guard proves, since a slot load or an immediate never reads a register.
def xa_be_x64_sh_moves_read_reg_p(moves):
    if (moves is None):
        return None
    elif al_truthy((lambda op: (al_bool(al_num_eq(op, 1)) or al_bool(al_num_eq(op, 3))))(head(head(moves)))):
        return True
    else:
        return xa_be_x64_sh_moves_read_reg_p(tail(moves))

# True when the straight-line code from index `i` back toward the block start definitely writes register `r` (a
# plain move, load, lea, cmov or ALU write) or calls out before reaching any `(141 f)` that could complete a `sete`
# idiom for flag `f`: alien-ir-verify kills an implication `(f . w)` on every write of `f` or `w` and on every call,
# so with `r` = `f`, or `r` = a would-be witness `w`, no implied proof through it reaches the following `test f, f`.
# A label, a transfer or `(141 f)` ends the scan with nil (an implication may reach the test).
def xa_be_x64_sh_reg_killed_p(iv, i, r, f):
    if (i < 0):
        return None
    else:
        ins = al_vec_ref(iv, i)
        op = head(ins)
        if (al_num_eq(op, 0) or
            al_num_eq(op, 5) or
            al_num_eq(op, 6) or
            al_num_eq(op, 7) or
            al_num_eq(op, 8) or
            al_num_eq(op, 21) or
            al_num_eq(op, 60)):
            return None
        elif al_num_eq(op, 141):
            if al_num_eq(nth(1, ins), f):
                return None
            else:
                return xa_be_x64_sh_reg_killed_p(iv, al_wrap((i - 1)), r, f)
        elif (al_num_eq(op, 9) or al_num_eq(op, 59)):
            return True
        elif (al_num_eq(op, 76) and al_num_eq(nth(2, ins), r)):
            return True
        elif ((al_num_eq(op, 1) or
                al_num_eq(op, 2) or
                al_num_eq(op, 4) or
                al_num_eq(op, 14) or
                al_num_eq(op, 11) or
                al_num_eq(op, 12) or
                al_num_eq(op, 23) or
                al_num_eq(op, 24) or
                al_num_eq(op, 25) or
                al_num_eq(op, 26) or
                al_num_eq(op, 27) or
                al_num_eq(op, 31) or
                al_num_eq(op, 32) or
                al_num_eq(op, 33) or
                al_num_eq(op, 34) or
                al_num_eq(op, 35) or
                al_num_eq(op, 36) or
                al_num_eq(op, 37)) and
            al_num_eq(nth(1, ins), r)):
            return True
        else:
            return xa_be_x64_sh_reg_killed_p(iv, al_wrap((i - 1)), r, f)

# True when every register a `mov-rr` / `mov-mr` in `moves` reads is killed before the flag test at `fi`
# (xa-be-x64-sh-reg-killed-p), so none of them can be the witness of an implied proof on flag `f`.
def xa_be_x64_sh_srcs_killed_p(moves, iv, fi, f):
    if (moves is None):
        return True
    elif al_truthy((
        lambda ins:
            (
                lambda op:
                    (
                        (al_bool(al_num_eq(op, 1)) or al_bool(al_num_eq(op, 3))) and
                        al_bool((not al_truthy(xa_be_x64_sh_reg_killed_p(iv, al_wrap((fi - 1)), (nth(2, ins) if al_num_eq(op, 1) else nth(3, ins)), f))))
                    )
            )(head(ins))
    )(head(moves))):
        return None
    else:
        return xa_be_x64_sh_srcs_killed_p(tail(moves), iv, fi, f)

# True when inserting `moves` before flag setter `iv[fi]` would split a multi-instruction fixnum guard (`or + test 7`,
# `mov-rm + test 7`, `and 7 + test/cmp 0`), move a register store above a fixnum-proving `test r, 7`, or move a
# register copy/store above the `test f, f; jne` of a function holding the `sete` idiom when an implied fixnum proof
# may reach it through a register the move reads: only the `ne` edge carries one (alien-ir-verify
# xav-impl-guard-edge; `je` is never a hot arm of `test f, f`), and none survives an in-block write of `f` or of the
# witness (xa-be-x64-sh-reg-killed-p).
def xa_be_x64_sh_guard_hazard_p(iv, fi, moves, has_sete_p):
    fs = al_vec_ref(iv, fi)
    op = head(fs)
    prev = (al_vec_ref(iv, al_wrap((fi - 1))) if (fi > 0) else None)
    pop = (-1 if (prev is None) else head(prev))
    if (al_num_eq(op, 13) and al_equal(nth(2, fs), 7)):
        return (
            True
            if (al_num_eq(pop, 25) and al_num_eq(nth(1, prev), nth(1, fs)))
            else (
                True
                if (al_num_eq(pop, 2) and al_num_eq(nth(1, prev), nth(1, fs)) and al_num_eq(nth(2, prev), 5))
                else xa_be_x64_sh_moves_reg_store_p(moves)
            )
        )
    elif ((al_num_eq(op, 28) and al_num_eq(nth(1, fs), nth(2, fs))) or
        (al_num_eq(op, 10) and al_equal(nth(2, fs), 0))):
        return (
            True
            if (al_num_eq(pop, 31) and al_num_eq(nth(1, prev), nth(1, fs)) and al_equal(nth(2, prev), 7))
            else (
                (
                    (
                        (
                            (
                                al_bool((not al_truthy(xa_be_x64_sh_reg_killed_p(iv, al_wrap((fi - 1)), nth(1, fs), nth(1, fs))))) and
                                al_bool((not al_truthy(xa_be_x64_sh_srcs_killed_p(moves, iv, fi, nth(1, fs)))))
                            )
                            if al_truthy(xa_be_x64_sh_moves_read_reg_p(moves))
                            else None
                        )
                        if al_equal(nth(1, al_vec_ref(iv, al_wrap((fi + 1)))), "ne")
                        else None
                    )
                    if al_num_eq(op, 28)
                    else None
                )
                if al_truthy(has_sete_p)
                else None
            )
        )
    else:
        return None

# Index of the first local label after the entry label (the end of the straight-line entry prefix), or `n`.
def xa_be_x64_sh_first_lbl(iv, i, n):
    if (i >= n):
        return n
    elif (al_num_eq(head(al_vec_ref(iv, i)), 0) and
        al_truthy(xa_be_x64_peep_local_lbl_p(nth(1, al_vec_ref(iv, i))))):
        return i
    else:
        return xa_be_x64_sh_first_lbl(iv, al_wrap((i + 1)), n)

# Collect rewrites `(list flag-idx jcc-idx moves lt)` for every `cmp/test; (5 cc Ls)` past the entry prefix whose
# stub moves leave the flag setter's inputs intact, preserve fixnum-guard R1 patterns, and are dead on fall-through.
# A candidate touching a location an earlier accepted candidate touches is skipped, so rewrites stay independent.
def xa_be_x64_sh_collect(iv, i, n, lbl_pos, call_arity_m, safe_min, gc_lo, has_sete_p, touched, acc):
    if (i >= n):
        return reverse(acc)
    else:
        ins = al_vec_ref(iv, i)
        if (al_num_eq(head(ins), 5) and al_truthy(xa_be_x64_peep_local_lbl_p(nth(2, ins)))):
            fs = al_vec_ref(iv, al_wrap((i - 1)))
            fm = (xa_be_x64_sh_flag_src_mask(fs) if al_truthy(xa_be_x64_sh_hot_arm_p(fs, nth(1, ins))) else -1)
            si = (None if (fm < 0) else lbl_pos.get(nth(2, ins)))
            sb = (None if (si is None) else xa_be_x64_sh_stub(iv, al_wrap((si + 1)), n, 0, None))
            ks = (None if (sb is None) else xa_be_x64_sh_locs(head(sb), None))
            if ((not (sb is None)) and
                (not al_equal(tail(sb), nth(2, ins))) and
                (not (lbl_pos.get(tail(sb)) is None)) and
                al_num_eq((fm & xa_be_x64_sh_moves_wmask(head(sb), 0)), 0) and
                al_truthy(xa_be_x64_sh_moves_safe_p(head(sb), safe_min)) and
                (not al_truthy(xa_be_x64_sh_guard_hazard_p(iv, al_wrap((i - 1)), head(sb), has_sete_p))) and
                (not al_truthy(xa_be_x64_sh_any_key_p(ks, touched))) and
                al_truthy(xa_be_x64_sh_moves_dead_p(head(sb), iv, n, lbl_pos, al_wrap((i + 1)), call_arity_m, gc_lo))):
                return xa_be_x64_sh_collect(iv, al_wrap((i + 1)), n, lbl_pos, call_arity_m, safe_min, gc_lo, has_sete_p, xa_be_x64_sh_put_keys(ks, touched), cons([al_wrap((i - 1)), i, head(sb), tail(sb)], acc))
            else:
                return xa_be_x64_sh_collect(iv, al_wrap((i + 1)), n, lbl_pos, call_arity_m, safe_min, gc_lo, has_sete_p, touched, acc)
        else:
            return xa_be_x64_sh_collect(iv, al_wrap((i + 1)), n, lbl_pos, call_arity_m, safe_min, gc_lo, has_sete_p, touched, acc)

# Rebuild the IR inserting each candidate's moves before its flag setter (`ins-m`) and retargeting its branch (`tgt-m`).
def xa_be_x64_sh_apply(iv, i, n, ins_m, tgt_m, acc):
    if (i >= n):
        return reverse(acc)
    else:
        ins = al_vec_ref(iv, i)
        pre = ins_m.get(i)
        acc1 = (acc if (pre is None) else xa_rev_prepend(pre, acc))
        nt = tgt_m.get(i)
        return xa_be_x64_sh_apply(iv, al_wrap((i + 1)), n, ins_m, tgt_m, cons((ins if (nt is None) else [5, nth(1, ins), nt]), acc1))

# Index candidate rewrites as `(cons flag-idx -> moves, jcc-idx -> lt)` maps.
def xa_be_x64_sh_maps(cands, ins_m, tgt_m):
    if (cands is None):
        return cons(ins_m, tgt_m)
    else:
        c = head(cands)
        return xa_be_x64_sh_maps(tail(cands), map_put(ins_m, nth(0, c), nth(2, c)), map_put(tgt_m, nth(1, c), nth(3, c)))

# True when every slot destination among `moves` lies at or above `safe-min` (slots below it may be aliased).
def xa_be_x64_sh_moves_safe_p(moves, safe_min):
    if (moves is None):
        return True
    elif al_truthy((
        lambda mi:
            (al_eq(head(mi), sym("slot")) and al_bool((nth(1, mi) < safe_min)))
    )(xa_be_x64_sh_mov_info(head(moves)))):
        return None
    else:
        return xa_be_x64_sh_moves_safe_p(tail(moves), safe_min)

# True when the stub starting after a label at `xs` is 1..2 hoistable moves then a jump to a local label.
def xa_be_x64_sh_stub_list_p(xs, k):
    if (xs is None):
        return None
    elif al_num_eq(head(head(xs)), 7):
        return (xa_be_x64_peep_local_lbl_p(nth(1, head(xs))) if (k > 0) else None)
    elif (k >= 2):
        return None
    elif (xa_be_x64_sh_mov_info(head(xs)) is None):
        return None
    else:
        return xa_be_x64_sh_stub_list_p(tail(xs), al_wrap((k + 1)))

# Branch-site edge-stub hoisting over one function's IR; declined when the frame pointer escapes (`l.fp.get`), when
# the function exits an arena or installs a catch handler, and for slot stores below `safe-min` (alloca region).
def xa_be_x64_stub_hoist(ir, has_fp_get_p, call_arity_m, safe_min):
    if ((ir is None) or al_truthy(has_fp_get_p)):
        return ir
    else:
        pf = xa_be_x64_steady_prescan(ir, None, None, None, 0)
        if (al_num_eq((pf & 1), 1) and al_num_eq((pf & 4), 0)):
            return xa_be_x64_stub_hoist_run(ir, call_arity_m, safe_min)
        else:
            return ir

# Stub-hoisting machinery for a function whose prechecks passed: label map, candidate collection, rewrite and
# join-reload forwarding.
def xa_be_x64_stub_hoist_run(ir, call_arity_m, safe_min):
    if (ir is None):
        return ir
    else:
        iv = xa_air_list_to_vec(ir)
        n = al_len(iv)
        body0 = xa_be_x64_gs_skip_lbls(iv, 0, n)
        lbl_pos = xa_be_x64_sh_body_lbl_pos(iv, body0, n, {})
        start = xa_be_x64_sh_first_lbl(iv, 1, n)
        cands = (
            None
            if (start >= n)
            else xa_be_x64_sh_collect(iv, al_wrap((start + 1)), n, lbl_pos, call_arity_m, safe_min, xa_be_x64_sh_gc_lo(iv, n), xa_be_x64_sh_has_sete_p(iv, body0, n), {}, None)
        )
        if (cands is None):
            return ir
        else:
            ms = xa_be_x64_sh_maps(cands, {}, {})
            return xa_be_x64_join_reload_fwd(xa_be_x64_sh_apply(iv, 0, n, head(ms), tail(ms), None))

# The register `r` with `[rbp + off] == r` guaranteed on the edge leaving index `j` (a store at `j`, or a store at
# `j - 1` followed by a register-only cmp/test at `j`), or nil.
def xa_be_x64_jrf_fact(iv, j, off):
    if (j < 0):
        return None
    else:
        ins = al_vec_ref(iv, j)
        if (al_num_eq(head(ins), 3) and al_num_eq(nth(1, ins), 5) and al_num_eq(nth(2, ins), off)):
            return nth(3, ins)
        elif ((xa_be_x64_sh_flag_src_mask(ins) >= 0) and (j > 0)):
            p = al_vec_ref(iv, al_wrap((j - 1)))
            if (al_num_eq(head(p), 3) and al_num_eq(nth(1, p), 5) and al_num_eq(nth(2, p), off)):
                return nth(3, p)
            else:
                return None
        else:
            return None

# Collect, per local label, the list of predecessor facts for jumps (`r`, or 'bad), and mark labels whose address
# escapes (RIP-relative use or data reference) as 'bad.
# local
# !unique: m: !map
def xa_be_x64_jrf_preds(iv, i, n, lbl_pos, m: dict[Any, Any]) -> dict[Any, Any]:
    if (i >= n):
        return m
    else:
        ins = al_vec_ref(iv, i)
        op = head(ins)
        l = (nth(2, ins) if (al_num_eq(op, 5) or al_num_eq(op, 6) or al_num_eq(op, 15) or al_num_eq(op, 16)) else (nth(1, ins) if (al_num_eq(op, 7) or al_num_eq(op, 8) or al_num_eq(op, 17) or al_num_eq(op, 47)) else None))
        if ((l is None) or (not (l in lbl_pos))):
            return xa_be_x64_jrf_preds(iv, al_wrap((i + 1)), n, lbl_pos, m)
        else:
            tgt = lbl_pos.get(l)
            first = xa_be_x64_gs_skip_lbls(iv, tgt, n)
            ld = (al_vec_ref(iv, first) if (first < n) else None)
            off = (nth(3, ld) if (pairp(ld) and al_num_eq(head(ld), 2) and al_num_eq(nth(2, ld), 5)) else None)
            f = (sym("bad") if (off is None) else (xa_be_x64_jrf_fact(iv, al_wrap((i - 1)), off) if (al_num_eq(op, 5) or al_num_eq(op, 6) or al_num_eq(op, 7) or al_num_eq(op, 8)) else sym("bad")))
            old = m.get(l)
            return xa_be_x64_jrf_preds(iv, al_wrap((i + 1)), n, lbl_pos, map_put(m, l, cons((sym("bad") if (f is None) else f), (None if (old is None) else old))))

# True when every element of `fs` is the register `r`.
def xa_be_x64_jrf_all_p(fs, r):
    if (fs is None):
        return True
    elif al_equal(head(fs), r):
        return xa_be_x64_jrf_all_p(tail(fs), r)
    else:
        return None

# Rewrite pass: for each label run starting a reload `(2 d 5 off)`, forward the agreed register when the fall-through
# predecessor (if any) and every jump predecessor store the same register to the slot.
def xa_be_x64_jrf_rw(iv, i, n, pm, acc):
    if (i >= n):
        return reverse(acc)
    else:
        ins = al_vec_ref(iv, i)
        if (al_num_eq(head(ins), 2) and
            al_num_eq(nth(2, ins), 5) and
            (i > 0) and
            al_num_eq(head(al_vec_ref(iv, al_wrap((i - 1)))), 0)):
            ls = xa_be_x64_jrf_run_lbls(iv, al_wrap((i - 1)), None)
            lstart = al_wrap((i - xa_list_len(ls)))
            prev = (al_vec_ref(iv, al_wrap((lstart - 1))) if (lstart > 0) else None)
            falls = (pairp(prev) and al_bool((not al_truthy(xa_be_x64_jrf_term_p(prev)))))
            ff = (xa_be_x64_jrf_fact(iv, al_wrap((lstart - 1)), nth(3, ins)) if al_truthy(falls) else None)
            jf = xa_be_x64_jrf_label_facts(ls, pm, None)
            r = (None if al_eq(jf, sym("bad")) else (ff if al_truthy(falls) else (head(jf) if pairp(jf) else None)))
            if ((not (r is None)) and
                (not al_eq(jf, sym("bad"))) and
                al_truthy(xa_be_x64_jrf_all_p(jf, r)) and
                (not al_num_eq(r, 4)) and
                (not al_num_eq(r, 5)) and
                (not al_num_eq(r, 11))):
                return xa_be_x64_jrf_rw(iv, al_wrap((i + 1)), n, pm, (acc if al_num_eq(r, nth(1, ins)) else cons([1, nth(1, ins), r], acc)))
            else:
                return xa_be_x64_jrf_rw(iv, al_wrap((i + 1)), n, pm, cons(ins, acc))
        else:
            return xa_be_x64_jrf_rw(iv, al_wrap((i + 1)), n, pm, cons(ins, acc))

# Labels of the run of consecutive label instructions ending at index `j` (scanning backwards).
def xa_be_x64_jrf_run_lbls(iv, j, acc):
    if ((j >= 0) and al_num_eq(head(al_vec_ref(iv, j)), 0)):
        return xa_be_x64_jrf_run_lbls(iv, al_wrap((j - 1)), cons(nth(1, al_vec_ref(iv, j)), acc))
    else:
        return acc

# True when `ins` never falls through (unconditional jump, return or indirect jump). A `pause` is treated as
# falling through, which only forgoes forwarding after an unreachable trap tail.
def xa_be_x64_jrf_term_p(ins):
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 60):
        return True
    else:
        return None

# Concatenate the jump-predecessor facts of labels `ls`; 'bad when any label is non-local or has a bad fact.
def xa_be_x64_jrf_label_facts(ls, pm, acc):
    if (ls is None):
        return acc
    elif (not al_truthy(xa_be_x64_peep_local_lbl_p(head(ls)))):
        return sym("bad")
    else:
        fs = pm.get(head(ls))
        if al_truthy(xa_be_x64_jrf_any_bad_p(fs)):
            return sym("bad")
        else:
            return xa_be_x64_jrf_label_facts(tail(ls), pm, xa_append_fast(fs, acc))

# True when the fact list `fs` contains 'bad.
def xa_be_x64_jrf_any_bad_p(fs):
    if (fs is None):
        return None
    elif al_eq(head(fs), sym("bad")):
        return True
    else:
        return xa_be_x64_jrf_any_bad_p(tail(fs))

# Join-reload forwarding over a function's IR.
def xa_be_x64_join_reload_fwd(ir):
    iv = xa_air_list_to_vec(ir)
    n = al_len(iv)
    lbl_pos = xa_be_x64_sh_lbl_pos(iv, 0, n, {})
    pm = xa_be_x64_jrf_preds(iv, 0, n, lbl_pos, {})
    return xa_be_x64_jrf_rw(iv, 0, n, pm, None)

# True when `ins` is the 3-field instruction `(op a b)` over fixnum operands (no generic list equality).
def xa_be_x64_rtc_ins3_p(ins, op, a, b):
    return (
        al_bool(al_num_eq(head(ins), op)) and
        (al_bool(al_num_eq(nth(1, ins), a)) and al_bool(al_num_eq(nth(2, ins), b)))
    )

# True for the MV-marker clear `mov qword gs:[224], 0`.
def xa_be_x64_rtc_mv_clear_p(ins):
    return (
        al_bool(al_num_eq(head(ins), 150)) and
        (al_bool(al_num_eq(nth(1, ins), 224)) and al_equal(nth(2, ins), 0))
    )

# Return the epilogue instructions starting `xs` (callee-saved restores from rbp slots, `mov rsp, rbp; pop rbp`)
# when they end in `ret`, as `(cons epi-list rest-after-ret)`, else nil.
def xa_be_x64_rtc_epi(xs, k, acc):
    if (xs is None):
        return None
    elif ((k < 5) and
        al_num_eq(head(head(xs)), 2) and
        al_num_eq(nth(2, head(xs)), 5) and
        (nth(3, head(xs)) < 0) and
        al_truthy((
            lambda r:
                (
                    al_bool(al_num_eq(r, 3)) or
                    (
                        al_bool(al_num_eq(r, 12)) or
                        (al_bool(al_num_eq(r, 13)) or (al_bool(al_num_eq(r, 14)) or al_bool(al_num_eq(r, 15))))
                    )
                )
        )(nth(1, head(xs))))):
        return xa_be_x64_rtc_epi(tail(xs), al_wrap((k + 1)), cons(head(xs), acc))
    elif (al_truthy(xa_be_x64_rtc_ins3_p(head(xs), 1, 4, 5)) and
        pairp(tail(xs)) and
        al_num_eq(head(nth(1, xs)), 19) and
        al_num_eq(nth(1, nth(1, xs)), 5) and
        pairp(tail(tail(xs))) and
        al_num_eq(head(nth(2, xs)), 21)):
        return cons(reverse(cons([19, 5], cons([1, 4, 5], acc))), tail(tail(tail(xs))))
    else:
        return None

# One combined list scan deciding the steady-state peephole passes for a function, returned as a bit mask:
# 1 a stub-hoisting candidate (a predicted-taken `cmp/test; jcc` targets a hoistable stub), 2 a convertible runtime
# call-then-return, 4 an arena call or catch-frame push (stub hoisting declined), 8 a frame-address escape (rbp-based
# `lea`) or catch-frame push (tail-call conversion declined).
def xa_be_x64_steady_prescan(xs, prev, stubs, jccs, flags):
    if (xs is None):
        if (pairp(jccs) and
            pairp(stubs) and
            al_truthy(xa_be_x64_sh_any_key_p(jccs, xa_be_x64_sh_put_keys(stubs, {})))):
            return (flags | 1)
        else:
            return flags
    else:
        ins = head(xs)
        op = head(ins)
        if al_num_eq(op, 0):
            return xa_be_x64_steady_prescan(tail(xs), ins, (
                cons(nth(1, ins), stubs)
                if (al_truthy(xa_be_x64_peep_local_lbl_p(nth(1, ins))) and
                    al_truthy(xa_be_x64_sh_stub_list_p(tail(xs), 0)))
                else stubs
            ), jccs, flags)
        elif al_num_eq(op, 5):
            return xa_be_x64_steady_prescan(tail(xs), ins, stubs, (
                cons(nth(2, ins), jccs)
                if (pairp(prev) and
                    (xa_be_x64_sh_flag_src_mask(prev) >= 0) and
                    al_truthy(xa_be_x64_peep_local_lbl_p(nth(2, ins))) and
                    al_truthy(xa_be_x64_sh_hot_arm_p(prev, nth(1, ins))))
                else jccs
            ), flags)
        elif al_num_eq(op, 9):
            tgt = nth(1, ins)
            f1 = ((flags | 4) if ((not stringp(tgt)) or (not (string_find(tgt, "arena", 0) < 0))) else flags)
            f2 = (
                (f1 | 2)
                if (al_num_eq((f1 & 2), 0) and
                    al_truthy(xa_be_x64_peep_rt_sv_p(tgt)) and
                    (not (xa_be_x64_rtc_epi((
                        tail(tail(xs))
                        if (pairp(tail(xs)) and al_truthy(xa_be_x64_rtc_mv_clear_p(nth(1, xs))))
                        else tail(xs)
                    ), 0, None) is None)))
                else f1
            )
            return xa_be_x64_steady_prescan(tail(xs), ins, stubs, jccs, f2)
        elif (al_num_eq(op, 71) and al_num_eq(nth(1, ins), 208)):
            return xa_be_x64_steady_prescan(tail(xs), ins, stubs, jccs, (flags | 12))
        elif al_truthy(xa_be_x64_sh_rbp_escape_p(ins)):
            return xa_be_x64_steady_prescan(tail(xs), ins, stubs, jccs, (flags | 12))
        else:
            return xa_be_x64_steady_prescan(tail(xs), ins, stubs, jccs, flags)

# True when `ins` lets the frame address escape: an rbp-based `lea` (base or SIB index), a register copy of rbp other
# than the teardown `mov rsp, rbp`, or rbp stored to memory or thread context.
def xa_be_x64_sh_rbp_escape_p(ins):
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, 14):
        return al_bool(al_num_eq(nth(2, ins), 5))
    elif al_equal(__xar_case_k, 148):
        return (al_bool(al_num_eq(nth(2, ins), 5)) or al_bool(al_num_eq(nth(3, ins), 5)))
    elif al_equal(__xar_case_k, 1):
        return (al_bool(al_num_eq(nth(2, ins), 5)) and al_bool((not al_num_eq(nth(1, ins), 4))))
    elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 190) or al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73) or al_equal(__xar_case_k, 74) or al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 145):
        return al_bool(al_num_eq(nth(3, ins), 5))
    elif al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 79):
        return al_bool(al_num_eq(nth(2, ins), 5))
    else:
        return None

# Run the steady-state peephole passes a prescan mask selected: stub hoisting (with join-reload forwarding), then
# the runtime tail-call conversion. Declined wholesale when the frame pointer escapes (`l.fp.get`) and in sandbox or
# module-less builds.
def xa_be_x64_steady_peep(ir, fr, has_fp_get_p, call_arity_m, safe_min, cmod_out):
    if ((ir is None) or
        al_truthy(has_fp_get_p) or
        (cmod_out is None) or
        al_truthy(xa_cmod_sandbox_p(cmod_out))):
        return ir
    else:
        pf = xa_be_x64_steady_prescan(ir, None, None, None, 0)
        ir1 = (
            xa_be_x64_stub_hoist_run(ir, call_arity_m, safe_min)
            if (al_num_eq((pf & 1), 1) and al_num_eq((pf & 4), 0))
            else ir
        )
        if (al_num_eq((pf & 2), 2) and
            al_num_eq((pf & 8), 0) and
            (not (xa_be_x64_fr_alloca_base(fr) < 0)) and
            al_truthy(xa_be_x64_rt_tailcall_any_p(ir1))):
            return xa_be_x64_rt_tailcall(ir1, None)
        else:
            return ir1

# True when `xa-be-x64-rt-tailcall` would rewrite some call of `xs` (its first rewrite site is the first position
# passing the same test), so a list without one is kept as is.
def xa_be_x64_rt_tailcall_any_p(xs):
    if (xs is None):
        return None
    elif al_truthy((
        lambda ins:
            (
                (
                    (
                        lambda r1:
                            al_bool((not (xa_be_x64_rtc_epi(r1, 0, None) is None)))
                    )((
                            tail(tail(xs))
                            if (pairp(tail(xs)) and al_truthy(xa_be_x64_rtc_mv_clear_p(nth(1, xs))))
                            else tail(xs)
                        ))
                    if al_truthy(xa_be_x64_peep_rt_sv_p(nth(1, ins)))
                    else None
                )
                if al_num_eq(head(ins), 9)
                else None
            )
    )(head(xs))):
        return True
    else:
        return xa_be_x64_rt_tailcall_any_p(tail(xs))

# Rewrite every eligible runtime call-then-return into a tail jump.
def xa_be_x64_rt_tailcall(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        if (al_num_eq(head(ins), 9) and al_truthy(xa_be_x64_peep_rt_sv_p(nth(1, ins)))):
            r1 = (
                tail(tail(xs))
                if (pairp(tail(xs)) and al_truthy(xa_be_x64_rtc_mv_clear_p(nth(1, xs))))
                else tail(xs)
            )
            ep = xa_be_x64_rtc_epi(r1, 0, None)
            if (ep is None):
                return xa_be_x64_rt_tailcall(tail(xs), cons(ins, acc))
            else:
                return xa_be_x64_rt_tailcall(tail(ep), cons([7, nth(1, ins)], xa_rev_prepend(head(ep), acc)))
        else:
            return xa_be_x64_rt_tailcall(tail(xs), cons(ins, acc))

# True when `ins` may grow the stack: a call, push, push-imm, `sub rsp`, `add rsp` with a negative or unknown
# immediate, or any other instruction writing rsp (fail closed).
def xa_be_x64_gs_grow_p(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 59) or al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 20):
        return True
    elif al_equal(__xar_case_k, 12):
        return al_bool(al_num_eq(nth(1, ins), 4))
    elif al_equal(__xar_case_k, 11):
        return (
            al_bool(al_num_eq(nth(1, ins), 4)) and
            al_bool((not (numberp(nth(2, ins)) and (nth(2, ins) >= 0))))
        )
    elif al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73):
        return al_bool(al_num_eq(nth(3, ins), 4))
    elif al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 140) or al_equal(__xar_case_k, 145):
        return al_bool(al_num_eq(nth(2, ins), 4))
    elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 189) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 183) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 207) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 163) or al_equal(__xar_case_k, 177):
        return al_bool(al_num_eq(nth(1, ins), 4))
    else:
        return None

# Worklist walk over instruction indices reachable from the entry without crossing a frame push `(18 5)`: true when
# none of them grows the stack and every transfer is understood (body labels, external error/tail exits, returns).
# local
# !unique: seen: !map
def xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, wl, seen: dict[Any, Any], budget):
    if (wl is None):
        return True
    elif (head(wl) in seen):
        return xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, tail(wl), seen, budget)
    else:
        return xa_be_x64_gs_reach_walk(iv, n, lbl_pos, xa_be_x64_sh_path_body(iv, n, head(wl)), tail(wl), map_put(seen, head(wl), True), budget)

# Straight-line part of `xa-be-x64-gs-reach-ok-p` from index `i`; a label already covered ends the path.
# local
# !unique: seen: !map
def xa_be_x64_gs_reach_walk(iv, n, lbl_pos, i, wl, seen: dict[Any, Any], budget):
    if ((budget <= 0) or (i >= n)):
        return None
    else:
        ins = al_vec_ref(iv, i)
        op = head(ins)
        b1 = al_wrap((budget - 1))
        if al_num_eq(op, 0):
            if (i in seen):
                return xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, wl, seen, b1)
            else:
                return xa_be_x64_gs_reach_walk(iv, n, lbl_pos, al_wrap((i + 1)), wl, map_put(seen, i, True), b1)
        elif al_truthy(xa_be_x64_gs_push_rbp_p(ins)):
            return xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, wl, seen, b1)
        elif al_truthy(xa_be_x64_gs_grow_p(ins)):
            return None
        elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
            tgt = nth(2, ins)
            ti = lbl_pos.get(tgt)
            if (not (ti is None)):
                return xa_be_x64_gs_reach_walk(iv, n, lbl_pos, al_wrap((i + 1)), cons(ti, wl), seen, b1)
            elif al_truthy(xa_be_x64_peep_local_lbl_p(tgt)):
                return None
            else:
                return xa_be_x64_gs_reach_walk(iv, n, lbl_pos, al_wrap((i + 1)), wl, seen, b1)
        elif (al_num_eq(op, 7) or al_num_eq(op, 8)):
            tgt = nth(1, ins)
            ti = lbl_pos.get(tgt)
            if (not (ti is None)):
                return xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, cons(ti, wl), seen, b1)
            elif al_truthy(xa_be_x64_peep_local_lbl_p(tgt)):
                return None
            else:
                return xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, wl, seen, b1)
        elif (al_num_eq(op, 21) or (al_num_eq(op, 75) and al_truthy(xa_be_x64_sh_pause_exit_p(iv, i)))):
            return xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, wl, seen, b1)
        elif al_num_eq(op, 60):
            return None
        else:
            return xa_be_x64_gs_reach_walk(iv, n, lbl_pos, al_wrap((i + 1)), wl, seen, b1)

# Collect the indices of every frame push `(18 5)` in `iv`, requiring each to be followed by `mov rbp, rsp`;
# returns -1 on a malformed frame push.
def xa_be_x64_gs_pushes(iv, i, n, acc):
    if (i >= n):
        return acc
    elif al_truthy(xa_be_x64_gs_push_rbp_p(al_vec_ref(iv, i))):
        if ((al_wrap((i + 1)) < n) and
            al_truthy(xa_be_x64_rtc_ins3_p(al_vec_ref(iv, al_wrap((i + 1))), 1, 5, 4))):
            return xa_be_x64_gs_pushes(iv, al_wrap((i + 1)), n, cons(i, acc))
        else:
            return -1
    else:
        return xa_be_x64_gs_pushes(iv, al_wrap((i + 1)), n, acc)

# True when the flags register is dead at index `i`: every forward path rewrites RFLAGS before a conditional
# branch, cmov, setcc or carry use reads them (bounded; unknown transfers fail closed).
# local
# !unique: seen: !map
def xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, wl, seen: dict[Any, Any], budget):
    if (wl is None):
        return True
    elif (head(wl) in seen):
        return xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, tail(wl), seen, budget)
    else:
        return xa_be_x64_gs_flags_walk(iv, n, lbl_pos, xa_be_x64_sh_path_body(iv, n, head(wl)), tail(wl), map_put(seen, head(wl), True), budget)

# Straight-line part of `xa-be-x64-gs-flags-dead-p` from index `i`; a label already covered ends the path.
# local
# !unique: seen: !map
def xa_be_x64_gs_flags_walk(iv, n, lbl_pos, i, wl, seen: dict[Any, Any], budget):
    if ((budget <= 0) or (i >= n)):
        return None
    else:
        ins = al_vec_ref(iv, i)
        op = head(ins)
        b1 = al_wrap((budget - 1))
        if al_num_eq(op, 0):
            if (i in seen):
                return xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, wl, seen, b1)
            else:
                return xa_be_x64_gs_flags_walk(iv, n, lbl_pos, al_wrap((i + 1)), wl, map_put(seen, i, True), b1)
        elif (al_num_eq(op, 51) or al_num_eq(op, 191)):
            return xa_be_x64_gs_flags_walk(iv, n, lbl_pos, al_wrap((i + 1)), wl, seen, b1)
        elif (al_num_eq(op, 5) or al_num_eq(op, 6) or al_num_eq(op, 60)):
            return None
        elif (al_num_eq(op, 7) or al_num_eq(op, 8)):
            tgt = nth(1, ins)
            ti = lbl_pos.get(tgt)
            if (not (ti is None)):
                return xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, cons(ti, wl), seen, b1)
            elif al_truthy(xa_be_x64_peep_local_lbl_p(tgt)):
                return None
            else:
                return xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, wl, seen, b1)
        elif (al_num_eq(op, 21) or (al_num_eq(op, 75) and al_truthy(xa_be_x64_sh_pause_exit_p(iv, i)))):
            return xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, wl, seen, b1)
        else:
            u = xa_be_x64_lv_step(ins, 0, None, None, None, 61759)
            a = xa_be_x64_lv_step(ins, 131071, None, None, None, 61759)
            if (not al_num_eq((u & 65536), 0)):
                return None
            elif al_num_eq((a & 65536), 0):
                return xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, wl, seen, b1)
            else:
                return xa_be_x64_gs_flags_walk(iv, n, lbl_pos, al_wrap((i + 1)), wl, seen, b1)

# True when r11 and RFLAGS are dead at every frame-push index in `ps`.
def xa_be_x64_gs_clobber_ok_p(ps, iv, n, lbl_pos):
    if (ps is None):
        return True
    else:
        lc = xa_be_x64_gs_local_clobber(iv, head(ps), n, None, None, 24)
        if al_eq(lc, sym("live")):
            return None
        elif ((not al_eq(lc, sym("dead"))) and
            (not al_truthy(xa_be_x64_sh_dead_p(iv, n, lbl_pos, sym("reg"), 11, None, [head(ps)], {}, 512)))):
            return None
        elif ((not al_eq(lc, sym("dead"))) and
            (not al_truthy(xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, [head(ps)], {}, 512)))):
            return None
        else:
            return xa_be_x64_gs_clobber_ok_p(tail(ps), iv, n, lbl_pos)

# Straight-line r11/RFLAGS check from frame push index `i`: 'dead once both are written before any read, 'live on a
# read first, 'unknown at control flow, a label or after `k` instructions (the caller then runs the CFG walks).
def xa_be_x64_gs_local_clobber(iv, i, n, r11_done, fl_done, k):
    if ((i >= n) or (k <= 0)):
        return sym("unknown")
    else:
        ins = al_vec_ref(iv, i)
        op = head(ins)
        if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, 0) or al_equal(__xar_k, 5) or al_equal(__xar_k, 6) or al_equal(__xar_k, 7) or al_equal(__xar_k, 8) or al_equal(__xar_k, 21) or al_equal(__xar_k, 51) or al_equal(__xar_k, 191) or al_equal(__xar_k, 60) or al_equal(__xar_k, 75) else None))(op)):
            return sym("unknown")
        else:
            u = xa_be_x64_lv_step(ins, 0, None, None, None, 61759)
            a = xa_be_x64_lv_step(ins, 131071, None, None, None, 61759)
            if ((not al_truthy(r11_done)) and (not al_num_eq((u & 2048), 0))):
                return sym("live")
            elif ((not al_truthy(fl_done)) and (not al_num_eq((u & 65536), 0))):
                return sym("live")
            else:
                r1 = (r11_done if al_truthy(r11_done) else al_bool(al_num_eq((a & 2048), 0)))
                f1 = (fl_done if al_truthy(fl_done) else al_bool(al_num_eq((a & 65536), 0)))
                if (al_truthy(r1) and al_truthy(f1)):
                    return sym("dead")
                else:
                    return xa_be_x64_gs_local_clobber(iv, al_wrap((i + 1)), n, r1, f1, al_wrap((k - 1)))

# Rebuild `iv` from index `i` (dropping the entry guard at `g0 .. g0 + 2`) with the fast guard before each frame push.
def xa_be_x64_gs_rebuild(iv, i, n, g0, acc):
    if (i >= n):
        return reverse(acc)
    elif ((i >= g0) and (i < al_wrap((g0 + 3)))):
        return xa_be_x64_gs_rebuild(iv, al_wrap((i + 1)), n, g0, acc)
    elif al_truthy(xa_be_x64_gs_push_rbp_p(al_vec_ref(iv, i))):
        return xa_be_x64_gs_rebuild(iv, al_wrap((i + 1)), n, g0, cons(
            al_vec_ref(iv, i),
            cons([5, "be", "rt_sb_stack_err"], cons([22, 4, 11], cons([70, 11, 504], acc)))
        ))
    else:
        return xa_be_x64_gs_rebuild(iv, al_wrap((i + 1)), n, g0, cons(al_vec_ref(iv, i), acc))

# Cheap list precheck for guard sinking: the entry labels are followed by the fast guard, something other than the
# frame push comes next, and some frame push exists later.
def xa_be_x64_gs_precheck(xs):
    if (xs is None):
        return None
    elif al_num_eq(head(head(xs)), 0):
        return xa_be_x64_gs_precheck(tail(xs))
    else:
        return (
            (
                (
                    (
                        (
                            xa_be_x64_gs_has_push_p(tail(tail(tail(xs))))
                            if (not al_truthy(xa_be_x64_gs_push_rbp_p(nth(3, xs))))
                            else None
                        )
                        if al_truthy(xa_be_x64_gs_fast_guard_p(head(xs), nth(1, xs), nth(2, xs)))
                        else None
                    )
                    if pairp(tail(tail(tail(xs))))
                    else None
                )
                if pairp(tail(tail(xs)))
                else None
            )
            if pairp(tail(xs))
            else None
        )

# True when `xs` contains a frame push `(18 5)`.
def xa_be_x64_gs_has_push_p(xs):
    if (xs is None):
        return None
    elif al_truthy(xa_be_x64_gs_push_rbp_p(head(xs))):
        return True
    else:
        return xa_be_x64_gs_has_push_p(tail(xs))

# True for a frame push `push rbp` `(18 5)`.
def xa_be_x64_gs_push_rbp_p(ins):
    return (al_bool(al_num_eq(head(ins), 18)) and al_bool(al_num_eq(nth(1, ins), 5)))

# True when `a b c` are the 3-instruction fast stack guard `mov r11, gs:[504]; cmp rsp, r11; jbe rt_sb_stack_err`.
def xa_be_x64_gs_fast_guard_p(a, b, c):
    return (
        (
            (
                al_bool(al_num_eq(head(c), 5)) and
                (al_equal(nth(2, c), "rt_sb_stack_err") and al_equal(nth(1, c), "be"))
            )
            if al_truthy(xa_be_x64_rtc_ins3_p(b, 22, 4, 11))
            else None
        )
        if al_truthy(xa_be_x64_rtc_ins3_p(a, 70, 11, 504))
        else None
    )

# Index of the first non-label instruction of `iv` from `i`.
def xa_be_x64_gs_skip_lbls(iv, i, n):
    if ((i < n) and al_num_eq(head(al_vec_ref(iv, i)), 0)):
        return xa_be_x64_gs_skip_lbls(iv, al_wrap((i + 1)), n)
    else:
        return i

# Sink a function's entry fast guard onto its frame pushes when that leaves some path guard-free (outside sandbox
# builds); otherwise return `ir` unchanged.
def xa_be_x64_guard_sink(ir, cmod):
    if ((ir is None) or
        (cmod is None) or
        al_truthy(xa_cmod_sandbox_p(cmod)) or
        (not al_truthy(xa_be_x64_gs_precheck(ir)))):
        return ir
    elif al_truthy(xa_be_x64_gs_traps_only_p(ir)):
        return xa_be_x64_gs_sink_list(ir, None, None)
    else:
        return xa_be_x64_guard_sink_cfg(ir)

# True when every stack-growing instruction of `xs` sits inside a trap frame `push rbp; mov rbp, rsp; call trap;
# pause` (a frameless function whose only growth is its noreturn trap paths): there r11 and RFLAGS are dead at the
# frame push (the trap call clobbers both and never returns), so the guard moves without any CFG walk.
def xa_be_x64_gs_traps_only_p(xs):
    if (xs is None):
        return True
    elif al_truthy(xa_be_x64_gs_push_rbp_p(head(xs))):
        return (
            xa_be_x64_gs_traps_only_p(tail(tail(tail(tail(xs)))))
            if al_truthy(xa_be_x64_fgs_trap_frame_p(xs))
            else None
        )
    elif al_truthy(xa_be_x64_gs_grow_p(head(xs))):
        return None
    else:
        return xa_be_x64_gs_traps_only_p(tail(xs))

# True when `xs` starts with a trap frame `(18 5) (1 5 4) (9 trap) (75)` calling a noreturn runtime trap.
def xa_be_x64_fgs_trap_frame_p(xs):
    return (
        (
            (
                (
                    (
                        (pairp(tail(tail(tail(xs)))) and al_bool(al_num_eq(head(nth(3, xs)), 75)))
                        if al_truthy(xa_be_x64_gcd_noreturn_lbl_p(nth(1, nth(2, xs))))
                        else None
                    )
                    if al_num_eq(head(nth(2, xs)), 9)
                    else None
                )
                if pairp(tail(tail(xs)))
                else None
            )
            if al_truthy(xa_be_x64_rtc_ins3_p(nth(1, xs), 1, 5, 4))
            else None
        )
        if pairp(tail(xs))
        else None
    )

# Rebuild list `xs` without its entry guard (the first one seen, after the entry labels) and with the fast guard in
# front of every frame push, onto reversed `acc`.
def xa_be_x64_gs_sink_list(xs, dropped, acc):
    if (xs is None):
        return reverse(acc)
    elif ((not al_truthy(dropped)) and al_num_eq(head(head(xs)), 70)):
        return xa_be_x64_gs_sink_list(tail(tail(tail(xs))), True, acc)
    elif al_truthy(xa_be_x64_gs_push_rbp_p(head(xs))):
        return xa_be_x64_gs_sink_list(tail(xs), dropped, cons(head(xs), cons([5, "be", "rt_sb_stack_err"], cons([22, 4, 11], cons([70, 11, 504], acc)))))
    else:
        return xa_be_x64_gs_sink_list(tail(xs), dropped, cons(head(xs), acc))

# Guard sinking for functions with framed regions: CFG walks prove that no stack growth is reachable before a frame
# push and that r11 and RFLAGS are dead at every frame push.
def xa_be_x64_guard_sink_cfg(ir):
    if (ir is None):
        return ir
    else:
        iv = xa_air_list_to_vec(ir)
        n = al_len(iv)
        g0 = xa_be_x64_gs_skip_lbls(iv, 0, n)
        if (not ((al_wrap((g0 + 3)) < n) and
            al_truthy(xa_be_x64_gs_fast_guard_p(al_vec_ref(iv, g0), al_vec_ref(iv, al_wrap((g0 + 1))), al_vec_ref(iv, al_wrap((g0 + 2))))) and
            (not al_truthy(xa_be_x64_gs_push_rbp_p(al_vec_ref(iv, al_wrap((g0 + 3)))))))):
            return ir
        else:
            ps = xa_be_x64_gs_pushes(iv, al_wrap((g0 + 3)), n, None)
            if ((not pairp(ps)) or (xa_list_len(ps) > 64)):
                return ir
            else:
                lbl_pos = xa_be_x64_sh_body_lbl_pos(iv, al_wrap((g0 + 3)), n, {})
                if (al_truthy(xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, [al_wrap((g0 + 3))], {}, 4096)) and
                    al_truthy(xa_be_x64_gs_clobber_ok_p(ps, iv, n, lbl_pos))):
                    return xa_be_x64_gs_rebuild(iv, 0, n, g0, None)
                else:
                    return ir

# Counts the `(blk-ref name ...)` operands naming each block anywhere in the worklist of operand trees, so a block
# reached by any branch, switch arm or handler edge other than the one being examined is never treated as single-entry.
# local
def xa_be_x64_nzc_refs(stk, m):
    if (stk is None):
        return m
    elif (not pairp(head(stk))):
        return xa_be_x64_nzc_refs(tail(stk), m)
    elif (al_eq(head(head(stk)), sym("blk-ref")) and pairp(tail(head(stk)))):
        nm = nth(1, head(stk))
        return xa_be_x64_nzc_refs(cons(tail(tail(head(stk))), tail(stk)), map_put(m, nm, al_wrap(((m.get(nm) if (nm in m) else 0) + 1))))
    else:
        return xa_be_x64_nzc_refs(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), m)

# Pushes every instruction's and terminator's args of blocks i..n-1 onto acc, the worklist xa-be-x64-nzc-refs scans.
# local
def xa_be_x64_nzc_all_forms(blks, i, n, acc):
    if (i >= n):
        return acc
    else:
        b = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(b)
        tm = xa_air_blk_term(b)
        return xa_be_x64_nzc_all_forms(blks, al_wrap((i + 1)), n, xa_be_x64_nzc_insts_forms(insts, 0, xa_air_v_ninsts(insts), (acc if (tm is None) else cons(xa_air_term_args(tm), acc))))

# Pushes the operand lists of instructions i..n-1 of one block onto acc.
# local
def xa_be_x64_nzc_insts_forms(insts, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_be_x64_nzc_insts_forms(insts, al_wrap((i + 1)), n, cons(xa_air_inst_args(xa_air_v_inst_at(insts, i)), acc))

# Maps every single-destination instruction's SSA name to that instruction (AIR-L defines each name once).
# local
def xa_be_x64_nzc_defs(blks, i, n, m):
    if (i >= n):
        return m
    else:
        insts = xa_air_blk_insts(xa_air_v_blk_at(blks, i))
        return xa_be_x64_nzc_defs(blks, al_wrap((i + 1)), n, xa_be_x64_nzc_defs_insts(insts, 0, xa_air_v_ninsts(insts), m))

# Adds the single-destination definitions of instructions i..n-1 to m.
# local
def xa_be_x64_nzc_defs_insts(insts, i, n, m):
    if (i >= n):
        return m
    else:
        ins = xa_air_v_inst_at(insts, i)
        ds = xa_air_inst_dsts(ins)
        return xa_be_x64_nzc_defs_insts(insts, al_wrap((i + 1)), n, (map_put(m, xa_air_v_dst_name(head(ds)), ins) if (pairp(ds) and (tail(ds) is None)) else m))

# Splits an `l.ne`/`l.eq` of an i64 variable and an integer immediate (either order) into (var-name . k), else nil.
# local
def xa_be_x64_nzc_var_imm(args, valtbl):
    a = nth(0, args)
    b = nth(1, args)
    if (al_eq(xa_air_v_op_tag(a), sym("var")) and
        al_eq(xa_air_v_op_tag(b), sym("imm-i")) and
        al_equal(str(xa_air_v_op_type(a, valtbl)), "i64")):
        return cons(xa_air_v_op_arg1(a), xa_air_v_op_arg1(b))
    elif (al_eq(xa_air_v_op_tag(b), sym("var")) and
        al_eq(xa_air_v_op_tag(a), sym("imm-i")) and
        al_equal(str(xa_air_v_op_type(b, valtbl)), "i64")):
        return cons(xa_air_v_op_arg1(b), xa_air_v_op_arg1(a))
    else:
        return None

# True when `v` is `(l.val.bits p)` of a proven fixnum `p` (low 3 bits zero, so `v != 0` iff `(v >> 3) != 0`).
# local
def xa_be_x64_nzc_fix_bits_p(v, defs, valtbl):
    vd = defs.get(v)
    vargs = (
        xa_air_inst_args(vd)
        if ((not (vd is None)) and al_equal(str(xa_air_inst_op(vd)), "l.val.bits"))
        else None
    )
    p = (
        xa_air_v_op_arg1(head(vargs))
        if (pairp(vargs) and al_eq(xa_air_v_op_tag(head(vargs)), sym("var")))
        else None
    )
    vt = (None if (p is None) else valtbl.get(p))
    fs = (nth(2, vt) if pairp(vt) else None)
    pd = (None if (p is None) else defs.get(p))
    return (
        al_or(
            xa_air_v_has_fact_p(fs, "fix"),
            lambda: (al_bool((not (pd is None))) and al_equal(str(xa_air_inst_op(pd)), "l.fix.word"))
        )
        if (not (p is None))
        else None
    )

# True when i64 instruction `ins` computes zero exactly when var v equals k: `v ^ k`, `v - k`, `v + (-k)`,
# `~v` for k = -1, or `(l.sar v 3)` when `v-fix-p` proves low 3 bits of `v` zero (`k = 0`).
# local
def xa_be_x64_nzc_diff_p(ins, v, k, v_fix_p):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    a = nth(0, args)
    b = nth(1, args)
    a_v = (al_eq(xa_air_v_op_tag(a), sym("var")) and al_equal(xa_air_v_op_arg1(a), v))
    b_v = (al_eq(xa_air_v_op_tag(b), sym("var")) and al_equal(xa_air_v_op_arg1(b), v))
    a_k = (al_eq(xa_air_v_op_tag(a), sym("imm-i")) and al_bool(al_num_eq(xa_air_v_op_arg1(a), k)))
    b_k = (al_eq(xa_air_v_op_tag(b), sym("imm-i")) and al_bool(al_num_eq(xa_air_v_op_arg1(b), k)))
    if (not al_equal(str(xa_air_v_dst_type(head(xa_air_inst_dsts(ins)))), "i64")):
        return None
    elif al_equal(op, "l.xor"):
        return al_or((b_k if al_truthy(a_v) else None), lambda: (a_k if al_truthy(b_v) else None))
    elif al_equal(op, "l.sub"):
        return (b_k if al_truthy(a_v) else None)
    elif al_equal(op, "l.add"):
        return al_or(
            (
                (al_eq(xa_air_v_op_tag(b), sym("imm-i")) and al_bool(al_num_eq((xa_air_v_op_arg1(b) + k), 0)))
                if al_truthy(a_v)
                else None
            ),
            lambda: (
                (al_eq(xa_air_v_op_tag(a), sym("imm-i")) and al_bool(al_num_eq((xa_air_v_op_arg1(a) + k), 0)))
                if al_truthy(b_v)
                else None
            )
        )
    elif al_equal(op, "l.not"):
        return (al_bool(al_num_eq(k, -1)) if al_truthy(a_v) else None)
    elif al_equal(op, "l.sar"):
        return (
            (
                (al_eq(xa_air_v_op_tag(b), sym("imm-i")) and al_bool(al_num_eq(xa_air_v_op_arg1(b), 3)))
                if al_truthy(a_v)
                else None
            )
            if al_truthy(v_fix_p)
            else None
        )
    else:
        return None

# Scans the instructions of a single-entry block in which v != k holds, adding to res the destination of each i64
# `l.ctz` whose operand is v (k = 0) or an earlier value of the block that is zero only when v = k.
# local
def xa_be_x64_nzc_scan(insts, i, n, v, k, v_fix_p, nzs, res):
    if (i >= n):
        return res
    else:
        ins = xa_air_v_inst_at(insts, i)
        ds = xa_air_inst_dsts(ins)
        d = (head(ds) if (pairp(ds) and (tail(ds) is None)) else None)
        args = xa_air_inst_args(ins)
        a = (head(args) if pairp(args) else None)
        if (d is None):
            return xa_be_x64_nzc_scan(insts, al_wrap((i + 1)), n, v, k, v_fix_p, nzs, res)
        elif (al_equal(str(xa_air_inst_op(ins)), "l.ctz") and
            al_eq(xa_air_v_op_tag(a), sym("var")) and
            al_equal(str(xa_air_v_dst_type(d)), "i64") and
            (xa_air_v_op_arg1(a) in nzs)):
            return xa_be_x64_nzc_scan(insts, al_wrap((i + 1)), n, v, k, v_fix_p, nzs, map_put(res, xa_air_v_dst_name(d), True))
        elif al_truthy(xa_be_x64_nzc_diff_p(ins, v, k, v_fix_p)):
            return xa_be_x64_nzc_scan(insts, al_wrap((i + 1)), n, v, k, v_fix_p, map_put(nzs, xa_air_v_dst_name(d), True), res)
        else:
            return xa_be_x64_nzc_scan(insts, al_wrap((i + 1)), n, v, k, v_fix_p, nzs, res)

# For block i ending in `br c T F` with c = `v != k` (or `v == k`), scans the arm where v != k when that arm is not
# the entry block, is not the other arm too, and has exactly one incoming reference (this branch).
# local
def xa_be_x64_nzc_blk(blks, i, defs, refs, valtbl, entry, res):
    tm = xa_air_blk_term(xa_air_v_blk_at(blks, i))
    targs = (xa_air_term_args(tm) if (not (tm is None)) else None)
    c = (head(targs) if pairp(targs) else None)
    cdef = (
        defs.get(xa_air_v_op_arg1(c))
        if ((not (tm is None)) and
            al_equal(str(xa_air_term_op(tm)), "br") and
            al_eq(xa_air_v_op_tag(c), sym("var")) and
            (xa_air_v_op_arg1(c) in defs))
        else None
    )
    cop = ("" if (cdef is None) else str(xa_air_inst_op(cdef)))
    vk = (
        xa_be_x64_nzc_var_imm(xa_air_inst_args(cdef), valtbl)
        if (al_equal(cop, "l.ne") or al_equal(cop, "l.eq"))
        else None
    )
    tn = (None if (vk is None) else xa_air_v_op_arg1(nth(1, targs)))
    fn = (None if (vk is None) else xa_air_v_op_arg1(nth(2, targs)))
    sn = (tn if al_equal(cop, "l.ne") else fn)
    if ((vk is None) or
        (not stringp(tn)) or
        (not stringp(fn)) or
        al_equal(tn, fn) or
        al_equal(sn, entry) or
        (not (sn in refs)) or
        (not al_num_eq(refs.get(sn), 1))):
        return res
    else:
        return xa_be_x64_nzc_target(blks, 0, xa_air_v_nblks(blks), sn, head(vk), tail(vk), (xa_be_x64_nzc_fix_bits_p(head(vk), defs, valtbl) if al_num_eq(tail(vk), 0) else None), res)

# Finds block sn and scans it with v != k known (an initial nonzero set {v} when k = 0).
# local
def xa_be_x64_nzc_target(blks, j, n, sn, v, k, v_fix_p, res):
    if (j >= n):
        return res
    elif al_equal(xa_air_blk_name(xa_air_v_blk_at(blks, j)), sn):
        insts = xa_air_blk_insts(xa_air_v_blk_at(blks, j))
        return xa_be_x64_nzc_scan(insts, 0, xa_air_v_ninsts(insts), v, k, v_fix_p, (map_put({}, v, True) if al_num_eq(k, 0) else {}), res)
    else:
        return xa_be_x64_nzc_target(blks, al_wrap((j + 1)), n, sn, v, k, v_fix_p, res)

# Applies xa-be-x64-nzc-blk to blocks i..n-1.
# local
def xa_be_x64_nzc_blks(blks, i, n, defs, refs, valtbl, entry, res):
    if (i >= n):
        return res
    else:
        return xa_be_x64_nzc_blks(blks, al_wrap((i + 1)), n, defs, refs, valtbl, entry, xa_be_x64_nzc_blk(blks, i, defs, refs, valtbl, entry, res))

# True when some instruction of blocks i..n-1 is an `l.ctz` (so functions without one skip the analysis).
# local
def xa_be_x64_nzc_has_ctz_p(blks, i, n):
    if (i >= n):
        return None
    elif al_truthy(xa_be_x64_nzc_insts_ctz_p(xa_air_blk_insts(xa_air_v_blk_at(blks, i)), 0, xa_air_v_ninsts(xa_air_blk_insts(xa_air_v_blk_at(blks, i))))):
        return True
    else:
        return xa_be_x64_nzc_has_ctz_p(blks, al_wrap((i + 1)), n)

# True when one of instructions i..n-1 is an `l.ctz`.
# local
def xa_be_x64_nzc_insts_ctz_p(insts, i, n):
    if (i >= n):
        return None
    elif al_equal(str(xa_air_inst_op(xa_air_v_inst_at(insts, i))), "l.ctz"):
        return True
    else:
        return xa_be_x64_nzc_insts_ctz_p(insts, al_wrap((i + 1)), n)

# Map of the `l.ctz` destinations whose i64 operand is nonzero on every path: the ctz sits in the sole successor
# reached when a dominating `v != k` branch holds, and its operand is v (k = 0) or a value zero only at v = k.
# Returns nil for functions without l.ctz. The x86-64 backend then emits a bare tzcnt (op 189).
def xa_be_x64_nz_ctz_map(air_fn):
    blks = xa_air_fn_blocks(air_fn)
    n = xa_air_v_nblks(blks)
    if (al_num_eq(n, 0) or (not al_truthy(xa_be_x64_nzc_has_ctz_p(blks, 0, n)))):
        return None
    else:
        refs = xa_be_x64_nzc_refs(xa_be_x64_nzc_all_forms(blks, 0, n, None), {})
        defs = xa_be_x64_nzc_defs(blks, 0, n, {})
        return xa_be_x64_nzc_blks(blks, 0, n, defs, refs, xa_air_fn_valtbl(air_fn), xa_air_blk_name(xa_air_v_blk_at(blks, 0)), {})

# True when ctx (slot 14, xa-be-x64-nz-ctz-map) proves the source of the `l.ctz` with destination d0 nonzero.
def xa_be_x64_nz_ctz_p(ctx, d0):
    m = (al_at(ctx, 14) if (al_len(ctx) > 14) else None)
    return (al_bool((not (m is None))) and al_bool((xa_air_v_dst_name(d0) in m)))

# MIR ALU opcode (23 add, 24 sub, 25 or, 26 and, 27 xor) of an i64 combine whose one operand is var w (the left
# one for sub), or 0.
# local
def xa_be_x64_rmw_op(ins, w):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    a = nth(0, args)
    b = nth(1, args)
    a_w = (al_eq(xa_air_v_op_tag(a), sym("var")) and al_equal(xa_air_v_op_arg1(a), w))
    b_w = (al_eq(xa_air_v_op_tag(b), sym("var")) and al_equal(xa_air_v_op_arg1(b), w))
    code = (23 if al_equal(op, "l.add") else (24 if al_equal(op, "l.sub") else (25 if al_equal(op, "l.or") else (26 if al_equal(op, "l.and") else (27 if al_equal(op, "l.xor") else 0)))))
    if (al_num_eq(code, 0) or (al_truthy(a_w) and al_truthy(b_w))):
        return 0
    elif al_num_eq(code, 24):
        if al_truthy(a_w):
            return 24
        else:
            return 0
    elif (al_truthy(a_w) or al_truthy(b_w)):
        return code
    else:
        return 0

# True for the AIR-L ops that may sit between the fused load and its combine: register-only and unable to trap,
# store or call, so delaying the load past them changes nothing.
# local
def xa_be_x64_rmw_pure_p(ins):
    return xa_air_rt_in_list_p(
        str(xa_air_inst_op(ins)),
        [
            "l.add",
            "l.sub",
            "l.mul",
            "l.and",
            "l.or",
            "l.xor",
            "l.shl",
            "l.shr",
            "l.sar",
            "l.not",
            "l.neg",
            "l.ctz",
            "l.clz",
            "l.popcnt",
            "l.eq",
            "l.ne",
            "l.lt",
            "l.le",
            "l.gt",
            "l.ge",
            "l.ult",
            "l.ule",
            "l.ugt",
            "l.uge",
            "l.zext",
            "l.sext",
            "l.trunc"
        ]
    )

# Index of the combine using w within the next `fuel` instructions after i (all pure until then), or -1.
# local
def xa_be_x64_rmw_find_op(insts, k, n, w, fuel):
    if ((k >= n) or (fuel <= 0)):
        return -1
    elif (xa_be_x64_rmw_op(xa_air_v_inst_at(insts, k), w) > 0):
        return k
    elif al_truthy(xa_be_x64_rmw_pure_p(xa_air_v_inst_at(insts, k))):
        return xa_be_x64_rmw_find_op(insts, al_wrap((k + 1)), n, w, al_wrap((fuel - 1)))
    else:
        return -1

# GPR of var operand o under the function's allocation, or -1 when it is not a register-resident var.
# local
def xa_be_x64_rmw_gpr(o, ctx):
    if al_eq(xa_air_v_op_tag(o), sym("var")):
        return xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(o), al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4)))
    else:
        return -1

# True when `ins` is a plain i64 `l.load`/`l.store` whose first two non-type operands are vars named p and o.
# local
def xa_be_x64_rmw_mem_p(ins, opname, p, o):
    args = xa_air_inst_args(ins)
    return (
        al_equal(str(xa_air_inst_op(ins)), opname) and
        (
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) and
            (
                al_equal(str(xa_air_v_op_arg1(head(args))), "i64") and
                (
                    al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
                    (
                        al_eq(xa_air_v_op_tag(nth(2, args)), sym("var")) and
                        (
                            al_bool((p is None)) or
                            (al_equal(xa_air_v_op_arg1(nth(1, args)), p) and al_equal(xa_air_v_op_arg1(nth(2, args)), o))
                        )
                    )
                )
            )
        )
    )

# Records one fusible triple starting at load index i of a block in m: the load and combine are skipped and the
# store becomes `(op [b+i], x)`. Requires single-use i64 results, the combine directly before the store, the same
# register-resident base/offset vars on both memory ops, and only pure ops between load and combine.
# local
def xa_be_x64_rmw_at(insts, i, n, ctx, m):
    ld = xa_air_v_inst_at(insts, i)
    ds = xa_air_inst_dsts(ld)
    if (not (pairp(ds) and
        (tail(ds) is None) and
        al_equal(str(xa_air_v_dst_type(head(ds))), "i64") and
        al_truthy(xa_be_x64_rmw_mem_p(ld, "l.load", None, None)))):
        return m
    else:
        w = xa_air_v_dst_name(head(ds))
        args = xa_air_inst_args(ld)
        p = xa_air_v_op_arg1(nth(1, args))
        o = xa_air_v_op_arg1(nth(2, args))
        k = (
            xa_be_x64_rmw_find_op(insts, al_wrap((i + 1)), n, w, 8)
            if al_equal(xa_be_x64_use_cnt(al_at(ctx, 8), w), 1)
            else -1
        )
        a = (xa_air_v_inst_at(insts, k) if (k >= 0) else None)
        ads = (None if (a is None) else xa_air_inst_dsts(a))
        nw = (
            xa_air_v_dst_name(head(ads))
            if (pairp(ads) and (tail(ads) is None) and al_equal(str(xa_air_v_dst_type(head(ads))), "i64"))
            else None
        )
        s = (
            xa_air_v_inst_at(insts, al_wrap((k + 1)))
            if ((not (nw is None)) and (al_wrap((k + 1)) < n))
            else None
        )
        sv = (None if (s is None) else nth(3, xa_air_inst_args(s)))
        bg = xa_be_x64_rmw_gpr(nth(1, args), ctx)
        ig = xa_be_x64_rmw_gpr(nth(2, args), ctx)
        if (not ((not (s is None)) and
            al_truthy(xa_be_x64_rmw_mem_p(s, "l.store", p, o)) and
            al_eq(xa_air_v_op_tag(sv), sym("var")) and
            al_equal(xa_air_v_op_arg1(sv), nw) and
            al_equal(xa_be_x64_use_cnt(al_at(ctx, 8), nw), 1) and
            (al_truthy(xa_be_x64_sib_regs_ok_p(bg, ig)) or al_truthy(xa_be_x64_sib_regs_ok_p(ig, bg))))):
            return m
        else:
            aargs = xa_air_inst_args(a)
            x = (
                nth(1, aargs)
                if (al_eq(xa_air_v_op_tag(head(aargs)), sym("var")) and al_equal(xa_air_v_op_arg1(head(aargs)), w))
                else head(aargs)
            )
            swap = al_bool((not al_truthy(xa_be_x64_sib_regs_ok_p(bg, ig))))
            if (not (al_eq(xa_air_v_op_tag(x), sym("var")) or
                (al_eq(xa_air_v_op_tag(x), sym("imm-i")) and al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(x)))))):
                return m
            else:
                return map_put(map_put(map_put(m, ("s:" + w), True), ("s:" + nw), True), ("r:" + nw), [(ig if al_truthy(swap) else bg), (bg if al_truthy(swap) else ig), x, xa_be_x64_rmw_op(a, w)])

# Scans instructions i..n-1 of one block for fusible read-modify-write triples.
# local
def xa_be_x64_rmw_insts(insts, i, n, ctx, m):
    if (i >= n):
        return m
    else:
        return xa_be_x64_rmw_insts(insts, al_wrap((i + 1)), n, ctx, xa_be_x64_rmw_at(insts, i, n, ctx, m))

# Scans blocks i..n-1.
# local
def xa_be_x64_rmw_blks(blks, i, n, ctx, m):
    if (i >= n):
        return m
    else:
        insts = xa_air_blk_insts(xa_air_v_blk_at(blks, i))
        return xa_be_x64_rmw_blks(blks, al_wrap((i + 1)), n, ctx, xa_be_x64_rmw_insts(insts, 0, xa_air_v_ninsts(insts), ctx, m))

# Map of the fused read-modify-write triples of a function (keys "s:<load or combine dst>" are skipped,
# "r:<combine dst>" gives the store's `(base-gpr idx-gpr x-operand alu-op)`), or nil when there is none.
def xa_be_x64_rmw_map(air_fn, ctx):
    blks = xa_air_fn_blocks(air_fn)
    m = xa_be_x64_rmw_blks(blks, 0, xa_air_v_nblks(blks), ctx, {})
    if al_num_eq(al_len(m), 0):
        return None
    else:
        return m

# True for the ALU opcodes a read-modify-write (190) may name.
def xa_be_x64_rmw_alu_p(op):
    return (numberp(op) and (al_bool((not f64p(op))) and (al_bool((op >= 23)) and al_bool((op <= 27)))))

# The fusion entry of AIR instruction ins (ctx slot 15): 'skip for a fused load or combine, the store's entry for a
# fused store, else nil.
def xa_be_x64_rmw_entry(ctx, ins):
    m = (al_at(ctx, 15) if (al_len(ctx) > 15) else None)
    if (m is None):
        return None
    else:
        ds = xa_air_inst_dsts(ins)
        if (pairp(ds) and (tail(ds) is None) and (("s:" + xa_air_v_dst_name(head(ds))) in m)):
            return sym("skip")
        elif ((ds is None) and
            al_equal(str(xa_air_inst_op(ins)), "l.store") and
            pairp(tail(tail(tail(xa_air_inst_args(ins))))) and
            al_eq(xa_air_v_op_tag(nth(3, xa_air_inst_args(ins))), sym("var"))):
            return m.get(("r:" + xa_air_v_op_arg1(nth(3, xa_air_inst_args(ins)))))
        else:
            return None

# True when one of instructions i..j-1 (below n) belongs to a fused read-modify-write triple, so no lookahead
# fusion may consume it (its load or combine is skipped and its store reads the operands' registers).
def xa_be_x64_rmw_near_p(ctx, insts, i, j, n):
    if ((i >= j) or (i >= n) or (not (al_len(ctx) > 15)) or (al_at(ctx, 15) is None)):
        return None
    elif (not (xa_be_x64_rmw_entry(ctx, xa_air_v_inst_at(insts, i)) is None)):
        return True
    else:
        return xa_be_x64_rmw_near_p(ctx, insts, al_wrap((i + 1)), j, n)

# Emits a fused store `(190 b i x 0 op)`, loading an immediate or spilled combine operand into r11 first.
def xa_be_x64_emit_rmw(e, ctx, st):
    x = nth(2, e)
    xg = xa_be_x64_rmw_gpr(x, ctx)
    if (xg >= 0):
        return xa_be_x64_emit([190, nth(0, e), nth(1, e), xg, 0, nth(3, e)], st)
    else:
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(
            x,
            11,
            al_at(ctx, 2),
            al_at(ctx, 3),
            al_at(ctx, 4),
            None,
            al_at(ctx, 1),
            __th_1
        )
        return xa_be_x64_emit([190, nth(0, e), nth(1, e), 11, 0, nth(3, e)], __th_2)

# Map each block id to the ids of its distinct CFG predecessors (terminator and `h.catch.enter` successors).
# !unique: acc: !map, -> !map
def xa_be_x64_pred_sets(blks, b, nb, bmap, acc: dict[Any, Any]) -> dict[Any, Any]:
    if (b >= nb):
        return acc
    else:
        return xa_be_x64_pred_sets(blks, al_wrap((b + 1)), nb, bmap, xa_be_x64_pred_add(b, xa_air_opt_blk_succs(xa_air_v_blk_at(blks, b), bmap), acc))

# Record block `b` as a predecessor of every successor id in `ss`.
# !unique: acc: !map, -> !map
def xa_be_x64_pred_add(b, ss, acc: dict[Any, Any]) -> dict[Any, Any]:
    if (ss is None):
        return acc
    else:
        return xa_be_x64_pred_add(b, tail(ss), map_put(acc, head(ss), cons(b, acc.get(head(ss)))))

# Layout align map with fallthrough-only blocks marked `'ft`; skipped when no non-entry block is a loop header.
def xa_be_x64_ft_align_m(ord, blks, bmap, align_m):
    nb = xa_air_v_nblks(blks)
    if ((nb <= 1) or (not al_truthy(xa_be_x64_blks_has_lh_p(blks, 1, nb)))):
        return align_m
    else:
        return xa_be_x64_ft_align_loop(ord, None, xa_be_x64_pred_sets(blks, 0, nb, bmap, {}), align_m)

# Walk the layout order `ord` (previous block id `prev`) marking fallthrough-only blocks with no align record.
def xa_be_x64_ft_align_loop(ord, prev, pc, align_m):
    if (ord is None):
        return align_m
    else:
        bid = head(ord)
        ps = (pc.get(bid) if (bid in pc) else None)
        ft = (
            al_bool((not (prev is None))) and
            (
                pairp(ps) and
                (
                    al_bool((tail(ps) is None)) and
                    (al_equal(head(ps), prev) and (al_bool((align_m is None)) or al_bool((not (bid in align_m)))))
                )
            )
        )
        return xa_be_x64_ft_align_loop(tail(ord), bid, pc, (map_put(({} if (align_m is None) else align_m), bid, sym("ft")) if al_truthy(ft) else align_m))

# Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list with optional
# `sv-m` and `td`, finishing with stack-guard sinking onto the function's frame pushes.
def xa_be_x64_emit_fn_body_sv_td(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1, sv_m, td):
    blks = xa_air_fn_blocks(air_l_fn)
    fscan_fl = (al_at(fr, 26) if (al_len(fr) > 26) else None)
    has_sw = (
        head(xa_be_x64_fn_has_jtbl_or_fp_p(blks, 0, xa_air_v_nblks(blks), None, None))
        if (fscan_fl is None)
        else al_bool((not al_num_eq((fscan_fl & 8), 0)))
    )
    has_fp_get = (
        tail(xa_be_x64_fn_has_jtbl_or_fp_p(blks, 0, xa_air_v_nblks(blks), None, None))
        if (fscan_fl is None)
        else al_bool((not al_num_eq((fscan_fl & 4), 0)))
    )
    jbl_res = (
        xa_be_x64_alloc_jtbl_blk_lbls(
            air_l_fn,
            emit_ord,
            bmap,
            bjoin_m,
            [
                fn_lbl_map,
                data_map,
                loc_map,
                vmap,
                fr,
                ra_res,
                blk_lbl_map,
                bmap,
                use_cnt_m,
                bjoin_m,
                None,
                None,
                None,
                td
            ],
            cmod1
        )
        if al_truthy(has_sw)
        else cons(None, cmod1)
    )
    jtbl_blk_m = head(jbl_res)
    cmod2 = tail(jbl_res)
    layout = xa_air_opt_loop_layout(emit_ord, blks, bmap, None, None)
    ctx0 = [
        fn_lbl_map,
        data_map,
        loc_map,
        vmap,
        fr,
        ra_res,
        blk_lbl_map,
        bmap,
        use_cnt_m,
        bjoin_m,
        xa_be_x64_ft_align_m(head(layout), blks, bmap, tail(layout)),
        xa_be_x64_save_plan_map(xa_air_ra_res_save_plan(ra_res), {}),
        jtbl_blk_m,
        td,
        xa_be_x64_nz_ctz_map(air_l_fn),
        None
    ]
    ctx = vec_set(ctx0, 15, xa_be_x64_rmw_map(air_l_fn, ctx0))
    st0 = [None, None, xa_dws_x64_reset(cmod2)]
    st1 = xa_be_x64_emit_prologue_opts(fn_lbl, entry_aliases, noguard_p, fr, st0)
    st2 = xa_be_x64_emit_entry_params(air_l_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, st1)
    st3 = xa_be_x64_lower_blks_loop(head(layout), air_l_fn, ctx, st2)
    dbg_m = xa_dws_x64_map(st3)
    cold_ir = reverse(nth(1, st3))
    ir_raw = xa_rev_prepend(nth(0, st3), cold_ir)
    cold_first = (None if (cold_ir is None) else head(cold_ir))
    cold_set0 = xa_be_x64_cold_lbl_set(head(layout), blks, bjoin_m, blk_lbl_map, None)
    gcd_cold_m = (
        map_put(({} if (cold_set0 is None) else cold_set0), nth(1, cold_first), True)
        if (pairp(cold_first) and al_num_eq(head(cold_first), 0))
        else cold_set0
    )
    call_ar_m = (
        None
        if al_num_eq(((17 if (fscan_fl is None) else fscan_fl) & 17), 0)
        else xa_be_x64_collect_fn_arities(blks, 0, xa_air_v_nblks(blks), fn_lbl_map, {})
    )
    isr_p = xa_air_v_has_attr_p(xa_air_fn_attrs(air_l_fn), "isr")
    mv_ret_p = al_bool((xa_be_x64_ret_gpr_count(xa_air_fn_rets(air_l_fn), 0) >= 2))
    ir_peep = (
        ir_raw
        if al_truthy(isr_p)
        else xa_be_x64_peephole_sv_ex(
            ir_raw,
            fr,
            has_sw,
            has_fp_get,
            cmod1,
            nth(2, st3),
            cold_first,
            call_ar_m,
            sv_m,
            mv_ret_p
        )
    )
    ir_rcs = (
        ir_peep
        if al_truthy(isr_p)
        else xa_be_x64_remap_callee_saved_ex(ir_peep, fr, clo_self_vids, has_fp_get, call_ar_m, mv_ret_p)
    )
    ir_gcd = (
        xa_be_x64_trim_frame(ir_rcs, fr)
        if al_truthy(isr_p)
        else xa_be_x64_gcd(xa_be_x64_trim_frame(ir_rcs, fr), fr, cmod1, nth(2, st3), gcd_cold_m)
    )
    ccw_res = (
        cons(ir_gcd, nth(2, st3))
        if al_truthy(isr_p)
        else xa_be_x64_cold_call_wrap(
            ir_gcd,
            air_l_fn,
            fr,
            gcd_cold_m,
            clo_self_vids,
            has_sw,
            has_fp_get,
            call_ar_m,
            nth(2, st3)
        )
    )
    sw_res = (
        ccw_res
        if al_truthy(isr_p)
        else xa_be_x64_shrink_wrap_ex(
            head(ccw_res),
            air_l_fn,
            fr,
            fn_lbl,
            noguard_p,
            sv_m,
            use_cnt_m,
            tail(ccw_res)
        )
    )
    fx_res = xa_be_x64_fix_ext_jcc(head(sw_res), fr, tail(sw_res), al_bool((not al_eq(ir_rcs, ir_peep))))
    ir_dead = xa_be_x64_drop_dead_blks(head(fx_res), None)
    ir_clean = (
        ir_dead
        if al_truthy(isr_p)
        else xa_be_x64_compact_raw_frame(ir_dead, air_l_fn, fr, noguard_p, has_fp_get)
    )
    return xa_dws_x64_finish_fn(
        xa_be_x64_guard_sink(ir_clean, tail(fx_res)),
        dbg_m,
        fn_lbl,
        air_l_fn,
        loc_map,
        vmap,
        fr,
        al_bool((not al_eq(ir_rcs, ir_peep))),
        al_bool((not al_eq(ir_clean, ir_dead))),
        tail(fx_res)
    )

# Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list with optional `sv-m`.
def xa_be_x64_emit_fn_body_sv(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1, sv_m):
    return xa_be_x64_emit_fn_body_sv_td(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1, sv_m, None)

# Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list.
def xa_be_x64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1):
    return xa_be_x64_emit_fn_body_sv(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1, None)

# Split a counted frame's IR at the end of its prologue: entry labels, optional stack guard, push rbp,
# mov rbp, rsp, push-i N-TOT, the saved-root pushes ROOTS, exactly N-TOT - |ROOTS| nil pushes, then an optional
# sub rsp. Returns (reversed-prefix-with-push-i-of-|ROOTS| raw-sub rest), or nil for any other shape.
def xa_be_x64_gcd_split(xs, n_tot, roots, k, phase, acc):
    if (xs is None):
        return None
    else:
        ins = head(xs)
        __xar_case_k = phase
        if al_equal(__xar_case_k, 0):
            if al_num_eq(head(ins), 0):
                return xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
            elif al_equal(ins, [70, 11, 504]):
                return xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
            elif al_equal(ins, [22, 4, 11]):
                return xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
            elif al_equal(ins, [5, "be", "rt_sb_stack_err"]):
                return xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
            elif al_equal(ins, [18, 5]):
                return xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 1, cons(ins, acc))
            else:
                return None
        elif al_equal(__xar_case_k, 1):
            if al_equal(ins, [1, 5, 4]):
                return xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 2, cons(ins, acc))
            else:
                return None
        elif al_equal(__xar_case_k, 2):
            if al_equal(ins, [20, n_tot]):
                return xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 3, cons([20, k], acc))
            else:
                return None
        elif al_equal(__xar_case_k, 3):
            if (not (roots is None)):
                if al_equal(ins, [18, xa_be_x64_gpr_id(head(roots))]):
                    return xa_be_x64_gcd_split(tail(xs), n_tot, tail(roots), k, 3, cons(ins, acc))
                else:
                    return None
            else:
                return xa_be_x64_gcd_skip_nils(xs, al_wrap((n_tot - k)), acc)
        else:
            return None

# Drop exactly n nil pushes (push-i 7) and an optional following sub rsp (see xa-be-x64-gcd-split).
def xa_be_x64_gcd_skip_nils(xs, n, acc):
    if (n > 0):
        if ((not (xs is None)) and al_equal(head(xs), [20, 7])):
            return xa_be_x64_gcd_skip_nils(tail(xs), al_wrap((n - 1)), acc)
        else:
            return None
    elif ((not (xs is None)) and
        al_num_eq(head(head(xs)), 12) and
        al_equal(nth(1, head(xs)), 4) and
        numberp(nth(2, head(xs)))):
        return [acc, nth(2, head(xs)), tail(xs)]
    else:
        return [acc, 0, xs]

# True when `lbl` is a machine-checked fatal runtime trap emitted by `xa-be-x64-emit-trap-call*` or fuel tick
# that never returns to the instruction after `call` (so the trailing `pause` is an unreachable exit for `xa-gcd-run`).
def xa_be_x64_gcd_noreturn_lbl_p(lbl):
    return (
        stringp(lbl) and
        (
            (al_bool((al_len(lbl) > 7)) and al_equal(al_sub(lbl, 0, 7), "rt_err_")) or
            (
                al_equal(lbl, "rt_prim_oob") or
                (
                    al_equal(lbl, "rt_prim_oob_val") or
                    (
                        al_equal(lbl, "rt_div_zero") or
                        (
                            al_equal(lbl, "rt_sb_cap_err") or
                            (
                                al_equal(lbl, "rt_sb_stack_err") or
                                (
                                    al_equal(lbl, "rt_sandbox_fuel_err") or
                                    (al_equal(lbl, "rt_gc_oom") or (al_equal(lbl, "rt_fatal_str") or al_equal(lbl, "rt_b_error")))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Produce a 1-to-1 same-index shadow instruction list for `xa-gcd-run` where any `(75)` (`pause`) immediately after
# a fatal trap call becomes `(46 0)` (an unreachable exit event in `xa-gcd-fwd`), preventing GC-slot liveness from
# bleeding backward from unrelated cold blocks through `pause` to function entry.
def xa_be_x64_gcd_mark_traps(xs, prev_trap_p, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        if (al_truthy(prev_trap_p) and al_num_eq(op, 75)):
            return xa_be_x64_gcd_mark_traps(tail(xs), None, cons([46, 0], acc))
        else:
            return xa_be_x64_gcd_mark_traps(tail(xs), (xa_be_x64_gcd_noreturn_lbl_p(nth(1, ins)) if al_num_eq(op, 9) else None), cons(ins, acc))

# True when any planned dynamic GC count store falls inside hot code (`idx < cold-idx`).
def xa_be_x64_gcd_has_hot_plan_p(plan, cold_idx):
    if (plan is None):
        return None
    elif (head(head(plan)) < cold_idx):
        return True
    else:
        return xa_be_x64_gcd_has_hot_plan_p(tail(plan), cold_idx)

# Split the hot prefix `0 .. cold-idx - 1` into basic blocks `(vec bid max-plan succs ft-p has-ind)`
# and `lbl -> bid` map, recording the largest planned GC count store inside each hot block.
def xa_be_x64_gcd_hot_blks(xs, i, cold_idx, plan, bid, cur_mp, cur_succ, cur_ind, has_ins, lbl_m, acc):
    if ((xs is None) or (i >= cold_idx)):
        acc1 = (cons([bid, cur_mp, cur_succ, None, cur_ind], acc) if al_truthy(has_ins) else acc)
        return cons(xa_air_list_to_vec(reverse(acc1)), lbl_m)
    else:
        ins = head(xs)
        op = head(ins)
        p_hit = (pairp(plan) and al_bool(al_num_eq(head(head(plan)), i)))
        mp1 = (xa_be_x64_max2(cur_mp, nth(2, head(plan))) if al_truthy(p_hit) else cur_mp)
        plan1 = (tail(plan) if al_truthy(p_hit) else plan)
        if al_num_eq(op, 0):
            if (not al_truthy(has_ins)):
                return xa_be_x64_gcd_hot_blks(tail(xs), al_wrap((i + 1)), cold_idx, plan1, bid, mp1, cur_succ, cur_ind, None, map_put(lbl_m, nth(1, ins), bid), acc)
            else:
                nbid = al_wrap((bid + 1))
                return xa_be_x64_gcd_hot_blks(tail(xs), al_wrap((i + 1)), cold_idx, plan1, nbid, 0, None, None, None, map_put(lbl_m, nth(1, ins), nbid), cons([bid, cur_mp, cur_succ, True, cur_ind], acc))
        elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
            return xa_be_x64_gcd_hot_blks(tail(xs), al_wrap((i + 1)), cold_idx, plan1, bid, mp1, cons(nth(2, ins), cur_succ), cur_ind, True, lbl_m, acc)
        elif (al_num_eq(op, 7) or al_num_eq(op, 8)):
            return xa_be_x64_gcd_hot_blks(tail(xs), al_wrap((i + 1)), cold_idx, plan1, al_wrap((bid + 1)), 0, None, None, None, lbl_m, cons([bid, mp1, cons(nth(1, ins), cur_succ), None, cur_ind], acc))
        elif (al_num_eq(op, 21) or al_num_eq(op, 46)):
            return xa_be_x64_gcd_hot_blks(tail(xs), al_wrap((i + 1)), cold_idx, plan1, al_wrap((bid + 1)), 0, None, None, None, lbl_m, cons([bid, mp1, cur_succ, None, cur_ind], acc))
        elif al_num_eq(op, 60):
            return xa_be_x64_gcd_hot_blks(tail(xs), al_wrap((i + 1)), cold_idx, plan1, al_wrap((bid + 1)), 0, None, None, None, lbl_m, cons([bid, mp1, cur_succ, None, True], acc))
        else:
            return xa_be_x64_gcd_hot_blks(tail(xs), al_wrap((i + 1)), cold_idx, plan1, bid, mp1, cur_succ, cur_ind, True, lbl_m, acc)

# Return true if any label in `succs` resolves in `lbl-m` to a hot block id `<= bid` (a hot back-edge).
def xa_be_x64_gcd_has_back_p(succs, bid, lbl_m):
    if (succs is None):
        return None
    elif al_truthy((
        lambda tbid:
            (al_bool((not (tbid is None))) and al_bool((tbid <= bid)))
    )(lbl_m.get(head(succs)))):
        return True
    else:
        return xa_be_x64_gcd_has_back_p(tail(succs), bid, lbl_m)

# Seed `in-loop` with every hot block containing a direct hot back-edge (`tbid <= bid`).
def xa_be_x64_gcd_seed_back(blks, i, nb, lbl_m, m):
    if (i >= nb):
        return m
    else:
        b = al_vec_ref(blks, i)
        return xa_be_x64_gcd_seed_back(blks, al_wrap((i + 1)), nb, lbl_m, (map_put(m, i, True) if al_truthy(xa_be_x64_gcd_has_back_p(al_at(b, 2), i, lbl_m)) else m))

# Return true if any label in `succs` targets a block marked in `in-loop`.
def xa_be_x64_gcd_succ_in_loop_p(succs, lbl_m, in_loop):
    if (succs is None):
        return None
    elif al_truthy((
        lambda tbid:
            (al_bool((not (tbid is None))) and al_bool((tbid in in_loop)))
    )(lbl_m.get(head(succs)))):
        return True
    else:
        return xa_be_x64_gcd_succ_in_loop_p(tail(succs), lbl_m, in_loop)

# One backward sweep marking every hot block that can reach a hot back-edge (excluding indirect jump-table
# dispatch targets whose arms exit without looping).
def xa_be_x64_gcd_loop_sweep(blks, i, nb, lbl_m, in_loop, chg):
    if (i < 0):
        return cons(in_loop, chg)
    elif (i in in_loop):
        return xa_be_x64_gcd_loop_sweep(blks, al_wrap((i - 1)), nb, lbl_m, in_loop, chg)
    else:
        b = al_vec_ref(blks, i)
        reach = al_or(
            (
                (al_bool((al_wrap((i + 1)) < nb)) and al_bool((al_wrap((i + 1)) in in_loop)))
                if al_truthy(al_at(b, 3))
                else None
            ),
            lambda: xa_be_x64_gcd_succ_in_loop_p(al_at(b, 2), lbl_m, in_loop)
        )
        if al_truthy(reach):
            return xa_be_x64_gcd_loop_sweep(blks, al_wrap((i - 1)), nb, lbl_m, map_put(in_loop, i, True), True)
        else:
            return xa_be_x64_gcd_loop_sweep(blks, al_wrap((i - 1)), nb, lbl_m, in_loop, chg)

# Iterate backward hot-loop reachability to a fixed point (capped at 24 sweeps; returns nil on non-convergence).
def xa_be_x64_gcd_loop_fix(blks, nb, lbl_m, in_loop, iter):
    if (iter >= 24):
        return None
    else:
        r = xa_be_x64_gcd_loop_sweep(blks, al_wrap((nb - 1)), nb, lbl_m, in_loop, None)
        if al_truthy(tail(r)):
            return xa_be_x64_gcd_loop_fix(blks, nb, lbl_m, head(r), al_wrap((iter + 1)))
        else:
            return head(r)

# Raise floor `fl` to cover every planned GC count store that sits in a block reaching a hot loop back-edge.
def xa_be_x64_gcd_max_loop_plan(blks, i, nb, in_loop, fl):
    if (i >= nb):
        return fl
    else:
        b = al_vec_ref(blks, i)
        mp = al_at(b, 1)
        return xa_be_x64_gcd_max_loop_plan(blks, al_wrap((i + 1)), nb, in_loop, (mp if ((mp > fl) and (i in in_loop)) else fl))

# Compute a loop-safe prologue GC count floor so hot loops never execute per-iteration `[rbp-8]` count stores.
def xa_be_x64_gcd_safe_floor(body_gcd, cold_idx, plan, fl, n_tot):
    if (not al_truthy(xa_be_x64_gcd_has_hot_plan_p(plan, cold_idx))):
        return fl
    else:
        hb = xa_be_x64_gcd_hot_blks(body_gcd, 0, cold_idx, plan, 0, 0, None, None, None, {}, None)
        blks = head(hb)
        lbl_m = tail(hb)
        nb = al_len(blks)
        seed = xa_be_x64_gcd_seed_back(blks, 0, nb, lbl_m, {})
        if al_num_eq(al_len(seed), 0):
            return fl
        else:
            in_loop = xa_be_x64_gcd_loop_fix(blks, nb, lbl_m, seed, 0)
            if (in_loop is None):
                return n_tot
            else:
                return xa_be_x64_gcd_max_loop_plan(blks, 0, nb, in_loop, fl)

# Filter a dynamic GC count plan for a raised prologue floor `fl2`, dropping entries already covered by `fl2`
# and clearing fill bits for slots `< fl2` already nil-filled in the prologue.
def xa_be_x64_gcd_filter_plan(plan, fl2, clear_m, acc):
    if (plan is None):
        return reverse(acc)
    else:
        p = head(plan)
        cnt = nth(2, p)
        if (cnt <= fl2):
            return xa_be_x64_gcd_filter_plan(tail(plan), fl2, clear_m, acc)
        else:
            return xa_be_x64_gcd_filter_plan(tail(plan), fl2, clear_m, cons([nth(0, p), (nth(1, p) & clear_m), cnt], acc))

# Running GC slot counts for a counted -O2 frame (see xa-gcd-run): the prologue pushes the saved-root count instead
# of n-tot and reserves the remaining GC slots without nil-filling them; count stores and nil fills precede the
# safepoints that need them. Returns IR unchanged when the prologue has another shape or the pass declines.
def xa_be_x64_gcd(ir, fr, cmod_in, cmod_out, cold_first):
    if ((not al_truthy(xa_be_x64_fr_counted_p(fr))) or
        al_truthy(xa_be_x64_fr_frameless_p(fr)) or
        (not al_truthy(xa_cmod_o2_p(cmod_out)))):
        return ir
    else:
        n_tot = xa_be_x64_fr_n_tot(fr)
        roots = xa_be_x64_fr_saved_roots(fr)
        k = xa_list_len(roots)
        sp = (xa_be_x64_gcd_split(ir, n_tot, roots, k, 0, None) if (k < n_tot) else None)
        body_gcd = (None if (sp is None) else xa_be_x64_gcd_mark_traps(nth(2, sp), None, None))
        cold_idx = (1073741824 if (sp is None) else xa_be_x64_gcd_cold_idx(nth(2, sp), cold_first, 0))
        dyn = (
            None
            if (sp is None)
            else xa_gcd_run_ex(
                [body_gcd],
                n_tot,
                k,
                xa_cmod_xcmdata(cmod_out),
                xa_cmod_xcmdata(cmod_in),
                {},
                cold_idx
            )
        )
        if (dyn is None):
            return ir
        else:
            fl0 = nth(2, dyn)
            plan0 = nth(1, dyn)
            ekill = nth(3, dyn)
            fl = xa_be_x64_gcd_safe_floor(body_gcd, cold_idx, plan0, fl0, n_tot)
            init0 = head(dyn)
            initm = (
                init0
                if al_num_eq(fl, fl0)
                else (((xa_gcd_lowmask(fl) & (ekill ^ -1)) | init0) & (xa_gcd_lowmask(k) ^ -1))
            )
            fullm = (xa_gcd_lowmask(n_tot) & (xa_gcd_lowmask(k) ^ -1))
            if ((fl >= n_tot) and al_num_eq(initm, fullm)):
                return ir
            else:
                plan = (None if (fl >= n_tot) else (plan0 if al_num_eq(fl, fl0) else xa_be_x64_gcd_filter_plan(plan0, fl, (xa_gcd_lowmask(fl) ^ -1), None)))
                sub = al_wrap((al_wrap((8 * al_wrap((n_tot - k)))) + nth(1, sp)))
                pre = xa_be_x64_gcd_set_count(nth(0, sp), k, fl, None)
                acc = (cons([12, 4, sub], pre) if (sub > 0) else pre)
                return reverse(xa_gcd_rewrite(nth(2, sp), None, 0, plan, xa_gcd_emit_fills(initm, 0, acc)))

# Index in XS of the first label instruction matching COLD-SPEC (a single `(0 lbl)` instruction or a map of cold
# label names -> t) that starts the out-of-line cold code, or a huge index when absent.
def xa_be_x64_gcd_cold_idx(xs, cold_spec, i):
    if ((xs is None) or (cold_spec is None)):
        return 1073741824
    elif pairp(cold_spec):
        if (not al_eq(head(cold_spec), 0)):
            return 1073741824
        elif (al_eq(head(head(xs)), 0) and al_equal(head(xs), cold_spec)):
            return i
        else:
            return xa_be_x64_gcd_cold_idx(tail(xs), cold_spec, al_wrap((i + 1)))
    elif al_num_eq(al_len(cold_spec), 0):
        return 1073741824
    elif (al_eq(head(head(xs)), 0) and (nth(1, head(xs)) in cold_spec)):
        return i
    else:
        return xa_be_x64_gcd_cold_idx(tail(xs), cold_spec, al_wrap((i + 1)))

# Replace the prologue header push-i of the split prefix (a reversed list holding exactly one (20 k)) by the count
# xa-gcd-run chose (k in running mode, the largest needed count in static mode).
def xa_be_x64_gcd_set_count(xs, k, c, acc):
    if al_num_eq(k, c):
        return xs
    elif (xs is None):
        return reverse(acc)
    elif al_equal(head(xs), [20, k]):
        return xa_rev_prepend(acc, cons([20, c], tail(xs)))
    else:
        return xa_be_x64_gcd_set_count(tail(xs), k, c, cons(head(xs), acc))

# Emit a function body via `xa-be-x64-emit-fn-body-ex` with boolean-join jump threading disabled.
def xa_be_x64_emit_fn_body(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, emit_ord, target, clo_self_vids, cmod1):
    return xa_be_x64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, None, emit_ord, target, clo_self_vids, cmod1)

# Scan one AIR-L function's block terminators for single-value return eligibility, returning `(cons ok-p tail-dep-lbls)`.
def xa_be_x64_sv_scan_blks(blks, i, n, fn_lbl_map, deps):
    if (i >= n):
        return cons(True, deps)
    else:
        blk = xa_air_v_blk_at(blks, i)
        tm = xa_air_blk_term(blk)
        if (tm is None):
            return xa_be_x64_sv_scan_blks(blks, al_wrap((i + 1)), n, fn_lbl_map, deps)
        else:
            top0 = xa_air_term_op(tm)
            top = (top0 if stringp(top0) else (symbol_to_string(top0) if symbolp(top0) else str(top0)))
            targs = xa_air_term_args(tm)
            if al_equal(top, "ret"):
                if (xa_list_len(targs) > 1):
                    return cons(None, None)
                else:
                    return xa_be_x64_sv_scan_blks(blks, al_wrap((i + 1)), n, fn_lbl_map, deps)
            elif (al_equal(top, "tailcall") or al_equal(top, "tailcall.u")):
                flbl = xa_be_x64_fn_lbl(xa_air_v_callee_name(targs), fn_lbl_map)
                return xa_be_x64_sv_scan_blks(blks, al_wrap((i + 1)), n, fn_lbl_map, cons(flbl, deps))
            elif al_equal(top, "tailcall.rt"):
                rnm = xa_air_v_callee_name(targs)
                if al_truthy(xa_be_x64_peep_rt_sv_p(rnm)):
                    return xa_be_x64_sv_scan_blks(blks, al_wrap((i + 1)), n, fn_lbl_map, deps)
                else:
                    return cons(None, None)
            elif (al_equal(top, "tailcall.clo") or al_equal(top, "h.catch-ret")):
                return cons(None, None)
            else:
                return xa_be_x64_sv_scan_blks(blks, al_wrap((i + 1)), n, fn_lbl_map, deps)

# Initial optimistic scan over `funcs`, returning `(cons sv-map dep-alist)` for greatest-fixpoint single-value pruning.
def xa_be_x64_sv_init_loop(funcs, fn_lbl_map, sv_m, deps):
    if (funcs is None):
        return cons(sv_m, deps)
    else:
        fn = head(funcs)
        blks = xa_air_fn_blocks(fn)
        flbl = xa_be_x64_fn_lbl(xa_air_fn_name(fn), fn_lbl_map)
        sr = (
            cons(None, None)
            if al_truthy(xa_air_fn_no_sv_clear_p(fn))
            else xa_be_x64_sv_scan_blks(blks, 0, xa_air_v_nblks(blks), fn_lbl_map, None)
        )
        if al_truthy(head(sr)):
            return xa_be_x64_sv_init_loop(tail(funcs), fn_lbl_map, map_put(sv_m, flbl, True), (deps if (tail(sr) is None) else cons(cons(flbl, tail(sr)), deps)))
        else:
            return xa_be_x64_sv_init_loop(tail(funcs), fn_lbl_map, sv_m, deps)

# Check whether every tailcall dependency label in `ds` remains present in `sv-m`.
def xa_be_x64_sv_deps_ok_p(ds, sv_m):
    if (ds is None):
        return True
    elif (not (head(ds) in sv_m)):
        return None
    else:
        return xa_be_x64_sv_deps_ok_p(tail(ds), sv_m)

# One pruning pass of greatest-fixpoint single-value analysis over `deps`, returning `(list sv-m1 next-deps changed-p)`.
def xa_be_x64_sv_prune_pass(deps, sv_m, keep, chg):
    if (deps is None):
        return [sv_m, keep, chg]
    else:
        ent = head(deps)
        flbl = head(ent)
        if (not (flbl in sv_m)):
            return xa_be_x64_sv_prune_pass(tail(deps), sv_m, keep, chg)
        elif al_truthy(xa_be_x64_sv_deps_ok_p(tail(ent), sv_m)):
            return xa_be_x64_sv_prune_pass(tail(deps), sv_m, cons(ent, keep), chg)
        else:
            return xa_be_x64_sv_prune_pass(tail(deps), map_del(sv_m, flbl), keep, True)

# Iterate single-value tailcall pruning to a fixed point.
def xa_be_x64_sv_fixpoint(deps, sv_m):
    pr = xa_be_x64_sv_prune_pass(deps, sv_m, None, None)
    if al_truthy(nth(2, pr)):
        return xa_be_x64_sv_fixpoint(nth(1, pr), nth(0, pr))
    else:
        return nth(0, pr)

# Compute the exact set of module function labels guaranteed to return with `gs:[224] == 0`.
def xa_be_x64_compute_sv_lbls(funcs, fn_lbl_map):
    ir = xa_be_x64_sv_init_loop(funcs, fn_lbl_map, {}, None)
    if (tail(ir) is None):
        return head(ir)
    else:
        return xa_be_x64_sv_fixpoint(tail(ir), head(ir))

# Classify a call for transitive GC analysis. Only explicit, audited runtime
# entries qualify; an instruction-level `nogc` hint is not a transitive proof.
# local
def xa_be_x64_nogc_call_deps(op, args, attrs, deps):
    callee = xa_air_v_callee_name(args)
    if ((callee is None) or al_truthy(xa_air_v_has_attr_p(attrs, "safepoint"))):
        return None
    elif al_truthy(xa_air_v_call_op_p(op)):
        return cons(callee, (None if al_eq(deps, True) else deps))
    elif (al_truthy(xa_be_x64_rt_nogc_p(callee)) and
        (not al_truthy(string_eq_at(callee, 0, "rt_arena_"))) and
        (not (al_equal(op, "tailcall.rt") and al_truthy(xa_be_x64_rt_variadic_p(callee))))):
        return deps
    else:
        return None

# Scan one block's instructions. Dependencies are t (none yet), a nonempty
# list of callees, or nil for a locally unproved function.
# local
def xa_be_x64_nogc_inst_deps(insts, i, n, deps):
    if ((deps is None) or (i >= n)):
        return deps
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        d1 = (xa_be_x64_nogc_call_deps(op, xa_air_inst_args(ins), xa_air_inst_attrs(ins), deps) if (al_truthy(xa_air_v_call_op_p(op)) or al_equal(op, "call.rt")) else (deps if (al_equal(op, "h.const") or al_equal(op, "h.refine")) else (deps if al_truthy(string_eq_at(op, 0, "v.")) else (deps if (al_truthy(string_eq_at(op, 0, "l.")) and
            (not (al_equal(op, "l.alloc") or
                al_equal(op, "l.alloc.fill") or
                al_equal(op, "l.gc.poll") or
                al_equal(op, "l.sys") or
                al_equal(op, "l.store.wb")))) else None))))
        return xa_be_x64_nogc_inst_deps(insts, al_wrap((i + 1)), n, d1)

# Scan every block, including cold overflow paths and tail jumps that leave
# no MIR safepoint in this frame but can still allocate in the destination.
# local
def xa_be_x64_nogc_blk_deps(blocks, i, n, deps):
    if ((deps is None) or (i >= n)):
        return deps
    else:
        blk = xa_air_v_blk_at(blocks, i)
        ins = xa_air_blk_insts(blk)
        tm = xa_air_blk_term(blk)
        op = str(xa_air_term_op(tm))
        args = xa_air_term_args(tm)
        d1 = (None if al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) else (xa_be_x64_nogc_call_deps(op, args, xa_air_term_attrs(tm), deps) if (al_truthy(xa_air_v_call_op_p(op)) or al_equal(op, "tailcall.rt")) else (deps if (al_equal(op, "ret") or
            al_equal(op, "jump") or
            al_equal(op, "br") or
            al_equal(op, "switch") or
            al_equal(op, "unreachable")) else (deps if (al_equal(op, "trap") and (not al_equal(str(xa_air_v_op_arg1(head(args))), "user"))) else None))))
        return xa_be_x64_nogc_blk_deps(blocks, al_wrap((i + 1)), n, xa_be_x64_nogc_inst_deps(ins, 0, xa_air_v_ninsts(ins), d1))

# Collect optimistic candidates and edges. Calls to missing or GC-capable
# functions are rejected by pruning, while closed recursive cycles survive.
# local
def xa_be_x64_nogc_init(funcs, candidates, edges):
    if (funcs is None):
        return cons(candidates, edges)
    else:
        fn = head(funcs)
        nm = xa_air_fn_name(fn)
        blocks = xa_air_fn_blocks(fn)
        deps = xa_be_x64_nogc_blk_deps(blocks, 0, xa_air_v_nblks(blocks), True)
        return xa_be_x64_nogc_init(tail(funcs), (map_put(candidates, nm, True) if al_truthy(deps) else candidates), (cons(cons(nm, deps), edges) if pairp(deps) else edges))

# Prove transitive no-GC over the functions actually supplied to this backend
# invocation. External callees (including other XAO shards) remain unknown.
def xa_be_x64_compute_nogc_fns(funcs):
    init = xa_be_x64_nogc_init(funcs, {}, None)
    return xa_be_x64_map_or_nil(xa_be_x64_sv_fixpoint(tail(init), head(init)))

# Whitelist non-allocating runtime entries that never read/write `r12`/`r13` (neither inline nor out-of-line)
# and never require GC-rooted argv staging.
def xa_be_x64_rt_nhr_p(callee):
    return (
        (
            al_bool((not al_truthy(string_eq_at(callee, 0, "rt_arena_")))) and
            (
                al_bool((not al_truthy(xa_be_x64_rt_variadic_p(callee)))) and
                (
                    al_bool((not al_equal(callee, "rt_rem_slot"))) and
                    (
                        al_bool((not al_equal(callee, "rt_b_recv_stash_put"))) and
                        (
                            al_bool((not al_equal(callee, "rt_ffi_memset"))) and
                            (
                                al_bool((not al_equal(callee, "rt_fatal_str"))) and
                                (
                                    al_bool((not al_equal(callee, "rt_w1d_in_nursery"))) and
                                    (
                                        al_bool((not al_equal(callee, "rt_w1d_vec_writable"))) and
                                        (
                                            al_bool((not al_equal(callee, "rt_w1d_strbuf_writable"))) and
                                            (
                                                al_bool((not al_equal(callee, "rt_b_equal"))) and
                                                (
                                                    al_bool((not al_equal(callee, "rt_equal_bool"))) and
                                                    (
                                                        al_bool((not al_equal(callee, "rt_b_map_get"))) and
                                                        (
                                                            al_bool((not al_equal(callee, "rt_b_map_has"))) and
                                                            (
                                                                al_bool((not al_equal(callee, "rt_b_map_get_raw"))) and
                                                                (
                                                                    al_bool((not al_equal(callee, "rt_b_map_has_raw"))) and
                                                                    (
                                                                        al_bool((not al_equal(callee, "rt_b_map_get_sym_raw"))) and
                                                                        (
                                                                            al_bool((not al_equal(callee, "rt_b_map_has_sym_raw"))) and
                                                                            (
                                                                                al_bool((not al_equal(callee, "rt_map_get_str_range"))) and
                                                                                (
                                                                                    al_bool((not al_equal(callee, "rt_b_fx_add"))) and
                                                                                    (
                                                                                        al_bool((not al_equal(callee, "rt_b_fx_sub"))) and
                                                                                        (
                                                                                            al_bool((not al_equal(callee, "rt_b_fx_mul"))) and
                                                                                            (
                                                                                                al_bool((not al_equal(callee, "rt_b_fx_div"))) and
                                                                                                al_bool((not al_equal(callee, "rt_b_fx_mod")))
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
        if al_truthy(xa_be_x64_rt_nogc_p(callee))
        else None
    )

# Names of the raw-ABI module leaves (`no-tc`, such as Alien-S `call-leaf` targets) among the functions being compiled.
def xa_be_x64_leaf_fns(funcs, m):
    if (funcs is None):
        return m
    elif al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(head(funcs)), "no-tc")):
        return xa_be_x64_leaf_fns(tail(funcs), map_put(m, xa_air_fn_name(head(funcs)), True))
    else:
        return xa_be_x64_leaf_fns(tail(funcs), m)

# A non-safepoint `call.rt` (site `nogc` hint, no GC/alloc/io effects) to a `no-tc` leaf compiled in the same module:
# the callee runs without an Alien thread context, so it cannot reach the collector, and the caller's analysis may
# treat the site as an ordinary call-graph edge whose callee body is then checked transitively.
def xa_be_x64_leaf_call_p(op, callee, attrs, leaf_m):
    return (
        (
            (
                (
                    (
                        lambda ng:
                            (
                                al_bool((not (ng is None))) and
                                (
                                    al_bool((not (tail(ng) is None))) and
                                    al_bool(al_num_eq((tail(xa_air_v_attr_eff_mask(attrs, 0, None)) & 28), 0))
                                )
                            )
                    )(xa_air_v_get_attr(attrs, "nogc"))
                    if pairp(attrs)
                    else None
                )
                if (callee in leaf_m)
                else None
            )
            if al_equal(op, "call.rt")
            else None
        )
        if (not (leaf_m is None))
        else None
    )

# Classify a call for transitive no-heap-regs analysis (strictly stronger than `nogc`: rejects heap-reg RT helpers
# and variadic staging calls so `r12`/`r13` can be unlocked as callee-saved GPRs in uncounted frames).
# local
def xa_be_x64_nhr_call_deps(op, args, attrs, deps, leaf_m):
    callee = xa_air_v_callee_name(args)
    if ((callee is None) or al_truthy(xa_air_v_has_attr_p(attrs, "safepoint"))):
        return None
    elif al_truthy(xa_air_v_call_op_p(op)):
        return cons(callee, (None if al_eq(deps, True) else deps))
    elif al_truthy(xa_be_x64_rt_nhr_p(callee)):
        return deps
    elif al_truthy(xa_be_x64_leaf_call_p(op, callee, attrs, leaf_m)):
        return cons(callee, (None if al_eq(deps, True) else deps))
    else:
        return None

# Scan one block's instructions for no-heap-regs eligibility (excluding alloc, GC, WB, syscall, hp/hl, and fp.get).
# local
def xa_be_x64_nhr_inst_deps(insts, i, n, deps, leaf_m):
    if ((deps is None) or (i >= n)):
        return deps
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        d1 = (xa_be_x64_nhr_call_deps(op, xa_air_inst_args(ins), xa_air_inst_attrs(ins), deps, leaf_m) if (al_truthy(xa_air_v_call_op_p(op)) or al_equal(op, "call.rt")) else (deps if (al_equal(op, "h.const") or al_equal(op, "h.refine")) else (deps if al_truthy(string_eq_at(op, 0, "v.")) else (deps if (al_truthy(string_eq_at(op, 0, "l.")) and
            (not (al_equal(op, "l.alloc") or
                al_equal(op, "l.alloc.fill") or
                al_equal(op, "l.gc.poll") or
                al_equal(op, "l.sys") or
                al_equal(op, "l.store.wb") or
                al_equal(op, "l.fp.get") or
                al_equal(op, "l.arena.enter") or
                al_equal(op, "l.arena.exit") or
                al_equal(op, "l.hp.get") or
                al_equal(op, "l.hp.set") or
                al_equal(op, "l.hl.get") or
                al_equal(op, "l.hl.set")))) else None))))
        return xa_be_x64_nhr_inst_deps(insts, al_wrap((i + 1)), n, d1, leaf_m)

# Scan all blocks of one function for no-heap-regs eligibility (rejecting handlers, user traps, and non-nhr calls).
# local
def xa_be_x64_nhr_blk_deps(blocks, i, n, deps, leaf_m):
    if ((deps is None) or (i >= n)):
        return deps
    else:
        blk = xa_air_v_blk_at(blocks, i)
        ins = xa_air_blk_insts(blk)
        tm = xa_air_blk_term(blk)
        op = str(xa_air_term_op(tm))
        args = xa_air_term_args(tm)
        d1 = (None if al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) else (xa_be_x64_nhr_call_deps(op, args, xa_air_term_attrs(tm), deps, leaf_m) if (al_truthy(xa_air_v_call_op_p(op)) or al_equal(op, "tailcall.rt")) else (deps if (al_equal(op, "ret") or
            al_equal(op, "jump") or
            al_equal(op, "br") or
            al_equal(op, "switch") or
            al_equal(op, "unreachable")) else (deps if (al_equal(op, "trap") and (not al_equal(str(xa_air_v_op_arg1(head(args))), "user"))) else None))))
        return xa_be_x64_nhr_blk_deps(blocks, al_wrap((i + 1)), n, xa_be_x64_nhr_inst_deps(ins, 0, xa_air_v_ninsts(ins), d1, leaf_m), leaf_m)

# Collect optimistic no-heap-regs candidates and call-graph edges across `funcs` for GFP pruning.
# local
def xa_be_x64_nhr_init(funcs, candidates, edges, leaf_m):
    if (funcs is None):
        return cons(candidates, edges)
    else:
        fn = head(funcs)
        nm = xa_air_fn_name(fn)
        blocks = xa_air_fn_blocks(fn)
        deps = xa_be_x64_nhr_blk_deps(blocks, 0, xa_air_v_nblks(blocks), True, leaf_m)
        return xa_be_x64_nhr_init(tail(funcs), (map_put(candidates, nm, True) if al_truthy(deps) else candidates), (cons(cons(nm, deps), edges) if pairp(deps) else edges), leaf_m)

# Prove transitive no-heap-regs over `funcs`: functions in the returned map never read/write `r12`/`r13`
# directly or transitively (even across mutual recursion) and can unlock `r12`/`r13` as callee-saved GPRs.
def xa_be_x64_compute_nhr_fns(funcs):
    init = xa_be_x64_nhr_init(funcs, {}, None, xa_be_x64_leaf_fns(funcs, {}))
    return xa_be_x64_map_or_nil(xa_be_x64_sv_fixpoint(tail(init), head(init)))

# Build a hoisted `(nhr-fns . nhr-target)` context once per module/chunk (or nil when no function qualifies).
def xa_be_x64_mk_nhr_ctx(funcs, target):
    if ((target is None) or (not al_equal(xa_air_ra_tgt_name(target), "x86-64"))):
        return None
    else:
        nhr = xa_be_x64_compute_nhr_fns(funcs)
        if (nhr is None):
            return None
        else:
            return cons(nhr, xa_air_ra_target_x64_for_nhr(target))

# True when every callee name in `deps` equals `self-nm` (for single-function self-only no-heap-regs checks).
# local
def xa_be_x64_nhr_all_self_p(deps, self_nm):
    if (deps is None):
        return True
    elif al_equal(head(deps), self_nm):
        return xa_be_x64_nhr_all_self_p(tail(deps), self_nm)
    else:
        return None

# Single-function no-heap-regs check for callers without module-wide facts: succeeds on leaf, RT-nhr-only,
# or purely self-recursive functions.
def xa_be_x64_fn_local_nhr_p(air_fn):
    blocks = xa_air_fn_blocks(air_fn)
    deps = xa_be_x64_nhr_blk_deps(blocks, 0, xa_air_v_nblks(blocks), True, None)
    if (deps is None):
        return None
    elif al_eq(deps, True):
        return True
    else:
        return xa_be_x64_nhr_all_self_p(deps, xa_air_fn_name(air_fn))

# Initial IPRA state `(vec leaf-m name-m lbl-m callee-m)` (no-tc no-heap-regs leaves; callee name and label -> mask;
# leaves called from inside the module), or nil.
def xa_be_x64_ipra_init(funcs, nhr_ctx):
    nhr = (head(nhr_ctx) if pairp(nhr_ctx) else None)
    if (not al_truthy(xa_cmod_map_p(nhr))):
        return None
    else:
        leaf_m = xa_be_x64_ipra_leaf_set(funcs, nhr, {})
        if al_num_eq(al_len(leaf_m), 0):
            return None
        else:
            return [leaf_m, {}, {}, xa_be_x64_ipra_callees(funcs, leaf_m, {})]

# Leaves in `leaf-m` that some function in `funcs` reaches through a raw leaf call (xa-be-x64-leaf-call-p).
def xa_be_x64_ipra_callees(funcs, leaf_m, m):
    if (funcs is None):
        return m
    else:
        blocks = xa_air_fn_blocks(head(funcs))
        return xa_be_x64_ipra_callees(tail(funcs), leaf_m, xa_be_x64_ipra_callees_blks(blocks, 0, xa_air_v_nblks(blocks), leaf_m, m))

# Block walk of xa-be-x64-ipra-callees.
def xa_be_x64_ipra_callees_blks(blocks, i, n, leaf_m, m):
    if (i >= n):
        return m
    else:
        insts = xa_air_blk_insts(xa_air_v_blk_at(blocks, i))
        return xa_be_x64_ipra_callees_blks(blocks, al_wrap((i + 1)), n, leaf_m, xa_be_x64_ipra_callees_insts(insts, 0, xa_air_v_ninsts(insts), leaf_m, m))

# Instruction walk of xa-be-x64-ipra-callees.
def xa_be_x64_ipra_callees_insts(insts, j, n, leaf_m, m):
    if (j >= n):
        return m
    else:
        ins = xa_air_v_inst_at(insts, j)
        args = xa_air_inst_args(ins)
        callee = (xa_air_v_callee_name(args) if pairp(args) else None)
        return xa_be_x64_ipra_callees_insts(insts, al_wrap((j + 1)), n, leaf_m, (
            map_put(m, callee, True)
            if (stringp(callee) and
                al_truthy(xa_be_x64_leaf_call_p(str(xa_air_inst_op(ins)), callee, xa_air_inst_attrs(ins), leaf_m)))
            else m
        ))

# True when `m` is a non-empty map (a module-wide fact set rather than a tag like 'local).
def xa_cmod_map_p(m):
    return (
        al_bool((not (m is None))) and
        (al_bool((not symbolp(m))) and (al_bool((not pairp(m))) and al_bool((al_len(m) > 0))))
    )

# Names of the `no-tc` functions in `funcs` that the no-heap-regs analysis proved (their r12/r13 are saved) and
# whose parameters and results are all integers or raw pointers (an FP/SIMD value crosses the call in XMM registers,
# which the narrowed clobbers never list).
def xa_be_x64_ipra_leaf_set(funcs, nhr, m):
    if (funcs is None):
        return m
    elif (al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(head(funcs)), "no-tc")) and
        (xa_air_fn_name(head(funcs)) in nhr) and
        al_truthy(xa_be_x64_ipra_int_params_p(xa_air_fn_params(head(funcs)))) and
        al_truthy(xa_be_x64_ipra_int_tys_p(xa_air_fn_rets(head(funcs))))):
        return xa_be_x64_ipra_leaf_set(tail(funcs), nhr, map_put(m, xa_air_fn_name(head(funcs)), True))
    else:
        return xa_be_x64_ipra_leaf_set(tail(funcs), nhr, m)

# True for the integer and raw-pointer AIR types that travel in GPRs only.
def xa_be_x64_ipra_int_ty_p(ty):
    t0 = (ty if stringp(ty) else str(ty))
    return (
        al_equal(t0, "i64") or
        (
            al_equal(t0, "i32") or
            (al_equal(t0, "i16") or (al_equal(t0, "i8") or (al_equal(t0, "b1") or al_equal(t0, "ptr"))))
        )
    )

# True when every type in the list is an integer or raw pointer type.
def xa_be_x64_ipra_int_tys_p(tys):
    if (tys is None):
        return True
    elif al_truthy(xa_be_x64_ipra_int_ty_p(head(tys))):
        return xa_be_x64_ipra_int_tys_p(tail(tys))
    else:
        return None

# True when every `(name type)` parameter has an integer or raw pointer type.
def xa_be_x64_ipra_int_params_p(ps):
    if (ps is None):
        return True
    elif (pairp(head(ps)) and
        pairp(tail(head(ps))) and
        al_truthy(xa_be_x64_ipra_int_ty_p(nth(1, head(ps))))):
        return xa_be_x64_ipra_int_params_p(tail(ps))
    else:
        return None

# True when every call argument is an integer literal or an integer/pointer variable.
def xa_be_x64_ipra_int_args_p(args, valtbl):
    if (args is None):
        return True
    elif al_eq(xa_air_v_op_tag(head(args)), sym("imm-i")):
        return xa_be_x64_ipra_int_args_p(tail(args), valtbl)
    elif (al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
        al_truthy(xa_be_x64_ipra_int_ty_p(xa_air_v_op_type(head(args), valtbl)))):
        return xa_be_x64_ipra_int_args_p(tail(args), valtbl)
    else:
        return None

# True when every `(name type)` destination has an integer or raw pointer type.
def xa_be_x64_ipra_int_dsts_p(ds):
    if (ds is None):
        return True
    elif al_truthy(xa_be_x64_ipra_int_ty_p(xa_air_v_dst_type(head(ds)))):
        return xa_be_x64_ipra_int_dsts_p(tail(ds))
    else:
        return None

# Records the clobber mask of a just-compiled leaf under its name and every entry label of its IR.
def xa_be_x64_ipra_record(ipra, fn, ir):
    if ((ipra is None) or (not (xa_air_fn_name(fn) in ipra[0]))):
        return ipra
    else:
        mask = xa_be_x64_ipra_ir_mask(ir, xa_be_x64_ipra_own_lbls(ir, {}), ipra[2], 0)
        if (mask < 0):
            return ipra
        else:
            return [
                ipra[0],
                map_put(ipra[1], xa_air_fn_name(fn), mask),
                xa_be_x64_ipra_put_lbls(ir, mask, ipra[2]),
                ipra[3]
            ]

# String labels defined in a function's IR (its entry label and aliases).
def xa_be_x64_ipra_own_lbls(ir, m):
    if (ir is None):
        return m
    elif (al_num_eq(head(head(ir)), 0) and stringp(nth(1, head(ir)))):
        return xa_be_x64_ipra_own_lbls(tail(ir), map_put(m, nth(1, head(ir)), True))
    else:
        return xa_be_x64_ipra_own_lbls(tail(ir), m)

# Maps every string label defined in `ir` to `mask`.
def xa_be_x64_ipra_put_lbls(ir, mask, m):
    if (ir is None):
        return m
    elif (al_num_eq(head(head(ir)), 0) and stringp(nth(1, head(ir)))):
        return xa_be_x64_ipra_put_lbls(tail(ir), mask, map_put(m, nth(1, head(ir)), mask))
    else:
        return xa_be_x64_ipra_put_lbls(tail(ir), mask, m)

# Mask contribution of a call or jump target: local numeric labels and the function's own labels add nothing, a
# no-return runtime error entry never comes back, a recorded leaf adds its mask, anything else is unknown (-1).
def xa_be_x64_ipra_tgt_mask(tgt, own, lbl_m):
    if numberp(tgt):
        return 0
    elif (not stringp(tgt)):
        return -1
    elif (tgt in own):
        return 0
    elif al_truthy(xa_be_x64_noreturn_rt_p(tgt)):
        return 0
    elif (tgt in lbl_m):
        return lbl_m.get(tgt)
    else:
        return -1

# GPRs (read or) written by one final IR instruction for IPRA, or -1 when it is outside the audited set or writes
# an FP/SIMD register.
def xa_be_x64_ipra_ins_mask(ins, own, lbl_m):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 9):
        return xa_be_x64_ipra_tgt_mask(nth(1, ins), own, lbl_m)
    elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6):
        return xa_be_x64_ipra_tgt_mask(nth(2, ins), own, lbl_m)
    elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
        return xa_be_x64_ipra_tgt_mask(nth(1, ins), own, lbl_m)
    elif al_equal(__xar_case_k, 20) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 75):
        return 0
    elif al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 57):
        return al_wrap((1 << (nth(1, ins) & 63)))
    elif al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 92):
        return -1
    else:
        return xa_be_x64_ccw_ins_gpr_mask(ins)

# Union of the instruction masks of `ir` restricted to the caller-saved GPRs (callee-saved ones are restored by
# every function's own frame), or -1 as soon as one instruction is unknown.
def xa_be_x64_ipra_ir_mask(ir, own, lbl_m, acc):
    if (ir is None):
        return (acc & 4039)
    else:
        m = xa_be_x64_ipra_ins_mask(head(ir), own, lbl_m)
        if (m < 0):
            return -1
        else:
            return xa_be_x64_ipra_ir_mask(tail(ir), own, lbl_m, (acc | m))

# Caller-saved allocatable GPR names by register number (r11 is the reserved scratch and never allocated).
def xa_be_x64_ipra_gpr_name(r):
    __xar_case_k = r
    if al_equal(__xar_case_k, 0):
        return "rax"
    elif al_equal(__xar_case_k, 1):
        return "rcx"
    elif al_equal(__xar_case_k, 2):
        return "rdx"
    elif al_equal(__xar_case_k, 6):
        return "rsi"
    elif al_equal(__xar_case_k, 7):
        return "rdi"
    elif al_equal(__xar_case_k, 8):
        return "r8"
    elif al_equal(__xar_case_k, 9):
        return "r9"
    elif al_equal(__xar_case_k, 10):
        return "r10"
    else:
        return None

# Register names for the bits of `mask` among `regs`.
def xa_be_x64_ipra_mask_names(regs, mask, acc):
    if (regs is None):
        return reverse(acc)
    elif al_num_eq((mask & al_wrap((1 << (head(regs) & 63)))), 0):
        return xa_be_x64_ipra_mask_names(tail(regs), mask, acc)
    else:
        return xa_be_x64_ipra_mask_names(tail(regs), mask, cons(xa_be_x64_ipra_gpr_name(head(regs)), acc))

# Mask of the first `n` SysV integer argument registers (rdi rsi rdx rcx r8 r9), written by the call setup.
def xa_be_x64_ipra_arg_mask(n):
    __xar_case_k = n
    if al_equal(__xar_case_k, 0):
        return 0
    elif al_equal(__xar_case_k, 1):
        return 128
    elif al_equal(__xar_case_k, 2):
        return 192
    elif al_equal(__xar_case_k, 3):
        return 196
    elif al_equal(__xar_case_k, 4):
        return 198
    elif al_equal(__xar_case_k, 5):
        return 454
    else:
        return 966

# Narrow the MIR clobbers of every eligible raw leaf call (see xa-be-x64-ipra-site-mask) in `mir` (the
# xa-be-x64-build-mir-nogc result). MIR block i and instruction j mirror AIR block i, instruction j.
def xa_be_x64_ipra_apply(mir, air_fn, ipra_m):
    blocks = xa_air_fn_blocks(air_fn)
    if ((ipra_m is None) or
        al_num_eq(al_len(ipra_m), 0) or
        al_truthy(xa_air_ra_blocks_have_handler_p(blocks, 0, xa_air_v_nblks(blocks)))):
        return mir
    else:
        mfn = nth(0, mir)
        return cons(
            vec_set(
                mfn,
                3,
                xa_be_x64_ipra_apply_blks(blocks, 0, xa_air_v_nblks(blocks), xa_air_ra_mfn_blks(mfn), ipra_m, xa_air_fn_valtbl(air_fn))
            ),
            tail(mir)
        )

# Rewrites the MIR blocks for xa-be-x64-ipra-apply, returning the updated block vector.
def xa_be_x64_ipra_apply_blks(blocks, i, n, mblks, ipra_m, valtbl):
    if (i >= n):
        return mblks
    else:
        insts = xa_air_blk_insts(xa_air_v_blk_at(blocks, i))
        mb = al_vec_ref(mblks, i)
        ms = xa_air_ra_mblk_minsts(mb)
        ms1 = xa_be_x64_ipra_apply_insts(insts, 0, xa_air_v_ninsts(insts), ms, ipra_m, valtbl)
        return xa_be_x64_ipra_apply_blks(blocks, al_wrap((i + 1)), n, (mblks if al_eq(ms1, ms) else vec_set(mblks, i, vec_set(mb, 4, ms1))), ipra_m, valtbl)

# Replaces each eligible call minst by a plain (non-call) instruction with the narrowed explicit clobbers, returning
# the updated instruction vector.
def xa_be_x64_ipra_apply_insts(insts, j, n, minsts, ipra_m, valtbl):
    if (j >= n):
        return minsts
    else:
        mi = al_vec_ref(minsts, j)
        mask = xa_be_x64_ipra_site_mask(xa_air_v_inst_at(insts, j), mi, ipra_m, valtbl)
        return xa_be_x64_ipra_apply_insts(insts, al_wrap((j + 1)), n, (
            vec_set(
                minsts,
                j,
                xa_air_ra_mk_minst(
                    mi[0],
                    mi[1],
                    mi[2],
                    cons("flags", xa_be_x64_ipra_mask_names([0, 1, 2, 6, 7, 8, 9, 10], mask, None)),
                    0
                )
            )
            if (mask >= 0)
            else minsts
        ), ipra_m, valtbl)

# Clobbered GPR mask of an eligible site, or -1: a `nogc` call.rt (no GC/alloc/io effects) with at most six
# integer/pointer arguments and results to a recorded leaf, whose MIR is a plain call (flag 2 only: no safepoint,
# cold-call or other bits). Clearing that flag only changes the allocator's crossing and clobber sets: frame layout,
# stack alignment and frameless decisions come from the AIR scan (xa-be-x64-scan-fn-frame), which still sees the call.
def xa_be_x64_ipra_site_mask(ins, mi, ipra_m, valtbl):
    args = xa_air_inst_args(ins)
    callee = (xa_air_v_callee_name(args) if pairp(args) else None)
    if (stringp(callee) and
        (callee in ipra_m) and
        al_num_eq(mi[4], 2) and
        (xa_list_len(tail(args)) <= 6) and
        al_truthy(xa_be_x64_ipra_int_args_p(tail(args), valtbl)) and
        al_truthy(xa_be_x64_ipra_int_dsts_p(xa_air_inst_dsts(ins))) and
        al_truthy(xa_be_x64_leaf_call_p(str(xa_air_inst_op(ins)), callee, xa_air_inst_attrs(ins), ipra_m))):
        return (ipra_m.get(callee) | (1 | xa_be_x64_ipra_arg_mask(xa_list_len(tail(args)))))
    else:
        return -1

# Compile one AIR-L function with optional module-wide single-value, GC, and no-heap-regs facts.
def xa_be_x64_compile_fn_with_facts_nhr(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, nogc_fns, nhr_ctx):
    return xa_be_x64_compile_fn_with_facts_ipra(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, nogc_fns, nhr_ctx, None)

# As xa-be-x64-compile-fn-with-facts-nhr, also narrowing the clobbers of raw leaf calls to the callee masks in `ipra-m`.
def xa_be_x64_compile_fn_with_facts_ipra(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, nogc_fns, nhr_ctx, ipra_m):
    wide_site = xa_be_x64_wide_abi_site(air_l_fn)
    if (wide_site is None):
        return xa_be_x64_compile_fn_ra_sv_td_ipra(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, None, nogc_fns, nhr_ctx, ipra_m)
    else:
        return xa_air_err(("x64 SIMD: 256-bit vector crosses a function boundary as " + (wide_site + (" in " + str(xa_air_fn_name(air_l_fn))))))

# Compile one AIR-L function with optional module-wide single-value and GC facts (using local no-heap-regs check).
# local
def xa_be_x64_compile_fn_with_facts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, nogc_fns):
    return xa_be_x64_compile_fn_with_facts_nhr(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, nogc_fns, sym("local"))

# Compile one AIR-L function to x86-64 IR, returning an error value (fail closed) when a 256-bit vector would cross
# a function boundary, which the SysV lowering cannot carry; otherwise `xa-be-x64-compile-fn-ra` does the work.
def xa_be_x64_compile_fn_with_tgt(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target):
    return xa_be_x64_compile_fn_with_facts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, None, None)

# An empty map as nil, so the boolean-join consumers (all nil-guarded) skip their per-branch lookups.
def xa_be_x64_map_or_nil(m):
    if al_num_eq(al_len(m), 0):
        return None
    else:
        return m

# MIR build (with the `nogc-fns` callee set) plus allocation `(air-fn mir-res ra-res)`: small constants live across a
# safepoint are first cloned at their uses (xa-air-ra-remat-presplit); if the allocator still spills one, the function
# is re-lowered once with the spilled constants rematerialized (xa-air-ra-remat-fn) when that keeps the frame no
# larger. The O(N) fast allocator does neither.
def xa_be_x64_ra_remat(air_fn0, fast_ra_p, check_p, target, nogc_fns):
    return xa_be_x64_ra_remat_ipra(air_fn0, fast_ra_p, check_p, target, nogc_fns, None)

# xa-be-x64-ra-remat with the raw leaf call clobbers narrowed by `ipra-m` (callee name -> clobbered GPR mask). A
# function holding a dual-width AVX2 select (xa-air-opt-lv-avx2-p) whose allocation leaves a 256-bit instruction
# without a register-resident lowering (the fast allocator, or xa-be-x64-wide-unlowered-p: a spilled vector, or a
# load / store whose base and offset both spilled) is allocated again with every select sent to its 128-bit arm
# (xa-air-opt-lv-avx2-strip-fn), so it never fails to compile.
def xa_be_x64_ra_remat_ipra(air_fn00, fast_ra_p, check_p, target, nogc_fns, ipra_m):
    dual = xa_air_opt_lv_avx2_p(air_fn00)
    r = (
        None
        if (al_truthy(dual) and al_truthy(fast_ra_p))
        else xa_be_x64_ra_remat_core(air_fn00, fast_ra_p, check_p, target, nogc_fns, ipra_m)
    )
    if (al_truthy(dual) and
        ((r is None) or
            al_truthy(xa_be_x64_wide_unlowered_p(nth(0, r), nth(1, nth(1, r)), xa_air_ra_res_loc_map(nth(2, r)))))):
        return xa_be_x64_ra_remat_core(xa_air_opt_lv_avx2_strip_fn(air_fn00), fast_ra_p, check_p, target, nogc_fns, ipra_m)
    else:
        return r

# xa-be-x64-ra-remat-ipra without the AVX2 retry: the function's product tags are legalized for GC-root rule R1
# first (xa-air-l-r1w-fn), then its vector offsets fold into SIB displacements (xa-be-x64-vsib-fold-fn).
def xa_be_x64_ra_remat_core(air_fn00, fast_ra_p, check_p, target, nogc_fns, ipra_m):
    air_fn0 = xa_be_x64_vsib_fold_fn(xa_air_l_r1w_fn(air_fn00))
    air_fn = (air_fn0 if al_truthy(fast_ra_p) else xa_air_ra_remat_presplit(air_fn0, target))
    mir0 = xa_be_x64_ipra_apply(xa_be_x64_build_mir_nogc(air_fn, target, nogc_fns), air_fn, ipra_m)
    ra0 = (
        xa_air_ra_allocate_fast_opts(nth(0, mir0), target, check_p)
        if al_truthy(fast_ra_p)
        else xa_air_ra_allocate_opts(nth(0, mir0), target, check_p)
    )
    fn1 = (None if al_truthy(fast_ra_p) else xa_air_ra_remat_fn(air_fn, nth(0, mir0), ra0, target))
    if (fn1 is None):
        return [air_fn, mir0, ra0]
    else:
        mir1 = xa_be_x64_ipra_apply(xa_be_x64_build_mir_nogc(fn1, target, nogc_fns), fn1, ipra_m)
        ra1 = xa_air_ra_allocate_opts(nth(0, mir1), target, check_p)
        if al_truthy(xa_air_ra_remat_better_p(ra0, ra1)):
            return [fn1, mir1, ra1]
        else:
            return [air_fn, mir0, ra0]

# Lower one ABI-checked AIR-L function with optional module-wide `sv-m`, target descriptor `td`, `nogc-fns`, and
# `nhr-ctx` (`(nhr-fns . nhr-target)`, `('local . nhr-target)` / `'local` for self-only check, or `nil`).
def xa_be_x64_compile_fn_ra_sv_td_nhr(air_l_fn0, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target0, sv_m, td, nogc_fns, nhr_ctx):
    return xa_be_x64_compile_fn_ra_sv_td_ipra(air_l_fn0, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target0, sv_m, td, nogc_fns, nhr_ctx, None)

# Attach internal proof metadata once per module compilation, never under a user function's string key.
def xa_be_x64_fpx_label_map(labels):
    m = ({} if (labels is None) else labels)
    if (sym("xa-fpx-preconditions") in m):
        return m
    else:
        return map_put(m, sym("xa-fpx-preconditions"), xa_be_x64_fpx_user_table())

# Legalize before RA. Only the private full-runtime XAO label map carries the trusted proof key.
def xa_be_x64_compile_fn_ra_sv_td_ipra(air_l_fn0, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target0, sv_m, td, nogc_fns, nhr_ctx, ipra_m):
    rt = (fn_lbl_map.get(sym("xa-fpx-runtime-preconditions")) if al_truthy(fn_lbl_map) else None)
    p = (
        rt
        if al_truthy(rt)
        else (fn_lbl_map.get(sym("xa-fpx-preconditions")) if al_truthy(fn_lbl_map) else None)
    )
    return xa_be_x64_compile_fn_legalized(xa_be_x64_legalize_fpx(air_l_fn0, p, al_bool((not (rt is None)))), fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target0, sv_m, td, nogc_fns, nhr_ctx, ipra_m)

# Shared post-legalization backend. Runtime callers must apply their trusted whole-module context first.
def xa_be_x64_compile_fn_legalized(air_l_fn0, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target0, sv_m, td, nogc_fns, nhr_ctx, ipra_m):
    if (al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(air_l_fn0), "x64-hw-leaf")) and
        ((td is None) or (not al_truthy(xa_tgt_windows_p(td))))):
        return xa_x64_compile_media_leaf(xa_air_fn_name(air_l_fn0), cmod)
    elif (al_equal(xa_air_fn_name(air_l_fn0), "rt_sha1_blocks_shani") and
        al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(air_l_fn0), "hw-sha1")) and
        al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(air_l_fn0), "noguard")) and
        ((td is None) or (not al_truthy(xa_tgt_windows_p(td))))):
        bl = xa_be_x64_reserve_blk_lbls(2, cmod)
        return xa_air_ok(
            [
                xa_be_x64_sha1_hw_ir(
                    xa_be_x64_fn_lbl("rt_sha1_blocks_shani", fn_lbl_map),
                    head(bl),
                    al_wrap((head(bl) + 1))
                ),
                tail(bl),
                [0, 0, 0, sym("fast"), ([None, 0, True, 0] if al_truthy(check_p) else None)]
            ]
        )
    else:
        fn0_name = xa_air_fn_name(air_l_fn0)
        nhr_tag = (head(nhr_ctx) if pairp(nhr_ctx) else nhr_ctx)
        nhr_tgt = (tail(nhr_ctx) if pairp(nhr_ctx) else None)
        is_nhr = (
            (
                (
                    (xa_be_x64_fn_local_nhr_p(air_l_fn0) if al_eq(nhr_tag, sym("local")) else (None if (nhr_tag is None) else al_bool((fn0_name in nhr_tag))))
                    if al_equal(xa_air_ra_tgt_name(target0), "x86-64")
                    else None
                )
                if (not al_truthy(xa_cmod_sandbox_p(cmod)))
                else None
            )
            if (not al_truthy(fast_ra_p))
            else None
        )
        target = (
            (xa_air_ra_target_x64_for_nhr(target0) if (nhr_tgt is None) else nhr_tgt)
            if al_truthy(is_nhr)
            else target0
        )
        eff_nogc = (nogc_fns if (not al_truthy(is_nhr)) else (map_put({}, fn0_name, True) if (nogc_fns is None) else (nogc_fns if (fn0_name in nogc_fns) else map_put(nogc_fns, fn0_name, True))))
        rm = xa_be_x64_ra_remat_ipra(air_l_fn0, fast_ra_p, check_p, target, eff_nogc, ipra_m)
        air_l_fn = nth(0, rm)
        mir_res = nth(1, rm)
        mfn = nth(0, mir_res)
        vmap = nth(1, mir_res)
        vrep_m = nth(2, mir_res)
        bmap = nth(3, mir_res)
        clo_self_vids = nth(4, mir_res)
        ra_res = nth(2, rm)
        ra_chk = (xa_air_ra_check_result(mfn, target, ra_res) if al_truthy(check_p) else [True, None])
        if (nth(0, ra_chk) is None):
            return xa_air_err(("Post-RA check failed in " + (xa_air_fn_name(air_l_fn) + (": " + xa_be_x64_join_errs(nth(1, ra_chk))))))
        else:
            fname = xa_air_fn_name(air_l_fn)
            fn_lbl = xa_be_x64_fn_lbl(fname, fn_lbl_map)
            fattrs = xa_air_fn_attrs(air_l_fn)
            noguard_p = xa_air_v_has_attr_p(fattrs, "noguard")
            entry_aliases = xa_be_x64_fn_entry_aliases(fattrs, None)
            blks = xa_air_fn_blocks(air_l_fn)
            nblks = xa_air_v_nblks(blks)
            bl_res = xa_be_x64_reserve_blk_lbls(nblks, cmod)
            blk_lbl_map = head(bl_res)
            cmod1 = tail(bl_res)
            loc_map = xa_air_ra_res_loc_map(ra_res)
            use_cnt_m = xa_be_x64_count_fn_uses(blks, nblks, vmap, al_len(xa_air_ra_mfn_vregs(mfn)))
            bjoin_m = xa_be_x64_map_or_nil(xa_be_x64_build_bool_joins(blks, 0, nblks, use_cnt_m, {}))
            emit_ord = xa_be_x64_partition_cold_order_ex(xa_air_ra_res_order(ra_res), blks, bjoin_m, None, None)
            fr0 = xa_be_x64_fr_with_scratch(
                xa_be_x64_build_frame_opts(air_l_fn, mfn, ra_res, vrep_m, sym("try-frameless")),
                target
            )
            res0 = xa_be_x64_emit_fn_body_sv_td(air_l_fn, ra_res, loc_map, vmap, fr0, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1, sv_m, td)
            need_retry = (xa_be_x64_ir_uses_neg_rbp_p(head(res0)) if al_truthy(xa_be_x64_fr_frameless_p(fr0)) else None)
            fr = (
                xa_be_x64_fr_with_scratch(
                    xa_be_x64_build_frame_opts(air_l_fn, mfn, ra_res, vrep_m, sym("force-frame")),
                    target
                )
                if al_truthy(need_retry)
                else fr0
            )
            res1 = (
                xa_be_x64_emit_fn_body_sv_td(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1, sv_m, td)
                if al_truthy(need_retry)
                else res0
            )
            ir_list = head(res1)
            new_cmod = tail(res1)
            n_vregs = al_len(xa_air_ra_mfn_vregs(mfn))
            n_gc_slots = xa_be_x64_fr_n_tot(fr)
            tot_bytes = xa_be_x64_fr_tot_bytes(fr)
            pushi0 = xa_be_x64_ir_first_pushi(ir_list)
            n_gc_min = (
                xa_list_len(xa_be_x64_fr_saved_roots(fr))
                if (numberp(pushi0) and (pushi0 < n_gc_slots) and al_truthy(xa_cmod_o2_p(cmod1)))
                else n_gc_slots
            )
            min_guard = (0 if al_truthy(xa_be_x64_fr_frameless_p(fr)) else al_wrap((tot_bytes + 16)))
            chk = (
                xa_be_x64_check_ir_full(ir_list, xa_be_x64_fr_counted_p(fr), n_gc_min, noguard_p, min_guard)
                if al_truthy(check_p)
                else cons(True, None)
            )
            if (head(chk) is None):
                return xa_air_err(("Post-emission IR check failed in " + (fname + (": " + xa_be_x64_join_errs(tail(chk))))))
            else:
                return xa_air_ok(
                    [
                        ir_list,
                        new_cmod,
                        [
                            n_vregs,
                            n_gc_slots,
                            tot_bytes,
                            xa_air_ra_res_mode(ra_res),
                            ([xa_be_x64_fr_counted_p(fr), n_gc_min, noguard_p, min_guard] if al_truthy(check_p) else None)
                        ]
                    ]
                )

# Re-run the post-emission check on a checked function's peepholed IR, the instructions the assembler encodes, with
# the frame facts its compile meta carries; nil when it passes, else the diagnostic (also when the facts are absent).
def xa_be_x64_final_ir_err(fname, ir, meta):
    ca = xa_nth_safe(4, meta)
    chk = (
        xa_be_x64_check_ir_full(ir, nth(0, ca), nth(1, ca), nth(2, ca), nth(3, ca))
        if pairp(ca)
        else cons(None, ["no post-emission frame facts"])
    )
    if al_truthy(head(chk)):
        return None
    else:
        return ("Post-peephole IR check failed in " + (fname + (": " + xa_be_x64_join_errs(tail(chk)))))

# Lower one ABI-checked AIR-L function with optional module-wide single-value map `sv-m` and target descriptor `td`.
def xa_be_x64_compile_fn_ra_sv_td(air_l_fn0, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, td, nogc_fns):
    return xa_be_x64_compile_fn_ra_sv_td_nhr(air_l_fn0, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, td, nogc_fns, sym("local"))

# Lower one ABI-checked AIR-L function with optional module-wide single-value map `sv-m`.
def xa_be_x64_compile_fn_ra_sv(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m):
    return xa_be_x64_compile_fn_ra_sv_td(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, None, None)

# Lower one ABI-checked AIR-L function: MIR build, full or fast RA, optional post-RA check, optimistic frameless
# emission with automatic framed retry on negative-rbp access, and IR check.
def xa_be_x64_compile_fn_ra(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target):
    return xa_be_x64_compile_fn_ra_sv(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, None)

# Compile one AIR-L function to x86-64 IR using the default x86-64 RA target descriptor and caller-chosen check flags.
def xa_be_x64_compile_fn_opts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p):
    return xa_be_x64_compile_fn_with_tgt(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_x64())

# Compile one AIR-L function to x86-64 IR with post-RA and post-emission checks enabled.
def xa_be_x64_compile_fn(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p):
    return xa_be_x64_compile_fn_opts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, True)

# Build a lookup map from AIR module `(data name kind payload)` entries for constant lowering.
def xa_be_x64_build_data_map_loop(entries, dm):
    if (entries is None):
        return dm
    else:
        d = head(entries)
        return xa_be_x64_build_data_map_loop(tail(entries), map_put(dm, str(nth(0, d)), [str(nth(1, d)), nth(2, d)]))

# `(qid . cm)` for the quote of data label `lbl`: one shared quote per `vec` or finite `f64` label so out-of-line
# and every inlined `h.const` load the same `eq`-identical object; `pair`/`map` data get one per reference.
def xa_be_x64_data_quote(kind, lbl, payload, cm):
    if (al_equal(kind, "vec") or
        (al_equal(kind, "f64") and
            f64p(payload) and
            (xa_be_x64_float_special_bits(f64_to_str(payload)) is None))):
        hit = xa_cmod_quote_lbl_get(lbl, payload, cm)
        if (hit is None):
            return xa_cmod_add_quote_lbl(lbl, payload, xa_be_x64_norm_qval(payload), cm)
        else:
            return cons(hit, cm)
    else:
        return xa_cmod_add_quote(xa_be_x64_norm_qval(payload), cm)

# Compile each function with the same module facts, while threading updated intern tables and, for raw-ABI leaves,
# the interprocedural clobber facts (`ipra`, see xa-be-x64-ipra-init) that later call sites in the module reuse. The
# caller peepholes the returned IR, so checked builds also check that peepholed form (xa-be-x64-final-ir-err).
# local
def xa_be_x64_compile_mod_loop_facts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, nogc_fns, nhr_ctx, ipra, acc):
    if (funcs is None):
        return xa_air_ok([reverse(acc), cmod])
    else:
        res = xa_be_x64_compile_fn_with_facts_ipra(head(funcs), fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, nogc_fns, nhr_ctx, (None if (ipra is None) else ipra[1]))
        if al_truthy(xa_air_err_p(res)):
            return res
        else:
            payload = tail(res)
            fn_ir = nth(0, payload)
            cmod1 = nth(1, payload)
            e = (
                xa_be_x64_final_ir_err(xa_air_fn_name(head(funcs)), xa_peephole_for_mod(fn_ir, cmod1), nth(2, payload))
                if al_truthy(check_p)
                else None
            )
            if al_truthy(e):
                return xa_air_err(e)
            else:
                return xa_be_x64_compile_mod_loop_facts(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, target, sv_m, nogc_fns, nhr_ctx, xa_be_x64_ipra_record(ipra, head(funcs), fn_ir), cons(xa_be_x64_ipra_align(ipra, head(funcs), fn_ir), acc))

# Starts each raw module leaf that other module functions call on a 32-byte boundary (`align32`, op 191): small hot
# leaves at a 48 mod 64 start measurably starve the front end; entry points called only from outside stay packed.
def xa_be_x64_ipra_align(ipra, fn, ir):
    if ((ipra is None) or (not (xa_air_fn_name(fn) in ipra[3]))):
        return ir
    else:
        return cons([191], ir)

# Compute the GC and no-heap-regs facts once for all functions supplied to the module backend.
def xa_be_x64_compile_mod_loop_tgt_sv(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, acc):
    nhr_ctx = xa_be_x64_mk_nhr_ctx(funcs, target)
    return xa_be_x64_compile_mod_loop_facts(funcs, xa_be_x64_fpx_label_map(fn_lbl_map), data_map, cmod, fast_ra_p, check_p, target, sv_m, xa_be_x64_compute_nogc_fns(funcs), nhr_ctx, (None if al_truthy(fast_ra_p) else xa_be_x64_ipra_init(funcs, nhr_ctx)), acc)

# Compile every function in an AIR-L module sequentially using a hoisted target descriptor.
def xa_be_x64_compile_mod_loop_tgt(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, acc):
    return xa_be_x64_compile_mod_loop_tgt_sv(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, None, acc)

# Compile every function in an AIR-L module sequentially while threading updated cmod intern tables.
def xa_be_x64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, acc):
    return xa_be_x64_compile_mod_loop_tgt_sv(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_x64(), xa_be_x64_compute_sv_lbls(funcs, fn_lbl_map), acc)

# Compile a module's function list with post-RA and post-emission checks enabled.
def xa_be_x64_compile_mod_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, acc):
    return xa_be_x64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, True, acc)

# Verify and compile an entire AIR-L module to x86-64 IR lists with explicit privilege and check flags.
def xa_be_x64_compile_mod_full_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, verify_p, check_p):
    vres = (xa_air_verify_mod_opts(air_l_mod, allow_priv_p) if al_truthy(verify_p) else [True, None])
    if (nth(0, vres) is None):
        return xa_air_err(("AIR module verification failed: " + xa_be_x64_join_errs(nth(1, vres))))
    else:
        dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(air_l_mod), {})
        return xa_be_x64_compile_mod_loop_opts(xa_air_mod_funcs(air_l_mod), fn_lbl_map, dm, cmod, fast_ra_p, check_p, None)

# Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
def xa_be_x64_compile_mod_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p):
    return xa_be_x64_compile_mod_full_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, True, True)

# Public entry point to verify and compile a standard (non-privileged) AIR-L module to x86-64 IR.
def xa_be_x64_compile_mod(air_l_mod, fn_lbl_map, cmod, fast_ra_p):
    return xa_be_x64_compile_mod_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, None)

# Emit a verified AIR-L fixture as ELF64 so tests can inspect the module
# backend (exercising module-wide nogc propagation).
# !caps: (!io !fs-rw)
def xa_be_x64_nogc_fixture_cli():
    args = xa_obj_cli_after_dd(sys_argv())
    parsed = xa_air_parse_str(read_file(head(args)))
    md = (raise_err(tail(parsed)) if al_truthy(xa_air_err_p(parsed)) else tail(parsed))
    cm = xa_cmod_new()
    r = xa_be_x64_compile_mod_opts(md, {}, cm, None, True)
    irs = (raise_err(tail(r)) if al_truthy(xa_air_err_p(r)) else head(tail(r)))
    code = xa_norm_insts(xa_obj_flatten_irs_rev(irs, None))
    defs = xa_obj_x64_collect_defs(code, {})
    exts = xa_obj_x64_collect_exts(code, defs, {}, None)
    obj = xa_emit_x64_obj_bundle(code, None, 0, None, exts, None)
    xa_obj_write_file(head(tail(args)), xa_obj_elf_emit(obj))
    return 0

# Compile an AIR-L module form + raw x86-64 driver + data forms into a standalone Linux x86-64 ELF64 binary.
def xa_be_x64_emit_air_raw_elf(forms):
    pr = xa_air_parse_mod(head(forms))
    unit = (
        xa_air_rt_link_fixture(tail(pr))
        if (al_truthy(head(pr)) and al_truthy(nth(3, forms)))
        else cons(tail(pr), {})
    )
    cr = (
        xa_be_x64_compile_mod_opts(head(unit), tail(unit), xa_cmod_new(), None, True)
        if al_truthy(head(pr))
        else xa_air_err(("parse: " + str(tail(pr))))
    )
    if al_truthy(xa_air_err_p(cr)):
        raise RuntimeError(("xa-be-x64-emit-air-raw-elf: " + str(tail(cr))))
    else:
        drv = xa_norm_insts(head(tail(forms)))
        dat = xa_append_fast(
            xa_norm_insts(nth(2, forms)),
            xa_norm_insts(reverse(xa_cmod_xcmdata(nth(1, tail(cr)))))
        )
        code = xa_append_fast(drv, xa_norm_insts(xa_obj_flatten_irs_rev(nth(0, tail(cr)), None)))
        return xa_emit_elf_packed(code, dat, 0)

# Build the external-symbol map (host runtime name -> absolute address) from the `rt_jit_symtab` alist.
def xa_be_x64_jit_ext_tbl(symalist, tbl):
    if (symalist is None):
        return tbl
    else:
        ent = head(symalist)
        return xa_be_x64_jit_ext_tbl(tail(symalist), map_put(tbl, head(ent), tail(ent)))

# Seed the assembler's global label table with host symbols not shadowed by a unit-local label, so a forward
# reference to a local definition can never be pre-bound to a same-named runtime address.
def xa_be_x64_jit_seed_tbl(symalist, local_lbls, tbl):
    if (symalist is None):
        return tbl
    else:
        ent = head(symalist)
        return xa_be_x64_jit_seed_tbl(tail(symalist), local_lbls, (tbl if (head(ent) in local_lbls) else xa_lbl_put(head(ent), tail(ent), tbl)))

# Look up an external host symbol address, failing closed on names missing from `rt_jit_symtab`.
def xa_be_x64_jit_lookup_ext(sym_2, ext_tbl):
    hit = ext_tbl.get(sym_2)
    if (hit is None):
        raise RuntimeError(("Unknown x86-64 JIT symbol: " + str(sym_2)))
    else:
        return hit

# True iff a rel32/RIP-relative reference from anywhere inside the 32 MiB (+64 KiB) JIT buffer at `jitvbase`
# reaches `addr` without signed 32-bit displacement overflow.
def xa_be_x64_jit_rel32_safe_p(addr, jitvbase):
    return (
        al_bool(((addr - (jitvbase + 33619968)) >= -2147483648)) and
        al_bool(((addr - jitvbase) <= 2147483647))
    )

# Record every string label defined in a normalized IR/data list (numeric labels stay function-local).
def xa_be_x64_jit_collect_lbls(insts, tbl):
    if (insts is None):
        return tbl
    else:
        ins = head(insts)
        if (pairp(ins) and al_num_eq(head(ins), 0) and stringp(nth(1, ins))):
            return xa_be_x64_jit_collect_lbls(tail(insts), map_put(tbl, nth(1, ins), True))
        else:
            return xa_be_x64_jit_collect_lbls(tail(insts), tbl)

# Record the string labels of every normalized function IR in `irs`.
def xa_be_x64_jit_collect_irs_lbls(irs, tbl):
    if (irs is None):
        return tbl
    else:
        return xa_be_x64_jit_collect_irs_lbls(tail(irs), xa_be_x64_jit_collect_lbls(head(irs), tbl))

# Add to `need` every string label that a label-referencing opcode in the normalized list `insts` names and the unit
# does not define: `jmp`/`jmps`/`call`/`mov-ripr`/`quad-label` keep it in slot 1, `jcc`/`jccs`/`lea-rip`/`mov-rrip`
# in slot 2 (exactly the forms `xa-be-x64-jit-rw-ins` and `xa-be-x64-jit-rewrite-data` resolve against the host).
def xa_be_x64_jit_need_lbls(insts, local_lbls, need):
    if (insts is None):
        return need
    else:
        ins = head(insts)
        lbl = (lambda __xar_k: (nth(1, ins) if al_equal(__xar_k, 7) or al_equal(__xar_k, 8) or al_equal(__xar_k, 9) or al_equal(__xar_k, 17) or al_equal(__xar_k, 47) else (nth(2, ins) if al_equal(__xar_k, 5) or al_equal(__xar_k, 6) or al_equal(__xar_k, 15) or al_equal(__xar_k, 16) or al_equal(__xar_k, 180) else None)))(head(ins))
        return xa_be_x64_jit_need_lbls(tail(insts), local_lbls, (
            map_put(need, lbl, True)
            if (stringp(lbl) and (not (lbl in local_lbls)) and (not (lbl in need)))
            else need
        ))

# Collect the external labels referenced by every normalized function IR in `irs`.
def xa_be_x64_jit_need_irs(irs, local_lbls, need):
    if (irs is None):
        return need
    else:
        return xa_be_x64_jit_need_irs(tail(irs), local_lbls, xa_be_x64_jit_need_lbls(head(irs), local_lbls, need))

# Bind the host symbols a unit references to their `rt_jit_symtab` addresses in one pass over the alist. Only names in
# `need` are inserted (a later duplicate wins, as in a full-table build), so a unit pays one hash probe per host
# symbol instead of two full 1,100+ entry map builds; the result is both the external table and the assembler seed.
def xa_be_x64_jit_ext_need(symalist, need, tbl):
    if (symalist is None):
        return tbl
    else:
        ent = head(symalist)
        return xa_be_x64_jit_ext_need(tail(symalist), need, (map_put(tbl, head(ent), tail(ent)) if (head(ent) in need) else tbl))

# Normalize every function IR in `irs` to numeric opcodes, preserving order.
def xa_be_x64_jit_norm_irs(irs, acc):
    if (irs is None):
        return reverse(acc)
    else:
        return xa_be_x64_jit_norm_irs(tail(irs), cons(xa_norm_insts(head(irs)), acc))

# External target of a label operand: a string label not defined by the unit itself, else nil.
def xa_be_x64_jit_ext_target(lbl, local_lbls):
    if (stringp(lbl) and (not (lbl in local_lbls))):
        return lbl
    else:
        return None

# Clear the hot and cold code accumulators of an xa-cmod. Plain functions stand in for `xa-cmod-upd` here: that
# macro is defined in a later module, which the single-pass Stage-0 VM cannot expand inside this file.
def xa_be_x64_cmod_reset_code(mod):
    return cons(None, cons(None, tail(tail(mod))))

# Clear only the hot code accumulator of an xa-cmod, keeping its cold code, id counter, and metadata.
def xa_be_x64_cmod_reset_hot(mod):
    return cons(None, tail(mod))

# Set the pure flag (metadata slot 20) and `xcmo2` (slot 21) of an xa-cmod, as for sandboxed JIT modules.
def xa_be_x64_cmod_set_pure_o2(mod, o2val):
    return xa_cmod_with_v(mod, map_put(map_put(tail(tail(tail(mod))), 20, True), 21, o2val))

# First veneer id at or after `id` whose `.Ljit_ven_<id>` label collides with no unit-local or external label.
def xa_be_x64_jit_free_ven_id(id, local_lbls, ext_tbl):
    vlbl = (".Ljit_ven_" + str(id))
    if ((vlbl in local_lbls) or (vlbl in ext_tbl)):
        return xa_be_x64_jit_free_ven_id(al_wrap((id + 1)), local_lbls, ext_tbl)
    else:
        return id

# Return (label next-id ven-map ven-rev) for the deduplicated register-free far veneer
# `jmp qword ptr [rip + 2]; ud2; .quad addr` (`FF 25 02 00 00 00 0F 0B` = 796855659068007935 LE + 8-byte addr).
# Preserves every GPR (including r11 live into rt_tail_guard / rt_tail_guard_chk), flags, and stack.
def xa_be_x64_jit_add_veneer(sym_2, jc, next_id, ven_map, ven_rev):
    hit = ven_map.get(sym_2)
    if (not (hit is None)):
        return [hit, next_id, ven_map, ven_rev]
    else:
        addr = xa_be_x64_jit_lookup_ext(sym_2, nth(1, jc))
        vid = xa_be_x64_jit_free_ven_id(next_id, nth(0, jc), nth(1, jc))
        vlbl = (".Ljit_ven_" + str(vid))
        ven_rev2 = cons([46, addr], cons([46, 796855659068007935], cons([0, vlbl], ven_rev)))
        return [vlbl, al_wrap((vid + 1)), map_put(ven_map, sym_2, vlbl), ven_rev2]

# Rewrite one branch (`op`/`cc` prefix + external `ext`) as a rel32 form when near, else through a far veneer;
# short rel8 forms are widened since external targets are never within rel8 range.
def xa_be_x64_jit_rw_branch(wop, cc, ext, jc, next_id, ven_map, ven_rev, acc):
    addr = xa_be_x64_jit_lookup_ext(ext, nth(1, jc))
    if al_truthy(xa_be_x64_jit_rel32_safe_p(addr, nth(2, jc))):
        return [cons(([wop, ext] if (cc is None) else [wop, cc, ext]), acc), next_id, ven_map, ven_rev]
    else:
        vr = xa_be_x64_jit_add_veneer(ext, jc, next_id, ven_map, ven_rev)
        vlbl = nth(0, vr)
        return [cons(([wop, vlbl] if (cc is None) else [wop, cc, vlbl]), acc), nth(1, vr), nth(2, vr), nth(3, vr)]

# Rewrite one normalized instruction against the JIT link context `jc` = (local-lbls ext-tbl jitvbase), returning
# (acc next-id ven-map ven-rev): far `lea-rip`/`mov-rrip` become `movabs` (+ load), far `mov-ripr` stores go
# through r11, and external `quad-label` words become absolute quads.
def xa_be_x64_jit_rw_ins(ins, jc, next_id, ven_map, ven_rev, acc):
    op = head(ins)
    local_lbls = nth(0, jc)
    ext_tbl = nth(1, jc)
    jitvbase = nth(2, jc)
    if (al_num_eq(op, 7) or al_num_eq(op, 8) or al_num_eq(op, 9)):
        ext = xa_be_x64_jit_ext_target(nth(1, ins), local_lbls)
        if (ext is None):
            return [cons(ins, acc), next_id, ven_map, ven_rev]
        else:
            return xa_be_x64_jit_rw_branch((9 if al_num_eq(op, 9) else 7), None, ext, jc, next_id, ven_map, ven_rev, acc)
    elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
        ext = xa_be_x64_jit_ext_target(nth(2, ins), local_lbls)
        if (ext is None):
            return [cons(ins, acc), next_id, ven_map, ven_rev]
        else:
            return xa_be_x64_jit_rw_branch(5, nth(1, ins), ext, jc, next_id, ven_map, ven_rev, acc)
    elif (al_num_eq(op, 15) or al_num_eq(op, 16)):
        ext = xa_be_x64_jit_ext_target(nth(2, ins), local_lbls)
        if (ext is None):
            return [cons(ins, acc), next_id, ven_map, ven_rev]
        else:
            addr = xa_be_x64_jit_lookup_ext(ext, ext_tbl)
            reg = nth(1, ins)
            if al_truthy(xa_be_x64_jit_rel32_safe_p(addr, jitvbase)):
                return [cons(ins, acc), next_id, ven_map, ven_rev]
            elif al_num_eq(op, 15):
                return [cons([4, reg, addr], acc), next_id, ven_map, ven_rev]
            else:
                return [cons([2, reg, reg, 0], cons([4, reg, addr], acc)), next_id, ven_map, ven_rev]
    elif al_num_eq(op, 17):
        ext = xa_be_x64_jit_ext_target(nth(1, ins), local_lbls)
        if (ext is None):
            return [cons(ins, acc), next_id, ven_map, ven_rev]
        else:
            addr = xa_be_x64_jit_lookup_ext(ext, ext_tbl)
            reg = nth(2, ins)
            if al_truthy(xa_be_x64_jit_rel32_safe_p(addr, jitvbase)):
                return [cons(ins, acc), next_id, ven_map, ven_rev]
            elif al_num_eq(reg, 11):
                raise RuntimeError("x86-64 JIT far mov-ripr from r11 unsupported")
            else:
                return [cons([3, 11, 0, reg], cons([4, 11, addr], acc)), next_id, ven_map, ven_rev]
    elif al_num_eq(op, 180):
        ext = xa_be_x64_jit_ext_target(nth(2, ins), local_lbls)
        if (ext is None):
            return [cons(ins, acc), next_id, ven_map, ven_rev]
        else:
            addr = xa_be_x64_jit_lookup_ext(ext, ext_tbl)
            reg = nth(1, ins)
            if al_truthy(xa_be_x64_jit_rel32_safe_p(addr, jitvbase)):
                return [cons(ins, acc), next_id, ven_map, ven_rev]
            else:
                return [cons([81, reg, 11, 0], cons([4, 11, addr], acc)), next_id, ven_map, ven_rev]
    elif al_num_eq(op, 47):
        ext = xa_be_x64_jit_ext_target(nth(1, ins), local_lbls)
        if (ext is None):
            return [cons(ins, acc), next_id, ven_map, ven_rev]
        else:
            return [cons([46, xa_be_x64_jit_lookup_ext(ext, ext_tbl)], acc), next_id, ven_map, ven_rev]
    else:
        return [cons(ins, acc), next_id, ven_map, ven_rev]

# Rewrite normalized function IR, threading veneer state only for opcodes with possible external references.
def xa_be_x64_jit_rw_loop(insts, jc, next_id, ven_map, ven_rev, acc):
    if (insts is None):
        return [reverse(acc), next_id, ven_map, ven_rev]
    else:
        ins = head(insts)
        __xar_case_k = head(ins)
        if al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 47) or al_equal(__xar_case_k, 180):
            r = xa_be_x64_jit_rw_ins(ins, jc, next_id, ven_map, ven_rev, acc)
            return xa_be_x64_jit_rw_loop(tail(insts), jc, nth(1, r), nth(2, r), nth(3, r), nth(0, r))
        else:
            return xa_be_x64_jit_rw_loop(tail(insts), jc, next_id, ven_map, ven_rev, cons(ins, acc))

# Resolve external `quad-label` words in JIT data to absolute host addresses (all data references are absolute).
def xa_be_x64_jit_rewrite_data(dforms, local_lbls, ext_tbl, acc):
    if (dforms is None):
        return reverse(acc)
    else:
        ins = head(dforms)
        ext = (xa_be_x64_jit_ext_target(nth(1, ins), local_lbls) if al_num_eq(head(ins), 47) else None)
        return xa_be_x64_jit_rewrite_data(tail(dforms), local_lbls, ext_tbl, cons((ins if (ext is None) else [46, xa_be_x64_jit_lookup_ext(ext, ext_tbl)]), acc))

# Rewrite and stream each function IR into `sst` (per-function numeric label scopes), threading veneer state;
# returns (sst next-id ven-map ven-rev).
def xa_be_x64_jit_stream_irs(irs, jc, next_id, ven_map, ven_rev, sst):
    if (irs is None):
        return [sst, next_id, ven_map, ven_rev]
    else:
        rw = xa_be_x64_jit_rw_loop(head(irs), jc, next_id, ven_map, ven_rev, None)
        return xa_be_x64_jit_stream_irs(tail(irs), jc, nth(1, rw), nth(2, rw), nth(3, rw), xa_stream_add_fn_ir(nth(0, rw), nth(2, jc), sst))

# Link user, init, and top-level IR plus data into a W^X JIT package at `jitvbase`: user functions precede
# `xa_init_program` (the backtrace symbolization bound), top-level code and far veneers follow it. The host-symbol
# table holds only the externals the unit references (per call, so nothing is shared or stale across threads or
# units); it doubles as the assembler seed since no referenced external is a unit-local label.
def xa_be_x64_emit_jit(u_irs, init_ir, top_irs, udata, symalist, jitvbase):
    u_n = xa_be_x64_jit_norm_irs(u_irs, None)
    init_n = xa_norm_insts(init_ir)
    top_n = xa_be_x64_jit_norm_irs(top_irs, None)
    udata_n = xa_norm_insts(udata)
    local_lbls = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_be_x64_jit_collect_lbls(udata_n, __th_4)
                            )(xa_be_x64_jit_collect_irs_lbls(top_n, __th_3))
                    )(xa_be_x64_jit_collect_lbls(init_n, __th_2))
            )(xa_be_x64_jit_collect_irs_lbls(u_n, __th_1))
    )({})
    need = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_be_x64_jit_need_lbls(udata_n, local_lbls, __th_4)
                            )(xa_be_x64_jit_need_irs(top_n, local_lbls, __th_3))
                    )(xa_be_x64_jit_need_lbls(init_n, local_lbls, __th_2))
            )(xa_be_x64_jit_need_irs(u_n, local_lbls, __th_1))
    )({})
    ext_tbl = ({} if al_num_eq(al_len(need), 0) else xa_be_x64_jit_ext_need(symalist, need, {}))
    jc = [local_lbls, ext_tbl, jitvbase]
    sst0 = xa_stream_new(0, ext_tbl)
    r1 = xa_be_x64_jit_stream_irs(u_n, jc, 0, {}, None, sst0)
    r2 = xa_be_x64_jit_stream_irs([init_n], jc, nth(1, r1), nth(2, r1), nth(3, r1), nth(0, r1))
    r3 = xa_be_x64_jit_stream_irs(top_n, jc, nth(1, r2), nth(2, r2), nth(3, r2), nth(0, r2))
    ven_rev = nth(3, r3)
    sst4 = (nth(0, r3) if (ven_rev is None) else xa_stream_add_ir(reverse(ven_rev), jitvbase, nth(0, r3)))
    return xa_stream_finish_jit(sst4, xa_be_x64_jit_rewrite_data(udata_n, local_lbls, ext_tbl, None), jitvbase)

# Synthesize the JIT unit's `xa_init_program`: frame-sized gs:[504] stack check, sandbox fuel tick, counted frame,
# symbol/bigint/quote init, the rt_w2s_jit_init_freeze hook (non-sandbox units: a multicore CLI unit's constants go
# to the perm heap before any top-level form runs), then a call to the post-init top-level function (no standalone
# const freeze or sandbox-worker skip: those belong to the host binary); returns (cmod . peepholed-ir).
def xa_be_x64_jit_init_program_ir(cmod, top_fn, fn_lbl_map):
    initregs = [3, 14, 15]
    ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None)
    qmod0 = xa_be_x64_cmod_reset_code(cmod)
    rq = xa_init_quotes_loop(reverse(xa_cmod_xcmquos(qmod0)), ctx0, qmod0)
    qmod1 = tail(rq)
    quocode = reverse(xa_cmod_xcmcode(qmod1))
    smod2 = xa_be_x64_cmod_reset_hot(qmod1)
    objpfx = xa_cmod_xcmobjpfx(smod2)
    nslots0 = al_wrap((3 + xa_fnctx_xfcmaxslot(head(rq))))
    nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
    sb_p = xa_cmod_sandbox_p(smod2)
    _sb_fchk = (
        raise_err("Sandbox frame size limit exceeded")
        if (al_truthy(sb_p) and (nslots > 4096))
        else True
    )
    sg_st = xa_be_x64_emit_stack_guard(
        al_wrap((8 * al_wrap((nslots + 4)))),
        [[[0, "xa_init_program"]], None, smod2]
    )
    b0 = nth(0, sg_st)
    smod3 = nth(2, sg_st)
    b1 = (
        xa_asm(b0, mov_rgs(11, 328), sub_ri(11, 1), mov_gsr(328, 11), jcc("l", "rt_sandbox_fuel_err"))
        if al_truthy(sb_p)
        else b0
    )
    b2 = xa_rt_pro_with(nslots, 0, b1)
    b3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod3)), objpfx, b2)
    b4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod3)), objpfx, b3)
    b5 = xa_rev_prepend(quocode, b4)
    b5f = (b5 if al_truthy(sb_p) else xa_asm(b5, call("rt_w2s_jit_init_freeze")))
    b6 = (
        b5f
        if (xa_cmod_xcmtops(smod3) is None)
        else xa_asm(b5f, call(xa_be_x64_fn_lbl(top_fn, fn_lbl_map)))
    )
    b7 = xa_rt_epi_onto(b6)
    return cons(smod3, xa_peephole_for_mod(reverse(b7), smod3))

# Compile AIR-L functions to peepholed x86-64 IR lists one after another (`o2-peep-p`: the AOT O2 peephole used for
# non-sandbox user code, else the module peephole), threading cmod intern tables; returns (irs . cmod).
def xa_be_x64_jit_compile_irs_seq(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, o2_peep_p, target, nogc_fns, nhr_ctx, acc):
    if (funcs is None):
        return cons(reverse(acc), cmod)
    else:
        res = xa_be_x64_compile_fn_with_facts_nhr(head(funcs), fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, None, nogc_fns, nhr_ctx)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            cmod1 = xa_be_x64_cmod_reset_hot(nth(1, payload))
            ir = nth(0, payload)
            opt = (xa_peephole_o2(ir) if al_truthy(o2_peep_p) else xa_peephole_for_mod(ir, cmod1))
            return xa_be_x64_jit_compile_irs_seq(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, o2_peep_p, target, nogc_fns, nhr_ctx, cons(opt, acc))

# Label-id span reserved for each parallel JIT codegen chunk (chunk k counts up from `id0 + (k+1) * span`), so worker
# labels never collide; a chunk that would outgrow it fails closed in `xa-be-x64-jit-par-merge`.
def xa_be_x64_jit_par_span():
    return 10000000

# Worker cmod for one chunk: the fork-time module (its intern maps resolve what earlier code interned) with empty code,
# cold code, intern order lists, quotes and data, and the chunk's private label-id base.
def xa_be_x64_jit_par_cmod(mod, base_id):
    v = tail(tail(tail(mod)))
    return cons(
        None,
        cons(
            None,
            cons(
                base_id,
                map_put(map_put(map_put(map_put(map_put(v, 7, None), 9, None), 11, None), 12, None), 13, None)
            )
        )
    )

# `pmap-vec` worker: compile one contiguous chunk of functions in order, exactly as the sequential loop would from the
# fork-time module; returns #(irs symord strord bigord quos data cold base-id final-id), the lists holding only
# what the chunk added (newest first).
def xa_be_x64_jit_par_chunk(task):
    r = xa_be_x64_jit_compile_irs_seq(al_at(task, 1), al_at(task, 3), al_at(task, 4), al_at(task, 2), al_at(task, 5), al_at(task, 6), al_at(task, 7), xa_air_ra_target_x64(), al_at(task, 8), al_at(task, 9), None)
    cm = tail(r)
    return [
        head(r),
        xa_cmod_xcmsymord(cm),
        xa_cmod_xcmstrord(cm),
        xa_cmod_xcmbigord(cm),
        xa_cmod_xcmquos(cm),
        xa_cmod_xcmdata(cm),
        xa_cmod_xcmcold(cm),
        al_at(task, 0),
        xa_cmod_xcmid(cm)
    ]

# Build the contiguous, order-preserving chunk tasks from the chunk lists of `xa-be-x64-jit-par-split`.
def xa_be_x64_jit_par_tasks(chunks, k, id0, cmod, fn_lbl_map, data_map, fast_ra_p, check_p, o2_peep_p, nogc_fns, nhr_ctx, acc):
    if (chunks is None):
        return xa_air_list_to_vec(reverse(acc))
    else:
        base = al_wrap((id0 + al_wrap((al_wrap((k + 1)) * xa_be_x64_jit_par_span()))))
        return xa_be_x64_jit_par_tasks(tail(chunks), al_wrap((k + 1)), id0, cmod, fn_lbl_map, data_map, fast_ra_p, check_p, o2_peep_p, nogc_fns, nhr_ctx, cons(
            [
                base,
                head(chunks),
                xa_be_x64_jit_par_cmod(cmod, base),
                fn_lbl_map,
                data_map,
                fast_ra_p,
                check_p,
                o2_peep_p,
                nogc_fns,
                nhr_ctx
            ],
            acc
        ))

# Codegen cost proxy of one AIR-L function: its instruction count plus one per block.
def xa_be_x64_jit_fn_weight_loop(blks, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_be_x64_jit_fn_weight_loop(blks, al_wrap((i + 1)), n, al_wrap((acc + al_wrap((1 + xa_air_v_ninsts(xa_air_blk_insts(xa_air_v_blk_at(blks, i))))))))

# Weights of `funcs` in order.
def xa_be_x64_jit_fn_weights(funcs, acc):
    if (funcs is None):
        return reverse(acc)
    else:
        blks = xa_air_fn_blocks(head(funcs))
        return xa_be_x64_jit_fn_weights(tail(funcs), cons(xa_be_x64_jit_fn_weight_loop(blks, 0, xa_air_v_nblks(blks), 0), acc))

# Index of the first chunk boundary `j*wt/k` (j <= k) that cumulative weight `c` has not reached.
def xa_be_x64_jit_par_next_j(c, k, wt, j):
    if ((j < k) and (al_wrap((c * k)) >= al_wrap((j * wt)))):
        return xa_be_x64_jit_par_next_j(c, k, wt, al_wrap((j + 1)))
    else:
        return j

# Cut `funcs` (weights `ws`, total `wt`) into at most `k` contiguous non-empty chunks of about `wt/k` weight each,
# closing a chunk once the running weight `c` passes the next boundary; deterministic in the input alone.
def xa_be_x64_jit_par_split(funcs, ws, k, wt, c, j, cur, acc):
    if (funcs is None):
        return reverse((acc if (cur is None) else cons(reverse(cur), acc)))
    else:
        c1 = al_wrap((c + head(ws)))
        cur1 = cons(head(funcs), cur)
        if ((j < k) and (al_wrap((c1 * k)) >= al_wrap((j * wt)))):
            return xa_be_x64_jit_par_split(tail(funcs), tail(ws), k, wt, c1, xa_be_x64_jit_par_next_j(c1, k, wt, j), None, cons(reverse(cur1), acc))
        else:
            return xa_be_x64_jit_par_split(tail(funcs), tail(ws), k, wt, c1, j, cur1, acc)

# Sum of a weight list.
def xa_be_x64_jit_sum(ws, acc):
    if (ws is None):
        return acc
    else:
        return xa_be_x64_jit_sum(tail(ws), al_wrap((acc + head(ws))))

# Fold one chunk's new intern entries (`fwd`, oldest first) into the module table `tbl` and order list `mord`: a key
# that an earlier chunk already interned keeps the module's id, and the chunk's label (`pfx` + id) for it is mapped to
# the module label in `ren`, exactly the dedup a sequential compile performs; returns (tbl mord ren).
def xa_be_x64_jit_par_merge_ord(fwd, pfx, mod, tbl, mord, ren):
    if (fwd is None):
        return [tbl, mord, ren]
    else:
        it = head(fwd)
        hit = xa_sb_get_val(tail(it), tbl)
        if (hit is None):
            return xa_be_x64_jit_par_merge_ord(tail(fwd), pfx, mod, xa_sb_put(tail(it), head(it), tbl), cons(it, mord), ren)
        else:
            return xa_be_x64_jit_par_merge_ord(tail(fwd), pfx, mod, tbl, mord, map_put(ren, xa_obj_sym(pfx, head(it), mod), xa_obj_sym(pfx, hit, mod)))

# The renamed label operand of one IR instruction (label-bearing opcodes as in `xa-be-x64-jit-need-lbls`, symbolic or
# numeric), or nil when it carries no label from `ren`.
def xa_be_x64_jit_par_ren_lbl(ins, ren):
    op = (head(ins) if numberp(head(ins)) else xa_op_id(head(ins)))
    __xar_case_k = op
    if al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 47):
        return ren.get(nth(1, ins))
    elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16):
        return ren.get(nth(2, ins))
    else:
        return None

# True when some instruction of `insts` references a label renamed in `ren`.
def xa_be_x64_jit_par_ren_hit_p(insts, ren):
    if (insts is None):
        return None
    elif (xa_be_x64_jit_par_ren_lbl(head(insts), ren) is None):
        return xa_be_x64_jit_par_ren_hit_p(tail(insts), ren)
    else:
        return True

# Rewrite the label operands of `insts` through `ren` (renamed instructions come out in numeric-opcode form).
def xa_be_x64_jit_par_ren_insts(insts, ren, acc):
    if (insts is None):
        return reverse(acc)
    else:
        ins = head(insts)
        nl = xa_be_x64_jit_par_ren_lbl(ins, ren)
        op = (head(ins) if numberp(head(ins)) else xa_op_id(head(ins)))
        return xa_be_x64_jit_par_ren_insts(tail(insts), ren, cons(
            (ins if (nl is None) else (cons(op, cons(nl, tail(tail(ins)))) if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, 7) or al_equal(__xar_k, 8) or al_equal(__xar_k, 9) or al_equal(__xar_k, 17) or al_equal(__xar_k, 47) else None))(op)) else cons(op, cons(nth(1, ins), cons(nl, tail(tail(tail(ins)))))))),
            acc
        ))

# Apply `ren` to each function IR of a chunk, copying only the IRs that reference a renamed label.
def xa_be_x64_jit_par_ren_irs(irs, ren, acc):
    if (irs is None):
        return reverse(acc)
    else:
        return xa_be_x64_jit_par_ren_irs(tail(irs), ren, cons(
            (
                xa_be_x64_jit_par_ren_insts(head(irs), ren, None)
                if al_truthy(xa_be_x64_jit_par_ren_hit_p(head(irs), ren))
                else head(irs)
            ),
            acc
        ))

# Merge chunk results in chunk order into the fork-time module `mod`: intern entries are deduplicated and renamed as
# above, quotes, data and cold code are prepended chunk by chunk, so the module and every IR match what the
# sequential loop produces up to label names; returns (irs . cmod) with the id counter past every chunk's span.
def xa_be_x64_jit_par_merge(res_vec, idx, mod, syms, symord, strs, strord, bigs, bigord, quos, data, cold, irs_rev):
    if (idx >= al_len(res_vec)):
        v = tail(tail(tail(mod)))
        return cons(
            reverse(irs_rev),
            cons(
                None,
                cons(
                    cold,
                    cons(
                        al_wrap((xa_cmod_xcmid(mod) + al_wrap((al_wrap((idx + 1)) * xa_be_x64_jit_par_span())))),
                        map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(v, 6, syms), 7, symord), 8, strs), 9, strord), 10, bigs), 11, bigord), 12, quos), 13, data)
                    )
                )
            )
        )
    else:
        res = al_at(res_vec, idx)
        if (al_at(res, 8) >= al_wrap((al_at(res, 7) + xa_be_x64_jit_par_span()))):
            raise RuntimeError("x86-64 JIT parallel codegen: chunk label-id span exhausted")
        else:
            ms = xa_be_x64_jit_par_merge_ord(reverse(al_at(res, 1)), "xsym_", mod, syms, symord, {})
            mt = xa_be_x64_jit_par_merge_ord(reverse(al_at(res, 2)), "xstr_", mod, strs, strord, nth(2, ms))
            mb = xa_be_x64_jit_par_merge_ord(reverse(al_at(res, 3)), "xbig_", mod, bigs, bigord, nth(2, mt))
            ren = nth(2, mb)
            dup_p = al_bool((al_len(ren) > 0))
            cirs = (xa_be_x64_jit_par_ren_irs(al_at(res, 0), ren, None) if al_truthy(dup_p) else al_at(res, 0))
            cdata = (xa_be_x64_jit_par_ren_insts(al_at(res, 5), ren, None) if al_truthy(dup_p) else al_at(res, 5))
            return xa_be_x64_jit_par_merge(res_vec, al_wrap((idx + 1)), mod, nth(0, ms), nth(1, ms), nth(0, mt), nth(1, mt), nth(0, mb), nth(1, mb), xa_append_fast(al_at(res, 4), quos), xa_append_fast(cdata, data), xa_append_fast(al_at(res, 6), cold), xa_rev_prepend(cirs, irs_rev))

# Compile `n` (>= the parallel threshold) non-sandbox functions as up to `k` weight-balanced contiguous chunks over
# `pmap-vec` (the pool claims chunks dynamically; the runtime runs them inline inside an `xa-jit-call`, a sandbox or a
# non-main thread), then merge them deterministically. Quoted data labels are registered on the parent module first,
# so chunks never build a second quote object for a label another chunk also references.
def xa_be_x64_jit_par_compile_irs(funcs, n, fn_lbl_map, data_map, cmod0, fast_ra_p, check_p, o2_peep_p):
    cmod = xa_cmod_prereg_quote_dm(data_map, cmod0)
    ws = xa_be_x64_jit_fn_weights(funcs, None)
    k = xa_be_x64_jit_par_nchunks(n)
    chunks = xa_be_x64_jit_par_split(funcs, ws, k, xa_be_x64_jit_sum(ws, 0), 0, 1, None, None)
    tasks = xa_be_x64_jit_par_tasks(chunks, 0, xa_cmod_xcmid(cmod), cmod, fn_lbl_map, data_map, fast_ra_p, check_p, o2_peep_p, xa_be_x64_compute_nogc_fns(funcs), xa_be_x64_mk_nhr_ctx(funcs, xa_air_ra_target_x64()), None)
    res_vec = pmap_vec(xa_be_x64_jit_par_chunk, tasks)
    return xa_be_x64_jit_par_merge(res_vec, 0, cmod, xa_cmod_xcmsyms(cmod), xa_cmod_xcmsymord(cmod), xa_cmod_xcmstrs(cmod), xa_cmod_xcmstrord(cmod), xa_cmod_xcmbigs(cmod), xa_cmod_xcmbigord(cmod), xa_cmod_xcmquos(cmod), xa_cmod_xcmdata(cmod), xa_cmod_xcmcold(cmod), None)

# Chunk count for `n` functions: about three functions per chunk, between 8 and 24, so the 8-thread pool can balance.
def xa_be_x64_jit_par_nchunks(n):
    k = al_wrap((n // 3))
    if (k < 8):
        return 8
    elif (k > 24):
        return 24
    else:
        return k

# Compile AIR-L functions to peepholed x86-64 IR lists, returning (irs . cmod). From 24 functions, non-sandbox units
# fan out over parallel chunk workers whose deterministic merge yields the sequential loop's IRs and module tables up
# to label names (so the linked package bytes are identical); sandbox units and smaller lists stay sequential.
def xa_be_x64_jit_compile_irs(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, o2_peep_p, target, acc):
    n = (xa_list_len(funcs) if ((acc is None) and (xa_cmod_sandbox_p(cmod) is None)) else 0)
    if (n >= 24):
        return xa_be_x64_jit_par_compile_irs(funcs, n, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, o2_peep_p)
    else:
        return xa_be_x64_jit_compile_irs_seq(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, o2_peep_p, target, xa_be_x64_compute_nogc_fns(funcs), xa_be_x64_mk_nhr_ctx(funcs, target), acc)

# Lower a prepared cmod through AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for
# sandboxes) to x86-64 and link a W^X JIT package; the top-level function and its lifted lambdas are split past
# `xa_init_program` exactly like the AOT layout so top-level quotes and backtraces behave identically.
def xa_be_x64_compile_jit_from_cmod(cmod0, symalist, jitvbase):
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["jit", True, None])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    data_map = xa_air_build_data_map_loop(xa_air_mod_data(hmod), {})
    sb = al_bool((not (xa_cmod_sandbox_p(cmod0) is None)))
    lmod = (xa_air_opt_verify_hmod(True, hmod) if al_truthy(sb) else xa_air_opt_compile_hmod(None, hmod))
    lfuncs = xa_air_mod_funcs(lmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0)
    cmod0b = xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0)
    target = xa_air_ra_target_x64()
    f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None)
    upr = xa_be_x64_jit_compile_irs(head(f_sp), fn_lbl_map, data_map, cmod0b, sb, sb, al_bool((not al_truthy(sb))), target, None)
    tpr = xa_be_x64_jit_compile_irs(tail(f_sp), fn_lbl_map, data_map, tail(upr), sb, sb, None, target, None)
    ipr = xa_be_x64_jit_init_program_ir(tail(tpr), top_fn, fn_lbl_map)
    return xa_be_x64_emit_jit(head(upr), tail(ipr), head(tpr), xa_build_user_data(head(ipr)), symalist, jitvbase)

# Run the x86-64 JIT front end over raw Alien forms on the whole program (user macros, std prelude, scan, &rest
# lowering, export uniqueness, function caps, uniqueness, shake, fixparams and type inference), so every checked
# error is raised before any codegen; returns `(cmod . uforms)` with the user-macro-expanded forms.
# !caps: (!jit !io !try)
def xa_be_x64_jit_frontend(forms):
    upm = xa_expand_user_macros_pm(forms, None, None)
    uforms = head(upm)
    mforms = xa_mod_localize_gen_privs(
        xa_prep_forms_with(
            uforms,
            al_or(xa_forms_use_std_p([uforms]), lambda: xa_air_rest_apply_plp_p(uforms))
        ),
        tail(upm)
    )
    no_tc = xa_cli_no_typecheck_p()
    strict_tc = xa_cli_strict_types_p()
    mod0a = xa_cmod_new()
    mod0 = (
        xa_cmod_set_o2(mod0a, [None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
        if (al_truthy(no_tc) or al_truthy(strict_tc))
        else mod0a
    )
    mod1r = xa_scan_top_loop_pre(mforms, mod0)
    _ffi = xa_ffi_validate_mod(mod1r)
    mod1 = xa_rstl_lower_cmod(mod1r)
    mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), None)), None)
    mod1f = xa_infer_fixparams(mod1s)
    mod1ty = xa_infer_types_mod(mod1f)
    return cons(mod1ty, uforms)

# Compile raw Alien forms (user macros, std prelude, scan, shake, fixparam and type inference) into an x86-64
# AIR W^X JIT package linked against the host runtime symbols in `symalist`.
# !caps: (!jit !io !try)
def xa_be_x64_compile_jit(forms, symalist, jitvbase):
    return xa_be_x64_compile_jit_from_cmod(head(xa_be_x64_jit_frontend(forms)), symalist, jitvbase)

# Hardened sandbox front end (AST shape/cost budget, purity, no defmacro, no std redefinition, static caps) that
# compiles untrusted forms into a fuel-ticked x86-64 AIR W^X JIT package. Macros expand once, under the node
# budget, and the scan takes that output as is: a second expansion would rerun trait Pass A over its own
# `__xat_` helpers and reject them. The defmacro expander's scratch unit compiles only the functions its walker and
# user macros reach (`xa-umac-scratch-shake`), and when its helpers shadow builtins its generated code calls them by
# their `__xa_b_` aliases (`xa-umac-shield-forms`).
# !caps: !io
def xa_be_x64_compile_jit_sandbox(forms0, symalist, jitvbase, caps):
    forms = xa_norm_vec_lits(forms0)
    mscratch = xa_macro_scratch_caps_p(caps)
    _dchk = (True if al_truthy(mscratch) else xa_sbx_check_depth(forms))
    _chk = xa_check_no_internal_ops(forms)
    _pchk = xa_check_pure_syntax(forms)
    _sbok = (True if al_truthy(mscratch) else xa_sb_validate_ast(forms))
    _nchk = xa_mod_chk_nested_modimp(forms)
    mforms = (xa_expand_modules(forms) if al_truthy(xa_mod_has_forms_p(forms)) else forms)
    _nomac = (
        raise_err("defmacro is not supported inside xa-jit-sandbox; pre-expand macros first")
        if al_truthy(xa_umac_has_defmacro_p(mforms))
        else True
    )
    expanded = xa_expand_macros_lim(mforms, (0 if al_truthy(mscratch) else 20000))
    _dchk2 = (True if al_truthy(mscratch) else xa_sbx_check_depth(expanded))
    _nstd = xa_sb_check_no_std_redef(expanded)
    snames = xa_prep_shadow_names(expanded, None)
    uforms = (
        xa_umac_shield_forms(expanded, snames)
        if (al_truthy(mscratch) and (not (snames is None)))
        else expanded
    )
    stdforms = xa_prep_std_forms_sn(snames)
    pforms = xa_append_fast(stdforms, uforms)
    cspec = xa_sandbox_caps_spec(caps)
    cf = xa_cflags_with_tc(
        [None, cspec, True],
        xa_cli_no_typecheck_direct_p(),
        xa_cli_strict_types_direct_p()
    )
    mod0a = xa_cmod_new()
    mod0 = xa_be_x64_cmod_set_pure_o2(mod0a, [None, None, None, cf])
    mod1 = xa_rstl_lower_cmod(xa_scan_top_loop_pre(pforms, mod0))
    mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), True))
    mod1s = (
        xa_umac_scratch_shake(mod1u, uforms, stdforms)
        if al_truthy(mscratch)
        else xa_shake_mod(mod1u, None)
    )
    mod1c = xa_check_caps_mod(xa_check_fn_caps_mod(mod1s, True))
    mod1f = xa_infer_fixparams(mod1c)
    mod1ty = xa_infer_types_mod(mod1f)
    return xa_be_x64_compile_jit_from_cmod(mod1ty, symalist, jitvbase)

