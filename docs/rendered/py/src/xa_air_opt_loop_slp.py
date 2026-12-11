# [Alien pure view (python) | 194 fns, 0 structs | 0 effectful]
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

# Normalized relation (rel . t-on-true) of a header comparison `cop` read as `A rel B` with A its first operand, or
# its second when `swapped` (`(l.lt B A)` is `not (A <= B)`); nil for any other opcode.
def xa_air_opt_lv_u_rel(cop, swapped):
    if al_equal(cop, "l.lt"):
        if al_truthy(swapped):
            return cons(sym("le"), None)
        else:
            return cons(sym("lt"), True)
    elif al_equal(cop, "l.le"):
        if al_truthy(swapped):
            return cons(sym("lt"), None)
        else:
            return cons(sym("le"), True)
    elif al_equal(cop, "l.gt"):
        if al_truthy(swapped):
            return cons(sym("lt"), True)
        else:
            return cons(sym("le"), None)
    elif al_equal(cop, "l.ge"):
        if al_truthy(swapped):
            return cons(sym("le"), True)
        else:
            return cons(sym("lt"), None)
    else:
        return None

# IV side of a guard operand: (pidx pname tagged c x) when `a` is the raw IV X of a header parameter of `h` (the
# `l.val.bits` of a `fix` val, or an `i64` parameter itself) that some latch changes, plus a constant 0 <= c < 2^20
# (a multiple of 8 when tagged), else nil.
def xa_air_opt_lv_u_xside(a, h, fx):
    op = xa_air_opt_loop_def_op(a, fx)
    aa = (xa_air_opt_loop_def_args(a, fx) if al_equal(op, "l.add") else None)
    c0 = (xa_air_opt_loop_imm(nth(1, aa)) if al_num_eq(xa_list_len(aa), 2) else None)
    c1 = (xa_air_opt_loop_imm(nth(0, aa)) if al_num_eq(xa_list_len(aa), 2) else None)
    xc = (cons(nth(0, aa), c0) if numberp(c0) else (cons(nth(1, aa), c1) if numberp(c1) else cons(a, 0)))
    x = head(xc)
    hps = xa_air_blk_params(al_vec_ref(fx[0], h))
    xop = xa_air_opt_loop_def_op(x, fx)
    pv = (None if (not al_truthy(xa_air_opt_licm_var_p(x))) else (head(xa_air_opt_loop_def_args(x, fx)) if al_equal(xop, "l.val.bits") else x))
    k = (xa_air_opt_loop_param_idx(hps, nth(1, pv), 0) if al_truthy(xa_air_opt_licm_var_p(pv)) else -1)
    pty = (None if (k < 0) else nth(1, nth(k, hps)))
    tagged = (
        (xa_air_opt_licm_tag_p(nth(2, nth(k, hps)), "fix") if al_equal(xop, "l.val.bits") else None)
        if al_equal(pty, "val")
        else None
    )
    c = tail(xc)
    if ((k >= 0) and
        (c >= 0) and
        (c < 1048576) and
        (al_truthy(tagged) or (al_equal(pty, "i64") and (not al_equal(xop, "l.val.bits")))) and
        ((not al_truthy(tagged)) or al_num_eq((c & 7), 0)) and
        (not al_truthy(xa_air_opt_loop_all_latches_inv_p(
            fx[6].get(h),
            xa_air_blk_name(al_vec_ref(fx[0], h)),
            nth(1, pv),
            k,
            fx[0]
        )))):
        return [k, nth(1, pv), tagged, c, x]
    else:
        return None

# Guard of a two-latch header `h`: #(t-ref e-ref pidx pname tagged c rel l-opnd x-opnd) where the main arm T runs
# while `X + c REL L` (REL 'lt or 'le) holds and E is the remainder arm, or nil.
def xa_air_opt_lv_u_guard(h, fx):
    term = xa_air_blk_term(al_vec_ref(fx[0], h))
    args = (None if (term is None) else xa_air_term_args(term))
    ok = (
        (
            (
                (
                    (
                        (
                            al_equal(xa_air_opt_loop_dblk(nth(1, nth(0, args)), fx), h)
                            if al_truthy(xa_air_opt_loop_ref_p(nth(2, args)))
                            else None
                        )
                        if al_truthy(xa_air_opt_loop_ref_p(nth(1, args)))
                        else None
                    )
                    if al_truthy(xa_air_opt_licm_var_p(nth(0, args)))
                    else None
                )
                if al_num_eq(xa_list_len(args), 3)
                else None
            )
            if al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "br")
            else None
        )
        if (not (term is None))
        else None
    )
    cop = (xa_air_opt_loop_def_op(nth(0, args), fx) if al_truthy(ok) else None)
    ca = (xa_air_opt_loop_def_args(nth(0, args), fx) if al_truthy(ok) else None)
    s0 = (xa_air_opt_lv_u_xside(nth(0, ca), h, fx) if al_num_eq(xa_list_len(ca), 2) else None)
    s1 = (
        xa_air_opt_lv_u_xside(nth(1, ca), h, fx)
        if ((s0 is None) and al_num_eq(xa_list_len(ca), 2))
        else None
    )
    rl = (xa_air_opt_lv_u_rel(cop, None) if (not (s0 is None)) else (xa_air_opt_lv_u_rel(cop, True) if (not (s1 is None)) else None))
    xs = (s1 if (s0 is None) else s0)
    if (rl is None):
        return None
    else:
        return [
            nth((1 if al_truthy(tail(rl)) else 2), args),
            nth((2 if al_truthy(tail(rl)) else 1), args),
            nth(0, xs),
            nth(1, xs),
            nth(2, xs),
            nth(3, xs),
            head(rl),
            (nth(0, ca) if (s0 is None) else nth(1, ca)),
            nth(4, xs)
        ]

# True when no block of `bids` other than `h` lies in the block-id map `other`.
def xa_air_opt_lv_u_disj_p(bids, h: int, other):
    if (bids is None):
        return True
    elif ((not al_num_eq(head(bids), h)) and (head(bids) in other)):
        return None
    else:
        return xa_air_opt_lv_u_disj_p(tail(bids), h, other)

# Virtual canonical loop #(h body bids latch pre hname la pa) of the main arm of two-latch header `h` with guard `g`
# (la: the main latch's raw edge arguments until the hot-path walk resolves them): body is `h` plus the blocks that
# reach the main latch, which must miss E, share no block but `h` with the remainder arm's body, enter T from `h`
# only and head no other loop. Returns 'entry for an entry-block header without a preheader, or nil.
def xa_air_opt_lv_u_rec(h, g, fx):
    blocks = fx[0]
    preds_m = fx[3]
    latches = fx[6].get(h)
    ti = fx[1].get(nth(1, g[0]))
    ei = fx[1].get(nth(1, g[1]))
    two = (
        pairp(latches) and
        (
            pairp(tail(latches)) and
            (al_bool((tail(tail(latches)) is None)) and (numberp(ti) and numberp(ei)))
        )
    )
    b1 = (
        xa_air_opt_licm_body_wl([head(latches)], map_put({}, h, True), preds_m, fx[7])
        if al_truthy(two)
        else None
    )
    b2 = (
        xa_air_opt_licm_body_wl([nth(1, latches)], map_put({}, h, True), preds_m, fx[7])
        if al_truthy(two)
        else None
    )
    m1 = (
        (
            al_bool((ti in b1)) and
            (al_bool((not (ei in b1))) and (al_bool((ei in b2)) and al_bool((not (ti in b2)))))
        )
        if al_truthy(two)
        else None
    )
    m2 = (
        (
            al_bool((ti in b2)) and
            (al_bool((not (ei in b2))) and (al_bool((ei in b1)) and al_bool((not (ti in b1)))))
        )
        if al_truthy(two)
        else None
    )
    bm = (b1 if al_truthy(m1) else (b2 if al_truthy(m2) else None))
    bo = (b2 if al_truthy(m1) else b1)
    bids = (None if (bm is None) else xa_air_opt_licm_body_order(fx[4], bm, None))
    outs = (
        None
        if (bm is None)
        else xa_air_opt_licm_outside_preds(xa_air_opt_licm_outside_preds(preds_m.get(h), bm, None), bo, None)
    )
    pre = (None if (bm is None) else ((sym("entry") if (outs is None) else None) if al_num_eq(h, 0) else (head(outs) if (pairp(outs) and (tail(outs) is None)) else None)))
    lat = (head(latches) if al_truthy(m1) else nth(1, latches))
    hname = xa_air_blk_name(al_vec_ref(blocks, h))
    if ((pre is None) or
        (xa_list_len(bids) > 96) or
        (not al_truthy(xa_air_opt_lv_u_disj_p(bids, h, bo))) or
        (not al_equal(preds_m.get(ti), [h])) or
        al_truthy(xa_air_opt_loop_nested_p(bids, h, fx[6]))):
        return None
    elif al_eq(pre, sym("entry")):
        return sym("entry")
    else:
        la = xa_air_opt_loop_edge_args(al_vec_ref(blocks, lat), hname)
        pa = xa_air_opt_loop_edge_args(al_vec_ref(blocks, pre), hname)
        if (al_eq(la, sym("no")) or al_eq(pa, sym("no"))):
            return None
        else:
            return [h, bm, bids, lat, pre, hname, la, pa]

# IV record #(pidx pname pval x l step t-ref e-ref 'add nil nil nil k span) of a two-latch main arm, whose latch must
# pass `X + step` for the IV; k = max(step, c, or c + one unit for 'lt) is the distance the vector guard `X <= L - k`
# keeps below L, so every vector iteration satisfies the original guard, and span (0 here) the extra IV distance a
# vector iteration covers beyond X. Else nil.
def xa_air_opt_lv_u_iv(lp, g, fx):
    pidx = g[2]
    pval = g[4]
    d = xa_air_opt_loop_plain_step(nth(pidx, lp[6]), g[3], pval, fx)
    c = g[5]
    kg = (al_wrap((c + (8 if al_truthy(pval) else 1))) if al_eq(g[6], sym("lt")) else c)
    k = (d if (numberp(d) and (d > kg)) else kg)
    if numberp(d):
        return [pidx, g[3], pval, g[8], g[7], d, g[0], g[1], sym("add"), None, None, None, k, 0]
    else:
        return None

# Operand `a` resolved through the hot-path block-parameter bindings `pb`.
def xa_air_opt_lv_u_res(a, pb, d: int):
    if (al_truthy(xa_air_opt_licm_var_p(a)) and (nth(1, a) in pb) and (d < 64)):
        return xa_air_opt_lv_u_res(pb.get(nth(1, a)), pb, al_wrap((d + 1)))
    else:
        return a

# True when `(l.load (type i64) V (i off))` reads the immutable length word of the packed vector (off 3) or string
# (off 6) that V names through the hot-path bindings.
def xa_air_opt_lv_u_lenld_p(args, pb, fx):
    return (
        (
            (
                (
                    (
                        lambda v:
                            (
                                lambda f:
                                    (
                                        lambda off:
                                            al_or(
                                                (xa_air_opt_licm_pvec_kind_p(f) if al_equal(off, 3) else None),
                                                lambda: (xa_air_opt_loop_kind_p(f, "string") if al_equal(off, 6) else None)
                                            )
                                    )(xa_air_opt_loop_imm(nth(2, args)))
                            )((xa_air_opt_licm_facts_of(nth(1, v), fx[2]) if al_truthy(xa_air_opt_licm_var_p(v)) else None))
                    )(xa_air_opt_lv_u_res(nth(1, args), pb, 0))
                    if al_equal(str(nth(1, nth(0, args))), "i64")
                    else None
                )
                if al_eq(head(nth(0, args)), sym("imm-type"))
                else None
            )
            if pairp(nth(0, args))
            else None
        )
        if al_num_eq(xa_list_len(args), 3)
        else None
    )

# Walk class of a main-arm instruction: 'emit (pure op, comparison or length word), 'ld (`l.loadx`), 'st (`l.storex`
# of a raw element), 'wr (`rt_w1d_vec_writable` probe), 'sb (sandbox TC read), or nil (calls, allocations and other
# memory or region ops end the walk).
def xa_air_opt_lv_u_class(ins, pb, fx):
    op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    if (al_eq(xa_air_opt_licm_op_class(op), sym("pure")) and (not al_equal(op, "l.sym.addr"))):
        return sym("emit")
    elif al_truthy(xa_air_opt_lv_cmp_op_p(op)):
        return sym("emit")
    elif al_equal(op, "l.load"):
        if al_truthy(xa_air_opt_lv_u_lenld_p(args, pb, fx)):
            return sym("emit")
        else:
            return None
    elif al_equal(op, "l.loadx"):
        return sym("ld")
    elif al_equal(op, "l.storex"):
        if (al_num_eq(xa_list_len(args), 6) and
            pairp(nth(0, args)) and
            al_eq(head(nth(0, args)), sym("imm-type")) and
            al_truthy(xa_air_opt_licm_str_in_p(str(nth(1, nth(0, args))), ["f64", "i64", "i32", "i16", "i8", "f32"]))):
            return sym("st")
        else:
            return None
    elif (al_equal(op, "call.rt") and al_equal(xa_air_v_callee_name(args), "rt_w1d_vec_writable")):
        return sym("wr")
    elif al_truthy(xa_air_opt_licm_sandbox_tc_p(op, args)):
        return sym("sb")
    else:
        return None

# Walk state #(env pb items lds sts chks taken n la lar) with field `i` replaced by `v`.
def xa_air_opt_lv_u_ws(ws, i: int, v):
    return [
        (v if al_num_eq(i, 0) else ws[0]),
        (v if al_num_eq(i, 1) else ws[1]),
        (v if al_num_eq(i, 2) else ws[2]),
        (v if al_num_eq(i, 3) else ws[3]),
        (v if al_num_eq(i, 4) else ws[4]),
        (v if al_num_eq(i, 5) else ws[5]),
        (v if al_num_eq(i, 6) else ws[6]),
        (v if al_num_eq(i, 7) else ws[7]),
        (v if al_num_eq(i, 8) else ws[8]),
        (v if al_num_eq(i, 9) else ws[9])
    ]

# Appends main-arm instruction `ins` of class `cls` to the walk state: renamed into the trace items as `(cls . inst)`
# (loads and stores also recorded by position), or dropped with its result bound to a passing constant ('wr -> 1,
# 'sb -> 0).
def xa_air_opt_lv_u_inst(ins, cls, ws, fx):
    ds = xa_air_inst_dsts(ins)
    if (al_eq(cls, sym("wr")) or al_eq(cls, sym("sb"))):
        if (pairp(ds) and (tail(ds) is None)):
            return xa_air_opt_lv_u_ws(ws, 0, map_put(ws[0], nth(0, head(ds)), [sym("imm-i"), (1 if al_eq(cls, sym("wr")) else 0)]))
        else:
            return None
    else:
        r = xa_air_opt_loop_name_vals(ds, fx, ws[0], ws[6])
        si = xa_air_opt_subst_inst(ins, ws[0])
        ni = xa_air_mk_inst(
            xa_air_opt_loop_ren_ds(xa_air_inst_dsts(si), head(r), None),
            xa_air_inst_op(si),
            xa_air_inst_args(si),
            xa_air_inst_facts(si),
            xa_air_inst_src(si),
            xa_air_inst_attrs(si)
        )
        pos = ws[7]
        return [
            head(r),
            ws[1],
            cons(cons(cls, ni), ws[2]),
            (
                map_put(ws[3], nth(0, head(ds)), cons(pos, ins))
                if (al_eq(cls, sym("ld")) and pairp(ds))
                else ws[3]
            ),
            (cons(cons(pos, ins), ws[4]) if al_eq(cls, sym("st")) else ws[4]),
            ws[5],
            tail(r),
            al_wrap((pos + 1)),
            ws[8],
            ws[9]
        ]

# Appends the instructions insts[i..n) of one hot-path block to the walk state: returns it or nil.
def xa_air_opt_lv_u_insts(insts, i: int, n: int, ws, fx):
    if (i >= n):
        return ws
    else:
        ins = al_vec_ref(insts, i)
        cls = xa_air_opt_lv_u_class(ins, ws[1], fx)
        w1 = (None if (cls is None) else xa_air_opt_lv_u_inst(ins, cls, ws, fx))
        if (w1 is None):
            return None
        else:
            return xa_air_opt_lv_u_insts(insts, al_wrap((i + 1)), n, w1, fx)

# Byte width of a supported SLP vector element type (`f64`/`i64` = 8, `f32`/`i32` = 4, `i8` = 1), else 0.
# local
def xa_air_opt_lv_eb(ety):
    if (al_equal(ety, "f64") or al_equal(ety, "i64")):
        return 8
    elif (al_equal(ety, "f32") or al_equal(ety, "i32")):
        return 4
    elif al_equal(ety, "i8"):
        return 1
    else:
        return 0

# 128-bit lane count of a supported SLP vector element type (`f64`/`i64` = 2, `f32`/`i32` = 4, `i8` = 16), else 0.
# local
def xa_air_opt_lv_vf(ety):
    if (al_equal(ety, "f64") or al_equal(ety, "i64")):
        return 2
    elif (al_equal(ety, "f32") or al_equal(ety, "i32")):
        return 4
    elif al_equal(ety, "i8"):
        return 16
    else:
        return 0

# Map of `pwfc-<name>` proven-writable flag header parameter names of header block `hblk`.
# local
def xa_air_opt_lv_u_pwf_map(hps, attrs, m):
    if (hps is None):
        return m
    elif al_truthy(xa_air_opt_licm_tag_p(attrs, ("pwfc-" + nth(0, head(hps))))):
        return xa_air_opt_lv_u_pwf_map(tail(hps), attrs, map_put(m, nth(0, head(hps)), True))
    else:
        return xa_air_opt_lv_u_pwf_map(tail(hps), attrs, m)

# True when block `bid` is a pure check-only PWF slow-check chain (`sandbox != 2` / `rt_w1d_vec_writable`, cold fail)
# joining directly into `fnm` within `steps` blocks (no loads or stores).
# local
def xa_air_opt_lv_u_pwf_ok_p(bid: int, fnm, pb, fx, steps: int):
    if (steps <= 0):
        return None
    else:
        blk = al_vec_ref(fx[0], bid)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        args = (None if (term is None) else xa_air_term_args(term))
        if (not ((xa_air_blk_params(blk) is None) and
            (not al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(blk), "cold"))) and
            al_truthy(xa_air_opt_lv_u_pwf_insts_p(insts, 0, al_len(insts), pb, fx)) and
            (not (term is None)) and
            al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "br") and
            al_num_eq(xa_list_len(args), 3) and
            al_truthy(xa_air_opt_licm_var_p(nth(0, args))) and
            al_truthy(xa_air_opt_loop_ref_p(nth(1, args))) and
            (nth(2, nth(1, args)) is None) and
            al_truthy(xa_air_opt_loop_ref_p(nth(2, args))))):
            return None
        else:
            fi = fx[1].get(nth(1, nth(2, args)))
            ck = xa_air_opt_lv_u_chk(nth(0, args), pb, fx)
            tnm = nth(1, nth(1, args))
            if (not (numberp(fi) and
                al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(fx[0], fi)), "cold")) and
                pairp(ck) and
                (al_eq(head(ck), sym("s")) or al_eq(head(ck), sym("w"))))):
                return None
            elif al_equal(tnm, fnm):
                return True
            else:
                ti = fx[1].get(tnm)
                return (xa_air_opt_lv_u_pwf_ok_p(ti, fnm, pb, fx, al_wrap((steps - 1))) if numberp(ti) else None)

# True when every instruction in `insts[i..n)` of a PWF check block is pure, sandbox load, or writability probe.
# local
def xa_air_opt_lv_u_pwf_insts_p(insts, i: int, n: int, pb, fx):
    if (i >= n):
        return True
    else:
        cls = xa_air_opt_lv_u_class(al_vec_ref(insts, i), pb, fx)
        if (al_eq(cls, sym("emit")) or al_eq(cls, sym("wr")) or al_eq(cls, sym("sb"))):
            return xa_air_opt_lv_u_pwf_insts_p(insts, al_wrap((i + 1)), n, pb, fx)
        else:
            return None

# Check record of hot-path branch condition `c`: ('b I N) for `(l.ult I N)`, ('w D) for `(l.ne W 0)` with W the
# `rt_w1d_vec_writable` probe of `D - 5` raw bits, ('s) for `(l.ne S 2)` with S the sandbox TC slot, ('r32-lo X) /
# ('r32-hi X) / ('r8 X) for packed setter value-range guards, or nil.
def xa_air_opt_lv_u_chk(c, pb, fx):
    cop = xa_air_opt_loop_def_op(c, fx)
    ca = xa_air_opt_loop_def_args(c, fx)
    c0 = (nth(0, ca) if al_num_eq(xa_list_len(ca), 2) else None)
    w = (xa_air_opt_loop_def(nth(1, c0), fx) if al_truthy(xa_air_opt_licm_var_p(c0)) else None)
    wop = ("" if (w is None) else xa_air_opt_licm_opstr(xa_air_inst_op(w)))
    wa = (None if (w is None) else xa_air_inst_args(w))
    if (not al_num_eq(xa_list_len(ca), 2)):
        return None
    elif al_equal(cop, "l.ult"):
        return [sym("b"), nth(0, ca), nth(1, ca)]
    elif (al_equal(cop, "l.ge") and al_equal(nth(1, ca), [sym("imm-i"), -2147483648])):
        return [sym("r32-lo"), xa_air_opt_lv_u_res(nth(0, ca), pb, 0)]
    elif (al_equal(cop, "l.le") and al_equal(nth(1, ca), [sym("imm-i"), 2147483647])):
        return [sym("r32-hi"), xa_air_opt_lv_u_res(nth(0, ca), pb, 0)]
    elif (al_equal(cop, "l.ule") and al_equal(nth(1, ca), [sym("imm-i"), 255])):
        return [sym("r8"), xa_air_opt_lv_u_res(nth(0, ca), pb, 0)]
    elif (not al_equal(cop, "l.ne")):
        return None
    elif (al_equal(nth(1, ca), [sym("imm-i"), 0]) and
        al_equal(wop, "call.rt") and
        al_equal(xa_air_v_callee_name(wa), "rt_w1d_vec_writable") and
        al_num_eq(xa_list_len(wa), 2) and
        al_equal(xa_air_opt_loop_def_op(nth(1, wa), fx), "l.sub") and
        al_equal(nth(1, xa_air_opt_loop_def_args(nth(1, wa), fx)), [sym("imm-i"), 5]) and
        al_equal(xa_air_opt_loop_def_op(nth(0, xa_air_opt_loop_def_args(nth(1, wa), fx)), fx), "l.val.bits")):
        return [
            sym("w"),
            xa_air_opt_lv_u_res(head(xa_air_opt_loop_def_args(nth(0, xa_air_opt_loop_def_args(nth(1, wa), fx)), fx)), pb, 0)
        ]
    elif (al_equal(nth(1, ca), [sym("imm-i"), 2]) and
        (not (w is None)) and
        al_truthy(xa_air_opt_licm_sandbox_tc_p(wop, wa))):
        return [sym("s")]
    else:
        return None

# Hot-path successor of main-arm block `blk`: (ref . check) with check nil for a `jump` or a PWF `pwf == 0` guard
# (following the check chain so `chks` records its sandbox/writability probes), or the check record of a `br` whose
# false arm is a cold block (xa-air-opt-lv-u-chk); nil for any other terminator.
def xa_air_opt_lv_u_next(blk, pb, pwfm, fx):
    term = xa_air_blk_term(blk)
    op = ("" if (term is None) else xa_air_opt_licm_opstr(xa_air_term_op(term)))
    args = (None if (term is None) else xa_air_term_args(term))
    if (al_equal(op, "jump") and
        al_num_eq(xa_list_len(args), 1) and
        al_truthy(xa_air_opt_loop_ref_p(head(args)))):
        return cons(head(args), None)
    elif (not (al_equal(op, "br") and
        al_num_eq(xa_list_len(args), 3) and
        al_truthy(xa_air_opt_licm_var_p(nth(0, args))) and
        al_truthy(xa_air_opt_loop_ref_p(nth(1, args))) and
        al_truthy(xa_air_opt_loop_ref_p(nth(2, args))))):
        return None
    else:
        fi = fx[1].get(nth(1, nth(2, args)))
        ck = xa_air_opt_lv_u_chk(nth(0, args), pb, fx)
        if (numberp(fi) and
            (not (ck is None)) and
            al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(fx[0], fi)), "cold"))):
            return cons(nth(1, args), ck)
        elif ((al_len(pwfm) > 0) and
            (nth(2, nth(1, args)) is None) and
            (nth(2, nth(2, args)) is None) and
            al_equal(xa_air_opt_loop_def_op(nth(0, args), fx), "l.eq") and
            al_truthy((
                lambda ea:
                    (
                        (
                            (
                                lambda rv:
                                    (al_bool((nth(1, rv) in pwfm)) if al_truthy(xa_air_opt_licm_var_p(rv)) else None)
                            )(xa_air_opt_lv_u_res(nth(0, ea), pb, 0))
                            if al_equal(nth(1, ea), [sym("imm-i"), 0])
                            else None
                        )
                        if al_num_eq(xa_list_len(ea), 2)
                        else None
                    )
            )(xa_air_opt_loop_def_args(nth(0, args), fx)))):
            ti = fx[1].get(nth(1, nth(1, args)))
            if (numberp(ti) and al_truthy(xa_air_opt_lv_u_pwf_ok_p(ti, nth(1, nth(2, args)), pb, fx, 2))):
                return cons(nth(1, args), None)
            else:
                return None
        else:
            return None

# Binds hot-path block parameters `ps` to edge arguments `as`, resolved through the bindings, in both the binding map
# and the rename environment: returns the state or nil on an arity mismatch.
def xa_air_opt_lv_u_bind(ps, as_, ws):
    if ((ps is None) and (as_ is None)):
        return ws
    elif ((ps is None) or (as_ is None)):
        return None
    else:
        ra = xa_air_opt_lv_u_res(head(as_), ws[1], 0)
        pn = nth(0, head(ps))
        return xa_air_opt_lv_u_bind(tail(ps), tail(as_), xa_air_opt_lv_u_ws(xa_air_opt_lv_u_ws(ws, 0, map_put(ws[0], pn, xa_air_opt_subst_op(ra, ws[0]))), 1, map_put(ws[1], pn, ra)))

# Resolved (through the bindings) or renamed (through the environment) forms of the operands `as`.
def xa_air_opt_lv_u_args(as_, ws, ren, acc):
    if (as_ is None):
        return reverse(acc)
    else:
        ra = xa_air_opt_lv_u_res(head(as_), ws[1], 0)
        return xa_air_opt_lv_u_args(tail(as_), ws, ren, cons((xa_air_opt_subst_op(ra, ws[0]) if al_truthy(ren) else ra), acc))

# Walks the hot path of the main arm from block `b` up to the main latch's jump to the header (at most 160 blocks
# and 400 instructions): returns the final state carrying the resolved and renamed latch arguments, or nil.
def xa_air_opt_lv_u_walk(b: int, ws, lp, pwfm, fx, steps: int):
    if ((steps > 160) or
        (ws[7] > 400) or
        (not (b in lp[1])) or
        al_num_eq(b, lp[0]) or
        al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(fx[0], b)), "cold"))):
        return None
    else:
        blk = al_vec_ref(fx[0], b)
        w1 = xa_air_opt_lv_u_insts(xa_air_blk_insts(blk), 0, al_len(xa_air_blk_insts(blk)), ws, fx)
        nx = (None if (w1 is None) else xa_air_opt_lv_u_next(blk, w1[1], pwfm, fx))
        ref = (None if (nx is None) else head(nx))
        tid = (None if (ref is None) else fx[1].get(nth(1, ref)))
        if (ref is None):
            return None
        elif al_equal(nth(1, ref), lp[5]):
            if (al_num_eq(b, lp[3]) and (tail(nx) is None)):
                return xa_air_opt_lv_u_ws(xa_air_opt_lv_u_ws(w1, 8, xa_air_opt_lv_u_args(nth(2, ref), w1, None, None)), 9, xa_air_opt_lv_u_args(nth(2, ref), w1, True, None))
            else:
                return None
        elif (not numberp(tid)):
            return None
        else:
            w2 = xa_air_opt_lv_u_bind(xa_air_blk_params(al_vec_ref(fx[0], tid)), nth(2, ref), (w1 if (tail(nx) is None) else xa_air_opt_lv_u_ws(w1, 5, cons(tail(nx), w1[5]))))
            if (w2 is None):
                return None
            else:
                return xa_air_opt_lv_u_walk(tid, w2, lp, pwfm, fx, al_wrap((steps + 1)))

# Runs the hot-path walk of the main arm (the header's instructions, then T onwards) with initial rename environment
# `env0` and name map `taken`: returns the final walk state or nil.
def xa_air_opt_lv_u_run(lp, iv, fx, env0, taken):
    hblk = al_vec_ref(fx[0], lp[0])
    pwfm = xa_air_opt_lv_u_pwf_map(xa_air_blk_params(hblk), xa_air_blk_attrs(hblk), {})
    w0 = [env0, {}, None, {}, None, None, taken, 0, None, None]
    w1 = xa_air_opt_lv_u_insts(xa_air_blk_insts(hblk), 0, al_len(xa_air_blk_insts(hblk)), w0, fx)
    tref = iv[6]
    ti = fx[1].get(nth(1, tref))
    w2 = (
        None
        if ((w1 is None) or (not numberp(ti)))
        else xa_air_opt_lv_u_bind(xa_air_blk_params(al_vec_ref(fx[0], ti)), nth(2, tref), w1)
    )
    if (w2 is None):
        return None
    else:
        return xa_air_opt_lv_u_walk(ti, w2, lp, pwfm, fx, 0)

# Count of `pwfc-` header parameters whose resolved latch argument is `(imm-i 1)` (excluding IV `pidx`).
# local
def xa_air_opt_lv_u_pwf_cnt(hps, la, k: int, pidx: int, pwfm, n: int):
    if ((hps is None) or (la is None)):
        return n
    elif ((not al_num_eq(k, pidx)) and
        (nth(0, head(hps)) in pwfm) and
        al_equal(head(la), [sym("imm-i"), 1])):
        return xa_air_opt_lv_u_pwf_cnt(tail(hps), tail(la), al_wrap((k + 1)), pidx, pwfm, al_wrap((n + 1)))
    else:
        return xa_air_opt_lv_u_pwf_cnt(tail(hps), tail(la), al_wrap((k + 1)), pidx, pwfm, n)

