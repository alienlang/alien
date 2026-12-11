# [Alien pure view (python) | 104 fns, 0 structs | 0 effectful]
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
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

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

# True when `op` with `attrs` is a plain non-safepoint memory store that cannot allocate, move objects, or run GC.
def xa_air_opt_gvn_store_only_p(op, attrs):
    return (
        al_bool((not al_truthy(xa_air_opt_gvn_special_attrs_p(attrs)))) and
        (al_equal(op, "l.store") or (al_equal(op, "l.storex") or al_equal(op, "v.store")))
    )

# True when GVN key `k` remains valid across a plain non-safepoint store: all non-memory expressions (including
# `l.val.bits` and `#` arithmetic), plus immutable length loads of proven `string` (offset 6) or packed vectors (offset 3).
# local
def xa_air_opt_gvn_store_keep_p(k, valtbl):
    if (not al_truthy(xa_air_opt_gvn_key_mem_p(k))):
        return True
    elif ((al_len(k) > 17) and al_truthy(string_eq_at(k, 0, "l.load:var:6:i64:"))):
        return xa_air_opt_licm_str_kind_p(xa_air_v_val_facts(al_sub(k, 17, al_len(k)), valtbl))
    elif ((al_len(k) > 17) and al_truthy(string_eq_at(k, 0, "l.load:var:3:i64:"))):
        return xa_air_opt_licm_pvec_kind_p(xa_air_v_val_facts(al_sub(k, 17, al_len(k)), valtbl))
    else:
        return None

# True when every key of `ks` survives a plain store, letting the caller reuse `av` without allocation.
# local
def xa_air_opt_gvn_store_all_p(ks, valtbl):
    if (ks is None):
        return True
    elif al_truthy(xa_air_opt_gvn_store_keep_p(head(ks), valtbl)):
        return xa_air_opt_gvn_store_all_p(tail(ks), valtbl)
    else:
        return None

# Rebuilds a GVN pmap keeping only keys that survive a plain non-safepoint store.
# local
def xa_air_opt_gvn_store_rebuild(ks, src, valtbl, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        keep = xa_air_opt_gvn_store_keep_p(k, valtbl)
        return xa_air_opt_gvn_store_rebuild(tail(ks), src, valtbl, (xa_air_opt_pmap_put(acc, k, src.get(k)) if al_truthy(keep) else acc))

# Handles a GVN barrier in `xa-air-opt-gvn-insts`: on `-O2` AIR-L (`vctx` non-nil) plain stores keep pure scalar and
# immutable length keys; calls, allocations, write-barrier stores, and `-O1`/AIR-H keep the full barrier filter.
def xa_air_opt_gvn_on_barrier(op, attrs, av, vctx, valtbl):
    if ((not (vctx is None)) and al_truthy(xa_air_opt_gvn_store_only_p(op, attrs))):
        m = av[0]
        ks = map_keys(m)
        if al_truthy(xa_air_opt_gvn_store_all_p(ks, valtbl)):
            return av
        else:
            pm = xa_air_opt_gvn_store_rebuild(ks, m, valtbl, xa_air_opt_pmap_empty())
            return [pm[0], pm[1], pm[2], xa_air_opt_gvn_av_safe(av)]
    else:
        return xa_air_opt_gvn_filter_pure(av)

# Extracts `(root-var . delta)` when `ins` is `(= (d i64) (l.add/l.sub (var x) (imm-i k)))`, flattening `add-m` chains.
# local
def xa_air_opt_l_idx_add_entry(op, args, add_m):
    if (not (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None))):
        return None
    else:
        a0 = nth(0, args)
        a1 = nth(1, args)
        t0 = xa_air_v_op_tag(a0)
        t1 = xa_air_v_op_tag(a1)
        pair = (cons(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1)) if (al_equal(op, "l.add") and al_eq(t0, sym("var")) and al_eq(t1, sym("imm-i"))) else (cons(xa_air_v_op_arg1(a1), xa_air_v_op_arg1(a0)) if (al_equal(op, "l.add") and al_eq(t0, sym("imm-i")) and al_eq(t1, sym("var"))) else ((
            lambda k:
                (
                    cons(xa_air_v_op_arg1(a0), (0 - k))
                    if (numberp(k) and (not f64p(k)) and al_truthy(xa_air_l_fixnum_fits(k)))
                    else None
                )
        )(xa_air_v_op_arg1(a1)) if (al_equal(op, "l.sub") and al_eq(t0, sym("var")) and al_eq(t1, sym("imm-i"))) else None)))
        if ((pair is None) or
            (not numberp(tail(pair))) or
            f64p(tail(pair)) or
            (not al_truthy(xa_air_l_fixnum_fits(tail(pair))))):
            return None
        else:
            prev = add_m.get(head(pair))
            if (prev is None):
                return pair
            else:
                sum_2 = (tail(prev) + tail(pair))
                if al_truthy(xa_air_l_fixnum_fits(sum_2)):
                    return cons(head(prev), sum_2)
                else:
                    return pair

# Folds `(l.loadx (type T) base (l.add x k) sc [d])` into `(l.loadx (type T) base x sc (d + k*sc))` when disp is 0..4095.
# local
def xa_air_opt_l_idx_fold_loadx(ins, args, add_m):
    n = xa_list_len(args)
    if ((n < 4) or
        (n > 5) or
        (not al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-type"))) or
        (not al_eq(xa_air_v_op_tag(nth(2, args)), sym("var"))) or
        (not al_eq(xa_air_v_op_tag(nth(3, args)), sym("imm-i")))):
        return None
    else:
        hit = add_m.get(xa_air_v_op_arg1(nth(2, args)))
        sc = xa_air_v_op_arg1(nth(3, args))
        d = (0 if al_num_eq(n, 4) else (xa_air_v_op_arg1(nth(4, args)) if al_eq(xa_air_v_op_tag(nth(4, args)), sym("imm-i")) else None))
        if ((hit is None) or
            (d is None) or
            (not numberp(sc)) or
            (not numberp(d)) or
            f64p(d) or
            (not (al_num_eq(sc, 1) or al_num_eq(sc, 2) or al_num_eq(sc, 4) or al_num_eq(sc, 8)))):
            return None
        else:
            nd = (d + (tail(hit) * sc))
            if ((nd >= 0) and (nd <= 4095)):
                return xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    "l.loadx",
                    [nth(0, args), nth(1, args), [sym("var"), head(hit)], nth(3, args), [sym("imm-i"), nd]],
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                )
            else:
                return None

# Folds `(l.storex (type T) base (l.add x k) sc [d] val)` into `(l.storex (type T) base x sc (d + k*sc) val)`.
# local
def xa_air_opt_l_idx_fold_storex(ins, args, add_m):
    n = xa_list_len(args)
    if ((n < 5) or
        (n > 6) or
        (not al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-type"))) or
        (not al_eq(xa_air_v_op_tag(nth(2, args)), sym("var"))) or
        (not al_eq(xa_air_v_op_tag(nth(3, args)), sym("imm-i")))):
        return None
    else:
        hit = add_m.get(xa_air_v_op_arg1(nth(2, args)))
        sc = xa_air_v_op_arg1(nth(3, args))
        d = (0 if al_num_eq(n, 5) else (xa_air_v_op_arg1(nth(4, args)) if al_eq(xa_air_v_op_tag(nth(4, args)), sym("imm-i")) else None))
        vop = (nth(5, args) if al_num_eq(n, 6) else nth(4, args))
        if ((hit is None) or
            (d is None) or
            (not numberp(sc)) or
            (not numberp(d)) or
            f64p(d) or
            (not (al_num_eq(sc, 1) or al_num_eq(sc, 2) or al_num_eq(sc, 4) or al_num_eq(sc, 8)))):
            return None
        else:
            nd = (d + (tail(hit) * sc))
            if ((nd >= 0) and (nd <= 4095)):
                return xa_air_mk_inst(
                    None,
                    "l.storex",
                    [nth(0, args), nth(1, args), [sym("var"), head(hit)], nth(3, args), [sym("imm-i"), nd], vop],
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                )
            else:
                return None

# Rewrites one block's indexed loads and stores without crossing any safepoint barrier.
# local
def xa_air_opt_l_idx_insts(insts: list[Any], i: int, n: int, add_m, acc, chg):
    if (i >= n):
        return cons((xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts), chg)
    else:
        ins = al_vec_ref(insts, i)
        op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        attrs = xa_air_inst_attrs(ins)
        dsts = xa_air_inst_dsts(ins)
        rw = (None if al_num_eq(al_len(add_m), 0) else (xa_air_opt_l_idx_fold_loadx(ins, args, add_m) if al_equal(op, "l.loadx") else (xa_air_opt_l_idx_fold_storex(ins, args, add_m) if al_equal(op, "l.storex") else None)))
        ins1 = (ins if (rw is None) else rw)
        chg1 = (chg if al_truthy(chg) else al_bool((not (rw is None))))
        nacc = (cons(ins1, acc) if al_truthy(chg) else (cons(ins1, xa_air_opt_gvn_prefix(insts, 0, i, None)) if (not (rw is None)) else None))
        nadd = ({} if (al_equal(op, "h.arena.exit") or
            (al_truthy(xa_air_opt_gvn_barrier_p(op, attrs)) and
                (not al_truthy(xa_air_opt_gvn_store_only_p(op, attrs))))) else ((
            lambda e:
                (add_m if (e is None) else map_put(add_m, xa_air_v_dst_name(head(dsts)), e))
        )(xa_air_opt_l_idx_add_entry(op, args, add_m)) if ((al_equal(op, "l.add") or al_equal(op, "l.sub")) and
            pairp(dsts) and
            (tail(dsts) is None) and
            al_equal(xa_air_v_dst_type(head(dsts)), "i64")) else add_m))
        return xa_air_opt_l_idx_insts(insts, al_wrap((i + 1)), n, nadd, nacc, chg1)

# Applies `xa-air-opt-l-idx-insts` across blocks `b..nb-1`, returning `(blocks . changed)`.
# local
def xa_air_opt_l_idx_blks(blocks: list[Any], b: int, nb: int, acc, chg):
    if (b >= nb):
        return cons((xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else blocks), chg)
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        r = xa_air_opt_l_idx_insts(insts, 0, al_len(insts), {}, None, None)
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
        return xa_air_opt_l_idx_blks(blocks, al_wrap((b + 1)), nb, cons(nblk, acc), (chg if al_truthy(chg) else tail(r)))

# Post-loop `-O2` pass folding intra-block `(l.add x k)` offsets directly into `l.loadx`/`l.storex` displacements.
def xa_air_opt_l_idx_disp_fn(fn):
    if (not al_truthy(xa_air_opt_loop_enabled_p(fn))):
        return fn
    else:
        blocks = xa_air_fn_blocks(fn)
        r = xa_air_opt_l_idx_blks(blocks, 0, al_len(blocks), None, None)
        if (not al_truthy(tail(r))):
            return fn
        else:
            return xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(fn, head(r), xa_air_fn_blkidx(fn)))

# True when `insts[i..n)` contains an overflow-checked arithmetic op (`l.add.ovf`, `l.sub.ovf`, `l.mul.ovf`).
# local
def xa_air_opt_l_has_ovf_p(insts: list[Any], i: int, n: int):
    if (i >= n):
        return None
    else:
        op = xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i)))
        if (al_equal(op, "l.add.ovf") or al_equal(op, "l.sub.ovf") or al_equal(op, "l.mul.ovf")):
            return True
        else:
            return xa_air_opt_l_has_ovf_p(insts, al_wrap((i + 1)), n)

# Canonical string representation of one scalar operand (`var` or `imm-i`) for intra-block CSE keys, else nil.
# local
def xa_air_opt_l_ovf_op_str(opnd):
    tg = xa_air_v_op_tag(opnd)
    if al_eq(tg, sym("var")):
        return ("v:" + xa_air_v_op_arg1(opnd))
    elif al_eq(tg, sym("imm-i")):
        return ("i:" + str(xa_air_v_op_arg1(opnd)))
    elif al_eq(tg, sym("imm-type")):
        return ("t:" + str(xa_air_v_op_arg1(opnd)))
    else:
        return None

# Lexicographic `a > b` over strings in pure Stage-0 Lisp for canonicalizing commutative CSE keys.
# local
def xa_air_opt_l_ovf_str_gt_loop(a: str, b: str, i: int, na: int, nb: int) -> bool:
    if (i >= na):
        return None
    elif (i >= nb):
        return True
    else:
        ca = al_at(a, i)
        cb = al_at(b, i)
        if (ca > cb):
            return True
        elif (ca < cb):
            return None
        else:
            return xa_air_opt_l_ovf_str_gt_loop(a, b, al_wrap((i + 1)), na, nb)

