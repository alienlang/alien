# [Alien pure view (python) | 53 fns, 0 structs | 0 effectful]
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

# True when indexed memory op scale `isc` and index `idx` access unit-strided lane `u` of stride `sc`:
# either untagged IV `u` with scale `sc`, or (for 8-byte lanes on a tagged IV) raw tagged bits `X` with scale 1.
def xa_air_opt_lv_idx_ok_p(idx, isc, sc: int, iv, fx):
    return al_or(
        (xa_air_opt_loop_u_p(idx, iv[1], iv[2], fx) if al_equal(isc, sc) else None),
        lambda: (
            (
                (xa_air_opt_loop_x_p(idx, iv[1], True, fx) if al_equal(isc, 1) else None)
                if al_truthy(iv[2])
                else None
            )
            if al_num_eq(sc, 8)
            else None
        )
    )

# True when `op` is a `l.loadx` reading a contiguous unit-indexed element of type `ety`, scale `sc`, offset `off`
# from an invariant vector/string with kind `kind`, using the loop's IV. Returns the base operand or nil.
def xa_air_opt_lv_loadx_base(ins, ety, sc: int, off: int, kind, lp, iv, fx):
    op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    if (al_equal(op, "l.loadx") and
        al_num_eq(xa_list_len(args), 5) and
        pairp(nth(0, args)) and
        al_eq(head(nth(0, args)), sym("imm-type")) and
        al_equal(str(nth(1, nth(0, args))), ety) and
        al_equal(xa_air_opt_loop_imm(nth(4, args)), off) and
        al_truthy(xa_air_opt_lv_idx_ok_p(nth(2, args), xa_air_opt_loop_imm(nth(3, args)), sc, iv, fx)) and
        al_truthy(xa_air_opt_licm_var_p(nth(1, args))) and
        al_truthy(xa_air_opt_loop_kind_p(xa_air_opt_licm_facts_of(nth(1, nth(1, args)), fx[2]), kind)) and
        al_truthy(xa_air_opt_loop_inv_p(nth(1, args), lp, fx))):
        return nth(1, args)
    else:
        return None

# True when operand `a` is `(l.loadx ...)` matching `xa-air-opt-lv-loadx-base`; returns base operand or nil.
def xa_air_opt_lv_loadx_op(a, ety, sc: int, off: int, kind, lp, iv, fx):
    ins = (xa_air_opt_loop_def(nth(1, a), fx) if al_truthy(xa_air_opt_licm_var_p(a)) else None)
    if (ins is None):
        return None
    else:
        return xa_air_opt_lv_loadx_base(ins, ety, sc, off, kind, lp, iv, fx)

# True when `a` is an `i64` zero-extension of a contiguous `i8` load from `kind` at offset `off`: returns (base . nil)
# for untagged `(l.zext i64 b)` or (base . t) for tagged `(l.shl (l.zext i64 b) 3)`, else nil.
def xa_air_opt_lv_byte_op(a, kind, off: int, lp, iv, fx):
    op = xa_air_opt_loop_def_op(a, fx)
    args = xa_air_opt_loop_def_args(a, fx)
    if (al_equal(op, "l.zext") and al_num_eq(xa_list_len(args), 2)):
        b = xa_air_opt_lv_loadx_op(nth(1, args), "i8", 1, off, kind, lp, iv, fx)
        if (b is None):
            return None
        else:
            return cons(b, None)
    elif (al_equal(op, "l.shl") and
        al_num_eq(xa_list_len(args), 2) and
        al_equal(xa_air_opt_loop_imm(nth(1, args)), 3)):
        z = nth(0, args)
        za = (xa_air_opt_loop_def_args(z, fx) if al_equal(xa_air_opt_loop_def_op(z, fx), "l.zext") else None)
        b = (
            xa_air_opt_lv_loadx_op(nth(1, za), "i8", 1, off, kind, lp, iv, fx)
            if (pairp(za) and al_num_eq(xa_list_len(za), 2))
            else None
        )
        if (b is None):
            return None
        else:
            return cons(b, True)
    else:
        return None

# Checks that every header parameter of `lp` other than `pidx` and the allowed varying indices `ok-idxs` is loop
# invariant (passed back unchanged by the latch).
def xa_air_opt_lv_other_inv_p(hps, k: int, pidx, ok_idxs, lp, fx):
    if (hps is None):
        return True
    elif (al_num_eq(k, pidx) or
        al_truthy(xa_air_opt_lv_mem_i64_p(k, ok_idxs)) or
        al_equal(nth(k, lp[6]), [sym("var"), nth(0, head(hps))])):
        return xa_air_opt_lv_other_inv_p(tail(hps), al_wrap((k + 1)), pidx, ok_idxs, lp, fx)
    else:
        return None

# True when integer `x` appears in list `xs`.
def xa_air_opt_lv_mem_i64_p(x: int, xs):
    if (xs is None):
        return None
    elif al_num_eq(x, head(xs)):
        return True
    else:
        return xa_air_opt_lv_mem_i64_p(x, tail(xs))

# Replaces element at index `idx` of list `xs` with `val`.
def xa_air_opt_lv_set_nth(xs, idx: int, val, k: int, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_air_opt_lv_set_nth(tail(xs), idx, val, al_wrap((k + 1)), cons((val if al_num_eq(k, idx) else head(xs)), acc))

# True when `op` is a pure integer/unsigned comparison producing `b1`.
def xa_air_opt_lv_cmp_op_p(op):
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

# True when a block contains no calls, allocs, stores, or region/sync ops (pure reads/ALU/comparisons only).
def xa_air_opt_lv_pure_blk_p(blk):
    return xa_air_opt_lv_pure_insts_p(xa_air_blk_insts(blk), 0, al_len(xa_air_blk_insts(blk)))

# Tail-recursive instruction scan for xa-air-opt-lv-pure-blk-p.
def xa_air_opt_lv_pure_insts_p(insts, i: int, n: int):
    if (i >= n):
        return True
    else:
        op = xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i)))
        if (al_eq(xa_air_opt_licm_op_class(op), sym("pure")) or
            al_truthy(xa_air_opt_lv_cmp_op_p(op)) or
            al_equal(op, "l.load") or
            al_equal(op, "l.loadx") or
            al_equal(op, "l.mul.ovf")):
            return xa_air_opt_lv_pure_insts_p(insts, al_wrap((i + 1)), n)
        else:
            return None

# True when every non-cold block in `bids` is pure (no calls, allocs, stores, or region/sync ops).
def xa_air_opt_lv_noncold_pure_p(bids, blocks):
    if (bids is None):
        return True
    else:
        blk = al_vec_ref(blocks, head(bids))
        if (al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(blk), "cold")) or
            al_truthy(xa_air_opt_lv_pure_blk_p(blk))):
            return xa_air_opt_lv_noncold_pure_p(tail(bids), blocks)
        else:
            return None

# Counts `l.loadx` and `l.storex` instructions in `blk`: returns `(nloads . nstores)`.
def xa_air_opt_lv_mem_counts(insts, i: int, n: int, nl: int, ns: int):
    if (i >= n):
        return cons(nl, ns)
    else:
        op = xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i)))
        return xa_air_opt_lv_mem_counts(insts, al_wrap((i + 1)), n, (al_wrap((nl + 1)) if al_equal(op, "l.loadx") else nl), (al_wrap((ns + 1)) if al_equal(op, "l.storex") else ns))

# Builds the common vector loop header block `vhdr`: params copied from `H` (plus `extra-ps`), tests `X <= lim_v`,
# branches to `vbody` or `exit-ref`. Returns `(vhdr-blk vhdr-name h-vars extra-vars xv taken)`.
def xa_air_opt_lv_mk_vhdr(lp, iv, fx, lim_v, extra_ps, vbody_name, exit_ref_fn, taken):
    hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]))
    vn = xa_air_opt_loop_fresh_blk(lp[5], "_vec", 0, fx[1], taken)
    r = xa_air_opt_loop_name_vals(hps, fx, {}, map_put(taken, vn, True))
    vps = xa_air_opt_loop_ren_params(hps, head(r), None)
    hvars = xa_air_opt_loop_param_vars(vps, None)
    evars = xa_air_opt_loop_param_vars(extra_ps, None)
    ms0 = xa_air_opt_loop_ms(tail(r))
    ivop = nth(iv[0], hvars)
    xv = (
        xa_air_opt_loop_emit(ms0, "lv_vx", "i64", "l.val.bits", [ivop], fx)
        if al_truthy(iv[2])
        else cons(ivop, ms0)
    )
    cv = xa_air_opt_loop_emit(tail(xv), "lv_vc", "b1", "l.le", [head(xv), lim_v], fx)
    eref = (
        [sym("blk-ref"), exit_ref_fn, append(hvars, evars)]
        if stringp(exit_ref_fn)
        else [sym("blk-ref"), lp[5], hvars]
    )
    term = xa_air_mk_term("br", [head(cv), [sym("blk-ref"), vbody_name, None], eref], None, None)
    blk = xa_air_mk_blk(
        -1,
        vn,
        append(vps, extra_ps),
        xa_air_list_to_vec(reverse(tail(cv)[0])),
        term,
        ["loop-header"]
    )
    return [blk, vn, hvars, evars, head(xv), tail(cv)[1]]