# Header-parameter map of the names the resolved main latch arguments `la` pass back unchanged (the IV excluded).
def xa_air_opt_lv_u_hinv(hps, la, k: int, pidx: int, m):
    if ((hps is None) or (la is None)):
        return m
    elif ((not al_num_eq(k, pidx)) and al_equal(head(la), [sym("var"), nth(0, head(hps))])):
        return xa_air_opt_lv_u_hinv(tail(hps), tail(la), al_wrap((k + 1)), pidx, map_put(m, nth(0, head(hps)), True))
    else:
        return xa_air_opt_lv_u_hinv(tail(hps), tail(la), al_wrap((k + 1)), pidx, m)

# Materializes main-arm operand `a` in the dispatch (context #(lp fx am pb ivname tagged hinv)) with the raw IV bits
# `xv` (nil when the IV may not occur): pure ops and length words over invariants are re-emitted, and an op with one
# IV-dependent operand is `l.add`/`l.sub` (flagged `.ovf`), `l.sar` by a constant or `l.shl`/`l.mul` by a small
# constant (flagged `l.mul.ovf`), so between two flag-free endpoints the value is exact and monotone in the IV.
# Results are memoized by name (IV-dependent ones per endpoint, their flags reported once). Returns
# (list opnd ms flags dep) or nil.
def xa_air_opt_lv_ev(a, cx, xv, ms, flags, d: int):
    r = xa_air_opt_lv_u_res(a, cx[3], 0)
    dkey = (
        (nth(1, r) + ("@" + str(xv)))
        if (al_truthy(xa_air_opt_licm_var_p(r)) and (not (xv is None)))
        else ""
    )
    if (not al_truthy(xa_air_opt_licm_var_p(r))):
        return [r, ms, flags, None]
    elif (d > 16):
        return None
    elif (nth(1, r) in ms[2]):
        return [ms[2].get(nth(1, r)), ms, flags, None]
    elif (dkey in ms[2]):
        return [ms[2].get(dkey), ms, flags, True]
    else:
        return xa_air_opt_lv_ev_var(nth(1, r), cx, xv, ms, flags, d)

# Variable case of xa-air-opt-lv-ev: outside values stay, hot-invariant header parameters read the dispatch copies,
# an untagged IV reads `xv`, and main-arm instructions go to xa-air-opt-lv-ev-ins.
def xa_air_opt_lv_ev_var(vn, cx, xv, ms, flags, d: int):
    lp = cx[0]
    fx = cx[1]
    site = xa_air_opt_licm_site(vn, fx[2], fx[0])
    if (site is None):
        return None
    elif (not (nth(0, site) in lp[1])):
        return [[sym("var"), vn], ms, flags, None]
    elif (not (nth(1, site) is None)):
        return xa_air_opt_lv_ev_ins(nth(1, site), cx, xv, ms, flags, d)
    elif (not al_num_eq(nth(0, site), lp[0])):
        return None
    elif al_equal(vn, cx[4]):
        if (al_truthy(cx[5]) or (xv is None)):
            return None
        else:
            return [xv, ms, flags, True]
    elif (vn in cx[6]):
        return [cx[2].get(vn), ms, flags, None]
    else:
        return None

# Instruction case of xa-air-opt-lv-ev (one non-pointer, non-`b1` result).
def xa_air_opt_lv_ev_ins(ins, cx, xv, ms, flags, d: int):
    op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    ds = xa_air_inst_dsts(ins)
    dty = (nth(1, head(ds)) if (pairp(ds) and (tail(ds) is None)) else None)
    if (not (stringp(dty) and (not al_equal(dty, "ptr")) and (not al_equal(dty, "b1")))):
        return None
    elif (al_equal(op, "l.val.bits") and
        al_truthy(cx[5]) and
        al_equal(xa_air_opt_lv_u_res(head(args), cx[3], 0), [sym("var"), cx[4]])):
        if (xv is None):
            return None
        else:
            return [xv, ms, flags, True]
    elif ((al_eq(xa_air_opt_licm_op_class(op), sym("pure")) and (not al_equal(op, "l.sym.addr"))) or
        (al_equal(op, "l.load") and al_truthy(xa_air_opt_lv_u_lenld_p(args, cx[3], cx[1])))):
        r = xa_air_opt_lv_ev_args(args, cx, xv, ms, flags, d, None, 0, 0, -1)
        if (r is None):
            return None
        else:
            return xa_air_opt_lv_ev_op(op, nth(0, head(ds)), dty, nth(0, r), nth(1, r), nth(2, r), nth(3, r), nth(4, r), ("" if (xv is None) else (nth(0, head(ds)) + ("@" + str(xv)))), cx[1])
    else:
        return None

# Materializes an operand list for xa-air-opt-lv-ev: (list ops ms flags ndep dpos), with ndep the number of
# IV-dependent operands and dpos the index of the last one, or nil.
def xa_air_opt_lv_ev_args(args, cx, xv, ms, flags, d: int, acc, k: int, ndep: int, dpos: int):
    if (args is None):
        return [reverse(acc), ms, flags, ndep, dpos]
    else:
        r = xa_air_opt_lv_ev(head(args), cx, xv, ms, flags, al_wrap((d + 1)))
        if (r is None):
            return None
        else:
            return xa_air_opt_lv_ev_args(tail(args), cx, xv, nth(1, r), nth(2, r), d, cons(nth(0, r), acc), al_wrap((k + 1)), (al_wrap((ndep + 1)) if al_truthy(nth(3, r)) else ndep), (k if al_truthy(nth(3, r)) else dpos))

# Small constant factor (|c| in 1..64) of a `l.mul` with its other operand at `dpos`, or 2^s of `l.shl` by 0 <= s <= 6.
def xa_air_opt_lv_ev_factor(op, ops, dpos: int):
    c = xa_air_opt_loop_imm(nth((1 if al_num_eq(dpos, 0) else 0), ops))
    if (not numberp(c)):
        return None
    elif al_equal(op, "l.shl"):
        if (al_num_eq(dpos, 0) and (c >= 0) and (c <= 6)):
            return al_wrap((1 << (c & 63)))
        else:
            return None
    elif al_equal(op, "l.mul"):
        if ((c >= -64) and (c <= 64) and (not al_num_eq(c, 0))):
            return c
        else:
            return None
    else:
        return None

# Emits one evaluated instruction for xa-air-opt-lv-ev: with no IV-dependent operand `op` itself (memoized under
# `dn`); with one, `l.add`/`l.sub` as flagged `.ovf` forms, `l.sar` by a constant as is, and a constant `l.shl`/`l.mul`
# as a flagged `l.mul.ovf` (memoized under the endpoint key `dkey`). Returns (list opnd ms flags dep) or nil.
def xa_air_opt_lv_ev_op(op, dn, dty, ops, ms, flags, ndep: int, dpos: int, dkey, fx):
    fac = (xa_air_opt_lv_ev_factor(op, ops, dpos) if al_num_eq(ndep, 1) else None)
    e = ((lambda e0: [head(e0), None, tail(e0)])(xa_air_opt_loop_emit(ms, dn, dty, op, ops, fx)) if al_num_eq(ndep, 0) else (None if (not (al_num_eq(ndep, 1) and al_equal(dty, "i64"))) else (xa_air_opt_loop_emit2(ms, dn, "i64", "lv_of", "b1", (op + ".ovf"), ops, fx) if (al_equal(op, "l.add") or al_equal(op, "l.sub")) else ((lambda e0: [head(e0), None, tail(e0)])(xa_air_opt_loop_emit(ms, dn, "i64", op, ops, fx)) if (al_equal(op, "l.sar") and al_num_eq(dpos, 0) and numberp(xa_air_opt_loop_imm(nth(1, ops)))) else (xa_air_opt_loop_emit2(
        ms,
        dn,
        "i64",
        "lv_of",
        "b1",
        "l.mul.ovf",
        [nth(dpos, ops), [sym("imm-i"), fac]],
        fx
    ) if numberp(fac) else None)))))
    m2 = (None if (e is None) else nth(2, e))
    if (e is None):
        return None
    else:
        return [
            nth(0, e),
            [m2[0], m2[1], map_put(m2[2], (dn if al_num_eq(ndep, 0) else dkey), nth(0, e))],
            (flags if (nth(1, e) is None) else cons(nth(1, e), flags)),
            al_bool((ndep > 0))
        ]

# One condition `no flag of fs is set` (their zero-extensions or-ed together and compared with 0) added to `conds`:
# returns (conds . ms).
def xa_air_opt_lv_u_noflags(fs, ms, fx, conds):
    if (fs is None):
        return cons(conds, ms)
    else:
        o = xa_air_opt_loop_fold("l.or", fs, ms, fx)
        e = xa_air_opt_loop_emit(tail(o), "lv_nf", "b1", "l.eq", [head(o), [sym("imm-i"), 0]], fx)
        return cons(cons(head(e), conds), tail(e))

# Structural key of main-arm operand `a`: immediates as is, outside values and parameters by name, pure ops and
# length words of the main arm as (op keys...), anything else by name. Equal keys compute equal values (the ops are
# deterministic functions of equal leaves), unlike the normalized forms of xa-air-opt-lv-cn.
def xa_air_opt_lv_sk(a, cx, d: int):
    r = xa_air_opt_lv_u_res(a, cx[3], 0)
    fx = cx[1]
    site = (xa_air_opt_licm_site(nth(1, r), fx[2], fx[0]) if al_truthy(xa_air_opt_licm_var_p(r)) else None)
    ins = (None if ((site is None) or (not (nth(0, site) in cx[0][1]))) else nth(1, site))
    op = ("" if (ins is None) else xa_air_opt_licm_opstr(xa_air_inst_op(ins)))
    if (not al_truthy(xa_air_opt_licm_var_p(r))):
        return r
    elif ((ins is None) or
        (d > 8) or
        (not ((al_eq(xa_air_opt_licm_op_class(op), sym("pure")) and (not al_equal(op, "l.sym.addr"))) or
            (al_equal(op, "l.load") and
                al_truthy(xa_air_opt_lv_u_lenld_p(xa_air_inst_args(ins), cx[3], fx)))))):
        return [sym("n"), nth(1, r)]
    else:
        return cons(op, xa_air_opt_lv_sks(xa_air_inst_args(ins), cx, al_wrap((d + 1)), None))

# Structural keys of an operand list (xa-air-opt-lv-sk).
def xa_air_opt_lv_sks(as_, cx, d: int, acc):
    if (as_ is None):
        return reverse(acc)
    else:
        return xa_air_opt_lv_sks(tail(as_), cx, d, cons(xa_air_opt_lv_sk(head(as_), cx, d), acc))

# Constant `c` when |c| < 2^20, else nil.
def xa_air_opt_lv_small(c):
    if (numberp(c) and (c < 1048576) and (c > -1048576)):
        return c
    else:
        return None

# Group record (key base s c n) of bounds check ('b I N): I is `base + c`, `base - c` (|c| < 2^20) or the plain
# operand base (c = 0), optionally untagged by `(l.sar _ 3)` (s = t); key joins the structural keys of base and N with s.
def xa_air_opt_lv_u_bkey(ck, cx):
    r = xa_air_opt_lv_u_res(nth(1, ck), cx[3], 0)
    fx = cx[1]
    s = (
        al_equal(xa_air_opt_loop_def_op(r, fx), "l.sar") and
        al_equal(nth(1, xa_air_opt_loop_def_args(r, fx)), [sym("imm-i"), 3])
    )
    in_ = xa_air_opt_lv_u_res((head(xa_air_opt_loop_def_args(r, fx)) if al_truthy(s) else r), cx[3], 0)
    op = xa_air_opt_loop_def_op(in_, fx)
    ia = xa_air_opt_loop_def_args(in_, fx)
    c1 = (
        xa_air_opt_lv_small(xa_air_opt_loop_imm(nth(1, ia)))
        if al_num_eq(xa_list_len(ia), 2)
        else None
    )
    c0 = (
        xa_air_opt_lv_small(xa_air_opt_loop_imm(nth(0, ia)))
        if (al_equal(op, "l.add") and al_num_eq(xa_list_len(ia), 2))
        else None
    )
    bc = (cons(nth(0, ia), c1) if (al_equal(op, "l.add") and numberp(c1)) else (cons(nth(0, ia), al_wrap((0 - c1))) if (al_equal(op, "l.sub") and numberp(c1)) else (cons(nth(1, ia), c0) if numberp(c0) else cons(in_, 0))))
    return [
        str([xa_air_opt_lv_sk(head(bc), cx, 0), s, xa_air_opt_lv_sk(nth(2, ck), cx, 0)]),
        head(bc),
        s,
        tail(bc),
        nth(2, ck)
    ]

# Groups the bounds checks of `chks` by key: returns (groups . keys) with groups mapping a key to (base s n cmin cmax)
# and keys in first-seen order.
def xa_air_opt_lv_u_bgroups(chks, cx, gm, keys):
    if (chks is None):
        return cons(gm, keys)
    elif (not al_eq(head(head(chks)), sym("b"))):
        return xa_air_opt_lv_u_bgroups(tail(chks), cx, gm, keys)
    else:
        b = xa_air_opt_lv_u_bkey(head(chks), cx)
        k = nth(0, b)
        c = nth(3, b)
        old = gm.get(k)
        if (old is None):
            return xa_air_opt_lv_u_bgroups(tail(chks), cx, map_put(gm, k, [nth(1, b), nth(2, b), nth(4, b), c, c]), cons(k, keys))
        else:
            return xa_air_opt_lv_u_bgroups(tail(chks), cx, map_put(gm, k, [
                nth(0, old),
                nth(1, old),
                nth(2, old),
                (c if (c < nth(3, old)) else nth(3, old)),
                (c if (c > nth(4, old)) else nth(4, old))
            ]), keys)

# Index `base + c` (a plain wrapping add, as in the trace), untagged when `s`, at IV bits `xv`: returns
# (list opnd ms flags dep) or nil. The base itself is evaluated with flag-checked arithmetic.
def xa_air_opt_lv_u_bidx(base, s, c: int, cx, xv, ms, flags):
    fx = cx[1]
    rb = xa_air_opt_lv_ev(base, cx, xv, ms, flags, 0)
    ra = (rb if ((rb is None) or al_num_eq(c, 0)) else (
        lambda e:
            [head(e), tail(e), nth(2, rb), nth(3, rb)]
    )(xa_air_opt_loop_emit(nth(1, rb), "lv_bc", "i64", "l.add", [nth(0, rb), [sym("imm-i"), c]], fx)))
    if ((ra is None) or (not al_truthy(s))):
        return ra
    else:
        e = xa_air_opt_loop_emit(nth(1, ra), "lv_bs", "i64", "l.sar", [nth(0, ra), [sym("imm-i"), 3]], fx)
        return [head(e), tail(e), nth(2, ra), nth(3, ra)]

# Dispatch conditions of the bounds-check groups `keys` of `gm`, each with N invariant and below 2^58: the group's
# least and greatest offsets c are applied to its base B, which is evaluated with flag-checked arithmetic at IV bits
# `x0` and `xl` (exact and monotone in between). B + c below N (unsigned) at the corners that bound the group (two when
# the IV direction of B is known, all four otherwise) proves every member in range at every IV value in between: a
# wrapped `B + c` (|c| < 2^20) or its untagging would be at least 2^58 as an unsigned value. Returns
# (list conds ms flags) or nil.
def xa_air_opt_lv_u_bconds(keys, gm, cx, x0, xl, ms, conds, flags):
    if (keys is None):
        return [conds, ms, flags]
    else:
        g = gm.get(head(keys))
        fx = cx[1]
        rn = xa_air_opt_lv_ev(nth(2, g), cx, None, ms, flags, 0)
        cb = (
            None
            if ((rn is None) or al_truthy(nth(3, rn)))
            else xa_air_opt_loop_emit(
                nth(1, rn),
                "lv_nb",
                "b1",
                "l.ult",
                [nth(0, rn), [sym("imm-i"), 288230376151711744]],
                fx
            )
        )
        bn = xa_air_opt_lv_cn(nth(0, g), cx, 0)
        dv = (xa_air_opt_lv_dv(head(bn), cx, 8, 0) if pairp(bn) else None)
        l0 = (
            None
            if (cb is None)
            else xa_air_opt_lv_u_bidx(nth(0, g), nth(1, g), nth(3, g), cx, x0, tail(cb), nth(2, rn))
        )
        h0 = (
            None
            if (l0 is None)
            else xa_air_opt_lv_u_bidx(nth(0, g), nth(1, g), nth(4, g), cx, x0, nth(1, l0), nth(2, l0))
        )
        dep = (al_or(nth(3, l0), lambda: nth(3, h0)) if (not (h0 is None)) else None)
        l1 = (
            xa_air_opt_lv_u_bidx(nth(0, g), nth(1, g), nth(3, g), cx, xl, nth(1, h0), nth(2, h0))
            if al_truthy(dep)
            else h0
        )
        h1 = (
            xa_air_opt_lv_u_bidx(nth(0, g), nth(1, g), nth(4, g), cx, xl, nth(1, l1), nth(2, l1))
            if (al_truthy(dep) and (not (l1 is None)))
            else l1
        )
        is_ = (None if (h1 is None) else ([nth(0, l0), nth(0, h0)] if (not al_truthy(dep)) else ([nth(0, l0), nth(0, h1)] if (numberp(dv) and (dv > 0)) else ([nth(0, l1), nth(0, h0)] if (numberp(dv) and (dv < 0)) else [nth(0, l0), nth(0, h0), nth(0, l1), nth(0, h1)]))))
        if (is_ is None):
            return None
        else:
            cs = xa_air_opt_lv_u_ults(is_, nth(0, rn), nth(1, h1), fx, cons(head(cb), conds))
            return xa_air_opt_lv_u_bconds(tail(keys), gm, cx, x0, xl, tail(cs), head(cs), nth(2, h1))

# Conditions `(l.ult i n)` for every index operand of `is` (duplicates skipped): returns (conds . ms).
def xa_air_opt_lv_u_ults(is_, n, ms, fx, conds):
    if (is_ is None):
        return cons(conds, ms)
    elif al_truthy(xa_air_opt_lv_mem_op_p(head(is_), tail(is_))):
        return xa_air_opt_lv_u_ults(tail(is_), n, ms, fx, conds)
    else:
        e = xa_air_opt_loop_emit(ms, "lv_bk", "b1", "l.ult", [head(is_), n], fx)
        return xa_air_opt_lv_u_ults(tail(is_), n, tail(e), fx, cons(head(e), conds))

# One `rt_w1d_vec_writable` probe per stored vector of the 'w checks in `chks` (keyed in `seen`), emitted before any
# raw pointer bits are taken; then one sandbox test when an 's check exists. Returns (conds . ms) or nil.
def xa_air_opt_lv_u_wchks(chks, cx, ms, conds, seen):
    if (chks is None):
        if ("s" in seen):
            fx = cx[1]
            sb = xa_air_opt_loop_emit(
                ms,
                "lv_sb",
                "i64",
                "l.tc.load",
                [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]],
                fx
            )
            cs = xa_air_opt_loop_emit(tail(sb), "lv_ns", "b1", "l.ne", [head(sb), [sym("imm-i"), 2]], fx)
            return cons(cons(head(cs), conds), tail(cs))
        else:
            return cons(conds, ms)
    else:
        ck = head(chks)
        fx = cx[1]
        key = ("w:" + str(nth(1, ck)))
        if al_eq(head(ck), sym("s")):
            return xa_air_opt_lv_u_wchks(tail(chks), cx, ms, conds, map_put(seen, "s", True))
        elif ((not al_eq(head(ck), sym("w"))) or (key in seen)):
            return xa_air_opt_lv_u_wchks(tail(chks), cx, ms, conds, seen)
        else:
            rd = xa_air_opt_lv_ev(nth(1, ck), cx, None, ms, None, 0)
            bits = (
                None
                if ((rd is None) or al_truthy(nth(3, rd)))
                else xa_air_opt_loop_emit(nth(1, rd), "lv_d0", "i64", "l.val.bits", [nth(0, rd)], fx)
            )
            dp = (
                None
                if (bits is None)
                else xa_air_opt_loop_emit(tail(bits), "lv_dp", "i64", "l.sub", [head(bits), [sym("imm-i"), 5]], fx)
            )
            wr = (
                None
                if (dp is None)
                else xa_air_opt_loop_emit(
                    tail(dp),
                    "lv_wr",
                    "i64",
                    "call.rt",
                    [[sym("imm-sym"), "rt_w1d_vec_writable"], head(dp)],
                    fx
                )
            )
            cw = (
                None
                if (wr is None)
                else xa_air_opt_loop_emit(tail(wr), "lv_cw", "b1", "l.ne", [head(wr), [sym("imm-i"), 0]], fx)
            )
            if (cw is None):
                return None
            else:
                return xa_air_opt_lv_u_wchks(tail(chks), cx, tail(cw), cons(head(cw), conds), map_put(seen, key, True))

# Tail-recursive worklist proof that every `(opnd tag-p depth)` item in `wl` stays inside signed `i32` (`is-u8 = nil`)
# or unsigned `u8` (`is-u8 = t`) once each returned `(inv-op . tag-p)` scalar leaf is range-checked: `(t . scs)` or nil.
# local
def xa_air_opt_lv_in_range_p(wl, is_u8, cx, lds, acc):
    if (wl is None):
        return cons(True, acc)
    else:
        it = head(wl)
        r = xa_air_opt_lv_u_res(nth(0, it), cx[3], 0)
        tag_p = nth(1, it)
        d = nth(2, it)
        fx = cx[1]
        ev = (xa_air_opt_lv_ev(r, cx, None, xa_air_opt_loop_ms({}), None, 0) if (d < 10) else None)
        if (d > 10):
            return None
        elif (pairp(ev) and (nth(3, ev) is None)):
            return xa_air_opt_lv_in_range_p(tail(wl), is_u8, cx, lds, cons(cons(r, tag_p), acc))
        elif (not al_truthy(xa_air_opt_licm_var_p(r))):
            return None
        else:
            op = xa_air_opt_loop_def_op(r, fx)
            args = xa_air_opt_loop_def_args(r, fx)
            msk = (2040 if al_truthy(tag_p) else 255)
            if ((not al_truthy(tag_p)) and
                al_equal(op, "l.sar") and
                al_num_eq(xa_list_len(args), 2) and
                al_equal(nth(1, args), [sym("imm-i"), 3])):
                return xa_air_opt_lv_in_range_p(cons([nth(0, args), True, al_wrap((d + 1))], tail(wl)), is_u8, cx, lds, acc)
            elif (al_truthy(tag_p) and
                al_equal(op, "l.shl") and
                al_num_eq(xa_list_len(args), 2) and
                al_equal(nth(1, args), [sym("imm-i"), 3])):
                return xa_air_opt_lv_in_range_p(cons([nth(0, args), None, al_wrap((d + 1))], tail(wl)), is_u8, cx, lds, acc)
            elif (al_truthy(is_u8) and
                al_equal(op, "l.and") and
                al_num_eq(xa_list_len(args), 2) and
                (al_equal(xa_air_opt_loop_imm(nth(1, args)), msk) or
                    al_equal(xa_air_opt_loop_imm(nth(0, args)), msk))):
                return xa_air_opt_lv_in_range_p(tail(wl), is_u8, cx, lds, acc)
            elif ((not al_truthy(tag_p)) and
                al_equal(op, ("l.zext" if al_truthy(is_u8) else "l.sext")) and
                al_num_eq(xa_list_len(args), 2) and
                al_truthy(xa_air_opt_licm_var_p(nth(1, args))) and
                (nth(1, nth(1, args)) in lds) and
                al_equal(str(nth(1, nth(0, xa_air_inst_args(tail(lds.get(nth(1, nth(1, args)))))))), ("i8" if al_truthy(is_u8) else "i32"))):
                return xa_air_opt_lv_in_range_p(tail(wl), is_u8, cx, lds, acc)
            elif ((al_equal(op, "l.xor") or al_equal(op, "l.and") or al_equal(op, "l.or")) and
                al_num_eq(xa_list_len(args), 2)):
                return xa_air_opt_lv_in_range_p(cons(
                    [nth(0, args), tag_p, al_wrap((d + 1))],
                    cons([nth(1, args), tag_p, al_wrap((d + 1))], tail(wl))
                ), is_u8, cx, lds, acc)
            else:
                return None

# Emit D2 range checks for each `(op . tag-p)` scalar leaf of a proven `i32` (`is-u8 = nil`) or `u8` (`is-u8 = t`)
# expression: returns `(conds . ms)` or nil.
# local
def xa_air_opt_lv_u_rsc_chks(scs, is_u8, cx, ms, conds, seen):
    if (scs is None):
        return cons(conds, ms)
    else:
        sc = head(scs)
        key = (("ru8:" if al_truthy(is_u8) else "ri32:") + str(sc))
        fx = cx[1]
        if (key in seen):
            return xa_air_opt_lv_u_rsc_chks(tail(scs), is_u8, cx, ms, conds, seen)
        else:
            ri = xa_air_opt_lv_ev(head(sc), cx, None, ms, None, 0)
            if ((ri is None) or al_truthy(nth(3, ri))):
                return None
            else:
                tag_p = tail(sc)
                tl = (
                    xa_air_opt_loop_emit(nth(1, ri), "lv_tl", "i64", "l.and", [nth(0, ri), [sym("imm-i"), 7]], fx)
                    if al_truthy(tag_p)
                    else None
                )
                ct = (
                    xa_air_opt_loop_emit(tail(tl), "lv_tf", "b1", "l.eq", [head(tl), [sym("imm-i"), 0]], fx)
                    if al_truthy(tag_p)
                    else None
                )
                su = (
                    xa_air_opt_loop_emit(tail(ct), "lv_su", "i64", "l.sar", [nth(0, ri), [sym("imm-i"), 3]], fx)
                    if al_truthy(tag_p)
                    else cons(nth(0, ri), nth(1, ri))
                )
                cs0 = (cons(head(ct), conds) if al_truthy(tag_p) else conds)
                if al_truthy(is_u8):
                    cu = xa_air_opt_loop_emit(tail(su), "lv_r8", "b1", "l.ult", [head(su), [sym("imm-i"), 256]], fx)
                    return xa_air_opt_lv_u_rsc_chks(tail(scs), is_u8, cx, tail(cu), cons(head(cu), cs0), map_put(seen, key, True))
                else:
                    c1 = xa_air_opt_loop_emit(tail(su), "lv_r1", "b1", "l.ge", [head(su), [sym("imm-i"), -2147483648]], fx)
                    c2 = xa_air_opt_loop_emit(tail(c1), "lv_r2", "b1", "l.le", [head(su), [sym("imm-i"), 2147483647]], fx)
                    return xa_air_opt_lv_u_rsc_chks(tail(scs), is_u8, cx, tail(c2), cons(head(c2), cons(head(c1), cs0)), map_put(seen, key, True))

# Hoist or statically discharge every `'r32-lo`/`'r32-hi`/`'r8` value-range check in `chks` (SLP plans only):
# returns `(conds . ms)` or nil.
# local
def xa_air_opt_lv_u_rchks(chks, cx, lds, slp_p, ms, conds, seen):
    if (chks is None):
        return cons(conds, ms)
    else:
        ck = head(chks)
        k = head(ck)
        if (not (al_eq(k, sym("r32-lo")) or al_eq(k, sym("r32-hi")) or al_eq(k, sym("r8")))):
            return xa_air_opt_lv_u_rchks(tail(chks), cx, lds, slp_p, ms, conds, seen)
        elif (not al_truthy(slp_p)):
            return None
        else:
            is_u8 = al_eq(k, sym("r8"))
            pr = xa_air_opt_lv_in_range_p([[nth(1, ck), None, 0]], is_u8, cx, lds, None)
            if (pr is None):
                return None
            else:
                rc = xa_air_opt_lv_u_rsc_chks(tail(pr), is_u8, cx, ms, conds, seen)
                if (rc is None):
                    return None
                else:
                    return xa_air_opt_lv_u_rchks(tail(chks), cx, lds, slp_p, tail(rc), head(rc), seen)

# Hoists every recorded check of a trace into dispatch conditions: writability probes and the sandbox test first,
# then value-range checks (for SLP plans), then the grouped bounds checks with their endpoint overflow flags negated.
# Returns (conds . ms) or nil.
def xa_air_opt_lv_u_hoist(chks, cx, x0, xl, ms, lds, slp_p):
    hw = xa_air_opt_lv_u_wchks(chks, cx, ms, None, {})
    hr = (None if (hw is None) else xa_air_opt_lv_u_rchks(chks, cx, lds, slp_p, tail(hw), head(hw), {}))
    gk = (None if (hr is None) else xa_air_opt_lv_u_bgroups(chks, cx, {}, None))
    hb = (
        None
        if (hr is None)
        else xa_air_opt_lv_u_bconds(reverse(tail(gk)), head(gk), cx, x0, xl, tail(hr), head(hr), None)
    )
    if (hb is None):
        return None
    else:
        return xa_air_opt_lv_u_noflags(nth(2, hb), nth(1, hb), cx[1], nth(0, hb))

# Canonical index form (root . c) of main-arm integer operand `a`, its value being root + c: roots are header
# parameters ('hp n), outside values ('o n), opaque trace values ('v n), raw bits ('bits r), exact untagging ('sar r)
# of a multiple-of-8 root, and sums or differences ('add r r) / ('sub r r); root nil for a constant. Nil on failure.
def xa_air_opt_lv_cn(a, cx, d: int):
    r = xa_air_opt_lv_u_res(a, cx[3], 0)
    if numberp(xa_air_opt_loop_imm(r)):
        return cons(None, xa_air_opt_loop_imm(r))
    elif (not al_truthy(xa_air_opt_licm_var_p(r))):
        return None
    elif (d > 12):
        return cons([sym("v"), nth(1, r)], 0)
    else:
        return xa_air_opt_lv_cn_var(nth(1, r), cx, d)

