# [Alien pure view (python) | 112 fns, 0 structs | 0 effectful]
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
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Mask limit 2^58 (strictly inside 61-bit positive fixnums so all mask ops stay fixnum-exact).
# local
def xa_air_opt_l_dm_lim():
    return 288230376151711744

# Trailing-zero bitmask `(2^k - 1)` for non-negative `i64` constant `c` (`0 < c < 2^58`); 0 for odd, `2^58 - 1` for 0.
# True when `v` is an unboxed Alien fixnum integer (never an f64 or bignum, safe for `fx*` ops).
# local
def xa_air_opt_l_dm_fx_p(v):
    return ((xa_air_l_fixnum_fits(v) if (not f64p(v)) else None) if numberp(v) else None)

# Bitmask of guaranteed trailing zeros of constant `c` within `[0, 2^58)`, or `0` otherwise.
# local
def xa_air_opt_l_dm_tzm(c):
    if (not al_truthy(xa_air_opt_l_dm_fx_p(c))):
        return 0
    elif al_num_eq(c, 0):
        return al_wrap((xa_air_opt_l_dm_lim() - 1))
    elif ((c < 0) or (c >= xa_air_opt_l_dm_lim())):
        return 0
    else:
        return al_wrap(((c & al_wrap((0 - c))) - 1))

# Fill all bits below MSB of positive mask `m < 2^58` -> `(2^(msb(m)+1) - 1)`, or `'all` if outside range.
# local
def xa_air_opt_l_dm_fill_low(m):
    if al_eq(m, sym("all")):
        return sym("all")
    elif al_num_eq(m, 0):
        return 0
    elif ((m < 0) or (m >= xa_air_opt_l_dm_lim())):
        return sym("all")
    else:
        x1 = (m | (m >> 1))
        x2 = (x1 | (x1 >> 2))
        x3 = (x2 | (x2 >> 4))
        x4 = (x3 | (x3 >> 8))
        x5 = (x4 | (x4 >> 16))
        return (x5 | (x5 >> 32))

# Trailing-zero mask of operand `opnd` from `lzm`, or 0.
# local
def xa_air_opt_l_dm_op_lz(opnd, lzm):
    tg = xa_air_v_op_tag(opnd)
    if al_eq(tg, sym("imm-i")):
        return xa_air_opt_l_dm_tzm(xa_air_v_op_arg1(opnd))
    elif al_eq(tg, sym("var")):
        z = lzm.get(xa_air_v_op_arg1(opnd))
        if numberp(z):
            return z
        else:
            return 0
    else:
        return 0

# True when fact list `fl` contains any `(range ...)` fact (so narrow demand must not drop high-bit masks).
# local
def xa_air_opt_l_dm_has_range_p(fl):
    if (fl is None):
        return None
    elif (pairp(head(fl)) and al_equal(head(head(fl)), "range")):
        return True
    else:
        return xa_air_opt_l_dm_has_range_p(tail(fl))

# Forward pass over instructions `i..n-1` recording guaranteed trailing-zero masks in `lzm`.
# local
def xa_air_opt_l_dm_lz_insts(insts, i, n, valtbl, lzm):
    if (i >= n):
        return lzm
    else:
        ins = al_vec_ref(insts, i)
        dsts = xa_air_inst_dsts(ins)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        args = xa_air_inst_args(ins)
        d0 = (head(dsts) if (pairp(dsts) and (tail(dsts) is None)) else None)
        dnm = (None if (d0 is None) else xa_air_v_dst_name(d0))
        dty = ("" if (d0 is None) else str(xa_air_v_dst_type(d0)))
        z = (0 if (dnm is None) else ((xa_air_opt_l_dm_op_lz(head(args), lzm) | 7) if (al_equal(op, "l.fix.word") and al_equal(dty, "val") and pairp(args)) else ((xa_air_opt_l_dm_op_lz(nth(1, args), lzm) & xa_air_opt_l_dm_op_lz(nth(2, args), lzm)) if (al_equal(op, "l.select") and
            (al_equal(dty, "i64") or al_equal(dty, "val")) and
            pairp(args) and
            pairp(tail(args)) and
            pairp(tail(tail(args)))) else (0 if (not al_equal(dty, "i64")) else ((
            lambda z0, fxp:
                ((z0 | 7) if al_truthy(fxp) else z0)
        )(xa_air_opt_l_dm_op_lz(head(args), lzm), xa_air_v_has_fact_p(xa_air_v_val_facts(xa_air_v_op_arg1(head(args)), valtbl), "fix")) if (al_equal(op, "l.val.bits") and pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("var"))) else ((xa_air_opt_l_dm_op_lz(nth(0, args), lzm) & xa_air_opt_l_dm_op_lz(nth(1, args), lzm)) if ((al_equal(op, "l.add") or
                al_equal(op, "l.sub") or
                al_equal(op, "l.or") or
                al_equal(op, "l.xor")) and
            pairp(args) and
            pairp(tail(args))) else ((xa_air_opt_l_dm_op_lz(nth(0, args), lzm) | xa_air_opt_l_dm_op_lz(nth(1, args), lzm)) if (al_equal(op, "l.mul") and pairp(args) and pairp(tail(args))) else ((xa_air_opt_l_dm_op_lz(nth(0, args), lzm) | xa_air_opt_l_dm_op_lz(nth(1, args), lzm)) if (al_equal(op, "l.and") and pairp(args) and pairp(tail(args))) else ((
            lambda k:
                (
                    (
                        lambda lim1:
                            (
                                lambda z0:
                                    (
                                        lambda low:
                                            (lambda hi: (low | hi))(al_wrap(((z0 & (lim1 >> (k & 63))) << (k & 63))))
                                    )(al_wrap((al_wrap((1 << (k & 63))) - 1)))
                            )(xa_air_opt_l_dm_op_lz(nth(0, args), lzm))
                    )(al_wrap((xa_air_opt_l_dm_lim() - 1)))
                    if (al_truthy(xa_air_opt_l_dm_fx_p(k)) and (k >= 0) and (k < 57))
                    else 0
                )
        )(xa_air_v_op_arg1(nth(1, args))) if (al_equal(op, "l.shl") and
            pairp(args) and
            pairp(tail(args)) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))) else 0)))))))))
        return xa_air_opt_l_dm_lz_insts(insts, al_wrap((i + 1)), n, valtbl, (map_put(lzm, dnm, z) if (z > 0) else lzm))

# If block `blk` ends in a fixnum entry-guard (`l.and x 7 == 0` branching to `next` vs `trap`), record `x -> 7` in `lzm`.
# local
def xa_air_opt_l_dm_lz_guard(blk, blocks, blkidx, lzm):
    g = xa_air_opt_l_sl_fix_guard(blk, blocks, blkidx)
    if (g is None):
        return lzm
    else:
        d0 = head(xa_air_inst_dsts(nth(2, g)))
        return map_put(lzm, xa_air_v_dst_name(d0), 7)

# Compute forward trailing-zero map across all blocks `b..nb-1`.
# local
def xa_air_opt_l_dm_lz_blks(blocks, b, nb, blkidx, valtbl, lzm):
    if (b >= nb):
        return lzm
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        __th_1 = lzm
        __th_2 = xa_air_opt_l_dm_lz_insts(insts, 0, al_len(insts), valtbl, __th_1)
        __th_3 = xa_air_opt_l_dm_lz_guard(blk, blocks, blkidx, __th_2)
        return xa_air_opt_l_dm_lz_blks(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, __th_3)

# Merge demand `d` into demand map `dm` for SSA var `nm` (`'all` dominates); returns `(dm . changed)`.
# local
def xa_air_opt_l_dm_add(dm, nm, d, chg):
    cur = dm.get(nm)
    if al_eq(cur, sym("all")):
        return cons(dm, chg)
    elif al_eq(d, sym("all")):
        return cons(map_put(dm, nm, sym("all")), True)
    elif al_num_eq(d, 0):
        return cons(dm, chg)
    elif (cur is None):
        return cons(map_put(dm, nm, d), True)
    else:
        nv = (cur | d)
        if al_num_eq(nv, cur):
            return cons(dm, chg)
        else:
            return cons(map_put(dm, nm, nv), True)

# Merge demand `d` onto a flat list of `'var` operands `vs` (used inside `'blk-ref` args).
# local
def xa_air_opt_l_dm_mark_vars(vs, d, dm, chg):
    if (vs is None):
        return cons(dm, chg)
    else:
        o = head(vs)
        if al_eq(xa_air_v_op_tag(o), sym("var")):
            r = xa_air_opt_l_dm_add(dm, xa_air_v_op_arg1(o), d, chg)
            return xa_air_opt_l_dm_mark_vars(tail(vs), d, head(r), tail(r))
        else:
            return xa_air_opt_l_dm_mark_vars(tail(vs), d, dm, chg)

# Merge demand `d` onto all `'var` operands in `ops`; returns `(dm . changed)`.
# local
def xa_air_opt_l_dm_mark_ops(ops, d, dm, chg):
    if (ops is None):
        return cons(dm, chg)
    else:
        o = head(ops)
        tg = xa_air_v_op_tag(o)
        if al_eq(tg, sym("var")):
            r = xa_air_opt_l_dm_add(dm, xa_air_v_op_arg1(o), d, chg)
            return xa_air_opt_l_dm_mark_ops(tail(ops), d, head(r), tail(r))
        elif al_eq(tg, sym("blk-ref")):
            r = xa_air_opt_l_dm_mark_vars(nth(2, o), d, dm, chg)
            return xa_air_opt_l_dm_mark_ops(tail(ops), d, head(r), tail(r))
        elif (al_eq(tg, sym("sw-arm")) and pairp(nth(2, o)) and al_eq(head(nth(2, o)), sym("blk-ref"))):
            r = xa_air_opt_l_dm_mark_vars(nth(2, nth(2, o)), d, dm, chg)
            return xa_air_opt_l_dm_mark_ops(tail(ops), d, head(r), tail(r))
        else:
            return xa_air_opt_l_dm_mark_ops(tail(ops), d, dm, chg)

# Propagate backward bit demand across one instruction `ins`; returns `(dm . changed)`.
# local
def xa_air_opt_l_dm_back_inst(ins, valtbl, dm, chg):
    dsts = xa_air_inst_dsts(ins)
    op0 = xa_air_inst_op(ins)
    op = (op0 if stringp(op0) else str(op0))
    args = xa_air_inst_args(ins)
    d0 = (head(dsts) if (pairp(dsts) and (tail(dsts) is None)) else None)
    dnm = (None if (d0 is None) else xa_air_v_dst_name(d0))
    dty = ("" if (d0 is None) else str(xa_air_v_dst_type(d0)))
    od0 = (sym("all") if (dnm is None) else (lambda v: (0 if (v is None) else v))(dm.get(dnm)))
    od = (
        sym("all")
        if (stringp(dnm) and al_truthy(xa_air_opt_l_dm_has_range_p(xa_air_v_val_facts(dnm, valtbl))))
        else od0
    )
    if (dnm is None):
        return xa_air_opt_l_dm_mark_ops(args, sym("all"), dm, chg)
    elif (al_equal(op, "l.fix.word") and al_equal(dty, "val") and pairp(args)):
        nd = ((od | 7) if numberp(od) else sym("all"))
        return xa_air_opt_l_dm_mark_ops([nth(0, args)], nd, dm, chg)
    elif (al_equal(op, "l.val.bits") and al_equal(dty, "i64") and pairp(args)):
        return xa_air_opt_l_dm_mark_ops([nth(0, args)], od, dm, chg)
    elif (al_equal(op, "l.select") and
        (al_equal(dty, "i64") or al_equal(dty, "val")) and
        pairp(args) and
        pairp(tail(args)) and
        pairp(tail(tail(args)))):
        r1 = xa_air_opt_l_dm_mark_ops([nth(0, args)], sym("all"), dm, chg)
        return xa_air_opt_l_dm_mark_ops(tail(args), od, head(r1), tail(r1))
    elif (not al_equal(dty, "i64")):
        return xa_air_opt_l_dm_mark_ops(args, sym("all"), dm, chg)
    elif (al_equal(op, "l.and") and
        pairp(args) and
        pairp(tail(args)) and
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))):
        c = xa_air_v_op_arg1(nth(1, args))
        if (al_truthy(xa_air_opt_l_dm_fx_p(c)) and (c >= 0) and (c < xa_air_opt_l_dm_lim())):
            nd = (c if al_eq(od, sym("all")) else (od & c))
            return xa_air_opt_l_dm_mark_ops([nth(0, args)], nd, dm, chg)
        else:
            return xa_air_opt_l_dm_mark_ops(args, sym("all"), dm, chg)
    elif ((al_equal(op, "l.or") or al_equal(op, "l.xor")) and pairp(args) and pairp(tail(args))):
        return xa_air_opt_l_dm_mark_ops(args, od, dm, chg)
    elif ((al_equal(op, "l.add") or
            al_equal(op, "l.sub") or
            al_equal(op, "l.mul") or
            al_equal(op, "l.neg")) and
        pairp(args)):
        return xa_air_opt_l_dm_mark_ops(args, xa_air_opt_l_dm_fill_low(od), dm, chg)
    elif (al_equal(op, "l.shl") and
        pairp(args) and
        pairp(tail(args)) and
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))):
        k = xa_air_v_op_arg1(nth(1, args))
        if (al_truthy(xa_air_opt_l_dm_fx_p(k)) and (k >= 0) and (k < 58) and numberp(od)):
            return xa_air_opt_l_dm_mark_ops([nth(0, args)], (od >> (k & 63)), dm, chg)
        else:
            return xa_air_opt_l_dm_mark_ops(args, sym("all"), dm, chg)
    else:
        return xa_air_opt_l_dm_mark_ops(args, sym("all"), dm, chg)

# Backward pass over instructions `i` down to `0`; returns `(dm . changed)`.
# local
def xa_air_opt_l_dm_back_insts(insts, i, valtbl, dm, chg):
    if (i < 0):
        return cons(dm, chg)
    else:
        r = xa_air_opt_l_dm_back_inst(al_vec_ref(insts, i), valtbl, dm, chg)
        return xa_air_opt_l_dm_back_insts(insts, al_wrap((i - 1)), valtbl, head(r), tail(r))

# Backward pass over blocks `b` down to `0`; returns `(dm . changed)`.
# local
def xa_air_opt_l_dm_back_blks(blocks, b, valtbl, dm, chg):
    if (b < 0):
        return cons(dm, chg)
    else:
        blk = al_vec_ref(blocks, b)
        tm = xa_air_blk_term(blk)
        r1 = (
            cons(dm, chg)
            if (tm is None)
            else xa_air_opt_l_dm_mark_ops(xa_air_term_args(tm), sym("all"), dm, chg)
        )
        insts = xa_air_blk_insts(blk)
        r2 = xa_air_opt_l_dm_back_insts(insts, al_wrap((al_len(insts) - 1)), valtbl, head(r1), tail(r1))
        return xa_air_opt_l_dm_back_blks(blocks, al_wrap((b - 1)), valtbl, head(r2), tail(r2))