# Emits the common vector preheader range checks (`b0 >= 0`, `lim_v = L - W*step`, `lim_v < L`, `b0 <= lim_v`,
# `L + step > L`, and `u_hi = untag(L - 1)`): returns `#(conds lim_v ml uhi ms)` or nil.
def xa_air_opt_lv_pre_range(lp, iv, fx, dk, w: int):
    am = dk[2]
    pval = iv[2]
    step = iv[5]
    wstep = al_wrap((w * step))
    b0 = xa_air_opt_loop_b0(iv, dk, xa_air_opt_loop_ms(dk[3]), fx)
    ml = xa_air_opt_loop_mat(iv[4], lp, fx, am, tail(b0), 0)
    if (ml is None):
        return None
    else:
        c1 = xa_air_opt_loop_emit(tail(ml), "lv_nn", "b1", "l.ge", [head(b0), [sym("imm-i"), 0]], fx)
        limv = xa_air_opt_loop_emit(tail(c1), "lv_vl", "i64", "l.sub", [head(ml), [sym("imm-i"), wstep]], fx)
        c2 = xa_air_opt_loop_emit(tail(limv), "lv_vw", "b1", "l.lt", [head(limv), head(ml)], fx)
        c3 = xa_air_opt_loop_emit(tail(c2), "lv_vt", "b1", "l.le", [head(b0), head(limv)], fx)
        lc = xa_air_opt_loop_emit(tail(c3), "lv_lc", "i64", "l.add", [head(ml), [sym("imm-i"), step]], fx)
        c4 = xa_air_opt_loop_emit(tail(lc), "lv_nw", "b1", "l.gt", [head(lc), head(ml)], fx)
        lm1 = xa_air_opt_loop_emit(tail(c4), "lv_m1", "i64", "l.sub", [head(ml), [sym("imm-i"), 1]], fx)
        uhi = (
            xa_air_opt_loop_emit(tail(lm1), "lv_uh", "i64", "l.sar", [head(lm1), [sym("imm-i"), 3]], fx)
            if al_truthy(pval)
            else lm1
        )
        return [[head(c1), head(c2), head(c3), head(c4)], head(limv), head(ml), head(uhi), tail(uhi)]

# Emits a bounds check `uhi < len(v)` for vector/string `v` (length offset `loff`: 3 for pvec, 6 for string):
# returns `(cond . state)`.
def xa_air_opt_lv_chk_len(v, loff: int, uhi, ms, fx):
    ln = xa_air_opt_loop_emit(
        ms,
        "lv_ln",
        "i64",
        "l.load",
        [[sym("imm-type"), "i64"], v, [sym("imm-i"), loff]],
        fx
    )
    return xa_air_opt_loop_emit(tail(ln), "lv_bl", "b1", "l.lt", [uhi, head(ln)], fx)

# Emits the vector IV advance `i_v + w*step` (re-tagged if `pval`): returns `(iv-next . state)`.
def xa_air_opt_lv_step_iv(xv, iv, w: int, ms, fx):
    xn = xa_air_opt_loop_emit(ms, "lv_vn", "i64", "l.add", [xv, [sym("imm-i"), al_wrap((w * iv[5]))]], fx)
    if al_truthy(iv[2]):
        return xa_air_opt_loop_emit(tail(xn), "lv_vf", "val", "l.fix.word", [head(xn)], fx)
    else:
        return xn

# Matches an accumulator increment block `iblk`: computes `acc + step` (8 for tagged `val`, 1 for `i64`) and jumps
# to `jname` with that single result. Returns `acc-val-p` (t or nil) or 'no.
def xa_air_opt_lv_beq_inc_p(iblk, jname, acc_nm, acc_val, fx):
    term = xa_air_blk_term(iblk)
    args = (None if (term is None) else xa_air_term_args(term))
    if (not (al_truthy(xa_air_opt_lv_pure_blk_p(iblk)) and
        (not (term is None)) and
        al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "jump") and
        al_num_eq(xa_list_len(args), 1) and
        al_equal(nth(1, head(args)), jname) and
        al_num_eq(xa_list_len(nth(2, head(args))), 1))):
        return None
    else:
        v = head(nth(2, head(args)))
        st = xa_air_opt_loop_plain_step(v, acc_nm, acc_val, fx)
        return al_equal(st, (8 if al_truthy(acc_val) else 1))

# Recognizes a 16-wide byte-equal-count loop: returns `#(src tgt tagged-cmp off loff acc-idx acc-val)` or nil.
def xa_air_opt_lv_match_beq(lp, iv, fx):
    blocks = fx[0]
    blkidx = fx[1]
    bids = lp[2]
    tbid = blkidx.get(nth(1, iv[6]))
    tblk = (al_vec_ref(blocks, tbid) if numberp(tbid) else None)
    tterm = (None if (tblk is None) else xa_air_blk_term(tblk))
    targs = (None if (tterm is None) else xa_air_term_args(tterm))
    if (not (al_num_eq(xa_list_len(bids), 4) and
        (not (tblk is None)) and
        al_truthy(xa_air_opt_lv_pure_blk_p(tblk)) and
        al_equal(xa_air_opt_lv_mem_counts(xa_air_blk_insts(tblk), 0, al_len(xa_air_blk_insts(tblk)), 0, 0), cons(1, 0)) and
        (not (tterm is None)) and
        al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tterm)), "br") and
        al_num_eq(xa_list_len(targs), 3) and
        al_equal(xa_air_opt_loop_def_op(nth(0, targs), fx), "l.eq"))):
        return None
    else:
        eqa = xa_air_opt_loop_def_args(nth(0, targs), fx)
        b0 = xa_air_opt_lv_byte_op(nth(0, eqa), "u8-vec", 11, lp, iv, fx)
        b1 = (xa_air_opt_lv_byte_op(nth(0, eqa), "string", 14, lp, iv, fx) if (b0 is None) else None)
        b2 = (
            xa_air_opt_lv_byte_op(nth(1, eqa), "u8-vec", 11, lp, iv, fx)
            if ((b0 is None) and (b1 is None))
            else None
        )
        b3 = (
            xa_air_opt_lv_byte_op(nth(1, eqa), "string", 14, lp, iv, fx)
            if ((b0 is None) and (b1 is None) and (b2 is None))
            else None
        )
        bt = (b0 if (not (b0 is None)) else (b1 if (not (b1 is None)) else (b2 if (not (b2 is None)) else b3)))
        str_p = (al_bool((not (b1 is None))) or al_bool((not (b3 is None))))
        tgt = (nth(1, eqa) if ((not (b0 is None)) or (not (b1 is None))) else nth(0, eqa))
        inm = nth(1, nth(1, targs))
        jnm = nth(1, nth(2, targs))
        jargs = nth(2, nth(2, targs))
        ibid = blkidx.get(inm)
        jbid = blkidx.get(jnm)
        jblk = (al_vec_ref(blocks, jbid) if numberp(jbid) else None)
        jps = (None if (jblk is None) else xa_air_blk_params(jblk))
        hps = xa_air_blk_params(al_vec_ref(blocks, lp[0]))
        if (not ((not (bt is None)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(tgt, lp, fx)) and
            numberp(ibid) and
            numberp(jbid) and
            al_num_eq(jbid, lp[3]) and
            al_num_eq(xa_list_len(jps), 1) and
            al_num_eq(al_len(xa_air_blk_insts(jblk)), 0) and
            al_num_eq(xa_list_len(jargs), 1) and
            al_truthy(xa_air_opt_licm_var_p(head(jargs))))):
            return None
        else:
            anm = nth(1, head(jargs))
            aidx = xa_air_opt_loop_param_idx(hps, anm, 0)
            aty = (nth(1, nth(aidx, hps)) if (aidx >= 0) else None)
            aval = al_equal(aty, "val")
            if ((aidx >= 0) and
                (not al_num_eq(aidx, iv[0])) and
                (al_equal(aty, "i64") or
                    (al_truthy(aval) and al_truthy(xa_air_opt_loop_fix_param_p(anm, lp, fx)))) and
                al_equal(nth(aidx, lp[6]), [sym("var"), nth(0, head(jps))]) and
                al_truthy(xa_air_opt_lv_other_inv_p(hps, 0, iv[0], [aidx], lp, fx)) and
                al_truthy(xa_air_opt_lv_beq_inc_p(al_vec_ref(blocks, ibid), jnm, anm, aval, fx))):
                return [
                    head(bt),
                    tgt,
                    tail(bt),
                    (14 if al_truthy(str_p) else 11),
                    (6 if al_truthy(str_p) else 3),
                    aidx,
                    aval
                ]
            else:
                return None

# Emits the 16-wide `v16i8` byte-equal-count loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil.
def xa_air_opt_lv_emit_beq(fn, fx, lp, iv, spec):
    dk = xa_air_opt_loop_disp(lp, fx, {})
    am = dk[2]
    pr = xa_air_opt_lv_pre_range(lp, iv, fx, dk, 16)
    msrc = (None if (pr is None) else xa_air_opt_loop_mat(spec[0], lp, fx, am, pr[4], 0))
    mtgt = (None if (msrc is None) else xa_air_opt_loop_mat(spec[1], lp, fx, am, tail(msrc), 0))
    if (mtgt is None):
        return None
    else:
        tlow = (
            xa_air_opt_loop_emit(tail(mtgt), "lv_tl", "i64", "l.and", [head(mtgt), [sym("imm-i"), 7]], fx)
            if al_truthy(spec[2])
            else cons(None, tail(mtgt))
        )
        ctag = (
            xa_air_opt_loop_emit(tail(tlow), "lv_tf", "b1", "l.eq", [head(tlow), [sym("imm-i"), 0]], fx)
            if al_truthy(spec[2])
            else cons(None, tail(tlow))
        )
        tgu = (
            xa_air_opt_loop_emit(tail(ctag), "lv_tu", "i64", "l.sar", [head(mtgt), [sym("imm-i"), 3]], fx)
            if al_truthy(spec[2])
            else mtgt
        )
        ct = xa_air_opt_loop_emit(tail(tgu), "lv_tb", "b1", "l.ult", [head(tgu), [sym("imm-i"), 256]], fx)
        cl = xa_air_opt_lv_chk_len(head(msrc), spec[4], pr[3], tail(ct), fx)
        vt = xa_air_opt_loop_emit(
            tail(cl),
            "lv_vt",
            [sym("vec"), "i8", 16],
            "v.broadcast",
            [[sym("imm-type"), [sym("vec"), "i8", 16]], head(tgu)],
            fx
        )
        cs0 = cons(head(ct), cons(head(cl), pr[0]))
        cs = (cons(head(ctag), cs0) if al_truthy(spec[2]) else cs0)
        all = xa_air_opt_loop_all(cs, tail(vt), fx)
        vb_nm = xa_air_opt_loop_fresh_blk(lp[5], "_vb", 0, fx[1], tail(all)[1])
        vh = xa_air_opt_lv_mk_vhdr(lp, iv, fx, pr[1], None, vb_nm, None, map_put(tail(all)[1], vb_nm, True))
        vbody = xa_air_opt_lv_beq_body(vb_nm, nth(1, vh), nth(2, vh), nth(4, vh), head(msrc), head(vt), iv, spec, fx, nth(5, vh))
        dps = xa_air_opt_loop_param_vars(dk[1], None)
        dterm = xa_air_mk_term(
            "br",
            [head(all), [sym("blk-ref"), nth(1, vh), dps], [sym("blk-ref"), lp[5], dps]],
            None,
            None
        )
        dblk = xa_air_opt_loop_disp_blk(dk, tail(all), dterm)
        return cons(xa_air_opt_loop_assemble(fn, fx, lp, {}, [dblk, nth(0, vh), vbody], dk[0]), nth(1, vh))

