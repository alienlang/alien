# [Alien pure view (python) | 210 fns, 0 structs | 0 effectful]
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# True when the function carries the `loop-opt` attribute that enables this pass.
def xa_air_opt_loop_enabled_p(fn):
    return xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn), "loop-opt")

# True when an operand is a block reference.
def xa_air_opt_loop_ref_p(a):
    return (pairp(a) and al_eq(head(a), sym("blk-ref")))

# Integer value of an `imm-i` operand that is a 61-bit fixnum, or nil (a wider BigInt immediate, such as a 64-bit
# magic multiplier of a divisibility test, is not a usable step or factor).
def xa_air_opt_loop_imm(a):
    v = (nth(1, a) if (pairp(a) and al_eq(head(a), sym("imm-i")) and pairp(tail(a))) else None)
    if (numberp(v) and (not f64p(v)) and (v >= -1152921504606846976) and (v <= 1152921504606846975)):
        return v
    else:
        return None

# Instruction defining SSA value `vn` (validated against the blocks), or nil for parameters and unknown names.
def xa_air_opt_loop_def(vn, fx):
    site = xa_air_opt_licm_site(vn, fx[2], fx[0])
    if (site is None):
        return None
    else:
        return nth(1, site)

# Defining block id of SSA value `vn`, or nil.
def xa_air_opt_loop_dblk(vn, fx):
    site = xa_air_opt_licm_site(vn, fx[2], fx[0])
    if (site is None):
        return None
    else:
        return nth(0, site)

# Opcode string of the instruction defining operand `a`, or nil.
def xa_air_opt_loop_def_op(a, fx):
    ins = (xa_air_opt_loop_def(nth(1, a), fx) if al_truthy(xa_air_opt_licm_var_p(a)) else None)
    if (ins is None):
        return None
    else:
        return xa_air_opt_licm_opstr(xa_air_inst_op(ins))

# Operand list of the instruction defining operand `a`, or nil.
def xa_air_opt_loop_def_args(a, fx):
    ins = (xa_air_opt_loop_def(nth(1, a), fx) if al_truthy(xa_air_opt_licm_var_p(a)) else None)
    if (ins is None):
        return None
    else:
        return xa_air_inst_args(ins)

# True when a fact list carries `(kind k)` for the kind string `k`.
def xa_air_opt_loop_kind_p(facts, k):
    if (facts is None):
        return None
    elif (pairp(head(facts)) and
        al_equal(str(head(head(facts))), "kind") and
        pairp(tail(head(facts))) and
        al_equal(str(nth(1, head(facts))), k)):
        return True
    else:
        return xa_air_opt_loop_kind_p(tail(facts), k)

# Index of the parameter named `vn` in a parameter list, or -1.
def xa_air_opt_loop_param_idx(params, vn, k: int):
    if (params is None):
        return -1
    elif al_equal(nth(0, head(params)), vn):
        return k
    else:
        return xa_air_opt_loop_param_idx(tail(params), vn, al_wrap((k + 1)))

# Fresh block name `base` + `sfx` + n not present in the block index or the `taken` map.
def xa_air_opt_loop_fresh_blk(base, sfx, n: int, blkidx, taken):
    cand = (base + (sfx + number_to_string(n)))
    if ((cand in blkidx) or (cand in taken)):
        return xa_air_opt_loop_fresh_blk(base, sfx, al_wrap((n + 1)), blkidx, taken)
    else:
        return cand

# Variable operands naming each parameter of a parameter list, in order.
def xa_air_opt_loop_param_vars(params, acc):
    if (params is None):
        return reverse(acc)
    else:
        return xa_air_opt_loop_param_vars(tail(params), cons([sym("var"), nth(0, head(params))], acc))

# Number of code-emitting instructions (free re-tags and constants excluded) of the blocks `bids`.
def xa_air_opt_loop_ninsts(bids, blocks, acc: int):
    if (bids is None):
        return acc
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, head(bids)))
        return xa_air_opt_loop_ninsts(tail(bids), blocks, xa_air_opt_loop_ncost(insts, 0, al_len(insts), acc))

# Adds the code-emitting instructions of insts[i..n) to a count.
def xa_air_opt_loop_ncost(insts, i: int, n: int, acc: int):
    if (i >= n):
        return acc
    else:
        return xa_air_opt_loop_ncost(insts, al_wrap((i + 1)), n, (
            acc
            if al_truthy(xa_air_opt_licm_free_op_p(xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i)))))
            else al_wrap((acc + 1))
        ))

# Facts of a fact list without `len-of` entries (which would name values of another scope).
def xa_air_opt_loop_local_facts(facts, acc):
    if (facts is None):
        return reverse(acc)
    elif (pairp(head(facts)) and al_equal(str(head(head(facts))), "len-of")):
        return xa_air_opt_loop_local_facts(tail(facts), acc)
    else:
        return xa_air_opt_loop_local_facts(tail(facts), cons(head(facts), acc))

# Block references of a terminator operand list (`blk-ref` operands and `sw-arm` targets), in order.
def xa_air_opt_loop_refs(args, acc):
    if (args is None):
        return reverse(acc)
    else:
        a = head(args)
        r = (a if al_truthy(xa_air_opt_loop_ref_p(a)) else (nth(2, a) if (pairp(a) and al_eq(head(a), sym("sw-arm"))) else None))
        return xa_air_opt_loop_refs(tail(args), (cons(r, acc) if al_truthy(xa_air_opt_loop_ref_p(r)) else acc))

# Block references of a block's terminator.
def xa_air_opt_loop_blk_refs(blk):
    term = xa_air_blk_term(blk)
    if (term is None):
        return None
    else:
        return xa_air_opt_loop_refs(xa_air_term_args(term), None)

# Block references among `refs` that target block `name`.
def xa_air_opt_loop_refs_to(refs, name, acc):
    if (refs is None):
        return reverse(acc)
    elif al_equal(nth(1, head(refs)), name):
        return xa_air_opt_loop_refs_to(tail(refs), name, cons(head(refs), acc))
    else:
        return xa_air_opt_loop_refs_to(tail(refs), name, acc)

# Edge arguments of the single edge from block `blk` to block `name`, or 'no when there is not exactly one.
def xa_air_opt_loop_edge_args(blk, name):
    rs = xa_air_opt_loop_refs_to(xa_air_opt_loop_blk_refs(blk), name, None)
    if (pairp(rs) and (tail(rs) is None)):
        return nth(2, head(rs))
    else:
        return sym("no")

# Rewrites one block reference: its target renamed through `bmap`, and `extra` appended to its arguments when it
# targets `ext-name`.
def xa_air_opt_loop_rt_ref(r, bmap, ext_name, extra):
    args = (append(nth(2, r), extra) if al_equal(nth(1, r), ext_name) else nth(2, r))
    return [sym("blk-ref"), (bmap.get(nth(1, r)) if (nth(1, r) in bmap) else nth(1, r)), args]

# Rewrites the block references of a terminator operand list (see xa-air-opt-loop-rt-ref).
def xa_air_opt_loop_rt_args(args, bmap, ext_name, extra, acc):
    if (args is None):
        return reverse(acc)
    else:
        a = head(args)
        na = (xa_air_opt_loop_rt_ref(a, bmap, ext_name, extra) if al_truthy(xa_air_opt_loop_ref_p(a)) else ([sym("sw-arm"), nth(1, a), xa_air_opt_loop_rt_ref(nth(2, a), bmap, ext_name, extra)] if (pairp(a) and al_eq(head(a), sym("sw-arm")) and al_truthy(xa_air_opt_loop_ref_p(nth(2, a)))) else a))
        return xa_air_opt_loop_rt_args(tail(args), bmap, ext_name, extra, cons(na, acc))

# Terminator with its targets renamed through `bmap` and `extra` arguments appended on the edge to `ext-name`.
def xa_air_opt_loop_rt_term(term, bmap, ext_name, extra):
    if (term is None):
        return term
    else:
        return xa_air_mk_term(
            xa_air_term_op(term),
            xa_air_opt_loop_rt_args(xa_air_term_args(term), bmap, ext_name, extra, None),
            xa_air_term_src(term),
            xa_air_term_attrs(term)
        )

# Block with a replaced instruction vector and terminator.
def xa_air_opt_loop_with(blk, insts, term):
    return xa_air_mk_blk(
        xa_air_blk_id(blk),
        xa_air_blk_name(blk),
        xa_air_blk_params(blk),
        insts,
        term,
        xa_air_blk_attrs(blk)
    )

# Block whose terminator is renamed through `bmap` (see xa-air-opt-loop-rt-term).
def xa_air_opt_loop_retarget(blk, bmap, ext_name, extra):
    return xa_air_opt_loop_with(blk, xa_air_blk_insts(blk), xa_air_opt_loop_rt_term(xa_air_blk_term(blk), bmap, ext_name, extra))

# `jump` terminator along block reference `r`.
def xa_air_opt_loop_jump(r):
    return xa_air_mk_term("jump", [r], None, None)

# True when every successor of the blocks `bids` other than the header lies in the loop body.
def xa_air_opt_loop_closed_p(bids, h, body, blocks, blkidx):
    if (bids is None):
        return True
    elif al_num_eq(head(bids), h):
        return xa_air_opt_loop_closed_p(tail(bids), h, body, blocks, blkidx)
    elif al_truthy(xa_air_opt_loop_refs_in_p(xa_air_opt_loop_blk_refs(al_vec_ref(blocks, head(bids))), body, blkidx)):
        return xa_air_opt_loop_closed_p(tail(bids), h, body, blocks, blkidx)
    else:
        return None

# True when every block reference targets a body block.
def xa_air_opt_loop_refs_in_p(refs, body, blkidx):
    if (refs is None):
        return True
    elif (blkidx.get(nth(1, head(refs))) in body):
        return xa_air_opt_loop_refs_in_p(tail(refs), body, blkidx)
    else:
        return None

# Function context #(blocks blkidx valtbl preds-m rpo idom hm rn), or nil when the function has no natural loop.
def xa_air_opt_loop_fcx(fn):
    blocks = xa_air_fn_blocks(fn)
    blkidx = xa_air_fn_blkidx(fn)
    pri = xa_air_opt_blks_pri(blocks, blkidx)
    rpo = nth(1, pri)
    idom = nth(2, pri)
    hm = xa_air_opt_licm_backedges(rpo, blocks, blkidx, idom, {})
    if al_num_eq(al_len(hm), 0):
        return None
    else:
        return [
            blocks,
            blkidx,
            xa_air_fn_valtbl(fn),
            nth(0, pri),
            rpo,
            idom,
            hm,
            xa_air_opt_build_rpo_num(rpo, 0, {})
        ]

# True when a non-header block of `bids` is itself a loop header (the loop is not innermost).
def xa_air_opt_loop_nested_p(bids, h, hm):
    if (bids is None):
        return None
    elif ((not al_num_eq(head(bids), h)) and (head(bids) in hm)):
        return True
    else:
        return xa_air_opt_loop_nested_p(tail(bids), h, hm)

# Canonical innermost loop #(h body bids latch pre hname latch-args pre-args) for header `h`, or nil. `pre` is the
# unique outside predecessor, or 'entry for an entry-block header (which needs a preheader before any rewrite).
def xa_air_opt_loop_rec(h, fx):
    blocks = fx[0]
    preds_m = fx[3]
    latches = fx[6].get(h)
    body = xa_air_opt_licm_body_wl(latches, map_put({}, h, True), preds_m, fx[7])
    bids = xa_air_opt_licm_body_order(fx[4], body, None)
    outs = xa_air_opt_licm_outside_preds(preds_m.get(h), body, None)
    hname = xa_air_blk_name(al_vec_ref(blocks, h))
    pre = ((sym("entry") if (outs is None) else None) if al_num_eq(h, 0) else (head(outs) if (pairp(outs) and (tail(outs) is None)) else None))
    la = (
        xa_air_opt_loop_edge_args(al_vec_ref(blocks, head(latches)), hname)
        if (pairp(latches) and (tail(latches) is None))
        else sym("no")
    )
    pa = (xa_air_opt_loop_edge_args(al_vec_ref(blocks, pre), hname) if numberp(pre) else None)
    if ((pre is None) or
        al_eq(la, sym("no")) or
        al_eq(pa, sym("no")) or
        (xa_list_len(bids) > 24) or
        al_truthy(xa_air_opt_loop_nested_p(bids, h, fx[6]))):
        return None
    else:
        return [h, body, bids, head(latches), pre, hname, la, pa]

# True when header parameter `vn` (at index k) is passed back unchanged by the latch.
def xa_air_opt_loop_inv_param_p(vn, lp, fx):
    k = xa_air_opt_loop_param_idx(xa_air_blk_params(al_vec_ref(fx[0], lp[0])), vn, 0)
    return (al_bool((k >= 0)) and al_equal(nth(k, lp[6]), [sym("var"), vn]))

# Fresh materialization state over the `taken` name map.
def xa_air_opt_loop_ms(taken):
    return [None, taken, {}]

# Appends `(= (fresh dty) (op args...))` to the state: returns (operand . state).
def xa_air_opt_loop_emit(ms, base, dty, op, args, fx):
    nn = xa_air_opt_licm_fresh(base, "_lv", 0, fx[2], ms[1])
    return cons(
        [sym("var"), nn],
        [
            cons(xa_air_mk_inst([[nn, dty]], op, args, None, None, None), ms[0]),
            map_put(ms[1], nn, True),
            ms[2]
        ]
    )

# Appends a two-destination instruction `(= (fresh1 dty1) (fresh2 dty2) (op args...))` to the state: returns
# (list op1 op2 state).
def xa_air_opt_loop_emit2(ms, b1, t1, b2, t2, op, args, fx):
    n1 = xa_air_opt_licm_fresh(b1, "_lv", 0, fx[2], ms[1])
    tk1 = map_put(ms[1], n1, True)
    n2 = xa_air_opt_licm_fresh(b2, "_lv", 0, fx[2], tk1)
    return [
        [sym("var"), n1],
        [sym("var"), n2],
        [
            cons(xa_air_mk_inst([[n1, t1], [n2, t2]], op, args, None, None, None), ms[0]),
            map_put(tk1, n2, True),
            ms[2]
        ]
    ]

# True when `b` is a `b1` value and emits `(= (notb b1) (l.eq (l.zext i64 b) 0))`: returns (operand . state).
def xa_air_opt_loop_not_b1(b, ms, fx):
    z = xa_air_opt_loop_emit(ms, "lv_ovz", "i64", "l.zext", [[sym("imm-type"), "i64"], b], fx)
    return xa_air_opt_loop_emit(tail(z), "lv_no", "b1", "l.eq", [head(z), [sym("imm-i"), 0]], fx)