# Run backward demand propagation to fixpoint (up to `left` sweeps); returns converged map or nil if unconverged.
# local
def xa_air_opt_l_dm_back_fix(blocks, nb, valtbl, dm, left):
    if (left <= 0):
        return None
    else:
        r = xa_air_opt_l_dm_back_blks(blocks, al_wrap((nb - 1)), valtbl, dm, None)
        if (tail(r) is None):
            return head(r)
        else:
            return xa_air_opt_l_dm_back_fix(blocks, nb, valtbl, head(r), al_wrap((left - 1)))

# Find the FIRST redundant `(= (v i64) (l.and x (i M)))` in `insts[i..n-1]`; returns `(cons vnm x-op)` or nil.
# Committing one mask removal per sweep and recomputing `lzm`/`dm` prevents simultaneous removals from invalidating each other.
# local
def xa_air_opt_l_dm_find_one_insts(insts, i, n, lzm, dm):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(insts, i)
        dsts = xa_air_inst_dsts(ins)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        args = xa_air_inst_args(ins)
        if (al_equal(op, "l.and") and
            pairp(dsts) and
            (tail(dsts) is None) and
            al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") and
            pairp(args) and
            pairp(tail(args)) and
            al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))):
            vnm = xa_air_v_dst_name(head(dsts))
            m = xa_air_v_op_arg1(nth(1, args))
            d = dm.get(vnm)
            if (al_truthy(xa_air_opt_l_dm_fx_p(m)) and
                (m > 0) and
                (m < xa_air_opt_l_dm_lim()) and
                numberp(d) and
                (d > 0) and
                (d < xa_air_opt_l_dm_lim())):
                cleared = al_wrap((d - (d & m)))
                lzx = xa_air_opt_l_dm_op_lz(nth(0, args), lzm)
                if al_num_eq((cleared & lzx), cleared):
                    return cons(vnm, nth(0, args))
                else:
                    return xa_air_opt_l_dm_find_one_insts(insts, al_wrap((i + 1)), n, lzm, dm)
            else:
                return xa_air_opt_l_dm_find_one_insts(insts, al_wrap((i + 1)), n, lzm, dm)
        else:
            return xa_air_opt_l_dm_find_one_insts(insts, al_wrap((i + 1)), n, lzm, dm)

# Find the FIRST redundant mask across blocks `b..nb-1`; returns `(cons vnm x-op)` or nil.
# local
def xa_air_opt_l_dm_find_one_blks(blocks, b, nb, lzm, dm):
    if (b >= nb):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        hit = xa_air_opt_l_dm_find_one_insts(insts, 0, al_len(insts), lzm, dm)
        if (not (hit is None)):
            return hit
        else:
            return xa_air_opt_l_dm_find_one_blks(blocks, al_wrap((b + 1)), nb, lzm, dm)

# Drop the single dead `(= (vnm ...) ...)` definition across blocks `b..nb-1` immediately after substituting `vnm -> x`.
# local
def xa_air_opt_l_dm_drop_def_insts(insts, i, n, vnm, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = al_vec_ref(insts, i)
        dsts = xa_air_inst_dsts(ins)
        match_p = (
            pairp(dsts) and
            (al_bool((tail(dsts) is None)) and al_equal(xa_air_v_dst_name(head(dsts)), vnm))
        )
        return xa_air_opt_l_dm_drop_def_insts(insts, al_wrap((i + 1)), n, vnm, (acc if al_truthy(match_p) else cons(ins, acc)))

# local
def xa_air_opt_l_dm_drop_def_blks(blocks, b, nb, vnm, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        ni = xa_air_opt_l_dm_drop_def_insts(xa_air_blk_insts(blk), 0, al_len(xa_air_blk_insts(blk)), vnm, None)
        return xa_air_opt_l_dm_drop_def_blks(blocks, al_wrap((b + 1)), nb, vnm, cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                ni,
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            ),
            acc
        ))

# Iterate single-mask removals up to `rem` sweeps, recomputing `lzm` and `dm` fresh after every removal.
# local
def xa_air_opt_l_dm_elim_iter(blocks, nb, blkidx, vt, rem, chg):
    if (rem <= 0):
        return cons(blocks, chg)
    else:
        lzm = xa_air_opt_l_dm_lz_blks(blocks, 0, nb, blkidx, vt, {})
        dm1 = xa_air_opt_l_dm_back_fix(blocks, nb, vt, {}, 8)
        hit = (None if (dm1 is None) else xa_air_opt_l_dm_find_one_blks(blocks, 0, nb, lzm, dm1))
        if (hit is None):
            return cons(blocks, chg)
        else:
            rep = map_put({}, head(hit), tail(hit))
            b1 = xa_air_opt_l_sl_apply_sm(blocks, 0, nb, rep, None)
            b2 = xa_air_opt_l_dm_drop_def_blks(b1, 0, nb, head(hit), None)
            return xa_air_opt_l_dm_elim_iter(b2, nb, blkidx, vt, al_wrap((rem - 1)), True)

# Stamp `(attr tag0 t)` onto any `(l.fix.word x)` lacking `tag0` whose input `x` has proven `lz >= 7` in `lzm`.
# local
def xa_air_opt_l_dm_tag0_insts(insts, i, n, lzm, acc, chg):
    if (i >= n):
        return cons((xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts), chg)
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        args = xa_air_inst_args(ins)
        at = xa_air_inst_attrs(ins)
        add_t0 = (
            al_equal(op, "l.fix.word") and
            (
                pairp(args) and
                (
                    al_bool((not al_truthy(xa_air_v_has_attr_p(at, "tag0")))) and
                    al_bool(al_num_eq((xa_air_opt_l_dm_op_lz(head(args), lzm) & 7), 7))
                )
            )
        )
        nins = (
            xa_air_mk_inst(
                xa_air_inst_dsts(ins),
                op0,
                args,
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                cons(["tag0", True], at)
            )
            if al_truthy(add_t0)
            else ins
        )
        return xa_air_opt_l_dm_tag0_insts(insts, al_wrap((i + 1)), n, lzm, cons(nins, acc), (chg if al_truthy(chg) else add_t0))

# Apply `xa-air-opt-l-dm-tag0-insts` across blocks `b..nb-1`; returns `(blocks1 . changed)`.
# local
def xa_air_opt_l_dm_tag0_blks(blocks, b, nb, lzm, acc, chg):
    if (b >= nb):
        return cons((xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else blocks), chg)
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        r = xa_air_opt_l_dm_tag0_insts(insts, 0, al_len(insts), lzm, None, None)
        nblk = (
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                head(r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
            if al_truthy(tail(r))
            else blk
        )
        return xa_air_opt_l_dm_tag0_blks(blocks, al_wrap((b + 1)), nb, lzm, cons(nblk, acc), (chg if al_truthy(chg) else tail(r)))

# Public AIR-L pass: eliminate `i64` `l.and x (i M)` masks one-at-a-time with fresh demand/known-zero recomputation,
# then compute fresh `lzm` on the rewritten IR before re-stamping proven `(attr tag0 t)` on `l.fix.word`.
def xa_air_opt_l_demanded_mask_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    if (nb <= 0):
        return fn
    else:
        vt = xa_air_fn_valtbl(fn)
        bi = xa_air_fn_blkidx(fn)
        er = xa_air_opt_l_dm_elim_iter(blocks, nb, bi, vt, 64, None)
        b1 = head(er)
        lzm_final = xa_air_opt_l_dm_lz_blks(b1, 0, nb, bi, vt, {})
        t0r = xa_air_opt_l_dm_tag0_blks(b1, 0, nb, lzm_final, None, None)
        if ((tail(er) is None) and (tail(t0r) is None)):
            return fn
        else:
            return xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(fn, head(t0r), bi))

# Check if block `blk` is a pure 3-inst fixnum type-guard (`l.val.bits p; l.and 7; l.eq 0; br c next trap`).
# Returns `(list pnm next-id bits-inst m1-nm c2-nm)` or nil.
# local
def xa_air_opt_l_sl_fix_guard(blk, blks, blkidx):
    insts = xa_air_blk_insts(blk)
    tm = xa_air_blk_term(blk)
    if ((not al_num_eq(al_len(insts), 3)) or
        (tm is None) or
        al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler")) or
        (not al_equal(str(xa_air_term_op(tm)), "br"))):
        return None
    else:
        i0 = insts[0]
        i1 = insts[1]
        i2 = insts[2]
        targs = xa_air_term_args(tm)
        if (al_equal(str(xa_air_inst_op(i0)), "l.val.bits") and
            al_equal(str(xa_air_inst_op(i1)), "l.and") and
            al_equal(str(xa_air_inst_op(i2)), "l.eq") and
            al_num_eq(xa_list_len(targs), 3) and
            al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) and
            (nth(2, nth(1, targs)) is None) and
            al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref")) and
            (nth(2, nth(2, targs)) is None) and
            pairp(xa_air_inst_args(i0)) and
            al_eq(xa_air_v_op_tag(head(xa_air_inst_args(i0))), sym("var"))):
            b0 = xa_air_v_dst_name(head(xa_air_inst_dsts(i0)))
            a1 = xa_air_inst_args(i1)
            m1 = xa_air_v_dst_name(head(xa_air_inst_dsts(i1)))
            a2 = xa_air_inst_args(i2)
            c2 = xa_air_v_dst_name(head(xa_air_inst_dsts(i2)))
            tid = blkidx.get(nth(1, nth(1, targs)))
            fid = blkidx.get(nth(1, nth(2, targs)))
            if (pairp(a1) and
                pairp(tail(a1)) and
                al_equal(nth(0, a1), [sym("var"), b0]) and
                al_equal(nth(1, a1), [sym("imm-i"), 7]) and
                pairp(a2) and
                pairp(tail(a2)) and
                al_equal(nth(0, a2), [sym("var"), m1]) and
                al_equal(nth(1, a2), [sym("imm-i"), 0]) and
                al_equal(nth(0, targs), [sym("var"), c2]) and
                numberp(tid) and
                numberp(fid) and
                al_truthy((
                    lambda fb:
                        (
                            lambda ft:
                                (
                                    al_bool(al_num_eq(al_len(xa_air_blk_insts(fb)), 0)) and
                                    (al_bool((not (ft is None))) and al_equal(str(xa_air_term_op(ft)), "trap"))
                                )
                        )(xa_air_blk_term(fb))
                )(al_vec_ref(blks, fid)))):
                return [xa_air_v_op_arg1(head(xa_air_inst_args(i0))), tid, i0, m1, c2]
            else:
                return None
        else:
            return None

# True when none of the dropped peeled-guard temporary SSA names in `drops` are referenced by `insts` or `rv`.
# local
def xa_air_opt_l_sl_drops_unused_p(drops, insts, rv):
    if (drops is None):
        return True
    elif (al_truthy(xa_air_opt_l_ic_ops_use_p([rv], head(drops))) or
        al_truthy(xa_air_opt_l_ic_vec_uses_p(insts, 0, al_len(insts), head(drops)))):
        return None
    else:
        return xa_air_opt_l_sl_drops_unused_p(tail(drops), insts, rv)

# Walk linear fixnum entry-guard blocks from `bid` to a single pure straight-line body block.
# Returns `(list body-blk guarded-pnames-set hoisted-bits-insts-fwd)` or nil.
# local
def xa_air_opt_l_sl_peel_guards(bid, blks, blkidx, left, gp_m, bits_acc, drops):
    if (left <= 0):
        return None
    else:
        blk = al_vec_ref(blks, bid)
        rv = xa_air_opt_l_ic_ret1(blk)
        if (not (rv is None)):
            insts = xa_air_blk_insts(blk)
            if ((al_len(insts) <= 280) and
                al_eq(xa_air_v_op_tag(rv), sym("var")) and
                (not al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler"))) and
                al_truthy(xa_air_opt_l_ic_arm_ok_p(insts, 0, al_len(insts))) and
                al_truthy(xa_air_opt_l_sl_drops_unused_p(drops, insts, rv))):
                return [blk, gp_m, reverse(bits_acc)]
            else:
                return None
        else:
            g = xa_air_opt_l_sl_fix_guard(blk, blks, blkidx)
            if (g is None):
                return None
            else:
                return xa_air_opt_l_sl_peel_guards(nth(1, g), blks, blkidx, al_wrap((left - 1)), map_put(gp_m, nth(0, g), True), cons(nth(2, g), bits_acc), cons(nth(3, g), cons(nth(4, g), drops)))

# True when fact list `fs` contains only `"fix"` and/or `("range" lo hi)` facts (never var-referencing facts like `len-of`).
# local
def xa_air_opt_l_sl_facts_ok_p(fs):
    if (fs is None):
        return True
    elif al_equal(str(head(fs)), "fix"):
        return xa_air_opt_l_sl_facts_ok_p(tail(fs))
    elif (pairp(head(fs)) and
        al_equal(str(head(head(fs))), "range") and
        pairp(tail(head(fs))) and
        pairp(tail(tail(head(fs)))) and
        numberp(nth(1, head(fs))) and
        numberp(nth(2, head(fs)))):
        return xa_air_opt_l_sl_facts_ok_p(tail(fs))
    else:
        return None

# Seed `gp-m` with every parameter in `ps` that carries `"fix"`, returning `'reject` on any non-fix/non-range fact.
# local
def xa_air_opt_l_sl_seed_param_fix(ps, gp_m):
    if (ps is None):
        return gp_m
    else:
        p = head(ps)
        fs = xa_air_v_param_facts(p)
        if (fs is None):
            return xa_air_opt_l_sl_seed_param_fix(tail(ps), gp_m)
        elif al_truthy(xa_air_opt_l_sl_facts_ok_p(fs)):
            return xa_air_opt_l_sl_seed_param_fix(tail(ps), (
                map_put(gp_m, xa_air_v_param_name(p), True)
                if al_truthy(xa_air_v_has_fact_p(fs, "fix"))
                else gp_m
            ))
        else:
            return sym("reject")

# True when every parameter in `ps` carries only plain, `(fix)`, or `(range lo hi)` facts.
# local
def xa_air_opt_l_sl_params_fix_only_p(ps):
    return al_bool((not al_eq(xa_air_opt_l_sl_seed_param_fix(ps, {}), sym("reject"))))

# Collect `l.fix.word` and fixnum `h.const` definitions across `insts[i..n-1]` into `gp`.
# local
def xa_air_opt_l_sl_fix_insts(insts, i, n, gp):
    if (i >= n):
        return gp
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        dsts = xa_air_inst_dsts(ins)
        args = xa_air_inst_args(ins)
        d0 = (head(dsts) if (pairp(dsts) and (tail(dsts) is None)) else None)
        dnm = (None if (d0 is None) else xa_air_v_dst_name(d0))
        is_fx = (
            (
                True
                if al_equal(op, "l.fix.word")
                else (
                    (
                        (
                            (
                                xa_air_l_fixnum_fits(xa_air_v_op_arg1(head(args)))
                                if numberp(xa_air_v_op_arg1(head(args)))
                                else None
                            )
                            if al_eq(xa_air_v_op_tag(head(args)), sym("imm-i"))
                            else None
                        )
                        if pairp(args)
                        else None
                    )
                    if al_equal(op, "h.const")
                    else None
                )
            )
            if stringp(dnm)
            else None
        )
        return xa_air_opt_l_sl_fix_insts(insts, al_wrap((i + 1)), n, (map_put(gp, dnm, True) if al_truthy(is_fx) else gp))

# Collect `l.fix.word` and fixnum `h.const` definitions across `blks[b..nb-1]` into `gp`.
# local
def xa_air_opt_l_sl_fix_blks(blks, b, nb, gp):
    if (b >= nb):
        return gp
    else:
        insts = xa_air_blk_insts(al_vec_ref(blks, b))
        return xa_air_opt_l_sl_fix_blks(blks, al_wrap((b + 1)), nb, xa_air_opt_l_sl_fix_insts(insts, 0, al_len(insts), gp))

# Candidate descriptor `(list fn body-blk gp-m bits-insts)` for a straight-line pure helper, or nil.
# local
def xa_air_opt_l_sl_cand_desc(fn):
    blks = xa_air_fn_blocks(fn)
    nb = al_len(blks)
    vt = xa_air_fn_valtbl(fn)
    if ((nb <= 0) or
        (not mapp(xa_air_fn_blkidx(fn))) or
        (not mapp(vt)) or
        (not al_equal(xa_air_fn_caps(fn), 0)) or
        al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(fn)) or
        (not al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_fn_params(fn), vt))) or
        (not al_num_eq(xa_list_len(xa_air_fn_rets(fn)), 1))):
        return None
    else:
        ep = xa_air_blk_params(blks[0])
        bps = (xa_air_fn_params(fn) if (ep is None) else ep)
        gp0 = xa_air_opt_l_sl_seed_param_fix(bps, {})
        if al_eq(gp0, sym("reject")):
            return None
        else:
            r = xa_air_opt_l_sl_peel_guards(0, blks, xa_air_fn_blkidx(fn), 8, gp0, None, None)
            if (r is None):
                return None
            else:
                return [fn, nth(0, r), nth(1, r), nth(2, r)]