# Builds a canonical key for a 1- or 2-arg pure op, ordering commutative operands lexicographically.
# local
def xa_air_opt_l_ovf_key(op, args, comm_p):
    if (not pairp(args)):
        return None
    elif (tail(args) is None):
        s0 = xa_air_opt_l_ovf_op_str(head(args))
        if (s0 is None):
            return None
        else:
            return (op + "|" + s0)
    elif (tail(tail(args)) is None):
        s0 = xa_air_opt_l_ovf_op_str(nth(0, args))
        s1 = xa_air_opt_l_ovf_op_str(nth(1, args))
        if ((s0 is None) or (s1 is None)):
            return None
        elif (al_truthy(comm_p) and
            al_truthy(xa_air_opt_l_ovf_str_gt_loop(s0, s1, 0, al_len(s0), al_len(s1)))):
            return (op + "|" + s1 + "|" + s0)
        else:
            return (op + "|" + s0 + "|" + s1)
    else:
        return None

# Merges two small variable sets (maps `v -> t`) up to cap 48 for `l.and`/`l.or` idempotence tracking.
# local
def xa_air_opt_l_ovf_set_merge(ks, m, cap):
    if ((ks is None) or (al_len(m) >= cap)):
        return m
    else:
        return xa_air_opt_l_ovf_set_merge(tail(ks), map_put(m, head(ks), True), cap)

# Returns the combined operand set of `(op va vb)` for associative/idempotent `l.and` or `l.or`.
# local
def xa_air_opt_l_ovf_chain_set(va, vb, cm):
    sa = cm.get(va)
    sb = cm.get(vb)
    m0 = map_put(map_put(({} if (sa is None) else sa), va, True), vb, True)
    if (sb is None):
        return m0
    else:
        return xa_air_opt_l_ovf_set_merge(map_keys(sb), m0, 48)

# Checks whether `(l.and va vb)` or `(l.or va vb)` is redundant with an operand already folded into the chain.
# local
def xa_air_opt_l_ovf_idemp(a0, a1, cm):
    if (al_eq(xa_air_v_op_tag(a0), sym("var")) and al_eq(xa_air_v_op_tag(a1), sym("var"))):
        va = xa_air_v_op_arg1(a0)
        vb = xa_air_v_op_arg1(a1)
        sa = cm.get(va)
        sb = cm.get(vb)
        if al_equal(va, vb):
            return a0
        elif ((not (sa is None)) and (vb in sa)):
            return a0
        elif ((not (sb is None)) and (va in sb)):
            return a1
        else:
            return None
    else:
        return None

# Classifies pure 1-result ops eligible for intra-block CSE alongside `*.ovf` dispatch deduplication.
# local
def xa_air_opt_l_ovf_pure_comm(op):
    if (al_equal(op, "l.add") or
        al_equal(op, "l.mul") or
        al_equal(op, "l.and") or
        al_equal(op, "l.or") or
        al_equal(op, "l.eq") or
        al_equal(op, "l.ne")):
        return sym("comm")
    elif (al_equal(op, "l.zext") or
        al_equal(op, "l.sub") or
        al_equal(op, "l.lt") or
        al_equal(op, "l.le") or
        al_equal(op, "l.gt") or
        al_equal(op, "l.ge") or
        al_equal(op, "l.ult") or
        al_equal(op, "l.ule") or
        al_equal(op, "l.ugt") or
        al_equal(op, "l.uge") or
        al_equal(op, "l.sar") or
        al_equal(op, "l.shl")):
        return sym("ord")
    else:
        return None

# Deduplicates 2-result `*.ovf`, 1-result pure ops, and redundant `l.and`/`l.or` chain ops inside one block.
# local
def xa_air_opt_l_ovf_insts(insts: list[Any], i: int, n: int, subst, ovf_m, pure_m, and_m, or_m, acc, chg):
    if (i >= n):
        return [(xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts), subst, chg]
    else:
        orig = al_vec_ref(insts, i)
        ins = (orig if al_num_eq(al_len(subst), 0) else xa_air_opt_subst_inst(orig, subst))
        sub_chg = al_bool((not al_eq(ins, orig)))
        op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        dsts = xa_air_inst_dsts(ins)
        attrs = xa_air_inst_attrs(ins)
        nacc_keep = (cons(ins, acc) if al_truthy(chg) else (cons(ins, xa_air_opt_gvn_prefix(insts, 0, i, None)) if al_truthy(sub_chg) else None))
        chg_keep = (chg if al_truthy(chg) else sub_chg)
        if (al_equal(op, "h.arena.exit") or
            (al_truthy(xa_air_opt_gvn_barrier_p(op, attrs)) and
                (not al_truthy(xa_air_opt_gvn_store_only_p(op, attrs))))):
            return xa_air_opt_l_ovf_insts(insts, al_wrap((i + 1)), n, subst, {}, {}, {}, {}, nacc_keep, chg_keep)
        elif ((attrs is None) and
            (al_equal(op, "l.add.ovf") or al_equal(op, "l.sub.ovf") or al_equal(op, "l.mul.ovf")) and
            pairp(dsts) and
            pairp(tail(dsts)) and
            (tail(tail(dsts)) is None)):
            k = xa_air_opt_l_ovf_key(op, args, al_bool((not al_equal(op, "l.sub.ovf"))))
            hit = (None if (k is None) else ovf_m.get(k))
            d0 = xa_air_v_dst_name(nth(0, dsts))
            d1 = xa_air_v_dst_name(nth(1, dsts))
            if (not (hit is None)):
                return xa_air_opt_l_ovf_insts(insts, al_wrap((i + 1)), n, map_put(map_put(subst, d0, [sym("var"), head(hit)]), d1, [sym("var"), tail(hit)]), ovf_m, pure_m, and_m, or_m, (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None)), True)
            else:
                return xa_air_opt_l_ovf_insts(insts, al_wrap((i + 1)), n, subst, (ovf_m if (k is None) else map_put(ovf_m, k, cons(d0, d1))), pure_m, and_m, or_m, nacc_keep, chg_keep)
        elif ((attrs is None) and pairp(dsts) and (tail(dsts) is None)):
            d0 = xa_air_v_dst_name(head(dsts))
            is_and = (al_equal(op, "l.and") and (pairp(args) and pairp(tail(args))))
            is_or = (al_equal(op, "l.or") and (pairp(args) and pairp(tail(args))))
            idemp = (xa_air_opt_l_ovf_idemp(nth(0, args), nth(1, args), and_m) if al_truthy(is_and) else (xa_air_opt_l_ovf_idemp(nth(0, args), nth(1, args), or_m) if al_truthy(is_or) else None))
            pk = (None if (not (idemp is None)) else xa_air_opt_l_ovf_pure_comm(op))
            k = (None if (pk is None) else xa_air_opt_l_ovf_key(op, args, al_eq(pk, sym("comm"))))
            hit = (None if (k is None) else pure_m.get(k))
            if (not (idemp is None)):
                return xa_air_opt_l_ovf_insts(insts, al_wrap((i + 1)), n, map_put(subst, d0, idemp), ovf_m, pure_m, and_m, or_m, (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None)), True)
            elif (not (hit is None)):
                return xa_air_opt_l_ovf_insts(insts, al_wrap((i + 1)), n, map_put(subst, d0, [sym("var"), hit]), ovf_m, pure_m, and_m, or_m, (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None)), True)
            else:
                npure = (pure_m if (k is None) else map_put(pure_m, k, d0))
                nand = (
                    map_put(and_m, d0, xa_air_opt_l_ovf_chain_set(xa_air_v_op_arg1(nth(0, args)), xa_air_v_op_arg1(nth(1, args)), and_m))
                    if (al_truthy(is_and) and
                        al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) and
                        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")))
                    else and_m
                )
                nor = (
                    map_put(or_m, d0, xa_air_opt_l_ovf_chain_set(xa_air_v_op_arg1(nth(0, args)), xa_air_v_op_arg1(nth(1, args)), or_m))
                    if (al_truthy(is_or) and
                        al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) and
                        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")))
                    else or_m
                )
                return xa_air_opt_l_ovf_insts(insts, al_wrap((i + 1)), n, subst, ovf_m, npure, nand, nor, nacc_keep, chg_keep)
        else:
            return xa_air_opt_l_ovf_insts(insts, al_wrap((i + 1)), n, subst, ovf_m, pure_m, and_m, or_m, nacc_keep, chg_keep)

# Walks blocks `b..nb-1`, running `xa-air-opt-l-ovf-insts` on any block that contains a `*.ovf` instruction.
# local
def xa_air_opt_l_ovf_blks(blocks: list[Any], b: int, nb: int, gsubst, acc, chg):
    if (b >= nb):
        return [(xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else blocks), gsubst, chg]
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        ni = al_len(insts)
        if (not al_truthy(xa_air_opt_l_has_ovf_p(insts, 0, ni))):
            return xa_air_opt_l_ovf_blks(blocks, al_wrap((b + 1)), nb, gsubst, cons(blk, acc), chg)
        else:
            r = xa_air_opt_l_ovf_insts(insts, 0, ni, gsubst, {}, {}, {}, {}, None, None)
            nsubst = nth(1, r)
            term0 = xa_air_blk_term(blk)
            nterm = (term0 if al_num_eq(al_len(nsubst), 0) else xa_air_opt_subst_term(term0, nsubst))
            bchg = al_or(nth(2, r), lambda: al_bool((not al_eq(nterm, term0))))
            nblk = (
                xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    nth(0, r),
                    nterm,
                    xa_air_blk_attrs(blk)
                )
                if al_truthy(bchg)
                else blk
            )
            return xa_air_opt_l_ovf_blks(blocks, al_wrap((b + 1)), nb, nsubst, cons(nblk, acc), (chg if al_truthy(chg) else bchg))

# Post-loop `-O2` pass deduplicating 2-result `*.ovf` arithmetic and redundant `l.and`/`l.or` chains in dispatch blocks.
def xa_air_opt_l_ovf_cse_fn(fn):
    if (not al_truthy(xa_air_opt_loop_enabled_p(fn))):
        return fn
    else:
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        r = xa_air_opt_l_ovf_blks(blocks, 0, nb, {}, None, None)
        if (not al_truthy(nth(2, r))):
            return fn
        else:
            b1 = nth(0, r)
            gs = nth(1, r)
            b2 = (xa_air_opt_apply_subst_blks(b1, 0, nb, gs, None) if (al_len(gs) > 0) else b1)
            return xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(fn, b2, xa_air_fn_blkidx(fn)))

# True when any block of `blocks[b..nb)` contains an `l.fcmp` instruction (fast gate for `xa-air-opt-l-fabs-fn`).
# local
def xa_air_opt_l_fabs_has_fcmp_p(blocks: list[Any], b: int, nb: int):
    if (b >= nb):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        if al_truthy(xa_air_opt_l_fabs_insts_fcmp_p(insts, 0, al_len(insts))):
            return True
        else:
            return xa_air_opt_l_fabs_has_fcmp_p(blocks, al_wrap((b + 1)), nb)

# True when `insts[i..n)` contains an `l.fcmp` instruction.
# local
def xa_air_opt_l_fabs_insts_fcmp_p(insts: list[Any], i: int, n: int):
    if (i >= n):
        return None
    elif al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i))), "l.fcmp"):
        return True
    else:
        return xa_air_opt_l_fabs_insts_fcmp_p(insts, al_wrap((i + 1)), n)

# True when `op` is a `var` defined by `(l.bitcast (type f64) (i 0))` (exact IEEE-754 +0.0).
# local
def xa_air_opt_l_fabs_zero_p(op, valtbl, blocks):
    if (not al_eq(xa_air_v_op_tag(op), sym("var"))):
        return None
    else:
        ins = xa_air_opt_l_kgf_def(xa_air_v_op_arg1(op), valtbl, blocks)
        return (
            (
                (
                    lambda as_:
                        (
                            pairp(as_) and
                            (
                                pairp(tail(as_)) and
                                (
                                    al_bool((tail(tail(as_)) is None)) and
                                    (
                                        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
                                        (
                                            al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "f64") and
                                            (
                                                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
                                                al_equal(xa_air_v_op_arg1(nth(1, as_)), 0)
                                            )
                                        )
                                    )
                                )
                            )
                        )
                )(xa_air_inst_args(ins))
                if al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "l.bitcast")
                else None
            )
            if (not (ins is None))
            else None
        )

# Returns `(x-var z-var)` when `ins` is `(= (c b1) (l.fcmp (sym pred) (var x) (var z)))` with `z == +0.0`.
# local
def xa_air_opt_l_fabs_match_cmp(ins, pred, valtbl, blocks):
    if ((ins is None) or (not al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "l.fcmp"))):
        return None
    else:
        as_ = xa_air_inst_args(ins)
        if (pairp(as_) and
            pairp(tail(as_)) and
            pairp(tail(tail(as_))) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-sym")) and
            al_equal(str(xa_air_v_op_arg1(nth(0, as_))), pred) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
            al_truthy(xa_air_opt_l_fabs_zero_p(nth(2, as_), valtbl, blocks))):
            return cons(xa_air_v_op_arg1(nth(1, as_)), xa_air_v_op_arg1(nth(2, as_)))
        else:
            return None

