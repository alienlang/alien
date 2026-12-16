# [Alien pure view (python) | 213 fns, 0 structs | 0 effectful]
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
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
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

# Seed `s61-m` with every `i64` param whose `(range lo hi)` fact lies inside signed 61-bit `[-2^60, 2^60-1]`.
# local
def xa_air_r22_seed_s61_ps(ps, m):
    if (ps is None):
        return m
    else:
        p = head(ps)
        nm = xa_air_v_param_name(p)
        ty = str(xa_air_v_param_type(p))
        rg = xa_air_r18rf_range_fact(xa_air_v_param_facts(p))
        return xa_air_r22_seed_s61_ps(tail(ps), (
            map_put(m, nm, True)
            if (al_equal(ty, "i64") and
                pairp(rg) and
                (head(rg) >= -1152921504606846976) and
                (tail(rg) <= 1152921504606846975))
            else m
        ))

# Scan instructions of one block to mark every `i64` value guaranteed in `[-2^60, 2^60-1]` (`l.sar >= 3`, `l.sext`/`l.zext i32`).
# local
def xa_air_r22_s61_iv(iv: list[Any], i: int, n: int, vt, m):
    if (i >= n):
        return m
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        ok = (
            (
                (
                    (
                        al_or(
                            (
                                (
                                    (
                                        (
                                            al_bool((xa_air_v_op_arg1(nth(1, as_)) >= 3)) and
                                            al_bool((xa_air_v_op_arg1(nth(1, as_)) <= 63))
                                        )
                                        if al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_))))
                                        else None
                                    )
                                    if al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i"))
                                    else None
                                )
                                if al_equal(op, "l.sar")
                                else None
                            ),
                            lambda: (
                                (al_equal(op, "l.sext") or al_equal(op, "l.zext")) and
                                (
                                    al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
                                    (
                                        al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i64") and
                                        (
                                            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
                                            al_equal(str(xa_air_v_op_type(nth(1, as_), vt)), "i32")
                                        )
                                    )
                                )
                            )
                        )
                        if al_num_eq(xa_list_len(as_), 2)
                        else None
                    )
                    if al_equal(str(xa_air_v_param_type(head(ds))), "i64")
                    else None
                )
                if (tail(ds) is None)
                else None
            )
            if pairp(ds)
            else None
        )
        return xa_air_r22_s61_iv(iv, al_wrap((i + 1)), n, vt, (map_put(m, xa_air_v_dst_name(head(ds)), True) if al_truthy(ok) else m))

# Scan all blocks to collect initial `s61-m` and all block names targeted by any instruction-level `blk-ref`.
# local
def xa_air_r22_s61_blks(blks: list[Any], b: int, nb: int, vt, m):
    if (b >= nb):
        return m
    else:
        blk = al_vec_ref(blks, b)
        iv = xa_air_blk_insts(blk)
        m1 = xa_air_r22_seed_s61_ps(xa_air_blk_params(blk), m)
        return xa_air_r22_s61_blks(blks, al_wrap((b + 1)), nb, vt, xa_air_r22_s61_iv(iv, 0, al_len(iv), vt, m1))

# Collect instruction-level `blk-ref` targets across `ops`.
# local
def xa_air_r22_iref_ops(ops, m):
    if (ops is None):
        return m
    elif al_eq(xa_air_v_op_tag(head(ops)), sym("blk-ref")):
        return xa_air_r22_iref_ops(tail(ops), map_put(m, str(xa_air_v_op_arg1(head(ops))), True))
    else:
        return xa_air_r22_iref_ops(tail(ops), m)

# Collect instruction-level `blk-ref` targets across one block's instructions.
# local
def xa_air_r22_iref_iv(iv: list[Any], i: int, n: int, m):
    if (i >= n):
        return m
    else:
        return xa_air_r22_iref_iv(iv, al_wrap((i + 1)), n, xa_air_r22_iref_ops(xa_air_inst_args(al_vec_ref(iv, i)), m))

# Collect instruction-level `blk-ref` targets across all blocks.
# local
def xa_air_r22_iref_blks(blks: list[Any], b: int, nb: int, m):
    if (b >= nb):
        return m
    else:
        iv = xa_air_blk_insts(al_vec_ref(blks, b))
        return xa_air_r22_iref_blks(blks, al_wrap((b + 1)), nb, xa_air_r22_iref_iv(iv, 0, al_len(iv), m))

# Check whether every incoming terminator edge to `(bnm, pidx)` passes a value in `s61-m` (or fixnum imm or self `pnm`).
# Returns `(cons ok-p non-self-p)`.
# local
def xa_air_r22_in_ops(ops, bnm: str, pidx: int, pnm: str, s61_m, ok, nself):
    if ((not al_truthy(ok)) or (ops is None)):
        return cons(ok, nself)
    else:
        a = head(ops)
        if (al_eq(xa_air_v_op_tag(a), sym("blk-ref")) and al_equal(str(xa_air_v_op_arg1(a)), bnm)):
            ea = xa_air_v_op_arg2(a)
            if (xa_list_len(ea) <= pidx):
                return cons(None, None)
            else:
                v = nth(pidx, ea)
                tg = xa_air_v_op_tag(v)
                if (al_eq(tg, sym("var")) and al_equal(xa_air_v_op_arg1(v), pnm)):
                    return xa_air_r22_in_ops(tail(ops), bnm, pidx, pnm, s61_m, ok, nself)
                elif (al_eq(tg, sym("var")) and (xa_air_v_op_arg1(v) in s61_m)):
                    return xa_air_r22_in_ops(tail(ops), bnm, pidx, pnm, s61_m, ok, True)
                elif (al_eq(tg, sym("imm-i")) and al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(v)))):
                    return xa_air_r22_in_ops(tail(ops), bnm, pidx, pnm, s61_m, ok, True)
                else:
                    return cons(None, None)
        elif al_eq(xa_air_v_op_tag(a), sym("sw-arm")):
            return xa_air_r22_in_ops(cons(nth(2, a), tail(ops)), bnm, pidx, pnm, s61_m, ok, nself)
        else:
            return xa_air_r22_in_ops(tail(ops), bnm, pidx, pnm, s61_m, ok, nself)

# Walk all blocks' terminators checking incoming args for param `(bnm, pidx, pnm)`.
# local
def xa_air_r22_param_s61_p(blks: list[Any], b: int, nb: int, bnm: str, pidx: int, pnm: str, s61_m, nself) -> bool:
    if (b >= nb):
        return nself
    else:
        tm = xa_air_blk_term(al_vec_ref(blks, b))
        r = (
            cons(True, nself)
            if (tm is None)
            else xa_air_r22_in_ops(xa_air_term_args(tm), bnm, pidx, pnm, s61_m, True, nself)
        )
        if (not al_truthy(head(r))):
            return None
        else:
            return xa_air_r22_param_s61_p(blks, al_wrap((b + 1)), nb, bnm, pidx, pnm, s61_m, tail(r))

# Promote block params of `blk` whose every incoming edge is already in `s61-m`.
# local
def xa_air_r22_s61_blk_ps(ps, pidx: int, bnm: str, blks: list[Any], nb: int, s61_m):
    if (ps is None):
        return s61_m
    else:
        p = head(ps)
        nm = xa_air_v_param_name(p)
        ty = str(xa_air_v_param_type(p))
        return xa_air_r22_s61_blk_ps(tail(ps), al_wrap((pidx + 1)), bnm, blks, nb, (
            map_put(s61_m, nm, True)
            if (al_equal(ty, "i64") and
                (not (nm in s61_m)) and
                al_truthy(xa_air_r22_param_s61_p(blks, 0, nb, bnm, pidx, nm, s61_m, None)))
            else s61_m
        ))

# Promote `s61-m` across all non-handler blocks without instruction-level `blk-ref`s.
# local
def xa_air_r22_s61_params(blks: list[Any], b: int, nb: int, iref_m, s61_m):
    if (b >= nb):
        return s61_m
    else:
        blk = al_vec_ref(blks, b)
        bnm = str(xa_air_blk_name(blk))
        s1 = (
            s61_m
            if (al_num_eq(b, 0) or
                al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) or
                (bnm in iref_m))
            else xa_air_r22_s61_blk_ps(xa_air_blk_params(blk), 0, bnm, blks, nb, s61_m)
        )
        return xa_air_r22_s61_params(blks, al_wrap((b + 1)), nb, iref_m, s1)

# True when `T` is a scalar memory type supported by alias-free `l.store -> l.load` forwarding / self-store DSE.
# local
def xa_air_r22_mty_p(ty: str) -> bool:
    return (
        al_equal(ty, "i8") or
        (
            al_equal(ty, "i16") or
            (al_equal(ty, "i32") or (al_equal(ty, "i64") or (al_equal(ty, "f64") or al_equal(ty, "val"))))
        )
    )

# Derive sole-predecessor edge state `(list eq-m ne-m nn-m ld-m st-m)` for block `b` from `out-m`.
# Inherits `eq-m`/`ne-m`/`nn-m` from `idom[b]`; inherits `ld-m`/`st-m` ONLY along a sole non-handler pred edge.
# local
def xa_air_r22_edge_st(b: int, blks: list[Any], bi, preds_m, def_m, vt, iref_m, out_m, idom):
    idb = idom.get(b)
    id_st = (out_m.get(idb) if ((b > 0) and (not (idb is None)) and (idb in out_m)) else None)
    eq0 = ({} if (id_st is None) else nth(0, id_st))
    ne0 = ({} if (id_st is None) else nth(1, id_st))
    nn0 = ({} if (id_st is None) else nth(2, id_st))
    ps = preds_m.get(b)
    bblk = (al_vec_ref(blks, b) if (b > 0) else None)
    bnm = ("" if (bblk is None) else str(xa_air_blk_name(bblk)))
    sole_p = (
        al_bool((b > 0)) and
        (
            pairp(ps) and
            (
                al_bool((tail(ps) is None)) and
                (
                    al_bool((not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bblk), "handler")))) and
                    al_bool((not (bnm in iref_m)))
                )
            )
        )
    )
    p_st = (out_m.get(head(ps)) if (al_truthy(sole_p) and (head(ps) in out_m)) else None)
    ld0 = ({} if (p_st is None) else nth(3, p_st))
    st0 = ({} if (p_st is None) else nth(4, p_st))
    if (not al_truthy(sole_p)):
        return [eq0, ne0, nn0, ld0, st0]
    else:
        p = head(ps)
        pblk = al_vec_ref(blks, p)
        tm = xa_air_blk_term(pblk)
        tas = (None if (tm is None) else xa_air_term_args(tm))
        if (not ((not (tm is None)) and
            al_equal(str(xa_air_term_op(tm)), "br") and
            al_num_eq(xa_list_len(tas), 3) and
            al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) and
            al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref")))):
            return [eq0, ne0, nn0, ld0, st0]
        else:
            tb = bi.get(str(xa_air_v_op_arg1(nth(1, tas))))
            fb = bi.get(str(xa_air_v_op_arg1(nth(2, tas))))
            if ((tb is None) or
                (fb is None) or
                al_num_eq(tb, fb) or
                ((not al_num_eq(b, tb)) and (not al_num_eq(b, fb)))):
                return [eq0, ne0, nn0, ld0, st0]
            else:
                is_t = al_bool(al_num_eq(b, tb))
                ci = def_m.get(xa_air_v_op_arg1(nth(0, tas)))
                cop = ("" if (ci is None) else str(xa_air_inst_op(ci)))
                cas = (None if (ci is None) else xa_air_inst_args(ci))
                if (not (al_num_eq(xa_list_len(cas), 2) and
                    al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var")) and
                    al_equal(str(xa_air_v_op_type(nth(0, cas), vt)), "i64") and
                    al_eq(xa_air_v_op_tag(nth(1, cas)), sym("imm-i")) and
                    al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, cas)))))):
                    return [eq0, ne0, nn0, ld0, st0]
                else:
                    x = xa_air_v_op_arg1(nth(0, cas))
                    k = xa_air_v_op_arg1(nth(1, cas))
                    eq1 = (
                        map_put(eq0, x, k)
                        if ((al_equal(cop, "l.eq") and al_truthy(is_t)) or
                            (al_equal(cop, "l.ne") and (not al_truthy(is_t))))
                        else eq0
                    )
                    ne_old = ne0.get(x)
                    ne1 = (
                        map_put(ne0, x, cons(k, ne_old))
                        if (((al_equal(cop, "l.eq") and (not al_truthy(is_t))) or
                                (al_equal(cop, "l.ne") and al_truthy(is_t))) and
                            (not al_truthy(xa_air_r17sp_mem_i(ne_old, k))) and
                            (xa_list_len(ne_old) < 8))
                        else ne0
                    )
                    nn1 = (
                        map_put(nn0, x, True)
                        if ((al_equal(cop, "l.lt") and (not al_truthy(is_t)) and (k >= 0)) or
                            (al_equal(cop, "l.ge") and al_truthy(is_t) and (k >= 0)) or
                            (al_equal(cop, "l.le") and (not al_truthy(is_t)) and (k >= -1)) or
                            (al_equal(cop, "l.gt") and al_truthy(is_t) and (k >= -1)) or
                            (al_equal(cop, "l.ult") and al_truthy(is_t) and (k > 0)) or
                            (al_equal(cop, "l.ule") and al_truthy(is_t) and (k >= 0)))
                        else nn0
                    )
                    return [eq1, ne1, nn1, ld0, st0]

# Rewrite one block's instructions for R22-A (eq/ne folding, sub-zero fold, 61-bit sar-shl unbox, self-store DSE & fwd).
# local
def xa_air_r22_fold_iv(iv: list[Any], i: int, n: int, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, acc, chg):
    if (i >= n):
        return [(xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else iv), def_m, ld_m, st_m, sub_m, chg]
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        plain = (al_bool((xa_air_inst_attrs(ins) is None)) and al_bool((xa_air_inst_facts(ins) is None)))
        one_d = ((pairp(ds) and al_bool((tail(ds) is None))) if al_truthy(plain) else None)
        dnm = (xa_air_v_dst_name(head(ds)) if al_truthy(one_d) else "")
        dty = (str(xa_air_v_param_type(head(ds))) if al_truthy(one_d) else "")
        if (al_truthy(plain) and
            al_equal(op, "l.store") and
            al_num_eq(xa_list_len(as_), 4) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
            al_truthy(xa_air_r22_mty_p(str(xa_air_v_op_arg1(nth(0, as_))))) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) and
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(2, as_)))) and
            (xa_air_v_op_arg1(nth(2, as_)) >= 0)):
            ty = str(xa_air_v_op_arg1(nth(0, as_)))
            b = xa_air_v_op_arg1(nth(1, as_))
            off = xa_air_v_op_arg1(nth(2, as_))
            vop = xa_air_opt_subst_resolve(nth(3, as_), sub_m, 0)
            key = (ty + "|" + b + "|" + str(off))
            vnm = (xa_air_v_op_arg1(vop) if al_eq(xa_air_v_op_tag(vop), sym("var")) else "")
            v_ok = (al_bool((not al_equal(vnm, ""))) and al_equal(str(xa_air_v_op_type(vop, vt)), ty))
            if (al_truthy(v_ok) and al_equal(ld_m.get(vnm), key)):
                return xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, acc, True)
            else:
                st1 = (map_put({}, key, cons(vop, ty)) if al_truthy(v_ok) else {})
                return xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, {}, st1, sub_m, cons(ins, acc), chg)
        elif (al_truthy(one_d) and
            al_equal(op, "l.load") and
            al_num_eq(xa_list_len(as_), 3) and
            al_truthy(xa_air_r22_mty_p(dty)) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
            al_equal(str(xa_air_v_op_arg1(nth(0, as_))), dty) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) and
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(2, as_)))) and
            (xa_air_v_op_arg1(nth(2, as_)) >= 0)):
            key = (dty + "|" + xa_air_v_op_arg1(nth(1, as_)) + "|" + str(xa_air_v_op_arg1(nth(2, as_))))
            hit = st_m.get(key)
            if (pairp(hit) and al_equal(tail(hit), dty) and (not (dnm in href_m))):
                return xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, map_put(sub_m, dnm, head(hit)), acc, True)
            else:
                return xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, map_put(ld_m, dnm, key), map_put(st_m, key, cons([sym("var"), dnm], dty)), sub_m, cons(ins, acc), chg)
        elif (al_truthy(one_d) and
            (al_equal(op, "l.eq") or al_equal(op, "l.ne")) and
            al_equal(dty, "b1") and
            al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
            al_equal(str(xa_air_v_op_type(nth(0, as_), vt)), "i64") and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_))))):
            x0 = xa_air_v_op_arg1(nth(0, as_))
            k0 = xa_air_v_op_arg1(nth(1, as_))
            xi = (def_m.get(x0) if al_num_eq(k0, 0) else None)
            xop = ("" if (xi is None) else str(xa_air_inst_op(xi)))
            xas = (None if (xi is None) else xa_air_inst_args(xi))
            sub_ok = (
                (
                    (
                        (
                            (
                                (
                                    (
                                        xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, xas)))
                                        if al_eq(xa_air_v_op_tag(nth(1, xas)), sym("imm-i"))
                                        else None
                                    )
                                    if al_equal(str(xa_air_v_op_type(nth(0, xas), vt)), "i64")
                                    else None
                                )
                                if al_eq(xa_air_v_op_tag(nth(0, xas)), sym("var"))
                                else None
                            )
                            if al_num_eq(xa_list_len(xas), 2)
                            else None
                        )
                        if (xa_air_inst_facts(xi) is None)
                        else None
                    )
                    if (xa_air_inst_attrs(xi) is None)
                    else None
                )
                if al_equal(xop, "l.sub")
                else None
            )
            x = (xa_air_v_op_arg1(nth(0, xas)) if al_truthy(sub_ok) else x0)
            k = (xa_air_v_op_arg1(nth(1, xas)) if al_truthy(sub_ok) else k0)
            is_eq = al_equal(op, "l.eq")
            fold_v = ((sym("b1-t") if al_truthy(is_eq) else sym("b1-f")) if (((x in eq_m) and al_num_eq(eq_m.get(x), k)) or
                (al_truthy(sub_ok) and (x0 in eq_m) and al_num_eq(eq_m.get(x0), 0))) else ((sym("b1-f") if al_truthy(is_eq) else sym("b1-t")) if ((x in eq_m) or
                al_truthy(xa_air_r17sp_mem_i(ne_m.get(x), k)) or
                (al_truthy(sub_ok) and ((x0 in eq_m) or al_truthy(xa_air_r17sp_mem_i(ne_m.get(x0), 0))))) else None))
            if (not (fold_v is None)):
                ni = xa_air_mk_inst(
                    ds,
                    "l.eq",
                    (
                        [[sym("imm-i"), 0], [sym("imm-i"), 0]]
                        if al_eq(fold_v, sym("b1-t"))
                        else [[sym("imm-i"), 0], [sym("imm-i"), 1]]
                    ),
                    None,
                    xa_air_inst_src(ins),
                    None
                )
                return xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, map_put(def_m, dnm, ni), href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, cons(ni, acc), True)
            elif al_truthy(sub_ok):
                ni = xa_air_mk_inst(ds, op, [nth(0, xas), nth(1, xas)], None, xa_air_inst_src(ins), None)
                return xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, map_put(def_m, dnm, ni), href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, cons(ni, acc), True)
            else:
                return xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, cons(ins, acc), chg)
        elif (al_truthy(one_d) and
            al_equal(op, "l.sar") and
            al_equal(dty, "i64") and
            al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(1, as_)), 3)):
            xi = def_m.get(xa_air_v_op_arg1(nth(0, as_)))
            xop = ("" if (xi is None) else str(xa_air_inst_op(xi)))
            xas = (None if (xi is None) else xa_air_inst_args(xi))
            ni = (
                (
                    lambda k2:
                        (
                            lambda shi:
                                (
                                    (
                                        lambda wnm:
                                            (
                                                lambda dk:
                                                    (
                                                        lambda delta:
                                                            (
                                                                xa_air_mk_inst(ds, xop, [[sym("var"), wnm], [sym("imm-i"), dk]], None, xa_air_inst_src(ins), None)
                                                                if ((wnm in s61_m) and
                                                                    (al_num_eq(delta, 0) or ((delta < 0) and (delta >= -1024) and (wnm in nn_m))))
                                                                else None
                                                            )
                                                    )((al_wrap((0 - dk)) if al_equal(xop, "l.sub") else dk))
                                            )((k2 >> 3))
                                    )(xa_air_v_op_arg1(nth(0, xa_air_inst_args(shi))))
                                    if (al_num_eq((k2 & 7), 0) and
                                        (k2 >= -8192) and
                                        (k2 <= 8192) and
                                        (not (shi is None)) and
                                        al_equal(str(xa_air_inst_op(shi)), "l.shl") and
                                        al_num_eq(xa_list_len(xa_air_inst_args(shi)), 2) and
                                        al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(shi))), sym("var")) and
                                        al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(shi))), sym("imm-i")) and
                                        al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(shi))), 3))
                                    else None
                                )
                        )(def_m.get(xa_air_v_op_arg1(nth(0, xas))))
                )(xa_air_v_op_arg1(nth(1, xas)))
                if ((al_equal(xop, "l.sub") or al_equal(xop, "l.add")) and
                    al_num_eq(xa_list_len(xas), 2) and
                    al_eq(xa_air_v_op_tag(nth(0, xas)), sym("var")) and
                    al_eq(xa_air_v_op_tag(nth(1, xas)), sym("imm-i")) and
                    al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, xas)))))
                else None
            )
            if (not (ni is None)):
                return xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, map_put(def_m, dnm, ni), href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, cons(ni, acc), True)
            else:
                return xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, cons(ins, acc), chg)
        elif (al_truthy(xa_air_r17sp_pure_op_p(op)) or al_equal(op, "l.load") or al_equal(op, "l.loadx")):
            return xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, ld_m, st_m, sub_m, cons(ins, acc), chg)
        else:
            return xa_air_r22_fold_iv(iv, al_wrap((i + 1)), n, vt, def_m, href_m, s61_m, eq_m, ne_m, nn_m, {}, {}, sub_m, cons(ins, acc), chg)

# RPO walk for R22-A across all blocks of a function.
# local
def xa_air_r22_rpo(rpo, blks: list[Any], bi, preds_m, idom, vt, def_m, href_m, iref_m, s61_m, nb: int, out_m, sub_m, edits, chg):
    if (rpo is None):
        return [xa_air_r2_apply_edits(blks, 0, nb, edits, None), sub_m, chg]
    else:
        b = head(rpo)
        blk = al_vec_ref(blks, b)
        iv = xa_air_blk_insts(blk)
        es = xa_air_r22_edge_st(b, blks, bi, preds_m, def_m, vt, iref_m, out_m, idom)
        r = xa_air_r22_fold_iv(iv, 0, al_len(iv), vt, def_m, href_m, s61_m, nth(0, es), nth(1, es), nth(2, es), nth(3, es), nth(4, es), sub_m, None, None)
        bchg = nth(5, r)
        edits1 = (
            map_put(edits, b, xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            ))
            if al_truthy(bchg)
            else edits
        )
        ost = [nth(0, es), nth(1, es), nth(2, es), nth(2, r), nth(3, r)]
        return xa_air_r22_rpo(tail(rpo), blks, bi, preds_m, idom, vt, nth(1, r), href_m, iref_m, s61_m, nb, map_put(out_m, b, ost), nth(4, r), edits1, (chg if al_truthy(chg) else bchg))

# Extract `(len-is N)` when facts list `fs` carries both `(kind i32-vec)` and `(len-is N)` (`N > 0`), else -1.
# local
def xa_air_r22_facts_i32len(fs, has_k, n: int) -> int:
    if (fs is None):
        if (al_truthy(has_k) and (n > 0)):
            return n
        else:
            return -1
    elif (pairp(head(fs)) and
        al_equal(str(head(head(fs))), "kind") and
        pairp(tail(head(fs))) and
        al_equal(str(head(tail(head(fs)))), "i32-vec")):
        return xa_air_r22_facts_i32len(tail(fs), True, n)
    elif (pairp(head(fs)) and
        al_equal(str(head(head(fs))), "len-is") and
        pairp(tail(head(fs))) and
        al_truthy(xa_air_s3_fixnum_p(head(tail(head(fs))))) and
        (head(tail(head(fs))) > 0)):
        return xa_air_r22_facts_i32len(tail(fs), has_k, head(tail(head(fs))))
    else:
        return xa_air_r22_facts_i32len(tail(fs), has_k, n)

# Find `(kind i32-vec) (len-is N)` in parameter list `ps` for `base`, else -1.
# local
def xa_air_r22_param_i32len(ps, base: str) -> int:
    if (ps is None):
        return -1
    elif al_equal(xa_air_v_param_name(head(ps)), base):
        return xa_air_r22_facts_i32len(xa_air_v_param_facts(head(ps)), None, -1)
    else:
        return xa_air_r22_param_i32len(tail(ps), base)

# Proven `i32-vec` length of `base` dominating block `b1`, or -1.
# local
def xa_air_r22_i32v_len(fn, blks: list[Any], base: str, b1: int, vt, def_m, idom, nb: int) -> int:
    pl = xa_air_r22_param_i32len(xa_air_fn_params(fn), base)
    if (pl > 0):
        return pl
    else:
        ve = vt.get(base)
        db = (-1 if (ve is None) else nth(3, ve))
        if ((not numberp(db)) or
            (db < 0) or
            (not (al_num_eq(db, b1) or al_truthy(xa_air_r1_dom_p(db, b1, idom, nb))))):
            return -1
        else:
            bpl = xa_air_r22_param_i32len(xa_air_blk_params(al_vec_ref(blks, db)), base)
            if (bpl > 0):
                return bpl
            else:
                ins = def_m.get(base)
                if (ins is None):
                    return -1
                else:
                    return xa_air_r22_facts_i32len(xa_air_inst_facts(ins), None, -1)

# True when instruction `ins` in `B2` is safe to speculate into `B1` (pure non-trapping ALU/cast or proven-in-bounds `i32-vec` load).
# local
def xa_air_r22_za_inst_ok_p(ins, fn, blks: list[Any], b1: int, vt, def_m, idom, nb: int, rm) -> bool:
    op = str(xa_air_inst_op(ins))
    as_ = xa_air_inst_args(ins)
    if ((not (xa_air_inst_attrs(ins) is None)) or (not (xa_air_inst_facts(ins) is None))):
        return None
    elif (al_equal(op, "l.sext") or
        al_equal(op, "l.zext") or
        al_equal(op, "l.trunc") or
        al_equal(op, "l.add") or
        al_equal(op, "l.sub") or
        al_equal(op, "l.and") or
        al_equal(op, "l.or") or
        al_equal(op, "l.xor") or
        al_equal(op, "l.shl") or
        al_equal(op, "l.sar") or
        al_equal(op, "l.shr") or
        al_equal(op, "l.eq") or
        al_equal(op, "l.ne")):
        return True
    elif (al_equal(op, "l.load") and
        al_num_eq(xa_list_len(as_), 3) and
        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
        al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i32") and
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
        al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) and
        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(2, as_))))):
        disp = xa_air_v_op_arg1(nth(2, as_))
        blen = xa_air_r22_i32v_len(fn, blks, xa_air_v_op_arg1(nth(1, as_)), b1, vt, def_m, idom, nb)
        return (
            al_bool((blen > 0)) and
            (
                al_bool((blen <= 268435455)) and
                (
                    al_bool((disp >= 11)) and
                    (
                        al_bool(al_num_eq((al_wrap((disp - 11)) & 3), 0)) and
                        al_bool(((al_wrap((disp - 11)) >> 2) < blen))
                    )
                )
            )
        )
    elif (al_equal(op, "l.loadx") and
        al_num_eq(xa_list_len(as_), 5) and
        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
        al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i32") and
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
        al_eq(xa_air_v_op_tag(nth(2, as_)), sym("var")) and
        al_eq(xa_air_v_op_tag(nth(3, as_)), sym("imm-i")) and
        al_equal(xa_air_v_op_arg1(nth(3, as_)), 4) and
        al_eq(xa_air_v_op_tag(nth(4, as_)), sym("imm-i")) and
        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(4, as_))))):
        disp = xa_air_v_op_arg1(nth(4, as_))
        blen = xa_air_r22_i32v_len(fn, blks, xa_air_v_op_arg1(nth(1, as_)), b1, vt, def_m, idom, nb)
        irg = rm.get(xa_air_v_op_arg1(nth(2, as_)))
        return (
            al_bool((blen > 0)) and
            (
                al_bool((blen <= 268435455)) and
                (
                    al_bool((disp >= 11)) and
                    (
                        al_bool(al_num_eq((al_wrap((disp - 11)) & 3), 0)) and
                        (
                            pairp(irg) and
                            (
                                al_bool((head(irg) >= 0)) and
                                (
                                    al_bool((tail(irg) <= 268435455)) and
                                    al_bool((al_wrap(((al_wrap((disp - 11)) >> 2) + tail(irg))) < blen))
                                )
                            )
                        )
                    )
                )
            )
        )
    else:
        return None

# Check all instructions `i..lim-1` in `iv` are safe to speculate into `b1`.
# local
def xa_air_r22_za_iv_ok_p(iv: list[Any], i: int, lim: int, fn, blks: list[Any], b1: int, vt, def_m, idom, nb: int, rm) -> bool:
    if (i >= lim):
        return True
    elif (not al_truthy(xa_air_r22_za_inst_ok_p(al_vec_ref(iv, i), fn, blks, b1, vt, def_m, idom, nb, rm))):
        return None
    else:
        return xa_air_r22_za_iv_ok_p(iv, al_wrap((i + 1)), lim, fn, blks, b1, vt, def_m, idom, nb, rm)

# Extract `v` when `ins` is plain `(= (cnm b1) (l.eq v (i 0)))` with `v` an `i64` var, else `""`.
# local
def xa_air_r22_za_eq0_var(ins, cnm: str, vt) -> str:
    ds = xa_air_inst_dsts(ins)
    as_ = xa_air_inst_args(ins)
    if ((xa_air_inst_attrs(ins) is None) and
        (xa_air_inst_facts(ins) is None) and
        al_equal(str(xa_air_inst_op(ins)), "l.eq") and
        pairp(ds) and
        (tail(ds) is None) and
        al_equal(xa_air_v_dst_name(head(ds)), cnm) and
        al_equal(str(xa_air_v_param_type(head(ds))), "b1") and
        al_num_eq(xa_list_len(as_), 2) and
        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
        al_equal(str(xa_air_v_op_type(nth(0, as_), vt)), "i64") and
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
        al_equal(xa_air_v_op_arg1(nth(1, as_)), 0)):
        return xa_air_v_op_arg1(nth(0, as_))
    else:
        return ""

# Collect elements `i..lim-1` of `iv` onto `acc`, replacing `(l.sext (type i64) x_i32)` with `(l.zext (type i64) x_i32)`
# in-place when its dest equals `ztarget` (and `ztarget` has single use, so x86-64 fuses directly into `op 42`/`135`!).
# local
def xa_air_r22_za_take_z(iv: list[Any], i: int, lim: int, ztarget: str, vt, acc):
    if (i >= lim):
        return acc
    else:
        ins = al_vec_ref(iv, i)
        ds = xa_air_inst_dsts(ins)
        as_ = xa_air_inst_args(ins)
        ni = (
            xa_air_mk_inst(ds, "l.zext", as_, None, xa_air_inst_src(ins), None)
            if ((not al_equal(ztarget, "")) and
                (xa_air_inst_attrs(ins) is None) and
                (xa_air_inst_facts(ins) is None) and
                al_equal(str(xa_air_inst_op(ins)), "l.sext") and
                pairp(ds) and
                (tail(ds) is None) and
                al_equal(xa_air_v_dst_name(head(ds)), ztarget) and
                al_num_eq(xa_list_len(as_), 2) and
                al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
                al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i64") and
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
                al_equal(str(xa_air_v_op_type(nth(1, as_), vt)), "i32"))
            else ins
        )
        return xa_air_r22_za_take_z(iv, al_wrap((i + 1)), lim, ztarget, vt, cons(ni, acc))

# True when `b1` is itself a non-entry continuation of a short-circuit chain targeting `f-op`
# (sole pred `p0` ends in `(br _ (blk b1) f-op)`), preserving the primary fast filter on `p0`.
# local
def xa_air_r22_za_chained_p(b1: int, blks: list[Any], preds_m, f_op) -> bool:
    ps1 = preds_m.get(b1)
    if (not (pairp(ps1) and (tail(ps1) is None))):
        return None
    else:
        p0 = head(ps1)
        tm0 = xa_air_blk_term(al_vec_ref(blks, p0))
        tas0 = (None if (tm0 is None) else xa_air_term_args(tm0))
        return (
            al_bool((not (tm0 is None))) and
            (
                al_equal(str(xa_air_term_op(tm0)), "br") and
                (al_bool(al_num_eq(xa_list_len(tas0), 3)) and al_equal(nth(2, tas0), f_op))
            )
        )