# Index pure straight-line helpers (incl. guarded `ffi-export` helpers) by function name.
# local
def xa_air_opt_l_sl_collect(fns, m):
    if (fns is None):
        return m
    else:
        d = xa_air_opt_l_sl_cand_desc(head(fns))
        return xa_air_opt_l_sl_collect(tail(fns), (m if (d is None) else map_put(m, str(xa_air_fn_name(head(fns))), d)))

# Check that every caller argument's type in `caller-vt` matches its corresponding callee parameter type.
# local
def xa_air_opt_l_sl_args_ty_ok_p(ps, args, caller_vt):
    if ((ps is None) and (args is None)):
        return True
    elif ((ps is None) or (args is None)):
        return None
    else:
        aty = xa_air_v_op_type(head(args), caller_vt)
        if ((not (aty is None)) and al_equal(str(aty), str(xa_air_v_param_type(head(ps))))):
            return xa_air_opt_l_sl_args_ty_ok_p(tail(ps), tail(args), caller_vt)
        else:
            return None

# Walk linear fixnum entry-guard prefix from `bid` in a caller; returns map of guarded parameter names (proven `fix` at every non-guard call site).
# local
def xa_air_opt_l_sl_caller_guards(bid, blks, blkidx, left, gp_m):
    if (left <= 0):
        return gp_m
    else:
        g = xa_air_opt_l_sl_fix_guard(al_vec_ref(blks, bid), blks, blkidx)
        if (g is None):
            return gp_m
        else:
            return xa_air_opt_l_sl_caller_guards(nth(1, g), blks, blkidx, al_wrap((left - 1)), map_put(gp_m, nth(0, g), True))

# Check that every guarded or `(fix)`-annotated parameter in `gp-m` receives a caller argument proven `fix` in `caller-vt` or `caller-gp`.
# local
def xa_air_opt_l_sl_args_fix_p(ps, args, gp_m, caller_vt, caller_gp):
    if ((ps is None) or (args is None)):
        return True
    elif (xa_air_v_param_name(head(ps)) in gp_m):
        if (al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
            al_truthy((
                lambda anm:
                    (True if (anm in caller_gp) else xa_air_v_has_fact_p(xa_air_v_val_facts(anm, caller_vt), "fix"))
            )(xa_air_v_op_arg1(head(args))))):
            return xa_air_opt_l_sl_args_fix_p(tail(ps), tail(args), gp_m, caller_vt, caller_gp)
        else:
            return None
    else:
        return xa_air_opt_l_sl_args_fix_p(tail(ps), tail(args), gp_m, caller_vt, caller_gp)

# Substitute one AIR operand through var-replacement map `sm` (var-name -> operand).
# local
def xa_air_opt_l_sl_sub_op(o, sm):
    tg = xa_air_v_op_tag(o)
    if al_eq(tg, sym("var")):
        h = sm.get(xa_air_v_op_arg1(o))
        if (h is None):
            return o
        else:
            return h
    elif al_eq(tg, sym("blk-ref")):
        return [sym("blk-ref"), nth(1, o), xa_air_opt_l_sl_sub_ops(nth(2, o), sm, None)]
    elif (al_eq(tg, sym("sw-arm")) and pairp(nth(2, o)) and al_eq(head(nth(2, o)), sym("blk-ref"))):
        br = nth(2, o)
        return [
            sym("sw-arm"),
            nth(1, o),
            [sym("blk-ref"), nth(1, br), xa_air_opt_l_sl_sub_ops(nth(2, br), sm, None)]
        ]
    else:
        return o

# Substitute an operand list through `sm`.
# local
def xa_air_opt_l_sl_sub_ops(ops, sm, acc):
    if (ops is None):
        return reverse(acc)
    else:
        return xa_air_opt_l_sl_sub_ops(tail(ops), sm, cons(xa_air_opt_l_sl_sub_op(head(ops), sm), acc))

# Seed parameter substitution map `p_i -> arg_i`.
# local
def xa_air_opt_l_sl_bind_params(ps, args, sm):
    if ((ps is None) or (args is None)):
        return sm
    else:
        return xa_air_opt_l_sl_bind_params(tail(ps), tail(args), map_put(sm, xa_air_v_param_name(head(ps)), head(args)))

# Splice renamed callee instructions `i..n-1` onto `acc`, extending local rename map `lm`.
# local
def xa_air_opt_l_sl_splice(cinsts, i, n, pfx, lm, acc):
    if (i >= n):
        return cons(acc, lm)
    else:
        ins = al_vec_ref(cinsts, i)
        d0 = head(xa_air_inst_dsts(ins))
        onm = xa_air_v_dst_name(d0)
        nnm = (pfx + onm)
        nargs = xa_air_opt_l_sl_sub_ops(xa_air_inst_args(ins), lm, None)
        nins = xa_air_mk_inst(
            [[nnm, xa_air_v_dst_type(d0)]],
            xa_air_inst_op(ins),
            nargs,
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_inst_attrs(ins)
        )
        return xa_air_opt_l_sl_splice(cinsts, al_wrap((i + 1)), n, pfx, map_put(lm, onm, [sym("var"), nnm]), cons(nins, acc))

# Splice renamed callee list instructions onto `acc`, extending local rename map `lm`.
# local
def xa_air_opt_l_sl_splice_list(xs, pfx, lm, acc):
    if (xs is None):
        return cons(acc, lm)
    else:
        ins = head(xs)
        d0 = head(xa_air_inst_dsts(ins))
        onm = xa_air_v_dst_name(d0)
        nnm = (pfx + onm)
        nargs = xa_air_opt_l_sl_sub_ops(xa_air_inst_args(ins), lm, None)
        nins = xa_air_mk_inst(
            [[nnm, xa_air_v_dst_type(d0)]],
            xa_air_inst_op(ins),
            nargs,
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_inst_attrs(ins)
        )
        return xa_air_opt_l_sl_splice_list(tail(xs), pfx, map_put(lm, onm, [sym("var"), nnm]), cons(nins, acc))

# True when no key in `ks` starts with string prefix `pfx`.
# local
def xa_air_opt_l_sl_pfx_free_keys_p(ks, pfx, plen):
    if (ks is None):
        return True
    elif al_truthy((
        lambda k:
            ((string_eq_at(k, 0, pfx) if (al_len(k) >= plen) else None) if stringp(k) else None)
    )(head(ks))):
        return None
    else:
        return xa_air_opt_l_sl_pfx_free_keys_p(tail(ks), pfx, plen)

# Choose a fresh prefix `<base><k>_` guaranteed unused as a prefix of any SSA var or block label in `fn`.
# local
def xa_air_opt_l_sl_fresh_pfx(base, vks, bks, k):
    pfx = (base + (str(k) + "_"))
    if (al_truthy(xa_air_opt_l_sl_pfx_free_keys_p(vks, pfx, al_len(pfx))) and
        al_truthy(xa_air_opt_l_sl_pfx_free_keys_p(bks, pfx, al_len(pfx)))):
        return pfx
    else:
        return xa_air_opt_l_sl_fresh_pfx(base, vks, bks, al_wrap((k + 1)))

# True when a direct `call`/`call.u` instruction has no attributes or ownership facts blocking AIR-L splicing.
# local
def xa_air_opt_l_sl_call_attrs_ok_p(ins, caller_vt):
    attrs = xa_air_inst_attrs(ins)
    return (
        (
            al_bool((not al_truthy(xa_air_v_has_attr_p(attrs, "abi")))) and
            (
                al_bool((not al_truthy(xa_air_v_has_attr_p(attrs, "handler")))) and
                al_bool((not al_truthy(xa_air_v_has_attr_p(attrs, "safepoint"))))
            )
        )
        if al_truthy(xa_air_ipa_call_ok_p(ins, caller_vt))
        else None
    )

# True when any parameter in `ps` carries declared AIR facts that caller arguments must cover.
# local
def xa_air_opt_l_sl_params_have_facts_p(ps):
    if (ps is None):
        return None
    elif (not (xa_air_v_param_facts(head(ps)) is None)):
        return True
    else:
        return xa_air_opt_l_sl_params_have_facts_p(tail(ps))

# Proven AIR facts for call-site argument `a`: `ll-arg-facts` plus `caller-gp` `"fix"` and fixnum `h.const` `(range k k)`.
# local
def xa_air_opt_l_sl_arg_facts(a, caller_vt, caller_blks, caller_gp):
    fs0 = xa_air_opt_ll_arg_facts(a, caller_vt, caller_blks)
    tg = xa_air_v_op_tag(a)
    if (not al_eq(tg, sym("var"))):
        return fs0
    else:
        anm = xa_air_v_op_arg1(a)
        fs1 = (xa_air_opt_facts_add(fs0, "fix") if (anm in caller_gp) else fs0)
        ve = xa_air_v_val_entry(anm, caller_vt)
        b = (-1 if (ve is None) else nth(3, ve))
        idx = (-1 if (ve is None) else nth(4, ve))
        if (numberp(b) and (b >= 0) and numberp(idx) and (idx >= 0)):
            ins = al_vec_ref(xa_air_blk_insts(al_vec_ref(caller_blks, b)), idx)
            op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
            ias = xa_air_inst_args(ins)
            if (al_equal(op, "h.const") and
                pairp(ias) and
                al_eq(xa_air_v_op_tag(head(ias)), sym("imm-i")) and
                numberp(xa_air_v_op_arg1(head(ias))) and
                al_truthy(xa_air_l_fixnum_fits(xa_air_v_op_arg1(head(ias))))):
                k = xa_air_v_op_arg1(head(ias))
                return xa_air_opt_facts_add(xa_air_opt_facts_add(fs1, "fix"), ["range", k, k])
            else:
                return fs1
        else:
            return fs1

# Verify caller arguments cover every declared callee parameter fact (including `caller-gp` fixnum proofs).
# local
def xa_air_opt_l_sl_pfs_ok_loop(bps, cargs, caller_vt, caller_blks, caller_gp):
    if ((bps is None) and (cargs is None)):
        return True
    elif ((bps is None) or (cargs is None)):
        return None
    else:
        pfs = xa_air_v_param_facts(head(bps))
        if ((pfs is None) or
            al_truthy(xa_air_opt_licm_facts_sub_p(
                pfs,
                xa_air_opt_l_sl_arg_facts(head(cargs), caller_vt, caller_blks, caller_gp)
            ))):
            return xa_air_opt_l_sl_pfs_ok_loop(tail(bps), tail(cargs), caller_vt, caller_blks, caller_gp)
        else:
            return None

# Verify caller arguments cover callee parameter facts (when any parameter declares facts).
# local
def xa_air_opt_l_sl_pfs_ok_p(bps, cargs, caller_vt, caller_blks, caller_gp):
    if (not al_truthy(xa_air_opt_l_sl_params_have_facts_p(bps))):
        return True
    else:
        return xa_air_opt_l_sl_pfs_ok_loop(bps, cargs, caller_vt, caller_blks, caller_gp)

# True when `need` destination facts on a call are covered by the callee's return operand or its substituted caller var.
# local
def xa_air_opt_l_sl_ret_facts_ok_p(need, rv_cal, rv_sub, callee_vt, caller_vt):
    if (need is None):
        return True
    elif (al_eq(xa_air_v_op_tag(rv_cal), sym("var")) and
        al_truthy(xa_air_opt_licm_facts_sub_p(need, xa_air_v_val_facts(xa_air_v_op_arg1(rv_cal), callee_vt)))):
        return True
    elif (al_eq(xa_air_v_op_tag(rv_sub), sym("var")) and
        al_truthy(xa_air_opt_licm_facts_sub_p(need, xa_air_v_val_facts(xa_air_v_op_arg1(rv_sub), caller_vt)))):
        return True
    else:
        return None