# Variable case of xa-air-opt-lv-cn.
def xa_air_opt_lv_cn_var(vn, cx, d: int):
    fx = cx[1]
    site = xa_air_opt_licm_site(vn, fx[2], fx[0])
    ins = (None if (site is None) else nth(1, site))
    op = ("" if (ins is None) else xa_air_opt_licm_opstr(xa_air_inst_op(ins)))
    args = (None if (ins is None) else xa_air_inst_args(ins))
    two = al_bool(al_num_eq(xa_list_len(args), 2))
    if (site is None):
        return None
    elif (not (nth(0, site) in cx[0][1])):
        return cons([sym("o"), vn], 0)
    elif (ins is None):
        return cons([sym("hp"), vn], 0)
    elif (al_truthy(two) and al_equal(op, "l.add")):
        return xa_air_opt_lv_cn_comb(xa_air_opt_lv_cn(nth(0, args), cx, al_wrap((d + 1))), xa_air_opt_lv_cn(nth(1, args), cx, al_wrap((d + 1))), 1)
    elif (al_truthy(two) and al_equal(op, "l.sub")):
        return xa_air_opt_lv_cn_comb(xa_air_opt_lv_cn(nth(0, args), cx, al_wrap((d + 1))), xa_air_opt_lv_cn(nth(1, args), cx, al_wrap((d + 1))), -1)
    elif (al_truthy(two) and al_equal(op, "l.sar") and al_equal(xa_air_opt_loop_imm(nth(1, args)), 3)):
        return xa_air_opt_lv_cn_sar(xa_air_opt_lv_cn(nth(0, args), cx, al_wrap((d + 1))), cx)
    elif (al_equal(op, "l.val.bits") and pairp(args)):
        x = xa_air_opt_lv_cn(head(args), cx, al_wrap((d + 1)))
        if (pairp(x) and (not (head(x) is None)) and al_num_eq(tail(x), 0)):
            return cons([sym("bits"), head(x)], 0)
        else:
            return cons([sym("v"), vn], 0)
    else:
        return cons([sym("v"), vn], 0)

# Sum (sgn 1) or difference (sgn -1) of two canonical index forms, or nil.
def xa_air_opt_lv_cn_comb(x, y, sgn: int):
    if ((x is None) or (y is None)):
        return None
    elif (head(y) is None):
        return cons(head(x), al_wrap((tail(x) + al_wrap((sgn * tail(y))))))
    elif ((head(x) is None) and al_num_eq(sgn, 1)):
        return cons(head(y), al_wrap((tail(x) + tail(y))))
    else:
        return cons(
            [(sym("add") if al_num_eq(sgn, 1) else sym("sub")), head(x), head(y)],
            al_wrap((tail(x) + al_wrap((sgn * tail(y)))))
        )