# True when `(l.load (type i64) V (i off))` reads the immutable length word of a packed vector (off 3) or string
# (off 6) whose kind V's facts prove.
def xa_air_opt_loop_len_load_p(op, args, fx):
    return (
        (
            (
                (
                    (
                        (
                            (
                                lambda f, off:
                                    al_or(
                                        (xa_air_opt_licm_pvec_kind_p(f) if al_equal(off, 3) else None),
                                        lambda: (xa_air_opt_loop_kind_p(f, "string") if al_equal(off, 6) else None)
                                    )
                            )(xa_air_opt_licm_facts_of(nth(1, nth(1, args)), fx[2]), xa_air_opt_loop_imm(nth(2, args)))
                            if al_truthy(xa_air_opt_licm_var_p(nth(1, args)))
                            else None
                        )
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
        if al_equal(op, "l.load")
        else None
    )

# True when a fact list carries `(len-of V)` where V is a proven packed vector or string that is loop invariant.
def xa_air_opt_loop_len_fact_p(facts, lp, fx):
    if (facts is None):
        return None
    elif (pairp(head(facts)) and al_equal(str(head(head(facts))), "len-of") and pairp(tail(head(facts)))):
        vn = nth(1, head(facts))
        vf = xa_air_opt_licm_facts_of(vn, fx[2])
        if ((al_truthy(xa_air_opt_licm_pvec_kind_p(vf)) or al_truthy(xa_air_opt_loop_kind_p(vf, "string"))) and
            al_truthy(xa_air_opt_loop_inv_p([sym("var"), vn], lp, fx))):
            return True
        else:
            return xa_air_opt_loop_len_fact_p(tail(facts), lp, fx)
    else:
        return xa_air_opt_loop_len_fact_p(tail(facts), lp, fx)

# True when variable operand `n` of loop `lp` is the length word of a loop-invariant or length-stable
# (xa-air-opt-loop-lenstable-p) packed vector or string (loaded or carrying a propagated `(len-of V)` fact), or that
# word shifted left by 3 (the limit a raw tagged index is checked against).
def xa_air_opt_loop_len_opnd_p(n, lp, fx, d: int):
    ni = xa_air_opt_loop_def(nth(1, n), fx)
    nop = ("" if (ni is None) else xa_air_opt_licm_opstr(xa_air_inst_op(ni)))
    nargs = (None if (ni is None) else xa_air_inst_args(ni))
    if al_truthy(xa_air_opt_loop_len_fact_p(xa_air_opt_licm_facts_of(nth(1, n), fx[2]), lp, fx)):
        return True
    elif (ni is None):
        return None
    elif (al_truthy(xa_air_opt_loop_len_load_p(nop, nargs, fx)) or
        (not (xa_air_opt_loop_stable_len_hp(nop, nargs, lp, fx, xa_air_opt_loop_identity_am(lp, fx)) is None))):
        return True
    else:
        return (
            (
                (
                    (
                        (
                            xa_air_opt_loop_len_opnd_p(nth(0, nargs), lp, fx, 1)
                            if al_equal(xa_air_opt_loop_imm(nth(1, nargs)), 3)
                            else None
                        )
                        if al_truthy(xa_air_opt_licm_var_p(nth(0, nargs)))
                        else None
                    )
                    if al_num_eq(xa_list_len(nargs), 2)
                    else None
                )
                if al_equal(nop, "l.shl")
                else None
            )
            if al_num_eq(d, 0)
            else None
        )

# Materializes operand `a` at the loop entry: (operand . state), or nil when `a` varies in the loop.
def xa_air_opt_loop_mat(a, lp, fx, am, ms, d: int):
    if (not al_truthy(xa_air_opt_licm_var_p(a))):
        return cons(a, ms)
    elif (d > 6):
        return None
    elif (nth(1, a) in ms[2]):
        return cons(ms[2].get(nth(1, a)), ms)
    else:
        return xa_air_opt_loop_mat_var(nth(1, a), lp, fx, am, ms, d)

# Variable case of xa-air-opt-loop-mat: outside values stay, invariant header parameters map through `am`, and pure
# or length-word instructions of the body are re-emitted over materialized operands.
def xa_air_opt_loop_mat_var(vn, lp, fx, am, ms, d):
    site = xa_air_opt_licm_site(vn, fx[2], fx[0])
    if (site is None):
        return None
    elif (not (nth(0, site) in lp[1])):
        return cons([sym("var"), vn], ms)
    elif (not (nth(1, site) is None)):
        return xa_air_opt_loop_mat_ins(nth(1, site), lp, fx, am, ms, d)
    elif (al_num_eq(nth(0, site), lp[0]) and
        (vn in am) and
        al_truthy(xa_air_opt_loop_inv_param_p(vn, lp, fx))):
        return cons(am.get(vn), ms)
    else:
        return None

# True unless `(l.val.bits A)` reads a `val` not proven a non-pointer in a loop with a safepoint (or an unknown or
# region op): the raw bits of a heap pointer taken at the loop entry go stale once the loop moves the object, the
# same rule as LICM (xa-air-opt-licm-stable-p hoists raw `val` bits out of safepoint loops only for non-pointers).
def xa_air_opt_loop_bits_ok_p(op, args, lp, fx):
    return (
        True
        if (not al_equal(op, "l.val.bits"))
        else al_or(
            (
                (
                    xa_air_opt_licm_nonptr_facts_p(xa_air_opt_licm_facts_of(nth(1, head(args)), fx[2]))
                    if al_truthy(xa_air_opt_licm_var_p(head(args)))
                    else None
                )
                if pairp(args)
                else None
            ),
            lambda: (
                lambda blocks:
                    (
                        lambda sum_2:
                            al_bool((not (al_truthy(nth(0, sum_2)) or al_truthy(nth(2, sum_2)))))
                    )(xa_air_opt_licm_summary(
                            lp[2],
                            xa_air_opt_licm_bm_init(blocks, 0, al_len(blocks), {}),
                            blocks,
                            [None, None, None]
                        ))
            )(fx[0])
        )
    )

# Instruction case of xa-air-opt-loop-mat (single non-`b1`, non-`ptr` result; total pure op or length word; raw
# bits only of a proven non-pointer). The length word of a vector length-equal to a length-stable header parameter
# reads that parameter's entry operand (xa-air-opt-loop-stable-len-hp).
def xa_air_opt_loop_mat_ins(ins, lp, fx, am, ms, d):
    op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
    dsts = xa_air_inst_dsts(ins)
    dty = (nth(1, head(dsts)) if (pairp(dsts) and (tail(dsts) is None)) else None)
    args = xa_air_inst_args(ins)
    if (not (stringp(dty) and
        (not al_equal(dty, "b1")) and
        (not al_equal(dty, "ptr")) and
        al_truthy(xa_air_opt_loop_bits_ok_p(op, args, lp, fx)) and
        (al_eq(xa_air_opt_licm_op_class(op), sym("pure")) or
            al_truthy(xa_air_opt_loop_len_load_p(op, args, fx)) or
            (not (xa_air_opt_loop_stable_len_hp(op, args, lp, fx, am) is None))))):
        return None
    else:
        hp = xa_air_opt_loop_stable_len_hp(op, args, lp, fx, am)
        r = (
            xa_air_opt_loop_mat_args(args, lp, fx, am, ms, al_wrap((d + 1)), None)
            if (hp is None)
            else cons([nth(0, args), am.get(hp), nth(2, args)], ms)
        )
        if (r is None):
            return None
        else:
            e = xa_air_opt_loop_emit(tail(r), nth(0, head(dsts)), dty, xa_air_inst_op(ins), head(r), fx)
            ms2 = tail(e)
            return cons(head(e), [ms2[0], ms2[1], map_put(ms2[2], nth(0, head(dsts)), head(e))])

# Materializes an operand list: (operands . state), or nil when any operand varies.
def xa_air_opt_loop_mat_args(args, lp, fx, am, ms, d, acc):
    if (args is None):
        return cons(reverse(acc), ms)
    else:
        r = xa_air_opt_loop_mat(head(args), lp, fx, am, ms, d)
        if (r is None):
            return None
        else:
            return xa_air_opt_loop_mat_args(tail(args), lp, fx, am, tail(r), d, cons(head(r), acc))

# True when operand `a` is loop invariant (a dry materialization succeeds).
def xa_air_opt_loop_inv_p(a, lp, fx):
    return al_bool((not (xa_air_opt_loop_mat(a, lp, fx, xa_air_opt_loop_identity_am(lp, fx), xa_air_opt_loop_ms({}), 0) is None)))

# Parameter map sending each header parameter to itself (for invariance probes).
def xa_air_opt_loop_identity_am(lp, fx):
    return xa_air_opt_loop_am_from(xa_air_blk_params(al_vec_ref(fx[0], lp[0])), xa_air_opt_loop_param_vars(xa_air_blk_params(al_vec_ref(fx[0], lp[0])), None), {})

# Map from each parameter name to the operand at the same position of `ops`.
def xa_air_opt_loop_am_from(params, ops, m):
    if ((params is None) or (ops is None)):
        return m
    else:
        return xa_air_opt_loop_am_from(tail(params), tail(ops), map_put(m, nth(0, head(params)), head(ops)))

# Header guard (cname x-opnd l-opnd t-ref e-ref inv-p): `br c T E` ending the header with c = `l.lt X L` (or
# `l.gt L X`), or the inverted `br c E T` with c = `l.ge X L` (or `l.le L X`, inv-p t) that `(if (>= i n) done ...)`
# lowers to; c defined in the header, T in the body with the header as its only predecessor, E outside, L
# invariant. Else nil.
def xa_air_opt_loop_guard(lp, fx):
    h = lp[0]
    term = xa_air_blk_term(al_vec_ref(fx[0], h))
    args = (None if (term is None) else xa_air_term_args(term))
    if (not ((not (term is None)) and
        al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "br") and
        al_num_eq(xa_list_len(args), 3) and
        al_truthy(xa_air_opt_licm_var_p(nth(0, args))) and
        al_truthy(xa_air_opt_loop_ref_p(nth(1, args))) and
        al_truthy(xa_air_opt_loop_ref_p(nth(2, args))))):
        return None
    else:
        blkidx = fx[1]
        cn = nth(1, nth(0, args))
        cop = (
            xa_air_opt_loop_def_op(nth(0, args), fx)
            if al_equal(xa_air_opt_loop_dblk(cn, fx), h)
            else None
        )
        ca = xa_air_opt_loop_def_args(nth(0, args), fx)
        inv = (al_equal(cop, "l.ge") or al_equal(cop, "l.le"))
        tref = nth((2 if al_truthy(inv) else 1), args)
        eref = nth((1 if al_truthy(inv) else 2), args)
        ti = blkidx.get(nth(1, tref))
        ei = blkidx.get(nth(1, eref))
        tps = (fx[3].get(ti) if numberp(ti) else None)
        xl = (None if (not al_num_eq(xa_list_len(ca), 2)) else ([nth(0, ca), nth(1, ca)] if (al_equal(cop, "l.lt") or al_equal(cop, "l.ge")) else ([nth(1, ca), nth(0, ca)] if (al_equal(cop, "l.gt") or al_equal(cop, "l.le")) else None)))
        if ((not (xl is None)) and
            numberp(ti) and
            numberp(ei) and
            (ti in lp[1]) and
            (not (ei in lp[1])) and
            pairp(tps) and
            (tail(tps) is None) and
            al_num_eq(head(tps), h) and
            al_truthy(xa_air_opt_loop_inv_p(nth(1, xl), lp, fx))):
            return [cn, nth(0, xl), nth(1, xl), tref, eref, inv]
        else:
            return None

# True when operand `a` is the IV value X of parameter `p`: `(l.val.bits p)` for a tagged p, p itself otherwise.
def xa_air_opt_loop_x_p(a, p, pval, fx):
    if al_truthy(pval):
        return (
            al_equal(xa_air_opt_loop_def_op(a, fx), "l.val.bits") and
            al_equal(head(xa_air_opt_loop_def_args(a, fx)), [sym("var"), p])
        )
    else:
        return al_equal(a, [sym("var"), p])

# Step c of `(l.add X (i c))` or `(l.add (i c) X)` over the IV value of `p`, or nil (c > 0, below 2^20, a
# multiple of 8 when p is tagged).
def xa_air_opt_loop_add_step(op, args, p, pval, fx):
    c0 = (xa_air_opt_loop_imm(nth(1, args)) if al_num_eq(xa_list_len(args), 2) else None)
    c1 = (xa_air_opt_loop_imm(nth(0, args)) if al_num_eq(xa_list_len(args), 2) else None)
    c = (c0 if (numberp(c0) and al_truthy(xa_air_opt_loop_x_p(nth(0, args), p, pval, fx))) else (c1 if (numberp(c1) and al_truthy(xa_air_opt_loop_x_p(nth(1, args), p, pval, fx))) else None))
    if ((al_equal(op, "l.add") or al_equal(op, "l.add.ovf")) and
        numberp(c) and
        (c > 0) and
        (c < 1048576) and
        ((not al_truthy(pval)) or al_num_eq((c & 7), 0))):
        return c
    else:
        return None

# Step of a plain-add latch value `u` of the IV `p`: `(l.add X (i c))`, or `(l.fix.word w)` of one for tagged p.
def xa_air_opt_loop_plain_step(u, p, pval, fx):
    if (not al_truthy(xa_air_opt_licm_var_p(u))):
        return None
    elif (not al_truthy(pval)):
        if al_equal(xa_air_opt_loop_def_op(u, fx), "l.add"):
            return xa_air_opt_loop_add_step("l.add", xa_air_opt_loop_def_args(u, fx), p, None, fx)
        else:
            return None
    elif al_equal(xa_air_opt_loop_def_op(u, fx), "l.fix.word"):
        w = head(xa_air_opt_loop_def_args(u, fx))
        if al_equal(xa_air_opt_loop_def_op(w, fx), "l.add"):
            return xa_air_opt_loop_add_step("l.add", xa_air_opt_loop_def_args(w, fx), p, True, fx)
        else:
            return None
    else:
        return None

# Classifies one incoming edge `q -> M` of an overflow-merge latch value: ('fast c flag) for `(l.fix.word w)` of a
# `l.add.ovf` result, ('slow r flag) when q is reached only from the true arm of `br flag` in block r, else nil.
def xa_air_opt_loop_ovf_edge(q, mname, j, lp, p, fx):
    blocks = fx[0]
    al = xa_air_opt_loop_edge_args(al_vec_ref(blocks, q), mname)
    a = (None if (al_eq(al, sym("no")) or (j >= xa_list_len(al))) else nth(j, al))
    w = (
        head(xa_air_opt_loop_def_args(a, fx))
        if al_equal(xa_air_opt_loop_def_op(a, fx), "l.fix.word")
        else None
    )
    wi = (xa_air_opt_loop_def(nth(1, w), fx) if al_truthy(xa_air_opt_licm_var_p(w)) else None)
    wds = (None if (wi is None) else xa_air_inst_dsts(wi))
    qps = fx[3].get(q)
    if ((not (wi is None)) and
        al_num_eq(xa_list_len(wds), 2) and
        al_equal(nth(0, head(wds)), nth(1, w)) and
        numberp(xa_air_opt_loop_add_step(xa_air_opt_licm_opstr(xa_air_inst_op(wi)), xa_air_inst_args(wi), p, True, fx)) and
        al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(wi)), "l.add.ovf")):
        return [
            sym("fast"),
            xa_air_opt_loop_add_step("l.add.ovf", xa_air_inst_args(wi), p, True, fx),
            nth(0, nth(1, wds))
        ]
    elif (pairp(qps) and
        (tail(qps) is None) and
        (head(qps) in lp[1]) and
        (not al_num_eq(head(qps), lp[0]))):
        return xa_air_opt_loop_slow_edge(q, head(qps), blocks)
    else:
        return None

# ('slow r flag) when block r ends in `br flag Q X` whose true arm is block q and false arm another block.
def xa_air_opt_loop_slow_edge(q, r, blocks):
    term = xa_air_blk_term(al_vec_ref(blocks, r))
    args = (None if (term is None) else xa_air_term_args(term))
    qn = xa_air_blk_name(al_vec_ref(blocks, q))
    if ((not (term is None)) and
        al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "br") and
        al_num_eq(xa_list_len(args), 3) and
        al_truthy(xa_air_opt_licm_var_p(nth(0, args))) and
        al_truthy(xa_air_opt_loop_ref_p(nth(1, args))) and
        al_truthy(xa_air_opt_loop_ref_p(nth(2, args))) and
        al_equal(nth(1, nth(1, args)), qn) and
        (not al_equal(nth(1, nth(2, args)), qn))):
        return [sym("slow"), r, nth(1, nth(0, args))]
    else:
        return None

# Folds the edge classes of an overflow-merge latch value into (c flag slow-rs), or nil when inconsistent.
def xa_air_opt_loop_ovf_fold(qs, mname, j, lp, p, fx, c, flag, rs):
    if (qs is None):
        if (numberp(c) and (not (flag is None))):
            return [c, flag, rs]
        else:
            return None
    else:
        e = (xa_air_opt_loop_ovf_edge(head(qs), mname, j, lp, p, fx) if (head(qs) in lp[1]) else None)
        if (e is None):
            return None
        elif al_eq(nth(0, e), sym("fast")):
            if (((c is None) or al_equal(c, nth(1, e))) and ((flag is None) or al_equal(flag, nth(2, e)))):
                return xa_air_opt_loop_ovf_fold(tail(qs), mname, j, lp, p, fx, nth(1, e), nth(2, e), rs)
            else:
                return None
        elif ((flag is None) or al_equal(flag, nth(2, e))):
            return xa_air_opt_loop_ovf_fold(tail(qs), mname, j, lp, p, fx, c, nth(2, e), cons(nth(1, e), rs))
        else:
            return None

# Overflow-merge step (c slow-rs) of a tagged latch value `u` that is a body block parameter, or nil.
def xa_air_opt_loop_ovf_step(u, lp, p, fx):
    site = (xa_air_opt_licm_site(nth(1, u), fx[2], fx[0]) if al_truthy(xa_air_opt_licm_var_p(u)) else None)
    m = (nth(0, site) if (pairp(site) and (nth(1, site) is None)) else None)
    if ((m is None) or al_num_eq(m, lp[0]) or (not (m in lp[1]))):
        return None
    else:
        mblk = al_vec_ref(fx[0], m)
        j = xa_air_opt_loop_param_idx(xa_air_blk_params(mblk), nth(1, u), 0)
        r = xa_air_opt_loop_ovf_fold(fx[3].get(m), xa_air_blk_name(mblk), j, lp, p, fx, None, None, None)
        if (r is None):
            return None
        else:
            return [nth(0, r), nth(2, r)]

# Induction record #(pidx pname pval x l c t-ref e-ref form slow-rs cname inv-p) of a canonical loop, or nil. A
# tagged IV must carry the `fix` fact: its raw bits then never move under a GC, so every `(l.val.bits p)` agrees.
# inv-p marks an inverted guard (exit on the true arm, see xa-air-opt-loop-guard).
def xa_air_opt_loop_iv(lp, fx):
    g = xa_air_opt_loop_guard(lp, fx)
    h = lp[0]
    hps = xa_air_blk_params(al_vec_ref(fx[0], h))
    x = (None if (g is None) else nth(1, g))
    xop = xa_air_opt_loop_def_op(x, fx)
    pv = (None if (not al_truthy(xa_air_opt_licm_var_p(x))) else (head(xa_air_opt_loop_def_args(x, fx)) if al_equal(xop, "l.val.bits") else x))
    pn = (nth(1, pv) if al_truthy(xa_air_opt_licm_var_p(pv)) else None)
    k = (-1 if (pn is None) else xa_air_opt_loop_param_idx(hps, pn, 0))
    pty = (None if (k < 0) else nth(1, nth(k, hps)))
    pval = al_equal(pty, "val")
    if ((k < 0) or
        (not (al_truthy(pval) or al_equal(pty, "i64"))) or
        (al_truthy(pval) and
            (not (al_equal(xop, "l.val.bits") and al_truthy(xa_air_opt_licm_tag_p(nth(2, nth(k, hps)), "fix")))))):
        return None
    else:
        u = nth(k, lp[6])
        c0 = xa_air_opt_loop_plain_step(u, pn, pval, fx)
        ov = (None if (numberp(c0) or (not al_truthy(pval))) else xa_air_opt_loop_ovf_step(u, lp, pn, fx))
        if numberp(c0):
            return [k, pn, pval, x, nth(2, g), c0, nth(3, g), nth(4, g), sym("add"), None, nth(0, g), nth(5, g)]
        elif pairp(ov):
            return [
                k,
                pn,
                pval,
                x,
                nth(2, g),
                nth(0, ov),
                nth(3, g),
                nth(4, g),
                sym("ovf"),
                nth(1, ov),
                nth(0, g),
                nth(5, g)
            ]
        else:
            return None

# Adds fresh names for the parameters or instruction destinations `ds` to the value map: returns (vmap . taken).
def xa_air_opt_loop_name_vals(ds, fx, vmap, taken):
    if (ds is None):
        return cons(vmap, taken)
    else:
        nn = xa_air_opt_licm_fresh(nth(0, head(ds)), "_lc", 0, fx[2], taken)
        return xa_air_opt_loop_name_vals(tail(ds), fx, map_put(vmap, nth(0, head(ds)), [sym("var"), nn]), map_put(taken, nn, True))

# Adds fresh names for the destinations of insts[i..n) to the value map: returns (vmap . taken).
def xa_air_opt_loop_name_insts(insts, i: int, n: int, fx, vmap, taken):
    if (i >= n):
        return cons(vmap, taken)
    else:
        r = xa_air_opt_loop_name_vals(xa_air_inst_dsts(al_vec_ref(insts, i)), fx, vmap, taken)
        return xa_air_opt_loop_name_insts(insts, al_wrap((i + 1)), n, fx, head(r), tail(r))

# Fresh block and value names for a clone of `blks` (block records): returns #(bmap vmap taken).
def xa_air_opt_loop_name_blks(blks, fx, sfx, bmap, vmap, taken):
    if (blks is None):
        return [bmap, vmap, taken]
    else:
        blk = head(blks)
        bn = xa_air_opt_loop_fresh_blk(xa_air_blk_name(blk), sfx, 0, fx[1], taken)
        r1 = xa_air_opt_loop_name_vals(xa_air_blk_params(blk), fx, vmap, map_put(taken, bn, True))
        insts = xa_air_blk_insts(blk)
        r2 = xa_air_opt_loop_name_insts(insts, 0, al_len(insts), fx, head(r1), tail(r1))
        return xa_air_opt_loop_name_blks(tail(blks), fx, sfx, map_put(bmap, xa_air_blk_name(blk), bn), head(r2), tail(r2))

# Destinations or parameters renamed through the value map.
def xa_air_opt_loop_ren_ds(ds, vmap, acc):
    if (ds is None):
        return reverse(acc)
    else:
        d = head(ds)
        return xa_air_opt_loop_ren_ds(tail(ds), vmap, cons((cons(nth(1, vmap.get(nth(0, d))), tail(d)) if (nth(0, d) in vmap) else d), acc))

# Block parameters renamed through the value map, their `len-of` facts rewritten too.
def xa_air_opt_loop_ren_params(ps, vmap, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        nn = (nth(1, vmap.get(nth(0, p))) if (nth(0, p) in vmap) else nth(0, p))
        return xa_air_opt_loop_ren_params(tail(ps), vmap, cons(
            (
                [nn, nth(1, p), xa_air_opt_subst_facts(nth(2, p), vmap, None)]
                if pairp(tail(tail(p)))
                else cons(nn, tail(p))
            ),
            acc
        ))

# Instructions of a cloned block: operands substituted and destinations renamed.
def xa_air_opt_loop_ren_insts(insts, i: int, n: int, vmap, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = xa_air_opt_subst_inst(al_vec_ref(insts, i), vmap)
        return xa_air_opt_loop_ren_insts(insts, al_wrap((i + 1)), n, vmap, cons(
            xa_air_mk_inst(
                xa_air_opt_loop_ren_ds(xa_air_inst_dsts(ins), vmap, None),
                xa_air_inst_op(ins),
                xa_air_inst_args(ins),
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            ),
            acc
        ))

# Clone of one block under (bmap vmap): renamed parameters, instructions, edge arguments and in-loop targets.
def xa_air_opt_loop_clone_blk(blk, bmap, vmap):
    insts = xa_air_blk_insts(blk)
    return xa_air_mk_blk(
        -1,
        bmap.get(xa_air_blk_name(blk)),
        xa_air_opt_loop_ren_params(xa_air_blk_params(blk), vmap, None),
        xa_air_opt_loop_ren_insts(insts, 0, al_len(insts), vmap, None),
        xa_air_opt_loop_rt_term(xa_air_opt_subst_term(xa_air_blk_term(blk), vmap), bmap, None, None),
        xa_air_blk_attrs(blk)
    )

# Clones the blocks `blks`: returns #(new-blocks bmap vmap taken), new blocks in the order of `blks`.
def xa_air_opt_loop_clone(blks, fx, sfx, taken):
    nm = xa_air_opt_loop_name_blks(blks, fx, sfx, {}, {}, taken)
    return [xa_air_opt_loop_clone_list(blks, nm[0], nm[1], None), nm[0], nm[1], nm[2]]

# Tail-recursive list loop of xa-air-opt-loop-clone.
def xa_air_opt_loop_clone_list(blks, bmap, vmap, acc):
    if (blks is None):
        return reverse(acc)
    else:
        return xa_air_opt_loop_clone_list(tail(blks), bmap, vmap, cons(xa_air_opt_loop_clone_blk(head(blks), bmap, vmap), acc))

# Current block records of `bids` from the working replacement map `rm` (falling back to the original blocks).
def xa_air_opt_loop_cur_blks(bids, rm, blocks, acc):
    if (bids is None):
        return reverse(acc)
    else:
        return xa_air_opt_loop_cur_blks(tail(bids), rm, blocks, cons((rm.get(head(bids)) if (head(bids) in rm) else al_vec_ref(blocks, head(bids))), acc))

# Replaces, in a block list, the block named `name` by the block record `nblk`.
def xa_air_opt_loop_replace_named(blks, name, nblk, acc):
    if (blks is None):
        return reverse(acc)
    elif al_equal(xa_air_blk_name(head(blks)), name):
        return xa_air_opt_loop_replace_named(tail(blks), name, nblk, cons(nblk, acc))
    else:
        return xa_air_opt_loop_replace_named(tail(blks), name, nblk, cons(head(blks), acc))

# Block named `name` in a block list, or nil.
def xa_air_opt_loop_find_named(blks, name):
    if (blks is None):
        return None
    elif al_equal(xa_air_blk_name(head(blks)), name):
        return head(blks)
    else:
        return xa_air_opt_loop_find_named(tail(blks), name)

# Dispatch skeleton #(dname dparams am taken): fresh copies of the header parameters (facts kept) mapping each header
# parameter name to its copy.
def xa_air_opt_loop_disp(lp, fx, taken):
    hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]))
    dn = xa_air_opt_loop_fresh_blk(lp[5], "_lvd", 0, fx[1], taken)
    r = xa_air_opt_loop_name_vals(hps, fx, {}, map_put(taken, dn, True))
    dps = xa_air_opt_loop_ren_params(hps, head(r), None)
    return [dn, dps, xa_air_opt_loop_am_from(hps, xa_air_opt_loop_param_vars(dps, None), {}), tail(r)]

# New function from the original blocks with replacements `rm` (id -> block) and appended blocks `extra`; the
# preheader's edge to the header is redirected to the block named `dname`.
def xa_air_opt_loop_assemble(fn, fx, lp, rm, extra, dname):
    pre = lp[4]
    pblk = (rm.get(pre) if (pre in rm) else al_vec_ref(fx[0], pre))
    rm2 = map_put(rm, pre, xa_air_opt_loop_retarget(pblk, map_put({}, lp[5], dname), None, None))
    return xa_air_opt_rebuild_fn(
        fn,
        xa_air_list_to_vec(xa_air_opt_loop_blk_list(fx[0], 0, al_len(fx[0]), rm2, extra, None))
    )

# Tail-recursive block list builder of xa-air-opt-loop-assemble.
def xa_air_opt_loop_blk_list(blocks, i: int, n: int, rm, extra, acc):
    if (i >= n):
        return xa_rev_prepend(acc, extra)
    else:
        return xa_air_opt_loop_blk_list(blocks, al_wrap((i + 1)), n, rm, extra, cons((rm.get(i) if (i in rm) else al_vec_ref(blocks, i)), acc))

# Dispatch block from a skeleton, the materialization state's instructions and a terminator.
def xa_air_opt_loop_disp_blk(dk, ms, term):
    return xa_air_mk_blk(-1, dk[0], dk[1], xa_air_list_to_vec(reverse(ms[0])), term, None)

# Entry IV value B0 at the dispatch block: the raw bits of the entry operand of a tagged IV, the operand otherwise.
def xa_air_opt_loop_b0(iv, dk, ms, fx):
    a0 = dk[2].get(iv[1])
    if al_truthy(iv[2]):
        return xa_air_opt_loop_emit(ms, "lv_b0", "i64", "l.val.bits", [a0], fx)
    else:
        return cons(a0, ms)

# Conjunction of `b1` operands as one `b1` value: zero-extended, and-ed, compared with 0. Returns (operand . state).
def xa_air_opt_loop_all(cs, ms, fx):
    if (tail(cs) is None):
        return cons(head(cs), ms)
    else:
        z = xa_air_opt_loop_zexts(cs, ms, fx, None)
        a = xa_air_opt_loop_ands(tail(head(z)), head(head(z)), tail(z), fx)
        return xa_air_opt_loop_emit(tail(a), "lv_ok", "b1", "l.ne", [head(a), [sym("imm-i"), 0]], fx)

# Zero-extends each `b1` operand to `i64`: returns (operands . state).
def xa_air_opt_loop_zexts(cs, ms, fx, acc):
    if (cs is None):
        return cons(reverse(acc), ms)
    else:
        e = xa_air_opt_loop_emit(ms, "lv_z", "i64", "l.zext", [[sym("imm-type"), "i64"], head(cs)], fx)
        return xa_air_opt_loop_zexts(tail(cs), tail(e), fx, cons(head(e), acc))