# True when `ins` is `(= (nx f64) (l.fsub (var z) (var x)))`, returning `nx` or nil.
# local
def xa_air_opt_l_fabs_fsub_dst(ins, x, z):
    if ((ins is None) or (not al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "l.fsub"))):
        return None
    else:
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        if (pairp(ds) and
            (tail(ds) is None) and
            pairp(as_) and
            pairp(tail(as_)) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, as_)), z) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(1, as_)), x)):
            return xa_air_v_dst_name(head(ds))
        else:
            return None

# True when `ins` is `(= (nv val) (h.const nil))`, returning `nv` or nil.
# local
def xa_air_opt_l_fabs_nil_dst(ins):
    if ((ins is None) or (not al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), "h.const"))):
        return None
    else:
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        if (pairp(ds) and
            (tail(ds) is None) and
            pairp(as_) and
            al_eq(xa_air_v_op_tag(head(as_)), sym("imm-nil"))):
            return xa_air_v_dst_name(head(ds))
        else:
            return None

# Returns index where `xs` equals `(var vx)` and `ys` equals `(var vy)` with all other elements equal, else -1.
# local
def xa_air_opt_l_fabs_diff_pos(xs, ys, vx, vy, i: int, pos: int) -> int:
    if ((xs is None) and (ys is None)):
        return pos
    elif ((xs is None) or (ys is None)):
        return -1
    elif al_equal(head(xs), head(ys)):
        return xa_air_opt_l_fabs_diff_pos(tail(xs), tail(ys), vx, vy, al_wrap((i + 1)), pos)
    elif ((pos < 0) and al_equal(head(xs), [sym("var"), vx]) and al_equal(head(ys), [sym("var"), vy])):
        return xa_air_opt_l_fabs_diff_pos(tail(xs), tail(ys), vx, vy, al_wrap((i + 1)), i)
    else:
        return -1

# Replaces element `pos` of list `xs` with `nv`.
# local
def xa_air_opt_l_fabs_set_nth(xs, pos: int, nv, i: int, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_air_opt_l_fabs_set_nth(tail(xs), pos, nv, al_wrap((i + 1)), cons((nv if al_num_eq(i, pos) else head(xs)), acc))

# True when operand list `ops` references variable `vn` (directly, not inside blk-refs).
# local
def xa_air_opt_l_fabs_ops_has_p(ops, vn):
    if (ops is None):
        return None
    elif (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) and al_equal(xa_air_v_op_arg1(head(ops)), vn)):
        return True
    else:
        return xa_air_opt_l_fabs_ops_has_p(tail(ops), vn)

# Collects target block parameter names that receive `vn` across `blk-ref` args in `ops`, or `'bad` on non-f64/other use.
# local
def xa_air_opt_l_fabs_bref_targets(bargs, params, vn, acc):
    if ((bargs is None) or (params is None)):
        return acc
    elif (al_eq(xa_air_v_op_tag(head(bargs)), sym("var")) and
        al_equal(xa_air_v_op_arg1(head(bargs)), vn)):
        if al_equal(xa_air_v_param_type(head(params)), "f64"):
            return xa_air_opt_l_fabs_bref_targets(tail(bargs), tail(params), vn, cons(xa_air_v_param_name(head(params)), acc))
        else:
            return sym("bad")
    else:
        return xa_air_opt_l_fabs_bref_targets(tail(bargs), tail(params), vn, acc)

# Walks `insts[i..n)` checking that every use of `vn` is an `l.fcmp` instruction.
# local
def xa_air_opt_l_fabs_insts_fcmp_only_p(insts: list[Any], i: int, n: int, vn):
    if (i >= n):
        return True
    else:
        ins = al_vec_ref(insts, i)
        op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
        if (al_truthy(xa_air_opt_l_fabs_ops_has_p(xa_air_inst_args(ins), vn)) and
            (not al_equal(op, "l.fcmp"))):
            return None
        else:
            return xa_air_opt_l_fabs_insts_fcmp_only_p(insts, al_wrap((i + 1)), n, vn)

# Checks terminator uses of `vn` in block `blk`, pushing receiving `f64` block params onto `wl`, or returning `'bad`.
# local
def xa_air_opt_l_fabs_term_flow(term, vn, blocks, blkidx, wl):
    if (term is None):
        return wl
    else:
        op = xa_air_opt_licm_opstr(xa_air_term_op(term))
        args = xa_air_term_args(term)
        if (al_equal(op, "jump") or al_equal(op, "br")):
            return xa_air_opt_l_fabs_term_brefs(args, vn, blocks, blkidx, wl)
        elif al_truthy(xa_air_opt_licm_str_in_p(vn, xa_air_opt_licm_term_vars(args, None))):
            return sym("bad")
        else:
            return wl

# Walks `blk-ref` operands of a `jump`/`br` terminator collecting `f64` params receiving `vn`.
# local
def xa_air_opt_l_fabs_term_brefs(args, vn, blocks, blkidx, wl):
    if (args is None):
        return wl
    elif al_eq(xa_air_v_op_tag(head(args)), sym("blk-ref")):
        tid = blkidx.get(xa_air_v_op_arg1(head(args)))
        tblk = (None if (tid is None) else al_vec_ref(blocks, tid))
        r = (
            sym("bad")
            if (tblk is None)
            else xa_air_opt_l_fabs_bref_targets(xa_air_v_op_arg2(head(args)), xa_air_blk_params(tblk), vn, wl)
        )
        if al_eq(r, sym("bad")):
            return sym("bad")
        else:
            return xa_air_opt_l_fabs_term_brefs(tail(args), vn, blocks, blkidx, r)
    elif (al_eq(xa_air_v_op_tag(head(args)), sym("var")) and al_equal(xa_air_v_op_arg1(head(args)), vn)):
        return sym("bad")
    else:
        return xa_air_opt_l_fabs_term_brefs(tail(args), vn, blocks, blkidx, wl)

# Scans all blocks `b..nb-1` checking that `vn` only feeds `l.fcmp` and `f64` block params (returning new `wl` or `'bad`).
# local
def xa_air_opt_l_fabs_scan_one(blocks: list[Any], b: int, nb: int, blkidx, vn, wl):
    if (b >= nb):
        return wl
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        if (not al_truthy(xa_air_opt_l_fabs_insts_fcmp_only_p(insts, 0, al_len(insts), vn))):
            return sym("bad")
        else:
            wl1 = xa_air_opt_l_fabs_term_flow(xa_air_blk_term(blk), vn, blocks, blkidx, wl)
            if al_eq(wl1, sym("bad")):
                return sym("bad")
            else:
                return xa_air_opt_l_fabs_scan_one(blocks, al_wrap((b + 1)), nb, blkidx, vn, wl1)

# True when `vn` (and every `f64` block parameter it flows into) is ONLY ever used by `l.fcmp` (bit-exact for -0.0 & -NaN).
# local
def xa_air_opt_l_fabs_fcmp_only_p(wl, seen, blocks, blkidx, fuel: int):
    if (wl is None):
        return True
    elif (fuel <= 0):
        return None
    elif (head(wl) in seen):
        return xa_air_opt_l_fabs_fcmp_only_p(tail(wl), seen, blocks, blkidx, fuel)
    else:
        r = xa_air_opt_l_fabs_scan_one(blocks, 0, al_len(blocks), blkidx, head(wl), tail(wl))
        if al_eq(r, sym("bad")):
            return None
        else:
            return xa_air_opt_l_fabs_fcmp_only_p(r, map_put(seen, head(wl), True), blocks, blkidx, al_wrap((fuel - 1)))

# True when `cvar` in `blk` is an ordered `l.fcmp` (`olt`/`ole`/`ogt`/`oge`/`oeq`) involving `vn` (so NaN is always false).
# local
def xa_air_opt_l_fabs_ord_cmp_p(blk, cvar, vn):
    insts = xa_air_blk_insts(blk)
    ci = xa_air_opt_l_fmm_def(insts, al_wrap((al_len(insts) - 1)), cvar)
    if ((ci is None) or (not al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ci)), "l.fcmp"))):
        return None
    else:
        as_ = xa_air_inst_args(ci)
        pr = (
            str(xa_air_v_op_arg1(nth(0, as_)))
            if (pairp(as_) and al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-sym")))
            else ""
        )
        return (
            (
                al_equal(pr, "ogt") or
                (al_equal(pr, "oge") or (al_equal(pr, "olt") or (al_equal(pr, "ole") or al_equal(pr, "oeq"))))
            ) and
            (al_equal(nth(1, as_), [sym("var"), vn]) or al_equal(nth(2, as_), [sym("var"), vn]))
        )

# True when every use of `vn` in blocks `b..nb-1` is `l.fcmp` or on the TRUE arm of an ordered `l.fcmp` of `vn`
# (so a `-NaN` value can never escape `vn`, making Pattern B exact 3-arm `f64-abs` bit-identical to sign-bit clear).
# local
def xa_air_opt_l_fabs_no_nan_blks_p(blocks: list[Any], b: int, nb: int, vn):
    if (b >= nb):
        return True
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        if (not al_truthy(xa_air_opt_l_fabs_insts_fcmp_only_p(insts, 0, al_len(insts), vn))):
            return None
        else:
            op = ("" if (term is None) else xa_air_opt_licm_opstr(xa_air_term_op(term)))
            as_ = (None if (term is None) else xa_air_term_args(term))
            ok = (True if (term is None) else ((
                lambda in_t, in_f:
                    (
                        (
                            True
                            if (not al_truthy(in_t))
                            else xa_air_opt_l_fabs_ord_cmp_p(blk, xa_air_v_op_arg1(nth(0, as_)), vn)
                        )
                        if (not al_truthy(in_f))
                        else None
                    )
            )(xa_air_opt_l_fabs_ops_has_p(xa_air_v_op_arg2(nth(1, as_)), vn), xa_air_opt_l_fabs_ops_has_p(xa_air_v_op_arg2(nth(2, as_)), vn)) if (al_equal(op, "br") and
                al_num_eq(xa_list_len(as_), 3) and
                al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("blk-ref")) and
                al_eq(xa_air_v_op_tag(nth(2, as_)), sym("blk-ref"))) else al_bool((not al_truthy(xa_air_opt_licm_str_in_p(vn, xa_air_opt_licm_term_vars(as_, None)))))))
            if al_truthy(ok):
                return xa_air_opt_l_fabs_no_nan_blks_p(blocks, al_wrap((b + 1)), nb, vn)
            else:
                return None

# True when `b1` is the exact 3-inst f64-boxing return block: `(l.alloc 16 4312)`, `(l.store f64 p 8 f)`, `(l.tag p 5)`, `(ret r)`.
# local
def xa_air_opt_l_fabs_box_ret_p(b1):
    ins = xa_air_blk_insts(b1)
    tm = xa_air_blk_term(b1)
    if (not (al_num_eq(al_len(ins), 3) and
        (not (tm is None)) and
        al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tm)), "ret"))):
        return None
    else:
        i0 = ins[0]
        i1 = ins[1]
        i2 = ins[2]
        p0 = xa_air_sroa_dst1(i0)
        r2 = xa_air_sroa_dst1(i2)
        return (
            (
                (
                    (
                        (
                            (
                                (
                                    al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i2)), "l.tag") and
                                    (
                                        al_equal(xa_air_inst_args(i2), [[sym("var"), p0], [sym("imm-i"), 5]]) and
                                        al_equal(xa_air_term_args(tm), [[sym("var"), r2]])
                                    )
                                )
                                if al_truthy((
                                    lambda a1:
                                        (
                                            al_bool(al_num_eq(xa_list_len(a1), 4)) and
                                            (
                                                al_eq(xa_air_v_op_tag(nth(0, a1)), sym("imm-type")) and
                                                (
                                                    al_equal(str(xa_air_v_op_arg1(nth(0, a1))), "f64") and
                                                    (al_equal(nth(1, a1), [sym("var"), p0]) and al_equal(nth(2, a1), [sym("imm-i"), 8]))
                                                )
                                            )
                                        )
                                )(xa_air_inst_args(i1)))
                                else None
                            )
                            if al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i1)), "l.store")
                            else None
                        )
                        if al_equal(xa_air_inst_args(i0), [[sym("imm-i"), 16], [sym("imm-i"), 4312]])
                        else None
                    )
                    if al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i0)), "l.alloc")
                    else None
                )
                if (not (r2 is None))
                else None
            )
            if (not (p0 is None))
            else None
        )