# Split of an untagging `(l.sar x 3)` of a canonical form: (('sar r) . c/8) when c is a multiple of 8, since
# floor((r + 8k) / 8) = floor(r / 8) + k for the overflow-free indices the dispatch proves; else an opaque root.
def xa_air_opt_lv_cn_sar(x, cx):
    if (x is None):
        return None
    elif al_num_eq((tail(x) & 7), 0):
        return cons((None if (head(x) is None) else [sym("sar"), head(x)]), al_wrap((tail(x) // 8)))
    else:
        return cons([sym("sar3"), head(x), tail(x)], 0)

# True when every root of the worklist `wl` is a multiple of 8: raw bits of a `fix` value, or sums and differences.
def xa_air_opt_lv_m8_p(wl, cx):
    if (wl is None):
        return True
    else:
        r = head(wl)
        if (r is None):
            return xa_air_opt_lv_m8_p(tail(wl), cx)
        elif (al_eq(head(r), sym("add")) or al_eq(head(r), sym("sub"))):
            return xa_air_opt_lv_m8_p(cons(nth(1, r), cons(nth(2, r), tail(wl))), cx)
        elif (al_eq(head(r), sym("bits")) and
            pairp(nth(1, r)) and
            (al_eq(head(nth(1, r)), sym("hp")) or al_eq(head(nth(1, r)), sym("o"))) and
            al_truthy(xa_air_opt_licm_tag_p(xa_air_opt_licm_facts_of(nth(1, nth(1, r)), cx[1][2]), "fix"))):
            return xa_air_opt_lv_m8_p(tail(wl), cx)
        else:
            return None

# Byte position (root . c) of an `l.loadx`/`l.storex` address `base + idx * sc` relative to its base: the index's
# canonical form for sc = 1, four times it for sc = 4, and eight times it for sc = 8 (`8 * (r >> 3)` folds to r when r
# is a multiple of 8).
def xa_air_opt_lv_bpos(idx, sc: int, cx):
    x = xa_air_opt_lv_cn(idx, cx, 0)
    if (x is None):
        return None
    elif al_num_eq(sc, 1):
        return x
    elif al_num_eq(sc, 4):
        if (head(x) is None):
            return cons(None, al_wrap((4 * tail(x))))
        else:
            return cons([sym("x4"), head(x)], al_wrap((4 * tail(x))))
    elif (not al_num_eq(sc, 8)):
        return None
    elif (head(x) is None):
        return cons(None, al_wrap((8 * tail(x))))
    elif (al_eq(head(head(x)), sym("sar")) and al_truthy(xa_air_opt_lv_m8_p([nth(1, head(x))], cx))):
        return cons(nth(1, head(x)), al_wrap((8 * tail(x))))
    else:
        return cons([sym("x8"), head(x)], al_wrap((8 * tail(x))))

# Fields (ety vterm root cb sc off val idx) of a raw packed-vector `l.loadx`/`l.storex` (`f64`, `i64`, `f32`, `i32`,
# or `i8`; `val` nil for a load) whose vector operand is a loop-invariant `val` (a hot-invariant header parameter or an
# outside value; never a raw `ptr`, which the dispatch could not untag or probe): cb is the constant part of its byte
# position plus the displacement and idx its resolved index operand. Else nil.
def xa_air_opt_lv_mem(ins, cx):
    args = xa_air_inst_args(ins)
    st = al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "l.storex")
    ok = al_bool(al_num_eq(xa_list_len(args), (6 if al_truthy(st) else 5)))
    ety = (
        str(nth(1, nth(0, args)))
        if (al_truthy(ok) and pairp(nth(0, args)) and al_eq(head(nth(0, args)), sym("imm-type")))
        else ""
    )
    eb = xa_air_opt_lv_eb(ety)
    vt = (xa_air_opt_lv_cn(nth(1, args), cx, 0) if (al_truthy(ok) and (eb > 0)) else None)
    sc = (xa_air_opt_loop_imm(nth(3, args)) if (al_truthy(ok) and (eb > 0)) else None)
    off = (xa_air_opt_loop_imm(nth(4, args)) if (al_truthy(ok) and (eb > 0)) else None)
    sc_ok = (
        numberp(sc) and
        (al_bool(al_num_eq(sc, eb)) or (al_bool(al_num_eq(eb, 8)) and al_bool(al_num_eq(sc, 1))))
    )
    bp = (xa_air_opt_lv_bpos(nth(2, args), sc, cx) if al_truthy(sc_ok) else None)
    if ((eb > 0) and
        pairp(vt) and
        pairp(head(vt)) and
        al_num_eq(tail(vt), 0) and
        (al_eq(head(head(vt)), sym("o")) or
            (al_eq(head(head(vt)), sym("hp")) and (nth(1, head(vt)) in cx[6]))) and
        al_equal(xa_air_opt_licm_type_of(nth(1, head(vt)), cx[1][2]), "val") and
        pairp(bp) and
        numberp(off)):
        return [
            ety,
            head(vt),
            head(bp),
            al_wrap((tail(bp) + off)),
            sc,
            off,
            (nth(5, args) if al_truthy(st) else None),
            xa_air_opt_lv_u_res(nth(2, args), cx[3], 0)
        ]
    else:
        return None

# Build an `'l` trace-load leaf `(list 'l vterm root cb sc off pos idx load-nm)` for load variable `lnm` of type `ety`,
# or nil if `lnm` is not a matching trace load.
# local
def xa_air_opt_lv_vt_ld(lnm, cx, ety, lds):
    if (not (lnm in lds)):
        return None
    else:
        m = xa_air_opt_lv_mem(tail(lds.get(lnm)), cx)
        if (pairp(m) and al_equal(nth(0, m), ety)):
            return [
                sym("l"),
                nth(1, m),
                nth(2, m),
                nth(3, m),
                nth(4, m),
                nth(5, m),
                head(lds.get(lnm)),
                nth(7, m),
                lnm
            ]
        else:
            return None

# True when operand `r` is IV-free in `cx` (can be materialized in the dispatch block).
# local
def xa_air_opt_lv_vt_inv_p(r, cx):
    e = xa_air_opt_lv_ev(r, cx, None, xa_air_opt_loop_ms({}), None, 0)
    return (pairp(e) and al_bool((nth(3, e) is None)))

# Match one leaf of a widened `f32` op (`l.cvt.f64.f32` of a trace `f32` load, or an IV-free `f64` scalar guarded to
# exact `f32` round-trip in D2): returns `'l` or `('if32 r)` or nil.
# local
def xa_air_opt_lv_vt_f32_leaf(a, cx, lds):
    r = xa_air_opt_lv_u_res(a, cx[3], 0)
    fx = cx[1]
    if (al_truthy(xa_air_opt_licm_var_p(r)) and
        al_equal(xa_air_opt_loop_def_op(r, fx), "l.cvt.f64.f32")):
        la = xa_air_opt_lv_u_res(head(xa_air_opt_loop_def_args(r, fx)), cx[3], 0)
        if al_truthy(xa_air_opt_licm_var_p(la)):
            return xa_air_opt_lv_vt_ld(nth(1, la), cx, "f32", lds)
        else:
            return None
    elif (((not al_truthy(xa_air_opt_licm_var_p(r))) or
            al_equal(xa_air_opt_licm_type_of(nth(1, r), fx[2]), "f64")) and
        al_truthy(xa_air_opt_lv_vt_inv_p(r, cx))):
        return [sym("if32"), r]
    else:
        return None

# Match one operand of an explicit `f32` `l.fma` (raw trace `f32` load or IV-free `f32`): returns `'l`, `('i r)`, or nil.
# local
def xa_air_opt_lv_vt_f32_raw(a, cx, lds):
    r = xa_air_opt_lv_u_res(a, cx[3], 0)
    fx = cx[1]
    if (al_truthy(xa_air_opt_licm_var_p(r)) and (nth(1, r) in lds)):
        return xa_air_opt_lv_vt_ld(nth(1, r), cx, "f32", lds)
    elif (al_truthy(xa_air_opt_licm_var_p(r)) and
        al_equal(xa_air_opt_licm_type_of(nth(1, r), fx[2]), "f32") and
        al_truthy(xa_air_opt_lv_vt_inv_p(r, cx))):
        return [sym("i"), r]
    else:
        return None

# Value tree of a stored `f32` operand `a`: IV-free `f32` fill, direct/widened-narrowed `f32` copy, single widened
# `f64` op (`+`/`-`/`*`/`min`/`max`, zero double-rounding on `f32` leaves), or explicit `f32` `l.fma`.
# local
def xa_air_opt_lv_vt_f32(a, cx, lds):
    r = xa_air_opt_lv_u_res(a, cx[3], 0)
    fx = cx[1]
    ty = (xa_air_opt_licm_type_of(nth(1, r), fx[2]) if al_truthy(xa_air_opt_licm_var_p(r)) else None)
    if (not al_equal(ty, "f32")):
        return None
    elif al_truthy(xa_air_opt_lv_vt_inv_p(r, cx)):
        return [sym("i"), r]
    elif (nth(1, r) in lds):
        return xa_air_opt_lv_vt_ld(nth(1, r), cx, "f32", lds)
    elif (al_equal(xa_air_opt_loop_def_op(r, fx), "l.fma") and
        al_num_eq(xa_list_len(xa_air_opt_loop_def_args(r, fx)), 3)):
        fa = xa_air_opt_loop_def_args(r, fx)
        x = xa_air_opt_lv_vt_f32_raw(nth(0, fa), cx, lds)
        y = (xa_air_opt_lv_vt_f32_raw(nth(1, fa), cx, lds) if al_truthy(x) else None)
        z = (xa_air_opt_lv_vt_f32_raw(nth(2, fa), cx, lds) if al_truthy(y) else None)
        if al_truthy(z):
            return [sym("f"), "v.fma", x, y, z]
        else:
            return None
    elif al_equal(xa_air_opt_loop_def_op(r, fx), "l.cvt.f32.f64"):
        w = xa_air_opt_lv_u_res(head(xa_air_opt_loop_def_args(r, fx)), cx[3], 0)
        wop = (xa_air_opt_loop_def_op(w, fx) if al_truthy(xa_air_opt_licm_var_p(w)) else "")
        wa = (xa_air_opt_loop_def_args(w, fx) if al_truthy(xa_air_opt_licm_var_p(w)) else None)
        if al_equal(wop, "l.cvt.f64.f32"):
            ld = xa_air_opt_lv_u_res(head(wa), cx[3], 0)
            if (al_truthy(xa_air_opt_licm_var_p(ld)) and (nth(1, ld) in lds)):
                ll = xa_air_opt_lv_vt_ld(nth(1, ld), cx, "f32", lds)
                if al_truthy(ll):
                    return [sym("o"), "v.add", ll, [sym("if32-nz")]]
                else:
                    return None
            elif (al_truthy(xa_air_opt_licm_var_p(ld)) and al_equal(xa_air_opt_loop_def_op(ld, fx), "l.fma")):
                return xa_air_opt_lv_vt_f32(ld, cx, lds)
            else:
                return None
        elif (al_num_eq(xa_list_len(wa), 2) and
            (al_equal(wop, "l.fadd") or
                al_equal(wop, "l.fsub") or
                al_equal(wop, "l.fmul") or
                al_equal(wop, "l.fmin") or
                al_equal(wop, "l.fmax"))):
            vop = xa_air_opt_lv_map_vop(wop, "f32")
            lx = xa_air_opt_lv_vt_f32_leaf(nth(0, wa), cx, lds)
            ly0 = xa_air_opt_lv_vt_f32_leaf(nth(1, wa), cx, lds)
            ly = (
                [sym("o"), "v.add", ly0, [sym("if32-nz")]]
                if (pairp(ly0) and
                    al_eq(head(ly0), sym("l")) and
                    (al_equal(vop, "v.min") or al_equal(vop, "v.max")))
                else ly0
            )
            if (al_truthy(vop) and al_truthy(lx) and al_truthy(ly)):
                return [sym("o"), vop, lx, ly]
            else:
                return None
        else:
            return None
    else:
        return None

# Value tree inside a peeled `i32` (`is-u8 = nil`) or `i8` (`is-u8 = t`) expression of `i64` ops (`tag-p`: shifted << 3):
# trace loads, IV-free scalars (`'ii32`/`'ii8`/`'ii8w`), bitwise `xor`/`and`/`or`, and (under `& 255` for `i8`) `l.add`.
# local
def xa_air_opt_lv_vt_subint(a, is_u8, tag_p, wrap_p, cx, lds, d: int):
    r = xa_air_opt_lv_u_res(a, cx[3], 0)
    fx = cx[1]
    ety = ("i8" if al_truthy(is_u8) else "i32")
    if (d > 10):
        return None
    elif ((numberp(xa_air_opt_loop_imm(r)) or
            (al_truthy(xa_air_opt_licm_var_p(r)) and
                al_equal(xa_air_opt_licm_type_of(nth(1, r), fx[2]), "i64"))) and
        al_truthy(xa_air_opt_lv_vt_inv_p(r, cx))):
        return [
            (sym("ii32") if (not al_truthy(is_u8)) else (sym("ii8w") if al_truthy(wrap_p) else sym("ii8"))),
            r,
            tag_p
        ]
    elif (not al_truthy(xa_air_opt_licm_var_p(r))):
        return None
    else:
        op = xa_air_opt_loop_def_op(r, fx)
        args = xa_air_opt_loop_def_args(r, fx)
        if (al_truthy(tag_p) and
            al_equal(op, "l.shl") and
            al_num_eq(xa_list_len(args), 2) and
            al_equal(nth(1, args), [sym("imm-i"), 3])):
            return xa_air_opt_lv_vt_subint(nth(0, args), is_u8, None, wrap_p, cx, lds, al_wrap((d + 1)))
        elif ((not al_truthy(tag_p)) and
            al_equal(op, ("l.zext" if al_truthy(is_u8) else "l.sext")) and
            al_num_eq(xa_list_len(args), 2)):
            la = xa_air_opt_lv_u_res(nth(1, args), cx[3], 0)
            if al_truthy(xa_air_opt_licm_var_p(la)):
                return xa_air_opt_lv_vt_ld(nth(1, la), cx, ety, lds)
            else:
                return None
        elif (al_truthy(is_u8) and
            (not al_truthy(wrap_p)) and
            al_num_eq(d, 0) and
            al_equal(op, "l.and") and
            al_num_eq(xa_list_len(args), 2) and
            al_truthy((
                lambda msk:
                    (
                        al_equal(xa_air_opt_loop_imm(nth(1, args)), msk) or
                        al_equal(xa_air_opt_loop_imm(nth(0, args)), msk)
                    )
            )((2040 if al_truthy(tag_p) else 255)))):
            msk = (2040 if al_truthy(tag_p) else 255)
            in_ = (nth(0, args) if al_equal(xa_air_opt_loop_imm(nth(1, args)), msk) else nth(1, args))
            if al_equal(xa_air_opt_loop_def_op(in_, fx), "l.add"):
                return xa_air_opt_lv_vt_subint(in_, True, tag_p, True, cx, lds, al_wrap((d + 1)))
            else:
                return None
        elif (al_num_eq(xa_list_len(args), 2) and
            (al_equal(op, "l.xor") or
                al_equal(op, "l.and") or
                al_equal(op, "l.or") or
                (al_truthy(is_u8) and al_truthy(wrap_p) and al_equal(op, "l.add")))):
            return xa_air_opt_lv_vt_subint_bin(op, args, ety, is_u8, tag_p, wrap_p, cx, lds, d)
        else:
            return None

# Mutual helper for binary ops inside `xa-air-opt-lv-vt-subint` (keeps `vt-subint` free of non-tail self-recursion).
# local
def xa_air_opt_lv_vt_subint_bin(op, args, ety, is_u8, tag_p, wrap_p, cx, lds, d: int):
    vop = ("v.add" if al_equal(op, "l.add") else xa_air_opt_lv_map_vop(op, ety))
    lx = xa_air_opt_lv_vt_subint(nth(0, args), is_u8, tag_p, wrap_p, cx, lds, al_wrap((d + 1)))
    ly = xa_air_opt_lv_vt_subint(nth(1, args), is_u8, tag_p, wrap_p, cx, lds, al_wrap((d + 1)))
    if (al_truthy(vop) and al_truthy(lx) and al_truthy(ly)):
        return [sym("o"), vop, lx, ly]
    else:
        return None

# Value tree of a stored `i32` or `i8` operand `a`: direct trace load, or `(l.trunc ety x)` (peeling `(l.sar y 3)`).
# local
def xa_air_opt_lv_vt_int(a, cx, ety, lds):
    r = xa_air_opt_lv_u_res(a, cx[3], 0)
    fx = cx[1]
    is_u8 = al_equal(ety, "i8")
    ty = (xa_air_opt_licm_type_of(nth(1, r), fx[2]) if al_truthy(xa_air_opt_licm_var_p(r)) else None)
    if (not al_equal(ty, ety)):
        return None
    elif (nth(1, r) in lds):
        return xa_air_opt_lv_vt_ld(nth(1, r), cx, ety, lds)
    elif (al_equal(xa_air_opt_loop_def_op(r, fx), "l.trunc") and
        al_num_eq(xa_list_len(xa_air_opt_loop_def_args(r, fx)), 2)):
        ta = xa_air_opt_lv_u_res(nth(1, xa_air_opt_loop_def_args(r, fx)), cx[3], 0)
        sar_p = (
            (
                al_equal(xa_air_opt_loop_def_op(ta, fx), "l.sar") and
                al_equal(nth(1, xa_air_opt_loop_def_args(ta, fx)), [sym("imm-i"), 3])
            )
            if al_truthy(xa_air_opt_licm_var_p(ta))
            else None
        )
        v0 = (nth(0, xa_air_opt_loop_def_args(ta, fx)) if al_truthy(sar_p) else ta)
        return xa_air_opt_lv_vt_subint(v0, is_u8, sar_p, None, cx, lds, 0)
    elif al_truthy(xa_air_opt_lv_vt_inv_p(r, cx)):
        return [sym("i"), r]
    else:
        return None

# Value tree of lane operand `a` for SLP matching over element type `ety`: ('i a) / ('if32 a) / ('ii32 a tag) /
# ('ii8 a tag) / ('ii8w a tag) for an IV-free scalar, ('l vterm root cb sc off pos idx lnm) for a trace load,
# ('o vop x y) for a binary op, ('u vop x) for square root, ('f vop x y z) for an already fused op, else nil.
def xa_air_opt_lv_vt(a, cx, ety, lds, d: int):
    if al_equal(ety, "f32"):
        if al_num_eq(d, 0):
            return xa_air_opt_lv_vt_f32(a, cx, lds)
        else:
            return None
    elif (al_equal(ety, "i32") or al_equal(ety, "i8")):
        if al_num_eq(d, 0):
            return xa_air_opt_lv_vt_int(a, cx, ety, lds)
        else:
            return None
    else:
        r = xa_air_opt_lv_u_res(a, cx[3], 0)
        fx = cx[1]
        ty = (xa_air_opt_licm_type_of(nth(1, r), fx[2]) if al_truthy(xa_air_opt_licm_var_p(r)) else ("i64" if numberp(xa_air_opt_loop_imm(r)) else None))
        inv = ((xa_air_opt_lv_vt_inv_p(r, cx) if (d < 10) else None) if al_equal(ty, ety) else None)
        if ((d > 10) or (not al_equal(ty, ety))):
            return None
        elif al_truthy(inv):
            return [sym("i"), r]
        elif (nth(1, r) in lds):
            return xa_air_opt_lv_vt_ld(nth(1, r), cx, ety, lds)
        else:
            return xa_air_opt_lv_vt_op(r, cx, ety, lds, d)

# Arithmetic node case of xa-air-opt-lv-vt. A negative product can only feed a store because it is emitted per lane.
def xa_air_opt_lv_vt_op(r, cx, ety, lds, d: int):
    ins = xa_air_opt_loop_def(nth(1, r), cx[1])
    op = ("" if (ins is None) else xa_air_opt_licm_opstr(xa_air_inst_op(ins)))
    args = (None if (ins is None) else xa_air_inst_args(ins))
    vop = (
        "l.fmsub"
        if (al_equal(ety, "f64") and al_equal(op, "l.fmsub") and al_num_eq(d, 0))
        else xa_air_opt_lv_map_vop(op, ety)
    )
    un = al_equal(vop, "v.sqrt")
    ternary = (al_equal(vop, "v.fma") or al_equal(vop, "l.fmsub"))
    site = xa_air_opt_licm_site(nth(1, r), cx[1][2], cx[1][0])
    if ((vop is None) or
        (not al_num_eq(xa_list_len(args), (1 if al_truthy(un) else (3 if al_truthy(ternary) else 2)))) or
        (site is None) or
        (not (nth(0, site) in cx[0][1]))):
        return None
    else:
        x = xa_air_opt_lv_vt(nth(0, args), cx, ety, lds, al_wrap((d + 1)))
        y = (None if al_truthy(un) else xa_air_opt_lv_vt(nth(1, args), cx, ety, lds, al_wrap((d + 1))))
        z = (xa_air_opt_lv_vt(nth(2, args), cx, ety, lds, al_wrap((d + 1))) if al_truthy(ternary) else None)
        if (x is None):
            return None
        elif al_truthy(un):
            return [sym("u"), vop, x]
        elif (y is None):
            return None
        elif al_truthy(ternary):
            if (z is None):
                return None
            else:
                return [sym("f"), vop, x, y, z]
        else:
            return [sym("o"), vop, x, y]

# True when `node` is any SLP invariant leaf (`'i`, `'if32`, `'if32-nz`, `'ii32`, `'ii8`, or `'ii8w`).
# local
def xa_air_opt_lv_vt_inv_node_p(node):
    return (
        pairp(node) and
        (
            al_eq(head(node), sym("i")) or
            (
                al_eq(head(node), sym("if32")) or
                (
                    al_eq(head(node), sym("if32-nz")) or
                    (
                        al_eq(head(node), sym("ii32")) or
                        (al_eq(head(node), sym("ii8")) or al_eq(head(node), sym("ii8w")))
                    )
                )
            )
        )
    )

# Dispatch-table invariant payload for an invariant leaf node: operand itself for `'i`, whole node for typed scalars.
# local
def xa_air_opt_lv_vt_inv_key(node):
    if al_eq(head(node), sym("i")):
        return nth(1, node)
    else:
        return node

# True when value tree `y` of lane l equals tree `x` of lane 0 with every load's byte position advanced by `eb * l`
# (worklist `wl` of tree pairs).
def xa_air_opt_lv_vt_eq(wl, l: int, eb: int):
    if (wl is None):
        return True
    else:
        x = head(head(wl))
        y = tail(head(wl))
        if ((x is None) or (y is None) or (not al_eq(head(x), head(y)))):
            return None
        elif al_truthy(xa_air_opt_lv_vt_inv_node_p(x)):
            if al_equal(x, y):
                return xa_air_opt_lv_vt_eq(tail(wl), l, eb)
            else:
                return None
        elif al_eq(head(x), sym("l")):
            if (al_equal(nth(1, x), nth(1, y)) and
                al_equal(nth(2, x), nth(2, y)) and
                al_num_eq(al_wrap((nth(3, x) + al_wrap((eb * l)))), nth(3, y)) and
                al_equal(nth(4, x), nth(4, y))):
                return xa_air_opt_lv_vt_eq(tail(wl), l, eb)
            else:
                return None
        elif (al_eq(head(x), sym("o")) or al_eq(head(x), sym("f"))):
            if al_equal(nth(1, x), nth(1, y)):
                rest = (cons(cons(nth(4, x), nth(4, y)), tail(wl)) if al_eq(head(x), sym("f")) else tail(wl))
                return xa_air_opt_lv_vt_eq(cons(cons(nth(2, x), nth(2, y)), cons(cons(nth(3, x), nth(3, y)), rest)), l, eb)
            else:
                return None
        elif al_eq(head(x), sym("u")):
            if al_equal(nth(1, x), nth(1, y)):
                return xa_air_opt_lv_vt_eq(cons(cons(nth(2, x), nth(2, y)), tail(wl)), l, eb)
            else:
                return None
        else:
            return None

# Load leaves ('l ...) and invariant leaves of the value trees in worklist `wl` (a unary node's missing
# second child is nil and skipped): returns (loads . invs).
def xa_air_opt_lv_vt_leaves(wl, lds, invs):
    if (wl is None):
        return cons(lds, invs)
    elif (head(wl) is None):
        return xa_air_opt_lv_vt_leaves(tail(wl), lds, invs)
    elif al_eq(head(head(wl)), sym("l")):
        return xa_air_opt_lv_vt_leaves(tail(wl), cons(head(wl), lds), invs)
    elif al_truthy(xa_air_opt_lv_vt_inv_node_p(head(wl))):
        return xa_air_opt_lv_vt_leaves(tail(wl), lds, cons(xa_air_opt_lv_vt_inv_key(head(wl)), invs))
    elif al_eq(head(head(wl)), sym("f")):
        return xa_air_opt_lv_vt_leaves(append(tail(tail(head(wl))), tail(wl)), lds, invs)
    else:
        return xa_air_opt_lv_vt_leaves(cons(nth(2, head(wl)), cons(nth(3, head(wl)), tail(wl))), lds, invs)

# Store entries `(pos inst ety vterm root cb sc off val idx)` of the trace store records `sts` ((pos . inst) pairs in
# trace order, fields of xa-air-opt-lv-mem), or nil when one is not a supported packed store over an invariant vector.
def xa_air_opt_lv_slp_ents(sts, cx, acc):
    if (sts is None):
        return reverse(acc)
    else:
        m = xa_air_opt_lv_mem(tail(head(sts)), cx)
        if ((m is None) or (nth(6, m) is None)):
            return None
        else:
            return xa_air_opt_lv_slp_ents(tail(sts), cx, cons(cons(head(head(sts)), cons(tail(head(sts)), m)), acc))

# Store entry of `es` with the least byte position (ties keep the earlier one).
def xa_air_opt_lv_slp_min(es, best):
    if (es is None):
        return best
    elif (nth(5, head(es)) < nth(5, best)):
        return xa_air_opt_lv_slp_min(tail(es), head(es))
    else:
        return xa_air_opt_lv_slp_min(tail(es), best)

# Lane map ((cb - c0) / eb -> store entry) when every entry of `es` shares the element type, vector, root, scale and
# displacement of `first` and the byte positions are distinct multiples of `eb` above c0 within g lanes; else nil.
def xa_air_opt_lv_slp_lanes(es, first, c0: int, g: int, eb: int, m):
    if (es is None):
        return m
    else:
        e = head(es)
        dc = al_wrap((nth(5, e) - c0))
        k = al_wrap((dc // eb))
        if ((not al_num_eq(al_wrap((k * eb)), dc)) or
            (k < 0) or
            (k >= g) or
            (k in m) or
            (not al_equal(nth(2, e), nth(2, first))) or
            (not al_equal(nth(3, e), nth(3, first))) or
            (not al_equal(nth(4, e), nth(4, first))) or
            (not al_equal(nth(6, e), nth(6, first)))):
            return None
        else:
            return xa_air_opt_lv_slp_lanes(tail(es), first, c0, g, eb, map_put(m, k, e))

# Value trees of lanes l..g-1, each checked against lane 0's tree `t0` advanced by its lane: returns all trees or nil.
def xa_air_opt_lv_slp_trees(lanes, l: int, g: int, eb: int, cx, ety, lds, t0, acc):
    if (l >= g):
        return acc
    else:
        tl = xa_air_opt_lv_vt(nth(8, lanes.get(l)), cx, ety, lds, 0)
        if ((not (tl is None)) and al_truthy(xa_air_opt_lv_vt_eq([cons(t0, tl)], l, eb))):
            return xa_air_opt_lv_slp_trees(lanes, al_wrap((l + 1)), g, eb, cx, ety, lds, t0, cons(tl, acc))
        else:
            return None

# True when no store entry of `es` before trace position `pos` writes byte position `c`.
def xa_air_opt_lv_slp_unwritten_p(es, pos: int, c: int):
    if (es is None):
        return True
    elif ((nth(0, head(es)) < pos) and al_num_eq(nth(5, head(es)), c)):
        return None
    else:
        return xa_air_opt_lv_slp_unwritten_p(tail(es), pos, c)

# Same-vector screen of load leaf `x` against the lane group `gr` (#(g lanes dterm droot trees es c0 early)) whose
# vector it reads, every vector load running before every vector store: the load must use the group's root at a byte
# position aligned with its stores (c0 modulo eb) and, in a two-latch trace ('u), read an element no earlier store of
# the group wrote; in a single-latch trace ('s, `u` iterations per vector step, one store) the element the store of
# iteration t writes is read by iteration t + k only for k outside 1..u-1, and for k = 0 the load comes first.
def xa_air_opt_lv_ms_same_p(x, gr, mode, u: int, eb: int):
    e = head(gr[5])
    dc = al_wrap((gr[6] - nth(3, x)))
    k = al_wrap((dc // eb))
    return (
        (
            (
                xa_air_opt_lv_slp_unwritten_p(gr[5], nth(6, x), nth(3, x))
                if al_eq(mode, sym("u"))
                else al_bool((not (((k >= 1) and (k < u)) or (al_num_eq(k, 0) and (nth(6, x) > nth(0, e))))))
            )
            if al_num_eq(al_wrap((k * eb)), dc)
            else None
        )
        if al_equal(nth(2, x), gr[3])
        else None
    )

# Vector pair list `ps` with the unordered pair (a . b) added unless present.
def xa_air_opt_lv_pair_plus_(a, b, ps):
    if (al_truthy(xa_air_opt_lv_mem_op_p(cons(a, b), ps)) or
        al_truthy(xa_air_opt_lv_mem_op_p(cons(b, a), ps))):
        return ps
    else:
        return cons(cons(a, b), ps)

# Load leaf `x` against the lane groups `gs`: a group whose vector it reads must pass xa-air-opt-lv-ms-same-p, every
# other group's vector is paired with the load's vector for a dispatch inequality test. Returns the pairs or 'no.
def xa_air_opt_lv_ms_x(x, gs, mode, u: int, eb: int, ps):
    if (gs is None):
        return ps
    elif al_equal(nth(1, x), head(gs)[2]):
        if al_truthy(xa_air_opt_lv_ms_same_p(x, head(gs), mode, u, eb)):
            return xa_air_opt_lv_ms_x(x, tail(gs), mode, u, eb, ps)
        else:
            return sym("no")
    else:
        return xa_air_opt_lv_ms_x(x, tail(gs), mode, u, eb, xa_air_opt_lv_pair_plus_([sym("var"), nth(1, head(gs)[2])], [sym("var"), nth(1, nth(1, x))], ps))

# Alias and coverage screen of the load leaves `ls` against the lane groups `gs` (xa-air-opt-lv-ms-x): in a two-latch
# trace every load index must be one a hoisted bounds check proves (`chk` holds the checked index keys), in a
# single-latch one every load must advance `eb` bytes per iteration (IV raw step `c`). Returns (positions . pairs) or nil.
def xa_air_opt_lv_ms_alias(ls, gs, mode, cx, c: int, u: int, eb: int, chk, poss, ps):
    if (ls is None):
        return cons(poss, ps)
    else:
        x = head(ls)
        ok = (
            al_bool((xa_air_opt_lv_slp_idx_key(nth(7, x), cx[3], cx[1]) in chk))
            if al_eq(mode, sym("u"))
            else al_equal(xa_air_opt_lv_dv(nth(2, x), cx, c, 0), eb)
        )
        p2 = (xa_air_opt_lv_ms_x(x, gs, mode, u, eb, ps) if al_truthy(ok) else sym("no"))
        if al_eq(p2, sym("no")):
            return None
        else:
            return xa_air_opt_lv_ms_alias(tail(ls), gs, mode, cx, c, u, eb, chk, map_put(poss, nth(6, x), True), p2)

# Inequality pairs `ps` extended with every pair of lane-group vectors (`rest` the groups after the first of `gs`):
# 'no when two groups store the same vector, which a dispatch could not order.
def xa_air_opt_lv_ms_gpairs(gs, rest, ps):
    if (gs is None):
        return ps
    elif (rest is None):
        return xa_air_opt_lv_ms_gpairs(tail(gs), (tail(tail(gs)) if pairp(tail(gs)) else None), ps)
    elif al_equal(head(gs)[2], head(rest)[2]):
        return sym("no")
    else:
        return xa_air_opt_lv_ms_gpairs(gs, tail(rest), xa_air_opt_lv_pair_plus_([sym("var"), nth(1, head(gs)[2])], [sym("var"), nth(1, head(rest)[2])], ps))

# Value trees of every lane group of `gs`, appended in group order.
def xa_air_opt_lv_ms_trees(gs, acc):
    if (gs is None):
        return acc
    else:
        return xa_air_opt_lv_ms_trees(tail(gs), append(acc, head(gs)[4]))

# True when a load leaf of `ls` reads vector `dterm`.
def xa_air_opt_lv_ms_ld_p(ls, dterm):
    if (ls is None):
        return None
    elif al_equal(nth(1, head(ls)), dterm):
        return True
    else:
        return xa_air_opt_lv_ms_ld_p(tail(ls), dterm)

# Lane groups `gs` with field 7 set: true when a single-latch group's vector no later group's value trees load, so its
# stores may follow its own values at once (other vectors are proven distinct); two-latch groups store last.
def xa_air_opt_lv_ms_early(gs, mode, acc):
    if (gs is None):
        return reverse(acc)
    else:
        gr = head(gs)
        ok = (
            al_eq(mode, sym("s")) and
            al_bool((not al_truthy(xa_air_opt_lv_ms_ld_p(head(xa_air_opt_lv_vt_leaves(xa_air_opt_lv_ms_trees(tail(gs), None), None, None)), gr[2]))))
        )
        return xa_air_opt_lv_ms_early(tail(gs), mode, cons([gr[0], gr[1], gr[2], gr[3], gr[4], gr[5], gr[6], ok], acc))

# Invariant first operands (deduplicated) of the `v.add`/`v.mul` nodes of the value trees in worklist `wl`: the body
# may commute such a node so its hoisted broadcast is the second operand once the dispatch proves the scalar no NaN
# (with at most one NaN operand, IEEE-754 `+` and `*` give the same bits in either order).
def xa_air_opt_lv_nn_scan(wl, acc):
    if (wl is None):
        return acc
    elif (head(wl) is None):
        return xa_air_opt_lv_nn_scan(tail(wl), acc)
    elif al_eq(head(head(wl)), sym("o")):
        x = head(wl)
        a = nth(2, x)
        hit = (
            (al_equal(nth(1, x), "v.add") or al_equal(nth(1, x), "v.mul")) and
            (al_eq(head(a), sym("i")) and al_bool((not al_truthy(xa_air_opt_lv_mem_op_p(nth(1, a), acc)))))
        )
        return xa_air_opt_lv_nn_scan(cons(nth(2, x), cons(nth(3, x), tail(wl))), (cons(nth(1, a), acc) if al_truthy(hit) else acc))
    elif al_eq(head(head(wl)), sym("u")):
        return xa_air_opt_lv_nn_scan(cons(nth(2, head(wl)), tail(wl)), acc)
    else:
        return xa_air_opt_lv_nn_scan(tail(wl), acc)

# Plan #(ety u groups pairs invs mode nn) of the lane groups `gs` (nil on failure) whose load leaves pass the alias
# and coverage screen (xa-air-opt-lv-ms-alias, `lds` the trace loads) and whose vectors are pairwise distinct: `pairs`
# are the vector pairs the dispatch proves unequal, `invs` the invariant leaves it broadcasts and `nn` the `f64`/`f32`
# scalars a commuted add or mul needs proven NaN-free (xa-air-opt-lv-nn-scan).
def xa_air_opt_lv_ms_plan(gs, ety, u: int, mode, cx, c: int, chk, lds):
    eb = xa_air_opt_lv_eb(ety)
    ts = (None if ((gs is None) or (eb <= 0)) else xa_air_opt_lv_ms_trees(gs, None))
    lv = (None if (ts is None) else xa_air_opt_lv_vt_leaves(ts, None, None))
    gp = (sym("no") if (ts is None) else xa_air_opt_lv_ms_gpairs(gs, tail(gs), None))
    al = (
        None
        if al_eq(gp, sym("no"))
        else xa_air_opt_lv_ms_alias(head(lv), gs, mode, cx, c, u, eb, chk, {}, gp)
    )
    if ((al is None) or (not al_num_eq(al_len(head(al)), al_len(lds)))):
        return None
    else:
        return [
            ety,
            u,
            xa_air_opt_lv_ms_early(gs, mode, None),
            tail(al),
            tail(lv),
            mode,
            (xa_air_opt_lv_nn_scan(ts, None) if (al_equal(ety, "f64") or al_equal(ety, "f32")) else None)
        ]

# Canonical bounds-check key for `op`: normalizes `(l.val.bits v)` of a non-pointer `v` to `"vb:<v>"`.
def xa_air_opt_lv_slp_idx_key(op, pb, fx):
    da = (
        xa_air_opt_loop_def_args(op, fx)
        if al_equal(xa_air_opt_loop_def_op(op, fx), "l.val.bits")
        else None
    )
    v = (xa_air_opt_lv_u_res(head(da), pb, 0) if (pairp(da) and (tail(da) is None)) else None)
    if (al_truthy(xa_air_opt_licm_var_p(v)) and al_truthy(xa_air_opt_bw_nonptr_p(nth(1, v), fx))):
        return ("vb:" + nth(1, v))
    else:
        return str(op)

# Map of the resolved index operands (canonicalized keys) of the bounds checks among `chks`.
def xa_air_opt_lv_slp_chk(chks, pb, fx, m):
    if (chks is None):
        return m
    elif al_eq(head(head(chks)), sym("b")):
        return xa_air_opt_lv_slp_chk(tail(chks), pb, fx, map_put(m, xa_air_opt_lv_slp_idx_key(xa_air_opt_lv_u_res(nth(1, head(chks)), pb, 0), pb, fx), True))
    else:
        return xa_air_opt_lv_slp_chk(tail(chks), pb, fx, m)

# True when the index of every store entry of `es` is a checked index of `chk`.
def xa_air_opt_lv_slp_st_chk_p(es, chk, pb, fx):
    if (es is None):
        return True
    elif (xa_air_opt_lv_slp_idx_key(nth(9, head(es)), pb, fx) in chk):
        return xa_air_opt_lv_slp_st_chk_p(tail(es), chk, pb, fx)
    else:
        return None

# True when operand `a` is in the list `xs`.
def xa_air_opt_lv_mem_op_p(a, xs):
    if (xs is None):
        return None
    elif al_equal(a, head(xs)):
        return True
    else:
        return xa_air_opt_lv_mem_op_p(a, tail(xs))

# Store entries `es` (in trace order) partitioned by element type, vector, root, scale and displacement into lane-group
# candidates, in first-seen order (`keys` reversed), entries in trace order.
def xa_air_opt_lv_slp_part(es, keys, m):
    if (es is None):
        return xa_air_opt_lv_slp_part_out(keys, m, None)
    else:
        e = head(es)
        k = str([nth(2, e), nth(3, e), nth(4, e), nth(6, e)])
        return xa_air_opt_lv_slp_part(tail(es), (keys if (k in m) else cons(k, keys)), map_put(m, k, cons(e, m.get(k))))

# Partitions of `m` for the reversed key list `rk`, returned in first-seen order with entries in trace order.
def xa_air_opt_lv_slp_part_out(rk, m, acc):
    if (rk is None):
        return acc
    else:
        return xa_air_opt_lv_slp_part_out(tail(rk), m, cons(reverse(m.get(head(rk))), acc))

# Lane groups #(g lanes dterm droot trees es c0 early) of the store partitions `ps` of a two-latch trace: each is
# a multiple of `vf` contiguous `eb`-byte lanes of element type `ety` (xa-air-opt-lv-slp-lanes) whose value trees are
# isomorphic with loads advancing by lane. Returns the groups in order or nil.
def xa_air_opt_lv_slp_gbuild(ps, cx, ety, lds, acc):
    if (ps is None):
        return reverse(acc)
    else:
        eb = xa_air_opt_lv_eb(ety)
        vf = xa_air_opt_lv_vf(ety)
        es = head(ps)
        g = xa_list_len(es)
        first = xa_air_opt_lv_slp_min(tail(es), head(es))
        lanes = (
            xa_air_opt_lv_slp_lanes(es, first, nth(5, first), g, eb, {})
            if ((eb > 0) and
                (g >= vf) and
                (g <= al_wrap((8 * vf))) and
                al_num_eq((g % vf), 0) and
                al_equal(nth(2, first), ety))
            else None
        )
        t0 = (None if (lanes is None) else xa_air_opt_lv_vt(nth(8, lanes.get(0)), cx, ety, lds, 0))
        ts = (None if (t0 is None) else xa_air_opt_lv_slp_trees(lanes, 1, g, eb, cx, ety, lds, t0, [t0]))
        if (ts is None):
            return None
        else:
            return xa_air_opt_lv_slp_gbuild(tail(ps), cx, ety, lds, cons([g, lanes, nth(3, first), nth(4, first), ts, es, nth(5, first), None], acc))

# SLP plan (xa-air-opt-lv-ms-plan) of a two-latch trace with walk state `ws`: its stores form one to four lane groups
# over distinct vectors (one group per stored vector) of one element type, every store and load index is a hoisted
# bounds-check index (so the dispatch proved it overflow-free) and every trace load is a leaf of a value tree. Else nil.
def xa_air_opt_lv_slp_plan(ws, cx):
    es = xa_air_opt_lv_slp_ents(reverse(ws[4]), cx, None)
    chk = xa_air_opt_lv_slp_chk(ws[5], ws[1], cx[1], {})
    ety = (nth(2, head(es)) if pairp(es) else "")
    ps = (
        xa_air_opt_lv_slp_part(es, None, {})
        if (pairp(es) and al_truthy(xa_air_opt_lv_slp_st_chk_p(es, chk, ws[1], cx[1])))
        else None
    )
    gs = (
        xa_air_opt_lv_slp_gbuild(ps, cx, ety, ws[3], None)
        if (pairp(ps) and (xa_list_len(ps) <= 4))
        else None
    )
    return xa_air_opt_lv_ms_plan(gs, ety, 0, sym("u"), cx, 0, chk, ws[3])

# Byte offset `idx * sc + off` of renamed element index `idx` (`sc` 1, 4, or 8): returns (opnd . ms).
def xa_air_opt_lv_sv_boff(idx, sc: int, off: int, env, pb, ms, fx):
    ri = xa_air_opt_subst_op(xa_air_opt_lv_u_res(idx, pb, 0), env)
    sh = (xa_air_opt_loop_emit(ms, "lv_sh", "i64", "l.shl", [ri, [sym("imm-i"), 3]], fx) if al_num_eq(sc, 8) else (xa_air_opt_loop_emit(ms, "lv_s4", "i64", "l.shl", [ri, [sym("imm-i"), 2]], fx) if al_num_eq(sc, 4) else cons(ri, ms)))
    return xa_air_opt_loop_emit(tail(sh), "lv_bo", "i64", "l.add", [head(sh), [sym("imm-i"), off]], fx)

# Vector value of lane operand `a` for the sub-group that starts at its lane: broadcast invariants from `bm`, a
# `v.load` at the renamed byte offset for a trace load, `v.<op>` for a binary op (memoized per sub-group in the
# state's memo map). Returns (opnd . ms) or nil.
def xa_air_opt_lv_sv(a, cx, env, bm, lds, vty, ms, d: int):
    r = xa_air_opt_lv_u_res(a, cx[3], 0)
    fx = cx[1]
    key = str(r)
    if (d > 12):
        return None
    elif (key in bm):
        return cons(bm.get(key), ms)
    elif (not al_truthy(xa_air_opt_licm_var_p(r))):
        return None
    elif (nth(1, r) in ms[2]):
        return cons(ms[2].get(nth(1, r)), ms)
    else:
        e = (
            (
                lambda args:
                    (
                        lambda bo:
                            (
                                lambda vb:
                                    xa_air_opt_loop_emit(tail(bo), "lv_vl", vty, "v.load", [[sym("imm-type"), vty], vb, head(bo)], fx)
                            )(xa_air_opt_subst_op(xa_air_opt_lv_u_res(nth(1, args), cx[3], 0), env))
                    )(xa_air_opt_lv_sv_boff(nth(2, args), xa_air_opt_loop_imm(nth(3, args)), xa_air_opt_loop_imm(nth(4, args)), env, cx[3], ms, fx))
            )(xa_air_inst_args(tail(lds.get(nth(1, r)))))
            if (nth(1, r) in lds)
            else xa_air_opt_lv_sv_op(r, cx, env, bm, lds, vty, ms, d)
        )
        if (e is None):
            return None
        else:
            return cons(head(e), [tail(e)[0], tail(e)[1], map_put(tail(e)[2], nth(1, r), head(e))])

# Unary- and binary-op case of xa-air-opt-lv-sv (operand order kept, so NaN payload selection matches the scalar
# op). A commutable op whose first operand has a hoisted broadcast (xa-air-opt-lv-sv-comm-p) takes it as its second
# operand; any other invariant first operand of a binary op is re-broadcast in the body (xa-air-opt-lv-sv-rebc).
def xa_air_opt_lv_sv_op(r, cx, env, bm, lds, vty, ms, d: int):
    ins = xa_air_opt_loop_def(nth(1, r), cx[1])
    args = (None if (ins is None) else xa_air_inst_args(ins))
    vop = (
        None
        if (ins is None)
        else xa_air_opt_lv_map_vop(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), nth(1, vty))
    )
    un = al_equal(vop, "v.sqrt")
    ternary = al_equal(vop, "v.fma")
    ok = (
        al_bool((not (vop is None))) and
        al_bool(al_num_eq(xa_list_len(args), (1 if al_truthy(un) else (3 if al_truthy(ternary) else 2))))
    )
    cm = (
        (
            (xa_air_opt_lv_sv_comm_p(nth(0, args), vop, cx, bm, vty) if (not al_truthy(ternary)) else None)
            if (not al_truthy(un))
            else None
        )
        if al_truthy(ok)
        else None
    )
    rb = (
        xa_air_opt_lv_sv_rebc(nth(0, args), cx, env, bm, vty, ms)
        if (al_truthy(ok) and (not al_truthy(un)) and (not al_truthy(ternary)) and (not al_truthy(cm)))
        else None
    )
    x = (None if (not al_truthy(ok)) else (xa_air_opt_lv_sv(nth(1, args), cx, env, bm, lds, vty, ms, al_wrap((d + 1))) if al_truthy(cm) else (rb if (not (rb is None)) else xa_air_opt_lv_sv(nth(0, args), cx, env, bm, lds, vty, ms, al_wrap((d + 1))))))
    y = (x if ((x is None) or al_truthy(un)) else (xa_air_opt_lv_sv(nth(0, args), cx, env, bm, lds, vty, tail(x), al_wrap((d + 1))) if al_truthy(cm) else xa_air_opt_lv_sv(nth(1, args), cx, env, bm, lds, vty, tail(x), al_wrap((d + 1)))))
    z = (
        xa_air_opt_lv_sv(nth(2, args), cx, env, bm, lds, vty, tail(y), al_wrap((d + 1)))
        if (al_truthy(ternary) and al_truthy(y))
        else y
    )
    if (z is None):
        return None
    else:
        return xa_air_opt_loop_emit(
            tail(z),
            "lv_vo",
            vty,
            vop,
            ([head(x)] if al_truthy(un) else ([head(x), head(y), head(z)] if al_truthy(ternary) else [head(x), head(y)])),
            cx[1]
        )

# Pack the three vector inputs of a store-root FMSUB for ordered, fused lane stores.
def xa_air_opt_lv_sv_fmsub(args, cx, env, bm, lds, vty, ms, acc):
    if (args is None):
        return cons(cons(sym("fmsub"), reverse(acc)), ms)
    else:
        r = xa_air_opt_lv_sv(head(args), cx, env, bm, lds, vty, ms, 1)
        if (r is None):
            return None
        else:
            return xa_air_opt_lv_sv_fmsub(tail(args), cx, env, bm, lds, vty, tail(r), cons(head(r), acc))

# True when the body may compute `a vop b` as `b vop a` with the hoisted broadcast of the invariant `a` (in `bm`, whose
# "cm" mark enables commuting) as the second operand: wrapping integer add and bitwise ops always commute, `f64`/`f32`
# add and mul once the dispatch proved `a` no NaN (its "nn:" mark), since they then give the same bits in either order.
def xa_air_opt_lv_sv_comm_p(a, vop, cx, bm, vty):
    key = str(xa_air_opt_lv_u_res(a, cx[3], 0))
    return (
        (
            (
                ((al_equal(vop, "v.add") or al_equal(vop, "v.mul")) and al_bool((("nn:" + key) in bm)))
                if (al_equal(nth(1, vty), "f64") or al_equal(nth(1, vty), "f32"))
                else (
                    al_equal(vop, "v.add") or
                    (al_equal(vop, "v.and") or (al_equal(vop, "v.or") or al_equal(vop, "v.xor")))
                )
            )
            if (key in bm)
            else None
        )
        if ("cm" in bm)
        else None
    )

# Emit vector value directly from a parsed `f32`/`i32`/`i8` value tree `node`, memoizing trace loads by load name in
# `ms[2]` so multi-store bodies share loads across stores. Returns `(opnd . ms)` or nil.
# local
def xa_air_opt_lv_sv_tree(node, cx, env, bm, lds, vty, ms, d: int):
    fx = cx[1]
    if ((node is None) or (d > 12)):
        return None
    elif al_truthy(xa_air_opt_lv_vt_inv_node_p(node)):
        key = str(xa_air_opt_lv_vt_inv_key(node))
        if (key in bm):
            return cons(bm.get(key), ms)
        else:
            return None
    elif al_eq(head(node), sym("l")):
        lnm = nth(8, node)
        if (lnm in ms[2]):
            return cons(ms[2].get(lnm), ms)
        elif (not (lnm in lds)):
            return None
        else:
            args = xa_air_inst_args(tail(lds.get(lnm)))
            bo = xa_air_opt_lv_sv_boff(nth(2, args), xa_air_opt_loop_imm(nth(3, args)), xa_air_opt_loop_imm(nth(4, args)), env, cx[3], ms, fx)
            vb = xa_air_opt_subst_op(xa_air_opt_lv_u_res(nth(1, args), cx[3], 0), env)
            e = xa_air_opt_loop_emit(tail(bo), "lv_vl", vty, "v.load", [[sym("imm-type"), vty], vb, head(bo)], fx)
            return cons(head(e), [tail(e)[0], tail(e)[1], map_put(tail(e)[2], lnm, head(e))])
    elif (al_eq(head(node), sym("f")) or al_eq(head(node), sym("o"))):
        return xa_air_opt_lv_sv_tree_op(node, cx, env, bm, lds, vty, ms, d)
    else:
        return None

# Mutual helper for `'f` and `'o` nodes of `xa-air-opt-lv-sv-tree` (keeps `sv-tree` free of non-tail self-recursion).
# local
def xa_air_opt_lv_sv_tree_op(node, cx, env, bm, lds, vty, ms, d: int):
    fx = cx[1]
    if al_eq(head(node), sym("f")):
        rx = xa_air_opt_lv_sv_tree(nth(2, node), cx, env, bm, lds, vty, ms, al_wrap((d + 1)))
        ry = (
            xa_air_opt_lv_sv_tree(nth(3, node), cx, env, bm, lds, vty, tail(rx), al_wrap((d + 1)))
            if al_truthy(rx)
            else None
        )
        rz = (
            xa_air_opt_lv_sv_tree(nth(4, node), cx, env, bm, lds, vty, tail(ry), al_wrap((d + 1)))
            if al_truthy(ry)
            else None
        )
        if al_truthy(rz):
            return xa_air_opt_loop_emit(tail(rz), "lv_vo", vty, nth(1, node), [head(rx), head(ry), head(rz)], fx)
        else:
            return None
    else:
        vop = nth(1, node)
        nx = nth(2, node)
        ny = nth(3, node)
        xkey = (str(xa_air_opt_lv_vt_inv_key(nx)) if al_truthy(xa_air_opt_lv_vt_inv_node_p(nx)) else "")
        cm = (
            (
                (
                    (
                        ((al_equal(vop, "v.add") or al_equal(vop, "v.mul")) and al_bool((("nn:" + xkey) in bm)))
                        if al_equal(nth(1, vty), "f32")
                        else (
                            al_equal(vop, "v.add") or
                            (al_equal(vop, "v.and") or (al_equal(vop, "v.or") or al_equal(vop, "v.xor")))
                        )
                    )
                    if (xkey in bm)
                    else None
                )
                if ("cm" in bm)
                else None
            )
            if al_truthy(xa_air_opt_lv_vt_inv_node_p(nx))
            else None
        )
        r0 = xa_air_opt_lv_sv_tree((ny if al_truthy(cm) else nx), cx, env, bm, lds, vty, ms, al_wrap((d + 1)))
        r1 = (
            xa_air_opt_lv_sv_tree((nx if al_truthy(cm) else ny), cx, env, bm, lds, vty, tail(r0), al_wrap((d + 1)))
            if al_truthy(r0)
            else None
        )
        if al_truthy(r1):
            return xa_air_opt_loop_emit(tail(r1), "lv_vo", vty, vop, [head(r0), head(r1)], fx)
        else:
            return None

# In-body `v.broadcast` of an invariant first operand `a` that is a header parameter or an outside value: the backend's
# two-address float ops refuse a destination tied to the second operand (it would swap the NaN payload order), and a
# register allocator gives the destination the dying second operand's register when the first one, a hoisted
# broadcast, stays live; a fresh broadcast dies at the op instead. Returns (opnd . ms) or nil.
def xa_air_opt_lv_sv_rebc(a, cx, env, bm, vty, ms):
    fx = cx[1]
    r = xa_air_opt_lv_u_res(a, cx[3], 0)
    nm = (nth(1, r) if al_truthy(xa_air_opt_licm_var_p(r)) else "")
    site = (xa_air_opt_licm_site(nm, fx[2], fx[0]) if al_truthy(xa_air_opt_licm_var_p(r)) else None)
    inv_ok = (
        pairp(site) and
        (
            al_bool((str(r) in bm)) and
            (al_bool((not (nth(0, site) in cx[0][1]))) or al_bool((nm in cx[6])))
        )
    )
    if al_truthy(inv_ok):
        return xa_air_opt_loop_emit(
            ms,
            "lv_vr",
            vty,
            "v.broadcast",
            [[sym("imm-type"), vty], xa_air_opt_subst_op(r, env)],
            fx
        )
    else:
        return None

# Trace items kept by an SLP body from the item list `items` in trace order: every `'emit` item none of whose operands
# is dropped (loads, stores and anything depending on them, which the vector ops replace), returned reversed. Kept
# scalar lane math nothing uses is dead and goes in the cleanup that follows.
def xa_air_opt_lv_slp_keep(items, dropped, acc):
    if (items is None):
        return acc
    else:
        it = head(items)
        ins = tail(it)
        ds = xa_air_inst_dsts(ins)
        ok = (
            al_eq(head(it), sym("emit")) and
            al_bool((not al_truthy(xa_air_opt_lv_uses_any_p(xa_air_inst_args(ins), dropped))))
        )
        if al_truthy(ok):
            return xa_air_opt_lv_slp_keep(tail(items), dropped, cons(ins, acc))
        else:
            return xa_air_opt_lv_slp_keep(tail(items), xa_air_opt_lv_put_ds(ds, dropped), acc)

# True when an operand list names a variable of the map `m`.
def xa_air_opt_lv_uses_any_p(args, m):
    if (args is None):
        return None
    elif (al_truthy(xa_air_opt_licm_var_p(head(args))) and (nth(1, head(args)) in m)):
        return True
    else:
        return xa_air_opt_lv_uses_any_p(tail(args), m)

# The map `m` with every destination name of `ds` added.
def xa_air_opt_lv_put_ds(ds, m):
    if (ds is None):
        return m
    else:
        return xa_air_opt_lv_put_ds(tail(ds), map_put(m, nth(0, head(ds)), True))

# Materialize and guard one invariant payload of `invs` (`'if32`, `'if32-nz`, `'ii32`, `'ii8`, `'ii8w`, or plain operand):
# returns `(list scalar-op conds ms nn-p)` or nil.
# local
def xa_air_opt_lv_slp_inv_one(inv, cx, ms, conds):
    fx = cx[1]
    tag = (head(inv) if pairp(inv) else None)
    if al_eq(tag, sym("if32-nz")):
        f0 = xa_air_opt_loop_emit(
            ms,
            "lv_nz",
            "f64",
            "l.bitcast",
            [[sym("imm-type"), "f64"], [sym("imm-i"), -9223372036854775808]],
            fx
        )
        s32 = xa_air_opt_loop_emit(tail(f0), "lv_nf", "f32", "l.cvt.f32.f64", [head(f0)], fx)
        return [head(s32), conds, tail(s32), True]
    elif al_eq(tag, sym("if32")):
        ri = xa_air_opt_lv_ev(nth(1, inv), cx, None, ms, None, 0)
        if ((ri is None) or al_truthy(nth(3, ri))):
            return None
        else:
            s32 = xa_air_opt_loop_emit(nth(1, ri), "lv_sf", "f32", "l.cvt.f32.f64", [nth(0, ri)], fx)
            sb = xa_air_opt_loop_emit(tail(s32), "lv_sb", "f64", "l.cvt.f64.f32", [head(s32)], fx)
            ceq = xa_air_opt_loop_emit(
                tail(sb),
                "lv_se",
                "b1",
                "l.fcmp",
                [[sym("imm-sym"), "oeq"], head(sb), nth(0, ri)],
                fx
            )
            return [head(s32), cons(head(ceq), conds), tail(ceq), True]
    elif (al_eq(tag, sym("ii32")) or al_eq(tag, sym("ii8")) or al_eq(tag, sym("ii8w"))):
        ri = xa_air_opt_lv_ev(nth(1, inv), cx, None, ms, None, 0)
        if ((ri is None) or al_truthy(nth(3, ri))):
            return None
        else:
            tp = nth(2, inv)
            tl = (
                xa_air_opt_loop_emit(nth(1, ri), "lv_tl", "i64", "l.and", [nth(0, ri), [sym("imm-i"), 7]], fx)
                if al_truthy(tp)
                else None
            )
            ct = (
                xa_air_opt_loop_emit(tail(tl), "lv_tf", "b1", "l.eq", [head(tl), [sym("imm-i"), 0]], fx)
                if al_truthy(tp)
                else None
            )
            su = (
                xa_air_opt_loop_emit(tail(ct), "lv_su", "i64", "l.sar", [nth(0, ri), [sym("imm-i"), 3]], fx)
                if al_truthy(tp)
                else cons(nth(0, ri), nth(1, ri))
            )
            cs0 = (cons(head(ct), conds) if al_truthy(tp) else conds)
            if al_eq(tag, sym("ii8w")):
                return [head(su), cs0, tail(su), None]
            elif al_eq(tag, sym("ii8")):
                cu = xa_air_opt_loop_emit(tail(su), "lv_s8", "b1", "l.ult", [head(su), [sym("imm-i"), 256]], fx)
                return [head(su), cons(head(cu), cs0), tail(cu), None]
            else:
                c1 = xa_air_opt_loop_emit(tail(su), "lv_s1", "b1", "l.ge", [head(su), [sym("imm-i"), -2147483648]], fx)
                c2 = xa_air_opt_loop_emit(tail(c1), "lv_s2", "b1", "l.le", [head(su), [sym("imm-i"), 2147483647]], fx)
                return [head(su), cons(head(c2), cons(head(c1), cs0)), tail(c2), None]
    else:
        ri = xa_air_opt_lv_ev(inv, cx, None, ms, None, 0)
        if ((ri is None) or al_truthy(nth(3, ri))):
            return None
        else:
            return [nth(0, ri), conds, nth(1, ri), None]

# Materialize and guard all invariant leaves `invs` once in D2: returns `(list conds ms scmap bm)` or nil.
# local
def xa_air_opt_lv_slp_inv_prep(invs, cx, ms, conds, scmap, bm):
    if (invs is None):
        return [conds, ms, scmap, bm]
    elif (str(head(invs)) in scmap):
        return xa_air_opt_lv_slp_inv_prep(tail(invs), cx, ms, conds, scmap, bm)
    else:
        r = xa_air_opt_lv_slp_inv_one(head(invs), cx, ms, conds)
        if (r is None):
            return None
        else:
            k = str(head(invs))
            bm1 = (map_put(bm, ("nn:" + k), True) if al_truthy(nth(3, r)) else bm)
            return xa_air_opt_lv_slp_inv_prep(tail(invs), cx, nth(2, r), nth(1, r), map_put(scmap, k, nth(0, r)), bm1)

# Broadcast each pre-materialized invariant of `invs` (looked up in `scmap`) at vector type `vty`: returns `(ms . bm)`.
# local
def xa_air_opt_lv_slp_bcast(invs, scmap, vty, ms, bm, fx):
    if (invs is None):
        return cons(ms, bm)
    elif (str(head(invs)) in bm):
        return xa_air_opt_lv_slp_bcast(tail(invs), scmap, vty, ms, bm, fx)
    else:
        k = str(head(invs))
        vb = xa_air_opt_loop_emit(ms, "lv_vs", vty, "v.broadcast", [[sym("imm-type"), vty], scmap.get(k)], fx)
        return xa_air_opt_lv_slp_bcast(tail(invs), scmap, vty, tail(vb), map_put(map_put(bm, k, head(vb)), ("bc:" + nth(1, head(vb))), True), fx)

# SLP dispatch extras after the hoisted checks: a raw-bit inequality test for every vector pair of `pairs`, guarded
# materialization + optional `v.broadcast` (`vty` non-nil) per invariant leaf of `invs`, and an ordered self-comparison
# per scalar of `nn` proving it no NaN. Returns `(list conds ms bm scmap)` or nil.
def xa_air_opt_lv_slp_pre(pairs, invs, nn, cx, vty, ms, conds, bm):
    fx = cx[1]
    if pairp(pairs):
        rd = xa_air_opt_lv_ev(head(head(pairs)), cx, None, ms, None, 0)
        rs = (
            None
            if ((rd is None) or al_truthy(nth(3, rd)))
            else xa_air_opt_lv_ev(tail(head(pairs)), cx, None, nth(1, rd), None, 0)
        )
        db = (
            None
            if ((rs is None) or al_truthy(nth(3, rs)))
            else xa_air_opt_loop_emit(nth(1, rs), "lv_db", "i64", "l.val.bits", [nth(0, rd)], fx)
        )
        sb = (
            None
            if (db is None)
            else xa_air_opt_loop_emit(tail(db), "lv_sb", "i64", "l.val.bits", [nth(0, rs)], fx)
        )
        ne = (
            None
            if (sb is None)
            else xa_air_opt_loop_emit(tail(sb), "lv_dj", "b1", "l.ne", [head(db), head(sb)], fx)
        )
        if (ne is None):
            return None
        else:
            return xa_air_opt_lv_slp_pre(tail(pairs), invs, nn, cx, vty, tail(ne), cons(head(ne), conds), bm)
    else:
        ip = xa_air_opt_lv_slp_inv_prep(invs, cx, ms, conds, {}, bm)
        if (ip is None):
            return None
        else:
            bc = (
                cons(nth(1, ip), nth(3, ip))
                if (vty is None)
                else xa_air_opt_lv_slp_bcast(invs, nth(2, ip), vty, nth(1, ip), nth(3, ip), fx)
            )
            sn = xa_air_opt_lv_slp_nn(nn, invs, cx, head(bc), nth(0, ip), tail(bc))
            return [nth(0, sn), nth(1, sn), nth(2, sn), nth(2, ip)]

# Sub-group vector values (sub-group index k from 0, w = the lane count of `vty`) of every lane group
# of the plan with more than wk lanes, the memo map fresh per index and shared by its groups, then the stores no early
# group made. Returns ms or nil.
def xa_air_opt_lv_slp_groups(plan, k: int, cx, env, bm, lds, vty, ms, acc):
    r = xa_air_opt_lv_slp_gk(plan[2], k, cx, env, bm, lds, vty, [ms[0], ms[1], {}], acc, None)
    if (r is None):
        return None
    elif al_truthy(nth(2, r)):
        return xa_air_opt_lv_slp_groups(plan, al_wrap((k + 1)), cx, env, bm, lds, vty, nth(0, r), nth(1, r))
    else:
        return xa_air_opt_lv_slp_stores(reverse(nth(1, r)), cx, env, vty, nth(0, r))

# Sub-group k of each lane group of `gs`: its vector value (xa-air-opt-lv-sv for 8-byte lanes, xa-air-opt-lv-sv-tree
# for sub-64-bit lanes), stored at once for an early group or queued in `acc`. Returns (list ms acc any) or nil.
def xa_air_opt_lv_slp_gk(gs, k: int, cx, env, bm, lds, vty, ms, acc, any):
    w = nth(2, vty)
    ety = nth(1, vty)
    if (gs is None):
        return [ms, acc, any]
    elif (al_wrap((k * w)) >= head(gs)[0]):
        return xa_air_opt_lv_slp_gk(tail(gs), k, cx, env, bm, lds, vty, ms, acc, any)
    else:
        e = head(gs)[1].get(al_wrap((k * w)))
        a = xa_air_opt_lv_u_res(nth(8, e), cx[3], 0)
        fx = cx[1]
        v = (xa_air_opt_lv_sv_tree(xa_air_opt_lv_vt(a, cx, ety, lds, 0), cx, env, bm, lds, vty, ms, 0) if (al_equal(ety, "f32") or al_equal(ety, "i32") or al_equal(ety, "i8")) else (xa_air_opt_lv_sv_fmsub(xa_air_opt_loop_def_args(a, fx), cx, env, bm, lds, vty, ms, None) if al_equal(xa_air_opt_loop_def_op(a, fx), "l.fmsub") else xa_air_opt_lv_sv(a, cx, env, bm, lds, vty, ms, 0)))
        if (v is None):
            return None
        elif al_truthy(head(gs)[7]):
            return xa_air_opt_lv_slp_gk(tail(gs), k, cx, env, bm, lds, vty, xa_air_opt_lv_slp_stores([cons(e, head(v))], cx, env, vty, tail(v)), acc, True)
        else:
            return xa_air_opt_lv_slp_gk(tail(gs), k, cx, env, bm, lds, vty, tail(v), cons(cons(e, head(v)), acc), True)

# Emits the `v.store` of each (store-entry . vector) pair at its first lane's byte offset: returns ms.
def xa_air_opt_lv_slp_stores(evs, cx, env, vty, ms):
    if (evs is None):
        return ms
    else:
        e = head(head(evs))
        args = xa_air_inst_args(nth(1, e))
        bo = xa_air_opt_lv_sv_boff(nth(2, args), nth(6, e), nth(7, e), env, cx[3], ms, cx[1])
        db = xa_air_opt_subst_op(xa_air_opt_lv_u_res(nth(1, args), cx[3], 0), env)
        v = tail(head(evs))
        m1 = tail(bo)
        m2 = (
            xa_air_opt_lv_fmsub_stores(tail(v), db, head(bo), vty, 0, m1, cx[1])
            if al_eq(head(v), sym("fmsub"))
            else (
                lambda si:
                    [cons(si, m1[0]), m1[1], m1[2]]
            )(xa_air_mk_inst(None, "v.store", [[sym("imm-type"), vty], db, head(bo), v], None, None, None))
        )
        return xa_air_opt_lv_slp_stores(tail(evs), cx, env, vty, m2)

# Constant addend (y . c) of a trace instruction `(l.add y (i c))`, `(l.add (i c) y)` or `(l.sub y (i c))` with an `i64`
# result and |c| < 2^20, or nil.
def xa_air_opt_lv_u_addk(ins):
    op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    ds = xa_air_inst_dsts(ins)
    c1 = (xa_air_opt_loop_imm(nth(1, args)) if al_num_eq(xa_list_len(args), 2) else None)
    c0 = (xa_air_opt_loop_imm(nth(0, args)) if al_num_eq(xa_list_len(args), 2) else None)
    r = (None if (not (pairp(ds) and (tail(ds) is None) and al_equal(nth(1, head(ds)), "i64"))) else (cons(nth(0, args), c1) if (al_equal(op, "l.add") and numberp(c1) and al_truthy(xa_air_opt_licm_var_p(nth(0, args)))) else (cons(nth(1, args), c0) if (al_equal(op, "l.add") and numberp(c0) and al_truthy(xa_air_opt_licm_var_p(nth(1, args)))) else (cons(nth(0, args), al_wrap((0 - c1))) if (al_equal(op, "l.sub") and numberp(c1) and al_truthy(xa_air_opt_licm_var_p(nth(0, args)))) else None))))
    if (pairp(r) and (tail(r) < 1048576) and (tail(r) > -1048576)):
        return r
    else:
        return None

# Index operand `idx` and displacement `off` of an access with scale `sc` after folding the constant addends of `adds`
# (at most 4 levels) into the displacement: `base + (y + c) * sc + off` is `base + y * sc + (off + c * sc)` modulo 2^64.
def xa_air_opt_lv_u_fold_idx(idx, sc: int, off: int, adds, d: int):
    a = (adds.get(nth(1, idx)) if (al_truthy(xa_air_opt_licm_var_p(idx)) and (d < 4)) else None)
    if (pairp(a) and
        (al_wrap((off + al_wrap((sc * tail(a))))) < 1073741824) and
        (al_wrap((off + al_wrap((sc * tail(a))))) > -1073741824)):
        return xa_air_opt_lv_u_fold_idx(head(a), sc, al_wrap((off + al_wrap((sc * tail(a))))), adds, al_wrap((d + 1)))
    else:
        return cons(idx, off)

# Instructions of the reversed trace item list `items` in trace order, every `l.loadx`/`l.storex` index's constant
# addends folded into its displacement (xa-air-opt-lv-u-fold-idx).
def xa_air_opt_lv_u_items(items, acc):
    return xa_air_opt_lv_u_fold(reverse(items), {}, None)

# Forward fold loop of xa-air-opt-lv-u-items over trace items `its` in order: returns the instruction list.
def xa_air_opt_lv_u_fold(its, adds, acc):
    if (its is None):
        return reverse(acc)
    else:
        ins = tail(head(its))
        args = xa_air_inst_args(ins)
        ak = xa_air_opt_lv_u_addk(ins)
        sc = (xa_air_opt_loop_imm(nth(3, args)) if (xa_list_len(args) >= 5) else None)
        off = (xa_air_opt_loop_imm(nth(4, args)) if (xa_list_len(args) >= 5) else None)
        mem = (
            (al_eq(head(head(its)), sym("ld")) or al_eq(head(head(its)), sym("st"))) and
            (numberp(sc) and numberp(off))
        )
        fo = (xa_air_opt_lv_u_fold_idx(nth(2, args), sc, off, adds, 0) if al_truthy(mem) else None)
        ni = (
            xa_air_mk_inst(
                xa_air_inst_dsts(ins),
                xa_air_inst_op(ins),
                xa_air_opt_lv_set_nth(
                    xa_air_opt_lv_set_nth(args, 2, head(fo), 0, None),
                    4,
                    [sym("imm-i"), tail(fo)],
                    0,
                    None
                ),
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            )
            if (al_truthy(mem) and (not al_equal(tail(fo), off)))
            else ins
        )
        return xa_air_opt_lv_u_fold(tail(its), (adds if (ak is None) else map_put(adds, nth(0, head(xa_air_inst_dsts(ins))), ak)), cons(ni, acc))

# Vector-loop body block: the SLP form of the codegen walk `wc` under `plan` at `w` lanes per vector (kept integer
# items, sub-group vector values, stores, then the kept items only the latch uses, xa-air-opt-lv-u-sink) or, with no
# plan, every renamed trace item; then the jump to the vector header `vh` with the renamed latch arguments, or, for a
# single-latch plan ('s), the header values with the IV advanced by `u` steps. Returns (block . taken) or nil.
def xa_air_opt_lv_u_body(vb_nm, vh, wc, plan, cx, bm, iv, w: int):
    fx = cx[1]
    ms = (
        None
        if (plan is None)
        else xa_air_opt_lv_slp_groups(plan, 0, cx, wc[0], bm, wc[3], [sym("vec"), plan[0], w], [xa_air_opt_lv_slp_keep(reverse(wc[2]), {}, None), wc[6], {}], None)
    )
    sv = (al_bool((not (ms is None))) and al_eq(plan[5], sym("s")))
    in_ = (xa_air_opt_lv_step_iv(nth(4, vh), iv, plan[1], ms, fx) if al_truthy(sv) else None)
    ms2 = (tail(in_) if al_truthy(sv) else ms)
    args = (xa_air_opt_lv_set_nth(nth(2, vh), iv[0], head(in_), 0, None) if al_truthy(sv) else wc[9])
    term = xa_air_opt_loop_jump([sym("blk-ref"), nth(1, vh), args])
    if (plan is None):
        return cons(
            xa_air_mk_blk(-1, vb_nm, None, xa_air_list_to_vec(xa_air_opt_lv_u_items(wc[2], None)), term, None),
            wc[6]
        )
    elif (ms2 is None):
        return None
    else:
        return cons(
            xa_air_mk_blk(
                -1,
                vb_nm,
                None,
                xa_air_list_to_vec(xa_air_opt_lv_u_sink(reverse(ms2[0]), args)),
                term,
                None
            ),
            ms2[1]
        )

# SLP body instructions `insts` (in order) with every pure integer instruction whose results only the latch jump
# arguments `jargs` or other such instructions use (the trace's IV increment and its re-tagging, typically) moved, in
# order, behind all the others. The next IV value then becomes live only after the last vector access that reads the
# current one, so the allocator updates the IV register in place instead of copying a second register on the back
# edge. Moving pure, single-block, trap-free values later keeps every definition before its uses.
def xa_air_opt_lv_u_sink(insts, jargs):
    lat = xa_air_opt_lv_u_sink_scan(reverse(insts), xa_air_opt_lv_u_sink_names(jargs, {}), {}, {})
    if al_num_eq(al_len(lat), 0):
        return insts
    else:
        return append(
            xa_air_opt_lv_u_sink_pick(insts, lat, None, None),
            xa_air_opt_lv_u_sink_pick(insts, lat, True, None)
        )

# The map `m` with the variable names among operands `as` added.
def xa_air_opt_lv_u_sink_names(as_, m):
    if (as_ is None):
        return m
    elif al_truthy(xa_air_opt_licm_var_p(head(as_))):
        return xa_air_opt_lv_u_sink_names(tail(as_), map_put(m, nth(1, head(as_)), True))
    else:
        return xa_air_opt_lv_u_sink_names(tail(as_), m)

# Backward scan of xa-air-opt-lv-u-sink over the reversed instructions `rv`: `luse` holds the names the latch jump or a
# latch-only instruction reads, `nuse` the names any other instruction reads. An instruction is latch-only when it is a
# movable integer op (xa-air-opt-lv-u-sink-op-p) whose destinations some latch use reads and no other use does.
# Returns the map of the latch-only instructions' first destination names.
def xa_air_opt_lv_u_sink_scan(rv, luse, nuse, lat):
    if (rv is None):
        return lat
    else:
        ins = head(rv)
        ds = xa_air_inst_dsts(ins)
        nm = (nth(0, head(ds)) if pairp(ds) else None)
        ok = (
            (
                (
                    (
                        xa_air_opt_lv_u_sink_op_p(xa_air_opt_licm_opstr(xa_air_inst_op(ins)))
                        if (not (nm in nuse))
                        else None
                    )
                    if (nm in luse)
                    else None
                )
                if (tail(ds) is None)
                else None
            )
            if stringp(nm)
            else None
        )
        if al_truthy(ok):
            return xa_air_opt_lv_u_sink_scan(tail(rv), xa_air_opt_lv_u_sink_names(xa_air_inst_args(ins), luse), nuse, map_put(lat, nm, True))
        else:
            return xa_air_opt_lv_u_sink_scan(tail(rv), luse, xa_air_opt_lv_u_sink_names(xa_air_inst_args(ins), nuse), lat)

# True for the pure, trap-free integer ops an SLP body may move toward its latch.
def xa_air_opt_lv_u_sink_op_p(op):
    return (
        al_equal(op, "l.add") or
        (
            al_equal(op, "l.sub") or
            (
                al_equal(op, "l.shl") or
                (
                    al_equal(op, "l.sar") or
                    (
                        al_equal(op, "l.and") or
                        (
                            al_equal(op, "l.or") or
                            (al_equal(op, "l.xor") or (al_equal(op, "l.fix.word") or al_equal(op, "l.val.bits")))
                        )
                    )
                )
            )
        )
    )

# Instructions of `insts` in order whose first destination is (`moved` true) or is not (`moved` nil) in `lat`.
def xa_air_opt_lv_u_sink_pick(insts, lat, moved, acc):
    if (insts is None):
        return reverse(acc)
    else:
        ds = xa_air_inst_dsts(head(insts))
        in_p = (pairp(ds) and al_bool((nth(0, head(ds)) in lat)))
        return xa_air_opt_lv_u_sink_pick(tail(insts), lat, moved, (cons(head(insts), acc) if al_eq((True if al_truthy(in_p) else None), moved) else acc))

# First dispatch stage of a trace or SLP rewrite: X0 (the IV's raw entry bits), L0 (the materialized guard limit),
# XL = L0 - k by a flag-free `l.sub.ovf`, and the branch to the second stage when XL did not wrap and at least `m`
# vector iterations run (`X0 <= XM` for XM = XL - (m - 1) k, flag-free too), so short trips skip the dispatch.
# Returns (list x0 xl cond ms xm) or nil.
def xa_air_opt_lv_u_d1(iv, dk, cx, fx, m: int):
    b0 = xa_air_opt_loop_b0(iv, dk, xa_air_opt_loop_ms(dk[3]), fx)
    rl = xa_air_opt_lv_ev(iv[4], cx, None, tail(b0), None, 0)
    xl = (
        None
        if ((rl is None) or al_truthy(nth(3, rl)))
        else xa_air_opt_loop_emit2(
            nth(1, rl),
            "lv_xl",
            "i64",
            "lv_xo",
            "b1",
            "l.sub.ovf",
            [nth(0, rl), [sym("imm-i"), iv[12]]],
            fx
        )
    )
    xm = (
        None
        if (xl is None)
        else xa_air_opt_loop_emit2(
            nth(2, xl),
            "lv_xm",
            "i64",
            "lv_xo",
            "b1",
            "l.sub.ovf",
            [nth(0, xl), [sym("imm-i"), al_wrap((al_wrap((m - 1)) * iv[12]))]],
            fx
        )
    )
    if (xm is None):
        return None
    else:
        nf = xa_air_opt_lv_u_noflags([nth(1, xl), nth(1, xm)], nth(2, xm), fx, None)
        c1 = xa_air_opt_loop_emit(tail(nf), "lv_x1", "b1", "l.le", [head(b0), nth(0, xm)], fx)
        a1 = xa_air_opt_loop_all([head(head(nf)), head(c1)], tail(c1), fx)
        return [head(b0), nth(0, xl), head(a1), tail(a1), nth(0, xm)]

# Adds (name . entry-operand) for the vector operand of trace access `ins` to `acc` (deduplicated) when it resolves to
# an outside `val` (entry operand itself) or a hot-invariant `val` header parameter (its dispatch argument in `dps`).
def xa_air_opt_lv_u_route(ins, cx, hps, dps, acc):
    fx = cx[1]
    v = xa_air_opt_lv_u_res(nth(1, xa_air_inst_args(ins)), cx[3], 0)
    nm = (nth(1, v) if al_truthy(xa_air_opt_licm_var_p(v)) else "")
    site = (xa_air_opt_licm_site(nm, fx[2], fx[0]) if al_truthy(xa_air_opt_licm_var_p(v)) else None)
    j = xa_air_opt_loop_param_idx(hps, nm, 0)
    op = (None if ((site is None) or (nm in acc) or (not al_equal(xa_air_opt_licm_type_of(nm, fx[2]), "val"))) else (v if (not (nth(0, site) in cx[0][1])) else (nth(j, dps) if ((j >= 0) and (nm in cx[6])) else None)))
    if (op is None):
        return acc
    else:
        return map_put(acc, nm, op)

# Map name -> entry operand of the outside or hot-invariant `val` vectors the trace's loads (keys `ks` of `lds`) and
# stores (`sts`) address (for xa-air-opt-lv-u-rsel).
def xa_air_opt_lv_u_routes(ks, lds, sts, cx, hps, dps, acc):
    if pairp(ks):
        return xa_air_opt_lv_u_routes(tail(ks), lds, sts, cx, hps, dps, xa_air_opt_lv_u_route(tail(lds.get(head(ks))), cx, hps, dps, acc))
    elif pairp(sts):
        return xa_air_opt_lv_u_routes(None, lds, tail(sts), cx, hps, dps, xa_air_opt_lv_u_route(tail(head(sts)), cx, hps, dps, acc))
    else:
        return acc

# Rebinds every routed vector (names `ns` of map `rm`) in the dispatch block as `(l.select c v v)` (c any dispatch b1),
# a fresh value whose live range spans only the call-free vector loop, so the backend keeps the base in a register (the
# original value usually lives across the scalar loop's calls and is spilled, which forces memory-staged vector
# stores). A header parameter's rebinding becomes its vector-header entry argument (the invariant parameter then folds
# into it), an outside value's is bound in the codegen environment. Returns (list env vh-args ms).
def xa_air_opt_lv_u_rsel(ns, rm, c, hps, ms, fx, env, args):
    if (ns is None):
        return [env, args, ms]
    else:
        e = xa_air_opt_loop_emit(ms, "lv_rb", "val", "l.select", [c, rm.get(head(ns)), rm.get(head(ns))], fx)
        j = xa_air_opt_loop_param_idx(hps, head(ns), 0)
        return xa_air_opt_lv_u_rsel(tail(ns), rm, c, hps, tail(e), fx, (env if (j >= 0) else map_put(env, head(ns), head(e))), (xa_air_opt_lv_set_nth(args, j, head(e), 0, None) if (j >= 0) else args))

# Environment `env` extended with the entries `ks` of map `m`.
def xa_air_opt_lv_u_env_plus_(ks, m, env):
    if (ks is None):
        return env
    else:
        return xa_air_opt_lv_u_env_plus_(tail(ks), m, map_put(env, head(ks), m.get(head(ks))))

# Shared dispatch prefix of a trace or SLP rewrite: stage D1 (xa-air-opt-lv-u-d1, at least `m` vector iterations) and
# the trace checks hoisted into D2 over IV bits [X0, XL + span]. Returns (list d1 hb), hb = (conds . ms), or nil.
def xa_air_opt_lv_u_pfx(fx, iv, dk, cx, wa, slp_p, m: int):
    d1 = xa_air_opt_lv_u_d1(iv, dk, cx, fx, m)
    ms1 = (None if (d1 is None) else nth(3, d1))
    xs = (None if (d1 is None) else (cons(nth(1, d1), [None, ms1[1], ms1[2]]) if al_num_eq(iv[13], 0) else xa_air_opt_loop_emit(
        [None, ms1[1], ms1[2]],
        "lv_xs",
        "i64",
        "l.add",
        [nth(1, d1), [sym("imm-i"), iv[13]]],
        fx
    )))
    hb = (
        None
        if (xs is None)
        else xa_air_opt_lv_u_hoist(wa[5], cx, nth(0, d1), head(xs), tail(xs), wa[3], slp_p)
    )
    if (hb is None):
        return None
    else:
        return [d1, hb]

# D2 tail shared by the single- and dual-width builds over the D2 conditions `conds` and state `ms`: their conjunction
# (nil when there are none) and the routed vector rebinds (xa-air-opt-lv-u-rsel), selected on that conjunction or on
# the D1 condition `c1`. Returns (list a2 rsel dps).
def xa_air_opt_lv_u_d2(fx, lp, dk, cx, wa, conds, ms, c1):
    a2 = (None if (conds is None) else xa_air_opt_loop_all(conds, ms, fx))
    ms2a = (ms if (a2 is None) else tail(a2))
    hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]))
    dps = xa_air_opt_loop_param_vars(dk[1], None)
    rm = xa_air_opt_lv_u_routes(map_keys(wa[3]), wa[3], wa[4], cx, hps, dps, {})
    return [
        a2,
        xa_air_opt_lv_u_rsel(map_keys(rm), rm, (c1 if (a2 is None) else head(a2)), hps, ms2a, fx, {}, dps),
        dps
    ]

# Builds and assembles a trace or SLP rewrite: dispatch stages D1 (trip and limit) and D2 (writability probes,
# bounds checks hoisted over IV bits [X0, XL + span], SLP disjointness, NaN tests and broadcasts), the vector header
# `X <= XL` and the SLP or trace body. `cm` lets the body commute add/mul over hoisted broadcasts; such a body, and any
# body of several lane groups, must fit the register budget (xa-air-opt-lv-press-ok-p). A D2 that hoists a
# writability probe is an `lv-wdisp` dispatch of an `lv-wfh` vector header, so ACR revocation sends it to the
# checked loop. Returns (new-fn . vhdr-name) or nil.
def xa_air_opt_lv_u_build(fn, fx, lp, iv, dk, cx, plan, wa, cm):
    w128 = (2 if (plan is None) else xa_air_opt_lv_vf(plan[0]))
    pf = xa_air_opt_lv_u_pfx(fx, iv, dk, cx, wa, al_bool((not (plan is None))), (3 if (plan is None) else (1 if (w128 >= 16) else 2)))
    d1 = head(pf)
    hb = nth(1, pf)
    vty = (None if (plan is None) else [sym("vec"), plan[0], w128])
    sp = (None if (pf is None) else ([head(hb), tail(hb), {}] if (plan is None) else xa_air_opt_lv_slp_pre(plan[3], plan[4], (plan[6] if al_truthy(cm) else None), cx, vty, tail(hb), head(hb), (map_put({}, "cm", True) if al_truthy(cm) else {}))))
    if (sp is None):
        return None
    else:
        tk0 = (nth(1, sp))[1]
        d2_nm = xa_air_opt_loop_fresh_blk(lp[5], "_lve", 0, fx[1], tk0)
        vb_nm = xa_air_opt_loop_fresh_blk(lp[5], "_vb", 0, fx[1], map_put(tk0, d2_nm, True))
        d2 = xa_air_opt_lv_u_d2(fx, lp, dk, cx, wa, nth(0, sp), nth(1, sp), nth(2, d1))
        a2 = nth(0, d2)
        rsel = nth(1, d2)
        dps = nth(2, d2)
        ms2 = nth(2, rsel)
        hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]))
        vh = xa_air_opt_lv_mk_vhdr(
            lp,
            iv,
            fx,
            nth(1, d1),
            None,
            vb_nm,
            None,
            map_put(map_put(ms2[1], d2_nm, True), vb_nm, True)
        )
        env0 = xa_air_opt_lv_u_env_plus_(map_keys(nth(0, rsel)), nth(0, rsel), xa_air_opt_loop_am_from(hps, nth(2, vh), {}))
        wc = xa_air_opt_lv_u_run(lp, iv, fx, env0, nth(5, vh))
        vbr = (None if (wc is None) else xa_air_opt_lv_u_body(vb_nm, vh, wc, plan, cx, nth(2, sp), iv, w128))
        vb0 = (None if (vbr is None) else head(vbr))
        vb = (
            vb0
            if ((vb0 is None) or
                (plan is None) or
                al_truthy(xa_air_opt_lv_press_ok_p(vb0, vh, nth(2, sp), fx, cm, pairp(tail(plan[2])))))
            else None
        )
        if (vb is None):
            return None
        else:
            href = [sym("blk-ref"), lp[5], dps]
            vref = [sym("blk-ref"), nth(1, vh), nth(1, rsel)]
            wf = (xa_air_opt_lv_u_has_w_p(wa[5]) if (not (a2 is None)) else None)
            b1 = xa_air_opt_loop_disp_blk(
                dk,
                nth(3, d1),
                xa_air_mk_term("br", [nth(2, d1), [sym("blk-ref"), d2_nm, None], href], None, None)
            )
            b2 = xa_air_mk_blk(
                -1,
                d2_nm,
                None,
                xa_air_list_to_vec(reverse(ms2[0])),
                (
                    xa_air_opt_loop_jump(vref)
                    if (a2 is None)
                    else xa_air_mk_term("br", [head(a2), vref, href], None, None)
                ),
                (["lv-wdisp"] if al_truthy(wf) else None)
            )
            vhb = (xa_air_opt_lv_mark_wfh(nth(0, vh)) if al_truthy(wf) else nth(0, vh))
            return cons(xa_air_opt_loop_assemble(fn, fx, lp, {}, [b1, b2, vhb, vb], dk[0]), nth(1, vh))