# Scan one block's instructions `i..n-1`, splicing calls to straight-line pure helpers in `cands`.
# local
def xa_air_opt_l_sl_blk_insts(insts, i, n, cands, self_nm, caller_vt, caller_blks, caller_gp0, caller_gp, compact_p, pfx0, sm, cnt, acc, chg):
    if (i >= n):
        return [xa_air_list_to_vec(reverse(acc)), sm, cnt, chg]
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        dsts = xa_air_inst_dsts(ins)
        args = xa_air_inst_args(ins)
        cal_nm = (
            xa_air_v_callee_name(args)
            if ((al_equal(op, "call") or al_equal(op, "call.u")) and
                pairp(dsts) and
                (tail(dsts) is None) and
                pairp(args) and
                al_truthy(xa_air_opt_l_sl_call_attrs_ok_p(ins, caller_vt)))
            else None
        )
        desc = (cands.get(cal_nm) if (stringp(cal_nm) and (not al_equal(cal_nm, self_nm))) else None)
        callee = (None if (desc is None) else nth(0, desc))
        cargs = (None if (desc is None) else xa_air_opt_l_sl_sub_ops(tail(args), sm, None))
        bps = (
            None
            if (desc is None)
            else (
                lambda cb0:
                    (lambda ep: (xa_air_fn_params(callee) if (ep is None) else ep))(xa_air_blk_params(cb0))
            )(xa_air_fn_blocks(callee)[0])
        )
        body_b = (None if (desc is None) else nth(1, desc))
        rv0 = (None if (body_b is None) else xa_air_opt_l_ic_ret1(body_b))
        need_f = xa_air_inst_facts(ins)
        use_gp = (
            caller_gp0
            if (al_truthy(compact_p) and (not (desc is None)) and pairp(nth(3, desc)))
            else caller_gp
        )
        if ((not (desc is None)) and
            al_num_eq(xa_list_len(cargs), xa_list_len(bps)) and
            al_equal(str(xa_air_v_dst_type(head(dsts))), str(head(xa_air_fn_rets(callee)))) and
            al_truthy(xa_air_opt_l_sl_args_ty_ok_p(bps, tail(args), caller_vt)) and
            al_truthy(xa_air_opt_l_sl_args_fix_p(bps, cargs, nth(2, desc), caller_vt, use_gp)) and
            al_truthy(xa_air_opt_l_sl_pfs_ok_p(bps, cargs, caller_vt, caller_blks, use_gp)) and
            al_truthy(xa_air_opt_l_sl_ret_facts_ok_p(need_f, rv0, xa_air_opt_l_sl_sub_op(rv0, xa_air_opt_l_sl_bind_params(bps, cargs, {})), xa_air_fn_valtbl(callee), caller_vt))):
            lm0 = xa_air_opt_l_sl_bind_params(bps, cargs, {})
            pfx = (pfx0 + (str(cnt) + "_"))
            sp0 = xa_air_opt_l_sl_splice_list(nth(3, desc), pfx, lm0, acc)
            sp = xa_air_opt_l_sl_splice(xa_air_blk_insts(body_b), 0, al_len(xa_air_blk_insts(body_b)), pfx, tail(sp0), head(sp0))
            rv = xa_air_opt_l_sl_sub_op(rv0, tail(sp))
            if al_eq(xa_air_v_op_tag(rv), sym("var")):
                return xa_air_opt_l_sl_blk_insts(insts, al_wrap((i + 1)), n, cands, self_nm, caller_vt, caller_blks, caller_gp0, caller_gp, compact_p, pfx0, map_put(sm, xa_air_v_dst_name(head(dsts)), rv), al_wrap((cnt + 1)), head(sp), True)
            else:
                nins = (
                    ins
                    if al_num_eq(al_len(sm), 0)
                    else xa_air_mk_inst(
                        dsts,
                        op0,
                        xa_air_opt_l_sl_sub_ops(args, sm, None),
                        need_f,
                        xa_air_inst_src(ins),
                        xa_air_inst_attrs(ins)
                    )
                )
                return xa_air_opt_l_sl_blk_insts(insts, al_wrap((i + 1)), n, cands, self_nm, caller_vt, caller_blks, caller_gp0, caller_gp, compact_p, pfx0, sm, cnt, cons(nins, acc), chg)
        else:
            nins = (
                ins
                if al_num_eq(al_len(sm), 0)
                else xa_air_mk_inst(
                    dsts,
                    op0,
                    xa_air_opt_l_sl_sub_ops(args, sm, None),
                    need_f,
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                )
            )
            return xa_air_opt_l_sl_blk_insts(insts, al_wrap((i + 1)), n, cands, self_nm, caller_vt, caller_blks, caller_gp0, caller_gp, compact_p, pfx0, sm, cnt, cons(nins, acc), chg)

# Apply accumulated substitution `sm` across all blocks of `fn` when any splice occurred.
# local
def xa_air_opt_l_sl_apply_sm(blocks, b, nb, sm, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        ni = al_len(insts)
        ninsts = xa_air_opt_l_sl_apply_insts(insts, 0, ni, sm, None)
        tm = xa_air_blk_term(blk)
        ntm = (
            None
            if (tm is None)
            else xa_air_mk_term(
                xa_air_term_op(tm),
                xa_air_opt_l_sl_sub_ops(xa_air_term_args(tm), sm, None),
                xa_air_term_src(tm),
                xa_air_term_attrs(tm)
            )
        )
        return xa_air_opt_l_sl_apply_sm(blocks, al_wrap((b + 1)), nb, sm, cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                ninsts,
                ntm,
                xa_air_blk_attrs(blk)
            ),
            acc
        ))

# Helper for `xa-air-opt-l-sl-apply-sm` over one block's instructions.
# local
def xa_air_opt_l_sl_apply_insts(insts, i, n, sm, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = al_vec_ref(insts, i)
        return xa_air_opt_l_sl_apply_insts(insts, al_wrap((i + 1)), n, sm, cons(
            xa_air_mk_inst(
                xa_air_inst_dsts(ins),
                xa_air_inst_op(ins),
                xa_air_opt_l_sl_sub_ops(xa_air_inst_args(ins), sm, None),
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            ),
            acc
        ))

# Inline a plain `tailcall`/`tailcall.u` terminator (no `ret-guard`/ABI/handler attrs) into `blk` if its callee is in `cands`.
# local
def xa_air_opt_l_sl_try_tail(blk, cands, self_nm, caller_vt, caller_blks, caller_gp0, caller_gp, compact_p, caller_ret, pfx0, sm, cnt):
    tm = xa_air_blk_term(blk)
    top = ("" if (tm is None) else (lambda o: (o if stringp(o) else str(o)))(xa_air_term_op(tm)))
    targs = (None if (tm is None) else xa_air_term_args(tm))
    if (not ((al_equal(top, "tailcall") or al_equal(top, "tailcall.u")) and
        (xa_air_term_attrs(tm) is None) and
        pairp(targs) and
        stringp(caller_ret))):
        return None
    else:
        cal_nm = xa_air_v_callee_name(targs)
        desc = (cands.get(cal_nm) if (stringp(cal_nm) and (not al_equal(cal_nm, self_nm))) else None)
        callee = (None if (desc is None) else nth(0, desc))
        cargs = (None if (desc is None) else xa_air_opt_l_sl_sub_ops(tail(targs), sm, None))
        bps = (
            None
            if (desc is None)
            else (
                lambda cb0:
                    (lambda ep: (xa_air_fn_params(callee) if (ep is None) else ep))(xa_air_blk_params(cb0))
            )(xa_air_fn_blocks(callee)[0])
        )
        use_gp = (
            caller_gp0
            if (al_truthy(compact_p) and (not (desc is None)) and pairp(nth(3, desc)))
            else caller_gp
        )
        if ((not (desc is None)) and
            al_num_eq(xa_list_len(cargs), xa_list_len(bps)) and
            al_equal(caller_ret, str(head(xa_air_fn_rets(callee)))) and
            al_truthy(xa_air_opt_l_sl_args_ty_ok_p(bps, tail(targs), caller_vt)) and
            al_truthy(xa_air_opt_l_sl_args_fix_p(bps, cargs, nth(2, desc), caller_vt, use_gp)) and
            al_truthy(xa_air_opt_l_sl_pfs_ok_p(bps, cargs, caller_vt, caller_blks, use_gp))):
            body_b = nth(1, desc)
            lm0 = xa_air_opt_l_sl_bind_params(bps, cargs, {})
            pfx = (pfx0 + (str(cnt) + "_"))
            cur_i = xa_air_blk_insts(blk)
            acc0 = xa_air_opt_l_ic_push_vec(cur_i, 0, al_len(cur_i), None)
            sp0 = xa_air_opt_l_sl_splice_list(nth(3, desc), pfx, lm0, acc0)
            sp = xa_air_opt_l_sl_splice(xa_air_blk_insts(body_b), 0, al_len(xa_air_blk_insts(body_b)), pfx, tail(sp0), head(sp0))
            rv = xa_air_opt_l_sl_sub_op(xa_air_opt_l_ic_ret1(body_b), tail(sp))
            nblk = xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                xa_air_list_to_vec(reverse(head(sp))),
                xa_air_mk_term("ret", [rv], xa_air_term_src(tm), None),
                xa_air_blk_attrs(blk)
            )
            return [nblk, al_wrap((cnt + 1)), True]
        else:
            return None

# Transitively resolve variable substitution chain `sm` (so out-of-order block vectors `[entry, use, def]` never leave dangling deleted defs).
# local
def xa_air_opt_l_sl_res_op(o, sm, left):
    if (not al_eq(xa_air_v_op_tag(o), sym("var"))):
        return o
    else:
        h = sm.get(xa_air_v_op_arg1(o))
        if (h is None):
            return o
        elif (left <= 0):
            return None
        else:
            return xa_air_opt_l_sl_res_op(h, sm, al_wrap((left - 1)))

# Flatten `sm` so every mapped key resolves directly to its final non-deleted operand.
# local
def xa_air_opt_l_sl_flatten_sm(ks, sm, lim, out):
    if (ks is None):
        return out
    else:
        rv = xa_air_opt_l_sl_res_op(sm.get(head(ks)), sm, lim)
        if (rv is None):
            return None
        else:
            return xa_air_opt_l_sl_flatten_sm(tail(ks), sm, lim, map_put(out, head(ks), rv))

# Inline straight-line pure-ALU helpers across one caller function, then run demanded-mask cleanup.
# local
def xa_air_opt_l_sl_inline_fn(fn, cands):
    if ((not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "loop-opt"))) or
        (not mapp(xa_air_fn_valtbl(fn))) or
        (not mapp(xa_air_fn_blkidx(fn)))):
        return fn
    else:
        blks = xa_air_fn_blocks(fn)
        nb = al_len(blks)
        self_nm = str(xa_air_fn_name(fn))
        caller_vt = xa_air_fn_valtbl(fn)
        caller_bi = xa_air_fn_blkidx(fn)
        compact_p = xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "wasm-compact")
        caller_gp0 = (xa_air_opt_l_sl_caller_guards(0, blks, caller_bi, 8, {}) if (nb > 0) else {})
        caller_gp = xa_air_opt_l_sl_fix_blks(blks, 0, nb, caller_gp0)
        rets = xa_air_fn_rets(fn)
        caller_ret = (str(head(rets)) if (pairp(rets) and (tail(rets) is None)) else None)
        pfx0 = xa_air_opt_l_sl_fresh_pfx("_sl", map_keys(caller_vt), map_keys(caller_bi), 0)
        r = xa_air_opt_l_sl_blks(blks, 0, nb, cands, self_nm, caller_vt, caller_gp0, caller_gp, compact_p, caller_ret, pfx0, {}, 0, None, None)
        if (nth(2, r) is None):
            return fn
        else:
            b1 = xa_air_list_to_vec(reverse(nth(0, r)))
            sm0 = nth(1, r)
            sm_n = al_len(sm0)
            sm1 = (
                sm0
                if al_num_eq(sm_n, 0)
                else xa_air_opt_l_sl_flatten_sm(map_keys(sm0), sm0, al_wrap((sm_n + 1)), {})
            )
            if (sm1 is None):
                return fn
            else:
                b2 = (b1 if al_num_eq(sm_n, 0) else xa_air_opt_l_sl_apply_sm(b1, 0, nb, sm1, None))
                return xa_air_opt_l_demanded_mask_fn(xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn_bi(fn, b2, caller_bi)))

# Loop over blocks `b..nb-1` splicing calls and tailcalls to straight-line pure helpers.
# local
def xa_air_opt_l_sl_blks(blks, b, nb, cands, self_nm, caller_vt, caller_gp0, caller_gp, compact_p, caller_ret, pfx0, sm, cnt, acc, chg):
    if (b >= nb):
        return [acc, sm, chg]
    else:
        blk = al_vec_ref(blks, b)
        r = xa_air_opt_l_sl_blk_insts(xa_air_blk_insts(blk), 0, al_len(xa_air_blk_insts(blk)), cands, self_nm, caller_vt, blks, caller_gp0, caller_gp, compact_p, pfx0, sm, cnt, None, None)
        nblk0 = xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            nth(0, r),
            xa_air_blk_term(blk),
            xa_air_blk_attrs(blk)
        )
        tr = xa_air_opt_l_sl_try_tail(nblk0, cands, self_nm, caller_vt, blks, caller_gp0, caller_gp, compact_p, caller_ret, pfx0, nth(1, r), nth(2, r))
        nblk = (nblk0 if (tr is None) else nth(0, tr))
        cnt1 = (nth(2, r) if (tr is None) else nth(1, tr))
        chg1 = (chg if al_truthy(chg) else al_or(nth(3, r), lambda: al_bool((not (tr is None)))))
        return xa_air_opt_l_sl_blks(blks, al_wrap((b + 1)), nb, cands, self_nm, caller_vt, caller_gp0, caller_gp, compact_p, caller_ret, pfx0, nth(1, r), cnt1, cons(nblk, acc), chg1)

# One sweep of straight-line pure-ALU helper inlining across `fns`; returns `(fns1 . changed)`.
# local
def xa_air_opt_l_sl_mod_sweep(fns, cands, acc, chg):
    if (fns is None):
        return cons(reverse(acc), chg)
    else:
        f0 = head(fns)
        f1 = xa_air_opt_l_sl_inline_fn(f0, cands)
        return xa_air_opt_l_sl_mod_sweep(tail(fns), cands, cons(f1, acc), (chg if al_truthy(chg) else al_bool((not al_eq(f1, f0)))))

