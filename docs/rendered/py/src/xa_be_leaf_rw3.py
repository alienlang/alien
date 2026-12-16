# [Alien pure view (python) | 234 fns, 0 structs | 0 effectful]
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
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Analysis AV of operand o at the block defining-or-using name bn (via the current ref analysis an).
def xa_be_leaf_rw_av(an, bn, o):
    bi = xa_be_leaf_iv_bidx(an, bn)
    if (bi is None):
        return xa_be_leaf_iv_top()
    else:
        return xa_be_leaf_iv_at(an, bi, o)

# Cold-call instruction of an R3 diamond: `(call.rt ...)` alone, or 1 cold-sunk pure fixnum offset (`h.const (i k)`
# or `l.fix.word w`), or 2 cold-sunk ops (`l.add/l.sub w (i 8*d)` + `l.fix.word`) used solely as the call's arg 2.
def xa_be_leaf_rw_r3_cold_call(ref, cb):
    ci = (xa_be_leaf_rb_insts(cb) if (al_truthy(cb) and al_truthy(xa_be_leaf_rw_cold_p(cb))) else None)
    if (pairp(ci) and
        (tail(ci) is None) and
        (al_num_eq(xa_list_len(xa_air_inst_args(head(ci))), 3) or
            (al_num_eq(xa_list_len(xa_air_inst_args(head(ci))), 2) and
                al_equal(xa_be_leaf_rw_rt_sym(head(ci)), "rt_i64_to_val")))):
        return head(ci)
    elif (pairp(ci) and pairp(tail(ci)) and (tail(tail(ci)) is None)):
        c0 = head(ci)
        call = nth(1, ci)
        ds = xa_air_inst_dsts(c0)
        cn = (xa_air_v_dst_name(head(ds)) if (pairp(ds) and (tail(ds) is None)) else None)
        op0 = xa_be_leaf_rw_op(c0)
        a0 = (xa_be_leaf_rw_arg(c0, 0) if al_num_eq(xa_list_len(xa_air_inst_args(c0)), 1) else None)
        c0_ok = al_or(
            (
                (
                    (
                        (xa_be_leaf_iv_fix_p(nth(1, a0)) if numberp(nth(1, a0)) else None)
                        if al_eq(head(a0), sym("imm-i"))
                        else None
                    )
                    if pairp(a0)
                    else None
                )
                if al_equal(op0, "h.const")
                else None
            ),
            lambda: (al_equal(op0, "l.fix.word") and (pairp(a0) and al_eq(head(a0), sym("var"))))
        )
        if (al_truthy(cn) and
            al_truthy(c0_ok) and
            al_num_eq(xa_list_len(xa_air_inst_args(call)), 3) and
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(call, 2), cn)) and
            al_num_eq(xa_be_leaf_rw_nuses(ref, cn), 1)):
            return call
        else:
            return None
    elif (pairp(ci) and pairp(tail(ci)) and pairp(tail(tail(ci))) and (tail(tail(tail(ci))) is None)):
        c0 = head(ci)
        c1 = nth(1, ci)
        call = nth(2, ci)
        op0 = xa_be_leaf_rw_op(c0)
        n0 = xa_be_leaf_rw_d0(c0)
        n1 = xa_be_leaf_rw_d0(c1)
        a00 = xa_be_leaf_rw_arg(c0, 0)
        a01 = xa_be_leaf_rw_arg(c0, 1)
        if (al_truthy(n0) and
            al_truthy(n1) and
            (al_equal(op0, "l.add") or al_equal(op0, "l.sub")) and
            al_num_eq(xa_list_len(xa_air_inst_args(c0)), 2) and
            pairp(a00) and
            al_eq(head(a00), sym("var")) and
            pairp(a01) and
            al_eq(head(a01), sym("imm-i")) and
            numberp(nth(1, a01)) and
            (not f64p(nth(1, a01))) and
            al_num_eq(xa_be_leaf_rw_nuses(ref, n0), 1) and
            al_equal(xa_be_leaf_rw_op(c1), "l.fix.word") and
            al_num_eq(xa_list_len(xa_air_inst_args(c1)), 1) and
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(c1, 0), n0)) and
            al_num_eq(xa_be_leaf_rw_nuses(ref, n1), 1) and
            al_num_eq(xa_list_len(xa_air_inst_args(call)), 3) and
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(call, 2), n1))):
            return call
        else:
            return None
    else:
        return None

# Match the R3 transaction at join block jn: `(L O C sym w ld lb fits-names pv offv)` or nil.
def xa_be_leaf_rw_r3_match(ref, jn):
    jb = xa_be_leaf_rw_blk(ref, jn)
    rs = (xa_be_leaf_rw_refs_to(ref, jn) if al_truthy(jb) else None)
    two = (
        (
            al_bool(al_num_eq(xa_list_len(xa_be_leaf_rb_params(jb)), 1)) and
            al_bool(al_num_eq(xa_list_len(rs), 2))
        )
        if al_truthy(jb)
        else None
    )
    c1 = (xa_be_leaf_rw_blk(ref, nth(0, head(rs))) if al_truthy(two) else None)
    cold_first = (xa_be_leaf_rw_cold_p(c1) if al_truthy(c1) else None)
    cn = (nth(0, (head(rs) if al_truthy(cold_first) else nth(1, rs))) if al_truthy(two) else None)
    on = (nth(0, (nth(1, rs) if al_truthy(cold_first) else head(rs))) if al_truthy(two) else None)
    cb = (xa_be_leaf_rw_blk(ref, cn) if al_truthy(cn) else None)
    call = xa_be_leaf_rw_r3_cold_call(ref, cb)
    sym_2 = (xa_be_leaf_rw_rt_sym(call) if al_truthy(call) else "")
    crs = (xa_be_leaf_rw_refs_to(ref, cn) if al_truthy(cn) else None)
    ln = (
        nth(0, head(crs))
        if (pairp(crs) and (tail(crs) is None) and al_num_eq(nth(1, head(crs)), 2))
        else None
    )
    if (al_truthy(ln) and
        al_truthy(call) and
        (al_equal(sym_2, "rt_ffi_read_i64") or
            al_equal(sym_2, "rt_ffi_read_u64_be") or
            al_equal(sym_2, "rt_i64_to_val")) and
        al_truthy(xa_be_leaf_rw_single_entry_p(ref, on, ln, 1)) and
        al_truthy(xa_be_leaf_rw_single_entry_p(ref, cn, ln, 2)) and
        al_equal(xa_be_leaf_rw_jump_tgt(xa_be_leaf_rb_term(cb), xa_be_leaf_rw_d0(call)), jn)):
        return xa_be_leaf_rw_r3_match_load(ref, jn, ln, on, cn, sym_2, call)
    else:
        return None

# Match the load block ln, the exact pure `ffok_` arm on, the fits test and the load/address/endian flow.
def xa_be_leaf_rw_r3_match_load(ref, jn, ln, on, cn, sym_2, call):
    box_p = al_equal(sym_2, "rt_i64_to_val")
    signed_p = (box_p if al_truthy(box_p) else al_equal(sym_2, "rt_ffi_read_i64"))
    lb = xa_be_leaf_rw_blk(ref, ln)
    lta = xa_air_term_args(xa_be_leaf_rb_term(lb))
    fits = (xa_be_leaf_rw_vname(head(lta)) if al_equal(xa_be_leaf_rw_top(lb), "br") else None)
    fi = (xa_be_leaf_rw_dinst(ref, fits) if al_truthy(fits) else None)
    ob = xa_be_leaf_rw_blk(ref, on)
    oi = xa_be_leaf_rb_insts(ob)
    x = xa_be_leaf_rw_ffok_x(ref, oi, signed_p)
    w = (None if (fi is None) else (xa_be_leaf_rw_fits_i64_w(ref, fi, head(oi)) if al_truthy(signed_p) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(fi, 0)) if (al_equal(xa_be_leaf_rw_op(fi), "l.ult") and
        al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(fi, 1), 1152921504606846976))) else None)))
    ld = (None if (w is None) else (w if al_truthy(signed_p) else (
        lambda bs:
            (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(bs, 0)) if al_truthy(bs) else None)
    )(xa_be_leaf_rw_dop(ref, w, "l.bswap"))))
    box_ok = (
        True
        if (not al_truthy(box_p))
        else (xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(call, 1), w) if al_truthy(w) else None)
    )
    u64_arm_ok = (
        signed_p
        if al_truthy(signed_p)
        else (xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(head(oi), 0), w) if al_truthy(x) else None)
    )
    if (al_truthy(x) and
        al_truthy(w) and
        al_truthy(ld) and
        al_truthy(box_ok) and
        al_truthy(u64_arm_ok) and
        al_truthy(xa_be_leaf_rw_jump_tgt(xa_be_leaf_rb_term(ob), x)) and
        al_equal(xa_be_leaf_rw_jump_tgt(xa_be_leaf_rb_term(ob), x), jn) and
        (nth(2, nth(1, lta)) is None) and
        (nth(2, nth(2, lta)) is None)):
        return [
            ln,
            on,
            cn,
            ("rt_ffi_read_i64" if al_truthy(box_p) else sym_2),
            w,
            ld,
            fits,
            (sym("raw-box") if al_truthy(box_p) else xa_be_leaf_rw_arg(call, 1)),
            (None if al_truthy(box_p) else xa_be_leaf_rw_arg(call, 2))
        ]
    else:
        return None

# The `ffok_` arm body is EXACTLY `(= x (l.fix.word h))` (i64) or `(= h' (l.shl w 3)) (= x (l.fix.word h'))` (u64-be);
# returns x or nil (the `tag0` attribute is never trusted).
def xa_be_leaf_rw_ffok_x(ref, oi, signed_p):
    if (al_truthy(signed_p) and
        pairp(oi) and
        (tail(oi) is None) and
        al_equal(xa_be_leaf_rw_op(head(oi)), "l.fix.word")):
        return xa_be_leaf_rw_d0(head(oi))
    elif ((not al_truthy(signed_p)) and
        pairp(oi) and
        pairp(tail(oi)) and
        (tail(tail(oi)) is None) and
        al_equal(xa_be_leaf_rw_op(head(oi)), "l.shl") and
        al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(head(oi), 1), 3)) and
        al_equal(xa_be_leaf_rw_op(nth(1, oi)), "l.fix.word") and
        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(nth(1, oi), 0), xa_be_leaf_rw_d0(head(oi))))):
        return xa_be_leaf_rw_d0(nth(1, oi))
    else:
        return None

# `rt_ffi_read_i64` fits test `(l.eq (l.sar h 3) w)` with `h = (l.shl w 3)` that the `ffok_` fix.word boxes; returns w.
def xa_be_leaf_rw_fits_i64_w(ref, fi, fx):
    s = (
        xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(fi, 0)), "l.sar")
        if al_equal(xa_be_leaf_rw_op(fi), "l.eq")
        else None
    )
    h = (
        xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(s, 0)), "l.shl")
        if (al_truthy(s) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(s, 1), 3)))
        else None
    )
    w = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(h, 0))
        if (al_truthy(h) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(h, 1), 3)))
        else None
    )
    if (al_truthy(w) and
        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(fi, 1), w)) and
        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(fx, 0), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(s, 0))))):
        return w
    else:
        return None

# Address flow of load ld: `(base-word offset-word-or-nil disp-n)` for `(l.load i64 ptr d)` / `(l.loadx i64 ptr off 1 d)`
# with `ptr = (l.i64.to.ptr (l.shr wp 3))` carrying `("cap" "ffi")`, or nil.
def xa_be_leaf_rw_load_addr(ref, ld):
    li = xa_be_leaf_rw_dinst(ref, ld)
    op = (xa_be_leaf_rw_op(li) if al_truthy(li) else "")
    pi = (
        xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(li, 1)), "l.i64.to.ptr")
        if (al_truthy(li) and
            al_truthy(xa_be_leaf_op_ty_p(xa_be_leaf_rw_arg(li, 0), "i64")) and
            al_equal(xa_be_leaf_rw_dty(li), "i64"))
        else None
    )
    cap = (xa_air_v_get_attr(xa_air_inst_attrs(pi), "cap") if al_truthy(pi) else None)
    bi = (
        xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(pi, 0)), "l.shr")
        if (al_truthy(pi) and al_truthy(cap) and al_equal(str(tail(cap)), "ffi"))
        else None
    )
    wp = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(bi, 0))
        if (al_truthy(bi) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(bi, 1), 3)))
        else None
    )
    if (wp is None):
        return None
    elif (al_equal(op, "l.load") and
        al_num_eq(xa_list_len(xa_air_inst_args(li)), 3) and
        pairp(xa_be_leaf_rw_arg(li, 2)) and
        al_eq(head(xa_be_leaf_rw_arg(li, 2)), sym("imm-i"))):
        return [wp, None, nth(1, xa_be_leaf_rw_arg(li, 2))]
    elif (al_equal(op, "l.loadx") and
        al_num_eq(xa_list_len(xa_air_inst_args(li)), 5) and
        al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(li, 3), 1)) and
        pairp(xa_be_leaf_rw_arg(li, 4)) and
        al_eq(head(xa_be_leaf_rw_arg(li, 4)), sym("imm-i")) and
        numberp(nth(1, xa_be_leaf_rw_arg(li, 4))) and
        (not f64p(nth(1, xa_be_leaf_rw_arg(li, 4))))):
        oi = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(li, 2)), "l.sar")
        ow = (
            xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 0))
            if (al_truthy(oi) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(oi, 1), 3)))
            else None
        )
        if al_truthy(ow):
            return [wp, ow, nth(1, xa_be_leaf_rw_arg(li, 4))]
        else:
            return None
    else:
        return None

# Proven-Z congruence key for R3/R3w address matching: unwraps `(l.fix.word w)` strictly when `Z(w)` holds at `lbn`.
def xa_be_leaf_rw_zkey(cfg, an, lbn, nm):
    return xa_be_leaf_rw_zkey_f(cfg, an, lbn, nm, 16)

def xa_be_leaf_rw_zkey_f(cfg, an, lbn, nm, fuel):
    k = xa_be_leaf_iv_ckey(cfg, nm)
    ins = (xa_be_leaf_iv_def(cfg, k) if (fuel > 0) else None)
    w = (
        xa_be_leaf_iv_a0var(ins)
        if (al_truthy(ins) and al_equal(str(xa_air_inst_op(ins)), "l.fix.word"))
        else None
    )
    if (al_truthy(w) and al_truthy(xa_be_leaf_iv_z(xa_be_leaf_rw_av(an, lbn, [sym("var"), w])))):
        return xa_be_leaf_rw_zkey_f(cfg, an, lbn, w, al_wrap((fuel - 1)))
    else:
        return k

# Match `ovn` (after unwrapping `l.fix.word` / congruence) against `(wo + 8*disp)` when `l.loadx` carries non-zero `disp`.
# `l.fix.word` may live in the cold block (`cb`, not dominating `lbn`), so unwrap it directly on `ovn`; `Z(wo)` is
# then verified at `lbn` by `xa-be-leaf-rw-addr-safe-p` (implying `Z(wo + 8*disp)` since `8*disp` has low 3 bits zero).
def xa_be_leaf_rw_r3_off_disp_ok_p(ref, cfg, an, lbn, wo, disp, ovn):
    fi = xa_be_leaf_rw_dop(ref, ovn, "l.fix.word")
    ok = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(fi, 0))
        if al_truthy(fi)
        else xa_be_leaf_rw_zkey(cfg, an, lbn, ovn)
    )
    ai = (xa_be_leaf_rw_dinst(ref, ok) if al_truthy(ok) else None)
    aop = (xa_be_leaf_rw_op(ai) if al_truthy(ai) else "")
    a0 = (
        xa_be_leaf_rw_arg(ai, 0)
        if (al_truthy(ai) and (al_equal(aop, "l.add") or al_equal(aop, "l.sub")))
        else None
    )
    a1 = (xa_be_leaf_rw_arg(ai, 1) if al_truthy(a0) else None)
    delta = (
        (nth(1, a1) if al_equal(aop, "l.add") else (0 - nth(1, a1)))
        if (pairp(a1) and al_eq(head(a1), sym("imm-i")) and numberp(nth(1, a1)) and (not f64p(nth(1, a1))))
        else None
    )
    return (
        (
            pairp(a0) and
            (
                al_eq(head(a0), sym("var")) and
                (
                    al_bool(al_num_eq(delta, (8 * disp))) and
                    al_equal(xa_be_leaf_rw_zkey(cfg, an, lbn, nth(1, a0)), xa_be_leaf_rw_zkey(cfg, an, lbn, wo))
                )
            )
        )
        if al_truthy(delta)
        else None
    )

# Nontrapping address proof (N1)-(N3) at block lbn for address tuple `(wp wo disp)` against cold call `(pv ov)`:
# tag-0 base and offset words, base `lo >= 8`, and exact sum in `[8, 2^63 - 8]` or a dominating positive `l.add`.
def xa_be_leaf_rw_addr_safe_p(ref, an, lbn, ad, pv, ov):
    cfg = an.get("cfg")
    pvn = xa_be_leaf_rw_vname(pv)
    ovn = xa_be_leaf_rw_vname(ov)
    oc = (xa_be_leaf_rw_dop(ref, ovn, "h.const") if al_truthy(ovn) else None)
    cn = (
        nth(1, xa_be_leaf_rw_arg(oc, 0))
        if (al_truthy(oc) and
            pairp(xa_be_leaf_rw_arg(oc, 0)) and
            al_eq(head(xa_be_leaf_rw_arg(oc, 0)), sym("imm-i")))
        else None
    )
    disp = (nth(2, ad) if al_truthy(ad) else None)
    addr_ok = (
        (
            (
                (
                    ((
                        (al_bool(al_num_eq(cn, disp)) if al_truthy(xa_be_leaf_iv_fix_p(cn)) else None)
                        if al_truthy(cn)
                        else None
                    ) if (nth(1, ad) is None) else (al_equal(xa_be_leaf_rw_zkey(cfg, an, lbn, nth(1, ad)), xa_be_leaf_rw_zkey(cfg, an, lbn, ovn)) if ((disp is None) or al_num_eq(disp, 0)) else xa_be_leaf_rw_r3_off_disp_ok_p(ref, cfg, an, lbn, nth(1, ad), disp, ovn)))
                    if al_equal(xa_be_leaf_rw_zkey(cfg, an, lbn, nth(0, ad)), xa_be_leaf_rw_zkey(cfg, an, lbn, pvn))
                    else None
                )
                if al_truthy(ovn)
                else None
            )
            if al_truthy(pvn)
            else None
        )
        if al_truthy(ad)
        else None
    )
    awp = (xa_be_leaf_rw_av(an, lbn, [sym("var"), nth(0, ad)]) if al_truthy(addr_ok) else None)
    awo = (None if (not al_truthy(addr_ok)) else (xa_be_leaf_iv_const((8 * cn)) if (nth(1, ad) is None) else xa_be_leaf_rw_av(an, lbn, [sym("var"), nth(1, ad)])))
    d8 = ((8 * disp) if (al_truthy(addr_ok) and al_truthy(nth(1, ad)) and numberp(disp)) else 0)
    return (
        (
            (
                (
                    (
                        True
                        if ((((xa_be_leaf_iv_lo(awp) + xa_be_leaf_iv_lo(awo)) + d8) >= 8) and
                            (((xa_be_leaf_iv_hi(awp) + xa_be_leaf_iv_hi(awo)) + d8) <= (xa_be_leaf_iv_p63() - 8)))
                        else (
                            xa_be_leaf_rw_sum_guard_p(ref, an, lbn, nth(0, ad), nth(1, ad), ((8 * cn) if (nth(1, ad) is None) else None))
                            if al_num_eq(d8, 0)
                            else None
                        )
                    )
                    if (xa_be_leaf_iv_lo(awp) >= 8)
                    else None
                )
                if al_truthy(xa_be_leaf_iv_z(awo))
                else None
            )
            if al_truthy(xa_be_leaf_iv_z(awp))
            else None
        )
        if al_truthy(addr_ok)
        else None
    )

# Nontrapping-read proof (N1)-(N3) at the load block (N0 is Invariant I1). When the cold arm is a pure
# `rt_i64_to_val(w)` boxing of the already-loaded word (`'raw-box`), no memory re-read occurs and verifying the
# FFI load provenance is sufficient.
def xa_be_leaf_rw_r3_safe_p(ref, an, m):
    ld = nth(5, m)
    ad = xa_be_leaf_rw_load_addr(ref, ld)
    if al_eq(nth(7, m), sym("raw-box")):
        return al_bool((not (ad is None)))
    else:
        lbn = head(xa_be_leaf_rw_def(ref, ld))
        return xa_be_leaf_rw_addr_safe_p(ref, an, lbn, ad, nth(7, m), nth(8, m))

# True when some `(= s (l.add a b))` with a congruent to the base word and b congruent to the offset word (or the
# immediate 8n), defined in a block that DOMINATES the load block, has `S(s) lo > 0` at the load block (a surviving
# dominating `(l.gt sum 0)` true edge). A sum computed in a sibling block carries that block's path refinement (for
# example `off > 0`), which never holds at a load the sibling does not dominate (Neon R1 CRITICAL-4).
def xa_be_leaf_rw_sum_guard_p(ref, an, lbn, wp, wo, k):
    return xa_be_leaf_rw_sum_guard_ns(ref, an, lbn, wp, wo, k, ref.get("order"))

def xa_be_leaf_rw_sum_guard_ns(ref, an, lbn, wp, wo, k, ns):
    if (ns is None):
        return None
    elif (al_truthy((
            lambda bidx, lidx:
                (
                    (xa_be_leaf_iv_dom_p(an.get("idom"), bidx, lidx) if al_truthy(lidx) else None)
                    if al_truthy(bidx)
                    else None
                )
        )(xa_be_leaf_iv_bidx(an, head(ns)), xa_be_leaf_iv_bidx(an, lbn))) and
        al_truthy(xa_be_leaf_rw_sum_guard_is(ref, an, lbn, wp, wo, k, xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref, head(ns)))))):
        return True
    else:
        return xa_be_leaf_rw_sum_guard_ns(ref, an, lbn, wp, wo, k, tail(ns))

def xa_be_leaf_rw_sum_guard_is(ref, an, lbn, wp, wo, k, is_):
    if (is_ is None):
        return None
    elif al_truthy((
        lambda i:
            (
                lambda cfg:
                    (
                        lambda a:
                            (
                                lambda b:
                                    (
                                        (
                                            (
                                                (
                                                    al_bool((xa_be_leaf_iv_lo(xa_be_leaf_rw_av(an, lbn, [sym("var"), xa_be_leaf_rw_d0(i)])) > 0))
                                                    if al_truthy((
                                                        xa_be_leaf_rw_imm_p(b, k)
                                                        if (wo is None)
                                                        else (
                                                            al_equal(xa_be_leaf_rw_zkey(cfg, an, lbn, xa_be_leaf_rw_vname(b)), xa_be_leaf_rw_zkey(cfg, an, lbn, wo))
                                                            if al_truthy(xa_be_leaf_rw_vname(b))
                                                            else None
                                                        )
                                                    ))
                                                    else None
                                                )
                                                if al_equal(xa_be_leaf_rw_zkey(cfg, an, lbn, xa_be_leaf_rw_vname(a)), xa_be_leaf_rw_zkey(cfg, an, lbn, wp))
                                                else None
                                            )
                                            if al_truthy(xa_be_leaf_rw_vname(a))
                                            else None
                                        )
                                        if al_equal(xa_be_leaf_rw_op(i), "l.add")
                                        else None
                                    )
                            )(xa_be_leaf_rw_arg(i, 1))
                    )(xa_be_leaf_rw_arg(i, 0))
            )(an.get("cfg"))
    )(head(is_))):
        return True
    else:
        return xa_be_leaf_rw_sum_guard_is(ref, an, lbn, wp, wo, k, tail(is_))

# Collect EVERY `int` type guard on word w across ref's blocks (unlike `int-guard` which stops at the first).
def xa_be_leaf_rw_int_guards_all(ref, w):
    return xa_be_leaf_rw_iga_ns(ref, ref.get("order"), w, None)

def xa_be_leaf_rw_iga_ns(ref, ns, w, acc):
    if (ns is None):
        return reverse(acc)
    else:
        m = xa_be_leaf_rw_int_guard_at(ref, head(ns), w)
        return xa_be_leaf_rw_iga_ns(ref, tail(ns), w, (cons(m, acc) if al_truthy(m) else acc))

# Exact constant operand key for R3-eq false-arm equivalence: `('imm . k)` for `(imm-i k)` or `(h.const (imm-i k))`,
# `'nil` for `(h.const (imm-nil))`, else nil.
def xa_be_leaf_rw_r3eq_const(ref, o):
    if (pairp(o) and al_eq(head(o), sym("imm-i")) and numberp(nth(1, o))):
        return cons(sym("imm"), nth(1, o))
    elif al_truthy(xa_be_leaf_rw_vname(o)):
        hi = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(o), "h.const")
        a0 = (xa_be_leaf_rw_arg(hi, 0) if al_truthy(hi) else None)
        if (pairp(a0) and
            al_eq(head(a0), sym("imm-i")) and
            numberp(nth(1, a0)) and
            al_truthy(xa_be_leaf_iv_fix_p(nth(1, a0)))):
            return cons(sym("imm"), nth(1, a0))
        elif (pairp(a0) and al_eq(head(a0), sym("imm-nil"))):
            return None
        else:
            return None
    else:
        return None

# Match the `rt_b_num_eq` cold arm `cb` of an R3-eq diamond on carrier `r`: returns `(k ne-nm)` or nil.
def xa_be_leaf_rw_r3eq_cold(ref, cb, r, signed_p):
    hit = xa_be_leaf_rw_r3eq_cold_scan(ref, xa_be_leaf_rb_insts(cb), r, None, None, None)
    if ((hit is None) or al_eq(hit, sym("fail"))):
        return None
    else:
        k = nth(0, hit)
        ne = nth(1, hit)
        if (numberp(k) and
            al_truthy(xa_be_leaf_iv_fix_p(k)) and
            (al_truthy(signed_p) or (k >= 0)) and
            al_truthy(ne)):
            return [k, ne]
        else:
            return None

def xa_be_leaf_rw_r3eq_cold_scan(ref, is_, r, call, rb, ne):
    if (is_ is None):
        if (al_truthy(call) and al_truthy(rb) and al_truthy(ne)):
            return [head(call), ne]
        else:
            return None
    else:
        i = head(is_)
        op = xa_be_leaf_rw_op(i)
        rs = xa_be_leaf_rw_rt_sym(i)
        if ((call is None) and
            al_equal(rs, "rt_b_num_eq") and
            al_num_eq(xa_list_len(xa_air_inst_args(i)), 3)):
            a1 = xa_be_leaf_rw_arg(i, 1)
            a2 = xa_be_leaf_rw_arg(i, 2)
            ko = (a2 if al_truthy(xa_be_leaf_rw_var_p(a1, r)) else (a1 if al_truthy(xa_be_leaf_rw_var_p(a2, r)) else None))
            kc = (xa_be_leaf_rw_r3eq_const(ref, ko) if al_truthy(ko) else None)
            if (pairp(kc) and al_eq(head(kc), sym("imm"))):
                return xa_be_leaf_rw_r3eq_cold_scan(ref, tail(is_), r, cons(tail(kc), xa_be_leaf_rw_d0(i)), rb, ne)
            else:
                return sym("fail")
        elif (not al_truthy(xa_be_leaf_rw_pure_p(i))):
            return sym("fail")
        elif (al_truthy(call) and
            (rb is None) and
            al_equal(op, "l.val.bits") and
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i, 0), tail(call)))):
            return xa_be_leaf_rw_r3eq_cold_scan(ref, tail(is_), r, call, xa_be_leaf_rw_d0(i), ne)
        elif (al_truthy(rb) and
            (ne is None) and
            al_equal(op, "l.ne") and
            ((al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i, 0), rb)) and
                    al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i, 1), 7))) or
                (al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i, 1), rb)) and
                    al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i, 0), 7))))):
            return xa_be_leaf_rw_r3eq_cold_scan(ref, tail(is_), r, call, rb, xa_be_leaf_rw_d0(i))
        else:
            return xa_be_leaf_rw_r3eq_cold_scan(ref, tail(is_), r, call, rb, ne)

# Match `cmp = (l.eq w (imm-i 8*k))` (either order) in fast arm `fb` with NO other reads of `w` or `r`: returns `cmp-ins` or nil.
def xa_be_leaf_rw_r3eq_fast_cmp(ref, fb, r, w, k):
    hit = xa_be_leaf_rw_r3eq_fc_scan(xa_be_leaf_rb_insts(fb), r, w, (8 * k), None)
    if (al_truthy(hit) and
        (not al_eq(hit, sym("fail"))) and
        al_num_eq(xa_be_leaf_rw_count_ops(xa_air_term_args(xa_be_leaf_rb_term(fb)), r, 0), 0) and
        al_num_eq(xa_be_leaf_rw_count_ops(xa_air_term_args(xa_be_leaf_rb_term(fb)), w, 0), 0)):
        return hit
    else:
        return None

def xa_be_leaf_rw_r3eq_fc_scan(is_, r, w, k8, found):
    if (is_ is None):
        return found
    else:
        i = head(is_)
        op = xa_be_leaf_rw_op(i)
        as_ = xa_air_inst_args(i)
        if (not al_truthy(xa_be_leaf_rw_pure_p(i))):
            return sym("fail")
        elif ((found is None) and
            al_equal(op, "l.eq") and
            al_num_eq(xa_list_len(as_), 2) and
            ((al_truthy(xa_be_leaf_rw_var_p(head(as_), w)) and
                    al_truthy(xa_be_leaf_rw_imm_p(nth(1, as_), k8))) or
                (al_truthy(xa_be_leaf_rw_var_p(nth(1, as_), w)) and
                    al_truthy(xa_be_leaf_rw_imm_p(head(as_), k8))))):
            return xa_be_leaf_rw_r3eq_fc_scan(tail(is_), r, w, k8, i)
        elif ((xa_be_leaf_rw_count_ops(as_, r, 0) > 0) or (xa_be_leaf_rw_count_ops(as_, w, 0) > 0)):
            return sym("fail")
        else:
            return xa_be_leaf_rw_r3eq_fc_scan(tail(is_), r, w, k8, found)

# Unwrap optional `(l.fix.word (l.shl sel 3))` around a `l.select` return value for R3-eq `"ret"` arm matching.
def xa_be_leaf_rw_r3eq_ret_sel(ref, o):
    vn = xa_be_leaf_rw_vname(o)
    i0 = (xa_be_leaf_rw_dinst(ref, vn) if al_truthy(vn) else None)
    if (i0 is None):
        return None
    elif al_equal(xa_be_leaf_rw_op(i0), "l.select"):
        return i0
    elif al_equal(xa_be_leaf_rw_op(i0), "l.fix.word"):
        s1 = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i0, 0)), "l.shl")
        v2 = (
            xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(s1, 0))
            if (al_truthy(s1) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(s1, 1), 3)))
            else None
        )
        if al_truthy(v2):
            return xa_be_leaf_rw_dop(ref, v2, "l.select")
        else:
            return None
    else:
        return None

# Verify false-case equivalence between fast arm `fb` (condition `fc`) and cold arm `cb` (condition `cc`).
def xa_be_leaf_rw_r3eq_false_eq_p(ref, fb, fc, cb, cc):
    ft = xa_be_leaf_rw_top(fb)
    ct = xa_be_leaf_rw_top(cb)
    fta = xa_air_term_args(xa_be_leaf_rb_term(fb))
    cta = xa_air_term_args(xa_be_leaf_rb_term(cb))
    if (al_equal(ft, "br") and
        al_equal(ct, "br") and
        al_truthy(xa_be_leaf_rw_var_p(head(fta), fc)) and
        al_truthy(xa_be_leaf_rw_var_p(head(cta), cc)) and
        al_equal(nth(2, fta), nth(2, cta))):
        return True
    elif (al_equal(ft, "jump") and
        al_equal(ct, "jump") and
        pairp(fta) and
        pairp(cta) and
        al_equal(nth(1, head(fta)), nth(1, head(cta))) and
        al_num_eq(xa_list_len(nth(2, head(fta))), 1) and
        al_num_eq(xa_list_len(nth(2, head(cta))), 1)):
        sf = xa_be_leaf_rw_r3eq_ret_sel(ref, head(nth(2, head(fta))))
        sc = xa_be_leaf_rw_r3eq_ret_sel(ref, head(nth(2, head(cta))))
        fv = (
            xa_be_leaf_rw_r3eq_const(ref, xa_be_leaf_rw_arg(sf, 2))
            if (al_truthy(sf) and al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(sf, 0), fc)))
            else None
        )
        cv = (
            xa_be_leaf_rw_r3eq_const(ref, xa_be_leaf_rw_arg(sc, 2))
            if (al_truthy(sc) and al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(sc, 0), cc)))
            else None
        )
        return (al_bool((not (fv is None))) and al_equal(fv, cv))
    elif (al_equal(ft, "ret") and
        al_equal(ct, "ret") and
        pairp(fta) and
        pairp(cta) and
        (tail(fta) is None) and
        (tail(cta) is None)):
        sf = xa_be_leaf_rw_r3eq_ret_sel(ref, head(fta))
        sc = xa_be_leaf_rw_r3eq_ret_sel(ref, head(cta))
        fv = (
            xa_be_leaf_rw_r3eq_const(ref, xa_be_leaf_rw_arg(sf, 2))
            if (al_truthy(sf) and al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(sf, 0), fc)))
            else None
        )
        cv = (
            xa_be_leaf_rw_r3eq_const(ref, xa_be_leaf_rw_arg(sc, 2))
            if (al_truthy(sc) and al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(sc, 0), cc)))
            else None
        )
        return (al_bool((not (fv is None))) and al_equal(fv, cv))
    else:
        return None