# NaN tests of a dual-width SLP dispatch: an ordered self-comparison per plain scalar of `nn` that is an invariant
# leaf of `invs`, marked "nn:" in `bm` for xa-air-opt-lv-sv-comm-p (skipping keys already marked).
def xa_air_opt_lv_slp_nn(nn, invs, cx, ms, conds, bm):
    if (nn is None):
        return [conds, ms, bm]
    else:
        key = str(head(nn))
        ri = (
            xa_air_opt_lv_ev(head(nn), cx, None, ms, None, 0)
            if ((not (("nn:" + key) in bm)) and al_truthy(xa_air_opt_lv_mem_op_p(head(nn), invs)))
            else None
        )
        ce = (
            None
            if ((ri is None) or al_truthy(nth(3, ri)))
            else xa_air_opt_loop_emit(
                nth(1, ri),
                "lv_nn",
                "b1",
                "l.fcmp",
                [[sym("imm-sym"), "oeq"], nth(0, ri), nth(0, ri)],
                cx[1]
            )
        )
        if (ce is None):
            return xa_air_opt_lv_slp_nn(tail(nn), invs, cx, ms, conds, bm)
        else:
            return xa_air_opt_lv_slp_nn(tail(nn), invs, cx, tail(ce), cons(head(ce), conds), map_put(bm, ("nn:" + key), True))