# Builds the 16-wide `v16i8` loop body block for byte-equal-count.
def xa_air_opt_lv_beq_body(vb_nm, vh_nm, hvars, xv, msrc, vt, iv, spec, fx, taken):
    ms0 = xa_air_opt_loop_ms(taken)
    u = (
        xa_air_opt_loop_emit(ms0, "lv_vu", "i64", "l.sar", [xv, [sym("imm-i"), 3]], fx)
        if al_truthy(iv[2])
        else cons(xv, ms0)
    )
    off = xa_air_opt_loop_emit(tail(u), "lv_vo", "i64", "l.add", [head(u), [sym("imm-i"), spec[3]]], fx)
    ld = xa_air_opt_loop_emit(
        tail(off),
        "lv_vl",
        [sym("vec"), "i8", 16],
        "v.load",
        [[sym("imm-type"), [sym("vec"), "i8", 16]], msrc, head(off)],
        fx
    )
    eq = xa_air_opt_loop_emit(tail(ld), "lv_ve", [sym("vec"), "i8", 16], "v.cmpeq", [head(ld), vt], fx)
    mk = xa_air_opt_loop_emit(
        tail(eq),
        "lv_vm",
        "i64",
        "v.movemask",
        [[sym("imm-type"), [sym("vec"), "i8", 16]], head(eq)],
        fx
    )
    pc = xa_air_opt_loop_emit(tail(mk), "lv_vp", "i64", "l.popcnt", [head(mk)], fx)
    aidx = spec[5]
    av = nth(aidx, hvars)
    an = (
        (
            lambda p8:
                (
                    lambda ab:
                        (
                            lambda as_:
                                xa_air_opt_loop_emit(tail(as_), "lv_af", "val", "l.fix.word", [head(as_)], fx)
                        )(xa_air_opt_loop_emit(tail(ab), "lv_as", "i64", "l.add", [head(ab), head(p8)], fx))
                )(xa_air_opt_loop_emit(tail(p8), "lv_ab", "i64", "l.val.bits", [av], fx))
        )(xa_air_opt_loop_emit(tail(pc), "lv_p8", "i64", "l.shl", [head(pc), [sym("imm-i"), 3]], fx))
        if al_truthy(spec[6])
        else xa_air_opt_loop_emit(tail(pc), "lv_as", "i64", "l.add", [av, head(pc)], fx)
    )
    in_ = xa_air_opt_lv_step_iv(xv, iv, 16, tail(an), fx)
    args1 = xa_air_opt_lv_set_nth(hvars, iv[0], head(in_), 0, None)
    args2 = xa_air_opt_lv_set_nth(args1, aidx, head(an), 0, None)
    return xa_air_mk_blk(
        -1,
        vb_nm,
        None,
        xa_air_list_to_vec(reverse(tail(in_)[0])),
        xa_air_opt_loop_jump([sym("blk-ref"), vh_nm, args2]),
        None
    )

# Maps scalar `i64` reduction op to its SIMD vector op, or nil.
def xa_air_opt_lv_red_vop(op):
    if al_equal(op, "l.add"):
        return "v.add"
    elif al_equal(op, "l.xor"):
        return "v.xor"
    elif al_equal(op, "l.and"):
        return "v.and"
    elif al_equal(op, "l.or"):
        return "v.or"
    else:
        return None

# Matches `acc OP elem` (or `elem OP acc`) for a direct reduction where `elem` is either `ld` (`i64`) or
# `(l.shl ld 3)` (tagged `val`): returns `(rop src acc-idx acc-val)` or nil.
def xa_air_opt_lv_match_red_direct(lp, iv, fx):
    blocks = fx[0]
    bids = lp[2]
    tbid = fx[1].get(nth(1, iv[6]))
    tblk = (al_vec_ref(blocks, tbid) if numberp(tbid) else None)
    hps = xa_air_blk_params(al_vec_ref(blocks, lp[0]))
    if (not (al_num_eq(xa_list_len(bids), 2) and
        numberp(tbid) and
        al_num_eq(tbid, lp[3]) and
        al_truthy(xa_air_opt_lv_pure_blk_p(tblk)) and
        al_equal(xa_air_opt_lv_mem_counts(xa_air_blk_insts(tblk), 0, al_len(xa_air_blk_insts(tblk)), 0, 0), cons(1, 0)))):
        return None
    else:
        return xa_air_opt_lv_find_red_param(hps, 0, lp, iv, fx, None)

# Finds the unique non-IV varying header parameter that reduces an `i64-vec` load via `add`/`xor`/`and`/`or`.
def xa_air_opt_lv_find_red_param(hps, k: int, lp, iv, fx, chk61_src):
    if (hps is None):
        return None
    else:
        p = head(hps)
        pn = nth(0, p)
        pty = nth(1, p)
        la = nth(k, lp[6])
        if (al_num_eq(k, iv[0]) or al_equal(la, [sym("var"), pn])):
            return xa_air_opt_lv_find_red_param(tail(hps), al_wrap((k + 1)), lp, iv, fx, chk61_src)
        else:
            aval = al_equal(pty, "val")
            w = (head(xa_air_opt_loop_def_args(la, fx)) if (al_truthy(aval) and al_equal(xa_air_opt_loop_def_op(la, fx), "l.fix.word")) else (la if al_equal(pty, "i64") else None))
            rop = (None if (w is None) else xa_air_opt_loop_def_op(w, fx))
            wa = (None if (rop is None) else xa_air_opt_loop_def_args(w, fx))
            hps0 = xa_air_blk_params(al_vec_ref(fx[0], lp[0]))
            if (not ((not (xa_air_opt_lv_red_vop(rop) is None)) and
                al_num_eq(xa_list_len(wa), 2) and
                ((not al_truthy(aval)) or al_truthy(xa_air_opt_loop_fix_param_p(pn, lp, fx))) and
                al_truthy(xa_air_opt_lv_other_inv_p(hps0, 0, iv[0], [k], lp, fx)))):
                return None
            else:
                a0 = nth(0, wa)
                a1 = nth(1, wa)
                o0 = xa_air_opt_loop_x_p(a0, pn, aval, fx)
                o1 = xa_air_opt_loop_x_p(a1, pn, aval, fx)
                eop = (a1 if al_truthy(o0) else (a0 if al_truthy(o1) else None))
                if (eop is None):
                    return None
                elif (not (chk61_src is None)):
                    if (al_truthy(aval) and al_equal(eop, nth(1, chk61_src))):
                        return [nth(0, chk61_src), rop, k, aval, True]
                    else:
                        return None
                else:
                    el = (
                        (
                            nth(0, xa_air_opt_loop_def_args(eop, fx))
                            if (al_equal(xa_air_opt_loop_def_op(eop, fx), "l.shl") and
                                al_equal(nth(1, xa_air_opt_loop_def_args(eop, fx)), [sym("imm-i"), 3]))
                            else None
                        )
                        if al_truthy(aval)
                        else eop
                    )
                    src = (None if (el is None) else xa_air_opt_lv_loadx_op(el, "i64", 8, 11, "i64-vec", lp, iv, fx))
                    if (src is None):
                        return None
                    else:
                        return [src, rop, k, aval, None]

# True when `cond-op` is `(l.eq (l.and rvar 7) 0)` (fixnum low-tag check).
def xa_air_opt_lv_fix_tag_cond_p(cond_op, rvar, fx):
    if (not al_equal(xa_air_opt_loop_def_op(cond_op, fx), "l.eq")):
        return None
    else:
        ea = xa_air_opt_loop_def_args(cond_op, fx)
        m = (nth(0, ea) if al_equal(nth(1, ea), [sym("imm-i"), 0]) else (nth(1, ea) if al_equal(nth(0, ea), [sym("imm-i"), 0]) else None))
        ma = (
            xa_air_opt_loop_def_args(m, fx)
            if ((not (m is None)) and al_equal(xa_air_opt_loop_def_op(m, fx), "l.and"))
            else None
        )
        return (
            al_bool((not (ma is None))) and
            (
                (al_equal(nth(0, ma), rvar) and al_equal(nth(1, ma), [sym("imm-i"), 7])) or
                (al_equal(nth(1, ma), rvar) and al_equal(nth(0, ma), [sym("imm-i"), 7]))
            )
        )