# Bitwise and of `i64` operands onto an accumulator operand: returns (operand . state).
def xa_air_opt_loop_ands(zs, acc, ms, fx):
    if (zs is None):
        return cons(acc, ms)
    else:
        e = xa_air_opt_loop_emit(ms, "lv_a", "i64", "l.and", [acc, head(zs)], fx)
        return xa_air_opt_loop_ands(tail(zs), head(e), tail(e), fx)

# True when every latch block in `latches` passes `(var pname)` unchanged at parameter index `k` of header `hname`.
def xa_air_opt_loop_all_latches_inv_p(latches, hname, pname, k: int, blocks):
    if (latches is None):
        return True
    else:
        al = xa_air_opt_loop_edge_args(al_vec_ref(blocks, head(latches)), hname)
        if ((not al_eq(al, sym("no"))) and
            (k < xa_list_len(al)) and
            al_equal(nth(k, al), [sym("var"), pname])):
            return xa_air_opt_loop_all_latches_inv_p(tail(latches), hname, pname, k, blocks)
        else:
            return None

# Common variable name passed at parameter index `k` by all outside predecessors `outs` into `hname`, or nil.
def xa_air_opt_loop_outs_same_var(outs, hname, k: int, blocks, cur):
    if (outs is None):
        return cur
    else:
        al = xa_air_opt_loop_edge_args(al_vec_ref(blocks, head(outs)), hname)
        a = (nth(k, al) if ((not al_eq(al, sym("no"))) and (k < xa_list_len(al))) else None)
        if (al_truthy(xa_air_opt_licm_var_p(a)) and ((cur is None) or al_equal(cur, nth(1, a)))):
            return xa_air_opt_loop_outs_same_var(tail(outs), hname, k, blocks, nth(1, a))
        else:
            return None

# True when fact `f` is already present in `facts`.
def xa_air_opt_loop_fact_mem_p(f, facts):
    if (facts is None):
        return None
    elif al_equal(head(facts), f):
        return True
    else:
        return xa_air_opt_loop_fact_mem_p(f, tail(facts))

# Merges propagatable facts (`fix`, `kind`, and dominating `len-of`) from `src-facts` into `dst-facts`.
def xa_air_opt_loop_merge_facts(src_facts, dst_facts, pty, h, fx, changed):
    if (src_facts is None):
        return cons(dst_facts, changed)
    else:
        f = head(src_facts)
        ok = (None if al_truthy(xa_air_opt_loop_fact_mem_p(f, dst_facts)) else (True if (al_equal(pty, "val") and al_equal(str(f), "fix")) else (True if (al_equal(pty, "val") and pairp(f) and al_equal(str(head(f)), "kind")) else ((
            lambda vb:
                (xa_air_v_dom_p(vb, h, fx[5]) if numberp(vb) else None)
        )(xa_air_opt_loop_dblk(nth(1, f), fx)) if (al_equal(pty, "i64") and pairp(f) and al_equal(str(head(f)), "len-of") and pairp(tail(f))) else None))))
        return xa_air_opt_loop_merge_facts(tail(src_facts), (cons(f, dst_facts) if al_truthy(ok) else dst_facts), pty, h, fx, (changed if al_truthy(changed) else ok))

# Propagates invariant facts into the parameters of one loop header `h`: returns (new-params extra-fm changed-p).
def xa_air_opt_loop_prop_params(ps, k: int, h, hname, latches, outs, fx, fm, acc, changed):
    if (ps is None):
        return [reverse(acc), fm, changed]
    else:
        p = head(ps)
        pn = nth(0, p)
        pty = nth(1, p)
        pfs = (nth(2, p) if pairp(tail(tail(p))) else None)
        src = (
            xa_air_opt_loop_outs_same_var(outs, hname, k, fx[0], None)
            if ((al_equal(pty, "val") or al_equal(pty, "i64")) and
                al_truthy(xa_air_opt_loop_all_latches_inv_p(latches, hname, pn, k, fx[0])))
            else None
        )
        sfs = (None if (src is None) else (fm.get(src) if (src in fm) else xa_air_opt_licm_facts_of(src, fx[2])))
        mg = (cons(pfs, None) if (sfs is None) else xa_air_opt_loop_merge_facts(sfs, pfs, pty, h, fx, None))
        np = ([pn, pty, head(mg)] if al_truthy(tail(mg)) else p)
        fm2 = (map_put(fm, pn, head(mg)) if al_truthy(tail(mg)) else fm)
        return xa_air_opt_loop_prop_params(tail(ps), al_wrap((k + 1)), h, hname, latches, outs, fx, fm2, cons(np, acc), (changed if al_truthy(changed) else tail(mg)))

# Walks RPO headers (outer before inner) propagating invariant `kind`, `fix` and `len-of` facts across nested loops.
def xa_air_opt_loop_prop_hdrs(rpo, fx, rm, fm, changed):
    if (rpo is None):
        return cons(rm, changed)
    else:
        h = head(rpo)
        if (not (h in fx[6])):
            return xa_air_opt_loop_prop_hdrs(tail(rpo), fx, rm, fm, changed)
        else:
            blocks = fx[0]
            latches = fx[6].get(h)
            body = xa_air_opt_licm_body_wl(latches, map_put({}, h, True), fx[3], fx[7])
            outs = xa_air_opt_licm_outside_preds(fx[3].get(h), body, None)
            hblk = al_vec_ref(blocks, h)
            res = (
                None
                if (outs is None)
                else xa_air_opt_loop_prop_params(xa_air_blk_params(hblk), 0, h, xa_air_blk_name(hblk), latches, outs, fx, fm, None, None)
            )
            if ((not (res is None)) and al_truthy(nth(2, res))):
                h2 = xa_air_mk_blk(
                    h,
                    xa_air_blk_name(hblk),
                    nth(0, res),
                    xa_air_blk_insts(hblk),
                    xa_air_blk_term(hblk),
                    xa_air_blk_attrs(hblk)
                )
                return xa_air_opt_loop_prop_hdrs(tail(rpo), fx, map_put(rm, h, h2), nth(1, res), True)
            else:
                return xa_air_opt_loop_prop_hdrs(tail(rpo), fx, rm, (fm if (res is None) else nth(1, res)), changed)

# Propagates invariant vector/string `kind`, `fix`, and dominating `len-of` facts across nested loop headers.
def xa_air_opt_loop_prop_facts(fn):
    fx = xa_air_opt_loop_fcx(fn)
    if (fx is None):
        return fn
    else:
        r = xa_air_opt_loop_prop_hdrs(fx[4], fx, {}, {}, None)
        if (not al_truthy(tail(r))):
            return fn
        else:
            return xa_air_opt_opt_rebuild_or_noop(fn, fx, head(r))

# Rebuilds `fn` from `fx` with replaced blocks `rm`.
def xa_air_opt_opt_rebuild_or_noop(fn, fx, rm):
    return xa_air_opt_rebuild_fn(
        fn,
        xa_air_list_to_vec(xa_air_opt_loop_blk_list(fx[0], 0, al_len(fx[0]), rm, None, None))
    )

# True when operand `a` is the untagged IV `u`: `(l.sar X 3)` for a tagged IV, `(var pn)` otherwise.
def xa_air_opt_loop_u_p(a, pn, pval, fx):
    if al_truthy(pval):
        return (
            (
                xa_air_opt_loop_x_p(nth(0, xa_air_opt_loop_def_args(a, fx)), pn, True, fx)
                if al_equal(nth(1, xa_air_opt_loop_def_args(a, fx)), [sym("imm-i"), 3])
                else None
            )
            if al_equal(xa_air_opt_loop_def_op(a, fx), "l.sar")
            else None
        )
    else:
        return al_equal(a, [sym("var"), pn])

# True when operand `k` is a loop-invariant `i64` constant or variable.
def xa_air_opt_loop_inv_i64_p(k, lp, fx):
    return (
        True
        if numberp(xa_air_opt_loop_imm(k))
        else (
            (
                xa_air_opt_loop_inv_p(k, lp, fx)
                if al_equal(xa_air_opt_licm_type_of(nth(1, k), fx[2]), "i64")
                else None
            )
            if al_truthy(xa_air_opt_licm_var_p(k))
            else None
        )
    )

# Constant stride `s` in 2..16 of an untagged product `u * s` or `u << sh`, or nil.
def xa_air_opt_loop_affine_mul(a, pn, pval, fx):
    op = xa_air_opt_loop_def_op(a, fx)
    args = xa_air_opt_loop_def_args(a, fx)
    if (al_equal(op, "l.mul") and al_num_eq(xa_list_len(args), 2)):
        c0 = xa_air_opt_loop_imm(nth(1, args))
        c1 = xa_air_opt_loop_imm(nth(0, args))
        if (numberp(c0) and
            (c0 >= 2) and
            (c0 <= 16) and
            al_truthy(xa_air_opt_loop_u_p(nth(0, args), pn, pval, fx))):
            return c0
        elif (numberp(c1) and
            (c1 >= 2) and
            (c1 <= 16) and
            al_truthy(xa_air_opt_loop_u_p(nth(1, args), pn, pval, fx))):
            return c1
        else:
            return None
    elif (al_equal(op, "l.shl") and al_num_eq(xa_list_len(args), 2)):
        sh = xa_air_opt_loop_imm(nth(1, args))
        if (numberp(sh) and
            (sh >= 1) and
            (sh <= 4) and
            al_truthy(xa_air_opt_loop_u_p(nth(0, args), pn, pval, fx))):
            return al_wrap((1 << (sh & 63)))
        else:
            return None
    else:
        return None