# One arm of a dual-width SLP rewrite at `w` lanes per vector: the vector header `X <= lim` (its exit redirected to
# the `v.zeroupper` block `vz-nm` when given), a preheader `pre-nm` broadcasting each pre-materialized invariant leaf
# of `plan` (from `scmap`) at that width, and the SLP body. Returns (list vhdr-blk pre-blk body-blk vh-name taken hvars) or nil.
def xa_air_opt_lv_u_arm(fx, lp, iv, cx, plan, w: int, lim, pre_nm, vb_nm, vz_nm, bm0, scmap, rsel, memo, taken):
    hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]))
    vh = xa_air_opt_lv_mk_vhdr(lp, iv, fx, lim, None, vb_nm, None, taken)
    bc = xa_air_opt_lv_slp_bcast(plan[4], scmap, [sym("vec"), plan[0], w], [None, nth(5, vh), memo], bm0, fx)
    bm = tail(bc)
    env0 = xa_air_opt_lv_u_env_plus_(map_keys(nth(0, rsel)), nth(0, rsel), xa_air_opt_loop_am_from(hps, nth(2, vh), {}))
    wc = xa_air_opt_lv_u_run(lp, iv, fx, env0, head(bc)[1])
    vbr = (None if (wc is None) else xa_air_opt_lv_u_body(vb_nm, vh, wc, plan, cx, bm, iv, w))
    wide_p = al_bool((w > xa_air_opt_lv_vf(plan[0])))
    if ((vbr is None) or
        (not al_truthy(xa_air_opt_lv_press_ok_p(head(vbr), vh, bm, fx, (wide_p if al_truthy(wide_p) else al_bool(("cm" in bm))), pairp(tail(plan[2])))))):
        return None
    else:
        return [
            (nth(0, vh) if (vz_nm is None) else xa_air_opt_lv_avx2_hexit(nth(0, vh), vz_nm)),
            xa_air_mk_blk(
                -1,
                pre_nm,
                None,
                xa_air_list_to_vec(reverse(head(bc)[0])),
                xa_air_opt_loop_jump([sym("blk-ref"), nth(1, vh), nth(1, rsel)]),
                None
            ),
            head(vbr),
            nth(1, vh),
            tail(vbr),
            nth(2, vh)
        ]

# Fresh block names #(d2 sel p4 p2 vb4 vb2 vz taken) of a dual-width rewrite of loop `lp`, `taken` extended with all.
def xa_air_opt_lv_u_dual_names(lp, fx, taken):
    h = lp[5]
    bi = fx[1]
    n0 = xa_air_opt_loop_fresh_blk(h, "_lve", 0, bi, taken)
    t0 = map_put(taken, n0, True)
    n1 = xa_air_opt_loop_fresh_blk(h, "_lvx", 0, bi, t0)
    t1 = map_put(t0, n1, True)
    n2 = xa_air_opt_loop_fresh_blk(h, "_vp", 0, bi, t1)
    t2 = map_put(t1, n2, True)
    n3 = xa_air_opt_loop_fresh_blk(h, "_vp", 0, bi, t2)
    t3 = map_put(t2, n3, True)
    n4 = xa_air_opt_loop_fresh_blk(h, "_vb", 0, bi, t3)
    t4 = map_put(t3, n4, True)
    n5 = xa_air_opt_loop_fresh_blk(h, "_vb", 0, bi, t4)
    t5 = map_put(t4, n5, True)
    n6 = xa_air_opt_loop_fresh_blk(h, "_vz", 0, bi, t5)
    return [n0, n1, n2, n3, n4, n5, n6, map_put(t5, n6, True)]

# Dual-width SLP rewrite of `plan` (128-bit, `w128` lanes) and `plan4` (256-bit, `2 * w128` lanes): D1 and D2 with
# disjointness, scalar guards, and NaN tests in D2, then an `lv-avx2` select between the 256-bit arm and 128-bit arm.
# Returns (new-fn . (vh2-name vh4-name)) or nil.
def xa_air_opt_lv_u_dual(fn, fx, lp, iv, dk, cx, plan, plan4, wa, cm):
    w128 = xa_air_opt_lv_vf(plan[0])
    pf = xa_air_opt_lv_u_pfx(fx, iv, dk, cx, wa, True, 2)
    d1 = head(pf)
    hb = nth(1, pf)
    sp = (
        None
        if (pf is None)
        else xa_air_opt_lv_slp_pre(plan[3], plan[4], (plan[6] if al_truthy(cm) else None), cx, None, tail(hb), head(hb), (map_put({}, "cm", True) if al_truthy(cm) else {}))
    )
    if (sp is None):
        return None
    else:
        d2 = xa_air_opt_lv_u_d2(fx, lp, dk, cx, wa, nth(0, sp), nth(1, sp), nth(2, d1))
        rsel = nth(1, d2)
        ms2 = nth(2, rsel)
        nm = xa_air_opt_lv_u_dual_names(lp, fx, ms2[1])
        arm2 = xa_air_opt_lv_u_arm(fx, lp, iv, cx, plan, w128, nth(1, d1), nm[3], nm[5], None, nth(2, sp), nth(3, sp), rsel, ms2[2], nm[7])
        arm4 = (
            None
            if (arm2 is None)
            else xa_air_opt_lv_u_arm(fx, lp, iv, cx, plan4, al_wrap((2 * w128)), (nth(4, d1) if al_eq(plan[5], sym("s")) else nth(1, d1)), nm[2], nm[4], nm[6], nth(2, sp), nth(3, sp), rsel, ms2[2], nth(4, arm2))
        )
        if (arm4 is None):
            return None
        else:
            return xa_air_opt_lv_u_dual_asm(fn, fx, lp, dk, wa, d1, d2, nm, arm2, arm4)

# Blocks of a dual-width rewrite (D2 conjunction, rebinds and dispatch parameters `d2`, names `nm`, arms `arm2` and
# `arm4`) assembled into the function: D1, D2 (an `lv-wdisp` dispatch when it probes writability), the select, the
# 256-bit preheader, header, body and `v.zeroupper` exit, then the 128-bit preheader, header and body (both headers
# `lv-wfh` under a writability dispatch). Returns (new-fn . (vh2-name vh4-name)).
def xa_air_opt_lv_u_dual_asm(fn, fx, lp, dk, wa, d1, d2, nm, arm2, arm4):
    a2 = nth(0, d2)
    ms2 = nth(2, nth(1, d2))
    href = [sym("blk-ref"), lp[5], nth(2, d2)]
    sref = [sym("blk-ref"), nm[1], None]
    wf = (xa_air_opt_lv_u_has_w_p(wa[5]) if (not (a2 is None)) else None)
    sel = xa_air_opt_lv_avx2_sel(nm[1], nm[2], nm[3], nth(4, arm4), fx)
    b1 = xa_air_opt_loop_disp_blk(
        dk,
        nth(3, d1),
        xa_air_mk_term("br", [nth(2, d1), [sym("blk-ref"), nm[0], None], href], None, None)
    )
    b2 = xa_air_mk_blk(
        -1,
        nm[0],
        None,
        xa_air_list_to_vec(reverse(ms2[0])),
        (
            xa_air_opt_loop_jump(sref)
            if (a2 is None)
            else xa_air_mk_term("br", [head(a2), sref, href], None, None)
        ),
        (["lv-wdisp"] if al_truthy(wf) else None)
    )
    vz = xa_air_opt_lv_avx2_vz(nm[6], lp[5], nth(5, arm4))
    h4 = (xa_air_opt_lv_mark_wfh(nth(0, arm4)) if al_truthy(wf) else nth(0, arm4))
    h2 = (xa_air_opt_lv_mark_wfh(nth(0, arm2)) if al_truthy(wf) else nth(0, arm2))
    return cons(
        xa_air_opt_lv_avx2_eff(
            xa_air_opt_loop_assemble(
                fn,
                fx,
                lp,
                {},
                [b1, b2, head(sel), nth(1, arm4), h4, nth(2, arm4), vz, nth(1, arm2), h2, nth(2, arm2)],
                dk[0]
            )
        ),
        [nth(3, arm2), nth(3, arm4)]
    )

# Vector header block `b` with the `lv-wfh` mark added (the fast header ACR revocation must find unreachable).
def xa_air_opt_lv_mark_wfh(b):
    return xa_air_mk_blk(
        xa_air_blk_id(b),
        xa_air_blk_name(b),
        xa_air_blk_params(b),
        xa_air_blk_insts(b),
        xa_air_blk_term(b),
        cons("lv-wfh", xa_air_blk_attrs(b))
    )

# True when the check records `chks` hold a writability probe ('w): the dispatch then proves ownership once for the
# whole vector loop, so ACR revocation (xa-air-opt-loop-unforce-fn) must be able to route it to the checked loop.
def xa_air_opt_lv_u_has_w_p(chks):
    if (chks is None):
        return None
    elif al_eq(head(head(chks)), sym("w")):
        return True
    else:
        return xa_air_opt_lv_u_has_w_p(tail(chks))

# SLP rewrite of `plan`: a dual-width rewrite with the 256-bit `plan4` when given and both bodies fit the register
# budget (commuted hoisted broadcasts first), else the 128-bit rewrite with commuted hoisted broadcasts
# (xa-air-opt-lv-sv-comm-p) first, then, when that body would exceed the register budget, with in-body re-broadcasts.
# Returns (new-fn . vhdr-name), vhdr-name the list of both vector headers for a dual-width rewrite, or nil.
def xa_air_opt_lv_u_slp(fn, fx, lp, iv, dk, cx, plan, wa, plan4):
    d0 = (
        None
        if (plan4 is None)
        else xa_air_opt_lv_u_dual(fn, fx, lp, iv, dk, cx, plan, plan4, wa, True)
    )
    d = (
        d0
        if ((not (d0 is None)) or (plan4 is None))
        else xa_air_opt_lv_u_dual(fn, fx, lp, iv, dk, cx, plan, plan4, wa, None)
    )
    if (not (d is None)):
        return d
    else:
        r = xa_air_opt_lv_u_build(fn, fx, lp, iv, dk, cx, plan, wa, True)
        if (r is None):
            return xa_air_opt_lv_u_build(fn, fx, lp, iv, dk, cx, plan, wa, None)
        else:
            return r

# The plan of a two-latch trace when it also runs 256-bit vectors (every lane group a multiple of 2*vf lanes and
# every value-tree op supported at 256-bit width by xa-air-opt-lv-w4-ety-p), else nil.
def xa_air_opt_lv_w4_plan(plan):
    if ((not (plan is None)) and
        al_truthy(xa_air_opt_lv_w4_ety_p(plan[0], plan[2])) and
        al_truthy(xa_air_opt_lv_w4_gs_p(plan[2], al_wrap((2 * xa_air_opt_lv_vf(plan[0])))))):
        return plan
    else:
        return None

# True when lane groups `gs` of element type `ety` have a register-resident 256-bit form for every value-tree op: any
# `f64` tree, `i64` add/xor/or, `f32` add/mul/fma, or `i32`/`i8` xor/or (copies and fills always qualify).
def xa_air_opt_lv_w4_ety_p(ety, gs):
    if al_equal(ety, "f64"):
        return True
    elif al_equal(ety, "i64"):
        return xa_air_opt_lv_w4_ops_p(xa_air_opt_lv_ms_trees(gs, None), ["v.add", "v.xor", "v.or"])
    elif al_equal(ety, "f32"):
        return xa_air_opt_lv_w4_ops_p(xa_air_opt_lv_ms_trees(gs, None), ["v.add", "v.mul", "v.fma"])
    elif (al_equal(ety, "i32") or al_equal(ety, "i8")):
        return xa_air_opt_lv_w4_ops_p(xa_air_opt_lv_ms_trees(gs, None), ["v.xor", "v.or"])
    else:
        return None

# True when every op node of the value trees in worklist `wl` is in `allow` (no unary node).
def xa_air_opt_lv_w4_ops_p(wl, allow):
    if (wl is None):
        return True
    elif (head(wl) is None):
        return xa_air_opt_lv_w4_ops_p(tail(wl), allow)
    elif al_eq(head(head(wl)), sym("o")):
        return (
            xa_air_opt_lv_w4_ops_p(cons(nth(2, head(wl)), cons(nth(3, head(wl)), tail(wl))), allow)
            if al_truthy(xa_air_opt_licm_str_in_p(nth(1, head(wl)), allow))
            else None
        )
    elif al_eq(head(head(wl)), sym("f")):
        return (
            xa_air_opt_lv_w4_ops_p(append(tail(tail(head(wl))), tail(wl)), allow)
            if al_truthy(xa_air_opt_licm_str_in_p(nth(1, head(wl)), allow))
            else None
        )
    elif al_eq(head(head(wl)), sym("u")):
        return None
    else:
        return xa_air_opt_lv_w4_ops_p(tail(wl), allow)

# True when every lane group of `gs` holds a multiple of `w256` lanes.
def xa_air_opt_lv_w4_gs_p(gs, w256: int):
    if (gs is None):
        return True
    elif ((w256 > 0) and al_num_eq((head(gs)[0] % w256), 0)):
        return xa_air_opt_lv_w4_gs_p(tail(gs), w256)
    else:
        return None

# True when the vector body `vb` under the vector header `vh` fits the register budget (xa-air-opt-lv-press): once
# `strict` (commuted broadcasts) or `multi` (several lane groups), at most 14 XMM values (x86-64 allocates 15), and
# with several lane groups at most 11 GPR values (all x86-64 allocates: a spilled vector base would force
# memory-staged vector accesses).
def xa_air_opt_lv_press_ok_p(vb, vh, bm, fx, strict, multi):
    p = xa_air_opt_lv_press(vb, vh, bm, fx)
    return (
        (al_bool((not (al_truthy(strict) or al_truthy(multi)))) or al_bool((head(p) <= 14))) and
        (al_bool((not al_truthy(multi))) or al_bool((tail(p) <= 11)))
    )

# Peak register demand (xmm . gpr) of the vector body `vb` under the vector header `vh`, after the repeated pure
# computations the cleanup's GVN merges (xa-air-opt-lv-press-gvn, the header's included): every value the body reads
# but does not define (hoisted broadcasts, vector bases, header parameters, invariants) counts once as live around the
# whole loop, plus the most body values live at once (backward scan from the latch jump, dead values dropped), plus
# one GPR for the header's limit; vector and `f64` values count as XMM and every other value as GPR.
def xa_air_opt_lv_press(vb, vh, bm, fx):
    hi = xa_air_blk_insts(nth(0, vh))
    hg = xa_air_opt_lv_press_gvn(hi, 0, al_len(hi), {}, {}, None)
    bi = xa_air_blk_insts(vb)
    g = xa_air_opt_lv_press_gvn(bi, 0, al_len(bi), nth(1, hg), nth(2, hg), None)
    insts = xa_air_list_to_vec(reverse(nth(0, g)))
    n = al_len(insts)
    bt = xa_air_opt_lv_press_defs(insts, 0, n, {})
    pt = xa_air_opt_lv_press_ds(xa_air_blk_params(nth(0, vh)), {})
    ta = xa_air_term_args(xa_air_blk_term(vb))
    ja = (
        xa_air_opt_subst_ops(nth(2, head(ta)), nth(1, g), None)
        if al_truthy(xa_air_opt_loop_ref_p(head(ta)))
        else None
    )
    s0 = xa_air_opt_lv_press_use(ja, bt, pt, bm, fx, [{}, {}, {}, {}, 0, 0])
    s = xa_air_opt_lv_press_scan(insts, n, bt, pt, bm, fx, s0)
    return cons(al_wrap((s[4] + al_len(s[2]))), al_wrap((al_wrap((s[5] + al_len(s[3]))) + 1)))

# Instructions of insts[i..n) (renamed through `cn`) without the repeats of a pure single-result computation (same
# opcode, operands and attributes as an earlier one in `seen`), whose uses go to the first: returns
# (list reversed-insts cn seen).
def xa_air_opt_lv_press_gvn(insts, i: int, n: int, cn, seen, acc):
    if (i >= n):
        return [acc, cn, seen]
    else:
        si = xa_air_opt_subst_inst(al_vec_ref(insts, i), cn)
        ds = xa_air_inst_dsts(si)
        op = xa_air_opt_licm_opstr(xa_air_inst_op(si))
        key = (
            str([op, xa_air_inst_args(si), xa_air_inst_attrs(si)])
            if (pairp(ds) and (tail(ds) is None) and al_eq(xa_air_opt_licm_op_class(op), sym("pure")))
            else None
        )
        old = (None if (key is None) else seen.get(key))
        if (not (old is None)):
            return xa_air_opt_lv_press_gvn(insts, al_wrap((i + 1)), n, map_put(cn, nth(0, head(ds)), old), seen, acc)
        elif (key is None):
            return xa_air_opt_lv_press_gvn(insts, al_wrap((i + 1)), n, cn, seen, cons(si, acc))
        else:
            return xa_air_opt_lv_press_gvn(insts, al_wrap((i + 1)), n, cn, map_put(seen, key, [sym("var"), nth(0, head(ds))]), cons(si, acc))

# Backward pressure scan over insts[0..i) from state #(lx lg ox og px pg), skipping instructions whose results are all
# dead: at each kept instruction its destinations are live together with every body value live after it (the peaks
# px / pg take the counts), then they die above their definition and its operands become live.
def xa_air_opt_lv_press_scan(insts, i: int, bt, pt, bm, fx, s):
    if (i <= 0):
        return s
    else:
        ins = al_vec_ref(insts, al_wrap((i - 1)))
        ds = xa_air_opt_lv_press_dnames(xa_air_inst_dsts(ins), None)
        if (pairp(ds) and (not al_truthy(xa_air_opt_lv_press_live_p(ds, s)))):
            return xa_air_opt_lv_press_scan(insts, al_wrap((i - 1)), bt, pt, bm, fx, s)
        else:
            s1 = xa_air_opt_lv_press_use(ds, bt, pt, bm, fx, s)
            nx = al_len(s1[0])
            ng = al_len(s1[1])
            s2 = xa_air_opt_lv_press_kill(ds, [s1[0], s1[1], s1[2], s1[3], (nx if (nx > s1[4]) else s1[4]), (ng if (ng > s1[5]) else s1[5])])
            return xa_air_opt_lv_press_scan(insts, al_wrap((i - 1)), bt, pt, bm, fx, xa_air_opt_lv_press_use(xa_air_inst_args(ins), bt, pt, bm, fx, s2))

# True when a destination operand of `ds` is live in the body sets of scan state `s`.
def xa_air_opt_lv_press_live_p(ds, s):
    if (ds is None):
        return None
    elif ((nth(1, head(ds)) in s[0]) or (nth(1, head(ds)) in s[1])):
        return True
    else:
        return xa_air_opt_lv_press_live_p(tail(ds), s)

# Scan state `s` after the operands `as` are read: body values (typed in `bt`) join the live sets lx (XMM) / lg
# (GPR), values from outside the body the whole-loop sets ox / og (classes from xa-air-opt-lv-press-of).
def xa_air_opt_lv_press_use(as_, bt, pt, bm, fx, s):
    if (as_ is None):
        return s
    elif (not al_truthy(xa_air_opt_licm_var_p(head(as_)))):
        return xa_air_opt_lv_press_use(tail(as_), bt, pt, bm, fx, s)
    else:
        nm = nth(1, head(as_))
        c = xa_air_opt_lv_press_of(nm, bt, pt, bm, fx)
        j = ((0 if (nm in bt) else 2) if al_eq(c, sym("x")) else (1 if (nm in bt) else 3))
        return xa_air_opt_lv_press_use(tail(as_), bt, pt, bm, fx, xa_air_opt_lv_ps_set(s, j, map_put(al_vec_ref(s, j), nm, True)))

# Scan state `s` with the destination operands `ds` removed from the live body sets.
def xa_air_opt_lv_press_kill(ds, s):
    if (ds is None):
        return s
    else:
        nm = nth(1, head(ds))
        return xa_air_opt_lv_press_kill(tail(ds), [
            (map_del(s[0], nm) if (nm in s[0]) else s[0]),
            (map_del(s[1], nm) if (nm in s[1]) else s[1]),
            s[2],
            s[3],
            s[4],
            s[5]
        ])

# Pressure scan state `s` with field j (0..5) replaced by `v`.
def xa_air_opt_lv_ps_set(s, j: int, v):
    return [
        (v if al_num_eq(j, 0) else s[0]),
        (v if al_num_eq(j, 1) else s[1]),
        (v if al_num_eq(j, 2) else s[2]),
        (v if al_num_eq(j, 3) else s[3]),
        (v if al_num_eq(j, 4) else s[4]),
        (v if al_num_eq(j, 5) else s[5])
    ]

# Operands `(var name)` of the destination list `ds`.
def xa_air_opt_lv_press_dnames(ds, acc):
    if (ds is None):
        return reverse(acc)
    else:
        return xa_air_opt_lv_press_dnames(tail(ds), cons([sym("var"), nth(0, head(ds))], acc))

# Type map (name -> type) of the destinations of insts[i..n), added to `m`.
def xa_air_opt_lv_press_defs(insts, i: int, n: int, m):
    if (i >= n):
        return m
    else:
        return xa_air_opt_lv_press_defs(insts, al_wrap((i + 1)), n, xa_air_opt_lv_press_ds(xa_air_inst_dsts(al_vec_ref(insts, i)), m))

# Type map `m` extended with the (name type ...) entries of a destination or parameter list.
def xa_air_opt_lv_press_ds(ds, m):
    if (ds is None):
        return m
    else:
        return xa_air_opt_lv_press_ds(tail(ds), map_put(m, nth(0, head(ds)), nth(1, head(ds))))

# Register class ('x XMM or 'g GPR) of a value the vector body reads: its body type (`bt`), else its
# vector-header parameter type (`pt`), a hoisted broadcast (marked "bc:" in `bm`), else its function-wide type.
def xa_air_opt_lv_press_of(nm, bt, pt, bm, fx):
    return xa_air_opt_lv_press_cls((bt.get(nm) if (nm in bt) else (pt.get(nm) if (nm in pt) else ([sym("vec")] if (("bc:" + nm) in bm) else xa_air_opt_licm_type_of(nm, fx[2])))))

# Register class of a value type: 'x for vector and floating-point types, else 'g (`b1` results live in GPRs too).
def xa_air_opt_lv_press_cls(ty):
    if pairp(ty):
        return sym("x")
    elif (al_equal(ty, "f64") or al_equal(ty, "f32")):
        return sym("x")
    else:
        return sym("g")

# Per-iteration change of byte-position root `r` (a canonical form) when the IV's raw bits advance by `c`: c for those
# bits (or an untagged IV itself), 0 for IV-free roots, sums and differences of changes, a change of 8k through an
# exact untagging, eight times the change through ('x8 r); nil when unknown.
def xa_air_opt_lv_dv(r, cx, c: int, d: int):
    if (r is None):
        return 0
    elif (d > 12):
        return None
    elif (al_eq(head(r), sym("bits")) and al_equal(nth(1, r), [sym("hp"), cx[4]])):
        if al_truthy(cx[5]):
            return c
        else:
            return None
    elif (al_eq(head(r), sym("hp")) and al_equal(nth(1, r), cx[4])):
        if al_truthy(cx[5]):
            return None
        else:
            return c
    elif (al_eq(head(r), sym("add")) or al_eq(head(r), sym("sub"))):
        return xa_air_opt_lv_dv2(r, cx, c, d)
    elif (al_eq(head(r), sym("sar")) or al_eq(head(r), sym("x8")) or al_eq(head(r), sym("x4"))):
        return xa_air_opt_lv_dv1(r, cx, c, d)
    elif (al_eq(head(r), sym("o")) or al_eq(head(r), sym("hp"))):
        return 0
    elif (al_eq(head(r), sym("bits")) and
        pairp(nth(1, r)) and
        (al_eq(head(nth(1, r)), sym("o")) or al_eq(head(nth(1, r)), sym("hp")))):
        return 0
    elif (al_eq(head(r), sym("v")) and
        al_truthy((
            lambda e:
                (pairp(e) and al_bool((nth(3, e) is None)))
        )(xa_air_opt_lv_ev([sym("var"), nth(1, r)], cx, None, xa_air_opt_loop_ms({}), None, 0)))):
        return 0
    else:
        return None

# Change of an untagging ('sar r) (exact when the inner change is a multiple of 8) or a scaling ('x8 / 'x4 r) for
# xa-air-opt-lv-dv.
def xa_air_opt_lv_dv1(r, cx, c: int, d: int):
    x = xa_air_opt_lv_dv(nth(1, r), cx, c, al_wrap((d + 1)))
    if (not numberp(x)):
        return None
    elif al_eq(head(r), sym("x8")):
        return al_wrap((8 * x))
    elif al_eq(head(r), sym("x4")):
        return al_wrap((4 * x))
    elif al_num_eq((x & 7), 0):
        return al_wrap((x // 8))
    else:
        return None

# Change of a sum or difference root for xa-air-opt-lv-dv.
def xa_air_opt_lv_dv2(r, cx, c: int, d: int):
    x = xa_air_opt_lv_dv(nth(1, r), cx, c, al_wrap((d + 1)))
    y = xa_air_opt_lv_dv(nth(2, r), cx, c, al_wrap((d + 1)))
    if (numberp(x) and numberp(y)):
        if al_eq(head(r), sym("add")):
            return al_wrap((x + y))
        else:
            return al_wrap((x - y))
    else:
        return None

# One-lane groups #(u lanes dterm droot trees es c0 early) of the single-latch store entries `es`: each stores element
# type `ety` at a root advancing `eb` bytes per iteration (IV raw step `c`) and has a value tree. Returns them or nil.
def xa_air_opt_lv_s_gbuild(es, cx, c: int, u: int, eb: int, ety, lds, acc):
    if (es is None):
        return reverse(acc)
    else:
        e = head(es)
        t0 = (
            xa_air_opt_lv_vt(nth(8, e), cx, ety, lds, 0)
            if (al_equal(nth(2, e), ety) and al_equal(xa_air_opt_lv_dv(nth(4, e), cx, c, 0), eb))
            else None
        )
        if (t0 is None):
            return None
        else:
            return xa_air_opt_lv_s_gbuild(tail(es), cx, c, u, eb, ety, lds, cons([u, map_put({}, 0, e), nth(3, e), nth(4, e), [t0], [e], nth(5, e), None], acc))

# SLP plan (xa-air-opt-lv-ms-plan) of a single-latch trace whose lanes are `u` consecutive iterations (IV raw step
# `c`): its one to four stores are raw `eb`-byte lanes of one element type over distinct invariant vectors, each a
# one-lane group advancing `eb` bytes per iteration whose value tree's loads advance likewise, and every trace load is a
# leaf of such a tree. Else nil.
def xa_air_opt_lv_s_plan(ws, cx, c: int, u: int):
    es = xa_air_opt_lv_slp_ents(reverse(ws[4]), cx, None)
    ety = (nth(2, head(es)) if pairp(es) else "")
    eb = xa_air_opt_lv_eb(ety)
    gs = (
        xa_air_opt_lv_s_gbuild(es, cx, c, u, eb, ety, ws[3], None)
        if (pairp(es) and (eb > 0) and (xa_list_len(es) <= 4))
        else None
    )
    return xa_air_opt_lv_ms_plan(gs, ety, u, sym("s"), cx, c, {}, ws[3])

# Element type of the first store in walk state `wa`, or "".
# local
def xa_air_opt_lv_s_ety(wa):
    sts = wa[4]
    s0 = (tail(head(sts)) if pairp(sts) else None)
    a0 = (None if (s0 is None) else head(xa_air_inst_args(s0)))
    if (pairp(a0) and al_eq(head(a0), sym("imm-type"))):
        return str(nth(1, a0))
    else:
        return ""

# Attempts the iteration-lane SLP rewrite of a canonical single-latch loop (`lp`, `iv`) the other families miss
# (fills, copies, multi-store SLP, offset indices, in-place maps, deeper trees over `f64`, `f32`, `i64`, `i32`, `i8`):
# `vf` iterations per 128-bit vector iteration under `X <= L - vf*step`, checks hoisted over `[X0, XL + (vf-1)*step]`;
# plans whose ops also fit 256-bit vectors add the dual-width arm (xa-air-opt-lv-u-dual).
def xa_air_opt_lv_s_try(fn, fx, lp, iv):
    c = iv[5]
    wa = (xa_air_opt_lv_u_run(lp, iv, fx, {}, {}) if al_eq(iv[8], sym("add")) else None)
    vf = (0 if (wa is None) else xa_air_opt_lv_vf(xa_air_opt_lv_s_ety(wa)))
    if (vf <= 0):
        return None
    else:
        lp2 = [lp[0], lp[1], lp[2], lp[3], lp[4], lp[5], wa[8], lp[7]]
        iv2 = [
            iv[0],
            iv[1],
            iv[2],
            iv[3],
            iv[4],
            c,
            iv[6],
            iv[7],
            sym("add"),
            None,
            None,
            None,
            al_wrap((vf * c)),
            al_wrap((al_wrap((vf - 1)) * c))
        ]
        hblk = al_vec_ref(fx[0], lp[0])
        hps = xa_air_blk_params(hblk)
        pwfm = xa_air_opt_lv_u_pwf_map(hps, xa_air_blk_attrs(hblk), {})
        hinv = xa_air_opt_lv_u_hinv(hps, lp2[6], 0, iv[0], {})
        npwf = xa_air_opt_lv_u_pwf_cnt(hps, lp2[6], 0, iv[0], pwfm, 0)
        dk = xa_air_opt_loop_disp(lp2, fx, {})
        cx = [lp2, fx, dk[2], wa[1], iv[1], iv[2], hinv]
        plan = (
            xa_air_opt_lv_s_plan(wa, cx, c, vf)
            if al_num_eq(al_wrap((al_len(hinv) + npwf)), al_wrap((xa_list_len(hps) - 1)))
            else None
        )
        plan4 = (
            xa_air_opt_lv_s_plan(wa, cx, c, al_wrap((2 * vf)))
            if ((not (plan is None)) and al_truthy(xa_air_opt_lv_w4_ety_p(plan[0], plan[2])))
            else None
        )
        if (plan is None):
            return None
        else:
            return xa_air_opt_lv_u_slp(fn, fx, lp2, iv2, dk, cx, plan, wa, plan4)

# True when a header parameter other than the IV (index `pidx`) is a loop-carried `f64` (not in `hinv`): such a trace
# is bound by its floating-point accumulator chains, which removing checks does not shorten, so trace mode would
# only add its dispatch to every entry.
def xa_air_opt_lv_u_facc_p(hps, hinv, pidx: int, k: int):
    if (hps is None):
        return None
    elif ((not al_num_eq(k, pidx)) and
        al_equal(nth(1, head(hps)), "f64") and
        (not (nth(0, head(hps)) in hinv))):
        return True
    else:
        return xa_air_opt_lv_u_facc_p(tail(hps), hinv, pidx, al_wrap((k + 1)))

# Attempts the hot-path trace / SLP rewrite of the two-latch loop headed by `h` (skipped under preemptive ACR, whose
# header polls are GC safepoints): an SLP plan first, then (unless a single-group plan failed, as before) the scalar
# trace when a check is left to remove and no `f64` accumulator binds the loop. Returns (new-fn . vhdr-name), 'entry
# when the header first needs a preheader, or nil.
def xa_air_opt_lv_u_try(fn, fx, h: int):
    g = (
        None
        if al_truthy(xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn), "acr-preempt"))
        else xa_air_opt_lv_u_guard(h, fx)
    )
    lp0 = (None if (g is None) else xa_air_opt_lv_u_rec(h, g, fx))
    iv = (None if ((lp0 is None) or al_eq(lp0, sym("entry"))) else xa_air_opt_lv_u_iv(lp0, g, fx))
    wa = (None if (iv is None) else xa_air_opt_lv_u_run(lp0, iv, fx, {}, {}))
    if al_eq(lp0, sym("entry")):
        return sym("entry")
    elif (wa is None):
        return None
    else:
        lp = [lp0[0], lp0[1], lp0[2], lp0[3], lp0[4], lp0[5], wa[8], lp0[7]]
        hps = xa_air_blk_params(al_vec_ref(fx[0], h))
        hinv = xa_air_opt_lv_u_hinv(hps, lp[6], 0, iv[0], {})
        dk = xa_air_opt_loop_disp(lp, fx, {})
        cx = [lp, fx, dk[2], wa[1], iv[1], iv[2], hinv]
        plan = (
            xa_air_opt_lv_slp_plan(wa, cx)
            if al_num_eq(al_len(hinv), al_wrap((xa_list_len(hps) - 1)))
            else None
        )
        r = (
            None
            if (plan is None)
            else xa_air_opt_lv_u_slp(fn, fx, lp, iv, dk, cx, plan, wa, xa_air_opt_lv_w4_plan(plan))
        )
        if (not (r is None)):
            return r
        elif ((not (plan is None)) and (tail(plan[2]) is None)):
            return None
        elif ((wa[5] is None) or al_truthy(xa_air_opt_lv_u_facc_p(hps, hinv, iv[0], 0))):
            return None
        else:
            return xa_air_opt_lv_u_build(fn, fx, lp, iv, dk, cx, None, wa, None)