# Verify all blocks `bi..nb-1` of a pure-scalar loop candidate contain only pure ALU ops, plain/fix params, and `jump`/`br`/`ret1` terms.
# local
def xa_air_opt_l_sl_loop_blks_ok_p(blks, bi, nb, tot, max_ins):
    if (bi >= nb):
        return al_bool((tot <= max_ins))
    else:
        blk = al_vec_ref(blks, bi)
        insts = xa_air_blk_insts(blk)
        ni = al_len(insts)
        tm = xa_air_blk_term(blk)
        top = ("" if (tm is None) else (lambda o: (o if stringp(o) else str(o)))(xa_air_term_op(tm)))
        targs = (None if (tm is None) else xa_air_term_args(tm))
        tok = (
            (al_equal(top, "ret") and (pairp(targs) and al_bool((tail(targs) is None)))) or
            (
                (
                    al_equal(top, "jump") and
                    (
                        pairp(targs) and
                        (al_bool((tail(targs) is None)) and al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")))
                    )
                ) or
                (
                    al_equal(top, "br") and
                    (
                        al_bool(al_num_eq(xa_list_len(targs), 3)) and
                        (
                            al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) and
                            al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref"))
                        )
                    )
                )
            )
        )
        if (al_truthy(tok) and
            al_truthy(xa_air_opt_l_ic_arm_ok_p(insts, 0, ni)) and
            al_truthy(xa_air_opt_l_sl_params_fix_only_p(xa_air_blk_params(blk))) and
            (not al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler")))):
            return xa_air_opt_l_sl_loop_blks_ok_p(blks, al_wrap((bi + 1)), nb, al_wrap((tot + ni)), max_ins)
        else:
            return None

# Increment call-site count for `nm` in `cm`.
# local
def xa_air_opt_l_sl_cc_inc(cm, nm):
    if (not stringp(nm)):
        return cm
    else:
        v = cm.get(nm)
        return map_put(cm, nm, (1 if (v is None) else al_wrap((v + 1))))

# Count direct calls across `insts[i..n-1]`.
# local
def xa_air_opt_l_sl_cc_insts(insts, i, n, cm):
    if (i >= n):
        return cm
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        cm1 = (
            xa_air_opt_l_sl_cc_inc(cm, xa_air_v_callee_name(xa_air_inst_args(ins)))
            if (al_equal(op, "call") or al_equal(op, "call.u"))
            else cm
        )
        return xa_air_opt_l_sl_cc_insts(insts, al_wrap((i + 1)), n, cm1)

# Count direct calls and tailcalls across `blks[b..nb-1]`.
# local
def xa_air_opt_l_sl_cc_blks(blks, b, nb, cm):
    if (b >= nb):
        return cm
    else:
        blk = al_vec_ref(blks, b)
        insts = xa_air_blk_insts(blk)
        cm1 = xa_air_opt_l_sl_cc_insts(insts, 0, al_len(insts), cm)
        tm = xa_air_blk_term(blk)
        top = ("" if (tm is None) else (lambda o: (o if stringp(o) else str(o)))(xa_air_term_op(tm)))
        cm2 = (
            xa_air_opt_l_sl_cc_inc(cm1, xa_air_v_callee_name(xa_air_term_args(tm)))
            if (al_equal(top, "tailcall") or al_equal(top, "tailcall.u"))
            else cm1
        )
        return xa_air_opt_l_sl_cc_blks(blks, al_wrap((b + 1)), nb, cm2)

# Count total direct call/tailcall sites per callee across `fns`.
# local
def xa_air_opt_l_sl_call_counts(fns, cm):
    if (fns is None):
        return cm
    else:
        blks = xa_air_fn_blocks(head(fns))
        return xa_air_opt_l_sl_call_counts(tail(fns), xa_air_opt_l_sl_cc_blks(blks, 0, al_len(blks), cm))

# Collect pure-scalar multi-block loop helpers for tail/single-site splicing (`<= 36` blks for single-site, `<= 16` otherwise).
# local
def xa_air_opt_l_sl_loop_collect(fns, cc, m):
    if (fns is None):
        return m
    else:
        f = head(fns)
        nm = str(xa_air_fn_name(f))
        blks = xa_air_fn_blocks(f)
        nb = al_len(blks)
        at = xa_air_fn_attrs(f)
        vt = xa_air_fn_valtbl(f)
        cnt = (lambda v: (0 if (v is None) else v))(cc.get(nm))
        single_p = al_bool(al_num_eq(cnt, 1))
        max_b = (36 if al_truthy(single_p) else 16)
        max_i = (280 if al_truthy(single_p) else 140)
        bps = (None if (nb <= 0) else xa_air_opt_l_sl_callee_bps(f))
        gp_m = (xa_air_opt_l_sl_seed_param_fix(bps, {}) if (nb >= 2) else sym("reject"))
        ok = (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            xa_air_opt_l_sl_loop_blks_ok_p(blks, 0, nb, 0, max_i)
                                            if al_num_eq(xa_list_len(xa_air_fn_rets(f)), 1)
                                            else None
                                        )
                                        if al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_fn_params(f), vt))
                                        else None
                                    )
                                    if (not al_truthy(xa_air_v_has_attr_p(at, "ffi-export")))
                                    else None
                                )
                                if (not al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(f)))
                                else None
                            )
                            if al_equal(xa_air_fn_caps(f), 0)
                            else None
                        )
                        if (not al_eq(gp_m, sym("reject")))
                        else None
                    )
                    if mapp(vt)
                    else None
                )
                if (nb <= max_b)
                else None
            )
            if (nb >= 2)
            else None
        )
        return xa_air_opt_l_sl_loop_collect(tail(fns), cc, (map_put(m, nm, [f, single_p, bps, gp_m]) if al_truthy(ok) else m))

# Prefix block-ref target names (with disjoint `"b_"` namespace) and SSA var names across an operand for loop splicing.
# local
def xa_air_opt_l_sl_ren_op(o, pfx):
    tg = xa_air_v_op_tag(o)
    if al_eq(tg, sym("var")):
        return [sym("var"), (pfx + xa_air_v_op_arg1(o))]
    elif al_eq(tg, sym("blk-ref")):
        return [sym("blk-ref"), (pfx + ("b_" + nth(1, o))), xa_air_opt_l_sl_ren_ops(nth(2, o), pfx, None)]
    else:
        return o

# Prefix all operands in `ops` with `pfx`.
# local
def xa_air_opt_l_sl_ren_ops(ops, pfx, acc):
    if (ops is None):
        return reverse(acc)
    else:
        return xa_air_opt_l_sl_ren_ops(tail(ops), pfx, cons(xa_air_opt_l_sl_ren_op(head(ops), pfx), acc))

# Prefix all parameter names in `ps` with `pfx`, preserving only verified `"fix"` facts (never unverified `(range ...)`).
# local
def xa_air_opt_l_sl_ren_params(ps, pfx, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        nnm = (pfx + xa_air_v_param_name(p))
        ty = xa_air_v_param_type(p)
        fs = xa_air_v_param_facts(p)
        np = ([nnm, ty, ["fix"]] if al_truthy(xa_air_v_has_fact_p(fs, "fix")) else [nnm, ty])
        return xa_air_opt_l_sl_ren_params(tail(ps), pfx, cons(np, acc))

# Prefix dst names and operand names across `insts[i..n-1]`.
# local
def xa_air_opt_l_sl_ren_insts(insts, i, n, pfx, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = al_vec_ref(insts, i)
        d0 = head(xa_air_inst_dsts(ins))
        nins = xa_air_mk_inst(
            [[(pfx + xa_air_v_dst_name(d0)), xa_air_v_dst_type(d0)]],
            xa_air_inst_op(ins),
            xa_air_opt_l_sl_ren_ops(xa_air_inst_args(ins), pfx, None),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_inst_attrs(ins)
        )
        return xa_air_opt_l_sl_ren_insts(insts, al_wrap((i + 1)), n, pfx, cons(nins, acc))

# Clone callee blocks `bi..nb-1` with prefix `pfx` and IDs from `next-id`; if `ret-cont` is non-nil, rewrite `ret v` -> `jump ret-cont v`.
# local
def xa_air_opt_l_sl_clone_loop_blks(cblks, bi, nb, pfx, fn_ps, ret_cont, next_id, acc):
    if (bi >= nb):
        return reverse(acc)
    else:
        b = al_vec_ref(cblks, bi)
        bps0 = (fn_ps if (al_num_eq(bi, 0) and (xa_air_blk_params(b) is None)) else xa_air_blk_params(b))
        nbps = xa_air_opt_l_sl_ren_params(bps0, pfx, None)
        ninsts = xa_air_opt_l_sl_ren_insts(xa_air_blk_insts(b), 0, al_len(xa_air_blk_insts(b)), pfx, None)
        tm = xa_air_blk_term(b)
        top0 = xa_air_term_op(tm)
        top = (top0 if stringp(top0) else str(top0))
        rargs = xa_air_opt_l_sl_ren_ops(xa_air_term_args(tm), pfx, None)
        ntm = (
            xa_air_mk_term("jump", [[sym("blk-ref"), ret_cont, rargs]], xa_air_term_src(tm), None)
            if (stringp(ret_cont) and al_equal(top, "ret"))
            else xa_air_mk_term(top0, rargs, xa_air_term_src(tm), xa_air_term_attrs(tm))
        )
        nb1 = xa_air_mk_blk(next_id, (pfx + ("b_" + xa_air_blk_name(b))), nbps, ninsts, ntm, xa_air_blk_attrs(b))
        return xa_air_opt_l_sl_clone_loop_blks(cblks, al_wrap((bi + 1)), nb, pfx, fn_ps, ret_cont, al_wrap((next_id + 1)), cons(nb1, acc))

# Copy slice `insts[i..end-1]` into a vector.
# local
def xa_air_opt_l_sl_slice_insts(insts, i, end, acc):
    if (i >= end):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_opt_l_sl_slice_insts(insts, al_wrap((i + 1)), end, cons(al_vec_ref(insts, i), acc))

# True when any instruction in `insts[i..n-1]` opens/closes a catch/arena region or is an `h.case`.
# local
def xa_air_opt_l_sl_insts_region_p(insts, i, n):
    if (i >= n):
        return None
    elif al_truthy((
        lambda o:
            (
                lambda s:
                    (
                        True
                        if al_equal(s, "h.case")
                        else al_or(string_eq_at(s, 0, "h.catch"), lambda: string_eq_at(s, 0, "h.arena"))
                    )
            )((o if stringp(o) else str(o)))
    )(xa_air_inst_op(al_vec_ref(insts, i)))):
        return True
    else:
        return xa_air_opt_l_sl_insts_region_p(insts, al_wrap((i + 1)), n)

# True when any block in `blks[b..nb-1]` contains a catch/arena region or `h.case` instruction.
# local
def xa_air_opt_l_sl_has_region_p(blks, b, nb):
    if (b >= nb):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blks, b))
        if al_truthy(xa_air_opt_l_sl_insts_region_p(insts, 0, al_len(insts))):
            return True
        else:
            return xa_air_opt_l_sl_has_region_p(blks, al_wrap((b + 1)), nb)

# Return entry block parameters of `callee`, falling back to function-level parameters when entry block omits them.
# local
def xa_air_opt_l_sl_callee_bps(callee):
    ep = xa_air_blk_params(xa_air_fn_blocks(callee)[0])
    if (ep is None):
        return xa_air_fn_params(callee)
    else:
        return ep

# Verify every `ret` operand across `cblks[bi..cnb-1]` covers `need` facts after `ren-params` cloning.
# local
def xa_air_opt_l_sl_loop_rets_ok_p(cblks, bi, cnb, callee_vt, need):
    if ((need is None) or (bi >= cnb)):
        return True
    else:
        rv = xa_air_opt_l_ic_ret1(al_vec_ref(cblks, bi))
        if (rv is None):
            return xa_air_opt_l_sl_loop_rets_ok_p(cblks, al_wrap((bi + 1)), cnb, callee_vt, need)
        elif al_eq(xa_air_v_op_tag(rv), sym("var")):
            ve = xa_air_v_val_entry(xa_air_v_op_arg1(rv), callee_vt)
            fs = (None if (ve is None) else nth(2, ve))
            idx = (-1 if (ve is None) else nth(4, ve))
            pfs = (fs if (numberp(idx) and (idx >= 0)) else (["fix"] if al_truthy(xa_air_v_has_fact_p(fs, "fix")) else None))
            if al_truthy(xa_air_opt_licm_facts_sub_p(need, pfs)):
                return xa_air_opt_l_sl_loop_rets_ok_p(cblks, al_wrap((bi + 1)), cnb, callee_vt, need)
            else:
                return None
        else:
            return None

# Find the first non-tail `(call (sym single-site-loop) ...)` in `insts[i..n-1]`; returns `(list i callee dst args facts)` or nil.
# local
def xa_air_opt_l_sl_find_nt_loop(insts, i, n, lcands, self_nm, caller_vt, caller_blks, caller_gp):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        dsts = xa_air_inst_dsts(ins)
        args = xa_air_inst_args(ins)
        if ((al_equal(op, "call") or al_equal(op, "call.u")) and
            pairp(dsts) and
            (tail(dsts) is None) and
            pairp(args) and
            al_truthy(xa_air_opt_l_sl_call_attrs_ok_p(ins, caller_vt))):
            cnm = xa_air_v_callee_name(args)
            ent = (lcands.get(cnm) if (stringp(cnm) and (not al_equal(cnm, self_nm))) else None)
            d0 = head(dsts)
            if (pairp(ent) and
                (not (nth(1, ent) is None)) and
                al_truthy((
                    lambda cfn:
                        (
                            lambda bps:
                                (
                                    lambda gp_m:
                                        (
                                            lambda cblks:
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    xa_air_opt_l_sl_loop_rets_ok_p(cblks, 0, al_len(cblks), xa_air_fn_valtbl(cfn), xa_air_inst_facts(ins))
                                                                    if al_truthy(xa_air_opt_l_sl_pfs_ok_p(bps, tail(args), caller_vt, caller_blks, caller_gp))
                                                                    else None
                                                                )
                                                                if al_truthy(xa_air_opt_l_sl_args_fix_p(bps, tail(args), gp_m, caller_vt, caller_gp))
                                                                else None
                                                            )
                                                            if al_truthy(xa_air_opt_l_sl_args_ty_ok_p(bps, tail(args), caller_vt))
                                                            else None
                                                        )
                                                        if al_equal(str(xa_air_v_dst_type(d0)), str(head(xa_air_fn_rets(cfn))))
                                                        else None
                                                    )
                                                    if al_num_eq(xa_list_len(tail(args)), xa_list_len(bps))
                                                    else None
                                                )
                                        )(xa_air_fn_blocks(cfn))
                                )(nth(3, ent))
                        )(nth(2, ent))
                )(nth(0, ent)))):
                return [i, nth(0, ent), d0, tail(args), xa_air_inst_facts(ins)]
            else:
                return xa_air_opt_l_sl_find_nt_loop(insts, al_wrap((i + 1)), n, lcands, self_nm, caller_vt, caller_blks, caller_gp)
        else:
            return xa_air_opt_l_sl_find_nt_loop(insts, al_wrap((i + 1)), n, lcands, self_nm, caller_vt, caller_blks, caller_gp)

# Merge effects of all spliced cyclic callees in `cfns` onto `fn` (including `div` bit 64 unless `fn` is `total`).
# local
def xa_air_opt_l_sl_merge_effs(fn, cfns):
    if (cfns is None):
        return fn
    else:
        return xa_air_opt_l_sl_merge_effs(xa_air_opt_ll_merge_eff(fn, head(cfns)), tail(cfns))

# Splice pure-scalar multi-block loop tailcalls and single-site non-tail loop calls into `fn`.
# local
def xa_air_opt_l_sl_tail_loop_fn(fn, lcands):
    blks = xa_air_fn_blocks(fn)
    nb = al_len(blks)
    if ((not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "loop-opt"))) or
        (not mapp(xa_air_fn_valtbl(fn))) or
        (not mapp(xa_air_fn_blkidx(fn))) or
        (nb > 56) or
        al_truthy(xa_air_opt_has_handler_p(blks, 0, nb)) or
        al_truthy(xa_air_opt_l_sl_has_region_p(blks, 0, nb))):
        return fn
    else:
        self_nm = str(xa_air_fn_name(fn))
        caller_vt = xa_air_fn_valtbl(fn)
        caller_bi = xa_air_fn_blkidx(fn)
        caller_gp = xa_air_opt_l_sl_fix_blks(blks, 0, nb, (xa_air_opt_l_sl_caller_guards(0, blks, caller_bi, 8, {}) if (nb > 0) else {}))
        rets = xa_air_fn_rets(fn)
        cret = (str(head(rets)) if (pairp(rets) and (tail(rets) is None)) else None)
        pfx0 = xa_air_opt_l_sl_fresh_pfx("_lp", map_keys(caller_vt), map_keys(caller_bi), 0)
        r = xa_air_opt_l_sl_tl_scan(blks, 0, nb, lcands, self_nm, caller_vt, caller_gp, cret, pfx0, nb, 0, None, None, None)
        if (nth(2, r) is None):
            return fn
        else:
            all_b = xa_air_list_to_vec(xa_append_fast(reverse(nth(0, r)), nth(1, r)))
            fn1 = xa_air_opt_l_sl_merge_effs(xa_air_opt_rebuild_fn(fn, all_b), nth(2, r))
            return xa_air_opt_l_demanded_mask_fn(xa_air_opt_l_fn_core(fn1))