# RPO pass collapsing `(v1 == 0) && (v2 == 0)` -> `((v1 | v2) == 0)` across sole-pred pure/in-bounds `B1 -> B2`
# when `B1` is already a chained arm (`A && B && C` -> `A && ((B | C) == 0)`), rewriting single-use `l.sext(i32)`
# in-place to zero-extending `l.zext(i32)` so x86-64 emits 1-cycle zero-STLF `op 42`/`op 135`.
# local
def xa_air_r22_za_rpo(rpo, fn, blks: list[Any], bi, preds_m, idom, vt, def_m, uc_m, iref_m, nb: int, rm_entry, out_rm_m, edits, merged, fid: int, chg):
    if (rpo is None):
        return cons((xa_air_r2_apply_edits(blks, 0, nb, edits, None) if al_truthy(chg) else blks), chg)
    else:
        b1 = head(rpo)
        blk1 = al_vec_ref(blks, b1)
        iv1 = xa_air_blk_insts(blk1)
        n1 = al_len(iv1)
        rm_in = (
            rm_entry
            if al_num_eq(b1, 0)
            else xa_air_r20_rf_edge_rm(b1, blks, bi, preds_m, def_m, vt, out_rm_m, idom)
        )
        rm0 = xa_air_r18rf_seed_params(xa_air_blk_params(blk1), rm_in)
        tm1 = xa_air_blk_term(blk1)
        tas1 = (None if (tm1 is None) else xa_air_term_args(tm1))
        ok1 = (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            xa_air_r22_za_chained_p(b1, blks, preds_m, nth(2, tas1))
                                            if al_eq(xa_air_v_op_tag(nth(2, tas1)), sym("blk-ref"))
                                            else None
                                        )
                                        if (xa_air_v_op_arg2(nth(1, tas1)) is None)
                                        else None
                                    )
                                    if al_eq(xa_air_v_op_tag(nth(1, tas1)), sym("blk-ref"))
                                    else None
                                )
                                if al_eq(xa_air_v_op_tag(nth(0, tas1)), sym("var"))
                                else None
                            )
                            if al_num_eq(xa_list_len(tas1), 3)
                            else None
                        )
                        if al_equal(str(xa_air_term_op(tm1)), "br")
                        else None
                    )
                    if (not (tm1 is None))
                    else None
                )
                if (n1 >= 1)
                else None
            )
            if (not (b1 in merged))
            else None
        )
        c1nm = (xa_air_v_op_arg1(nth(0, tas1)) if al_truthy(ok1) else "")
        v1nm = (
            xa_air_r22_za_eq0_var(al_vec_ref(iv1, al_wrap((n1 - 1))), c1nm, vt)
            if (al_truthy(ok1) and al_equal(uc_m.get(c1nm), 1))
            else ""
        )
        b2 = (bi.get(str(xa_air_v_op_arg1(nth(1, tas1)))) if (not al_equal(v1nm, "")) else None)
        ps2 = (None if (b2 is None) else preds_m.get(b2))
        blk2 = (
            al_vec_ref(blks, b2)
            if ((not (b2 is None)) and
                (not al_num_eq(b2, b1)) and
                (not (b2 in merged)) and
                pairp(ps2) and
                (tail(ps2) is None) and
                al_num_eq(head(ps2), b1))
            else None
        )
        b2nm = ("" if (blk2 is None) else str(xa_air_blk_name(blk2)))
        iv2 = (None if (blk2 is None) else xa_air_blk_insts(blk2))
        n2 = (0 if (iv2 is None) else al_len(iv2))
        tm2 = (None if (blk2 is None) else xa_air_blk_term(blk2))
        tas2 = (None if (tm2 is None) else xa_air_term_args(tm2))
        ok2 = (
            al_bool((not (blk2 is None))) and
            (
                al_bool((xa_air_blk_params(blk2) is None)) and
                (
                    al_bool((not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk2), "handler")))) and
                    (
                        al_bool((not (b2nm in iref_m))) and
                        (
                            al_bool((n2 >= 1)) and
                            (
                                al_bool((n2 <= 4)) and
                                (
                                    al_bool((not (tm2 is None))) and
                                    (
                                        al_equal(str(xa_air_term_op(tm2)), "br") and
                                        (
                                            al_bool(al_num_eq(xa_list_len(tas2), 3)) and
                                            (
                                                al_eq(xa_air_v_op_tag(nth(0, tas2)), sym("var")) and
                                                (
                                                    al_eq(xa_air_v_op_tag(nth(1, tas2)), sym("blk-ref")) and
                                                    (
                                                        al_equal(nth(2, tas2), nth(2, tas1)) and
                                                        al_bool((not al_equal(str(xa_air_v_op_arg1(nth(1, tas2))), b2nm)))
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
        c2nm = (xa_air_v_op_arg1(nth(0, tas2)) if al_truthy(ok2) else "")
        v2nm = (
            xa_air_r22_za_eq0_var(al_vec_ref(iv2, al_wrap((n2 - 1))), c2nm, vt)
            if (al_truthy(ok2) and al_equal(uc_m.get(c2nm), 1))
            else ""
        )
        fire = (
            xa_air_r22_za_iv_ok_p(iv2, 0, al_wrap((n2 - 1)), fn, blks, b1, vt, def_m, idom, nb, rm0)
            if (not al_equal(v2nm, ""))
            else None
        )
        if (not al_truthy(fire)):
            return xa_air_r22_za_rpo(tail(rpo), fn, blks, bi, preds_m, idom, vt, def_m, uc_m, iref_m, nb, rm_entry, map_put(out_rm_m, b1, rm0), edits, merged, fid, chg)
        else:
            src2 = xa_air_inst_src(al_vec_ref(iv2, al_wrap((n2 - 1))))
            z1 = (v1nm if al_equal(uc_m.get(v1nm), 1) else "")
            z2 = (v2nm if al_equal(uc_m.get(v2nm), 1) else "")
            p1 = xa_air_r22_za_take_z(iv1, 0, al_wrap((n1 - 1)), z1, vt, None)
            p2 = xa_air_r22_za_take_z(iv2, 0, al_wrap((n2 - 1)), z2, vt, p1)
            fr = xa_air_opt_fresh_var("_r22zo_", fid, vt)
            ornm = head(fr)
            fid1 = tail(fr)
            i_or = xa_air_mk_inst([[ornm, "i64"]], "l.or", [[sym("var"), v1nm], [sym("var"), v2nm]], None, src2, None)
            i_eq = xa_air_mk_inst([[c2nm, "b1"]], "l.eq", [[sym("var"), ornm], [sym("imm-i"), 0]], None, src2, None)
            niv1 = xa_air_list_to_vec(reverse(cons(i_eq, cons(i_or, p2))))
            nb1 = xa_air_mk_blk(b1, xa_air_blk_name(blk1), xa_air_blk_params(blk1), niv1, tm2, xa_air_blk_attrs(blk1))
            return xa_air_r22_za_rpo(tail(rpo), fn, blks, bi, preds_m, idom, vt, def_m, uc_m, iref_m, nb, rm_entry, map_put(out_rm_m, b1, rm0), map_put(edits, b1, nb1), map_put(map_put(merged, b1, True), b2, True), fid1, True)

# General-purpose AIR-L branchless zero-and pass: collapses `(v1 == 0) && (v2 == 0)` -> `((v1 | v2) == 0)` when
# `B2` contains only pure ALU/cast or proven-in-bounds `i32-vec` loads (up to `rem` rounds).
# local
def xa_air_r22_za_rounds(fn, rem: int):
    if ((rem <= 0) or (not al_truthy(xa_air_opt_loop_enabled_p(fn)))):
        return fn
    else:
        blks = xa_air_fn_blocks(fn)
        nb = al_len(blks)
        vt = xa_air_fn_valtbl(fn)
        bi = xa_air_fn_blkidx(fn)
        pri = xa_air_opt_blks_pri(blks, bi)
        preds_m = nth(0, pri)
        rpo = nth(1, pri)
        idom = nth(2, pri)
        if (not al_num_eq(xa_list_len(rpo), nb)):
            return fn
        else:
            def_m = nth(0, xa_air_r1_scan_blks(blks, 0, nb, {}, {}, {}, {}))
            uc_m = xa_air_opt_count_uses_blks(blks, 0, nb, {})
            iref_m = xa_air_r22_iref_blks(blks, 0, nb, {})
            rm0 = xa_air_r18rf_seed_params(xa_air_fn_params(fn), {})
            r = xa_air_r22_za_rpo(rpo, fn, blks, bi, preds_m, idom, vt, def_m, uc_m, iref_m, nb, rm0, {}, {}, {}, 0, None)
            if (not al_truthy(tail(r))):
                return fn
            else:
                return xa_air_r22_za_rounds(xa_air_opt_l_cfg_dce(xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn, head(r)))), al_wrap((rem - 1)))

# General-purpose AIR-L R22 pass: dominated `l.eq`/`l.ne` folding, `(l.sub x C) == 0 -> x == C`,
# 61-bit all-`sar-3` loop-param unbox, alias-free self-store DSE / forwarding, and branchless zero-and collapse.
def xa_air_opt_r22_fn(fn):
    f1 = (
        fn
        if (not al_truthy(xa_air_opt_loop_enabled_p(fn)))
        else (
            lambda blks:
                (
                    lambda nb:
                        (
                            lambda vt:
                                (
                                    lambda bi:
                                        (
                                            lambda pri:
                                                (
                                                    lambda preds_m:
                                                        (
                                                            lambda rpo:
                                                                (
                                                                    lambda idom:
                                                                        (
                                                                            fn
                                                                            if (not al_num_eq(xa_list_len(rpo), nb))
                                                                            else (
                                                                                lambda def_m:
                                                                                    (
                                                                                        lambda href_m:
                                                                                            (
                                                                                                lambda iref_m:
                                                                                                    (
                                                                                                        lambda s61_0:
                                                                                                            (
                                                                                                                lambda s61_m:
                                                                                                                    (
                                                                                                                        lambda r:
                                                                                                                            (
                                                                                                                                fn
                                                                                                                                if (not al_truthy(nth(2, r)))
                                                                                                                                else (
                                                                                                                                    lambda __th_1:
                                                                                                                                        (
                                                                                                                                            lambda __th_2:
                                                                                                                                                (lambda __th_3: xa_air_opt_l_cfg_dce(__th_3))(xa_air_opt_l_fn_core(__th_2))
                                                                                                                                        )(xa_air_opt_rebuild_fn(fn, __th_1))
                                                                                                                                )((
                                                                                                                                        nth(0, r)
                                                                                                                                        if al_num_eq(al_len(nth(1, r)), 0)
                                                                                                                                        else xa_air_opt_apply_subst_blks(nth(0, r), 0, nb, nth(1, r), None)
                                                                                                                                    ))
                                                                                                                            )
                                                                                                                    )(xa_air_r22_rpo(rpo, blks, bi, preds_m, idom, vt, def_m, href_m, iref_m, s61_m, nb, {}, {}, {}, None))
                                                                                                            )(xa_air_r22_s61_params(blks, 0, nb, iref_m, s61_0))
                                                                                                    )(xa_air_r22_s61_blks(blks, 0, nb, vt, xa_air_r22_seed_s61_ps(xa_air_fn_params(fn), {})))
                                                                                            )(xa_air_r22_iref_blks(blks, 0, nb, {}))
                                                                                    )(xa_air_r18_href_blks(blks, 0, nb, {}))
                                                                            )(nth(0, xa_air_r1_scan_blks(blks, 0, nb, {}, {}, {}, {})))
                                                                        )
                                                                )(nth(2, pri))
                                                        )(nth(1, pri))
                                                )(nth(0, pri))
                                        )(xa_air_opt_blks_pri(blks, bi))
                                )(xa_air_fn_blkidx(fn))
                        )(xa_air_fn_valtbl(fn))
                )(al_len(blks))
        )(xa_air_fn_blocks(fn))
    )
    return xa_air_r22_za_rounds(f1, 2)

# Tail-recursive worklist walk over `br` condition conjuncts (`l.ne _ 0`, `l.and`, `l.zext`), recording
# `i64` `(l.gt (l.add y 8*m) y)` (`m >= 1`) and `(l.lt (l.sub z 8*d) z)` (`d >= 1`) overflow guards true at `tid` in `ovf-m`.
# local
def xa_air_r1_ovf_walk(wl, tid: int, def_m, vt, ovf_m):
    if (wl is None):
        return ovf_m
    else:
        it = head(wl)
        rest = tail(wl)
        cn = head(it)
        d = tail(it)
        ins = (None if (d <= 0) else def_m.get(cn))
        if (ins is None):
            return xa_air_r1_ovf_walk(rest, tid, def_m, vt, ovf_m)
        else:
            op = str(xa_air_inst_op(ins))
            as_ = xa_air_inst_args(ins)
            d1 = al_wrap((d - 1))
            if (al_equal(op, "l.ne") and
                al_num_eq(xa_list_len(as_), 2) and
                al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
                al_equal(nth(1, as_), [sym("imm-i"), 0])):
                return xa_air_r1_ovf_walk(cons(cons(xa_air_v_op_arg1(nth(0, as_)), d1), rest), tid, def_m, vt, ovf_m)
            elif (al_equal(op, "l.zext") and
                al_num_eq(xa_list_len(as_), 2) and
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))):
                return xa_air_r1_ovf_walk(cons(cons(xa_air_v_op_arg1(nth(1, as_)), d1), rest), tid, def_m, vt, ovf_m)
            elif (al_equal(op, "l.and") and al_num_eq(xa_list_len(as_), 2)):
                w1 = (
                    cons(cons(xa_air_v_op_arg1(nth(1, as_)), d1), rest)
                    if al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))
                    else rest
                )
                w2 = (
                    cons(cons(xa_air_v_op_arg1(nth(0, as_)), d1), w1)
                    if al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var"))
                    else w1
                )
                return xa_air_r1_ovf_walk(w2, tid, def_m, vt, ovf_m)
            elif (al_equal(op, "l.gt") and
                al_num_eq(xa_list_len(as_), 2) and
                al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))):
                ai = def_m.get(xa_air_v_op_arg1(nth(0, as_)))
                y = xa_air_v_op_arg1(nth(1, as_))
                aas = (
                    xa_air_inst_args(ai)
                    if ((not (ai is None)) and
                        al_equal(str(xa_air_inst_op(ai)), "l.add") and
                        al_equal(str(xa_air_v_param_type(head(xa_air_inst_dsts(ai)))), "i64") and
                        al_equal(str(xa_air_v_val_type(y, vt)), "i64"))
                    else None
                )
                m1 = (
                    map_put(ovf_m, y, cons([sym("gt"), tid, (xa_air_v_op_arg1(nth(1, aas)) >> 3)], ovf_m.get(y)))
                    if (al_num_eq(xa_list_len(aas), 2) and
                        al_eq(xa_air_v_op_tag(nth(0, aas)), sym("var")) and
                        al_equal(xa_air_v_op_arg1(nth(0, aas)), y) and
                        al_eq(xa_air_v_op_tag(nth(1, aas)), sym("imm-i")) and
                        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, aas)))) and
                        (xa_air_v_op_arg1(nth(1, aas)) > 0) and
                        al_num_eq((xa_air_v_op_arg1(nth(1, aas)) & 7), 0))
                    else ovf_m
                )
                return xa_air_r1_ovf_walk(rest, tid, def_m, vt, m1)
            elif (al_equal(op, "l.lt") and
                al_num_eq(xa_list_len(as_), 2) and
                al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))):
                y = xa_air_v_op_arg1(nth(0, as_))
                z = xa_air_v_op_arg1(nth(1, as_))
                si = def_m.get(y)
                sas = (
                    xa_air_inst_args(si)
                    if ((not (si is None)) and
                        al_equal(str(xa_air_inst_op(si)), "l.sub") and
                        al_equal(str(xa_air_v_param_type(head(xa_air_inst_dsts(si)))), "i64") and
                        al_equal(str(xa_air_v_val_type(z, vt)), "i64"))
                    else None
                )
                m1 = (
                    map_put(ovf_m, y, cons([sym("sub"), tid, (xa_air_v_op_arg1(nth(1, sas)) >> 3), z], ovf_m.get(y)))
                    if (al_num_eq(xa_list_len(sas), 2) and
                        al_eq(xa_air_v_op_tag(nth(0, sas)), sym("var")) and
                        al_equal(xa_air_v_op_arg1(nth(0, sas)), z) and
                        al_eq(xa_air_v_op_tag(nth(1, sas)), sym("imm-i")) and
                        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, sas)))) and
                        (xa_air_v_op_arg1(nth(1, sas)) > 0) and
                        al_num_eq((xa_air_v_op_arg1(nth(1, sas)) & 7), 0))
                    else ovf_m
                )
                return xa_air_r1_ovf_walk(rest, tid, def_m, vt, m1)
            else:
                return xa_air_r1_ovf_walk(rest, tid, def_m, vt, ovf_m)

# Collect single-pred signed `l.lt` branch facts (`x -> (list (tid . y) ...)`) and overflow guards into `(lt-m . ovf-m)`.
def xa_air_r1_collect_lt(blocks: list[Any], b: int, nb: int, blkidx, pred_cnt, def_m, vt, m8_m, sw_m, lt_m, ovf_m):
    if (b >= nb):
        return cons(lt_m, ovf_m)
    else:
        blk = al_vec_ref(blocks, b)
        tm = xa_air_blk_term(blk)
        if ((tm is None) or (not al_equal(str(xa_air_term_op(tm)), "br"))):
            return xa_air_r1_collect_lt(blocks, al_wrap((b + 1)), nb, blkidx, pred_cnt, def_m, vt, m8_m, sw_m, lt_m, ovf_m)
        else:
            tas = xa_air_term_args(tm)
            ok = (
                al_bool(al_num_eq(xa_list_len(tas), 3)) and
                (
                    al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) and
                    al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref"))
                )
            )
            tid = (blkidx.get(xa_air_v_op_arg1(nth(1, tas))) if al_truthy(ok) else None)
            if ((tid is None) or (not al_equal(pred_cnt.get(tid), 1))):
                return xa_air_r1_collect_lt(blocks, al_wrap((b + 1)), nb, blkidx, pred_cnt, def_m, vt, m8_m, sw_m, lt_m, ovf_m)
            else:
                cn = xa_air_v_op_arg1(nth(0, tas))
                ci = def_m.get(cn)
                ovf1 = xa_air_r1_ovf_walk([cons(cn, 10)], tid, def_m, vt, ovf_m)
                lt1 = (
                    (
                        lambda vx:
                            (
                                lambda vy:
                                    (
                                        map_put(lt_m, vx, cons(cons(tid, vy), lt_m.get(vx)))
                                        if (al_equal(str(xa_air_v_val_type(vx, vt)), "i64") and
                                            al_equal(str(xa_air_v_val_type(vy, vt)), "i64") and
                                            ((vy in m8_m) or (xa_air_r1_op_sw([sym("var"), vy], sw_m) <= 61)))
                                        else lt_m
                                    )
                            )(xa_air_v_op_arg1(nth(1, xa_air_inst_args(ci))))
                    )(xa_air_v_op_arg1(nth(0, xa_air_inst_args(ci))))
                    if ((not (ci is None)) and
                        al_equal(str(xa_air_inst_op(ci)), "l.lt") and
                        al_num_eq(xa_list_len(xa_air_inst_args(ci)), 2) and
                        al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(ci))), sym("var")) and
                        al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(ci))), sym("var")))
                    else lt_m
                )
                return xa_air_r1_collect_lt(blocks, al_wrap((b + 1)), nb, blkidx, pred_cnt, def_m, vt, m8_m, sw_m, lt1, ovf1)

# Proven positive signed headroom (in raw fixnum steps `k >= 1`) for `y` at block `b` from `ovf-m` (depth-bounded).
# On raw path (`raw-p` true), only look up `ovf-m` (8x tagged units) after unwrapping explicit `i64` `(l.sar y0 3)`.
# local
def xa_air_r1_y_headroom(y, b: int, raw_p, def_m, ovf_m, idom, nb: int, d: int):
    if (d <= 0):
        return 1
    else:
        yi = (def_m.get(y) if al_truthy(raw_p) else None)
        yas = (
            xa_air_inst_args(yi)
            if ((not (yi is None)) and
                al_equal(str(xa_air_inst_op(yi)), "l.sar") and
                al_equal(str(xa_air_v_param_type(head(xa_air_inst_dsts(yi)))), "i64"))
            else None
        )
        y0 = (y if (not al_truthy(raw_p)) else (xa_air_v_op_arg1(nth(0, yas)) if (al_num_eq(xa_list_len(yas), 2) and
            al_eq(xa_air_v_op_tag(nth(0, yas)), sym("var")) and
            al_equal(nth(1, yas), [sym("imm-i"), 3])) else None))
        if (y0 is None):
            return 1
        else:
            return xa_air_r1_yh_scan(ovf_m.get(y0), b, def_m, ovf_m, idom, nb, d, 1)

# Scan `ovf-m` entries for tagged `y0`, taking the maximum signed headroom proven by dominating guards.
# local
def xa_air_r1_yh_scan(es, b: int, def_m, ovf_m, idom, nb: int, d: int, best: int):
    if (es is None):
        return best
    else:
        e = head(es)
        tag = nth(0, e)
        tb = nth(1, e)
        if (not al_truthy(xa_air_r1_dom_p(tb, b, idom, nb))):
            return xa_air_r1_yh_scan(tail(es), b, def_m, ovf_m, idom, nb, d, best)
        else:
            h = (
                al_wrap((nth(2, e) + 1))
                if al_eq(tag, sym("gt"))
                else al_wrap((nth(2, e) + xa_air_r1_y_headroom(nth(3, e), b, None, def_m, ovf_m, idom, nb, al_wrap((d - 1)))))
            )
            return xa_air_r1_yh_scan(tail(es), b, def_m, ovf_m, idom, nb, d, (h if (h > best) else best))

# True when `v` has a dominating `(l.lt v y)` at block `b` with proven signed headroom `>= k`.
# On raw path (`raw-p` true), require `sw(y) <= 61` (never accept `m8-m`-only tagged bounds).
def xa_air_r1_lt_ok_p(es, k: int, b: int, raw_p, sw_m, def_m, ovf_m, idom, nb: int):
    if (es is None):
        return None
    elif al_truthy((
        lambda vy:
            (
                (
                    (al_bool((not al_truthy(raw_p))) or al_bool((xa_air_r1_op_sw([sym("var"), vy], sw_m) <= 61))) and
                    (
                        al_bool(al_num_eq(k, 1)) or
                        (
                            (al_bool((not al_truthy(raw_p))) and al_bool((xa_air_r1_op_sw([sym("var"), vy], sw_m) <= 61))) or
                            al_bool((xa_air_r1_y_headroom(vy, b, raw_p, def_m, ovf_m, idom, nb, 3) >= k))
                        )
                    )
                )
                if al_truthy(xa_air_r1_dom_p(head(head(es)), b, idom, nb))
                else None
            )
    )(tail(head(es)))):
        return True
    else:
        return xa_air_r1_lt_ok_p(tail(es), k, b, raw_p, sw_m, def_m, ovf_m, idom, nb)

# True when `v` is proven `0 <= v < obj_len < 2^56` at block `b` via a dominating single-pred `l.ult` true branch.
# local
def xa_air_r1_ult_dom_p(v, b: int, ult_m, idom, nb: int):
    tb = ult_m.get(v)
    return (xa_air_r1_dom_p(tb, b, idom, nb) if (not (tb is None)) else None)

# Look up an existing dominating `(l.sar v 3)` result before `(b, idx)` without extending live ranges across unrelated blocks.
# local
def xa_air_r1_dom_s3_list(es, b: int, idx: int, self_dn, ctx):
    if (es is None):
        return None
    else:
        e = head(es)
        dn = nth(0, e)
        db = nth(1, e)
        di = nth(2, e)
        idom = ctx[4]
        nb = ctx[6]
        buse_m = ctx[8]
        pred_cnt = ctx[9]
        dom_ok = (
            (al_bool((di < idx)) if al_num_eq(db, b) else xa_air_r1_dom_p(db, b, idom, nb))
            if (not al_equal(dn, self_dn))
            else None
        )
        near_ok = (
            al_bool(al_num_eq(db, b)) or
            (
                al_bool(al_num_eq(db, 0)) or
                (al_bool((dn in buse_m.get(b))) or (al_equal(idom.get(b), db) and al_equal(pred_cnt.get(b), 1)))
            )
        )
        if (al_truthy(dom_ok) and al_truthy(near_ok)):
            return dn
        else:
            return xa_air_r1_dom_s3_list(tail(es), b, idx, self_dn, ctx)

# Look up any strictly dominating `i64` `(l.sar v 3)` result for `cmp` untagging (replaces already-live `v`).
def xa_air_r1_any_dom_s3(es, b: int, idx: int, def_m, idom, nb: int):
    if (es is None):
        return None
    else:
        e = head(es)
        dn = nth(0, e)
        db = nth(1, e)
        di = nth(2, e)
        ins = def_m.get(dn)
        if ((not (ins is None)) and
            al_equal(str(xa_air_v_param_type(head(xa_air_inst_dsts(ins)))), "i64") and
            al_truthy((al_bool((di < idx)) if al_num_eq(db, b) else xa_air_r1_dom_p(db, b, idom, nb)))):
            return dn
        else:
            return xa_air_r1_any_dom_s3(tail(es), b, idx, def_m, idom, nb)

# Shorthand lookup of a nearby dominating `(l.sar v 3)` in `ctx`.
# local
def xa_air_r1_dom_s3(v, b: int, idx: int, self_dn, ctx):
    return xa_air_r1_dom_s3_list(ctx[3].get(v), b, idx, self_dn, ctx)

# Look up a dominating `(l.sar (l.add bv 8*k1) 3)` with proven `0 <= s1 < obj_len` to reuse via `(l.add s1 (k - k1))`.
# local
def xa_air_r1_dom_s3a_list(es, k: int, b: int, idx: int, self_dn, ctx):
    if (es is None):
        return None
    else:
        e = head(es)
        s1 = nth(0, e)
        k1 = nth(1, e)
        db = nth(2, e)
        di = nth(3, e)
        dk = al_wrap((k - k1))
        dom_ok = (
            (al_bool((di < idx)) if al_num_eq(db, b) else xa_air_r1_dom_p(db, b, ctx[4], ctx[6]))
            if (not al_equal(s1, self_dn))
            else None
        )
        if (al_truthy(dom_ok) and
            (dk >= 1) and
            (dk <= 16) and
            al_truthy(xa_air_r1_ult_dom_p(s1, b, ctx[5], ctx[4], ctx[6]))):
            return [sym("bin"), "l.add", [sym("var"), s1], [sym("imm"), dk]]
        else:
            return xa_air_r1_dom_s3a_list(tail(es), k, b, idx, self_dn, ctx)

# Coefficient `k` when `op` is a linear constant multiple `qv * k` (`l.mul`, `l.shl`, or `l.add`/`l.sub`).
def xa_air_opt_lv_lin_mul(op, qv, cx, d: int):
    r = xa_air_opt_lv_u_res(op, cx[3], 0)
    fx = cx[1]
    if (d > 4):
        return None
    elif al_equal(r, qv):
        return 1
    elif (not al_truthy(xa_air_opt_licm_var_p(r))):
        return None
    else:
        return xa_air_opt_lv_lin_mul_op(xa_air_opt_loop_def_op(r, fx), xa_air_opt_loop_def_args(r, fx), qv, cx, d)

# Mutual helper for `xa-air-opt-lv-lin-mul` over binary arithmetic/shift ops.
# local
def xa_air_opt_lv_lin_mul_op(iop, as_, qv, cx, d: int):
    if (not al_num_eq(xa_list_len(as_), 2)):
        return None
    else:
        a0 = xa_air_opt_lv_u_res(nth(0, as_), cx[3], 0)
        a1 = xa_air_opt_lv_u_res(nth(1, as_), cx[3], 0)
        c0 = xa_air_opt_lv_i64_const(nth(0, as_), cx)
        c1 = xa_air_opt_lv_i64_const(nth(1, as_), cx)
        if al_equal(iop, "l.mul"):
            if (al_equal(a0, qv) and numberp(c1)):
                return c1
            elif (al_equal(a1, qv) and numberp(c0)):
                return c0
            else:
                return None
        elif al_equal(iop, "l.shl"):
            if (al_equal(a0, qv) and numberp(c1) and (c1 >= 0) and (c1 <= 30)):
                return al_wrap((1 << (c1 & 63)))
            else:
                return None
        elif (al_equal(iop, "l.add") or al_equal(iop, "l.sub")):
            k0 = xa_air_opt_lv_lin_mul(nth(0, as_), qv, cx, al_wrap((d + 1)))
            k1 = xa_air_opt_lv_lin_mul(nth(1, as_), qv, cx, al_wrap((d + 1)))
            if (numberp(k0) and numberp(k1)):
                if al_equal(iop, "l.add"):
                    return (k0 + k1)
                else:
                    return (k0 - k1)
            else:
                return None
        else:
            return None

# Candidate variable leaf inside a `lin-mul` expression `pr`.
def xa_air_opt_lv_lin_mul_root(pr, cx, d: int):
    fx = cx[1]
    pb = cx[3]
    if ((d > 4) or (not al_truthy(xa_air_opt_licm_var_p(pr)))):
        return None
    else:
        iop = xa_air_opt_loop_def_op(pr, fx)
        as_ = xa_air_opt_loop_def_args(pr, fx)
        if (al_equal(iop, "l.mul") and al_num_eq(xa_list_len(as_), 2)):
            return xa_air_opt_lv_u_res(
                nth((0 if numberp(xa_air_opt_lv_i64_const(nth(1, as_), cx)) else 1), as_),
                pb,
                0
            )
        elif (al_equal(iop, "l.shl") and al_num_eq(xa_list_len(as_), 2)):
            return xa_air_opt_lv_u_res(nth(0, as_), pb, 0)
        elif ((al_equal(iop, "l.add") or al_equal(iop, "l.sub")) and al_num_eq(xa_list_len(as_), 2)):
            return xa_air_opt_lv_lin_mul_root(xa_air_opt_lv_u_res(nth(0, as_), pb, 0), cx, al_wrap((d + 1)))
        else:
            return pr

# Match 64-bit `trunc_sdiv(x, d)` (`l.sdiv`, `l.mulh` magic multiply, or pow2 shift): returns `(x . d)` or nil.
def xa_air_opt_lv_match_sdiv(r, cx):
    fx = cx[1]
    pb = cx[3]
    iop = (xa_air_opt_loop_def_op(r, fx) if al_truthy(xa_air_opt_licm_var_p(r)) else "")
    as_ = (xa_air_opt_loop_def_args(r, fx) if al_truthy(xa_air_opt_licm_var_p(r)) else None)
    if (al_equal(iop, "l.sdiv") and al_num_eq(xa_list_len(as_), 2)):
        d = xa_air_opt_lv_i64_const(nth(1, as_), cx)
        if (numberp(d) and (d >= 2) and (d <= 2147483647)):
            return cons(xa_air_opt_lv_u_res(nth(0, as_), pb, 0), d)
        else:
            return None
    elif (al_equal(iop, "l.add") and al_num_eq(xa_list_len(as_), 2)):
        a0 = xa_air_opt_lv_u_res(nth(0, as_), pb, 0)
        a1 = xa_air_opt_lv_u_res(nth(1, as_), pb, 0)
        s0 = (
            (
                al_equal(xa_air_opt_loop_def_op(a0, fx), "l.shr") and
                al_equal(xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(a0, fx)), cx), 63)
            )
            if al_truthy(xa_air_opt_licm_var_p(a0))
            else None
        )
        s1 = (
            (
                al_equal(xa_air_opt_loop_def_op(a1, fx), "l.shr") and
                al_equal(xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(a1, fx)), cx), 63)
            )
            if al_truthy(xa_air_opt_licm_var_p(a1))
            else None
        )
        if al_truthy(s1):
            return xa_air_opt_lv_match_sdiv_mulh(a0, xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(a1, fx)), pb, 0), cx)
        elif al_truthy(s0):
            return xa_air_opt_lv_match_sdiv_mulh(a1, xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(a0, fx)), pb, 0), cx)
        else:
            return None
    elif (al_equal(iop, "l.sar") and al_num_eq(xa_list_len(as_), 2)):
        k = xa_air_opt_lv_i64_const(nth(1, as_), cx)
        sum_2 = xa_air_opt_lv_u_res(nth(0, as_), pb, 0)
        if (numberp(k) and
            (k >= 1) and
            (k <= 30) and
            al_truthy(xa_air_opt_licm_var_p(sum_2)) and
            al_equal(xa_air_opt_loop_def_op(sum_2, fx), "l.add")):
            return xa_air_opt_lv_match_sdiv_p2(xa_air_opt_loop_def_args(sum_2, fx), k, cx)
        else:
            return None
    else:
        return None

# Recover and verify constant divisor `d` from the `l.mulh` + opt `l.add x` + opt `l.sar s` half of `trunc_sdiv(x, d)`.
# local
def xa_air_opt_lv_match_sdiv_mulh(sh, x, cx):
    fx = cx[1]
    pb = cx[3]
    sop = (xa_air_opt_loop_def_op(sh, fx) if al_truthy(xa_air_opt_licm_var_p(sh)) else "")
    sas = (xa_air_opt_loop_def_args(sh, fx) if al_truthy(xa_air_opt_licm_var_p(sh)) else None)
    has_s = (
        al_equal(sop, "l.sar") and
        (al_bool(al_num_eq(xa_list_len(sas), 2)) and numberp(xa_air_opt_lv_i64_const(nth(1, sas), cx)))
    )
    s = (xa_air_opt_lv_i64_const(nth(1, sas), cx) if al_truthy(has_s) else 0)
    mid = (xa_air_opt_lv_u_res(nth(0, sas), pb, 0) if al_truthy(has_s) else sh)
    mas = (
        xa_air_opt_loop_def_args(mid, fx)
        if (al_truthy(xa_air_opt_licm_var_p(mid)) and al_equal(xa_air_opt_loop_def_op(mid, fx), "l.add"))
        else None
    )
    add_x = (
        al_bool(al_num_eq(xa_list_len(mas), 2)) and
        (
            al_equal(xa_air_opt_lv_u_res(nth(0, mas), pb, 0), x) or
            al_equal(xa_air_opt_lv_u_res(nth(1, mas), pb, 0), x)
        )
    )
    mh = (mid if (not al_truthy(add_x)) else (xa_air_opt_lv_u_res(nth(1, mas), pb, 0) if al_equal(xa_air_opt_lv_u_res(nth(0, mas), pb, 0), x) else xa_air_opt_lv_u_res(nth(0, mas), pb, 0)))
    if (not ((s >= 0) and
        (s <= 62) and
        al_truthy(xa_air_opt_licm_var_p(mh)) and
        al_equal(xa_air_opt_loop_def_op(mh, fx), "l.mulh"))):
        return None
    else:
        ha = xa_air_opt_loop_def_args(mh, fx)
        h0 = xa_air_opt_lv_u_res(nth(0, ha), pb, 0)
        h1 = xa_air_opt_lv_u_res(nth(1, ha), pb, 0)
        ms = (xa_air_opt_lv_i64_const(h1, cx) if al_equal(h0, x) else (xa_air_opt_lv_i64_const(h0, cx) if al_equal(h1, x) else None))
        if ((not numberp(ms)) or (not al_eq(al_bool((ms < 0)), add_x))):
            return None
        else:
            mu = ((ms + 18446744073709551616) if (ms < 0) else ms)
            d = (al_div((xa_air_opt_lv_pow2(al_wrap((64 + s)), 1) + (mu - 1)), mu) if (mu > 0) else 0)
            mg = (xa_air_opt_sdiv_magic(d) if ((d >= 3) and (d <= 2147483647)) else None)
            if (pairp(mg) and al_num_eq(head(mg), s) and al_num_eq(xa_air_opt_i64_wrap(tail(mg)), ms)):
                return cons(x, d)
            else:
                return None