# Parses the 61-bit fixnum range branch `targs` of an `i64-vec-ref` load block: either the `l.mul.ovf ld 8` form
# (`(br ov cold ok)`) or the `l.eq (l.sar (l.shl ld 3) 3) ld` form (`(br ok ok cold)`). Returns `(src sh-op okb slb)`
# or nil.
def xa_air_opt_lv_chk61_branch(targs, lp, iv, fx):
    blkidx = fx[1]
    c = nth(0, targs)
    cop = xa_air_opt_loop_def_op(c, fx)
    if al_equal(cop, "l.mul.ovf"):
        cins = xa_air_opt_loop_def(nth(1, c), fx)
        ca = (None if (cins is None) else xa_air_inst_args(cins))
        ds = (None if (cins is None) else xa_air_inst_dsts(cins))
        ld_op = (
            nth(0, ca)
            if (al_num_eq(xa_list_len(ca), 2) and
                al_num_eq(xa_list_len(ds), 2) and
                al_equal(nth(0, nth(1, ds)), nth(1, c)) and
                al_equal(xa_air_opt_loop_imm(nth(1, ca)), 8))
            else None
        )
        src = (
            None
            if (ld_op is None)
            else xa_air_opt_lv_loadx_op(ld_op, "i64", 8, 11, "i64-vec", lp, iv, fx)
        )
        if (src is None):
            return None
        else:
            return [
                src,
                [sym("var"), nth(0, nth(0, ds))],
                blkidx.get(nth(1, nth(2, targs))),
                blkidx.get(nth(1, nth(1, targs)))
            ]
    elif al_equal(cop, "l.eq"):
        eqa = xa_air_opt_loop_def_args(c, fx)
        sar_op = nth(0, eqa)
        ld_op = nth(1, eqa)
        sh_op = (
            nth(0, xa_air_opt_loop_def_args(sar_op, fx))
            if (al_equal(xa_air_opt_loop_def_op(sar_op, fx), "l.sar") and
                al_equal(nth(1, xa_air_opt_loop_def_args(sar_op, fx)), [sym("imm-i"), 3]))
            else None
        )
        src = (
            xa_air_opt_lv_loadx_op(ld_op, "i64", 8, 11, "i64-vec", lp, iv, fx)
            if ((not (sh_op is None)) and
                al_equal(xa_air_opt_loop_def_op(sh_op, fx), "l.shl") and
                al_equal(nth(1, xa_air_opt_loop_def_args(sh_op, fx)), [sym("imm-i"), 3]) and
                al_equal(nth(0, xa_air_opt_loop_def_args(sh_op, fx)), ld_op))
            else None
        )
        if (src is None):
            return None
        else:
            return [src, sh_op, blkidx.get(nth(1, nth(1, targs))), blkidx.get(nth(1, nth(2, targs)))]
    else:
        return None

# Recognizes a user-level `i64-vec-ref` reduction with the 61-bit fixnum check (`lb_3`/`lb_0`/`lb_1`/`lb_4`/`lb_5`):
# returns `#(src rop acc-idx t t)` or nil.
def xa_air_opt_lv_match_red_chk61(lp, iv, fx):
    blocks = fx[0]
    blkidx = fx[1]
    tbid = blkidx.get(nth(1, iv[6]))
    tblk = (al_vec_ref(blocks, tbid) if numberp(tbid) else None)
    tterm = (None if (tblk is None) else xa_air_blk_term(tblk))
    targs = (None if (tterm is None) else xa_air_term_args(tterm))
    br61 = (
        xa_air_opt_lv_chk61_branch(targs, lp, iv, fx)
        if (al_num_eq(xa_list_len(lp[2]), 6) and
            (not (tblk is None)) and
            al_truthy(xa_air_opt_lv_noncold_pure_p(lp[2], blocks)) and
            al_equal(xa_air_opt_lv_mem_counts(xa_air_blk_insts(tblk), 0, al_len(xa_air_blk_insts(tblk)), 0, 0), cons(1, 0)) and
            (not (tterm is None)) and
            al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tterm)), "br"))
        else None
    )
    if (br61 is None):
        return None
    else:
        src = nth(0, br61)
        sh_op = nth(1, br61)
        okb = nth(2, br61)
        slb = nth(3, br61)
        lbid = lp[3]
        lblk = al_vec_ref(blocks, lbid)
        if (not ((not (src is None)) and
            numberp(okb) and
            numberp(slb) and
            al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(blocks, slb)), "cold")))):
            return None
        else:
            okt = xa_air_blk_term(al_vec_ref(blocks, okb))
            ok_ref = (
                head(xa_air_term_args(okt))
                if ((not (okt is None)) and
                    al_equal(xa_air_opt_licm_opstr(xa_air_term_op(okt)), "jump") and
                    al_num_eq(xa_list_len(xa_air_term_args(okt)), 1))
                else None
            )
            ok_arg = (
                head(nth(2, ok_ref))
                if ((not (ok_ref is None)) and al_num_eq(xa_list_len(nth(2, ok_ref)), 1))
                else None
            )
            ok_box_p = (
                al_bool((not (ok_arg is None))) and
                (
                    al_equal(xa_air_opt_loop_def_op(ok_arg, fx), "l.fix.word") and
                    al_equal(xa_air_opt_loop_def_args(ok_arg, fx), [sh_op])
                )
            )
            jbid = (blkidx.get(nth(1, ok_ref)) if al_truthy(ok_box_p) else None)
            jblk = (al_vec_ref(blocks, jbid) if numberp(jbid) else None)
            jps = (None if (jblk is None) else xa_air_blk_params(jblk))
            jterm = (None if (jblk is None) else xa_air_blk_term(jblk))
            jargs = (None if (jterm is None) else xa_air_term_args(jterm))
            if (not ((not (jblk is None)) and
                al_num_eq(xa_list_len(jps), 1) and
                (not (jterm is None)) and
                al_equal(xa_air_opt_licm_opstr(xa_air_term_op(jterm)), "br") and
                al_equal(nth(1, nth(1, jargs)), xa_air_blk_name(lblk)) and
                al_truthy(xa_air_opt_lv_trap_blk_p(blkidx.get(nth(1, nth(2, jargs))), blocks)))):
                return None
            else:
                rvar = xa_air_opt_lv_find_val_bits(xa_air_blk_insts(jblk), 0, al_len(xa_air_blk_insts(jblk)), nth(0, head(jps)))
                if ((rvar is None) or (not al_truthy(xa_air_opt_lv_fix_tag_cond_p(nth(0, jargs), rvar, fx)))):
                    return None
                else:
                    return xa_air_opt_lv_find_red_param(xa_air_blk_params(al_vec_ref(blocks, lp[0])), 0, lp, iv, fx, [src, rvar])

# True when block id `bid` is a cold trap block (single `trap` terminator, no instructions).
def xa_air_opt_lv_trap_blk_p(bid, blocks):
    if (not numberp(bid)):
        return None
    else:
        blk = al_vec_ref(blocks, bid)
        term = xa_air_blk_term(blk)
        return (
            al_bool(al_num_eq(al_len(xa_air_blk_insts(blk)), 0)) and
            (
                al_bool((not (term is None))) and
                al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "trap")
            )
        )

# Finds `(l.val.bits vn)` in `insts[i..n)` and returns its `(var dst)` operand, or nil.
def xa_air_opt_lv_find_val_bits(insts, i: int, n: int, vn):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(insts, i)
        if (al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "l.val.bits") and
            al_equal(head(xa_air_inst_args(ins)), [sym("var"), vn])):
            return [sym("var"), nth(0, head(xa_air_inst_dsts(ins)))]
        else:
            return xa_air_opt_lv_find_val_bits(insts, al_wrap((i + 1)), n, vn)

# Emits the 2-wide `v2i64` integer reduction loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil.
def xa_air_opt_lv_emit_i64_red(fn, fx, lp, iv, spec):
    dk = xa_air_opt_loop_disp(lp, fx, {})
    am = dk[2]
    pr = xa_air_opt_lv_pre_range(lp, iv, fx, dk, 2)
    msrc = (None if (pr is None) else xa_air_opt_loop_mat(spec[0], lp, fx, am, pr[4], 0))
    if (msrc is None):
        return None
    else:
        cl = xa_air_opt_lv_chk_len(head(msrc), 3, pr[3], tail(msrc), fx)
        rop = spec[1]
        chk61 = spec[4]
        idv = (-1 if al_equal(rop, "l.and") else 0)
        vid = xa_air_opt_loop_emit(
            tail(cl),
            "lv_vi",
            [sym("vec"), "i64", 2],
            "v.broadcast",
            [[sym("imm-type"), [sym("vec"), "i64", 2]], [sym("imm-i"), idv]],
            fx
        )
        vb = (
            xa_air_opt_loop_emit(
                tail(vid),
                "lv_vb",
                [sym("vec"), "i64", 2],
                "v.broadcast",
                [[sym("imm-type"), [sym("vec"), "i64", 2]], [sym("imm-i"), 1152921504606846976]],
                fx
            )
            if al_truthy(chk61)
            else cons(None, tail(vid))
        )
        vz = (
            xa_air_opt_loop_emit(
                tail(vb),
                "lv_vz",
                [sym("vec"), "i64", 2],
                "v.broadcast",
                [[sym("imm-type"), [sym("vec"), "i64", 2]], [sym("imm-i"), 0]],
                fx
            )
            if al_truthy(chk61)
            else cons(None, tail(vb))
        )
        all = xa_air_opt_loop_all(cons(head(cl), pr[0]), tail(vz), fx)
        tk0 = tail(all)[1]
        vb_nm = xa_air_opt_loop_fresh_blk(lp[5], "_vb", 0, fx[1], tk0)
        ve_nm = xa_air_opt_loop_fresh_blk(lp[5], "_ve", 0, fx[1], map_put(tk0, vb_nm, True))
        va_nm = xa_air_opt_licm_fresh("lv_va", "_", 0, fx[2], map_put(map_put(tk0, vb_nm, True), ve_nm, True))
        vo_nm = (
            xa_air_opt_licm_fresh(
                "lv_vo",
                "_",
                0,
                fx[2],
                map_put(map_put(map_put(tk0, vb_nm, True), ve_nm, True), va_nm, True)
            )
            if al_truthy(chk61)
            else None
        )
        eps = (
            [[va_nm, [sym("vec"), "i64", 2]], [vo_nm, [sym("vec"), "i64", 2]]]
            if al_truthy(chk61)
            else [[va_nm, [sym("vec"), "i64", 2]]]
        )
        tk1 = (
            map_put(map_put(map_put(map_put(tk0, vb_nm, True), ve_nm, True), va_nm, True), vo_nm, True)
            if al_truthy(chk61)
            else map_put(map_put(map_put(tk0, vb_nm, True), ve_nm, True), va_nm, True)
        )
        vh = xa_air_opt_lv_mk_vhdr(lp, iv, fx, pr[1], eps, vb_nm, ve_nm, tk1)
        vbody = xa_air_opt_lv_i64_red_body(vb_nm, nth(1, vh), nth(2, vh), nth(3, vh), nth(4, vh), head(msrc), head(vb), iv, spec, fx, nth(5, vh))
        dps = xa_air_opt_loop_param_vars(dk[1], None)
        vexit = xa_air_opt_lv_i64_red_exit(ve_nm, lp, nth(2, vh), nth(3, vh), dps, iv, spec, fx, tail(vbody))
        init_e = ([head(vid), head(vz)] if al_truthy(chk61) else [head(vid)])
        dterm = xa_air_mk_term(
            "br",
            [head(all), [sym("blk-ref"), nth(1, vh), append(dps, init_e)], [sym("blk-ref"), lp[5], dps]],
            None,
            None
        )
        dblk = xa_air_opt_loop_disp_blk(dk, tail(all), dterm)
        return cons(
            xa_air_opt_loop_assemble(fn, fx, lp, {}, [dblk, nth(0, vh), head(vbody), vexit], dk[0]),
            nth(1, vh)
        )