# Constant stride `s` in 2..16 of a tagged product `X * s`, `u * (8*s)` or `X << sh`, or nil.
def xa_air_opt_loop_affine_tmul(a, pn, fx):
    op = xa_air_opt_loop_def_op(a, fx)
    args = xa_air_opt_loop_def_args(a, fx)
    if (al_equal(op, "l.mul") and al_num_eq(xa_list_len(args), 2)):
        c0 = xa_air_opt_loop_imm(nth(1, args))
        c1 = xa_air_opt_loop_imm(nth(0, args))
        if (numberp(c0) and
            (c0 >= 2) and
            (c0 <= 16) and
            al_truthy(xa_air_opt_loop_x_p(nth(0, args), pn, True, fx))):
            return c0
        elif (numberp(c1) and
            (c1 >= 2) and
            (c1 <= 16) and
            al_truthy(xa_air_opt_loop_x_p(nth(1, args), pn, True, fx))):
            return c1
        elif (numberp(c0) and
            (c0 >= 16) and
            (c0 <= 128) and
            al_num_eq((c0 & 7), 0) and
            al_truthy(xa_air_opt_loop_u_p(nth(0, args), pn, True, fx))):
            return al_wrap((c0 // 8))
        elif (numberp(c1) and
            (c1 >= 16) and
            (c1 <= 128) and
            al_num_eq((c1 & 7), 0) and
            al_truthy(xa_air_opt_loop_u_p(nth(1, args), pn, True, fx))):
            return al_wrap((c1 // 8))
        else:
            return None
    elif (al_equal(op, "l.shl") and al_num_eq(xa_list_len(args), 2)):
        sh = xa_air_opt_loop_imm(nth(1, args))
        if (numberp(sh) and
            (sh >= 1) and
            (sh <= 4) and
            al_truthy(xa_air_opt_loop_x_p(nth(0, args), pn, True, fx))):
            return al_wrap((1 << (sh & 63)))
        elif (numberp(sh) and
            (sh >= 4) and
            (sh <= 7) and
            al_truthy(xa_air_opt_loop_u_p(nth(0, args), pn, True, fx))):
            return al_wrap((1 << (al_wrap((sh - 3)) & 63)))
        else:
            return None
    else:
        return None

# Matches an untagged affine expression of `u`: `(tag stride k-opnd nil)`, or nil.
def xa_air_opt_loop_affine_untagged(i, lp, pn, pval, fx):
    op = xa_air_opt_loop_def_op(i, fx)
    args = xa_air_opt_loop_def_args(i, fx)
    if al_truthy(xa_air_opt_loop_u_p(i, pn, pval, fx)):
        return [sym("id"), 1, [sym("imm-i"), 0], None]
    elif (al_equal(op, "l.add") and al_num_eq(xa_list_len(args), 2)):
        a = nth(0, args)
        b = nth(1, args)
        if (al_truthy(xa_air_opt_loop_u_p(a, pn, pval, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(b, lp, fx))):
            return [sym("add"), 1, b, None]
        elif (al_truthy(xa_air_opt_loop_u_p(b, pn, pval, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(a, lp, fx))):
            return [sym("add"), 1, a, None]
        elif (numberp(xa_air_opt_loop_affine_mul(a, pn, pval, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(b, lp, fx))):
            return [sym("mul-add"), xa_air_opt_loop_affine_mul(a, pn, pval, fx), b, None]
        elif (numberp(xa_air_opt_loop_affine_mul(b, pn, pval, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(a, lp, fx))):
            return [sym("mul-add"), xa_air_opt_loop_affine_mul(b, pn, pval, fx), a, None]
        else:
            return None
    elif (al_equal(op, "l.sub") and al_num_eq(xa_list_len(args), 2)):
        a = nth(0, args)
        b = nth(1, args)
        if (al_truthy(xa_air_opt_loop_u_p(a, pn, pval, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(b, lp, fx))):
            return [sym("sub"), 1, b, None]
        elif (al_truthy(xa_air_opt_loop_inv_i64_p(a, lp, fx)) and
            al_truthy(xa_air_opt_loop_u_p(b, pn, pval, fx))):
            return [sym("rsub"), 1, a, None]
        elif (numberp(xa_air_opt_loop_affine_mul(a, pn, pval, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(b, lp, fx))):
            return [sym("mul-sub"), xa_air_opt_loop_affine_mul(a, pn, pval, fx), b, None]
        else:
            return None
    elif numberp(xa_air_opt_loop_affine_mul(i, pn, pval, fx)):
        return [sym("mul"), xa_air_opt_loop_affine_mul(i, pn, pval, fx), [sym("imm-i"), 0], None]
    else:
        return None

# Matches a tagged affine expression `W` (either inside `(l.sar W 3)` with `mode = t` or raw with `mode = 'raw`):
# returns `(tag stride k-opnd mode)`, or nil.
def xa_air_opt_loop_affine_tagged(w, lp, pn, fx, mode):
    op = xa_air_opt_loop_def_op(w, fx)
    args = xa_air_opt_loop_def_args(w, fx)
    if (al_equal(op, "l.add") and al_num_eq(xa_list_len(args), 2)):
        a = nth(0, args)
        b = nth(1, args)
        if (al_truthy(xa_air_opt_loop_x_p(a, pn, True, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(b, lp, fx))):
            return [sym("add"), 1, b, mode]
        elif (al_truthy(xa_air_opt_loop_x_p(b, pn, True, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(a, lp, fx))):
            return [sym("add"), 1, a, mode]
        elif (numberp(xa_air_opt_loop_affine_tmul(a, pn, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(b, lp, fx))):
            return [sym("mul-add"), xa_air_opt_loop_affine_tmul(a, pn, fx), b, mode]
        elif (numberp(xa_air_opt_loop_affine_tmul(b, pn, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(a, lp, fx))):
            return [sym("mul-add"), xa_air_opt_loop_affine_tmul(b, pn, fx), a, mode]
        else:
            return None
    elif (al_equal(op, "l.sub") and al_num_eq(xa_list_len(args), 2)):
        a = nth(0, args)
        b = nth(1, args)
        if (al_truthy(xa_air_opt_loop_x_p(a, pn, True, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(b, lp, fx))):
            return [sym("sub"), 1, b, mode]
        elif (al_truthy(xa_air_opt_loop_inv_i64_p(a, lp, fx)) and
            al_truthy(xa_air_opt_loop_x_p(b, pn, True, fx))):
            return [sym("rsub"), 1, a, mode]
        elif (numberp(xa_air_opt_loop_affine_tmul(a, pn, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(b, lp, fx))):
            return [sym("mul-sub"), xa_air_opt_loop_affine_tmul(a, pn, fx), b, mode]
        else:
            return None
    elif numberp(xa_air_opt_loop_affine_tmul(w, pn, fx)):
        return [sym("mul"), xa_air_opt_loop_affine_tmul(w, pn, fx), [sym("imm-i"), 0], mode]
    else:
        return None

# Classifies bounds-check index `i` as an affine function of the IV: `(tag stride k-opnd mode)`, where `mode` is
# `nil` (untagged `u`), `t` (tagged `X` then `l.sar 3`), or `'raw` (raw tagged `X` compared against `len << 3`).
def xa_air_opt_loop_affine_idx(i, lp, iv, fx):
    pn = iv[1]
    pval = iv[2]
    u0 = xa_air_opt_loop_affine_untagged(i, lp, pn, pval, fx)
    if (not (u0 is None)):
        return u0
    elif (al_truthy(pval) and
        al_equal(xa_air_opt_loop_def_op(i, fx), "l.sar") and
        al_equal(nth(1, xa_air_opt_loop_def_args(i, fx)), [sym("imm-i"), 3])):
        return xa_air_opt_loop_affine_tagged(nth(0, xa_air_opt_loop_def_args(i, fx)), lp, pn, fx, True)
    elif (al_truthy(pval) and al_truthy(xa_air_opt_loop_x_p(i, pn, True, fx))):
        return [sym("id"), 1, [sym("imm-i"), 0], sym("raw")]
    elif al_truthy(pval):
        return xa_air_opt_loop_affine_tagged(i, lp, pn, fx, sym("raw"))
    else:
        return None

# Bounds check `(bid cname n-opnd spec)` of body block `b`: it ends in `br (l.ult I N) ...` defined in b, with I an
# affine expression of the IV (untagged, sar-untagged, or raw tagged) and N an invariant length operand; else nil.
def xa_air_opt_loop_check(b, lp, iv, fx):
    term = xa_air_blk_term(al_vec_ref(fx[0], b))
    args = (None if (term is None) else xa_air_term_args(term))
    c = (
        nth(0, args)
        if ((not (term is None)) and
            al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "br") and
            al_num_eq(xa_list_len(args), 3) and
            al_truthy(xa_air_opt_licm_var_p(nth(0, args))))
        else None
    )
    ca = (
        xa_air_opt_loop_def_args(c, fx)
        if ((not (c is None)) and
            al_equal(xa_air_opt_loop_dblk(nth(1, c), fx), b) and
            al_equal(xa_air_opt_loop_def_op(c, fx), "l.ult"))
        else None
    )
    i = (nth(0, ca) if pairp(ca) else None)
    n = (nth(1, ca) if pairp(ca) else None)
    sp = (xa_air_opt_loop_affine_idx(i, lp, iv, fx) if pairp(ca) else None)
    if ((not (sp is None)) and
        al_truthy(xa_air_opt_licm_var_p(n)) and
        al_truthy(xa_air_opt_loop_len_opnd_p(n, lp, fx, 0)) and
        al_truthy(xa_air_opt_loop_inv_p(n, lp, fx))):
        return [b, nth(1, c), n, sp]
    else:
        return None

# Bounds checks of the non-header, non-cold body blocks `bids` (at most 8). Cold negative-index wraparound blocks
# (e.g. `i + len <u len`) are skipped so they never pollute the fast-path dispatch conjunction.
def xa_air_opt_loop_checks(bids, lp, iv, fx, acc):
    if ((bids is None) or (xa_list_len(acc) >= 8)):
        return reverse(acc)
    elif (al_num_eq(head(bids), lp[0]) or
        al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(fx[0], head(bids))), "cold"))):
        return xa_air_opt_loop_checks(tail(bids), lp, iv, fx, acc)
    else:
        ck = xa_air_opt_loop_check(head(bids), lp, iv, fx)
        return xa_air_opt_loop_checks(tail(bids), lp, iv, fx, (acc if (ck is None) else cons(ck, acc)))

# Emits `(l.sar v 3)` when `mode` is `t`, else returns `v` unchanged (for untagged `nil` or raw `'raw`): `(operand . state)`.
def xa_air_opt_loop_untag_if(v, mode, ms, fx):
    if al_eq(mode, True):
        return xa_air_opt_loop_emit(ms, "lv_ix", "i64", "l.sar", [v, [sym("imm-i"), 3]], fx)
    else:
        return cons(v, ms)

# Emits overflow-safe range check for `(op a1 b1)` and `(op a2 b2)` (op = `l.add.ovf`/`l.sub.ovf`) against `[0, mn)`:
# returns `(conds . state)`.
def xa_air_opt_loop_ovf_bounds(op, a1, b1, a2, b2, mode, mn, ms, fx, acc):
    e1 = xa_air_opt_loop_emit2(ms, "lv_lo", "i64", "lv_o1", "b1", op, [a1, b1], fx)
    e2 = xa_air_opt_loop_emit2(nth(2, e1), "lv_hi", "i64", "lv_o2", "b1", op, [a2, b2], fx)
    no1 = xa_air_opt_loop_not_b1(nth(1, e1), nth(2, e2), fx)
    no2 = xa_air_opt_loop_not_b1(nth(1, e2), tail(no1), fx)
    ilo = xa_air_opt_loop_untag_if(nth(0, e1), mode, tail(no2), fx)
    ihi = xa_air_opt_loop_untag_if(nth(0, e2), mode, tail(ilo), fx)
    c_ge = xa_air_opt_loop_emit(tail(ihi), "lv_ge", "b1", "l.ge", [head(ilo), [sym("imm-i"), 0]], fx)
    c_lt = xa_air_opt_loop_emit(tail(c_ge), "lv_lt", "b1", "l.lt", [head(ihi), mn], fx)
    return cons(cons(head(no1), cons(head(no2), cons(head(c_ge), cons(head(c_lt), acc)))), tail(c_lt))

# Emits dispatch condition terms for one affine check `(bid cname n-opnd spec)` given endpoints `#(b0 xhi ulo uhi)`:
# returns `(conds . state)` or nil.
def xa_air_opt_loop_one_cond(ck, lp, fx, am, ep, ms, acc):
    rn = xa_air_opt_loop_mat(nth(2, ck), lp, fx, am, ms, 0)
    sp = nth(3, ck)
    tag = nth(0, sp)
    s = nth(1, sp)
    kop = nth(2, sp)
    tp = nth(3, sp)
    lo = (ep[0] if al_truthy(tp) else ep[2])
    hi = (ep[1] if al_truthy(tp) else ep[3])
    if (rn is None):
        return None
    elif al_eq(tag, sym("id")):
        c_ge = xa_air_opt_loop_emit(tail(rn), "lv_ge", "b1", "l.ge", [lo, [sym("imm-i"), 0]], fx)
        c_lt = xa_air_opt_loop_emit(tail(c_ge), "lv_ck", "b1", "l.lt", [hi, head(rn)], fx)
        return cons(cons(head(c_ge), cons(head(c_lt), acc)), tail(c_lt))
    elif al_eq(tag, sym("mul")):
        ms0 = (al_wrap((s * 8)) if al_eq(tp, sym("raw")) else s)
        c_ge = xa_air_opt_loop_emit(tail(rn), "lv_ge", "b1", "l.ge", [ep[2], [sym("imm-i"), 0]], fx)
        c_sm = xa_air_opt_loop_emit(tail(c_ge), "lv_sm", "b1", "l.lt", [ep[3], [sym("imm-i"), 36028797018963968]], fx)
        phi = xa_air_opt_loop_emit(tail(c_sm), "lv_ph", "i64", "l.mul", [ep[3], [sym("imm-i"), ms0]], fx)
        c_lt = xa_air_opt_loop_emit(tail(phi), "lv_ck", "b1", "l.lt", [head(phi), head(rn)], fx)
        return cons(cons(head(c_ge), cons(head(c_sm), cons(head(c_lt), acc))), tail(c_lt))
    else:
        rk = xa_air_opt_loop_mat(kop, lp, fx, am, tail(rn), 0)
        if (rk is None):
            return None
        elif al_eq(tag, sym("add")):
            return xa_air_opt_loop_ovf_bounds("l.add.ovf", lo, head(rk), hi, head(rk), tp, head(rn), tail(rk), fx, acc)
        elif al_eq(tag, sym("sub")):
            return xa_air_opt_loop_ovf_bounds("l.sub.ovf", lo, head(rk), hi, head(rk), tp, head(rn), tail(rk), fx, acc)
        elif al_eq(tag, sym("rsub")):
            return xa_air_opt_loop_ovf_bounds("l.sub.ovf", head(rk), hi, head(rk), lo, tp, head(rn), tail(rk), fx, acc)
        else:
            c_ge = xa_air_opt_loop_emit(tail(rk), "lv_ge", "b1", "l.ge", [ep[2], [sym("imm-i"), 0]], fx)
            c_sm = xa_air_opt_loop_emit(tail(c_ge), "lv_sm", "b1", "l.lt", [ep[3], [sym("imm-i"), 36028797018963968]], fx)
            ms0 = (al_wrap((s * 8)) if al_truthy(tp) else s)
            plo = xa_air_opt_loop_emit(tail(c_sm), "lv_pl", "i64", "l.mul", [ep[2], [sym("imm-i"), ms0]], fx)
            phi = xa_air_opt_loop_emit(tail(plo), "lv_ph", "i64", "l.mul", [ep[3], [sym("imm-i"), ms0]], fx)
            oop = ("l.add.ovf" if al_eq(tag, sym("mul-add")) else "l.sub.ovf")
            return xa_air_opt_loop_ovf_bounds(oop, head(plo), head(rk), head(phi), head(rk), tp, head(rn), tail(phi), fx, cons(head(c_ge), cons(head(c_sm), acc)))

# Dispatch condition terms for all affine checks: returns `(conds . state)` or nil.
def xa_air_opt_loop_check_conds(cks, lp, fx, am, ep, ms, acc):
    if (cks is None):
        return cons(acc, ms)
    else:
        r = xa_air_opt_loop_one_cond(head(cks), lp, fx, am, ep, ms, acc)
        if (r is None):
            return None
        else:
            return xa_air_opt_loop_check_conds(tail(cks), lp, fx, am, ep, tail(r), head(r))

# Builds the BCE dispatch state `#(ok sm k ms)`: `sm` tests for a short trip count (`L - B0 < 8c`) computed by the
# first `k` instructions, and `ok` conjoins `B0 < L`, `L + c > L`, the per-check affine endpoint bounds, and any
# writable-versioning container probes (`wf`). Returns nil when a term cannot be materialized.
def xa_air_opt_loop_bce_cond(cks, wf, lp, iv, fx, dk):
    am = dk[2]
    pval = iv[2]
    b0 = xa_air_opt_loop_b0(iv, dk, xa_air_opt_loop_ms(dk[3]), fx)
    ml = xa_air_opt_loop_mat(iv[4], lp, fx, am, tail(b0), 0)
    if (ml is None):
        return None
    else:
        tc = xa_air_opt_loop_emit(tail(ml), "lv_tc", "i64", "l.sub", [head(ml), head(b0)], fx)
        sm = xa_air_opt_loop_emit(tail(tc), "lv_sm", "b1", "l.lt", [head(tc), [sym("imm-i"), al_wrap((8 * iv[5]))]], fx)
        k = xa_list_len(tail(sm)[0])
        c_tr = xa_air_opt_loop_emit(tail(sm), "lv_tr", "b1", "l.lt", [head(b0), head(ml)], fx)
        lc = xa_air_opt_loop_emit(tail(c_tr), "lv_lc", "i64", "l.add", [head(ml), [sym("imm-i"), iv[5]]], fx)
        c_nw = xa_air_opt_loop_emit(tail(lc), "lv_nw", "b1", "l.gt", [head(lc), head(ml)], fx)
        lm1 = xa_air_opt_loop_emit(tail(c_nw), "lv_lm1", "i64", "l.sub", [head(ml), [sym("imm-i"), 1]], fx)
        xhi = (
            xa_air_opt_loop_emit(tail(lm1), "lv_xh", "i64", "l.and", [head(lm1), [sym("imm-i"), -8]], fx)
            if al_truthy(pval)
            else lm1
        )
        ulo = (
            xa_air_opt_loop_emit(tail(xhi), "lv_ul", "i64", "l.sar", [head(b0), [sym("imm-i"), 3]], fx)
            if al_truthy(pval)
            else cons(head(b0), tail(xhi))
        )
        uhi = (
            xa_air_opt_loop_emit(tail(ulo), "lv_uh", "i64", "l.sar", [head(lm1), [sym("imm-i"), 3]], fx)
            if al_truthy(pval)
            else cons(head(lm1), tail(ulo))
        )
        ep = [head(b0), head(xhi), head(ulo), head(uhi)]
        cc = xa_air_opt_loop_check_conds(cks, lp, fx, am, ep, tail(uhi), None)
        wc = (
            cc
            if ((cc is None) or (wf is None))
            else xa_air_opt_loop_wf_conds(wf, am, tail(cc), head(cc), fx)
        )
        ok = (
            None
            if (wc is None)
            else xa_air_opt_loop_all(cons(head(c_tr), cons(head(c_nw), head(wc))), tail(wc), fx)
        )
        if (ok is None):
            return None
        else:
            return [head(ok), head(sm), k, tail(ok)]

# The first `k` elements of `xs` and the rest: (head . tail).
def xa_air_opt_loop_split(xs, k: int, acc):
    if ((xs is None) or (k <= 0)):
        return cons(reverse(acc), xs)
    else:
        return xa_air_opt_loop_split(tail(xs), al_wrap((k - 1)), cons(head(xs), acc))

# Names of the values defined in the blocks `bids` (parameters and instruction destinations) as a set.
def xa_air_opt_loop_defs(bids, blocks, m):
    if (bids is None):
        return m
    else:
        blk = al_vec_ref(blocks, head(bids))
        return xa_air_opt_loop_defs(tail(bids), blocks, xa_air_opt_loop_dset_insts(xa_air_blk_insts(blk), 0, al_len(xa_air_blk_insts(blk)), xa_air_opt_loop_dset(xa_air_blk_params(blk), m)))

# Adds the destination names of insts[i..n) to a set.
def xa_air_opt_loop_dset_insts(insts, i: int, n: int, m):
    if (i >= n):
        return m
    else:
        return xa_air_opt_loop_dset_insts(insts, al_wrap((i + 1)), n, xa_air_opt_loop_dset(xa_air_inst_dsts(al_vec_ref(insts, i)), m))

# Adds the names of parameters or destinations to a set.
def xa_air_opt_loop_dset(ds, m):
    if (ds is None):
        return m
    else:
        return xa_air_opt_loop_dset(tail(ds), map_put(m, nth(0, head(ds)), True))

# Adds to `acc` (a set) the names of `defs` read by the operands, edge arguments or `len-of` facts in `ops`.
def xa_air_opt_loop_uses_ops(ops, defs, acc):
    if (ops is None):
        return acc
    else:
        a = head(ops)
        if al_truthy(xa_air_opt_loop_ref_p(a)):
            return xa_air_opt_loop_uses_ops(append(nth(2, a), tail(ops)), defs, acc)
        elif (pairp(a) and al_eq(head(a), sym("sw-arm"))):
            return xa_air_opt_loop_uses_ops(cons(nth(2, a), tail(ops)), defs, acc)
        elif (al_truthy(xa_air_opt_licm_var_p(a)) and (nth(1, a) in defs)):
            return xa_air_opt_loop_uses_ops(tail(ops), defs, map_put(acc, nth(1, a), True))
        elif (pairp(a) and al_equal(str(head(a)), "len-of") and pairp(tail(a)) and (nth(1, a) in defs)):
            return xa_air_opt_loop_uses_ops(tail(ops), defs, map_put(acc, nth(1, a), True))
        else:
            return xa_air_opt_loop_uses_ops(tail(ops), defs, acc)

# Adds the uses of `defs` by insts[i..n) to a set.
def xa_air_opt_loop_uses_insts(insts, i: int, n: int, defs, acc):
    if (i >= n):
        return acc
    else:
        ins = al_vec_ref(insts, i)
        return xa_air_opt_loop_uses_insts(insts, al_wrap((i + 1)), n, defs, xa_air_opt_loop_uses_ops(xa_air_inst_facts(ins), defs, xa_air_opt_loop_uses_ops(xa_air_inst_args(ins), defs, acc)))

# Set of loop-defined names used by blocks outside the loop body (blocks b..nb-1).
def xa_air_opt_loop_out_uses(blocks, b: int, nb: int, body, defs, acc):
    if (b >= nb):
        return acc
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        acc1 = (
            acc
            if (b in body)
            else xa_air_opt_loop_uses_ops((None if (term is None) else xa_air_term_args(term)), defs, xa_air_opt_loop_uses_insts(xa_air_blk_insts(blk), 0, al_len(xa_air_blk_insts(blk)), defs, xa_air_opt_loop_uses_params(xa_air_blk_params(blk), defs, acc)))
        )
        return xa_air_opt_loop_out_uses(blocks, al_wrap((b + 1)), nb, body, defs, acc1)

# Adds the uses of `defs` by the `len-of` facts of block parameters to a set.
def xa_air_opt_loop_uses_params(ps, defs, acc):
    if (ps is None):
        return acc
    else:
        return xa_air_opt_loop_uses_params(tail(ps), defs, (xa_air_opt_loop_uses_ops(nth(2, head(ps)), defs, acc) if pairp(tail(tail(head(ps)))) else acc))

# Exit parameters for the loop values `us` used after the loop: returns (params subst taken) with fresh names, the
# values' types and their facts minus `len-of`.
def xa_air_opt_loop_exit_params(us, fx, taken, ps, subst):
    if (us is None):
        return [reverse(ps), subst, taken]
    else:
        u = head(us)
        nn = xa_air_opt_licm_fresh(u, "_lx", 0, fx[2], taken)
        fs = xa_air_opt_loop_local_facts(xa_air_opt_licm_facts_of(u, fx[2]), None)
        return xa_air_opt_loop_exit_params(tail(us), fx, map_put(taken, nn, True), cons([nn, xa_air_opt_licm_type_of(u, fx[2]), fs], ps), map_put(subst, u, [sym("var"), nn]))

# Rewrites every block outside the loop body through `subst`, into the replacement map.
def xa_air_opt_loop_subst_out(blocks, b: int, nb: int, body, subst, rm):
    if (b >= nb):
        return rm
    else:
        blk = (rm.get(b) if (b in rm) else al_vec_ref(blocks, b))
        one = xa_air_opt_apply_subst_blks([blk], 0, 1, subst, None)
        return xa_air_opt_loop_subst_out(blocks, al_wrap((b + 1)), nb, body, subst, (rm if (b in body) else map_put(rm, b, one[0])))

# Exit SSA repair for versioning region `rg` = (set . ids): loop values used outside it become new parameters of the
# header-only exit E passed by both copies. Returns (replacements . taken), or 'no for other exits or E predecessors.
def xa_air_opt_loop_lcssa(lp, iv, fx, rg, taken):
    blocks = fx[0]
    h = lp[0]
    defs = xa_air_opt_loop_defs(tail(rg), blocks, {})
    us = map_keys(xa_air_opt_loop_out_uses(blocks, 0, al_len(blocks), head(rg), defs, {}))
    en = nth(1, iv[7])
    ei = fx[1].get(en)
    eps = fx[3].get(ei)
    if (us is None):
        return cons({}, taken)
    elif (not (pairp(eps) and
        (tail(eps) is None) and
        al_num_eq(head(eps), h) and
        al_truthy(xa_air_opt_loop_closed_p(tail(rg), h, head(rg), blocks, fx[1])) and
        al_truthy(xa_air_opt_loop_all_in_p(us, h, fx)))):
        return sym("no")
    else:
        ep = xa_air_opt_loop_exit_params(us, fx, taken, None, {})
        eblk = al_vec_ref(blocks, ei)
        rm0 = xa_air_opt_loop_subst_out(blocks, 0, al_len(blocks), head(rg), nth(1, ep), {})
        e2 = rm0.get(ei)
        hblk = al_vec_ref(blocks, h)
        return cons(
            map_put(map_put(rm0, ei, xa_air_mk_blk(
                xa_air_blk_id(eblk),
                en,
                append(xa_air_blk_params(eblk), nth(0, ep)),
                xa_air_blk_insts(e2),
                xa_air_blk_term(e2),
                xa_air_blk_attrs(eblk)
            )), h, xa_air_opt_loop_retarget(hblk, {}, en, xa_air_opt_loop_name_vars(us, None))),
            nth(2, ep)
        )

# Variable operands of a name list.
def xa_air_opt_loop_name_vars(ns, acc):
    if (ns is None):
        return reverse(acc)
    else:
        return xa_air_opt_loop_name_vars(tail(ns), cons([sym("var"), head(ns)], acc))

# True when every name is defined in block `h`.
def xa_air_opt_loop_all_in_p(ns, h, fx):
    if (ns is None):
        return True
    elif al_equal(xa_air_opt_loop_dblk(head(ns), fx), h):
        return xa_air_opt_loop_all_in_p(tail(ns), h, fx)
    else:
        return None

# Turns, in the cloned blocks, the terminator of the clone of each block id in `bids` from `br c A B` into a jump
# along arm `arm` (1 = true arm, 2 = false arm).
def xa_air_opt_loop_force(cblks, bids, blocks, bmap, arm):
    if (bids is None):
        return cblks
    else:
        cn = bmap.get(xa_air_blk_name(al_vec_ref(blocks, head(bids))))
        cb = xa_air_opt_loop_find_named(cblks, cn)
        term = xa_air_blk_term(cb)
        br_p = (al_bool((not (term is None))) and al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "br"))
        return xa_air_opt_loop_force((
            xa_air_opt_loop_replace_named(cblks, cn, xa_air_opt_loop_with(cb, xa_air_blk_insts(cb), xa_air_opt_loop_jump(nth(arm, xa_air_term_args(term)))), None)
            if al_truthy(br_p)
            else cblks
        ), tail(bids), blocks, bmap, arm)

# Block ids of a check list.
def xa_air_opt_loop_ck_bids(cks, acc):
    if (cks is None):
        return reverse(acc)
    else:
        return xa_air_opt_loop_ck_bids(tail(cks), cons(nth(0, head(cks)), acc))

# Loop BCE versioning of one canonical loop: returns (new-fn . header-names) or nil. When every inline setter of the
# loop qualifies (xa-air-opt-loop-wf-plan), the dispatch also proves their containers writable and the clone drops
# their sandbox and ownership checks with the bounds checks.
def xa_air_opt_loop_bce(fn, fx, lp, iv):
    cks = xa_air_opt_loop_checks(lp[2], lp, iv, fx, None)
    if (cks is None):
        return None
    else:
        rg = xa_air_opt_loop_region(lp, fx)
        lc = xa_air_opt_loop_lcssa(lp, iv, fx, rg, {})
        if al_eq(lc, sym("no")):
            return None
        else:
            wf = xa_air_opt_loop_wf_plan(fx, lp, iv, cks)
            dk = xa_air_opt_loop_disp(lp, fx, tail(lc))
            cr = xa_air_opt_loop_bce_cond(cks, wf, lp, iv, fx, dk)
            if (cr is None):
                return None
            else:
                return xa_air_opt_loop_bce_apply(fn, fx, lp, iv, cks, head(lc), dk, cr, tail(rg), wf)

# Versioned region (set . ids): every block the header dominates when that subtree is small (its values are used
# nowhere else, so cloning it needs no SSA repair), else the loop body plus the terminal exits entered only from it.
def xa_air_opt_loop_region(lp, fx):
    dt = xa_air_opt_loop_domtree(fx[4], lp[0], fx, {}, None, 0)
    if pairp(dt):
        return dt
    else:
        return xa_air_opt_loop_sinks(lp[2], lp, fx, lp[1], reverse(lp[2]))

# Blocks of `rpo` dominated by `h` as (set . ids), or nil above 40 blocks or 400 instructions.
def xa_air_opt_loop_domtree(rpo, h, fx, set_2, rev, ni: int):
    if ((xa_list_len(rev) > 40) or (ni > 400)):
        return None
    elif (rpo is None):
        return cons(set_2, reverse(rev))
    elif al_truthy(xa_air_v_dom_p(h, head(rpo), fx[5])):
        return xa_air_opt_loop_domtree(tail(rpo), h, fx, map_put(set_2, head(rpo), True), cons(head(rpo), rev), al_wrap((ni + al_len(xa_air_blk_insts(al_vec_ref(fx[0], head(rpo)))))))
    else:
        return xa_air_opt_loop_domtree(tail(rpo), h, fx, set_2, rev, ni)

# Tail-recursive scan of xa-air-opt-loop-region over the body ids.
def xa_air_opt_loop_sinks(bids, lp, fx, set_2, rev):
    if (bids is None):
        return cons(set_2, reverse(rev))
    else:
        r = xa_air_opt_loop_sinks_refs(xa_air_opt_loop_blk_refs(al_vec_ref(fx[0], head(bids))), lp, fx, set_2, rev)
        return xa_air_opt_loop_sinks(tail(bids), lp, fx, head(r), tail(r))

# Adds the terminal targets among `refs` whose predecessors all lie in the body to the region: returns (set . ids-rev).
# A sink also reached from outside the body would stay reachable from the clone through that path.
def xa_air_opt_loop_sinks_refs(refs, lp, fx, set_2, rev):
    if (refs is None):
        return cons(set_2, rev)
    else:
        s = fx[1].get(nth(1, head(refs)))
        if (numberp(s) and
            (not (s in set_2)) and
            (xa_list_len(rev) < 32) and
            (xa_air_opt_loop_blk_refs(al_vec_ref(fx[0], s)) is None) and
            al_truthy(xa_air_opt_loop_all_in_set_p(fx[3].get(s), lp[1]))):
            return xa_air_opt_loop_sinks_refs(tail(refs), lp, fx, map_put(set_2, s, True), cons(s, rev))
        else:
            return xa_air_opt_loop_sinks_refs(tail(refs), lp, fx, set_2, rev)

# True when every id of a list is in the set.
def xa_air_opt_loop_all_in_set_p(ids, set_2):
    if (ids is None):
        return True
    elif (head(ids) in set_2):
        return xa_air_opt_loop_all_in_set_p(tail(ids), set_2)
    else:
        return None

# Rewriting half of xa-air-opt-loop-bce: clones the loop (after the exit repair `rm`), forces the checks, the IV
# overflow branches and the planned setter sites (`wf`) of the clone, and routes the preheader through the dispatch:
# its first block sends short trips to the original loop, its second block (marked `lv-wdisp` under a writable plan,
# for the ACR revocation xa-air-opt-loop-unforce-fn) picks the clone when every term `cr` holds.
def xa_air_opt_loop_bce_apply(fn, fx, lp, iv, cks, rm, dk, cr, rids, wf):
    blocks = fx[0]
    ms = cr[3]
    cl = xa_air_opt_loop_clone(xa_air_opt_loop_cur_blks(rids, rm, blocks, None), fx, "_lf", ms[1])
    bmap = cl[1]
    cb1 = xa_air_opt_loop_force(cl[0], xa_air_opt_loop_ck_bids(cks, None), blocks, bmap, 1)
    cb2 = xa_air_opt_loop_force(cb1, iv[9], blocks, bmap, 2)
    hn = lp[5]
    fh = bmap.get(hn)
    cb3 = (
        cb2
        if (wf is None)
        else xa_air_opt_loop_mark_fh(xa_air_opt_loop_wf_force(nth(0, wf), cb2, blocks, bmap, nth(3, wf)), fh)
    )
    dps = xa_air_opt_loop_param_vars(dk[1], None)
    sp = xa_air_opt_loop_split(reverse(ms[0]), cr[2], None)
    tn = xa_air_opt_loop_fresh_blk(dk[0], "_t", 0, fx[1], cl[3])
    d0 = xa_air_mk_blk(
        -1,
        dk[0],
        dk[1],
        xa_air_list_to_vec(head(sp)),
        xa_air_mk_term("br", [cr[1], [sym("blk-ref"), hn, dps], [sym("blk-ref"), tn, None]], None, None),
        None
    )
    d1 = xa_air_mk_blk(
        -1,
        tn,
        None,
        xa_air_list_to_vec(tail(sp)),
        xa_air_mk_term("br", [cr[0], [sym("blk-ref"), fh, dps], [sym("blk-ref"), hn, dps]], None, None),
        (None if (wf is None) else ["lv-wdisp"])
    )
    return cons(xa_air_opt_loop_assemble(fn, fx, lp, rm, cons(d0, cons(d1, cb3)), dk[0]), [hn, fh])

# True when `rtn` names a packed setter routine (`rt_fbip_*_vec_set`, `rt_b_*_vec_set` of the five packed kinds): it
# stores in place and returns its vector, returns a copy of the same length, or raises.
def xa_air_opt_loop_set_rt_p(rtn):
    return (
        stringp(rtn) and
        (
            al_equal(rtn, "rt_fbip_i64_vec_set") or
            (
                al_equal(rtn, "rt_fbip_f64_vec_set") or
                (
                    al_equal(rtn, "rt_fbip_i32_vec_set") or
                    (
                        al_equal(rtn, "rt_fbip_f32_vec_set") or
                        (
                            al_equal(rtn, "rt_fbip_u8_vec_set") or
                            (
                                al_equal(rtn, "rt_b_i64_vec_set") or
                                (
                                    al_equal(rtn, "rt_b_f64_vec_set") or
                                    (
                                        al_equal(rtn, "rt_b_i32_vec_set") or
                                        (al_equal(rtn, "rt_b_f32_vec_set") or al_equal(rtn, "rt_b_u8_vec_set"))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Arguments at parameter index `j` of the edges from the blocks `preds` into the block named `bname`, consed onto
# `acc`, or 'no when an index is out of range or a predecessor has no single edge there.
def xa_air_opt_loop_in_args(j: int, preds, blocks, bname, acc):
    if (preds is None):
        return acc
    else:
        al = xa_air_opt_loop_edge_args(al_vec_ref(blocks, head(preds)), bname)
        if ((j < 0) or al_eq(al, sym("no")) or (j >= xa_list_len(al))):
            return sym("no")
        else:
            return xa_air_opt_loop_in_args(j, tail(preds), blocks, bname, cons(nth(j, al), acc))

# Operands whose length the value `vn` of loop `lp` has (see xa-air-opt-loop-leneq-p), or 'no.
def xa_air_opt_loop_leneq_srcs(vn, lp, fx):
    site = xa_air_opt_licm_site(vn, fx[2], fx[0])
    b = (nth(0, site) if pairp(site) else None)
    ins = (nth(1, site) if pairp(site) else None)
    op = ("" if (ins is None) else xa_air_opt_licm_opstr(xa_air_inst_op(ins)))
    args = (None if (ins is None) else xa_air_inst_args(ins))
    if ((b is None) or (not (b in lp[1]))):
        return sym("no")
    elif (ins is None):
        if al_num_eq(b, lp[0]):
            return sym("no")
        else:
            blk = al_vec_ref(fx[0], b)
            return xa_air_opt_loop_in_args(xa_air_opt_loop_param_idx(xa_air_blk_params(blk), vn, 0), fx[3].get(b), fx[0], xa_air_blk_name(blk), None)
    elif ((al_equal(op, "h.refine") or al_equal(op, "l.copy")) and pairp(args)):
        return [head(args)]
    elif (al_equal(op, "call.rt") and
        (xa_list_len(args) >= 2) and
        al_truthy(xa_air_opt_loop_set_rt_p(xa_air_v_callee_name(args)))):
        return [nth(1, args)]
    else:
        return sym("no")

# True when every operand of the worklist `ws` has the length of header parameter `pn` on every path of one
# iteration: `pn` itself, or a value all of whose sources (xa-air-opt-loop-leneq-srcs) do. `seen` skips values already
# expanded; at most 48 values are examined.
def xa_air_opt_loop_leneq_p(ws, pn, lp, fx, seen, n: int):
    if (ws is None):
        return True
    elif ((n > 48) or (not al_truthy(xa_air_opt_licm_var_p(head(ws))))):
        return None
    elif (al_equal(nth(1, head(ws)), pn) or (nth(1, head(ws)) in seen)):
        return xa_air_opt_loop_leneq_p(tail(ws), pn, lp, fx, seen, n)
    else:
        nx = xa_air_opt_loop_leneq_srcs(nth(1, head(ws)), lp, fx)
        if al_eq(nx, sym("no")):
            return None
        else:
            return xa_air_opt_loop_leneq_p(append(nx, tail(ws)), pn, lp, fx, map_put(seen, nth(1, head(ws)), True), al_wrap((n + 1)))

# True when header parameter `pn` of loop `lp` holds a packed vector of one length on every iteration: it carries a
# packed kind fact and its latch argument is length-equal to it (xa-air-opt-loop-leneq-p).
def xa_air_opt_loop_lenstable_p(pn, lp, fx):
    k = xa_air_opt_loop_param_idx(xa_air_blk_params(al_vec_ref(fx[0], lp[0])), pn, 0)
    return (
        (
            xa_air_opt_loop_leneq_p([nth(k, lp[6])], pn, lp, fx, {}, 0)
            if al_truthy(xa_air_opt_licm_pvec_kind_p(xa_air_opt_licm_facts_of(pn, fx[2])))
            else None
        )
        if (k >= 0)
        else None
    )

# Length-stable header parameter P of loop `lp` (xa-air-opt-loop-lenstable-p), covered by the parameter map `am`,
# whose length the vector V of the load `(l.load (type i64) V (i 3))` (`op`, `args`) has on every path, else nil:
# the word then materializes from P's entry. V is P or length-equal to it (xa-air-opt-loop-leneq-p), as a setter
# chain's later updates are; every such value is a vector of P's packed kind (a setter returns its vector or a copy
# of it, or raises), so offset 3 is its length word even when V itself carries no kind fact.
def xa_air_opt_loop_stable_len_hp(op, args, lp, fx, am):
    if (al_equal(op, "l.load") and
        al_num_eq(xa_list_len(args), 3) and
        pairp(nth(0, args)) and
        al_eq(head(nth(0, args)), sym("imm-type")) and
        al_equal(str(nth(1, nth(0, args))), "i64") and
        al_truthy(xa_air_opt_licm_var_p(nth(1, args))) and
        al_equal(xa_air_opt_loop_imm(nth(2, args)), 3)):
        return xa_air_opt_loop_len_hp(xa_air_blk_params(al_vec_ref(fx[0], lp[0])), nth(1, args), lp, fx, am)
    else:
        return None

# First header parameter of `ps` that `am` covers, that is length-stable, and that operand `v` is length-equal to.
def xa_air_opt_loop_len_hp(ps, v, lp, fx, am):
    if (ps is None):
        return None
    elif al_truthy((
        lambda pn:
            (
                (
                    xa_air_opt_loop_leneq_p([v], pn, lp, fx, {}, 0)
                    if al_truthy(xa_air_opt_loop_lenstable_p(pn, lp, fx))
                    else None
                )
                if (pn in am)
                else None
            )
    )(nth(0, head(ps)))):
        return nth(0, head(ps))
    else:
        return xa_air_opt_loop_len_hp(tail(ps), v, lp, fx, am)

# Forcing map `m` with arm `arm` (1 true, 2 false) set for every block id of `ids`.
def xa_air_opt_loop_fmap_arm(ids, arm, m):
    if (ids is None):
        return m
    else:
        return xa_air_opt_loop_fmap_arm(tail(ids), arm, map_put(m, head(ids), arm))

# Forcing map `m` with the check block H and the probe block W of every site forced to their pass arm (1).
def xa_air_opt_loop_fmap_sites(sites, m):
    if (sites is None):
        return m
    else:
        return xa_air_opt_loop_fmap_sites(tail(sites), map_put(map_put(m, nth(0, head(sites)), 1), nth(1, head(sites)), 1))

# Block ids of the block references `refs` pushed onto the worklist `wl`.
def xa_air_opt_loop_ref_ids(refs, blkidx, wl):
    if (refs is None):
        return wl
    else:
        return xa_air_opt_loop_ref_ids(tail(refs), blkidx, cons(blkidx.get(nth(1, head(refs))), wl))

# Blocks of the body set `body` reachable from the worklist `wl` when each block of the forcing map `fm` follows only
# the forced arm of its `br`: a set.
def xa_air_opt_loop_reach(wl, fm, blocks, blkidx, body, seen):
    if (wl is None):
        return seen
    elif ((not numberp(head(wl))) or (head(wl) in seen) or (not (head(wl) in body))):
        return xa_air_opt_loop_reach(tail(wl), fm, blocks, blkidx, body, seen)
    else:
        b = head(wl)
        term = xa_air_blk_term(al_vec_ref(blocks, b))
        arm = fm.get(b)
        refs = (
            [nth(arm, xa_air_term_args(term))]
            if (numberp(arm) and
                (not (term is None)) and
                al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "br") and
                al_num_eq(xa_list_len(xa_air_term_args(term)), 3))
            else xa_air_opt_loop_blk_refs(al_vec_ref(blocks, b))
        )
        return xa_air_opt_loop_reach(xa_air_opt_loop_ref_ids(refs, blkidx, tail(wl)), fm, blocks, blkidx, body, map_put(seen, b, True))

# True when every instruction of insts[i..n) keeps a pwf proof (xa-air-pwf-safe-inst-p).
def xa_air_opt_loop_safe_insts_p(insts, i: int, n: int):
    if (i >= n):
        return True
    elif al_truthy(xa_air_pwf_safe_inst_p(al_vec_ref(insts, i))):
        return xa_air_opt_loop_safe_insts_p(insts, al_wrap((i + 1)), n)
    else:
        return None

# True when every instruction of the blocks `ids` keeps a pwf proof.
def xa_air_opt_loop_safe_blks_p(ids, blocks):
    if (ids is None):
        return True
    elif al_truthy((
        lambda insts:
            xa_air_opt_loop_safe_insts_p(insts, 0, al_len(insts))
    )(xa_air_blk_insts(al_vec_ref(blocks, head(ids))))):
        return xa_air_opt_loop_safe_blks_p(tail(ids), blocks)
    else:
        return None

# The ids of `ids` in the set `rs`.
def xa_air_opt_loop_in_set(ids, rs, acc):
    if (ids is None):
        return reverse(acc)
    elif (head(ids) in rs):
        return xa_air_opt_loop_in_set(tail(ids), rs, cons(head(ids), acc))
    else:
        return xa_air_opt_loop_in_set(tail(ids), rs, acc)

# Header parameter that the value `v` is on every path reachable under the forcing (the set `rs`), or nil: `v` itself
# when it is a length-stable header parameter, else, for a parameter of a non-header body block, the one such
# parameter that every reachable in-edge passes (at most 8 joins deep).
def xa_air_opt_loop_ident(v, lp, fx, rs, n: int):
    site = xa_air_opt_licm_site(v, fx[2], fx[0])
    b = (nth(0, site) if pairp(site) else None)
    if ((b is None) or (not (nth(1, site) is None)) or (n > 8)):
        return None
    elif al_num_eq(b, lp[0]):
        if al_truthy(xa_air_opt_loop_lenstable_p(v, lp, fx)):
            return v
        else:
            return None
    elif (not (b in lp[1])):
        return None
    else:
        blk = al_vec_ref(fx[0], b)
        as_ = xa_air_opt_loop_in_args(xa_air_opt_loop_param_idx(xa_air_blk_params(blk), v, 0), xa_air_opt_loop_in_set(fx[3].get(b), rs, None), fx[0], xa_air_blk_name(blk), None)
        if (al_eq(as_, sym("no")) or (as_ is None)):
            return None
        else:
            return xa_air_opt_loop_ident_all(as_, lp, fx, rs, al_wrap((n + 1)), None)

# Common header parameter (xa-air-opt-loop-ident) of the operands `as` (seeded by `hp`), or nil.
def xa_air_opt_loop_ident_all(as_, lp, fx, rs, n: int, hp):
    if (as_ is None):
        return hp
    else:
        h1 = (
            xa_air_opt_loop_ident(nth(1, head(as_)), lp, fx, rs, n)
            if al_truthy(xa_air_opt_licm_var_p(head(as_)))
            else None
        )
        if ((h1 is None) or ((not (hp is None)) and (not al_equal(h1, hp)))):
            return None
        else:
            return xa_air_opt_loop_ident_all(tail(as_), lp, fx, rs, n, h1)

# True when the string `s` is an element of the list `xs`.
def xa_air_opt_loop_str_mem_p(s, xs):
    if (xs is None):
        return None
    elif al_equal(s, head(xs)):
        return True
    else:
        return xa_air_opt_loop_str_mem_p(s, tail(xs))

# Distinct container header parameters of `sites` (xa-air-opt-loop-ident under the reachable set `rs`) consed onto
# `acc`, or 'no when some container is not one or its latch argument is not that very parameter.
def xa_air_opt_loop_wf_hps(sites, lp, fx, rs, acc):
    if (sites is None):
        return acc
    else:
        hp = xa_air_opt_loop_ident(nth(4, head(sites)), lp, fx, rs, 0)
        k = (
            -1
            if (hp is None)
            else xa_air_opt_loop_param_idx(xa_air_blk_params(al_vec_ref(fx[0], lp[0])), hp, 0)
        )
        la = (None if (k < 0) else nth(k, lp[6]))
        if ((hp is None) or
            (not al_truthy(xa_air_opt_licm_var_p(la))) or
            (not al_equal((hp if al_equal(nth(1, la), hp) else xa_air_opt_loop_ident(nth(1, la), lp, fx, rs, 0)), hp))):
            return sym("no")
        elif al_truthy(xa_air_opt_loop_str_mem_p(hp, acc)):
            return xa_air_opt_loop_wf_hps(tail(sites), lp, fx, rs, acc)
        else:
            return xa_air_opt_loop_wf_hps(tail(sites), lp, fx, rs, cons(hp, acc))

# Setter sites (pwf records `(h w p f v kind guards)`) of the body blocks `bids` consed onto `acc`, or 'no when one has
# subtag guards (an unproven container kind) or a block outside the body set `body`.
def xa_air_opt_loop_wf_sites(bids, blocks, preds, defs, uses, blkidx, body, acc):
    if (bids is None):
        return acc
    else:
        s = xa_air_pwf_site(blocks, head(bids), preds, defs, uses, blkidx)
        if (s is None):
            return xa_air_opt_loop_wf_sites(tail(bids), blocks, preds, defs, uses, blkidx, body, acc)
        elif ((not (nth(6, s) is None)) or
            (not (nth(0, s) in body)) or
            (not (nth(2, s) in body)) or
            (not (nth(3, s) in body))):
            return sym("no")
        else:
            return xa_air_opt_loop_wf_sites(tail(bids), blocks, preds, defs, uses, blkidx, body, cons(s, acc))

# Map from each site's check block H to the length of its trailing single-use sandbox test (xa-air-pwf-sb-tail),
# which the forced clone drops.
def xa_air_opt_loop_hdrop(sites, blocks, uses, m):
    if (sites is None):
        return m
    else:
        h = nth(0, head(sites))
        hb = al_vec_ref(blocks, h)
        return xa_air_opt_loop_hdrop(tail(sites), blocks, uses, map_put(m, h, xa_air_pwf_sb_tail(
            xa_air_blk_insts(hb),
            xa_air_pwf_var(head(xa_air_term_args(xa_air_blk_term(hb)))),
            uses
        )))

# Writable-versioning plan (sites hps fmap hdrop) of a loop with bounds checks `cks`, or nil (see the section
# header): the body's setter sites, their distinct container parameters, the forcing map and the check-block test
# lengths (xa-air-opt-loop-hdrop).
def xa_air_opt_loop_wf_plan(fx, lp, iv, cks):
    blocks = fx[0]
    nb = al_len(blocks)
    blkidx = fx[1]
    any = xa_air_pwf_any_probe_p(blocks, 0, nb)
    preds = (head(xa_air_pwf_cfg(blocks, 0, nb, blkidx, {}, {})) if al_truthy(any) else None)
    uses = (xa_air_pwf_uses(blocks, 0, nb, {}) if al_truthy(any) else None)
    sites = (
        xa_air_opt_loop_wf_sites(lp[2], blocks, preds, xa_air_pwf_defs(blocks, 0, nb, None, 0, {}), uses, blkidx, lp[1], None)
        if al_truthy(any)
        else None
    )
    if ((sites is None) or al_eq(sites, sym("no"))):
        return None
    else:
        fm = xa_air_opt_loop_fmap_sites(sites, xa_air_opt_loop_fmap_arm(xa_air_opt_loop_ck_bids(cks, None), 1, xa_air_opt_loop_fmap_arm(iv[9], 2, {})))
        rs = xa_air_opt_loop_reach([lp[0]], fm, blocks, blkidx, lp[1], {})
        hps = (
            xa_air_opt_loop_wf_hps(sites, lp, fx, rs, None)
            if al_truthy(xa_air_opt_loop_safe_blks_p(map_keys(rs), blocks))
            else sym("no")
        )
        if (al_eq(hps, sym("no")) or (hps is None)):
            return None
        else:
            return [sites, hps, fm, xa_air_opt_loop_hdrop(sites, blocks, uses, {})]

# Appends to the dispatch terms `terms` the writable plan's container terms: `sandbox != 2`, then per container
# parameter `rt_w1d_vec_writable(obj) != 0` on its entry value (the setters' own probe). Returns (terms . state).
def xa_air_opt_loop_wf_conds(wf, am, ms, terms, fx):
    sb = xa_air_opt_loop_emit(ms, "lv_sb", "i64", "l.tc.load", [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]], fx)
    cs = xa_air_opt_loop_emit(tail(sb), "lv_sbok", "b1", "l.ne", [head(sb), [sym("imm-i"), 2]], fx)
    return xa_air_opt_loop_wr_conds(nth(1, wf), am, tail(cs), append(terms, [head(cs)]), fx)

# Per-parameter ownership probes of xa-air-opt-loop-wf-conds over the container parameter names `hps`.
def xa_air_opt_loop_wr_conds(hps, am, ms, terms, fx):
    if (hps is None):
        return cons(terms, ms)
    else:
        vw = xa_air_opt_loop_emit(ms, "lv_vw", "i64", "l.val.bits", [am.get(head(hps))], fx)
        ob = xa_air_opt_loop_emit(tail(vw), "lv_ob", "i64", "l.sub", [head(vw), [sym("imm-i"), 5]], fx)
        ow = xa_air_opt_loop_emit(tail(ob), "lv_ow", "i64", "call.rt", [[sym("imm-sym"), "rt_w1d_vec_writable"], head(ob)], fx)
        cw = xa_air_opt_loop_emit(tail(ow), "lv_wok", "b1", "l.ne", [head(ow), [sym("imm-i"), 0]], fx)
        return xa_air_opt_loop_wr_conds(tail(hps), am, tail(cw), append(terms, [head(cw)]), fx)

# Cloned blocks `cblks` with every site of `sites` forced: its check block H jumps to its pass arm without its
# trailing sandbox test (`hdrop`), and its probe block W, whose values are local guard computations only (pwf site
# rule), becomes an empty jump to the in-place block P. The forced clone header is marked `lv-wfh`.
def xa_air_opt_loop_wf_force(sites, cblks, blocks, bmap, hdrop):
    if (sites is None):
        return cblks
    else:
        s = head(sites)
        hn = bmap.get(xa_air_blk_name(al_vec_ref(blocks, nth(0, s))))
        wn = bmap.get(xa_air_blk_name(al_vec_ref(blocks, nth(1, s))))
        hb = xa_air_opt_loop_find_named(cblks, hn)
        wb = xa_air_opt_loop_find_named(cblks, wn)
        hi = xa_air_blk_insts(hb)
        h2 = xa_air_opt_loop_with(hb, xa_air_pwf_take(hi, 0, al_wrap((al_len(hi) - hdrop.get(nth(0, s)))), None, None), xa_air_opt_loop_jump(nth(1, xa_air_term_args(xa_air_blk_term(hb)))))
        w2 = xa_air_opt_loop_with(wb, xa_air_list_to_vec(None), xa_air_opt_loop_jump(nth(1, xa_air_term_args(xa_air_blk_term(wb)))))
        return xa_air_opt_loop_wf_force(tail(sites), xa_air_opt_loop_replace_named(xa_air_opt_loop_replace_named(cblks, hn, h2, None), wn, w2, None), blocks, bmap, hdrop)

# Cloned blocks with the fast header named `fh` carrying the `lv-wfh` mark (xa-air-opt-loop-unforce-fn).
def xa_air_opt_loop_mark_fh(cblks, fh):
    b = xa_air_opt_loop_find_named(cblks, fh)
    return xa_air_opt_loop_replace_named(cblks, fh, xa_air_mk_blk(
        xa_air_blk_id(b),
        fh,
        xa_air_blk_params(b),
        xa_air_blk_insts(b),
        xa_air_blk_term(b),
        cons("lv-wfh", xa_air_blk_attrs(b))
    ), None)

# True when some block of `b..nb-1` carries the attribute `key`.
def xa_air_opt_loop_attr_any_p(blocks, b: int, nb: int, key):
    if (b >= nb):
        return None
    elif al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), key)):
        return True
    else:
        return xa_air_opt_loop_attr_any_p(blocks, al_wrap((b + 1)), nb, key)

# The blocks `b..nb-1` with every `lv-wdisp` dispatch `br c F S` replaced by an unmarked `jump S` that keeps its
# parameters and instructions, as a list: LICM or GVN may have placed values there that the original loop uses.
def xa_air_opt_loop_unforce_blks(blocks, b: int, nb: int, acc):
    if (b >= nb):
        return reverse(acc)
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        targs = (None if (term is None) else xa_air_term_args(term))
        return xa_air_opt_loop_unforce_blks(blocks, al_wrap((b + 1)), nb, cons(
            (
                xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    xa_air_blk_insts(blk),
                    xa_air_opt_loop_jump(nth(2, targs)),
                    None
                )
                if (al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(blk), "lv-wdisp")) and
                    (not (term is None)) and
                    al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "br") and
                    al_num_eq(xa_list_len(targs), 3))
                else blk
            ),
            acc
        ))

# Names of the `lv-wdisp` blocks of `b..nb-1` as a set.
def xa_air_opt_loop_wdisp_names(blocks, b: int, nb: int, m):
    if (b >= nb):
        return m
    elif al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "lv-wdisp")):
        return xa_air_opt_loop_wdisp_names(blocks, al_wrap((b + 1)), nb, map_put(m, xa_air_blk_name(al_vec_ref(blocks, b)), True))
    else:
        return xa_air_opt_loop_wdisp_names(blocks, al_wrap((b + 1)), nb, m)

# True when instruction `ins` only computes its result (a pure op, a comparison, a load, a thread-context read or
# the ownership probe), so it can go once nothing uses that result.
def xa_air_opt_loop_dead_op_p(ins):
    op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
    k = xa_air_opt_licm_op_class(op)
    return (
        al_eq(k, sym("pure")) or
        (
            al_eq(k, sym("load")) or
            (
                al_eq(k, sym("tc-load")) or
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
                                                        (
                                                            al_equal(op, "call.rt") and
                                                            al_equal(xa_air_v_callee_name(xa_air_inst_args(ins)), "rt_w1d_vec_writable")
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

# Use counts `uses` with one use of every variable operand of `args` taken back.
def xa_air_opt_loop_unuse(args, uses):
    if (args is None):
        return uses
    elif al_truthy(xa_air_opt_licm_var_p(head(args))):
        c = uses.get(nth(1, head(args)))
        return xa_air_opt_loop_unuse(tail(args), (uses if (c is None) else map_put(uses, nth(1, head(args)), al_wrap((c - 1)))))
    else:
        return xa_air_opt_loop_unuse(tail(args), uses)

# Instructions insts[0..i] of a revoked dispatch, scanned last to first, minus those whose single result has no use
# left and whose op only computes it (xa-air-opt-loop-dead-op-p): the dispatch tests die with its branch, a value
# the loop uses stays. Returns (kept instructions in order . uses).
def xa_air_opt_loop_dce_insts(insts, i: int, uses, acc):
    if (i < 0):
        return cons(acc, uses)
    else:
        ins = al_vec_ref(insts, i)
        ds = xa_air_inst_dsts(ins)
        dn = (nth(0, head(ds)) if (pairp(ds) and (tail(ds) is None)) else None)
        c = (None if (dn is None) else uses.get(dn))
        if ((not (dn is None)) and ((c is None) or (c <= 0)) and al_truthy(xa_air_opt_loop_dead_op_p(ins))):
            return xa_air_opt_loop_dce_insts(insts, al_wrap((i - 1)), xa_air_opt_loop_unuse(xa_air_inst_args(ins), uses), acc)
        else:
            return xa_air_opt_loop_dce_insts(insts, al_wrap((i - 1)), uses, cons(ins, acc))

# The blocks `b..nb-1` with the dead dispatch instructions of the blocks named in `rw` removed, as a list.
def xa_air_opt_loop_dce_blks(blocks, b: int, nb: int, rw, uses, acc):
    if (b >= nb):
        return reverse(acc)
    else:
        blk = al_vec_ref(blocks, b)
        if (not (xa_air_blk_name(blk) in rw)):
            return xa_air_opt_loop_dce_blks(blocks, al_wrap((b + 1)), nb, rw, uses, cons(blk, acc))
        else:
            insts = xa_air_blk_insts(blk)
            r = xa_air_opt_loop_dce_insts(insts, al_wrap((al_len(insts) - 1)), uses, None)
            return xa_air_opt_loop_dce_blks(blocks, al_wrap((b + 1)), nb, rw, tail(r), cons(xa_air_opt_loop_with(blk, xa_air_list_to_vec(head(r)), xa_air_blk_term(blk)), acc))

# ACR revocation of the writable-versioned loops of AIR-L function `fn`: every `lv-wdisp` dispatch jumps straight to
# its original, fully checked loop, the unreachable fast clones are removed, and so are the dispatch tests nothing
# uses any more. The ACR pass calls this before it puts a preemption poll, a GC safepoint, at every cycle header, so
# no forced store runs after a safepoint that follows its dispatch probe. A forced clone that is still reachable
# afterwards is a compiler error (fail closed).
def xa_air_opt_loop_unforce_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = (al_len(blocks) if vecp(blocks) else 0)
    if (not al_truthy(xa_air_opt_loop_attr_any_p(blocks, 0, nb, "lv-wfh"))):
        return fn
    else:
        rw = xa_air_opt_loop_wdisp_names(blocks, 0, nb, {})
        f1 = xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(fn, xa_air_list_to_vec(xa_air_opt_loop_unforce_blks(blocks, 0, nb, None))))
        b1 = xa_air_fn_blocks(f1)
        n1 = al_len(b1)
        f2 = xa_air_opt_rebuild_fn(
            f1,
            xa_air_list_to_vec(xa_air_opt_loop_dce_blks(b1, 0, n1, rw, xa_air_pwf_uses(b1, 0, n1, {}), None))
        )
        if al_truthy(xa_air_opt_loop_attr_any_p(b1, 0, n1, "lv-wfh")):
            raise RuntimeError(("loop-opt: writable-versioned loop not revocable for ACR in " + str(xa_air_fn_name(fn))))
        else:
            return f2

# Strength-reduction spec of an instruction, or nil: ('b K) for X * K or X << s (K = 2^s, or an invariant `i64` K),
# ('s K) for (l.sar X 3) * K with K an integer multiple of 8 (tagged fixnum IV).
def xa_air_opt_loop_sr_spec(ins, lp, iv, fx):
    op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    ds = xa_air_inst_dsts(ins)
    if (not (pairp(ds) and
        (tail(ds) is None) and
        al_equal(nth(1, head(ds)), "i64") and
        al_num_eq(xa_list_len(args), 2))):
        return None
    elif al_equal(op, "l.mul"):
        r = xa_air_opt_loop_sr_mul(nth(0, args), nth(1, args), lp, iv, fx)
        if (r is None):
            return xa_air_opt_loop_sr_mul(nth(1, args), nth(0, args), lp, iv, fx)
        else:
            return r
    elif al_equal(op, "l.shl"):
        s = xa_air_opt_loop_imm(nth(1, args))
        if (numberp(s) and (s >= 1) and (s <= 30)):
            return xa_air_opt_loop_sr_mul(nth(0, args), [sym("imm-i"), xa_air_opt_pow2_val(s, 1)], lp, iv, fx)
        else:
            return None
    else:
        return None

# Multiplier spec of `x * k` (see xa-air-opt-loop-sr-spec), or nil.
def xa_air_opt_loop_sr_mul(x, k, lp, iv, fx):
    pn = iv[1]
    pval = iv[2]
    kc = xa_air_opt_loop_imm(k)
    kok = (
        numberp(kc) and
        (
            al_bool((kc < 2147483648)) and
            (
                al_bool((kc > -2147483648)) and
                (al_bool((not al_num_eq(kc, 0))) and al_bool((not al_num_eq(kc, 1))))
            )
        )
    )
    xa = xa_air_opt_loop_def_args(x, fx)
    if al_truthy(xa_air_opt_loop_x_p(x, pn, pval, fx)):
        if al_truthy(kok):
            return [sym("b"), kc]
        elif (al_truthy(xa_air_opt_licm_var_p(k)) and
            al_equal(xa_air_opt_licm_type_of(nth(1, k), fx[2]), "i64") and
            al_truthy(xa_air_opt_loop_inv_p(k, lp, fx))):
            return [sym("b"), k]
        else:
            return None
    elif (al_truthy(pval) and
        al_truthy(kok) and
        al_num_eq((kc & 7), 0) and
        al_equal(xa_air_opt_loop_def_op(x, fx), "l.sar") and
        al_equal(nth(1, xa), [sym("imm-i"), 3]) and
        al_truthy(xa_air_opt_loop_x_p(nth(0, xa), pn, True, fx)) and
        al_truthy(xa_air_opt_loop_fix_param_p(pn, lp, fx))):
        return [sym("s"), kc]
    else:
        return None

# True when header parameter `pn` carries the `fix` fact (every value a tagged fixnum, raw bits a multiple of 8).
def xa_air_opt_loop_fix_param_p(pn, lp, fx):
    hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]))
    k = xa_air_opt_loop_param_idx(hps, pn, 0)
    return (xa_air_opt_licm_tag_p(nth(2, nth(k, hps)), "fix") if (k >= 0) else None)

# Strength-reduction candidates (dst-name spec) of the loop blocks, at most `room`.
def xa_air_opt_loop_sr_cands(bids, lp, iv, fx, room: int, acc):
    if ((bids is None) or (room <= xa_list_len(acc))):
        return acc
    else:
        insts = xa_air_blk_insts(al_vec_ref(fx[0], head(bids)))
        return xa_air_opt_loop_sr_cands(tail(bids), lp, iv, fx, room, xa_air_opt_loop_sr_cands_insts(insts, 0, al_len(insts), lp, iv, fx, room, acc))

# Candidate scan over insts[i..n) of one block.
def xa_air_opt_loop_sr_cands_insts(insts, i: int, n: int, lp, iv, fx, room: int, acc):
    if ((i >= n) or (room <= xa_list_len(acc))):
        return acc
    else:
        ins = al_vec_ref(insts, i)
        sp = xa_air_opt_loop_sr_spec(ins, lp, iv, fx)
        return xa_air_opt_loop_sr_cands_insts(insts, al_wrap((i + 1)), n, lp, iv, fx, room, (acc if (sp is None) else cons([nth(0, head(xa_air_inst_dsts(ins))), sp], acc)))

# Emits the entry value Q0 and the step S of one candidate at the dispatch block: returns ((q0 s) . state).
def xa_air_opt_loop_sr_init(cand, b0, lp, iv, fx, am, ms):
    sp = nth(1, cand)
    k = nth(1, sp)
    c = iv[5]
    x0 = (
        xa_air_opt_loop_emit(ms, "lv_x0", "i64", "l.sar", [b0, [sym("imm-i"), 3]], fx)
        if al_eq(nth(0, sp), sym("s"))
        else cons(b0, ms)
    )
    km = (
        cons([sym("imm-i"), k], tail(x0))
        if numberp(k)
        else xa_air_opt_loop_mat(k, lp, fx, am, tail(x0), 0)
    )
    q0 = xa_air_opt_loop_emit(tail(km), "lv_q0", "i64", "l.mul", [head(x0), head(km)], fx)
    cs = (al_wrap((c // 8)) if al_eq(nth(0, sp), sym("s")) else c)
    st = (
        cons([sym("imm-i"), al_wrap((cs * k))], tail(q0))
        if numberp(k)
        else xa_air_opt_loop_emit(tail(q0), "lv_qs", "i64", "l.mul", [head(km), [sym("imm-i"), cs]], fx)
    )
    return cons([head(q0), head(st)], tail(st))

# Emits Q0 and S for every candidate: returns (((q0 s) ...) . state).
def xa_air_opt_loop_sr_inits(cands, b0, lp, iv, fx, am, ms, acc):
    if (cands is None):
        return cons(reverse(acc), ms)
    else:
        r = xa_air_opt_loop_sr_init(head(cands), b0, lp, iv, fx, am, ms)
        return xa_air_opt_loop_sr_inits(tail(cands), b0, lp, iv, fx, am, tail(r), cons(head(r), acc))

# New header parameters (q i64), latch increments `(= (qn i64) (l.add q s))`, the latch's extra edge arguments and
# the substitution candidate-dst -> q, as (params incs latch-args subst taken).
def xa_air_opt_loop_sr_names(cands, qs, fx, taken, ps, incs, las, subst):
    if (cands is None):
        return [reverse(ps), reverse(incs), reverse(las), subst, taken]
    else:
        q = xa_air_opt_licm_fresh("lv_q", "_", 0, fx[2], taken)
        qn = xa_air_opt_licm_fresh("lv_qn", "_", 0, fx[2], map_put(taken, q, True))
        return xa_air_opt_loop_sr_names(tail(cands), tail(qs), fx, map_put(map_put(taken, q, True), qn, True), cons([q, "i64"], ps), cons(
            xa_air_mk_inst([[qn, "i64"]], "l.add", [[sym("var"), q], nth(1, head(qs))], None, None, None),
            incs
        ), cons([sym("var"), qn], las), map_put(subst, nth(0, head(cands)), [sym("var"), q]))

# Removes the instructions whose single destination is in `dead` from insts[i..n).
def xa_air_opt_loop_drop(insts, i: int, n: int, dead, acc):
    if (i >= n):
        return reverse(acc)
    else:
        ins = al_vec_ref(insts, i)
        ds = xa_air_inst_dsts(ins)
        hit = (pairp(ds) and (al_bool((tail(ds) is None)) and al_bool((nth(0, head(ds)) in dead))))
        return xa_air_opt_loop_drop(insts, al_wrap((i + 1)), n, dead, (acc if al_truthy(hit) else cons(ins, acc)))

# Strength reduction of one canonical plain-add loop: returns (new-fn . header-names) or nil.
def xa_air_opt_loop_lsr(fn, fx, lp, iv):
    hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]))
    room = (
        (2 if (xa_list_len(hps) < 8) else al_wrap((10 - xa_list_len(hps))))
        if al_eq(iv[8], sym("add"))
        else 0
    )
    cands = (reverse(xa_air_opt_loop_sr_cands(lp[2], lp, iv, fx, room, None)) if (room > 0) else None)
    if (cands is None):
        return None
    else:
        dk = xa_air_opt_loop_disp(lp, fx, {})
        b0 = xa_air_opt_loop_b0(iv, dk, xa_air_opt_loop_ms(dk[3]), fx)
        ir = xa_air_opt_loop_sr_inits(cands, head(b0), lp, iv, fx, dk[2], tail(b0), None)
        return xa_air_opt_loop_lsr_apply(fn, fx, lp, cands, dk, ir)

# Rewriting half of xa-air-opt-loop-lsr: adds the Q header parameters and latch increments, drops the candidates,
# substitutes their uses by Q, and enters through a dispatch block that jumps to the header with Q0.
def xa_air_opt_loop_lsr_apply(fn, fx, lp, cands, dk, ir):
    blocks = fx[0]
    h = lp[0]
    la = lp[3]
    ms = tail(ir)
    nm = xa_air_opt_loop_sr_names(cands, head(ir), fx, ms[1], None, None, None, {})
    dead = xa_air_opt_loop_cand_set(cands, {})
    hblk = al_vec_ref(blocks, h)
    lblk = al_vec_ref(blocks, la)
    lins = xa_air_blk_insts(lblk)
    h2 = xa_air_mk_blk(
        h,
        xa_air_blk_name(hblk),
        append(xa_air_blk_params(hblk), nth(0, nm)),
        xa_air_blk_insts(hblk),
        xa_air_blk_term(hblk),
        xa_air_blk_attrs(hblk)
    )
    l2 = xa_air_opt_loop_with(lblk, xa_air_list_to_vec(append(xa_air_opt_loop_drop(lins, 0, al_len(lins), dead, None), nth(1, nm))), xa_air_opt_loop_rt_term(xa_air_blk_term(lblk), {}, lp[5], nth(2, nm)))
    rm = xa_air_opt_loop_drop_blks(lp[2], blocks, dead, map_put(map_put({}, la, l2), h, h2))
    dterm = xa_air_opt_loop_jump([
        sym("blk-ref"),
        lp[5],
        append(xa_air_opt_loop_param_vars(dk[1], None), xa_air_opt_loop_q0s(head(ir), None))
    ])
    dblk = xa_air_opt_loop_disp_blk(dk, [ms[0], nth(4, nm), ms[2]], dterm)
    f1 = xa_air_opt_loop_assemble(fn, fx, lp, rm, [dblk], dk[0])
    bs = xa_air_fn_blocks(f1)
    return cons(
        xa_air_opt_rebuild_fn(f1, xa_air_opt_apply_subst_blks(bs, 0, al_len(bs), nth(3, nm), None)),
        [lp[5]]
    )

# Entry values Q0 of the candidate inits.
def xa_air_opt_loop_q0s(inits, acc):
    if (inits is None):
        return reverse(acc)
    else:
        return xa_air_opt_loop_q0s(tail(inits), cons(nth(0, head(inits)), acc))

# Set of candidate destination names.
def xa_air_opt_loop_cand_set(cands, m):
    if (cands is None):
        return m
    else:
        return xa_air_opt_loop_cand_set(tail(cands), map_put(m, nth(0, head(cands)), True))

# Drops the candidate instructions from every loop block into the replacement map (keeping prior replacements).
def xa_air_opt_loop_drop_blks(bids, blocks, dead, rm):
    if (bids is None):
        return rm
    else:
        blk = (rm.get(head(bids)) if (head(bids) in rm) else al_vec_ref(blocks, head(bids)))
        insts = xa_air_blk_insts(blk)
        return xa_air_opt_loop_drop_blks(tail(bids), blocks, dead, map_put(rm, head(bids), xa_air_opt_loop_with(blk, xa_air_list_to_vec(xa_air_opt_loop_drop(insts, 0, al_len(insts), dead, None)), xa_air_blk_term(blk))))

# True when no loop block is `cold` (tiny hot loops only).
def xa_air_opt_loop_no_cold_p(bids, blocks):
    if (bids is None):
        return True
    elif al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(blocks, head(bids))), "cold")):
        return None
    else:
        return xa_air_opt_loop_no_cold_p(tail(bids), blocks)

# Unroll factor of a canonical loop with induction record `iv`: 4, 2, or 0 when the loop is not a tiny pure loop.
def xa_air_opt_loop_factor(lp, iv, fx):
    blocks = fx[0]
    bids = lp[2]
    n = xa_air_opt_loop_ninsts(bids, blocks, 0)
    sum_2 = xa_air_opt_licm_summary(
        bids,
        xa_air_opt_licm_bm_init(blocks, 0, al_len(blocks), {}),
        blocks,
        [None, None, None]
    )
    if ((xa_list_len(bids) > 4) or
        (n > 16) or
        al_truthy(nth(0, sum_2)) or
        al_truthy(nth(1, sum_2)) or
        al_truthy(nth(2, sum_2))):
        return 0
    elif (not al_truthy(xa_air_opt_loop_no_cold_p(bids, blocks))):
        return 0
    elif (not al_truthy(xa_air_opt_loop_closed_p(bids, lp[0], lp[1], blocks, fx[1]))):
        return 0
    elif (n <= 10):
        return 4
    else:
        return 2

# Clones the loop `f` times: returns (copies . taken) with copies a list of #(blocks bmap vmap).
def xa_air_opt_loop_copies(blks, fx, f: int, taken, acc):
    if (f <= 0):
        return cons(reverse(acc), taken)
    else:
        cl = xa_air_opt_loop_clone(blks, fx, "_lu", taken)
        return xa_air_opt_loop_copies(blks, fx, al_wrap((f - 1)), cl[3], cons(cl, acc))

# Rewrites copy j of the unrolled body: its header ends in `br (l.lt X_j Lm) T_j H` for j = 0 and in a jump to T_j
# otherwise, and its latch edge enters the header of the next copy (copy 0 after the last).
def xa_air_opt_loop_unroll_copy(cl, next_hn, lp, iv, fx, lm, cu):
    bmap = cl[1]
    vmap = cl[2]
    hn = bmap.get(lp[5])
    ln = bmap.get(xa_air_blk_name(al_vec_ref(fx[0], lp[3])))
    hb = xa_air_opt_loop_find_named(cl[0], hn)
    tref = nth((2 if al_truthy(iv[11]) else 1), xa_air_term_args(xa_air_blk_term(hb)))
    hb2 = (
        xa_air_opt_loop_with(hb, xa_air_blk_insts(hb), xa_air_opt_loop_jump(tref))
        if (cu is None)
        else xa_air_opt_loop_unroll_head(hb, tref, lp, iv, vmap, lm, cu)
    )
    b0 = xa_air_opt_loop_replace_named(cl[0], hn, hb2, None)
    b1 = (b0 if (cu is None) else xa_air_opt_loop_move_tick(b0, hn, nth(1, tref)))
    lb = xa_air_opt_loop_find_named(b1, ln)
    return xa_air_opt_loop_replace_named(b1, ln, xa_air_opt_loop_retarget(lb, map_put({}, hn, next_hn), None, None), None)

# Attribute list without `loop-header` items.
def xa_air_opt_loop_no_lh(attrs, acc):
    if (attrs is None):
        return reverse(acc)
    elif al_equal(str(head(attrs)), "loop-header"):
        return xa_air_opt_loop_no_lh(tail(attrs), acc)
    else:
        return xa_air_opt_loop_no_lh(tail(attrs), cons(head(attrs), acc))

# Moves the `loop-header` mark of copy 0 from its header `hn` to its guard's true block `tn`: the sandbox fuel tick then runs
# once per iteration, and a failing guard reaches the original header (which ticks) without a second tick. A header
# without the mark leaves `blks` unchanged.
def xa_air_opt_loop_move_tick(blks, hn, tn):
    hb = xa_air_opt_loop_find_named(blks, hn)
    tb = xa_air_opt_loop_find_named(blks, tn)
    if (not al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(hb), "loop-header"))):
        return blks
    else:
        h2 = xa_air_mk_blk(
            -1,
            xa_air_blk_name(hb),
            xa_air_blk_params(hb),
            xa_air_blk_insts(hb),
            xa_air_blk_term(hb),
            xa_air_opt_loop_no_lh(xa_air_blk_attrs(hb), None)
        )
        t2 = xa_air_mk_blk(
            -1,
            tn,
            xa_air_blk_params(tb),
            xa_air_blk_insts(tb),
            xa_air_blk_term(tb),
            cons("loop-header", xa_air_opt_loop_no_lh(xa_air_blk_attrs(tb), None))
        )
        return xa_air_opt_loop_replace_named(xa_air_opt_loop_replace_named(blks, hn, h2, None), tn, t2, None)

# Header of copy 0: appends `(= (cu b1) (l.lt X_0 Lm))` and branches to T_0 or to the original header.
def xa_air_opt_loop_unroll_head(hb, tref, lp, iv, vmap, lm, cu):
    x = iv[3]
    x0 = (vmap.get(nth(1, x)) if (nth(1, x) in vmap) else x)
    ci = xa_air_mk_inst([[cu, "b1"]], "l.lt", [x0, lm], None, None, None)
    insts = xa_air_blk_insts(hb)
    return xa_air_opt_loop_with(hb, xa_air_opt_licm_vec_append(insts, 0, al_len(insts), [ci], None), xa_air_mk_term(
        "br",
        [
            [sym("var"), cu],
            tref,
            [sym("blk-ref"), lp[5], xa_air_opt_loop_param_vars(xa_air_blk_params(hb), None)]
        ],
        None,
        None
    ))

# Rewrites every copy (j = 0..f-1, `hs` the headers from copy j on, `h0` the header of copy 0) and concatenates
# their blocks.
def xa_air_opt_loop_unroll_all(cls, hs, h0, lp, iv, fx, lm, cu, j: int, acc):
    if (cls is None):
        return acc
    else:
        next = (h0 if (tail(hs) is None) else nth(1, hs))
        return xa_air_opt_loop_unroll_all(tail(cls), tail(hs), h0, lp, iv, fx, lm, cu, al_wrap((j + 1)), append(
            acc,
            xa_air_opt_loop_unroll_copy(head(cls), next, lp, iv, fx, lm, (cu if al_num_eq(j, 0) else None))
        ))

# Copy header names of the clone list.
def xa_air_opt_loop_copy_hns(cls, hn, acc):
    if (cls is None):
        return reverse(acc)
    else:
        return xa_air_opt_loop_copy_hns(tail(cls), hn, cons(head(cls)[1].get(hn), acc))

# Unrolling of one tiny canonical loop: returns (new-fn . header-names) or nil.
def xa_air_opt_loop_unroll(fn, fx, lp, iv):
    f = xa_air_opt_loop_factor(lp, iv, fx)
    k = al_wrap((al_wrap((f - 1)) * iv[5]))
    if (al_num_eq(f, 0) or (k >= 1048576)):
        return None
    else:
        dk = xa_air_opt_loop_disp(lp, fx, {})
        ml = xa_air_opt_loop_mat(iv[4], lp, fx, dk[2], xa_air_opt_loop_ms(dk[3]), 0)
        if (ml is None):
            return None
        else:
            lm = xa_air_opt_loop_emit(tail(ml), "lv_lm", "i64", "l.sub", [head(ml), [sym("imm-i"), k]], fx)
            ok = xa_air_opt_loop_emit(tail(lm), "lv_uk", "b1", "l.lt", [head(lm), head(ml)], fx)
            return xa_air_opt_loop_unroll_apply(fn, fx, lp, iv, f, dk, head(lm), ok)

# Rewriting half of xa-air-opt-loop-unroll: builds the copies, chains them, and dispatches on the wrap test.
def xa_air_opt_loop_unroll_apply(fn, fx, lp, iv, f, dk, lm, ok):
    blocks = fx[0]
    ms = tail(ok)
    cp = xa_air_opt_loop_copies(xa_air_opt_loop_cur_blks(lp[2], {}, blocks, None), fx, f, ms[1], None)
    cu = xa_air_opt_licm_fresh("lv_cu", "_", 0, fx[2], tail(cp))
    hns = xa_air_opt_loop_copy_hns(head(cp), lp[5], None)
    cblks = xa_air_opt_loop_unroll_all(head(cp), hns, head(hns), lp, iv, fx, lm, cu, 0, None)
    dps = xa_air_opt_loop_param_vars(dk[1], None)
    dterm = xa_air_mk_term(
        "br",
        [head(ok), [sym("blk-ref"), head(hns), dps], [sym("blk-ref"), lp[5], dps]],
        None,
        None
    )
    dblk = xa_air_opt_loop_disp_blk(dk, ms, dterm)
    return cons(xa_air_opt_loop_assemble(fn, fx, lp, {}, cons(dblk, cblks), dk[0]), cons(lp[5], hns))

# True when operand `a` (a variable, edge reference or switch arm, recursively) only reads values that dominate
# position `i` of reachable block `b` (block parameters sit at position -1) and every edge matches its target's arity.
def xa_air_opt_loop_dom_ops_p(ops, b, i: int, fx):
    if (ops is None):
        return True
    else:
        a = head(ops)
        if al_truthy(xa_air_opt_loop_ref_p(a)):
            return (
                xa_air_opt_loop_dom_ops_p(append(nth(2, a), tail(ops)), b, i, fx)
                if al_truthy(xa_air_opt_loop_arity_p(a, fx))
                else None
            )
        elif (pairp(a) and al_eq(head(a), sym("sw-arm"))):
            return xa_air_opt_loop_dom_ops_p(cons(nth(2, a), tail(ops)), b, i, fx)
        elif (not al_truthy(xa_air_opt_licm_var_p(a))):
            return xa_air_opt_loop_dom_ops_p(tail(ops), b, i, fx)
        elif al_truthy(xa_air_opt_loop_dom_use_p(fx[2].get(nth(1, a)), b, i, fx)):
            return xa_air_opt_loop_dom_ops_p(tail(ops), b, i, fx)
        else:
            return None

# True when block reference `r` names an existing block and passes one argument of the right type per parameter.
def xa_air_opt_loop_arity_p(r, fx):
    t0 = fx[1].get(nth(1, r))
    return (
        (
            xa_air_opt_loop_arg_types_p(nth(2, r), xa_air_blk_params(al_vec_ref(fx[0], t0)), fx)
            if al_num_eq(xa_list_len(nth(2, r)), xa_list_len(xa_air_blk_params(al_vec_ref(fx[0], t0))))
            else None
        )
        if numberp(t0)
        else None
    )

# True when every variable edge argument has its target parameter's type (immediates are not checked).
def xa_air_opt_loop_arg_types_p(args, ps, fx):
    if ((args is None) or (ps is None)):
        return True
    elif (al_truthy(xa_air_opt_licm_var_p(head(args))) and
        (not al_equal(xa_air_opt_licm_type_of(nth(1, head(args)), fx[2]), nth(1, head(ps))))):
        return None
    else:
        return xa_air_opt_loop_arg_types_p(tail(args), tail(ps), fx)

# True when the value-table entry `e` of a used value defines it before position `i` of block `b` or in a dominator.
def xa_air_opt_loop_dom_use_p(e, b, i: int, fx):
    return (
        (
            (
                (al_bool((nth(4, e) < i)) if al_num_eq(nth(3, e), b) else xa_air_v_dom_p(nth(3, e), b, fx[5]))
                if numberp(nth(4, e))
                else None
            )
            if numberp(nth(3, e))
            else None
        )
        if pairp(e)
        else None
    )

# True when every instruction and the terminator of reachable block `b` read only dominating values.
def xa_air_opt_loop_dom_insts_p(insts, i: int, n: int, b, fx):
    if (i >= n):
        return True
    else:
        return (
            xa_air_opt_loop_dom_insts_p(insts, al_wrap((i + 1)), n, b, fx)
            if al_truthy(xa_air_opt_loop_dom_ops_p(xa_air_inst_args(al_vec_ref(insts, i)), b, i, fx))
            else None
        )

# SSA safety net over the reachable blocks `rpo` of a rewritten function: every use is dominated by its definition.
def xa_air_opt_loop_ssa_ok_p(rpo, fx):
    if (rpo is None):
        return True
    else:
        blk = al_vec_ref(fx[0], head(rpo))
        insts = xa_air_blk_insts(blk)
        n = al_len(insts)
        term = xa_air_blk_term(blk)
        return (
            (
                xa_air_opt_loop_ssa_ok_p(tail(rpo), fx)
                if al_truthy(xa_air_opt_loop_dom_ops_p((None if (term is None) else xa_air_term_args(term)), head(rpo), n, fx))
                else None
            )
            if al_truthy(xa_air_opt_loop_dom_insts_p(insts, 0, n, head(rpo), fx))
            else None
        )

# True when a rewritten function keeps SSA dominance on its reachable blocks (checked before it is accepted).
def xa_air_opt_loop_fn_ok_p(fn):
    blocks = xa_air_fn_blocks(fn)
    blkidx = xa_air_fn_blkidx(fn)
    pri = xa_air_opt_blks_pri(blocks, blkidx)
    fx = [blocks, blkidx, xa_air_fn_valtbl(fn), nth(0, pri), nth(1, pri), nth(2, pri), None, None]
    return xa_air_opt_loop_ssa_ok_p(nth(1, pri), fx)

# Applies transformation `kind` ('bce, 'lsr or 'unroll) to a canonical loop: (new-fn . header-names) or nil.
def xa_air_opt_loop_apply(kind, fn, fx, lp, iv):
    if al_eq(kind, sym("bce")):
        return xa_air_opt_loop_bce(fn, fx, lp, iv)
    elif al_eq(kind, sym("lsr")):
        return xa_air_opt_loop_lsr(fn, fx, lp, iv)
    else:
        return xa_air_opt_loop_unroll(fn, fx, lp, iv)

# Marks `kind` done for every header name.
def xa_air_opt_loop_mark(kind, names, done):
    if (names is None):
        return done
    else:
        return xa_air_opt_loop_mark(kind, tail(names), map_put(done, (str(kind) + (":" + head(names))), True))

# Gives an entry-block loop header a fresh empty preheader so the header has a unique outside predecessor.
def xa_air_opt_loop_canon_entry(fn, fx):
    blks = xa_air_opt_licm_vec_to_list(fx[0], al_wrap((al_len(fx[0]) - 1)), None)
    return xa_air_opt_rebuild_fn(fn, xa_air_list_to_vec(xa_air_opt_licm_entry_pre(blks, None, fx[1], fx[2])))

# Tries `kind` on the headers `hdrs` (inner loops first): returns (fn done real-p), or nil when no header is left.
def xa_air_opt_loop_try(kind, hdrs, fn, fx, done):
    if (hdrs is None):
        return None
    else:
        h = head(hdrs)
        hn = xa_air_blk_name(al_vec_ref(fx[0], h))
        key = (str(kind) + (":" + hn))
        lp = (None if (key in done) else xa_air_opt_loop_rec(h, fx))
        iv = (None if (lp is None) else xa_air_opt_loop_iv(lp, fx))
        if (key in done):
            return xa_air_opt_loop_try(kind, tail(hdrs), fn, fx, done)
        elif (iv is None):
            return xa_air_opt_loop_try(kind, tail(hdrs), fn, fx, map_put(done, key, True))
        elif al_eq(lp[4], sym("entry")):
            return [xa_air_opt_loop_canon_entry(fn, fx), done, None]
        else:
            r = xa_air_opt_loop_apply(kind, fn, fx, lp, iv)
            if ((r is None) or (not al_truthy(xa_air_opt_loop_fn_ok_p(head(r))))):
                return xa_air_opt_loop_try(kind, tail(hdrs), fn, fx, map_put(done, key, True))
            else:
                return [head(r), xa_air_opt_loop_mark(kind, tail(r), map_put(done, key, True)), True]

# Runs `kind` until no loop is left, the budget is spent or the function has grown past 600 blocks: (fn done count).
def xa_air_opt_loop_phase(kind, fn, done, cnt: int, left: int):
    fx = (None if ((left <= 0) or (al_len(xa_air_fn_blocks(fn)) > 600)) else xa_air_opt_loop_fcx(fn))
    if (fx is None):
        return [fn, done, cnt]
    else:
        r = xa_air_opt_loop_try(kind, xa_air_opt_licm_headers(fx[4], fx[6], None), fn, fx, done)
        if (r is None):
            return [fn, done, cnt]
        else:
            return xa_air_opt_loop_phase(kind, nth(0, r), nth(1, r), (al_wrap((cnt + 1)) if al_truthy(nth(2, r)) else cnt), al_wrap((left - 1)))

# Runs nested fact propagation, BCE, 128-bit SIMD vectorization (skipped on targets without 128-bit SIMD such as
# wasm32, marked `no-loop-vec`), strength-reduction and unrolling phases: returns (fn count).
def xa_air_opt_loop_phases(fn):
    f0 = xa_air_opt_loop_prop_facts(fn)
    p1 = xa_air_opt_loop_phase(sym("bce"), f0, {}, 0, 6)
    f1 = (xa_air_opt_l_fn_core(nth(0, p1)) if (nth(2, p1) > 0) else nth(0, p1))
    no_vec = xa_air_opt_licm_tag_p(xa_air_fn_attrs(f1), "no-loop-vec")
    pv = (
        [f1, nth(1, p1), nth(2, p1)]
        if al_truthy(no_vec)
        else xa_air_opt_loop_vec_phase(f1, nth(1, p1), nth(2, p1), 4)
    )
    f2 = (xa_air_opt_l_fn_core(nth(0, pv)) if (nth(2, pv) > nth(2, p1)) else nth(0, pv))
    p2 = xa_air_opt_loop_phase(sym("lsr"), f2, nth(1, pv), nth(2, pv), 6)
    p3 = xa_air_opt_loop_phase(sym("unroll"), nth(0, p2), nth(1, p2), nth(2, p2), 6)
    return [nth(0, p3), nth(2, p3)]

# Public AIR-L loop pass: loop BCE versioning, IV strength reduction and selective unrolling on `loop-opt`
# functions, followed by the AIR-L core cleanup and LICM. Returns the input function unchanged when nothing applies.
def xa_air_opt_loop_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = (al_len(blocks) if vecp(blocks) else 0)
    blkidx = xa_air_fn_blkidx(fn)
    if ((nb <= 1) or (nb > 400) or (blkidx is None)):
        return fn
    elif (not al_truthy(xa_air_opt_loop_enabled_p(fn))):
        return fn
    elif (not al_truthy(xa_air_opt_licm_has_retreat_p(blocks, 0, nb, blkidx))):
        return fn
    elif al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb)):
        return fn
    elif al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, nb, None), blocks)):
        return fn
    else:
        r = xa_air_opt_loop_phases(fn)
        if al_num_eq(nth(1, r), 0):
            return fn
        else:
            return xa_air_opt_licm_fn(xa_air_opt_l_fn_core(nth(0, r)))