# True when `blk` is a shadow-box nil-check block: `(= (w i64) (l.val.bits sb))`, `(= (k b1) (l.eq w (i 7)))`,
# `(br k box_b ret_b)` where `box_b` boxes the companion f64 and returns it and `ret_b` returns `sb`.
# local
def xa_air_opt_l_fabs_nil_check_blk_p(blk, sb, blocks, blkidx):
    insts = xa_air_blk_insts(blk)
    ni = al_len(insts)
    term = xa_air_blk_term(blk)
    if (not (al_num_eq(ni, 2) and
        (not (term is None)) and
        al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "br"))):
        return None
    else:
        i0 = insts[0]
        i1 = insts[1]
        d0 = xa_air_sroa_dst1(i0)
        d1 = xa_air_sroa_dst1(i1)
        ta = xa_air_term_args(term)
        t1 = (
            blkidx.get(xa_air_v_op_arg1(nth(1, ta)))
            if (al_num_eq(xa_list_len(ta), 3) and al_eq(xa_air_v_op_tag(nth(1, ta)), sym("blk-ref")))
            else None
        )
        t2 = (
            blkidx.get(xa_air_v_op_arg1(nth(2, ta)))
            if (al_num_eq(xa_list_len(ta), 3) and al_eq(xa_air_v_op_tag(nth(2, ta)), sym("blk-ref")))
            else None
        )
        return (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        lambda b1:
                                            (
                                                lambda b2:
                                                    (
                                                        lambda tm2:
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            xa_air_opt_l_fabs_box_ret_p(b1)
                                                                            if al_equal(xa_air_term_args(tm2), [[sym("var"), sb]])
                                                                            else None
                                                                        )
                                                                        if al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tm2)), "ret")
                                                                        else None
                                                                    )
                                                                    if (not (tm2 is None))
                                                                    else None
                                                                )
                                                                if al_num_eq(al_len(xa_air_blk_insts(b2)), 0)
                                                                else None
                                                            )
                                                    )(xa_air_blk_term(b2))
                                            )(al_vec_ref(blocks, t2))
                                    )(al_vec_ref(blocks, t1))
                                    if (not (t2 is None))
                                    else None
                                )
                                if (not (t1 is None))
                                else None
                            )
                            if al_equal(nth(0, ta), [sym("var"), d1])
                            else None
                        )
                        if al_equal(xa_air_inst_args(i1), [[sym("var"), d0], [sym("imm-i"), 7]])
                        else None
                    )
                    if al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i1)), "l.eq")
                    else None
                )
                if al_equal(xa_air_inst_args(i0), [[sym("var"), sb]])
                else None
            )
            if al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i0)), "l.val.bits")
            else None
        )

# True when `blk` is a bare `(ret sb)` block entered solely as the non-nil return arm of a verified nil-check block.
# local
def xa_air_opt_l_fabs_sb_ret_blk_p(blk, sb, blocks, blkidx):
    tm = xa_air_blk_term(blk)
    return (
        (
            (
                (
                    xa_air_opt_l_fabs_any_nil_check_for_p(blocks, 0, al_len(blocks), xa_air_blk_name(blk), sb, blkidx)
                    if al_equal(xa_air_term_args(tm), [[sym("var"), sb]])
                    else None
                )
                if al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tm)), "ret")
                else None
            )
            if (not (tm is None))
            else None
        )
        if al_num_eq(al_len(xa_air_blk_insts(blk)), 0)
        else None
    )

# True when some block in `blocks[b..nb)` is a verified shadow-box nil-check for `sb` targeting `rname` on false.
# local
def xa_air_opt_l_fabs_any_nil_check_for_p(blocks: list[Any], b: int, nb: int, rname, sb, blkidx):
    if (b >= nb):
        return None
    else:
        blk = al_vec_ref(blocks, b)
        tm = xa_air_blk_term(blk)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tm)), "br"))
            else None
        )
        if (al_num_eq(xa_list_len(ta), 3) and
            al_eq(xa_air_v_op_tag(nth(2, ta)), sym("blk-ref")) and
            al_equal(xa_air_v_op_arg1(nth(2, ta)), rname) and
            al_truthy(xa_air_opt_l_fabs_nil_check_blk_p(blk, sb, blocks, blkidx))):
            return True
        else:
            return xa_air_opt_l_fabs_any_nil_check_for_p(blocks, al_wrap((b + 1)), nb, rname, sb, blkidx)

# Collects `val` block params receiving `sb` across `blk-ref`s, returning `'bad` on any other use.
# local
def xa_air_opt_l_fabs_sb_scan(blocks: list[Any], b: int, nb: int, blkidx, sb, wl):
    if (b >= nb):
        return wl
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        ni = al_len(insts)
        used_i = xa_air_opt_l_fabs_insts_has_p(insts, 0, ni, sb)
        if (al_truthy(used_i) and
            (not al_truthy(xa_air_opt_l_fabs_nil_check_blk_p(blk, sb, blocks, blkidx)))):
            return sym("bad")
        elif al_truthy(used_i):
            return xa_air_opt_l_fabs_sb_scan(blocks, al_wrap((b + 1)), nb, blkidx, sb, wl)
        elif al_truthy(xa_air_opt_l_fabs_sb_ret_blk_p(blk, sb, blocks, blkidx)):
            return xa_air_opt_l_fabs_sb_scan(blocks, al_wrap((b + 1)), nb, blkidx, sb, wl)
        else:
            term = xa_air_blk_term(blk)
            op = ("" if (term is None) else xa_air_opt_licm_opstr(xa_air_term_op(term)))
            as_ = (None if (term is None) else xa_air_term_args(term))
            if ((term is None) or al_equal(op, "jump") or al_equal(op, "br")):
                wl1 = xa_air_opt_l_fabs_sb_brefs(as_, sb, blocks, blkidx, wl)
                if al_eq(wl1, sym("bad")):
                    return sym("bad")
                else:
                    return xa_air_opt_l_fabs_sb_scan(blocks, al_wrap((b + 1)), nb, blkidx, sb, wl1)
            elif al_truthy(xa_air_opt_licm_str_in_p(sb, xa_air_opt_licm_term_vars(as_, None))):
                return sym("bad")
            else:
                return xa_air_opt_l_fabs_sb_scan(blocks, al_wrap((b + 1)), nb, blkidx, sb, wl)

# True when any instruction in `insts[i..n)` reads `vn`.
# local
def xa_air_opt_l_fabs_insts_has_p(insts: list[Any], i: int, n: int, vn):
    if (i >= n):
        return None
    elif al_truthy(xa_air_opt_l_fabs_ops_has_p(xa_air_inst_args(al_vec_ref(insts, i)), vn)):
        return True
    else:
        return xa_air_opt_l_fabs_insts_has_p(insts, al_wrap((i + 1)), n, vn)

# Collects `val` block params receiving `sb` across `blk-ref` operands.
# local
def xa_air_opt_l_fabs_sb_brefs(args, sb, blocks, blkidx, wl):
    if (args is None):
        return wl
    elif al_eq(xa_air_v_op_tag(head(args)), sym("blk-ref")):
        tid = blkidx.get(xa_air_v_op_arg1(head(args)))
        tblk = (None if (tid is None) else al_vec_ref(blocks, tid))
        r = (
            sym("bad")
            if (tblk is None)
            else xa_air_opt_l_fabs_sb_params(xa_air_v_op_arg2(head(args)), xa_air_blk_params(tblk), sb, wl)
        )
        if al_eq(r, sym("bad")):
            return sym("bad")
        else:
            return xa_air_opt_l_fabs_sb_brefs(tail(args), sb, blocks, blkidx, r)
    elif (al_eq(xa_air_v_op_tag(head(args)), sym("var")) and al_equal(xa_air_v_op_arg1(head(args)), sb)):
        return sym("bad")
    else:
        return xa_air_opt_l_fabs_sb_brefs(tail(args), sb, blocks, blkidx, wl)

# Collects `val` params receiving `sb` in one edge argument list.
# local
def xa_air_opt_l_fabs_sb_params(bargs, params, sb, wl):
    if ((bargs is None) or (params is None)):
        return wl
    elif (al_eq(xa_air_v_op_tag(head(bargs)), sym("var")) and
        al_equal(xa_air_v_op_arg1(head(bargs)), sb)):
        if al_equal(xa_air_v_param_type(head(params)), "val"):
            return xa_air_opt_l_fabs_sb_params(tail(bargs), tail(params), sb, cons(xa_air_v_param_name(head(params)), wl))
        else:
            return sym("bad")
    else:
        return xa_air_opt_l_fabs_sb_params(tail(bargs), tail(params), sb, wl)

# True when `sb` is strictly a shadow-box `val` phi only checked against `nil` before boxing on exit.
# local
def xa_air_opt_l_fabs_shadow_nil_p(wl, seen, blocks, blkidx, fuel: int):
    if (wl is None):
        return True
    elif (fuel <= 0):
        return None
    elif (head(wl) in seen):
        return xa_air_opt_l_fabs_shadow_nil_p(tail(wl), seen, blocks, blkidx, fuel)
    else:
        r = xa_air_opt_l_fabs_sb_scan(blocks, 0, al_len(blocks), blkidx, head(wl), tail(wl))
        if al_eq(r, sym("bad")):
            return None
        else:
            return xa_air_opt_l_fabs_shadow_nil_p(r, map_put(seen, head(wl), True), blocks, blkidx, al_wrap((fuel - 1)))

# Matches Pattern A (2-arm `x < 0 ? 0 - x : x` with `fcmp`-only uses) or Pattern B (3-arm exact `f64-abs` with
# no-NaN-escape uses and optional shadow-box nil param) on block `blk`; returns `(kind x jname args pos)` or nil.
# local
def xa_air_opt_l_fabs_match(blk, blocks, blkidx, valtbl, pred_cnt):
    term = xa_air_blk_term(blk)
    ta = (
        xa_air_term_args(term)
        if ((not (term is None)) and al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "br"))
        else None
    )
    cvar = (
        xa_air_v_op_arg1(nth(0, ta))
        if (al_num_eq(xa_list_len(ta), 3) and
            al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(1, ta)), sym("blk-ref")) and
            al_eq(xa_air_v_op_tag(nth(2, ta)), sym("blk-ref")))
        else None
    )
    insts = xa_air_blk_insts(blk)
    ci = (None if (cvar is None) else xa_air_opt_l_fmm_def(insts, al_wrap((al_len(insts) - 1)), cvar))
    xz = xa_air_opt_l_fabs_match_cmp(ci, "olt", valtbl, blocks)
    tref = (None if (xz is None) else nth(1, ta))
    fref = (None if (xz is None) else nth(2, ta))
    tid = (
        blkidx.get(xa_air_v_op_arg1(tref))
        if ((not (tref is None)) and (xa_air_v_op_arg2(tref) is None))
        else None
    )
    tblk = (
        al_vec_ref(blocks, tid)
        if ((not (tid is None)) and
            (not al_num_eq(tid, xa_air_blk_id(blk))) and
            al_equal(pred_cnt.get(tid), 1) and
            (xa_air_blk_params(al_vec_ref(blocks, tid)) is None))
        else None
    )
    if (tblk is None):
        return None
    else:
        x = head(xz)
        z = tail(xz)
        tins = xa_air_blk_insts(tblk)
        tni = al_len(tins)
        ttm = xa_air_blk_term(tblk)
        tjump = (
            al_bool((not (ttm is None))) and
            (
                al_equal(xa_air_opt_licm_opstr(xa_air_term_op(ttm)), "jump") and
                (
                    pairp(xa_air_term_args(ttm)) and
                    al_eq(xa_air_v_op_tag(head(xa_air_term_args(ttm))), sym("blk-ref"))
                )
            )
        )
        tjref = (head(xa_air_term_args(ttm)) if al_truthy(tjump) else None)
        nx = (
            xa_air_opt_l_fabs_fsub_dst(tins[0], x, z)
            if (al_truthy(tjump) and (tni >= 1) and (tni <= 2))
            else None
        )
        if (nx is None):
            return None
        elif (al_num_eq(tni, 1) and al_equal(xa_air_v_op_arg1(tjref), xa_air_v_op_arg1(fref))):
            pos = xa_air_opt_l_fabs_diff_pos(xa_air_v_op_arg2(tjref), xa_air_v_op_arg2(fref), nx, x, 0, -1)
            jid = (blkidx.get(xa_air_v_op_arg1(tjref)) if (pos >= 0) else None)
            jp = (None if (jid is None) else nth(pos, xa_air_blk_params(al_vec_ref(blocks, jid))))
            if ((not (jp is None)) and
                al_equal(xa_air_v_param_type(jp), "f64") and
                al_truthy(xa_air_opt_l_fabs_fcmp_only_p([xa_air_v_param_name(jp)], {}, blocks, blkidx, 64))):
                return [sym("a"), x, xa_air_v_op_arg1(tjref), xa_air_v_op_arg2(fref), pos]
            else:
                return None
        elif (xa_air_v_op_arg2(fref) is None):
            return xa_air_opt_l_fabs_match_b(xa_air_blk_id(blk), tid, x, z, nx, tins, tni, tjref, fref, blocks, blkidx, valtbl, pred_cnt)
        else:
            return None

# True when `zblk`'s 1-inst shadow-box value `zb` is either `(h.const nil)` or `(h.const (data f64_...))`.
# local
def xa_air_opt_l_fabs_zbox_ok_p(zblk, zargs):
    if (not (pairp(zargs) and
        pairp(tail(zargs)) and
        (tail(tail(zargs)) is None) and
        al_eq(xa_air_v_op_tag(nth(1, zargs)), sym("var")))):
        return None
    else:
        zins = xa_air_blk_insts(zblk)
        zni = al_len(zins)
        zbv = xa_air_v_op_arg1(nth(1, zargs))
        if (not al_num_eq(zni, 1)):
            return None
        else:
            i0 = zins[0]
            as_ = xa_air_inst_args(i0)
            return (
                (
                    (
                        (
                            True
                            if al_eq(xa_air_v_op_tag(head(as_)), sym("imm-nil"))
                            else (
                                string_eq_at(str(xa_air_v_op_arg1(head(as_))), 0, "f64_")
                                if al_eq(xa_air_v_op_tag(head(as_)), sym("imm-data"))
                                else None
                            )
                        )
                        if pairp(as_)
                        else None
                    )
                    if al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i0)), "h.const")
                    else None
                )
                if al_equal(xa_air_sroa_dst1(i0), zbv)
                else None
            )