# Builds the 2-wide `v2i64` loop body block for `i64-vec` reduction: returns `(blk . taken)`.
def xa_air_opt_lv_i64_red_body(vb_nm, vh_nm, hvars, evars, xv, msrc, vbias, iv, spec, fx, taken):
    ms0 = xa_air_opt_loop_ms(taken)
    boff = (
        xa_air_opt_loop_emit(ms0, "lv_of", "i64", "l.add", [xv, [sym("imm-i"), 11]], fx)
        if al_truthy(iv[2])
        else (
            lambda sh:
                xa_air_opt_loop_emit(tail(sh), "lv_of", "i64", "l.add", [head(sh), [sym("imm-i"), 11]], fx)
        )(xa_air_opt_loop_emit(ms0, "lv_sh", "i64", "l.shl", [xv, [sym("imm-i"), 3]], fx))
    )
    ld = xa_air_opt_loop_emit(
        tail(boff),
        "lv_ld",
        [sym("vec"), "i64", 2],
        "v.load",
        [[sym("imm-type"), [sym("vec"), "i64", 2]], msrc, head(boff)],
        fx
    )
    vop = xa_air_opt_lv_red_vop(spec[1])
    va2 = xa_air_opt_loop_emit(tail(ld), "lv_va", [sym("vec"), "i64", 2], vop, [nth(0, evars), head(ld)], fx)
    vo2 = (
        (
            lambda bt:
                xa_air_opt_loop_emit(
                    tail(bt),
                    "lv_vo",
                    [sym("vec"), "i64", 2],
                    "v.or",
                    [nth(1, evars), head(bt)],
                    fx
                )
        )(xa_air_opt_loop_emit(tail(va2), "lv_bt", [sym("vec"), "i64", 2], "v.add", [head(ld), vbias], fx))
        if al_truthy(spec[4])
        else cons(None, tail(va2))
    )
    in_ = xa_air_opt_lv_step_iv(xv, iv, 2, tail(vo2), fx)
    args1 = xa_air_opt_lv_set_nth(hvars, iv[0], head(in_), 0, None)
    eargs = ([head(va2), head(vo2)] if al_truthy(spec[4]) else [head(va2)])
    blk = xa_air_mk_blk(
        -1,
        vb_nm,
        None,
        xa_air_list_to_vec(reverse(tail(in_)[0])),
        xa_air_opt_loop_jump([sym("blk-ref"), vh_nm, append(args1, eargs)]),
        None
    )
    return cons(blk, tail(in_)[1])

# Builds the `v2i64` horizontal reduction + optional 61-bit trap-check exit block jumping to scalar `H`.
def xa_air_opt_lv_i64_red_exit(ve_nm, lp, hvars, evars, dps, iv, spec, fx, taken):
    hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]))
    r = xa_air_opt_loop_name_vals(hps, fx, {}, taken)
    eps0 = xa_air_opt_loop_ren_params(hps, head(r), None)
    hvs = xa_air_opt_loop_param_vars(eps0, None)
    va_n = xa_air_opt_licm_fresh("lv_ea", "_", 0, fx[2], tail(r))
    tk1 = map_put(tail(r), va_n, True)
    vo_n = (xa_air_opt_licm_fresh("lv_eo", "_", 0, fx[2], tk1) if al_truthy(spec[4]) else None)
    tk2 = (map_put(tk1, vo_n, True) if al_truthy(spec[4]) else tk1)
    epx = (
        [[va_n, [sym("vec"), "i64", 2]], [vo_n, [sym("vec"), "i64", 2]]]
        if al_truthy(spec[4])
        else [[va_n, [sym("vec"), "i64", 2]]]
    )
    ms0 = xa_air_opt_loop_ms(tk2)
    rop = spec[1]
    e0 = xa_air_opt_loop_emit(
        ms0,
        "lv_e0",
        "i64",
        "v.extract",
        [[sym("imm-type"), "i64"], [sym("var"), va_n], [sym("imm-i"), 0]],
        fx
    )
    e1 = xa_air_opt_loop_emit(
        tail(e0),
        "lv_e1",
        "i64",
        "v.extract",
        [[sym("imm-type"), "i64"], [sym("var"), va_n], [sym("imm-i"), 1]],
        fx
    )
    rd = xa_air_opt_loop_emit(tail(e1), "lv_rd", "i64", rop, [head(e0), head(e1)], fx)
    aidx = spec[2]
    av = nth(aidx, hvs)
    comb = (
        (
            lambda r8:
                (
                    lambda ab:
                        (
                            lambda ac:
                                xa_air_opt_loop_emit(tail(ac), "lv_af", "val", "l.fix.word", [head(ac)], fx)
                        )(xa_air_opt_loop_emit(tail(ab), "lv_ac", "i64", rop, [head(ab), head(r8)], fx))
                )(xa_air_opt_loop_emit(tail(r8), "lv_ab", "i64", "l.val.bits", [av], fx))
        )(xa_air_opt_loop_emit(tail(rd), "lv_r8", "i64", "l.shl", [head(rd), [sym("imm-i"), 3]], fx))
        if al_truthy(spec[3])
        else xa_air_opt_loop_emit(tail(rd), "lv_ac", "i64", rop, [av, head(rd)], fx)
    )
    rem_args = xa_air_opt_lv_set_nth(hvs, aidx, head(comb), 0, None)
    if (not al_truthy(spec[4])):
        return xa_air_mk_blk(
            -1,
            ve_nm,
            append(eps0, epx),
            xa_air_list_to_vec(reverse(tail(comb)[0])),
            xa_air_opt_loop_jump([sym("blk-ref"), lp[5], rem_args]),
            None
        )
    else:
        o0 = xa_air_opt_loop_emit(
            tail(comb),
            "lv_o0",
            "i64",
            "v.extract",
            [[sym("imm-type"), "i64"], [sym("var"), vo_n], [sym("imm-i"), 0]],
            fx
        )
        o1 = xa_air_opt_loop_emit(
            tail(o0),
            "lv_o1",
            "i64",
            "v.extract",
            [[sym("imm-type"), "i64"], [sym("var"), vo_n], [sym("imm-i"), 1]],
            fx
        )
        oo = xa_air_opt_loop_emit(tail(o1), "lv_oo", "i64", "l.or", [head(o0), head(o1)], fx)
        om = xa_air_opt_loop_emit(
            tail(oo),
            "lv_om",
            "i64",
            "l.and",
            [head(oo), [sym("imm-i"), -2305843009213693952]],
            fx
        )
        ok = xa_air_opt_loop_emit(tail(om), "lv_ok", "b1", "l.eq", [head(om), [sym("imm-i"), 0]], fx)
        return xa_air_mk_blk(
            -1,
            ve_nm,
            append(eps0, epx),
            xa_air_list_to_vec(reverse(tail(ok)[0])),
            xa_air_mk_term(
                "br",
                [head(ok), [sym("blk-ref"), lp[5], rem_args], [sym("blk-ref"), lp[5], dps]],
                None,
                None
            ),
            None
        )

# Maps scalar elementwise op to SIMD op for element type `ety`, or nil.
def xa_air_opt_lv_map_vop(op, ety):
    if al_equal(ety, "f64"):
        if al_equal(op, "l.fadd"):
            return "v.add"
        elif al_equal(op, "l.fsub"):
            return "v.sub"
        elif al_equal(op, "l.fmul"):
            return "v.mul"
        else:
            return None
    elif al_equal(ety, "i64"):
        if al_equal(op, "l.add"):
            return "v.add"
        elif al_equal(op, "l.sub"):
            return "v.sub"
        elif al_equal(op, "l.xor"):
            return "v.xor"
        elif al_equal(op, "l.and"):
            return "v.and"
        elif al_equal(op, "l.or"):
            return "v.or"
        else:
            return None
    elif al_equal(ety, "i8"):
        if al_equal(op, "l.xor"):
            return "v.xor"
        elif al_equal(op, "l.and"):
            return "v.and"
        elif al_equal(op, "l.or"):
            return "v.or"
        else:
            return None
    else:
        return None