# Match a tag-guarded fixnum-constant equality diamond headed by `hn` on wide-read carrier `r` (word `w`):
# returns `(hn fn cn n1 tr cmp-ins k tn c0 g1)` or nil.
def xa_be_leaf_rw_r3eq_at(ref, hn, r, w, signed_p):
    h = xa_be_leaf_rw_blk(ref, hn)
    ta = (
        xa_air_term_args(xa_be_leaf_rb_term(h))
        if (al_truthy(h) and al_equal(xa_be_leaf_rw_top(h), "br"))
        else None
    )
    c0 = (xa_be_leaf_rw_vname(head(ta)) if al_truthy(ta) else None)
    ci = xa_be_leaf_rw_dop(ref, c0, "l.eq")
    tn = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0))
        if (al_truthy(ci) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 1), 0)))
        else None
    )
    ti = xa_be_leaf_rw_dop(ref, tn, "l.and")
    fn = (
        nth(1, nth(1, ta))
        if (al_truthy(ti) and
            al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, 1), 7)) and
            al_truthy(xa_be_leaf_rw_word_eq_p(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, 0)), w)))
        else None
    )
    n1c = (nth(1, nth(2, ta)) if al_truthy(fn) else None)
    fb = (xa_be_leaf_rw_blk(ref, fn) if al_truthy(fn) else None)
    nb = (xa_be_leaf_rw_blk(ref, n1c) if al_truthy(n1c) else None)
    if (not (al_truthy(fb) and
        al_truthy(nb) and
        (not al_equal(fn, n1c)) and
        (nth(2, nth(1, ta)) is None) and
        (nth(2, nth(2, ta)) is None) and
        al_truthy(xa_be_leaf_rw_single_entry_p(ref, fn, hn, 1)) and
        al_truthy(xa_be_leaf_rw_single_entry_p(ref, n1c, hn, 2)))):
        return None
    else:
        direct_cold = xa_be_leaf_rw_cold_p(nb)
        nta = (
            xa_air_term_args(xa_be_leaf_rb_term(nb))
            if ((not al_truthy(direct_cold)) and al_equal(xa_be_leaf_rw_top(nb), "br"))
            else None
        )
        g1 = (xa_be_leaf_rw_vname(head(nta)) if al_truthy(nta) else None)
        g1i = xa_be_leaf_rw_dop(ref, g1, "l.eq")
        n1_ok = (
            (
                (
                    (
                        (
                            al_equal(xa_be_leaf_rb_insts(nb), [g1i]) and
                            (
                                al_bool(al_num_eq(xa_be_leaf_rw_nuses(ref, g1), 1)) and
                                (al_bool((nth(2, nth(1, nta)) is None)) and al_bool((nth(2, nth(2, nta)) is None)))
                            )
                        )
                        if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(g1i, 1), 6))
                        else None
                    )
                    if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(g1i, 0), tn))
                    else None
                )
                if al_truthy(g1i)
                else None
            )
            if (not al_truthy(direct_cold))
            else None
        )
        cn = (n1c if al_truthy(direct_cold) else (nth(1, nth(1, nta)) if al_truthy(n1_ok) else None))
        tr = (nth(1, nth(2, nta)) if al_truthy(n1_ok) else None)
        cb = (xa_be_leaf_rw_blk(ref, cn) if al_truthy(cn) else None)
        trb = (xa_be_leaf_rw_blk(ref, tr) if al_truthy(tr) else None)
        tr_ok = (
            direct_cold
            if al_truthy(direct_cold)
            else (
                (
                    (
                        (
                            (
                                xa_be_leaf_rw_single_entry_p(ref, cn, n1c, 1)
                                if al_truthy(xa_be_leaf_rw_single_entry_p(ref, tr, n1c, 2))
                                else None
                            )
                            if al_truthy(xa_be_leaf_rw_type_trap_p(xa_be_leaf_rb_term(trb)))
                            else None
                        )
                        if (xa_be_leaf_rb_insts(trb) is None)
                        else None
                    )
                    if al_truthy(xa_be_leaf_rw_cold_p(trb))
                    else None
                )
                if al_truthy(trb)
                else None
            )
        )
        cm = (
            xa_be_leaf_rw_r3eq_cold(ref, cb, r, signed_p)
            if (al_truthy(cb) and
                al_truthy(tr_ok) and
                al_truthy(xa_be_leaf_rw_cold_p(cb)) and
                al_truthy(xa_be_leaf_rw_local_defs_p(ref, cb)))
            else None
        )
        cmp = (xa_be_leaf_rw_r3eq_fast_cmp(ref, fb, r, w, nth(0, cm)) if al_truthy(cm) else None)
        if (al_truthy(cmp) and
            al_truthy(xa_be_leaf_rw_r3eq_false_eq_p(ref, fb, xa_be_leaf_rw_d0(cmp), cb, nth(1, cm)))):
            return [hn, fn, cn, (None if al_truthy(direct_cold) else n1c), tr, cmp, nth(0, cm), tn, c0, g1]
        else:
            return None

# Collect all matched R3-eq diamonds on `(r, w)` across ref's blocks.
def xa_be_leaf_rw_r3eq_all(ref, r, w, signed_p):
    return xa_be_leaf_rw_r3eq_all_ns(ref, ref.get("order"), r, w, signed_p, None)

def xa_be_leaf_rw_r3eq_all_ns(ref, ns, r, w, signed_p, acc):
    if (ns is None):
        return reverse(acc)
    else:
        m = xa_be_leaf_rw_r3eq_at(ref, head(ns), r, w, signed_p)
        return xa_be_leaf_rw_r3eq_all_ns(ref, tail(ns), r, w, signed_p, (cons(m, acc) if al_truthy(m) else acc))

# True when cold block `cbn` is the cold arm of a matched R3-eq diamond on `r`.
def xa_be_leaf_rw_r3eq_cold_p(ref, cbn, r, signed_p):
    prs = xa_be_leaf_rw_refs_to(ref, cbn)
    return (
        (
            (
                lambda p0:
                    (
                        lambda prs2:
                            al_or(
                                xa_be_leaf_rw_r3eq_at_anyw_p(ref, p0, r, cbn, signed_p),
                                lambda: (
                                    (
                                        xa_be_leaf_rw_r3eq_at_anyw_p(ref, nth(0, head(prs2)), r, cbn, signed_p)
                                        if (tail(prs2) is None)
                                        else None
                                    )
                                    if pairp(prs2)
                                    else None
                                )
                            )
                    )(xa_be_leaf_rw_refs_to(ref, p0))
            )(nth(0, head(prs)))
            if (tail(prs) is None)
            else None
        )
        if pairp(prs)
        else None
    )

def xa_be_leaf_rw_r3eq_at_anyw_p(ref, hn, r, cbn, signed_p):
    h = xa_be_leaf_rw_blk(ref, hn)
    ta = (
        xa_air_term_args(xa_be_leaf_rb_term(h))
        if (al_truthy(h) and al_equal(xa_be_leaf_rw_top(h), "br"))
        else None
    )
    c0 = (xa_be_leaf_rw_vname(head(ta)) if al_truthy(ta) else None)
    ci = xa_be_leaf_rw_dop(ref, c0, "l.eq")
    tn = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0))
        if (al_truthy(ci) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 1), 0)))
        else None
    )
    ti = xa_be_leaf_rw_dop(ref, tn, "l.and")
    w = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, 0))
        if (al_truthy(ti) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, 1), 7)))
        else None
    )
    m = (
        xa_be_leaf_rw_r3eq_at(ref, hn, r, w, signed_p)
        if (al_truthy(w) and al_truthy(xa_be_leaf_rw_word_of_p(ref, w, r)))
        else None
    )
    return (al_equal(nth(2, m), cbn) if al_truthy(m) else None)

# Apply all matched R3-eq diamonds `(hn fn cn n1 tr cmp k tn c0 g1)` using raw loaded word `raw-w`.
def xa_be_leaf_rw_r3eq_apply_all(ref, eqs, raw_w):
    if (eqs is None):
        return ref
    else:
        e = head(eqs)
        hn = nth(0, e)
        fn = nth(1, e)
        cn = nth(2, e)
        n1 = nth(3, e)
        tr = nth(4, e)
        cmp = nth(5, e)
        k = nth(6, e)
        dead = xa_append_fast([cn], ([n1, tr] if al_truthy(n1) else None))
        r1 = (
            (
                lambda ni:
                    (
                        lambda ra:
                            (
                                lambda rb:
                                    xa_be_leaf_rw_prune(xa_be_leaf_rw_rm_blks(rb, dead))
                            )(xa_be_leaf_rw_set_term(ra, hn, xa_air_mk_term("jump", [[sym("blk-ref"), fn, None]], None, None)))
                    )(xa_be_leaf_rw_repl_inst(ref, fn, cmp, ni))
            )(xa_air_mk_inst(
                    xa_air_inst_dsts(cmp),
                    "l.eq",
                    [[sym("var"), raw_w], [sym("imm-i"), k]],
                    xa_air_inst_facts(cmp),
                    xa_air_inst_src(cmp),
                    xa_air_inst_attrs(cmp)
                ))
            if al_truthy(xa_be_leaf_rw_blk(ref, hn))
            else ref
        )
        return xa_be_leaf_rw_r3eq_apply_all(r1, tail(eqs), raw_w)

# Classify the reads of the join parameter r: `ret`, edge arguments into pass-through parameters, the exact
# `-> int` return-guard exemption, R3-eq fixnum-constant equality diamonds, an R4 diamond head, or the cold
# `rt_w1d_val_to_low_u64` arm of an R4 diamond. Returns `(guards words tags eqs)` or 'fail.
def xa_be_leaf_rw_r3_closure_t(ref, pset, r, ss, gs, ws, ts, eqs, signed_p):
    if (ss is None):
        return [gs, ws, ts, eqs]
    else:
        s = head(ss)
        i = nth(2, s)
        if al_truthy(xa_be_leaf_rw_edge_site_p(ref, s, r, pset)):
            return xa_be_leaf_rw_r3_closure_t(ref, pset, r, tail(ss), gs, ws, ts, eqs, signed_p)
        elif (al_eq(nth(1, s), sym("term")) and al_equal(str(xa_air_term_op(i)), "ret")):
            return xa_be_leaf_rw_r3_closure_t(ref, pset, r, tail(ss), gs, ws, ts, eqs, signed_p)
        elif (al_eq(nth(1, s), sym("inst")) and
            al_equal(xa_be_leaf_rw_op(i), "call.rt") and
            al_equal(xa_be_leaf_rw_rt_sym(i), "rt_w1d_val_to_low_u64")):
            return xa_be_leaf_rw_r3_closure_t(ref, pset, r, tail(ss), gs, ws, ts, eqs, signed_p)
        elif (al_eq(nth(1, s), sym("inst")) and
            al_equal(xa_be_leaf_rw_op(i), "call.rt") and
            al_equal(xa_be_leaf_rw_rt_sym(i), "rt_b_num_eq") and
            al_truthy(xa_be_leaf_rw_r3eq_cold_p(ref, nth(0, s), r, signed_p))):
            return xa_be_leaf_rw_r3_closure_t(ref, pset, r, tail(ss), gs, ws, ts, eqs, signed_p)
        elif (al_eq(nth(1, s), sym("inst")) and al_equal(xa_be_leaf_rw_op(i), "l.val.bits")):
            w = xa_be_leaf_rw_d0(i)
            gs1 = xa_be_leaf_rw_int_guards_all(ref, w)
            eqs1 = xa_be_leaf_rw_r3eq_all(ref, r, w, signed_p)
            wt = xa_be_leaf_rw_u64_w(ref, w, xa_be_leaf_rw_sites(ref, w), None)
            if ((gs1 is None) and (eqs1 is None) and al_eq(wt, sym("fail"))):
                return sym("fail")
            else:
                return xa_be_leaf_rw_r3_closure_t(ref, pset, r, tail(ss), xa_append_fast(gs1, gs), cons(w, ws), xa_append_fast(
                    (None if al_eq(wt, sym("fail")) else wt),
                    xa_append_fast(xa_be_leaf_rw_r3eq_tags(eqs1, None), ts)
                ), xa_append_fast(eqs1, eqs), signed_p)
        else:
            return sym("fail")

def xa_be_leaf_rw_r3eq_tags(eqs, acc):
    if (eqs is None):
        return acc
    else:
        return xa_be_leaf_rw_r3eq_tags(tail(eqs), cons(nth(7, head(eqs)), acc))

# (R3) Wide-read collapse at join jn: replace the join parameter by the raw loaded word (sort `i64-raw`, return
# provenance signed for `rt_ffi_read_i64`, unsigned for `rt_ffi_read_u64_be`), delete the pure `ffok_` arm and the
# cold reread (unobservable under the stable-storage precondition and the nontrapping-read proof), and consume every
# use of the parameter in the same transaction.
def xa_be_leaf_rw_r3(ref, jn):
    m = xa_be_leaf_rw_r3_match(ref, jn)
    if (m is None):
        return sym("fail")
    else:
        ra = xa_be_leaf_rw_an(ref)
        ref1 = head(ra)
        an = tail(ra)
        r = (
            None
            if al_eq(an, sym("fail"))
            else head(head(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(ref1, jn))))
        )
        signed_p = al_equal(nth(3, m), "rt_ffi_read_i64")
        pset = (xa_be_leaf_rw_pass_closure(ref1, [r]) if al_truthy(r) else None)
        cl = (
            xa_be_leaf_rw_r3_closure_t(ref1, pset, r, xa_be_leaf_rw_sites(ref1, r), None, None, None, None, signed_p)
            if (al_truthy(r) and al_truthy(xa_be_leaf_rw_r3_safe_p(ref1, an, m)))
            else sym("fail")
        )
        if al_eq(cl, sym("fail")):
            return sym("fail")
        else:
            w = nth(4, m)
            r0 = xa_be_leaf_rw_r3eq_apply_all(ref1, nth(3, cl), w)
            r1 = xa_be_leaf_rw_fold_guards(r0, nth(0, cl))
            kp = xa_be_leaf_rw_r3_keep_p(nth(3, m), r1.get("cret"))
            r2k = (
                xa_be_leaf_rw_collapse_q_keep(r1, r, xa_be_leaf_rw_diamond_heads(r1, r, r1.get("order"), None, None), None)
                if al_truthy(kp)
                else cons(
                    xa_be_leaf_rw_collapse_q(r1, r, xa_be_leaf_rw_diamond_heads(r1, r, r1.get("order"), None, None)),
                    None
                )
            )
            r2 = head(r2k)
            sw = xa_append_fast(
                xa_be_leaf_rw_tag_eqs(ref1, nth(2, cl), None),
                xa_append_fast(nth(2, cl), nth(1, cl))
            )
            r3 = (
                sym("fail")
                if al_eq(r2, sym("fail"))
                else xa_be_leaf_rw_sweep(xa_be_leaf_rw_r3_apply(r2, jn, m, r, w), sw)
            )
            if (al_eq(r3, sym("fail")) or
                (not al_truthy(xa_be_leaf_rw_closure_empty_p(r3, cons(w, xa_be_leaf_rw_list_rm(pset, r)))))):
                return sym("fail")
            else:
                return xa_be_leaf_rw_dirty(
                    xa_be_leaf_rw_log(
                        map_put(xa_be_leaf_rw_retype_all(r3, xa_be_leaf_rw_list_rm(pset, r), "i64"), "rp", xa_be_leaf_rw_rp_all(xa_be_leaf_rw_rp_all(r3.get("rp"), cons(w, xa_be_leaf_rw_list_rm(pset, r)), (sym("signed") if al_truthy(signed_p) else sym("unsigned"))), tail(r2k), sym("unsigned"))),
                        [sym("r3"), jn, nth(3, m)]
                    )
                )

# True when R3 keeps the R4 joins on its read word: a signed `rt_ffi_read_i64` read under C `-> u64` only.
def xa_be_leaf_rw_r3_keep_p(rsym, cret):
    return (al_equal(rsym, "rt_ffi_read_i64") and al_equal(cret, "u64"))

# R3 under C `-> u64` on a signed `rt_ffi_read_i64` word: collapse each R4 diamond on q as `collapse-q` does, but keep
# the join parameter J (retyped `i64`, fed by the raw word on the head's new `(jump J q)`) so the `val_to_low_u64`
# result keeps its own `'unsigned` provenance (the low 64 bits of the signed word, the same bits). `rp` records how a
# `ret` consumer reads a raw word, and only R5/R5u64 (unsigned boxes) put a kept parameter under a `ret`. Returns
# `(ref . kept-params)`, or `('fail)` (also when a join would be the entry block).
def xa_be_leaf_rw_collapse_q_keep(ref, q, heads, acc):
    if (heads is None):
        return cons(ref, acc)
    else:
        m = xa_be_leaf_rw_r4_match(ref, head(heads), q)
        if ((m is None) or al_equal(nth(2, m), head(ref.get("order")))):
            return cons(sym("fail"), None)
        else:
            hn = head(heads)
            jn = nth(2, m)
            pn = head(head(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(ref, jn))))
            r1 = xa_be_leaf_rw_retype_param(ref, pn, "i64")
            r2 = xa_be_leaf_rw_set_term(
                r1,
                hn,
                xa_air_mk_term("jump", [[sym("blk-ref"), jn, [[sym("var"), q]]]], None, None)
            )
            r3 = xa_be_leaf_rw_rm_blks(r2, [nth(0, m), nth(1, m)])
            return xa_be_leaf_rw_collapse_q_keep(xa_be_leaf_rw_log(r3, [sym("r4k"), hn, jn]), q, tail(heads), cons(pn, acc))

def xa_be_leaf_rw_rp_all(m, ns, v):
    if (ns is None):
        return m
    else:
        return xa_be_leaf_rw_rp_all(map_put(m, head(ns), v), tail(ns), v)

def xa_be_leaf_rw_fold_guards(ref, gs):
    if (gs is None):
        return ref
    else:
        g = head(gs)
        return xa_be_leaf_rw_fold_guards((
            xa_be_leaf_rw_guard_fold_keep(ref, g)
            if (al_truthy(xa_be_leaf_rw_blk(ref, nth(0, g))) and al_truthy(xa_be_leaf_rw_blk(ref, nth(1, g))))
            else ref
        ), tail(gs))

# Apply the matched R3 footprint: L jumps to J, O and C are deleted, J's parameter becomes the word w, and the dead
# fits chain and the parameter's dead words are swept.
def xa_be_leaf_rw_r3_apply(ref, jn, m, r, w):
    jb = xa_be_leaf_rw_blk(ref, jn)
    r1 = xa_be_leaf_rw_put_blk(
        ref,
        xa_be_leaf_rb_mk(jn, None, xa_be_leaf_rb_insts(jb), xa_be_leaf_rb_term(jb), xa_be_leaf_rb_attrs(jb))
    )
    r2 = xa_be_leaf_rw_set_term(
        r1,
        nth(0, m),
        xa_air_mk_term("jump", [[sym("blk-ref"), jn, None]], None, None)
    )
    r3 = xa_be_leaf_rw_rm_blks(r2, [nth(1, m), nth(2, m)])
    r4 = xa_be_leaf_rw_subst(r3, r, [sym("var"), w])
    return xa_be_leaf_rw_sweep(r4, xa_be_leaf_rw_r3_chain(r4, nth(6, m), None))

# The fits compare and its pure operand chain (sar/shl of w), collected by name.
def xa_be_leaf_rw_r3_chain(ref, fits, acc):
    i = (xa_be_leaf_rw_dinst(ref, fits) if al_truthy(fits) else None)
    if ((i is None) or
        (not al_truthy(xa_be_leaf_rw_pure_p(i))) or
        al_truthy(member(fits, acc)) or
        (xa_list_len(acc) > 4)):
        return acc
    else:
        return xa_be_leaf_rw_r3_chain(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i, 0)), cons(fits, acc))

# Cold write call of an R3w cold block `cb`: `(call.rt ...)` (4 args) alone, or 1 cold-sunk pure fixnum offset
# (`h.const (i k)` or `l.fix.word w`), or 2 cold-sunk ops (`l.add/l.sub w (i 8*d)` + `l.fix.word`) used solely as
# arg 2 (`offv`), with all defs strictly local to `cb` (checked in O(1) after the 1..3-inst shape matches).
def xa_be_leaf_rw_r3w_cold_call(ref, cb):
    ci = (xa_be_leaf_rb_insts(cb) if (al_truthy(cb) and al_truthy(xa_be_leaf_rw_cold_p(cb))) else None)
    call = (head(ci) if (pairp(ci) and (tail(ci) is None) and al_num_eq(xa_list_len(xa_air_inst_args(head(ci))), 4)) else ((
        lambda c0:
            (
                lambda call:
                    (
                        lambda ds:
                            (
                                lambda cn:
                                    (
                                        lambda op0:
                                            (
                                                lambda a0:
                                                    (
                                                        lambda c0_ok:
                                                            (
                                                                call
                                                                if (al_truthy(cn) and
                                                                    al_truthy(c0_ok) and
                                                                    al_num_eq(xa_list_len(xa_air_inst_args(call)), 4) and
                                                                    al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(call, 2), cn)) and
                                                                    al_num_eq(xa_be_leaf_rw_nuses(ref, cn), 1))
                                                                else None
                                                            )
                                                    )(al_or(
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (xa_be_leaf_iv_fix_p(nth(1, a0)) if (not f64p(nth(1, a0))) else None)
                                                                            if numberp(nth(1, a0))
                                                                            else None
                                                                        )
                                                                        if al_eq(head(a0), sym("imm-i"))
                                                                        else None
                                                                    )
                                                                    if pairp(a0)
                                                                    else None
                                                                )
                                                                if al_equal(op0, "h.const")
                                                                else None
                                                            ),
                                                            lambda: (al_equal(op0, "l.fix.word") and (pairp(a0) and al_eq(head(a0), sym("var"))))
                                                        ))
                                            )((xa_be_leaf_rw_arg(c0, 0) if al_num_eq(xa_list_len(xa_air_inst_args(c0)), 1) else None))
                                    )(xa_be_leaf_rw_op(c0))
                            )((xa_air_v_dst_name(head(ds)) if (pairp(ds) and (tail(ds) is None)) else None))
                    )(xa_air_inst_dsts(c0))
            )(nth(1, ci))
    )(head(ci)) if (pairp(ci) and pairp(tail(ci)) and (tail(tail(ci)) is None)) else ((
        lambda c0:
            (
                lambda c1:
                    (
                        lambda call:
                            (
                                lambda op0:
                                    (
                                        lambda n0:
                                            (
                                                lambda n1:
                                                    (
                                                        lambda a00:
                                                            (
                                                                lambda a01:
                                                                    (
                                                                        call
                                                                        if (al_truthy(n0) and
                                                                            al_truthy(n1) and
                                                                            (al_equal(op0, "l.add") or al_equal(op0, "l.sub")) and
                                                                            al_num_eq(xa_list_len(xa_air_inst_args(c0)), 2) and
                                                                            pairp(a00) and
                                                                            al_eq(head(a00), sym("var")) and
                                                                            pairp(a01) and
                                                                            al_eq(head(a01), sym("imm-i")) and
                                                                            numberp(nth(1, a01)) and
                                                                            (not f64p(nth(1, a01))) and
                                                                            al_num_eq(xa_be_leaf_rw_nuses(ref, n0), 1) and
                                                                            al_equal(xa_be_leaf_rw_op(c1), "l.fix.word") and
                                                                            al_num_eq(xa_list_len(xa_air_inst_args(c1)), 1) and
                                                                            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(c1, 0), n0)) and
                                                                            al_num_eq(xa_be_leaf_rw_nuses(ref, n1), 1) and
                                                                            al_num_eq(xa_list_len(xa_air_inst_args(call)), 4) and
                                                                            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(call, 2), n1)))
                                                                        else None
                                                                    )
                                                            )(xa_be_leaf_rw_arg(c0, 1))
                                                    )(xa_be_leaf_rw_arg(c0, 0))
                                            )(xa_be_leaf_rw_d0(c1))
                                    )(xa_be_leaf_rw_d0(c0))
                            )(xa_be_leaf_rw_op(c0))
                    )(nth(2, ci))
            )(nth(1, ci))
    )(head(ci)) if (pairp(ci) and pairp(tail(ci)) and pairp(tail(tail(ci))) and (tail(tail(tail(ci))) is None)) else None)))
    if (al_truthy(call) and al_truthy(xa_be_leaf_rw_local_defs_p(ref, cb))):
        return call
    else:
        return None

# True when edge arg lists `sas` and `cas` agree on every parameter `p` of `ps` (allowing unused non-entry params).
def xa_be_leaf_rw_r3w_args_eq_p(ref, ps, sas, cas, allow_dead_p):
    if ((ps is None) and (sas is None) and (cas is None)):
        return True
    elif ((ps is None) or (sas is None) or (cas is None)):
        return None
    elif ((al_truthy(allow_dead_p) and al_num_eq(xa_be_leaf_rw_nuses(ref, head(head(ps))), 0)) or
        al_equal(head(sas), head(cas))):
        return xa_be_leaf_rw_r3w_args_eq_p(ref, tail(ps), tail(sas), tail(cas), allow_dead_p)
    else:
        return None

# True when none of block parameters `ps` is referenced anywhere in operand list `os`.
def xa_be_leaf_rw_r3w_no_param_p(ps, os):
    if (ps is None):
        return True
    elif (xa_be_leaf_rw_count_ops(os, head(head(ps)), 0) > 0):
        return None
    else:
        return xa_be_leaf_rw_r3w_no_param_p(tail(ps), os)

# Effective return of terminator `tm`: `(ret . args)` when `tm` is `(ret args)` or a 1-hop `(jump jn jargs)` into
# an empty block `jn` ending in `(ret rargs)` that reads none of `jn`'s parameters; else nil.
def xa_be_leaf_rw_r3w_eff_ret(ref, tm):
    op = str(xa_air_term_op(tm))
    ta = xa_air_term_args(tm)
    if al_equal(op, "ret"):
        return cons(sym("ret"), ta)
    elif (al_equal(op, "jump") and
        pairp(ta) and
        (tail(ta) is None) and
        pairp(head(ta)) and
        al_eq(head(head(ta)), sym("blk-ref"))):
        jb = xa_be_leaf_rw_blk(ref, nth(1, head(ta)))
        jps = (xa_be_leaf_rb_params(jb) if al_truthy(jb) else None)
        jtm = (
            xa_be_leaf_rb_term(jb)
            if (al_truthy(jb) and
                (xa_be_leaf_rb_insts(jb) is None) and
                al_equal(xa_be_leaf_rw_top(jb), "ret") and
                al_num_eq(xa_list_len(jps), xa_list_len(nth(2, head(ta)))))
            else None
        )
        rargs = (xa_air_term_args(jtm) if al_truthy(jtm) else None)
        if (al_truthy(jtm) and al_truthy(xa_be_leaf_rw_r3w_no_param_p(jps, rargs))):
            return cons(sym("ret"), rargs)
        else:
            return None
    else:
        return None

# True when store-block terminator `stm` and cold-block terminator `ctm` have equivalent exits: either both `jump`
# to the same (possibly shared) join block passing identical args on every used parameter, or both resolve to an
# identical `ret` (directly or through a 1-hop empty `ret` block).
def xa_be_leaf_rw_r3w_same_exit_p(ref, stm, ctm):
    sop = str(xa_air_term_op(stm))
    cop = str(xa_air_term_op(ctm))
    sta = xa_air_term_args(stm)
    cta = xa_air_term_args(ctm)
    if (al_equal(sop, "jump") and
        al_equal(cop, "jump") and
        pairp(sta) and
        (tail(sta) is None) and
        pairp(cta) and
        (tail(cta) is None) and
        pairp(head(sta)) and
        al_eq(head(head(sta)), sym("blk-ref")) and
        pairp(head(cta)) and
        al_eq(head(head(cta)), sym("blk-ref")) and
        al_equal(nth(1, head(sta)), nth(1, head(cta)))):
        jn = nth(1, head(sta))
        jb = xa_be_leaf_rw_blk(ref, jn)
        ord = ref.get("order")
        return (
            xa_be_leaf_rw_r3w_args_eq_p(ref, xa_be_leaf_rb_params(jb), nth(2, head(sta)), nth(2, head(cta)), (pairp(ord) and al_bool((not al_equal(jn, head(ord))))))
            if al_truthy(jb)
            else None
        )
    else:
        rs = xa_be_leaf_rw_r3w_eff_ret(ref, stm)
        rc = xa_be_leaf_rw_r3w_eff_ret(ref, ctm)
        return ((al_equal(rs, rc) if al_truthy(rc) else None) if al_truthy(rs) else None)

# Address and value operand of an `i64` `l.store`/`l.storex` instruction: `(wp wo-or-nil disp val-op)` or nil.
def xa_be_leaf_rw_store_addr(ref, st):
    op = xa_be_leaf_rw_op(st)
    as_ = xa_air_inst_args(st)
    pi = (
        xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(nth(1, as_)), "l.i64.to.ptr")
        if ((al_equal(op, "l.store") or al_equal(op, "l.storex")) and
            al_truthy(xa_be_leaf_op_ty_p(nth(0, as_), "i64")))
        else None
    )
    cap = (xa_air_v_get_attr(xa_air_inst_attrs(pi), "cap") if al_truthy(pi) else None)
    bi = (
        xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(pi, 0)), "l.shr")
        if (al_truthy(pi) and al_truthy(cap) and al_equal(str(tail(cap)), "ffi"))
        else None
    )
    wp = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(bi, 0))
        if (al_truthy(bi) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(bi, 1), 3)))
        else None
    )
    if (wp is None):
        return None
    elif (al_equal(op, "l.store") and
        al_num_eq(xa_list_len(as_), 4) and
        pairp(nth(2, as_)) and
        al_eq(head(nth(2, as_)), sym("imm-i")) and
        numberp(nth(1, nth(2, as_))) and
        (not f64p(nth(1, nth(2, as_))))):
        return [wp, None, nth(1, nth(2, as_)), nth(3, as_)]
    elif (al_equal(op, "l.storex") and
        al_num_eq(xa_list_len(as_), 6) and
        al_truthy(xa_be_leaf_rw_imm_p(nth(3, as_), 1)) and
        pairp(nth(4, as_)) and
        al_eq(head(nth(4, as_)), sym("imm-i")) and
        numberp(nth(1, nth(4, as_))) and
        (not f64p(nth(1, nth(4, as_))))):
        oi = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(nth(2, as_)), "l.sar")
        ow = (
            xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 0))
            if (al_truthy(oi) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(oi, 1), 3)))
            else None
        )
        if al_truthy(ow):
            return [wp, ow, nth(1, nth(4, as_)), nth(5, as_)]
        else:
            return None
    else:
        return None

# Single effect instruction of block sb (must be an `l.store`/`l.storex`, all other instructions pure), else nil.
def xa_be_leaf_rw_r3w_only_store(is_, found):
    if (is_ is None):
        return found
    elif (al_equal(xa_be_leaf_rw_op(head(is_)), "l.store") or
        al_equal(xa_be_leaf_rw_op(head(is_)), "l.storex")):
        if al_truthy(found):
            return None
        else:
            return xa_be_leaf_rw_r3w_only_store(tail(is_), head(is_))
    elif al_truthy(xa_be_leaf_rw_pure_p(head(is_))):
        return xa_be_leaf_rw_r3w_only_store(tail(is_), found)
    else:
        return None

# Unboxed word `(raw-name . box-name)` of a boxed value `val-v` (`rt_w1d_u64_to_val` / `rt_w1d_i64_to_val`),
# verified within the value domain of write builtin sym at block ffo; nil when unprovable.
def xa_be_leaf_rw_r3w_raw(ref, an, ffo, sym_2, val_v):
    vn = xa_be_leaf_rw_vname(val_v)
    vi = (xa_be_leaf_rw_dinst(ref, vn) if al_truthy(vn) else None)
    rs = (xa_be_leaf_rw_rt_sym(vi) if al_truthy(vi) else "")
    rw = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(vi, 1))
        if (al_truthy(vi) and al_num_eq(xa_list_len(xa_air_inst_args(vi)), 2))
        else None
    )
    av = (
        xa_be_leaf_rw_av(an, ffo, [sym("var"), rw])
        if (al_truthy(rw) and al_equal(xa_be_leaf_rw_ty(ref, rw), "i64"))
        else None
    )
    if (av is None):
        return None
    elif (al_equal(sym_2, "rt_ffi_write_i64") and al_equal(rs, "rt_w1d_i64_to_val")):
        return cons(rw, vn)
    elif (al_equal(sym_2, "rt_ffi_write_i64") and
        al_equal(rs, "rt_w1d_u64_to_val") and
        (xa_be_leaf_iv_uhi(av) <= xa_be_leaf_iv_smax())):
        return cons(rw, vn)
    elif (al_equal(sym_2, "rt_ffi_write_u64_be") and al_equal(rs, "rt_w1d_u64_to_val")):
        return cons(rw, vn)
    elif (al_equal(sym_2, "rt_ffi_write_u64_be") and
        al_equal(rs, "rt_w1d_i64_to_val") and
        (xa_be_leaf_iv_lo(av) >= 0)):
        return cons(rw, vn)
    else:
        return None

# Rebuild store instruction `st` with ONLY its stored value operand replaced by `(var rw)`.
def xa_be_leaf_rw_r3w_store_repl_val(st, rw):
    as_ = xa_air_inst_args(st)
    return xa_air_mk_inst(
        xa_air_inst_dsts(st),
        xa_air_inst_op(st),
        (
            [nth(0, as_), nth(1, as_), nth(2, as_), [sym("var"), rw]]
            if al_equal(xa_be_leaf_rw_op(st), "l.store")
            else [nth(0, as_), nth(1, as_), nth(2, as_), nth(3, as_), nth(4, as_), [sym("var"), rw]]
        ),
        None,
        xa_air_inst_src(st),
        xa_air_inst_attrs(st)
    )

# Store-block-keyed structural match at non-entry store block `sbn`: O(1) CFG/cold-sibling checks reject non-matching
# blocks (`pc[sbn] == 1`, 0 params, single slot-1 `br` predecessor `pn`, single-entry slot-2 cold sibling `cn` calling
# `rt_ffi_write_i64` or `rt_ffi_write_u64_be`, and exit equivalence) before the O(I_sb) scan of `sb` (`only-store`,
# `store-addr`, and `useb`-indexed `local-defs-p`). Returns `(pn cn call sym st ad)` or nil.
def xa_be_leaf_rw_r3w_head(ref, sbn):
    ord = ref.get("order")
    pc = ref.get("pc")
    sb = (
        xa_be_leaf_rw_blk(ref, sbn)
        if (pairp(ord) and (not al_equal(sbn, head(ord))) and (sbn in pc) and al_num_eq(pc.get(sbn), 1))
        else None
    )
    stm = (xa_be_leaf_rb_term(sb) if (al_truthy(sb) and (xa_be_leaf_rb_params(sb) is None)) else None)
    sbrs = (xa_be_leaf_rw_refs_to(ref, sbn) if al_truthy(stm) else None)
    pn = (
        nth(0, head(sbrs))
        if (pairp(sbrs) and (tail(sbrs) is None) and al_num_eq(nth(1, head(sbrs)), 1))
        else None
    )
    pb = (xa_be_leaf_rw_blk(ref, pn) if al_truthy(pn) else None)
    pta = (
        xa_air_term_args(xa_be_leaf_rb_term(pb))
        if (al_truthy(pb) and al_equal(xa_be_leaf_rw_top(pb), "br"))
        else None
    )
    cn = (
        nth(1, nth(2, pta))
        if (al_truthy(pta) and
            al_equal(nth(1, nth(1, pta)), sbn) and
            (nth(2, nth(1, pta)) is None) and
            (nth(2, nth(2, pta)) is None))
        else None
    )
    cb = (
        xa_be_leaf_rw_blk(ref, cn)
        if (al_truthy(cn) and
            (not al_equal(cn, sbn)) and
            (not al_equal(cn, head(ord))) and
            al_truthy(xa_be_leaf_rw_single_entry_p(ref, cn, pn, 2)))
        else None
    )
    call = (xa_be_leaf_rw_r3w_cold_call(ref, cb) if al_truthy(cb) else None)
    sym_2 = (xa_be_leaf_rw_rt_sym(call) if al_truthy(call) else "")
    st = (
        xa_be_leaf_rw_r3w_only_store(xa_be_leaf_rb_insts(sb), None)
        if ((al_equal(sym_2, "rt_ffi_write_i64") or al_equal(sym_2, "rt_ffi_write_u64_be")) and
            al_truthy(xa_be_leaf_rw_r3w_same_exit_p(ref, stm, xa_be_leaf_rb_term(cb))))
        else None
    )
    ad = (xa_be_leaf_rw_store_addr(ref, st) if al_truthy(st) else None)
    if (al_truthy(ad) and al_truthy(xa_be_leaf_rw_local_defs_p(ref, sb))):
        return [pn, cn, call, sym_2, st, ad]
    else:
        return None