# Matches Pattern B (`els_blk` testing `x == 0.0` -> `zero_blk` -> `J`) and checks NaN non-escape + shadow box.
# local
def xa_air_opt_l_fabs_match_b(bid: int, tid: int, x, z, nx, tins: list[Any], tni: int, tjref, fref, blocks, blkidx, valtbl, pred_cnt):
    fid = blkidx.get(xa_air_v_op_arg1(fref))
    fblk = (
        al_vec_ref(blocks, fid)
        if ((not (fid is None)) and
            (not al_num_eq(fid, bid)) and
            (not al_num_eq(fid, tid)) and
            al_equal(pred_cnt.get(fid), 1) and
            (xa_air_blk_params(al_vec_ref(blocks, fid)) is None))
        else None
    )
    fins = (None if (fblk is None) else xa_air_blk_insts(fblk))
    fni = (0 if (fins is None) else al_len(fins))
    ftm = (None if (fblk is None) else xa_air_blk_term(fblk))
    fta = (
        xa_air_term_args(ftm)
        if ((not (ftm is None)) and al_equal(xa_air_opt_licm_opstr(xa_air_term_op(ftm)), "br"))
        else None
    )
    eq_xz = (
        xa_air_opt_l_fabs_match_cmp(fins[0], "oeq", valtbl, blocks)
        if ((fni >= 1) and
            (fni <= 2) and
            al_num_eq(xa_list_len(fta), 3) and
            al_eq(xa_air_v_op_tag(nth(0, fta)), sym("var")))
        else None
    )
    c2v = (None if (eq_xz is None) else xa_air_sroa_dst1(fins[0]))
    zref = (
        nth(1, fta)
        if ((not (c2v is None)) and
            al_equal(xa_air_v_op_arg1(nth(0, fta)), c2v) and
            al_equal(head(eq_xz), x) and
            al_equal(tail(eq_xz), z) and
            al_eq(xa_air_v_op_tag(nth(1, fta)), sym("blk-ref")) and
            (xa_air_v_op_arg2(nth(1, fta)) is None) and
            al_eq(xa_air_v_op_tag(nth(2, fta)), sym("blk-ref")))
        else None
    )
    jnm = xa_air_v_op_arg1(tjref)
    zid = (
        blkidx.get(xa_air_v_op_arg1(zref))
        if ((not (zref is None)) and al_equal(xa_air_v_op_arg1(nth(2, fta)), jnm))
        else None
    )
    zblk = (
        al_vec_ref(blocks, zid)
        if ((not (zid is None)) and
            (not al_num_eq(zid, bid)) and
            (not al_num_eq(zid, tid)) and
            (not al_num_eq(zid, fid)) and
            al_equal(pred_cnt.get(zid), 1) and
            (xa_air_blk_params(al_vec_ref(blocks, zid)) is None))
        else None
    )
    ztm = (None if (zblk is None) else xa_air_blk_term(zblk))
    zjref = (
        head(xa_air_term_args(ztm))
        if ((not (ztm is None)) and
            al_equal(xa_air_opt_licm_opstr(xa_air_term_op(ztm)), "jump") and
            pairp(xa_air_term_args(ztm)) and
            al_eq(xa_air_v_op_tag(head(xa_air_term_args(ztm))), sym("blk-ref")))
        else None
    )
    jid = (
        blkidx.get(jnm)
        if ((not (zjref is None)) and al_equal(xa_air_v_op_arg1(zjref), jnm))
        else None
    )
    jps = (None if (jid is None) else xa_air_blk_params(al_vec_ref(blocks, jid)))
    if (jps is None):
        return None
    elif (al_num_eq(tni, 1) and
        al_num_eq(fni, 1) and
        al_num_eq(al_len(xa_air_blk_insts(zblk)), 0) and
        al_num_eq(xa_list_len(jps), 1) and
        al_equal(xa_air_v_param_type(head(jps)), "f64") and
        al_equal(xa_air_v_op_arg2(tjref), [[sym("var"), nx]]) and
        al_equal(xa_air_v_op_arg2(nth(2, fta)), [[sym("var"), x]]) and
        al_equal(xa_air_v_op_arg2(zjref), [[sym("var"), z]]) and
        al_truthy(xa_air_opt_l_fabs_no_nan_blks_p(blocks, 0, al_len(blocks), xa_air_v_param_name(head(jps))))):
        return [sym("b1"), x, jnm, None, 0]
    elif (al_num_eq(tni, 2) and
        al_num_eq(fni, 2) and
        al_num_eq(al_len(xa_air_blk_insts(zblk)), 1) and
        al_num_eq(xa_list_len(jps), 2) and
        al_equal(xa_air_v_param_type(nth(0, jps)), "f64") and
        al_equal(xa_air_v_param_type(nth(1, jps)), "val") and
        al_truthy((
            lambda tn, fn:
                (
                    (
                        (
                            (
                                (
                                    (
                                        xa_air_opt_l_fabs_zbox_ok_p(zblk, xa_air_v_op_arg2(zjref))
                                        if al_equal(head(xa_air_v_op_arg2(zjref)), [sym("var"), z])
                                        else None
                                    )
                                    if pairp(xa_air_v_op_arg2(zjref))
                                    else None
                                )
                                if al_equal(xa_air_v_op_arg2(nth(2, fta)), [[sym("var"), x], [sym("var"), fn]])
                                else None
                            )
                            if al_equal(xa_air_v_op_arg2(tjref), [[sym("var"), nx], [sym("var"), tn]])
                            else None
                        )
                        if (not (fn is None))
                        else None
                    )
                    if (not (tn is None))
                    else None
                )
        )(xa_air_opt_l_fabs_nil_dst(tins[1]), xa_air_opt_l_fabs_nil_dst(fins[1]))) and
        al_truthy(xa_air_opt_l_fabs_no_nan_blks_p(blocks, 0, al_len(blocks), xa_air_v_param_name(nth(0, jps)))) and
        al_truthy(xa_air_opt_l_fabs_shadow_nil_p([xa_air_v_param_name(nth(1, jps))], {}, blocks, blkidx, 64))):
        return [sym("b2"), x, jnm, None, 0]
    else:
        return None

# Emits branchless sign-bit clear (`l.bitcast i64`, `l.and 0x7fffffffffffffff`, `l.bitcast f64`) on block `blk`.
# local
def xa_air_opt_l_fabs_rewrite(blk, m, valtbl, taken):
    kind = nth(0, m)
    x = nth(1, m)
    jnm = nth(2, m)
    vi = xa_air_opt_licm_fresh("fa_i", "_", 0, valtbl, taken)
    t1 = map_put(taken, vi, True)
    va = xa_air_opt_licm_fresh("fa_a", "_", 0, valtbl, t1)
    t2 = map_put(t1, va, True)
    vr = xa_air_opt_licm_fresh("fa_r", "_", 0, valtbl, t2)
    t3 = map_put(t2, vr, True)
    vn = (xa_air_opt_licm_fresh("fa_n", "_", 0, valtbl, t3) if al_eq(kind, sym("b2")) else None)
    t4 = (t3 if (vn is None) else map_put(t3, vn, True))
    i1 = xa_air_mk_inst(
        [[vi, "i64"]],
        "l.bitcast",
        [[sym("imm-type"), "i64"], [sym("var"), x]],
        None,
        None,
        None
    )
    i2 = xa_air_mk_inst(
        [[va, "i64"]],
        "l.and",
        [[sym("var"), vi], [sym("imm-i"), 9223372036854775807]],
        None,
        None,
        None
    )
    i3 = xa_air_mk_inst(
        [[vr, "f64"]],
        "l.bitcast",
        [[sym("imm-type"), "f64"], [sym("var"), va]],
        None,
        None,
        None
    )
    added = (
        [i1, i2, i3]
        if (vn is None)
        else [i1, i2, i3, xa_air_mk_inst([[vn, "val"]], "h.const", [[sym("imm-nil")]], None, None, None)]
    )
    jargs = (xa_air_opt_l_fabs_set_nth(nth(3, m), nth(4, m), [sym("var"), vr], 0, None) if al_eq(kind, sym("a")) else ([[sym("var"), vr]] if al_eq(kind, sym("b1")) else [[sym("var"), vr], [sym("var"), vn]]))
    insts = xa_air_blk_insts(blk)
    nblk = xa_air_mk_blk(
        xa_air_blk_id(blk),
        xa_air_blk_name(blk),
        xa_air_blk_params(blk),
        xa_air_opt_licm_vec_append(insts, 0, al_len(insts), added, None),
        xa_air_mk_term("jump", [[sym("blk-ref"), jnm, jargs]], None, None),
        xa_air_blk_attrs(blk)
    )
    return cons(nblk, t4)

# Scans blocks `b..nb-1` rewriting every verified branchless `f64-abs` diamond.
# local
def xa_air_opt_l_fabs_scan(blocks: list[Any], b: int, nb: int, blkidx, valtbl, pred_cnt, taken, acc, chg):
    if (b >= nb):
        return cons((xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else blocks), chg)
    else:
        blk = al_vec_ref(blocks, b)
        m = xa_air_opt_l_fabs_match(blk, blocks, blkidx, valtbl, pred_cnt)
        if (m is None):
            return xa_air_opt_l_fabs_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_cnt, taken, cons(blk, acc), chg)
        else:
            rw = xa_air_opt_l_fabs_rewrite(blk, m, valtbl, taken)
            return xa_air_opt_l_fabs_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_cnt, tail(rw), cons(head(rw), acc), True)

# Counts incoming CFG edges per block id across `blocks[b..nb)`.
# local
# !unique: pm: !map, -> !map
def xa_air_opt_l_fabs_count_preds(blocks: list[Any], b: int, nb: int, blkidx, pm: dict[Any, Any]) -> dict[Any, Any]:
    if (b >= nb):
        return pm
    else:
        tm = xa_air_blk_term(al_vec_ref(blocks, b))
        return xa_air_opt_l_fabs_count_preds(blocks, al_wrap((b + 1)), nb, blkidx, (pm if (tm is None) else xa_air_opt_l_dp_count_ops(xa_air_term_args(tm), blkidx, pm)))

# `-O2` branchless `f64-abs` lowering: turns verified 2-arm (`fcmp`-only) and 3-arm (no-NaN-escape) abs diamonds into
# bit-exact sign-bit masking (`l.bitcast` + `l.and 0x7fffffffffffffff` + `l.bitcast`), eliminating mispredicted branches.
def xa_air_opt_l_fabs_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    if ((nb < 3) or
        (not al_truthy(xa_air_opt_loop_enabled_p(fn))) or
        al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb)) or
        al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, nb, None), blocks)) or
        (not al_truthy(xa_air_opt_l_fabs_has_fcmp_p(blocks, 0, nb)))):
        return fn
    else:
        blkidx = xa_air_fn_blkidx(fn)
        valtbl = xa_air_fn_valtbl(fn)
        pc = xa_air_opt_l_fabs_count_preds(blocks, 0, nb, blkidx, {})
        r = xa_air_opt_l_fabs_scan(blocks, 0, nb, blkidx, valtbl, pc, {}, None, None)
        if (not al_truthy(tail(r))):
            return fn
        else:
            return xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(xa_air_opt_rebuild_fn(fn, head(r))))

# Matches a 2-instruction upper-bound check block: `(= (ik i64) (l.add idx K))`, `(= (c2 b1) (l.ult ik slen))`,
# `(br c2 B_load Trap)` with `1 <= K <= 64`, returning `(idx K slen ik c2 b_load trap)` or nil.
# local
def xa_air_opt_l_ubnd_match_b2(blk):
    insts = xa_air_blk_insts(blk)
    tm = xa_air_blk_term(blk)
    if (not ((xa_air_blk_params(blk) is None) and
        al_num_eq(al_len(insts), 2) and
        (not (tm is None)) and
        al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tm)), "br"))):
        return None
    else:
        i0 = insts[0]
        i1 = insts[1]
        ik = xa_air_sroa_dst1(i0)
        c2 = xa_air_sroa_dst1(i1)
        a0 = xa_air_inst_args(i0)
        a1 = xa_air_inst_args(i1)
        ta = xa_air_term_args(tm)
        if (not ((not (ik is None)) and
            (not (c2 is None)) and
            (xa_air_inst_attrs(i0) is None) and
            (xa_air_inst_attrs(i1) is None) and
            al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i0)), "l.add") and
            al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(i1)), "l.ult") and
            al_num_eq(xa_list_len(a0), 2) and
            al_num_eq(xa_list_len(a1), 2) and
            al_num_eq(xa_list_len(ta), 3) and
            al_equal(nth(0, ta), [sym("var"), c2]) and
            al_eq(xa_air_v_op_tag(nth(1, ta)), sym("blk-ref")) and
            al_eq(xa_air_v_op_tag(nth(2, ta)), sym("blk-ref")) and
            al_equal(nth(0, a1), [sym("var"), ik]) and
            al_eq(xa_air_v_op_tag(nth(1, a1)), sym("var")))):
            return None
        else:
            p0 = nth(0, a0)
            p1 = nth(1, a0)
            ivk = (cons(xa_air_v_op_arg1(p0), xa_air_v_op_arg1(p1)) if (al_eq(xa_air_v_op_tag(p0), sym("var")) and al_eq(xa_air_v_op_tag(p1), sym("imm-i"))) else (cons(xa_air_v_op_arg1(p1), xa_air_v_op_arg1(p0)) if (al_eq(xa_air_v_op_tag(p0), sym("imm-i")) and al_eq(xa_air_v_op_tag(p1), sym("var"))) else None))
            if ((not (ivk is None)) and
                numberp(tail(ivk)) and
                (not f64p(tail(ivk))) and
                (tail(ivk) >= 1) and
                (tail(ivk) <= 64)):
                return [head(ivk), tail(ivk), xa_air_v_op_arg1(nth(1, a1)), ik, c2, nth(1, ta), nth(2, ta)]
            else:
                return None