# Applies xa-air-opt-loop-fn to every function of an AIR-L module record.
def xa_air_opt_loop_mod(lmod):
    return xa_air_mk_mod(
        xa_air_mod_name(lmod),
        xa_air_mod_data(lmod),
        xa_air_opt_loop_fns(xa_air_mod_funcs(lmod), None),
        xa_air_mod_attrs(lmod)
    )

# Tail-recursive function-list loop backing xa-air-opt-loop-mod.
def xa_air_opt_loop_fns(fns, acc):
    if (fns is None):
        return reverse(acc)
    else:
        return xa_air_opt_loop_fns(tail(fns), cons(xa_air_opt_loop_fn(head(fns)), acc))

# Loop BCE fixtures: a tagged-IV vector loop (versioned), a loop-varying vector (kept), a long exit continuation
# reading header values (exit repair), and a shared exit path (cloned with the header's dominator subtree).
def xa_air_opt_loop_st_bce_src():
    return ("  (func lp_bce ((v val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc val (fix))) -> (val)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc val (fix)))\n" + "      (jump (hdr i acc)))\n" + "    (block hdr ((bi val (fix)) (ba val (fix))) (attrs loop-header)\n" + "      (= (x i64) (l.val.bits bi))\n" + "      (= (lim i64) (l.val.bits n))\n" + "      (= (c b1) (l.lt x lim))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (x8 i64) (l.add x (i 8)))\n" + "      (= (nx val) (l.fix.word x8) (attr tag0 t))\n" + "      (= (ix i64) (l.sar x (i 3)))\n" + "      (= (ln i64) (l.load (type i64) v (i 3)))\n" + "      (= (ok b1) (l.ult ix ln))\n" + "      (br ok rd oob))\n" + "    (block rd ()\n" + "      (= (w i64) (l.loadx (type i64) v ix (i 8) (i 11)))\n" + "      (= (ws i64) (l.shl w (i 3)))\n" + "      (= (ab i64) (l.val.bits ba))\n" + "      (= (s i64) (l.add ab ws))\n" + "      (= (na val) (l.fix.word s) (attr tag0 t))\n" + "      (jump (hdr nx na)))\n" + "    (block oob () (attrs cold)\n" + "      (trap (sym bounds)))\n" + "    (block done ()\n" + "      (ret ba)))\n" + "  (func lp_var ((v val ((kind i64-vec))) (w val ((kind i64-vec))) (n i64)) -> (i64)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (w val ((kind i64-vec))) (n i64))\n" + "      (jump (hdr (i 0) (i 0) v)))\n" + "    (block hdr ((i i64) (acc i64) (cv val ((kind i64-vec)))) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (ln i64) (l.load (type i64) cv (i 3)))\n" + "      (= (ok b1) (l.ult i ln))\n" + "      (br ok rd oob))\n" + "    (block rd ()\n" + "      (= (e i64) (l.loadx (type i64) cv i (i 8) (i 11)))\n" + "      (= (a2 i64) (l.add acc e))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 a2 w)))\n" + "    (block oob () (attrs cold)\n" + "      (trap (sym bounds)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func lp_exit ((v val ((kind i64-vec))) (n i64)) -> (i64)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (n i64))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (ln i64) (l.load (type i64) v (i 3)))\n" + "      (= (ok b1) (l.ult i ln))\n" + "      (br ok rd oob))\n" + "    (block rd ()\n" + "      (= (e i64) (l.loadx (type i64) v i (i 8) (i 11)))\n" + "      (= (a2 i64) (l.add acc e))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 a2)))\n" + "    (block oob () (attrs cold)\n" + "      (trap (sym bounds)))\n" + "    (block done ()\n" + "      (= (r i64) (l.add acc i))\n" + "      (jump (lc0 r)))\n" + xa_air_opt_loop_st_chain(0, 44, "") + "    (block fin ((r2 i64))\n" + "      (ret r2)))\n" + "  (func lp_pass ((v val ((kind i64-vec))) (n i64)) -> (i64)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (n i64))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (ln i64) (l.load (type i64) v (i 3)))\n" + "      (= (ok b1) (l.ult i ln))\n" + "      (br ok rd oob))\n" + "    (block rd ()\n" + "      (= (e i64) (l.loadx (type i64) v i (i 8) (i 11)))\n" + "      (= (z b1) (l.eq e (i 0)))\n" + "      (br z pass cont))\n" + "    (block pass ()\n" + "      (jump done))\n" + "    (block cont ()\n" + "      (= (a2 i64) (l.add acc e))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 a2)))\n" + "    (block oob () (attrs cold)\n" + "      (trap (sym bounds)))\n" + "    (block done ()\n" + "      (ret acc)))\n")