# Match `rt_ffi_write_i64` shape from store-block head `hd`: `ffo -(fvf)-> sbn, cn -> shared exit`.
def xa_be_leaf_rw_r3w_i64(ref, an, sbn, hd):
    ffo = nth(0, hd)
    call = nth(2, hd)
    st = nth(4, hd)
    ad = nth(5, hd)
    val_v = xa_be_leaf_rw_arg(call, 3)
    fvf = xa_be_leaf_rw_r3w_tag_br(ref, ffo, xa_be_leaf_rw_vname(val_v))
    shi = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(nth(3, ad)), "l.sar")
    sh_ok = (
        (
            xa_be_leaf_rw_word_of_p(
                ref,
                xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(shi, 0)),
                xa_be_leaf_rw_vname(val_v)
            )
            if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(shi, 1), 3))
            else None
        )
        if al_truthy(shi)
        else None
    )
    raw = (
        xa_be_leaf_rw_r3w_raw(ref, an, ffo, "rt_ffi_write_i64", val_v)
        if (al_truthy(fvf) and
            al_truthy(sh_ok) and
            al_truthy(xa_be_leaf_rw_addr_safe_p(ref, an, sbn, ad, xa_be_leaf_rw_arg(call, 1), xa_be_leaf_rw_arg(call, 2))))
        else None
    )
    if al_truthy(raw):
        return [ffo, sbn, st, xa_be_leaf_rw_d0(shi), None, head(raw), tail(raw), fvf]
    else:
        return None

# Match `rt_ffi_write_u64_be` shape from store-block head `hd`: `ffo -(fvf)-> ffv, c0; ffv -(ffq: fvw >= 0)-> sbn, c1 -> shared exit`.
def xa_be_leaf_rw_r3w_u64be(ref, an, sbn, hd):
    ffv = nth(0, hd)
    c1 = nth(1, hd)
    k1 = nth(2, hd)
    st = nth(4, hd)
    ad = nth(5, hd)
    ord = ref.get("order")
    pc = ref.get("pc")
    vb = (
        xa_be_leaf_rw_blk(ref, ffv)
        if (pairp(ord) and (not al_equal(ffv, head(ord))) and (ffv in pc) and al_num_eq(pc.get(ffv), 1))
        else None
    )
    vi = (xa_be_leaf_rb_insts(vb) if (al_truthy(vb) and (xa_be_leaf_rb_params(vb) is None)) else None)
    vi_ok = (
        (
            (
                (
                    (
                        xa_be_leaf_rw_local_defs_p(ref, vb)
                        if al_truthy(xa_be_leaf_rw_var_p(head(xa_air_term_args(xa_be_leaf_rb_term(vb))), xa_be_leaf_rw_d0(head(vi))))
                        else None
                    )
                    if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(head(vi), 1), 0))
                    else None
                )
                if al_equal(xa_be_leaf_rw_op(head(vi)), "l.ge")
                else None
            )
            if (tail(vi) is None)
            else None
        )
        if pairp(vi)
        else None
    )
    vrs = (xa_be_leaf_rw_refs_to(ref, ffv) if al_truthy(vi_ok) else None)
    ffo = (
        nth(0, head(vrs))
        if (pairp(vrs) and (tail(vrs) is None) and al_num_eq(nth(1, head(vrs)), 1))
        else None
    )
    ob = (
        xa_be_leaf_rw_blk(ref, ffo)
        if (al_truthy(ffo) and (not al_equal(ffo, ffv)) and (not al_equal(ffo, sbn)))
        else None
    )
    ota = (
        xa_air_term_args(xa_be_leaf_rb_term(ob))
        if (al_truthy(ob) and al_equal(xa_be_leaf_rw_top(ob), "br"))
        else None
    )
    c0 = (
        nth(1, nth(2, ota))
        if (al_truthy(ota) and
            al_equal(nth(1, nth(1, ota)), ffv) and
            (nth(2, nth(1, ota)) is None) and
            (nth(2, nth(2, ota)) is None))
        else None
    )
    b0 = (
        xa_be_leaf_rw_blk(ref, c0)
        if (al_truthy(c0) and
            (not al_equal(c0, c1)) and
            (not al_equal(c0, sbn)) and
            (not al_equal(c0, ffv)) and
            (not al_equal(c0, head(ord))) and
            al_truthy(xa_be_leaf_rw_single_entry_p(ref, c0, ffo, 2)))
        else None
    )
    k0 = (xa_be_leaf_rw_r3w_cold_call(ref, b0) if al_truthy(b0) else None)
    val_v = (
        xa_be_leaf_rw_arg(k0, 3)
        if (al_truthy(k0) and
            al_equal(xa_be_leaf_rw_rt_sym(k0), "rt_ffi_write_u64_be") and
            al_equal(xa_be_leaf_rw_arg(k0, 1), xa_be_leaf_rw_arg(k1, 1)) and
            al_equal(xa_be_leaf_rw_arg(k0, 3), xa_be_leaf_rw_arg(k1, 3)) and
            al_truthy(xa_be_leaf_rw_r3w_same_exit_p(ref, xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref, sbn)), xa_be_leaf_rb_term(b0))))
        else None
    )
    ffq = (
        xa_be_leaf_rw_d0(head(vi))
        if (al_truthy(val_v) and
            al_truthy(xa_be_leaf_rw_word_of_p(
                ref,
                xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(head(vi), 0)),
                xa_be_leaf_rw_vname(val_v)
            )))
        else None
    )
    bsn = (xa_be_leaf_rw_vname(nth(3, ad)) if al_truthy(ffq) else None)
    bsi = (xa_be_leaf_rw_dop(ref, bsn, "l.bswap") if al_truthy(bsn) else None)
    bsd = (xa_be_leaf_rw_def(ref, bsn) if al_truthy(bsi) else None)
    bs_ok = (
        (al_equal(head(bsd), sbn) and al_bool(al_num_eq(xa_be_leaf_rw_nuses(ref, bsn), 1)))
        if al_truthy(bsd)
        else None
    )
    shi = (
        xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(bsi, 0)), "l.shr")
        if al_truthy(bs_ok)
        else None
    )
    sh_ok = (
        (
            xa_be_leaf_rw_word_of_p(
                ref,
                xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(shi, 0)),
                xa_be_leaf_rw_vname(val_v)
            )
            if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(shi, 1), 3))
            else None
        )
        if al_truthy(shi)
        else None
    )
    fvf = (xa_be_leaf_rw_r3w_tag_br(ref, ffo, xa_be_leaf_rw_vname(val_v)) if al_truthy(sh_ok) else None)
    raw = (
        xa_be_leaf_rw_r3w_raw(ref, an, ffo, "rt_ffi_write_u64_be", val_v)
        if (al_truthy(fvf) and
            al_truthy(xa_be_leaf_rw_addr_safe_p(ref, an, sbn, ad, xa_be_leaf_rw_arg(k0, 1), xa_be_leaf_rw_arg(k0, 2))) and
            al_truthy(xa_be_leaf_rw_addr_safe_p(ref, an, sbn, ad, xa_be_leaf_rw_arg(k1, 1), xa_be_leaf_rw_arg(k1, 2))))
        else None
    )
    if al_truthy(raw):
        return [ffo, sbn, st, xa_be_leaf_rw_d0(shi), bsi, head(raw), tail(raw), cons(ffq, fvf)]
    else:
        return None

# Match `br (l.eq (l.and (l.val.bits vn) 7) 0)` at block ffo; returns `(fvf fvt fvw)` or nil.
def xa_be_leaf_rw_r3w_tag_br(ref, ffo, vn):
    b = xa_be_leaf_rw_blk(ref, ffo)
    ta = (
        xa_air_term_args(xa_be_leaf_rb_term(b))
        if (al_truthy(b) and al_equal(xa_be_leaf_rw_top(b), "br"))
        else None
    )
    c = (xa_be_leaf_rw_vname(head(ta)) if al_truthy(ta) else None)
    ci = xa_be_leaf_rw_dop(ref, c, "l.eq")
    t1 = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0))
        if (al_truthy(ci) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 1), 0)))
        else None
    )
    ti = xa_be_leaf_rw_dop(ref, t1, "l.and")
    w = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, 0))
        if (al_truthy(ti) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, 1), 7)))
        else None
    )
    if (al_truthy(vn) and al_truthy(w) and al_truthy(xa_be_leaf_rw_word_of_p(ref, w, vn))):
        return [c, t1, w]
    else:
        return None

# (R3w) Store-block-keyed wide-write collapse at store block `sbn`: replace the stored word directly by `raw_w`,
# fold `ffo` to `(jump sbn)`, prune the cold write copy(s) and dead value checks, and delete/log the now-dead
# `rt_w1d_u64_to_val`/`rt_w1d_i64_to_val` box. Supports private joins, shared multi-predecessor joins, and shared returns.
def xa_be_leaf_rw_r3w(ref, sbn):
    hd = xa_be_leaf_rw_r3w_head(ref, sbn)
    if (hd is None):
        return sym("fail")
    else:
        ra = xa_be_leaf_rw_an(ref)
        ref1 = head(ra)
        an = tail(ra)
        m = (None if al_eq(an, sym("fail")) else (xa_be_leaf_rw_r3w_i64(ref1, an, sbn, hd) if al_equal(nth(3, hd), "rt_ffi_write_i64") else xa_be_leaf_rw_r3w_u64be(ref1, an, sbn, hd)))
        if (m is None):
            return sym("fail")
        else:
            ffo = nth(0, m)
            st = nth(2, m)
            shn = nth(3, m)
            bsi = nth(4, m)
            rw = nth(5, m)
            boxn = nth(6, m)
            sw = nth(7, m)
            r1 = (
                xa_be_leaf_rw_repl_inst(
                    ref1,
                    sbn,
                    bsi,
                    xa_air_mk_inst(
                        xa_air_inst_dsts(bsi),
                        xa_air_inst_op(bsi),
                        [[sym("var"), rw]],
                        None,
                        xa_air_inst_src(bsi),
                        xa_air_inst_attrs(bsi)
                    )
                )
                if al_truthy(bsi)
                else xa_be_leaf_rw_repl_inst(ref1, sbn, st, xa_be_leaf_rw_r3w_store_repl_val(st, rw))
            )
            r2 = xa_be_leaf_rw_prune(xa_be_leaf_rw_set_term(r1, ffo, xa_air_mk_term("jump", [[sym("blk-ref"), sbn, None]], None, None)))
            r3 = xa_be_leaf_rw_sweep(r2, cons(shn, sw))
            r4 = (
                xa_be_leaf_rw_del_def(r3, boxn, sym("r3w"))
                if al_num_eq(xa_be_leaf_rw_nuses(r3, boxn), 0)
                else r3
            )
            return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r4, [sym("r3w"), sbn]))

# (R5) `(ret (call.rt (sym rt_w1d_u64_to_val) r))` whose box is read only by that `ret` of a C `-> u64` export:
# return r (sort `i64-raw`, `rp = unsigned`), declining if r already carries conflicting `'signed` provenance.
def xa_be_leaf_rw_r5(ref, bn):
    b = xa_be_leaf_rw_blk(ref, bn)
    ta = (
        xa_air_term_args(xa_be_leaf_rb_term(b))
        if (al_truthy(b) and al_equal(xa_be_leaf_rw_top(b), "ret"))
        else None
    )
    v = (xa_be_leaf_rw_vname(head(ta)) if (al_truthy(ta) and (tail(ta) is None)) else None)
    ci = (xa_be_leaf_rw_dinst(ref, v) if al_truthy(v) else None)
    x = (
        xa_be_leaf_rw_arg(ci, 1)
        if (al_truthy(ci) and
            al_equal(ref.get("cret"), "u64") and
            al_equal(xa_be_leaf_rw_rt_sym(ci), "rt_w1d_u64_to_val") and
            al_num_eq(xa_list_len(xa_air_inst_args(ci)), 2) and
            al_num_eq(xa_be_leaf_rw_nuses(ref, v), 1))
        else None
    )
    xn = (xa_be_leaf_rw_vname(x) if al_truthy(x) else None)
    rp = ref.get("rp")
    if ((xn is None) or ((xn in rp) and (not al_eq(rp.get(xn), sym("unsigned"))))):
        return sym("fail")
    else:
        return xa_be_leaf_rw_dirty(
            xa_be_leaf_rw_log(
                map_put(xa_be_leaf_rw_del_def(
                    xa_be_leaf_rw_set_term(ref, bn, xa_air_mk_term("ret", [x], None, None)),
                    v,
                    sym("r5")
                ), "rp", map_put(rp, xn, sym("unsigned"))),
                [sym("r5"), bn]
            )
        )

# (R5u) Interval-proved fixnum lowering of `(= (dn val) (call.rt (sym rt_w1d_u64_to_val|rt_u64_to_val) x))`:
# when `U(x) <= 2^60 - 1`, the fast path ALWAYS returns `(l.fix.word (l.shl x 3))` (or `(h.const (i u))` for an
# immediate operand) without allocating (`rt_w1d_i64_to_val` stays hot per Section 3.4 / Test #5).
def xa_be_leaf_rw_u64_box_sym_p(s):
    return (al_equal(s, "rt_w1d_u64_to_val") or al_equal(s, "rt_u64_to_val"))

def xa_be_leaf_rw_r5u(ref, dn):
    d = xa_be_leaf_rw_def(ref, dn)
    ci = (tail(d) if (al_truthy(d) and (not al_eq(tail(d), sym("param")))) else None)
    xo = (
        xa_be_leaf_rw_arg(ci, 1)
        if (al_truthy(ci) and
            al_truthy(xa_be_leaf_rw_u64_box_sym_p(xa_be_leaf_rw_rt_sym(ci))) and
            al_num_eq(xa_list_len(xa_air_inst_args(ci)), 2))
        else None
    )
    xn = (xa_be_leaf_rw_vname(xo) if al_truthy(xo) else None)
    imm_u = (
        tail(xa_be_leaf_iv_word(nth(1, xo)))
        if (al_truthy(xo) and pairp(xo) and al_eq(head(xo), sym("imm-i")) and numberp(nth(1, xo)))
        else None
    )
    if ((not (imm_u is None)) and (imm_u <= 1152921504606846975)):
        r1 = xa_be_leaf_rw_repl_inst(
            ref,
            head(d),
            ci,
            xa_be_leaf_rw_mk(dn, "val", "h.const", [[sym("imm-i"), imm_u]])
        )
        return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r1, [sym("r5u"), head(d), dn, "call.rt"]))
    elif (not (al_truthy(xn) and al_equal(xa_be_leaf_rw_ty(ref, xn), "i64"))):
        return sym("fail")
    else:
        ra = xa_be_leaf_rw_an(ref)
        ref1 = head(ra)
        an = tail(ra)
        av = (None if al_eq(an, sym("fail")) else xa_be_leaf_rw_av(an, head(d), xo))
        if ((av is None) or (xa_be_leaf_iv_uhi(av) > 1152921504606846975)):
            return sym("fail")
        else:
            fr = xa_be_leaf_rw_fresh(ref1, (dn + "_fx"))
            sh = head(fr)
            i1 = xa_be_leaf_rw_mk(sh, "i64", "l.shl", [xo, [sym("imm-i"), 3]])
            i2 = xa_be_leaf_rw_mk(dn, "val", "l.fix.word", [[sym("var"), sh]])
            r1 = xa_be_leaf_rw_repl_inst_many(tail(fr), head(d), ci, [i1, i2])
            return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r1, [sym("r5u"), head(d), dn, "call.rt"]))

# Non-negative fixnum or static `u64` BigInt constant operand `(h.const ...)` -> `(imm-i s64)`, else nil.
def xa_be_leaf_rw_u64_const(ref, n):
    i = xa_be_leaf_rw_dop(ref, n, "h.const")
    a0 = (xa_be_leaf_rw_arg(i, 0) if (al_truthy(i) and al_equal(xa_be_leaf_rw_dty(i), "val")) else None)
    bigs = ref.get("bigs")
    if (pairp(a0) and
        al_eq(head(a0), sym("imm-i")) and
        numberp(nth(1, a0)) and
        (nth(1, a0) >= 0) and
        (nth(1, a0) <= 1152921504606846975)):
        return [sym("imm-i"), nth(1, a0)]
    elif (pairp(a0) and al_eq(head(a0), sym("imm-data")) and mapp(bigs) and (str(nth(1, a0)) in bigs)):
        b = bigs.get(str(nth(1, a0)))
        if (numberp(b) and (not f64p(b)) and (b >= 0) and (b <= 18446744073709551615)):
            return [sym("imm-i"), head(xa_be_leaf_iv_word(b))]
        else:
            return None
    else:
        return None

# Collect all fresh `u64` box calls `dn = (call.rt rt_w1d_u64_to_val|rt_u64_to_val xo)` (variable `i64` or immediate
# `(imm-i s64)`) into map `dn -> xo`.
def xa_be_leaf_rw_r5u64_boxes(ref, ns, m):
    if (ns is None):
        return m
    else:
        return xa_be_leaf_rw_r5u64_boxes(ref, tail(ns), xa_be_leaf_rw_r5u64_boxes_is(ref, xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref, head(ns))), m))

def xa_be_leaf_rw_r5u64_boxes_is(ref, is_, m):
    if (is_ is None):
        return m
    else:
        i = head(is_)
        xo = (
            xa_be_leaf_rw_arg(i, 1)
            if (al_truthy(xa_be_leaf_rw_u64_box_sym_p(xa_be_leaf_rw_rt_sym(i))) and
                al_equal(xa_be_leaf_rw_dty(i), "val") and
                al_num_eq(xa_list_len(xa_air_inst_args(i)), 2))
            else None
        )
        nv = (xo if (al_truthy(xo) and
            al_truthy(xa_be_leaf_rw_vname(xo)) and
            al_equal(xa_be_leaf_rw_ty(ref, xa_be_leaf_rw_vname(xo)), "i64")) else ([sym("imm-i"), head(xa_be_leaf_iv_word(nth(1, xo)))] if (al_truthy(xo) and
            pairp(xo) and
            al_eq(head(xo), sym("imm-i")) and
            numberp(nth(1, xo)) and
            (not f64p(nth(1, xo)))) else None))
        return xa_be_leaf_rw_r5u64_boxes_is(ref, tail(is_), (map_put(m, xa_be_leaf_rw_d0(i), nv) if al_truthy(nv) else m))

# Canonical raw `i64` operand of an admitted `u64` value relative to network `cm` and box map `bm`, or nil.
def xa_be_leaf_rw_r5u64_op(ref, cm, bm, o):
    n = xa_be_leaf_rw_vname(o)
    if (n is None):
        return None
    elif ((n in cm) and (n in bm)):
        if al_truthy(xa_be_leaf_rw_vname(bm.get(n))):
            return bm.get(n)
        else:
            return o
    elif (n in cm):
        return o
    else:
        return xa_be_leaf_rw_u64_const(ref, n)

# Grow candidate `u64` network `cm` from boxes `bm`: adds `val` `l.select`s and non-entry `val` block params whose
# every incoming value is in `cm` or a non-negative fixnum constant.
def xa_be_leaf_rw_r5u64_seed(ks, m):
    if (ks is None):
        return m
    else:
        return xa_be_leaf_rw_r5u64_seed(tail(ks), map_put(m, head(ks), sym("box")))

def xa_be_leaf_rw_r5u64_grow(ref, bm, cm):
    cm1 = xa_be_leaf_rw_r5u64_grow_ns(ref, bm, ref.get("order"), cm)
    if al_num_eq(al_len(cm1), al_len(cm)):
        return cm
    else:
        return xa_be_leaf_rw_r5u64_grow(ref, bm, cm1)

def xa_be_leaf_rw_r5u64_grow_ns(ref, bm, ns, cm):
    if (ns is None):
        return cm
    else:
        bn = head(ns)
        b = xa_be_leaf_rw_blk(ref, bn)
        c1 = xa_be_leaf_rw_r5u64_grow_is(ref, bm, xa_be_leaf_rb_insts(b), cm)
        c2 = (
            c1
            if al_equal(bn, head(ref.get("order")))
            else xa_be_leaf_rw_r5u64_grow_ps(ref, bm, xa_be_leaf_rb_params(b), 0, xa_be_leaf_rw_refs_to(ref, bn), c1)
        )
        return xa_be_leaf_rw_r5u64_grow_ns(ref, bm, tail(ns), c2)

def xa_be_leaf_rw_r5u64_grow_is(ref, bm, is_, cm):
    if (is_ is None):
        return cm
    elif al_truthy((
        lambda i:
            (
                (
                    (
                        (
                            xa_be_leaf_rw_r5u64_op(ref, cm, bm, xa_be_leaf_rw_arg(i, 2))
                            if al_truthy(xa_be_leaf_rw_r5u64_op(ref, cm, bm, xa_be_leaf_rw_arg(i, 1)))
                            else None
                        )
                        if (not (xa_be_leaf_rw_d0(i) in cm))
                        else None
                    )
                    if al_equal(xa_be_leaf_rw_dty(i), "val")
                    else None
                )
                if al_equal(xa_be_leaf_rw_op(i), "l.select")
                else None
            )
    )(head(is_))):
        return xa_be_leaf_rw_r5u64_grow_is(ref, bm, tail(is_), map_put(cm, xa_be_leaf_rw_d0(head(is_)), sym("sel")))
    else:
        return xa_be_leaf_rw_r5u64_grow_is(ref, bm, tail(is_), cm)

def xa_be_leaf_rw_r5u64_grow_ps(ref, bm, ps, j, rs, cm):
    if (ps is None):
        return cm
    elif al_truthy((
        lambda pn:
            (
                (
                    (
                        (
                            xa_be_leaf_rw_r5u64_args_ok_p(ref, cm, bm, rs, j)
                            if (xa_be_leaf_rw_nuses(ref, pn) > 0)
                            else None
                        )
                        if (not (pn in cm))
                        else None
                    )
                    if al_equal(str(xa_air_v_param_type(head(ps))), "val")
                    else None
                )
                if pairp(rs)
                else None
            )
    )(head(head(ps)))):
        return xa_be_leaf_rw_r5u64_grow_ps(ref, bm, tail(ps), al_wrap((j + 1)), rs, map_put(cm, head(head(ps)), sym("param")))
    else:
        return xa_be_leaf_rw_r5u64_grow_ps(ref, bm, tail(ps), al_wrap((j + 1)), rs, cm)

def xa_be_leaf_rw_r5u64_args_ok_p(ref, cm, bm, rs, j):
    if (rs is None):
        return True
    elif al_truthy(xa_be_leaf_rw_r5u64_op(ref, cm, bm, nth(j, nth(2, head(rs))))):
        return xa_be_leaf_rw_r5u64_args_ok_p(ref, cm, bm, tail(rs), j)
    else:
        return None

# Match unsigned `< 0` comparison diamond headed by `hn` on `u64` carrier `v`: returns `(F C F_ref c tt w)` or nil.
def xa_be_leaf_rw_u64_lt0_match(ref, hn, v):
    h = xa_be_leaf_rw_blk(ref, hn)
    ta = (
        xa_air_term_args(xa_be_leaf_rb_term(h))
        if (al_truthy(h) and al_equal(xa_be_leaf_rw_top(h), "br"))
        else None
    )
    c = (xa_be_leaf_rw_vname(head(ta)) if al_truthy(ta) else None)
    ci = xa_be_leaf_rw_dop(ref, c, "l.eq")
    tt = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0))
        if (al_truthy(ci) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 1), 0)))
        else None
    )
    ti = xa_be_leaf_rw_dop(ref, tt, "l.and")
    w = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, 0))
        if (al_truthy(ti) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, 1), 7)))
        else None
    )
    fn = (nth(1, nth(1, ta)) if al_truthy(ta) else None)
    cn = (nth(1, nth(2, ta)) if al_truthy(ta) else None)
    fb = (xa_be_leaf_rw_blk(ref, fn) if al_truthy(fn) else None)
    cb = (xa_be_leaf_rw_blk(ref, cn) if al_truthy(cn) else None)
    if (not (al_truthy(w) and
        al_truthy(xa_be_leaf_rw_word_of_p(ref, w, v)) and
        al_truthy(fb) and
        al_truthy(cb) and
        (not al_equal(fn, cn)) and
        (nth(2, nth(1, ta)) is None) and
        (nth(2, nth(2, ta)) is None) and
        al_truthy(xa_be_leaf_rw_single_entry_p(ref, fn, hn, 1)) and
        al_truthy(xa_be_leaf_rw_single_entry_p(ref, cn, hn, 2)) and
        al_truthy(xa_be_leaf_rw_cold_p(cb)) and
        al_truthy(xa_be_leaf_rw_local_defs_p(ref, fb)) and
        al_truthy(xa_be_leaf_rw_local_defs_p(ref, cb)) and
        al_equal(xa_be_leaf_rw_top(fb), "br") and
        al_equal(xa_be_leaf_rw_top(cb), "br"))):
        return None
    else:
        fis = xa_be_leaf_rb_insts(fb)
        fta = xa_air_term_args(xa_be_leaf_rb_term(fb))
        cis = xa_be_leaf_rb_insts(cb)
        cta = xa_air_term_args(xa_be_leaf_rb_term(cb))
        f_ok = (
            (
                (
                    (
                        (
                            xa_be_leaf_rw_var_p(head(fta), xa_be_leaf_rw_d0(head(fis)))
                            if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(head(fis), 1), 0))
                            else None
                        )
                        if al_truthy(xa_be_leaf_rw_word_of_p(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(head(fis), 0)), v))
                        else None
                    )
                    if al_equal(xa_be_leaf_rw_op(head(fis)), "l.lt")
                    else None
                )
                if (tail(fis) is None)
                else None
            )
            if pairp(fis)
            else None
        )
        c_ok = (
            (
                (xa_be_leaf_rw_u64_lt0_cold_p(ref, cis, cta, v) if al_equal(nth(2, fta), nth(2, cta)) else None)
                if al_equal(nth(1, fta), nth(1, cta))
                else None
            )
            if al_truthy(f_ok)
            else None
        )
        if al_truthy(c_ok):
            return [fn, cn, nth(2, fta), c, tt, w]
        else:
            return None

def xa_be_leaf_rw_u64_lt0_cold_p(ref, cis, cta, v):
    n = xa_list_len(cis)
    i0 = (nth(0, cis) if al_num_eq(n, 3) else (nth(1, cis) if al_num_eq(n, 4) else None))
    i1 = (nth(1, cis) if al_num_eq(n, 3) else (nth(2, cis) if al_num_eq(n, 4) else None))
    i2 = (nth(2, cis) if al_num_eq(n, 3) else (nth(3, cis) if al_num_eq(n, 4) else None))
    z = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i0, 2))
        if (al_truthy(i0) and
            al_equal(xa_be_leaf_rw_rt_sym(i0), "rt_b_lt") and
            al_num_eq(xa_list_len(xa_air_inst_args(i0)), 3) and
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i0, 1), v)))
        else None
    )
    zc = (xa_be_leaf_rw_u64_const(ref, z) if al_truthy(z) else None)
    c0_ok = (
        al_bool(al_num_eq(n, 3)) or
        (al_bool(al_num_eq(n, 4)) and al_equal(xa_be_leaf_rw_d0(nth(0, cis)), z))
    )
    return (
        (
            (
                (
                    (
                        (
                            (
                                xa_be_leaf_rw_var_p(head(cta), xa_be_leaf_rw_d0(i2))
                                if al_truthy(al_or(
                                    (
                                        xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i2, 1), 7)
                                        if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i2, 0), xa_be_leaf_rw_d0(i1)))
                                        else None
                                    ),
                                    lambda: (
                                        xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i2, 0), 7)
                                        if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i2, 1), xa_be_leaf_rw_d0(i1)))
                                        else None
                                    )
                                ))
                                else None
                            )
                            if al_equal(xa_be_leaf_rw_op(i2), "l.ne")
                            else None
                        )
                        if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i1, 0), xa_be_leaf_rw_d0(i0)))
                        else None
                    )
                    if al_equal(xa_be_leaf_rw_op(i1), "l.val.bits")
                    else None
                )
                if al_truthy(c0_ok)
                else None
            )
            if al_num_eq(nth(1, zc), 0)
            else None
        )
        if al_truthy(zc)
        else None
    )

# Match positive-fixnum `rt_mod2` diamond headed by `hn` on `u64` carrier `v` under analysis `an`:
# `hn` tests `((w_v | w_d) & 7) == 0` -> `(fn, cn)` where `fn` is either the fast `l.srem` block jumping to `jn`
# (2-arm) OR a zero-test block `(br (l.ne wd 0) fn2 cn2)` preserved by `keep-w2` (3-arm, both `fn2` and cold `cn2`
# jumping to `jn`), `d` proven positive fixnum (`Z(d) && lo(d) >= 8`) with W1 constant or W2 witness.
# Returns `(dead-blks jn d k-or-nil c tt mv wv)` or nil.
def xa_be_leaf_rw_u64_mod_match(ref, an, hn, v):
    h = xa_be_leaf_rw_blk(ref, hn)
    ta = (
        xa_air_term_args(xa_be_leaf_rb_term(h))
        if (al_truthy(h) and al_equal(xa_be_leaf_rw_top(h), "br"))
        else None
    )
    c = (xa_be_leaf_rw_vname(head(ta)) if al_truthy(ta) else None)
    ci = xa_be_leaf_rw_dop(ref, c, "l.eq")
    tt = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0))
        if (al_truthy(ci) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 1), 0)))
        else None
    )
    ti = xa_be_leaf_rw_dop(ref, tt, "l.and")
    mv = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, 0))
        if (al_truthy(ti) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, 1), 7)))
        else None
    )
    oi = xa_be_leaf_rw_dop(ref, mv, "l.or")
    direct_p = ((xa_be_leaf_rw_word_of_p(ref, mv, v) if al_truthy(mv) else None) if (oi is None) else None)
    fn = (nth(1, nth(1, ta)) if al_truthy(ta) else None)
    cn = (nth(1, nth(2, ta)) if al_truthy(ta) else None)
    fb = (xa_be_leaf_rw_blk(ref, fn) if al_truthy(fn) else None)
    cb = (xa_be_leaf_rw_blk(ref, cn) if al_truthy(cn) else None)
    if (not ((al_truthy(oi) or al_truthy(direct_p)) and
        al_truthy(fb) and
        al_truthy(cb) and
        (not al_equal(fn, cn)) and
        (nth(2, nth(1, ta)) is None) and
        (nth(2, nth(2, ta)) is None) and
        al_truthy(xa_be_leaf_rw_single_entry_p(ref, fn, hn, 1)) and
        al_truthy(xa_be_leaf_rw_single_entry_p(ref, cn, hn, 2)) and
        al_truthy(xa_be_leaf_rw_cold_p(cb)) and
        al_truthy(xa_be_leaf_rw_local_defs_p(ref, fb)) and
        al_truthy(xa_be_leaf_rw_local_defs_p(ref, cb)))):
        return None
    else:
        call = xa_be_leaf_rw_u64_mod_cold(ref, cb, v)
        dn = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(call, 2)) if al_truthy(call) else None)
        jn = (
            xa_be_leaf_rw_jump_tgt(xa_be_leaf_rb_term(cb), xa_be_leaf_rw_d0(call))
            if al_truthy(call)
            else None
        )
        jb = (xa_be_leaf_rw_blk(ref, jn) if al_truthy(jn) else None)
        o0 = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 0)) if al_truthy(oi) else None)
        o1 = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 1)) if al_truthy(oi) else None)
        wv = (mv if al_truthy(direct_p) else (o0 if (al_truthy(xa_be_leaf_rw_word_of_p(ref, o0, v)) and
            al_truthy(xa_be_leaf_rw_word_of_p(ref, o1, dn))) else (o1 if (al_truthy(xa_be_leaf_rw_word_of_p(ref, o1, v)) and
            al_truthy(xa_be_leaf_rw_word_of_p(ref, o0, dn))) else None)))
        wd = (None if (not al_truthy(wv)) else (al_or(
            xa_be_leaf_rw_u64_mod_find_wd(xa_be_leaf_rb_insts(h), dn),
            lambda: xa_be_leaf_rw_u64_mod_find_wd_dom(ref, an, hn, dn)
        ) if al_truthy(direct_p) else (o1 if al_equal(wv, o0) else o0)))
        avd = (
            xa_be_leaf_rw_av(an, hn, [sym("var"), dn])
            if (al_truthy(dn) and (not al_eq(an, sym("fail"))))
            else None
        )
        dc = (xa_be_leaf_rw_u64_const(ref, dn) if al_truthy(dn) else None)
        dk = (nth(1, dc) if (al_truthy(dc) and (nth(1, dc) >= 1)) else None)
        wit_ok = (
            (
                (
                    al_bool((xa_be_leaf_iv_lo(avd) >= 8)) and
                    (al_bool((not (dk is None))) or al_bool((not (wd is None))))
                )
                if al_truthy(xa_be_leaf_iv_z(avd))
                else None
            )
            if al_truthy(avd)
            else None
        )
        arms = (
            xa_be_leaf_rw_u64_mod_arms(ref, fn, fb, cn, jn, v, dn, dk)
            if (al_truthy(wv) and
                al_truthy(wit_ok) and
                al_truthy(jb) and
                al_num_eq(xa_list_len(xa_be_leaf_rb_params(jb)), 1))
            else None
        )
        if al_truthy(arms):
            return [arms, jn, dn, dk, c, tt, (None if al_truthy(direct_p) else mv), wv]
        else:
            return None

def xa_be_leaf_rw_u64_mod_find_wd(is_, dn):
    if (is_ is None):
        return None
    elif (al_equal(xa_be_leaf_rw_op(head(is_)), "l.val.bits") and
        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(head(is_), 0), dn))):
        return xa_be_leaf_rw_d0(head(is_))
    else:
        return xa_be_leaf_rw_u64_mod_find_wd(tail(is_), dn)

# Find an LICM-hoisted dominating `(l.val.bits dn)` with a W2 nonzero witness at `hn`, or nil.
def xa_be_leaf_rw_u64_mod_find_wd_dom(ref, an, hn, dn):
    hbi = (None if (al_eq(an, sym("fail")) or (dn is None)) else xa_be_leaf_iv_bidx(an, hn))
    if (hbi is None):
        return None
    else:
        return xa_be_leaf_rw_u64_mod_fwd_loop(ref, an, hn, hbi, an.get("idom"), xa_be_leaf_rw_sites(ref, dn))

def xa_be_leaf_rw_u64_mod_fwd_loop(ref, an, hn, hbi, idom, ss):
    if (ss is None):
        return None
    else:
        s = head(ss)
        i = nth(2, s)
        dbi = xa_be_leaf_iv_bidx(an, nth(0, s))
        w = (
            xa_be_leaf_rw_d0(i)
            if (al_eq(nth(1, s), sym("inst")) and
                al_equal(xa_be_leaf_rw_op(i), "l.val.bits") and
                al_truthy(dbi) and
                al_truthy(xa_be_leaf_iv_dom_p(idom, dbi, hbi)))
            else None
        )
        if al_truthy(w):
            return w
        else:
            return xa_be_leaf_rw_u64_mod_fwd_loop(ref, an, hn, hbi, idom, tail(ss))

# Follow up to `fuel` single-entry pure 0-arg `jump` hops from `(cur . acc)` before matching the fast `l.srem` arm.
def xa_be_leaf_rw_u64_mod_arms(ref, fn, fb, cn, jn, v, dn, dk):
    return xa_be_leaf_rw_u64_mod_hop(ref, fn, fb, cn, jn, v, dn, dk, None, 4)