# Scan blocks `b..nb-1` for single-site non-tail loop calls or plain tailcall loops; returns `(list upd-blks-rev appended-blks-fwd spliced-callees)`.
# local
def xa_air_opt_l_sl_tl_scan(blks, b, nb, lcands, self_nm, caller_vt, caller_gp, cret, pfx0, next_id, cnt, bacc, app_acc, cfns):
    if (b >= nb):
        return [bacc, app_acc, cfns]
    else:
        blk = al_vec_ref(blks, b)
        insts = xa_air_blk_insts(blk)
        ni = al_len(insts)
        nt = (
            xa_air_opt_l_sl_find_nt_loop(insts, 0, ni, lcands, self_nm, caller_vt, blks, caller_gp)
            if (next_id < 60)
            else None
        )
        if (not (nt is None)):
            ci = nth(0, nt)
            callee = nth(1, nt)
            d0 = nth(2, nt)
            cargs = nth(3, nt)
            dfacts = nth(4, nt)
            cblks = xa_air_fn_blocks(callee)
            cnb = al_len(cblks)
            pfx = (pfx0 + (str(cnt) + "_"))
            cont_nm = (pfx + "_cont")
            cloned = xa_air_opt_l_sl_clone_loop_blks(cblks, 0, cnb, pfx, xa_air_fn_params(callee), cont_nm, next_id, None)
            b0_nm = (pfx + ("b_" + xa_air_blk_name(cblks[0])))
            b_pre = xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                xa_air_opt_l_sl_slice_insts(insts, 0, ci, None),
                xa_air_mk_term("jump", [[sym("blk-ref"), b0_nm, cargs]], None, None),
                xa_air_blk_attrs(blk)
            )
            cparam = (
                [xa_air_v_dst_name(d0), xa_air_v_dst_type(d0)]
                if (dfacts is None)
                else [xa_air_v_dst_name(d0), xa_air_v_dst_type(d0), dfacts]
            )
            b_cont = xa_air_mk_blk(
                al_wrap((next_id + cnb)),
                cont_nm,
                [cparam],
                xa_air_opt_l_sl_slice_insts(insts, al_wrap((ci + 1)), ni, None),
                xa_air_blk_term(blk),
                None
            )
            return xa_air_opt_l_sl_tl_scan(blks, al_wrap((b + 1)), nb, lcands, self_nm, caller_vt, caller_gp, cret, pfx0, al_wrap((al_wrap((next_id + cnb)) + 1)), al_wrap((cnt + 1)), cons(b_pre, bacc), xa_append_fast(app_acc, xa_append_fast(cloned, [b_cont])), cons(callee, cfns))
        else:
            tm = xa_air_blk_term(blk)
            top = ("" if (tm is None) else (lambda o: (o if stringp(o) else str(o)))(xa_air_term_op(tm)))
            targs = (None if (tm is None) else xa_air_term_args(tm))
            cal_nm = (
                xa_air_v_callee_name(targs)
                if ((al_equal(top, "tailcall") or al_equal(top, "tailcall.u")) and
                    (xa_air_term_attrs(tm) is None) and
                    pairp(targs) and
                    stringp(cret))
                else None
            )
            ent = (
                lcands.get(cal_nm)
                if (stringp(cal_nm) and (not al_equal(cal_nm, self_nm)) and (next_id < 60))
                else None
            )
            callee = (nth(0, ent) if pairp(ent) else None)
            bps = (nth(2, ent) if pairp(ent) else None)
            gp_m = (nth(3, ent) if pairp(ent) else None)
            if ((not (callee is None)) and
                al_num_eq(xa_list_len(tail(targs)), xa_list_len(bps)) and
                al_equal(cret, str(head(xa_air_fn_rets(callee)))) and
                al_truthy(xa_air_opt_l_sl_args_ty_ok_p(bps, tail(targs), caller_vt)) and
                al_truthy(xa_air_opt_l_sl_args_fix_p(bps, tail(targs), gp_m, caller_vt, caller_gp)) and
                al_truthy(xa_air_opt_l_sl_pfs_ok_p(bps, tail(targs), caller_vt, blks, caller_gp))):
                cblks = xa_air_fn_blocks(callee)
                cnb = al_len(cblks)
                pfx = (pfx0 + (str(cnt) + "_"))
                cloned = xa_air_opt_l_sl_clone_loop_blks(cblks, 0, cnb, pfx, xa_air_fn_params(callee), None, next_id, None)
                b0_nm = (pfx + ("b_" + xa_air_blk_name(cblks[0])))
                nblk = xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    insts,
                    xa_air_mk_term("jump", [[sym("blk-ref"), b0_nm, tail(targs)]], xa_air_term_src(tm), None),
                    xa_air_blk_attrs(blk)
                )
                return xa_air_opt_l_sl_tl_scan(blks, al_wrap((b + 1)), nb, lcands, self_nm, caller_vt, caller_gp, cret, pfx0, al_wrap((next_id + cnb)), al_wrap((cnt + 1)), cons(nblk, bacc), xa_append_fast(app_acc, cloned), cons(callee, cfns))
            else:
                return xa_air_opt_l_sl_tl_scan(blks, al_wrap((b + 1)), nb, lcands, self_nm, caller_vt, caller_gp, cret, pfx0, next_id, cnt, cons(blk, bacc), app_acc, cfns)

# One sweep of loop splicing across `fns`.
# local
def xa_air_opt_l_sl_tl_sweep(fns, lcands, acc, chg):
    if (fns is None):
        return cons(reverse(acc), chg)
    else:
        f0 = head(fns)
        f1 = xa_air_opt_l_sl_tail_loop_fn(f0, lcands)
        return xa_air_opt_l_sl_tl_sweep(tail(fns), lcands, cons(f1, acc), (chg if al_truthy(chg) else al_bool((not al_eq(f1, f0)))))

# Bounded loop splice fixpoint (up to `rem` sweeps so nested pure loops collapse into their entry export).
# local
def xa_air_opt_l_sl_tl_iter(fns, rem):
    if (rem <= 0):
        return fns
    else:
        cc = xa_air_opt_l_sl_call_counts(fns, {})
        lc = xa_air_opt_l_sl_loop_collect(fns, cc, {})
        if al_num_eq(al_len(lc), 0):
            return fns
        else:
            r = xa_air_opt_l_sl_tl_sweep(fns, lc, None, None)
            if (tail(r) is None):
                return head(r)
            else:
                return xa_air_opt_l_sl_tl_iter(head(r), al_wrap((rem - 1)))

# Module pass: inline pure-ALU straight-line helpers (up to 2 sweeps) and pure-scalar loops (up to 4 sweeps).
def xa_air_opt_l_inline_straight_mod(fns):
    cands0 = xa_air_opt_l_sl_collect(fns, {})
    fns1 = (
        fns
        if al_num_eq(al_len(cands0), 0)
        else (
            lambda s1:
                (
                    head(s1)
                    if (tail(s1) is None)
                    else (
                        lambda cands1:
                            (
                                head(s1)
                                if al_num_eq(al_len(cands1), 0)
                                else head(xa_air_opt_l_sl_mod_sweep(head(s1), cands1, None, None))
                            )
                    )(xa_air_opt_l_sl_collect(head(s1), {}))
                )
        )(xa_air_opt_l_sl_mod_sweep(fns, cands0, None, None))
    )
    return xa_air_opt_l_sl_tl_iter(fns1, 4)