# Matches one leaf of an elementwise map expression: `('vec base-op)` for a contiguous load or `('sc inv-op)` for a
# loop-invariant scalar of type `ety`, else nil. For `i8`, requires leaf tagging to match `tag-p`.
def xa_air_opt_lv_map_leaf(a, ety, kind, sc: int, tag_p, lp, iv, fx):
    if al_equal(ety, "i8"):
        bo = xa_air_opt_lv_byte_op(a, kind, 11, lp, iv, fx)
        if ((not (bo is None)) and al_equal(tail(bo), tag_p)):
            return [sym("vec"), head(bo)]
        else:
            return None
    else:
        b = xa_air_opt_lv_loadx_op(a, ety, sc, 11, kind, lp, iv, fx)
        if (not (b is None)):
            return [sym("vec"), b]
        elif (((not al_truthy(xa_air_opt_licm_var_p(a))) or
                al_equal(xa_air_opt_licm_type_of(nth(1, a), fx[2]), ety)) and
            al_truthy(xa_air_opt_loop_inv_p(a, lp, fx))):
            return [sym("sc"), a]
        else:
            return None

# Matches an elementwise map expression tree (depth <= 2, e.g. `a[i] op b[i]` or `alpha * a[i] + b[i]`): returns
# `('bin vop lhs rhs)` or `('axpy a-vec b-vec alpha-sc mul-swap add-swap)`, or nil.
def xa_air_opt_lv_map_expr(val, ety, kind, sc: int, lp, iv, fx):
    tr_p = (al_equal(ety, "i8") and al_equal(xa_air_opt_loop_def_op(val, fx), "l.trunc"))
    ta = (nth(1, xa_air_opt_loop_def_args(val, fx)) if al_truthy(tr_p) else val)
    tag_p = (
        (
            al_equal(xa_air_opt_loop_def_op(ta, fx), "l.sar") and
            al_equal(nth(1, xa_air_opt_loop_def_args(ta, fx)), [sym("imm-i"), 3])
        )
        if al_truthy(tr_p)
        else None
    )
    v0 = (nth(0, xa_air_opt_loop_def_args(ta, fx)) if al_truthy(tag_p) else ta)
    op = xa_air_opt_loop_def_op(v0, fx)
    vop = xa_air_opt_lv_map_vop(op, ety)
    args = xa_air_opt_loop_def_args(v0, fx)
    if ((vop is None) or (not al_num_eq(xa_list_len(args), 2))):
        return None
    else:
        l0 = xa_air_opt_lv_map_leaf(nth(0, args), ety, kind, sc, tag_p, lp, iv, fx)
        l1 = xa_air_opt_lv_map_leaf(nth(1, args), ety, kind, sc, tag_p, lp, iv, fx)
        if ((not (l0 is None)) and
            (not (l1 is None)) and
            (al_eq(head(l0), sym("vec")) or al_eq(head(l1), sym("vec")))):
            return [sym("bin"), vop, l0, l1]
        elif (al_equal(ety, "f64") and
            al_equal(op, "l.fadd") and
            (not (l1 is None)) and
            al_eq(head(l1), sym("vec"))):
            return xa_air_opt_lv_match_axpy(nth(0, args), nth(1, l1), None, lp, iv, fx)
        elif (al_equal(ety, "f64") and
            al_equal(op, "l.fadd") and
            (not (l0 is None)) and
            al_eq(head(l0), sym("vec"))):
            return xa_air_opt_lv_match_axpy(nth(1, args), nth(1, l0), True, lp, iv, fx)
        else:
            return None

# Matches `fmul(alpha, a[i])` or `fmul(a[i], alpha)` inside `fadd(..., b[i])`, preserving scalar operand order for
# IEEE-754 NaN payload parity: returns `('axpy a b alpha mul-swap add-swap)` or nil.
def xa_air_opt_lv_match_axpy(mul_op, b_vec, add_swap, lp, iv, fx):
    if (not al_equal(xa_air_opt_loop_def_op(mul_op, fx), "l.fmul")):
        return None
    else:
        ma = xa_air_opt_loop_def_args(mul_op, fx)
        m0 = xa_air_opt_lv_map_leaf(nth(0, ma), "f64", "f64-vec", 8, None, lp, iv, fx)
        m1 = xa_air_opt_lv_map_leaf(nth(1, ma), "f64", "f64-vec", 8, None, lp, iv, fx)
        if ((not (m0 is None)) and
            (not (m1 is None)) and
            al_eq(head(m0), sym("vec")) and
            al_eq(head(m1), sym("sc"))):
            return [sym("axpy"), nth(1, m0), b_vec, nth(1, m1), None, add_swap]
        elif ((not (m0 is None)) and
            (not (m1 is None)) and
            al_eq(head(m1), sym("vec")) and
            al_eq(head(m0), sym("sc"))):
            return [sym("axpy"), nth(1, m1), b_vec, nth(1, m0), True, add_swap]
        else:
            return None

# Finds the unique `l.storex` instruction inside blocks `bids`: returns `(blk-id . inst)` or nil if != 1 storex.
def xa_air_opt_lv_find_storex(bids, blocks, found):
    if (bids is None):
        return found
    else:
        blk = al_vec_ref(blocks, head(bids))
        r = xa_air_opt_lv_find_storex_insts(xa_air_blk_insts(blk), 0, al_len(xa_air_blk_insts(blk)), head(bids), found)
        if al_eq(r, sym("many")):
            return None
        else:
            return xa_air_opt_lv_find_storex(tail(bids), blocks, r)

# Scans insts[i..n) for `l.storex`, returning 'many if more than one is found.
def xa_air_opt_lv_find_storex_insts(insts, i: int, n: int, bid, found):
    if (i >= n):
        return found
    else:
        ins = al_vec_ref(insts, i)
        if al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "l.storex"):
            if (found is None):
                return xa_air_opt_lv_find_storex_insts(insts, al_wrap((i + 1)), n, bid, cons(bid, ins))
            else:
                return sym("many")
        else:
            return xa_air_opt_lv_find_storex_insts(insts, al_wrap((i + 1)), n, bid, found)

# Recognizes an elementwise map loop (`f64-vec`, `u8-vec`, or direct `i64-vec`, either 1-block pure store or
# `pwf`-guarded FBIP loop): returns `#(ety kind sc lanes dst-op dst-idx pwf-idx expr)` or nil.
def xa_air_opt_lv_match_map(lp, iv, fx):
    blocks = fx[0]
    bids = lp[2]
    st = xa_air_opt_lv_find_storex(bids, blocks, None)
    if (st is None):
        return None
    else:
        sins = tail(st)
        sargs = xa_air_inst_args(sins)
        ety = (
            str(nth(1, nth(0, sargs)))
            if (al_num_eq(xa_list_len(sargs), 6) and
                pairp(nth(0, sargs)) and
                al_eq(head(nth(0, sargs)), sym("imm-type")))
            else None
        )
        sc = (8 if al_equal(ety, "f64") else (8 if al_equal(ety, "i64") else (1 if al_equal(ety, "i8") else 0)))
        kind = ("f64-vec" if al_equal(ety, "f64") else ("i64-vec" if al_equal(ety, "i64") else ("u8-vec" if al_equal(ety, "i8") else None)))
        lanes = (16 if al_equal(ety, "i8") else 2)
        dstop = (nth(1, sargs) if (sc > 0) else None)
        hps = xa_air_blk_params(al_vec_ref(blocks, lp[0]))
        if (not ((sc > 0) and
            al_equal(xa_air_opt_loop_imm(nth(4, sargs)), 11) and
            al_truthy(xa_air_opt_lv_idx_ok_p(nth(2, sargs), xa_air_opt_loop_imm(nth(3, sargs)), sc, iv, fx)) and
            al_truthy(xa_air_opt_licm_var_p(dstop)) and
            al_truthy(xa_air_opt_loop_kind_p(xa_air_opt_licm_facts_of(nth(1, dstop), fx[2]), kind)))):
            return None
        else:
            didx = xa_air_opt_loop_param_idx(hps, nth(1, dstop), 0)
            pwf_idx = xa_air_opt_lv_find_pwf_idx(hps, 0, xa_air_blk_attrs(al_vec_ref(blocks, lp[0])))
            ok_idxs = ([didx, pwf_idx] if ((didx >= 0) and (pwf_idx >= 0)) else ([didx] if (didx >= 0) else None))
            dst_ok = al_or(
                (
                    (xa_air_opt_lv_body_safe_map_p(bids, blocks) if al_num_eq(xa_list_len(bids), 2) else None)
                    if al_truthy(xa_air_opt_loop_inv_p(dstop, lp, fx))
                    else None
                ),
                lambda: (xa_air_opt_lv_pwf_store_ok_p(head(st), nth(1, dstop), lp, fx) if (didx >= 0) else None)
            )
            expr = (
                xa_air_opt_lv_map_expr(nth(5, sargs), ety, kind, sc, lp, iv, fx)
                if (al_truthy(dst_ok) and al_truthy(xa_air_opt_lv_other_inv_p(hps, 0, iv[0], ok_idxs, lp, fx)))
                else None
            )
            if (expr is None):
                return None
            else:
                return [ety, kind, sc, lanes, dstop, didx, pwf_idx, expr]