def xa_be_leaf_rw_u64_mod_hop(ref, fn, fb, cn, jn, v, dn, dk, trail, fuel):
    top = xa_be_leaf_rw_top(fb)
    jrefs = xa_list_len(xa_be_leaf_rw_refs_to(ref, jn))
    if (al_equal(top, "jump") and al_num_eq(jrefs, 2)):
        fta = xa_air_term_args(xa_be_leaf_rb_term(fb))
        tgt = (
            nth(1, head(fta))
            if (pairp(fta) and pairp(head(fta)) and al_eq(head(head(fta)), sym("blk-ref")))
            else None
        )
        targs = (nth(2, head(fta)) if al_truthy(tgt) else None)
        if (al_equal(tgt, jn) and al_num_eq(xa_list_len(targs), 1)):
            fm = xa_be_leaf_rw_u64_mod_fast_eq(ref, head(targs), v, dn, dk)
            if (al_truthy(fm) and
                al_truthy(xa_be_leaf_rw_u64_mod_fast_ok_p(xa_be_leaf_rb_insts(fb), tail(fm)))):
                return xa_append_fast(reverse(cons(fn, trail)), [cn])
            else:
                return None
        elif (al_truthy(tgt) and
            (targs is None) and
            (fuel > 0) and
            (not al_equal(tgt, cn)) and
            (not al_truthy(member(tgt, trail))) and
            al_truthy(xa_be_leaf_rw_single_entry_p(ref, tgt, fn, 0)) and
            al_truthy(xa_be_leaf_rw_all_pure_p(xa_be_leaf_rb_insts(fb))) and
            al_truthy(xa_be_leaf_rw_local_defs_p(ref, fb))):
            tb = xa_be_leaf_rw_blk(ref, tgt)
            if (al_truthy(tb) and
                (not al_truthy(xa_be_leaf_rw_cold_p(tb))) and
                al_truthy(xa_be_leaf_rw_local_defs_p(ref, tb))):
                return xa_be_leaf_rw_u64_mod_hop(ref, tgt, tb, cn, jn, v, dn, dk, cons(fn, trail), al_wrap((fuel - 1)))
            else:
                return None
        else:
            return None
    elif (al_equal(top, "br") and
        al_num_eq(jrefs, 3) and
        al_truthy(xa_be_leaf_rw_all_pure_p(xa_be_leaf_rb_insts(fb)))):
        fta = xa_air_term_args(xa_be_leaf_rb_term(fb))
        c2v = (xa_be_leaf_rw_vname(head(fta)) if pairp(fta) else None)
        c2i = xa_be_leaf_rw_dop(ref, c2v, "l.ne")
        nz_ok = (
            al_or(
                (
                    xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(c2i, 1), 0)
                    if al_truthy(xa_be_leaf_rw_word_of_p(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(c2i, 0)), dn))
                    else None
                ),
                lambda: (
                    xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(c2i, 0), 0)
                    if al_truthy(xa_be_leaf_rw_word_of_p(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(c2i, 1)), dn))
                    else None
                )
            )
            if al_truthy(c2i)
            else None
        )
        f2 = nth(1, nth(1, fta))
        c2 = nth(1, nth(2, fta))
        fb2 = xa_be_leaf_rw_blk(ref, f2)
        cb2 = xa_be_leaf_rw_blk(ref, c2)
        k2 = (
            xa_be_leaf_rw_u64_mod_cold(ref, cb2, v)
            if (al_truthy(nz_ok) and al_truthy(cb2) and al_truthy(xa_be_leaf_rw_cold_p(cb2)))
            else None
        )
        fchain = (
            xa_be_leaf_rw_u64_mod_fchain(ref, f2, fb2, cn, c2, jn, v, dn, dk, None, 4)
            if (al_truthy(k2) and
                al_truthy(fb2) and
                (not al_truthy(xa_be_leaf_rw_cold_p(fb2))) and
                (not al_equal(f2, c2)) and
                (not al_equal(c2, cn)) and
                (nth(2, nth(1, fta)) is None) and
                (nth(2, nth(2, fta)) is None) and
                al_truthy(xa_be_leaf_rw_single_entry_p(ref, f2, fn, 1)) and
                al_truthy(xa_be_leaf_rw_single_entry_p(ref, c2, fn, 2)) and
                al_truthy(xa_be_leaf_rw_local_defs_p(ref, fb2)) and
                al_truthy(xa_be_leaf_rw_local_defs_p(ref, cb2)) and
                al_equal(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(k2, 2)), dn) and
                al_equal(xa_be_leaf_rw_jump_tgt(xa_be_leaf_rb_term(cb2), xa_be_leaf_rw_d0(k2)), jn))
            else None
        )
        if al_truthy(fchain):
            return xa_append_fast(reverse(cons(fn, trail)), xa_append_fast(fchain, [cn, c2]))
        else:
            return None
    else:
        return None

# Follow up to `fuel` single-entry pure 0-arg jump hops on the 3-arm inner fast branch and verify exact mod equivalence.
def xa_be_leaf_rw_u64_mod_fchain(ref, fn, fb, cn, c2, jn, v, dn, dk, trail, fuel):
    if (not al_equal(xa_be_leaf_rw_top(fb), "jump")):
        return None
    else:
        fta = xa_air_term_args(xa_be_leaf_rb_term(fb))
        tgt = (
            nth(1, head(fta))
            if (pairp(fta) and pairp(head(fta)) and al_eq(head(head(fta)), sym("blk-ref")))
            else None
        )
        targs = (nth(2, head(fta)) if al_truthy(tgt) else None)
        if (al_equal(tgt, jn) and al_num_eq(xa_list_len(targs), 1)):
            fm = xa_be_leaf_rw_u64_mod_fast_eq(ref, head(targs), v, dn, dk)
            if (al_truthy(fm) and
                al_truthy(xa_be_leaf_rw_u64_mod_fast_ok_p(xa_be_leaf_rb_insts(fb), tail(fm)))):
                return reverse(cons(fn, trail))
            else:
                return None
        elif (al_truthy(tgt) and
            (targs is None) and
            (fuel > 0) and
            (not al_equal(tgt, cn)) and
            (not al_equal(tgt, c2)) and
            (not al_truthy(member(tgt, trail))) and
            al_truthy(xa_be_leaf_rw_single_entry_p(ref, tgt, fn, 0)) and
            al_truthy(xa_be_leaf_rw_all_pure_p(xa_be_leaf_rb_insts(fb))) and
            al_truthy(xa_be_leaf_rw_local_defs_p(ref, fb))):
            tb = xa_be_leaf_rw_blk(ref, tgt)
            if (al_truthy(tb) and
                (not al_truthy(xa_be_leaf_rw_cold_p(tb))) and
                al_truthy(xa_be_leaf_rw_local_defs_p(ref, tb))):
                return xa_be_leaf_rw_u64_mod_fchain(ref, tgt, tb, cn, c2, jn, v, dn, dk, cons(fn, trail), al_wrap((fuel - 1)))
            else:
                return None
        else:
            return None

def xa_be_leaf_rw_u64_mod_cold(ref, cb, v):
    cis = xa_be_leaf_rb_insts(cb)
    if (pairp(cis) and
        (tail(cis) is None) and
        al_equal(xa_be_leaf_rw_rt_sym(head(cis)), "rt_mod2") and
        al_num_eq(xa_list_len(xa_air_inst_args(head(cis))), 3) and
        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(head(cis), 1), v))):
        return head(cis)
    elif (pairp(cis) and
        pairp(tail(cis)) and
        (tail(tail(cis)) is None) and
        al_equal(xa_be_leaf_rw_rt_sym(nth(1, cis)), "rt_mod2") and
        al_num_eq(xa_list_len(xa_air_inst_args(nth(1, cis))), 3) and
        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(nth(1, cis), 1), v)) and
        al_truthy(xa_be_leaf_rw_u64_const(ref, xa_be_leaf_rw_d0(head(cis)))) and
        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(nth(1, cis), 2), xa_be_leaf_rw_d0(head(cis))))):
        return nth(1, cis)
    else:
        return None

# Verify every instruction in the fast mod arm is pure or the single matched `l.srem` destination `srem-nm`.
def xa_be_leaf_rw_u64_mod_fast_ok_p(is_, srem_nm):
    if (is_ is None):
        return True
    elif al_truthy(xa_be_leaf_rw_pure_p(head(is_))):
        return xa_be_leaf_rw_u64_mod_fast_ok_p(tail(is_), srem_nm)
    elif (al_truthy(srem_nm) and
        al_equal(xa_be_leaf_rw_op(head(is_)), "l.srem") and
        al_equal(xa_be_leaf_rw_d0(head(is_)), srem_nm)):
        return xa_be_leaf_rw_u64_mod_fast_ok_p(tail(is_), srem_nm)
    else:
        return None

# True when operand o unboxes fixnum carrier nm via `(l.sar w 3)` on a word of nm.
def xa_be_leaf_rw_u64_mod_unbox_p(ref, o, nm):
    si = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(o), "l.sar")
    return (
        (
            xa_be_leaf_rw_word_of_p(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0)), nm)
            if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(si, 1), 3))
            else None
        )
        if al_truthy(si)
        else None
    )

# True when operand o is the exact unboxed divisor for `(dn, dk)`: `(l.sar wd 3)` or constant `dk`.
def xa_be_leaf_rw_u64_mod_div_op_p(ref, o, dn, dk):
    return al_or(
        xa_be_leaf_rw_u64_mod_unbox_p(ref, o, dn),
        lambda: (xa_be_leaf_rw_u64_mod_immk_p(ref, o, dk) if (not (dk is None)) else None)
    )

# Return the signed 64-bit immediate value of operand o, or nil.
def xa_be_leaf_rw_u64_mod_imm(o):
    w = xa_be_leaf_iv_immw(o)
    if al_truthy(w):
        return head(w)
    else:
        return None

# True when `flr` matches `rem + adj` for constant or variable positive-divisor floored-mod sign adjustment.
def xa_be_leaf_rw_u64_mod_adj_p(ref, rem, adj, dn, dk):
    ai = xa_be_leaf_rw_dop(ref, adj, "l.and")
    a0 = (xa_be_leaf_rw_arg(ai, 0) if al_truthy(ai) else None)
    a1 = (xa_be_leaf_rw_arg(ai, 1) if al_truthy(ai) else None)
    if (ai is None):
        return None
    else:
        return al_or(
            (
                xa_be_leaf_rw_u64_mod_mask_p(ref, xa_be_leaf_rw_vname(a0), rem, a1, dn, dk)
                if al_truthy(xa_be_leaf_rw_u64_mod_div_op_p(ref, a1, dn, dk))
                else None
            ),
            lambda: (
                xa_be_leaf_rw_u64_mod_mask_p(ref, xa_be_leaf_rw_vname(a1), rem, a0, dn, dk)
                if al_truthy(xa_be_leaf_rw_u64_mod_div_op_p(ref, a0, dn, dk))
                else None
            )
        )

# True when `mn` is the constant-divisor mask `(l.sar rem 63)` or variable-divisor mask `(((rem ^ sign) - sign) >> 63)`
# (accepting both `(l.sar bu 63)` and `-O2`-folded `(l.sar wd 63)` since `sign(wd >> 3) == sign(wd)`).
def xa_be_leaf_rw_u64_mod_mask_p(ref, mn, rem, bu, dn, dk):
    mi = xa_be_leaf_rw_dop(ref, mn, "l.sar")
    if (not (al_truthy(mi) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(mi, 1), 63)))):
        return None
    else:
        src = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(mi, 0))
        di = xa_be_leaf_rw_dop(ref, src, "l.sub")
        flp = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(di, 0)) if al_truthy(di) else None)
        sgn = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(di, 1)) if al_truthy(di) else None)
        fi = xa_be_leaf_rw_dop(ref, flp, "l.xor")
        si = xa_be_leaf_rw_dop(ref, sgn, "l.sar")
        return (
            True
            if al_equal(src, rem)
            else (
                (
                    (
                        (
                            al_or(
                                (
                                    xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(fi, 1), sgn)
                                    if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(fi, 0), rem))
                                    else None
                                ),
                                lambda: (
                                    xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(fi, 0), sgn)
                                    if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(fi, 1), rem))
                                    else None
                                )
                            )
                            if al_truthy((
                                True
                                if al_equal(xa_be_leaf_rw_arg(si, 0), bu)
                                else xa_be_leaf_rw_word_of_p(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0)), dn)
                            ))
                            else None
                        )
                        if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(si, 1), 63))
                        else None
                    )
                    if al_truthy(si)
                    else None
                )
                if al_truthy(fi)
                else None
            )
        )

# Strip optional floored-mod sign adjustment from `flrn`, returning the underlying truncated-remainder SSA name.
def xa_be_leaf_rw_u64_mod_unfloor(ref, flrn, dn, dk):
    ai = xa_be_leaf_rw_dop(ref, flrn, "l.add")
    if (ai is None):
        return flrn
    else:
        n0 = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ai, 0))
        n1 = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ai, 1))
        if (al_truthy(n0) and
            al_truthy(n1) and
            al_truthy(xa_be_leaf_rw_u64_mod_adj_p(ref, n0, n1, dn, dk))):
            return n0
        elif (al_truthy(n0) and
            al_truthy(n1) and
            al_truthy(xa_be_leaf_rw_u64_mod_adj_p(ref, n1, n0, dn, dk))):
            return n1
        else:
            return flrn

# True when `qd` matches the `-O2` power-of-2 strength-reduced quotient `q << p` for `au srem dk` (`dk = 2^p >= 2`).
def xa_be_leaf_rw_u64_mod_sr_pow2_p(ref, qd, au, dk):
    sh = xa_be_leaf_rw_dop(ref, qd, "l.shl")
    p = (xa_be_leaf_iv_shcnt(xa_be_leaf_rw_arg(sh, 1)) if al_truthy(sh) else None)
    qi = (
        xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(sh, 0)), "l.sar")
        if (al_truthy(p) and (p >= 1) and (p <= 59) and al_num_eq(dk, xa_be_leaf_iv_pow2(p)))
        else None
    )
    ai = (
        xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(qi, 0)), "l.add")
        if (al_truthy(qi) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(qi, 1), p)))
        else None
    )
    bias = (None if (ai is None) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ai, 1)) if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(ai, 0), au)) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ai, 0)) if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(ai, 1), au)) else None)))
    bi = xa_be_leaf_rw_dop(ref, bias, "l.shr")
    if (bi is None):
        return None
    elif al_num_eq(p, 1):
        return (
            xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(bi, 1), 63)
            if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(bi, 0), au))
            else None
        )
    else:
        si = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(bi, 0)), "l.sar")
        return (
            (
                (
                    xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(si, 1), 63)
                    if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(si, 0), au))
                    else None
                )
                if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(bi, 1), al_wrap((64 - p))))
                else None
            )
            if al_truthy(si)
            else None
        )

# True when `qd` matches the `-O2` signed Granlund-Montgomery strength-reduced `q * dk` for `0 <= au <= 2^60 - 1`.
def xa_be_leaf_rw_u64_mod_sr_gm_p(ref, qd, au, dk):
    mi = xa_be_leaf_rw_dop(ref, qd, "l.mul")
    q = (xa_be_leaf_rw_u64_mod_shlk_q(ref, qd, dk) if (mi is None) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(mi, 0)) if al_truthy(xa_be_leaf_rw_u64_mod_immk_p(ref, xa_be_leaf_rw_arg(mi, 1), dk)) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(mi, 1)) if al_truthy(xa_be_leaf_rw_u64_mod_immk_p(ref, xa_be_leaf_rw_arg(mi, 0), dk)) else None)))
    qi = xa_be_leaf_rw_dop(ref, q, "l.add")
    v2 = (
        xa_be_leaf_rw_u64_mod_gm_strip_sgn(ref, xa_be_leaf_rw_arg(qi, 0), xa_be_leaf_rw_arg(qi, 1), au)
        if al_truthy(qi)
        else None
    )
    si = xa_be_leaf_rw_dop(ref, v2, "l.sar")
    s = (xa_be_leaf_iv_shcnt(xa_be_leaf_rw_arg(si, 1)) if al_truthy(si) else 0)
    v1 = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0))
        if (al_truthy(si) and (not (s is None)) and (s >= 1))
        else v2
    )
    shn = (s if (al_truthy(si) and (not (s is None)) and (s >= 1)) else 0)
    ai = xa_be_leaf_rw_dop(ref, v1, "l.add")
    t0 = (v1 if (ai is None) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ai, 0)) if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(ai, 1), au)) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ai, 1)) if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(ai, 0), au)) else None)))
    add_p = (al_bool((not (ai is None))) and al_bool((not (t0 is None))))
    hi = xa_be_leaf_rw_dop(ref, t0, "l.mulh")
    ms = (None if (hi is None) else (xa_be_leaf_rw_u64_mod_imm(xa_be_leaf_rw_arg(hi, 1)) if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(hi, 0), au)) else (xa_be_leaf_rw_u64_mod_imm(xa_be_leaf_rw_arg(hi, 0)) if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(hi, 1), au)) else None)))
    if ((not (ms is None)) and al_eq(add_p, al_bool((ms < 0)))):
        m = ((ms + xa_be_leaf_iv_p64()) if al_truthy(add_p) else ms)
        p = xa_be_leaf_iv_pow2(al_wrap((64 + shn)))
        md = (m * dk)
        return (
            al_bool((m > 0)) and
            (
                al_bool((md >= p)) and
                al_bool((((xa_be_leaf_iv_fdiv(1152921504606846975, dk) * (md - p)) + ((dk - 1) * m)) < p))
            )
        )
    else:
        return None

# True when operand o is the constant dk: `(imm-i dk)` or an `-O2` wide-constant materialization `(l.add (i dk) (i 0))`.
def xa_be_leaf_rw_u64_mod_immk_p(ref, o, dk):
    return al_or(
        xa_be_leaf_rw_imm_p(o, dk),
        lambda: (
            lambda ci:
                (
                    al_or(
                        (
                            xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 1), 0)
                            if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 0), dk))
                            else None
                        ),
                        lambda: (
                            xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 0), 0)
                            if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 1), dk))
                            else None
                        )
                    )
                    if al_truthy(ci)
                    else None
                )
        )(xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(o), "l.add"))
    )

# Quotient q of `-O2` strength-reduced `q * dk`: `(l.sub (l.shl q k) q)` for `dk = 2^k - 1` or `(l.add (l.shl q k) q)` for `dk = 2^k + 1`.
def xa_be_leaf_rw_u64_mod_shlk_q(ref, qd, dk):
    si = xa_be_leaf_rw_dop(ref, qd, "l.sub")
    ai = (None if al_truthy(si) else xa_be_leaf_rw_dop(ref, qd, "l.add"))
    if al_truthy(si):
        sh = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0)), "l.shl")
        k = (xa_be_leaf_iv_shcnt(xa_be_leaf_rw_arg(sh, 1)) if al_truthy(sh) else None)
        q = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(sh, 0)) if al_truthy(sh) else None)
        if (al_truthy(k) and
            al_truthy(q) and
            (k >= 2) and
            (k <= 60) and
            al_num_eq(dk, (xa_be_leaf_iv_pow2(k) - 1)) and
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(si, 1), q))):
            return q
        else:
            return None
    elif al_truthy(ai):
        s0 = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ai, 0)), "l.shl")
        s1 = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ai, 1)), "l.shl")
        sh = (s0 if al_truthy(s0) else s1)
        oth = (xa_be_leaf_rw_arg(ai, 1) if al_truthy(s0) else xa_be_leaf_rw_arg(ai, 0))
        k = (xa_be_leaf_iv_shcnt(xa_be_leaf_rw_arg(sh, 1)) if al_truthy(sh) else None)
        q = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(sh, 0)) if al_truthy(sh) else None)
        if (al_truthy(k) and
            al_truthy(q) and
            (k >= 1) and
            (k <= 59) and
            al_num_eq(dk, (xa_be_leaf_iv_pow2(k) + 1)) and
            al_truthy(xa_be_leaf_rw_var_p(oth, q))):
            return q
        else:
            return None
    else:
        return None

# Strip `+ (l.shr au 63)` from `(l.add o0 o1)` (either order), returning the sibling var name or nil.
def xa_be_leaf_rw_u64_mod_gm_strip_sgn(ref, o0, o1, au):
    i0 = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(o0), "l.shr")
    i1 = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(o1), "l.shr")
    if (al_truthy(i1) and
        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i1, 0), au)) and
        al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i1, 1), 63))):
        return xa_be_leaf_rw_vname(o0)
    elif (al_truthy(i0) and
        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i0, 0), au)) and
        al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i0, 1), 63))):
        return xa_be_leaf_rw_vname(o1)
    else:
        return None

# Strictly verify fast-arm join operand `arg0` computes exact reboxed `(v mod d)` for non-negative fixnum `v` and
# positive fixnum `(dn, dk)`: returns `(t . srem-name-or-nil)` or nil.
def xa_be_leaf_rw_u64_mod_fast_eq(ref, arg0, v, dn, dk):
    rv = xa_be_leaf_rw_vname(arg0)
    fwi = xa_be_leaf_rw_dop(ref, rv, "l.fix.word")
    hc = (None if al_truthy(fwi) else xa_be_leaf_rw_u64_const(ref, rv))
    if (rv is None):
        return None
    elif ((not (dk is None)) and
        al_num_eq(dk, 1) and
        ((al_truthy(fwi) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(fwi, 0), 0))) or
            (al_truthy(hc) and al_num_eq(nth(1, hc), 0)))):
        return cons(True, None)
    elif (fwi is None):
        return None
    else:
        fwn = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(fwi, 0))
        p2_ok = (
            (
                (
                    (
                        lambda andi, msk:
                            (
                                al_or(
                                    (
                                        xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(andi, 1), msk)
                                        if al_truthy(xa_be_leaf_rw_word_of_p(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(andi, 0)), v))
                                        else None
                                    ),
                                    lambda: (
                                        xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(andi, 0), msk)
                                        if al_truthy(xa_be_leaf_rw_word_of_p(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(andi, 1)), v))
                                        else None
                                    )
                                )
                                if al_truthy(andi)
                                else None
                            )
                    )(xa_be_leaf_rw_dop(ref, fwn, "l.and"), (8 * (dk - 1)))
                    if al_num_eq(xa_be_leaf_iv_bcm((dk - 1), 0), (dk - 1))
                    else None
                )
                if (dk >= 2)
                else None
            )
            if (not (dk is None))
            else None
        )
        shi = (None if al_truthy(p2_ok) else xa_be_leaf_rw_dop(ref, fwn, "l.shl"))
        flrn = (
            xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(shi, 0))
            if (al_truthy(shi) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(shi, 1), 3)))
            else None
        )
        remn = (xa_be_leaf_rw_u64_mod_unfloor(ref, flrn, dn, dk) if al_truthy(flrn) else None)
        sri = xa_be_leaf_rw_dop(ref, remn, "l.srem")
        subi = (None if al_truthy(sri) else xa_be_leaf_rw_dop(ref, remn, "l.sub"))
        if al_truthy(p2_ok):
            return cons(True, None)
        elif (al_truthy(sri) and
            al_truthy(xa_be_leaf_rw_u64_mod_unbox_p(ref, xa_be_leaf_rw_arg(sri, 0), v)) and
            al_truthy(xa_be_leaf_rw_u64_mod_div_op_p(ref, xa_be_leaf_rw_arg(sri, 1), dn, dk))):
            return cons(True, remn)
        elif (al_truthy(subi) and
            (not (dk is None)) and
            (dk >= 2) and
            al_truthy(xa_be_leaf_rw_u64_mod_unbox_p(ref, xa_be_leaf_rw_arg(subi, 0), v)) and
            al_truthy((
                lambda au, qd:
                    (
                        (
                            al_or(
                                xa_be_leaf_rw_u64_mod_sr_pow2_p(ref, qd, au, dk),
                                lambda: xa_be_leaf_rw_u64_mod_sr_gm_p(ref, qd, au, dk)
                            )
                            if al_truthy(qd)
                            else None
                        )
                        if al_truthy(au)
                        else None
                    )
            )(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(subi, 0)), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(subi, 1))))):
            return cons(True, None)
        else:
            return None

# Prune candidate `u64` network `cm` to the greatest closed subset whose every member has only admitted producers and
# consumers (R4, bare `rt_w1d_val_to_low_u64`, exempt `int` guard, unsigned `< 0`, positive `rt_mod2`, `ret -> u64`,
# admitted params/selects).
def xa_be_leaf_rw_r5u64_prune(ref, an, bm, cm):
    cm1 = xa_be_leaf_rw_r5u64_keep(ref, an, bm, cm, map_keys(cm), {})
    if al_num_eq(al_len(cm1), al_len(cm)):
        return cm
    else:
        return xa_be_leaf_rw_r5u64_prune(ref, an, bm, cm1)

# True when returning `u64` carrier `v` under C `-> u64` does not conflict with an existing `'signed` `rp` on its raw word.
def xa_be_leaf_rw_r5u64_ret_ok_p(ref, bm, v):
    rp = ref.get("rp")
    rn = (
        xa_be_leaf_rw_vname(bm.get(v))
        if ((v in bm) and al_truthy(xa_be_leaf_rw_vname(bm.get(v))))
        else v
    )
    return (
        al_equal(ref.get("cret"), "u64") and
        (al_bool((rn is None)) or (al_bool((not (rn in rp))) or al_eq(rp.get(rn), sym("unsigned"))))
    )

def xa_be_leaf_rw_r5u64_keep(ref, an, bm, cm, ks, acc):
    if (ks is None):
        return acc
    else:
        v = head(ks)
        return xa_be_leaf_rw_r5u64_keep(ref, an, bm, cm, tail(ks), (
            map_put(acc, v, cm.get(v))
            if (al_truthy(xa_be_leaf_rw_r5u64_prod_ok_p(ref, bm, cm, v)) and
                al_truthy(xa_be_leaf_rw_r5u64_uses_ok_p(ref, an, bm, cm, v, xa_be_leaf_rw_sites(ref, v))))
            else acc
        ))

def xa_be_leaf_rw_r5u64_prod_ok_p(ref, bm, cm, v):
    k = cm.get(v)
    d = xa_be_leaf_rw_def(ref, v)
    if al_eq(k, sym("box")):
        return (al_bool((v in bm)) if al_truthy(d) else None)
    elif (d is None):
        return None
    elif al_eq(k, sym("param")):
        b = xa_be_leaf_rw_blk(ref, head(d))
        j = xa_be_leaf_rw_pidx(xa_be_leaf_rb_params(b), v, 0)
        return (
            xa_be_leaf_rw_r5u64_args_ok_p(ref, cm, bm, xa_be_leaf_rw_refs_to(ref, head(d)), j)
            if al_truthy(j)
            else None
        )
    else:
        return (
            xa_be_leaf_rw_r5u64_op(ref, cm, bm, xa_be_leaf_rw_arg(tail(d), 2))
            if al_truthy(xa_be_leaf_rw_r5u64_op(ref, cm, bm, xa_be_leaf_rw_arg(tail(d), 1)))
            else None
        )

def xa_be_leaf_rw_r5u64_uses_ok_p(ref, an, bm, cm, v, ss):
    if (ss is None):
        return True
    else:
        s = head(ss)
        bn = nth(0, s)
        i = nth(2, s)
        op = (xa_be_leaf_rw_op(i) if al_eq(nth(1, s), sym("inst")) else "")
        rsym = (xa_be_leaf_rw_rt_sym(i) if al_eq(nth(1, s), sym("inst")) else "")
        ks = map_keys(cm)
        return (
            xa_be_leaf_rw_r5u64_uses_ok_p(ref, an, bm, cm, v, tail(ss))
            if al_truthy((True if al_truthy(xa_be_leaf_rw_edge_site_p(ref, s, v, ks)) else (True if (al_equal(op, "l.select") and
                (xa_be_leaf_rw_d0(i) in cm) and
                (not al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i, 0), v)))) else (True if (al_eq(nth(1, s), sym("term")) and
                al_equal(str(xa_air_term_op(i)), "ret") and
                al_truthy(xa_be_leaf_rw_r5u64_ret_ok_p(ref, bm, v))) else (True if al_equal(rsym, "rt_w1d_val_to_low_u64") else ((
                lambda prs:
                    (
                        pairp(prs) and
                        (
                            al_bool((tail(prs) is None)) and
                            al_bool((not (xa_be_leaf_rw_u64_lt0_match(ref, nth(0, head(prs)), v) is None)))
                        )
                    )
            )(xa_be_leaf_rw_refs_to(ref, bn)) if al_equal(rsym, "rt_b_lt") else ((
                lambda prs:
                    (
                        (
                            (
                                lambda p0:
                                    (
                                        lambda prs2:
                                            (
                                                al_bool((not (xa_be_leaf_rw_u64_mod_match(ref, an, p0, v) is None))) or
                                                (
                                                    pairp(prs2) and
                                                    (
                                                        al_bool((tail(prs2) is None)) and
                                                        al_bool((not (xa_be_leaf_rw_u64_mod_match(ref, an, nth(0, head(prs2)), v) is None)))
                                                    )
                                                )
                                            )
                                    )(xa_be_leaf_rw_refs_to(ref, p0))
                            )(nth(0, head(prs)))
                            if (tail(prs) is None)
                            else None
                        )
                        if pairp(prs)
                        else None
                    )
            )(xa_be_leaf_rw_refs_to(ref, bn)) if al_equal(rsym, "rt_mod2") else (xa_be_leaf_rw_r5u64_w_ok_p(ref, an, v, xa_be_leaf_rw_d0(i), xa_be_leaf_rw_sites(ref, xa_be_leaf_rw_d0(i))) if al_equal(op, "l.val.bits") else None))))))))
            else None
        )

# Verify every use of `w = (l.val.bits v)` is strictly consumed by a matched R4, lt0, mod, or `int`-guard rewrite.
def xa_be_leaf_rw_r5u64_w_ok_p(ref, an, v, w, ss):
    if (ss is None):
        return True
    elif al_truthy((
        lambda s:
            (
                lambda bn:
                    (
                        lambda i:
                            (
                                lambda op:
                                    al_or(
                                        (
                                            (
                                                (
                                                    xa_be_leaf_rw_r5u64_sar_ok_p(ref, an, v, bn)
                                                    if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i, 1), 3))
                                                    else None
                                                )
                                                if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i, 0), w))
                                                else None
                                            )
                                            if al_equal(op, "l.sar")
                                            else None
                                        ),
                                        lambda: al_or(
                                            (
                                                (
                                                    (
                                                        xa_be_leaf_rw_r5u64_lt_ok_p(ref, v, bn)
                                                        if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i, 1), 0))
                                                        else None
                                                    )
                                                    if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i, 0), w))
                                                    else None
                                                )
                                                if al_equal(op, "l.lt")
                                                else None
                                            ),
                                            lambda: al_or(
                                                (
                                                    (
                                                        (
                                                            xa_be_leaf_rw_r5u64_tag_ok_p(ref, an, v, w, xa_be_leaf_rw_d0(i))
                                                            if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i, 1), 7))
                                                            else None
                                                        )
                                                        if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i, 0), w))
                                                        else None
                                                    )
                                                    if al_equal(op, "l.and")
                                                    else None
                                                ),
                                                lambda: al_or(
                                                    (
                                                        (
                                                            xa_be_leaf_rw_r5u64_mod_blk_p(ref, an, v, bn, bn, 5)
                                                            if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i, 0), w))
                                                            else None
                                                        )
                                                        if al_equal(op, "l.and")
                                                        else None
                                                    ),
                                                    lambda: (
                                                        xa_be_leaf_rw_r5u64_or_mod_p(ref, an, v, xa_be_leaf_rw_d0(i))
                                                        if al_equal(op, "l.or")
                                                        else None
                                                    )
                                                )
                                            )
                                        )
                                    )
                            )((xa_be_leaf_rw_op(i) if al_eq(nth(1, s), sym("inst")) else ""))
                    )(nth(2, s))
            )(nth(0, s))
    )(head(ss))):
        return xa_be_leaf_rw_r5u64_w_ok_p(ref, an, v, w, tail(ss))
    else:
        return None

# True when `bn` sits inside the fast arm of a matched R4 diamond or positive-divisor `u64-mod-match` on `v`.
def xa_be_leaf_rw_r5u64_sar_ok_p(ref, an, v, bn):
    prs = xa_be_leaf_rw_refs_to(ref, bn)
    return (
        (
            (
                lambda m4:
                    al_or(
                        (al_equal(nth(0, m4), bn) if al_truthy(m4) else None),
                        lambda: xa_be_leaf_rw_r5u64_mod_blk_p(ref, an, v, bn, bn, 5)
                    )
            )(xa_be_leaf_rw_r4_match(ref, nth(0, head(prs)), v))
            if (tail(prs) is None)
            else None
        )
        if pairp(prs)
        else None
    )

# Walk up to `fuel` single-predecessor hops from `cur` to confirm `bn` is in `dead-blks` of a matched `u64-mod-match`.
def xa_be_leaf_rw_r5u64_mod_blk_p(ref, an, v, bn, cur, fuel):
    if (fuel <= 0):
        return None
    else:
        prs = xa_be_leaf_rw_refs_to(ref, cur)
        if (not (pairp(prs) and (tail(prs) is None))):
            return None
        else:
            p0 = nth(0, head(prs))
            mm = xa_be_leaf_rw_u64_mod_match(ref, an, p0, v)
            if (al_truthy(mm) and al_truthy(member(bn, nth(0, mm)))):
                return True
            else:
                return xa_be_leaf_rw_r5u64_mod_blk_p(ref, an, v, bn, p0, al_wrap((fuel - 1)))

# True when `bn` is the fast arm of a matched `u64-lt0-match` on `v`.
def xa_be_leaf_rw_r5u64_lt_ok_p(ref, v, bn):
    prs = xa_be_leaf_rw_refs_to(ref, bn)
    return (
        (
            (
                lambda m:
                    (al_equal(nth(0, m), bn) if al_truthy(m) else None)
            )(xa_be_leaf_rw_u64_lt0_match(ref, nth(0, head(prs)), v))
            if (tail(prs) is None)
            else None
        )
        if pairp(prs)
        else None
    )

# True when every use of tag `tn = (l.and w 7)` is `(l.eq tn 0|6)` feeding ONLY matched guard / lt0 / mod / R4 `br`s.
def xa_be_leaf_rw_r5u64_tag_ok_p(ref, an, v, w, tn):
    return xa_be_leaf_rw_r5u64_tag_ss_p(ref, an, v, w, tn, xa_be_leaf_rw_sites(ref, tn))

def xa_be_leaf_rw_r5u64_tag_ss_p(ref, an, v, w, tn, ss):
    if (ss is None):
        return True
    else:
        s = head(ss)
        i = nth(2, s)
        ok = (
            (
                (
                    (xa_be_leaf_rw_r5u64_eq0_brs_p(ref, an, v, w, xa_be_leaf_rw_sites(ref, xa_be_leaf_rw_d0(i))) if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i, 1), 0)) else (xa_be_leaf_rw_r5u64_eq6_brs_p(ref, w, xa_be_leaf_rw_sites(ref, xa_be_leaf_rw_d0(i))) if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i, 1), 6)) else None))
                    if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i, 0), tn))
                    else None
                )
                if al_equal(xa_be_leaf_rw_op(i), "l.eq")
                else None
            )
            if al_eq(nth(1, s), sym("inst"))
            else None
        )
        return (xa_be_leaf_rw_r5u64_tag_ss_p(ref, an, v, w, tn, tail(ss)) if al_truthy(ok) else None)

def xa_be_leaf_rw_r5u64_eq0_brs_p(ref, an, v, w, ss):
    if (ss is None):
        return True
    else:
        s = head(ss)
        hn = nth(0, s)
        tm = nth(2, s)
        return (
            (
                (
                    xa_be_leaf_rw_r5u64_eq0_brs_p(ref, an, v, w, tail(ss))
                    if ((not (xa_be_leaf_rw_int_guard_at(ref, hn, w) is None)) or
                        (not (xa_be_leaf_rw_u64_lt0_match(ref, hn, v) is None)) or
                        (not (xa_be_leaf_rw_u64_mod_match(ref, an, hn, v) is None)) or
                        (not (xa_be_leaf_rw_r4_match(ref, hn, v) is None)))
                    else None
                )
                if al_equal(str(xa_air_term_op(tm)), "br")
                else None
            )
            if al_eq(nth(1, s), sym("term"))
            else None
        )