# A chain of `n` pass-through blocks `lc<k>` forwarding one `i64` to `fin`, so the exit continuation of `lp_exit` is
# too large to clone and the exit-parameter repair runs instead.
def xa_air_opt_loop_st_chain(k: int, n: int, acc):
    if (k >= n):
        return acc
    else:
        nxt = ("fin" if al_num_eq(al_wrap((k + 1)), n) else ("lc" + number_to_string(al_wrap((k + 1)))))
        return xa_air_opt_loop_st_chain(al_wrap((k + 1)), n, (acc + ("    (block lc" + (number_to_string(k) + (" ((x" + (number_to_string(k) + (" i64))\n      (jump (" + (nxt + (" x" + (number_to_string(k) + ")))\n"))))))))))

# Strength-reduction and unrolling fixtures: `i * 24` beside a store (reduced, not unrolled), the variant `i * i`
# beside a store (kept), a tiny pure loop (unrolled 4x), and a zero-step loop (untouched).
def xa_air_opt_loop_st_sr_src():
    return ("  (func lp_lsr ((p ptr) (n i64)) -> (i64)\n" + "    (attrs (effects read write trap div noreturn) loop-opt)\n" + "    (block entry ((p ptr) (n i64))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (tm i64) (l.mul i (i 24)))\n" + "      (= (a2 i64) (l.add acc tm))\n" + "      (l.store (type i64) p (i 0) a2)\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 a2)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func lp_sqr ((p ptr) (n i64)) -> (i64)\n" + "    (attrs (effects read write trap div noreturn) loop-opt)\n" + "    (block entry ((p ptr) (n i64))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (tm i64) (l.mul i i))\n" + "      (= (a2 i64) (l.add acc tm))\n" + "      (l.store (type i64) p (i 0) a2)\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 a2)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func lp_unroll ((n i64)) -> (i64)\n" + "    (attrs (effects div) loop-opt)\n" + "    (block entry ((n i64))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (sq i64) (l.mul i i))\n" + "      (= (a2 i64) (l.add acc sq))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 a2)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func lp_step0 ((n i64)) -> (i64)\n" + "    (attrs (effects div) loop-opt)\n" + "    (block entry ((n i64))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (sq i64) (l.mul i i))\n" + "      (= (a2 i64) (l.add acc sq))\n" + "      (= (i2 i64) (l.add i (i 0)))\n" + "      (jump (hdr i2 a2)))\n" + "    (block done ()\n" + "      (ret acc)))\n")