# Match power-of-2 `trunc_sdiv(x, 2^k)` sign-rounding addend.
# local
def xa_air_opt_lv_match_sdiv_p2(as_, k: int, cx):
    fx = cx[1]
    pb = cx[3]
    a0 = xa_air_opt_lv_u_res(nth(0, as_), pb, 0)
    a1 = xa_air_opt_lv_u_res(nth(1, as_), pb, 0)
    if al_truthy(xa_air_opt_lv_sdiv_p2_adj(a1, a0, k, fx, pb, cx)):
        return cons(a0, al_wrap((1 << (k & 63))))
    elif al_truthy(xa_air_opt_lv_sdiv_p2_adj(a0, a1, k, fx, pb, cx)):
        return cons(a1, al_wrap((1 << (k & 63))))
    else:
        return None

# True when `adj` is the sign-rounding bias of `trunc_sdiv(x, 2^k)`.
# local
def xa_air_opt_lv_sdiv_p2_adj(adj, x, k: int, fx, pb, cx):
    if (not (al_truthy(xa_air_opt_licm_var_p(adj)) and al_equal(xa_air_opt_loop_def_op(adj, fx), "l.shr"))):
        return None
    else:
        as_ = xa_air_opt_loop_def_args(adj, fx)
        sh = xa_air_opt_lv_i64_const(nth(1, as_), cx)
        in_ = xa_air_opt_lv_u_res(nth(0, as_), pb, 0)
        return (
            True
            if (al_num_eq(k, 1) and al_equal(sh, 63) and al_equal(in_, x))
            else (
                (
                    (
                        (
                            al_equal(xa_air_opt_loop_def_op(in_, fx), "l.sar") and
                            (
                                al_equal(xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(in_, fx)), pb, 0), x) and
                                al_equal(xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(in_, fx)), cx), 63)
                            )
                        )
                        if al_truthy(xa_air_opt_licm_var_p(in_))
                        else None
                    )
                    if al_equal(sh, al_wrap((64 - k)))
                    else None
                )
                if (k >= 2)
                else None
            )
        )

# Match untagged `floor_div(x, d)` = `q_t + ((x - q_t * d) >>s 63)`: returns `(x . d)` or nil.
def xa_air_opt_lv_match_fdiv(r, cx):
    fx = cx[1]
    pb = cx[3]
    if (not (al_truthy(xa_air_opt_licm_var_p(r)) and al_equal(xa_air_opt_loop_def_op(r, fx), "l.add"))):
        return None
    else:
        as_ = xa_air_opt_loop_def_args(r, fx)
        a0 = xa_air_opt_lv_u_res(nth(0, as_), pb, 0)
        a1 = xa_air_opt_lv_u_res(nth(1, as_), pb, 0)
        r1 = xa_air_opt_lv_match_fdiv_pair(a0, a1, cx)
        if al_truthy(r1):
            return r1
        else:
            return xa_air_opt_lv_match_fdiv_pair(a1, a0, cx)

# Helper for `xa-air-opt-lv-match-fdiv` testing `(q_t, adj)` in one order.
# local
def xa_air_opt_lv_match_fdiv_pair(qt, adj, cx):
    fx = cx[1]
    pb = cx[3]
    if (not (al_truthy(xa_air_opt_licm_var_p(adj)) and
        al_equal(xa_air_opt_loop_def_op(adj, fx), "l.sar") and
        al_equal(xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(adj, fx)), cx), 63))):
        return None
    else:
        sr = xa_air_opt_lv_match_srem(xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(adj, fx)), pb, 0), cx)
        if (pairp(sr) and al_equal(nth(2, sr), qt)):
            return cons(nth(0, sr), nth(1, sr))
        else:
            return None

# Match `floor_mod(x, d)` = `rem + ((rem >>s 63) & d)` or `x - fdiv(x, d) * d`: returns `(x . d)` or nil.
def xa_air_opt_lv_match_fmod(r, tag_p, cx):
    fx = cx[1]
    pb = cx[3]
    iop = (xa_air_opt_loop_def_op(r, fx) if al_truthy(xa_air_opt_licm_var_p(r)) else "")
    as_ = (xa_air_opt_loop_def_args(r, fx) if al_truthy(xa_air_opt_licm_var_p(r)) else None)
    if ((not al_truthy(tag_p)) and al_equal(iop, "l.add") and al_num_eq(xa_list_len(as_), 2)):
        a0 = xa_air_opt_lv_u_res(nth(0, as_), pb, 0)
        a1 = xa_air_opt_lv_u_res(nth(1, as_), pb, 0)
        m1 = xa_air_opt_lv_match_fmod_pair(a0, a1, cx)
        if al_truthy(m1):
            return m1
        else:
            return xa_air_opt_lv_match_fmod_pair(a1, a0, cx)
    elif (al_equal(iop, "l.sub") and al_num_eq(xa_list_len(as_), 2)):
        x = xa_air_opt_lv_u_res(nth(0, as_), pb, 0)
        pr = xa_air_opt_lv_u_res(nth(1, as_), pb, 0)
        qv0 = xa_air_opt_lv_lin_mul_root(pr, cx, 0)
        sh3 = (
            (
                (
                    al_equal(xa_air_opt_loop_def_op(qv0, fx), "l.shl") and
                    al_equal(xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(qv0, fx)), cx), 3)
                )
                if al_truthy(xa_air_opt_licm_var_p(qv0))
                else None
            )
            if al_truthy(tag_p)
            else None
        )
        qv = (
            xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(qv0, fx)), pb, 0)
            if al_truthy(sh3)
            else qv0
        )
        fd = (None if (qv is None) else xa_air_opt_lv_match_fdiv(qv, cx))
        xm = (
            (
                al_equal(head(fd), x)
                if (not al_truthy(tag_p))
                else al_or(
                    (
                        (
                            al_equal(xa_air_opt_loop_def_op(head(fd), fx), "l.sar") and
                            (
                                al_equal(xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(head(fd), fx)), cx), 3) and
                                al_equal(xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(head(fd), fx)), pb, 0), x)
                            )
                        )
                        if al_truthy(xa_air_opt_licm_var_p(head(fd)))
                        else None
                    ),
                    lambda: (
                        (
                            al_equal(xa_air_opt_loop_def_op(x, fx), "l.shl") and
                            (
                                al_equal(xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(x, fx)), cx), 3) and
                                al_equal(xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(x, fx)), pb, 0), head(fd))
                            )
                        )
                        if al_truthy(xa_air_opt_licm_var_p(x))
                        else None
                    )
                )
            )
            if pairp(fd)
            else None
        )
        want = (
            ((8 * tail(fd)) if (al_truthy(tag_p) and (not al_truthy(sh3))) else tail(fd))
            if pairp(fd)
            else None
        )
        if (al_truthy(xm) and al_equal(xa_air_opt_lv_lin_mul(pr, qv0, cx, 0), want)):
            return cons(x, tail(fd))
        else:
            return None
    else:
        return None

# Helper for `xa-air-opt-lv-match-fmod` testing `(rem, (rem >>s 63) & d)` in one order.
# local
def xa_air_opt_lv_match_fmod_pair(rem, adj, cx):
    fx = cx[1]
    pb = cx[3]
    if (not (al_truthy(xa_air_opt_licm_var_p(adj)) and al_equal(xa_air_opt_loop_def_op(adj, fx), "l.and"))):
        return None
    else:
        aa = xa_air_opt_loop_def_args(adj, fx)
        sr = xa_air_opt_lv_match_srem(rem, cx)
        d = (nth(1, sr) if pairp(sr) else None)
        a0 = xa_air_opt_lv_u_res(nth(0, aa), pb, 0)
        a1 = xa_air_opt_lv_u_res(nth(1, aa), pb, 0)
        sgn = (a0 if (numberp(d) and al_equal(xa_air_opt_lv_i64_const(a1, cx), d)) else (a1 if (numberp(d) and al_equal(xa_air_opt_lv_i64_const(a0, cx), d)) else None))
        if ((not (sgn is None)) and
            al_truthy(xa_air_opt_licm_var_p(sgn)) and
            al_equal(xa_air_opt_loop_def_op(sgn, fx), "l.sar") and
            al_equal(xa_air_opt_lv_u_res(nth(0, xa_air_opt_loop_def_args(sgn, fx)), pb, 0), rem) and
            al_equal(xa_air_opt_lv_i64_const(nth(1, xa_air_opt_loop_def_args(sgn, fx)), cx), 63)):
            return cons(nth(0, sr), d)
        else:
            return None

# Unwrap any nested `'idg` wrappers to get the inner node.
def xa_air_opt_lv_i32_unwrap(nd):
    if (pairp(nd) and al_eq(head(nd), sym("idg"))):
        return xa_air_opt_lv_i32_unwrap(nth(2, nd))
    else:
        return nd

# Interval `(lo . hi)` of `nd` from `ivmap` (falling back to `[-2^31, 2^31-1]`).
def xa_air_opt_lv_i32_get_iv(nd, ivmap):
    if (pairp(nd) and al_eq(head(nd), sym("ic"))):
        return cons(nth(1, nd), nth(1, nd))
    elif (pairp(nd) and al_eq(head(nd), sym("idg")) and (not (ivmap is None)) and (nth(1, nd) in ivmap)):
        return ivmap.get(nth(1, nd))
    elif ((not (ivmap is None)) and (("iv:" + str(nd)) in ivmap)):
        return ivmap.get(("iv:" + str(nd)))
    else:
        return cons(-2147483648, 2147483647)

# Deduplicated trace load names in order from load leaves `ls`.
def xa_air_opt_lv_i32_lnames(ls, acc, seen):
    if (ls is None):
        return reverse(acc)
    elif (nth(8, head(ls)) in seen):
        return xa_air_opt_lv_i32_lnames(tail(ls), acc, seen)
    else:
        return xa_air_opt_lv_i32_lnames(tail(ls), cons(nth(8, head(ls)), acc), map_put(seen, nth(8, head(ls)), True))

# Emit small-range unsigned `floor(x / d)` via `(x * M) >>> k` when exact for `[0, hi]`, else nil.
def xa_air_opt_lv_sv_small_div(vx, hi, d, ks, vty, ms, fx):
    if (ks is None):
        return None
    else:
        k = head(ks)
        p2 = al_wrap((1 << (k & 63)))
        m = al_div((p2 + (d - 1)), d)
        rem = ((m * d) - p2)
        if (((hi * m) < 4294967296) and ((hi * rem) < p2)):
            cm = xa_air_opt_lv_sv_ic(m, vty, ms, fx)
            pr = xa_air_opt_loop_emit(tail(cm), "lv_dm", vty, "v.mul", [vx, head(cm)], fx)
            return xa_air_opt_loop_emit(tail(pr), "lv_ds", vty, "v.shr", [head(pr), [sym("imm-i"), k]], fx)
        else:
            return xa_air_opt_lv_sv_small_div(vx, hi, d, tail(ks), vty, ms, fx)

# True when block `b` has the `loop-header` attribute.
# local
def xa_r8ml_lh_p(blk):
    return xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "loop-header")

# Count loop-header blocks in `blocks[i..n)` (fast O(N) skip gate).
# local
def xa_r8ml_count_lh(blocks: list[Any], i: int, n: int, c: int):
    if (i >= n):
        return c
    elif al_truthy(xa_r8ml_lh_p(al_vec_ref(blocks, i))):
        return xa_r8ml_count_lh(blocks, al_wrap((i + 1)), n, al_wrap((c + 1)))
    else:
        return xa_r8ml_count_lh(blocks, al_wrap((i + 1)), n, c)

# Collect single-dst `l.sub`/`l.add`/`l.ptr.add` definitions across `blocks[i..n)` into `m`.
# local
def xa_r8ml_defs_insts(insts: list[Any], i: int, n: int, m):
    if (i >= n):
        return m
    else:
        ins = al_vec_ref(insts, i)
        ds = xa_air_inst_dsts(ins)
        op = str(xa_air_inst_op(ins))
        if (pairp(ds) and
            (tail(ds) is None) and
            (xa_air_inst_attrs(ins) is None) and
            (al_equal(op, "l.sub") or
                al_equal(op, "l.add") or
                al_equal(op, "l.ptr.add") or
                al_equal(op, "l.trunc"))):
            return xa_r8ml_defs_insts(insts, al_wrap((i + 1)), n, map_put(m, xa_air_v_dst_name(head(ds)), ins))
        else:
            return xa_r8ml_defs_insts(insts, al_wrap((i + 1)), n, m)

# Scan all blocks for `xa-r8ml-defs-insts` and compute predecessor counts `pc-m` per block name.
# local
def xa_r8ml_scan_blks(blocks: list[Any], i: int, n: int, def_m, pc_m):
    if (i >= n):
        return cons(def_m, pc_m)
    else:
        blk = al_vec_ref(blocks, i)
        iv = xa_air_blk_insts(blk)
        dm1 = xa_r8ml_defs_insts(iv, 0, al_len(iv), def_m)
        tm = xa_air_blk_term(blk)
        pc1 = (pc_m if (tm is None) else xa_r8ml_count_term_preds(xa_air_term_args(tm), pc_m))
        return xa_r8ml_scan_blks(blocks, al_wrap((i + 1)), n, dm1, pc1)

# Increment predecessor counts for each `blk-ref` target (including `sw-arm` targets) in terminator args `xs`.
# local
def xa_r8ml_count_term_preds(xs, pc_m):
    if (xs is None):
        return pc_m
    else:
        a = head(xs)
        tg = (xa_air_v_op_tag(a) if pairp(a) else None)
        if al_eq(tg, sym("blk-ref")):
            tn = xa_air_v_op_arg1(a)
            return xa_r8ml_count_term_preds(tail(xs), map_put(pc_m, tn, al_wrap(((pc_m.get(tn) if (tn in pc_m) else 0) + 1))))
        elif al_eq(tg, sym("sw-arm")):
            return xa_r8ml_count_term_preds(cons(nth(2, a), tail(xs)), pc_m)
        else:
            return xa_r8ml_count_term_preds(tail(xs), pc_m)

# True when any operand in worklist `wl` references variable name `vn`.
# local
def xa_r8ml_ops_use_p(wl, vn):
    if (wl is None):
        return None
    else:
        a = head(wl)
        r = tail(wl)
        tg = (xa_air_v_op_tag(a) if pairp(a) else None)
        if (al_eq(tg, sym("var")) and al_equal(xa_air_v_op_arg1(a), vn)):
            return True
        elif al_eq(tg, sym("blk-ref")):
            return xa_r8ml_ops_use_p(xa_append_fast(xa_air_v_op_arg2(a), r), vn)
        elif al_eq(tg, sym("sw-arm")):
            return xa_r8ml_ops_use_p(cons(nth(2, a), r), vn)
        else:
            return xa_r8ml_ops_use_p(r, vn)

# True when variable `vn` is used anywhere in `blocks[i..n)` outside block-name set `skip-m`.
# local
def xa_r8ml_used_outside_p(blocks: list[Any], i: int, n: int, skip_m, vn):
    if (i >= n):
        return None
    else:
        blk = al_vec_ref(blocks, i)
        if (xa_air_blk_name(blk) in skip_m):
            return xa_r8ml_used_outside_p(blocks, al_wrap((i + 1)), n, skip_m, vn)
        else:
            iv = xa_air_blk_insts(blk)
            tm = xa_air_blk_term(blk)
            hit = al_or(
                xa_r8ml_insts_use_p(iv, 0, al_len(iv), vn),
                lambda: (xa_r8ml_ops_use_p(xa_air_term_args(tm), vn) if (not (tm is None)) else None)
            )
            if al_truthy(hit):
                return True
            else:
                return xa_r8ml_used_outside_p(blocks, al_wrap((i + 1)), n, skip_m, vn)

# True when any instruction in `insts[i..n)` uses variable `vn`.
# local
def xa_r8ml_insts_use_p(insts: list[Any], i: int, n: int, vn):
    if (i >= n):
        return None
    elif al_truthy(xa_r8ml_ops_use_p(xa_air_inst_args(al_vec_ref(insts, i)), vn)):
        return True
    else:
        return xa_r8ml_insts_use_p(insts, al_wrap((i + 1)), n, vn)

# Decode an address `(base-op . disp)` indexed by IV `iv` (scale 1, `0 <= disp <= 65536`) for `l.load`/`l.store`/`l.loadx`/`l.storex`.
# local
def xa_r8ml_addr(op, args, iv, ldef_m):
    if (al_equal(op, "l.loadx") or al_equal(op, "l.storex")):
        bp = nth(1, args)
        ix = nth(2, args)
        sc = nth(3, args)
        dp = nth(4, args)
        if (al_eq(xa_air_v_op_tag(bp), sym("var")) and
            al_eq(xa_air_v_op_tag(ix), sym("var")) and
            al_equal(xa_air_v_op_arg1(ix), iv) and
            al_equal(sc, [sym("imm-i"), 1]) and
            al_eq(xa_air_v_op_tag(dp), sym("imm-i")) and
            (xa_air_v_op_arg1(dp) >= 0) and
            (xa_air_v_op_arg1(dp) <= 65536)):
            return cons(bp, xa_air_v_op_arg1(dp))
        else:
            return None
    elif (al_equal(op, "l.load") or al_equal(op, "l.store")):
        bp = nth(1, args)
        of = nth(2, args)
        if (al_eq(xa_air_v_op_tag(bp), sym("var")) and
            al_eq(xa_air_v_op_tag(of), sym("var")) and
            al_equal(xa_air_v_op_arg1(of), iv)):
            return cons(bp, 0)
        elif (al_eq(xa_air_v_op_tag(bp), sym("var")) and
            al_eq(xa_air_v_op_tag(of), sym("var")) and
            (xa_air_v_op_arg1(of) in ldef_m)):
            ai = ldef_m.get(xa_air_v_op_arg1(of))
            aa = xa_air_inst_args(ai)
            if (not al_equal(str(xa_air_inst_op(ai)), "l.add")):
                return None
            elif (al_eq(xa_air_v_op_tag(nth(0, aa)), sym("var")) and
                al_equal(xa_air_v_op_arg1(nth(0, aa)), iv) and
                al_eq(xa_air_v_op_tag(nth(1, aa)), sym("imm-i")) and
                (xa_air_v_op_arg1(nth(1, aa)) >= 0) and
                (xa_air_v_op_arg1(nth(1, aa)) <= 65536)):
                return cons(bp, xa_air_v_op_arg1(nth(1, aa)))
            elif (al_eq(xa_air_v_op_tag(nth(1, aa)), sym("var")) and
                al_equal(xa_air_v_op_arg1(nth(1, aa)), iv) and
                al_eq(xa_air_v_op_tag(nth(0, aa)), sym("imm-i")) and
                (xa_air_v_op_arg1(nth(0, aa)) >= 0) and
                (xa_air_v_op_arg1(nth(0, aa)) <= 65536)):
                return cons(bp, xa_air_v_op_arg1(nth(0, aa)))
            else:
                return None
        elif (al_eq(xa_air_v_op_tag(bp), sym("var")) and
            al_eq(xa_air_v_op_tag(of), sym("imm-i")) and
            (xa_air_v_op_arg1(of) >= 0) and
            (xa_air_v_op_arg1(of) <= 65536) and
            (xa_air_v_op_arg1(bp) in ldef_m)):
            pi = ldef_m.get(xa_air_v_op_arg1(bp))
            pa = xa_air_inst_args(pi)
            if (al_equal(str(xa_air_inst_op(pi)), "l.ptr.add") and
                al_eq(xa_air_v_op_tag(nth(0, pa)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, pa)), sym("var")) and
                al_equal(xa_air_v_op_arg1(nth(1, pa)), iv)):
                return cons(nth(0, pa), xa_air_v_op_arg1(of))
            else:
                return None
        else:
            return None
    else:
        return None

# Match header `blk` of an 8-byte loop `(wh ((iv i64)) ... (br c wb (exit iv)))` returning `(list iv N wb-nm exit-bref step-var)` or nil.
# Recognizes both `(l.le iv (l.sub N 8))` and `(l.le (l.add iv 8) N)`.
# local
def xa_r8ml_match_qhdr(blk, def_m):
    ps = xa_air_blk_params(blk)
    tm = xa_air_blk_term(blk)
    iv = xa_air_blk_insts(blk)
    ni = al_len(iv)
    if (not (al_truthy(xa_r8ml_lh_p(blk)) and
        pairp(ps) and
        (tail(ps) is None) and
        al_equal(str(xa_air_v_param_type(head(ps))), "i64") and
        (not (tm is None)) and
        al_equal(str(xa_air_term_op(tm)), "br") and
        (ni >= 1) and
        (ni <= 2))):
        return None
    else:
        pnm = xa_air_v_param_name(head(ps))
        targs = xa_air_term_args(tm)
        c_op = nth(0, targs)
        tb = nth(1, targs)
        fb = nth(2, targs)
        ci = al_vec_ref(iv, al_wrap((ni - 1)))
        cds = xa_air_inst_dsts(ci)
        cas = xa_air_inst_args(ci)
        if (not (al_eq(xa_air_v_op_tag(c_op), sym("var")) and
            pairp(cds) and
            (tail(cds) is None) and
            al_equal(xa_air_v_dst_name(head(cds)), xa_air_v_op_arg1(c_op)) and
            al_equal(str(xa_air_inst_op(ci)), "l.le") and
            (xa_air_v_op_arg2(tb) is None) and
            al_equal(xa_air_v_op_arg2(fb), [[sym("var"), pnm]]))):
            return None
        else:
            c0 = nth(0, cas)
            c1 = nth(1, cas)
            if (al_num_eq(ni, 1) and
                al_eq(xa_air_v_op_tag(c0), sym("var")) and
                al_equal(xa_air_v_op_arg1(c0), pnm) and
                al_eq(xa_air_v_op_tag(c1), sym("imm-i")) and
                numberp(xa_air_v_op_arg1(c1)) and
                (not f64p(xa_air_v_op_arg1(c1))) and
                (xa_air_v_op_arg1(c1) >= 0) and
                (xa_air_v_op_arg1(c1) <= 2147483639)):
                return [pnm, [sym("imm-i"), (xa_air_v_op_arg1(c1) + 8)], xa_air_v_op_arg1(tb), fb, None]
            elif (al_num_eq(ni, 1) and
                al_eq(xa_air_v_op_tag(c0), sym("var")) and
                al_equal(xa_air_v_op_arg1(c0), pnm) and
                al_eq(xa_air_v_op_tag(c1), sym("var")) and
                (xa_air_v_op_arg1(c1) in def_m)):
                si = def_m.get(xa_air_v_op_arg1(c1))
                sa = xa_air_inst_args(si)
                if (al_equal(str(xa_air_inst_op(si)), "l.sub") and al_equal(nth(1, sa), [sym("imm-i"), 8])):
                    return [pnm, nth(0, sa), xa_air_v_op_arg1(tb), fb, None]
                else:
                    return None
            elif al_num_eq(ni, 2):
                a0 = iv[0]
                a0d = xa_air_inst_dsts(a0)
                a0a = xa_air_inst_args(a0)
                if (al_equal(str(xa_air_inst_op(a0)), "l.add") and
                    pairp(a0d) and
                    (tail(a0d) is None) and
                    al_eq(xa_air_v_op_tag(c0), sym("var")) and
                    al_equal(xa_air_v_op_arg1(c0), xa_air_v_dst_name(head(a0d))) and
                    ((al_eq(xa_air_v_op_tag(nth(0, a0a)), sym("var")) and
                            al_equal(xa_air_v_op_arg1(nth(0, a0a)), pnm) and
                            al_equal(nth(1, a0a), [sym("imm-i"), 8])) or
                        (al_eq(xa_air_v_op_tag(nth(1, a0a)), sym("var")) and
                            al_equal(xa_air_v_op_arg1(nth(1, a0a)), pnm) and
                            al_equal(nth(0, a0a), [sym("imm-i"), 8])))):
                    return [pnm, c1, xa_air_v_op_arg1(tb), fb, xa_air_v_dst_name(head(a0d))]
                else:
                    return None
            else:
                return None

# Match header `blk` of a 1-byte tail loop `(wh ((jv i64)) (l.lt jv N) (br c wb exit))`, returning `(list jv wb-nm exit-bref)` or nil.
# local
def xa_r8ml_match_bhdr(blk, want_n):
    ps = xa_air_blk_params(blk)
    tm = xa_air_blk_term(blk)
    iv = xa_air_blk_insts(blk)
    if (not (al_truthy(xa_r8ml_lh_p(blk)) and
        pairp(ps) and
        (tail(ps) is None) and
        al_equal(str(xa_air_v_param_type(head(ps))), "i64") and
        (not (tm is None)) and
        al_equal(str(xa_air_term_op(tm)), "br") and
        al_num_eq(al_len(iv), 1))):
        return None
    else:
        pnm = xa_air_v_param_name(head(ps))
        targs = xa_air_term_args(tm)
        ci = iv[0]
        cds = xa_air_inst_dsts(ci)
        cas = xa_air_inst_args(ci)
        if (al_eq(xa_air_v_op_tag(nth(0, targs)), sym("var")) and
            pairp(cds) and
            (tail(cds) is None) and
            al_equal(xa_air_v_dst_name(head(cds)), xa_air_v_op_arg1(nth(0, targs))) and
            al_equal(str(xa_air_inst_op(ci)), "l.lt") and
            al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, cas)), pnm) and
            al_equal(nth(1, cas), want_n) and
            (xa_air_v_op_arg2(nth(1, targs)) is None)):
            return [pnm, xa_air_v_op_arg1(nth(1, targs)), nth(2, targs)]
        else:
            return None

# Inspect a single copy-loop body `blk` of width `mty` (`"i64"` / `"i8"`) and stride `step`: returns `(list src dsrc dst ddst)` or nil.
# local
def xa_r8ml_match_copy_body(blk, hdr_nm, iv, mty, step: int):
    tm = xa_air_blk_term(blk)
    insts = xa_air_blk_insts(blk)
    if (not ((xa_air_blk_params(blk) is None) and
        (not (tm is None)) and
        al_equal(str(xa_air_term_op(tm)), "jump"))):
        return None
    else:
        jb = nth(0, xa_air_term_args(tm))
        ja = xa_air_v_op_arg2(jb)
        ldef = xa_r8ml_defs_insts(insts, 0, al_len(insts), {})
        if (not (al_equal(xa_air_v_op_arg1(jb), hdr_nm) and
            pairp(ja) and
            (tail(ja) is None) and
            al_eq(xa_air_v_op_tag(head(ja)), sym("var")) and
            (xa_air_v_op_arg1(head(ja)) in ldef))):
            return None
        else:
            si = ldef.get(xa_air_v_op_arg1(head(ja)))
            sa = xa_air_inst_args(si)
            step_ok = (
                al_equal(str(xa_air_inst_op(si)), "l.add") and
                (
                    (
                        al_eq(xa_air_v_op_tag(nth(0, sa)), sym("var")) and
                        (al_equal(xa_air_v_op_arg1(nth(0, sa)), iv) and al_equal(nth(1, sa), [sym("imm-i"), step]))
                    ) or
                    (
                        al_eq(xa_air_v_op_tag(nth(1, sa)), sym("var")) and
                        (al_equal(xa_air_v_op_arg1(nth(1, sa)), iv) and al_equal(nth(0, sa), [sym("imm-i"), step]))
                    )
                )
            )
            if (not al_truthy(step_ok)):
                return None
            else:
                return xa_r8ml_scan_copy_body(insts, 0, al_len(insts), iv, mty, ldef, None, None)

# Walk instructions of a copy body: allow pure `l.add`/`l.ptr.add`, one `mty` load, and one `mty` store of that load.
# local
def xa_r8ml_scan_copy_body(insts: list[Any], i: int, n: int, iv, mty, ldef, ld_info, st_info):
    if (i >= n):
        if ((not (ld_info is None)) and (not (st_info is None))):
            return [nth(1, ld_info), nth(2, ld_info), head(st_info), tail(st_info)]
        else:
            return None
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        if (not (xa_air_inst_attrs(ins) is None)):
            return None
        elif (al_equal(op, "l.add") or al_equal(op, "l.ptr.add")):
            return xa_r8ml_scan_copy_body(insts, al_wrap((i + 1)), n, iv, mty, ldef, ld_info, st_info)
        elif ((al_equal(op, "l.load") or al_equal(op, "l.loadx")) and
            (ld_info is None) and
            (st_info is None) and
            pairp(ds) and
            (tail(ds) is None) and
            al_equal(str(xa_air_v_param_type(head(ds))), mty)):
            ad = xa_r8ml_addr(op, as_, iv, ldef)
            if (ad is None):
                return None
            else:
                return xa_r8ml_scan_copy_body(insts, al_wrap((i + 1)), n, iv, mty, ldef, [xa_air_v_dst_name(head(ds)), head(ad), tail(ad)], None)
        elif ((al_equal(op, "l.store") or al_equal(op, "l.storex")) and
            (not (ld_info is None)) and
            (st_info is None) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
            al_equal(str(xa_air_v_op_arg1(nth(0, as_))), mty)):
            vop = (nth(3, as_) if al_equal(op, "l.store") else nth(5, as_))
            ad = xa_r8ml_addr(op, as_, iv, ldef)
            if ((not (ad is None)) and
                al_eq(xa_air_v_op_tag(vop), sym("var")) and
                al_equal(xa_air_v_op_arg1(vop), nth(0, ld_info))):
                return xa_r8ml_scan_copy_body(insts, al_wrap((i + 1)), n, iv, mty, ldef, ld_info, ad)
            else:
                return None
        else:
            return None

# True when operand `v` is constant zero (either `(imm-i 0)` or `l.trunc` of `(imm-i 0)` in `ldef`).
# local
def xa_r8ml_zero_val_p(v, ldef):
    if al_equal(v, [sym("imm-i"), 0]):
        return True
    elif (al_eq(xa_air_v_op_tag(v), sym("var")) and (xa_air_v_op_arg1(v) in ldef)):
        ti = ldef.get(xa_air_v_op_arg1(v))
        return (
            al_equal(str(xa_air_inst_op(ti)), "l.trunc") and
            al_equal(nth(1, xa_air_inst_args(ti)), [sym("imm-i"), 0])
        )
    else:
        return None

# Inspect a single zero-fill loop body `blk` of width `mty` and stride `step`: returns `(dst-op . disp)` or nil.
# local
def xa_r8ml_match_zero_body(blk, hdr_nm, iv, mty, step: int, hdr_step_var):
    tm = xa_air_blk_term(blk)
    insts = xa_air_blk_insts(blk)
    if (not ((xa_air_blk_params(blk) is None) and
        (not (tm is None)) and
        al_equal(str(xa_air_term_op(tm)), "jump"))):
        return None
    else:
        jb = nth(0, xa_air_term_args(tm))
        ja = xa_air_v_op_arg2(jb)
        ldef = xa_r8ml_defs_insts(insts, 0, al_len(insts), {})
        if (not (al_equal(xa_air_v_op_arg1(jb), hdr_nm) and
            pairp(ja) and
            (tail(ja) is None) and
            al_eq(xa_air_v_op_tag(head(ja)), sym("var")))):
            return None
        else:
            jnm = xa_air_v_op_arg1(head(ja))
            step_ok = (
                True
                if ((not (hdr_step_var is None)) and al_equal(jnm, hdr_step_var))
                else (
                    (
                        lambda si:
                            (
                                lambda sa:
                                    (
                                        al_equal(str(xa_air_inst_op(si)), "l.add") and
                                        (
                                            (
                                                al_eq(xa_air_v_op_tag(nth(0, sa)), sym("var")) and
                                                (al_equal(xa_air_v_op_arg1(nth(0, sa)), iv) and al_equal(nth(1, sa), [sym("imm-i"), step]))
                                            ) or
                                            (
                                                al_eq(xa_air_v_op_tag(nth(1, sa)), sym("var")) and
                                                (al_equal(xa_air_v_op_arg1(nth(1, sa)), iv) and al_equal(nth(0, sa), [sym("imm-i"), step]))
                                            )
                                        )
                                    )
                            )(xa_air_inst_args(si))
                    )(ldef.get(jnm))
                    if (jnm in ldef)
                    else None
                )
            )
            if (not al_truthy(step_ok)):
                return None
            else:
                return xa_r8ml_scan_zero_body(insts, 0, al_len(insts), iv, mty, ldef, None)

# Walk instructions of a zero-fill body: allow pure `l.add`/`l.ptr.add`/`l.trunc` and one `mty` zero store.
# local
def xa_r8ml_scan_zero_body(insts: list[Any], i: int, n: int, iv, mty, ldef, st_info):
    if (i >= n):
        return st_info
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        if (not (xa_air_inst_attrs(ins) is None)):
            return None
        elif (al_equal(op, "l.add") or al_equal(op, "l.ptr.add") or al_equal(op, "l.trunc")):
            return xa_r8ml_scan_zero_body(insts, al_wrap((i + 1)), n, iv, mty, ldef, st_info)
        elif ((al_equal(op, "l.store") or al_equal(op, "l.storex")) and
            (st_info is None) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
            al_equal(str(xa_air_v_op_arg1(nth(0, as_))), mty)):
            vop = (nth(3, as_) if al_equal(op, "l.store") else nth(5, as_))
            ad = xa_r8ml_addr(op, as_, iv, ldef)
            if ((not (ad is None)) and al_num_eq(tail(ad), 0) and al_truthy(xa_r8ml_zero_val_p(vop, ldef))):
                return xa_r8ml_scan_zero_body(insts, al_wrap((i + 1)), n, iv, mty, ldef, ad)
            else:
                return None
        else:
            return None

# Safe predecessor-count lookup in `pc-m`, returning 0 for unreachable blocks absent from `pc-m`.
# local
def xa_r8ml_pc(pc_m, bn):
    if (bn in pc_m):
        return pc_m.get(bn)
    else:
        return 0

# Redirect a single `blk-ref` to `old-nm` (with optional `want-zero-p` match) to `new-nm`.
# local
def xa_r8ml_redir_bref(opnd, old_nm, new_nm, want_zero_p):
    if (pairp(opnd) and
        al_eq(xa_air_v_op_tag(opnd), sym("blk-ref")) and
        al_equal(xa_air_v_op_arg1(opnd), old_nm)):
        if (al_truthy(want_zero_p) and (not al_equal(xa_air_v_op_arg2(opnd), [[sym("imm-i"), 0]]))):
            return opnd
        else:
            return [sym("blk-ref"), new_nm, (None if al_truthy(want_zero_p) else xa_air_v_op_arg2(opnd))]
    else:
        return opnd

# Redirect every non-backedge `blk-ref` (including inside `sw-arm`) to `old-nm` to `new-nm`.
# local
def xa_r8ml_redir_op(opnd, old_nm, new_nm, want_zero_p):
    if (pairp(opnd) and al_eq(xa_air_v_op_tag(opnd), sym("sw-arm"))):
        return [sym("sw-arm"), nth(1, opnd), xa_r8ml_redir_bref(nth(2, opnd), old_nm, new_nm, want_zero_p)]
    else:
        return xa_r8ml_redir_bref(opnd, old_nm, new_nm, want_zero_p)