# Index of the `pwf` header parameter named by `(pwfc-<name>)` attribute, or -1.
def xa_air_opt_lv_find_pwf_idx(hps, k: int, attrs):
    if (hps is None):
        return -1
    elif al_truthy(xa_air_opt_licm_tag_p(attrs, ("pwfc-" + nth(0, head(hps))))):
        return k
    else:
        return xa_air_opt_lv_find_pwf_idx(tail(hps), al_wrap((k + 1)), attrs)

# Verifies that a `pwf`-guarded store block `sbid` jumps to the latch passing `(dst, 1)`, and that the non-cold
# body has no calls other than `rt_w1d_vec_writable`.
def xa_air_opt_lv_pwf_store_ok_p(sbid, dnm, lp, fx):
    blocks = fx[0]
    sblk = al_vec_ref(blocks, sbid)
    sterm = xa_air_blk_term(sblk)
    sargs = (None if (sterm is None) else xa_air_term_args(sterm))
    lbid = lp[3]
    lblk = al_vec_ref(blocks, lbid)
    return (
        (
            (
                (
                    (
                        xa_air_opt_lv_body_safe_map_p(lp[2], blocks)
                        if (al_equal(nth(2, head(sargs)), [[sym("var"), dnm]]) or
                            al_equal(nth(2, head(sargs)), [[sym("var"), dnm], [sym("imm-i"), 1]]))
                        else None
                    )
                    if al_equal(nth(1, head(sargs)), xa_air_blk_name(lblk))
                    else None
                )
                if al_num_eq(xa_list_len(sargs), 1)
                else None
            )
            if al_equal(xa_air_opt_licm_opstr(xa_air_term_op(sterm)), "jump")
            else None
        )
        if (not (sterm is None))
        else None
    )

# True when every non-cold block in `bids` has no calls other than `rt_w1d_vec_writable` and no allocations.
def xa_air_opt_lv_body_safe_map_p(bids, blocks):
    if (bids is None):
        return True
    else:
        blk = al_vec_ref(blocks, head(bids))
        if (al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(blk), "cold")) or
            al_truthy(xa_air_opt_lv_safe_map_insts_p(xa_air_blk_insts(blk), 0, al_len(xa_air_blk_insts(blk))))):
            return xa_air_opt_lv_body_safe_map_p(tail(bids), blocks)
        else:
            return None

# Tail-recursive instruction check for xa-air-opt-lv-body-safe-map-p.
def xa_air_opt_lv_safe_map_insts_p(insts, i: int, n: int):
    if (i >= n):
        return True
    else:
        ins = al_vec_ref(insts, i)
        op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
        if (al_eq(xa_air_opt_licm_op_class(op), sym("pure")) or
            al_truthy(xa_air_opt_lv_cmp_op_p(op)) or
            al_equal(op, "l.load") or
            al_equal(op, "l.loadx") or
            al_equal(op, "l.storex") or
            al_equal(op, "l.tc.load") or
            (al_equal(op, "call.rt") and
                al_equal(xa_air_v_callee_name(xa_air_inst_args(ins)), "rt_w1d_vec_writable"))):
            return xa_air_opt_lv_safe_map_insts_p(insts, al_wrap((i + 1)), n)
        else:
            return None

# Collects all source vector operands referenced by a map expression `expr`.
def xa_air_opt_lv_expr_vecs(expr):
    if al_eq(head(expr), sym("axpy")):
        return [nth(1, expr), nth(2, expr)]
    else:
        l0 = nth(2, expr)
        l1 = nth(3, expr)
        return append(
            ([nth(1, l0)] if al_eq(head(l0), sym("vec")) else None),
            ([nth(1, l1)] if al_eq(head(l1), sym("vec")) else None)
        )

# Materializes all source vectors and emits bounds + pointer-disjointness (`dst != src`) checks: returns
# `(list mat-vecs conds state)` or nil.
def xa_air_opt_lv_mat_srcs(srcs, dst_bits, uhi, lp, fx, am, ms, mvs, conds):
    if (srcs is None):
        return [reverse(mvs), conds, ms]
    else:
        r = xa_air_opt_loop_mat(head(srcs), lp, fx, am, ms, 0)
        if (r is None):
            return None
        else:
            cl = xa_air_opt_lv_chk_len(head(r), 3, uhi, tail(r), fx)
            sb = xa_air_opt_loop_emit(tail(cl), "lv_sb", "i64", "l.val.bits", [head(r)], fx)
            cd = xa_air_opt_loop_emit(tail(sb), "lv_dj", "b1", "l.ne", [dst_bits, head(sb)], fx)
            return xa_air_opt_lv_mat_srcs(tail(srcs), dst_bits, uhi, lp, fx, am, tail(cd), cons(head(r), mvs), cons(head(cl), cons(head(cd), conds)))

# Emits FBIP writability checks (`sandbox != 2` and `rt_w1d_vec_writable`) when `didx >= 0`: returns `(conds . state)`.
def xa_air_opt_lv_map_wr_chks(didx: int, mdst, ms, fx, conds):
    if (didx < 0):
        return cons(conds, ms)
    else:
        sb = xa_air_opt_loop_emit(
            ms,
            "lv_sb",
            "i64",
            "l.tc.load",
            [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]],
            fx
        )
        csb = xa_air_opt_loop_emit(tail(sb), "lv_ns", "b1", "l.ne", [head(sb), [sym("imm-i"), 2]], fx)
        db0 = xa_air_opt_loop_emit(tail(csb), "lv_d0", "i64", "l.val.bits", [mdst], fx)
        dp = xa_air_opt_loop_emit(tail(db0), "lv_dp", "i64", "l.sub", [head(db0), [sym("imm-i"), 5]], fx)
        wr = xa_air_opt_loop_emit(
            tail(dp),
            "lv_wr",
            "i64",
            "call.rt",
            [[sym("imm-sym"), "rt_w1d_vec_writable"], head(dp)],
            fx
        )
        cwr = xa_air_opt_loop_emit(tail(wr), "lv_cw", "b1", "l.ne", [head(wr), [sym("imm-i"), 0]], fx)
        return cons(cons(head(csb), cons(head(cwr), conds)), tail(cwr))

# Emits the 128-bit SIMD elementwise map loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil.
def xa_air_opt_lv_emit_map(fn, fx, lp, iv, spec):
    dk = xa_air_opt_loop_disp(lp, fx, {})
    am = dk[2]
    lanes = spec[3]
    pr = xa_air_opt_lv_pre_range(lp, iv, fx, dk, lanes)
    didx = spec[5]
    mdst = (None if (pr is None) else (cons(am.get(nth(1, spec[4])), pr[4]) if (didx >= 0) else xa_air_opt_loop_mat(spec[4], lp, fx, am, pr[4], 0)))
    if (mdst is None):
        return None
    else:
        wc = xa_air_opt_lv_map_wr_chks(didx, head(mdst), tail(mdst), fx, pr[0])
        cdl = xa_air_opt_lv_chk_len(head(mdst), 3, pr[3], tail(wc), fx)
        db = xa_air_opt_loop_emit(tail(cdl), "lv_db", "i64", "l.val.bits", [head(mdst)], fx)
        sr = xa_air_opt_lv_mat_srcs(xa_air_opt_lv_expr_vecs(spec[7]), head(db), pr[3], lp, fx, am, tail(db), None, cons(head(cdl), head(wc)))
        if (sr is None):
            return None
        else:
            return xa_air_opt_lv_emit_map_build(fn, fx, lp, iv, spec, dk, pr, head(mdst), nth(0, sr), nth(1, sr), nth(2, sr))

# Second half of xa-air-opt-lv-emit-map: broadcasts any scalar operand, builds `vhdr`, `vbody`, and dispatch `dblk`.
def xa_air_opt_lv_emit_map_build(fn, fx, lp, iv, spec, dk, pr, mdst, msrcs, conds, ms):
    ety = spec[0]
    lanes = spec[3]
    vty = [sym("vec"), ety, lanes]
    expr = spec[7]
    sc_op = (nth(3, expr) if al_eq(head(expr), sym("axpy")) else (nth(1, nth(2, expr)) if al_eq(head(nth(2, expr)), sym("sc")) else (nth(1, nth(3, expr)) if al_eq(head(nth(3, expr)), sym("sc")) else None)))
    msc = (cons(None, ms) if (sc_op is None) else xa_air_opt_loop_mat(sc_op, lp, fx, dk[2], ms, 0))
    if (msc is None):
        return None
    else:
        vsc = (
            cons(None, tail(msc))
            if (sc_op is None)
            else xa_air_opt_loop_emit(
                tail(msc),
                "lv_vs",
                vty,
                "v.broadcast",
                [[sym("imm-type"), vty], head(msc)],
                fx
            )
        )
        all = xa_air_opt_loop_all(conds, tail(vsc), fx)
        tk0 = tail(all)[1]
        vb_nm = xa_air_opt_loop_fresh_blk(lp[5], "_vb", 0, fx[1], tk0)
        vh = xa_air_opt_lv_mk_vhdr(lp, iv, fx, pr[1], None, vb_nm, None, map_put(tk0, vb_nm, True))
        vbody = xa_air_opt_lv_map_body(vb_nm, nth(1, vh), nth(2, vh), nth(4, vh), mdst, msrcs, head(vsc), iv, spec, vty, fx, nth(5, vh))
        dps = xa_air_opt_loop_param_vars(dk[1], None)
        pwf_idx = spec[6]
        vh_args = (xa_air_opt_lv_set_nth(dps, pwf_idx, [sym("imm-i"), 1], 0, None) if (pwf_idx >= 0) else dps)
        dterm = xa_air_mk_term(
            "br",
            [head(all), [sym("blk-ref"), nth(1, vh), vh_args], [sym("blk-ref"), lp[5], dps]],
            None,
            None
        )
        dblk = xa_air_opt_loop_disp_blk(dk, tail(all), dterm)
        return cons(xa_air_opt_loop_assemble(fn, fx, lp, {}, [dblk, nth(0, vh), vbody], dk[0]), nth(1, vh))