def xa_be_leaf_rw_r5u64_eq6_brs_p(ref, w, ss):
    if (ss is None):
        return True
    else:
        s = head(ss)
        n1 = nth(0, s)
        tm = nth(2, s)
        prs = xa_be_leaf_rw_refs_to(ref, n1)
        g = (
            xa_be_leaf_rw_int_guard_at(ref, nth(0, head(prs)), w)
            if (pairp(prs) and (tail(prs) is None))
            else None
        )
        return (
            (
                (
                    (xa_be_leaf_rw_r5u64_eq6_brs_p(ref, w, tail(ss)) if al_equal(nth(1, g), n1) else None)
                    if al_truthy(g)
                    else None
                )
                if al_equal(str(xa_air_term_op(tm)), "br")
                else None
            )
            if al_eq(nth(1, s), sym("term"))
            else None
        )

def xa_be_leaf_rw_r5u64_or_mod_p(ref, an, v, ov):
    ss = xa_be_leaf_rw_sites(ref, ov)
    ti = (
        xa_be_leaf_rw_d0(nth(2, head(ss)))
        if (pairp(ss) and
            (tail(ss) is None) and
            al_eq(nth(1, head(ss)), sym("inst")) and
            al_equal(xa_be_leaf_rw_op(nth(2, head(ss))), "l.and") and
            al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(nth(2, head(ss)), 1), 7)))
        else None
    )
    cs = (xa_be_leaf_rw_sites(ref, ti) if al_truthy(ti) else None)
    ci = (
        xa_be_leaf_rw_d0(nth(2, head(cs)))
        if (pairp(cs) and
            (tail(cs) is None) and
            al_eq(nth(1, head(cs)), sym("inst")) and
            al_equal(xa_be_leaf_rw_op(nth(2, head(cs))), "l.eq") and
            al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(nth(2, head(cs)), 1), 0)))
        else None
    )
    bs = (xa_be_leaf_rw_sites(ref, ci) if al_truthy(ci) else None)
    return (
        pairp(bs) and
        (
            al_bool((tail(bs) is None)) and
            (
                al_eq(nth(1, head(bs)), sym("term")) and
                al_bool((not (xa_be_leaf_rw_u64_mod_match(ref, an, nth(0, head(bs)), v) is None)))
            )
        )
    )

# Apply all consumer rewrites for `v` in `cm`: exempt `int` guards, unsigned `< 0` diamonds, positive `rt_mod2`
# diamonds, R4 `rt_w1d_val_to_low_u64` diamonds, and bare `rt_w1d_val_to_low_u64` calls.
def xa_be_leaf_rw_r5u64_consumers(ref, an, ks):
    if (ks is None):
        return ref
    else:
        r1 = xa_be_leaf_rw_r5u64_cons_v(ref, an, head(ks))
        if al_eq(r1, sym("fail")):
            return sym("fail")
        else:
            return xa_be_leaf_rw_r5u64_consumers(r1, an, tail(ks))

def xa_be_leaf_rw_r5u64_cons_v(ref, an, v):
    ws = xa_be_leaf_rw_r5u64_words(xa_be_leaf_rw_sites(ref, v), None)
    gs = xa_be_leaf_rw_r5u64_guards(ref, ws, None)
    r1 = xa_be_leaf_rw_fold_guards(ref, gs)
    r2 = xa_be_leaf_rw_r5u64_lt0s(r1, v, r1.get("order"))
    r3 = xa_be_leaf_rw_r5u64_mods(r2, an, v, r2.get("order"))
    r4 = (
        sym("fail")
        if al_eq(r3, sym("fail"))
        else xa_be_leaf_rw_collapse_q(r3, v, xa_be_leaf_rw_diamond_heads(r3, v, r3.get("order"), None, None))
    )
    r5 = (
        sym("fail")
        if al_eq(r4, sym("fail"))
        else xa_be_leaf_rw_r5u64_bare_unbox(r4, v, xa_be_leaf_rw_sites(r4, v))
    )
    if al_eq(r5, sym("fail")):
        return sym("fail")
    else:
        ts = xa_be_leaf_rw_r5u64_wtags(r5, ws, None)
        sw = xa_append_fast(xa_be_leaf_rw_tag_eqs(r5, ts, None), xa_append_fast(ts, ws))
        return xa_be_leaf_rw_sweep(r5, sw)

def xa_be_leaf_rw_r5u64_words(ss, acc):
    if (ss is None):
        return acc
    elif (al_eq(nth(1, head(ss)), sym("inst")) and
        al_equal(xa_be_leaf_rw_op(nth(2, head(ss))), "l.val.bits")):
        return xa_be_leaf_rw_r5u64_words(tail(ss), cons(xa_be_leaf_rw_d0(nth(2, head(ss))), acc))
    else:
        return xa_be_leaf_rw_r5u64_words(tail(ss), acc)

def xa_be_leaf_rw_r5u64_guards(ref, ws, acc):
    if (ws is None):
        return acc
    else:
        g = xa_be_leaf_rw_int_guard(ref, head(ws))
        return xa_be_leaf_rw_r5u64_guards(ref, tail(ws), (
            cons(g, acc)
            if (al_truthy(g) and (not al_truthy(xa_air_attr_has_key_p(acc, nth(0, g)))))
            else acc
        ))

def xa_be_leaf_rw_r5u64_lt0s(ref, v, ns):
    if (ns is None):
        return ref
    else:
        m = xa_be_leaf_rw_u64_lt0_match(ref, head(ns), v)
        if (m is None):
            return xa_be_leaf_rw_r5u64_lt0s(ref, v, tail(ns))
        else:
            r1 = xa_be_leaf_rw_set_term(ref, head(ns), xa_air_mk_term("jump", [nth(2, m)], None, None))
            r2 = xa_be_leaf_rw_sweep(xa_be_leaf_rw_prune(r1), [nth(3, m), nth(4, m), nth(5, m)])
            return xa_be_leaf_rw_r5u64_lt0s(xa_be_leaf_rw_log(r2, [sym("r5u64lt0"), head(ns)]), v, tail(ns))

# Dominating hoisted unboxed divisor `(l.sar (l.val.bits dn) 3)` live at `hn`, or nil.
def xa_be_leaf_rw_r5u64_hdiv(ref, an, hbi, idom, ws, sars, dblks):
    if pairp(sars):
        s = head(sars)
        bn = nth(0, s)
        i = nth(2, s)
        bi = xa_be_leaf_iv_bidx(an, bn)
        if (al_eq(nth(1, s), sym("inst")) and
            al_equal(xa_be_leaf_rw_op(i), "l.sar") and
            al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i, 1), 3)) and
            (not al_truthy(member(bn, dblks))) and
            al_truthy(bi) and
            al_truthy(xa_be_leaf_iv_dom_p(idom, bi, hbi))):
            return xa_be_leaf_rw_d0(i)
        else:
            return xa_be_leaf_rw_r5u64_hdiv(ref, an, hbi, idom, ws, tail(sars), dblks)
    elif (ws is None):
        return None
    else:
        s = head(ws)
        i = nth(2, s)
        return xa_be_leaf_rw_r5u64_hdiv(ref, an, hbi, idom, tail(ws), (
            xa_be_leaf_rw_sites(ref, xa_be_leaf_rw_d0(i))
            if (al_eq(nth(1, s), sym("inst")) and al_equal(xa_be_leaf_rw_op(i), "l.val.bits"))
            else None
        ), dblks)

def xa_be_leaf_rw_r5u64_mods(ref, an, v, ns):
    if (ns is None):
        return ref
    else:
        m = xa_be_leaf_rw_u64_mod_match(ref, an, head(ns), v)
        if (m is None):
            return xa_be_leaf_rw_r5u64_mods(ref, an, v, tail(ns))
        else:
            hn = head(ns)
            hb = xa_be_leaf_rw_blk(ref, hn)
            dblks = nth(0, m)
            jn = nth(1, m)
            dn = nth(2, m)
            dk = nth(3, m)
            hbi = (xa_be_leaf_iv_bidx(an, hn) if (dk is None) else None)
            hdiv = (
                xa_be_leaf_rw_r5u64_hdiv(ref, an, hbi, an.get("idom"), xa_be_leaf_rw_sites(ref, dn), None, dblks)
                if al_truthy(hbi)
                else None
            )
            fr = xa_be_leaf_rw_freshes(ref, [(hn + "_umw"), (hn + "_umd"), (hn + "_umr"), (hn + "_ums"), (hn + "_umf")], None)
            dw = nth(0, head(fr))
            di = nth(1, head(fr))
            rm = nth(2, head(fr))
            sh = nth(3, head(fr))
            fx = nth(4, head(fr))
            add_is = ([
                xa_be_leaf_rw_mk(rm, "i64", "l.urem", [[sym("var"), v], [sym("imm-i"), dk]]),
                xa_be_leaf_rw_mk(sh, "i64", "l.shl", [[sym("var"), rm], [sym("imm-i"), 3]]),
                xa_be_leaf_rw_mk(fx, "val", "l.fix.word", [[sym("var"), sh]])
            ] if (not (dk is None)) else ([
                xa_be_leaf_rw_mk(rm, "i64", "l.urem", [[sym("var"), v], [sym("var"), hdiv]]),
                xa_be_leaf_rw_mk(sh, "i64", "l.shl", [[sym("var"), rm], [sym("imm-i"), 3]]),
                xa_be_leaf_rw_mk(fx, "val", "l.fix.word", [[sym("var"), sh]])
            ] if al_truthy(hdiv) else [
                xa_be_leaf_rw_mk(dw, "i64", "l.val.bits", [[sym("var"), dn]]),
                xa_be_leaf_rw_mk(di, "i64", "l.sar", [[sym("var"), dw], [sym("imm-i"), 3]]),
                xa_be_leaf_rw_mk(rm, "i64", "l.urem", [[sym("var"), v], [sym("var"), di]]),
                xa_be_leaf_rw_mk(sh, "i64", "l.shl", [[sym("var"), rm], [sym("imm-i"), 3]]),
                xa_be_leaf_rw_mk(fx, "val", "l.fix.word", [[sym("var"), sh]])
            ]))
            r1 = xa_be_leaf_rw_put_blk(
                tail(fr),
                xa_be_leaf_rb_mk(
                    hn,
                    xa_be_leaf_rb_params(hb),
                    xa_append_fast(xa_be_leaf_rb_insts(hb), add_is),
                    xa_air_mk_term("jump", [[sym("blk-ref"), jn, [[sym("var"), fx]]]], None, None),
                    xa_be_leaf_rb_attrs(hb)
                )
            )
            r2 = xa_be_leaf_rw_sweep(xa_be_leaf_rw_rm_blks(r1, dblks), xa_be_leaf_rw_r5u64_mods_sw(m))
            return xa_be_leaf_rw_r5u64_mods(xa_be_leaf_rw_log(r2, [sym("r5u64add"), hn, rm, "l.urem", sym("add")]), an, v, tail(ns))

def xa_be_leaf_rw_r5u64_mods_sw(m):
    base = [nth(4, m), nth(5, m), nth(7, m)]
    if al_truthy(nth(6, m)):
        return cons(nth(6, m), base)
    else:
        return base

def xa_be_leaf_rw_r5u64_bare_unbox(ref, v, ss):
    if (ss is None):
        return ref
    else:
        s = head(ss)
        i = nth(2, s)
        if (al_eq(nth(1, s), sym("inst")) and
            al_equal(xa_be_leaf_rw_rt_sym(i), "rt_w1d_val_to_low_u64") and
            al_num_eq(xa_list_len(xa_air_inst_args(i)), 2) and
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i, 1), v))):
            dn = xa_be_leaf_rw_d0(i)
            return xa_be_leaf_rw_r5u64_bare_unbox(xa_be_leaf_rw_del_def(xa_be_leaf_rw_subst(ref, dn, [sym("var"), v]), dn, sym("r5u64")), v, tail(ss))
        else:
            return xa_be_leaf_rw_r5u64_bare_unbox(ref, v, tail(ss))

def xa_be_leaf_rw_r5u64_wtags(ref, ws, acc):
    if (ws is None):
        return acc
    else:
        return xa_be_leaf_rw_r5u64_wtags(ref, tail(ws), xa_be_leaf_rw_r5u64_wt_sites(xa_be_leaf_rw_sites(ref, head(ws)), acc))

def xa_be_leaf_rw_r5u64_wt_sites(ss, acc):
    if (ss is None):
        return acc
    elif (al_eq(nth(1, head(ss)), sym("inst")) and
        (al_equal(xa_be_leaf_rw_op(nth(2, head(ss))), "l.and") or
            al_equal(xa_be_leaf_rw_op(nth(2, head(ss))), "l.or"))):
        return xa_be_leaf_rw_r5u64_wt_sites(tail(ss), cons(xa_be_leaf_rw_d0(nth(2, head(ss))), acc))
    else:
        return xa_be_leaf_rw_r5u64_wt_sites(tail(ss), acc)

# Rewrite non-negative `h.const` edge args into `cm` params, retype `cm` params/selects to `i64`, and substitute/delete boxes.
def xa_be_leaf_rw_r5u64_edges(ref, cm, bm, ns):
    if (ns is None):
        return ref
    else:
        bn = head(ns)
        tm = xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref, bn))
        ntm = xa_air_mk_term(
            xa_air_term_op(tm),
            xa_be_leaf_rw_r5u64_eops(ref, cm, bm, xa_air_term_args(tm), None),
            xa_air_term_src(tm),
            xa_air_term_attrs(tm)
        )
        return xa_be_leaf_rw_r5u64_edges(xa_be_leaf_rw_set_term(ref, bn, ntm), cm, bm, tail(ns))

def xa_be_leaf_rw_r5u64_eops(ref, cm, bm, os, acc):
    if (os is None):
        return reverse(acc)
    elif (pairp(head(os)) and al_eq(head(head(os)), sym("blk-ref"))):
        b = xa_be_leaf_rw_blk(ref, nth(1, head(os)))
        return xa_be_leaf_rw_r5u64_eops(ref, cm, bm, tail(os), cons(
            [
                sym("blk-ref"),
                nth(1, head(os)),
                xa_be_leaf_rw_r5u64_eargs(ref, cm, bm, nth(2, head(os)), xa_be_leaf_rb_params(b), None)
            ],
            acc
        ))
    elif (pairp(head(os)) and
        al_eq(head(head(os)), sym("sw-arm")) and
        pairp(nth(2, head(os))) and
        al_eq(head(nth(2, head(os))), sym("blk-ref"))):
        br = nth(2, head(os))
        b = xa_be_leaf_rw_blk(ref, nth(1, br))
        return xa_be_leaf_rw_r5u64_eops(ref, cm, bm, tail(os), cons(
            [
                sym("sw-arm"),
                nth(1, head(os)),
                [
                    sym("blk-ref"),
                    nth(1, br),
                    xa_be_leaf_rw_r5u64_eargs(ref, cm, bm, nth(2, br), xa_be_leaf_rb_params(b), None)
                ]
            ],
            acc
        ))
    else:
        return xa_be_leaf_rw_r5u64_eops(ref, cm, bm, tail(os), cons(head(os), acc))

def xa_be_leaf_rw_r5u64_eargs(ref, cm, bm, as_, ps, acc):
    if ((as_ is None) or (ps is None)):
        return reverse(acc)
    else:
        a = head(as_)
        pn = head(head(ps))
        na = (
            (lambda c: (c if al_truthy(c) else a))(xa_be_leaf_rw_r5u64_op(ref, cm, bm, a))
            if (pn in cm)
            else a
        )
        return xa_be_leaf_rw_r5u64_eargs(ref, cm, bm, tail(as_), tail(ps), cons(na, acc))

def xa_be_leaf_rw_r5u64_retype(ref, cm, bm, ks):
    if (ks is None):
        return ref
    else:
        v = head(ks)
        k = cm.get(head(ks))
        return xa_be_leaf_rw_r5u64_retype((xa_be_leaf_rw_retype_param(ref, v, "i64") if al_eq(k, sym("param")) else ((
            lambda si:
                xa_be_leaf_rw_retype_dst(
                    ref,
                    v,
                    "i64",
                    [
                        xa_be_leaf_rw_arg(si, 0),
                        xa_be_leaf_rw_r5u64_op(ref, cm, bm, xa_be_leaf_rw_arg(si, 1)),
                        xa_be_leaf_rw_r5u64_op(ref, cm, bm, xa_be_leaf_rw_arg(si, 2))
                    ]
                )
        )(xa_be_leaf_rw_dinst(ref, v)) if al_eq(k, sym("sel")) else ref)), cm, bm, tail(ks))

def xa_be_leaf_rw_r5u64_del_boxes(ref, cm, bm, ks):
    if (ks is None):
        return ref
    else:
        v = head(ks)
        d = xa_be_leaf_rw_def(ref, v)
        if (al_eq(cm.get(v), sym("box")) and al_truthy(d) and (not al_eq(tail(d), sym("param")))):
            xo = bm.get(v)
            if al_truthy(xa_be_leaf_rw_vname(xo)):
                return xa_be_leaf_rw_r5u64_del_boxes(xa_be_leaf_rw_del_def(xa_be_leaf_rw_subst(ref, v, xo), v, sym("r5u64")), cm, bm, tail(ks))
            else:
                ni = xa_be_leaf_rw_mk(v, "i64", "l.add", [xo, [sym("imm-i"), 0]])
                r1 = xa_be_leaf_rw_log(
                    xa_be_leaf_rw_repl_inst(ref, head(d), tail(d), ni),
                    [sym("r5u64"), head(d), v, "call.rt"]
                )
                return xa_be_leaf_rw_r5u64_del_boxes(r1, cm, bm, tail(ks))
        else:
            return xa_be_leaf_rw_r5u64_del_boxes(ref, cm, bm, tail(ks))

def xa_be_leaf_rw_r5u64_rp(rp, cm, bm, ks):
    if (ks is None):
        return rp
    else:
        v = head(ks)
        k = cm.get(v)
        rn = (xa_be_leaf_rw_vname(bm.get(v)) if (al_eq(k, sym("box")) and al_truthy(xa_be_leaf_rw_vname(bm.get(v)))) else v)
        return xa_be_leaf_rw_r5u64_rp((map_put(rp, rn, sym("unsigned")) if (al_truthy(rn) and (not (rn in rp))) else rp), cm, bm, tail(ks))

# (R5u64) Promote the maximal closed network of `rt_w1d_u64_to_val`/`rt_u64_to_val` boxes, `val` block parameters,
# and `val` selects whose every use is an R4 `rt_w1d_val_to_low_u64` diamond, bare `rt_w1d_val_to_low_u64`, exempt
# `int` guard, unsigned `< 0` diamond, positive-fixnum `rt_mod2` diamond (with W1/W2 witness), or C `-> u64` `ret`.
def xa_be_leaf_rw_r5u64(ref):
    bm = xa_be_leaf_rw_r5u64_boxes(ref, ref.get("order"), {})
    if al_num_eq(al_len(bm), 0):
        return sym("fail")
    else:
        ra = xa_be_leaf_rw_an(ref)
        ref1 = head(ra)
        an = tail(ra)
        cm0 = xa_be_leaf_rw_r5u64_grow(ref1, bm, xa_be_leaf_rw_r5u64_seed(map_keys(bm), {}))
        cm = ({} if al_eq(an, sym("fail")) else xa_be_leaf_rw_r5u64_prune(ref1, an, bm, cm0))
        if al_num_eq(al_len(cm), 0):
            return sym("fail")
        else:
            ks = map_keys(cm)
            r1 = xa_be_leaf_rw_r5u64_consumers(ref1, an, ks)
            r2 = (
                sym("fail")
                if al_eq(r1, sym("fail"))
                else xa_be_leaf_rw_r5u64_edges(r1, cm, bm, r1.get("order"))
            )
            r3 = (sym("fail") if al_eq(r2, sym("fail")) else xa_be_leaf_rw_r5u64_retype(r2, cm, bm, ks))
            c3 = (xa_be_leaf_rw_closure_empty_p(r3, ks) if (not al_eq(r3, sym("fail"))) else None)
            r4 = (xa_be_leaf_rw_r5u64_del_boxes(r3, cm, bm, ks) if al_truthy(c3) else sym("fail"))
            if (al_eq(r4, sym("fail")) or
                (not al_truthy(xa_be_leaf_rw_closure_empty_p(r4, xa_be_leaf_rw_f64_live(r4, ks))))):
                return sym("fail")
            else:
                return xa_be_leaf_rw_dirty(
                    xa_be_leaf_rw_log(
                        map_put(r4, "rp", xa_be_leaf_rw_r5u64_rp(r4.get("rp"), cm, bm, ks)),
                        [sym("r5u64"), ks]
                    )
                )

# Canonical `val-bool` immediate of a `h.const t` / `h.const nil` value name, or nil.
def xa_be_leaf_rw_bool_const(ref, n):
    i = xa_be_leaf_rw_dop(ref, n, "h.const")
    if (i is None):
        return None
    elif al_equal(xa_be_leaf_rw_arg(i, 0), [sym("imm-t")]):
        return [sym("imm-i"), 1]
    elif al_equal(xa_be_leaf_rw_arg(i, 0), [sym("imm-nil")]):
        return [sym("imm-i"), 0]
    else:
        return None

# Canonical operand of a `val-bool` producer operand o (constant or member of the `val-bool` set), or nil.
def xa_be_leaf_rw_vb_op(ref, o):
    n = xa_be_leaf_rw_vname(o)
    if (n is None):
        return None
    elif al_truthy(xa_be_leaf_rw_bool_const(ref, n)):
        return xa_be_leaf_rw_bool_const(ref, n)
    elif (n in ({} if (ref.get("vb") is None) else ref.get("vb"))):
        return o
    else:
        return None

# (R7) Canonicalize the `val` select sn of two `val-bool` operands to an `i64` select of `{0, 1}` words, rewriting its
# whole consumer closure (`ret`, truthiness tests) in the same transaction.
def xa_be_leaf_rw_r7(ref, sn):
    si = xa_be_leaf_rw_dop(ref, sn, "l.select")
    o1 = (xa_be_leaf_rw_vb_op(ref, xa_be_leaf_rw_arg(si, 1)) if al_truthy(si) else None)
    o2 = (xa_be_leaf_rw_vb_op(ref, xa_be_leaf_rw_arg(si, 2)) if al_truthy(si) else None)
    ws = (
        xa_be_leaf_rw_bool_closure(ref, [sn], [sn], None)
        if (al_truthy(o1) and al_truthy(o2) and al_equal(xa_be_leaf_rw_dty(si), "val"))
        else sym("fail")
    )
    if al_eq(ws, sym("fail")):
        return sym("fail")
    else:
        r1 = xa_be_leaf_rw_retype_dst(ref, sn, "i64", [xa_be_leaf_rw_arg(si, 0), o1, o2])
        r2 = xa_be_leaf_rw_truthy_rewrite(r1, ws)
        if (not al_truthy(xa_be_leaf_rw_closure_empty_p(r2, [sn]))):
            return sym("fail")
        else:
            return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(map_put(r2, "vb", xa_be_leaf_rw_set_add(r2.get("vb"), [sn])), [sym("r7"), sn]))

# Canonical `val-bool` operand relative to candidate set C (`h.const t`/`nil`, `vb`, or in C), or nil.
def xa_be_leaf_rw_r7b_op(ref, cm, o):
    n = xa_be_leaf_rw_vname(o)
    if (n is None):
        return None
    elif al_truthy(xa_be_leaf_rw_bool_const(ref, n)):
        return xa_be_leaf_rw_bool_const(ref, n)
    elif (n in cm):
        return o
    elif (n in ({} if (ref.get("vb") is None) else ref.get("vb"))):
        return o
    else:
        return None

# Grow candidate `val-bool` set C: `val` `l.select` of two `val-bool` operands, and non-entry `val` block parameters
# with `>= 1` use whose EVERY incoming reference passes a `val-bool` operand.
def xa_be_leaf_rw_r7b_grow(ref, cm):
    cm1 = xa_be_leaf_rw_r7b_grow_ns(ref, ref.get("order"), cm)
    if al_num_eq(al_len(cm1), al_len(cm)):
        return cm
    else:
        return xa_be_leaf_rw_r7b_grow(ref, cm1)

def xa_be_leaf_rw_r7b_grow_ns(ref, ns, cm):
    if (ns is None):
        return cm
    else:
        bn = head(ns)
        b = xa_be_leaf_rw_blk(ref, bn)
        c1 = xa_be_leaf_rw_r7b_grow_is(ref, xa_be_leaf_rb_insts(b), cm)
        c2 = (
            c1
            if al_equal(bn, head(ref.get("order")))
            else xa_be_leaf_rw_r7b_grow_ps(ref, xa_be_leaf_rb_params(b), 0, xa_be_leaf_rw_refs_to(ref, bn), c1)
        )
        return xa_be_leaf_rw_r7b_grow_ns(ref, tail(ns), c2)

def xa_be_leaf_rw_r7b_grow_is(ref, is_, cm):
    if (is_ is None):
        return cm
    elif al_truthy((
        lambda i:
            (
                (
                    (
                        (
                            xa_be_leaf_rw_r7b_op(ref, cm, xa_be_leaf_rw_arg(i, 2))
                            if al_truthy(xa_be_leaf_rw_r7b_op(ref, cm, xa_be_leaf_rw_arg(i, 1)))
                            else None
                        )
                        if (not (xa_be_leaf_rw_d0(i) in cm))
                        else None
                    )
                    if al_equal(xa_be_leaf_rw_dty(i), "val")
                    else None
                )
                if al_equal(xa_be_leaf_rw_op(i), "l.select")
                else None
            )
    )(head(is_))):
        return xa_be_leaf_rw_r7b_grow_is(ref, tail(is_), map_put(cm, xa_be_leaf_rw_d0(head(is_)), sym("sel")))
    else:
        return xa_be_leaf_rw_r7b_grow_is(ref, tail(is_), cm)

def xa_be_leaf_rw_r7b_grow_ps(ref, ps, j, rs, cm):
    if (ps is None):
        return cm
    elif al_truthy((
        lambda pn:
            (
                (
                    (
                        (xa_be_leaf_rw_r7b_args_ok_p(ref, cm, rs, j) if (xa_be_leaf_rw_nuses(ref, pn) > 0) else None)
                        if (not (pn in cm))
                        else None
                    )
                    if al_equal(str(xa_air_v_param_type(head(ps))), "val")
                    else None
                )
                if pairp(rs)
                else None
            )
    )(head(head(ps)))):
        return xa_be_leaf_rw_r7b_grow_ps(ref, tail(ps), al_wrap((j + 1)), rs, map_put(cm, head(head(ps)), sym("param")))
    else:
        return xa_be_leaf_rw_r7b_grow_ps(ref, tail(ps), al_wrap((j + 1)), rs, cm)

def xa_be_leaf_rw_r7b_args_ok_p(ref, cm, rs, j):
    if (rs is None):
        return True
    elif al_truthy(xa_be_leaf_rw_r7b_op(ref, cm, nth(j, nth(2, head(rs))))):
        return xa_be_leaf_rw_r7b_args_ok_p(ref, cm, tail(rs), j)
    else:
        return None

# Prune C to the greatest closed subset whose every member has ONLY admitted `val-bool` producers and consumers.
def xa_be_leaf_rw_r7b_prune(ref, cm):
    cm1 = xa_be_leaf_rw_r7b_keep(ref, cm, map_keys(cm), {})
    if al_num_eq(al_len(cm1), al_len(cm)):
        return cm
    else:
        return xa_be_leaf_rw_r7b_prune(ref, cm1)

def xa_be_leaf_rw_r7b_keep(ref, cm, ks, acc):
    if (ks is None):
        return acc
    else:
        v = head(ks)
        return xa_be_leaf_rw_r7b_keep(ref, cm, tail(ks), (
            map_put(acc, v, cm.get(v))
            if (al_truthy(xa_be_leaf_rw_r7b_prod_ok_p(ref, cm, v)) and
                al_truthy(xa_be_leaf_rw_r7b_uses_ok_p(ref, cm, v, xa_be_leaf_rw_sites(ref, v))))
            else acc
        ))

def xa_be_leaf_rw_r7b_prod_ok_p(ref, cm, v):
    d = xa_be_leaf_rw_def(ref, v)
    if (d is None):
        return None
    elif al_eq(tail(d), sym("param")):
        b = xa_be_leaf_rw_blk(ref, head(d))
        j = xa_be_leaf_rw_pidx(xa_be_leaf_rb_params(b), v, 0)
        return (
            xa_be_leaf_rw_r7b_args_ok_p(ref, cm, xa_be_leaf_rw_refs_to(ref, head(d)), j)
            if al_truthy(j)
            else None
        )
    else:
        return (
            xa_be_leaf_rw_r7b_op(ref, cm, xa_be_leaf_rw_arg(tail(d), 2))
            if al_truthy(xa_be_leaf_rw_r7b_op(ref, cm, xa_be_leaf_rw_arg(tail(d), 1)))
            else None
        )

def xa_be_leaf_rw_r7b_uses_ok_p(ref, cm, v, ss):
    if (ss is None):
        return True
    else:
        s = head(ss)
        i = nth(2, s)
        op = (xa_be_leaf_rw_op(i) if al_eq(nth(1, s), sym("inst")) else "")
        ks = map_keys(cm)
        return (
            xa_be_leaf_rw_r7b_uses_ok_p(ref, cm, v, tail(ss))
            if al_truthy((True if al_truthy(xa_be_leaf_rw_edge_site_p(ref, s, v, ks)) else (True if (al_equal(op, "l.select") and
                (xa_be_leaf_rw_d0(i) in cm) and
                (not al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i, 0), v)))) else (True if (al_eq(nth(1, s), sym("term")) and
                al_equal(str(xa_air_term_op(i)), "ret") and
                (al_equal(ref.get("cret"), "bool") or al_equal(ref.get("cret"), "void"))) else (True if (al_equal(op, "l.val.bits") and
                al_truthy(xa_be_leaf_rw_bool_word_ok_p(
                    ref,
                    ks,
                    xa_be_leaf_rw_sites(ref, xa_be_leaf_rw_d0(i)),
                    xa_be_leaf_rw_d0(i)
                ))) else None)))))
            else None
        )

# Collect `(v . w)` for every `l.val.bits` word reading any v in ks.
def xa_be_leaf_rw_r7b_words(ref, ks, acc):
    if (ks is None):
        return acc
    else:
        return xa_be_leaf_rw_r7b_words(ref, tail(ks), xa_be_leaf_rw_r7b_words_v(head(ks), xa_be_leaf_rw_sites(ref, head(ks)), acc))

def xa_be_leaf_rw_r7b_words_v(v, ss, acc):
    if (ss is None):
        return acc
    elif (al_eq(nth(1, head(ss)), sym("inst")) and
        al_equal(xa_be_leaf_rw_op(nth(2, head(ss))), "l.val.bits")):
        return xa_be_leaf_rw_r7b_words_v(v, tail(ss), cons(cons(v, xa_be_leaf_rw_d0(nth(2, head(ss)))), acc))
    else:
        return xa_be_leaf_rw_r7b_words_v(v, tail(ss), acc)

# Rewrite `h.const t` / `h.const nil` edge arguments targeting block parameters in cm across all terminators.
def xa_be_leaf_rw_r7b_edges(ref, cm, ns):
    if (ns is None):
        return ref
    else:
        bn = head(ns)
        tm = xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref, bn))
        ntm = xa_air_mk_term(
            xa_air_term_op(tm),
            xa_be_leaf_rw_r7b_eops(ref, cm, xa_air_term_args(tm), None),
            xa_air_term_src(tm),
            xa_air_term_attrs(tm)
        )
        return xa_be_leaf_rw_r7b_edges(xa_be_leaf_rw_set_term(ref, bn, ntm), cm, tail(ns))

def xa_be_leaf_rw_r7b_eops(ref, cm, os, acc):
    if (os is None):
        return reverse(acc)
    elif (pairp(head(os)) and al_eq(head(head(os)), sym("blk-ref"))):
        b = xa_be_leaf_rw_blk(ref, nth(1, head(os)))
        return xa_be_leaf_rw_r7b_eops(ref, cm, tail(os), cons(
            [
                sym("blk-ref"),
                nth(1, head(os)),
                xa_be_leaf_rw_r7b_eargs(ref, cm, nth(2, head(os)), xa_be_leaf_rb_params(b), None)
            ],
            acc
        ))
    elif (pairp(head(os)) and
        al_eq(head(head(os)), sym("sw-arm")) and
        pairp(nth(2, head(os))) and
        al_eq(head(nth(2, head(os))), sym("blk-ref"))):
        br = nth(2, head(os))
        b = xa_be_leaf_rw_blk(ref, nth(1, br))
        return xa_be_leaf_rw_r7b_eops(ref, cm, tail(os), cons(
            [
                sym("sw-arm"),
                nth(1, head(os)),
                [
                    sym("blk-ref"),
                    nth(1, br),
                    xa_be_leaf_rw_r7b_eargs(ref, cm, nth(2, br), xa_be_leaf_rb_params(b), None)
                ]
            ],
            acc
        ))
    else:
        return xa_be_leaf_rw_r7b_eops(ref, cm, tail(os), cons(head(os), acc))

def xa_be_leaf_rw_r7b_eargs(ref, cm, as_, ps, acc):
    if ((as_ is None) or (ps is None)):
        return reverse(acc)
    else:
        a = head(as_)
        pn = head(head(ps))
        na = ((lambda c: (c if al_truthy(c) else a))(xa_be_leaf_rw_r7b_op(ref, cm, a)) if (pn in cm) else a)
        return xa_be_leaf_rw_r7b_eargs(ref, cm, tail(as_), tail(ps), cons(na, acc))

# Retype every `l.select` and block parameter in cm to `i64` (rewriting select const operands to 0/1).
def xa_be_leaf_rw_r7b_retype(ref, cm, ks):
    if (ks is None):
        return ref
    else:
        v = head(ks)
        k = cm.get(head(ks))
        return xa_be_leaf_rw_r7b_retype((
            xa_be_leaf_rw_retype_param(ref, v, "i64")
            if al_eq(k, sym("param"))
            else (
                lambda si:
                    xa_be_leaf_rw_retype_dst(
                        ref,
                        v,
                        "i64",
                        [
                            xa_be_leaf_rw_arg(si, 0),
                            xa_be_leaf_rw_r7b_op(ref, cm, xa_be_leaf_rw_arg(si, 1)),
                            xa_be_leaf_rw_r7b_op(ref, cm, xa_be_leaf_rw_arg(si, 2))
                        ]
                    )
            )(xa_be_leaf_rw_dinst(ref, v))
        ), cm, tail(ks))

# (R7b) Promote the maximal closed `val-bool` network of `val` `l.select`s and non-entry `val` block parameters to
# canonical `{0, 1}` `i64` words (unlocking `-> bool` joins, boolean helpers, and `eq` of booleans without `rt_val_t`).
def xa_be_leaf_rw_r7b(ref):
    cm = xa_be_leaf_rw_r7b_prune(ref, xa_be_leaf_rw_r7b_grow(ref, {}))
    if al_num_eq(al_len(cm), 0):
        return sym("fail")
    else:
        ks = map_keys(cm)
        ws = xa_be_leaf_rw_r7b_words(ref, ks, None)
        r1 = xa_be_leaf_rw_r7b_edges(ref, cm, ref.get("order"))
        r2 = xa_be_leaf_rw_r7b_retype(r1, cm, ks)
        r3 = xa_be_leaf_rw_bool_words_rw(r2, ks, ws)
        if (not al_truthy(xa_be_leaf_rw_closure_empty_p(r3, ks))):
            return sym("fail")
        else:
            return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(map_put(r3, "vb", xa_be_leaf_rw_set_add(r3.get("vb"), ks)), [sym("r7b"), ks]))