# Apply `xa-r8ml-redir-op` across a terminator's argument list.
# local
def xa_r8ml_redir_args(xs, old_nm, new_nm, want_zero_p, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_r8ml_redir_args(tail(xs), old_nm, new_nm, want_zero_p, cons(xa_r8ml_redir_op(head(xs), old_nm, new_nm, want_zero_p), acc))

# Rewrite non-backedge terminators in `blocks[i..n)` (skipping `skip-nm`) targeting `old-nm` -> `new-nm`.
# local
def xa_r8ml_redir_blks(blocks: list[Any], i: int, n: int, skip_nm, old_nm, new_nm, want_zero_p, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, i)
        bn = xa_air_blk_name(blk)
        tm = xa_air_blk_term(blk)
        if (al_equal(bn, skip_nm) or (tm is None)):
            return xa_r8ml_redir_blks(blocks, al_wrap((i + 1)), n, skip_nm, old_nm, new_nm, want_zero_p, cons(blk, acc))
        else:
            nargs = xa_r8ml_redir_args(xa_air_term_args(tm), old_nm, new_nm, want_zero_p, None)
            return xa_r8ml_redir_blks(blocks, al_wrap((i + 1)), n, skip_nm, old_nm, new_nm, want_zero_p, cons(
                xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    bn,
                    xa_air_blk_params(blk),
                    xa_air_blk_insts(blk),
                    xa_air_mk_term(xa_air_term_op(tm), nargs, xa_air_term_src(tm), xa_air_term_attrs(tm)),
                    xa_air_blk_attrs(blk)
                ),
                acc
            ))

# Stamp `"cold"` on block `idx` (when absent) so x86-64 block layout places fast paths as straight-line fallthroughs.
# local
def xa_r8ml_mark_cold(blocks: list[Any], idx: int):
    b = al_vec_ref(blocks, idx)
    at = xa_air_blk_attrs(b)
    if al_truthy(xa_air_v_has_attr_p(at, "cold")):
        return blocks
    else:
        return vec_set(
            blocks,
            idx,
            xa_air_mk_blk(
                xa_air_blk_id(b),
                xa_air_blk_name(b),
                xa_air_blk_params(b),
                xa_air_blk_insts(b),
                xa_air_blk_term(b),
                cons("cold", at)
            )
        )

# Replace `(l.le iv old-lim)` in `wh_q` (`idx`) with `(l.le iv new-lim)` defined in the cold fallback preheader `fb`,
# preserving exact signed semantics while freeing `old-lim`'s register on the fast path so the leaf stays frame-free.
# local
def xa_r8ml_rebind_qhdr(blocks: list[Any], idx: int, iv, new_lim):
    b = al_vec_ref(blocks, idx)
    insts = xa_air_blk_insts(b)
    if (not al_num_eq(al_len(insts), 1)):
        return blocks
    else:
        ci = insts[0]
        i1 = xa_air_mk_inst(
            xa_air_inst_dsts(ci),
            "l.le",
            [[sym("var"), iv], [sym("var"), new_lim]],
            xa_air_inst_facts(ci),
            xa_air_inst_src(ci),
            xa_air_inst_attrs(ci)
        )
        return vec_set(
            blocks,
            idx,
            xa_air_mk_blk(
                xa_air_blk_id(b),
                xa_air_blk_name(b),
                xa_air_blk_params(b),
                xa_air_list_to_vec([i1]),
                xa_air_blk_term(b),
                xa_air_blk_attrs(b)
            )
        )

# Emit non-overlapping tail-first copy instructions for exact constant `16 <= C <= 64` (tail remainder first, then 16B
# chunks down to offset 0, hiding store-buffer drain latency on freshly written buffer heads).
# local
def xa_r8ml_const_copy_tail(src, dsrc: int, dst, ddst: int, off: int, rem: int, pfx, k: int, acc):
    if (rem <= 0):
        return acc
    else:
        w = (8 if (rem >= 8) else (4 if (rem >= 4) else (2 if (rem >= 2) else 1)))
        mty = ("i64" if al_num_eq(w, 8) else ("i32" if al_num_eq(w, 4) else ("i16" if al_num_eq(w, 2) else "i8")))
        vn = (pfx + ("t" + str(k)))
        ld = xa_air_mk_inst(
            [[vn, mty]],
            "l.load",
            [[sym("imm-type"), mty], src, [sym("imm-i"), al_wrap((dsrc + off))]],
            None,
            None,
            None
        )
        st = xa_air_mk_inst(
            None,
            "l.store",
            [[sym("imm-type"), mty], dst, [sym("imm-i"), al_wrap((ddst + off))], [sym("var"), vn]],
            None,
            None,
            None
        )
        return xa_r8ml_const_copy_tail(src, dsrc, dst, ddst, al_wrap((off + w)), al_wrap((rem - w)), pfx, al_wrap((k + 1)), cons(st, cons(ld, acc)))

# Emit 16-byte SIMD copy chunks in descending order `off = hi16, hi16 - 16, ..., 0`.
# local
def xa_r8ml_const_copy_v16(src, dsrc: int, dst, ddst: int, off: int, pfx, k: int, acc):
    if (off < 0):
        return reverse(acc)
    else:
        vt = [sym("vec"), "i8", 16]
        it = [sym("imm-type"), vt]
        vn = (pfx + ("v" + str(k)))
        ld = xa_air_mk_inst(
            [[vn, vt]],
            "v.load",
            [it, src, [sym("imm-i"), al_wrap((dsrc + off))]],
            None,
            None,
            None
        )
        st = xa_air_mk_inst(
            None,
            "v.store",
            [it, dst, [sym("imm-i"), al_wrap((ddst + off))], [sym("var"), vn]],
            None,
            None,
            None
        )
        return xa_r8ml_const_copy_v16(src, dsrc, dst, ddst, al_wrap((off - 16)), pfx, al_wrap((k + 1)), cons(st, cons(ld, acc)))

# Build blocks for a disjoint-guarded 16-byte SIMD copy: exact non-overlapping tail-first chunks for constant
# `16 <= N <= 64`, else general tail-first 16B SIMD + overlapping head/tail for runtime `N >= 16`.
# local
def xa_r8ml_build_copy_blks(tag, n_op, src, dsrc, dst, ddst, wh_q_nm, exit_bref, valtbl):
    p = ("mlc" + str(tag) + "_")
    const_n = (
        xa_air_v_op_arg1(n_op)
        if (al_eq(xa_air_v_op_tag(n_op), sym("imm-i")) and
            numberp(xa_air_v_op_arg1(n_op)) and
            (not f64p(xa_air_v_op_arg1(n_op))) and
            (xa_air_v_op_arg1(n_op) >= 16) and
            (xa_air_v_op_arg1(n_op) <= 64))
        else None
    )
    vt = [sym("vec"), "i8", 16]
    it = [sym("imm-type"), vt]
    bn_chk = (p + "chk")
    bn_al = (p + "al")
    bn_vi = (p + "vi")
    bn_v16 = (p + "v16")
    bn_tl = (p + "tl")
    bn_fb = (p + "fb")
    v_n16 = (p + "n16")
    v_cn = (p + "cn")
    v_sp = (p + "sp")
    v_dp = (p + "dp")
    v_si = (p + "si")
    v_di = (p + "di")
    v_df = (p + "df")
    v_kd = (p + "kd")
    v_sh = (p + "sh")
    v_nm1 = (p + "nm1")
    v_sn = (p + "sn")
    v_dj = (p + "dj")
    v_v0 = (p + "v0")
    v_c32 = (p + "c32")
    v_lm = (p + "lm")
    v_vi = (p + "vi")
    v_vl = (p + "vl")
    v_vi1 = (p + "vi1")
    v_cv = (p + "cv")
    v_vt = (p + "vt")
    fb = [sym("blk-ref"), bn_fb, None]
    sp_op = (src if al_num_eq(dsrc, 0) else [sym("var"), v_sp])
    dp_op = (dst if al_num_eq(ddst, 0) else [sym("var"), v_dp])
    dk = al_wrap((al_wrap((ddst - dsrc)) - 1))
    b_fb = xa_air_mk_blk(
        0,
        bn_fb,
        None,
        xa_air_list_to_vec([xa_air_mk_inst([[v_lm, "i64"]], "l.sub", [n_op, [sym("imm-i"), 8]], None, None, None)]),
        xa_air_mk_term("jump", [[sym("blk-ref"), wh_q_nm, [[sym("imm-i"), 0]]]], None, None),
        ["cold"]
    )
    if (not (const_n is None)):
        rem = (const_n & 15)
        c16 = al_wrap((const_n - rem))
        b_al = xa_air_mk_blk(
            0,
            bn_al,
            None,
            xa_air_list_to_vec(
                [
                    xa_air_mk_inst([[v_di, "i64"]], "l.ptr.to.i64", [dst], None, None, None),
                    xa_air_mk_inst([[v_si, "i64"]], "l.ptr.to.i64", [src], None, None, None),
                    xa_air_mk_inst([[v_df, "i64"]], "l.sub", [[sym("var"), v_di], [sym("var"), v_si]], None, None, None),
                    xa_air_mk_inst(
                        [[v_sh, "i64"]],
                        "l.add",
                        [[sym("var"), v_df], [sym("imm-i"), al_wrap((const_n + dk))]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        [[v_dj, "b1"]],
                        "l.ule",
                        [[sym("var"), v_sh], [sym("imm-i"), al_wrap((2 * al_wrap((const_n - 1))))]],
                        None,
                        None,
                        None
                    )
                ]
            ),
            xa_air_mk_term("br", [[sym("var"), v_dj], fb, [sym("blk-ref"), bn_vi, None]], None, None),
            None
        )
        tis = xa_r8ml_const_copy_tail(src, dsrc, dst, ddst, c16, rem, p, 0, None)
        vis = xa_r8ml_const_copy_v16(src, dsrc, dst, ddst, al_wrap((c16 - 16)), p, 0, tis)
        b_vi = xa_air_mk_blk(
            0,
            bn_vi,
            None,
            xa_air_list_to_vec(vis),
            xa_air_mk_term("jump", [exit_bref], None, None),
            None
        )
        return [bn_al, v_lm, [b_al, b_vi, b_fb]]
    else:
        b_chk = xa_air_mk_blk(
            0,
            bn_chk,
            None,
            xa_air_list_to_vec([xa_air_mk_inst([[v_cn, "b1"]], "l.lt", [n_op, [sym("imm-i"), 16]], None, None, None)]),
            xa_air_mk_term("br", [[sym("var"), v_cn], fb, [sym("blk-ref"), (p + "hi"), None]], None, None),
            None
        )
        b_hi = xa_air_mk_blk(
            0,
            (p + "hi"),
            None,
            xa_air_list_to_vec([xa_air_mk_inst([[(p + "ch"), "b1"]], "l.gt", [n_op, [sym("imm-i"), 2147483647]], None, None, None)]),
            xa_air_mk_term("br", [[sym("var"), (p + "ch")], fb, [sym("blk-ref"), bn_al, None]], None, None),
            None
        )
        b_al = xa_air_mk_blk(
            0,
            bn_al,
            None,
            xa_air_list_to_vec(
                [
                    xa_air_mk_inst([[v_di, "i64"]], "l.ptr.to.i64", [dst], None, None, None),
                    xa_air_mk_inst([[v_si, "i64"]], "l.ptr.to.i64", [src], None, None, None),
                    xa_air_mk_inst([[v_df, "i64"]], "l.sub", [[sym("var"), v_di], [sym("var"), v_si]], None, None, None),
                    xa_air_mk_inst([[v_kd, "i64"]], "l.add", [n_op, [sym("imm-i"), dk]], None, None, None),
                    xa_air_mk_inst([[v_sh, "i64"]], "l.add", [[sym("var"), v_df], [sym("var"), v_kd]], None, None, None),
                    xa_air_mk_inst([[v_nm1, "i64"]], "l.sub", [n_op, [sym("imm-i"), 1]], None, None, None),
                    xa_air_mk_inst([[v_sn, "i64"]], "l.shl", [[sym("var"), v_nm1], [sym("imm-i"), 1]], None, None, None),
                    xa_air_mk_inst([[v_dj, "b1"]], "l.ule", [[sym("var"), v_sh], [sym("var"), v_sn]], None, None, None)
                ]
            ),
            xa_air_mk_term("br", [[sym("var"), v_dj], fb, [sym("blk-ref"), bn_vi, None]], None, None),
            None
        )
        vi_is0 = [
            xa_air_mk_inst([[v_n16, "i64"]], "l.sub", [n_op, [sym("imm-i"), 16]], None, None, None),
            xa_air_mk_inst([[v_vt, vt]], "v.load", [it, sp_op, [sym("var"), v_n16]], None, None, None),
            xa_air_mk_inst(
                None,
                "v.store",
                [it, dp_op, [sym("var"), v_n16], [sym("var"), v_vt]],
                None,
                None,
                None
            ),
            xa_air_mk_inst([[v_c32, "b1"]], "l.gt", [[sym("var"), v_n16], [sym("imm-i"), 16]], None, None, None)
        ]
        vi_is1 = (
            vi_is0
            if al_num_eq(ddst, 0)
            else cons(
                xa_air_mk_inst([[v_dp, "ptr"]], "l.ptr.add", [dst, [sym("imm-i"), ddst]], None, None, None),
                vi_is0
            )
        )
        vi_is2 = (
            vi_is1
            if al_num_eq(dsrc, 0)
            else cons(
                xa_air_mk_inst([[v_sp, "ptr"]], "l.ptr.add", [src, [sym("imm-i"), dsrc]], None, None, None),
                vi_is1
            )
        )
        bn_v2 = (p + "v2")
        v_v2 = (p + "v2")
        v_c48 = (p + "c48")
        b_vi = xa_air_mk_blk(
            0,
            bn_vi,
            None,
            xa_air_list_to_vec(vi_is2),
            xa_air_mk_term(
                "br",
                [[sym("var"), v_c32], [sym("blk-ref"), bn_v2, None], [sym("blk-ref"), bn_tl, None]],
                None,
                None
            ),
            None
        )
        b_v2 = xa_air_mk_blk(
            0,
            bn_v2,
            None,
            xa_air_list_to_vec(
                [
                    xa_air_mk_inst([[v_v2, vt]], "v.load", [it, sp_op, [sym("imm-i"), 16]], None, None, None),
                    xa_air_mk_inst(
                        None,
                        "v.store",
                        [it, dp_op, [sym("imm-i"), 16], [sym("var"), v_v2]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst([[v_c48, "b1"]], "l.gt", [[sym("var"), v_n16], [sym("imm-i"), 32]], None, None, None)
                ]
            ),
            xa_air_mk_term(
                "br",
                [[sym("var"), v_c48], [sym("blk-ref"), bn_v16, [[sym("imm-i"), 32]]], [sym("blk-ref"), bn_tl, None]],
                None,
                None
            ),
            None
        )
        b_v16 = xa_air_mk_blk(
            0,
            bn_v16,
            [[v_vi, "i64"]],
            xa_air_list_to_vec(
                [
                    xa_air_mk_inst([[v_vl, vt]], "v.load", [it, sp_op, [sym("var"), v_vi]], None, None, None),
                    xa_air_mk_inst(
                        None,
                        "v.store",
                        [it, dp_op, [sym("var"), v_vi], [sym("var"), v_vl]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        [[v_vi1, "i64"]],
                        "l.add",
                        [[sym("var"), v_vi], [sym("imm-i"), 16]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst([[v_cv, "b1"]], "l.lt", [[sym("var"), v_vi1], [sym("var"), v_n16]], None, None, None)
                ]
            ),
            xa_air_mk_term(
                "br",
                [[sym("var"), v_cv], [sym("blk-ref"), bn_v16, [[sym("var"), v_vi1]]], [sym("blk-ref"), bn_tl, None]],
                None,
                None
            ),
            ["loop-header", "cold"]
        )
        b_tl = xa_air_mk_blk(
            0,
            bn_tl,
            None,
            xa_air_list_to_vec(
                [
                    xa_air_mk_inst([[v_v0, vt]], "v.load", [it, sp_op, [sym("imm-i"), 0]], None, None, None),
                    xa_air_mk_inst(
                        None,
                        "v.store",
                        [it, dp_op, [sym("imm-i"), 0], [sym("var"), v_v0]],
                        None,
                        None,
                        None
                    )
                ]
            ),
            xa_air_mk_term("jump", [exit_bref], None, None),
            None
        )
        return [bn_chk, v_lm, [b_chk, b_hi, b_al, b_vi, b_v2, b_v16, b_tl, b_fb]]

# Emit exact non-overlapping zero stores for constant range `[off, off + rem)` (`1 <= rem <= 64`).
# local
def xa_r8ml_const_zero_insts(dst, off: int, rem: int, pfx, k: int, acc):
    if (rem <= 0):
        return reverse(acc)
    else:
        w = (8 if (rem >= 8) else (4 if (rem >= 4) else (2 if (rem >= 2) else 1)))
        mty = ("i64" if al_num_eq(w, 8) else ("i32" if al_num_eq(w, 4) else ("i16" if al_num_eq(w, 2) else "i8")))
        vn = (pfx + ("z" + str(k)))
        acc1 = (
            cons(
                xa_air_mk_inst(
                    None,
                    "l.store",
                    [[sym("imm-type"), "i64"], dst, [sym("imm-i"), off], [sym("imm-i"), 0]],
                    None,
                    None,
                    None
                ),
                acc
            )
            if al_num_eq(w, 8)
            else cons(
                xa_air_mk_inst(
                    None,
                    "l.store",
                    [[sym("imm-type"), mty], dst, [sym("imm-i"), off], [sym("var"), vn]],
                    None,
                    None,
                    None
                ),
                cons(
                    xa_air_mk_inst(
                        [[vn, mty]],
                        "l.trunc",
                        [[sym("imm-type"), mty], [sym("imm-i"), 0]],
                        None,
                        None,
                        None
                    ),
                    acc
                )
            )
        )
        return xa_r8ml_const_zero_insts(dst, al_wrap((off + w)), al_wrap((rem - w)), pfx, al_wrap((k + 1)), acc1)

# Return the unique constant `imm-i` entry argument passed into `hq-nm` across all non-backedge preds, or nil.
# local
def xa_r8ml_const_entry_arg(blocks: list[Any], i: int, n: int, skip_nm, hq_nm, found):
    if (i >= n):
        if al_eq(found, sym("none")):
            return None
        else:
            return found
    else:
        blk = al_vec_ref(blocks, i)
        tm = xa_air_blk_term(blk)
        if (al_equal(xa_air_blk_name(blk), skip_nm) or (tm is None)):
            return xa_r8ml_const_entry_arg(blocks, al_wrap((i + 1)), n, skip_nm, hq_nm, found)
        else:
            nf = xa_r8ml_const_entry_in_args(xa_air_term_args(tm), hq_nm, found)
            if (nf is None):
                return None
            else:
                return xa_r8ml_const_entry_arg(blocks, al_wrap((i + 1)), n, skip_nm, hq_nm, nf)

# Scan terminator args `xs` (including `sw-arm` targets) for `(blk-ref hq-nm ((imm-i C)))` consistency.
# local
def xa_r8ml_const_entry_in_args(xs, hq_nm, found):
    if (xs is None):
        return found
    else:
        a = head(xs)
        tg = (xa_air_v_op_tag(a) if pairp(a) else None)
        if (al_eq(tg, sym("blk-ref")) and al_equal(xa_air_v_op_arg1(a), hq_nm)):
            ea = xa_air_v_op_arg2(a)
            if (pairp(ea) and
                (tail(ea) is None) and
                al_eq(xa_air_v_op_tag(head(ea)), sym("imm-i")) and
                numberp(xa_air_v_op_arg1(head(ea))) and
                (not f64p(xa_air_v_op_arg1(head(ea))))):
                v = xa_air_v_op_arg1(head(ea))
                if (al_eq(found, sym("none")) or al_num_eq(found, v)):
                    return xa_r8ml_const_entry_in_args(tail(xs), hq_nm, v)
                else:
                    return None
            else:
                return None
        elif al_eq(tg, sym("sw-arm")):
            return xa_r8ml_const_entry_in_args(cons(nth(2, a), tail(xs)), hq_nm, found)
        else:
            return xa_r8ml_const_entry_in_args(tail(xs), hq_nm, found)

# Build blocks for overlapping 8B/4B/2B/1B + 16B SIMD zero-fill; returns `(cons entry-nm new-blks)`.
# For constant `16 <= N <= 2^31-1`, tests `(zk - (N - 16)) u<= 8` first in one branch for the hot `8..16`B tail.
# local
def xa_r8ml_build_zero_blks(tag, n_op, dst, wh_zq_nm, exit_bref):
    p = ("mlz" + str(tag) + "_")
    vt = [sym("vec"), "i8", 16]
    it = [sym("imm-type"), vt]
    const_n = (
        xa_air_v_op_arg1(n_op)
        if (al_eq(xa_air_v_op_tag(n_op), sym("imm-i")) and
            numberp(xa_air_v_op_arg1(n_op)) and
            (not f64p(xa_air_v_op_arg1(n_op))) and
            (xa_air_v_op_arg1(n_op) >= 16) and
            (xa_air_v_op_arg1(n_op) <= 2147483647))
        else None
    )
    bn_fast = (p + "f8")
    bn_chk = (p + "chk")
    bn_rem = (p + "rem")
    bn_ge8 = (p + "ge8")
    bn_816 = (p + "816")
    bn_big = (p + "big")
    bn_vi = (p + "vi")
    bn_v16 = (p + "v16")
    bn_vtl = (p + "vtl")
    bn_lt8 = (p + "lt8")
    bn_17 = (p + "17")
    bn_47 = (p + "47")
    bn_13 = (p + "13")
    bn_23 = (p + "23")
    bn_1 = (p + "1")
    v_zk = (p + "zk")
    v_cd = (p + "cd")
    v_rm = (p + "rm")
    v_g8 = (p + "g8")
    v_l16 = (p + "l16")
    v_fsub = (p + "fs")
    v_fok = (p + "fo")
    v_n8 = (p + "n8")
    v_ok = (p + "ok")
    v_vz = (p + "vz")
    v_n16 = (p + "n16")
    v_zi = (p + "zi")
    v_zi1 = (p + "zi1")
    v_cz = (p + "cz")
    v_ng = (p + "ng")
    v_g4 = (p + "g4")
    v_z32 = (p + "z32")
    v_n4 = (p + "n4")
    v_g2 = (p + "g2")
    v_z16 = (p + "z16")
    v_n2 = (p + "n2")
    v_z8 = (p + "z8")
    fb = [sym("blk-ref"), wh_zq_nm, [[sym("var"), v_zk]]]
    jex = xa_air_mk_term("jump", [exit_bref], None, None)
    b_fast = (
        None
        if (const_n is None)
        else xa_air_mk_blk(
            0,
            bn_fast,
            [[v_zk, "i64"]],
            xa_air_list_to_vec(
                [
                    xa_air_mk_inst(
                        [[v_fsub, "i64"]],
                        "l.sub",
                        [[sym("var"), v_zk], [sym("imm-i"), al_wrap((const_n - 16))]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        [[v_fok, "b1"]],
                        "l.ule",
                        [[sym("var"), v_fsub], [sym("imm-i"), 8]],
                        None,
                        None,
                        None
                    )
                ]
            ),
            xa_air_mk_term(
                "br",
                [[sym("var"), v_fok], [sym("blk-ref"), bn_816, None], [sym("blk-ref"), bn_chk, None]],
                None,
                None
            ),
            None
        )
    )
    b_chk = xa_air_mk_blk(
        0,
        bn_chk,
        ([[v_zk, "i64"]] if (const_n is None) else None),
        xa_air_list_to_vec([xa_air_mk_inst([[v_cd, "b1"]], "l.ge", [[sym("var"), v_zk], n_op], None, None, None)]),
        xa_air_mk_term("br", [[sym("var"), v_cd], exit_bref, [sym("blk-ref"), bn_rem, None]], None, None),
        (None if (const_n is None) else ["cold"])
    )
    b_rem = xa_air_mk_blk(
        0,
        bn_rem,
        None,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst([[v_rm, "i64"]], "l.sub", [n_op, [sym("var"), v_zk]], None, None, None),
                xa_air_mk_inst([[v_g8, "b1"]], "l.ge", [[sym("var"), v_rm], [sym("imm-i"), 8]], None, None, None)
            ]
        ),
        xa_air_mk_term(
            "br",
            [[sym("var"), v_g8], [sym("blk-ref"), bn_ge8, None], [sym("blk-ref"), bn_lt8, None]],
            None,
            None
        ),
        (None if (const_n is None) else ["cold"])
    )
    b_ge8 = xa_air_mk_blk(
        0,
        bn_ge8,
        None,
        xa_air_list_to_vec([xa_air_mk_inst([[v_l16, "b1"]], "l.ule", [[sym("var"), v_rm], [sym("imm-i"), 16]], None, None, None)]),
        xa_air_mk_term(
            "br",
            [[sym("var"), v_l16], [sym("blk-ref"), bn_816, None], [sym("blk-ref"), bn_big, None]],
            None,
            None
        ),
        (None if (const_n is None) else ["cold"])
    )
    b_816 = xa_air_mk_blk(
        0,
        bn_816,
        None,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst(
                    None,
                    "l.store",
                    [[sym("imm-type"), "i64"], dst, [sym("var"), v_zk], [sym("imm-i"), 0]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst([[v_n8, "i64"]], "l.sub", [n_op, [sym("imm-i"), 8]], None, None, None),
                xa_air_mk_inst(
                    None,
                    "l.store",
                    [[sym("imm-type"), "i64"], dst, [sym("var"), v_n8], [sym("imm-i"), 0]],
                    None,
                    None,
                    None
                )
            ]
        ),
        jex,
        None
    )
    b_big = xa_air_mk_blk(
        0,
        bn_big,
        None,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst(
                    [[v_ok, "b1"]],
                    "l.ule",
                    [[sym("var"), v_rm], [sym("imm-i"), 2147483631]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term("br", [[sym("var"), v_ok], [sym("blk-ref"), bn_vi, None], fb], None, None),
        ["cold"]
    )
    b_vi = xa_air_mk_blk(
        0,
        bn_vi,
        None,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst([[v_vz, vt]], "v.broadcast", [it, [sym("imm-i"), 0]], None, None, None),
                xa_air_mk_inst([[v_n16, "i64"]], "l.sub", [n_op, [sym("imm-i"), 16]], None, None, None)
            ]
        ),
        xa_air_mk_term("jump", [[sym("blk-ref"), bn_v16, [[sym("var"), v_zk]]]], None, None),
        ["cold"]
    )
    b_v16 = xa_air_mk_blk(
        0,
        bn_v16,
        [[v_zi, "i64"]],
        xa_air_list_to_vec(
            [
                xa_air_mk_inst(None, "v.store", [it, dst, [sym("var"), v_zi], [sym("var"), v_vz]], None, None, None),
                xa_air_mk_inst(
                    [[v_zi1, "i64"]],
                    "l.add",
                    [[sym("var"), v_zi], [sym("imm-i"), 16]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst([[v_cz, "b1"]], "l.le", [[sym("var"), v_zi1], [sym("var"), v_n16]], None, None, None)
            ]
        ),
        xa_air_mk_term(
            "br",
            [
                [sym("var"), v_cz],
                [sym("blk-ref"), bn_v16, [[sym("var"), v_zi1]]],
                [sym("blk-ref"), bn_vtl, None]
            ],
            None,
            None
        ),
        ["loop-header", "cold"]
    )
    b_vtl = xa_air_mk_blk(
        0,
        bn_vtl,
        None,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst(
                    None,
                    "v.store",
                    [it, dst, [sym("var"), v_n16], [sym("var"), v_vz]],
                    None,
                    None,
                    None
                )
            ]
        ),
        jex,
        ["cold"]
    )
    b_lt8 = xa_air_mk_blk(
        0,
        bn_lt8,
        None,
        xa_air_list_to_vec([xa_air_mk_inst([[v_ng, "b1"]], "l.le", [[sym("var"), v_rm], [sym("imm-i"), 0]], None, None, None)]),
        xa_air_mk_term("br", [[sym("var"), v_ng], fb, [sym("blk-ref"), bn_17, None]], None, None),
        ["cold"]
    )
    b_17 = xa_air_mk_blk(
        0,
        bn_17,
        None,
        xa_air_list_to_vec([xa_air_mk_inst([[v_g4, "b1"]], "l.ge", [[sym("var"), v_rm], [sym("imm-i"), 4]], None, None, None)]),
        xa_air_mk_term(
            "br",
            [[sym("var"), v_g4], [sym("blk-ref"), bn_47, None], [sym("blk-ref"), bn_13, None]],
            None,
            None
        ),
        ["cold"]
    )
    b_47 = xa_air_mk_blk(
        0,
        bn_47,
        None,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst(
                    [[v_z32, "i32"]],
                    "l.trunc",
                    [[sym("imm-type"), "i32"], [sym("imm-i"), 0]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    None,
                    "l.store",
                    [[sym("imm-type"), "i32"], dst, [sym("var"), v_zk], [sym("var"), v_z32]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst([[v_n4, "i64"]], "l.sub", [n_op, [sym("imm-i"), 4]], None, None, None),
                xa_air_mk_inst(
                    None,
                    "l.store",
                    [[sym("imm-type"), "i32"], dst, [sym("var"), v_n4], [sym("var"), v_z32]],
                    None,
                    None,
                    None
                )
            ]
        ),
        jex,
        ["cold"]
    )
    b_13 = xa_air_mk_blk(
        0,
        bn_13,
        None,
        xa_air_list_to_vec([xa_air_mk_inst([[v_g2, "b1"]], "l.ge", [[sym("var"), v_rm], [sym("imm-i"), 2]], None, None, None)]),
        xa_air_mk_term(
            "br",
            [[sym("var"), v_g2], [sym("blk-ref"), bn_23, None], [sym("blk-ref"), bn_1, None]],
            None,
            None
        ),
        ["cold"]
    )
    b_23 = xa_air_mk_blk(
        0,
        bn_23,
        None,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst(
                    [[v_z16, "i16"]],
                    "l.trunc",
                    [[sym("imm-type"), "i16"], [sym("imm-i"), 0]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    None,
                    "l.store",
                    [[sym("imm-type"), "i16"], dst, [sym("var"), v_zk], [sym("var"), v_z16]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst([[v_n2, "i64"]], "l.sub", [n_op, [sym("imm-i"), 2]], None, None, None),
                xa_air_mk_inst(
                    None,
                    "l.store",
                    [[sym("imm-type"), "i16"], dst, [sym("var"), v_n2], [sym("var"), v_z16]],
                    None,
                    None,
                    None
                )
            ]
        ),
        jex,
        ["cold"]
    )
    b_1 = xa_air_mk_blk(
        0,
        bn_1,
        None,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst(
                    [[v_z8, "i8"]],
                    "l.trunc",
                    [[sym("imm-type"), "i8"], [sym("imm-i"), 0]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    None,
                    "l.store",
                    [[sym("imm-type"), "i8"], dst, [sym("var"), v_zk], [sym("var"), v_z8]],
                    None,
                    None,
                    None
                )
            ]
        ),
        jex,
        ["cold"]
    )
    tail_blks = [b_chk, b_rem, b_ge8, b_816, b_big, b_vi, b_v16, b_vtl, b_lt8, b_17, b_47, b_13, b_23, b_1]
    if (const_n is None):
        return cons(bn_chk, tail_blks)
    else:
        return cons(bn_fast, cons(b_fast, tail_blks))

# Scan loop headers `i..nb-1` for matching 8B+1B copy or zero-fill loop pairs and apply one rewrite at a time.
# local
def xa_r8ml_scan_round(fn, i: int, tag: int, def_m, pc_m):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    bidx = xa_air_fn_blkidx(fn)
    if (i >= nb):
        return None
    else:
        hq = al_vec_ref(blocks, i)
        hq_nm = xa_air_blk_name(hq)
        qh = (
            xa_r8ml_match_qhdr(hq, def_m)
            if (al_truthy(xa_r8ml_lh_p(hq)) and
                (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(hq), "ml-done"))))
            else None
        )
        if (qh is None):
            return xa_r8ml_scan_round(fn, al_wrap((i + 1)), tag, def_m, pc_m)
        else:
            iv = nth(0, qh)
            n_op = nth(1, qh)
            wbq_nm = nth(2, qh)
            hb_ref = nth(3, qh)
            step_v = nth(4, qh)
            hb_nm = xa_air_v_op_arg1(hb_ref)
            wbq_i = bidx.get(wbq_nm)
            hb_i = bidx.get(hb_nm)
            bh = (
                xa_r8ml_match_bhdr(al_vec_ref(blocks, hb_i), n_op)
                if ((not (wbq_i is None)) and
                    (not (hb_i is None)) and
                    al_num_eq(xa_r8ml_pc(pc_m, wbq_nm), 1) and
                    al_num_eq(xa_r8ml_pc(pc_m, hb_nm), 2))
                else None
            )
            wbb_nm = (None if (bh is None) else nth(1, bh))
            wbb_i = (None if (wbb_nm is None) else bidx.get(wbb_nm))
            ok_sh = (al_bool((not (wbb_i is None))) and al_bool(al_num_eq(xa_r8ml_pc(pc_m, wbb_nm), 1)))
            if (not al_truthy(ok_sh)):
                return xa_r8ml_scan_round(fn, al_wrap((i + 1)), tag, def_m, pc_m)
            else:
                jv = nth(0, bh)
                ex_ref = nth(2, bh)
                skip = map_put(map_put(map_put(map_put({}, hq_nm, True), wbq_nm, True), hb_nm, True), wbb_nm, True)
                ex_uses_iv = xa_r8ml_ops_use_p(xa_air_v_op_arg2(ex_ref), iv)
                ex_uses_jv = xa_r8ml_ops_use_p(xa_air_v_op_arg2(ex_ref), jv)
                valtbl = xa_air_fn_valtbl(fn)
                dead_ivs = (
                    (
                        (
                            (
                                xa_r8ml_blk_defs_dead_p(xa_air_blk_insts(al_vec_ref(blocks, hb_i)), 0, al_len(xa_air_blk_insts(al_vec_ref(blocks, hb_i))), blocks, nb, skip)
                                if al_truthy(xa_r8ml_blk_defs_dead_p(xa_air_blk_insts(al_vec_ref(blocks, i)), 0, al_len(xa_air_blk_insts(al_vec_ref(blocks, i))), blocks, nb, skip))
                                else None
                            )
                            if (not al_truthy(xa_r8ml_used_outside_p(blocks, 0, nb, skip, jv)))
                            else None
                        )
                        if (not al_truthy(xa_r8ml_used_outside_p(blocks, 0, nb, skip, iv)))
                        else None
                    )
                    if (not al_truthy(ex_uses_iv))
                    else None
                )
                cp_ex_ref = (xa_r8ml_subst_ex_ref(ex_ref, jv, n_op) if al_truthy(ex_uses_jv) else ex_ref)
                cp_q = (
                    xa_r8ml_match_copy_body(al_vec_ref(blocks, wbq_i), hq_nm, iv, "i64", 8)
                    if (al_truthy(dead_ivs) and al_num_eq(xa_r8ml_pc(pc_m, hq_nm), 2))
                    else None
                )
                cp_b = (
                    None
                    if (cp_q is None)
                    else xa_r8ml_match_copy_body(al_vec_ref(blocks, wbb_i), hb_nm, jv, "i8", 1)
                )
                cp_ok = (
                    (
                        (
                            (
                                xa_r8ml_has_zero_entry_p(blocks, 0, nb, wbq_nm, hq_nm)
                                if al_equal(str(xa_air_v_op_type(nth(2, cp_q), valtbl)), "ptr")
                                else None
                            )
                            if al_equal(str(xa_air_v_op_type(nth(0, cp_q), valtbl)), "ptr")
                            else None
                        )
                        if al_equal(cp_q, cp_b)
                        else None
                    )
                    if (not (cp_b is None))
                    else None
                )
                zr_q = (
                    xa_r8ml_match_zero_body(al_vec_ref(blocks, wbq_i), hq_nm, iv, "i64", 8, step_v)
                    if (al_truthy(dead_ivs) and (not al_truthy(ex_uses_jv)) and (not al_truthy(cp_ok)))
                    else None
                )
                zr_b = (
                    None
                    if (zr_q is None)
                    else xa_r8ml_match_zero_body(al_vec_ref(blocks, wbb_i), hb_nm, jv, "i8", 1, None)
                )
                zr_ok = (
                    al_bool((not (zr_b is None))) and
                    (al_equal(zr_q, zr_b) and al_equal(str(xa_air_v_op_type(head(zr_q), valtbl)), "ptr"))
                )
                if al_truthy(cp_ok):
                    built = xa_r8ml_build_copy_blks(tag, n_op, nth(0, cp_q), nth(1, cp_q), nth(2, cp_q), nth(3, cp_q), hq_nm, cp_ex_ref, xa_air_fn_valtbl(fn))
                    b0 = xa_r8ml_rebind_qhdr(xa_r8ml_mark_done(blocks, i), i, iv, nth(1, built))
                    b1 = xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_cold(b0, i), wbq_i), hb_i), wbb_i)
                    b2 = xa_r8ml_redir_blks(b1, 0, nb, wbq_nm, hq_nm, nth(0, built), True, None)
                    return xa_air_opt_rebuild_fn(fn, xa_air_opt_l_append_blks(b2, 0, nb, nth(2, built), None))
                elif al_truthy(zr_ok):
                    ck = xa_r8ml_const_entry_arg(blocks, 0, nb, wbq_nm, hq_nm, sym("none"))
                    cn = (
                        xa_air_v_op_arg1(n_op)
                        if ((not (ck is None)) and
                            al_eq(xa_air_v_op_tag(n_op), sym("imm-i")) and
                            numberp(xa_air_v_op_arg1(n_op)) and
                            (not f64p(xa_air_v_op_arg1(n_op))))
                        else None
                    )
                    built = (
                        (
                            lambda p:
                                (
                                    lambda bn:
                                        (
                                            lambda zb:
                                                cons(bn, [zb])
                                        )(xa_air_mk_blk(
                                                0,
                                                bn,
                                                [[(p + "zk"), "i64"]],
                                                xa_air_list_to_vec(xa_r8ml_const_zero_insts(head(zr_q), ck, (cn - ck), p, 0, None)),
                                                xa_air_mk_term("jump", [ex_ref], None, None),
                                                None
                                            ))
                                )((p + "cz"))
                        )(("mlz" + str(tag) + "_"))
                        if ((not (cn is None)) and (ck >= 0) and (cn > ck) and ((cn - ck) <= 64))
                        else xa_r8ml_build_zero_blks(tag, n_op, head(zr_q), hq_nm, ex_ref)
                    )
                    b1 = xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_done(blocks, i), i), wbq_i), hb_i), wbb_i)
                    b2 = xa_r8ml_redir_blks(b1, 0, nb, wbq_nm, hq_nm, head(built), None, None)
                    return xa_air_opt_rebuild_fn(fn, xa_air_opt_l_append_blks(b2, 0, nb, tail(built), None))
                else:
                    return xa_r8ml_scan_round(fn, al_wrap((i + 1)), tag, def_m, pc_m)