# Family-4 fixtures with raw `ptr` bases: a single-latch copy and a two-latch (2x main arm) copy with bounds checks
# on both lane indices. Neither may become SLP code (the dispatch cannot untag or probe a raw pointer).
def xa_air_opt_lv_st_ptr_src():
    return ("  (func lv_ptr1 ((p ptr) (q ptr) (n i64)) -> (i64)\n" + "    (attrs (effects read write trap div noreturn) loop-opt)\n" + "    (block entry ((p ptr) (q ptr) (n i64))\n" + "      (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (x f64) (l.loadx (type f64) p i (i 8) (i 0)))\n" + "      (l.storex (type f64) q i (i 8) (i 0) x)\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2)))\n" + "    (block done ()\n" + "      (ret n)))\n" + "  (func lv_ptr2 ((p ptr) (q ptr) (n i64) (m i64)) -> (i64)\n" + "    (attrs (effects read write trap div noreturn) loop-opt)\n" + "    (block entry ((p ptr) (q ptr) (n i64) (m i64))\n" + "      (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (i2 i64) (l.add i (i 2)))\n" + "      (= (c b1) (l.le i2 n))\n" + "      (br c m0 rem))\n" + "    (block m0 ()\n" + "      (= (i1 i64) (l.add i (i 1)))\n" + "      (= (k0 b1) (l.ult i m))\n" + "      (br k0 m1 oob))\n" + "    (block m1 ()\n" + "      (= (k1 b1) (l.ult i1 m))\n" + "      (br k1 m2 oob))\n" + "    (block m2 ()\n" + "      (= (x0 f64) (l.loadx (type f64) p i (i 8) (i 0)))\n" + "      (= (x1 f64) (l.loadx (type f64) p i1 (i 8) (i 0)))\n" + "      (l.storex (type f64) q i (i 8) (i 0) x0)\n" + "      (l.storex (type f64) q i1 (i 8) (i 0) x1)\n" + "      (jump (hdr i2)))\n" + "    (block rem ()\n" + "      (= (rc b1) (l.lt i n))\n" + "      (br rc r1 done))\n" + "    (block r1 ()\n" + "      (= (rk b1) (l.ult i m))\n" + "      (br rk r2 oob))\n" + "    (block r2 ()\n" + "      (= (y f64) (l.loadx (type f64) p i (i 8) (i 0)))\n" + "      (l.storex (type f64) q i (i 8) (i 0) y)\n" + "      (= (i3 i64) (l.add i (i 1)))\n" + "      (jump (hdr i3)))\n" + "    (block oob () (attrs cold)\n" + "      (trap (sym bounds)))\n" + "    (block done ()\n" + "      (ret n)))\n")

# Main arm of a two-latch fixture `name` over the unique vector `dv` with an ownership probe and four bounds checks;
# lane l loads s[i + l] (or s[j - i - l] when `rev`, which only the scalar trace can run) and stores it, or its
# `sqrt(x) / x` when `math` (an SLP tree of a unary `v.sqrt` under a binary `v.div`).
def xa_air_opt_lv_st_warm(name, rev, math):
    return ("  (func " + name + " ((d val ((kind f64-vec))) (s val ((kind f64-vec))) (j i64) (n i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div noreturn) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (s val ((kind f64-vec))) (j i64) (n i64))\n" + "      (jump (hdr (i 0) d)))\n" + "    (block hdr ((i i64) (dv val ((kind f64-vec)))) (attrs loop-header)\n" + "      (= (i2 i64) (l.add i (i 2)))\n" + "      (= (c b1) (l.le i2 n))\n" + "      (br c mw rem))\n" + "    (block mw ()\n" + "      (= (db i64) (l.val.bits dv))\n" + "      (= (dp i64) (l.sub db (i 5)))\n" + "      (= (w i64) (call.rt (sym rt_w1d_vec_writable) dp))\n" + "      (= (wc b1) (l.ne w (i 0)))\n" + "      (br wc mb oob))\n" + "    (block mb ()\n" + "      (= (sl i64) (l.load (type i64) s (i 3)))\n" + "      (= (dl i64) (l.load (type i64) dv (i 3)))\n" + "      (= (i1 i64) (l.add i (i 1)))\n" + (
        "      (= (s0 i64) (l.sub j i))\n      (= (s1 i64) (l.sub s0 (i 1)))\n"
        if al_truthy(rev)
        else "      (= (s0 i64) (l.add i (i 0)))\n      (= (s1 i64) (l.add i (i 1)))\n"
    ) + "      (= (k0 b1) (l.ult s0 sl))\n" + "      (br k0 m1 oob))\n" + "    (block m1 ()\n" + "      (= (k1 b1) (l.ult s1 sl))\n" + "      (br k1 m2 oob))\n" + "    (block m2 ()\n" + "      (= (k2 b1) (l.ult i dl))\n" + "      (br k2 m3 oob))\n" + "    (block m3 ()\n" + "      (= (k3 b1) (l.ult i1 dl))\n" + "      (br k3 m4 oob))\n" + "    (block m4 ()\n" + "      (= (x0 f64) (l.loadx (type f64) s s0 (i 8) (i 11)))\n" + "      (= (x1 f64) (l.loadx (type f64) s s1 (i 8) (i 11)))\n" + (
        ("      (= (q0 f64) (l.fsqrt x0))\n      (= (y0 f64) (l.fdiv q0 x0))\n" + "      (= (q1 f64) (l.fsqrt x1))\n      (= (y1 f64) (l.fdiv q1 x1))\n" + "      (l.storex (type f64) dv i (i 8) (i 11) y0)\n      (l.storex (type f64) dv i1 (i 8) (i 11) y1)\n")
        if al_truthy(math)
        else "      (l.storex (type f64) dv i (i 8) (i 11) x0)\n      (l.storex (type f64) dv i1 (i 8) (i 11) x1)\n"
    ) + "      (jump (hdr i2 dv)))\n")

# Remainder arm and exits of xa-air-opt-lv-st-warm (one checked lane per trip through the original loop).
def xa_air_opt_lv_st_wrem():
    return ("    (block rem ()\n" + "      (= (rc b1) (l.lt i n))\n" + "      (br rc r1 done))\n" + "    (block r1 ()\n" + "      (= (rl i64) (l.load (type i64) s (i 3)))\n" + "      (= (rk b1) (l.ult i rl))\n" + "      (br rk r2 oob))\n" + "    (block r2 ()\n" + "      (= (y f64) (l.loadx (type f64) s i (i 8) (i 11)))\n" + "      (= (rd i64) (l.load (type i64) dv (i 3)))\n" + "      (= (rk2 b1) (l.ult i rd))\n" + "      (br rk2 r3 oob))\n" + "    (block r3 ()\n" + "      (l.storex (type f64) dv i (i 8) (i 11) y)\n" + "      (= (i3 i64) (l.add i (i 1)))\n" + "      (jump (hdr i3 dv)))\n" + "    (block oob () (attrs cold)\n" + "      (trap (sym bounds)))\n" + "    (block done ()\n" + "      (ret dv)))\n")

# Two-latch fixture `lv_w4`: a 4x main arm probing the unique vector dv and bounds-checking all four lanes of s and dv,
# storing dv[i + l] = sqrt(s[i + l]) / s[i + l] - s[i + l] (one 4-lane group: a dual-width `v.sqrt`, `v.div`, `v.sub`
# tree) before the one-lane remainder arm of xa-air-opt-lv-st-wrem.
def xa_air_opt_lv_st_w4():
    return ("  (func lv_w4 ((d val ((kind f64-vec))) (s val ((kind f64-vec))) (j i64) (n i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div noreturn) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (s val ((kind f64-vec))) (j i64) (n i64))\n      (jump (hdr (i 0) d)))\n" + "    (block hdr ((i i64) (dv val ((kind f64-vec)))) (attrs loop-header)\n" + "      (= (i4 i64) (l.add i (i 4)))\n      (= (c b1) (l.le i4 n))\n      (br c mw rem))\n" + "    (block mw ()\n      (= (db i64) (l.val.bits dv))\n      (= (dp i64) (l.sub db (i 5)))\n" + "      (= (w i64) (call.rt (sym rt_w1d_vec_writable) dp))\n      (= (wc b1) (l.ne w (i 0)))\n      (br wc mb oob))\n" + "    (block mb ()\n      (= (sl i64) (l.load (type i64) s (i 3)))\n      (= (dl i64) (l.load (type i64) dv (i 3)))\n" + "      (= (j1 i64) (l.add i (i 1)))\n      (= (j2 i64) (l.add i (i 2)))\n      (= (j3 i64) (l.add i (i 3)))\n" + "      (= (k0 b1) (l.ult i sl))\n      (br k0 m1 oob))\n" + "    (block m1 () (= (k1 b1) (l.ult j1 sl)) (br k1 m2 oob))\n    (block m2 () (= (k2 b1) (l.ult j2 sl)) (br k2 m3 oob))\n" + "    (block m3 () (= (k3 b1) (l.ult j3 sl)) (br k3 m4 oob))\n    (block m4 () (= (k4 b1) (l.ult i dl)) (br k4 m5 oob))\n" + "    (block m5 () (= (k5 b1) (l.ult j1 dl)) (br k5 m6 oob))\n    (block m6 () (= (k6 b1) (l.ult j2 dl)) (br k6 m7 oob))\n" + "    (block m7 () (= (k7 b1) (l.ult j3 dl)) (br k7 m8 oob))\n" + "    (block m8 ()\n      (= (x0 f64) (l.loadx (type f64) s i (i 8) (i 11)))\n" + "      (= (x1 f64) (l.loadx (type f64) s j1 (i 8) (i 11)))\n      (= (x2 f64) (l.loadx (type f64) s j2 (i 8) (i 11)))\n" + "      (= (x3 f64) (l.loadx (type f64) s j3 (i 8) (i 11)))\n" + "      (= (q0 f64) (l.fsqrt x0))\n      (= (y0 f64) (l.fdiv q0 x0))\n      (= (z0 f64) (l.fsub y0 x0))\n" + "      (= (q1 f64) (l.fsqrt x1))\n      (= (y1 f64) (l.fdiv q1 x1))\n      (= (z1 f64) (l.fsub y1 x1))\n" + "      (= (q2 f64) (l.fsqrt x2))\n      (= (y2 f64) (l.fdiv q2 x2))\n      (= (z2 f64) (l.fsub y2 x2))\n" + "      (= (q3 f64) (l.fsqrt x3))\n      (= (y3 f64) (l.fdiv q3 x3))\n      (= (z3 f64) (l.fsub y3 x3))\n" + "      (l.storex (type f64) dv i (i 8) (i 11) z0)\n      (l.storex (type f64) dv j1 (i 8) (i 11) z1)\n" + "      (l.storex (type f64) dv j2 (i 8) (i 11) z2)\n      (l.storex (type f64) dv j3 (i 8) (i 11) z3)\n" + "      (jump (hdr i4 dv)))\n" + xa_air_opt_lv_st_wrem())

# Single-latch fixture `name` over the `f64-vec` parameters a, b, c and count n: x = a[i], y = c[i], p = x * y, then
# the instruction text `tail` (stores and their values) before the IV step.
def xa_air_opt_lv_st_ms_fn(name, tail_2):
    return ("  (func " + name + " ((a val ((kind f64-vec))) (b val ((kind f64-vec))) (c val ((kind f64-vec))) (n i64)) -> (val)\n" + "    (attrs (effects read write trap div noreturn) loop-opt)\n" + "    (block entry ((a val ((kind f64-vec))) (b val ((kind f64-vec))) (c val ((kind f64-vec))) (n i64))\n" + "      (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (cc b1) (l.lt i n))\n" + "      (br cc body done))\n" + "    (block body ()\n" + "      (= (x f64) (l.loadx (type f64) a i (i 8) (i 11)))\n" + "      (= (y f64) (l.loadx (type f64) c i (i 8) (i 11)))\n" + "      (= (p f64) (l.fmul x y))\n" + tail_2 + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2)))\n" + "    (block done ()\n" + "      (ret a)))\n")

# Single-latch fixture `name` computing d[i] = k OP (s[i + 1] - s[i]) over element type `ety` (`f64` or `i64`), `op`
# the scalar add/mul opcode: its invariant first operand k is a commuted hoisted broadcast in the SLP body.
def xa_air_opt_lv_st_bc_fn(name, ety, op):
    return ("  (func " + name + " ((d val ((kind " + ety + "-vec))) (s val ((kind " + ety + "-vec))) (k " + ety + ") (n i64)) -> (val)\n" + "    (attrs (effects read write trap div noreturn) loop-opt)\n" + "    (block entry ((d val ((kind " + ety + "-vec))) (s val ((kind " + ety + "-vec))) (k " + ety + ") (n i64))\n" + "      (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (cc b1) (l.lt i n))\n" + "      (br cc body done))\n" + "    (block body ()\n" + "      (= (x0 " + ety + ") (l.loadx (type " + ety + ") s i (i 8) (i 11)))\n" + "      (= (x1 " + ety + ") (l.loadx (type " + ety + ") s i (i 8) (i 19)))\n" + "      (= (df " + ety + ") (" + ("l.fsub" if al_equal(ety, "f64") else "l.sub") + " x1 x0))\n" + "      (= (r " + ety + ") (" + op + " k df))\n" + "      (l.storex (type " + ety + ") d i (i 8) (i 11) r)\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2)))\n" + "    (block done ()\n" + "      (ret d)))\n")

# Two-latch fixture `lv_mw2`: a 2x main arm probing the unique vectors dv and ev, bounds-checking both lanes of s, dv
# and ev, and storing dv[i + l] = s[i + l], ev[i + l] = s[i + l]^2 (two lane groups) before a one-lane remainder arm.
def xa_air_opt_lv_st_mw2():
    return ("  (func lv_mw2 ((d val ((kind f64-vec))) (e val ((kind f64-vec))) (s val ((kind f64-vec))) (n i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div noreturn) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (e val ((kind f64-vec))) (s val ((kind f64-vec))) (n i64))\n" + "      (jump (hdr (i 0) d e)))\n" + "    (block hdr ((i i64) (dv val ((kind f64-vec))) (ev val ((kind f64-vec)))) (attrs loop-header)\n" + "      (= (i2 i64) (l.add i (i 2)))\n      (= (c b1) (l.le i2 n))\n      (br c mw rem))\n" + "    (block mw ()\n      (= (db i64) (l.val.bits dv))\n      (= (dp i64) (l.sub db (i 5)))\n" + "      (= (w i64) (call.rt (sym rt_w1d_vec_writable) dp))\n      (= (wc b1) (l.ne w (i 0)))\n      (br wc mx oob))\n" + "    (block mx ()\n      (= (eb i64) (l.val.bits ev))\n      (= (ep i64) (l.sub eb (i 5)))\n" + "      (= (w2 i64) (call.rt (sym rt_w1d_vec_writable) ep))\n      (= (wc2 b1) (l.ne w2 (i 0)))\n      (br wc2 mb oob))\n" + "    (block mb ()\n      (= (sl i64) (l.load (type i64) s (i 3)))\n      (= (dl i64) (l.load (type i64) dv (i 3)))\n" + "      (= (el i64) (l.load (type i64) ev (i 3)))\n      (= (i1 i64) (l.add i (i 1)))\n" + "      (= (k0 b1) (l.ult i sl))\n      (br k0 m1 oob))\n" + "    (block m1 () (= (k1 b1) (l.ult i1 sl)) (br k1 m2 oob))\n    (block m2 () (= (k2 b1) (l.ult i dl)) (br k2 m3 oob))\n" + "    (block m3 () (= (k3 b1) (l.ult i1 dl)) (br k3 m4 oob))\n    (block m4 () (= (k4 b1) (l.ult i el)) (br k4 m5 oob))\n" + "    (block m5 () (= (k5 b1) (l.ult i1 el)) (br k5 m6 oob))\n" + "    (block m6 ()\n      (= (x0 f64) (l.loadx (type f64) s i (i 8) (i 11)))\n" + "      (= (x1 f64) (l.loadx (type f64) s i1 (i 8) (i 11)))\n      (= (y0 f64) (l.fmul x0 x0))\n" + "      (= (y1 f64) (l.fmul x1 x1))\n      (l.storex (type f64) dv i (i 8) (i 11) x0)\n" + "      (l.storex (type f64) dv i1 (i 8) (i 11) x1)\n      (l.storex (type f64) ev i (i 8) (i 11) y0)\n" + "      (l.storex (type f64) ev i1 (i 8) (i 11) y1)\n      (jump (hdr i2 dv ev)))\n" + "    (block rem ()\n      (= (rc b1) (l.lt i n))\n      (br rc r1 done))\n" + "    (block r1 ()\n      (= (rl i64) (l.load (type i64) s (i 3)))\n      (= (rk b1) (l.ult i rl))\n      (br rk r2 oob))\n" + "    (block r2 ()\n      (= (y f64) (l.loadx (type f64) s i (i 8) (i 11)))\n      (= (rd i64) (l.load (type i64) dv (i 3)))\n" + "      (= (rk2 b1) (l.ult i rd))\n      (br rk2 r3 oob))\n" + "    (block r3 ()\n      (l.storex (type f64) dv i (i 8) (i 11) y)\n      (= (i3 i64) (l.add i (i 1)))\n" + "      (jump (hdr i3 dv ev)))\n" + "    (block oob () (attrs cold)\n      (trap (sym bounds)))\n" + "    (block done ()\n      (ret dv)))\n")

# Multi-store and broadcast fixtures: `lv_ms2` stores a[i] = a[i] * c[i] and b[i] = a[i] + c[i] (two lane groups),
# `lv_msraw` reads a[i] back after storing it and `lv_mssame` stores vector a at two roots (both stay scalar), and
# `lv_bcf` / `lv_bci` scale or shift by an `f64` / `i64` invariant first operand.
def xa_air_opt_lv_st_ms_src():
    return (xa_air_opt_lv_st_ms_fn("lv_ms2", ("      (l.storex (type f64) a i (i 8) (i 11) p)\n      (= (q f64) (l.fadd x y))\n" + "      (l.storex (type f64) b i (i 8) (i 11) q)\n")) + xa_air_opt_lv_st_ms_fn("lv_msraw", ("      (l.storex (type f64) a i (i 8) (i 11) p)\n      (= (z f64) (l.loadx (type f64) a i (i 8) (i 11)))\n" + "      (= (q f64) (l.fadd z y))\n      (l.storex (type f64) b i (i 8) (i 11) q)\n")) + xa_air_opt_lv_st_ms_fn("lv_mssame", ("      (l.storex (type f64) a i (i 8) (i 11) p)\n      (= (q f64) (l.fadd x y))\n" + "      (= (j i64) (l.add i n))\n      (l.storex (type f64) a j (i 8) (i 11) q)\n")) + xa_air_opt_lv_st_bc_fn("lv_bcf", "f64", "l.fmul") + xa_air_opt_lv_st_bc_fn("lv_bci", "i64", "l.add") + xa_air_opt_lv_st_mw2())

# Over the instructions of blocks bs[b..nb) from instruction i: with `bc` nil the map (in `acc`) of the `v.broadcast`
# destinations, else the count (in `acc`) of `v.add` and `v.mul` instructions whose second operand is in the map `bc`.
def xa_air_opt_lv_st_bc_scan(bs, b: int, nb: int, i: int, bc, acc):
    if (b >= nb):
        return acc
    elif (i >= al_len(xa_air_blk_insts(al_vec_ref(bs, b)))):
        return xa_air_opt_lv_st_bc_scan(bs, al_wrap((b + 1)), nb, 0, bc, acc)
    else:
        ins = al_vec_ref(xa_air_blk_insts(al_vec_ref(bs, b)), i)
        op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        a1 = (nth(1, as_) if al_num_eq(xa_list_len(as_), 2) else None)
        return xa_air_opt_lv_st_bc_scan(bs, b, nb, al_wrap((i + 1)), bc, ((
            map_put(acc, nth(0, head(xa_air_inst_dsts(ins))), True)
            if al_equal(op, "v.broadcast")
            else acc
        ) if (bc is None) else (al_wrap((acc + 1)) if ((al_equal(op, "v.add") or al_equal(op, "v.mul")) and
            al_truthy(xa_air_opt_licm_var_p(a1)) and
            (nth(1, a1) in bc)) else acc)))

# Number of `v.add`/`v.mul` instructions of function `fname` in module `m` whose second operand is a `v.broadcast`
# result (a commuted invariant first operand), or -1 when the function is missing.
def xa_air_opt_lv_st_comm_n(m, fname):
    fn = xa_air_opt_licm_st_find_fn(m, fname)
    bs = (None if (fn is None) else xa_air_fn_blocks(fn))
    if (fn is None):
        return -1
    else:
        return xa_air_opt_lv_st_bc_scan(bs, 0, al_len(bs), 0, xa_air_opt_lv_st_bc_scan(bs, 0, al_len(bs), 0, None, {}), 0)

# Fixture `fname` of module `m` after ACR revocation (xa-air-opt-loop-unforce-fn), as a one-function module, or nil.
def xa_air_opt_lv_st_unforced(m, fname):
    fn = xa_air_opt_licm_st_find_fn(m, fname)
    uf = (None if (fn is None) else xa_air_opt_loop_unforce_fn(fn))
    if (uf is None):
        return None
    else:
        return xa_air_mk_mod(xa_air_mod_name(m), xa_air_mod_data(m), [uf], xa_air_mod_attrs(m))

# Fixture `fname` of module `m` with its dual-width selects stripped (xa-air-opt-lv-avx2-strip-fn), as a one-function
# module, or nil.
def xa_air_opt_lv_st_stripped(m, fname):
    fn = xa_air_opt_licm_st_find_fn(m, fname)
    sf = (None if (fn is None) else xa_air_opt_lv_avx2_strip_fn(fn))
    if (sf is None):
        return None
    else:
        return xa_air_mk_mod(xa_air_mod_name(m), xa_air_mod_data(m), [sf], xa_air_mod_attrs(m))