# Fast scan: true when any block of `blocks[b..nb)` has the exact 2-inst upper-bound check shape.
# local
def xa_air_opt_l_ubnd_has_cand_p(blocks: list[Any], b: int, nb: int):
    if (b >= nb):
        return None
    elif (not (xa_air_opt_l_ubnd_match_b2(al_vec_ref(blocks, b)) is None)):
        return True
    else:
        return xa_air_opt_l_ubnd_has_cand_p(blocks, al_wrap((b + 1)), nb)

# Runs the KB abstract walk on `fn` and returns its `av-m` map (`var -> (src s m lo hi)`).
# local
def xa_air_opt_l_run_kb_av(blocks, blkidx, valtbl):
    rr = xa_air_opt_blks_rpo_opt(blocks, blkidx, None)
    rpo = head(rr)
    rn = tail(rr)
    back_m = xa_air_opt_kb_back(rpo, blocks, rn, blkidx, {})
    wr = xa_air_opt_kb_walk(rpo, blocks, blkidx, rn, valtbl, {}, {}, {}, {}, {}, back_m, {}, None)
    return head(wr)

# Returns a proven non-negative upper bound `<= max-hi` from KB abstract value `(src s m lo hi)`, using the
# possible-set-bits mask `m` (`m >= 0` implies bit 63 is 0, so `0 <= V <= m`) even when `hi` is nil after `l.or`.
# local
def xa_air_opt_l_kb_nonneg_hi(av, max_hi):
    if (av is None):
        return None
    else:
        m = nth(2, av)
        lo0 = nth(3, av)
        hi0 = nth(4, av)
        m_ok = (numberp(m) and (al_bool((not f64p(m))) and al_bool((m >= 0))))
        lo_ok = (numberp(lo0) and al_bool((not f64p(lo0))))
        hi_ok = (numberp(hi0) and al_bool((not f64p(hi0))))
        lo = (lo0 if (al_truthy(lo_ok) and (lo0 >= 0)) else (0 if al_truthy(m_ok) else None))
        hi = ((hi0 if (hi0 < m) else m) if (al_truthy(hi_ok) and al_truthy(m_ok)) else (hi0 if al_truthy(hi_ok) else (m if al_truthy(m_ok) else None)))
        if ((not (lo is None)) and (not (hi is None)) and (lo >= 0) and (hi <= max_hi)):
            return hi
        else:
            return None

# Scans blocks `b..nb-1` fusing redundant `br (l.ult idx slen) B2 Trap` + `B2: br (l.ult (idx+K) slen) B_load Trap`
# whenever KB proves `0 <= idx <= 2^62 - 1` (so `idx + K` cannot wrap unsigned 64-bit).
# local
def xa_air_opt_l_ubnd_scan(blocks: list[Any], b: int, nb: int, blkidx, valtbl, pred_cnt, av_m, acc, chg):
    if (b >= nb):
        return cons((xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else blocks), chg)
    else:
        blk = al_vec_ref(blocks, b)
        tm = xa_air_blk_term(blk)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tm)), "br"))
            else None
        )
        b2id = (
            blkidx.get(xa_air_v_op_arg1(nth(1, ta)))
            if (al_num_eq(xa_list_len(ta), 3) and
                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, ta)), sym("blk-ref")) and
                (xa_air_v_op_arg2(nth(1, ta)) is None) and
                al_eq(xa_air_v_op_tag(nth(2, ta)), sym("blk-ref")))
            else None
        )
        b2 = (
            al_vec_ref(blocks, b2id)
            if ((not (b2id is None)) and (not al_num_eq(b2id, b)) and al_equal(pred_cnt.get(b2id), 1))
            else None
        )
        m2 = (None if (b2 is None) else xa_air_opt_l_ubnd_match_b2(b2))
        insts = xa_air_blk_insts(blk)
        c1i = (
            None
            if (m2 is None)
            else xa_air_opt_l_fmm_def_inst(xa_air_v_op_arg1(nth(0, ta)), blocks, valtbl)
        )
        ok = (
            al_bool((not (m2 is None))) and
            (
                al_bool((not (c1i is None))) and
                (
                    al_bool((xa_air_inst_attrs(c1i) is None)) and
                    (
                        al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(c1i)), "l.ult") and
                        (
                            al_equal(xa_air_inst_args(c1i), [[sym("var"), nth(0, m2)], [sym("var"), nth(2, m2)]]) and
                            (
                                al_equal(nth(6, m2), nth(2, ta)) and
                                (
                                    al_bool((not (xa_air_opt_l_kb_nonneg_hi(av_m.get(nth(0, m2)), 4611686018427387903) is None))) and
                                    al_bool((not al_truthy(xa_air_opt_l_ubnd_used_outside_p(blocks, 0, nb, b2id, nth(3, m2), nth(4, m2)))))
                                )
                            )
                        )
                    )
                )
            )
        )
        if (not al_truthy(ok)):
            return xa_air_opt_l_ubnd_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_cnt, av_m, cons(blk, acc), chg)
        else:
            b2i = xa_air_blk_insts(b2)
            nblk = xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                xa_air_opt_licm_vec_append(insts, 0, al_len(insts), [b2i[0], b2i[1]], None),
                xa_air_blk_term(b2),
                xa_air_blk_attrs(blk)
            )
            return xa_air_opt_l_ubnd_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, pred_cnt, av_m, cons(nblk, acc), True)

# True when either `v1` or `v2` (defined in block `skip-b`) is referenced in any other block.
# local
def xa_air_opt_l_ubnd_used_outside_p(blocks: list[Any], b: int, nb: int, skip_b: int, v1, v2):
    if (b >= nb):
        return None
    elif al_num_eq(b, skip_b):
        return xa_air_opt_l_ubnd_used_outside_p(blocks, al_wrap((b + 1)), nb, skip_b, v1, v2)
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        ni = al_len(insts)
        tm = xa_air_blk_term(blk)
        tvs = (None if (tm is None) else xa_air_opt_licm_term_vars(xa_air_term_args(tm), None))
        if (al_truthy(xa_air_opt_l_fabs_insts_has_p(insts, 0, ni, v1)) or
            al_truthy(xa_air_opt_l_fabs_insts_has_p(insts, 0, ni, v2)) or
            al_truthy(xa_air_opt_licm_str_in_p(v1, tvs)) or
            al_truthy(xa_air_opt_licm_str_in_p(v2, tvs))):
            return True
        else:
            return xa_air_opt_l_ubnd_used_outside_p(blocks, al_wrap((b + 1)), nb, skip_b, v1, v2)

# `-O2` KnownBits double-bounds-check fusion: collapses `(idx <u len) && (idx+K <u len)` to `(idx+K <u len)`
# when KB proves `0 <= idx <= 2^62 - 1`.
def xa_air_opt_l_ubnd_fuse_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    if ((nb < 3) or
        (nb > 1500) or
        (not al_truthy(xa_air_opt_loop_enabled_p(fn))) or
        al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb)) or
        al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, nb, None), blocks)) or
        (not al_truthy(xa_air_opt_l_ubnd_has_cand_p(blocks, 0, nb)))):
        return fn
    else:
        blkidx = xa_air_fn_blkidx(fn)
        valtbl = xa_air_fn_valtbl(fn)
        av_m = xa_air_opt_l_run_kb_av(blocks, blkidx, valtbl)
        pc = xa_air_opt_l_fabs_count_preds(blocks, 0, nb, blkidx, {})
        r = xa_air_opt_l_ubnd_scan(blocks, 0, nb, blkidx, valtbl, pc, av_m, None, None)
        if (not al_truthy(tail(r))):
            return fn
        else:
            return xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(xa_air_opt_rebuild_fn(fn, head(r))))

# True when variable `v` is loop-invariant for header `h`: defined outside `body`, or a header param of `h` passed
# unchanged on every latch edge `largs`.
# local
def xa_air_opt_l_lut_inv_var_p(v, h: int, body, largs, fx):
    db = xa_air_opt_loop_dblk(v, fx)
    if (db is None):
        return None
    elif (not (db in body)):
        return True
    elif al_num_eq(db, h):
        pi = xa_air_opt_bw_pidx(xa_air_blk_params(al_vec_ref(fx[0], h)), v, 0)
        return (
            (xa_air_opt_licm_all_pass_p(largs, pi, v) if pairp(largs) else None)
            if (not (pi is None))
            else None
        )
    else:
        return None

# Matches `len-op` as a direct `l.load` of an immutable string (`'str6`) or packed-vector (`'pvec3`) length word.
# local
def xa_air_opt_l_lut_load_spec(len_op, h: int, body, largs, fx):
    if (not al_eq(xa_air_v_op_tag(len_op), sym("var"))):
        return None
    else:
        valtbl = fx[2]
        ins = xa_air_opt_loop_def(xa_air_v_op_arg1(len_op), fx)
        op = ("" if (ins is None) else xa_air_opt_licm_opstr(xa_air_inst_op(ins)))
        as_ = (None if (ins is None) else xa_air_inst_args(ins))
        if (al_equal(op, "l.load") and
            al_num_eq(xa_list_len(as_), 3) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
            al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i64") and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i"))):
            v = xa_air_v_op_arg1(nth(1, as_))
            off = xa_air_v_op_arg1(nth(2, as_))
            fs = xa_air_v_val_facts(v, valtbl)
            if (not al_truthy(xa_air_opt_l_lut_inv_var_p(v, h, body, largs, fx))):
                return None
            elif (al_equal(off, 6) and al_truthy(xa_air_opt_licm_str_kind_p(fs))):
                return cons(v, sym("str6"))
            elif (al_equal(off, 3) and al_truthy(xa_air_opt_licm_pvec_kind_p(fs))):
                return cons(v, sym("pvec3"))
            else:
                return None
        else:
            return None

# Matches `len-op` as an immutable length word of a loop-invariant string (`'str6`), packed vec (`'pvec3`), or
# 8-scaled packed vec (`'pvec3s`), returning `(container-var . form)` or nil.
# local
def xa_air_opt_l_lut_len_spec(len_op, h: int, body, largs, fx):
    direct = xa_air_opt_l_lut_load_spec(len_op, h, body, largs, fx)
    if (not (direct is None)):
        return direct
    elif (not al_eq(xa_air_v_op_tag(len_op), sym("var"))):
        return None
    else:
        ins = xa_air_opt_loop_def(xa_air_v_op_arg1(len_op), fx)
        op = ("" if (ins is None) else xa_air_opt_licm_opstr(xa_air_inst_op(ins)))
        as_ = (None if (ins is None) else xa_air_inst_args(ins))
        if (al_equal(op, "l.shl") and
            al_num_eq(xa_list_len(as_), 2) and
            al_equal(nth(1, as_), [sym("imm-i"), 3])):
            sub = xa_air_opt_l_lut_load_spec(nth(0, as_), h, body, largs, fx)
            if ((not (sub is None)) and al_eq(tail(sub), sym("pvec3"))):
                return cons(head(sub), sym("pvec3s"))
            else:
                return None
        else:
            return None