# Replace `(var jv)` with `n-op` in `ex-ref`'s block arguments (sound on the fast SIMD copy path where `n >= 16 > 0`).
# local
def xa_r8ml_subst_ex_args(args, jv, n_op, acc):
    if (args is None):
        return reverse(acc)
    else:
        a = head(args)
        return xa_r8ml_subst_ex_args(tail(args), jv, n_op, cons(
            (
                n_op
                if (pairp(a) and al_eq(xa_air_v_op_tag(a), sym("var")) and al_equal(xa_air_v_op_arg1(a), jv))
                else a
            ),
            acc
        ))

# Rewrite `ex-ref = (blk-ref nm args)` replacing `(var jv)` with `n-op`.
# local
def xa_r8ml_subst_ex_ref(ex_ref, jv, n_op):
    return [
        sym("blk-ref"),
        xa_air_v_op_arg1(ex_ref),
        xa_r8ml_subst_ex_args(xa_air_v_op_arg2(ex_ref), jv, n_op, None)
    ]

# True when the non-backedge incoming edge into `hq-nm` passes constant `(imm-i 0)`.
# local
def xa_r8ml_has_zero_entry_p(blocks: list[Any], i: int, n: int, skip_nm, hq_nm):
    if (i >= n):
        return None
    else:
        blk = al_vec_ref(blocks, i)
        tm = xa_air_blk_term(blk)
        if (al_equal(xa_air_blk_name(blk), skip_nm) or (tm is None)):
            return xa_r8ml_has_zero_entry_p(blocks, al_wrap((i + 1)), n, skip_nm, hq_nm)
        elif al_truthy(xa_r8ml_args_has_zero_ref_p(xa_air_term_args(tm), hq_nm)):
            return True
        else:
            return xa_r8ml_has_zero_entry_p(blocks, al_wrap((i + 1)), n, skip_nm, hq_nm)

# True when terminator arg list `xs` contains `(blk-ref hq-nm ((imm-i 0)))`.
# local
def xa_r8ml_args_has_zero_ref_p(xs, hq_nm):
    if (xs is None):
        return None
    elif (pairp(head(xs)) and
        al_eq(xa_air_v_op_tag(head(xs)), sym("blk-ref")) and
        al_equal(xa_air_v_op_arg1(head(xs)), hq_nm) and
        al_equal(xa_air_v_op_arg2(head(xs)), [[sym("imm-i"), 0]])):
        return True
    else:
        return xa_r8ml_args_has_zero_ref_p(tail(xs), hq_nm)

# Stamp `"ml-done"` on block `idx` so a rewritten loop pair is never matched again.
# local
def xa_r8ml_mark_done(blocks: list[Any], idx: int):
    b = al_vec_ref(blocks, idx)
    nb = xa_air_mk_blk(
        xa_air_blk_id(b),
        xa_air_blk_name(b),
        xa_air_blk_params(b),
        xa_air_blk_insts(b),
        xa_air_blk_term(b),
        cons("ml-done", xa_air_blk_attrs(b))
    )
    return vec_set(blocks, idx, nb)

# Fuse adjacent constant-size copy (`mlc*_al -> mlc*_vi -> mlz*_cz`) on the same `dst`: when `mlz*_cz` stores
# zero to `[dst+z_off, dst+z_end)` with `z_off >= ddst + C`, extend the disjoint guard to `dst_end - ddst` and
# place the constant zero stores before the final head `[0..15]` `v.load` to hide store-buffer drain latency.
# local
def xa_r8ml_sched_copy_zero(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    bidx = xa_air_fn_blkidx(fn)
    return xa_r8ml_scz_scan(fn, blocks, 0, nb, bidx)

# Scan `blocks[i..nb)` for a `mlc*_al` block guarding a constant copy `mlc*_vi` jumping into `mlz*_cz`.
# local
def xa_r8ml_scz_scan(fn, blocks: list[Any], i: int, nb: int, bidx):
    if (i >= nb):
        return fn
    else:
        al = al_vec_ref(blocks, i)
        an = xa_air_blk_name(al)
        tm = xa_air_blk_term(al)
        if (not ((al_len(an) >= 7) and
            al_truthy(string_eq_at(an, 0, "mlc")) and
            (not (tm is None)) and
            al_equal(str(xa_air_term_op(tm)), "br"))):
            return xa_r8ml_scz_scan(fn, blocks, al_wrap((i + 1)), nb, bidx)
        else:
            targs = xa_air_term_args(tm)
            vi_nm = xa_air_v_op_arg1(nth(2, targs))
            vi_i = bidx.get(vi_nm)
            vi = (None if (vi_i is None) else al_vec_ref(blocks, vi_i))
            vtm = (None if (vi is None) else xa_air_blk_term(vi))
            cz_nm = (
                xa_air_v_op_arg1(head(xa_air_term_args(vtm)))
                if ((not (vtm is None)) and al_equal(str(xa_air_term_op(vtm)), "jump"))
                else None
            )
            cz_i = (
                bidx.get(cz_nm)
                if ((not (cz_nm is None)) and (al_len(cz_nm) >= 7) and al_truthy(string_eq_at(cz_nm, 0, "mlz")))
                else None
            )
            if ((cz_i is None) or (not al_truthy(xa_r8ml_scz_ok_p(al, vi, al_vec_ref(blocks, cz_i))))):
                return xa_r8ml_scz_scan(fn, blocks, al_wrap((i + 1)), nb, bidx)
            else:
                return xa_r8ml_scz_apply(fn, blocks, i, vi_i, cz_i)

# Verify `al` is a 5-inst disjoint check, `vi` ends in head `v.load`+`v.store`, and `cz` is pure constant zero stores.
# local
def xa_r8ml_scz_ok_p(al, vi, cz):
    ais = xa_air_blk_insts(al)
    vis = xa_air_blk_insts(vi)
    zis = xa_air_blk_insts(cz)
    return (
        al_bool(al_num_eq(al_len(ais), 5)) and
        (
            al_bool((al_len(vis) >= 4)) and
            (
                al_bool((al_len(zis) >= 1)) and
                (
                    al_bool((al_len(zis) <= 12)) and
                    (
                        al_equal(str(xa_air_inst_op(ais[3])), "l.add") and
                        (
                            al_equal(str(xa_air_inst_op(ais[4])), "l.ule") and
                            (
                                al_equal(str(xa_air_inst_op(al_vec_ref(vis, al_wrap((al_len(vis) - 2))))), "v.load") and
                                (
                                    al_equal(str(xa_air_inst_op(al_vec_ref(vis, al_wrap((al_len(vis) - 1))))), "v.store") and
                                    (
                                        al_bool((not (xa_air_blk_term(cz) is None))) and
                                        (
                                            al_equal(str(xa_air_term_op(xa_air_blk_term(cz))), "jump") and
                                            al_bool((not (xa_r8ml_scz_zspan(zis, 0, al_len(zis), nth(1, xa_air_inst_args(al_vec_ref(vis, al_wrap((al_len(vis) - 1))))), 2147483647, -1) is None)))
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

# Return `(min-off . max-end)` of constant zero stores in `zis` targeting `dst`, or nil if invalid.
# local
def xa_r8ml_scz_zspan(zis: list[Any], i: int, n: int, dst, mn: int, mx: int):
    if (i >= n):
        if (mx > 0):
            return cons(mn, mx)
        else:
            return None
    else:
        ins = al_vec_ref(zis, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        if al_equal(op, "l.trunc"):
            return xa_r8ml_scz_zspan(zis, al_wrap((i + 1)), n, dst, mn, mx)
        elif (al_equal(op, "l.store") and
            al_equal(nth(1, as_), dst) and
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i"))):
            ty = str(xa_air_v_op_arg1(nth(0, as_)))
            w = (8 if al_equal(ty, "i64") else (4 if al_equal(ty, "i32") else (2 if al_equal(ty, "i16") else (1 if al_equal(ty, "i8") else 0))))
            o = xa_air_v_op_arg1(nth(2, as_))
            e = al_wrap((o + w))
            if al_num_eq(w, 0):
                return None
            else:
                return xa_r8ml_scz_zspan(zis, al_wrap((i + 1)), n, dst, (o if (o < mn) else mn), (e if (e > mx) else mx))
        else:
            return None

# Extend disjointness span in `al` to cover `z_end` and insert `cz`'s zero stores right before `vi`'s head `v.load`/`v.store`.
# local
def xa_r8ml_scz_apply(fn, blocks: list[Any], al_i: int, vi_i: int, cz_i: int):
    al = al_vec_ref(blocks, al_i)
    vi = al_vec_ref(blocks, vi_i)
    cz = al_vec_ref(blocks, cz_i)
    ais = xa_air_blk_insts(al)
    vis = xa_air_blk_insts(vi)
    zis = xa_air_blk_insts(cz)
    nv = al_len(vis)
    nz = al_len(zis)
    st_h = al_vec_ref(vis, al_wrap((nv - 1)))
    ld_h = al_vec_ref(vis, al_wrap((nv - 2)))
    ddst = xa_air_v_op_arg1(nth(2, xa_air_inst_args(st_h)))
    dsrc = xa_air_v_op_arg1(nth(2, xa_air_inst_args(ld_h)))
    zsp = xa_r8ml_scz_zspan(zis, 0, nz, nth(1, xa_air_inst_args(st_h)), 2147483647, -1)
    zmin = head(zsp)
    zend = tail(zsp)
    old_span = xa_air_v_op_arg1(nth(1, xa_air_inst_args(ais[4])))
    c_src = al_wrap(((old_span >> 1) + 1))
    c_dst = al_wrap((zend - ddst))
    new_k = al_wrap((al_wrap((al_wrap((ddst - dsrc)) + c_dst)) - 1))
    new_span = al_wrap((al_wrap((c_dst + c_src)) - 2))
    if (not ((zmin >= al_wrap((ddst + c_src))) and (c_dst >= c_src) and (new_span <= 4096))):
        return fn
    else:
        a3 = ais[3]
        a4 = ais[4]
        na3 = xa_air_mk_inst(
            xa_air_inst_dsts(a3),
            "l.add",
            [nth(0, xa_air_inst_args(a3)), [sym("imm-i"), new_k]],
            None,
            None,
            None
        )
        na4 = xa_air_mk_inst(
            xa_air_inst_dsts(a4),
            "l.ule",
            [nth(0, xa_air_inst_args(a4)), [sym("imm-i"), new_span]],
            None,
            None,
            None
        )
        nal = xa_air_mk_blk(
            xa_air_blk_id(al),
            xa_air_blk_name(al),
            xa_air_blk_params(al),
            vec_set(vec_set(ais, 3, na3), 4, na4),
            xa_air_blk_term(al),
            xa_air_blk_attrs(al)
        )
        nvis = xa_r8ml_scz_merge_vi(vis, 0, al_wrap((nv - 2)), zis, 0, nz, ld_h, st_h, {}, xa_air_fn_valtbl(fn), {}, None)
        __th_1 = xa_air_mk_blk(
            xa_air_blk_id(vi),
            xa_air_blk_name(vi),
            xa_air_blk_params(vi),
            nvis,
            xa_air_blk_term(cz),
            xa_air_blk_attrs(vi)
        )
        __th_2 = vec_set(vec_set(blocks, al_i, nal), vi_i, __th_1)
        __th_3 = xa_air_opt_rebuild_fn(fn, __th_2)
        return xa_air_opt_l_fn_core(__th_3)

# Allocate a fresh SSA name `(cat pfx (str tag))` absent from `vt` and `taken`; returns `(list nm next-tag taken1)`.
# local
def xa_r8_fresh_var(pfx: str, tag: int, vt, taken):
    cand = (pfx + str(tag))
    if ((mapp(vt) and (cand in vt)) or (cand in taken)):
        return xa_r8_fresh_var(pfx, al_wrap((tag + 1)), vt, taken)
    else:
        return [cand, al_wrap((tag + 1)), map_put(taken, cand, True)]

# Pick the smallest `tag >= tag0` whose `mlc<tag>_` and `mlz<tag>_` prefixes are absent from `vt` and `bidx`.
# local
def xa_r8ml_pick_tag(tag: int, vt, bidx) -> int:
    s = str(tag)
    pc = ("mlc" + (s + "_"))
    pz = ("mlz" + (s + "_"))
    if (((not mapp(vt)) or
            (al_truthy(xa_air_opt_bw_pfx_free_m(vt, pc)) and al_truthy(xa_air_opt_bw_pfx_free_m(vt, pz)))) and
        ((not mapp(bidx)) or
            (al_truthy(xa_air_opt_bw_pfx_free_m(bidx, pc)) and
                al_truthy(xa_air_opt_bw_pfx_free_m(bidx, pz))))):
        return tag
    else:
        return xa_r8ml_pick_tag(al_wrap((tag + 1)), vt, bidx)

# Splice `vis[0..nv2)`, then freshly-named copy of `zis[0..nz)`, then `ld-h`, `st-h` into one instruction vector.
# local
def xa_r8ml_scz_merge_vi(vis: list[Any], i: int, nv2: int, zis: list[Any], j: int, nz: int, ld_h, st_h, rmap, vt, taken, acc):
    if (i < nv2):
        return xa_r8ml_scz_merge_vi(vis, al_wrap((i + 1)), nv2, zis, j, nz, ld_h, st_h, rmap, vt, taken, cons(al_vec_ref(vis, i), acc))
    elif (j < nz):
        zi = xa_air_opt_subst_inst(al_vec_ref(zis, j), rmap)
        ds = xa_air_inst_dsts(zi)
        if (pairp(ds) and (tail(ds) is None)):
            old = xa_air_v_dst_name(head(ds))
            fr = xa_r8_fresh_var(("scz_" + (old + "_")), 0, vt, taken)
            nw = nth(0, fr)
            nzi = xa_air_mk_inst(
                [[nw, xa_air_v_param_type(head(ds))]],
                xa_air_inst_op(zi),
                xa_air_inst_args(zi),
                xa_air_inst_facts(zi),
                xa_air_inst_src(zi),
                xa_air_inst_attrs(zi)
            )
            return xa_r8ml_scz_merge_vi(vis, i, nv2, zis, al_wrap((j + 1)), nz, ld_h, st_h, map_put(rmap, old, [sym("var"), nw]), vt, nth(2, fr), cons(nzi, acc))
        else:
            return xa_r8ml_scz_merge_vi(vis, i, nv2, zis, al_wrap((j + 1)), nz, ld_h, st_h, rmap, vt, taken, cons(zi, acc))
    else:
        return xa_air_list_to_vec(reverse(cons(st_h, cons(ld_h, acc))))

# Iterate `xa-r8ml-scan-round` up to `rem` times (scheduling copy+zero before `fn-core` merges block names).
# local
def xa_r8ml_rounds(fn, tag: int, rem: int, chg):
    if (rem <= 0):
        if al_truthy(chg):
            return xa_air_opt_l_fn_core(xa_air_opt_dce_fn(xa_r8ml_sched_copy_zero(fn)))
        else:
            return fn
    else:
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        sc = xa_r8ml_scan_blks(blocks, 0, nb, {}, {})
        tag1 = xa_r8ml_pick_tag(tag, xa_air_fn_valtbl(fn), xa_air_fn_blkidx(fn))
        nf = xa_r8ml_scan_round(fn, 0, tag1, head(sc), tail(sc))
        if (nf is None):
            if al_truthy(chg):
                return xa_air_opt_l_fn_core(xa_air_opt_dce_fn(xa_r8ml_sched_copy_zero(fn)))
            else:
                return fn
        else:
            return xa_r8ml_rounds(nf, al_wrap((tag1 + 1)), al_wrap((rem - 1)), True)

# True when no instruction result in `insts[i..n)` is referenced outside `skip` blocks.
# local
def xa_r8ml_blk_defs_dead_p(insts: list[Any], i: int, n: int, blocks: list[Any], nb: int, skip):
    if (i >= n):
        return True
    else:
        ds = xa_air_inst_dsts(al_vec_ref(insts, i))
        if (pairp(ds) and
            al_truthy(xa_r8ml_used_outside_p(blocks, 0, nb, skip, xa_air_v_dst_name(head(ds))))):
            return None
        else:
            return xa_r8ml_blk_defs_dead_p(insts, al_wrap((i + 1)), n, blocks, nb, skip)

# Count existing `mlc`/`mlz`-prefixed blocks in `blocks[i..nb)` so re-entering memloop always allocates fresh block names.
# local
def xa_r8ml_count_ml_blks(blocks: list[Any], i: int, nb: int, acc: int):
    if (i >= nb):
        return acc
    else:
        bn = xa_air_blk_name(al_vec_ref(blocks, i))
        return xa_r8ml_count_ml_blks(blocks, al_wrap((i + 1)), nb, (
            al_wrap((acc + 1))
            if (stringp(bn) and
                (al_len(bn) >= 3) and
                (al_truthy(string_eq_at(bn, 0, "mlc")) or al_truthy(string_eq_at(bn, 0, "mlz"))))
            else acc
        ))

# General-purpose AIR-L pass accelerating canonical 8B+1B copy and zero-fill loop pairs via 16B SIMD + overlapping tails.
def xa_air_opt_r8_memloop_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = (al_len(blocks) if vecp(blocks) else 0)
    attrs = xa_air_fn_attrs(fn)
    if ((nb < 4) or
        (xa_air_fn_blkidx(fn) is None) or
        (not al_truthy(xa_air_v_has_attr_p(attrs, "noguard"))) or
        al_truthy(xa_air_v_has_attr_p(attrs, "isr")) or
        al_truthy(xa_air_v_has_attr_p(attrs, "tgt-wasm")) or
        al_truthy(xa_air_v_has_attr_p(attrs, "no-loop-vec")) or
        al_truthy(xa_air_v_has_attr_p(attrs, "opt-size")) or
        al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb)) or
        (xa_r8ml_count_lh(blocks, 0, nb, 0) < 2)):
        return fn
    else:
        return xa_r8ml_rounds(fn, xa_r8ml_count_ml_blks(blocks, 0, nb, 0), 4, None)

# Fold intra-block `(l.load T base (l.add idx K))` and `(l.load T (l.ptr.add base idx) K)` (and matching `l.store`)
# into single-instruction indexed `l.loadx` / `l.storex` (scale 1, disp K) for clean `ptr` accesses.
# local
def xa_r8im_insts(insts: list[Any], i: int, n: int, add_m, padd_m, valtbl, acc, chg):
    if (i >= n):
        return cons((xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts), chg)
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        ds = xa_air_inst_dsts(ins)
        as_ = xa_air_inst_args(ins)
        at = xa_air_inst_attrs(ins)
        d0 = (xa_air_v_dst_name(head(ds)) if (pairp(ds) and (tail(ds) is None)) else None)
        if ((not (d0 is None)) and
            (at is None) and
            al_equal(op, "l.add") and
            pairp(as_) and
            pairp(tail(as_))):
            a0 = nth(0, as_)
            a1 = nth(1, as_)
            if (al_eq(xa_air_v_op_tag(a0), sym("var")) and
                al_eq(xa_air_v_op_tag(a1), sym("imm-i")) and
                (xa_air_v_op_arg1(a1) >= 0) and
                (xa_air_v_op_arg1(a1) <= 2147483647)):
                return xa_r8im_insts(insts, al_wrap((i + 1)), n, map_put(add_m, d0, cons(a0, xa_air_v_op_arg1(a1))), padd_m, valtbl, cons(ins, acc), chg)
            elif (al_eq(xa_air_v_op_tag(a1), sym("var")) and
                al_eq(xa_air_v_op_tag(a0), sym("imm-i")) and
                (xa_air_v_op_arg1(a0) >= 0) and
                (xa_air_v_op_arg1(a0) <= 2147483647)):
                return xa_r8im_insts(insts, al_wrap((i + 1)), n, map_put(add_m, d0, cons(a1, xa_air_v_op_arg1(a0))), padd_m, valtbl, cons(ins, acc), chg)
            else:
                return xa_r8im_insts(insts, al_wrap((i + 1)), n, add_m, padd_m, valtbl, cons(ins, acc), chg)
        elif ((not (d0 is None)) and
            (at is None) and
            al_equal(op, "l.ptr.add") and
            pairp(as_) and
            pairp(tail(as_)) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
            (al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) or
                (al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
                    (xa_air_v_op_arg1(nth(1, as_)) >= 0) and
                    (xa_air_v_op_arg1(nth(1, as_)) <= 65536)))):
            return xa_r8im_insts(insts, al_wrap((i + 1)), n, add_m, map_put(padd_m, d0, cons(nth(0, as_), nth(1, as_))), valtbl, cons(ins, acc), chg)
        elif ((at is None) and
            al_equal(op, "v.load") and
            al_num_eq(xa_list_len(as_), 3) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) and
            (xa_air_v_op_arg1(nth(1, as_)) in padd_m) and
            al_eq(xa_air_v_op_tag(tail(padd_m.get(xa_air_v_op_arg1(nth(1, as_))))), sym("imm-i"))):
            pr = padd_m.get(xa_air_v_op_arg1(nth(1, as_)))
            c = (xa_air_v_op_arg1(tail(pr)) + xa_air_v_op_arg1(nth(2, as_)))
            rw = (
                xa_air_mk_inst(
                    ds,
                    "v.load",
                    [nth(0, as_), head(pr), [sym("imm-i"), c]],
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    None
                )
                if ((c >= 0) and (c <= 2147483647))
                else None
            )
            return xa_r8im_insts(insts, al_wrap((i + 1)), n, add_m, padd_m, valtbl, cons((ins if (rw is None) else rw), acc), (chg if al_truthy(chg) else al_bool((not (rw is None)))))
        elif ((at is None) and
            al_equal(op, "v.store") and
            al_num_eq(xa_list_len(as_), 4) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) and
            (xa_air_v_op_arg1(nth(1, as_)) in padd_m) and
            al_eq(xa_air_v_op_tag(tail(padd_m.get(xa_air_v_op_arg1(nth(1, as_))))), sym("imm-i"))):
            pr = padd_m.get(xa_air_v_op_arg1(nth(1, as_)))
            c = (xa_air_v_op_arg1(tail(pr)) + xa_air_v_op_arg1(nth(2, as_)))
            rw = (
                xa_air_mk_inst(
                    None,
                    "v.store",
                    [nth(0, as_), head(pr), [sym("imm-i"), c], nth(3, as_)],
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    None
                )
                if ((c >= 0) and (c <= 2147483647))
                else None
            )
            return xa_r8im_insts(insts, al_wrap((i + 1)), n, add_m, padd_m, valtbl, cons((ins if (rw is None) else rw), acc), (chg if al_truthy(chg) else al_bool((not (rw is None)))))
        elif ((at is None) and
            al_equal(op, "l.load") and
            al_num_eq(xa_list_len(as_), 3) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
            al_equal(str(xa_air_v_op_type(nth(1, as_), valtbl)), "ptr")):
            bp = nth(1, as_)
            of = nth(2, as_)
            rw = ((
                lambda pr:
                    xa_air_mk_inst(
                        ds,
                        "l.loadx",
                        [nth(0, as_), bp, head(pr), [sym("imm-i"), 1], [sym("imm-i"), tail(pr)]],
                        xa_air_inst_facts(ins),
                        xa_air_inst_src(ins),
                        None
                    )
            )(add_m.get(xa_air_v_op_arg1(of))) if (al_eq(xa_air_v_op_tag(of), sym("var")) and (xa_air_v_op_arg1(of) in add_m)) else ((
                lambda pr:
                    xa_air_mk_inst(
                        ds,
                        "l.loadx",
                        [nth(0, as_), head(pr), tail(pr), [sym("imm-i"), 1], of],
                        xa_air_inst_facts(ins),
                        xa_air_inst_src(ins),
                        None
                    )
            )(padd_m.get(xa_air_v_op_arg1(bp))) if (al_eq(xa_air_v_op_tag(of), sym("imm-i")) and
                (xa_air_v_op_arg1(of) >= 0) and
                (xa_air_v_op_arg1(of) <= 2147483647) and
                (xa_air_v_op_arg1(bp) in padd_m) and
                al_eq(xa_air_v_op_tag(tail(padd_m.get(xa_air_v_op_arg1(bp)))), sym("var"))) else None))
            return xa_r8im_insts(insts, al_wrap((i + 1)), n, add_m, padd_m, valtbl, cons((ins if (rw is None) else rw), acc), (chg if al_truthy(chg) else al_bool((not (rw is None)))))
        elif ((at is None) and
            al_equal(op, "l.store") and
            al_num_eq(xa_list_len(as_), 4) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
            (not al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i16")) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
            al_equal(str(xa_air_v_op_type(nth(1, as_), valtbl)), "ptr")):
            bp = nth(1, as_)
            of = nth(2, as_)
            val = nth(3, as_)
            rw = ((
                lambda pr:
                    xa_air_mk_inst(
                        None,
                        "l.storex",
                        [nth(0, as_), bp, head(pr), [sym("imm-i"), 1], [sym("imm-i"), tail(pr)], val],
                        xa_air_inst_facts(ins),
                        xa_air_inst_src(ins),
                        None
                    )
            )(add_m.get(xa_air_v_op_arg1(of))) if (al_eq(xa_air_v_op_tag(of), sym("var")) and (xa_air_v_op_arg1(of) in add_m)) else ((
                lambda pr:
                    xa_air_mk_inst(
                        None,
                        "l.storex",
                        [nth(0, as_), head(pr), tail(pr), [sym("imm-i"), 1], of, val],
                        xa_air_inst_facts(ins),
                        xa_air_inst_src(ins),
                        None
                    )
            )(padd_m.get(xa_air_v_op_arg1(bp))) if (al_eq(xa_air_v_op_tag(of), sym("imm-i")) and
                (xa_air_v_op_arg1(of) >= 0) and
                (xa_air_v_op_arg1(of) <= 2147483647) and
                (xa_air_v_op_arg1(bp) in padd_m) and
                al_eq(xa_air_v_op_tag(tail(padd_m.get(xa_air_v_op_arg1(bp)))), sym("var"))) else None))
            return xa_r8im_insts(insts, al_wrap((i + 1)), n, add_m, padd_m, valtbl, cons((ins if (rw is None) else rw), acc), (chg if al_truthy(chg) else al_bool((not (rw is None)))))
        else:
            return xa_r8im_insts(insts, al_wrap((i + 1)), n, add_m, padd_m, valtbl, cons(ins, acc), chg)

# Fold intra-block `l.load`/`l.store` with `(l.add idx K)` or `(l.ptr.add base idx)` across all blocks of `fn`.
# local
def xa_r8im_blks(blocks: list[Any], b: int, nb: int, valtbl, acc, chg):
    if (b >= nb):
        return cons((xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else blocks), chg)
    else:
        blk = al_vec_ref(blocks, b)
        iv = xa_air_blk_insts(blk)
        r = xa_r8im_insts(iv, 0, al_len(iv), {}, {}, valtbl, None, None)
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
        return xa_r8im_blks(blocks, al_wrap((b + 1)), nb, valtbl, cons(nblk, acc), (chg if al_truthy(chg) else tail(r)))

# General-purpose pass folding intra-block `ptr` base+index+disp `l.load`/`l.store` into `l.loadx`/`l.storex`.
def xa_air_opt_r8_fold_idx_mem_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = (al_len(blocks) if vecp(blocks) else 0)
    attrs = xa_air_fn_attrs(fn)
    if (al_num_eq(nb, 0) or
        (not al_truthy(xa_air_v_has_attr_p(attrs, "noguard"))) or
        al_truthy(xa_air_v_has_attr_p(attrs, "tgt-wasm"))):
        return fn
    else:
        r = xa_r8im_blks(blocks, 0, nb, xa_air_fn_valtbl(fn), None, None)
        if al_truthy(tail(r)):
            return xa_air_opt_dce_fn(xa_air_opt_rebuild_fn(fn, head(r)))
        else:
            return fn

# True when terminator arg list `xs` contains a `blk-ref` (or `sw-arm` target) targeting `tgt-nm`.
# local
def xa_r8cp_args_target_p(xs, tgt_nm):
    if (xs is None):
        return None
    else:
        a = head(xs)
        tg = (xa_air_v_op_tag(a) if pairp(a) else None)
        if (al_eq(tg, sym("blk-ref")) and al_equal(xa_air_v_op_arg1(a), tgt_nm)):
            return True
        elif al_eq(tg, sym("sw-arm")):
            return xa_r8cp_args_target_p(cons(nth(2, a), tail(xs)), tgt_nm)
        else:
            return xa_r8cp_args_target_p(tail(xs), tgt_nm)

# True when any block in `blks[i..nb)` has a terminator branching back to entry block `entry-nm`.
# local
def xa_r8cp_entry_has_pred_p(blks: list[Any], i: int, nb: int, entry_nm):
    if (i >= nb):
        return None
    else:
        tm = xa_air_blk_term(al_vec_ref(blks, i))
        if ((not (tm is None)) and al_truthy(xa_r8cp_args_target_p(xa_air_term_args(tm), entry_nm))):
            return True
        else:
            return xa_r8cp_entry_has_pred_p(blks, al_wrap((i + 1)), nb, entry_nm)

# True when `fn` is an eligible non-recursive loopy `noguard no-tc` leaf for constant-argument specialization.
# local
def xa_r8cp_callee_ok_p(fn):
    at = xa_air_fn_attrs(fn)
    nm = str(xa_air_fn_name(fn))
    blks = xa_air_fn_blocks(fn)
    nb = (al_len(blks) if vecp(blks) else 0)
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    al_bool((not al_truthy(xa_air_v_has_attr_p(at, "isr")))) and
                                    (
                                        al_bool((not al_truthy(xa_air_v_has_attr_p(at, "entry")))) and
                                        (
                                            al_bool((not al_truthy(xa_air_v_has_attr_p(at, "ffi-export")))) and
                                            (
                                                al_bool((not al_truthy(xa_air_v_has_attr_p(at, "opt-size")))) and
                                                (
                                                    al_bool((not ((al_len(nm) >= 3) and al_truthy(string_eq_at(nm, 0, "rt_"))))) and
                                                    al_bool((not al_truthy(xa_air_opt_has_handler_p(blks, 0, nb))))
                                                )
                                            )
                                        )
                                    )
                                )
                                if al_truthy(xa_air_v_has_attr_p(at, "no-tc"))
                                else None
                            )
                            if al_truthy(xa_air_v_has_attr_p(at, "noguard"))
                            else None
                        )
                        if (not al_truthy(xa_be_x64_fn_has_vol_p(blks, 0, nb)))
                        else None
                    )
                    if (not al_truthy(xa_r8cp_entry_has_pred_p(blks, 0, nb, xa_air_blk_name(blks[0]))))
                    else None
                )
                if (xa_r8ml_count_lh(blks, 0, nb, 0) > 0)
                else None
            )
            if (nb <= 80)
            else None
        )
        if (nb >= 4)
        else None
    )

# Build a map of parameter name -> param index for `i64` parameters of `fn`.
# local
def xa_r8cp_param_idx(ps, k: int, m):
    if (ps is None):
        return m
    else:
        p = head(ps)
        return xa_r8cp_param_idx(tail(ps), al_wrap((k + 1)), (map_put(m, xa_air_v_param_name(p), k) if al_equal(str(xa_air_v_param_type(p)), "i64") else m))

# True when `i64` param `pnm` is directly used by any comparison (`l.eq`..`l.uge`) or `l.add`/`l.sub` in `fn`.
# local
def xa_r8cp_used_in_cmp_insts(insts: list[Any], i: int, n: int, pnm):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        if ((al_truthy(xa_air_opt_l_cmp_op_p(op)) or al_equal(op, "l.add") or al_equal(op, "l.sub")) and
            al_truthy(xa_r8ml_ops_use_p(xa_air_inst_args(ins), pnm))):
            return True
        else:
            return xa_r8cp_used_in_cmp_insts(insts, al_wrap((i + 1)), n, pnm)

# Block walk for `xa-r8cp-used-in-cmp-insts`.
# local
def xa_r8cp_used_in_cmp_blks(blocks: list[Any], b: int, nb: int, pnm):
    if (b >= nb):
        return None
    elif al_truthy((
        lambda iv:
            xa_r8cp_used_in_cmp_insts(iv, 0, al_len(iv), pnm)
    )(xa_air_blk_insts(al_vec_ref(blocks, b)))):
        return True
    else:
        return xa_r8cp_used_in_cmp_blks(blocks, al_wrap((b + 1)), nb, pnm)

# Collect `((param-idx . const-val) ...)` for constant `imm-i` args in `args` matching interesting `i64` params of `callee`.
# local
def xa_r8cp_match_args(args, ps, k: int, cblks, cnb, acc):
    if ((args is None) or (ps is None)):
        return reverse(acc)
    else:
        a = head(args)
        p = head(ps)
        hit = (
            (
                (
                    (
                        xa_r8cp_used_in_cmp_blks(cblks, 0, cnb, xa_air_v_param_name(p))
                        if (not f64p(xa_air_v_op_arg1(a)))
                        else None
                    )
                    if numberp(xa_air_v_op_arg1(a))
                    else None
                )
                if al_eq(xa_air_v_op_tag(a), sym("imm-i"))
                else None
            )
            if al_equal(str(xa_air_v_param_type(p)), "i64")
            else None
        )
        return xa_r8cp_match_args(tail(args), tail(ps), al_wrap((k + 1)), cblks, cnb, (cons(cons(k, xa_air_v_op_arg1(a)), acc) if al_truthy(hit) else acc))

# Build a unique string key `"callee|k1=v1|..."` for deduplicating specialized clones.
# local
def xa_r8cp_key(cnm, pairs, acc):
    if (pairs is None):
        return (cnm + acc)
    else:
        return xa_r8cp_key(cnm, tail(pairs), (acc + ("|" + (str(head(head(pairs))) + ("=" + str(tail(head(pairs))))))))

# Build substitution map `{param-name -> (imm-i val)}` from `pairs` and `fn`'s entry block params.
# local
def xa_r8cp_subst_map(ps, k: int, pairs, m):
    if ((ps is None) or (pairs is None)):
        return m
    elif al_num_eq(k, head(head(pairs))):
        return xa_r8cp_subst_map(tail(ps), al_wrap((k + 1)), tail(pairs), map_put(m, xa_air_v_param_name(head(ps)), [sym("imm-i"), tail(head(pairs))]))
    else:
        return xa_r8cp_subst_map(tail(ps), al_wrap((k + 1)), pairs, m)

# Substitute constant parameters across all instructions and terminators of `blocks[b..nb)`.
# local
def xa_r8cp_subst_blks(blocks: list[Any], b: int, nb: int, sm, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        iv = xa_air_blk_insts(blk)
        niv = xa_r8cp_subst_insts(iv, 0, al_len(iv), sm, None)
        tm = xa_air_blk_term(blk)
        ntm = (None if (tm is None) else xa_air_opt_subst_term(tm, sm))
        return xa_r8cp_subst_blks(blocks, al_wrap((b + 1)), nb, sm, cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                niv,
                ntm,
                xa_air_blk_attrs(blk)
            ),
            acc
        ))