# True when the dual-width fixture `fname` holds one `lv-avx2` select and one `v.zeroupper` exit, `n4` vector stores
# over both arms, and, stripped to its 128-bit arm, `n2` vector stores, no 256-bit value or select, and verifies.
def xa_air_opt_lv_st_dual_ok(m, fname, n4: int, n2: int):
    sm = xa_air_opt_lv_st_stripped(m, fname)
    return (
        al_bool(al_num_eq(xa_air_opt_loop_st_n(m, fname, sym("lv-avx2")), 1)) and
        (
            al_bool(al_num_eq(xa_air_opt_loop_st_n(m, fname, "v.zeroupper"), 1)) and
            (
                al_bool(al_num_eq(xa_air_opt_loop_st_n(m, fname, "v.store"), n4)) and
                (
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, fname, "l.cpu.has"), 1)) and
                    (
                        al_bool((not (sm is None))) and
                        (
                            al_bool(al_num_eq(xa_air_opt_loop_st_n(sm, fname, "v.store"), n2)) and
                            (
                                al_bool(al_num_eq(xa_air_opt_loop_st_n(sm, fname, sym("lv-avx2")), 0)) and
                                (
                                    al_bool(al_num_eq(xa_air_opt_loop_st_n(sm, fname, "v.zeroupper"), 0)) and
                                    (
                                        al_bool(al_num_eq(xa_air_opt_loop_st_n(sm, fname, "l.cpu.has"), 0)) and
                                        al_bool((not (head(xa_air_verify_mod_opts(sm, True)) is None)))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# True when the revoked fixture `fname` keeps no `lv-wfh` header and no vector store and passes the AIR verifier.
def xa_air_opt_lv_st_unforce_ok(m, fname):
    um = xa_air_opt_lv_st_unforced(m, fname)
    return (
        al_bool((not (um is None))) and
        (
            al_bool(al_num_eq(xa_air_opt_loop_st_n(um, fname, sym("lv-wfh")), 0)) and
            (
                al_bool(al_num_eq(xa_air_opt_loop_st_n(um, fname, "v.store"), 0)) and
                al_bool((not (head(xa_air_verify_mod_opts(um, True)) is None)))
            )
        )
    )

# Family-4 self-test (part of `xa-air-opt-selftest`): raw-pointer loops are never SLP-vectorized and stay
# verifiable, a probed two-latch copy becomes SLP code and a reversed one a scalar trace, both behind an `lv-wdisp`
# dispatch of an `lv-wfh` header that ACR revocation removes, a sqrt(x) / x two-latch map becomes one `v.sqrt` and
# one `v.div`, two-store loops become two lane groups unless a load reads a stored element back or one vector is
# stored at two roots, invariant first operands of add/mul are commuted onto hoisted broadcasts (an `f64` one after a
# NaN test), and `f64` plans of 4 lanes (a 4x main arm, single-latch loops) gain the dual-width 256-bit arm whose
# stripped form is the 128-bit rewrite; then the window self-test (xa-air-opt-bw-selftest). Returns nil or the
# failing check names.
def xa_air_opt_lv_selftest():
    src = ("(air-module lv_st (attrs privileged)\n" + xa_air_opt_lv_st_ptr_src() + xa_air_opt_lv_st_warm("lv_wcp2", None, None) + xa_air_opt_lv_st_wrem() + xa_air_opt_lv_st_warm("lv_wrev2", True, None) + xa_air_opt_lv_st_wrem() + xa_air_opt_lv_st_warm("lv_wdiv2", None, True) + xa_air_opt_lv_st_wrem() + xa_air_opt_lv_st_w4() + xa_air_opt_lv_st_ms_src() + ")\n")
    pr = xa_air_parse_str(src)
    if al_truthy(xa_air_err_p(pr)):
        return [("lv-parse: " + str(tail(pr)))]
    else:
        m = xa_air_opt_loop_mod(tail(pr))
        return xa_air_opt_licm_st_fails(
            [
                xa_air_opt_licm_st_check(
                    al_bool((not (head(xa_air_verify_mod_opts(tail(pr), True)) is None))),
                    "lv-fixture-verify"
                ),
                xa_air_opt_licm_st_check(
                    al_bool((not (head(xa_air_verify_mod_opts(m, True)) is None))),
                    "lv-out-verify"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_ptr1", "v.store"), 0)),
                    "lv-ptr1-no-slp"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_ptr2", "v.store"), 0)),
                    "lv-ptr2-no-slp"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_ptr2", "l.val.bits"), 0)),
                    "lv-ptr2-no-untag"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_wcp2", "v.store"), 1)),
                    "lv-wcp2-slp"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_wcp2", sym("lv-wdisp")), 1)),
                    "lv-wcp2-wdisp"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_wcp2", sym("lv-wfh")), 1)),
                    "lv-wcp2-wfh"
                ),
                xa_air_opt_licm_st_check(xa_air_opt_lv_st_unforce_ok(m, "lv_wcp2"), "lv-wcp2-unforce"),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_wrev2", sym("lv-wfh")), 1)),
                    "lv-wrev2-wfh"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_wrev2", "v.store"), 0)),
                    "lv-wrev2-trace"
                ),
                xa_air_opt_licm_st_check(xa_air_opt_lv_st_unforce_ok(m, "lv_wrev2"), "lv-wrev2-unforce"),
                xa_air_opt_licm_st_check(
                    (
                        al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_wdiv2", "v.sqrt"), 1)) and
                        (
                            al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_wdiv2", "v.div"), 1)) and
                            al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_wdiv2", "v.store"), 1))
                        )
                    ),
                    "lv-wdiv2-slp"
                ),
                xa_air_opt_licm_st_check(xa_air_opt_lv_st_unforce_ok(m, "lv_wdiv2"), "lv-wdiv2-unforce"),
                xa_air_opt_licm_st_check(xa_air_opt_lv_st_dual_ok(m, "lv_ms2", 4, 2), "lv-ms2-slp"),
                xa_air_opt_licm_st_check(
                    (
                        (
                            al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_w4", "v.sqrt"), 3)) and
                            (
                                al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_w4", "v.div"), 3)) and
                                (
                                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_w4", "v.sub"), 3)) and
                                    (
                                        al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_w4", sym("lv-wdisp")), 1)) and
                                        al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_w4", sym("lv-wfh")), 2))
                                    )
                                )
                            )
                        )
                        if al_truthy(xa_air_opt_lv_st_dual_ok(m, "lv_w4", 3, 2))
                        else None
                    ),
                    "lv-w4-dual"
                ),
                xa_air_opt_licm_st_check(xa_air_opt_lv_st_unforce_ok(m, "lv_w4"), "lv-w4-unforce"),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_wdiv2", sym("lv-avx2")), 0)),
                    "lv-wdiv2-no-w4"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_msraw", "v.store"), 0)),
                    "lv-msraw-scalar"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_mssame", "v.store"), 0)),
                    "lv-mssame-scalar"
                ),
                xa_air_opt_licm_st_check(
                    (
                        (
                            xa_air_opt_lv_st_dual_ok(m, "lv_bcf", 2, 1)
                            if al_num_eq(xa_air_opt_lv_st_comm_n(m, "lv_bcf"), 2)
                            else None
                        )
                        if al_num_eq(xa_air_opt_loop_st_n(m, "lv_bcf", "l.fcmp"), 1)
                        else None
                    ),
                    "lv-bcf-commute"
                ),
                xa_air_opt_licm_st_check(
                    (
                        al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_bci", "l.fcmp"), 0)) and
                        al_bool(al_num_eq(xa_air_opt_lv_st_comm_n(m, "lv_bci"), 1))
                    ),
                    "lv-bci-commute"
                ),
                xa_air_opt_licm_st_check(
                    (
                        al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_mw2", "v.store"), 2)) and
                        (
                            al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_mw2", sym("lv-wdisp")), 1)) and
                            al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lv_mw2", sym("lv-wfh")), 1))
                        )
                    ),
                    "lv-mw2-slp"
                ),
                xa_air_opt_licm_st_check(xa_air_opt_lv_st_unforce_ok(m, "lv_mw2"), "lv-mw2-unforce"),
                xa_air_opt_licm_st_check(xa_air_opt_lv_st_mbce_ok(), "lv-mbce-merged-latch-ovf-tramp")
            ],
            xa_air_opt_bw_selftest()
        )

# True when `insts[i..n)` contains a `call.rt` to an `rt_ffi_*` routine.
# local
def xa_air_opt_loop_ffi_has_rt_p(insts, i: int, n: int):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(insts, i)
        op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
        if (al_equal(op, "call.rt") and
            al_truthy((
                lambda cn:
                    (string_eq_at(cn, 0, "rt_ffi_") if stringp(cn) else None)
            )(xa_air_v_callee_name(xa_air_inst_args(ins))))):
            return True
        else:
            return xa_air_opt_loop_ffi_has_rt_p(insts, al_wrap((i + 1)), n)

# True when block id `bid` is a cold block containing a `call.rt rt_ffi_*`.
def xa_air_opt_loop_ffi_cold_p(bid, blocks):
    if (not numberp(bid)):
        return None
    else:
        blk = al_vec_ref(blocks, bid)
        insts = xa_air_blk_insts(blk)
        return (
            xa_air_opt_loop_ffi_has_rt_p(insts, 0, al_len(insts))
            if al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(blk), "cold"))
            else None
        )

# Returns `(op . need-fix-p)` when `a` is an invariant `i64` (already materializable, `need-fix-p = nil`) or
# `(l.val.bits pv)` for an invariant `val` var `pv` (`need-fix-p = t`), else nil.
# local
def xa_air_opt_loop_ffi_inv_wp(a, lp, fx):
    if al_truthy(xa_air_opt_loop_inv_i64_p(a, lp, fx)):
        return cons(a, None)
    elif (al_equal(xa_air_opt_loop_def_op(a, fx), "l.val.bits") and
        al_truthy((
            lambda va:
                (
                    (
                        xa_air_opt_loop_inv_p(va, lp, fx)
                        if al_equal(xa_air_opt_licm_type_of(nth(1, va), fx[2]), "val")
                        else None
                    )
                    if al_truthy(xa_air_opt_licm_var_p(va))
                    else None
                )
        )(head(xa_air_opt_loop_def_args(a, fx))))):
        return cons(head(xa_air_opt_loop_def_args(a, fx)), True)
    else:
        return None

# True when operand `a` is `(l.tc.load (type i64) (sym sandbox))`.
# local
def xa_air_opt_loop_ffi_sb_op_p(a, fx):
    ins = (xa_air_opt_loop_def(nth(1, a), fx) if al_truthy(xa_air_opt_licm_var_p(a)) else None)
    return (
        xa_air_opt_licm_sandbox_tc_p(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), xa_air_inst_args(ins))
        if (not (ins is None))
        else None
    )

# Match `(l.add a0 a1)` as `(wp-spec . wo-spec)` with one invariant base and one linear offset (`sar = nil`, <= 1 term).
# local
def xa_air_opt_loop_ffi_sum_parts(a0, a1, lp, iv, fx):
    w0 = xa_air_opt_loop_ffi_inv_wp(a0, lp, fx)
    s1 = (None if (w0 is None) else xa_air_opt_loop_idx(a1, lp, iv, fx))
    if ((not (s1 is None)) and (not al_truthy(nth(2, s1))) and (xa_list_len(nth(2, nth(0, s1))) <= 1)):
        return cons(w0, s1)
    else:
        w1 = xa_air_opt_loop_ffi_inv_wp(a1, lp, fx)
        s0 = (None if (w1 is None) else xa_air_opt_loop_idx(a0, lp, iv, fx))
        if ((not (s0 is None)) and (not al_truthy(nth(2, s0))) and (xa_list_len(nth(2, nth(0, s0))) <= 1)):
            return cons(w1, s0)
        else:
            return None

# Inspect non-cold body block `b` for an FFI guard branching to a cold `rt_ffi_*` block: returns
# `(kind bid pass-arm wp-spec extra)` or nil.
def xa_air_opt_loop_ffi_check(b, lp, iv, fx):
    blocks = fx[0]
    blkidx = fx[1]
    term = xa_air_blk_term(al_vec_ref(blocks, b))
    targs = (None if (term is None) else xa_air_term_args(term))
    c = (
        nth(0, targs)
        if ((not (term is None)) and
            al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "br") and
            al_num_eq(xa_list_len(targs), 3) and
            al_truthy(xa_air_opt_licm_var_p(nth(0, targs))))
        else None
    )
    cop = ("" if (c is None) else xa_air_opt_loop_def_op(c, fx))
    ca = (None if (c is None) else xa_air_opt_loop_def_args(c, fx))
    tbid = (None if (c is None) else blkidx.get(nth(1, nth(1, targs))))
    fbid = (None if (c is None) else blkidx.get(nth(1, nth(2, targs))))
    if ((c is None) or (not al_num_eq(xa_list_len(ca), 2))):
        return None
    elif (al_equal(cop, "l.eq") and
        al_equal(xa_air_opt_loop_imm(nth(1, ca)), 2) and
        al_truthy(xa_air_opt_loop_ffi_sb_op_p(nth(0, ca), fx)) and
        al_truthy(xa_air_opt_loop_ffi_cold_p(tbid, blocks))):
        return [sym("sb"), b, 2, None, None]
    elif (al_equal(cop, "l.ne") and
        al_equal(xa_air_opt_loop_imm(nth(1, ca)), 2) and
        al_truthy(xa_air_opt_loop_ffi_sb_op_p(nth(0, ca), fx)) and
        al_truthy(xa_air_opt_loop_ffi_cold_p(fbid, blocks))):
        return [sym("sb"), b, 1, None, None]
    elif (not al_truthy(xa_air_opt_loop_ffi_cold_p(fbid, blocks))):
        return None
    elif (al_equal(cop, "l.eq") and
        al_equal(xa_air_opt_loop_imm(nth(1, ca)), 0) and
        al_equal(xa_air_opt_loop_def_op(nth(0, ca), fx), "l.and") and
        al_truthy((
            lambda aa:
                (al_bool(al_num_eq(xa_list_len(aa), 2)) and al_equal(xa_air_opt_loop_imm(nth(1, aa)), 7))
        )(xa_air_opt_loop_def_args(nth(0, ca), fx)))):
        ws = xa_air_opt_loop_ffi_inv_wp(nth(0, xa_air_opt_loop_def_args(nth(0, ca), fx)), lp, fx)
        if (ws is None):
            return None
        else:
            return [sym("fix"), b, 1, ws, None]
    elif ((al_equal(cop, "l.gt") or al_equal(cop, "l.ge")) and
        al_equal(xa_air_opt_loop_imm(nth(1, ca)), 0)):
        lhs = nth(0, ca)
        ge_p = al_equal(cop, "l.ge")
        ws = xa_air_opt_loop_ffi_inv_wp(lhs, lp, fx)
        if (not (ws is None)):
            return [sym("pos"), b, 1, ws, ge_p]
        elif (al_equal(xa_air_opt_loop_def_op(lhs, fx), "l.add") and
            al_num_eq(xa_list_len(xa_air_opt_loop_def_args(lhs, fx)), 2)):
            la = xa_air_opt_loop_def_args(lhs, fx)
            sp = xa_air_opt_loop_ffi_sum_parts(nth(0, la), nth(1, la), lp, iv, fx)
            if (sp is None):
                return None
            else:
                return [sym("sum"), b, 1, head(sp), [tail(sp), ge_p]]
        else:
            return None
    else:
        return None

# Collect FFI guards across non-cold body blocks dominated by the loop guard's continuing arm (up to 64).
def xa_air_opt_loop_ffi_checks(bids, lp, iv, fx, acc):
    if ((bids is None) or (xa_list_len(acc) >= 64)):
        return reverse(acc)
    elif (al_num_eq(head(bids), lp[0]) or
        al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(fx[0], head(bids))), "cold")) or
        (not al_truthy(xa_air_v_dom_p(fx[1].get(nth(1, iv[6])), head(bids), fx[5])))):
        return xa_air_opt_loop_ffi_checks(tail(bids), lp, iv, fx, acc)
    else:
        ck = xa_air_opt_loop_ffi_check(head(bids), lp, iv, fx)
        return xa_air_opt_loop_ffi_checks(tail(bids), lp, iv, fx, (acc if (ck is None) else cons(ck, acc)))

# Record each FFI guard's forced pass arm in forcing map `m`.
def xa_air_opt_loop_ffi_fmap(fcks, m):
    if (fcks is None):
        return m
    else:
        return xa_air_opt_loop_ffi_fmap(tail(fcks), map_put(m, nth(1, head(fcks)), nth(2, head(fcks))))

# Force each FFI guard block in cloned blocks `cblks` to jump along its pass arm.
def xa_air_opt_loop_ffi_force(fcks, cblks, blocks, bmap):
    if (fcks is None):
        return cblks
    else:
        fc = head(fcks)
        return xa_air_opt_loop_ffi_force(tail(fcks), xa_air_opt_loop_force(cblks, [nth(1, fc)], blocks, bmap, nth(2, fc)), blocks, bmap)

# Materialize FFI base `ws = (op . need-fix-p)` into dispatch state `st`, adding `mwp & 7 == 0` when `need-fix-p`.
# local
def xa_air_opt_loop_ffi_mat_wp(ws, lp, fx, am, st):
    r = xa_air_opt_loop_mat(head(ws), lp, fx, am, st[2], 0)
    if (r is None):
        return None
    else:
        st1 = [st[0], st[1], tail(r)]
        if (not al_truthy(tail(ws))):
            return cons(head(r), st1)
        else:
            vb = xa_air_opt_loop_semit(st1, "lv_fw", "i64", "l.val.bits", [head(r)], fx)
            tg = xa_air_opt_loop_semit(tail(vb), "lv_ft", "i64", "l.and", [head(vb), [sym("imm-i"), 7]], fx)
            st2 = xa_air_opt_loop_good("l.eq", head(tg), [sym("imm-i"), 0], tail(tg), fx)
            return cons(head(vb), st2)

# Emit dispatch check for one FFI guard `fc` into `(st . seen)`, or nil if an operand cannot materialize.
# local
def xa_air_opt_loop_ffi_cond1(fc, lp, iv, fx, am, ep, st, seen):
    k = nth(0, fc)
    if al_eq(k, sym("sb")):
        if ("sb" in seen):
            return cons(st, seen)
        else:
            sb = xa_air_opt_loop_semit(
                st,
                "lv_sb",
                "i64",
                "l.tc.load",
                [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]],
                fx
            )
            st1 = xa_air_opt_loop_good("l.ne", head(sb), [sym("imm-i"), 2], tail(sb), fx)
            return cons(st1, map_put(seen, "sb", True))
    elif al_eq(k, sym("fix")):
        mw = xa_air_opt_loop_ffi_mat_wp(nth(3, fc), lp, fx, am, st)
        if (mw is None):
            return None
        else:
            key = ("fx:" + str(head(mw)))
            if (key in seen):
                return cons(tail(mw), seen)
            else:
                tg = xa_air_opt_loop_semit(tail(mw), "lv_ft", "i64", "l.and", [head(mw), [sym("imm-i"), 7]], fx)
                st1 = xa_air_opt_loop_good("l.eq", head(tg), [sym("imm-i"), 0], tail(tg), fx)
                return cons(st1, map_put(seen, key, True))
    elif al_eq(k, sym("pos")):
        mw = xa_air_opt_loop_ffi_mat_wp(nth(3, fc), lp, fx, am, st)
        if (mw is None):
            return None
        else:
            op = ("l.ge" if al_truthy(nth(4, fc)) else "l.gt")
            key = (op + (":" + str(head(mw))))
            if (key in seen):
                return cons(tail(mw), seen)
            else:
                return cons(xa_air_opt_loop_good(op, head(mw), [sym("imm-i"), 0], tail(mw), fx), map_put(seen, key, True))
    else:
        mw = xa_air_opt_loop_ffi_mat_wp(nth(3, fc), lp, fx, am, st)
        sp = nth(0, nth(4, fc))
        ge_p = nth(1, nth(4, fc))
        l = nth(0, sp)
        rs = (
            (None if (mw is None) else cons(None, tail(mw)[2]))
            if ((mw is None) or (nth(1, l) is None))
            else xa_air_opt_loop_mat(nth(1, l), lp, fx, am, tail(mw)[2], 0)
        )
        rt = (None if (rs is None) else xa_air_opt_loop_mat_ts(nth(2, l), lp, fx, am, tail(rs), None))
        if (rt is None):
            return None
        else:
            st0 = [tail(mw)[0], tail(mw)[1], tail(rt)]
            sv = head(rs)
            s = nth(0, l)
            bx = al_eq(nth(1, sp), sym("x"))
            st1 = (st0 if (sv is None) else xa_air_opt_loop_good("l.ge", sv, [sym("imm-i"), 0], st0, fx))
            w0 = (
                cons(al_vec_ref(ep, (0 if al_truthy(bx) else 2)), st1)
                if (sv is None)
                else xa_air_opt_loop_ovf("l.mul.ovf", al_vec_ref(ep, (0 if al_truthy(bx) else 2)), sv, st1, fx)
            )
            w1 = (
                cons(al_vec_ref(ep, (1 if al_truthy(bx) else 3)), tail(w0))
                if (sv is None)
                else xa_air_opt_loop_ovf("l.mul.ovf", al_vec_ref(ep, (1 if al_truthy(bx) else 3)), sv, tail(w0), fx)
            )
            tt = xa_air_opt_loop_tsum(head(rt), None, tail(w1), fx)
            lo = xa_air_opt_loop_gend(head((w1 if (s < 0) else w0)), s, head(tt), nth(3, l), None, tail(tt), fx)
            hi = xa_air_opt_loop_gend(head((w0 if (s < 0) else w1)), s, head(tt), nth(3, l), None, tail(lo), fx)
            sl = xa_air_opt_loop_ovf("l.add.ovf", head(mw), head(lo), tail(hi), fx)
            sh = xa_air_opt_loop_ovf("l.add.ovf", head(mw), head(hi), tail(sl), fx)
            op = ("l.ge" if al_truthy(ge_p) else "l.gt")
            st2 = xa_air_opt_loop_good(
                op,
                head(sh),
                [sym("imm-i"), 0],
                xa_air_opt_loop_good(op, head(sl), [sym("imm-i"), 0], tail(sh), fx),
                fx
            )
            return cons(st2, seen)

# Emit dispatch checks for all FFI guards `fcks` into `st`, returning updated state or nil.
def xa_air_opt_loop_ffi_conds(fcks, lp, iv, fx, am, ep, st, seen):
    if ((fcks is None) or (st is None)):
        return st
    else:
        r = xa_air_opt_loop_ffi_cond1(head(fcks), lp, iv, fx, am, ep, st, seen)
        if (r is None):
            return None
        else:
            return xa_air_opt_loop_ffi_conds(tail(fcks), lp, iv, fx, am, ep, head(r), tail(r))

# True when `args` forwards `ps` unchanged (`((var p0) ... (var pk))`) and (when `uses` is non-nil) every param has
# at most one operand use.
def xa_air_opt_lv_id_fwd_p(ps, args, uses):
    if ((ps is None) and (args is None)):
        return True
    elif ((ps is None) or (args is None)):
        return None
    elif al_truthy((
        lambda pn:
            (
                (True if (uses is None) else (lambda c: (numberp(c) and al_bool((c <= 1))))(uses.get(pn)))
                if al_equal(head(args), [sym("var"), pn])
                else None
            )
    )(xa_air_v_param_name(head(ps)))):
        return xa_air_opt_lv_id_fwd_p(tail(ps), tail(args), uses)
    else:
        return None

# True when any non-entry block has parameters, 0 insts, no attrs, and a `jump` forwarding its params unchanged.
def xa_air_opt_lv_any_tramp_p(blocks, b, nb):
    if (b >= nb):
        return None
    else:
        blk = al_vec_ref(blocks, b)
        ps = xa_air_blk_params(blk)
        term = xa_air_blk_term(blk)
        targs = (None if (term is None) else xa_air_term_args(term))
        if (pairp(ps) and
            al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(blk)), 0) and
            (xa_air_blk_attrs(blk) is None) and
            (not (term is None)) and
            al_equal(str(xa_air_term_op(term)), "jump") and
            pairp(targs) and
            (tail(targs) is None) and
            al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")) and
            al_truthy(xa_air_opt_lv_id_fwd_p(ps, xa_air_v_op_arg2(head(targs)), None))):
            return True
        else:
            return xa_air_opt_lv_any_tramp_p(blocks, al_wrap((b + 1)), nb)

# Map of back-edge identity jump trampolines `B -> T` (`b > 0`, 0 insts, no attrs, not irregular, `T != B`, `T`
# strictly dominates `B` so `B` dominates no other block and is never a preheader, and `B` forwards single-use params).
def xa_air_opt_lv_id_tramps(blocks, b, nb, idom, irr, uses, blkidx, m):
    if (b >= nb):
        return m
    else:
        blk = al_vec_ref(blocks, b)
        ps = xa_air_blk_params(blk)
        term = xa_air_blk_term(blk)
        targs = (None if (term is None) else xa_air_term_args(term))
        bref = (
            head(targs)
            if (pairp(ps) and
                (not (b in irr)) and
                al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(blk)), 0) and
                (xa_air_blk_attrs(blk) is None) and
                (not (term is None)) and
                al_equal(str(xa_air_term_op(term)), "jump") and
                pairp(targs) and
                (tail(targs) is None) and
                al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")))
            else None
        )
        tn = (None if (bref is None) else xa_air_v_op_arg1(bref))
        ti = (None if (tn is None) else blkidx.get(tn))
        return xa_air_opt_lv_id_tramps(blocks, al_wrap((b + 1)), nb, idom, irr, uses, blkidx, (
            map_put(m, xa_air_blk_name(blk), tn)
            if (numberp(ti) and
                (not al_num_eq(ti, b)) and
                al_truthy(xa_air_v_dom_p(ti, b, idom)) and
                al_truthy(xa_air_opt_lv_id_fwd_p(ps, xa_air_v_op_arg2(bref), uses)))
            else m
        ))

# Follows trampoline chains in `tm` from `nm` up to `left` steps; returns nil if a cycle or step cap is hit.
def xa_air_opt_lv_tramp_tgt(nm, tm, seen, left: int):
    nx = tm.get(nm)
    if (nx is None):
        return nm
    elif ((left <= 0) or (nx in seen)):
        return None
    else:
        return xa_air_opt_lv_tramp_tgt(nx, tm, map_put(seen, nm, True), al_wrap((left - 1)))

# Resolves every key `ks` of `tm` to its final target, dropping any cycle or self-mapping entry.
def xa_air_opt_lv_tramp_res(ks, tm, acc):
    if (ks is None):
        return acc
    else:
        t1 = xa_air_opt_lv_tramp_tgt(head(ks), tm, map_put({}, head(ks), True), 16)
        return xa_air_opt_lv_tramp_res(tail(ks), tm, (acc if ((t1 is None) or al_equal(t1, head(ks))) else map_put(acc, head(ks), t1)))

# Retargets terminators of `blocks[b..nb-1]` through trampoline map `tm`.
def xa_air_opt_lv_tramp_rw(blocks, b, nb, tm, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_opt_lv_tramp_rw(blocks, al_wrap((b + 1)), nb, tm, cons(xa_air_opt_loop_retarget(al_vec_ref(blocks, b), tm, None, None), acc))

# Collapses back-edge parameterized identity jump trampolines (merged-latch forwarders left by loop BCE) on `loop-opt`
# functions of at most 600 blocks (the loop pass's growth limit) after PWF; keeps preheaders (`T` strictly dominates `B`).
def xa_air_opt_lv_id_tramp_fn(fn):
    b0 = xa_air_fn_blocks(fn)
    n0 = (al_len(b0) if vecp(b0) else 0)
    if ((n0 < 3) or
        (n0 > 600) or
        (not al_truthy(xa_air_opt_loop_enabled_p(fn))) or
        (not al_truthy(xa_air_opt_lv_any_tramp_p(b0, 1, n0)))):
        return fn
    else:
        pr0 = xa_air_opt_prune_unreachable_core(b0, xa_air_fn_blkidx(fn))
        f0 = (xa_air_opt_rebuild_fn(fn, head(pr0)) if al_truthy(nth(2, pr0)) else fn)
        blks = xa_air_fn_blocks(f0)
        nb = al_len(blks)
        bi = xa_air_fn_blkidx(f0)
        cfg = xa_air_pwf_cfg(blks, 0, nb, bi, {}, {})
        idom = nth(2, xa_air_opt_blks_pri(blks, bi))
        tm0 = xa_air_opt_lv_id_tramps(blks, 1, nb, idom, tail(cfg), xa_air_pwf_uses(blks, 0, nb, {}), bi, {})
        tm = (tm0 if al_num_eq(al_len(tm0), 0) else xa_air_opt_lv_tramp_res(map_keys(tm0), tm0, {}))
        if al_num_eq(al_len(tm), 0):
            return fn
        else:
            f1 = xa_air_opt_rebuild_fn(f0, xa_air_opt_lv_tramp_rw(blks, 0, nb, tm, None))
            pr1 = xa_air_opt_prune_unreachable_core(xa_air_fn_blocks(f1), xa_air_fn_blkidx(f1))
            f2 = (xa_air_opt_rebuild_fn(f1, head(pr1)) if al_truthy(nth(2, pr1)) else f1)
            if al_truthy(xa_air_opt_loop_fn_ok_p(f2)):
                return f2
            else:
                return fn

# Verifies merged-latch BCE on an entry-block 2-latch loop with invariant params + trampoline collapse, merged-latch
# overflow-checked (`l.add.ovf`) IV step forcing, and non-splitting of sibling-branch variable-stride loops.
def xa_air_opt_lv_st_mbce_ok():
    s1 = ("(air-module mbce_st (attrs privileged) " + "(func mbce_hist ((v val ((kind i64-vec))) (w val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc i64)) -> (i64) (attrs (effects read trap div noreturn) loop-opt) " + "(block entry ((v val ((kind i64-vec))) (w val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc i64)) (attrs loop-header) (= (x i64) (l.val.bits i)) (= (lim i64) (l.val.bits n)) (= (c b1) (l.ge x lim)) (br c done body)) " + "(block body () (= (lv i64) (l.load (type i64) v (i 3))) (= (lv8 i64) (l.shl lv (i 3))) (= (ok1 b1) (l.ult x lv8)) (br ok1 r1 oob)) " + "(block r1 () (= (e1 i64) (l.loadx (type i64) v x (i 1) (i 11))) (= (m b1) (l.eq e1 (i 1))) (br m hit skip)) " + "(block hit () (= (lw i64) (l.load (type i64) w (i 3))) (= (lw8 i64) (l.shl lw (i 3))) (= (ok2 b1) (l.ult x lw8)) (br ok2 r2 oob)) " + "(block r2 () (= (e2 i64) (l.loadx (type i64) w x (i 1) (i 11))) (= (a2 i64) (l.add acc e2)) (= (x1 i64) (l.val.bits i)) (= (x2 i64) (l.add x1 (i 8))) (= (nx val) (l.fix.word x2) (attr tag0 t)) (jump entry v w nx n a2)) " + "(block skip () (= (x3 i64) (l.add x (i 8))) (= (nx2 val) (l.fix.word x3) (attr tag0 t)) (jump entry v w nx2 n acc)) (block oob () (attrs cold) (trap (sym bounds))) (block done () (ret acc))) " + "(func mbce_ovf ((v val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc i64)) -> (i64) (attrs (effects read write alloc move hp trap div noreturn) loop-opt) " + "(block entry ((v val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc i64)) (jump hdr i acc)) " + "(block hdr ((bi val (fix)) (a i64)) (attrs loop-header) (= (x i64) (l.val.bits bi)) (= (lim i64) (l.val.bits n)) (= (c b1) (l.ge x lim)) (br c done b0)) " + "(block b0 () (= (lv i64) (l.load (type i64) v (i 3))) (= (lv8 i64) (l.shl lv (i 3))) (= (ok b1) (l.ult x lv8)) (br ok b1 oob)) " + "(block b1 () (= (e i64) (l.loadx (type i64) v x (i 1) (i 11))) (= (m b1) (l.eq e (i 0))) (br m l1 l2)) " + "(block l1 () (= ((w1 i64) (f1 b1)) (l.add.ovf x (i 8))) (br f1 s1 f1b)) (block f1b () (= (u1 val) (l.fix.word w1) (attr tag0 t)) (jump m1 u1)) " + "(block s1 () (attrs cold) (= (u1s val) (call.rt (sym rt_add_ovf) bi (i 8))) (jump m1 u1s)) (block m1 ((n1 val)) (jump hdr n1 a)) " + "(block l2 () (= (a2 i64) (l.add a e)) (= ((w2 i64) (f2 b1)) (l.add.ovf x (i 8))) (br f2 s2 f2b)) (block f2b () (= (u2 val) (l.fix.word w2) (attr tag0 t)) (jump m2 u2)) " + "(block s2 () (attrs cold) (= (u2s val) (call.rt (sym rt_add_ovf) bi (i 8))) (jump m2 u2s)) (block m2 ((n2 val)) (jump hdr n2 a2)) " + "(block oob () (attrs cold) (trap (sym bounds))) (block done () (ret a))) " + "(func mbce_sib ((v val ((kind i64-vec))) (i i64) (n i64) (acc i64)) -> (i64) (attrs (effects read trap div noreturn) loop-opt) (block entry ((v val ((kind i64-vec))) (i i64) (n i64) (acc i64)) (jump hdr i acc)) " + "(block hdr ((k i64) (a i64)) (attrs loop-header) (= (c b1) (l.ge k n)) (br c done b0)) (block b0 () (= (ln i64) (l.load (type i64) v (i 3))) (= (o0 b1) (l.ult k ln)) (br o0 b1 oob)) " + "(block b1 () (= (e0 i64) (l.loadx (type i64) v k (i 8) (i 11))) (= (m b1) (l.eq e0 (i 0))) (br m s2 b2)) (block b2 () (= (o1 b1) (l.ult k ln)) (br o1 b3 oob)) (block b3 () (= (o2 b1) (l.ult k ln)) (br o2 b4 oob)) " + "(block b4 () (= (o3 b1) (l.ult k ln)) (br o3 b5 oob)) (block b5 () (= (k1 i64) (l.add k (i 1))) (= (a1 i64) (l.add a e0)) (jump hdr k1 a1)) (block s2 () (= (k2 i64) (l.add k (i 2))) (jump hdr k2 a)) " + "(block oob () (attrs cold) (trap (sym bounds))) (block done () (ret a))))")
    pr = xa_air_parse_str(s1)
    m0 = (None if al_truthy(xa_air_err_p(pr)) else xa_air_opt_loop_mod(tail(pr)))
    f1 = (
        None
        if (m0 is None)
        else xa_air_opt_lv_id_tramp_fn(xa_air_opt_licm_st_find_fn(m0, "mbce_hist"))
    )
    f2 = (
        None
        if (m0 is None)
        else xa_air_opt_lv_id_tramp_fn(xa_air_opt_licm_st_find_fn(m0, "mbce_ovf"))
    )
    f3 = (None if (m0 is None) else xa_air_opt_licm_st_find_fn(m0, "mbce_sib"))
    m1 = (
        None
        if ((f1 is None) or (f2 is None) or (f3 is None))
        else xa_air_mk_mod("mbce_st", None, [f1, f2, f3], xa_air_mod_attrs(m0))
    )
    return (
        al_bool((not (m1 is None))) and
        (
            al_bool((not (head(xa_air_verify_mod_opts(m1, True)) is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_loop_st_n(m1, "mbce_hist", sym("loop-header")), 2)) and
                (
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m1, "mbce_hist", "l.ult"), 2)) and
                    (
                        al_bool((not al_truthy(xa_air_opt_lv_any_tramp_p(xa_air_fn_blocks(f1), 1, al_len(xa_air_fn_blocks(f1)))))) and
                        (
                            al_bool(al_num_eq(xa_air_opt_loop_st_n(m1, "mbce_ovf", sym("loop-header")), 2)) and
                            (
                                al_bool(al_num_eq(xa_air_opt_loop_st_n(m1, "mbce_ovf", "l.ult"), 1)) and
                                (
                                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m1, "mbce_ovf", "call.rt"), 2)) and
                                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m1, "mbce_sib", sym("loop-header")), 1))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