# Writable-versioning fixtures (inverted `l.ge` guards): an f64 fill through an inline setter site on a
# loop-carried vector (versioned, its sandbox, ownership and bounds checks forced in the fast clone), the same fill
# with an allocation in the body (bounds versioned, ownership checks kept), and an i64 IV read loop with `j + 2`
# and `m - i` indices (both checks versioned).
def xa_air_opt_loop_st_wf_src():
    return ("  (func lp_wf ((v val ((kind f64-vec))) (i val (fix)) (n val (fix))) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div) loop-opt)\n" + "    (block entry ((v val ((kind f64-vec))) (i val (fix)) (n val (fix)))\n" + "      (jump (hdr v i)))\n" + "    (block hdr ((out val ((kind f64-vec))) (bi val (fix))) (attrs loop-header)\n" + "      (= (x i64) (l.val.bits bi))\n" + "      (= (lim i64) (l.val.bits n))\n" + "      (= (c b1) (l.ge x lim))\n" + "      (br c done body))\n" + "    (block body ()\n" + "      (= (ix i64) (l.sar x (i 3)))\n" + "      (= (fv f64) (l.cvt.f64.i64 ix))\n" + "      (= (sb i64) (l.tc.load (type i64) (sym sandbox)))\n" + "      (= (sok b1) (l.ne sb (i 2)))\n" + "      (br sok probe slow))\n" + "    (block probe ()\n" + "      (= (vw i64) (l.val.bits out))\n" + "      (= (ob i64) (l.sub vw (i 5)))\n" + "      (= (own i64) (call.rt (sym rt_w1d_vec_writable) ob))\n" + "      (= (wok b1) (l.ne own (i 0)))\n" + "      (br wok bnd slow))\n" + "    (block bnd ()\n" + "      (= (ln i64) (l.load (type i64) out (i 3)))\n" + "      (= (inb b1) (l.ult ix ln))\n" + "      (br inb st slow))\n" + "    (block st ()\n" + "      (l.storex (type f64) out ix (i 8) (i 11) fv)\n" + "      (jump (join out)))\n" + "    (block slow () (attrs cold)\n" + "      (= (bx ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type f64) bx (i 8) fv)\n" + "      (= (bv val) (l.tag bx (i 5)))\n" + "      (= (r val) (call.rt (sym rt_fbip_f64_vec_set) out bi bv))\n" + "      (jump (join r)))\n" + "    (block join ((o2 val))\n" + "      (= (x8 i64) (l.add x (i 8)))\n" + "      (= (nx val) (l.fix.word x8) (attr tag0 t))\n" + "      (jump (hdr o2 nx)))\n" + "    (block done ()\n" + "      (ret out)))\n" + xa_air_opt_loop_st_wfa_src() + xa_air_opt_loop_st_wfc_src() + xa_air_opt_loop_st_scaled_src() + "  (func lp_off ((v val ((kind i64-vec))) (m i64) (n i64)) -> (i64)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (m i64) (n i64))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.ge i n))\n" + "      (br c done body))\n" + "    (block body ()\n" + "      (= (j i64) (l.add i (i 2)))\n" + "      (= (ln i64) (l.load (type i64) v (i 3)))\n" + "      (= (ok b1) (l.ult j ln))\n" + "      (br ok rd oob))\n" + "    (block rd ()\n" + "      (= (e i64) (l.loadx (type i64) v j (i 8) (i 11)))\n" + "      (= (k i64) (l.sub m i))\n" + "      (= (ok2 b1) (l.ult k ln))\n" + "      (br ok2 rd2 oob))\n" + "    (block rd2 ()\n" + "      (= (e2 i64) (l.loadx (type i64) v k (i 8) (i 11)))\n" + "      (= (a2 i64) (l.add acc e))\n" + "      (= (a3 i64) (l.add a2 e2))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 a3)))\n" + "    (block oob () (attrs cold)\n" + "      (trap (sym bounds)))\n" + "    (block done ()\n" + "      (ret acc)))\n")