# Substitute constant parameters across `insts[i..n)`.
# local
def xa_r8cp_subst_insts(insts: list[Any], i: int, n: int, sm, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_r8cp_subst_insts(insts, al_wrap((i + 1)), n, sm, cons(xa_air_opt_subst_inst(al_vec_ref(insts, i), sm), acc))

# Specialize `callee` (pre-memloop IR) into fresh clone `clone-nm` with `pairs` substituted and run `xa-air-opt-l-fn-pre`.
# local
def xa_r8cp_make_clone(callee, clone_nm, pairs):
    blks = xa_air_fn_blocks(callee)
    nb = al_len(blks)
    sm = xa_r8cp_subst_map(xa_air_blk_params(blks[0]), 0, pairs, {})
    nblks = xa_r8cp_subst_blks(blks, 0, nb, sm, None)
    f0 = xa_air_mk_fn(
        clone_nm,
        xa_air_fn_params(callee),
        xa_air_fn_rets(callee),
        xa_air_fn_effects(callee),
        xa_air_fn_caps(callee),
        nblks,
        None,
        None,
        None,
        xa_air_fn_attrs(callee)
    )
    return xa_air_opt_l_fn_pre(xa_air_opt_rebuild_fn(f0, nblks))

# Pick a fresh `xfn_<cnm>__cp<cid>` clone name that does not collide with any existing function or label in `all-names`.
# local
def xa_r8cp_fresh_name(cnm, cid: int, all_names):
    cand = ("xfn_" + (cnm + ("__cp" + str(cid))))
    if ((not (cand in all_names)) and (not (al_sub(cand, 4, al_len(cand)) in all_names))):
        return cons(cand, al_wrap((cid + 1)))
    else:
        return xa_r8cp_fresh_name(cnm, al_wrap((cid + 1)), all_names)

# Rewrite eligible constant-arg `call.rt` sites in `insts[i..n)` of caller `caller-nm`, adding clones to state `st = (vec clones-rev key-map cid)`.
# local
def xa_r8cp_rw_insts(insts: list[Any], i: int, n: int, caller_nm, fn_map, all_names, st, acc, chg):
    if (i >= n):
        return [(xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts), st, chg]
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        cid = al_at(st, 2)
        cnm = (
            str(xa_air_v_op_arg1(head(as_)))
            if (al_equal(op, "call.rt") and pairp(as_) and al_eq(xa_air_v_op_tag(head(as_)), sym("imm-sym")))
            else None
        )
        callee = (
            fn_map.get(cnm)
            if ((not (cnm is None)) and (not al_equal(cnm, caller_nm)) and (cid < 8) and (cnm in fn_map))
            else None
        )
        pairs = (
            None
            if (callee is None)
            else (
                lambda cblks:
                    xa_r8cp_match_args(tail(as_), xa_air_fn_params(callee), 0, cblks, al_len(cblks), None)
            )(xa_air_fn_blocks(callee))
        )
        if (pairs is None):
            return xa_r8cp_rw_insts(insts, al_wrap((i + 1)), n, caller_nm, fn_map, all_names, st, cons(ins, acc), chg)
        else:
            key = xa_r8cp_key(cnm, pairs, "")
            km = al_at(st, 1)
            existing = (km.get(key) if (key in km) else None)
            fr = (cons(existing, cid) if (not (existing is None)) else xa_r8cp_fresh_name(cnm, cid, all_names))
            cl_nm = head(fr)
            st1 = (
                st
                if (not (existing is None))
                else (
                    lambda cl_fn:
                        [cons(cl_fn, al_at(st, 0)), map_put(km, key, cl_nm), tail(fr)]
                )(xa_r8cp_make_clone(callee, cl_nm, pairs))
            )
            nins = xa_air_mk_inst(
                xa_air_inst_dsts(ins),
                "call.rt",
                cons([sym("imm-sym"), cl_nm], tail(as_)),
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            )
            return xa_r8cp_rw_insts(insts, al_wrap((i + 1)), n, caller_nm, fn_map, all_names, st1, cons(nins, acc), True)

# Rewrite eligible constant-arg `call.rt` sites across all blocks of caller `fn`.
# local
def xa_r8cp_rw_blks(blocks: list[Any], b: int, nb: int, caller_nm, fn_map, all_names, st, acc, chg):
    if (b >= nb):
        return [(xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else blocks), st, chg]
    else:
        blk = al_vec_ref(blocks, b)
        iv = xa_air_blk_insts(blk)
        r = xa_r8cp_rw_insts(iv, 0, al_len(iv), caller_nm, fn_map, all_names, st, None, None)
        nblk = (
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
            if al_truthy(nth(2, r))
            else blk
        )
        return xa_r8cp_rw_blks(blocks, al_wrap((b + 1)), nb, caller_nm, fn_map, all_names, nth(1, r), cons(nblk, acc), (chg if al_truthy(chg) else nth(2, r)))

# Index eligible `noguard no-tc` callees (`name -> fn`) without allocating `all-names` when no callee qualifies.
# local
def xa_r8cp_index_callees(fns, m):
    if (fns is None):
        return m
    else:
        f = head(fns)
        return xa_r8cp_index_callees(tail(fns), (map_put(m, str(xa_air_fn_name(f)), f) if al_truthy(xa_r8cp_callee_ok_p(f)) else m))

# Collect all function names in `fns` into set `m` (only invoked when at least one callee qualifies for cloning).
# local
def xa_r8cp_all_names(fns, m):
    if (fns is None):
        return m
    else:
        return xa_r8cp_all_names(tail(fns), map_put(m, str(xa_air_fn_name(head(fns))), True))

# Pre-index eligible `noguard no-tc` callees before per-function pre-loop so unoptimized `fns0` is not retained.
def xa_air_opt_r8_constprop_index(orig_fns):
    fn_map = xa_r8cp_index_callees(orig_fns, {})
    if al_num_eq(al_len(fn_map), 0):
        return None
    else:
        return cons(fn_map, xa_r8cp_all_names(orig_fns, {}))

# Walk all module functions rewriting constant-arg `call.rt` sites to specialized clones (emitting clones first for IPRA).
# local
def xa_r8cp_walk_fns(fns, fn_map, all_names, st, acc):
    if (fns is None):
        return xa_append_fast(reverse(al_at(st, 0)), reverse(acc))
    else:
        fn = head(fns)
        blks = xa_air_fn_blocks(fn)
        nb = (al_len(blks) if vecp(blks) else 0)
        at = xa_air_fn_attrs(fn)
        if (al_num_eq(nb, 0) or (not al_truthy(xa_air_v_has_attr_p(at, "no-tc")))):
            return xa_r8cp_walk_fns(tail(fns), fn_map, all_names, st, cons(fn, acc))
        else:
            r = xa_r8cp_rw_blks(blks, 0, nb, str(xa_air_fn_name(fn)), fn_map, all_names, st, None, None)
            nfn = (xa_air_opt_rebuild_fn(fn, nth(0, r)) if al_truthy(nth(2, r)) else fn)
            return xa_r8cp_walk_fns(tail(fns), fn_map, all_names, nth(1, r), cons(nfn, acc))

# Module-level intra-module constant-argument cloning pass for `noguard no-tc` leaves (matching `-fipa-cp-clone`).
# Takes pre-indexed `(cons fn-map all-names)` (or nil) from `xa-air-opt-r8-constprop-index` to avoid retaining `orig-fns`.
def xa_air_opt_r8_constprop_mod(fns, cp_idx):
    if (cp_idx is None):
        return fns
    else:
        return xa_r8cp_walk_fns(fns, head(cp_idx), tail(cp_idx), [None, {}, 0], None)

# Collect all block indices `b` where variable `vn` is referenced in `blocks[i..nb)` (stopping once `> 2`).
# local
def xa_r8se_use_blks(blocks: list[Any], i: int, nb: int, vn, acc):
    if (i >= nb):
        return acc
    elif (xa_list_len(acc) > 2):
        return acc
    else:
        blk = al_vec_ref(blocks, i)
        iv = xa_air_blk_insts(blk)
        tm = xa_air_blk_term(blk)
        hit = al_or(
            xa_r8ml_insts_use_p(iv, 0, al_len(iv), vn),
            lambda: (xa_r8ml_ops_use_p(xa_air_term_args(tm), vn) if (not (tm is None)) else None)
        )
        return xa_r8se_use_blks(blocks, al_wrap((i + 1)), nb, vn, (cons(i, acc) if al_truthy(hit) else acc))

# Count total instruction+terminator occurrences of `vn` in `wl` (including `blk-ref` and `sw-arm` args).
# local
def xa_r8se_cnt_ops(wl, vn, c: int):
    if (wl is None):
        return c
    else:
        a = head(wl)
        r = tail(wl)
        tg = (xa_air_v_op_tag(a) if pairp(a) else None)
        if (al_eq(tg, sym("var")) and al_equal(xa_air_v_op_arg1(a), vn)):
            return xa_r8se_cnt_ops(r, vn, al_wrap((c + 1)))
        elif al_eq(tg, sym("blk-ref")):
            return xa_r8se_cnt_ops(xa_append_fast(xa_air_v_op_arg2(a), r), vn, c)
        elif al_eq(tg, sym("sw-arm")):
            return xa_r8se_cnt_ops(cons(nth(2, a), r), vn, c)
        else:
            return xa_r8se_cnt_ops(r, vn, c)

# Count uses of `vn` across `blocks[i..nb)`.
# local
def xa_r8se_uses(blocks: list[Any], i: int, nb: int, vn, c: int):
    if ((i >= nb) or (c > 2)):
        return c
    else:
        blk = al_vec_ref(blocks, i)
        iv = xa_air_blk_insts(blk)
        tm = xa_air_blk_term(blk)
        c1 = xa_r8se_uses_insts(iv, 0, al_len(iv), vn, c)
        c2 = (c1 if (tm is None) else xa_r8se_cnt_ops(xa_air_term_args(tm), vn, c1))
        return xa_r8se_uses(blocks, al_wrap((i + 1)), nb, vn, c2)

# Count uses of `vn` in `insts[i..n)`.
# local
def xa_r8se_uses_insts(insts: list[Any], i: int, n: int, vn, c: int):
    if (i >= n):
        return c
    else:
        return xa_r8se_uses_insts(insts, al_wrap((i + 1)), n, vn, xa_r8se_cnt_ops(xa_air_inst_args(al_vec_ref(insts, i)), vn, c))

# Prepend freshly-renamed copies of `(i-shr i-and)` into exclusive single-pred child `ub`, rewrite uses, and mark `cold`.
# Returns `(list blocks1 next-tag taken1)` with SSA names proven absent from `vt` and `taken`.
# local
def xa_r8se_splice_into(blocks: list[Any], ub: int, i_shr, i_and, shr_nm, and_nm, tag: int, vt, taken):
    blk = al_vec_ref(blocks, ub)
    iv = xa_air_blk_insts(blk)
    tm = xa_air_blk_term(blk)
    fs = xa_r8_fresh_var((shr_nm + "_sk"), tag, vt, taken)
    ns = nth(0, fs)
    fa = xa_r8_fresh_var((and_nm + "_sk"), tag, vt, nth(2, fs))
    na = nth(0, fa)
    nt = (nth(1, fs) if (nth(1, fs) > nth(1, fa)) else nth(1, fa))
    i1 = xa_air_mk_inst([[ns, "i64"]], "l.shr", xa_air_inst_args(i_shr), None, None, None)
    i2 = xa_air_mk_inst(
        [[na, "i64"]],
        "l.and",
        [[sym("var"), ns], nth(1, xa_air_inst_args(i_and))],
        None,
        None,
        None
    )
    sm = map_put({}, and_nm, [sym("var"), na])
    niv = xa_r8se_rw_insts(iv, 0, al_len(iv), sm, [i2, i1])
    ntm = (None if (tm is None) else xa_air_opt_subst_term(tm, sm))
    at = xa_air_blk_attrs(blk)
    nat = (at if al_truthy(xa_air_v_has_attr_p(at, "cold")) else cons("cold", at))
    return [
        vec_set(
            blocks,
            ub,
            xa_air_mk_blk(xa_air_blk_id(blk), xa_air_blk_name(blk), xa_air_blk_params(blk), niv, ntm, nat)
        ),
        nt,
        nth(2, fa)
    ]

# Substitute `sm` across `insts[i..n)` onto reversed prefix `acc`.
# local
def xa_r8se_rw_insts(insts: list[Any], i: int, n: int, sm, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_r8se_rw_insts(insts, al_wrap((i + 1)), n, sm, cons(xa_air_opt_subst_inst(al_vec_ref(insts, i), sm), acc))

# True when every block in `ubs` is a non-entry single-pred non-loop block distinct from `src-b`.
# local
def xa_r8se_ubs_ok_p(ubs, src_b: int, blocks: list[Any], pc_m):
    if (ubs is None):
        return True
    elif ((head(ubs) <= 0) or
        al_num_eq(head(ubs), src_b) or
        al_truthy((
            lambda b:
                al_or(
                    xa_r8ml_lh_p(b),
                    lambda: al_bool((not al_num_eq(xa_r8ml_pc(pc_m, xa_air_blk_name(b)), 1)))
                )
        )(al_vec_ref(blocks, head(ubs))))):
        return None
    else:
        return xa_r8se_ubs_ok_p(tail(ubs), src_b, blocks, pc_m)

# Scan block `b` for a leading `(l.shr x K); (l.and shr M)` pair unused in `b` and used only in 1..2 single-pred
# non-loop descendant blocks; sink it into those blocks so the hot non-matching branch skips the extract.
# local
def xa_r8se_scan(fn, blocks: list[Any], b: int, nb: int, pc_m, tag: int):
    if (b >= nb):
        return fn
    else:
        blk = al_vec_ref(blocks, b)
        iv = xa_air_blk_insts(blk)
        ni = al_len(iv)
        if ((ni < 3) or al_truthy(xa_r8ml_lh_p(blk))):
            return xa_r8se_scan(fn, blocks, al_wrap((b + 1)), nb, pc_m, tag)
        else:
            i0 = iv[0]
            i1 = iv[1]
            d0 = xa_air_inst_dsts(i0)
            d1 = xa_air_inst_dsts(i1)
            a0 = xa_air_inst_args(i0)
            a1 = xa_air_inst_args(i1)
            ok0 = (
                al_equal(str(xa_air_inst_op(i0)), "l.shr") and
                (
                    al_equal(str(xa_air_inst_op(i1)), "l.and") and
                    (
                        al_bool((xa_air_inst_attrs(i0) is None)) and
                        (
                            al_bool((xa_air_inst_attrs(i1) is None)) and
                            (
                                pairp(d0) and
                                (
                                    al_bool((tail(d0) is None)) and
                                    (
                                        pairp(d1) and
                                        (
                                            al_bool((tail(d1) is None)) and
                                            (
                                                al_equal(str(xa_air_v_param_type(head(d0))), "i64") and
                                                (
                                                    al_equal(str(xa_air_v_param_type(head(d1))), "i64") and
                                                    (
                                                        al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) and
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) and
                                                            (
                                                                al_equal(xa_air_v_op_arg1(nth(0, a1)), xa_air_v_dst_name(head(d0))) and
                                                                al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i"))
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
            if (not al_truthy(ok0)):
                return xa_r8se_scan(fn, blocks, al_wrap((b + 1)), nb, pc_m, tag)
            else:
                sn = xa_air_v_dst_name(head(d0))
                an = xa_air_v_dst_name(head(d1))
                ubs = (
                    xa_r8se_use_blks(blocks, 0, nb, an, None)
                    if al_num_eq(xa_r8se_uses(blocks, 0, nb, sn, 0), 1)
                    else None
                )
                if ((ubs is None) or
                    (xa_list_len(ubs) > 2) or
                    (not al_truthy(xa_r8se_ubs_ok_p(ubs, b, blocks, pc_m)))):
                    return xa_r8se_scan(fn, blocks, al_wrap((b + 1)), nb, pc_m, tag)
                else:
                    niv = xa_r8se_rw_insts(iv, 2, ni, {}, None)
                    b0 = vec_set(
                        blocks,
                        b,
                        xa_air_mk_blk(
                            xa_air_blk_id(blk),
                            xa_air_blk_name(blk),
                            xa_air_blk_params(blk),
                            niv,
                            xa_air_blk_term(blk),
                            xa_air_blk_attrs(blk)
                        )
                    )
                    sr = xa_r8se_splice_all(ubs, b0, i0, i1, sn, an, tag, xa_air_fn_valtbl(fn), {})
                    nfn = xa_air_opt_rebuild_fn(fn, nth(0, sr))
                    return xa_r8se_scan(nfn, xa_air_fn_blocks(nfn), al_wrap((b + 1)), nb, pc_m, nth(1, sr))

# Splice `(i0, i1)` into each target block in `ubs`; returns `(list blocks1 next-tag taken1)`.
# local
def xa_r8se_splice_all(ubs, blocks: list[Any], i0, i1, sn, an, tag: int, vt, taken):
    if (ubs is None):
        return [blocks, tag, taken]
    else:
        r = xa_r8se_splice_into(blocks, head(ubs), i0, i1, sn, an, tag, vt, taken)
        return xa_r8se_splice_all(tail(ubs), nth(0, r), i0, i1, sn, an, nth(1, r), vt, nth(2, r))

# General-purpose pass sinking unused leading bitfield extracts out of branch headers into exclusive cold children.
def xa_air_opt_r8_sink_extract_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = (al_len(blocks) if vecp(blocks) else 0)
    at = xa_air_fn_attrs(fn)
    if ((nb < 4) or
        (not al_truthy(xa_air_v_has_attr_p(at, "noguard"))) or
        al_truthy(xa_air_v_has_attr_p(at, "opt-size")) or
        al_truthy(xa_air_v_has_attr_p(at, "isr")) or
        al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb))):
        return fn
    else:
        pc_m = tail(xa_r8ml_scan_blks(blocks, 0, nb, {}, {}))
        return xa_r8se_scan(fn, blocks, 0, nb, pc_m, 0)

# True when `blk` is an empty zero-param non-header block whose terminator is `(ret (i K))`, returning `K` or nil.
# local
def xa_r8cr_ret_const(blk):
    iv = xa_air_blk_insts(blk)
    tm = xa_air_blk_term(blk)
    at = xa_air_blk_attrs(blk)
    if ((xa_air_blk_params(blk) is None) and
        al_num_eq((al_len(iv) if vecp(iv) else 0), 0) and
        (not al_truthy(xa_air_v_has_attr_p(at, "loop-header"))) and
        (not al_truthy(xa_air_v_has_attr_p(at, "handler"))) and
        (not (tm is None)) and
        al_equal(str(xa_air_term_op(tm)), "ret") and
        al_truthy((
            lambda as_:
                (
                    pairp(as_) and
                    (
                        al_bool((tail(as_) is None)) and
                        (pairp(head(as_)) and al_eq(xa_air_v_op_tag(head(as_)), sym("imm-i")))
                    )
                )
        )(xa_air_term_args(tm)))):
        return xa_air_v_op_arg1(head(xa_air_term_args(tm)))
    else:
        return None

# Scan `blocks[i..n)` collecting `{const-val -> canonical-bname}`, `{old-bname -> canonical-bname}`,
# whether any loop header exists, and whether any positive/other return exists.
# local
def xa_r8cr_scan(blocks, i: int, n: int, canon_m, redir_m, has_lh, has_other):
    if (i >= n):
        return [canon_m, redir_m, has_lh, has_other]
    else:
        blk = al_vec_ref(blocks, i)
        at = xa_air_blk_attrs(blk)
        lh1 = (has_lh if al_truthy(has_lh) else xa_air_v_has_attr_p(at, "loop-header"))
        k = (None if al_num_eq(i, 0) else xa_r8cr_ret_const(blk))
        if (k is None):
            tm = xa_air_blk_term(blk)
            oth1 = (
                has_other
                if al_truthy(has_other)
                else (al_bool((not (tm is None))) and al_equal(str(xa_air_term_op(tm)), "ret"))
            )
            return xa_r8cr_scan(blocks, al_wrap((i + 1)), n, canon_m, redir_m, lh1, oth1)
        else:
            bn = xa_air_blk_name(blk)
            oth1 = (has_other if al_truthy(has_other) else al_bool((k > 0)))
            if (k in canon_m):
                return xa_r8cr_scan(blocks, al_wrap((i + 1)), n, canon_m, map_put(redir_m, bn, canon_m.get(k)), lh1, oth1)
            else:
                return xa_r8cr_scan(blocks, al_wrap((i + 1)), n, map_put(canon_m, k, bn), redir_m, lh1, oth1)

# Rewrite `blk-ref` targets (including inside `sw-arm`) in terminator arg list `args` using `redir-m`.
# local
def xa_r8cr_rw_args(args, redir_m, acc):
    if (args is None):
        return reverse(acc)
    else:
        a = head(args)
        tg = (xa_air_v_op_tag(a) if pairp(a) else None)
        return xa_r8cr_rw_args(tail(args), redir_m, cons(
            ([sym("blk-ref"), redir_m.get(xa_air_v_op_arg1(a)), xa_air_v_op_arg2(a)] if (al_eq(tg, sym("blk-ref")) and (xa_air_v_op_arg1(a) in redir_m)) else ([
                sym("sw-arm"),
                nth(1, a),
                [sym("blk-ref"), redir_m.get(xa_air_v_op_arg1(nth(2, a))), xa_air_v_op_arg2(nth(2, a))]
            ] if (al_eq(tg, sym("sw-arm")) and
                pairp(nth(2, a)) and
                al_eq(xa_air_v_op_tag(nth(2, a)), sym("blk-ref")) and
                (xa_air_v_op_arg1(nth(2, a)) in redir_m)) else a)),
            acc
        ))

# Rewrite terminator `tm` targets via `redir-m`, and mark canonical `<= 0` return blocks `cold` in `cold-m`.
# local
def xa_r8cr_rewrite(blocks, i: int, n: int, oid: int, redir_m, cold_m, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, i)
        bn = xa_air_blk_name(blk)
        if (bn in redir_m):
            return xa_r8cr_rewrite(blocks, al_wrap((i + 1)), n, oid, redir_m, cold_m, acc)
        else:
            tm = xa_air_blk_term(blk)
            ntm = (
                tm
                if (tm is None)
                else xa_air_mk_term(
                    xa_air_term_op(tm),
                    xa_r8cr_rw_args(xa_air_term_args(tm), redir_m, None),
                    xa_air_term_src(tm),
                    xa_air_term_attrs(tm)
                )
            )
            at = xa_air_blk_attrs(blk)
            nat = (
                cons("cold", at)
                if ((bn in cold_m) and (not al_truthy(xa_air_v_has_attr_p(at, "cold"))))
                else at
            )
            nb = xa_air_mk_blk(oid, bn, xa_air_blk_params(blk), xa_air_blk_insts(blk), ntm, nat)
            return xa_r8cr_rewrite(blocks, al_wrap((i + 1)), n, al_wrap((oid + 1)), redir_m, cold_m, cons(nb, acc))

# Build `{bname -> t}` of canonical `k <= 0` constant-return blocks to mark cold when `has-other` is true.
# local
def xa_r8cr_cold_set(ks, canon_m, has_other, m):
    if (ks is None):
        return m
    else:
        k = head(ks)
        return xa_r8cr_cold_set(tail(ks), canon_m, has_other, (map_put(m, canon_m.get(k), True) if (al_truthy(has_other) and (k <= 0)) else m))

# General-purpose AIR-L pass merging duplicate empty `(ret (i K))` exit blocks and sinking `K <= 0` error returns
# out of loop bodies into the cold tail of loopy `noguard` functions (eliminates inline error epilogues & trampolines).
def xa_air_opt_r8_cold_ret_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = (al_len(blocks) if vecp(blocks) else 0)
    at = xa_air_fn_attrs(fn)
    if ((nb < 6) or
        (not al_truthy(xa_air_v_has_attr_p(at, "noguard"))) or
        al_truthy(xa_air_v_has_attr_p(at, "isr")) or
        al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb))):
        return fn
    else:
        sc = xa_r8cr_scan(blocks, 0, nb, {}, {}, None, None)
        canon_m = nth(0, sc)
        redir_m = nth(1, sc)
        has_lh = nth(2, sc)
        has_other = nth(3, sc)
        if ((not al_truthy(has_lh)) or (al_len(redir_m) < 2)):
            return fn
        else:
            cold_m = xa_r8cr_cold_set(map_keys(canon_m), canon_m, has_other, {})
            nblks = xa_r8cr_rewrite(blocks, 0, nb, 0, redir_m, cold_m, None)
            return xa_air_opt_rebuild_fn(fn, nblks)

# True when `args-t` and `args-f` are equal except at one slot where `args-f` has `v-op` and `args-t` has `(var v1)`.
# local
def xa_r8ic_args_match(at, af, v_op, v1, hits):
    if ((at is None) and (af is None)):
        return al_bool(al_num_eq(hits, 1))
    elif ((at is None) or (af is None)):
        return None
    elif al_equal(head(at), head(af)):
        return xa_r8ic_args_match(tail(at), tail(af), v_op, v1, hits)
    elif (al_equal(head(af), v_op) and
        pairp(head(at)) and
        al_eq(xa_air_v_op_tag(head(at)), sym("var")) and
        al_equal(xa_air_v_op_arg1(head(at)), v1)):
        return xa_r8ic_args_match(tail(at), tail(af), v_op, v1, al_wrap((hits + 1)))
    else:
        return None

# Inspect single-pred empty-param block `inc-blk` for `(= (v1 i64) (l.add v (imm-i 1))); (jump (blk-ref jnm args-t))`.
# local
def xa_r8ic_match_arm(inc_blk, jref):
    iv = xa_air_blk_insts(inc_blk)
    tm = xa_air_blk_term(inc_blk)
    at = xa_air_blk_attrs(inc_blk)
    if (not ((xa_air_blk_params(inc_blk) is None) and
        al_num_eq(al_len(iv), 1) and
        (not al_truthy(xa_air_v_has_attr_p(at, "loop-header"))) and
        (not al_truthy(xa_air_v_has_attr_p(at, "handler"))) and
        (not (tm is None)) and
        al_equal(str(xa_air_term_op(tm)), "jump") and
        al_truthy((
            lambda tas:
                (
                    pairp(tas) and
                    (
                        al_bool((tail(tas) is None)) and
                        (
                            al_eq(xa_air_v_op_tag(head(tas)), sym("blk-ref")) and
                            al_equal(xa_air_v_op_arg1(head(tas)), xa_air_v_op_arg1(jref))
                        )
                    )
                )
        )(xa_air_term_args(tm))))):
        return None
    else:
        ins = iv[0]
        op = str(xa_air_inst_op(ins))
        ds = xa_air_inst_dsts(ins)
        as_ = xa_air_inst_args(ins)
        args_t = xa_air_v_op_arg2(head(xa_air_term_args(tm)))
        args_f = xa_air_v_op_arg2(jref)
        if (al_equal(op, "l.add") and
            pairp(ds) and
            (tail(ds) is None) and
            al_equal(str(xa_air_v_param_type(head(ds))), "i64") and
            pairp(as_) and
            pairp(tail(as_)) and
            (tail(tail(as_)) is None) and
            pairp(nth(1, as_)) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(1, as_)), 1) and
            al_truthy(xa_r8ic_args_match(args_t, args_f, nth(0, as_), xa_air_v_param_name(head(ds)), 0))):
            return [xa_air_v_param_name(head(ds)), nth(0, as_), args_t]
        else:
            return None

# Scan blocks rewriting `(br cmp (blk-ref B_inc nil) (blk-ref B_join args-f))` into branchless `l.zext` + `l.add`.
# local
def xa_r8ic_scan(blocks, i: int, n: int, bidx, pc_m, vt, drop_m, tag: int, taken, acc, chg):
    if (i >= n):
        if al_truthy(chg):
            return cons(xa_r8ic_prune(reverse(acc), drop_m, 0, None), True)
        else:
            return cons(blocks, None)
    else:
        blk = al_vec_ref(blocks, i)
        bn = xa_air_blk_name(blk)
        tm = xa_air_blk_term(blk)
        if ((bn in drop_m) or (tm is None) or (not al_equal(str(xa_air_term_op(tm)), "br"))):
            return xa_r8ic_scan(blocks, al_wrap((i + 1)), n, bidx, pc_m, vt, drop_m, tag, taken, cons(blk, acc), chg)
        else:
            tas = xa_air_term_args(tm)
            c_op = nth(0, tas)
            tref = nth(1, tas)
            fref = nth(2, tas)
            tnm = xa_air_v_op_arg1(tref)
            tid = (
                bidx.get(tnm)
                if ((xa_air_v_op_arg2(tref) is None) and
                    (tnm in pc_m) and
                    al_num_eq(pc_m.get(tnm), 1) and
                    (not al_equal(tnm, bn)) and
                    (tnm in bidx))
                else -1
            )
            m = (xa_r8ic_match_arm(al_vec_ref(blocks, tid), fref) if (tid > 0) else None)
            if (m is None):
                return xa_r8ic_scan(blocks, al_wrap((i + 1)), n, bidx, pc_m, vt, drop_m, tag, taken, cons(blk, acc), chg)
            else:
                v1 = nth(0, m)
                v_op = nth(1, m)
                args_t = nth(2, m)
                fr = xa_r8_fresh_var("_r8ic_", tag, vt, taken)
                vz = nth(0, fr)
                i_z = xa_air_mk_inst([[vz, "i64"]], "l.zext", [[sym("imm-type"), "i64"], c_op], None, None, None)
                i_a = xa_air_mk_inst([[v1, "i64"]], "l.add", [v_op, [sym("var"), vz]], None, None, None)
                iv = xa_air_blk_insts(blk)
                niv = xa_air_opt_licm_vec_append(iv, 0, al_len(iv), [i_z, i_a], None)
                ntm = xa_air_mk_term(
                    "jump",
                    [[sym("blk-ref"), xa_air_v_op_arg1(fref), args_t]],
                    xa_air_term_src(tm),
                    xa_air_term_attrs(tm)
                )
                nblk = xa_air_mk_blk(xa_air_blk_id(blk), bn, xa_air_blk_params(blk), niv, ntm, xa_air_blk_attrs(blk))
                return xa_r8ic_scan(blocks, al_wrap((i + 1)), n, bidx, pc_m, vt, map_put(drop_m, tnm, True), nth(1, fr), nth(2, fr), cons(nblk, acc), True)

# Drop eliminated `B_inc` blocks in `drop-m` and renumber block IDs sequentially.
# local
def xa_r8ic_prune(xs, drop_m, oid: int, acc):
    if (xs is None):
        return xa_air_list_to_vec(reverse(acc))
    else:
        b = head(xs)
        if (xa_air_blk_name(b) in drop_m):
            return xa_r8ic_prune(tail(xs), drop_m, oid, acc)
        else:
            return xa_r8ic_prune(tail(xs), drop_m, al_wrap((oid + 1)), cons(
                xa_air_mk_blk(
                    oid,
                    xa_air_blk_name(b),
                    xa_air_blk_params(b),
                    xa_air_blk_insts(b),
                    xa_air_blk_term(b),
                    xa_air_blk_attrs(b)
                ),
                acc
            ))

# General-purpose if-conversion of single-instruction conditional `+1` increments (`if (c) x += 1`) into `l.zext + l.add`.
def xa_air_opt_r8_ifconv_inc_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = (al_len(blocks) if vecp(blocks) else 0)
    bidx = xa_air_fn_blkidx(fn)
    at = xa_air_fn_attrs(fn)
    if ((nb < 3) or
        (bidx is None) or
        (not al_truthy(xa_air_v_has_attr_p(at, "noguard"))) or
        al_truthy(xa_air_v_has_attr_p(at, "isr")) or
        al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb))):
        return fn
    else:
        pc_m = tail(xa_r8ml_scan_blks(blocks, 0, nb, {}, {}))
        r = xa_r8ic_scan(blocks, 0, nb, bidx, pc_m, xa_air_fn_valtbl(fn), {}, 0, {}, None, None)
        if al_truthy(tail(r)):
            return xa_air_opt_rebuild_fn(fn, head(r))
        else:
            return fn

# Lexicographical `<` on two ASCII identifier strings for canonicalizing commutative sum atoms.
# local
def xa_air_rt_s_str_lt_loop(a, b, i: int, na: int, nb: int):
    if (i >= na):
        return al_bool((na < nb))
    elif (i >= nb):
        return None
    elif (not al_num_eq(al_at(a, i), al_at(b, i))):
        return al_bool((al_at(a, i) < al_at(b, i)))
    else:
        return xa_air_rt_s_str_lt_loop(a, b, al_wrap((i + 1)), na, nb)

# Canonical synthetic DBM atom name `"xa-s-sum|a|b"` (with `a <= b`) representing wrapping 64-bit `(+ a b)`.
def xa_air_rt_s_sum_atom(a, b):
    if al_truthy(xa_air_rt_s_str_lt_loop(a, b, 0, al_len(a), al_len(b))):
        return ("xa-s-sum|" + (a + ("|" + b)))
    else:
        return ("xa-s-sum|" + (b + ("|" + a)))

# True when DBM atom `s` is a synthetic sum atom `"xa-s-sum|a|b"`.
def xa_air_rt_s_sum_atom_p(s):
    return (al_bool((al_len(s) > 10)) and al_equal(al_sub(s, 0, 9), "xa-s-sum|"))

# Extracts `(a . b)` from synthetic sum atom `"xa-s-sum|a|b"`, or nil if malformed (or containing an extra `'|'`).
def xa_air_rt_s_sum_parts(s):
    if (not al_truthy(xa_air_rt_s_sum_atom_p(s))):
        return None
    else:
        bar = xa_air_rt_s_find_bar(s, 9, al_len(s))
        if ((bar < 0) or (xa_air_rt_s_find_bar(s, al_wrap((bar + 1)), al_len(s)) >= 0)):
            return None
        else:
            return cons(al_sub(s, 9, bar), al_sub(s, al_wrap((bar + 1)), al_len(s)))

# Finds the first `'|'` (ASCII 124) in `s[i..n)`, or -1.
# local
def xa_air_rt_s_find_bar(s, i: int, n: int):
    if (i >= n):
        return -1
    elif al_num_eq(al_at(s, i), 124):
        return i
    else:
        return xa_air_rt_s_find_bar(s, al_wrap((i + 1)), n)

# True when identifier string `s` contains no `'|'` delimiter (safe for `"xa-s-sum|a|b"` encoding).
# local
def xa_air_rt_s_no_bar_p(s):
    return al_bool((xa_air_rt_s_find_bar(s, 0, al_len(s)) < 0))

# Collects every `"xa-s-sum|a|b"` atom in `atoms` where either `a == nm` or `b == nm`.
def xa_air_rt_s_sum_atoms_for(atoms, nm, acc):
    if (atoms is None):
        return acc
    else:
        a = head(atoms)
        ps = xa_air_rt_s_sum_parts(a)
        hit = (al_bool((not (ps is None))) and (al_equal(head(ps), nm) or al_equal(tail(ps), nm)))
        return xa_air_rt_s_sum_atoms_for(tail(atoms), nm, (cons(a, acc) if al_truthy(hit) else acc))

# Returns true when `(a + b)` is provably nonnegative and free of signed 64-bit overflow under `fs`.
# Holds either via constant upper bounds `ha + hb <= INT64_MAX`, or via the exact signed nonneg sum theorem:
# if `0 <= a`, `0 <= b`, and `0 <= (a +_64 b)`, then `a + b <= 2^64 - 2` cannot lie in `[2^63, 2^64 - 2]`, so `a + b <= INT64_MAX`.
def xa_air_rt_s_sum_noovf_p(fs, a, b):
    if (not (al_truthy(xa_air_rt_s_no_bar_p(a)) and al_truthy(xa_air_rt_s_no_bar_p(b)))):
        return None
    else:
        z = xa_air_rt_s_zero()
        la = xa_air_rt_s_bound(fs, z, a)
        lb = xa_air_rt_s_bound(fs, z, b)
        if (not ((not (la is None)) and (la <= 0) and (not (lb is None)) and (lb <= 0))):
            return None
        else:
            ls = xa_air_rt_s_bound(fs, z, xa_air_rt_s_sum_atom(a, b))
            if ((not (ls is None)) and (ls <= 0)):
                return True
            else:
                ha = xa_air_rt_s_bound(fs, a, z)
                hb = xa_air_rt_s_bound(fs, b, z)
                return (
                    al_bool((not (ha is None))) and
                    (al_bool((not (hb is None))) and al_bool(((ha + hb) <= 9223372036854775807)))
                )

# Propagates lower-bound facts `other + lo_v <= sum` for every overflow-free `"xa-s-sum|a|b"` mentioning `v`.
def xa_air_rt_s_prop_sum_lb(atoms, v, fs):
    if (atoms is None):
        return fs
    else:
        sa = head(atoms)
        ps = xa_air_rt_s_sum_parts(sa)
        fs1 = (
            (
                lambda z:
                    (
                        lambda other:
                            (
                                lambda lv:
                                    (
                                        xa_air_rt_s_fact_add(fs, other, sa, lv)
                                        if ((not (lv is None)) and (lv <= 0) and al_truthy(xa_air_rt_s_small_p(lv)))
                                        else fs
                                    )
                            )(xa_air_rt_s_bound(fs, z, v))
                    )((tail(ps) if al_equal(head(ps), v) else head(ps)))
            )(xa_air_rt_s_zero())
            if ((not (ps is None)) and al_truthy(xa_air_rt_s_sum_noovf_p(fs, head(ps), tail(ps))))
            else fs
        )
        return xa_air_rt_s_prop_sum_lb(tail(atoms), v, fs1)

# When checking slice access at `idx = (+ a k)` (nonneg), checks whether some `"xa-s-sum|a|b"` in `fs` has
# `k - b <= -w` and `xa-s-sum|a|b <= n` (with overflow-free `a + b`), proving `0 <= a + k <= n - w`.
def xa_air_rt_s_sum_inbounds_p(idx, n, w, env, fs):
    if (not (al_truthy(xa_air_rt_s_form_p(idx, 3)) and
        al_eq(head(idx), sym("+")) and
        symbolp(nth(1, idx)) and
        symbolp(nth(2, idx)))):
        return None
    else:
        a = symbol_to_string(nth(1, idx))
        b = symbol_to_string(nth(2, idx))
        z = xa_air_rt_s_zero()
        if (not (al_eq(xa_sb_get_val(a, env), sym("i64")) and
            al_eq(xa_sb_get_val(b, env), sym("i64")) and
            al_truthy(xa_air_rt_s_prove(fs, z, a, 0)) and
            al_truthy(xa_air_rt_s_prove(fs, z, b, 0)))):
            return None
        else:
            return xa_air_rt_s_sum_inb_scan(xa_air_rt_s_atoms(fs, None), a, b, n, w, fs)

# Scans DBM atoms for a sum atom sharing one operand with `a + b` whose other operand dominates by at least `w`.
# local
def xa_air_rt_s_sum_inb_scan(atoms, a, b, n, w, fs):
    if (atoms is None):
        return None
    else:
        sa = head(atoms)
        ps = xa_air_rt_s_sum_parts(sa)
        if ((not (ps is None)) and
            al_truthy(xa_air_rt_s_sum_noovf_p(fs, head(ps), tail(ps))) and
            al_truthy(xa_air_rt_s_prove(fs, sa, n, 0)) and
            ((al_equal(head(ps), a) and al_truthy(xa_air_rt_s_prove(fs, b, tail(ps), (0 - w)))) or
                (al_equal(tail(ps), a) and al_truthy(xa_air_rt_s_prove(fs, b, head(ps), (0 - w)))) or
                (al_equal(head(ps), b) and al_truthy(xa_air_rt_s_prove(fs, a, tail(ps), (0 - w)))) or
                (al_equal(tail(ps), b) and al_truthy(xa_air_rt_s_prove(fs, a, head(ps), (0 - w)))))):
            return True
        else:
            return xa_air_rt_s_sum_inb_scan(tail(atoms), a, b, n, w, fs)

# Matches `(+ s1 s2)` where both operands are pipe-free i64 locals in `env`, returning `(sum-atom . 0)` or nil.
def xa_air_rt_s_lin_sum_atom(x, env):
    if (al_truthy(xa_air_rt_s_form_p(x, 3)) and
        al_eq(head(x), sym("+")) and
        symbolp(nth(1, x)) and
        symbolp(nth(2, x))):
        a = symbol_to_string(nth(1, x))
        b = symbol_to_string(nth(2, x))
        ea = xa_sb_get(a, env)
        eb = xa_sb_get(b, env)
        if ((not (ea is None)) and
            al_eq(tail(ea), sym("i64")) and
            (not (eb is None)) and
            al_eq(tail(eb), sym("i64")) and
            al_truthy(xa_air_rt_s_no_bar_p(a)) and
            al_truthy(xa_air_rt_s_no_bar_p(b)) and
            al_truthy(xa_air_rt_s_rel_p(a, env)) and
            al_truthy(xa_air_rt_s_rel_p(b, env))):
            return cons(xa_air_rt_s_sum_atom(a, b), 0)
        else:
            return None
    else:
        return None

# Propagates sum lower-bound relations for one operand atom `v` (either a local or a `"xa-s-sum|a|b"` atom).
# local
def xa_air_rt_s_post_cmp_one(l, fs):
    if (l is None):
        return fs
    else:
        a = head(l)
        ps = xa_air_rt_s_sum_parts(a)
        if (not (ps is None)):
            return xa_air_rt_s_prop_sum_lb([a], tail(ps), xa_air_rt_s_prop_sum_lb([a], head(ps), fs))
        elif (not al_equal(a, xa_air_rt_s_zero())):
            sas = xa_air_rt_s_sum_atoms_for(xa_air_rt_s_atoms(fs, None), a, None)
            if (sas is None):
                return fs
            else:
                return xa_air_rt_s_prop_sum_lb(sas, a, fs)
        else:
            return fs

# Propagates overflow-free sum lower-bound facts after comparison facts on `(la, lb)` are recorded in `fs`.
def xa_air_rt_s_post_cmp_sums(la, lb, fs):
    return xa_air_rt_s_post_cmp_one(lb, xa_air_rt_s_post_cmp_one(la, fs))

# Eliminates every `"xa-s-sum|..."` atom mentioning `x` from `fs` before `x` is overwritten or shifted.
def xa_air_rt_s_elim_sums(fs, x):
    sas = xa_air_rt_s_sum_atoms_for(xa_air_rt_s_atoms(fs, None), x, None)
    if (sas is None):
        return fs
    else:
        return xa_air_rt_s_elim_ones(fs, sas)

# True when synthetic sum atom `a` mentions local name `x` as either addend.
def xa_air_rt_s_sum_has_p(a, x):
    ps = xa_air_rt_s_sum_parts(a)
    return (al_bool((not (ps is None))) and (al_equal(head(ps), x) or al_equal(tail(ps), x)))

# True when `e` is `(+ sym K)` or `(+ K sym)` with small integer literal `K` and `(str sym) == nm`, returning `K` or nil.
# local
def xa_air_rt_s_match_sym_add(e, nm):
    if (al_truthy(xa_air_rt_s_form_p(e, 3)) and al_eq(head(e), sym("+"))):
        if (symbolp(nth(1, e)) and
            al_equal(str(nth(1, e)), nm) and
            numberp(nth(2, e)) and
            (not f64p(nth(2, e))) and
            al_truthy(xa_air_rt_s_small_p(nth(2, e)))):
            return nth(2, e)
        elif (symbolp(nth(2, e)) and
            al_equal(str(nth(2, e)), nm) and
            numberp(nth(1, e)) and
            (not f64p(nth(1, e))) and
            al_truthy(xa_air_rt_s_small_p(nth(1, e)))):
            return nth(1, e)
        else:
            return None
    else:
        return None

# True when any `let` binding in `bs` shadows one of the tracked local names `a`, `b`, `c`, `sn`, or `bnd`.
# local
def xa_air_rt_s_sum3_binds_any(bs, a, b, c, sn, bnd):
    if (bs is None):
        return None
    elif (pairp(head(bs)) and
        symbolp(head(head(bs))) and
        al_truthy((
            lambda nm:
                (
                    al_equal(nm, a) or
                    (
                        al_equal(nm, b) or
                        (al_equal(nm, c) or (al_equal(nm, bnd) or (al_bool((not (sn is None))) and al_equal(nm, sn))))
                    )
                )
        )(str(head(head(bs)))))):
        return True
    else:
        return xa_air_rt_s_sum3_binds_any(tail(bs), a, b, c, sn, bnd)

# True when `cond` proves `(< c E)` (either directly `(< c E)` or `(and (< c E) ...)`), returning atom name of `E` or nil.
# local
def xa_air_rt_s_sum3_lt_bound(cond_e, c):
    if (al_truthy(xa_air_rt_s_form_p(cond_e, 3)) and
        al_eq(head(cond_e), sym("<")) and
        symbolp(nth(1, cond_e)) and
        al_equal(str(nth(1, cond_e)), c) and
        symbolp(nth(2, cond_e))):
        return str(nth(2, cond_e))
    elif (pairp(cond_e) and al_eq(head(cond_e), sym("and")) and pairp(tail(cond_e))):
        return xa_air_rt_s_sum3_lt_bound(nth(1, cond_e), c)
    else:
        return None

# Extract `(c . bnd)` from `(< c bnd)` or `(and (< c bnd) ...)`, or nil.
# local
def xa_air_rt_s_sum3_lt_pair(cond_e):
    if (al_truthy(xa_air_rt_s_form_p(cond_e, 3)) and
        al_eq(head(cond_e), sym("<")) and
        symbolp(nth(1, cond_e)) and
        symbolp(nth(2, cond_e))):
        return cons(str(nth(1, cond_e)), str(nth(2, cond_e)))
    elif (pairp(cond_e) and al_eq(head(cond_e), sym("and")) and pairp(tail(cond_e))):
        return xa_air_rt_s_sum3_lt_pair(nth(1, cond_e))
    else:
        return None

# True when inner `while` body is strictly a single `(set! c (+ c 1))` statement (cannot overshoot `bnd`).
# local
def xa_air_rt_s_sum3_inner_ok(xs, c):
    return (
        (
            (
                (
                    al_eq(head(head(xs)), sym("set!")) and
                    (
                        symbolp(nth(1, head(xs))) and
                        (
                            al_equal(str(nth(1, head(xs))), c) and
                            al_equal(xa_air_rt_s_match_sym_add(nth(2, head(xs)), c), 1)
                        )
                    )
                )
                if al_truthy(xa_air_rt_s_form_p(head(xs), 3))
                else None
            )
            if (tail(xs) is None)
            else None
        )
        if pairp(xs)
        else None
    )

# Abstract-step `(a + b) - c` invariant state `st = (delta . (sn . cstep))` across statement list `xs`.
# local
def xa_air_rt_s_sum3_stmts(xs, a, b, c, bnd, st):
    if ((xs is None) or al_eq(st, sym("exit")) or al_eq(st, sym("bad"))):
        return st
    else:
        return xa_air_rt_s_sum3_stmts(tail(xs), a, b, c, bnd, xa_air_rt_s_sum3_stmt(head(xs), a, b, c, bnd, st))

# Handle `(set! v e)` for `xa-air-rt-s-sum3-stmt` (tracks exact mod-2^64 `(a + b) - c` offset and non-wrap `cstep`).
# local
def xa_air_rt_s_sum3_set(v, e, a, b, c, st):
    vn = str(v)
    d = head(st)
    sn = head(tail(st))
    cs = tail(tail(st))
    if al_equal(vn, c):
        k = xa_air_rt_s_match_sym_add(e, c)
        if (not (al_equal(k, 1) and al_num_eq(cs, 0))):
            return sym("bad")
        elif (numberp(d) and (not (sn is None)) and al_equal(d, 0)):
            return cons(sym("snap"), cons(sn, 1))
        elif numberp(d):
            return cons((d - 1), cons(None, 1))
        else:
            return sym("bad")
    elif al_equal(vn, b):
        if (al_equal(e, 0) and numberp(d)):
            return cons(sym("b0"), cons(sn, cs))
        elif (numberp(d) and
            al_truthy((lambda k: (al_bool((not (k is None))) and al_bool((k >= 0))))(xa_air_rt_s_match_sym_add(e, b)))):
            return cons((d + xa_air_rt_s_match_sym_add(e, b)), cons(sn, cs))
        elif (al_eq(d, sym("snap")) and
            (not (sn is None)) and
            al_truthy(xa_air_rt_s_form_p(e, 3)) and
            al_eq(head(e), sym("+")) and
            symbolp(nth(1, e)) and
            al_equal(str(nth(1, e)), b) and
            al_truthy(xa_air_rt_s_form_p(nth(2, e), 3)) and
            al_eq(head(nth(2, e)), sym("-")) and
            symbolp(nth(1, nth(2, e))) and
            al_equal(str(nth(1, nth(2, e))), c) and
            symbolp(nth(2, nth(2, e))) and
            al_equal(str(nth(2, nth(2, e))), sn)):
            return cons(0, cons(None, cs))
        else:
            return sym("bad")
    elif al_equal(vn, a):
        k = xa_air_rt_s_match_sym_add(e, c)
        if (al_eq(d, sym("b0")) and (not (k is None)) and (k >= 0)):
            return cons(k, cons(None, cs))
        else:
            return sym("bad")
    elif ((not (sn is None)) and al_equal(vn, sn)):
        if numberp(d):
            return cons(d, cons(None, cs))
        else:
            return sym("bad")
    else:
        return st

# Abstract-step `(a + b) - c` across one Typed Alien-S statement.
# local
def xa_air_rt_s_sum3_stmt(s, a, b, c, bnd, st):
    if (not (pairp(s) and al_truthy(xa_air_proper_list_p(s)))):
        return sym("bad")
    else:
        op = head(s)
        n = xa_list_len(s)
        d = head(st)
        sn = head(tail(st))
        cs = tail(tail(st))
        if al_eq(op, sym("return")):
            return sym("exit")
        elif al_eq(op, sym("break")):
            if al_equal(d, 0):
                return sym("exit")
            else:
                return sym("bad")
        elif al_eq(op, sym("progn")):
            return xa_air_rt_s_sum3_stmts(tail(s), a, b, c, bnd, st)
        elif (al_eq(op, sym("if")) and (al_num_eq(n, 3) or al_num_eq(n, 4))):
            rt = xa_air_rt_s_sum3_stmts([nth(2, s)], a, b, c, bnd, st)
            re = (xa_air_rt_s_sum3_stmts([nth(3, s)], a, b, c, bnd, st) if al_num_eq(n, 4) else st)
            if al_eq(rt, sym("bad")):
                return sym("bad")
            elif al_eq(re, sym("bad")):
                return sym("bad")
            elif al_eq(rt, sym("exit")):
                return re
            elif al_eq(re, sym("exit")):
                return rt
            elif (pairp(rt) and
                pairp(re) and
                al_equal(head(rt), head(re)) and
                al_equal(head(tail(rt)), head(tail(re)))):
                return cons(
                    head(rt),
                    cons(head(tail(rt)), (tail(tail(rt)) if (tail(tail(rt)) > tail(tail(re))) else tail(tail(re))))
                )
            else:
                return sym("bad")
        elif ((al_eq(op, sym("let")) or al_eq(op, sym("let*"))) and
            (n >= 3) and
            al_truthy(xa_air_proper_list_p(nth(1, s)))):
            bs = nth(1, s)
            if al_truthy(xa_air_rt_s_sum3_binds_any(bs, a, b, c, sn, bnd)):
                return sym("bad")
            elif (al_num_eq(xa_list_len(bs), 1) and
                al_truthy(xa_air_rt_s_form_p(head(bs), 3)) and
                symbolp(head(head(bs))) and
                symbolp(nth(2, head(bs))) and
                al_equal(str(nth(2, head(bs))), c) and
                al_equal(d, 0)):
                r = xa_air_rt_s_sum3_stmts(tail(tail(s)), a, b, c, bnd, cons(0, cons(str(head(head(bs))), cs)))
                if (pairp(r) and numberp(head(r))):
                    return cons(head(r), cons(None, tail(tail(r))))
                elif al_eq(r, sym("exit")):
                    return sym("exit")
                else:
                    return sym("bad")
            else:
                return xa_air_rt_s_sum3_stmts(tail(tail(s)), a, b, c, bnd, st)
        elif (al_eq(op, sym("while")) and (n >= 3)):
            if ((not (sn is None)) and
                (al_equal(d, 0) or al_eq(d, sym("snap"))) and
                al_equal(xa_air_rt_s_sum3_lt_bound(nth(1, s), c), bnd) and
                al_truthy(xa_air_rt_s_sum3_inner_ok(tail(tail(s)), c))):
                return cons(sym("snap"), cons(sn, 1))
            else:
                return sym("bad")
        elif (al_eq(op, sym("set!")) and al_num_eq(n, 3) and symbolp(nth(1, s))):
            return xa_air_rt_s_sum3_set(nth(1, s), nth(2, s), a, b, c, st)
        elif al_truthy(xa_air_rt_in_list_p(
            op,
            [sym("put!"), sym("put-u16!"), sym("put-u32!"), sym("put-u64!"), sym("field-put!")]
        )):
            return st
        else:
            return sym("bad")

# Collect candidate `(a b c)` triples from `assigned` where entry facts prove `0 <= a`, `a == c`, and `b == 0`.
# local
def xa_air_rt_s_sum3_cands_c(cs, a, b, fs, acc):
    if (cs is None):
        return acc
    else:
        c = head(cs)
        return xa_air_rt_s_sum3_cands_c(tail(cs), a, b, fs, (
            cons([a, b, c], acc)
            if ((not al_equal(c, a)) and
                (not al_equal(c, b)) and
                al_truthy(xa_air_rt_s_prove(fs, a, c, 0)) and
                al_truthy(xa_air_rt_s_prove(fs, c, a, 0)))
            else acc
        ))

# Inner loop over `b` (`b == 0`) for `xa-air-rt-s-sum3-cands`.
# local
def xa_air_rt_s_sum3_cands_b(bs, a, assigned, fs, acc):
    if (bs is None):
        return acc
    else:
        b = head(bs)
        z = xa_air_rt_s_zero()
        return xa_air_rt_s_sum3_cands_b(tail(bs), a, assigned, fs, (
            xa_air_rt_s_sum3_cands_c(assigned, a, b, fs, acc)
            if ((not al_equal(b, a)) and
                al_truthy(xa_air_rt_s_prove(fs, z, b, 0)) and
                al_truthy(xa_air_rt_s_prove(fs, b, z, 0)))
            else acc
        ))

# Outer loop over `a` (`0 <= a`) collecting `(a b c)` triples for exact sum-invariant verification.
# local
def xa_air_rt_s_sum3_cands(as_, assigned, fs, acc):
    if (as_ is None):
        return acc
    else:
        a = head(as_)
        z = xa_air_rt_s_zero()
        return xa_air_rt_s_sum3_cands(tail(as_), assigned, fs, (
            xa_air_rt_s_sum3_cands_b(assigned, a, assigned, fs, acc)
            if al_truthy(xa_air_rt_s_prove(fs, z, a, 0))
            else acc
        ))

# Verify each `(a b c)` triple over `(while cond body)` (requiring loop-invariant `bnd`) and inject `0 <= b`, `c <= bnd`, `xa-s-sum|a|b == c`.
# local
def xa_air_rt_s_sum3_check(triples, cond_e, body, assigned, entry_fs, out_fs):
    if (triples is None):
        return out_fs
    else:
        t0 = head(triples)
        a = nth(0, t0)
        b = nth(1, t0)
        c = nth(2, t0)
        z = xa_air_rt_s_zero()
        bnd = xa_air_rt_s_sum3_lt_bound(cond_e, c)
        ok = (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        lambda r:
                                            (al_eq(r, sym("exit")) or (pairp(r) and al_equal(head(r), 0)))
                                    )(xa_air_rt_s_sum3_stmts(body, a, b, c, bnd, cons(0, cons(None, 0))))
                                    if al_truthy(xa_air_rt_s_prove(out_fs, z, c, 0))
                                    else None
                                )
                                if al_truthy(xa_air_rt_s_prove(out_fs, z, a, 0))
                                else None
                            )
                            if al_truthy(xa_air_rt_s_prove(entry_fs, c, bnd, 0))
                            else None
                        )
                        if (not al_truthy(xa_air_rt_in_list_p(bnd, assigned)))
                        else None
                    )
                    if al_truthy(xa_air_rt_s_no_bar_p(b))
                    else None
                )
                if al_truthy(xa_air_rt_s_no_bar_p(a))
                else None
            )
            if (not (bnd is None))
            else None
        )
        nfs = (
            (
                lambda sa:
                    (
                        lambda f1:
                            (
                                lambda f2:
                                    (lambda f3: xa_air_rt_s_fact_add(f3, c, sa, 0))(xa_air_rt_s_fact_add(f2, sa, c, 0))
                            )(xa_air_rt_s_fact_add(f1, c, bnd, 0))
                    )(xa_air_rt_s_fact_add(out_fs, z, b, 0))
            )(xa_air_rt_s_sum_atom(a, b))
            if al_truthy(ok)
            else out_fs
        )
        return xa_air_rt_s_sum3_check(tail(triples), cond_e, body, assigned, entry_fs, nfs)