# Computes KnownBits upper bound `hi >= 0` for index operand `idx-op` (including `(l.add X K)` over KB-bounded `X`).
# local
def xa_air_opt_l_lut_idx_hi(idx_op, av_m, fx, max_hi: int):
    if (not al_eq(xa_air_v_op_tag(idx_op), sym("var"))):
        return None
    else:
        vn = xa_air_v_op_arg1(idx_op)
        h0 = xa_air_opt_l_kb_nonneg_hi(av_m.get(vn), max_hi)
        if (not (h0 is None)):
            return h0
        else:
            ins = xa_air_opt_loop_def(vn, fx)
            op = ("" if (ins is None) else xa_air_opt_licm_opstr(xa_air_inst_op(ins)))
            as_ = (None if (ins is None) else xa_air_inst_args(ins))
            if (al_equal(op, "l.add") and al_num_eq(xa_list_len(as_), 2)):
                p0 = nth(0, as_)
                p1 = nth(1, as_)
                vk = (cons(xa_air_v_op_arg1(p0), xa_air_v_op_arg1(p1)) if (al_eq(xa_air_v_op_tag(p0), sym("var")) and al_eq(xa_air_v_op_tag(p1), sym("imm-i"))) else (cons(xa_air_v_op_arg1(p1), xa_air_v_op_arg1(p0)) if (al_eq(xa_air_v_op_tag(p0), sym("imm-i")) and al_eq(xa_air_v_op_tag(p1), sym("var"))) else None))
                hx = (
                    xa_air_opt_l_kb_nonneg_hi(av_m.get(head(vk)), max_hi)
                    if ((not (vk is None)) and
                        numberp(tail(vk)) and
                        (not f64p(tail(vk))) and
                        (tail(vk) >= 0) and
                        (tail(vk) <= 64))
                    else None
                )
                if ((not (hx is None)) and ((hx + tail(vk)) <= max_hi)):
                    return (hx + tail(vk))
                else:
                    return None
            else:
                return None

# Collects KnownBits-bounded LUT bounds-check blocks in `bids` grouped by `container|form -> (v form umax bids)`.
# local
def xa_air_opt_l_lut_collect(bids, h: int, body, largs, fx, av_m, grp):
    if (bids is None):
        return grp
    else:
        b = head(bids)
        blk = al_vec_ref(fx[0], b)
        tm = xa_air_blk_term(blk)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(xa_air_opt_licm_opstr(xa_air_term_op(tm)), "br"))
            else None
        )
        ci = (
            xa_air_opt_loop_def(xa_air_v_op_arg1(nth(0, ta)), fx)
            if (al_num_eq(xa_list_len(ta), 3) and
                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, ta)), sym("blk-ref")) and
                al_eq(xa_air_v_op_tag(nth(2, ta)), sym("blk-ref")) and
                (not al_equal(xa_air_v_op_arg1(nth(1, ta)), xa_air_v_op_arg1(nth(2, ta)))))
            else None
        )
        cas = (
            xa_air_inst_args(ci)
            if ((not (ci is None)) and
                (xa_air_inst_attrs(ci) is None) and
                al_equal(xa_air_opt_licm_opstr(xa_air_inst_op(ci)), "l.ult"))
            else None
        )
        ls = (
            xa_air_opt_l_lut_len_spec(nth(1, cas), h, body, largs, fx)
            if al_num_eq(xa_list_len(cas), 2)
            else None
        )
        hi = (
            None
            if (ls is None)
            else xa_air_opt_l_lut_idx_hi(nth(0, cas), av_m, fx, (8388608 if al_eq(tail(ls), sym("pvec3s")) else 1048576))
        )
        if (hi is None):
            return xa_air_opt_l_lut_collect(tail(bids), h, body, largs, fx, av_m, grp)
        else:
            gk = (head(ls) + "|" + str(tail(ls)))
            old = grp.get(gk)
            ne = (
                [head(ls), tail(ls), hi, [b]]
                if (old is None)
                else [head(ls), tail(ls), (hi if (hi > nth(2, old)) else nth(2, old)), cons(b, nth(3, old))]
            )
            return xa_air_opt_l_lut_collect(tail(bids), h, body, largs, fx, av_m, map_put(grp, gk, ne))

# Picks the LUT group with the most check blocks (requiring at least 3 checks).
# local
def xa_air_opt_l_lut_best_grp(ks, grp, best):
    if (ks is None):
        return best
    else:
        e = grp.get(head(ks))
        n = xa_list_len(nth(3, e))
        bn = (2 if (best is None) else xa_list_len(nth(3, best)))
        return xa_air_opt_l_lut_best_grp(tail(ks), grp, (e if (n > bn) else best))

# Versions one natural loop header `h` for KnownBits-bounded LUT bounds checks, returning `new-fn` or nil.
# local
def xa_air_opt_l_lut_try_hdr(h, fn, fx, av_m):
    blocks = fx[0]
    preds_m = fx[3]
    latches = fx[6].get(h)
    body = xa_air_opt_licm_body_wl(latches, map_put({}, h, True), preds_m, fx[7])
    bids = xa_air_opt_licm_body_order(fx[4], body, None)
    outs = xa_air_opt_licm_outside_preds(preds_m.get(h), body, None)
    hname = xa_air_blk_name(al_vec_ref(blocks, h))
    pre = (head(outs) if (pairp(outs) and (tail(outs) is None)) else None)
    if ((pre is None) or (xa_list_len(bids) > 200) or (string_find(hname, "_lut", 0) >= 0)):
        return None
    else:
        lp = [h, body, bids, head(latches), pre, hname, None, None]
        rg = xa_air_opt_loop_region(lp, fx)
        defs = xa_air_opt_loop_defs(tail(rg), blocks, {})
        out_us = map_keys(xa_air_opt_loop_out_uses(blocks, 0, al_len(blocks), head(rg), defs, {}))
        if (not (out_us is None)):
            return None
        else:
            largs = xa_air_opt_licm_edge_args(latches, blocks, hname, None)
            grp = xa_air_opt_l_lut_collect(bids, h, body, largs, fx, av_m, {})
            best = xa_air_opt_l_lut_best_grp(map_keys(grp), grp, None)
            if (best is None):
                return None
            else:
                v = nth(0, best)
                form = nth(1, best)
                umax = nth(2, best)
                ck_bids = nth(3, best)
                dk = xa_air_opt_loop_disp(lp, fx, {})
                am = dk[2]
                vop = (am.get(v) if (v in am) else [sym("var"), v])
                tk0 = dk[3]
                ms0 = xa_air_opt_loop_ms(tk0)
                l0 = xa_air_opt_loop_emit(
                    ms0,
                    "lut_l",
                    "i64",
                    "l.load",
                    [[sym("imm-type"), "i64"], vop, [sym("imm-i"), (6 if al_eq(form, sym("str6")) else 3)]],
                    fx
                )
                l1 = (
                    xa_air_opt_loop_emit(tail(l0), "lut_s", "i64", "l.shl", [head(l0), [sym("imm-i"), 3]], fx)
                    if al_eq(form, sym("pvec3s"))
                    else l0
                )
                ok = xa_air_opt_loop_emit(tail(l1), "lut_ok", "b1", "l.ult", [[sym("imm-i"), umax], head(l1)], fx)
                cl = xa_air_opt_loop_clone(xa_air_opt_loop_cur_blks(tail(rg), {}, blocks, None), fx, "_lut", tail(ok)[1])
                bmap = cl[1]
                cblks = xa_air_opt_loop_force(cl[0], ck_bids, blocks, bmap, 1)
                fh = bmap.get(hname)
                dps = xa_air_opt_loop_param_vars(dk[1], None)
                dterm = xa_air_mk_term(
                    "br",
                    [head(ok), [sym("blk-ref"), fh, dps], [sym("blk-ref"), hname, dps]],
                    None,
                    None
                )
                dblk = xa_air_opt_loop_disp_blk(dk, tail(ok), dterm)
                nfn = xa_air_opt_loop_assemble(fn, fx, lp, {}, cons(dblk, cblks), dk[0])
                if al_truthy(xa_air_opt_loop_fn_ok_p(nfn)):
                    return nfn
                else:
                    return None

# Walks loop headers trying LUT versioning; canonicalizes an entry header (block 0) on demand.
# local
def xa_air_opt_l_lut_loop_hdrs(hdrs, fn, fx, av_m):
    if (hdrs is None):
        return None
    else:
        h = head(hdrs)
        if al_num_eq(h, 0):
            fn1 = xa_air_opt_loop_canon_entry(fn, fx)
            fx1 = xa_air_opt_loop_fcx(fn1)
            if (fx1 is None):
                return None
            else:
                av1 = xa_air_opt_l_run_kb_av(fx1[0], fx1[1], fx1[2])
                r = xa_air_opt_l_lut_try_hdr(1, fn1, fx1, av1)
                if (not (r is None)):
                    return r
                else:
                    return xa_air_opt_l_lut_loop_hdrs(tail(hdrs), fn, fx, av_m)
        else:
            r = xa_air_opt_l_lut_try_hdr(h, fn, fx, av_m)
            if (not (r is None)):
                return r
            else:
                return xa_air_opt_l_lut_loop_hdrs(tail(hdrs), fn, fx, av_m)

# `-O2` KnownBits-bounded LUT loop versioning: hoists `>= 3` bounded lookup-table checks on an invariant string/pvec
# into a single preheader check `Umax <u len(V)` (zero trip-count threshold) with an untouched fallback loop.
def xa_air_opt_l_lut_bce_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    blkidx = xa_air_fn_blkidx(fn)
    if ((nb < 3) or
        (nb > 250) or
        (blkidx is None) or
        (not al_truthy(xa_air_opt_loop_enabled_p(fn))) or
        (not al_truthy(xa_air_opt_licm_has_retreat_p(blocks, 0, nb, blkidx))) or
        al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb)) or
        al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, nb, None), blocks)) or
        (not al_truthy(xa_air_opt_bw_has_checks_p(blocks, 0, 3)))):
        return fn
    else:
        fx = xa_air_opt_loop_fcx(fn)
        if (fx is None):
            return fn
        else:
            av_m = xa_air_opt_l_run_kb_av(fx[0], fx[1], fx[2])
            hdrs = xa_air_opt_licm_headers(fx[4], fx[6], None)
            r = xa_air_opt_l_lut_loop_hdrs(hdrs, fn, fx, av_m)
            if (r is None):
                return fn
            else:
                return xa_air_opt_l_fn_core(r)

# Pre-loop `-O2` AIR-L passes (branchless `f64-abs`, KB double-bounds-check fusion, KB LUT loop versioning).
def xa_air_opt_l_o2_pre(fn):
    if (not al_truthy(xa_air_opt_loop_enabled_p(fn))):
        return fn
    else:
        return xa_air_opt_l_lut_bce_fn(xa_air_opt_l_ubnd_fuse_fn(xa_air_opt_l_fabs_fn(fn)))

# Post-loop `-O2` AIR-L passes (2-result `*.ovf` dispatch CSE and `l.loadx`/`l.storex` constant-add disp folding).
def xa_air_opt_l_o2_post(fn):
    if (not al_truthy(xa_air_opt_loop_enabled_p(fn))):
        return fn
    else:
        return xa_air_opt_l_idx_disp_fn(xa_air_opt_l_ovf_cse_fn(fn))

# Extracts a single verified scalar/container fact ("fix" or (kind K)) from a `ret` operand, else nil.
# local
def xa_air_opt_h_mv_op_fact(opnd, valtbl):
    tag = xa_air_v_op_tag(opnd)
    if al_eq(tag, sym("imm-i")):
        v = xa_air_v_op_arg1(opnd)
        if (numberp(v) and (not f64p(v)) and al_truthy(xa_air_l_fixnum_fits(v))):
            return "fix"
        else:
            return None
    elif (al_eq(tag, sym("imm-sym")) or al_eq(tag, sym("imm-t"))):
        return ["kind", "symbol"]
    elif al_eq(tag, sym("var")):
        return xa_air_opt_h_mv_pick_fact(xa_air_v_val_facts(xa_air_v_op_arg1(opnd), valtbl))
    else:
        return None

# Picks "fix" or a concrete container `(kind K)` from a verified AIR fact list, else nil.
# local
def xa_air_opt_h_mv_pick_fact(fl):
    if (fl is None):
        return None
    elif al_equal(head(fl), "fix"):
        return "fix"
    elif (pairp(head(fl)) and
        al_equal(head(head(fl)), "kind") and
        pairp(tail(head(fl))) and
        al_truthy(xa_air_opt_licm_str_in_p(
            nth(1, head(fl)),
            [
                "string",
                "map",
                "vec",
                "f64-vec",
                "i64-vec",
                "i32-vec",
                "f32-vec",
                "u8-vec",
                "strbuf",
                "pair",
                "symbol"
            ]
        ))):
        return head(fl)
    else:
        return xa_air_opt_h_mv_pick_fact(tail(fl))

# Lattice meet of two slot facts ('top = seed, nil = unknown, else exact fact match).
# local
def xa_air_opt_h_mv_meet1(a, b):
    if al_eq(a, sym("top")):
        return b
    elif al_eq(b, sym("top")):
        return a
    elif ((a is None) or (b is None)):
        return None
    elif al_equal(a, b):
        return a
    else:
        return None

# Elementwise meet of two equal-length slot fact lists.
# local
def xa_air_opt_h_mv_meet(xs, ys, acc):
    if ((xs is None) or (ys is None)):
        return reverse(acc)
    else:
        return xa_air_opt_h_mv_meet(tail(xs), tail(ys), cons(xa_air_opt_h_mv_meet1(head(xs), head(ys)), acc))