# Uniform AIR return type of C return type cret: `"f64"` for `f64`, `"i64"` for every other admitted type.
def xa_be_leaf_rw_uniform_ret(cret):
    if al_equal(cret, "f64"):
        return "f64"
    else:
        return "i64"

# AIR type of SSA name n in ref ("" when unknown).
def xa_be_leaf_rw_ty(ref, n):
    d = xa_be_leaf_rw_def(ref, n)
    if (d is None):
        return ""
    elif al_eq(tail(d), sym("param")):
        return str(xa_air_v_param_type(xa_be_leaf_rw_find_param(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(ref, head(d))), n)))
    else:
        return xa_be_leaf_rw_dty(tail(d))

# Sort class of the `ret` operand name v at block bn: `('fx n-or-nil av)` (`val-fx`, with the constant n of an
# in-range `h.const`), `('vb)`, `('bool k)` (a `t`/`nil` constant), `('raw rp av)` (`i64-raw` with provenance),
# `('f64)`, or nil (no sort: declines).
def xa_be_leaf_rw_ret_class(ref, an, bn, v):
    ty = xa_be_leaf_rw_ty(ref, v)
    hc = xa_be_leaf_rw_dop(ref, v, "h.const")
    av = xa_be_leaf_rw_av(an, bn, [sym("var"), v])
    if al_equal(ty, "f64"):
        return [sym("f64")]
    elif (al_equal(ty, "i64") and (v in ({} if (ref.get("vb") is None) else ref.get("vb")))):
        return [sym("vb")]
    elif al_equal(ty, "i64"):
        if (v in ref.get("rp")):
            return [sym("raw"), ref.get("rp").get(v), av]
        else:
            return None
    elif (al_equal(ty, "val") and al_truthy(hc) and al_truthy(xa_be_leaf_rw_bool_const(ref, v))):
        return [sym("bool"), nth(1, xa_be_leaf_rw_bool_const(ref, v))]
    elif (al_equal(ty, "val") and
        al_truthy(hc) and
        pairp(xa_be_leaf_rw_arg(hc, 0)) and
        al_eq(head(xa_be_leaf_rw_arg(hc, 0)), sym("imm-i")) and
        al_truthy(xa_be_leaf_iv_fix_p(nth(1, xa_be_leaf_rw_arg(hc, 0))))):
        return [sym("fx"), nth(1, xa_be_leaf_rw_arg(hc, 0)), av]
    elif (al_equal(ty, "val") and al_truthy(xa_be_leaf_iv_z(av))):
        return [sym("fx"), None, av]
    else:
        return None

# Conversion plan of class cl for C return type cret: `('imm n)`, `('var)`, `('sar)`, `('chk-sar lo hi)` (tagged
# word range then `sar 3`), `('chk-s lo hi)` / `('chk-u hi)` (raw word range), or nil (declines).
def xa_be_leaf_rw_r6_plan(cl, cret):
    k = (head(cl) if pairp(cl) else None)
    if (k is None):
        if al_equal(cret, "void"):
            return [sym("imm"), 0]
        else:
            return None
    elif al_equal(cret, "void"):
        return [sym("imm"), 0]
    elif al_equal(cret, "f64"):
        if al_eq(k, sym("f64")):
            return [sym("var")]
        else:
            return None
    elif al_equal(cret, "bool"):
        if al_eq(k, sym("vb")):
            return [sym("var")]
        elif al_eq(k, sym("fx")):
            return [sym("imm"), 1]
        elif al_eq(k, sym("bool")):
            return [sym("imm"), nth(1, cl)]
        else:
            return None
    elif al_eq(k, sym("fx")):
        return xa_be_leaf_rw_r6_fx(nth(1, cl), nth(2, cl), cret)
    elif al_eq(k, sym("raw")):
        return xa_be_leaf_rw_r6_raw(nth(1, cl), nth(2, cl), cret)
    else:
        return None

def xa_be_leaf_rw_r6_fx(n, av, cret):
    rng = ([xa_be_leaf_iv_smin(), xa_be_leaf_iv_smax()] if (al_equal(cret, "i64") or al_equal(cret, "int")) else ([0, xa_be_leaf_iv_smax()] if al_equal(cret, "u64") else ([(0 - xa_be_leaf_iv_pow2(34)), (xa_be_leaf_iv_pow2(34) - 8)] if al_equal(cret, "i32") else ([0, (xa_be_leaf_iv_pow2(35) - 8)] if al_equal(cret, "u32") else None))))
    lo = (nth(0, rng) if al_truthy(rng) else 0)
    hi = (nth(1, rng) if al_truthy(rng) else 0)
    if (rng is None):
        return None
    elif (al_truthy(n) and ((8 * n) >= lo) and ((8 * n) <= hi)):
        return [sym("imm"), n]
    elif ((xa_be_leaf_iv_lo(av) >= lo) and (xa_be_leaf_iv_hi(av) <= hi)):
        return [sym("sar")]
    else:
        return [sym("chk-sar"), lo, hi]

def xa_be_leaf_rw_s_in_p(av, lo, hi):
    return (al_bool((xa_be_leaf_iv_lo(av) >= lo)) and al_bool((xa_be_leaf_iv_hi(av) <= hi)))

def xa_be_leaf_rw_r6_raw(rp, av, cret):
    m63 = xa_be_leaf_iv_smax()
    m31 = (xa_be_leaf_iv_pow2(31) - 1)
    m32 = (xa_be_leaf_iv_pow2(32) - 1)
    n31 = (0 - xa_be_leaf_iv_pow2(31))
    if (al_equal(cret, "i64") or al_equal(cret, "int")):
        if al_eq(rp, sym("signed")):
            return [sym("var")]
        elif (xa_be_leaf_iv_uhi(av) <= m63):
            return [sym("var")]
        else:
            return [sym("chk-u"), m63]
    elif al_equal(cret, "u64"):
        if al_eq(rp, sym("unsigned")):
            return [sym("var")]
        elif (xa_be_leaf_iv_lo(av) >= 0):
            return [sym("var")]
        else:
            return [sym("chk-u"), m63]
    elif al_equal(cret, "i32"):
        if al_eq(rp, sym("signed")):
            if al_truthy(xa_be_leaf_rw_s_in_p(av, n31, m31)):
                return [sym("var")]
            else:
                return [sym("chk-s"), n31, m31]
        elif (xa_be_leaf_iv_uhi(av) <= m31):
            return [sym("var")]
        else:
            return [sym("chk-u"), m31]
    elif al_equal(cret, "u32"):
        if al_truthy((
            xa_be_leaf_rw_s_in_p(av, 0, m32)
            if al_eq(rp, sym("signed"))
            else al_bool((xa_be_leaf_iv_uhi(av) <= m32))
        )):
            return [sym("var")]
        else:
            return [sym("chk-u"), m32]
    else:
        return None

# Fresh names `(n1 n2 ...)` from bases, threading ref: returns `(names . ref)`.
def xa_be_leaf_rw_freshes(ref, bases, acc):
    if (bases is None):
        return cons(reverse(acc), ref)
    else:
        r = xa_be_leaf_rw_fresh(ref, head(bases))
        return xa_be_leaf_rw_freshes(tail(r), tail(bases), cons(head(r), acc))

# Instruction `(= (d ty) (op args...))`.
def xa_be_leaf_rw_mk(d, ty, op, args):
    return xa_air_mk_inst([[d, ty]], op, args, None, None, None)

# Range-check instructions on word operand x for `x in [lo, hi]` (signed view; `lo = 0` folds to one unsigned
# compare) or unsigned `x <= hi` (lo nil): `(insts . ck-name)`, threading fresh names from base.
def xa_be_leaf_rw_chk_insts(ref, base, x, lo, hi):
    fr = xa_be_leaf_rw_freshes(ref, [(base + "_rca"), (base + "_rck")], None)
    a = nth(0, head(fr))
    ck = nth(1, head(fr))
    if ((lo is None) or al_num_eq(lo, 0)):
        return [tail(fr), [xa_be_leaf_rw_mk(ck, "b1", "l.ule", [x, [sym("imm-i"), hi]])], ck]
    else:
        return [
            tail(fr),
            [
                xa_be_leaf_rw_mk(a, "i64", "l.sub", [x, [sym("imm-i"), lo]]),
                xa_be_leaf_rw_mk(ck, "b1", "l.ule", [[sym("var"), a], [sym("imm-i"), (hi - lo)]])
            ],
            ck
        ]

# (R6) Lower the C-ABI return conversion of the reachable `ret` of block bn in that block (Section 3.4 return matrix);
# an unproven range inserts a `PRE` range check whose failure edge enters a fresh cold `(trap "leaf_bail")` block
# (the R0 bail block), legal only at `touched-effect == false`.
def xa_be_leaf_rw_r6(ref, bn):
    cached = ref.get("r6-an")
    ctch = (ref.get("r6-tch") if (not (cached is None)) else None)
    ra = (cons(ref, cached) if (not (cached is None)) else xa_be_leaf_rw_an(ref))
    ref1 = head(ra)
    an = tail(ra)
    b = xa_be_leaf_rw_blk(ref1, bn)
    ta = (
        xa_air_term_args(xa_be_leaf_rb_term(b))
        if (al_truthy(b) and al_equal(xa_be_leaf_rw_top(b), "ret"))
        else None
    )
    v = (xa_be_leaf_rw_vname(head(ta)) if (al_truthy(ta) and (tail(ta) is None)) else None)
    done = al_bool((bn in ({} if (ref1.get("conv") is None) else ref1.get("conv"))))
    cret = ref1.get("cret")
    plan = (xa_be_leaf_rw_r6_plan(xa_be_leaf_rw_ret_class(ref1, an, bn, v), cret) if (al_truthy(v) and (not al_truthy(done)) and (not al_eq(an, sym("fail")))) else ([sym("imm"), 0] if (al_truthy(ta) and (not al_truthy(done)) and al_equal(cret, "void")) else None))
    chk_p = (
        (al_bool((al_len(str(head(plan))) >= 3)) and al_equal(al_sub(str(head(plan)), 0, 3), "chk"))
        if al_truthy(plan)
        else None
    )
    tm = (None if (not al_truthy(chk_p)) else (ctch if (not (ctch is None)) else xa_be_leaf_rw_touched(ref1)))
    if (plan is None):
        return sym("fail")
    elif (al_truthy(chk_p) and ((bn in tm) or al_truthy(xa_be_leaf_rw_nonpre_blk_at_p(ref1, an, bn, b)))):
        return sym("fail")
    else:
        r2 = xa_be_leaf_rw_dirty(
            xa_be_leaf_rw_log(
                xa_be_leaf_rw_conv_add(xa_be_leaf_rw_r6_apply(ref1, bn, b, v, plan), bn),
                [sym("r6"), bn, head(plan)]
            )
        )
        if al_eq(an, sym("fail")):
            return r2
        else:
            return map_put(map_put(r2, "r6-an", an), "r6-tch", (ctch if (tm is None) else tm))

# Seed the R6 caches of ref once before a run of R6 attempts: the interval analysis and the touched-effect map of the
# current CFG, so attempts the gate rejects (which keep the previous state) do not recompute them.
def xa_be_leaf_rw_r6_seed(ref):
    ra = xa_be_leaf_rw_an(ref)
    r1 = head(ra)
    an = tail(ra)
    if al_eq(an, sym("fail")):
        return r1
    else:
        tr = xa_be_leaf_rw_touched_res(r1)
        return map_put(map_put(head(tr), "r6-an", an), "r6-tch", tail(tr))

# Apply conversion plan to ret block bn returning v.
def xa_be_leaf_rw_r6_apply(ref, bn, b, v, plan):
    k = head(plan)
    is_ = xa_be_leaf_rb_insts(b)
    if al_eq(k, sym("imm")):
        return xa_be_leaf_rw_set_term(ref, bn, xa_air_mk_term("ret", [[sym("imm-i"), nth(1, plan)]], None, None))
    elif al_eq(k, sym("var")):
        return ref
    elif al_eq(k, sym("sar")):
        fr = xa_be_leaf_rw_freshes(ref, [(bn + "_rcw"), (bn + "_rcd")], None)
        w = nth(0, head(fr))
        d = nth(1, head(fr))
        return xa_be_leaf_rw_put_blk(
            tail(fr),
            xa_be_leaf_rb_mk(
                bn,
                xa_be_leaf_rb_params(b),
                xa_append_fast(
                    is_,
                    [
                        xa_be_leaf_rw_mk(w, "i64", "l.val.bits", [[sym("var"), v]]),
                        xa_be_leaf_rw_mk(d, "i64", "l.sar", [[sym("var"), w], [sym("imm-i"), 3]])
                    ]
                ),
                xa_air_mk_term("ret", [[sym("var"), d]], None, None),
                xa_be_leaf_rb_attrs(b)
            )
        )
    else:
        return xa_be_leaf_rw_r6_chk(ref, bn, b, v, plan)

# Range-checked conversion: block bn ends `br ck ok bail`, `ok` returns the converted word, `bail` is cold
# `(trap "leaf_bail")`.
def xa_be_leaf_rw_r6_chk(ref, bn, b, v, plan):
    sar_p = al_eq(head(plan), sym("chk-sar"))
    fr = xa_be_leaf_rw_freshes(ref, [(bn + "_rcw"), (bn + "_rcd"), (bn + "_rok"), (bn + "_rbail")], None)
    w = nth(0, head(fr))
    d = nth(1, head(fr))
    okn = nth(2, head(fr))
    bln = nth(3, head(fr))
    x = ([sym("var"), w] if al_truthy(sar_p) else [sym("var"), v])
    ci = xa_be_leaf_rw_chk_insts(tail(fr), bn, x, (None if al_eq(head(plan), sym("chk-u")) else nth(1, plan)), (nth(1, plan) if al_eq(head(plan), sym("chk-u")) else nth(2, plan)))
    pre = ([xa_be_leaf_rw_mk(w, "i64", "l.val.bits", [[sym("var"), v]])] if al_truthy(sar_p) else None)
    r1 = xa_be_leaf_rw_put_blk(
        nth(0, ci),
        xa_be_leaf_rb_mk(
            bn,
            xa_be_leaf_rb_params(b),
            xa_append_fast(xa_be_leaf_rb_insts(b), xa_append_fast(pre, nth(1, ci))),
            xa_air_mk_term(
                "br",
                [[sym("var"), nth(2, ci)], [sym("blk-ref"), okn, None], [sym("blk-ref"), bln, None]],
                None,
                None
            ),
            xa_be_leaf_rb_attrs(b)
        )
    )
    r2 = xa_be_leaf_rw_put_blk(
        r1,
        xa_be_leaf_rb_mk(
            okn,
            None,
            (
                [xa_be_leaf_rw_mk(d, "i64", "l.sar", [[sym("var"), w], [sym("imm-i"), 3]])]
                if al_truthy(sar_p)
                else None
            ),
            xa_air_mk_term("ret", [([sym("var"), d] if al_truthy(sar_p) else [sym("var"), v])], None, None),
            None
        )
    )
    r3 = xa_be_leaf_rw_put_blk(r2, xa_be_leaf_rb_mk(bln, None, None, xa_be_leaf_rw_bail_term(), ["cold"]))
    return xa_be_leaf_rw_conv_add(xa_be_leaf_rw_log(
        xa_be_leaf_rw_log(
            map_put(r3, "order", xa_be_leaf_rw_splice(r3.get("order"), bn, [bn, okn, bln])),
            [sym("r0"), bln, sym("bail")]
        ),
        [sym("r6ok"), okn]
    ), okn)

# Mark ret block bn converted.
def xa_be_leaf_rw_conv_add(ref, bn):
    return map_put(ref, "conv", map_put(({} if (ref.get("conv") is None) else ref.get("conv")), bn, True))

# Ret blocks of ref, in order.
def xa_be_leaf_rw_ret_blks(ref, ns):
    return xa_be_leaf_rw_ret_blks_acc(ref, ns, None)

def xa_be_leaf_rw_ret_blks_acc(ref, ns, acc):
    if (ns is None):
        return reverse(acc)
    elif al_equal(xa_be_leaf_rw_top(xa_be_leaf_rw_blk(ref, head(ns))), "ret"):
        return xa_be_leaf_rw_ret_blks_acc(ref, tail(ns), cons(head(ns), acc))
    else:
        return xa_be_leaf_rw_ret_blks_acc(ref, tail(ns), acc)

# True when the ret operand of block bn has the uniform type ty.
def xa_be_leaf_rw_ret_ty_ok_p(ref, bn, ty):
    ta = xa_air_term_args(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref, bn)))
    o = (head(ta) if pairp(ta) else None)
    return (
        (
            (al_equal(ty, "i64") if (pairp(o) and al_eq(head(o), sym("imm-i"))) else (al_equal(xa_be_leaf_rw_ty(ref, xa_be_leaf_rw_vname(o)), ty) if al_truthy(xa_be_leaf_rw_vname(o)) else None))
            if (tail(ta) is None)
            else None
        )
        if pairp(ta)
        else None
    )

# (R6, final) Once every reachable `ret` is converted, the function return type becomes the uniform type.
def xa_be_leaf_rw_r6_final(ref):
    ty = xa_be_leaf_rw_uniform_ret(ref.get("cret"))
    rb = xa_be_leaf_rw_ret_blks(ref, ref.get("order"))
    conv = ({} if (ref.get("conv") is None) else ref.get("conv"))
    if (pairp(rb) and al_truthy(xa_be_leaf_rw_all_conv_p(ref, rb, conv, ty))):
        return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(map_put(ref, "rets", [ty]), [sym("r6"), sym("final"), ty]))
    else:
        return sym("fail")

def xa_be_leaf_rw_all_conv_p(ref, rb, conv, ty):
    if (rb is None):
        return True
    elif ((head(rb) in conv) and al_truthy(xa_be_leaf_rw_ret_ty_ok_p(ref, head(rb), ty))):
        return xa_be_leaf_rw_all_conv_p(ref, tail(rb), conv, ty)
    else:
        return None

# Instruction attrs without keys ks.
def xa_be_leaf_rw_attrs_rm(as_, ks):
    return xa_be_leaf_rw_attrs_rm_acc(as_, ks, None)

def xa_be_leaf_rw_attrs_rm_acc(as_, ks, acc):
    if (as_ is None):
        return reverse(acc)
    elif (pairp(head(as_)) and al_truthy(member(str(head(head(as_))), ks))):
        return xa_be_leaf_rw_attrs_rm_acc(tail(as_), ks, acc)
    elif al_truthy(member(str(head(as_)), ks)):
        return xa_be_leaf_rw_attrs_rm_acc(tail(as_), ks, acc)
    else:
        return xa_be_leaf_rw_attrs_rm_acc(tail(as_), ks, cons(head(as_), acc))

# Flip an integer compare opcode when swapping operands `(imm op x) -> (x op' imm)`.
def xa_be_leaf_rw_swap_cmp(op):
    if al_equal(op, "l.eq"):
        return "l.eq"
    elif al_equal(op, "l.ne"):
        return "l.ne"
    elif al_equal(op, "l.lt"):
        return "l.gt"
    elif al_equal(op, "l.le"):
        return "l.ge"
    elif al_equal(op, "l.gt"):
        return "l.lt"
    elif al_equal(op, "l.ge"):
        return "l.le"
    elif al_equal(op, "l.ult"):
        return "l.ugt"
    elif al_equal(op, "l.ule"):
        return "l.uge"
    elif al_equal(op, "l.ugt"):
        return "l.ult"
    elif al_equal(op, "l.uge"):
        return "l.ule"
    else:
        return ""

# Branch slot (`1` true edge, `2` false edge, or nil) of `(op x (imm-i k))` that proves 64-bit `x != 0`, restricted
# to immediate bounds lowered directly by x86-64 `cmp r, i32` / `test r, r` and AArch64 `cmp-i`/`cmn-i`/`cbz`/`tbz`.
# For `l.ne`/`l.eq` against 0, matches full-width zero tests; for ordered compares against small signed 32-bit
# immediates, matches exact sign/range proofs (`x > c >= 0`, `x >= c >= 1`, `x < c <= 0`, `x <= c <= -1`, `u(x) > u`,
# `u(x) >= u >= 1`) that both MIR verifiers independently re-verify on the final post-peephole machine stream.
def xa_be_leaf_rw_w2_slot(op, k):
    w = xa_be_leaf_iv_word(k)
    s = head(w)
    u = tail(w)
    i32_p = (al_bool((s >= -2147483648)) and al_bool((s <= 2147483647)))
    if (al_equal(op, "l.ne") and al_num_eq(u, 0)):
        return 1
    elif (al_equal(op, "l.eq") and al_num_eq(u, 0)):
        return 2
    elif (not al_truthy(i32_p)):
        return None
    elif (al_equal(op, "l.gt") and (s >= 0)):
        return 1
    elif (al_equal(op, "l.gt") and (s <= -1)):
        return 2
    elif (al_equal(op, "l.le") and (s >= 0)):
        return 2
    elif (al_equal(op, "l.le") and (s <= -1)):
        return 1
    elif (al_equal(op, "l.ge") and (s >= 1)):
        return 1
    elif (al_equal(op, "l.ge") and (s <= 0)):
        return 2
    elif (al_equal(op, "l.lt") and (s <= 0)):
        return 1
    elif (al_equal(op, "l.lt") and (s >= 1)):
        return 2
    elif al_equal(op, "l.ugt"):
        return 1
    elif al_equal(op, "l.ule"):
        return 2
    elif (al_equal(op, "l.uge") and (u >= 1)):
        return 1
    elif (al_equal(op, "l.ult") and (u >= 1)):
        return 2
    else:
        return None

# Extract `(x-name . nz-slot)` from a 64-bit compare instruction ci against an immediate proving `x != 0`, or nil.
def xa_be_leaf_rw_w2_cmp(ci):
    op = (xa_be_leaf_rw_op(ci) if al_truthy(ci) else "")
    as_ = (xa_air_inst_args(ci) if al_truthy(ci) else None)
    a0 = (head(as_) if pairp(as_) else None)
    a1 = (nth(1, as_) if (pairp(as_) and pairp(tail(as_))) else None)
    if (al_truthy(xa_be_leaf_rw_vname(a0)) and
        pairp(a1) and
        al_eq(head(a1), sym("imm-i")) and
        numberp(nth(1, a1))):
        sl = xa_be_leaf_rw_w2_slot(op, nth(1, a1))
        if al_truthy(sl):
            return cons(xa_be_leaf_rw_vname(a0), sl)
        else:
            return None
    elif (al_truthy(xa_be_leaf_rw_vname(a1)) and
        pairp(a0) and
        al_eq(head(a0), sym("imm-i")) and
        numberp(nth(1, a0))):
        sl = xa_be_leaf_rw_w2_slot(xa_be_leaf_rw_swap_cmp(op), nth(1, a0))
        if al_truthy(sl):
            return cons(xa_be_leaf_rw_vname(a1), sl)
        else:
            return None
    else:
        return None

# W2 witness of divisor dv at block dbn: a surviving nonzero compare (`l.ne`/`l.eq` 0, or ordered nonzero compare
# `l.gt`/`l.le`/`l.ge`/`l.lt`/`l.ugt`/`l.ule`/`l.uge`/`l.ult` against a signed 32-bit immediate) on a word congruent
# to dv itself, or on a word w with `Z(w)` and `dv = (l.sar w' 3)` (w, w' congruent), whose nonzero-edge target has
# that single incoming reference and dominates dbn. Returns `('w2 . sar-p)` or nil.
def xa_be_leaf_rw_w2(ref, an, dbn, dv):
    return xa_be_leaf_rw_w2_ns(ref, an, dbn, dv, ref.get("order"))

def xa_be_leaf_rw_w2_ns(ref, an, dbn, dv, ns):
    if (ns is None):
        return None
    else:
        r = xa_be_leaf_rw_w2_at(ref, an, dbn, dv, head(ns))
        if al_truthy(r):
            return r
        else:
            return xa_be_leaf_rw_w2_ns(ref, an, dbn, dv, tail(ns))

def xa_be_leaf_rw_w2_at(ref, an, dbn, dv, tn):
    b = xa_be_leaf_rw_blk(ref, tn)
    ta = (xa_air_term_args(xa_be_leaf_rb_term(b)) if al_equal(xa_be_leaf_rw_top(b), "br") else None)
    ci = (xa_be_leaf_rw_dinst(ref, xa_be_leaf_rw_vname(head(ta))) if al_truthy(ta) else None)
    cm = xa_be_leaf_rw_w2_cmp(ci)
    x = (head(cm) if al_truthy(cm) else None)
    sl = (tail(cm) if al_truthy(cm) else None)
    nz = (nth(1, nth(sl, ta)) if al_truthy(sl) else None)
    cfg = (None if al_eq(an, sym("fail")) else an.get("cfg"))
    dir_p = (
        (
            (al_equal(x, dv) or al_equal(xa_be_leaf_iv_ckey(cfg, x), xa_be_leaf_iv_ckey(cfg, dv)))
            if al_truthy(cfg)
            else None
        )
        if al_truthy(x)
        else None
    )
    si = (None if al_truthy(dir_p) else xa_be_leaf_rw_dop(ref, dv, "l.sar"))
    sar_p = (
        (
            (
                (
                    (
                        (
                            xa_be_leaf_iv_z(xa_be_leaf_rw_av(an, tn, [sym("var"), x]))
                            if al_equal(xa_be_leaf_iv_ckey(cfg, x), xa_be_leaf_iv_ckey(cfg, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0))))
                            else None
                        )
                        if al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0)))
                        else None
                    )
                    if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(si, 1), 3))
                    else None
                )
                if al_truthy(si)
                else None
            )
            if al_truthy(cfg)
            else None
        )
        if al_truthy(x)
        else None
    )
    if (al_truthy(nz) and
        al_truthy(cfg) and
        (al_truthy(dir_p) or al_truthy(sar_p)) and
        al_truthy(xa_be_leaf_rw_single_entry_p(ref, nz, tn, sl)) and
        al_truthy(xa_be_leaf_iv_bidx(an, nz)) and
        al_truthy(xa_be_leaf_iv_bidx(an, dbn)) and
        al_truthy(xa_be_leaf_iv_dom_p(an.get("idom"), xa_be_leaf_iv_bidx(an, nz), xa_be_leaf_iv_bidx(an, dbn)))):
        return cons(sym("w2"), sar_p)
    else:
        return None

# Index of candidate W2 nonzero-branch witnesses `ckey(x) -> list of (tn nz-bidx x sl)` under analysis an:
# walks `order` in O(V) checking `single-entry-p` (O(1) fast-reject on multi-pred blocks via `pc[nz] == 1`).
def xa_be_leaf_rw_w2_index(ref, an):
    if al_eq(an, sym("fail")):
        return {}
    else:
        return xa_be_leaf_rw_w2i_ns(ref, an, an.get("cfg"), ref.get("order"), {})

def xa_be_leaf_rw_w2i_ns(ref, an, cfg, ns, wm):
    if (ns is None):
        return wm
    else:
        tn = head(ns)
        b = xa_be_leaf_rw_blk(ref, tn)
        ta = (
            xa_air_term_args(xa_be_leaf_rb_term(b))
            if (al_truthy(b) and al_equal(xa_be_leaf_rw_top(b), "br"))
            else None
        )
        ci = (xa_be_leaf_rw_dinst(ref, xa_be_leaf_rw_vname(head(ta))) if al_truthy(ta) else None)
        cm = xa_be_leaf_rw_w2_cmp(ci)
        x = (head(cm) if al_truthy(cm) else None)
        sl = (tail(cm) if al_truthy(cm) else None)
        nz = (nth(1, nth(sl, ta)) if al_truthy(sl) else None)
        nzbi = (
            xa_be_leaf_iv_bidx(an, nz)
            if (al_truthy(nz) and al_truthy(xa_be_leaf_rw_single_entry_p(ref, nz, tn, sl)))
            else None
        )
        if al_truthy(nzbi):
            k = xa_be_leaf_iv_ckey(cfg, x)
            e = [tn, nzbi, x, sl]
            wm1 = map_put(wm, k, cons(e, (wm.get(k) if (k in wm) else None)))
            return xa_be_leaf_rw_w2i_ns(ref, an, cfg, tail(ns), wm1)
        else:
            return xa_be_leaf_rw_w2i_ns(ref, an, cfg, tail(ns), wm)

# Indexed W2 lookup for divisor dv at block dbn via `wm` (walks `idom` in `xa-be-leaf-iv-dom-p` per candidate): returns `('w2 . sar-p)` or nil.
def xa_be_leaf_rw_w2_wm(ref, an, wm, dbn, dv):
    dbi = (None if al_eq(an, sym("fail")) else xa_be_leaf_iv_bidx(an, dbn))
    if (dbi is None):
        return None
    else:
        cfg = an.get("cfg")
        idom = an.get("idom")
        dk = xa_be_leaf_iv_ckey(cfg, dv)
        d_hit = (xa_be_leaf_rw_w2i_hit(an, idom, dbi, wm.get(dk), None) if (dk in wm) else None)
        if al_truthy(d_hit):
            return cons(sym("w2"), None)
        else:
            si = xa_be_leaf_rw_dop(ref, dv, "l.sar")
            v0 = (
                xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0))
                if (al_truthy(si) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(si, 1), 3)))
                else None
            )
            sk = (xa_be_leaf_iv_ckey(cfg, v0) if al_truthy(v0) else None)
            if (al_truthy(sk) and
                (sk in wm) and
                al_truthy(xa_be_leaf_rw_w2i_hit(an, idom, dbi, wm.get(sk), True))):
                return cons(sym("w2"), True)
            else:
                return None

def xa_be_leaf_rw_w2i_hit(an, idom, dbi, es, need_z):
    if (es is None):
        return None
    elif al_truthy((
        lambda e:
            (
                (
                    True
                    if (not al_truthy(need_z))
                    else xa_be_leaf_iv_z(xa_be_leaf_rw_av(an, nth(0, e), [sym("var"), nth(2, e)]))
                )
                if al_truthy(xa_be_leaf_iv_dom_p(idom, nth(1, e), dbi))
                else None
            )
    )(head(es))):
        return nth(0, head(es))
    else:
        return xa_be_leaf_rw_w2i_hit(an, idom, dbi, tail(es), need_z)

# Return the SOLE W2 witness block name `tn` for divisor dv at block dbn via `wm` (walks `idom` per candidate), or nil when 0 or >= 2.
def xa_be_leaf_rw_w2_sole_wm(ref, an, wm, dbn, dv):
    dbi = (None if al_eq(an, sym("fail")) else xa_be_leaf_iv_bidx(an, dbn))
    if (dbi is None):
        return None
    else:
        cfg = an.get("cfg")
        idom = an.get("idom")
        dk = xa_be_leaf_iv_ckey(cfg, dv)
        acc1 = (xa_be_leaf_rw_w2i_collect(an, idom, dbi, wm.get(dk), None, None) if (dk in wm) else None)
        if (pairp(acc1) and pairp(tail(acc1))):
            return None
        else:
            si = xa_be_leaf_rw_dop(ref, dv, "l.sar")
            v0 = (
                xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0))
                if (al_truthy(si) and al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(si, 1), 3)))
                else None
            )
            sk = (xa_be_leaf_iv_ckey(cfg, v0) if al_truthy(v0) else None)
            acc2 = (
                xa_be_leaf_rw_w2i_collect(an, idom, dbi, wm.get(sk), True, acc1)
                if (al_truthy(sk) and (sk in wm))
                else acc1
            )
            if (pairp(acc2) and (tail(acc2) is None)):
                return head(acc2)
            else:
                return None

def xa_be_leaf_rw_w2i_collect(an, idom, dbi, es, need_z, acc):
    if ((es is None) or (pairp(acc) and pairp(tail(acc)))):
        return acc
    elif al_truthy((
        lambda e:
            (
                (
                    (
                        True
                        if (not al_truthy(need_z))
                        else xa_be_leaf_iv_z(xa_be_leaf_rw_av(an, nth(0, e), [sym("var"), nth(2, e)]))
                    )
                    if al_truthy(xa_be_leaf_iv_dom_p(idom, nth(1, e), dbi))
                    else None
                )
                if (not al_truthy(member(nth(0, e), acc)))
                else None
            )
    )(head(es))):
        return xa_be_leaf_rw_w2i_collect(an, idom, dbi, tail(es), need_z, cons(nth(0, head(es)), acc))
    else:
        return xa_be_leaf_rw_w2i_collect(an, idom, dbi, tail(es), need_z, acc)

# Indexed W1/W2 divisor witness derivation using precomputed `wm`.
def xa_be_leaf_rw_div_wit_wm(ref, an, wm, dbn, i):
    op = (xa_be_leaf_rw_op(i) if al_truthy(i) else "")
    if (not (al_truthy(i) and
        al_truthy(xa_be_x64_leaf_in_p(op, ["l.sdiv", "l.srem", "l.udiv", "l.urem"])) and
        al_equal(xa_be_leaf_rw_dty(i), "i64"))):
        return None
    else:
        dvo = xa_be_leaf_rw_arg(i, 1)
        w1 = (
            pairp(dvo) and
            (
                al_eq(head(dvo), sym("imm-i")) and
                (numberp(nth(1, dvo)) and al_bool((not al_num_eq(tail(xa_be_leaf_iv_word(nth(1, dvo))), 0))))
            )
        )
        if al_truthy(w1):
            return cons(sym("w1"), tail(xa_be_leaf_iv_word(nth(1, dvo))))
        elif ((not al_eq(an, sym("fail"))) and al_truthy(xa_be_leaf_rw_vname(dvo))):
            return xa_be_leaf_rw_w2_wm(ref, an, wm, dbn, xa_be_leaf_rw_alias_src(ref, xa_be_leaf_rw_vname(dvo), 8))
        else:
            return None

# Shared W1/W2 divisor witness derivation for a 64-bit integer division instruction `i` in block `dbn` of `ref`:
# returns `('w1 . u)` (u nonzero normalized word), `('w2 . sar-p)`, or nil.
def xa_be_leaf_rw_div_wit(ref, an, dbn, i):
    op = (xa_be_leaf_rw_op(i) if al_truthy(i) else "")
    if (not (al_truthy(i) and
        al_truthy(xa_be_x64_leaf_in_p(op, ["l.sdiv", "l.srem", "l.udiv", "l.urem"])) and
        al_equal(xa_be_leaf_rw_dty(i), "i64"))):
        return None
    else:
        dvo = xa_be_leaf_rw_arg(i, 1)
        w1 = (
            pairp(dvo) and
            (
                al_eq(head(dvo), sym("imm-i")) and
                (numberp(nth(1, dvo)) and al_bool((not al_num_eq(tail(xa_be_leaf_iv_word(nth(1, dvo))), 0))))
            )
        )
        if al_truthy(w1):
            return cons(sym("w1"), tail(xa_be_leaf_iv_word(nth(1, dvo))))
        elif ((not al_eq(an, sym("fail"))) and al_truthy(xa_be_leaf_rw_vname(dvo))):
            return xa_be_leaf_rw_w2(ref, an, dbn, xa_be_leaf_rw_alias_src(ref, xa_be_leaf_rw_vname(dvo), 8))
        else:
            return None

# The divisor value itself through single-source block parameters (a non-entry parameter every incoming reference
# of which passes the same SSA value is that value).
def xa_be_leaf_rw_alias_src(ref, nm, fuel):
    d = xa_be_leaf_rw_def(ref, nm)
    src = (
        xa_be_leaf_rw_single_src(xa_be_leaf_rw_refs_to(ref, head(d)), xa_be_leaf_rw_pidx(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(ref, head(d))), nm, 0), None)
        if (al_truthy(d) and
            al_eq(tail(d), sym("param")) and
            (not al_equal(head(d), head(ref.get("order")))) and
            (fuel > 0))
        else None
    )
    if al_truthy(src):
        return xa_be_leaf_rw_alias_src(ref, src, al_wrap((fuel - 1)))
    else:
        return nm