# Entry point called on loop exit: proves `a + b == c` triples across `(while cond body)` and seeds `xa-s-sum|a|b == c`.
def xa_air_rt_s_sum3_after_while(cond_e, body, assigned, entry_fs, out_fs):
    if (xa_list_len(assigned) < 3):
        return out_fs
    else:
        ts = xa_air_rt_s_sum3_cands(assigned, assigned, entry_fs, None)
        if (ts is None):
            return out_fs
        else:
            return xa_air_rt_s_sum3_check(ts, cond_e, body, assigned, entry_fs, out_fs)

# True when disjunction `g` holds on the zero-trip state (some disjunct is `(= v K)` where `entry-fs` proves `v == K`).
# local
def xa_air_rt_s_ztw_match(g, entry_fs):
    z = xa_air_rt_s_zero()
    if (al_truthy(xa_air_rt_s_form_p(g, 3)) and
        al_eq(head(g), sym("=")) and
        symbolp(nth(1, g)) and
        numberp(nth(2, g)) and
        (not f64p(nth(2, g))) and
        al_truthy(xa_air_rt_s_small_p(nth(2, g)))):
        v = str(nth(1, g))
        k = nth(2, g)
        return (
            xa_air_rt_s_prove(entry_fs, z, v, (0 - k))
            if al_truthy(xa_air_rt_s_prove(entry_fs, v, z, k))
            else None
        )
    elif (pairp(g) and al_eq(head(g), sym("or"))):
        return xa_air_rt_s_ztw_any(tail(g), entry_fs)
    else:
        return None

# Scan disjuncts of `(or ...)` for `xa-air-rt-s-ztw-match`.
# local
def xa_air_rt_s_ztw_any(xs, entry_fs):
    if (xs is None):
        return None
    elif al_truthy(xa_air_rt_s_ztw_match(head(xs), entry_fs)):
        return True
    else:
        return xa_air_rt_s_ztw_any(tail(xs), entry_fs)

# True when DBM atom `a` (including synthetic `"xa-s-sum|x|y"` sum atoms) has no component in `assigned`.
# local
def xa_air_rt_s_atom_inv_p(a, assigned):
    if al_truthy(xa_air_rt_in_list_p(a, assigned)):
        return None
    else:
        ps = xa_air_rt_s_sum_parts(a)
        if (ps is None):
            return True
        else:
            return (
                al_bool((not al_truthy(xa_air_rt_in_list_p(head(ps), assigned)))) and
                al_bool((not al_truthy(xa_air_rt_in_list_p(tail(ps), assigned))))
            )

# Add `iv <= bnd - 1` for every loop-invariant atom `iv` that equaled `c` on loop entry.
# local
def xa_air_rt_s_ztw_add_inv(atoms, c, bnd, assigned, entry_fs, fs):
    if (atoms is None):
        return fs
    else:
        a = head(atoms)
        ok = (
            (
                (
                    (
                        xa_air_rt_s_prove(entry_fs, c, a, 0)
                        if al_truthy(xa_air_rt_s_prove(entry_fs, a, c, 0))
                        else None
                    )
                    if al_truthy(xa_air_rt_s_atom_inv_p(a, assigned))
                    else None
                )
                if (not al_equal(a, bnd))
                else None
            )
            if (not al_equal(a, c))
            else None
        )
        return xa_air_rt_s_ztw_add_inv(tail(atoms), c, bnd, assigned, entry_fs, (xa_air_rt_s_fact_add(fs, a, bnd, -1) if al_truthy(ok) else fs))

# Re-propagate lower bounds for any `"xa-s-sum|x|y"` atom in `fs` whose non-overflow proof just became true.
# local
def xa_air_rt_s_sum_revive(atoms, fs):
    if (atoms is None):
        return fs
    else:
        a = head(atoms)
        ps = xa_air_rt_s_sum_parts(a)
        return xa_air_rt_s_sum_revive(tail(atoms), (
            fs
            if (ps is None)
            else xa_air_rt_s_prop_sum_lb([a], tail(ps), xa_air_rt_s_prop_sum_lb([a], head(ps), fs))
        ))

# Zero-Trip Witness: when `(while (< c bnd) body)` (with loop-invariant `bnd`) is followed by `(if g (return ...))`
# that exits on the zero-trip state (`v == K` from `entry-fs`), the continuation ran >= 1 trip (`c_entry < bnd`, `1 <= bnd`).
def xa_air_rt_s_while_nonzero_trip(wh, if_st, entry_fs, fs2):
    if (not (pairp(wh) and
        al_eq(head(wh), sym("while")) and
        pairp(tail(wh)) and
        al_truthy(xa_air_rt_s_form_p(if_st, 3)) and
        al_eq(head(if_st), sym("if")) and
        pairp(nth(2, if_st)) and
        al_eq(head(nth(2, if_st)), sym("return")) and
        al_truthy(xa_air_rt_s_ztw_match(nth(1, if_st), entry_fs)))):
        return fs2
    else:
        lp = xa_air_rt_s_sum3_lt_pair(nth(1, wh))
        if (lp is None):
            return fs2
        else:
            c = head(lp)
            bnd = tail(lp)
            z = xa_air_rt_s_zero()
            if (not al_truthy(xa_air_rt_s_prove(entry_fs, z, c, 0))):
                return fs2
            else:
                assigned = xa_air_rt_s_assigned(tail(tail(wh)), None)
                if al_truthy(xa_air_rt_in_list_p(bnd, assigned)):
                    return fs2
                else:
                    f1 = xa_air_rt_s_fact_add(fs2, z, bnd, -1)
                    f2 = xa_air_rt_s_ztw_add_inv(xa_air_rt_s_atoms(entry_fs, None), c, bnd, assigned, entry_fs, f1)
                    f3 = xa_air_rt_s_sum_revive(xa_air_rt_s_atoms(f2, None), f2)
                    efs1 = xa_air_rt_s_fact_add(entry_fs, c, bnd, -1)
                    return xa_air_rt_s_sum3_after_while(nth(1, wh), tail(tail(wh)), assigned, efs1, f3)

# True when any instruction in `is[i..n)` is a region, catch, or `h.case` op (disables trap dedup).
# local
def xa_air_dt_unsafe_insts_p(is_, i: int, n: int):
    if (i >= n):
        return None
    else:
        op = str(xa_air_inst_op(al_vec_ref(is_, i)))
        if (al_equal(op, "h.arena.enter") or
            al_equal(op, "h.arena.exit") or
            al_equal(op, "h.catch.enter") or
            al_equal(op, "h.catch.exit") or
            al_equal(op, "h.case")):
            return True
        else:
            return xa_air_dt_unsafe_insts_p(is_, al_wrap((i + 1)), n)

# True when function blocks `blks[bi..nb)` contain handlers, regions, or `h.case` (disables trap block dedup).
def xa_air_dt_unsafe_p(blks, bi: int, nb: int):
    if (bi >= nb):
        return None
    else:
        b = al_vec_ref(blks, bi)
        is_ = xa_air_blk_insts(b)
        if (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "handler")) or
            (vecp(is_) and al_truthy(xa_air_dt_unsafe_insts_p(is_, 0, al_len(is_))))):
            return True
        else:
            return xa_air_dt_unsafe_p(blks, al_wrap((bi + 1)), nb)