# Extracts per-slot facts for a `ret` operand list of length `nrets`.
# local
def xa_air_opt_h_mv_ret_args(args, valtbl, i: int, nrets: int, acc):
    if (i >= nrets):
        return reverse(acc)
    else:
        a = (nth(i, args) if (i < xa_list_len(args)) else None)
        return xa_air_opt_h_mv_ret_args(args, valtbl, al_wrap((i + 1)), nrets, cons((None if (a is None) else xa_air_opt_h_mv_op_fact(a, valtbl)), acc))

# Per-slot facts for one returning terminator (`ret` or direct `tailcall`/`tailcall.u`), else nil.
# local
def xa_air_opt_h_mv_term_facts(term, valtbl, fm, nrets: int):
    op = str(xa_air_term_op(term))
    args = xa_air_term_args(term)
    if al_equal(op, "ret"):
        return xa_air_opt_h_mv_ret_args(args, valtbl, 0, nrets, None)
    elif (al_equal(op, "tailcall") or al_equal(op, "tailcall.u")):
        cn = (
            str(xa_air_v_op_arg1(head(args)))
            if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))
            else None
        )
        entry = (None if (cn is None) else fm.get(cn))
        if ((not (entry is None)) and al_num_eq(xa_list_len(entry), nrets)):
            return entry
        else:
            return None
    else:
        return None

# Visits blocks `b..nb-1` of one function meeting per-slot facts across returning exits (`trap` never returns).
# local
def xa_air_opt_h_mv_visit_blks(blocks: list[Any], b: int, nb: int, valtbl, fm, nrets: int, acc):
    if (b >= nb):
        if (acc is None):
            return xa_air_opt_h_mkbs(nrets, None, None)
        else:
            return acc
    else:
        term = xa_air_blk_term(al_vec_ref(blocks, b))
        op = (None if (term is None) else str(xa_air_term_op(term)))
        if ((op is None) or
            al_equal(op, "jump") or
            al_equal(op, "br") or
            al_equal(op, "switch") or
            al_equal(op, "trap")):
            return xa_air_opt_h_mv_visit_blks(blocks, al_wrap((b + 1)), nb, valtbl, fm, nrets, acc)
        elif (al_equal(op, "ret") or al_equal(op, "tailcall") or al_equal(op, "tailcall.u")):
            this = xa_air_opt_h_mv_term_facts(term, valtbl, fm, nrets)
            this2 = (xa_air_opt_h_mkbs(nrets, None, None) if (this is None) else this)
            nacc = (this2 if (acc is None) else xa_air_opt_h_mv_meet(acc, this2, None))
            return xa_air_opt_h_mv_visit_blks(blocks, al_wrap((b + 1)), nb, valtbl, fm, nrets, nacc)
        else:
            return xa_air_opt_h_mkbs(nrets, None, None)

# Seeds GFP map with `'top` per slot for every local multi-value function lacking `dynamic-ret`.
# local
# !unique: acc: !map, -> !map
def xa_air_opt_h_mv_init(funcs, acc: dict[Any, Any]) -> dict[Any, Any]:
    if (funcs is None):
        return acc
    else:
        fn = head(funcs)
        nrets = xa_list_len(xa_air_fn_rets(fn))
        return xa_air_opt_h_mv_init(tail(funcs), (
            map_put(acc, xa_air_fn_name(fn), xa_air_opt_h_mkbs(nrets, sym("top"), None))
            if ((nrets >= 2) and (not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "dynamic-ret"))))
            else acc
        ))

# One GFP iteration over multi-value functions `funcs`.
# local
# !unique: acc: !map
def xa_air_opt_h_mv_iter(funcs, acc: dict[Any, Any], chg, prev):
    if (funcs is None):
        return cons(acc, chg)
    else:
        fn = head(funcs)
        name = xa_air_fn_name(fn)
        nrets = xa_list_len(xa_air_fn_rets(fn))
        if (not (name in prev)):
            return xa_air_opt_h_mv_iter(tail(funcs), acc, chg, prev)
        else:
            blks = xa_air_fn_blocks(fn)
            bs = xa_air_opt_h_mv_visit_blks(blks, 0, al_len(blks), xa_air_fn_valtbl(fn), prev, nrets, None)
            return xa_air_opt_h_mv_iter(tail(funcs), map_put(acc, name, bs), (chg if al_truthy(chg) else al_bool((not al_equal(prev.get(name), bs)))), prev)

# Replaces any unconverged `'top` slot with nil and reports whether any slot holds a concrete fact.
# local
def xa_air_opt_h_mv_clean_slots(xs, acc, any):
    if (xs is None):
        if al_truthy(any):
            return reverse(acc)
        else:
            return None
    else:
        v = (None if al_eq(head(xs), sym("top")) else head(xs))
        return xa_air_opt_h_mv_clean_slots(tail(xs), cons(v, acc), (any if al_truthy(any) else al_bool((not (v is None)))))

# Filters converged GFP map `m` to entries with at least one proven slot fact.
# local
# !unique: acc: !map, -> !map
def xa_air_opt_h_mv_prune(ks, m, acc: dict[Any, Any]) -> dict[Any, Any]:
    if (ks is None):
        return acc
    else:
        cs = xa_air_opt_h_mv_clean_slots(m.get(head(ks)), None, None)
        return xa_air_opt_h_mv_prune(tail(ks), m, (acc if (cs is None) else map_put(acc, head(ks), cs)))

# Bounded GFP (<=8 sweeps) computing verified per-slot return facts for local multi-value functions.
# local
def xa_air_opt_h_mv_fp(funcs, prev, iter: int):
    if (iter >= 8):
        return None
    else:
        r = xa_air_opt_h_mv_iter(funcs, {}, None, prev)
        if (not al_truthy(tail(r))):
            p = xa_air_opt_h_mv_prune(map_keys(head(r)), head(r), {})
            if (al_len(p) > 0):
                return p
            else:
                return None
        else:
            return xa_air_opt_h_mv_fp(funcs, head(r), al_wrap((iter + 1)))

# Attaches `-O2` multi-value return-slot facts onto `literals` under key `'mv-fix-m` when `loop-opt` fns exist.
def xa_air_opt_h_mv_attach_literals(literals, funcs):
    if (not al_truthy(xa_air_opt_par_any_loop_opt_p(funcs))):
        return literals
    else:
        init = xa_air_opt_h_mv_init(funcs, {})
        if al_num_eq(al_len(init), 0):
            return literals
        else:
            mv_m = xa_air_opt_h_mv_fp(funcs, init, 0)
            if (mv_m is None):
                return literals
            else:
                return map_put(({} if (literals is None) else literals), sym("mv-fix-m"), mv_m)

# True when `insts[i..n)` contains a direct multi-value `call` targeting a callee in `mv-m`.
# local
def xa_air_opt_h_mv_insts_has_call_p(insts: list[Any], i: int, n: int, mv_m):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(insts, i)
        op = xa_air_inst_op(ins)
        opstr = (op if stringp(op) else str(op))
        dsts = xa_air_inst_dsts(ins)
        args = xa_air_inst_args(ins)
        if (al_equal(opstr, "call") and
            pairp(dsts) and
            pairp(tail(dsts)) and
            pairp(args) and
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) and
            (not al_truthy(xa_air_v_has_attr_p(xa_air_inst_attrs(ins), "ret-guard"))) and
            (str(xa_air_v_op_arg1(head(args))) in mv_m)):
            return True
        else:
            return xa_air_opt_h_mv_insts_has_call_p(insts, al_wrap((i + 1)), n, mv_m)

# True when any block in `blocks[b..nb)` calls a multi-value callee in `mv-m`.
# local
def xa_air_opt_h_mv_blks_has_call_p(blocks: list[Any], b: int, nb: int, mv_m):
    if (b >= nb):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        if al_truthy(xa_air_opt_h_mv_insts_has_call_p(insts, 0, al_len(insts), mv_m)):
            return True
        else:
            return xa_air_opt_h_mv_blks_has_call_p(blocks, al_wrap((b + 1)), nb, mv_m)

# Applies multi-value return-slot fact narrowing to every `loop-opt` caller in `funcs` with a call into `mv-m`.
# local
def xa_air_opt_h_mv_stamp_loop(funcs, orig, mv_m, acc, chg):
    if (funcs is None):
        if al_truthy(chg):
            return reverse(acc)
        else:
            return orig
    else:
        fn = head(funcs)
        blks = xa_air_fn_blocks(fn)
        hit = (
            (
                xa_air_opt_h_mv_blks_has_call_p(blks, 0, al_len(blks), mv_m)
                if (not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "h-final")))
                else None
            )
            if al_truthy(xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn), "loop-opt"))
            else None
        )
        if (not al_truthy(hit)):
            return xa_air_opt_h_mv_stamp_loop(tail(funcs), orig, mv_m, cons(fn, acc), chg)
        else:
            pt = xa_air_opt_h_passthru_core(blks)
            fr = xa_air_opt_h_facts_with_rpo_mv(head(pt), xa_air_fn_blkidx(fn), mv_m)
            fchg = al_or(tail(pt), lambda: nth(1, fr))
            nfn = (xa_air_opt_rebuild_fn(fn, nth(0, fr)) if al_truthy(fchg) else fn)
            return xa_air_opt_h_mv_stamp_loop(tail(funcs), orig, mv_m, cons(nfn, acc), (chg if al_truthy(chg) else fchg))

# Runs intra-function AIR-H fact narrowing on multi-value candidate callees in `init` so `h.fx.*` results and
# loop-carried accumulator block parameters carry their verified facts before `xa-air-opt-h-mv-fp` runs.
# local
def xa_air_opt_h_mv_prefact_loop(funcs, orig, init, acc, chg):
    if (funcs is None):
        if al_truthy(chg):
            return reverse(acc)
        else:
            return orig
    else:
        fn = head(funcs)
        hit = (
            (
                al_bool((not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "h-final"))))
                if al_truthy(xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn), "loop-opt"))
                else None
            )
            if (xa_air_fn_name(fn) in init)
            else None
        )
        if (not al_truthy(hit)):
            return xa_air_opt_h_mv_prefact_loop(tail(funcs), orig, init, cons(fn, acc), chg)
        else:
            pt = xa_air_opt_h_passthru_core(xa_air_fn_blocks(fn))
            fr = xa_air_opt_h_facts_with_rpo_mv(head(pt), xa_air_fn_blkidx(fn), None)
            fchg = al_or(tail(pt), lambda: nth(1, fr))
            nfn = (xa_air_opt_rebuild_fn(fn, nth(0, fr)) if al_truthy(fchg) else fn)
            return xa_air_opt_h_mv_prefact_loop(tail(funcs), orig, init, cons(nfn, acc), (chg if al_truthy(chg) else fchg))

# Module-level `-O2` multi-value return-slot fact propagation for native pipelines (`xa-air-opt-h-inline-m4b-fns`
# and `xa-air-opt-h-inline-mod`), preserving list identity with zero allocations on `-O1` modules.
def xa_air_opt_h_mv_stamp_fns(funcs):
    if (not al_truthy(xa_air_opt_par_any_loop_opt_p(funcs))):
        return funcs
    else:
        init = xa_air_opt_h_mv_init(funcs, {})
        if al_num_eq(al_len(init), 0):
            return funcs
        else:
            funcs1 = xa_air_opt_h_mv_prefact_loop(funcs, funcs, init, None, None)
            mv_m = xa_air_opt_h_mv_fp(funcs1, init, 0)
            if (mv_m is None):
                return funcs1
            else:
                return xa_air_opt_h_mv_stamp_loop(funcs1, funcs1, mv_m, None, None)

# Extracts the module multi-value return-slot fact map for `fn` when `fn` carries `loop-opt`, else nil.
def xa_air_opt_h_mv_map_of(fn, literals):
    if ((not (literals is None)) and al_truthy(xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn), "loop-opt"))):
        return literals.get(sym("mv-fix-m"))
    else:
        return None

# Seeds `fm` with verified per-slot facts for `val` destinations of a direct multi-value `call`.
def xa_air_opt_h_mv_seed_loop(dsts, fs, fm):
    if ((dsts is None) or (fs is None)):
        return fm
    else:
        d = head(dsts)
        f = head(fs)
        nfm = (
            xa_air_opt_fmap_add(fm, xa_air_v_dst_name(d), f)
            if ((not (f is None)) and al_equal(xa_air_v_dst_type(d), "val"))
            else fm
        )
        return xa_air_opt_h_mv_seed_loop(tail(dsts), tail(fs), nfm)

# Enriches `fm` with verified return-slot facts when `opstr` is a direct multi-value `call` in `mv-m`.
def xa_air_opt_h_mv_seed_fm(opstr, dsts, args, attrs, mv_m, fm):
    if ((not (mv_m is None)) and
        al_equal(opstr, "call") and
        pairp(dsts) and
        pairp(tail(dsts)) and
        pairp(args) and
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) and
        (not al_truthy(xa_air_v_has_attr_p(attrs, "ret-guard")))):
        fs = mv_m.get(str(xa_air_v_op_arg1(head(args))))
        if (pairp(fs) and al_num_eq(xa_list_len(fs), xa_list_len(dsts))):
            return xa_air_opt_h_mv_seed_loop(dsts, fs, fm)
        else:
            return fm
    else:
        return fm