# The `lp_wf` fill over constant bounds 0..100 with a loop-invariant `l.fadd`: the dispatch's short-trip test folds,
# so its second block is the original loop's only way in and LICM hoists the invariant there, which ACR revocation
# (xa-air-opt-loop-unforce-fn) must keep.
def xa_air_opt_loop_st_wfc_src():
    return ("  (func lp_const ((v val ((kind f64-vec))) (scale f64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div) loop-opt)\n" + "    (block entry ((v val ((kind f64-vec))) (scale f64))\n" + "      (= (z val) (l.fix.word (i 0)) (attr tag0 t))\n" + "      (jump (hdr v z)))\n" + "    (block hdr ((out val ((kind f64-vec))) (bi val (fix))) (attrs loop-header)\n" + "      (= (x i64) (l.val.bits bi))\n" + "      (= (c b1) (l.ge x (i 100)))\n" + "      (br c done body))\n" + "    (block body ()\n" + "      (= (ix i64) (l.sar x (i 3)))\n" + "      (= (fv0 f64) (l.cvt.f64.i64 ix))\n" + "      (= (fv1 f64) (l.fadd scale (f 1.25)))\n" + "      (= (fv f64) (l.fmul fv0 fv1))\n" + "      (= (sb i64) (l.tc.load (type i64) (sym sandbox)))\n" + "      (= (sok b1) (l.ne sb (i 2)))\n" + "      (br sok probe slow))\n" + "    (block probe ()\n" + "      (= (vw i64) (l.val.bits out))\n" + "      (= (ob i64) (l.sub vw (i 5)))\n" + "      (= (own i64) (call.rt (sym rt_w1d_vec_writable) ob))\n" + "      (= (wok b1) (l.ne own (i 0)))\n" + "      (br wok bnd slow))\n" + "    (block bnd ()\n" + "      (= (ln i64) (l.load (type i64) out (i 3)))\n" + "      (= (inb b1) (l.ult ix ln))\n" + "      (br inb st slow))\n" + "    (block st ()\n" + "      (l.storex (type f64) out ix (i 8) (i 11) fv)\n" + "      (jump (join out)))\n" + "    (block slow () (attrs cold)\n" + "      (= (bx ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type f64) bx (i 8) fv)\n" + "      (= (bv val) (l.tag bx (i 5)))\n" + "      (= (r val) (call.rt (sym rt_fbip_f64_vec_set) out bi bv))\n" + "      (jump (join r)))\n" + "    (block join ((o2 val))\n" + "      (= (x8 i64) (l.add x (i 8)))\n" + "      (= (nx val) (l.fix.word x8) (attr tag0 t))\n" + "      (jump (hdr o2 nx)))\n" + "    (block done ()\n" + "      (ret out)))\n")

# A read checked on its raw tagged index against the length shifted left by 3, as packed reads lower: still versioned.
def xa_air_opt_loop_st_scaled_src():
    return ("  (func lp_scaled ((v val ((kind f64-vec))) (n val (fix))) -> (f64)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind f64-vec))) (n val (fix)))\n" + "      (= (z val) (l.fix.word (i 0)) (attr tag0 t))\n" + "      (jump (hdr z (f 0.0))))\n" + "    (block hdr ((bi val (fix)) (acc f64)) (attrs loop-header)\n" + "      (= (x i64) (l.val.bits bi))\n" + "      (= (lim i64) (l.val.bits n))\n" + "      (= (c b1) (l.ge x lim))\n" + "      (br c done body))\n" + "    (block body ()\n" + "      (= (ln i64) (l.load (type i64) v (i 3)))\n" + "      (= (ln8 i64) (l.shl ln (i 3)))\n" + "      (= (ok b1) (l.ult x ln8))\n" + "      (br ok rd oob))\n" + "    (block rd ()\n" + "      (= (e f64) (l.loadx (type f64) v x (i 1) (i 11)))\n" + "      (= (a2 f64) (l.fadd acc e))\n" + "      (= (x8 i64) (l.add x (i 8)))\n" + "      (= (nx val) (l.fix.word x8) (attr tag0 t))\n" + "      (jump (hdr nx a2)))\n" + "    (block oob () (attrs cold)\n" + "      (trap (sym bounds)))\n" + "    (block done ()\n" + "      (ret acc)))\n")

# The `lp_wf` fill with a fresh allocation in its in-place block (a GC safepoint on the loop cycle), and a loop
# multiplying by a 64-bit (BigInt) immediate, which strength reduction must leave alone without failing.
def xa_air_opt_loop_st_wfa_src():
    return ("  (func lp_wfa ((v val ((kind f64-vec))) (i val (fix)) (n val (fix))) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div) loop-opt)\n" + "    (block entry ((v val ((kind f64-vec))) (i val (fix)) (n val (fix)))\n" + "      (jump (hdr v i)))\n" + "    (block hdr ((out val ((kind f64-vec))) (bi val (fix))) (attrs loop-header)\n" + "      (= (x i64) (l.val.bits bi))\n" + "      (= (lim i64) (l.val.bits n))\n" + "      (= (c b1) (l.ge x lim))\n" + "      (br c done body))\n" + "    (block body ()\n" + "      (= (ix i64) (l.sar x (i 3)))\n" + "      (= (fv f64) (l.cvt.f64.i64 ix))\n" + "      (= (sb i64) (l.tc.load (type i64) (sym sandbox)))\n" + "      (= (sok b1) (l.ne sb (i 2)))\n" + "      (br sok probe slow))\n" + "    (block probe ()\n" + "      (= (vw i64) (l.val.bits out))\n" + "      (= (ob i64) (l.sub vw (i 5)))\n" + "      (= (own i64) (call.rt (sym rt_w1d_vec_writable) ob))\n" + "      (= (wok b1) (l.ne own (i 0)))\n" + "      (br wok bnd slow))\n" + "    (block bnd ()\n" + "      (= (ln i64) (l.load (type i64) out (i 3)))\n" + "      (= (inb b1) (l.ult ix ln))\n" + "      (br inb st slow))\n" + "    (block st ()\n" + "      (= (junk ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type f64) junk (i 8) fv)\n" + "      (= (jv val) (l.tag junk (i 5)))\n" + "      (l.storex (type f64) out ix (i 8) (i 11) fv)\n" + "      (jump (join out)))\n" + "    (block slow () (attrs cold)\n" + "      (= (bx ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type f64) bx (i 8) fv)\n" + "      (= (bv val) (l.tag bx (i 5)))\n" + "      (= (r val) (call.rt (sym rt_fbip_f64_vec_set) out bi bv))\n" + "      (jump (join r)))\n" + "    (block join ((o2 val))\n" + "      (= (x8 i64) (l.add x (i 8)))\n" + "      (= (nx val) (l.fix.word x8) (attr tag0 t))\n" + "      (jump (hdr o2 nx)))\n" + "    (block done ()\n" + "      (ret out)))\n" + "  (func lp_big ((p ptr) (n i64)) -> (i64)\n" + "    (attrs (effects read write trap div noreturn) loop-opt)\n" + "    (block entry ((p ptr) (n i64))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (tm i64) (l.mul i (i -8116567392432202711)))\n" + "      (= (a2 i64) (l.add acc tm))\n" + "      (l.store (type i64) p (i 0) a2)\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 a2)))\n" + "    (block done ()\n" + "      (ret acc)))\n")

# Number of instructions with opcode `op` in insts[i..n).
def xa_air_opt_loop_st_nop_insts(insts, i: int, n: int, op, acc: int):
    if (i >= n):
        return acc
    elif al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i))), op):
        return xa_air_opt_loop_st_nop_insts(insts, al_wrap((i + 1)), n, op, al_wrap((acc + 1)))
    else:
        return xa_air_opt_loop_st_nop_insts(insts, al_wrap((i + 1)), n, op, acc)

# Number of instructions with opcode `op` (a string) or blocks with attribute `op` (a symbol) in blocks b..nb-1.
def xa_air_opt_loop_st_count(blocks, b: int, nb: int, op, acc: int):
    if (b >= nb):
        return acc
    else:
        return xa_air_opt_loop_st_count(blocks, al_wrap((b + 1)), nb, op, xa_air_opt_loop_st_blk_count(al_vec_ref(blocks, b), op, acc))

# Adds one block's share of xa-air-opt-loop-st-count to a count.
def xa_air_opt_loop_st_blk_count(blk, op, acc: int):
    if stringp(op):
        return xa_air_opt_loop_st_nop_insts(xa_air_blk_insts(blk), 0, al_len(xa_air_blk_insts(blk)), op, acc)
    elif al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(blk), str(op))):
        return al_wrap((acc + 1))
    else:
        return acc

# Count of `op` (see xa-air-opt-loop-st-count) in function `fname` of module `m`, or -1 when it is missing.
def xa_air_opt_loop_st_n(m, fname, op):
    fn = xa_air_opt_licm_st_find_fn(m, fname)
    if (fn is None):
        return -1
    else:
        return xa_air_opt_loop_st_count(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), op, 0)

# P9 loop-v2 fixtures: nested loop `kind`+`len-of` propagation, affine reverse scan `n-1-i`, and direct `f64-vec` sub map.
def xa_air_opt_loop_st_v2_src():
    return ("  (func lp_nested ((v val ((kind i64-vec))) (rows i64) (cols i64)) -> (i64)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (rows i64) (cols i64))\n" + "      (= (ln0 i64) (l.load (type i64) v (i 3)) (facts (len-of v)))\n" + "      (jump (ohdr (i 0) (i 0) v ln0)))\n" + "    (block ohdr ((r i64) (acc i64) (ov val) (oln i64)) (attrs loop-header)\n" + "      (= (oc b1) (l.lt r rows))\n" + "      (br oc op_in odone))\n" + "    (block op_in ()\n" + "      (= (base i64) (l.mul r cols))\n" + "      (jump (ihdr (i 0) acc ov oln)))\n" + "    (block ihdr ((c i64) (iacc i64) (iv val) (iln i64)) (attrs loop-header)\n" + "      (= (ic b1) (l.lt c cols))\n" + "      (br ic ibody idon))\n" + "    (block ibody ()\n" + "      (= (idx i64) (l.add base c))\n" + "      (= (ok b1) (l.ult idx iln))\n" + "      (br ok ird ioob))\n" + "    (block ird ()\n" + "      (= (e i64) (l.loadx (type i64) iv idx (i 8) (i 11)))\n" + "      (= (ia2 i64) (l.add iacc e))\n" + "      (= (c2 i64) (l.add c (i 1)))\n" + "      (jump (ihdr c2 ia2 iv iln)))\n" + "    (block ioob () (attrs cold)\n" + "      (trap (sym bounds)))\n" + "    (block idon ()\n" + "      (= (r2 i64) (l.add r (i 1)))\n" + "      (jump (ohdr r2 iacc ov oln)))\n" + "    (block odone ()\n" + "      (ret acc)))\n" + "  (func lp_rev ((v val ((kind i64-vec))) (n i64)) -> (i64)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (n i64))\n" + "      (= (nm1 i64) (l.sub n (i 1)))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (ri i64) (l.sub nm1 i))\n" + "      (= (ln i64) (l.load (type i64) v (i 3)))\n" + "      (= (ok b1) (l.ult ri ln))\n" + "      (br ok rd oob))\n" + "    (block rd ()\n" + "      (= (e i64) (l.loadx (type i64) v ri (i 8) (i 11)))\n" + "      (= (a2 i64) (l.add acc e))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 a2)))\n" + "    (block oob () (attrs cold)\n" + "      (trap (sym bounds)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func lp_fsub ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n" + "    (attrs (effects read write trap div noreturn) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n" + "      (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (xa f64) (l.loadx (type f64) a i (i 8) (i 11)))\n" + "      (= (xb f64) (l.loadx (type f64) b i (i 8) (i 11)))\n" + "      (= (df f64) (l.fsub xa xb))\n" + "      (l.storex (type f64) d i (i 8) (i 11) df)\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2)))\n" + "    (block done ()\n" + "      (ret d)))\n")

# Parses the fixtures, runs the loop pass and verifies both modules: returns (m0 m verify-in verify-out), or the
# parse error message.
def xa_air_opt_loop_st_mod():
    src = ("(air-module loop_st (attrs privileged)\n" + (xa_air_opt_loop_st_bce_src() + (xa_air_opt_loop_st_sr_src() + (xa_air_opt_loop_st_v2_src() + (xa_air_opt_loop_st_wf_src() + ")\n")))))
    pr = xa_air_parse_str(src)
    if al_truthy(xa_air_err_p(pr)):
        return tail(pr)
    else:
        m = xa_air_opt_loop_mod(tail(pr))
        v0 = xa_air_verify_mod_opts(tail(pr), True)
        v1 = xa_air_verify_mod_opts(m, True)
        return [tail(pr), m, al_bool((not (head(v0) is None))), al_bool((not (head(v1) is None)))]

# Debugging entry (`alien-compiler --call xa-air-opt-loop-dump --file-arg f.air`): the loop pass applied to an AIR
# module text, printed back, or the parse error.
def xa_air_opt_loop_dump(src):
    pr = xa_air_parse_str(src)
    if al_truthy(xa_air_err_p(pr)):
        return tail(pr)
    else:
        return xa_air_print_mod(xa_air_opt_loop_mod(tail(pr)))

# The `lp_bce` fixture without its `loop-opt` attribute is returned unchanged.
def xa_air_opt_loop_st_noattr(m0):
    fn = xa_air_opt_licm_st_find_fn(m0, "lp_bce")
    bare = (
        None
        if (fn is None)
        else xa_air_mk_fn(
            xa_air_fn_name(fn),
            xa_air_fn_params(fn),
            xa_air_fn_rets(fn),
            xa_air_fn_effects(fn),
            xa_air_fn_caps(fn),
            xa_air_fn_blocks(fn),
            xa_air_fn_valtbl(fn),
            xa_air_fn_valord(fn),
            xa_air_fn_blkidx(fn),
            None
        )
    )
    return (al_bool((not (bare is None))) and al_eq(xa_air_opt_loop_fn(bare), bare))

# True when adding `extra-attr` to fixture `fname` prevents `xa-air-opt-loop-fn` from emitting `op`.
def xa_air_opt_loop_st_attr_novec(m0, fname, extra_attr, op):
    fn = xa_air_opt_licm_st_find_fn(m0, fname)
    fn1 = (
        None
        if (fn is None)
        else xa_air_mk_fn(
            xa_air_fn_name(fn),
            xa_air_fn_params(fn),
            xa_air_fn_rets(fn),
            xa_air_fn_effects(fn),
            xa_air_fn_caps(fn),
            xa_air_fn_blocks(fn),
            xa_air_fn_valtbl(fn),
            xa_air_fn_valord(fn),
            xa_air_fn_blkidx(fn),
            cons(extra_attr, xa_air_fn_attrs(fn))
        )
    )
    out = (None if (fn1 is None) else xa_air_opt_loop_fn(fn1))
    return (
        al_bool((not (out is None))) and
        al_bool(al_num_eq(xa_air_opt_loop_st_count(xa_air_fn_blocks(out), 0, al_len(xa_air_fn_blocks(out)), op, 0), 0))
    )

# Runs the loop-pass self-test: versioned, reduced and unrolled fixtures change as expected, the negative ones stay,
# and the transformed module passes the privileged AIR verifier. Returns nil on success or the failing check names.
def xa_air_opt_loop_selftest():
    r = xa_air_opt_loop_st_mod()
    if (not pairp(r)):
        return [("loop-parse: " + str(r))]
    else:
        m0 = nth(0, r)
        m = nth(1, r)
        return xa_air_opt_licm_st_fails(
            [
                xa_air_opt_licm_st_check(nth(2, r), "loop-fixture-verify"),
                xa_air_opt_licm_st_check(nth(3, r), "loop-out-verify"),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_bce", "l.ult"), 1)),
                    "loop-bce-check-gone"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_bce", sym("loop-header")), 3)),
                    "loop-bce-versioned-unrolled"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_bce", "v.add"), 1)),
                    "loop-bce-vec-add"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_var", sym("loop-header")), 1)),
                    "loop-bce-variant-vec"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_exit", "l.ult"), 1)),
                    "loop-bce-exit-repair"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_exit", sym("loop-header")), 3)),
                    "loop-bce-exit-versioned"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_exit", "v.add"), 1)),
                    "loop-bce-exit-vec-add"
                ),
                xa_air_opt_licm_st_check(xa_air_opt_loop_st_noattr(m0), "loop-no-attr"),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_pass", sym("loop-header")), 2)),
                    "loop-bce-shared-exit-cloned"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_pass", "l.ult"), 1)),
                    "loop-bce-shared-exit-check-gone"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_lsr", "l.mul"), 1)),
                    "loop-lsr-mul-reduced"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_lsr", sym("loop-header")), 1)),
                    "loop-lsr-no-unroll"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_sqr", "l.mul"), 1)),
                    "loop-lsr-variant-kept"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_unroll", sym("loop-header")), 5)),
                    "loop-unroll-4x"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_unroll", "l.mul"), 5)),
                    "loop-unroll-body"
                ),
                xa_air_opt_licm_st_check(
                    al_eq(xa_air_opt_licm_st_find_fn(m, "lp_step0"), xa_air_opt_licm_st_find_fn(m0, "lp_step0")),
                    "loop-step0-untouched"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_nested", "l.ult"), 1)),
                    "loop-nested-len-prop-bce"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_rev", "l.ult"), 1)),
                    "loop-affine-rev-bce"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_fsub", "v.sub"), 1)),
                    "loop-vec-fsub"
                ),
                xa_air_opt_licm_st_check(
                    xa_air_opt_loop_st_attr_novec(m0, "lp_bce", "no-loop-vec", "v.add"),
                    "loop-novec-red"
                ),
                xa_air_opt_licm_st_check(
                    xa_air_opt_loop_st_attr_novec(m0, "lp_fsub", "no-loop-vec", "v.sub"),
                    "loop-novec-map"
                ),
                xa_air_opt_licm_st_check(
                    xa_air_opt_loop_st_attr_novec(m0, "lp_fsub", "acr-preempt", "v.sub"),
                    "loop-acr-nomap"
                ),
                xa_air_opt_loop_st_wf_checks(m)
            ],
            None
        )

# Writable-versioning, offset-index and BigInt-immediate checks over the transformed fixtures, plus the ACR
# revocation of the versioned fill: nil when all pass, else the failure list.
def xa_air_opt_loop_st_wf_checks(m):
    wf = xa_air_opt_licm_st_find_fn(m, "lp_wf")
    uf = (None if (wf is None) else xa_air_opt_loop_unforce_fn(wf))
    um = (
        None
        if (uf is None)
        else xa_air_mk_mod(xa_air_mod_name(m), xa_air_mod_data(m), [uf], xa_air_mod_attrs(m))
    )
    cf = xa_air_opt_licm_st_find_fn(m, "lp_const")
    ucf = (None if (cf is None) else xa_air_opt_loop_unforce_fn(cf))
    ucm = (
        None
        if (ucf is None)
        else xa_air_mk_mod(xa_air_mod_name(m), xa_air_mod_data(m), [ucf], xa_air_mod_attrs(m))
    )
    return xa_air_opt_licm_st_fails(
        [
            xa_air_opt_licm_st_check(
                al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_wf", sym("lv-wdisp")), 1)),
                "loop-wf-dispatch"
            ),
            xa_air_opt_licm_st_check(
                al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_wf", sym("lv-wfh")), 1)),
                "loop-wf-fast-header"
            ),
            xa_air_opt_licm_st_check(
                al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_wf", "l.ult"), 1)),
                "loop-wf-bounds-forced"
            ),
            xa_air_opt_licm_st_check(
                al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_wf", "call.rt"), 3)),
                "loop-wf-probe-forced"
            ),
            xa_air_opt_licm_st_check(
                al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_wfa", sym("lv-wdisp")), 0)),
                "loop-wf-alloc-kept"
            ),
            xa_air_opt_licm_st_check(
                al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_wfa", "l.ult"), 1)),
                "loop-wf-alloc-bounds-forced"
            ),
            xa_air_opt_licm_st_check(
                al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_wfa", "call.rt"), 4)),
                "loop-wf-alloc-probes-kept"
            ),
            xa_air_opt_licm_st_check(
                al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_off", "l.ult"), 2)),
                "loop-bce-offset-forms"
            ),
            xa_air_opt_licm_st_check(
                al_bool((xa_air_opt_loop_st_n(m, "lp_off", sym("loop-header")) >= 2)),
                "loop-bce-offset-versioned"
            ),
            xa_air_opt_licm_st_check(
                al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_big", "l.mul"), 1)),
                "loop-lsr-bigint-imm-kept"
            ),
            xa_air_opt_licm_st_check(
                (
                    al_bool((not (um is None))) and
                    (
                        al_bool(al_num_eq(xa_air_opt_loop_st_n(um, "lp_wf", sym("lv-wfh")), 0)) and
                        (
                            al_bool(al_num_eq(xa_air_opt_loop_st_n(um, "lp_wf", "call.rt"), 2)) and
                            al_bool((not (head(xa_air_verify_mod_opts(um, True)) is None)))
                        )
                    )
                ),
                "loop-wf-acr-revoked"
            ),
            xa_air_opt_licm_st_check(
                al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_scaled", "l.ult"), 1)),
                "loop-bce-scaled-form"
            ),
            xa_air_opt_licm_st_check(
                al_bool((xa_air_opt_loop_st_n(m, "lp_scaled", sym("loop-header")) >= 2)),
                "loop-bce-scaled-versioned"
            ),
            xa_air_opt_licm_st_check(
                al_bool(al_num_eq(xa_air_opt_loop_st_n(m, "lp_const", sym("lv-wdisp")), 1)),
                "loop-wf-const-dispatch"
            ),
            xa_air_opt_licm_st_check(
                (
                    al_bool((not (ucm is None))) and
                    (
                        al_bool(al_num_eq(xa_air_opt_loop_st_n(ucm, "lp_const", sym("lv-wfh")), 0)) and
                        (
                            al_bool(al_num_eq(xa_air_opt_loop_st_n(ucm, "lp_const", "l.fadd"), 1)) and
                            al_bool((not (head(xa_air_verify_mod_opts(ucm, True)) is None)))
                        )
                    )
                ),
                "loop-wf-const-acr-revoked"
            )
        ],
        None
    )