# Canonical signature key for a pure cold trap block `b` (0-param trap/unreachable/const-user-err, or 1-val-param i64 trap).
# local
def xa_air_dt_blk_key(b):
    ps = xa_air_blk_params(b)
    is_ = xa_air_blk_insts(b)
    ni = (al_len(is_) if vecp(is_) else 0)
    tm = xa_air_blk_term(b)
    if (tm is None):
        return None
    else:
        top = str(xa_air_term_op(tm))
        ta = xa_air_term_args(tm)
        if (ps is None):
            if (al_num_eq(ni, 0) and al_equal(top, "unreachable")):
                return "unr"
            elif (al_num_eq(ni, 0) and
                al_equal(top, "trap") and
                al_num_eq(xa_list_len(ta), 1) and
                al_eq(xa_air_v_op_tag(head(ta)), sym("imm-sym"))):
                return ("t0:" + str(xa_air_v_op_arg1(head(ta))))
            elif (al_num_eq(ni, 0) and
                al_equal(top, "trap") and
                al_num_eq(xa_list_len(ta), 2) and
                al_eq(xa_air_v_op_tag(head(ta)), sym("imm-sym")) and
                al_equal(str(xa_air_v_op_arg1(head(ta))), "user") and
                al_eq(xa_air_v_op_tag(nth(1, ta)), sym("imm-data"))):
                return ("u1:" + str(xa_air_v_op_arg1(nth(1, ta))))
            elif (al_num_eq(ni, 1) and
                al_equal(top, "trap") and
                al_num_eq(xa_list_len(ta), 2) and
                al_eq(xa_air_v_op_tag(head(ta)), sym("imm-sym")) and
                al_equal(str(xa_air_v_op_arg1(head(ta))), "user") and
                al_eq(xa_air_v_op_tag(nth(1, ta)), sym("var"))):
                i0 = is_[0]
                ds = xa_air_inst_dsts(i0)
                ia = xa_air_inst_args(i0)
                if (al_equal(str(xa_air_inst_op(i0)), "h.const") and
                    pairp(ds) and
                    (tail(ds) is None) and
                    al_equal(nth(0, head(ds)), xa_air_v_op_arg1(nth(1, ta))) and
                    al_num_eq(xa_list_len(ia), 1) and
                    al_eq(xa_air_v_op_tag(head(ia)), sym("imm-data"))):
                    return ("u1:" + str(xa_air_v_op_arg1(head(ia))))
                else:
                    return None
            else:
                return None
        elif (pairp(ps) and
            (tail(ps) is None) and
            al_equal(str(nth(1, head(ps))), "val") and
            (xa_air_v_param_facts(head(ps)) is None) and
            al_num_eq(ni, 0) and
            al_equal(top, "trap") and
            al_num_eq(xa_list_len(ta), 2) and
            al_eq(xa_air_v_op_tag(head(ta)), sym("imm-sym")) and
            al_equal(str(xa_air_v_op_arg1(head(ta))), "i64") and
            al_eq(xa_air_v_op_tag(nth(1, ta)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(1, ta)), nth(0, head(ps)))):
            return "i64p"
        else:
            return None

# Build redirect map `dup-bname -> canon-bname` scanning `blks` backward so highest-index cold copy stays canonical.
# local
def xa_air_dt_scan(blks, bi: int, seen, redir):
    if (bi <= 0):
        return redir
    else:
        b = al_vec_ref(blks, bi)
        k = xa_air_dt_blk_key(b)
        if (k is None):
            return xa_air_dt_scan(blks, al_wrap((bi - 1)), seen, redir)
        else:
            bn = xa_air_blk_name(b)
            c = seen.get(k)
            if (c is None):
                return xa_air_dt_scan(blks, al_wrap((bi - 1)), map_put(seen, k, bn), redir)
            else:
                return xa_air_dt_scan(blks, al_wrap((bi - 1)), seen, map_put(redir, bn, c))

# Rewrite `'blk-ref` and `'sw-arm` targets inside terminator operand list `ops` via `redir`.
# local
def xa_air_dt_rw_ops(ops, redir, acc, chg):
    if (ops is None):
        if al_truthy(chg):
            return reverse(acc)
        else:
            return None
    else:
        o = head(ops)
        tg = (head(o) if pairp(o) else None)
        if al_eq(tg, sym("blk-ref")):
            nt = redir.get(nth(1, o))
            if (nt is None):
                return xa_air_dt_rw_ops(tail(ops), redir, cons(o, acc), chg)
            else:
                return xa_air_dt_rw_ops(tail(ops), redir, cons([sym("blk-ref"), nt, nth(2, o)], acc), True)
        elif al_eq(tg, sym("sw-arm")):
            br = nth(2, o)
            nt = redir.get(nth(1, br))
            if (nt is None):
                return xa_air_dt_rw_ops(tail(ops), redir, cons(o, acc), chg)
            else:
                return xa_air_dt_rw_ops(tail(ops), redir, cons([sym("sw-arm"), nth(1, o), [sym("blk-ref"), nt, nth(2, br)]], acc), True)
        else:
            return xa_air_dt_rw_ops(tail(ops), redir, cons(o, acc), chg)

# Drop redirected trap blocks and rewrite remaining terminator targets across `blks[bi..nb)`.
# local
def xa_air_dt_apply(blks, bi: int, nb: int, redir, acc):
    if (bi >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        b = al_vec_ref(blks, bi)
        bn = xa_air_blk_name(b)
        if (bn in redir):
            return xa_air_dt_apply(blks, al_wrap((bi + 1)), nb, redir, acc)
        else:
            tm = xa_air_blk_term(b)
            na = (None if (tm is None) else xa_air_dt_rw_ops(xa_air_term_args(tm), redir, None, None))
            nb1 = (
                b
                if (na is None)
                else xa_air_mk_blk(
                    xa_air_blk_id(b),
                    bn,
                    xa_air_blk_params(b),
                    xa_air_blk_insts(b),
                    xa_air_mk_term(xa_air_term_op(tm), na, xa_air_term_src(tm), xa_air_term_attrs(tm)),
                    xa_air_blk_attrs(b)
                )
            )
            return xa_air_dt_apply(blks, al_wrap((bi + 1)), nb, redir, cons(nb1, acc))

# Deduplicate identical cold trap blocks (zero-arg traps, const-message user errors, parameterized i64 traps)
# in region/handler-free AIR-L functions after inlining and CFG optimizations (`-Os` and Wasm32).
# Intentionally merges equivalent cold traps across distinct source locations; debug attribution uses the survivor.
def xa_air_opt_dedup_traps_fn(fn):
    blks = xa_air_fn_blocks(fn)
    nb = (al_len(blks) if vecp(blks) else 0)
    if ((nb <= 2) or al_truthy(xa_air_dt_unsafe_p(blks, 0, nb))):
        return fn
    else:
        redir = xa_air_dt_scan(blks, al_wrap((nb - 1)), {}, {})
        if al_num_eq(al_len(redir), 0):
            return fn
        else:
            return xa_air_opt_rebuild_fn(fn, xa_air_dt_apply(blks, 0, nb, redir, None))

# Construct a single-dst AIR instruction with no facts/src/attrs.
def xa_air_r8_mk(vn, ty, op, args):
    return xa_air_mk_inst([[vn, ty]], op, args, None, None, None)

# Return the string opcode of `ins` without allocating when already a string.
def xa_air_r8_opstr(ins):
    o = xa_air_inst_op(ins)
    if stringp(o):
        return o
    else:
        return str(o)

# Return base var name when `ins` is `(l.load (type i64) (var v) (i 3))` (`no-fa` also requires null facts & 1 dst), else nil.
def xa_air_r8_load3_var(ins, no_fa):
    as_ = xa_air_inst_args(ins)
    ds = xa_air_inst_dsts(ins)
    if (al_equal(xa_air_r8_opstr(ins), "l.load") and
        al_num_eq(xa_list_len(as_), 3) and
        (xa_air_inst_attrs(ins) is None) and
        ((not al_truthy(no_fa)) or
            ((xa_air_inst_facts(ins) is None) and pairp(ds) and (tail(ds) is None))) and
        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
        al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i64") and
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
        al_equal(nth(2, as_), [sym("imm-i"), 3])):
        return xa_air_v_op_arg1(nth(1, as_))
    else:
        return None

# Collect terminator edge arg lists targeting `hnm` (tagged `(pb . eargs)` when `pb >= 0`, else bare `eargs`).
def xa_air_r8_term_edges(ops, hnm, pb: int, acc):
    if (ops is None):
        return acc
    else:
        o = head(ops)
        tg = xa_air_v_op_tag(o)
        if (al_eq(tg, sym("blk-ref")) and al_equal(str(xa_air_v_op_arg1(o)), hnm)):
            ea = xa_air_v_op_arg2(o)
            return xa_air_r8_term_edges(tail(ops), hnm, pb, cons((cons(pb, ea) if (pb >= 0) else ea), acc))
        elif al_eq(tg, sym("sw-arm")):
            return xa_air_r8_term_edges(cons(nth(2, o), tail(ops)), hnm, pb, acc)
        else:
            return xa_air_r8_term_edges(tail(ops), hnm, pb, acc)

# Rename `blk` with pre-folded instructions `iv1`, suffix `sfx`, and attributes `nat`.
def xa_air_r8_ren_blk(blk, iv1, vren, bset_n, sfx, nat):
    nis = xa_air_r2u_ren_insts(iv1, 0, al_len(iv1), vren, bset_n, "", "", sfx, None)
    nps = xa_air_r2u_ren_dsts(xa_air_blk_params(blk), vren, None)
    tm = xa_air_blk_term(blk)
    ntm = (
        None
        if (tm is None)
        else xa_air_mk_term(
            xa_air_term_op(tm),
            xa_air_r2u_ren_ops(xa_air_term_args(tm), vren, bset_n, "", "", sfx, None),
            xa_air_term_src(tm),
            xa_air_term_attrs(tm)
        )
    )
    return xa_air_mk_blk(-1, (str(xa_air_blk_name(blk)) + sfx), nps, nis, ntm, nat)

# Emit `z = l.zext i64 cvar; ok = l.and acc-ok z`, returning `(list okn next-id new-acc-is)`.
def xa_air_r8_emit_zand(cvar, acc_ok, id: int, vt, acc_is):
    fz = xa_air_opt_fresh_var("_cd_z", id, vt)
    zn = head(fz)
    fa = xa_air_opt_fresh_var("_cd_a", tail(fz), vt)
    an = head(fa)
    return [
        an,
        tail(fa),
        cons(
            xa_air_r8_mk(an, "i64", "l.and", [[sym("var"), acc_ok], [sym("var"), zn]]),
            cons(xa_air_r8_mk(zn, "i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), cvar]]), acc_is)
        )
    ]

# Allocate `n` fresh SSA names with prefix `pfx` against `vt`: returns `(names-list . next-id)`.
def xa_air_r8_fresh_n(n: int, pfx, id: int, vt, acc):
    if (n <= 0):
        return cons(reverse(acc), id)
    else:
        f = xa_air_opt_fresh_var(pfx, id, vt)
        return xa_air_r8_fresh_n(al_wrap((n - 1)), pfx, tail(f), vt, cons(head(f), acc))

# Build shared loop-analysis context `#(bi vt preds-m idom hm hdrs rn it def-m blocks nb pc)` for `r8us`/`r8cd`, else nil.
def xa_air_r8_loop_ctx(fn, blocks: list[Any], nb: int, need_pc):
    bi = xa_air_fn_blkidx(fn)
    vt = xa_air_fn_valtbl(fn)
    pri = xa_air_opt_blks_pri(blocks, bi)
    preds_m = nth(0, pri)
    rpo = nth(1, pri)
    idom = nth(2, pri)
    if ((not al_num_eq(xa_list_len(rpo), nb)) or al_truthy(xa_air_opt_rpo_has_hcase_p(rpo, blocks))):
        return None
    else:
        hm = xa_air_opt_licm_backedges(rpo, blocks, bi, idom, {})
        hdrs = xa_air_opt_licm_headers(rpo, hm, None)
        if (hdrs is None):
            return None
        else:
            return [
                bi,
                vt,
                preds_m,
                idom,
                hm,
                hdrs,
                xa_air_opt_build_rpo_num(rpo, 0, {}),
                xa_air_dbp_inst_tgts_blks(blocks, 0, nb, {}),
                nth(0, xa_air_r1_scan_blks(blocks, 0, nb, {}, {}, {}, {})),
                blocks,
                nb,
                (xa_air_opt_l_dp_pred_counts(blocks, 0, nb, bi, {}) if al_truthy(need_pc) else None)
            ]

# Compute `(list body pre ptm dset)` for unvisited non-cold loop header `h > 0` with unique clean preheader, else nil.
def xa_air_r8_hdr_dset(h: int, cx: list[Any], flag, max_d: int):
    blocks = cx[9]
    hat = xa_air_blk_attrs(al_vec_ref(blocks, h))
    if ((h <= 0) or
        al_truthy(xa_air_v_has_attr_p(hat, "cold")) or
        al_truthy(xa_air_v_has_attr_p(hat, flag))):
        return None
    else:
        preds_m = cx[2]
        body = xa_air_opt_licm_body_wl(cx[4].get(h), map_put({}, h, True), preds_m, cx[6])
        pre = xa_air_r8us_find_pre(preds_m.get(h), body, -1)
        ptm = (xa_air_blk_term(al_vec_ref(blocks, pre)) if (pre >= 0) else None)
        if ((ptm is None) or (not (xa_air_term_attrs(ptm) is None))):
            return None
        else:
            dsr = xa_air_r3wg_dom_set(blocks, 0, cx[10], h, cx[3], cx[7], {}, 0)
            if ((not (dsr is None)) and (tail(dsr) <= max_d)):
                return [body, pre, ptm, head(dsr)]
            else:
                return None

# Collect all live backedges `(pb . eargs)` targeting header `h` across `rpo`.
def xa_air_kd_sec_backs(rpo, blocks: list[Any], rn, hr: int, hnm, live_m, acc):
    if (rpo is None):
        return acc
    else:
        pb = head(rpo)
        pr = xa_air_opt_rn_get(rn, pb)
        if ((not (pb in live_m)) or (pr is None) or (pr < hr)):
            return xa_air_kd_sec_backs(tail(rpo), blocks, rn, hr, hnm, live_m, acc)
        else:
            tm = xa_air_blk_term(al_vec_ref(blocks, pb))
            return xa_air_kd_sec_backs(tail(rpo), blocks, rn, hr, hnm, live_m, (acc if (tm is None) else xa_air_r8_term_edges(xa_air_term_args(tm), hnm, pb, acc)))

# True when `h` dominates every live backedge source `pb` in `backs` (`h == 0` dominates all).
# local
def xa_air_kd_sec_dom_ok_p(h: int, backs, idom):
    if ((backs is None) or al_num_eq(h, 0)):
        return True
    elif (not al_truthy(xa_air_v_dom_p(h, head(head(backs)), idom))):
        return None
    else:
        return xa_air_kd_sec_dom_ok_p(h, tail(backs), idom)

# Inspect backedge affine steps for param `(idx, pn)`; returns `(d-min . d-max)` or nil.
# local
def xa_air_kd_sec_step(backs, idx: int, pn, mul_m, dmin, dmax):
    if (backs is None):
        if (dmin is None):
            return None
        else:
            return cons(dmin, dmax)
    else:
        ea = tail(head(backs))
        if (idx >= xa_list_len(ea)):
            return None
        else:
            p = xa_air_opt_kd_aff_of(nth(idx, ea), mul_m)
            if ((p is None) or (not al_equal(head(p), pn)) or (tail(p) < 0) or (tail(p) > 1048576)):
                return None
            else:
                d = tail(p)
                return xa_air_kd_sec_step(tail(backs), idx, pn, mul_m, (d if ((dmin is None) or (d < dmin)) else dmin), (d if ((dmax is None) or (d > dmax)) else dmax))

# Find smallest verified max trip count `M` from any constant-positive-step primary IV of `h`.
# local
def xa_air_kd_sec_trips(params, idx: int, fwd_j, seen_j, backs, mul_m, best):
    if ((params is None) or (fwd_j is None) or (seen_j is None)):
        return best
    else:
        pn = xa_air_v_param_name(head(params))
        fj = head(fwd_j)
        sj = head(seen_j)
        st = (
            xa_air_kd_sec_step(backs, idx, pn, mul_m, None, None)
            if (pairp(fj) and
                al_num_eq(head(fj), tail(fj)) and
                pairp(sj) and
                al_num_eq(head(sj), head(fj)) and
                (tail(sj) >= head(fj)))
            else None
        )
        m = (
            (
                lambda t0:
                    (t0 if ((t0 >= 0) and (t0 <= 100000000)) else None)
            )(al_div((tail(sj) - head(fj)), head(st)))
            if (pairp(st) and
                (head(st) > 0) and
                al_num_eq(head(st), tail(st)) and
                ((tail(sj) + head(st)) <= xa_air_opt_kd_max64()))
            else None
        )
        return xa_air_kd_sec_trips(tail(params), al_wrap((idx + 1)), tail(fwd_j), tail(seen_j), backs, mul_m, (m if ((not (m is None)) and ((best is None) or (m < best))) else best))

# Record tight secondary-IV bounds `p_k in [k0_lo, k0_hi + M * d_max]` for header `h` into `sec-m`.
# local
def xa_air_kd_sec_fill(h: int, params, idx: int, fwd_j, seen_j, backs, mul_m, m, sec_m):
    if ((params is None) or (fwd_j is None)):
        return sec_m
    else:
        pn = xa_air_v_param_name(head(params))
        fj = head(fwd_j)
        sj = (head(seen_j) if pairp(seen_j) else None)
        st = (xa_air_kd_sec_step(backs, idx, pn, mul_m, None, None) if pairp(fj) else None)
        nr = (
            (
                lambda lo, hi:
                    (
                        xa_air_opt_kd_mk(lo, hi)
                        if ((lo >= (xa_air_opt_kd_min64() + 67108864)) and (hi <= (xa_air_opt_kd_max64() - 67108864)))
                        else None
                    )
            )(head(fj), (tail(fj) + (m * tail(st))))
            if (pairp(st) and (tail(st) > 0))
            else None
        )
        tighter = (
            al_bool((not (nr is None))) and
            (al_bool((sj is None)) or (al_bool((tail(sj) > tail(nr))) or al_bool((head(sj) < head(nr)))))
        )
        return xa_air_kd_sec_fill(h, tail(params), al_wrap((idx + 1)), tail(fwd_j), (tail(seen_j) if pairp(seen_j) else None), backs, mul_m, m, (map_put(sec_m, (str(h) + ("#" + str(idx))), nr) if al_truthy(tighter) else sec_m))

# Walk headers `hdrs` computing proven secondary-IV bounds from verified `wr1`.
# local
def xa_air_kd_sec_hdrs(hdrs, rpo, blocks, blkidx, rn, spec_m, entry_seed, live_m, seen_m, pend_m, mul_m, idom, acc):
    if (hdrs is None):
        return acc
    else:
        h = head(hdrs)
        blk = al_vec_ref(blocks, h)
        params = xa_air_blk_params(blk)
        seen_j = seen_m.get(h)
        f0 = pend_m.get(h)
        fedges = (cons(entry_seed, f0) if (al_num_eq(h, 0) and (not (entry_seed is None))) else f0)
        ok0 = (
            pairp(params) and
            (
                pairp(seen_j) and
                (
                    pairp(fedges) and
                    (
                        al_bool((not al_truthy(xa_air_opt_kb_any_top_p(fedges)))) and
                        (
                            al_bool((not (h in spec_m))) and
                            al_bool((not al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler"))))
                        )
                    )
                )
            )
        )
        hr = (xa_air_opt_rn_get(rn, h) if al_truthy(ok0) else None)
        backs = (
            None
            if (hr is None)
            else xa_air_kd_sec_backs(rpo, blocks, rn, hr, str(xa_air_blk_name(blk)), live_m, None)
        )
        idom1 = (
            nth(2, xa_air_opt_blks_pri(blocks, blkidx))
            if (pairp(backs) and (h > 0) and (idom is None))
            else idom
        )
        if ((backs is None) or (not al_truthy(xa_air_kd_sec_dom_ok_p(h, backs, idom1)))):
            return xa_air_kd_sec_hdrs(tail(hdrs), rpo, blocks, blkidx, rn, spec_m, entry_seed, live_m, seen_m, pend_m, mul_m, idom1, acc)
        else:
            fwd_j = xa_air_opt_kd_join_edges(params, fedges, None)
            m = xa_air_kd_sec_trips(params, 0, fwd_j, seen_j, backs, mul_m, None)
            return xa_air_kd_sec_hdrs(tail(hdrs), rpo, blocks, blkidx, rn, spec_m, entry_seed, live_m, seen_m, pend_m, mul_m, idom1, (acc if (m is None) else xa_air_kd_sec_fill(h, params, 0, fwd_j, seen_j, backs, mul_m, m, acc)))

# Entry point called by `xa-air-opt-kd-fn-seeded` after `wr1` converges to derive secondary-IV bounds.
def xa_air_opt_kd_sec_bounds(rpo, blocks, blkidx, rn, back_m, spec_m, idom, entry_seed, wr1):
    return xa_air_kd_sec_hdrs(map_keys(back_m), rpo, blocks, blkidx, rn, spec_m, entry_seed, nth(3, wr1), nth(4, wr1), nth(6, wr1), nth(8, wr1), idom, {})

# True when any block in `blks[b..nb)` still contains a direct self-`tailcall` to `nm`.
def xa_air_kd_has_self_tc_p(blks: list[Any], b: int, nb: int, nm):
    if (b >= nb):
        return None
    else:
        tm = xa_air_blk_term(al_vec_ref(blks, b))
        top = ("" if (tm is None) else str(xa_air_term_op(tm)))
        tas = (None if (tm is None) else xa_air_term_args(tm))
        if ((al_equal(top, "tailcall") or al_equal(top, "tailcall.u")) and
            pairp(tas) and
            al_eq(xa_air_v_op_tag(head(tas)), sym("imm-sym")) and
            al_equal(str(xa_air_v_op_arg1(head(tas))), nm)):
            return True
        else:
            return xa_air_kd_has_self_tc_p(blks, al_wrap((b + 1)), nb, nm)

# Extract `(lo . hi)` tagged-bits (for `val (fix)`) or raw `i64` interval from parameter fact list `fs`, else nil.
def xa_air_kd_param_rng_fact(ty, fs):
    if (fs is None):
        return None
    elif (pairp(head(fs)) and
        al_equal(str(head(head(fs))), "range") and
        pairp(tail(head(fs))) and
        pairp(tail(tail(head(fs))))):
        lo = nth(1, head(fs))
        hi = nth(2, head(fs))
        if ((not numberp(lo)) or f64p(lo) or (not numberp(hi)) or f64p(hi) or (lo > hi)):
            return None
        elif (al_equal(ty, "val") and
            al_truthy(xa_air_v_has_fact_p(fs, "fix")) and
            (lo >= -1152921504606846976) and
            (hi <= 1152921504606846975)):
            return xa_air_opt_kd_mk((lo * 8), (hi * 8))
        elif al_equal(ty, "i64"):
            return xa_air_opt_kd_mk(lo, hi)
        else:
            return None
    else:
        return xa_air_kd_param_rng_fact(ty, tail(fs))

# Merge block-0 verified `(range lo hi)` parameter facts with optional caller seed tuple `tup`.
# local
def xa_air_kd_merge_b0_ps(ps, tup, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        r0 = xa_air_kd_param_rng_fact(str(xa_air_v_param_type(p)), xa_air_v_param_facts(p))
        t0 = (head(tup) if pairp(tup) else None)
        m = (t0 if (r0 is None) else (r0 if (t0 is None) else xa_air_opt_kd_meet(r0, t0)))
        return xa_air_kd_merge_b0_ps(tail(ps), (tail(tup) if pairp(tup) else None), cons(m, acc))

# Build merged entry-seed interval tuple for block 0 of `fn` from `tup` and block-0 `(range ...)` facts.
def xa_air_kd_merge_b0_seed(fn, tup):
    blks = xa_air_fn_blocks(fn)
    if al_num_eq(al_len(blks), 0):
        return tup
    else:
        ps = xa_air_blk_params(blks[0])
        if (ps is None):
            return None
        else:
            return xa_air_kd_merge_b0_ps(ps, (tup if (pairp(tup) and al_num_eq(xa_list_len(tup), xa_list_len(ps))) else None), None)

# Match `(l.add`/`l.sub` `var imm)` step definition for `vn`, returning `(base . imm)` or nil.
# local
def xa_air_kd_mod_step_def(vn, def_m):
    ins = def_m.get(vn)
    if (ins is None):
        return None
    else:
        op = xa_air_r8_opstr(ins)
        as_ = xa_air_inst_args(ins)
        if ((al_equal(op, "l.add") or al_equal(op, "l.sub")) and pairp(as_) and pairp(tail(as_))):
            a0 = nth(0, as_)
            a1 = nth(1, as_)
            if (al_eq(xa_air_v_op_tag(a0), sym("var")) and al_eq(xa_air_v_op_tag(a1), sym("imm-i"))):
                return cons(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1))
            elif (al_equal(op, "l.add") and
                al_eq(xa_air_v_op_tag(a1), sym("var")) and
                al_eq(xa_air_v_op_tag(a0), sym("imm-i"))):
                return cons(xa_air_v_op_arg1(a1), xa_air_v_op_arg1(a0))
            else:
                return None
        else:
            return None

# True when every forward/back edge at slot `idx` preserves `0 (mod 8)` for `pn`.
# local
def xa_air_kd_param_mod8_edges(edges, idx: int, pn, def_m, valtbl, is_back):
    if (edges is None):
        return True
    elif (idx >= xa_list_len(head(edges))):
        return None
    else:
        a = nth(idx, head(edges))
        tg = xa_air_v_op_tag(a)
        ok = (
            (
                (
                    lambda sd:
                        (
                            pairp(sd) and
                            (
                                al_equal(head(sd), pn) and
                                (
                                    numberp(tail(sd)) and
                                    (al_bool((not f64p(tail(sd)))) and al_bool(al_num_eq((tail(sd) % 8), 0)))
                                )
                            )
                        )
                )(xa_air_kd_mod_step_def(xa_air_v_op_arg1(a), def_m))
                if al_eq(tg, sym("var"))
                else None
            )
            if al_truthy(is_back)
            else (
                True
                if (al_eq(tg, sym("imm-i")) and
                    numberp(xa_air_v_op_arg1(a)) and
                    (not f64p(xa_air_v_op_arg1(a))) and
                    al_num_eq((xa_air_v_op_arg1(a) % 8), 0))
                else (
                    xa_air_opt_tags_has_p(xa_air_v_val_facts(xa_air_v_op_arg1(a), valtbl), "fix")
                    if al_eq(tg, sym("var"))
                    else None
                )
            )
        )
        if al_truthy(ok):
            return xa_air_kd_param_mod8_edges(tail(edges), idx, pn, def_m, valtbl, is_back)
        else:
            return None

# Collect syntactic `(fwd-edges . back-edges)` targeting `hnm` across `rpo`.
# local
def xa_air_kd_mod8_collect(rpo, blocks: list[Any], rn, hr: int, hnm, fwd, back):
    if (rpo is None):
        return cons(fwd, back)
    else:
        b = head(rpo)
        tm = xa_air_blk_term(al_vec_ref(blocks, b))
        br = xa_air_opt_rn_get(rn, b)
        if ((tm is None) or (br is None)):
            return xa_air_kd_mod8_collect(tail(rpo), blocks, rn, hr, hnm, fwd, back)
        else:
            is_b = al_bool((br >= hr))
            return xa_air_kd_mod8_collect(tail(rpo), blocks, rn, hr, hnm, (fwd if al_truthy(is_b) else xa_air_r8_term_edges(xa_air_term_args(tm), hnm, -1, fwd)), (xa_air_r8_term_edges(xa_air_term_args(tm), hnm, -1, back) if al_truthy(is_b) else back))

# Mark `i64` header params of `h` that are unconditionally `0 (mod 8)` into `acc`.
# local
def xa_air_kd_mod8_params(params, idx: int, fwd, back, def_m, valtbl, acc):
    if (params is None):
        return acc
    else:
        p = head(params)
        pn = xa_air_v_param_name(p)
        ok = (
            (
                xa_air_kd_param_mod8_edges(back, idx, pn, def_m, valtbl, True)
                if al_truthy(xa_air_kd_param_mod8_edges(fwd, idx, pn, def_m, valtbl, None))
                else None
            )
            if al_equal(str(xa_air_v_param_type(p)), "i64")
            else None
        )
        return xa_air_kd_mod8_params(tail(params), al_wrap((idx + 1)), fwd, back, def_m, valtbl, (map_put(acc, ("m8:" + pn), True) if al_truthy(ok) else acc))

# Scan all loop headers in `hdrs` for unconditionally `0 (mod 8)` unboxed `i64` IV parameters.
# local
def xa_air_kd_mod8_hdrs(hdrs, rpo, blocks: list[Any], rn, def_m, valtbl, acc):
    if (hdrs is None):
        return acc
    else:
        h = head(hdrs)
        blk = al_vec_ref(blocks, h)
        ps = xa_air_blk_params(blk)
        hr = (xa_air_opt_rn_get(rn, h) if ((h > 0) and pairp(ps)) else None)
        if (hr is None):
            return xa_air_kd_mod8_hdrs(tail(hdrs), rpo, blocks, rn, def_m, valtbl, acc)
        else:
            fb = xa_air_kd_mod8_collect(rpo, blocks, rn, hr, str(xa_air_blk_name(blk)), None, None)
            nacc = (
                xa_air_kd_mod8_params(ps, 0, head(fb), tail(fb), def_m, valtbl, acc)
                if (pairp(head(fb)) and pairp(tail(fb)))
                else acc
            )
            return xa_air_kd_mod8_hdrs(tail(hdrs), rpo, blocks, rn, def_m, valtbl, nacc)

# Fast check: true when any non-entry header `h > 0` in `hdrs` carries an `i64` parameter.
# local
def xa_air_kd_hdrs_has_i64_p(hdrs, ps, blocks: list[Any]) -> bool:
    if pairp(ps):
        if al_equal(str(xa_air_v_param_type(head(ps))), "i64"):
            return True
        else:
            return xa_air_kd_hdrs_has_i64_p(hdrs, tail(ps), blocks)
    elif (hdrs is None):
        return None
    elif (head(hdrs) > 0):
        return xa_air_kd_hdrs_has_i64_p(tail(hdrs), xa_air_blk_params(al_vec_ref(blocks, head(hdrs))), blocks)
    else:
        return xa_air_kd_hdrs_has_i64_p(tail(hdrs), None, blocks)

# Build `mod8-m` (`var -> t`) for unboxed `i64` loop-header IVs that are unconditionally multiples of 8.
def xa_air_kd_build_mod8_m(rpo, blocks: list[Any], rn, back_m, valtbl):
    hdrs = (None if al_num_eq(al_len(back_m), 0) else map_keys(back_m))
    if ((hdrs is None) or (not al_truthy(xa_air_kd_hdrs_has_i64_p(hdrs, None, blocks)))):
        return {}
    else:
        return xa_air_kd_mod8_hdrs(hdrs, rpo, blocks, rn, nth(0, xa_air_r1_scan_blks(blocks, 0, al_len(blocks), {}, {}, {}, {})), valtbl, {})

# Stamp converged KD `(range lo hi)` facts onto `val (fix)` loop-header params for downstream `dom-prop`.
# local
def xa_air_kd_stamp_ps(ps, vals, acc, chg):
    if ((ps is None) or (vals is None)):
        return cons(reverse(xa_rev_prepend(ps, acc)), chg)
    else:
        p = head(ps)
        rv = head(vals)
        fs = xa_air_v_param_facts(p)
        ok = (
            (
                (
                    al_bool((xa_air_kd_param_rng_fact("val", fs) is None))
                    if al_truthy(xa_air_v_has_fact_p(fs, "fix"))
                    else None
                )
                if al_equal(str(xa_air_v_param_type(p)), "val")
                else None
            )
            if pairp(rv)
            else None
        )
        lo0 = (head(rv) if al_truthy(ok) else 0)
        hi0 = (tail(rv) if al_truthy(ok) else 0)
        lo = (
            ((al_div(lo0, 8) - 1) if ((lo0 < 0) and (not al_num_eq((lo0 % 8), 0))) else al_div(lo0, 8))
            if al_truthy(ok)
            else 0
        )
        hi = (
            ((al_div(hi0, 8) + 1) if ((hi0 > 0) and (not al_num_eq((hi0 % 8), 0))) else al_div(hi0, 8))
            if al_truthy(ok)
            else 0
        )
        add_p = (
            (
                al_bool((lo <= hi)) and
                (
                    al_bool((lo >= -1152921504606846976)) and
                    (
                        al_bool((hi <= 1152921504606846975)) and
                        (al_bool((lo > -1152921504606846976)) or al_bool((hi < 1152921504606846975)))
                    )
                )
            )
            if al_truthy(ok)
            else None
        )
        np = (
            [xa_air_v_param_name(p), xa_air_v_param_type(p), cons(["range", lo, hi], fs)]
            if al_truthy(add_p)
            else p
        )
        return xa_air_kd_stamp_ps(tail(ps), tail(vals), cons(np, acc), (chg if al_truthy(chg) else add_p))

# Build initial `blks-m` stamping proven `(range ...)` facts onto non-entry loop headers `h > 0`.
def xa_air_kd_stamp_hdr_rngs(hdrs, blocks: list[Any], seen_m, blks_m):
    if (hdrs is None):
        return blks_m
    else:
        h = head(hdrs)
        blk = al_vec_ref(blocks, h)
        vals = seen_m.get(h)
        if ((h <= 0) or
            (vals is None) or
            al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler"))):
            return xa_air_kd_stamp_hdr_rngs(tail(hdrs), blocks, seen_m, blks_m)
        else:
            pr = xa_air_kd_stamp_ps(xa_air_blk_params(blk), vals, None, None)
            return xa_air_kd_stamp_hdr_rngs(tail(hdrs), blocks, seen_m, (
                map_put(blks_m, h, xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    head(pr),
                    xa_air_blk_insts(blk),
                    xa_air_blk_term(blk),
                    xa_air_blk_attrs(blk)
                ))
                if al_truthy(tail(pr))
                else blks_m
            ))