def xa_be_leaf_rw_single_src(rs, j, acc):
    if (rs is None):
        return acc
    elif al_truthy((
        lambda a:
            ((al_bool((acc is None)) or al_equal(a, acc)) if al_truthy(a) else None)
    )(xa_be_leaf_rw_vname(nth(j, nth(2, head(rs)))))):
        return xa_be_leaf_rw_single_src(tail(rs), j, xa_be_leaf_rw_vname(nth(j, nth(2, head(rs)))))
    else:
        return None

# (R9) Strip every `"u32"` attribute from division dn and attach `(attr nz t)` only with a re-derived full-width
# witness (inherited `"nz"` is never trusted). Records the witness for the MIR verifier: `('w1 . u)` with u the
# normalized nonzero divisor word, or `('w2 . sar-p)`.
def xa_be_leaf_rw_r9(ref, dn):
    ra = xa_be_leaf_rw_an(ref)
    ref1 = head(ra)
    an = tail(ra)
    d = xa_be_leaf_rw_def(ref1, dn)
    i = (tail(d) if (al_truthy(d) and (not al_eq(tail(d), sym("param")))) else None)
    op = (xa_be_leaf_rw_op(i) if al_truthy(i) else "")
    if ((i is None) or
        (not al_truthy(xa_be_x64_leaf_in_p(op, ["l.sdiv", "l.srem", "l.udiv", "l.urem"]))) or
        (not al_equal(xa_be_leaf_rw_dty(i), "i64"))):
        return sym("fail")
    else:
        wit = xa_be_leaf_rw_div_wit(ref1, an, head(d), i)
        as_ = xa_be_leaf_rw_attrs_rm(xa_air_inst_attrs(i), ["u32", "nz"])
        ni = xa_air_mk_inst(
            xa_air_inst_dsts(i),
            xa_air_inst_op(i),
            xa_air_inst_args(i),
            xa_air_inst_facts(i),
            xa_air_inst_src(i),
            (xa_append_fast(as_, [["nz", True]]) if al_truthy(wit) else as_)
        )
        return xa_be_leaf_rw_log(
            map_put(xa_be_leaf_rw_repl_inst(ref1, head(d), i, ni), "nz", map_put(({} if (ref1.get("nz") is None) else ref1.get("nz")), dn, (wit if al_truthy(wit) else sym("none")))),
            [sym("r9"), dn, (head(wit) if al_truthy(wit) else sym("none"))]
        )

# Split instruction list `is` at target instruction `ins`: returns `(pre . post)` with `(car post) == ins`, or nil.
def xa_be_leaf_rw_r9g_split(is_, ins, pre):
    if (is_ is None):
        return None
    elif al_eq(head(is_), ins):
        return cons(reverse(pre), is_)
    else:
        return xa_be_leaf_rw_r9g_split(tail(is_), ins, cons(head(is_), pre))

# True when every instruction in `pre` is replayable in PRE under `ref` and `an` (PRE_OPS, `bigs`, or witnessed division).
def xa_be_leaf_rw_r9g_pre_ok_p(ref, an, dbn, pre):
    if (pre is None):
        return True
    elif (al_truthy(xa_be_leaf_rw_pre_inst_p(head(pre))) or
        al_truthy(xa_be_leaf_rw_pre_big_p(ref, head(pre))) or
        al_truthy(xa_be_leaf_rw_pre_ro_p(ref, head(pre))) or
        al_truthy(xa_be_leaf_rw_pre_mem_p(ref, an, dbn, head(pre))) or
        ((not al_eq(an, sym("fail"))) and
            (not (xa_be_leaf_rw_div_wit(ref, an, dbn, head(pre)) is None)))):
        return xa_be_leaf_rw_r9g_pre_ok_p(ref, an, dbn, tail(pre))
    else:
        return None

# True when a `('w2 . t)` witness on `dv = (l.sar w 3)` either comes from a loop-header parameter (where MIR `zwalk`
# fails closed on revisited loop labels) OR its `l.sar` is defined in a block NOT dominated by the W2 branch (so the
# `sar` is hoisted above the zero-test and MIR `wwalk` walks past the test on the shifted register).
def xa_be_leaf_rw_r9g_sar_loop_p(ref, an, dbn, dv):
    dv0 = xa_be_leaf_rw_alias_src(ref, dv, 8)
    sd = xa_be_leaf_rw_def(ref, dv0)
    si = (tail(sd) if (al_truthy(sd) and (not al_eq(tail(sd), sym("param")))) else None)
    w = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0))
        if (al_truthy(si) and
            al_equal(xa_be_leaf_rw_op(si), "l.sar") and
            al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(si, 1), 3)))
        else None
    )
    cfg = (an.get("cfg") if (al_truthy(w) and (not al_eq(an, sym("fail")))) else None)
    k = (xa_be_leaf_iv_ckey(cfg, w) if al_truthy(cfg) else None)
    d = (xa_be_leaf_rw_def(ref, k) if al_truthy(k) else None)
    bi = (xa_be_leaf_iv_bidx(an, head(d)) if (al_truthy(d) and al_eq(tail(d), sym("param"))) else None)
    sbi = (xa_be_leaf_iv_bidx(an, head(sd)) if (al_truthy(cfg) and al_truthy(sd)) else None)
    w2_ok = (xa_be_leaf_rw_r9g_w2_doms_sar_p(ref, an, sbi, dbn, dv0) if al_truthy(sbi) else None)
    return al_or(
        (al_bool((bi in an.get("loops"))) if al_truthy(bi) else None),
        lambda: al_bool((not al_truthy(w2_ok)))
    )

def xa_be_leaf_rw_r9g_w2_doms_sar_p(ref, an, sbi, dbn, dv0):
    return xa_be_leaf_rw_r9g_w2ds_ns(ref, an, sbi, dbn, dv0, ref.get("order"))

def xa_be_leaf_rw_r9g_w2ds_ns(ref, an, sbi, dbn, dv0, ns):
    if (ns is None):
        return None
    else:
        tn = head(ns)
        m = xa_be_leaf_rw_w2_at(ref, an, dbn, dv0, tn)
        tbi = (xa_be_leaf_iv_bidx(an, tn) if al_truthy(m) else None)
        if (al_truthy(m) and al_truthy(tbi) and al_truthy(xa_be_leaf_iv_dom_p(an.get("idom"), tbi, sbi))):
            return True
        else:
            return xa_be_leaf_rw_r9g_w2ds_ns(ref, an, sbi, dbn, dv0, tail(ns))

# Split block `sbn` at `(pre . post)` into `(br (l.ne dv 0) ok bail)` and log `'R9g` with effect marker `ek`.
def xa_be_leaf_rw_r9g_emit(ref, sbn, b, pre, post, dv, dn, ek):
    fr = xa_be_leaf_rw_freshes(ref, [(dn + "_r9gc"), (dn + "_r9go"), (dn + "_r9gb")], None)
    cn = nth(0, head(fr))
    okn = nth(1, head(fr))
    bln = nth(2, head(fr))
    ci = xa_be_leaf_rw_mk(cn, "b1", "l.ne", [[sym("var"), dv], [sym("imm-i"), 0]])
    r1 = xa_be_leaf_rw_put_blk(
        tail(fr),
        xa_be_leaf_rb_mk(
            sbn,
            xa_be_leaf_rb_params(b),
            xa_append_fast(pre, [ci]),
            xa_air_mk_term(
                "br",
                [[sym("var"), cn], [sym("blk-ref"), okn, None], [sym("blk-ref"), bln, None]],
                None,
                None
            ),
            xa_be_leaf_rb_attrs(b)
        )
    )
    r2 = xa_be_leaf_rw_put_blk(r1, xa_be_leaf_rb_mk(okn, None, post, xa_be_leaf_rb_term(b), None))
    r3 = xa_be_leaf_rw_put_blk(r2, xa_be_leaf_rb_mk(bln, None, None, xa_be_leaf_rw_bail_term(), ["cold"]))
    r4 = xa_be_leaf_rw_excl_split(
        map_put(r3, "order", xa_be_leaf_rw_splice(r3.get("order"), sbn, [sbn, okn, bln])),
        sbn,
        okn
    )
    return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r4, [sym("r9g"), sbn, okn, bln, ek]))

# True when every instruction in `is` is pure (zero effect entries in `em`).
def xa_be_leaf_rw_r9g_no_eff_p(is_):
    if (is_ is None):
        return True
    elif al_truthy(xa_be_leaf_rw_effect_op_p(xa_be_leaf_rw_op(head(is_)))):
        return None
    else:
        return xa_be_leaf_rw_r9g_no_eff_p(tail(is_))

# (R9g) Guarded division W2 injection at `touched-effect == false` for 64-bit `l.sdiv`/`l.srem`/`l.udiv`/`l.urem` `dn`
# whose variable divisor `dv` has no W1/W2 witness (or a loop-header / hoisted-sar `('w2 . t)` witness whose MIR
# `wwalk`/`zwalk` fails closed): splits `dbn` right before `dn` when `dbn` is untouched, OR splits `dv`'s strictly
# dominating untouched definition block right after `dv` (hoisting the 1-cycle zero-test out of loops into PRE).
def xa_be_leaf_rw_r9g(ref, dn):
    ra = xa_be_leaf_rw_an(ref)
    ref1 = head(ra)
    an = tail(ra)
    d = xa_be_leaf_rw_def(ref1, dn)
    dbn = (head(d) if (al_truthy(d) and (not al_eq(tail(d), sym("param")))) else None)
    ins = (tail(d) if al_truthy(dbn) else None)
    op = (xa_be_leaf_rw_op(ins) if al_truthy(ins) else "")
    dv = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))
        if (al_truthy(ins) and
            al_truthy(xa_be_x64_leaf_in_p(op, ["l.sdiv", "l.srem", "l.udiv", "l.urem"])) and
            al_equal(xa_be_leaf_rw_dty(ins), "i64"))
        else None
    )
    wit = (xa_be_leaf_rw_div_wit(ref1, an, dbn, ins) if al_truthy(dv) else None)
    need = (
        (
            True
            if (wit is None)
            else (
                (xa_be_leaf_rw_r9g_sar_loop_p(ref1, an, dbn, dv) if al_truthy(tail(wit)) else None)
                if al_eq(head(wit), sym("w2"))
                else None
            )
        )
        if al_truthy(dv)
        else None
    )
    b = (xa_be_leaf_rw_blk(ref1, dbn) if al_truthy(need) else None)
    sp = (xa_be_leaf_rw_r9g_split(xa_be_leaf_rb_insts(b), ins, None) if al_truthy(b) else None)
    tch = (xa_be_leaf_rw_touched(ref1) if al_truthy(sp) else None)
    if (sp is None):
        return sym("fail")
    elif ((not (dbn in tch)) and al_truthy(xa_be_leaf_rw_r9g_pre_ok_p(ref1, an, dbn, head(sp)))):
        return xa_be_leaf_rw_r9g_emit(ref1, dbn, b, head(sp), tail(sp), dv, dn, dn)
    else:
        vd = xa_be_leaf_rw_def(ref1, dv)
        vbn = (head(vd) if pairp(vd) else None)
        dbi = xa_be_leaf_iv_bidx(an, dbn)
        vbi = (xa_be_leaf_iv_bidx(an, vbn) if al_truthy(vbn) else None)
        vb = (
            xa_be_leaf_rw_blk(ref1, vbn)
            if (al_truthy(vbn) and
                (not al_equal(vbn, dbn)) and
                (not (vbn in tch)) and
                al_truthy(dbi) and
                al_truthy(vbi) and
                al_truthy(xa_be_leaf_iv_dom_p(an.get("idom"), vbi, dbi)))
            else None
        )
        vsp = (None if (vb is None) else (cons(None, xa_be_leaf_rb_insts(vb)) if al_eq(tail(vd), sym("param")) else (
            lambda s0:
                (cons(xa_append_fast(head(s0), [head(tail(s0))]), tail(tail(s0))) if al_truthy(s0) else None)
        )(xa_be_leaf_rw_r9g_split(xa_be_leaf_rb_insts(vb), tail(vd), None))))
        if (al_truthy(vsp) and
            al_truthy(xa_be_leaf_rw_r9g_pre_ok_p(ref1, an, vbn, head(vsp))) and
            al_truthy(xa_be_leaf_rw_r9g_no_eff_p(head(vsp)))):
            return xa_be_leaf_rw_r9g_emit(ref1, vbn, vb, head(vsp), tail(vsp), dv, dn, sym("after-pure"))
        else:
            return sym("fail")

# (R15) Fuse the raw 0/1 selects R7b leaves for a let-bound compound bool phi. Every form is exact on `i64` / `b1`
# values (no analysis needed): `nm = (l.select c (i 1) (i 0))` becomes `(l.zext (type i64) c)`; a range pair
# `nm = (l.select c1 y (i 0))` with y the single-use 0/1 of c2 and `{c1, c2} = {x >= lo, x <= hi}` (signed, lo <= hi)
# becomes `(l.zext (type i64) (l.ule (l.sub x lo) (hi - lo)))` (the signed interval maps onto [0, hi - lo] under the
# wrapping subtraction); and `nm = (l.select (l.eq t (i 0)) a b)` with t the single-use 0/1 of c (and the test read
# once) becomes `(l.select c b a)` (ne keeps the arm order). Returns the new ref (analysis dirtied, names from `xa-be-leaf-rw-fresh`) or 'fail.
def xa_be_leaf_rw_r15(ref, nm):
    d = xa_be_leaf_rw_def(ref, nm)
    ins = (tail(d) if (pairp(d) and (not al_eq(tail(d), sym("param")))) else None)
    sel = (
        (
            al_equal(xa_be_leaf_rw_op(ins), "l.select") and
            al_bool(al_num_eq(xa_list_len(xa_air_inst_args(ins)), 3))
        )
        if al_truthy(ins)
        else None
    )
    c = (xa_be_leaf_rw_r15_b1(ref, xa_be_leaf_rw_arg(ins, 0)) if al_truthy(sel) else None)
    if (c is None):
        return sym("fail")
    elif al_truthy(xa_be_leaf_rw_r15_eqz(ref, c)):
        return xa_be_leaf_rw_r15_swap(ref, head(d), ins, nm, xa_be_leaf_rw_r15_eqz(ref, c))
    elif (not al_equal(xa_be_leaf_rw_dty(ins), "i64")):
        return sym("fail")
    elif (al_truthy(xa_be_leaf_rw_r15_imm_eq(xa_be_leaf_rw_arg(ins, 1), 1)) and
        al_truthy(xa_be_leaf_rw_r15_imm_eq(xa_be_leaf_rw_arg(ins, 2), 0))):
        return xa_be_leaf_rw_r15_set(ref, head(d), ins, nm, None, c)
    elif al_truthy(xa_be_leaf_rw_r15_imm_eq(xa_be_leaf_rw_arg(ins, 2), 0)):
        return xa_be_leaf_rw_r15_range(ref, head(d), ins, nm, c)
    else:
        return sym("fail")

# The `b1` variable name of operand o, else nil.
def xa_be_leaf_rw_r15_b1(ref, o):
    v = xa_be_leaf_rw_vname(o)
    if (al_truthy(v) and al_equal(xa_be_leaf_rw_ty(ref, v), "b1")):
        return v
    else:
        return None

# The `b1` c when `i64` t is `(l.zext (type i64) c)` or `(l.select c (i 1) (i 0))`, else nil.
def xa_be_leaf_rw_r15_01(ref, t):
    i = (xa_be_leaf_rw_dinst(ref, t) if al_truthy(t) else None)
    if ((i is None) or (not al_equal(xa_be_leaf_rw_dty(i), "i64"))):
        return None
    elif (al_equal(xa_be_leaf_rw_op(i), "l.zext") and al_truthy(xa_be_leaf_rw_r15_zext_b1(ref, i))):
        return xa_be_leaf_rw_r15_zext_b1(ref, i)
    elif (al_equal(xa_be_leaf_rw_op(i), "l.select") and
        al_num_eq(xa_list_len(xa_air_inst_args(i)), 3) and
        al_truthy(xa_be_leaf_rw_r15_imm_eq(xa_be_leaf_rw_arg(i, 1), 1)) and
        al_truthy(xa_be_leaf_rw_r15_imm_eq(xa_be_leaf_rw_arg(i, 2), 0))):
        return xa_be_leaf_rw_r15_b1(ref, xa_be_leaf_rw_arg(i, 0))
    elif al_truthy(t):
        return None
    else:
        return None

# The `b1` source of `(l.zext (type i64) c)` instruction i, else nil.
def xa_be_leaf_rw_r15_zext_b1(ref, i):
    as_ = xa_air_inst_args(i)
    if (al_num_eq(xa_list_len(as_), 2) and
        pairp(head(as_)) and
        al_eq(head(head(as_)), sym("imm-type")) and
        al_equal(str(nth(1, head(as_))), "i64")):
        return xa_be_leaf_rw_r15_b1(ref, nth(1, as_))
    else:
        return None

# `(c . eq-p)` when `b1` e is `(l.eq t (i 0))` / `(l.ne t (i 0))` (either order) with t the 0/1 of c, e and t each
# read once (so the test and the 0/1 both die once the select reads c), else nil.
def xa_be_leaf_rw_r15_eqz(ref, e):
    i = xa_be_leaf_rw_dinst(ref, e)
    op = (xa_be_leaf_rw_op(i) if al_truthy(i) else "")
    ok = (
        (
            (al_equal(op, "l.eq") or al_equal(op, "l.ne")) and
            al_bool(al_num_eq(xa_list_len(xa_air_inst_args(i)), 2))
        )
        if al_truthy(i)
        else None
    )
    a0 = (xa_be_leaf_rw_arg(i, 0) if al_truthy(ok) else None)
    a1 = (xa_be_leaf_rw_arg(i, 1) if al_truthy(ok) else None)
    t0 = (None if (not al_truthy(ok)) else (xa_be_leaf_rw_vname(a0) if al_truthy(xa_be_leaf_rw_r15_imm_eq(a1, 0)) else (xa_be_leaf_rw_vname(a1) if al_truthy(xa_be_leaf_rw_r15_imm_eq(a0, 0)) else None)))
    c = (
        xa_be_leaf_rw_r15_01(ref, t0)
        if (al_truthy(t0) and
            al_num_eq(xa_be_leaf_rw_nuses(ref, e), 1) and
            al_num_eq(xa_be_leaf_rw_nuses(ref, t0), 1))
        else None
    )
    if al_truthy(c):
        return cons(c, al_equal(op, "l.eq"))
    else:
        return None

# True when operand o is an immediate whose signed 64-bit word is k.
def xa_be_leaf_rw_r15_imm_eq(o, k):
    w = xa_be_leaf_rw_imm_s(o)
    return (al_bool(al_num_eq(w, k)) if al_truthy(w) else None)

# Replace the select ins (nm, block bn) by `(l.select c b a)` for an eq test, `(l.select c a b)` for ne.
def xa_be_leaf_rw_r15_swap(ref, bn, ins, nm, ce):
    a = xa_be_leaf_rw_arg(ins, 1)
    b = xa_be_leaf_rw_arg(ins, 2)
    return xa_be_leaf_rw_dirty(
        xa_be_leaf_rw_log(
            xa_be_leaf_rw_repl_inst(
                ref,
                bn,
                ins,
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    "l.select",
                    [[sym("var"), head(ce)], (b if al_truthy(tail(ce)) else a), (a if al_truthy(tail(ce)) else b)],
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                )
            ),
            [sym("r15"), bn, nm]
        )
    )

# Replace ins (nm, block bn) by `[pre...] nm = (l.zext (type i64) c)`.
def xa_be_leaf_rw_r15_set(ref, bn, ins, nm, pre, c):
    return xa_be_leaf_rw_dirty(
        xa_be_leaf_rw_log(
            xa_be_leaf_rw_repl_inst_many(
                ref,
                bn,
                ins,
                xa_append_fast(
                    pre,
                    [
                        xa_air_mk_inst(
                            xa_air_inst_dsts(ins),
                            "l.zext",
                            [[sym("imm-type"), "i64"], [sym("var"), c]],
                            None,
                            xa_air_inst_src(ins),
                            None
                        )
                    ]
                )
            ),
            [sym("r15"), bn, nm]
        )
    )

# Range pair: nm = (l.select c1 y (i 0)) with y single-use and the 0/1 of c2, c1 and c2 a lower and an upper signed
# bound on the same `i64` x with lo <= hi; unless lo is 0, c1 or c2 must be single-use, so the fold never grows the
# clone (the two-instruction `l.sub` / `l.ule` replaces y and a dying compare).
def xa_be_leaf_rw_r15_range(ref, bn, ins, nm, c1):
    y = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))
    c2 = (
        xa_be_leaf_rw_r15_01(ref, y)
        if (al_truthy(y) and al_num_eq(xa_be_leaf_rw_nuses(ref, y), 1))
        else None
    )
    b1 = (xa_be_leaf_rw_r15_bound(ref, c1) if al_truthy(c2) else None)
    b2 = (xa_be_leaf_rw_r15_bound(ref, c2) if al_truthy(c2) else None)
    lo = (None if ((b1 is None) or (b2 is None)) else (nth(2, b1) if (al_eq(nth(1, b1), sym("lo")) and al_eq(nth(1, b2), sym("hi"))) else (nth(2, b2) if (al_eq(nth(1, b1), sym("hi")) and al_eq(nth(1, b2), sym("lo"))) else None)))
    hi = (None if (lo is None) else (nth(2, b1) if al_eq(nth(1, b1), sym("hi")) else nth(2, b2)))
    if ((lo is None) or
        (not al_equal(head(b1), head(b2))) or
        (lo > hi) or
        (not (al_num_eq(lo, 0) or
            al_num_eq(xa_be_leaf_rw_nuses(ref, c1), 1) or
            al_num_eq(xa_be_leaf_rw_nuses(ref, c2), 1)))):
        return sym("fail")
    else:
        r = xa_be_leaf_rw_chk_insts(ref, nm, [sym("var"), head(b1)], lo, hi)
        is_ = xa_be_leaf_rw_r15_norm(nth(1, r), None)
        return xa_be_leaf_rw_r15_set(nth(0, r), bn, ins, nm, is_, nth(2, r))

# Word-normalize the immediates of the range-check instructions is (`xa-be-leaf-iv-word`).
def xa_be_leaf_rw_r15_norm(is_, acc):
    if (is_ is None):
        return reverse(acc)
    else:
        i = head(is_)
        return xa_be_leaf_rw_r15_norm(tail(is_), cons(
            xa_air_mk_inst(
                xa_air_inst_dsts(i),
                xa_air_inst_op(i),
                xa_be_leaf_rw_r15_wargs(xa_air_inst_args(i), None),
                None,
                None,
                None
            ),
            acc
        ))

def xa_be_leaf_rw_r15_wargs(as_, acc):
    if (as_ is None):
        return reverse(acc)
    elif (pairp(head(as_)) and al_eq(head(head(as_)), sym("imm-i"))):
        return xa_be_leaf_rw_r15_wargs(tail(as_), cons([sym("imm-i"), head(xa_be_leaf_iv_word(nth(1, head(as_))))], acc))
    else:
        return xa_be_leaf_rw_r15_wargs(tail(as_), cons(head(as_), acc))

# `(x side k)` for a `b1` signed bound c on `i64` variable x: side 'lo for `x >= k` (`x > k - 1`, `k <= x`, ...), 'hi
# for `x <= k`, with k the bound's signed word (an exclusive bound at the end of the signed range fails), else nil.
def xa_be_leaf_rw_r15_bound(ref, c):
    i = xa_be_leaf_rw_dinst(ref, c)
    op = (xa_be_leaf_rw_op(i) if al_truthy(i) else "")
    ok = (
        (
            al_bool(al_num_eq(xa_list_len(xa_air_inst_args(i)), 2)) and
            al_equal(xa_be_leaf_rw_dty(i), "b1")
        )
        if al_truthy(i)
        else None
    )
    a0 = (xa_be_leaf_rw_arg(i, 0) if al_truthy(ok) else None)
    a1 = (xa_be_leaf_rw_arg(i, 1) if al_truthy(ok) else None)
    xv = (None if (not al_truthy(ok)) else (xa_be_leaf_rw_vname(a0) if (al_truthy(xa_be_leaf_rw_imm_s(a1)) and al_truthy(xa_be_leaf_rw_vname(a0))) else (xa_be_leaf_rw_vname(a1) if (al_truthy(xa_be_leaf_rw_imm_s(a0)) and al_truthy(xa_be_leaf_rw_vname(a1))) else None)))
    left = (
        (al_equal(xa_be_leaf_rw_vname(a0), xv) if al_truthy(xa_be_leaf_rw_vname(a0)) else None)
        if al_truthy(xv)
        else None
    )
    k = (
        (xa_be_leaf_rw_imm_s(a1) if al_truthy(left) else xa_be_leaf_rw_imm_s(a0))
        if al_truthy(xv)
        else None
    )
    sop = ("" if (xv is None) else (op if al_truthy(left) else ("l.le" if al_equal(op, "l.ge") else ("l.ge" if al_equal(op, "l.le") else ("l.lt" if al_equal(op, "l.gt") else ("l.gt" if al_equal(op, "l.lt") else ""))))))
    if ((xv is None) or (not al_equal(xa_be_leaf_rw_ty(ref, xv), "i64"))):
        return None
    elif al_equal(sop, "l.ge"):
        return [xv, sym("lo"), k]
    elif al_equal(sop, "l.le"):
        return [xv, sym("hi"), k]
    elif (al_equal(sop, "l.gt") and (k < xa_be_leaf_iv_smax())):
        return [xv, sym("lo"), (k + 1)]
    elif (al_equal(sop, "l.lt") and (k > (0 - xa_be_leaf_iv_smax() - 1))):
        return [xv, sym("hi"), (k - 1)]
    else:
        return None

# (R16) A tagged word `(= (w i64) (l.val.bits y))` of a fix.word `(l.fix.word x)` becomes x itself when x's low 3
# bits are structurally zero (`xa-be-leaf-rw-r14-zs-p`): the fix.word's bits are then x on every reading. y may also be
# the parameter of a block with exactly one incoming edge that passes such a fix.word (that edge's source dominates
# the block, so x dominates w). Exact; removes the word reads R6 leaves on read-result returns so R12 can cancel them.
def xa_be_leaf_rw_r16(ref, w):
    x = xa_be_leaf_rw_r16_x(ref, w)
    if al_truthy(x):
        return xa_be_leaf_rw_dirty(
            xa_be_leaf_rw_log(
                xa_be_leaf_rw_del_def(xa_be_leaf_rw_subst(ref, w, [sym("var"), x]), w, sym("r16")),
                [sym("r16"), w]
            )
        )
    else:
        return sym("fail")

# The structurally `Z` fix.word operand x that R16 substitutes for word w, else nil (also the R16 candidate filter).
def xa_be_leaf_rw_r16_x(ref, w):
    i = xa_be_leaf_rw_dop(ref, w, "l.val.bits")
    wd = xa_be_leaf_rw_def(ref, w)
    wbn = (head(wd) if pairp(wd) else None)
    x = (
        xa_be_leaf_rw_r16_src(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i, 0)), wbn)
        if (al_truthy(i) and
            al_truthy(wbn) and
            al_num_eq(xa_list_len(xa_air_inst_args(i)), 1) and
            al_equal(xa_be_leaf_rw_dty(i), "i64"))
        else None
    )
    if (al_truthy(x) and
        al_truthy(xa_be_leaf_rw_r14_zs_p(ref, x)) and
        al_truthy(xa_be_leaf_rw_r16_ret_p(ref, w, wbn, xa_be_leaf_rw_sites(ref, w)))):
        return x
    else:
        return None

# True when w's only read is one `(l.sar|l.shr w (i 3))` in w's block wbn whose only read is wbn's `ret` (an R6
# return conversion).
def xa_be_leaf_rw_r16_ret_p(ref, w, wbn, ss):
    s = (
        head(ss)
        if (pairp(ss) and
            (tail(ss) is None) and
            al_eq(nth(1, head(ss)), sym("inst")) and
            al_equal(nth(0, head(ss)), wbn))
        else None
    )
    t1 = (xa_be_leaf_rw_d0(nth(2, s)) if al_truthy(s) else None)
    s2 = (
        xa_be_leaf_rw_sites(ref, t1)
        if (al_truthy(t1) and al_truthy(xa_be_leaf_rw_sar_a_uses_p(ss, w, 3, None)))
        else None
    )
    return (
        pairp(s2) and
        (
            al_bool((tail(s2) is None)) and
            (
                al_eq(nth(1, head(s2)), sym("term")) and
                (al_equal(nth(0, head(s2)), wbn) and al_equal(str(xa_air_term_op(nth(2, head(s2)))), "ret"))
            )
        )
    )

# The fix.word operand x of y, else nil. y is w's only use and either the fix.word itself, defined in w's block wbn or
# in wbn's single predecessor, or wbn's parameter fed by the single incoming edge with a fix.word defined in that
# edge's source; the fix.word has no other use. So the word dies with the rewrite and no raw value is stretched past
# wbn and its predecessor.
def xa_be_leaf_rw_r16_src(ref, y, wbn):
    d = (xa_be_leaf_rw_def(ref, y) if al_truthy(y) else None)
    rs = (None if al_equal(wbn, head(ref.get("order"))) else xa_be_leaf_rw_refs_to(ref, wbn))
    pb = (
        nth(0, head(rs))
        if (pairp(rs) and (tail(rs) is None) and (not al_equal(nth(0, head(rs)), wbn)))
        else None
    )
    j = (
        xa_be_leaf_rw_pidx(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(ref, wbn)), y, 0)
        if (al_truthy(pb) and pairp(d) and al_eq(tail(d), sym("param")) and al_equal(head(d), wbn))
        else None
    )
    z = (xa_be_leaf_rw_vname(nth(j, nth(2, head(rs)))) if al_truthy(j) else (y if (pairp(d) and (not al_eq(tail(d), sym("param")))) else None))
    zd = (xa_be_leaf_rw_def(ref, z) if al_truthy(z) else None)
    if (pairp(zd) and
        al_num_eq(xa_be_leaf_rw_nuses(ref, y), 1) and
        al_num_eq(xa_be_leaf_rw_nuses(ref, z), 1) and
        al_truthy((
            al_equal(head(zd), pb)
            if al_truthy(j)
            else (True if al_equal(head(zd), wbn) else (al_equal(head(zd), pb) if al_truthy(pb) else None))
        ))):
        return xa_be_leaf_rw_r14_fixw(ref, z)
    else:
        return None

# Match `(call.rt (sym rt_b_{u8,i32,i64,f64}_vec_make) k-op init-op)` for destination `dn`, `1 <= k*eb <= 2048` cumulative.
def xa_be_leaf_rw_r5a_ta(ref, ns, is_, acc):
    if pairp(is_):
        i = head(is_)
        return xa_be_leaf_rw_r5a_ta(ref, ns, tail(is_), (
            al_wrap((acc + xa_be_leaf_align16(nth(1, xa_be_leaf_rw_arg(i, 0)))))
            if (al_equal(xa_be_leaf_rw_op(i), "l.alloca") and
                pairp(xa_air_inst_args(i)) and
                al_eq(head(xa_be_leaf_rw_arg(i, 0)), sym("imm-i")))
            else acc
        ))
    elif (ns is None):
        return acc
    else:
        return xa_be_leaf_rw_r5a_ta(ref, tail(ns), xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref, head(ns))), acc)

def xa_be_leaf_rw_r5a_const(ref, o):
    hi = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(o), "h.const")
    a0 = (
        xa_be_leaf_rw_arg(hi, 0)
        if (al_truthy(hi) and al_equal(xa_be_leaf_rw_dty(hi), "val"))
        else None
    )
    if (pairp(a0) and
        al_eq(head(a0), sym("imm-i")) and
        numberp(nth(1, a0)) and
        (not f64p(nth(1, a0))) and
        al_truthy(xa_be_leaf_iv_fix_p(nth(1, a0)))):
        return nth(1, a0)
    else:
        return None

# Constant initial fill bits for `rt_b_f64_vec_make`: accepts an exact IEEE-754 integer `h.const (i n)` (`|n| <= 2^53`,
# identical under all 4 rounding modes with zero `FE_INEXACT`; generic `>=`/`<=` safely declines BigInts) or a static `f64`.
def xa_be_leaf_rw_r5a_f64_init(ref, o):
    hi = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(o), "h.const")
    a0 = (
        xa_be_leaf_rw_arg(hi, 0)
        if (al_truthy(hi) and al_equal(xa_be_leaf_rw_dty(hi), "val"))
        else None
    )
    f64s = ref.get("f64s")
    if (pairp(a0) and
        al_eq(head(a0), sym("imm-i")) and
        numberp(nth(1, a0)) and
        (not f64p(nth(1, a0))) and
        (nth(1, a0) >= -9007199254740992) and
        (nth(1, a0) <= 9007199254740992)):
        return xa_be_a64_f64_to_bits(f64(nth(1, a0)))
    elif (mapp(f64s) and pairp(a0) and al_eq(head(a0), sym("imm-data")) and (str(nth(1, a0)) in f64s)):
        return xa_be_a64_f64_to_bits(f64s.get(str(nth(1, a0))))
    else:
        return None