# Whitelist of pure, trap-free, cheap scalar ALU opcodes safe to speculate across a branch into `l.select`.
# local
def xa_air_opt_l_ic_op_ok_p(op):
    return (
        al_equal(op, "h.const") or
        (
            al_equal(op, "l.val.bits") or
            (
                al_equal(op, "l.fix.word") or
                (
                    al_equal(op, "l.select") or
                    (
                        al_equal(op, "l.add") or
                        (
                            al_equal(op, "l.sub") or
                            (
                                al_equal(op, "l.mul") or
                                (
                                    al_equal(op, "l.and") or
                                    (
                                        al_equal(op, "l.or") or
                                        (
                                            al_equal(op, "l.xor") or
                                            (
                                                al_equal(op, "l.shl") or
                                                (
                                                    al_equal(op, "l.shr") or
                                                    (
                                                        al_equal(op, "l.sar") or
                                                        (
                                                            al_equal(op, "l.neg") or
                                                            (
                                                                al_equal(op, "l.not") or
                                                                (
                                                                    al_equal(op, "l.eq") or
                                                                    (
                                                                        al_equal(op, "l.ne") or
                                                                        (
                                                                            al_equal(op, "l.lt") or
                                                                            (
                                                                                al_equal(op, "l.le") or
                                                                                (
                                                                                    al_equal(op, "l.gt") or
                                                                                    (
                                                                                        al_equal(op, "l.ge") or
                                                                                        (
                                                                                            al_equal(op, "l.ult") or
                                                                                            (
                                                                                                al_equal(op, "l.ule") or
                                                                                                (
                                                                                                    al_equal(op, "l.ugt") or
                                                                                                    (
                                                                                                        al_equal(op, "l.uge") or
                                                                                                        (al_equal(op, "l.zext") or (al_equal(op, "l.sext") or al_equal(op, "l.trunc")))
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

# Scalar value types accepted by `l.select` across x86-64, AArch64, and Wasm32 backends.
# local
def xa_air_opt_l_ic_sel_ty_p(ty):
    ts = (ty if stringp(ty) else str(ty))
    return (
        al_equal(ts, "i64") or
        (
            al_equal(ts, "i32") or
            (
                al_equal(ts, "i16") or
                (
                    al_equal(ts, "i8") or
                    (
                        al_equal(ts, "b1") or
                        (al_equal(ts, "val") or (al_equal(ts, "ptr") or (al_equal(ts, "f64") or al_equal(ts, "f32"))))
                    )
                )
            )
        )
    )

# True when `op` is an integer comparison whose output fuses with an immediately following `l.select`.
# local
def xa_air_opt_l_ic_cmp_op_p(op):
    return (
        al_equal(op, "l.eq") or
        (
            al_equal(op, "l.ne") or
            (
                al_equal(op, "l.lt") or
                (
                    al_equal(op, "l.le") or
                    (
                        al_equal(op, "l.gt") or
                        (
                            al_equal(op, "l.ge") or
                            (
                                al_equal(op, "l.ult") or
                                (al_equal(op, "l.ule") or (al_equal(op, "l.ugt") or al_equal(op, "l.uge")))
                            )
                        )
                    )
                )
            )
        )
    )

# Verify all instructions `i..n-1` of a candidate arm are pure, single-dst, trap-free scalar ALU ops.
# local
def xa_air_opt_l_ic_arm_ok_p(insts, i, n):
    if (i >= n):
        return True
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        dsts = xa_air_inst_dsts(ins)
        args = xa_air_inst_args(ins)
        if (not (pairp(dsts) and (tail(dsts) is None))):
            return None
        elif (not al_truthy(xa_air_opt_l_ic_op_ok_p(op))):
            return None
        elif al_equal(op, "h.const"):
            a0 = (head(args) if pairp(args) else None)
            if (pairp(a0) and
                (al_eq(head(a0), sym("imm-i")) or
                    al_eq(head(a0), sym("imm-nil")) or
                    al_eq(head(a0), sym("imm-t")))):
                return xa_air_opt_l_ic_arm_ok_p(insts, al_wrap((i + 1)), n)
            else:
                return None
        elif (al_equal(op, "l.shl") or al_equal(op, "l.shr") or al_equal(op, "l.sar")):
            a1 = (nth(1, args) if (pairp(args) and pairp(tail(args))) else None)
            if (pairp(a1) and
                al_eq(head(a1), sym("imm-i")) and
                al_truthy(xa_air_opt_l_dm_fx_p(nth(1, a1))) and
                (nth(1, a1) >= 0) and
                (nth(1, a1) < 64)):
                return xa_air_opt_l_ic_arm_ok_p(insts, al_wrap((i + 1)), n)
            else:
                return None
        else:
            return xa_air_opt_l_ic_arm_ok_p(insts, al_wrap((i + 1)), n)

# Strip branch-predicated facts/attrs from hoisted instructions (except unconditional `h.const` facts).
# local
def xa_air_opt_l_ic_strip_inst(ins):
    op0 = xa_air_inst_op(ins)
    op = (op0 if stringp(op0) else str(op0))
    if al_equal(op, "h.const"):
        return ins
    else:
        return xa_air_mk_inst(xa_air_inst_dsts(ins), op0, xa_air_inst_args(ins), None, xa_air_inst_src(ins), None)

# True when any operand in `ops` is `(var nm)`.
# local
def xa_air_opt_l_ic_ops_use_p(ops, nm):
    if (ops is None):
        return None
    elif (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) and al_equal(xa_air_v_op_arg1(head(ops)), nm)):
        return True
    else:
        return xa_air_opt_l_ic_ops_use_p(tail(ops), nm)

# True when any instruction in `insts[i..n-1]` uses `(var nm)`.
# local
def xa_air_opt_l_ic_vec_uses_p(insts, i, n, nm):
    if (i >= n):
        return None
    elif al_truthy(xa_air_opt_l_ic_ops_use_p(xa_air_inst_args(al_vec_ref(insts, i)), nm)):
        return True
    else:
        return xa_air_opt_l_ic_vec_uses_p(insts, al_wrap((i + 1)), n, nm)

# Collect single-dst type bindings from an arm instruction vector into `tm`.
# local
def xa_air_opt_l_ic_arm_types(insts, i, n, tm):
    if (i >= n):
        return tm
    else:
        d0 = head(xa_air_inst_dsts(al_vec_ref(insts, i)))
        return xa_air_opt_l_ic_arm_types(insts, al_wrap((i + 1)), n, map_put(tm, xa_air_v_dst_name(d0), str(xa_air_v_dst_type(d0))))

# Resolve type string of `'var` operand `opnd` from `valtbl` or hoisted-arm type map `tm`, else nil.
# local
def xa_air_opt_l_ic_var_ty(opnd, valtbl, tm):
    if (not al_eq(xa_air_v_op_tag(opnd), sym("var"))):
        return None
    else:
        nm = xa_air_v_op_arg1(opnd)
        t0 = tm.get(nm)
        if stringp(t0):
            return t0
        else:
            ty = xa_air_v_op_type(opnd, valtbl)
            if (ty is None):
                return None
            elif stringp(ty):
                return ty
            else:
                return str(ty)

# First fresh SSA name `ic_s_<n>` absent from `valtbl`, `blkidx`, and `used`.
# local
def xa_air_opt_l_ic_fresh(n, valtbl, blkidx, used):
    nm = ("ic_s_" + str(n))
    if ((not (valtbl.get(nm) is None)) or (not (blkidx.get(nm) is None)) or (nm in used)):
        return xa_air_opt_l_ic_fresh(al_wrap((n + 1)), valtbl, blkidx, used)
    else:
        return cons(nm, al_wrap((n + 1)))

# True when `opnd` is proven `fix` in `valtbl` or `fm` (from `l.fix.word` / integer `h.const`).
# local
def xa_air_opt_l_ic_fix_p(opnd, valtbl, fm):
    return (
        (
            lambda nm:
                (True if (nm in fm) else xa_air_v_has_fact_p(xa_air_v_val_facts(nm, valtbl), "fix"))
        )(xa_air_v_op_arg1(opnd))
        if al_eq(xa_air_v_op_tag(opnd), sym("var"))
        else None
    )

# Collect proven-`fix` dst names from pure arm instructions `i..n-1` into `fm`.
# local
def xa_air_opt_l_ic_arm_fix(insts, i, n, valtbl, fm):
    if (i >= n):
        return fm
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        dnm = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
        args = xa_air_inst_args(ins)
        is_fx = (
            True
            if al_equal(op, "l.fix.word")
            else al_or(
                (
                    (
                        (
                            xa_air_l_fixnum_fits(xa_air_v_op_arg1(head(args)))
                            if al_eq(xa_air_v_op_tag(head(args)), sym("imm-i"))
                            else None
                        )
                        if pairp(args)
                        else None
                    )
                    if al_equal(op, "h.const")
                    else None
                ),
                lambda: (
                    (
                        (
                            (
                                (
                                    xa_air_opt_l_ic_fix_p(nth(2, args), valtbl, fm)
                                    if al_truthy(xa_air_opt_l_ic_fix_p(nth(1, args), valtbl, fm))
                                    else None
                                )
                                if pairp(tail(tail(args)))
                                else None
                            )
                            if pairp(tail(args))
                            else None
                        )
                        if pairp(args)
                        else None
                    )
                    if al_equal(op, "l.select")
                    else None
                )
            )
        )
        return xa_air_opt_l_ic_arm_fix(insts, al_wrap((i + 1)), n, valtbl, (map_put(fm, dnm, True) if al_truthy(is_fx) else fm))

# Build select instructions and final arg list for join parameters `jps`, true-args `tas`, false-args `fas`.
# Returns `(list sel-insts-fwd final-args next-n used1)` or nil if any operand pair is incompatible.
# local
def xa_air_opt_l_ic_build_sels(c_op, jps, tas, fas, src, valtbl, blkidx, tm, fm, n, used, sels, args):
    if (jps is None):
        return [reverse(sels), reverse(args), n, used]
    elif ((tas is None) or (fas is None)):
        return None
    else:
        ta = head(tas)
        fa = head(fas)
        pty = (head(jps) if stringp(head(jps)) else str(xa_air_v_param_type(head(jps))))
        if al_equal(ta, fa):
            return xa_air_opt_l_ic_build_sels(c_op, tail(jps), tail(tas), tail(fas), src, valtbl, blkidx, tm, fm, n, used, sels, cons(ta, args))
        else:
            tt = xa_air_opt_l_ic_var_ty(ta, valtbl, tm)
            ft = xa_air_opt_l_ic_var_ty(fa, valtbl, tm)
            if (stringp(tt) and
                stringp(ft) and
                al_equal(tt, pty) and
                al_equal(ft, pty) and
                al_truthy(xa_air_opt_l_ic_sel_ty_p(pty))):
                fr = xa_air_opt_l_ic_fresh(n, valtbl, blkidx, used)
                snm = head(fr)
                fcts = (
                    ["fix"]
                    if (al_equal(pty, "val") and
                        al_truthy(xa_air_opt_l_ic_fix_p(ta, valtbl, fm)) and
                        al_truthy(xa_air_opt_l_ic_fix_p(fa, valtbl, fm)))
                    else None
                )
                si = xa_air_mk_inst([[snm, pty]], "l.select", [c_op, ta, fa], fcts, src, None)
                return xa_air_opt_l_ic_build_sels(c_op, tail(jps), tail(tas), tail(fas), src, valtbl, blkidx, tm, (map_put(fm, snm, True) if pairp(fcts) else fm), tail(fr), map_put(used, snm, True), cons(si, sels), cons([sym("var"), snm], args))
            else:
                return None

# Append stripped instructions from `vec[i..n-1]` onto reversed accumulator `acc`.
# local
def xa_air_opt_l_ic_push_arm(v, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_opt_l_ic_push_arm(v, al_wrap((i + 1)), n, cons(xa_air_opt_l_ic_strip_inst(al_vec_ref(v, i)), acc))

# Push list `xs` in order onto reversed accumulator `acc`.
# local
def xa_air_opt_l_ic_push_list(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_air_opt_l_ic_push_list(tail(xs), cons(head(xs), acc))

# Push vector slice `v[i..n-1]` verbatim onto reversed accumulator `acc`.
# local
def xa_air_opt_l_ic_push_vec(v, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_opt_l_ic_push_vec(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), acc))

# Combine `p-insts` with hoisted `t-insts`/`e-insts` and `sel-insts`, placing arms before a trailing `c = l.<cmp>`
# when neither arm references `c` so backends fuse `cmp` + `cmovcc`/`csel` directly.
# local
def xa_air_opt_l_ic_splice_insts(p_insts, c_name, t_insts, e_insts, sel_insts):
    np = al_len(p_insts)
    nt = (0 if (t_insts is None) else al_len(t_insts))
    ne = (0 if (e_insts is None) else al_len(e_insts))
    last_i = (al_vec_ref(p_insts, al_wrap((np - 1))) if (np > 0) else None)
    l_dsts = (None if (last_i is None) else xa_air_inst_dsts(last_i))
    l_op = ("" if (last_i is None) else (lambda o: (o if stringp(o) else str(o)))(xa_air_inst_op(last_i)))
    hoist_before_cmp = (
        (
            (
                (
                    (
                        (
                            (
                                al_bool(al_num_eq(nt, 0)) or
                                al_bool((not al_truthy(xa_air_opt_l_ic_vec_uses_p(t_insts, 0, nt, c_name))))
                            ) and
                            (
                                al_bool(al_num_eq(ne, 0)) or
                                al_bool((not al_truthy(xa_air_opt_l_ic_vec_uses_p(e_insts, 0, ne, c_name))))
                            )
                        )
                        if al_truthy(xa_air_opt_l_ic_cmp_op_p(l_op))
                        else None
                    )
                    if al_equal(xa_air_v_dst_name(head(l_dsts)), c_name)
                    else None
                )
                if (tail(l_dsts) is None)
                else None
            )
            if pairp(l_dsts)
            else None
        )
        if (np > 0)
        else None
    )
    if al_truthy(hoist_before_cmp):
        a0 = xa_air_opt_l_ic_push_vec(p_insts, 0, al_wrap((np - 1)), None)
        a1 = (a0 if al_num_eq(nt, 0) else xa_air_opt_l_ic_push_arm(t_insts, 0, nt, a0))
        __th_1 = (a1 if al_num_eq(ne, 0) else xa_air_opt_l_ic_push_arm(e_insts, 0, ne, a1))
        __th_2 = cons(last_i, __th_1)
        __th_3 = xa_air_opt_l_ic_push_list(sel_insts, __th_2)
        __th_4 = reverse(__th_3)
        return xa_air_list_to_vec(__th_4)
    else:
        a0 = xa_air_opt_l_ic_push_vec(p_insts, 0, np, None)
        a1 = (a0 if al_num_eq(nt, 0) else xa_air_opt_l_ic_push_arm(t_insts, 0, nt, a0))
        __th_1 = (a1 if al_num_eq(ne, 0) else xa_air_opt_l_ic_push_arm(e_insts, 0, ne, a1))
        __th_2 = xa_air_opt_l_ic_push_list(sel_insts, __th_1)
        __th_3 = reverse(__th_2)
        return xa_air_list_to_vec(__th_3)

# True when block `blk` (id `bid`) is a valid single-predecessor pure-ALU arm (`<= 5` insts, no params/attrs).
# local
def xa_air_opt_l_ic_valid_arm_p(blk, bid, p_id, ic, dead, mod_m):
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    lambda ni:
                                        (xa_air_opt_l_ic_arm_ok_p(xa_air_blk_insts(blk), 0, ni) if (ni <= 18) else None)
                                )(al_len(xa_air_blk_insts(blk)))
                                if al_truthy(xa_air_opt_l_fd_plain_blk_p(blk))
                                else None
                            )
                            if (xa_air_blk_params(blk) is None)
                            else None
                        )
                        if al_equal(ic.get(bid), 1)
                        else None
                    )
                    if (not (bid in mod_m))
                    else None
                )
                if (not (bid in dead))
                else None
            )
            if (not al_num_eq(bid, 0))
            else None
        )
        if (not al_num_eq(bid, p_id))
        else None
    )

# If `blk` is a shared (`ic > 1`) plain 0-param block whose sole instruction is `(= (d val) (h.const (i K)))`
# ending in `(ret d)`, clone that single const instruction with a fresh SSA name; returns `(list insts-vec ret-op next-n used1)` or nil.
# local
def xa_air_opt_l_ic_shared_cret(blk, bid, p_id, dead, mod_m, valtbl, blkidx, n, used):
    if (al_num_eq(bid, p_id) or
        al_num_eq(bid, 0) or
        (bid in dead) or
        (bid in mod_m) or
        (not (xa_air_blk_params(blk) is None)) or
        (not al_truthy(xa_air_opt_l_fd_plain_blk_p(blk)))):
        return None
    else:
        rv = xa_air_opt_l_ic_ret1(blk)
        insts = xa_air_blk_insts(blk)
        if ((not (rv is None)) and al_eq(xa_air_v_op_tag(rv), sym("var")) and al_num_eq(al_len(insts), 1)):
            ins = insts[0]
            dsts = xa_air_inst_dsts(ins)
            op0 = xa_air_inst_op(ins)
            op = (op0 if stringp(op0) else str(op0))
            args = xa_air_inst_args(ins)
            if (al_equal(op, "h.const") and
                pairp(dsts) and
                (tail(dsts) is None) and
                al_equal(xa_air_v_dst_name(head(dsts)), xa_air_v_op_arg1(rv)) and
                pairp(args) and
                al_eq(head(head(args)), sym("imm-i"))):
                fr = xa_air_opt_l_ic_fresh(n, valtbl, blkidx, used)
                fnm = head(fr)
                nins = xa_air_mk_inst(
                    [[fnm, xa_air_v_dst_type(head(dsts))]],
                    xa_air_inst_op(ins),
                    args,
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                )
                return [xa_air_list_to_vec([nins]), [sym("var"), fnm], tail(fr), map_put(used, fnm, True)]
            else:
                return None
        else:
            return None

# Handle 2-ret if-conversion where at least one arm is a shared 1-inst `h.const` ret block (cloned with a fresh SSA name).
# local
def xa_air_opt_l_ic_try_ret2_shared(blk, b, bt, be, t_id, e_id, t_ok, e_ok, c_op, c_name, src, valtbl, blkidx, dead, mod_m, n, used):
    vt0 = (xa_air_opt_l_ic_ret1(bt) if al_truthy(t_ok) else None)
    ve0 = (xa_air_opt_l_ic_ret1(be) if al_truthy(e_ok) else None)
    ct = (
        None
        if (not (vt0 is None))
        else xa_air_opt_l_ic_shared_cret(bt, t_id, b, dead, mod_m, valtbl, blkidx, n, used)
    )
    n1 = (n if (ct is None) else nth(2, ct))
    u1 = (used if (ct is None) else nth(3, ct))
    ce = (
        None
        if (not (ve0 is None))
        else xa_air_opt_l_ic_shared_cret(be, e_id, b, dead, mod_m, valtbl, blkidx, n1, u1)
    )
    if (al_num_eq(t_id, e_id) or ((vt0 is None) and (ct is None)) or ((ve0 is None) and (ce is None))):
        return None
    else:
        ti = (xa_air_blk_insts(bt) if (ct is None) else nth(0, ct))
        ei = (xa_air_blk_insts(be) if (ce is None) else nth(0, ce))
        vt = (vt0 if (ct is None) else nth(1, ct))
        ve = (ve0 if (ce is None) else nth(1, ce))
        n2 = (n1 if (ce is None) else nth(2, ce))
        u2 = (u1 if (ce is None) else nth(3, ce))
        dids = xa_append_fast(([t_id] if (ct is None) else None), ([e_id] if (ce is None) else None))
        if (al_wrap((al_len(ti) + al_len(ei))) > 28):
            return None
        else:
            tm1 = xa_air_opt_l_ic_arm_types(ei, 0, al_len(ei), xa_air_opt_l_ic_arm_types(ti, 0, al_len(ti), {}))
            fm1 = xa_air_opt_l_ic_arm_fix(ei, 0, al_len(ei), valtbl, xa_air_opt_l_ic_arm_fix(ti, 0, al_len(ti), valtbl, {}))
            rty = xa_air_opt_l_ic_var_ty(vt, valtbl, tm1)
            sr = (
                xa_air_opt_l_ic_build_sels(c_op, [rty], [vt], [ve], src, valtbl, blkidx, tm1, fm1, n2, u2, None, None)
                if stringp(rty)
                else None
            )
            if (sr is None):
                return None
            else:
                ninsts = xa_air_opt_l_ic_splice_insts(xa_air_blk_insts(blk), c_name, ti, ei, nth(0, sr))
                nterm = xa_air_mk_term("ret", nth(1, sr), src, None)
                return [
                    xa_air_mk_blk(
                        xa_air_blk_id(blk),
                        xa_air_blk_name(blk),
                        xa_air_blk_params(blk),
                        ninsts,
                        nterm,
                        xa_air_blk_attrs(blk)
                    ),
                    dids,
                    nth(2, sr),
                    nth(3, sr)
                ]

# Single-value `ret` operand of `blk`, or nil.
# local
def xa_air_opt_l_ic_ret1(blk):
    tm = xa_air_blk_term(blk)
    op = ("" if (tm is None) else (lambda o: (o if stringp(o) else str(o)))(xa_air_term_op(tm)))
    args = (None if (tm is None) else xa_air_term_args(tm))
    if (al_equal(op, "ret") and pairp(args) and (tail(args) is None)):
        return head(args)
    else:
        return None

# Attempt to if-convert block `b` into straight-line `l.select` (diamond to J, triangle to J, or 2-ret diamond).
# Returns `(list new-blk dead-ids next-n used1)` or nil.
# local
def xa_air_opt_l_ic_try_blk(blk, b, blocks, blkidx, valtbl, ic, dead, mod_m, n, used):
    tm = xa_air_blk_term(blk)
    op = ("" if (tm is None) else (lambda o: (o if stringp(o) else str(o)))(xa_air_term_op(tm)))
    targs = (xa_air_term_args(tm) if al_equal(op, "br") else None)
    if (not (pairp(targs) and
        al_num_eq(xa_list_len(targs), 3) and
        al_eq(xa_air_v_op_tag(nth(0, targs)), sym("var")) and
        al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) and
        al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref")))):
        return None
    else:
        c_op = nth(0, targs)
        c_name = xa_air_v_op_arg1(c_op)
        t_ref = nth(1, targs)
        e_ref = nth(2, targs)
        t_id = blkidx.get(nth(1, t_ref))
        e_id = blkidx.get(nth(1, e_ref))
        t_ea = nth(2, t_ref)
        e_ea = nth(2, e_ref)
        src = xa_air_term_src(tm)
        if ((t_id is None) or (e_id is None) or al_num_eq(t_id, b) or al_num_eq(e_id, b)):
            return None
        else:
            bt = al_vec_ref(blocks, t_id)
            be = al_vec_ref(blocks, e_id)
            t_ok = (xa_air_opt_l_ic_valid_arm_p(bt, t_id, b, ic, dead, mod_m) if (t_ea is None) else None)
            e_ok = (xa_air_opt_l_ic_valid_arm_p(be, e_id, b, ic, dead, mod_m) if (e_ea is None) else None)
            tj = (xa_air_opt_l_fd_jump(bt, blkidx) if al_truthy(t_ok) else None)
            ej = (xa_air_opt_l_fd_jump(be, blkidx) if al_truthy(e_ok) else None)
            if (al_truthy(t_ok) and
                al_truthy(e_ok) and
                (not al_num_eq(t_id, e_id)) and
                (not (tj is None)) and
                (not (ej is None)) and
                al_num_eq(head(tj), head(ej))):
                j_id = head(tj)
                bj = al_vec_ref(blocks, j_id)
                jps = xa_air_blk_params(bj)
                ti = xa_air_blk_insts(bt)
                ei = xa_air_blk_insts(be)
                if ((not al_num_eq(j_id, b)) and
                    (not al_num_eq(j_id, 0)) and
                    (not al_num_eq(j_id, t_id)) and
                    (not al_num_eq(j_id, e_id)) and
                    pairp(jps) and
                    (xa_list_len(jps) <= 2) and
                    (al_wrap((al_len(ti) + al_len(ei))) <= 14)):
                    tm1 = xa_air_opt_l_ic_arm_types(ei, 0, al_len(ei), xa_air_opt_l_ic_arm_types(ti, 0, al_len(ti), {}))
                    fm1 = xa_air_opt_l_ic_arm_fix(ei, 0, al_len(ei), valtbl, xa_air_opt_l_ic_arm_fix(ti, 0, al_len(ti), valtbl, {}))
                    sr = xa_air_opt_l_ic_build_sels(c_op, jps, tail(tj), tail(ej), src, valtbl, blkidx, tm1, fm1, n, used, None, None)
                    if (sr is None):
                        return None
                    else:
                        ninsts = xa_air_opt_l_ic_splice_insts(xa_air_blk_insts(blk), c_name, ti, ei, nth(0, sr))
                        nterm = xa_air_mk_term("jump", [[sym("blk-ref"), xa_air_blk_name(bj), nth(1, sr)]], src, None)
                        return [
                            xa_air_mk_blk(
                                xa_air_blk_id(blk),
                                xa_air_blk_name(blk),
                                xa_air_blk_params(blk),
                                ninsts,
                                nterm,
                                xa_air_blk_attrs(blk)
                            ),
                            [t_id, e_id],
                            nth(2, sr),
                            nth(3, sr)
                        ]
                else:
                    return None
            elif ((t_ea is None) and
                (e_ea is None) and
                (not al_num_eq(t_id, e_id)) and
                (not (xa_air_opt_l_ic_ret1(bt) is None)) and
                (not (xa_air_opt_l_ic_ret1(be) is None))):
                return xa_air_opt_l_ic_try_ret2_shared(blk, b, bt, be, t_id, e_id, t_ok, e_ok, c_op, c_name, src, valtbl, blkidx, dead, mod_m, n, used)
            elif (al_truthy(t_ok) and
                (not (tj is None)) and
                al_num_eq(head(tj), e_id) and
                (not al_num_eq(e_id, 0))):
                bj = be
                jps = xa_air_blk_params(bj)
                ti = xa_air_blk_insts(bt)
                if (pairp(jps) and (xa_list_len(jps) <= 2)):
                    tm1 = xa_air_opt_l_ic_arm_types(ti, 0, al_len(ti), {})
                    fm1 = xa_air_opt_l_ic_arm_fix(ti, 0, al_len(ti), valtbl, {})
                    sr = xa_air_opt_l_ic_build_sels(c_op, jps, tail(tj), e_ea, src, valtbl, blkidx, tm1, fm1, n, used, None, None)
                    if (sr is None):
                        return None
                    else:
                        ninsts = xa_air_opt_l_ic_splice_insts(xa_air_blk_insts(blk), c_name, ti, None, nth(0, sr))
                        nterm = xa_air_mk_term("jump", [[sym("blk-ref"), xa_air_blk_name(bj), nth(1, sr)]], src, None)
                        return [
                            xa_air_mk_blk(
                                xa_air_blk_id(blk),
                                xa_air_blk_name(blk),
                                xa_air_blk_params(blk),
                                ninsts,
                                nterm,
                                xa_air_blk_attrs(blk)
                            ),
                            [t_id],
                            nth(2, sr),
                            nth(3, sr)
                        ]
                else:
                    return None
            elif (al_truthy(e_ok) and
                (not (ej is None)) and
                al_num_eq(head(ej), t_id) and
                (not al_num_eq(t_id, 0))):
                bj = bt
                jps = xa_air_blk_params(bj)
                ei = xa_air_blk_insts(be)
                if (pairp(jps) and (xa_list_len(jps) <= 2)):
                    tm1 = xa_air_opt_l_ic_arm_types(ei, 0, al_len(ei), {})
                    fm1 = xa_air_opt_l_ic_arm_fix(ei, 0, al_len(ei), valtbl, {})
                    sr = xa_air_opt_l_ic_build_sels(c_op, jps, t_ea, tail(ej), src, valtbl, blkidx, tm1, fm1, n, used, None, None)
                    if (sr is None):
                        return None
                    else:
                        ninsts = xa_air_opt_l_ic_splice_insts(xa_air_blk_insts(blk), c_name, None, ei, nth(0, sr))
                        nterm = xa_air_mk_term("jump", [[sym("blk-ref"), xa_air_blk_name(bj), nth(1, sr)]], src, None)
                        return [
                            xa_air_mk_blk(
                                xa_air_blk_id(blk),
                                xa_air_blk_name(blk),
                                xa_air_blk_params(blk),
                                ninsts,
                                nterm,
                                xa_air_blk_attrs(blk)
                            ),
                            [e_id],
                            nth(2, sr),
                            nth(3, sr)
                        ]
                else:
                    return None
            elif (al_num_eq(t_id, e_id) and (not al_num_eq(t_id, 0))):
                bj = bt
                jps = xa_air_blk_params(bj)
                if (pairp(jps) and (xa_list_len(jps) <= 2)):
                    sr = xa_air_opt_l_ic_build_sels(c_op, jps, t_ea, e_ea, src, valtbl, blkidx, {}, {}, n, used, None, None)
                    if (sr is None):
                        return None
                    else:
                        ninsts = xa_air_opt_l_ic_splice_insts(xa_air_blk_insts(blk), c_name, None, None, nth(0, sr))
                        nterm = xa_air_mk_term("jump", [[sym("blk-ref"), xa_air_blk_name(bj), nth(1, sr)]], src, None)
                        return [
                            xa_air_mk_blk(
                                xa_air_blk_id(blk),
                                xa_air_blk_name(blk),
                                xa_air_blk_params(blk),
                                ninsts,
                                nterm,
                                xa_air_blk_attrs(blk)
                            ),
                            None,
                            nth(2, sr),
                            nth(3, sr)
                        ]
                else:
                    return None
            else:
                return None

# Add block IDs in `ids` to map `m`.
# local
def xa_air_opt_l_ic_mark_dead(ids, m):
    if (ids is None):
        return m
    else:
        return xa_air_opt_l_ic_mark_dead(tail(ids), map_put(m, head(ids), True))

# Compute incoming edge count map across all blocks `b..nb-1`.
# local
def xa_air_opt_l_ic_incnts(blocks, b, nb, blkidx, ic):
    if (b >= nb):
        return ic
    else:
        tm = xa_air_blk_term(al_vec_ref(blocks, b))
        return xa_air_opt_l_ic_incnts(blocks, al_wrap((b + 1)), nb, blkidx, (ic if (tm is None) else xa_air_opt_l_fd_incnt_ops(xa_air_term_args(tm), blkidx, ic)))

# Scan all blocks for one if-conversion pass: `(list blks-m changed)`.
# local
def xa_air_opt_l_ic_scan(blocks, b, nb, blkidx, valtbl, ic, dead, mod_m, n, used, chg):
    if (b >= nb):
        return cons(mod_m, chg)
    elif (b in dead):
        return xa_air_opt_l_ic_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, ic, dead, mod_m, n, used, chg)
    else:
        r = xa_air_opt_l_ic_try_blk(al_vec_ref(blocks, b), b, blocks, blkidx, valtbl, ic, dead, mod_m, n, used)
        if (r is None):
            return xa_air_opt_l_ic_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, ic, dead, mod_m, n, used, chg)
        else:
            return xa_air_opt_l_ic_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, ic, xa_air_opt_l_ic_mark_dead(nth(1, r), dead), map_put(mod_m, b, nth(0, r)), nth(2, r), nth(3, r), True)

# One bounded fixpoint iteration of pure-ALU diamond/triangle/2-ret if-conversion on `fn`.
# True when any block in `blocks[b..nb-1]` contains an `h.case` body-edge instruction.
# local
def xa_air_opt_l_ic_insts_hcase_p(insts, i, n):
    if (i >= n):
        return None
    elif al_truthy((
        lambda o:
            al_equal((o if stringp(o) else str(o)), "h.case")
    )(xa_air_inst_op(al_vec_ref(insts, i)))):
        return True
    else:
        return xa_air_opt_l_ic_insts_hcase_p(insts, al_wrap((i + 1)), n)

# local
def xa_air_opt_l_ic_has_hcase_p(blocks, b, nb):
    if (b >= nb):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        if al_truthy(xa_air_opt_l_ic_insts_hcase_p(insts, 0, al_len(insts))):
            return True
        else:
            return xa_air_opt_l_ic_has_hcase_p(blocks, al_wrap((b + 1)), nb)

# local
def xa_air_opt_l_ifconv_iter(fn, left):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    if ((left <= 0) or
        (nb < 3) or
        al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb)) or
        al_truthy(xa_air_opt_l_ic_has_hcase_p(blocks, 0, nb))):
        return fn
    else:
        blkidx = xa_air_fn_blkidx(fn)
        valtbl = xa_air_fn_valtbl(fn)
        ic = xa_air_opt_l_ic_incnts(blocks, 0, nb, blkidx, {})
        r = xa_air_opt_l_ic_scan(blocks, 0, nb, blkidx, valtbl, ic, {}, {}, 0, {}, None)
        if (tail(r) is None):
            return fn
        else:
            nblks = xa_air_opt_l_fd_rebuild(blocks, 0, nb, head(r), None)
            fn1 = xa_air_opt_l_fn_core(xa_air_opt_prune_unreachable(xa_air_opt_rebuild_fn_bi(fn, nblks, blkidx)))
            return xa_air_opt_l_ifconv_iter(fn1, al_wrap((left - 1)))

# Public AIR-L pass: convert small pure-ALU diamonds, triangles, and 2-ret diamonds into branchless `l.select`.
def xa_air_opt_l_ifconv_fn(fn):
    if (not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "loop-opt"))):
        return fn
    else:
        return xa_air_opt_l_ifconv_iter(fn, 6)

# Self-test Cycle 3 AIR-L straight-line/loop-splice guards: forged `(fix)` param facts and immediate-return identity calls stay sound.
def xa_air_opt_l_c3_selftest():
    s1 = ("(air-module c3_sl_fix\n" + "  (func h_fix ((x val (fix))) -> (val) (attrs loop-opt)\n" + "    (block e ((x val (fix))) (= (b i64) (l.val.bits x)) (= (r val) (l.fix.word b) (attr tag0 t)) (ret r)))\n" + "  (func id_i ((x i64)) -> (i64) (attrs loop-opt)\n" + "    (block e ((x i64)) (ret x)))\n" + "  (func lp_fix ((x val (fix)) (n i64)) -> (val) (attrs (effects div) loop-opt)\n" + "    (block e ((x val (fix)) (n i64)) (jump (h x n)))\n" + "    (block h ((px val (fix)) (pn i64)) (attrs loop-header) (= (c b1) (l.le pn (i 0))) (br c d s))\n" + "    (block s () (= (nn i64) (l.sub pn (i 1))) (jump (h px nn)))\n" + "    (block d () (ret px)))\n" + "  (func caller ((v val) (c b1) (y i64) (n i64)) -> (val) (attrs (effects trap div) loop-opt)\n" + "    (block e ((v val) (c b1) (y i64) (n i64))\n" + "      (= (a val) (call (sym h_fix) v))\n" + "      (= (k i64) (call (sym id_i) (i 42)))\n" + "      (= (z i64) (l.select c k y))\n" + "      (= (b val) (call (sym lp_fix) a z))\n" + "      (ret b))))\n")
    p1 = xa_air_parse_str(s1)
    fns1 = (
        None
        if al_truthy(xa_air_err_p(p1))
        else xa_air_opt_l_inline_straight_mod(xa_air_mod_funcs(tail(p1)))
    )
    fc = (None if (fns1 is None) else xa_air_opt_st_find_fn_loop(fns1, "caller"))
    vr = (None if (fns1 is None) else xa_air_verify_mod(xa_air_mk_mod("c3_sl_fix", None, fns1, None)))
    ok = (
        al_bool((not (fc is None))) and
        (
            al_bool((not (vr is None))) and
            (
                al_bool((not (head(vr) is None))) and
                (
                    al_bool(al_num_eq(xa_air_opt_st_count_callee(fc, "h_fix"), 1)) and
                    (
                        al_bool(al_num_eq(xa_air_opt_st_count_callee(fc, "id_i"), 1)) and
                        al_bool(al_num_eq(xa_air_opt_st_count_callee(fc, "lp_fix"), 1))
                    )
                )
            )
        )
    )
    return xa_air_opt_licm_st_fails([xa_air_opt_licm_st_check(ok, "c3-sl-fix-imm-loop-guards")], None)