# Builds the 128-bit SIMD elementwise map body block.
def xa_air_opt_lv_map_body(vb_nm, vh_nm, hvars, xv, mdst, msrcs, vsc, iv, spec, vty, fx, taken):
    ms0 = xa_air_opt_loop_ms(taken)
    sc = spec[2]
    lanes = spec[3]
    off = ((
        xa_air_opt_loop_emit(ms0, "lv_of", "i64", "l.add", [xv, [sym("imm-i"), 11]], fx)
        if al_truthy(iv[2])
        else (
            lambda sh:
                xa_air_opt_loop_emit(tail(sh), "lv_of", "i64", "l.add", [head(sh), [sym("imm-i"), 11]], fx)
        )(xa_air_opt_loop_emit(ms0, "lv_sh", "i64", "l.shl", [xv, [sym("imm-i"), 3]], fx))
    ) if al_num_eq(sc, 8) else (
        lambda u:
            xa_air_opt_loop_emit(tail(u), "lv_of", "i64", "l.add", [head(u), [sym("imm-i"), 11]], fx)
    )((
            xa_air_opt_loop_emit(ms0, "lv_vu", "i64", "l.sar", [xv, [sym("imm-i"), 3]], fx)
            if al_truthy(iv[2])
            else cons(xv, ms0)
        )))
    expr = spec[7]
    res = (
        (
            lambda la:
                (
                    lambda lb:
                        (
                            lambda margs:
                                (
                                    lambda mp:
                                        (
                                            lambda aargs:
                                                xa_air_opt_loop_emit(tail(mp), "lv_ad", vty, "v.add", aargs, fx)
                                        )(([head(lb), head(mp)] if al_truthy(nth(5, expr)) else [head(mp), head(lb)]))
                                )(xa_air_opt_loop_emit(tail(lb), "lv_mp", vty, "v.mul", margs, fx))
                        )(([vsc, head(la)] if al_truthy(nth(4, expr)) else [head(la), vsc]))
                )(xa_air_opt_loop_emit(
                        tail(la),
                        "lv_lb",
                        vty,
                        "v.load",
                        [[sym("imm-type"), vty], nth(1, msrcs), head(off)],
                        fx
                    ))
        )(xa_air_opt_loop_emit(
                tail(off),
                "lv_la",
                vty,
                "v.load",
                [[sym("imm-type"), vty], nth(0, msrcs), head(off)],
                fx
            ))
        if al_eq(head(expr), sym("axpy"))
        else (
            lambda l0:
                (
                    lambda l1:
                        (
                            lambda o0:
                                (
                                    lambda s1:
                                        (
                                            lambda o1:
                                                xa_air_opt_loop_emit(tail(o1), "lv_vr", vty, nth(1, expr), [head(o0), head(o1)], fx)
                                        )((
                                                xa_air_opt_loop_emit(tail(o0), "lv_lb", vty, "v.load", [[sym("imm-type"), vty], s1, head(off)], fx)
                                                if al_eq(head(l1), sym("vec"))
                                                else cons(vsc, tail(o0))
                                            ))
                                )((nth(1, msrcs) if al_eq(head(l0), sym("vec")) else nth(0, msrcs)))
                        )((
                                xa_air_opt_loop_emit(
                                    tail(off),
                                    "lv_la",
                                    vty,
                                    "v.load",
                                    [[sym("imm-type"), vty], nth(0, msrcs), head(off)],
                                    fx
                                )
                                if al_eq(head(l0), sym("vec"))
                                else cons(vsc, tail(off))
                            ))
                )(nth(3, expr))
        )(nth(2, expr))
    )
    st_ins = xa_air_mk_inst(
        None,
        "v.store",
        [[sym("imm-type"), vty], mdst, head(off), head(res)],
        None,
        None,
        None
    )
    ms1 = [cons(st_ins, tail(res)[0]), tail(res)[1], tail(res)[2]]
    in_ = xa_air_opt_lv_step_iv(xv, iv, lanes, ms1, fx)
    args1 = xa_air_opt_lv_set_nth(hvars, iv[0], head(in_), 0, None)
    return xa_air_mk_blk(
        -1,
        vb_nm,
        None,
        xa_air_list_to_vec(reverse(tail(in_)[0])),
        xa_air_opt_loop_jump([sym("blk-ref"), vh_nm, args1]),
        None
    )

# True when every non-header successor of body blocks `bids` is either in `body` or a terminal `trap` block.
def xa_air_opt_lv_closed_or_trap_p(bids, h, body, blocks, blkidx):
    if (bids is None):
        return True
    elif al_num_eq(head(bids), h):
        return xa_air_opt_lv_closed_or_trap_p(tail(bids), h, body, blocks, blkidx)
    elif al_truthy(xa_air_opt_lv_refs_in_or_trap_p(xa_air_opt_loop_blk_refs(al_vec_ref(blocks, head(bids))), body, blocks, blkidx)):
        return xa_air_opt_lv_closed_or_trap_p(tail(bids), h, body, blocks, blkidx)
    else:
        return None

# True when every block reference targets either a body block or a terminal `trap` block.
def xa_air_opt_lv_refs_in_or_trap_p(refs, body, blocks, blkidx):
    if (refs is None):
        return True
    else:
        tid = blkidx.get(nth(1, head(refs)))
        if (numberp(tid) and ((tid in body) or al_truthy(xa_air_opt_lv_trap_blk_p(tid, blocks)))):
            return xa_air_opt_lv_refs_in_or_trap_p(tail(refs), body, blocks, blkidx)
        else:
            return None

# Attempts 128-bit SIMD auto-vectorization on one canonical unit-stride loop `lp`: returns `(new-fn . vhdr-name)` or nil.
def xa_air_opt_lv_try_loop(fn, fx, lp, iv):
    step = (8 if al_truthy(iv[2]) else 1)
    hblk = al_vec_ref(fx[0], lp[0])
    closed = xa_air_opt_loop_closed_p(lp[2], lp[0], lp[1], fx[0], fx[1])
    no_map = xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn), "acr-preempt")
    if (not (al_eq(iv[8], sym("add")) and
        al_num_eq(iv[5], step) and
        al_truthy(xa_air_opt_lv_pure_blk_p(hblk)))):
        return None
    else:
        s1 = (xa_air_opt_lv_match_beq(lp, iv, fx) if al_truthy(closed) else None)
        if (not (s1 is None)):
            return xa_air_opt_lv_emit_beq(fn, fx, lp, iv, s1)
        else:
            s2 = (xa_air_opt_lv_match_red_direct(lp, iv, fx) if al_truthy(closed) else None)
            if (not (s2 is None)):
                return xa_air_opt_lv_emit_i64_red(fn, fx, lp, iv, s2)
            else:
                s3 = (
                    xa_air_opt_lv_match_red_chk61(lp, iv, fx)
                    if (al_truthy(closed) or
                        al_truthy(xa_air_opt_lv_closed_or_trap_p(lp[2], lp[0], lp[1], fx[0], fx[1])))
                    else None
                )
                if (not (s3 is None)):
                    return xa_air_opt_lv_emit_i64_red(fn, fx, lp, iv, s3)
                else:
                    s4 = (
                        xa_air_opt_lv_match_map(lp, iv, fx)
                        if (al_truthy(closed) and (not al_truthy(no_map)))
                        else None
                    )
                    if (not (s4 is None)):
                        return xa_air_opt_lv_emit_map(fn, fx, lp, iv, s4)
                    else:
                        return None

# Tries vectorization on the headers `hdrs` (inner loops first): returns `(fn done real-p)` or nil.
def xa_air_opt_lv_try_hdrs(hdrs, fn, fx, done):
    if (hdrs is None):
        return None
    else:
        h = head(hdrs)
        hn = xa_air_blk_name(al_vec_ref(fx[0], h))
        key = ("vec:" + hn)
        lp = (None if (key in done) else xa_air_opt_loop_rec(h, fx))
        iv = (None if (lp is None) else xa_air_opt_loop_iv(lp, fx))
        if (key in done):
            return xa_air_opt_lv_try_hdrs(tail(hdrs), fn, fx, done)
        elif (iv is None):
            return xa_air_opt_lv_try_hdrs(tail(hdrs), fn, fx, map_put(done, key, True))
        elif al_eq(lp[4], sym("entry")):
            return [xa_air_opt_loop_canon_entry(fn, fx), done, None]
        else:
            r = xa_air_opt_lv_try_loop(fn, fx, lp, iv)
            if ((r is None) or (not al_truthy(xa_air_opt_loop_fn_ok_p(head(r))))):
                return xa_air_opt_lv_try_hdrs(tail(hdrs), fn, fx, map_put(done, key, True))
            else:
                vh = tail(r)
                d1 = map_put(map_put(map_put(map_put(done, key, True), ("vec:" + vh), True), ("lsr:" + vh), True), ("unroll:" + vh), True)
                return [head(r), d1, True]

# Runs the 128-bit SIMD auto-vectorization phase until no candidate loop remains or budget `left` is spent:
# returns `(fn done count)`.
def xa_air_opt_loop_vec_phase(fn, done, cnt: int, left: int):
    fx = (None if ((left <= 0) or (al_len(xa_air_fn_blocks(fn)) > 600)) else xa_air_opt_loop_fcx(fn))
    if (fx is None):
        return [fn, done, cnt]
    else:
        r = xa_air_opt_lv_try_hdrs(xa_air_opt_licm_headers(fx[4], fx[6], None), fn, fx, done)
        if (r is None):
            return [fn, done, cnt]
        else:
            return xa_air_opt_loop_vec_phase(nth(0, r), nth(1, r), (al_wrap((cnt + 1)) if al_truthy(nth(2, r)) else cnt), al_wrap((left - 1)))