def xa_be_leaf_rw_r5a_make_info(ref, dn):
    d = xa_be_leaf_rw_def(ref, dn)
    abn = (head(d) if (al_truthy(d) and (not al_eq(tail(d), sym("param")))) else None)
    ci = (tail(d) if al_truthy(abn) else None)
    rs = (xa_be_leaf_rw_rt_sym(ci) if al_truthy(ci) else "")
    spec = (["i8", 1, "rt_fbip_u8_vec_set", "rt_b_u8_vec_set", "rt_b_u8_vec_ref", "rt_b_u8_vec_len", 248] if al_equal(rs, "rt_b_u8_vec_make") else (["i32", 4, "rt_fbip_i32_vec_set", "rt_b_i32_vec_set", "rt_b_i32_vec_ref", "rt_b_i32_vec_len", 184] if al_equal(rs, "rt_b_i32_vec_make") else (["i64", 8, "rt_fbip_i64_vec_set", "rt_b_i64_vec_set", "rt_b_i64_vec_ref", "rt_b_i64_vec_len", 136] if al_equal(rs, "rt_b_i64_vec_make") else (["f64", 8, "rt_fbip_f64_vec_set", "rt_b_f64_vec_set", "rt_b_f64_vec_ref", "rt_b_f64_vec_len", 56] if al_equal(rs, "rt_b_f64_vec_make") else None))))
    f64_p = (al_equal(nth(0, spec), "f64") if al_truthy(spec) else None)
    k = (
        xa_be_leaf_rw_r5a_const(ref, xa_be_leaf_rw_arg(ci, 1))
        if (al_truthy(spec) and al_num_eq(xa_list_len(xa_air_inst_args(ci)), 3))
        else None
    )
    init = (
        (
            xa_be_leaf_rw_r5a_f64_init(ref, xa_be_leaf_rw_arg(ci, 2))
            if al_truthy(f64_p)
            else xa_be_leaf_rw_r5a_const(ref, xa_be_leaf_rw_arg(ci, 2))
        )
        if al_truthy(k)
        else None
    )
    eb = (nth(1, spec) if al_truthy(spec) else 0)
    k_ok = (
        (
            numberp(k) and
            (al_bool((not f64p(k))) and (al_bool((k >= 1)) and al_bool((k <= al_wrap((2048 // eb))))))
        )
        if al_truthy(spec)
        else None
    )
    raw_b = (al_wrap((k * eb)) if al_truthy(k_ok) else 0)
    al_b = (xa_be_leaf_align16(raw_b) if (raw_b > 0) else 0)
    init_ok = (
        (True if al_truthy(f64_p) else ((al_bool((init >= 0)) and al_bool((init <= 255))) if al_num_eq(eb, 1) else ((al_bool((init >= -2147483648)) and al_bool((init <= 2147483647))) if al_num_eq(eb, 4) else True)))
        if (not (init is None))
        else None
    )
    if (al_truthy(k_ok) and
        al_truthy(init_ok) and
        (raw_b <= 2048) and
        (al_wrap((xa_be_leaf_rw_r5a_ta(ref, ref.get("order"), None, 0) + al_b)) <= 2048)):
        return [abn, ci, nth(0, spec), eb, k, init, al_b, spec]
    else:
        return None

# Greatest-fixpoint closed SSA value network `vset` from `dn`.
def xa_be_leaf_rw_r5a_edge_p(rs, j, vset, all_p):
    if (rs is None):
        return all_p
    else:
        vn = xa_be_leaf_rw_vname(nth(j, nth(2, head(rs))))
        in_ = (al_bool((vn in vset)) if al_truthy(vn) else None)
        if (al_truthy(all_p) and (not al_truthy(in_))):
            return None
        elif ((not al_truthy(all_p)) and al_truthy(in_)):
            return True
        else:
            return xa_be_leaf_rw_r5a_edge_p(tail(rs), j, vset, all_p)

# Extra `u8-vec` multi-byte word setter/getter symbols admitted on stack-scratch `u8-vec` allocations.
def xa_be_leaf_rw_r5a_u8_set_p(rs):
    return (
        al_equal(rs, "rt_fbip_u8_vec_set_u16") or
        (
            al_equal(rs, "rt_b_u8_vec_set_u16") or
            (
                al_equal(rs, "rt_fbip_u8_vec_set_u32") or
                (
                    al_equal(rs, "rt_b_u8_vec_set_u32") or
                    (al_equal(rs, "rt_fbip_u8_vec_set_u56") or al_equal(rs, "rt_b_u8_vec_set_u56"))
                )
            )
        )
    )

def xa_be_leaf_rw_r5a_u8_get_p(rs):
    return (
        al_equal(rs, "rt_b_u8_vec_u16_at") or
        (al_equal(rs, "rt_b_u8_vec_u32_at") or al_equal(rs, "rt_b_u8_vec_u56_at"))
    )

# Byte width of an element or multi-byte `u8-vec` load/store type `ty` against `spec`, or `0` when disallowed.
def xa_be_leaf_rw_r5a_mem_w(spec, ty):
    if al_equal(ty, nth(0, spec)):
        return nth(1, spec)
    elif (al_num_eq(nth(1, spec), 1) and al_equal(nth(0, spec), "i8")):
        if al_equal(ty, "i16"):
            return 2
        elif al_equal(ty, "i32"):
            return 4
        elif al_equal(ty, "i64"):
            return 8
        else:
            return 0
    else:
        return 0

def xa_be_leaf_rw_r5a_grow(ref, spec, ns, ps, j, rs, b, is_, vset, chg):
    if pairp(ps):
        pn = head(head(ps))
        hit = (
            (
                (
                    xa_be_leaf_rw_r5a_edge_p(rs, j, vset, None)
                    if al_equal(str(xa_air_v_param_type(head(ps))), "val")
                    else None
                )
                if pairp(rs)
                else None
            )
            if (not (pn in vset))
            else None
        )
        return xa_be_leaf_rw_r5a_grow(ref, spec, ns, tail(ps), al_wrap((j + 1)), rs, b, is_, (map_put(vset, pn, True) if al_truthy(hit) else vset), (chg if al_truthy(chg) else hit))
    elif pairp(is_):
        i = head(is_)
        d0 = xa_be_leaf_rw_d0(i)
        op = xa_be_leaf_rw_op(i)
        sym_2 = xa_be_leaf_rw_rt_sym(i)
        hit = (
            (
                (
                    True
                    if (al_equal(op, "h.refine") and (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i, 0)) in vset))
                    else (
                        (
                            (
                                al_bool(al_num_eq(xa_list_len(xa_air_inst_args(i)), 4)) and
                                al_bool((xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i, 1)) in vset))
                            )
                            if al_truthy((
                                True
                                if al_equal(sym_2, nth(2, spec))
                                else (
                                    True
                                    if al_equal(sym_2, nth(3, spec))
                                    else (xa_be_leaf_rw_r5a_u8_set_p(sym_2) if al_num_eq(nth(1, spec), 1) else None)
                                )
                            ))
                            else None
                        )
                        if al_truthy(xa_be_leaf_rw_cold_p(b))
                        else None
                    )
                )
                if (not (d0 in vset))
                else None
            )
            if al_truthy(d0)
            else None
        )
        return xa_be_leaf_rw_r5a_grow(ref, spec, ns, None, 0, None, b, tail(is_), (map_put(vset, d0, True) if al_truthy(hit) else vset), (chg if al_truthy(chg) else hit))
    elif pairp(ns):
        bn = head(ns)
        nb = xa_be_leaf_rw_blk(ref, bn)
        ent = al_equal(bn, head(ref.get("order")))
        return xa_be_leaf_rw_r5a_grow(ref, spec, tail(ns), (None if al_truthy(ent) else xa_be_leaf_rb_params(nb)), 0, (None if al_truthy(ent) else xa_be_leaf_rw_refs_to(ref, bn)), nb, xa_be_leaf_rb_insts(nb), vset, chg)
    elif al_truthy(chg):
        return xa_be_leaf_rw_r5a_grow(ref, spec, ref.get("order"), None, 0, None, None, None, vset, None)
    else:
        return xa_be_leaf_rw_r5a_prune(ref, spec, map_keys(vset), vset, {})

def xa_be_leaf_rw_r5a_pidx(ps, v, i):
    if (ps is None):
        return -1
    elif al_equal(head(head(ps)), v):
        return i
    else:
        return xa_be_leaf_rw_r5a_pidx(tail(ps), v, al_wrap((i + 1)))

def xa_be_leaf_rw_r5a_prune(ref, spec, ks, vset, acc):
    if (ks is None):
        if al_num_eq(al_len(acc), al_len(vset)):
            return vset
        else:
            return xa_be_leaf_rw_r5a_prune(ref, spec, map_keys(acc), acc, {})
    else:
        v = head(ks)
        d = xa_be_leaf_rw_def(ref, v)
        ok = (None if (d is None) else ((
            lambda bn:
                (
                    lambda j:
                        (
                            lambda rs:
                                (
                                    ((xa_be_leaf_rw_r5a_edge_p(rs, j, vset, True) if pairp(rs) else None) if (j >= 0) else None)
                                    if (not al_equal(bn, head(ref.get("order"))))
                                    else None
                                )
                        )(xa_be_leaf_rw_refs_to(ref, bn))
                )(xa_be_leaf_rw_r5a_pidx(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(ref, bn)), v, 0))
        )(head(d)) if al_eq(tail(d), sym("param")) else (
            lambda i, op, rs:
                (
                    True
                    if al_equal(rs, "rt_b_u8_vec_make")
                    else (
                        True
                        if al_equal(rs, "rt_b_i32_vec_make")
                        else (
                            True
                            if al_equal(rs, "rt_b_i64_vec_make")
                            else (
                                True
                                if al_equal(rs, "rt_b_f64_vec_make")
                                else (
                                    True
                                    if (al_equal(op, "h.refine") and (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i, 0)) in vset))
                                    else (
                                        al_bool((xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i, 1)) in vset))
                                        if al_truthy((
                                            True
                                            if al_equal(rs, nth(2, spec))
                                            else (
                                                True
                                                if al_equal(rs, nth(3, spec))
                                                else (xa_be_leaf_rw_r5a_u8_set_p(rs) if al_num_eq(nth(1, spec), 1) else None)
                                            )
                                        ))
                                        else None
                                    )
                                )
                            )
                        )
                    )
                )
        )(tail(d), xa_be_leaf_rw_op(tail(d)), xa_be_leaf_rw_rt_sym(tail(d)))))
        return xa_be_leaf_rw_r5a_prune(ref, spec, tail(ks), vset, (map_put(acc, v, True) if al_truthy(ok) else acc))

# Classify every use of every value in `vset` (`ctx = #(ref spec ety eb k vset vks)`, `acc` map keys 0..6, or `'fail`).
def xa_be_leaf_rw_r5a_classify(ctx, ks, ss, v, acc):
    if pairp(ss):
        ref = ctx[0]
        spec = ctx[1]
        ety = ctx[2]
        eb = ctx[3]
        k = ctx[4]
        vset = ctx[5]
        vks = ctx[6]
        s = head(ss)
        bn = nth(0, s)
        i = nth(2, s)
        inst_p = al_eq(nth(1, s), sym("inst"))
        op = (xa_be_leaf_rw_op(i) if al_truthy(inst_p) else "")
        rs = (xa_be_leaf_rw_rt_sym(i) if al_truthy(inst_p) else "")
        as_ = (xa_air_inst_args(i) if al_truthy(inst_p) else None)
        na = xa_list_len(as_)
        mty = (
            str(nth(1, head(as_)))
            if (pairp(as_) and pairp(head(as_)) and al_eq(head(head(as_)), sym("imm-type")))
            else ""
        )
        mw = xa_be_leaf_rw_r5a_mem_w(spec, mty)
        nx = (acc if (al_truthy(xa_be_leaf_rw_edge_site_p(ref, s, v, vks)) or
            (al_equal(op, "h.refine") and (xa_be_leaf_rw_d0(i) in vset))) else ((
            lambda sl:
                map_put(acc, sl, cons(cons(bn, i), acc.get(sl)))
        )((0 if al_truthy(xa_be_leaf_rw_imm_p(nth(2, as_), 3)) else 5)) if (al_equal(op, "l.load") and
            al_num_eq(na, 3) and
            al_truthy(xa_be_leaf_op_ty_p(nth(0, as_), "i64")) and
            al_truthy(xa_be_leaf_rw_var_p(nth(1, as_), v)) and
            (al_truthy(xa_be_leaf_rw_imm_p(nth(2, as_), 3)) or
                al_truthy(xa_be_leaf_rw_imm_p(nth(2, as_), -5)))) else (map_put(acc, 2, cons(cons(bn, i), acc.get(2))) if (((al_equal(op, "l.load") and al_num_eq(na, 3)) or
                (al_equal(op, "l.store") and
                    al_num_eq(na, 4) and
                    (not al_truthy(xa_be_leaf_rw_var_p(nth(3, as_), v))))) and
            (mw > 0) and
            al_truthy(xa_be_leaf_rw_var_p(nth(1, as_), v)) and
            pairp(nth(2, as_)) and
            al_eq(head(nth(2, as_)), sym("imm-i")) and
            numberp(nth(1, nth(2, as_))) and
            (not f64p(nth(1, nth(2, as_)))) and
            al_truthy((
                lambda off:
                    (
                        al_bool((off >= 0)) and
                        (
                            al_bool(((off + mw) <= (k * eb))) and
                            (al_bool(al_num_eq(eb, 1)) or al_bool(al_num_eq((off & al_wrap((eb - 1))), 0)))
                        )
                    )
            )((nth(1, nth(2, as_)) - 11)))) else (map_put(acc, 2, cons(cons(bn, i), acc.get(2))) if (((al_equal(op, "l.loadx") and al_num_eq(na, 5)) or
                (al_equal(op, "l.storex") and
                    al_num_eq(na, 6) and
                    (not al_truthy(xa_be_leaf_rw_var_p(nth(5, as_), v))))) and
            (mw > 0) and
            al_truthy(xa_be_leaf_rw_var_p(nth(1, as_), v)) and
            pairp(nth(3, as_)) and
            al_eq(head(nth(3, as_)), sym("imm-i")) and
            numberp(nth(1, nth(3, as_))) and
            (not f64p(nth(1, nth(3, as_)))) and
            (al_num_eq(nth(1, nth(3, as_)), eb) or (al_num_eq(eb, 8) and al_num_eq(nth(1, nth(3, as_)), 1))) and
            pairp(nth(4, as_)) and
            al_eq(head(nth(4, as_)), sym("imm-i")) and
            numberp(nth(1, nth(4, as_))) and
            (not f64p(nth(1, nth(4, as_)))) and
            (nth(1, nth(4, as_)) >= 11) and
            ((nth(1, nth(4, as_)) - 11) <= 2147483647)) else ((
            lambda wc:
                (
                    sym("fail")
                    if al_eq(wc, sym("fail"))
                    else map_put(map_put(map_put(acc, 1, xa_append_fast(nth(0, wc), acc.get(1))), 4, cons(xa_be_leaf_rw_d0(i), xa_append_fast(nth(1, wc), acc.get(4)))), 6, xa_append_fast(nth(2, wc), acc.get(6)))
                )
        )(xa_be_leaf_rw_r5a_writ_chain(ref, xa_be_leaf_rw_d0(i), xa_be_leaf_rw_sites(ref, xa_be_leaf_rw_d0(i)), None, None, None, None, None)) if (al_equal(op, "l.val.bits") and al_truthy(xa_be_leaf_rw_var_p(nth(0, as_), v))) else ((acc if al_truthy(member(bn, acc.get(3))) else map_put(acc, 3, cons(bn, acc.get(3)))) if (al_truthy(xa_be_leaf_rw_cold_p(xa_be_leaf_rw_blk(ref, bn))) and
            (al_truthy(xa_be_x64_leaf_in_p(rs, [nth(2, spec), nth(3, spec), nth(4, spec), nth(5, spec)])) or
                (al_num_eq(eb, 1) and
                    (al_truthy(xa_be_leaf_rw_r5a_u8_set_p(rs)) or al_truthy(xa_be_leaf_rw_r5a_u8_get_p(rs))))) and
            al_truthy(xa_be_leaf_rw_var_p(nth(1, as_), v))) else sym("fail")))))))
        if al_eq(nx, sym("fail")):
            return sym("fail")
        else:
            return xa_be_leaf_rw_r5a_classify(ctx, ks, tail(ss), v, nx)
    elif (ks is None):
        return acc
    else:
        return xa_be_leaf_rw_r5a_classify(ctx, tail(ks), xa_be_leaf_rw_sites(ctx[0], head(ks)), head(ks), acc)

def xa_be_leaf_rw_r5a_writ_chain(ref, w, ss, sub_ss, sn, writs, subs, tags):
    if pairp(sub_ss):
        s = head(sub_ss)
        i = nth(2, s)
        if (al_eq(nth(1, s), sym("inst")) and
            al_equal(xa_be_leaf_rw_rt_sym(i), "rt_w1d_vec_writable") and
            al_num_eq(xa_list_len(xa_air_inst_args(i)), 2) and
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i, 1), sn))):
            return xa_be_leaf_rw_r5a_writ_chain(ref, w, ss, tail(sub_ss), sn, cons(cons(nth(0, s), i), writs), subs, tags)
        else:
            return sym("fail")
    elif (ss is None):
        return [writs, subs, tags]
    else:
        s = head(ss)
        i = nth(2, s)
        if (al_eq(nth(1, s), sym("inst")) and
            al_equal(xa_be_leaf_rw_op(i), "l.sub") and
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i, 0), w)) and
            al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i, 1), 5))):
            nsn = xa_be_leaf_rw_d0(i)
            return xa_be_leaf_rw_r5a_writ_chain(ref, w, tail(ss), xa_be_leaf_rw_sites(ref, nsn), nsn, writs, cons(nsn, subs), tags)
        elif (al_eq(nth(1, s), sym("inst")) and
            al_equal(xa_be_leaf_rw_op(i), "l.and") and
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i, 0), w)) and
            al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i, 1), 7))):
            return xa_be_leaf_rw_r5a_writ_chain(ref, w, tail(ss), None, None, writs, subs, cons(cons(nth(0, s), i), tags))
        else:
            return sym("fail")

# Build `M` 8-byte `(l.store i64 sptr off w)` init stores.
def xa_be_leaf_rw_r5a_init_stores(sptr, off, lim, w, acc):
    if (off >= lim):
        return reverse(acc)
    else:
        return xa_be_leaf_rw_r5a_init_stores(sptr, al_wrap((off + 8)), lim, w, cons(
            xa_air_mk_inst(
                None,
                "l.store",
                [[sym("imm-type"), "i64"], [sym("var"), sptr], [sym("imm-i"), off], [sym("imm-i"), w]],
                None,
                None,
                None
            ),
            acc
        ))

# Replace length/header/writable/tag-check instructions with `(l.add (i val-k) (i 0))` (log when `op-str` non-nil).
def xa_be_leaf_rw_r5a_fold_const(ref, pairs, val_k, op_str):
    if (pairs is None):
        return ref
    else:
        bn = head(head(pairs))
        ins = tail(head(pairs))
        d0 = xa_be_leaf_rw_d0(ins)
        ni = xa_be_leaf_rw_mk(d0, "i64", "l.add", [[sym("imm-i"), val_k], [sym("imm-i"), 0]])
        r1 = (
            (
                lambda r0:
                    (xa_be_leaf_rw_log(r0, [sym("r5a"), bn, d0, op_str]) if al_truthy(op_str) else r0)
            )(xa_be_leaf_rw_repl_inst(ref, bn, ins, ni))
            if al_truthy(xa_be_leaf_rw_blk(ref, bn))
            else ref
        )
        return xa_be_leaf_rw_r5a_fold_const(r1, tail(pairs), val_k, op_str)

# Fold newly-constant branches to a fixpoint via `R1` so dead cold fallback blocks prune away.
def xa_be_leaf_rw_r5a_fold_brs(ref, ns, chg, fuel):
    if pairp(ns):
        r = (
            xa_be_leaf_rw_r1(ref, head(ns))
            if al_truthy(xa_be_leaf_rw_blk(ref, head(ns)))
            else sym("fail")
        )
        return xa_be_leaf_rw_r5a_fold_brs((ref if al_eq(r, sym("fail")) else r), tail(ns), (chg if al_truthy(chg) else al_bool((not al_eq(r, sym("fail"))))), fuel)
    elif ((not al_truthy(chg)) or (fuel <= 0)):
        return ref
    else:
        ra = xa_be_leaf_rw_an(xa_be_leaf_rw_dirty(ref))
        if al_eq(tail(ra), sym("fail")):
            return head(ra)
        else:
            return xa_be_leaf_rw_r5a_fold_brs(head(ra), head(ra).get("order"), None, al_wrap((fuel - 1)))

# Rewrite surviving cold fallback blocks on `vset` to `(trap "leaf_bail")` strictly when `touched == false`, else `'fail`.
def xa_be_leaf_rw_r5a_bail_colds(ref, colds, tch):
    if (colds is None):
        return ref
    elif (xa_be_leaf_rw_blk(ref, head(colds)) is None):
        return xa_be_leaf_rw_r5a_bail_colds(ref, tail(colds), tch)
    elif (head(colds) in tch):
        return sym("fail")
    else:
        cbn = head(colds)
        cb = xa_be_leaf_rw_blk(ref, cbn)
        r1 = xa_be_leaf_rw_put_blk(
            ref,
            xa_be_leaf_rb_mk(
                cbn,
                xa_be_leaf_rb_params(cb),
                None,
                xa_be_leaf_rw_bail_term(),
                xa_be_leaf_rb_attrs(cb)
            )
        )
        return xa_be_leaf_rw_r5a_bail_colds(xa_be_leaf_rw_log(r1, [sym("r8"), cbn]), tail(colds), tch)

# Rewrite every element `l.load`/`l.store`/`l.loadx`/`l.storex` on `vset` to base `sptr` with offset shifted by `-11`.
# Lower indexed `f64` stores to `l.bitcast i64` + `l.storex i64` so x86-64 emits a direct SIB store (`45`/`188`)
# instead of an untrackable dynamic `lea`+`movsd` pair.
def xa_be_leaf_rw_r5a_rw_mems(ref, mems, sptr):
    if (mems is None):
        return ref
    else:
        bn = head(head(mems))
        ins = tail(head(mems))
        if (xa_be_leaf_rw_blk(ref, bn) is None):
            return xa_be_leaf_rw_r5a_rw_mems(ref, tail(mems), sptr)
        else:
            op = xa_be_leaf_rw_op(ins)
            as_ = xa_air_inst_args(ins)
            idx_p = (al_equal(op, "l.loadx") or al_equal(op, "l.storex"))
            f64_sx = (xa_be_leaf_op_ty_p(nth(0, as_), "f64") if al_equal(op, "l.storex") else None)
            if al_truthy(f64_sx):
                fr = xa_be_leaf_rw_fresh(ref, "r5f")
                b = head(fr)
                r0 = tail(fr)
                epos = xa_be_leaf_rw_eff_pos(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(r0, bn)), ins, 0)
                i0 = xa_be_leaf_rw_mk(b, "i64", "l.bitcast", [[sym("imm-type"), "i64"], nth(5, as_)])
                i1 = xa_air_mk_inst(
                    None,
                    "l.storex",
                    [
                        [sym("imm-type"), "i64"],
                        [sym("var"), sptr],
                        nth(2, as_),
                        nth(3, as_),
                        [sym("imm-i"), (nth(1, nth(4, as_)) - 11)],
                        [sym("var"), b]
                    ],
                    None,
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                )
                return xa_be_leaf_rw_r5a_rw_mems(xa_be_leaf_rw_log(
                    xa_be_leaf_rw_repl_inst_many(r0, bn, ins, [i0, i1]),
                    [sym("r5fadd"), bn, b, "l.bitcast", epos]
                ), tail(mems), sptr)
            else:
                nas = (
                    cons(
                        nth(0, as_),
                        cons(
                            [sym("var"), sptr],
                            cons(
                                nth(2, as_),
                                cons(
                                    nth(3, as_),
                                    cons(
                                        [sym("imm-i"), (nth(1, nth(4, as_)) - 11)],
                                        ([nth(5, as_)] if al_equal(op, "l.storex") else None)
                                    )
                                )
                            )
                        )
                    )
                    if al_truthy(idx_p)
                    else cons(
                        nth(0, as_),
                        cons(
                            [sym("var"), sptr],
                            cons(
                                [sym("imm-i"), (nth(1, nth(2, as_)) - 11)],
                                ([nth(3, as_)] if al_equal(op, "l.store") else None)
                            )
                        )
                    )
                )
                ni = xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    xa_air_inst_op(ins),
                    nas,
                    None,
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                )
                return xa_be_leaf_rw_r5a_rw_mems(xa_be_leaf_rw_repl_inst(ref, bn, ins, ni), tail(mems), sptr)

# Drop `h.refine` in `vset` and simultaneously drop every non-entry block param in `vset` + its incoming `blk-ref` args.
def xa_be_leaf_rw_r5a_dr_is(ref, vset, ns, is_):
    if pairp(is_):
        i = head(is_)
        return xa_be_leaf_rw_r5a_dr_is((
            xa_be_leaf_rw_del_def(ref, xa_be_leaf_rw_d0(i), sym("r5a"))
            if (al_equal(xa_be_leaf_rw_op(i), "h.refine") and (xa_be_leaf_rw_d0(i) in vset))
            else ref
        ), vset, ns, tail(is_))
    elif (ns is None):
        return ref
    else:
        return xa_be_leaf_rw_r5a_dr_is(ref, vset, tail(ns), xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref, head(ns))))

def xa_be_leaf_rw_r5a_drop(ref, vset):
    r1 = xa_be_leaf_rw_r5a_dr_is(ref, vset, ref.get("order"), None)
    ord = r1.get("order")
    mm = xa_be_leaf_rw_r5a_build_masks(r1, vset, tail(ord), {})
    if al_num_eq(al_len(mm), 0):
        return r1
    else:
        return xa_be_leaf_rw_r5a_dp_blks(r1, mm, ord)

def xa_be_leaf_rw_r5a_filter_by(xs, mask, acc):
    if ((xs is None) or (mask is None)):
        return reverse(acc)
    else:
        return xa_be_leaf_rw_r5a_filter_by(tail(xs), tail(mask), (cons(head(xs), acc) if al_truthy(head(mask)) else acc))

def xa_be_leaf_rw_r5a_km(ps, vset, acc):
    if (ps is None):
        return reverse(acc)
    else:
        return xa_be_leaf_rw_r5a_km(tail(ps), vset, cons(al_bool((not (head(head(ps)) in vset))), acc))

def xa_be_leaf_rw_r5a_build_masks(ref, vset, ns, m):
    if (ns is None):
        return m
    else:
        bn = head(ns)
        mk = xa_be_leaf_rw_r5a_km(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(ref, bn)), vset, None)
        return xa_be_leaf_rw_r5a_build_masks(ref, vset, tail(ns), (map_put(m, bn, mk) if al_truthy(member(None, mk)) else m))

def xa_be_leaf_rw_r5a_rw_bref(op, mm):
    if (pairp(op) and al_eq(head(op), sym("blk-ref")) and (nth(1, op) in mm)):
        return [sym("blk-ref"), nth(1, op), xa_be_leaf_rw_r5a_filter_by(nth(2, op), mm.get(nth(1, op)), None)]
    else:
        return op

def xa_be_leaf_rw_r5a_rw_brefs(xs, mm, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_be_leaf_rw_r5a_rw_brefs(tail(xs), mm, cons(xa_be_leaf_rw_r5a_rw_bref(head(xs), mm), acc))

def xa_be_leaf_rw_r5a_rw_ops(os, mm, acc):
    if (os is None):
        return reverse(acc)
    elif (pairp(head(os)) and al_eq(head(head(os)), sym("sw-arm"))):
        return xa_be_leaf_rw_r5a_rw_ops(tail(os), mm, cons(
            cons(
                sym("sw-arm"),
                cons(nth(1, head(os)), xa_be_leaf_rw_r5a_rw_brefs(tail(tail(head(os))), mm, None))
            ),
            acc
        ))
    else:
        return xa_be_leaf_rw_r5a_rw_ops(tail(os), mm, cons(xa_be_leaf_rw_r5a_rw_bref(head(os), mm), acc))

def xa_be_leaf_rw_r5a_dp_blks(ref, mm, ns):
    if (ns is None):
        return ref
    else:
        bn = head(ns)
        b = xa_be_leaf_rw_blk(ref, bn)
        tm = xa_be_leaf_rb_term(b)
        nps = (
            xa_be_leaf_rw_r5a_filter_by(xa_be_leaf_rb_params(b), mm.get(bn), None)
            if (bn in mm)
            else xa_be_leaf_rb_params(b)
        )
        ntm = xa_air_mk_term(
            xa_air_term_op(tm),
            xa_be_leaf_rw_r5a_rw_ops(xa_air_term_args(tm), mm, None),
            xa_air_term_src(tm),
            xa_air_term_attrs(tm)
        )
        return xa_be_leaf_rw_r5a_dp_blks(xa_be_leaf_rw_put_blk(
            ref,
            xa_be_leaf_rb_mk(bn, nps, xa_be_leaf_rb_insts(b), ntm, xa_be_leaf_rb_attrs(b))
        ), mm, tail(ns))

# Replace `ci` in `abn` with `(l.alloca (i al-b))` plus either unrolled 8-byte stores (`al-b <= 256`) or a
# compact 3-block bounds-proven init loop (`al-b > 256`, avoiding code bloat up to 2048 B); returns `(ref . log-entry)`.
def xa_be_leaf_rw_r5a_emit_alloc(ref, abn, ci, dn, sptr, al_b, iw):
    al_i = xa_be_leaf_rw_mk(sptr, "ptr", "l.alloca", [[sym("imm-i"), al_b]])
    if (al_b <= 256):
        st_is = xa_be_leaf_rw_r5a_init_stores(sptr, 0, al_b, iw, None)
        return cons(
            xa_be_leaf_rw_repl_inst_many(ref, abn, ci, cons(al_i, st_is)),
            [sym("r5aswap"), abn, dn, sptr, xa_list_len(st_is)]
        )
    else:
        b = xa_be_leaf_rw_blk(ref, abn)
        sp = xa_be_leaf_rw_r9g_split(xa_be_leaf_rb_insts(b), ci, None)
        fr = xa_be_leaf_rw_fresh(ref, (dn + "_il"))
        p = head(fr)
        r0 = tail(fr)
        ih = (p + "_h")
        ib = (p + "_b")
        id = (p + "_d")
        ii = (p + "_i")
        ic = (p + "_c")
        in_ = (p + "_n")
        nw = (al_b >> 3)
        b0 = xa_be_leaf_rb_mk(
            abn,
            xa_be_leaf_rb_params(b),
            xa_append_fast(head(sp), [al_i]),
            xa_air_mk_term("jump", [[sym("blk-ref"), ih, [[sym("imm-i"), 0]]]], None, None),
            xa_be_leaf_rb_attrs(b)
        )
        bh = xa_be_leaf_rb_mk(
            ih,
            [[ii, "i64", None]],
            [xa_be_leaf_rw_mk(ic, "b1", "l.lt", [[sym("var"), ii], [sym("imm-i"), nw]])],
            xa_air_mk_term(
                "br",
                [[sym("var"), ic], [sym("blk-ref"), ib, None], [sym("blk-ref"), id, None]],
                None,
                None
            ),
            None
        )
        bb = xa_be_leaf_rb_mk(
            ib,
            None,
            [
                xa_air_mk_inst(
                    None,
                    "l.storex",
                    [
                        [sym("imm-type"), "i64"],
                        [sym("var"), sptr],
                        [sym("var"), ii],
                        [sym("imm-i"), 8],
                        [sym("imm-i"), 0],
                        [sym("imm-i"), iw]
                    ],
                    None,
                    None,
                    None
                ),
                xa_be_leaf_rw_mk(in_, "i64", "l.add", [[sym("var"), ii], [sym("imm-i"), 1]])
            ],
            xa_air_mk_term("jump", [[sym("blk-ref"), ih, [[sym("var"), in_]]]], None, None),
            None
        )
        bd = xa_be_leaf_rb_mk(id, None, tail(tail(sp)), xa_be_leaf_rb_term(b), None)
        r1 = xa_be_leaf_rw_put_blk(
            xa_be_leaf_rw_put_blk(xa_be_leaf_rw_put_blk(xa_be_leaf_rw_put_blk(r0, b0), bh), bb),
            bd
        )
        r2 = xa_be_leaf_rw_excl_split(
            map_put(r1, "order", xa_be_leaf_rw_splice(r1.get("order"), abn, [abn, ih, ib, id])),
            abn,
            id
        )
        return cons(r2, [sym("r5aloop"), abn, id, dn, sptr, ih, ib])

# Prove every surviving indexed `l.loadx`/`l.storex` in `ms` stays within the exact logical byte payload `[0, lim)`
# (`lim = k * eb`, NOT the 16-byte-rounded `al-b` frame slot) before `R5a` commits the rewrite.
def xa_be_leaf_rw_r5a_idx_ok_p(ref, an, ms, spec, lim):
    if (ms is None):
        return True
    else:
        bn = head(head(ms))
        i = tail(head(ms))
        op = xa_be_leaf_rw_op(i)
        live_p = (
            al_bool((not (xa_be_leaf_rw_blk(ref, bn) is None))) and
            (al_equal(op, "l.loadx") or al_equal(op, "l.storex"))
        )
        if (not al_truthy(live_p)):
            return xa_be_leaf_rw_r5a_idx_ok_p(ref, an, tail(ms), spec, lim)
        else:
            as_ = xa_air_inst_args(i)
            mty = (
                str(nth(1, head(as_)))
                if (pairp(as_) and pairp(head(as_)) and al_eq(head(head(as_)), sym("imm-type")))
                else ""
            )
            mw = xa_be_leaf_rw_r5a_mem_w(spec, mty)
            sc = nth(1, nth(3, as_))
            disp = (nth(1, nth(4, as_)) - 11)
            av = (None if al_eq(an, sym("fail")) else xa_be_leaf_rw_av(an, bn, nth(2, as_)))
            return (
                (
                    (
                        (
                            xa_be_leaf_rw_r5a_idx_ok_p(ref, an, tail(ms), spec, lim)
                            if ((((sc * xa_be_leaf_iv_hi(av)) + disp) + mw) <= lim)
                            else None
                        )
                        if (((sc * xa_be_leaf_iv_lo(av)) + disp) >= 0)
                        else None
                    )
                    if vecp(av)
                    else None
                )
                if (mw > 0)
                else None
            )

def xa_be_leaf_rw_r5a(ref, dn):
    info = xa_be_leaf_rw_r5a_make_info(ref, dn)
    if (info is None):
        return sym("fail")
    else:
        abn = nth(0, info)
        ci = nth(1, info)
        ety = nth(2, info)
        eb = nth(3, info)
        k = nth(4, info)
        init = nth(5, info)
        al_b = nth(6, info)
        spec = nth(7, info)
        hdr = (nth(6, spec) + (xa_be_x64_align_up((16 + (k * eb)), 8) * 256))
        vset = xa_be_leaf_rw_r5a_grow(ref, spec, ref.get("order"), None, 0, None, None, None, map_put({}, dn, True), None)
        vks = map_keys(vset)
        cl = xa_be_leaf_rw_r5a_classify([ref, spec, ety, eb, k, vset, vks], vks, None, None, {})
        if al_eq(cl, sym("fail")):
            return sym("fail")
        else:
            r0a = xa_be_leaf_rw_r5a_fold_const(ref, cl.get(0), k, "l.load")
            r0b = xa_be_leaf_rw_r5a_fold_const(r0a, cl.get(5), hdr, "l.load")
            r1 = xa_be_leaf_rw_r5a_fold_const(r0b, cl.get(6), 5, None)
            r2 = xa_be_leaf_rw_r5a_fold_const(r1, cl.get(1), 1, "call.rt")
            r3 = xa_be_leaf_rw_r5a_fold_brs(r2, None, True, 8)
            r4 = xa_be_leaf_rw_r5a_bail_colds(r3, cl.get(3), xa_be_leaf_rw_touched(r3))
            if (al_eq(r4, sym("fail")) or (xa_be_leaf_rw_blk(r4, abn) is None)):
                return sym("fail")
            else:
                ra = xa_be_leaf_rw_an(r4)
                r4a = head(ra)
                an4 = tail(ra)
                if (not al_truthy(xa_be_leaf_rw_r5a_idx_ok_p(r4a, an4, cl.get(2), spec, (k * eb)))):
                    return sym("fail")
                else:
                    fr = xa_be_leaf_rw_fresh(r4a, (dn + "_stk"))
                    sptr = head(fr)
                    iw = (init if al_equal(ety, "f64") else (0 if al_num_eq(init, 0) else (head(xa_be_leaf_iv_word((init * 72340172838076673))) if al_num_eq(eb, 1) else ((
                        lambda u:
                            head(xa_be_leaf_iv_word((u + (u * 4294967296))))
                    )(((init + 4294967296) if (init < 0) else init)) if al_num_eq(eb, 4) else init))))
                    r5 = xa_be_leaf_rw_r5a_rw_mems(tail(fr), cl.get(2), sptr)
                    ea = xa_be_leaf_rw_r5a_emit_alloc(r5, abn, ci, dn, sptr, al_b, iw)
                    r8 = xa_be_leaf_rw_r5a_drop(xa_be_leaf_rw_sweep(head(ea), cl.get(4)), vset)
                    if (not al_truthy(xa_be_leaf_rw_closure_empty_p(r8, map_keys(vset)))):
                        return sym("fail")
                    else:
                        return xa_be_leaf_rw_dirty(map_put(xa_be_leaf_rw_log(r8, tail(ea)), "has-alloca", True))

