# [Alien pure view (python) | 10 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error

# Matches an `i8` load index as unit-stride `(cons 'zero nil)` or offset `(cons 'tag off)` / `(cons 'raw off)`.
def xa_air_opt_lv_u8_idx_off(idx, lp, iv, fx):
    pn = iv[1]
    pval = iv[2]
    op = xa_air_opt_loop_def_op(idx, fx)
    args = xa_air_opt_loop_def_args(idx, fx)
    if al_truthy(xa_air_opt_loop_u_p(idx, pn, pval, fx)):
        return cons(sym("zero"), None)
    elif (al_truthy(pval) and
        al_equal(op, "l.sar") and
        al_num_eq(xa_list_len(args), 2) and
        al_equal(xa_air_opt_loop_imm(nth(1, args)), 3) and
        al_equal(xa_air_opt_loop_def_op(nth(0, args), fx), "l.add")):
        aa = xa_air_opt_loop_def_args(nth(0, args), fx)
        if (al_truthy(xa_air_opt_loop_x_p(nth(0, aa), pn, True, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(nth(1, aa), lp, fx))):
            return cons(sym("tag"), nth(1, aa))
        elif (al_truthy(xa_air_opt_loop_x_p(nth(1, aa), pn, True, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(nth(0, aa), lp, fx))):
            return cons(sym("tag"), nth(0, aa))
        else:
            return None
    elif (al_equal(op, "l.add") and al_num_eq(xa_list_len(args), 2)):
        if (al_truthy(xa_air_opt_loop_u_p(nth(0, args), pn, pval, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(nth(1, args), lp, fx))):
            return cons(sym("raw"), nth(1, args))
        elif (al_truthy(xa_air_opt_loop_u_p(nth(1, args), pn, pval, fx)) and
            al_truthy(xa_air_opt_loop_inv_i64_p(nth(0, args), lp, fx))):
            return cons(sym("raw"), nth(0, args))
        else:
            return None
    else:
        return None

# Matches `(l.loadx (type i8) base idx 1 11)` from invariant `u8-vec` with unit-stride or offset index.
def xa_air_opt_lv_u8_loadx_off(a, lp, iv, fx):
    ins = (xa_air_opt_loop_def(nth(1, a), fx) if al_truthy(xa_air_opt_licm_var_p(a)) else None)
    args = (
        xa_air_inst_args(ins)
        if ((not (ins is None)) and al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "l.loadx"))
        else None
    )
    io = (
        xa_air_opt_lv_u8_idx_off(nth(2, args), lp, iv, fx)
        if (al_num_eq(xa_list_len(args), 5) and
            pairp(nth(0, args)) and
            al_eq(head(nth(0, args)), sym("imm-type")) and
            al_equal(str(nth(1, nth(0, args))), "i8") and
            al_equal(xa_air_opt_loop_imm(nth(3, args)), 1) and
            al_equal(xa_air_opt_loop_imm(nth(4, args)), 11) and
            al_truthy(xa_air_opt_licm_var_p(nth(1, args))) and
            al_truthy(xa_air_opt_loop_kind_p(xa_air_opt_licm_facts_of(nth(1, nth(1, args)), fx[2]), "u8-vec")) and
            al_truthy(xa_air_opt_loop_inv_p(nth(1, args), lp, fx)))
        else None
    )
    if (io is None):
        return None
    else:
        return cons(nth(1, args), io)

# Matches `(l.zext i64 ld)` (untagged) or `(l.shl (l.zext i64 ld) 3)` (tagged) over `u8-vec`: `(base . off)` or nil.
def xa_air_opt_lv_u8_zext_off(a, tag_p, lp, iv, fx):
    op = xa_air_opt_loop_def_op(a, fx)
    args = xa_air_opt_loop_def_args(a, fx)
    z = (a if (not al_truthy(tag_p)) else (nth(0, args) if (al_equal(op, "l.shl") and
        al_num_eq(xa_list_len(args), 2) and
        al_equal(xa_air_opt_loop_imm(nth(1, args)), 3)) else None))
    za = (
        xa_air_opt_loop_def_args(z, fx)
        if ((not (z is None)) and al_equal(xa_air_opt_loop_def_op(z, fx), "l.zext"))
        else None
    )
    if (pairp(za) and al_num_eq(xa_list_len(za), 2)):
        return xa_air_opt_lv_u8_loadx_off(nth(1, za), lp, iv, fx)
    else:
        return None

# Matches a signed byte `s8` or masked u7 (`b & m`, `0 <= m <= 127`) `u8-vec` operand: `(list kind base off mask)`.
def xa_air_opt_lv_s8_term(a, tag_p, lp, iv, fx):
    op = xa_air_opt_loop_def_op(a, fx)
    args = xa_air_opt_loop_def_args(a, fx)
    bias = (1024 if al_truthy(tag_p) else 128)
    a0 = (nth(0, args) if pairp(args) else None)
    a1 = (nth(1, args) if (xa_list_len(args) >= 2) else None)
    k1 = (None if (a1 is None) else xa_air_opt_loop_imm(a1))
    if ((not al_truthy(tag_p)) and al_equal(op, "l.sar") and al_equal(k1, 3)):
        return xa_air_opt_lv_s8_term(a0, True, lp, iv, fx)
    elif (al_truthy(tag_p) and al_equal(op, "l.shl") and al_equal(k1, 3)):
        return xa_air_opt_lv_s8_term(a0, None, lp, iv, fx)
    elif (al_equal(op, "l.sub") and
        al_equal(k1, bias) and
        al_equal(xa_air_opt_loop_def_op(a0, fx), "l.xor")):
        xa = xa_air_opt_loop_def_args(a0, fx)
        y = (nth(0, xa) if al_equal(xa_air_opt_loop_imm(nth(1, xa)), bias) else (nth(1, xa) if al_equal(xa_air_opt_loop_imm(nth(0, xa)), bias) else None))
        ld = (None if (y is None) else xa_air_opt_lv_u8_zext_off(y, tag_p, lp, iv, fx))
        if (ld is None):
            return None
        else:
            return [sym("s8"), head(ld), tail(ld), None]
    elif ((not al_truthy(tag_p)) and al_equal(op, "l.sext") and al_num_eq(xa_list_len(args), 2)):
        ld = xa_air_opt_lv_u8_loadx_off(a1, lp, iv, fx)
        if (ld is None):
            return None
        else:
            return [sym("s8"), head(ld), tail(ld), None]
    elif ((not al_truthy(tag_p)) and
        al_equal(op, "l.sar") and
        al_equal(k1, 56) and
        al_equal(xa_air_opt_loop_def_op(a0, fx), "l.shl") and
        al_equal(xa_air_opt_loop_imm(nth(1, xa_air_opt_loop_def_args(a0, fx))), 56)):
        ld = xa_air_opt_lv_u8_zext_off(nth(0, xa_air_opt_loop_def_args(a0, fx)), None, lp, iv, fx)
        if (ld is None):
            return None
        else:
            return [sym("s8"), head(ld), tail(ld), None]
    elif (al_equal(op, "l.and") and al_num_eq(xa_list_len(args), 2)):
        k = (k1 if numberp(k1) else xa_air_opt_loop_imm(a0))
        y = (a0 if numberp(k1) else a1)
        m = (-1 if (not numberp(k)) else (((k >> 3) if al_num_eq((k & 7), 0) else -1) if al_truthy(tag_p) else k))
        ld = (xa_air_opt_lv_u8_zext_off(y, tag_p, lp, iv, fx) if ((m >= 0) and (m <= 127)) else None)
        if (ld is None):
            return None
        else:
            return [sym("mask"), head(ld), tail(ld), m]
    else:
        return None

# Matches `l.mul` operands `ma` of a Family-4 dot loop as signed-byte / masked-u7 `v.sdot` terms.
def xa_air_opt_lv_match_u8_mul(ma, k, aval, lp, iv, fx):
    s0 = xa_air_opt_lv_s8_term(nth(0, ma), None, lp, iv, fx)
    s1 = (None if (s0 is None) else xa_air_opt_lv_s8_term(nth(1, ma), aval, lp, iv, fx))
    t0 = (
        xa_air_opt_lv_s8_term(nth(0, ma), True, lp, iv, fx)
        if (al_truthy(aval) and ((s0 is None) or (s1 is None)))
        else None
    )
    t1 = (None if (t0 is None) else xa_air_opt_lv_s8_term(nth(1, ma), None, lp, iv, fx))
    if ((not (s0 is None)) and (not (s1 is None))):
        return [sym("u8sdot"), s0, s1, k, aval]
    elif ((not (t0 is None)) and (not (t1 is None))):
        return [sym("u8sdot"), t0, t1, k, aval]
    else:
        return None

# Emits overflow-free sum `(mo + hi)` and `(mo + lo)` bounds checks for an offset-indexed `u8-vec` term.
def xa_air_opt_lv_u8_chk_off(mb, os, pr, b0, lm1, iv, lp, fx, am, ms):
    mo = xa_air_opt_loop_mat(tail(os), lp, fx, am, ms, 0)
    if (mo is None):
        return None
    else:
        tag_p = al_eq(head(os), sym("tag"))
        u0 = (
            xa_air_opt_loop_emit(tail(mo), "lv_u0", "i64", "l.sar", [b0, [sym("imm-i"), 3]], fx)
            if ((not al_truthy(tag_p)) and al_truthy(iv[2]))
            else cons(b0, tail(mo))
        )
        lo_r = xa_air_opt_loop_emit2(
            tail(u0),
            "lv_ol",
            "i64",
            "lv_ov0",
            "b1",
            "l.add.ovf",
            [head(mo), head(u0)],
            fx
        )
        hi_r = xa_air_opt_loop_emit2(
            nth(2, lo_r),
            "lv_oh",
            "i64",
            "lv_ov1",
            "b1",
            "l.add.ovf",
            [head(mo), (lm1 if al_truthy(tag_p) else pr[3])],
            fx
        )
        z0 = xa_air_opt_loop_emit(
            nth(2, hi_r),
            "lv_z0",
            "i64",
            "l.zext",
            [[sym("imm-type"), "i64"], nth(1, lo_r)],
            fx
        )
        z1 = xa_air_opt_loop_emit(
            tail(z0),
            "lv_z1",
            "i64",
            "l.zext",
            [[sym("imm-type"), "i64"], nth(1, hi_r)],
            fx
        )
        zo = xa_air_opt_loop_emit(tail(z1), "lv_zo", "i64", "l.or", [head(z0), head(z1)], fx)
        c_ov = xa_air_opt_loop_emit(tail(zo), "lv_no", "b1", "l.eq", [head(zo), [sym("imm-i"), 0]], fx)
        ilo = (
            xa_air_opt_loop_emit(tail(c_ov), "lv_il", "i64", "l.sar", [nth(0, lo_r), [sym("imm-i"), 3]], fx)
            if al_truthy(tag_p)
            else cons(nth(0, lo_r), tail(c_ov))
        )
        ihi = (
            xa_air_opt_loop_emit(tail(ilo), "lv_ih", "i64", "l.sar", [nth(0, hi_r), [sym("imm-i"), 3]], fx)
            if al_truthy(tag_p)
            else cons(nth(0, hi_r), tail(ilo))
        )
        c_ge = xa_air_opt_loop_emit(tail(ihi), "lv_ge", "b1", "l.ge", [head(ilo), [sym("imm-i"), 0]], fx)
        c_lt = xa_air_opt_lv_chk_len(mb, 3, head(ihi), tail(c_ge), fx)
        ob = (
            xa_air_opt_loop_emit(tail(c_lt), "lv_ou", "i64", "l.sar", [head(mo), [sym("imm-i"), 3]], fx)
            if al_truthy(tag_p)
            else cons(head(mo), tail(c_lt))
        )
        boff = xa_air_opt_loop_emit(tail(ob), "lv_bo", "i64", "l.add", [head(ob), [sym("imm-i"), 11]], fx)
        cs0 = [head(c_ov), head(c_ge), head(c_lt)]
        if al_truthy(tag_p):
            al = xa_air_opt_loop_emit(tail(boff), "lv_oa", "i64", "l.and", [head(mo), [sym("imm-i"), 7]], fx)
            c_al = xa_air_opt_loop_emit(tail(al), "lv_oc", "b1", "l.eq", [head(al), [sym("imm-i"), 0]], fx)
            return [head(boff), cons(head(c_al), cs0), tail(c_al)]
        else:
            return [head(boff), cs0, tail(boff)]

# Materializes base, preheader bounds/overflow guards, byte offset and optional mask broadcast for one `v.sdot` term.
def xa_air_opt_lv_u8_chk_term(term, pr, b0, lm1, iv, lp, fx, am, ms):
    mb = xa_air_opt_loop_mat(nth(1, term), lp, fx, am, ms, 0)
    os = nth(2, term)
    vbty = [sym("vec"), "i8", 16]
    prep = (None if (mb is None) else ((
        lambda cl:
            [None, [head(cl)], tail(cl)]
    )(xa_air_opt_lv_chk_len(head(mb), 3, pr[3], tail(mb), fx)) if al_eq(head(os), sym("zero")) else xa_air_opt_lv_u8_chk_off(head(mb), os, pr, b0, lm1, iv, lp, fx, am, tail(mb))))
    if (prep is None):
        return None
    elif al_eq(head(term), sym("mask")):
        vm = xa_air_opt_loop_emit(
            nth(2, prep),
            "lv_vm",
            vbty,
            "v.broadcast",
            [[sym("imm-type"), vbty], [sym("imm-i"), nth(3, term)]],
            fx
        )
        return [head(mb), nth(0, prep), head(vm), nth(1, prep), tail(vm)]
    else:
        return [head(mb), nth(0, prep), None, nth(1, prep), nth(2, prep)]

# Checks `b0 >= 0`, `(b0 & 7) == 0`, and `tc <= max_tc`, then builds the 16-wide `v.sdot` loop: `(fn . vhdr)` or nil.
def xa_air_opt_lv_emit_u8_sdot(fn, fx, lp, iv, spec):
    dk = xa_air_opt_loop_disp(lp, fx, {})
    am = dk[2]
    pr = xa_air_opt_lv_pre_range(lp, iv, fx, dk, 16)
    b0 = (None if (pr is None) else xa_air_opt_loop_b0(iv, dk, pr[4], fx))
    lm1 = (
        None
        if (b0 is None)
        else xa_air_opt_loop_emit(tail(b0), "lv_lm", "i64", "l.sub", [pr[2], [sym("imm-i"), 1]], fx)
    )
    tc = (
        None
        if (lm1 is None)
        else xa_air_opt_loop_emit(tail(lm1), "lv_tc", "i64", "l.sub", [pr[2], head(b0)], fx)
    )
    c_tc = (
        None
        if (tc is None)
        else xa_air_opt_loop_emit(
            tail(tc),
            "lv_cm",
            "b1",
            "l.le",
            [head(tc), [sym("imm-i"), (4194176 if al_truthy(iv[2]) else 524272)]],
            fx
        )
    )
    c_al = (None if (c_tc is None) else ((
        lambda ba:
            xa_air_opt_loop_emit(tail(ba), "lv_bc", "b1", "l.eq", [head(ba), [sym("imm-i"), 0]], fx)
    )(xa_air_opt_loop_emit(tail(c_tc), "lv_ba", "i64", "l.and", [head(b0), [sym("imm-i"), 7]], fx)) if al_truthy(iv[2]) else cons(None, tail(c_tc))))
    ta = (
        None
        if (c_al is None)
        else xa_air_opt_lv_u8_chk_term(spec[1], pr, head(b0), head(lm1), iv, lp, fx, am, tail(c_al))
    )
    tb = (
        None
        if (ta is None)
        else xa_air_opt_lv_u8_chk_term(spec[2], pr, head(b0), head(lm1), iv, lp, fx, am, nth(4, ta))
    )
    if (tb is None):
        return None
    else:
        vty = [sym("vec"), "i32", 4]
        vz = xa_air_opt_loop_emit(
            nth(4, tb),
            "lv_vz",
            vty,
            "v.broadcast",
            [[sym("imm-type"), vty], [sym("imm-i"), 0]],
            fx
        )
        cs0 = append(nth(3, ta), append(nth(3, tb), cons(head(c_tc), pr[0])))
        all = xa_air_opt_loop_all((cs0 if (head(c_al) is None) else cons(head(c_al), cs0)), tail(vz), fx)
        tk0 = tail(all)[1]
        vb_nm = xa_air_opt_loop_fresh_blk(lp[5], "_vb", 0, fx[1], tk0)
        ve_nm = xa_air_opt_loop_fresh_blk(lp[5], "_ve", 0, fx[1], map_put(tk0, vb_nm, True))
        tk1 = map_put(map_put(tk0, vb_nm, True), ve_nm, True)
        va_n = xa_air_opt_licm_fresh("lv_va", "_", 0, fx[2], tk1)
        vh = xa_air_opt_lv_mk_vhdr(lp, iv, fx, pr[1], [[va_n, vty]], vb_nm, ve_nm, map_put(tk1, va_n, True))
        vbody = xa_air_opt_lv_u8_sdot_body(vb_nm, nth(1, vh), nth(2, vh), nth(3, vh), nth(4, vh), ta, tb, iv, fx, nth(5, vh))
        dps = xa_air_opt_loop_param_vars(dk[1], None)
        dterm = xa_air_mk_term(
            "br",
            [head(all), [sym("blk-ref"), nth(1, vh), append(dps, [head(vz)])], [sym("blk-ref"), lp[5], dps]],
            None,
            None
        )
        return cons(
            xa_air_opt_loop_assemble(
                fn,
                fx,
                lp,
                {},
                [
                    xa_air_opt_loop_disp_blk(dk, tail(all), dterm),
                    nth(0, vh),
                    head(vbody),
                    xa_air_opt_lv_u8_sdot_exit(ve_nm, lp, spec, fx, tail(vbody))
                ],
                dk[0]
            ),
            nth(1, vh)
        )

# Builds the 16-wide `v.sdot` loop body block: returns `(blk . taken)`.
def xa_air_opt_lv_u8_sdot_body(vb_nm, vh_nm, hvars, evars, xv, ta, tb, iv, fx, taken):
    vbty = [sym("vec"), "i8", 16]
    vty = [sym("vec"), "i32", 4]
    ms0 = xa_air_opt_loop_ms(taken)
    u = (
        xa_air_opt_loop_emit(ms0, "lv_vu", "i64", "l.sar", [xv, [sym("imm-i"), 3]], fx)
        if al_truthy(iv[2])
        else cons(xv, ms0)
    )
    oa = xa_air_opt_loop_emit(
        tail(u),
        "lv_oa",
        "i64",
        "l.add",
        [head(u), ([sym("imm-i"), 11] if (nth(1, ta) is None) else nth(1, ta))],
        fx
    )
    ob = (
        oa
        if ((nth(1, ta) is None) and (nth(1, tb) is None))
        else xa_air_opt_loop_emit(
            tail(oa),
            "lv_ob",
            "i64",
            "l.add",
            [head(u), ([sym("imm-i"), 11] if (nth(1, tb) is None) else nth(1, tb))],
            fx
        )
    )
    la0 = xa_air_opt_loop_emit(
        tail(ob),
        "lv_la",
        vbty,
        "v.load",
        [[sym("imm-type"), vbty], nth(0, ta), head(oa)],
        fx
    )
    la = (
        la0
        if (nth(2, ta) is None)
        else xa_air_opt_loop_emit(tail(la0), "lv_ma", vbty, "v.and", [head(la0), nth(2, ta)], fx)
    )
    lb0 = xa_air_opt_loop_emit(
        tail(la),
        "lv_lb",
        vbty,
        "v.load",
        [[sym("imm-type"), vbty], nth(0, tb), head(ob)],
        fx
    )
    lb = (
        lb0
        if (nth(2, tb) is None)
        else xa_air_opt_loop_emit(tail(lb0), "lv_mb", vbty, "v.and", [head(lb0), nth(2, tb)], fx)
    )
    va2 = xa_air_opt_loop_emit(tail(lb), "lv_vd", vty, "v.sdot", [nth(0, evars), head(la), head(lb)], fx)
    in_ = xa_air_opt_lv_step_iv(xv, iv, 16, tail(va2), fx)
    blk = xa_air_mk_blk(
        -1,
        vb_nm,
        None,
        xa_air_list_to_vec(reverse(tail(in_)[0])),
        xa_air_opt_loop_jump(
            [
                sym("blk-ref"),
                vh_nm,
                append(xa_air_opt_lv_set_nth(hvars, iv[0], head(in_), 0, None), [head(va2)])
            ]
        ),
        None
    )
    return cons(blk, tail(in_)[1])

# Builds the `v.sdot` horizontal reduction exit block jumping to the scalar remainder loop.
def xa_air_opt_lv_u8_sdot_exit(ve_nm, lp, spec, fx, taken):
    vty = [sym("vec"), "i32", 4]
    hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]))
    r = xa_air_opt_loop_name_vals(hps, fx, {}, taken)
    eps0 = xa_air_opt_loop_ren_params(hps, head(r), None)
    hvs = xa_air_opt_loop_param_vars(eps0, None)
    va_n = xa_air_opt_licm_fresh("lv_ea", "_", 0, fx[2], tail(r))
    sm = xa_air_opt_lv_red4_i32(
        [sym("var"), va_n],
        "l.add",
        xa_air_opt_loop_ms(map_put(tail(r), va_n, True)),
        fx
    )
    aidx = spec[3]
    comb = xa_air_opt_lv_add_acc(head(sm), nth(aidx, hvs), spec[4], tail(sm), fx)
    return xa_air_mk_blk(
        -1,
        ve_nm,
        append(eps0, [[va_n, vty]]),
        xa_air_list_to_vec(reverse(tail(comb)[0])),
        xa_air_opt_loop_jump([sym("blk-ref"), lp[5], xa_air_opt_lv_set_nth(hvs, aidx, head(comb), 0, None)]),
        None
    )

