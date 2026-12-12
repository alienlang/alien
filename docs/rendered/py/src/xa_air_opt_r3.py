# [Alien pure view (python) | 207 fns, 0 structs | 0 effectful]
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
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# local
def xa_air_r3u_const_fix(op, def_m, vt):
    if (not al_eq(xa_air_v_op_tag(op), sym("var"))):
        return None
    else:
        vn = xa_air_v_op_arg1(op)
        ins = def_m.get(vn)
        if ((not (ins is None)) and
            al_equal(str(xa_air_inst_op(ins)), "h.const") and
            pairp(xa_air_inst_args(ins)) and
            al_eq(xa_air_v_op_tag(head(xa_air_inst_args(ins))), sym("imm-i"))):
            k = xa_air_v_op_arg1(head(xa_air_inst_args(ins)))
            if (al_truthy(xa_air_s3_fixnum_p(k)) and (k >= -1000000000) and (k <= 1000000000)):
                return k
            else:
                return None
        else:
            fs = xa_air_v_val_facts(vn, vt)
            rg = (xa_air_opt_bw_range_fact(fs) if al_truthy(xa_air_opt_tags_has_p(fs, "fix")) else None)
            if ((not (rg is None)) and
                al_truthy(xa_air_s3_fixnum_p(head(rg))) and
                al_equal(head(rg), tail(rg)) and
                (head(rg) >= -1000000000) and
                (head(rg) <= 1000000000)):
                return head(rg)
            else:
                return None

# local
def xa_air_r3u_part_edges(eds, hbid: int, idom, nb: int, def_m, vt, exts, backs):
    if (eds is None):
        if ((exts is None) or (backs is None)):
            return None
        else:
            return cons(exts, backs)
    else:
        e = head(eds)
        pb = head(e)
        op = tail(e)
        if al_truthy(xa_air_r1_dom_p(hbid, pb, idom, nb)):
            return xa_air_r3u_part_edges(tail(eds), hbid, idom, nb, def_m, vt, exts, cons(e, backs))
        else:
            k = xa_air_r3u_const_fix(op, def_m, vt)
            if (k is None):
                return None
            else:
                return xa_air_r3u_part_edges(tail(eds), hbid, idom, nb, def_m, vt, cons(cons(pb, k), exts), backs)

# local
def xa_air_r3u_match_backs(backs, iv_bits, def_m, ucnt_m, fw_m, add_m):
    if (backs is None):
        return cons(fw_m, add_m)
    else:
        op = tail(head(backs))
        if (not al_eq(xa_air_v_op_tag(op), sym("var"))):
            return None
        else:
            bv = xa_air_v_op_arg1(op)
            fi = def_m.get(bv)
            fas = (
                xa_air_inst_args(fi)
                if ((not (fi is None)) and
                    al_equal(str(xa_air_inst_op(fi)), "l.fix.word") and
                    (xa_air_inst_facts(fi) is None))
                else None
            )
            av = (
                xa_air_v_op_arg1(head(fas))
                if (pairp(fas) and (tail(fas) is None) and al_eq(xa_air_v_op_tag(head(fas)), sym("var")))
                else None
            )
            ai = (def_m.get(av) if ((not (av is None)) and al_equal(ucnt_m.get(av), 1)) else None)
            aas = (
                xa_air_inst_args(ai)
                if ((not (ai is None)) and
                    al_equal(str(xa_air_inst_op(ai)), "l.add") and
                    (xa_air_inst_facts(ai) is None) and
                    al_truthy(xa_air_r2jt_attrs_ok_p(xa_air_inst_attrs(ai))))
                else None
            )
            st8 = (
                xa_air_v_op_arg1(nth(1, aas))
                if (al_num_eq(xa_list_len(aas), 2) and
                    al_eq(xa_air_v_op_tag(nth(0, aas)), sym("var")) and
                    al_equal(xa_air_v_op_arg1(nth(0, aas)), iv_bits) and
                    al_eq(xa_air_v_op_tag(nth(1, aas)), sym("imm-i")) and
                    al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, aas)))))
                else -1
            )
            stp = ((st8 >> 3) if ((st8 > 0) and (st8 <= 8192) and al_num_eq((st8 & 7), 0)) else -1)
            if (stp <= 0):
                return None
            else:
                return xa_air_r3u_match_backs(tail(backs), iv_bits, def_m, ucnt_m, map_put(fw_m, bv, av), map_put(add_m, av, stp))

# local
def xa_air_r3u_hdr_bound_ok(hblk, iv_bits, hbid: int, blocks, blkidx, idom, nb: int):
    tm = xa_air_blk_term(hblk)
    is_ = xa_air_blk_insts(hblk)
    if ((tm is None) or (not al_equal(str(xa_air_term_op(tm)), "br")) or (al_len(is_) < 2)):
        return None
    else:
        tas = xa_air_term_args(tm)
        ci = al_vec_ref(is_, al_wrap((al_len(is_) - 1)))
        cop = str(xa_air_inst_op(ci))
        cas = xa_air_inst_args(ci)
        cds = xa_air_inst_dsts(ci)
        ok = (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            al_bool((xa_air_v_op_arg1(nth(1, cas)) >= 0)) and
                                            (
                                                al_bool((xa_air_v_op_arg1(nth(1, cas)) <= 8000000000)) and
                                                (
                                                    al_bool(al_num_eq((xa_air_v_op_arg1(nth(1, cas)) & 7), 0)) and
                                                    (
                                                        al_bool((xa_list_len(tas) >= 3)) and
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")) and
                                                            (
                                                                al_equal(xa_air_v_op_arg1(nth(0, tas)), xa_air_v_dst_name(head(cds))) and
                                                                al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref"))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                        if al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, cas))))
                                        else None
                                    )
                                    if al_eq(xa_air_v_op_tag(nth(1, cas)), sym("imm-i"))
                                    else None
                                )
                                if al_equal(xa_air_v_op_arg1(nth(0, cas)), iv_bits)
                                else None
                            )
                            if al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var"))
                            else None
                        )
                        if al_num_eq(xa_list_len(cas), 2)
                        else None
                    )
                    if (tail(cds) is None)
                    else None
                )
                if pairp(cds)
                else None
            )
            if (al_equal(cop, "l.gt") or al_equal(cop, "l.ge"))
            else None
        )
        ebid = (blkidx.get(str(xa_air_v_op_arg1(nth(1, tas)))) if al_truthy(ok) else None)
        etm = (None if (ebid is None) else xa_air_blk_term(al_vec_ref(blocks, ebid)))
        return (al_bool((not (etm is None))) and al_equal(str(xa_air_term_op(etm)), "ret"))

# local
def xa_air_r3u_chk_insts(insts: list[Any], i: int, n: int, iv, iv_bits, fw_m, add_m, ucnt_m, sar_m, off_m, cmp_m):
    if (i >= n):
        return [sar_m, off_m, cmp_m]
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        one = (pairp(ds) and al_bool((tail(ds) is None)))
        dn = (xa_air_v_dst_name(head(ds)) if al_truthy(one) else "")
        use_iv = al_bool((not al_truthy(xa_air_r2u_no_esc_ops(as_, map_put({}, iv, True)))))
        use_vb = al_bool((not al_truthy(xa_air_r2u_no_esc_ops(as_, map_put({}, iv_bits, True)))))
        use_fw = al_bool((not al_truthy(xa_air_r2u_no_esc_ops(as_, fw_m))))
        if al_truthy(use_fw):
            return None
        elif al_truthy(use_iv):
            if (al_truthy(one) and al_equal(op, "l.val.bits") and al_equal(dn, iv_bits)):
                return xa_air_r3u_chk_insts(insts, al_wrap((i + 1)), n, iv, iv_bits, fw_m, add_m, ucnt_m, sar_m, off_m, cmp_m)
            else:
                return None
        elif (not al_truthy(use_vb)):
            return xa_air_r3u_chk_insts(insts, al_wrap((i + 1)), n, iv, iv_bits, fw_m, add_m, ucnt_m, sar_m, off_m, cmp_m)
        elif (dn in add_m):
            return xa_air_r3u_chk_insts(insts, al_wrap((i + 1)), n, iv, iv_bits, fw_m, add_m, ucnt_m, sar_m, off_m, cmp_m)
        elif (al_truthy(one) and
            al_equal(op, "l.sar") and
            (xa_air_inst_facts(ins) is None) and
            (xa_air_inst_attrs(ins) is None) and
            al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, as_)), iv_bits) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(1, as_)), 3)):
            return xa_air_r3u_chk_insts(insts, al_wrap((i + 1)), n, iv, iv_bits, fw_m, add_m, ucnt_m, map_put(sar_m, dn, True), off_m, cmp_m)
        elif (al_truthy(one) and
            (al_equal(op, "l.add") or al_equal(op, "l.sub")) and
            (xa_air_inst_facts(ins) is None) and
            (xa_air_inst_attrs(ins) is None) and
            al_equal(ucnt_m.get(dn), 1) and
            al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, as_)), iv_bits) and
            ((al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
                    al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_)))) and
                    (xa_air_v_op_arg1(nth(1, as_)) >= -8000000000) and
                    (xa_air_v_op_arg1(nth(1, as_)) <= 8000000000) and
                    al_num_eq((xa_air_v_op_arg1(nth(1, as_)) & 7), 0)) or
                (al_equal(op, "l.add") and
                    al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
                    al_equal(xa_air_v_op_arg1(nth(1, as_)), iv_bits)))):
            kind = (
                sym("dbl")
                if al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))
                else cons(op, al_div(xa_air_v_op_arg1(nth(1, as_)), 8))
            )
            return xa_air_r3u_chk_insts(insts, al_wrap((i + 1)), n, iv, iv_bits, fw_m, add_m, ucnt_m, sar_m, map_put(off_m, dn, kind), cmp_m)
        elif (al_truthy(one) and
            (al_equal(op, "l.gt") or
                al_equal(op, "l.ge") or
                al_equal(op, "l.lt") or
                al_equal(op, "l.le") or
                al_equal(op, "l.eq") or
                al_equal(op, "l.ne")) and
            (xa_air_inst_facts(ins) is None) and
            al_truthy(xa_air_r2jt_attrs_ok_p(xa_air_inst_attrs(ins))) and
            al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, as_)), iv_bits) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_)))) and
            (xa_air_v_op_arg1(nth(1, as_)) >= -8000000000) and
            (xa_air_v_op_arg1(nth(1, as_)) <= 8000000000) and
            al_num_eq((xa_air_v_op_arg1(nth(1, as_)) & 7), 0)):
            return xa_air_r3u_chk_insts(insts, al_wrap((i + 1)), n, iv, iv_bits, fw_m, add_m, ucnt_m, sar_m, off_m, map_put(cmp_m, dn, cons(op, al_div(xa_air_v_op_arg1(nth(1, as_)), 8))))
        else:
            return None

# local
def xa_air_r3u_chk_blks(blocks: list[Any], b: int, nb: int, hname, pos: int, iv, iv_bits, fw_m, add_m, ucnt_m, sar_m, off_m, cmp_m):
    if (b >= nb):
        return [sar_m, off_m, cmp_m]
    else:
        blk = al_vec_ref(blocks, b)
        iv0 = xa_air_blk_insts(blk)
        tm = xa_air_blk_term(blk)
        r = xa_air_r3u_chk_insts(iv0, 0, al_len(iv0), iv, iv_bits, fw_m, add_m, ucnt_m, sar_m, off_m, cmp_m)
        tm_ok = (
            (
                True
                if (tm is None)
                else xa_air_r3u_term_ok(xa_air_term_args(tm), hname, pos, iv, iv_bits, fw_m)
            )
            if (not (r is None))
            else None
        )
        if (not al_truthy(tm_ok)):
            return None
        else:
            return xa_air_r3u_chk_blks(blocks, al_wrap((b + 1)), nb, hname, pos, iv, iv_bits, fw_m, add_m, ucnt_m, nth(0, r), nth(1, r), nth(2, r))

# Verify every argument at index != `skip-pos` on a `blk-ref` to `hname` never references `iv`, `iv-bits`, or `fw-m`.
# local
def xa_air_r3u_bref_other_ok(as_, i: int, skip_pos: int, iv, iv_bits, fw_m):
    if (as_ is None):
        return True
    elif al_num_eq(i, skip_pos):
        return xa_air_r3u_bref_other_ok(tail(as_), al_wrap((i + 1)), skip_pos, iv, iv_bits, fw_m)
    else:
        a = head(as_)
        if (al_eq(xa_air_v_op_tag(a), sym("var")) and
            al_truthy((
                lambda v:
                    (al_equal(v, iv) or (al_equal(v, iv_bits) or al_bool((v in fw_m))))
            )(xa_air_v_op_arg1(a)))):
            return None
        else:
            return xa_air_r3u_bref_other_ok(tail(as_), al_wrap((i + 1)), skip_pos, iv, iv_bits, fw_m)

# local
def xa_air_r3u_term_ok(ops, hname, pos: int, iv, iv_bits, fw_m):
    if (ops is None):
        return True
    else:
        o = head(ops)
        tg = xa_air_v_op_tag(o)
        if al_eq(tg, sym("var")):
            v = xa_air_v_op_arg1(o)
            if (al_equal(v, iv) or al_equal(v, iv_bits) or (v in fw_m)):
                return None
            else:
                return xa_air_r3u_term_ok(tail(ops), hname, pos, iv, iv_bits, fw_m)
        elif al_eq(tg, sym("blk-ref")):
            if al_equal(str(xa_air_v_op_arg1(o)), hname):
                if al_truthy(xa_air_r3u_bref_other_ok(nth(2, o), 0, pos, iv, iv_bits, fw_m)):
                    return xa_air_r3u_term_ok(tail(ops), hname, pos, iv, iv_bits, fw_m)
                else:
                    return None
            elif (al_truthy(xa_air_r2u_no_esc_ops(nth(2, o), map_put(map_put({}, iv, True), iv_bits, True))) and
                al_truthy(xa_air_r2u_no_esc_ops(nth(2, o), fw_m))):
                return xa_air_r3u_term_ok(tail(ops), hname, pos, iv, iv_bits, fw_m)
            else:
                return None
        elif al_eq(tg, sym("sw-arm")):
            return xa_air_r3u_term_ok(cons(nth(2, o), tail(ops)), hname, pos, iv, iv_bits, fw_m)
        else:
            return xa_air_r3u_term_ok(tail(ops), hname, pos, iv, iv_bits, fw_m)

# local
def xa_air_r3u_chk_offs(blocks: list[Any], b: int, nb: int, off_m, off_sar_m):
    if (b >= nb):
        return off_sar_m
    else:
        blk = al_vec_ref(blocks, b)
        iv0 = xa_air_blk_insts(blk)
        tm = xa_air_blk_term(blk)
        tm_ok = (True if (tm is None) else xa_air_r2u_no_esc_ops(xa_air_term_args(tm), off_m))
        if (not al_truthy(tm_ok)):
            return None
        else:
            r = xa_air_r3u_co_insts(iv0, 0, al_len(iv0), off_m, off_sar_m)
            if (r is None):
                return None
            else:
                return xa_air_r3u_chk_offs(blocks, al_wrap((b + 1)), nb, off_m, r)

# local
def xa_air_r3u_co_insts(insts: list[Any], i: int, n: int, off_m, off_sar_m):
    if (i >= n):
        return off_sar_m
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        uses_o = al_bool((not al_truthy(xa_air_r2u_no_esc_ops(as_, off_m))))
        if (not al_truthy(uses_o)):
            return xa_air_r3u_co_insts(insts, al_wrap((i + 1)), n, off_m, off_sar_m)
        elif (al_equal(op, "l.sar") and
            pairp(ds) and
            (tail(ds) is None) and
            (xa_air_inst_facts(ins) is None) and
            (xa_air_inst_attrs(ins) is None) and
            al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
            (xa_air_v_op_arg1(nth(0, as_)) in off_m) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(1, as_)), 3)):
            return xa_air_r3u_co_insts(insts, al_wrap((i + 1)), n, off_m, map_put(off_sar_m, xa_air_v_dst_name(head(ds)), xa_air_v_op_arg1(nth(0, as_))))
        else:
            return None

# local
def xa_air_r3u_rw_insts(insts: list[Any], i: int, n: int, iv_bits, iv_u, fw_m, add_m, sar_m, off_m, off_sar_m, cmp_m, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = al_vec_ref(insts, i)
        ds = xa_air_inst_dsts(ins)
        one = (pairp(ds) and al_bool((tail(ds) is None)))
        dn = (xa_air_v_dst_name(head(ds)) if al_truthy(one) else "")
        if (al_equal(dn, iv_bits) or (dn in fw_m) or (dn in sar_m) or (dn in off_sar_m)):
            return xa_air_r3u_rw_insts(insts, al_wrap((i + 1)), n, iv_bits, iv_u, fw_m, add_m, sar_m, off_m, off_sar_m, cmp_m, acc)
        elif (dn in add_m):
            ni = xa_air_mk_inst(
                ds,
                "l.add",
                [[sym("var"), iv_u], [sym("imm-i"), add_m.get(dn)]],
                None,
                xa_air_inst_src(ins),
                None
            )
            return xa_air_r3u_rw_insts(insts, al_wrap((i + 1)), n, iv_bits, iv_u, fw_m, add_m, sar_m, off_m, off_sar_m, cmp_m, cons(ni, acc))
        elif (dn in off_m):
            k = off_m.get(dn)
            ni = (
                xa_air_mk_inst(
                    ds,
                    "l.add",
                    [[sym("var"), iv_u], [sym("var"), iv_u]],
                    None,
                    xa_air_inst_src(ins),
                    None
                )
                if al_eq(k, sym("dbl"))
                else xa_air_mk_inst(
                    ds,
                    head(k),
                    [[sym("var"), iv_u], [sym("imm-i"), tail(k)]],
                    None,
                    xa_air_inst_src(ins),
                    None
                )
            )
            return xa_air_r3u_rw_insts(insts, al_wrap((i + 1)), n, iv_bits, iv_u, fw_m, add_m, sar_m, off_m, off_sar_m, cmp_m, cons(ni, acc))
        elif (dn in cmp_m):
            c = cmp_m.get(dn)
            ni = xa_air_mk_inst(
                ds,
                head(c),
                [[sym("var"), iv_u], [sym("imm-i"), tail(c)]],
                None,
                xa_air_inst_src(ins),
                None
            )
            return xa_air_r3u_rw_insts(insts, al_wrap((i + 1)), n, iv_bits, iv_u, fw_m, add_m, sar_m, off_m, off_sar_m, cmp_m, cons(ni, acc))
        else:
            return xa_air_r3u_rw_insts(insts, al_wrap((i + 1)), n, iv_bits, iv_u, fw_m, add_m, sar_m, off_m, off_sar_m, cmp_m, cons(ins, acc))

# local
def xa_air_r3u_rw_term(tm, hname, pos: int, b: int, ext_m, fw_m):
    if (tm is None):
        return tm
    else:
        return xa_air_mk_term(
            xa_air_term_op(tm),
            xa_air_r3u_rw_tops(xa_air_term_args(tm), hname, pos, b, ext_m, fw_m, None),
            xa_air_term_src(tm),
            xa_air_term_attrs(tm)
        )

# local
def xa_air_r3u_rw_bref(o, hname, pos: int, b: int, ext_m, fw_m):
    if (al_eq(xa_air_v_op_tag(o), sym("blk-ref")) and al_equal(str(xa_air_v_op_arg1(o)), hname)):
        as_ = nth(2, o)
        a = nth(pos, as_)
        na = ([sym("imm-i"), ext_m.get(b)] if (b in ext_m) else ([sym("var"), fw_m.get(xa_air_v_op_arg1(a))] if (al_eq(xa_air_v_op_tag(a), sym("var")) and (xa_air_v_op_arg1(a) in fw_m)) else a))
        return [sym("blk-ref"), xa_air_v_op_arg1(o), xa_air_uiv_set_nth(as_, pos, na, None)]
    else:
        return o

# local
def xa_air_r3u_rw_tops(ops, hname, pos: int, b: int, ext_m, fw_m, acc):
    if (ops is None):
        return reverse(acc)
    else:
        o = head(ops)
        tg = xa_air_v_op_tag(o)
        no = (xa_air_r3u_rw_bref(o, hname, pos, b, ext_m, fw_m) if al_eq(tg, sym("blk-ref")) else ([sym("sw-arm"), nth(1, o), xa_air_r3u_rw_bref(nth(2, o), hname, pos, b, ext_m, fw_m)] if al_eq(tg, sym("sw-arm")) else o))
        return xa_air_r3u_rw_tops(tail(ops), hname, pos, b, ext_m, fw_m, cons(no, acc))

# local
def xa_air_r3u_build_sm(ks, iv_u, off_sar_m, sm):
    if (ks is None):
        return sm
    else:
        return xa_air_r3u_build_sm(tail(ks), iv_u, off_sar_m, map_put(sm, head(ks), [sym("var"), (iv_u if (off_sar_m is None) else off_sar_m.get(head(ks)))]))

# Returns nil if the same predecessor block `pb` carries two conflicting external init constants.
# local
def xa_air_r3u_put_pairs(ps, m):
    if (ps is None):
        return m
    else:
        pb = head(head(ps))
        kv = tail(head(ps))
        if ((pb in m) and (not al_equal(m.get(pb), kv))):
            return None
        else:
            return xa_air_r3u_put_pairs(tail(ps), map_put(m, pb, kv))

# local
def xa_air_r3u_rw_blks(blocks: list[Any], b: int, nb: int, hbid: int, hname, pos: int, iv_bits, iv_u, ext_m, fw_m, add_m, sar_m, off_m, off_sar_m, cmp_m, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        nps = (
            xa_air_uiv_set_nth(xa_air_blk_params(blk), pos, [iv_u, "i64", None], None)
            if al_num_eq(b, hbid)
            else xa_air_blk_params(blk)
        )
        nis = xa_air_r3u_rw_insts(xa_air_blk_insts(blk), 0, al_len(xa_air_blk_insts(blk)), iv_bits, iv_u, fw_m, add_m, sar_m, off_m, off_sar_m, cmp_m, None)
        ntm = xa_air_r3u_rw_term(xa_air_blk_term(blk), hname, pos, b, ext_m, fw_m)
        return xa_air_r3u_rw_blks(blocks, al_wrap((b + 1)), nb, hbid, hname, pos, iv_bits, iv_u, ext_m, fw_m, add_m, sar_m, off_m, off_sar_m, cmp_m, cons(xa_air_mk_blk(b, xa_air_blk_name(blk), nps, nis, ntm, xa_air_blk_attrs(blk)), acc))

# local
def xa_air_r3u_try_param(fn, blocks: list[Any], hbid: int, pos: int, idom, blkidx, vt, def_m, ucnt_m):
    nb = al_len(blocks)
    hblk = al_vec_ref(blocks, hbid)
    hname = str(xa_air_blk_name(hblk))
    p = nth(pos, xa_air_blk_params(hblk))
    iv = xa_air_v_param_name(p)
    iv_fs = xa_air_v_param_facts(p)
    if (not (al_equal(str(xa_air_v_param_type(p)), "val") and al_truthy(xa_air_v_has_fact_p(iv_fs, "fix")))):
        return None
    else:
        iv_bits = xa_air_uiv_find_vbits(xa_air_blk_insts(hblk), 0, al_len(xa_air_blk_insts(hblk)), iv)
        if ((iv_bits is None) or
            (not al_truthy(xa_air_r3u_hdr_bound_ok(hblk, iv_bits, hbid, blocks, blkidx, idom, nb)))):
            return None
        else:
            eds = xa_air_uiv_in_edges(blocks, 0, nb, hname, pos, None)
            pe = (
                xa_air_r3u_part_edges(eds, hbid, idom, nb, def_m, vt, None, None)
                if (xa_list_len(eds) >= 2)
                else None
            )
            if (pe is None):
                return None
            else:
                ext_m0 = xa_air_r3u_put_pairs(head(pe), {})
                bm = (None if (ext_m0 is None) else xa_air_r3u_match_backs(tail(pe), iv_bits, def_m, ucnt_m, {}, {}))
                if (bm is None):
                    return None
                else:
                    fw_m = head(bm)
                    add_m = tail(bm)
                    cr = xa_air_r3u_chk_blks(blocks, 0, nb, hname, pos, iv, iv_bits, fw_m, add_m, ucnt_m, {}, {}, {})
                    if (cr is None):
                        return None
                    else:
                        sar_m = nth(0, cr)
                        off_m = nth(1, cr)
                        cmp_m = nth(2, cr)
                        off_sar_m = ({} if al_num_eq(al_len(off_m), 0) else xa_air_r3u_chk_offs(blocks, 0, nb, off_m, {}))
                        if ((off_sar_m is None) or
                            (not al_num_eq(al_len(off_sar_m), al_len(off_m))) or
                            (al_num_eq(al_len(sar_m), 0) and al_num_eq(al_len(off_m), 0))):
                            return None
                        else:
                            kill_m = xa_air_r2m_merge_map(
                                map_keys(off_m),
                                off_m,
                                xa_air_r2m_merge_map(
                                    map_keys(add_m),
                                    add_m,
                                    xa_air_r2m_merge_map(
                                        map_keys(off_sar_m),
                                        off_sar_m,
                                        xa_air_r2m_merge_map(
                                            map_keys(sar_m),
                                            sar_m,
                                            xa_air_r2m_merge_map(map_keys(fw_m), fw_m, map_put(map_put({}, iv, True), iv_bits, True))
                                        )
                                    )
                                )
                            )
                            if (not al_truthy(xa_air_r2u_facts_clean_p(fn, blocks, kill_m))):
                                return None
                            else:
                                iv_u = xa_air_opt_loop_fresh_blk(("_r3u_" + iv), "", hbid, vt, {})
                                ext_m = ext_m0
                                b1 = xa_air_r3u_rw_blks(blocks, 0, nb, hbid, hname, pos, iv_bits, iv_u, ext_m, fw_m, add_m, sar_m, off_m, off_sar_m, cmp_m, None)
                                sm0 = xa_air_r3u_build_sm(map_keys(sar_m), iv_u, None, {})
                                sm = xa_air_r3u_build_sm(map_keys(off_sar_m), iv_u, off_sar_m, sm0)
                                b2 = (b1 if al_num_eq(al_len(sm), 0) else xa_air_opt_apply_subst_blks(b1, 0, nb, sm, None))
                                return xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(fn, b2))

# local
def xa_air_r3u_scan_ps(fn, blocks: list[Any], hbid: int, p: int, np: int, idom, blkidx, vt, def_m, ucnt_m):
    if (p >= np):
        return None
    else:
        r = xa_air_r3u_try_param(fn, blocks, hbid, p, idom, blkidx, vt, def_m, ucnt_m)
        if (not (r is None)):
            return r
        else:
            return xa_air_r3u_scan_ps(fn, blocks, hbid, al_wrap((p + 1)), np, idom, blkidx, vt, def_m, ucnt_m)

# local
def xa_air_r3u_scan_blks(fn, blocks: list[Any], b: int, nb: int, idom, blkidx, vt, inst_tgts, def_m, ucnt_m):
    if (b >= nb):
        return fn
    else:
        blk = al_vec_ref(blocks, b)
        at = xa_air_blk_attrs(blk)
        if (al_truthy(xa_air_v_has_attr_p(at, "loop-header")) and
            (not al_truthy(xa_air_v_has_attr_p(at, "handler"))) and
            (not (str(xa_air_blk_name(blk)) in inst_tgts))):
            r = xa_air_r3u_scan_ps(fn, blocks, b, 0, xa_list_len(xa_air_blk_params(blk)), idom, blkidx, vt, def_m, ucnt_m)
            if (not (r is None)):
                return r
            else:
                return xa_air_r3u_scan_blks(fn, blocks, al_wrap((b + 1)), nb, idom, blkidx, vt, inst_tgts, def_m, ucnt_m)
        else:
            return xa_air_r3u_scan_blks(fn, blocks, al_wrap((b + 1)), nb, idom, blkidx, vt, inst_tgts, def_m, ucnt_m)

# local
def xa_air_r3u_rounds(fn, rem: int):
    if (rem <= 0):
        return fn
    else:
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        if (nb < 3):
            return fn
        else:
            bi = xa_air_fn_blkidx(fn)
            vt = xa_air_fn_valtbl(fn)
            idom = nth(2, xa_air_opt_blks_pri(blocks, bi))
            it = xa_air_dbp_inst_tgts_blks(blocks, 0, nb, {})
            sc = xa_air_r1_scan_blks(blocks, 0, nb, {}, {}, {}, {})
            ur = xa_air_r1_ucnt_blks(blocks, 0, nb, {}, {})
            fn1 = xa_air_r3u_scan_blks(fn, blocks, 1, nb, idom, bi, vt, it, nth(0, sc), head(ur))
            if al_eq(fn1, fn):
                return fn
            else:
                return xa_air_r3u_rounds(fn1, al_wrap((rem - 1)))

# Public R3-W1A entry: post-splice multi-backedge constant-bounded tagged-IV unboxer.
def xa_air_opt_r3_unbox_cbound_iv_fn(fn):
    if (not al_truthy(xa_air_opt_loop_enabled_p(fn))):
        return fn
    else:
        return xa_air_r3u_rounds(fn, 4)

# Nearest Common Dominator (NCA) of blocks `a` and `b` in dominator tree `idom`.
# local
def xa_air_r3sd_dom_anc(x: int, idom, m, fuel: int):
    if ((x < 0) or (fuel <= 0)):
        return m
    else:
        p = idom.get(x)
        if ((p is None) or al_num_eq(p, x)):
            return map_put(m, x, True)
        else:
            return xa_air_r3sd_dom_anc(p, idom, map_put(m, x, True), al_wrap((fuel - 1)))

# local
def xa_air_r3sd_climb(y: int, idom, am, fuel: int):
    if ((y < 0) or (fuel <= 0)):
        return -1
    elif (y in am):
        return y
    else:
        p = idom.get(y)
        if ((p is None) or al_num_eq(p, y)):
            return -1
        else:
            return xa_air_r3sd_climb(p, idom, am, al_wrap((fuel - 1)))

# local
def xa_air_r3sd_nca(a: int, b: int, idom) -> int:
    if al_num_eq(a, b):
        return a
    elif ((a < 0) or (b < 0)):
        return -1
    else:
        return xa_air_r3sd_climb(b, idom, xa_air_r3sd_dom_anc(a, idom, {}, 64), 64)

# local
def xa_air_r3sd_mark_ops(ops, b: int, idom, um):
    if (ops is None):
        return um
    else:
        o = head(ops)
        tg = xa_air_v_op_tag(o)
        if al_eq(tg, sym("var")):
            v = xa_air_v_op_arg1(o)
            cur = um.get(v)
            nv = (b if (cur is None) else (b if al_num_eq(cur, b) else xa_air_r3sd_nca(cur, b, idom)))
            return xa_air_r3sd_mark_ops(tail(ops), b, idom, map_put(um, v, nv))
        elif al_eq(tg, sym("blk-ref")):
            return xa_air_r3sd_mark_ops(xa_append_fast(nth(2, o), tail(ops)), b, idom, um)
        elif al_eq(tg, sym("sw-arm")):
            return xa_air_r3sd_mark_ops(cons(nth(2, o), tail(ops)), b, idom, um)
        else:
            return xa_air_r3sd_mark_ops(tail(ops), b, idom, um)

# local
def xa_air_r3sd_ublks(blocks: list[Any], b: int, nb: int, idom, um):
    if (b >= nb):
        return um
    else:
        blk = al_vec_ref(blocks, b)
        iv = xa_air_blk_insts(blk)
        tm = xa_air_blk_term(blk)
        u1 = xa_air_r3sd_uinsts(iv, 0, al_len(iv), b, idom, um)
        u2 = (u1 if (tm is None) else xa_air_r3sd_mark_ops(xa_air_term_args(tm), b, idom, u1))
        return xa_air_r3sd_ublks(blocks, al_wrap((b + 1)), nb, idom, u2)

# Mark every SSA var referenced in a pinned op's operands or `imm-fact` payload as un-sinkable (`-1`).
# local
def xa_air_r3sd_pin_fact(stk, um):
    if (stk is None):
        return um
    else:
        x = head(stk)
        tl = tail(stk)
        if pairp(x):
            return xa_air_r3sd_pin_fact(cons(head(x), cons(tail(x), tl)), um)
        elif stringp(x):
            return xa_air_r3sd_pin_fact(tl, map_put(um, x, -1))
        elif symbolp(x):
            return xa_air_r3sd_pin_fact(tl, map_put(um, str(x), -1))
        else:
            return xa_air_r3sd_pin_fact(tl, um)

# Mark all operands of a pinned instruction (`h.refine`) as un-sinkable (`-1`) so defs never sink past it.
# local
def xa_air_r3sd_pin_ops(ops, um):
    if (ops is None):
        return um
    else:
        o = head(ops)
        tg = xa_air_v_op_tag(o)
        if al_eq(tg, sym("var")):
            return xa_air_r3sd_pin_ops(tail(ops), map_put(um, xa_air_v_op_arg1(o), -1))
        elif al_eq(tg, sym("imm-fact")):
            return xa_air_r3sd_pin_ops(tail(ops), xa_air_r3sd_pin_fact([xa_air_v_op_arg1(o)], um))
        else:
            return xa_air_r3sd_pin_ops(tail(ops), um)

# local
def xa_air_r3sd_uinsts(iv: list[Any], i: int, n: int, b: int, idom, um):
    if (i >= n):
        return um
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        info = xa_air_op_info(op)
        pinned = (
            al_equal(op, "h.refine") or
            (al_bool((not (info is None))) and al_bool((not al_num_eq((nth(5, info) & 4), 0))))
        )
        u1 = (
            xa_air_r3sd_pin_ops(xa_air_inst_args(ins), um)
            if al_truthy(pinned)
            else xa_air_r3sd_mark_ops(xa_air_inst_args(ins), b, idom, um)
        )
        return xa_air_r3sd_uinsts(iv, al_wrap((i + 1)), n, b, idom, u1)

# local
def xa_air_r3sd_path_ok(cur: int, src: int, blocks, idom, inst_tgts, fuel: int):
    if al_num_eq(cur, src):
        return True
    elif ((cur <= 0) or (fuel <= 0)):
        return None
    else:
        blk = al_vec_ref(blocks, cur)
        at = xa_air_blk_attrs(blk)
        if (al_truthy(xa_air_v_has_attr_p(at, "loop-header")) or
            al_truthy(xa_air_v_has_attr_p(at, "handler")) or
            (str(xa_air_blk_name(blk)) in inst_tgts)):
            return None
        else:
            p = idom.get(cur)
            if ((p is None) or al_num_eq(p, cur)):
                return None
            else:
                return xa_air_r3sd_path_ok(p, src, blocks, idom, inst_tgts, al_wrap((fuel - 1)))

# True when operand list `ops` references any variable present in map `m`.
def xa_air_r3sd_ops_in_p(ops, m):
    if (ops is None):
        return None
    elif (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) and (xa_air_v_op_arg1(head(ops)) in m)):
        return True
    else:
        return xa_air_r3sd_ops_in_p(tail(ops), m)

# Mark any block parameter of type `ptr` into `m`.
# local
def xa_air_r3sd_raw_ps(ps, m):
    if (ps is None):
        return m
    else:
        p = head(ps)
        return xa_air_r3sd_raw_ps(tail(ps), (
            map_put(m, xa_air_v_param_name(p), True)
            if al_equal(str(xa_air_v_param_type(p)), "ptr")
            else m
        ))

# Mark dsts of `iv[i..n)` that are `ptr`, `l.val.bits` of a non-fixnum `val`, or `i64` derived from `m`.
# local
def xa_air_r3sd_raw_is(iv: list[Any], i: int, n: int, vt, m):
    if (i >= n):
        return m
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        ds = xa_air_inst_dsts(ins)
        as_ = xa_air_inst_args(ins)
        one = (pairp(ds) and al_bool((tail(ds) is None)))
        dn = (xa_air_v_dst_name(head(ds)) if al_truthy(one) else None)
        dty = (str(xa_air_v_dst_type(head(ds))) if al_truthy(one) else "")
        bad = (
            (
                True
                if al_equal(dty, "ptr")
                else (
                    True
                    if (al_equal(op, "l.val.bits") and
                        (not (pairp(as_) and
                            al_eq(xa_air_v_op_tag(head(as_)), sym("var")) and
                            al_truthy(xa_air_opt_licm_tag_p(xa_air_v_val_facts(xa_air_v_op_arg1(head(as_)), vt), "fix")))))
                    else (xa_air_r3sd_ops_in_p(as_, m) if al_equal(dty, "i64") else None)
                )
            )
            if al_truthy(one)
            else None
        )
        return xa_air_r3sd_raw_is(iv, al_wrap((i + 1)), n, vt, (map_put(m, dn, True) if al_truthy(bad) else m))

# Collect variables holding raw heap pointers or non-fixnum `l.val.bits` (never sink their consumers across safepoints).
def xa_air_r3sd_raw_blks(rpo, blocks: list[Any], vt, m):
    if (rpo is None):
        return m
    else:
        blk = al_vec_ref(blocks, head(rpo))
        m1 = xa_air_r3sd_raw_ps(xa_air_blk_params(blk), m)
        iv = xa_air_blk_insts(blk)
        return xa_air_r3sd_raw_blks(tail(rpo), blocks, vt, xa_air_r3sd_raw_is(iv, 0, al_len(iv), vt, m1))

# local
def xa_air_r3sd_scan_blk(iv: list[Any], i: int, n: int, src: int, blocks, idom, inst_tgts, um, frefs, raw_m, kept, moved_m):
    if (i >= n):
        return cons(xa_air_list_to_vec(reverse(kept)), moved_m)
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        ds = xa_air_inst_dsts(ins)
        one = (pairp(ds) and al_bool((tail(ds) is None)))
        dn = (xa_air_v_dst_name(head(ds)) if al_truthy(one) else "")
        dty = (str(xa_air_v_dst_type(head(ds))) if al_truthy(one) else "")
        tgt = (um.get(dn) if al_truthy(one) else None)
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
                                                xa_air_r3sd_path_ok(tgt, src, blocks, idom, inst_tgts, 16)
                                                if (not al_truthy(xa_air_r3sd_ops_in_p(xa_air_inst_args(ins), raw_m)))
                                                else None
                                            )
                                            if (not al_truthy(xa_air_r1_blk_pinned_uses_p(blocks, tgt, dn)))
                                            else None
                                        )
                                        if (not (dn in frefs))
                                        else None
                                    )
                                    if (xa_air_inst_attrs(ins) is None)
                                    else None
                                )
                                if (xa_air_inst_facts(ins) is None)
                                else None
                            )
                            if al_truthy(xa_air_r2ss_pure_sink_p(op, dty))
                            else None
                        )
                        if (not al_num_eq(tgt, src))
                        else None
                    )
                    if (tgt >= 0)
                    else None
                )
                if (not (tgt is None))
                else None
            )
            if al_truthy(one)
            else None
        )
        if al_truthy(ok):
            return xa_air_r3sd_scan_blk(iv, al_wrap((i + 1)), n, src, blocks, idom, inst_tgts, um, frefs, raw_m, kept, map_put(moved_m, tgt, cons(ins, moved_m.get(tgt))))
        else:
            return xa_air_r3sd_scan_blk(iv, al_wrap((i + 1)), n, src, blocks, idom, inst_tgts, um, frefs, raw_m, cons(ins, kept), moved_m)

# local
def xa_air_r3sd_pass(rpo, blocks: list[Any], idom, inst_tgts, um, frefs, raw_m, strip_m, moved_m, chg):
    if (rpo is None):
        return [strip_m, moved_m, chg]
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        at = xa_air_blk_attrs(blk)
        if (al_truthy(xa_air_v_has_attr_p(at, "handler")) or (str(xa_air_blk_name(blk)) in inst_tgts)):
            return xa_air_r3sd_pass(tail(rpo), blocks, idom, inst_tgts, um, frefs, raw_m, strip_m, moved_m, chg)
        else:
            iv = xa_air_blk_insts(blk)
            r = xa_air_r3sd_scan_blk(iv, 0, al_len(iv), b, blocks, idom, inst_tgts, um, frefs, raw_m, None, moved_m)
            bchg = al_bool((not al_num_eq(al_len(head(r)), al_len(iv))))
            return xa_air_r3sd_pass(tail(rpo), blocks, idom, inst_tgts, um, frefs, raw_m, (map_put(strip_m, b, head(r)) if al_truthy(bchg) else strip_m), tail(r), (chg if al_truthy(chg) else bchg))

# True when no block in `blocks[b..nb)` contains an arena/catch region op (prevents sinking across `h.arena.exit`).
# local
def xa_air_r3sd_no_reg_blks(blocks: list[Any], b: int, nb: int):
    if (b >= nb):
        return True
    else:
        iv = xa_air_blk_insts(al_vec_ref(blocks, b))
        if al_truthy(xa_air_r2rl_no_reg_p(iv, 0, al_len(iv))):
            return xa_air_r3sd_no_reg_blks(blocks, al_wrap((b + 1)), nb)
        else:
            return None

# local
def xa_air_r3sd_rebuild(blocks: list[Any], b: int, nb: int, strip_m, moved_m, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        iv0 = (strip_m.get(b) if (b in strip_m) else xa_air_blk_insts(blk))
        mv = moved_m.get(b)
        iv1 = (iv0 if (mv is None) else xa_air_r1_prepend_vec(reverse(mv), iv0, 0, al_len(iv0), None))
        nbk = (
            blk
            if ((not (b in strip_m)) and (mv is None))
            else xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                iv1,
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
        )
        return xa_air_r3sd_rebuild(blocks, al_wrap((b + 1)), nb, strip_m, moved_m, cons(nbk, acc))

# Public R3-W1B entry (3 rounds in RPO order so chains `a -> b -> c` sink in exact topological dominance order!).
# local
def xa_air_r3sd_rounds(fn, rem: int):
    if (rem <= 0):
        return fn
    else:
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        if (nb < 3):
            return fn
        else:
            bi = xa_air_fn_blkidx(fn)
            pri = xa_air_opt_blks_pri(blocks, bi)
            rpo = nth(1, pri)
            idom = nth(2, pri)
            if (not al_num_eq(xa_list_len(rpo), nb)):
                return fn
            else:
                it = xa_air_dbp_inst_tgts_blks(blocks, 0, nb, {})
                um = xa_air_r3sd_ublks(blocks, 0, nb, idom, {})
                frefs = xa_air_uiv_fact_refs(fn, blocks, 0, nb, xa_air_dbp_mark_pfacts(xa_air_fn_params(fn), {}))
                raw_m = xa_air_r3sd_raw_blks(rpo, blocks, xa_air_fn_valtbl(fn), {})
                pr = xa_air_r3sd_pass(rpo, blocks, idom, it, um, frefs, raw_m, {}, {}, None)
                if (not al_truthy(nth(2, pr))):
                    return fn
                else:
                    return xa_air_r3sd_rounds(xa_air_opt_rebuild_fn(fn, xa_air_r3sd_rebuild(blocks, 0, nb, nth(0, pr), nth(1, pr), None)), al_wrap((rem - 1)))

# local
def xa_air_r3ol_tiny_latch_p(blk, blocks, blkidx):
    tm = xa_air_blk_term(blk)
    at = xa_air_blk_attrs(blk)
    return (
        (
            (
                (
                    (
                        (
                            (
                                lambda as_:
                                    (
                                        lambda tid:
                                            (
                                                xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(blocks, tid)), "loop-header")
                                                if (not (tid is None))
                                                else None
                                            )
                                    )((
                                            blkidx.get(str(xa_air_v_op_arg1(head(as_))))
                                            if (pairp(as_) and al_eq(xa_air_v_op_tag(head(as_)), sym("blk-ref")))
                                            else None
                                        ))
                            )(xa_air_term_args(tm))
                            if al_equal(str(xa_air_term_op(tm)), "jump")
                            else None
                        )
                        if (not (tm is None))
                        else None
                    )
                    if (not al_truthy(xa_air_v_has_attr_p(at, "loop-header")))
                    else None
                )
                if (not al_truthy(xa_air_v_has_attr_p(at, "handler")))
                else None
            )
            if (al_len(xa_air_blk_insts(blk)) <= 2)
            else None
        )
        if (xa_air_blk_params(blk) is None)
        else None
    )

# local
def xa_air_r3ol_find(blocks: list[Any], b: int, nb: int, blkidx, pred_cnt):
    if (b >= nb):
        return None
    else:
        blk = al_vec_ref(blocks, b)
        tm = xa_air_blk_term(blk)
        if ((tm is None) or (not al_equal(str(xa_air_term_op(tm)), "br"))):
            return xa_air_r3ol_find(blocks, al_wrap((b + 1)), nb, blkidx, pred_cnt)
        else:
            tas = xa_air_term_args(tm)
            tid = (
                blkidx.get(str(xa_air_v_op_arg1(nth(1, tas))))
                if ((xa_list_len(tas) >= 3) and al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")))
                else None
            )
            fid = (
                blkidx.get(str(xa_air_v_op_arg1(nth(2, tas))))
                if ((xa_list_len(tas) >= 3) and al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref")))
                else None
            )
            if ((not (tid is None)) and
                (not (fid is None)) and
                (not al_num_eq(fid, al_wrap((b + 1)))) and
                (fid > 0) and
                al_equal(pred_cnt.get(fid), 1) and
                al_truthy(xa_air_r3ol_tiny_latch_p(al_vec_ref(blocks, fid), blocks, blkidx)) and
                (not al_truthy(xa_air_r3ol_tiny_latch_p(al_vec_ref(blocks, tid), blocks, blkidx)))):
                return cons(b, fid)
            else:
                return xa_air_r3ol_find(blocks, al_wrap((b + 1)), nb, blkidx, pred_cnt)

# local
def xa_air_r3ol_reorder(blocks: list[Any], i: int, nb: int, after: int, mv: int, acc):
    if (i >= nb):
        return xa_air_list_to_vec(reverse(acc))
    elif al_num_eq(i, mv):
        return xa_air_r3ol_reorder(blocks, al_wrap((i + 1)), nb, after, mv, acc)
    elif al_num_eq(i, after):
        return xa_air_r3ol_reorder(blocks, al_wrap((i + 1)), nb, after, mv, cons(al_vec_ref(blocks, mv), cons(al_vec_ref(blocks, i), acc)))
    else:
        return xa_air_r3ol_reorder(blocks, al_wrap((i + 1)), nb, after, mv, cons(al_vec_ref(blocks, i), acc))

def xa_air_opt_r3_order_latch_fn(fn):
    if (not al_truthy(xa_air_opt_loop_enabled_p(fn))):
        return fn
    else:
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        if (nb < 4):
            return fn
        else:
            bi = xa_air_fn_blkidx(fn)
            pc = xa_air_opt_l_dp_pred_counts(blocks, 0, nb, bi, {})
            hit = xa_air_r3ol_find(blocks, 1, nb, bi, pc)
            if (hit is None):
                return fn
            else:
                return xa_air_opt_rebuild_fn(fn, xa_air_r3ol_reorder(blocks, 0, nb, head(hit), tail(hit), None))

# Collect compiler-generated PTW fast twins `<base>__pwf` in `fns`: a function `nm` is verified as a compiler-generated
# PTW twin ONLY when either (a) it carries `(ipa-owner base)` or (b) the same module `fns` defines the matching wrapper
# `base` whose entry block 0 is the compiler-reserved `ptw_sb` stub tailcalling `nm`. User functions named `*__pwf`
# never have a matching `ptw_sb` wrapper, so name collisions are impossible.
# local
def xa_air_r3_ptw_sb_targets(blks: list[Any], twin_nm):
    if (al_len(blks) < 1):
        return None
    else:
        b0 = blks[0]
        tm = xa_air_blk_term(b0)
        return (
            (
                (
                    lambda top, tas:
                        (
                            True
                            if ((al_equal(top, "tailcall") or al_equal(top, "tailcall.u")) and
                                pairp(tas) and
                                al_eq(xa_air_v_op_tag(head(tas)), sym("imm-sym")) and
                                al_equal(str(xa_air_v_op_arg1(head(tas))), twin_nm))
                            else xa_air_r3_ptw_blk_tc_p(blks, 1, al_len(blks), twin_nm)
                        )
                )(str(xa_air_term_op(tm)), xa_air_term_args(tm))
                if (not (tm is None))
                else None
            )
            if al_equal(str(xa_air_blk_name(b0)), "ptw_sb")
            else None
        )

# local
def xa_air_r3_ptw_blk_tc_p(blks: list[Any], b: int, nb: int, twin_nm):
    if (b >= nb):
        return None
    else:
        tm = xa_air_blk_term(al_vec_ref(blks, b))
        ok = (
            al_bool((not (tm is None))) and
            (
                (
                    al_equal(str(xa_air_term_op(tm)), "tailcall") or
                    al_equal(str(xa_air_term_op(tm)), "tailcall.u")
                ) and
                (
                    pairp(xa_air_term_args(tm)) and
                    (
                        al_eq(xa_air_v_op_tag(head(xa_air_term_args(tm))), sym("imm-sym")) and
                        al_equal(str(xa_air_v_op_arg1(head(xa_air_term_args(tm)))), twin_nm)
                    )
                )
            )
        )
        if al_truthy(ok):
            return True
        else:
            return xa_air_r3_ptw_blk_tc_p(blks, al_wrap((b + 1)), nb, twin_nm)

# local
def xa_air_r3_ptw_wrap_map(fns, acc):
    if (fns is None):
        return acc
    else:
        fn = head(fns)
        blks = xa_air_fn_blocks(fn)
        return xa_air_r3_ptw_wrap_map(tail(fns), (
            map_put(acc, xa_air_fn_name(fn), blks)
            if ((al_len(blks) >= 1) and al_equal(str(xa_air_blk_name(blks[0])), "ptw_sb"))
            else acc
        ))

# Collect compiler-generated PTW fast twins `<base>__pwf` in `fns`: a function `nm` is admitted ONLY when:
# 1) it carries verifier-backed module-private visibility (`mod-local` or `closed-world`, non-`entry`, non-`ffi-export`), AND
# 2) the same module `fns` defines the matching `ptw_sb` wrapper `<base>` tailcalling `nm`.
# Because `xa-air-ptw-twin-attrs` stamps `mod-local` on every compiler-generated twin (never externally exported),
# no externally linkable XAO/`--lib` function can spoof visibility even with a crafted `ptw_sb` block.
# local
def xa_air_r3_ptw_twins_loop(fns, wm, acc):
    if (fns is None):
        return acc
    else:
        fn = head(fns)
        nm = xa_air_fn_name(fn)
        at = xa_air_fn_attrs(fn)
        n = al_len(nm)
        vis_ok = (
            (
                al_bool((not al_truthy(xa_air_v_has_attr_p(at, "entry")))) and
                al_bool((not al_truthy(xa_air_v_has_attr_p(at, "ffi-export"))))
            )
            if al_truthy(al_or(xa_air_v_has_attr_p(at, "mod-local"), lambda: xa_air_v_has_attr_p(at, "closed-world")))
            else None
        )
        ok = (
            (
                (
                    (
                        lambda wblks:
                            (xa_air_r3_ptw_sb_targets(wblks, nm) if (not (wblks is None)) else None)
                    )(wm.get(al_sub(nm, 0, al_wrap((n - 5)))))
                    if al_truthy(string_eq_at(nm, al_wrap((n - 5)), "__pwf"))
                    else None
                )
                if (n > 5)
                else None
            )
            if al_truthy(vis_ok)
            else None
        )
        return xa_air_r3_ptw_twins_loop(tail(fns), wm, (map_put(acc, nm, True) if al_truthy(ok) else acc))

def xa_air_r3_ptw_twins_map(fns):
    return xa_air_r3_ptw_twins_loop(fns, xa_air_r3_ptw_wrap_map(fns, {}), {})

def xa_air_r3ip_pwf_name_p(nm):
    n = al_len(nm)
    return (string_eq_at(nm, al_wrap((n - 5)), "__pwf") if (n >= 5) else None)

# local
def xa_air_r3ip_insts_ok(iv: list[Any], i: int, n: int):
    if (i >= n):
        return True
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        info = xa_air_op_info(op)
        if ((not (info is None)) and
            (not al_truthy(xa_air_v_any_call_op_p(op))) and
            (not al_equal(op, "l.alloc")) and
            (not al_equal(op, "h.alloc")) and
            al_num_eq((nth(4, info) & 156), 0)):
            return xa_air_r3ip_insts_ok(iv, al_wrap((i + 1)), n)
        else:
            return None

# local
def xa_air_r3ip_blks_ok(blocks: list[Any], b: int, nb: int, vt, blkidx, ni: int) -> int:
    if (b >= nb):
        return ni
    else:
        blk = al_vec_ref(blocks, b)
        iv = xa_air_blk_insts(blk)
        k = al_len(iv)
        ni1 = al_wrap((ni + k))
        at = xa_air_blk_attrs(blk)
        tm = xa_air_blk_term(blk)
        top = ("" if (tm is None) else str(xa_air_term_op(tm)))
        tas = (None if (tm is None) else xa_air_term_args(tm))
        tm_ok = (
            (
                (
                    (
                        True
                        if al_equal(top, "jump")
                        else (
                            True
                            if al_equal(top, "br")
                            else (
                                True
                                if al_equal(top, "trap")
                                else (
                                    (xa_air_opt_licm_var_p(head(tas)) if al_num_eq(xa_list_len(tas), 1) else None)
                                    if al_equal(top, "ret")
                                    else None
                                )
                            )
                        )
                    )
                    if al_truthy(xa_air_opt_h_inline_term_refs_valid_p(tas, blkidx))
                    else None
                )
                if (xa_air_term_attrs(tm) is None)
                else None
            )
            if (not (tm is None))
            else None
        )
        if ((ni1 <= 480) and
            al_truthy(tm_ok) and
            (not al_truthy(xa_air_v_has_attr_p(at, "handler"))) and
            al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_blk_params(blk), vt)) and
            al_truthy(xa_air_opt_ll_params_ok_p(xa_air_blk_params(blk))) and
            al_truthy(xa_air_r3ip_insts_ok(iv, 0, k))):
            return xa_air_r3ip_blks_ok(blocks, al_wrap((b + 1)), nb, vt, blkidx, ni1)
        else:
            return -1

# local
def xa_air_r3ip_cands(fns, ptw_m, bad_m, acc):
    if (fns is None):
        return acc
    else:
        fn = head(fns)
        nm = xa_air_fn_name(fn)
        at = xa_air_fn_attrs(fn)
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        ok0 = (
            (
                (
                    (
                        al_bool((not al_truthy(xa_air_v_has_attr_p(at, "opt-size")))) and
                        (
                            al_bool((not al_truthy(xa_air_v_has_attr_p(at, "wproof-body")))) and
                            (
                                al_bool((not al_truthy(xa_air_v_has_attr_p(at, "acr-preempt")))) and
                                (
                                    al_bool((not al_truthy(xa_air_v_has_attr_p(at, "ffi-export")))) and
                                    (
                                        al_bool((not al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(fn)))) and
                                        (
                                            al_bool(al_num_eq(xa_list_len(xa_air_fn_rets(fn)), 1)) and
                                            (
                                                al_bool((nb >= 1)) and
                                                (
                                                    al_bool((nb <= 24)) and
                                                    al_bool(al_num_eq(xa_list_len(xa_air_blk_params(blocks[0])), xa_air_fn_params_len(fn)))
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                    if al_truthy(xa_air_opt_licm_tag_p(at, "loop-opt"))
                    else None
                )
                if (not (nm in bad_m))
                else None
            )
            if (nm in ptw_m)
            else None
        )
        ni = (
            xa_air_r3ip_blks_ok(blocks, 0, nb, xa_air_fn_valtbl(fn), xa_air_fn_blkidx(fn), 0)
            if al_truthy(ok0)
            else -1
        )
        return xa_air_r3ip_cands(tail(fns), ptw_m, bad_m, (map_put(acc, nm, cons(fn, ni)) if (ni >= 0) else acc))

# local
def xa_air_fn_params_len(fn) -> int:
    return xa_list_len(xa_air_fn_params(fn))

# local
def xa_air_r3ip_map(fns, ptw_m, cands, acc):
    if (fns is None):
        return reverse(acc)
    else:
        fn = head(fns)
        nm = xa_air_fn_name(fn)
        at = xa_air_fn_attrs(fn)
        blocks = xa_air_fn_blocks(fn)
        nfn = (
            xa_air_opt_ll_fn_loop(fn, cands, 8, 600)
            if ((nm in ptw_m) and
                al_truthy(xa_air_opt_licm_tag_p(at, "loop-opt")) and
                (not al_truthy(xa_air_v_has_attr_p(at, "wproof-body"))) and
                (not al_truthy(xa_air_v_has_attr_p(at, "acr-preempt"))) and
                (not al_truthy(xa_air_opt_has_handler_p(blocks, 0, al_len(blocks)))))
            else fn
        )
        return xa_air_r3ip_map(tail(fns), ptw_m, cands, cons(nfn, acc))

# local
def xa_air_r3_unroll_mod(fns, ptw_m, acc):
    if (fns is None):
        return reverse(acc)
    else:
        f = head(fns)
        is_p = (al_bool((xa_air_fn_name(f) in ptw_m)) if al_truthy(xa_air_opt_loop_enabled_p(f)) else None)
        fj = (xa_air_r2j_loop(f, 64) if al_truthy(is_p) else f)
        f0 = (f if al_eq(fj, f) else xa_air_opt_l_fn_core(fj))
        f1 = (xa_air_r2u_rounds(f0, 10) if al_truthy(is_p) else f0)
        f2 = (f0 if al_eq(f1, f0) else xa_air_opt_l_fn_core(xa_air_r2j_loop(f1, 64)))
        return xa_air_r3_unroll_mod(tail(fns), ptw_m, cons(f2, acc))

def xa_air_opt_r3_inl_pwf_fns(fns):
    ptw_m = xa_air_r3_ptw_twins_map(fns)
    f0 = (fns if al_num_eq(al_len(ptw_m), 0) else xa_air_r3_unroll_mod(fns, ptw_m, None))
    bad0 = ({} if al_num_eq(al_len(ptw_m), 0) else tail(xa_air_r3lp_scan_c_fns(f0, {}, {})))
    c1 = ({} if al_num_eq(al_len(ptw_m), 0) else xa_air_r3ip_cands(f0, ptw_m, bad0, {}))
    f1 = (f0 if al_num_eq(al_len(c1), 0) else xa_air_r3ip_map(f0, ptw_m, c1, None))
    f1u = (f1 if al_eq(f1, f0) else xa_air_r3_unroll_mod(f1, ptw_m, None))
    bad1 = (bad0 if al_eq(f1u, f0) else tail(xa_air_r3lp_scan_c_fns(f1u, {}, {})))
    c2 = ({} if al_eq(f1u, f0) else xa_air_r3ip_cands(f1u, ptw_m, bad1, {}))
    f2 = (f1u if al_num_eq(al_len(c2), 0) else xa_air_r3ip_map(f1u, ptw_m, c2, None))
    if al_eq(f2, f1u):
        return f2
    else:
        return xa_air_r3_unroll_mod(f2, ptw_m, None)

# Public R2/R3 post-splice module pass driver (relocated from `xa_air_fmt` to keep it < 3000 LOC).
def xa_air_opt_r2_post_fn(fn):
    if (not al_truthy(xa_air_opt_loop_enabled_p(fn))):
        return fn
    else:
        f0a = xa_air_opt_r2_rec_tc_peel_fn(fn)
        f0b = xa_air_opt_r2_rec_leaf_fn(f0a)
        f0c = xa_air_opt_r2_split_dom_eq_fn(f0b)
        f0 = xa_air_opt_r3_split_dom_ule_fn(f0c)
        f1 = xa_air_r2u_rounds(f0, 10)
        f1b0 = (f1 if al_eq(f1, f0) else xa_air_r2j_loop(f1, 64))
        f1b = xa_air_opt_r3_fix_i32_param_fn(f1b0)
        f1s = xa_air_opt_r1_sar3_fn_ex(f1b, True)
        f1c0 = (f1s if (al_eq(f1b, f0) and al_eq(f1s, f1b)) else xa_air_opt_l_fn_core(f1s))
        f1d = xa_air_opt_r3_dom_sar3_fn(f1c0)
        f1c = xa_air_opt_r3_win_guard_fn((f1d if al_eq(f1b, f0) else xa_air_opt_bw_fn(f1d)))
        f2a = xa_air_opt_r3_wrap_cse_fn(xa_air_opt_r3_fold_i32_cmp_fn(xa_air_opt_r2_post_dom_fn(f1c)))
        f2m = xa_air_opt_r3_pred_st_fwd_fn(f2a)
        f2 = xa_air_opt_r3_dead_storex_fn(xa_air_opt_r2_memfwd_fn(xa_air_opt_r2_slp2_fn(f2m)))
        f2u = xa_air_opt_r2_unswitch_leaf_fn(f2)
        f2u2 = (f2u if al_eq(f2u, f2) else xa_air_r2u_rounds(f2u, 4))
        f2j = xa_air_opt_r2_jthread_fn(f2u2)
        f2s = xa_air_opt_r3_sink_dom_fn(f2j)
        f2b = xa_air_opt_r2_sched_sel_fn(f2s)
        f3 = xa_air_opt_r2_const_hoist_fn(f2b)
        f3u0 = xa_air_opt_unbox_tag_iv_fn(f3)
        f3u = xa_air_opt_r3_unbox_cbound_iv_fn(f3u0)
        f4 = xa_air_opt_r2_unroll2_strided_fn(f3u)
        f5 = (f4 if al_eq(f4, f3u) else xa_air_opt_r1_sar3_fn_ex(f4, True))
        f6 = xa_air_opt_r3_order_latch_fn(f5)
        if al_eq(f6, fn):
            return fn
        else:
            return xa_air_opt_l_cse_imm64_fn(xa_air_opt_l_hoist_imm64_fn(f6))

def xa_air_opt_r2_post_mod(fns):
    f1 = xa_air_opt_r3_inl_pwf_fns(fns)
    f2 = xa_air_opt_r3_prop_len_ret_fns(xa_air_opt_r3_ipa_i32_pwf_fns(f1))
    return xa_air_opt_r2_post_mod_loop(f2, None)

# local
def xa_air_opt_r2_post_mod_loop(fns, acc):
    if (fns is None):
        return reverse(acc)
    else:
        return xa_air_opt_r2_post_mod_loop(tail(fns), cons(xa_air_opt_r2_post_fn(head(fns)), acc))

def xa_air_opt_r3_sink_dom_fn(fn):
    if ((not al_truthy(xa_air_opt_loop_enabled_p(fn))) or
        al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "ffi-export")) or
        al_truthy((
            lambda blks:
                al_bool((not al_truthy(xa_air_r3sd_no_reg_blks(blks, 0, al_len(blks)))))
        )(xa_air_fn_blocks(fn)))):
        return fn
    else:
        return xa_air_r3sd_rounds(fn, 3)

# R3-W5A: Dominating `l.ule x K` Short-Circuit Join Splitting (`and_5 -> els_3` where `0 <= x <= K` is proven!).
# When `P` ends in `br (l.ule x (i K)) A J` and `A` (1-pred) branches to `J` (`pred-cnt[J] == 2`, `<= 14` non-loop
# reachable blocks in `J`'s region containing `(l.gt x K)` or `(l.lt x 0)`), clone `J`'s region for `A -> J`
# folding `(l.gt x K) -> 0` and `(l.lt x 0) -> 0` (100% sound: `x <=u K` implies `0 <= x <= K`!).
# local
def xa_air_r3ul_has_cmp(iv: list[Any], i: int, n: int, x, k: int):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        if (al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, as_)), x) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
            ((al_equal(op, "l.gt") and al_equal(xa_air_v_op_arg1(nth(1, as_)), k)) or
                (al_equal(op, "l.lt") and al_equal(xa_air_v_op_arg1(nth(1, as_)), 0)))):
            return True
        else:
            return xa_air_r3ul_has_cmp(iv, al_wrap((i + 1)), n, x, k)

# local
def xa_air_r3ul_fold_is(iv: list[Any], i: int, n: int, x, k: int, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        hit = (
            pairp(ds) and
            (
                al_bool((tail(ds) is None)) and
                (
                    al_bool(al_num_eq(xa_list_len(as_), 2)) and
                    (
                        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
                        (
                            al_equal(xa_air_v_op_arg1(nth(0, as_)), x) and
                            (
                                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
                                (
                                    (al_equal(op, "l.gt") and al_equal(xa_air_v_op_arg1(nth(1, as_)), k)) or
                                    (al_equal(op, "l.lt") and al_equal(xa_air_v_op_arg1(nth(1, as_)), 0))
                                )
                            )
                        )
                    )
                )
            )
        )
        nins = (
            xa_air_mk_inst(
                ds,
                "l.eq",
                [[sym("imm-i"), 0], [sym("imm-i"), 1]],
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            )
            if al_truthy(hit)
            else ins
        )
        return xa_air_r3ul_fold_is(iv, al_wrap((i + 1)), n, x, k, cons(nins, acc))

# local
def xa_air_r3ul_reach(wl, blocks, bi, jbid: int, seen, lim: int):
    if (wl is None):
        return seen
    elif (lim <= 0):
        return None
    else:
        b = head(wl)
        if (b in seen):
            return xa_air_r3ul_reach(tail(wl), blocks, bi, jbid, seen, lim)
        else:
            blk = al_vec_ref(blocks, b)
            at = xa_air_blk_attrs(blk)
            if (al_truthy(xa_air_v_has_attr_p(at, "handler")) or
                al_truthy(xa_air_v_has_attr_p(at, "loop-header"))):
                if al_num_eq(b, jbid):
                    return None
                else:
                    return xa_air_r3ul_reach(tail(wl), blocks, bi, jbid, seen, lim)
            else:
                tm = xa_air_blk_term(blk)
                nx = (None if (tm is None) else xa_air_r2eq_targs(xa_air_term_args(tm), bi, None))
                return xa_air_r3ul_reach(xa_rev_prepend(nx, tail(wl)), blocks, bi, jbid, map_put(seen, b, True), al_wrap((lim - 1)))

# local
def xa_air_r3ul_clone(bids, blocks, vren, bset_n, sfx, x, k: int, acc):
    if (bids is None):
        return reverse(acc)
    else:
        blk = al_vec_ref(blocks, head(bids))
        bn = (str(xa_air_blk_name(blk)) + sfx)
        nps = xa_air_r2u_ren_dsts(xa_air_blk_params(blk), vren, None)
        iv0 = xa_air_r3ul_fold_is(xa_air_blk_insts(blk), 0, al_len(xa_air_blk_insts(blk)), x, k, None)
        nis = xa_air_r2u_ren_insts(iv0, 0, al_len(iv0), vren, bset_n, "", "", sfx, None)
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
        return xa_air_r3ul_clone(tail(bids), blocks, vren, bset_n, sfx, x, k, cons(xa_air_mk_blk(-1, bn, nps, nis, ntm, xa_air_blk_attrs(blk)), acc))

# local
def xa_air_r3ul_scan(blocks: list[Any], b: int, nb: int, bi, pred_cnt, def_m):
    if (b >= nb):
        return None
    else:
        blk = al_vec_ref(blocks, b)
        tm = xa_air_blk_term(blk)
        if ((tm is None) or
            (not al_equal(str(xa_air_term_op(tm)), "br")) or
            (not (xa_air_term_attrs(tm) is None))):
            return xa_air_r3ul_scan(blocks, al_wrap((b + 1)), nb, bi, pred_cnt, def_m)
        else:
            tas = xa_air_term_args(tm)
            ci = (
                def_m.get(xa_air_v_op_arg1(nth(0, tas)))
                if ((xa_list_len(tas) >= 3) and al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")))
                else None
            )
            cas = (
                xa_air_inst_args(ci)
                if ((not (ci is None)) and al_equal(str(xa_air_inst_op(ci)), "l.ule"))
                else None
            )
            abid = (
                bi.get(str(xa_air_v_op_arg1(nth(1, tas))))
                if (al_num_eq(xa_list_len(cas), 2) and
                    al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var")) and
                    al_eq(xa_air_v_op_tag(nth(1, cas)), sym("imm-i")) and
                    al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, cas)))) and
                    (xa_air_v_op_arg1(nth(1, cas)) >= 0) and
                    al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) and
                    (nth(2, nth(1, tas)) is None) and
                    al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref")) and
                    (nth(2, nth(2, tas)) is None))
                else None
            )
            jbid = (None if (abid is None) else bi.get(str(xa_air_v_op_arg1(nth(2, tas)))))
            ablk = (
                al_vec_ref(blocks, abid)
                if ((not (abid is None)) and
                    (not (jbid is None)) and
                    (not al_num_eq(abid, jbid)) and
                    al_equal(pred_cnt.get(abid), 1) and
                    al_equal(pred_cnt.get(jbid), 2))
                else None
            )
            atm = (None if (ablk is None) else xa_air_blk_term(ablk))
            atas = (
                xa_air_term_args(atm)
                if ((not (atm is None)) and
                    al_equal(str(xa_air_term_op(atm)), "br") and
                    (xa_air_term_attrs(atm) is None))
                else None
            )
            jnm = ("" if (jbid is None) else str(xa_air_blk_name(al_vec_ref(blocks, jbid))))
            a_to_j = (
                al_bool((xa_list_len(atas) >= 3)) and
                (
                    al_eq(xa_air_v_op_tag(nth(2, atas)), sym("blk-ref")) and
                    (al_equal(str(xa_air_v_op_arg1(nth(2, atas))), jnm) and al_bool((nth(2, nth(2, atas)) is None)))
                )
            )
            x = (xa_air_v_op_arg1(nth(0, cas)) if al_truthy(a_to_j) else None)
            k = (xa_air_v_op_arg1(nth(1, cas)) if al_truthy(a_to_j) else 0)
            rset = (
                xa_air_r3ul_reach([jbid], blocks, bi, jbid, {}, 18)
                if (al_truthy(a_to_j) and
                    al_truthy(xa_air_r3ul_has_cmp(xa_air_blk_insts(al_vec_ref(blocks, jbid)), 0, al_len(xa_air_blk_insts(al_vec_ref(blocks, jbid))), x, k)))
                else None
            )
            if (not (rset is None)):
                return [abid, jbid, x, k, rset, map_keys(rset)]
            else:
                return xa_air_r3ul_scan(blocks, al_wrap((b + 1)), nb, bi, pred_cnt, def_m)

# local
def xa_air_r3ul_find_clamp(iv: list[Any], i: int, n: int, gt_m, lt_m, nsel: int, b0_dset, skip_x):
    if (i >= n):
        if (nsel < 4):
            return None
        else:
            return xa_air_r3ul_match_clamp(map_keys(gt_m), gt_m, lt_m)
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ns1 = (al_wrap((nsel + 1)) if al_equal(op, "l.select") else nsel)
        two = (
            al_bool(al_num_eq(xa_list_len(as_), 2)) and
            (
                al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i"))
            )
        )
        x = (xa_air_v_op_arg1(nth(0, as_)) if al_truthy(two) else None)
        k = (xa_air_v_op_arg1(nth(1, as_)) if al_truthy(two) else 0)
        okx = (
            (
                (xa_air_s3_fixnum_p(k) if (not (x in b0_dset)) else None)
                if (not al_equal(x, skip_x))
                else None
            )
            if al_truthy(two)
            else None
        )
        gm1 = (map_put(gt_m, x, k) if (al_truthy(okx) and al_equal(op, "l.gt") and (k > 0)) else gt_m)
        lm1 = (
            map_put(lt_m, x, True)
            if (al_truthy(okx) and al_equal(op, "l.lt") and al_num_eq(k, 0))
            else lt_m
        )
        return xa_air_r3ul_find_clamp(iv, al_wrap((i + 1)), n, gm1, lm1, ns1, b0_dset, skip_x)

# local
def xa_air_r3ul_match_clamp(ks, gt_m, lt_m):
    if (ks is None):
        return None
    elif (head(ks) in lt_m):
        return cons(head(ks), gt_m.get(head(ks)))
    else:
        return xa_air_r3ul_match_clamp(tail(ks), gt_m, lt_m)

# local
def xa_air_r3ul_add_dsts(ds, acc):
    if (ds is None):
        return acc
    else:
        return xa_air_r3ul_add_dsts(tail(ds), map_put(acc, xa_air_v_param_name(head(ds)), True))

# local
def xa_air_r3ul_blk_dset(iv: list[Any], i: int, n: int, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_r3ul_blk_dset(iv, al_wrap((i + 1)), n, xa_air_r3ul_add_dsts(xa_air_inst_dsts(al_vec_ref(iv, i)), acc))

# local
def xa_air_r3ul_guard_scan(blocks: list[Any], b: int, nb: int, bi, pc, skip_x, orig_jnm):
    if (b >= nb):
        return None
    else:
        blk = al_vec_ref(blocks, b)
        at = xa_air_blk_attrs(blk)
        iv = xa_air_blk_insts(blk)
        ok0 = (
            al_bool((b > 0)) and
            (
                al_equal(str(xa_air_blk_name(blk)), orig_jnm) and
                (
                    al_bool((xa_air_blk_params(blk) is None)) and
                    (
                        al_equal(pc.get(b), 1) and
                        (
                            al_bool((not al_truthy(xa_air_v_has_attr_p(at, "handler")))) and
                            (
                                al_bool((not al_truthy(xa_air_v_has_attr_p(at, "loop-header")))) and
                                (al_bool((not al_truthy(xa_air_v_has_attr_p(at, "cold")))) and al_bool((al_len(iv) >= 8)))
                            )
                        )
                    )
                )
            )
        )
        bd = (xa_air_r3ul_blk_dset(iv, 0, al_len(iv), {}) if al_truthy(ok0) else None)
        cl = (xa_air_r3ul_find_clamp(iv, 0, al_len(iv), {}, {}, 0, bd, skip_x) if al_truthy(ok0) else None)
        rset = (xa_air_r3ul_reach([b], blocks, bi, b, {}, 18) if (not (cl is None)) else None)
        if (not (rset is None)):
            return [b, head(cl), tail(cl), rset, map_keys(rset)]
        else:
            return xa_air_r3ul_guard_scan(blocks, al_wrap((b + 1)), nb, bi, pc, skip_x, orig_jnm)

# local
def xa_air_r3ul_pick_vnm(pfx, vt, k: int):
    c = (pfx + str(k))
    if (c in vt):
        return xa_air_r3ul_pick_vnm(pfx, vt, al_wrap((k + 1)))
    else:
        return c

# local
def xa_air_r3ul_pick_bnm(pfx, bi, k: int):
    c = (pfx + str(k))
    if (c in bi):
        return xa_air_r3ul_pick_bnm(pfx, bi, al_wrap((k + 1)))
    else:
        return c

# On the FALSE branch of `l.ule x K` (`K >= 0`), `x` is NOT in `[0, K]`, so `(l.gt x K)` is equivalent to `(l.ge x 0)`
# and `(l.select (l.lt x 0) a (l.select (l.gt x K) b c))` becomes `(l.select (l.lt x 0) a b)` (`c` dead!).
# local
def xa_air_r3ul_fold_oob_is(iv: list[Any], i: int, n: int, x, k: int, lt_v, gt_v, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        dnm = (xa_air_v_param_name(head(ds)) if (pairp(ds) and (tail(ds) is None)) else None)
        is_gt = (
            al_bool((not (dnm is None))) and
            (
                al_equal(op, "l.gt") and
                (
                    al_bool(al_num_eq(xa_list_len(as_), 2)) and
                    (
                        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
                        (
                            al_equal(xa_air_v_op_arg1(nth(0, as_)), x) and
                            (
                                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
                                al_equal(xa_air_v_op_arg1(nth(1, as_)), k)
                            )
                        )
                    )
                )
            )
        )
        is_lt = (
            al_bool((not (dnm is None))) and
            (
                al_equal(op, "l.lt") and
                (
                    al_bool(al_num_eq(xa_list_len(as_), 2)) and
                    (
                        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
                        (
                            al_equal(xa_air_v_op_arg1(nth(0, as_)), x) and
                            (
                                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
                                al_equal(xa_air_v_op_arg1(nth(1, as_)), 0)
                            )
                        )
                    )
                )
            )
        )
        gt1 = (dnm if al_truthy(is_gt) else gt_v)
        lt1 = (dnm if al_truthy(is_lt) else lt_v)
        nins = (
            xa_air_mk_inst(
                ds,
                "l.ge",
                [[sym("var"), x], [sym("imm-i"), 0]],
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            )
            if al_truthy(is_gt)
            else ins
        )
        return xa_air_r3ul_fold_oob_is(iv, al_wrap((i + 1)), n, x, k, lt1, gt1, cons(nins, acc))

# local
def xa_air_r3ul_simp_oob_sel(iv: list[Any], i: int, n: int, lt_v, gt_v, lt_sel, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        dnm = (xa_air_v_param_name(head(ds)) if (pairp(ds) and (tail(ds) is None)) else None)
        is_ls = (
            al_bool((not (lt_v is None))) and
            (
                al_bool((not (dnm is None))) and
                (
                    al_equal(op, "l.select") and
                    (
                        al_bool(al_num_eq(xa_list_len(as_), 3)) and
                        (
                            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
                            al_equal(xa_air_v_op_arg1(nth(0, as_)), lt_v)
                        )
                    )
                )
            )
        )
        ls1 = (map_put(lt_sel, dnm, nth(1, as_)) if al_truthy(is_ls) else lt_sel)
        is_gs = (
            al_bool((not (gt_v is None))) and
            (
                al_equal(op, "l.select") and
                (
                    al_bool(al_num_eq(xa_list_len(as_), 3)) and
                    (
                        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
                        (
                            al_equal(xa_air_v_op_arg1(nth(0, as_)), gt_v) and
                            (
                                al_eq(xa_air_v_op_tag(nth(2, as_)), sym("var")) and
                                al_bool((xa_air_v_op_arg1(nth(2, as_)) in ls1))
                            )
                        )
                    )
                )
            )
        )
        nins = (
            xa_air_mk_inst(
                ds,
                "l.select",
                [nth(0, as_), nth(1, as_), ls1.get(xa_air_v_op_arg1(nth(2, as_)))],
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            )
            if al_truthy(is_gs)
            else ins
        )
        return xa_air_r3ul_simp_oob_sel(iv, al_wrap((i + 1)), n, lt_v, gt_v, ls1, cons(nins, acc))

# local
def xa_air_r3ul_find_v(iv: list[Any], i: int, n: int, op_s, x, k: int):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        if (pairp(ds) and
            (tail(ds) is None) and
            al_equal(op, op_s) and
            al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, as_)), x) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(1, as_)), k)):
            return xa_air_v_param_name(head(ds))
        else:
            return xa_air_r3ul_find_v(iv, al_wrap((i + 1)), n, op_s, x, k)

# local
def xa_air_r3ul_oob_blk(blk, x, k: int):
    iv = xa_air_blk_insts(blk)
    n = al_len(iv)
    lt_v = xa_air_r3ul_find_v(iv, 0, n, "l.lt", x, 0)
    gt_v = xa_air_r3ul_find_v(iv, 0, n, "l.gt", x, k)
    if ((lt_v is None) or (gt_v is None)):
        return blk
    else:
        iv1 = xa_air_r3ul_fold_oob_is(iv, 0, n, x, k, None, None, None)
        iv2 = xa_air_r3ul_simp_oob_sel(iv1, 0, al_len(iv1), lt_v, gt_v, {}, None)
        return xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            iv2,
            xa_air_blk_term(blk),
            xa_air_blk_attrs(blk)
        )

# local
def xa_air_r3ul_guard_fn(fn, skip_x, skip_k: int, orig_jnm):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    at = xa_air_fn_attrs(fn)
    if ((not al_truthy(xa_air_opt_loop_enabled_p(fn))) or
        al_truthy(xa_air_v_has_attr_p(at, "opt-size")) or
        al_truthy(xa_air_v_has_attr_p(at, "wproof-body")) or
        (nb < 4) or
        (nb > 64) or
        al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb))):
        return fn
    else:
        bi = xa_air_fn_blkidx(fn)
        vt = xa_air_fn_valtbl(fn)
        pc = xa_air_opt_l_dp_pred_counts(blocks, 0, nb, bi, {})
        it = xa_air_dbp_inst_tgts_blks(blocks, 0, nb, {})
        hit = xa_air_r3ul_guard_scan(blocks, 0, nb, bi, pc, skip_x, orig_jnm)
        if (hit is None):
            return fn
        else:
            jbid = nth(0, hit)
            x = nth(1, hit)
            k = nth(2, hit)
            rset = nth(3, hit)
            rbids = nth(4, hit)
            db = xa_air_r2eq_dset(rbids, blocks, {}, {})
            if ((not al_truthy(xa_air_r2eq_no_tgts_p(map_keys(tail(db)), it))) or
                (not al_truthy(xa_air_r2u_no_esc(blocks, 0, nb, rset, head(db)))) or
                (not al_truthy(xa_air_r2u_facts_clean_p(fn, blocks, map_put(head(db), x, True))))):
                return fn
            else:
                sfx = xa_air_r2_pick_sfx("_ug", map_keys(head(db)), map_keys(tail(db)), vt, bi, 1)
                cnm = xa_air_r3ul_pick_vnm("_ugc", vt, 1)
                onm = xa_air_r3ul_pick_bnm((str(xa_air_blk_name(al_vec_ref(blocks, jbid))) + "_uo"), bi, 1)
                vren = xa_air_r2u_build_vren(map_keys(head(db)), sfx, {})
                jblk0 = xa_air_r3ul_oob_blk(al_vec_ref(blocks, jbid), skip_x, skip_k)
                blks0 = xa_air_r2_apply_edits(blocks, 0, nb, map_put({}, jbid, jblk0), None)
                clones = xa_air_r3ul_clone(rbids, blks0, vren, tail(db), sfx, x, k, None)
                jnm = str(xa_air_blk_name(jblk0))
                in_nm = (jnm + sfx)
                gblk = xa_air_mk_blk(
                    jbid,
                    jnm,
                    None,
                    xa_air_list_to_vec([xa_air_mk_inst([[cnm, "b1"]], "l.ule", [[sym("var"), x], [sym("imm-i"), k]], None, None, None)]),
                    xa_air_mk_term(
                        "br",
                        [[sym("var"), cnm], [sym("blk-ref"), in_nm, None], [sym("blk-ref"), onm, None]],
                        None,
                        None
                    ),
                    xa_air_blk_attrs(jblk0)
                )
                oblk = xa_air_mk_blk(
                    -1,
                    onm,
                    None,
                    xa_air_blk_insts(jblk0),
                    xa_air_blk_term(jblk0),
                    cons("cold", xa_air_blk_attrs(jblk0))
                )
                blks1 = xa_air_r2_apply_edits(blks0, 0, nb, map_put({}, jbid, gblk), None)
                return xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn, xa_air_opt_l_append_blks(blks1, 0, nb, cons(oblk, clones), None)))

# local
def xa_air_r3ul_map_oob(blks, jcnm, x, k: int, acc):
    if (blks is None):
        return reverse(acc)
    else:
        b = head(blks)
        return xa_air_r3ul_map_oob(tail(blks), jcnm, x, k, cons((xa_air_r3ul_oob_blk(b, x, k) if al_equal(str(xa_air_blk_name(b)), jcnm) else b), acc))

def xa_air_opt_r3_split_dom_ule_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    at = xa_air_fn_attrs(fn)
    if ((not al_truthy(xa_air_opt_loop_enabled_p(fn))) or
        al_truthy(xa_air_v_has_attr_p(at, "opt-size")) or
        al_truthy(xa_air_v_has_attr_p(at, "wproof-body")) or
        (nb < 5) or
        (nb > 48) or
        al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb))):
        return fn
    else:
        bi = xa_air_fn_blkidx(fn)
        vt = xa_air_fn_valtbl(fn)
        pc = xa_air_opt_l_dp_pred_counts(blocks, 0, nb, bi, {})
        def_m = nth(0, xa_air_r1_scan_blks(blocks, 0, nb, {}, {}, {}, {}))
        it = xa_air_dbp_inst_tgts_blks(blocks, 0, nb, {})
        hit = xa_air_r3ul_scan(blocks, 0, nb, bi, pc, def_m)
        if (hit is None):
            return fn
        else:
            abid = nth(0, hit)
            jbid = nth(1, hit)
            x = nth(2, hit)
            k = nth(3, hit)
            rset = nth(4, hit)
            rbids = nth(5, hit)
            db = xa_air_r2eq_dset(rbids, blocks, {}, {})
            if ((not al_truthy(xa_air_r2eq_no_tgts_p(map_keys(tail(db)), it))) or
                (not al_truthy(xa_air_r2u_no_esc(blocks, 0, nb, rset, head(db)))) or
                (not al_truthy(xa_air_r2u_facts_clean_p(fn, blocks, map_put(head(db), x, True))))):
                return fn
            else:
                sfx = xa_air_r2_pick_sfx("_ul", map_keys(head(db)), map_keys(tail(db)), vt, bi, 1)
                vren = xa_air_r2u_build_vren(map_keys(head(db)), sfx, {})
                ablk = al_vec_ref(blocks, abid)
                atm = xa_air_blk_term(ablk)
                atas = xa_air_term_args(atm)
                aci = (
                    def_m.get(xa_air_v_op_arg1(nth(0, atas)))
                    if al_eq(xa_air_v_op_tag(nth(0, atas)), sym("var"))
                    else None
                )
                acas = (
                    xa_air_inst_args(aci)
                    if ((not (aci is None)) and al_equal(str(xa_air_inst_op(aci)), "l.ule"))
                    else None
                )
                has_y = (
                    (
                        (
                            (
                                al_bool((xa_air_v_op_arg1(nth(1, acas)) >= 0))
                                if al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, acas))))
                                else None
                            )
                            if al_eq(xa_air_v_op_tag(nth(1, acas)), sym("imm-i"))
                            else None
                        )
                        if al_eq(xa_air_v_op_tag(nth(0, acas)), sym("var"))
                        else None
                    )
                    if al_num_eq(xa_list_len(acas), 2)
                    else None
                )
                clones0 = xa_air_r3ul_clone(rbids, blocks, vren, tail(db), sfx, x, k, None)
                jcnm = (str(xa_air_blk_name(al_vec_ref(blocks, jbid))) + sfx)
                clones = (
                    xa_air_r3ul_map_oob(clones0, jcnm, xa_air_v_op_arg1(nth(0, acas)), xa_air_v_op_arg1(nth(1, acas)), None)
                    if al_truthy(has_y)
                    else clones0
                )
                jref = nth(2, atas)
                nablk = xa_air_mk_blk(
                    abid,
                    xa_air_blk_name(ablk),
                    xa_air_blk_params(ablk),
                    xa_air_blk_insts(ablk),
                    xa_air_mk_term(
                        "br",
                        [nth(0, atas), nth(1, atas), [sym("blk-ref"), (str(xa_air_v_op_arg1(jref)) + sfx), nth(2, jref)]],
                        xa_air_term_src(atm),
                        None
                    ),
                    xa_air_blk_attrs(ablk)
                )
                blks1 = xa_air_r2_apply_edits(blocks, 0, nb, map_put({}, abid, nablk), None)
                return xa_air_r3ul_guard_fn(xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn, xa_air_opt_l_append_blks(blks1, 0, nb, clones, None))), x, k, str(xa_air_blk_name(al_vec_ref(blocks, jbid))))

# Collect block params that only ever receive `p0nm` (directly or across loop-header phis).
# local
def xa_air_r3lp_rec_args(ps, as_, pm):
    if ((ps is None) or (as_ is None)):
        return pm
    else:
        pn = xa_air_v_param_name(head(ps))
        a = head(as_)
        v = (xa_air_v_op_arg1(a) if al_eq(xa_air_v_op_tag(a), sym("var")) else None)
        cur = pm.get(pn)
        return xa_air_r3lp_rec_args(tail(ps), tail(as_), map_put(pm, pn, (sym("bad") if (v is None) else (sym("bad") if al_eq(cur, sym("bad")) else cons(v, cur)))))

# local
def xa_air_r3lp_scan_targs(tas, bi, blks, pm):
    if (tas is None):
        return pm
    else:
        op = head(tas)
        tg = xa_air_v_op_tag(op)
        if al_eq(tg, sym("blk-ref")):
            bid = bi.get(str(xa_air_v_op_arg1(op)))
            return xa_air_r3lp_scan_targs(tail(tas), bi, blks, (
                pm
                if (bid is None)
                else xa_air_r3lp_rec_args(xa_air_blk_params(al_vec_ref(blks, bid)), nth(2, op), pm)
            ))
        elif al_eq(tg, sym("sw-arm")):
            return xa_air_r3lp_scan_targs(cons(nth(2, op), tail(tas)), bi, blks, pm)
        else:
            return xa_air_r3lp_scan_targs(tail(tas), bi, blks, pm)

# local
def xa_air_r3lp_scan_blks(blks: list[Any], b: int, nb: int, bi, pm):
    if (b >= nb):
        return pm
    else:
        tm = xa_air_blk_term(al_vec_ref(blks, b))
        return xa_air_r3lp_scan_blks(blks, al_wrap((b + 1)), nb, bi, (pm if (tm is None) else xa_air_r3lp_scan_targs(xa_air_term_args(tm), bi, blks, pm)))

# local
def xa_air_r3lp_in_eq_p(vs, eqm, pn):
    if (vs is None):
        return True
    elif (al_equal(head(vs), pn) or (head(vs) in eqm)):
        return xa_air_r3lp_in_eq_p(tail(vs), eqm, pn)
    else:
        return None

# local
def xa_air_r3lp_eq_step(ks, pm, eqm, chg):
    if (ks is None):
        return cons(eqm, chg)
    else:
        k = head(ks)
        vs = pm.get(k)
        if ((k in eqm) or
            al_eq(vs, sym("bad")) or
            (vs is None) or
            (not al_truthy(xa_air_r3lp_in_eq_p(vs, eqm, k)))):
            return xa_air_r3lp_eq_step(tail(ks), pm, eqm, chg)
        else:
            return xa_air_r3lp_eq_step(tail(ks), pm, map_put(eqm, k, True), True)

# Injective length-prefixed pair key `(base, idx)` — collision-free for all SSA identifier strings.
# local
def xa_air_r3lp_pair_key(a, b):
    return (str(al_len(a)) + ":" + a + ":" + b)

# Resolve the canonical vector base whose length is represented by `len-op`:
# `(l.load (type i64) base (i 3))` where `base` has `(kind *-vec)` -> `base`; or nil.
# local
def xa_air_r3lp_len_base(len_op, def_m, vt):
    if (not al_eq(xa_air_v_op_tag(len_op), sym("var"))):
        return None
    else:
        ins = def_m.get(xa_air_v_op_arg1(len_op))
        if (ins is None):
            return None
        else:
            iop = str(xa_air_inst_op(ins))
            as_ = xa_air_inst_args(ins)
            if (al_equal(iop, "l.load") and
                al_num_eq(xa_list_len(as_), 3) and
                al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
                al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i64") and
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
                al_truthy(xa_air_dp_vec_kind_p(xa_air_v_val_facts(xa_air_v_op_arg1(nth(1, as_)), vt))) and
                al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(2, as_)), 3)):
                return xa_air_v_op_arg1(nth(1, as_))
            else:
                return None

# True when `base` has `(len-is L)` (`L > 0`) and constant `k` satisfies `0 <= k < L`.
# local
def xa_air_r3lp_const_in_base_p(base, k: int, vt):
    lf = xa_air_r3lp_len_fact(xa_air_v_val_facts(base, vt))
    return (
        (
            (
                (al_bool((k >= 0)) and al_bool((k < head(tail(lf)))))
                if al_truthy(xa_air_s3_fixnum_p(head(tail(lf))))
                else None
            )
            if pairp(tail(lf))
            else None
        )
        if pairp(lf)
        else None
    )

# True when `(base, idx-op)` is proven strictly in-bounds of `base`'s own element payload `[0, len(base))`!
# local
def xa_air_r3lp_idx_safe_p(base, idx_op, vt, nn_m):
    tg = xa_air_v_op_tag(idx_op)
    if al_eq(tg, sym("imm-i")):
        k = xa_air_v_op_arg1(idx_op)
        return (xa_air_r3lp_const_in_base_p(base, k, vt) if al_truthy(xa_air_s3_fixnum_p(k)) else None)
    elif al_eq(tg, sym("var")):
        v = xa_air_v_op_arg1(idx_op)
        rg = xa_air_opt_bw_range_fact(xa_air_v_val_facts(v, vt))
        lf = xa_air_r3lp_len_fact(xa_air_v_val_facts(base, vt))
        return (
            True
            if (xa_air_r3lp_pair_key(base, ("v:" + v)) in nn_m)
            else (
                (
                    (
                        (
                            (
                                (
                                    (al_bool((head(rg) >= 0)) and al_bool((tail(rg) < head(tail(lf)))))
                                    if al_truthy(xa_air_s3_fixnum_p(head(tail(lf))))
                                    else None
                                )
                                if al_truthy(xa_air_s3_fixnum_p(tail(rg)))
                                else None
                            )
                            if al_truthy(xa_air_s3_fixnum_p(head(rg)))
                            else None
                        )
                        if pairp(tail(lf))
                        else None
                    )
                    if pairp(lf)
                    else None
                )
                if (not (rg is None))
                else None
            )
        )
    else:
        return None

# local
def xa_air_r3lp_kind_is_p(fs, k):
    if (fs is None):
        return None
    elif (pairp(head(fs)) and
        al_equal(str(head(head(fs))), "kind") and
        pairp(tail(head(fs))) and
        al_equal(str(head(tail(head(fs)))), k)):
        return True
    else:
        return xa_air_r3lp_kind_is_p(tail(fs), k)

# local
def xa_air_r3lp_elem_sz(fs, ty_s) -> int:
    if (al_equal(ty_s, "i32") and al_truthy(xa_air_r3lp_kind_is_p(fs, "i32-vec"))):
        return 4
    elif (al_equal(ty_s, "i64") and al_truthy(xa_air_r3lp_kind_is_p(fs, "i64-vec"))):
        return 8
    elif (al_equal(ty_s, "f64") and al_truthy(xa_air_r3lp_kind_is_p(fs, "f64-vec"))):
        return 8
    elif (al_equal(ty_s, "i8") and al_truthy(xa_air_r3lp_kind_is_p(fs, "u8-vec"))):
        return 1
    elif (al_equal(ty_s, "val") and al_truthy(xa_air_r3lp_kind_is_p(fs, "vec"))):
        return 8
    else:
        return -1

# local
def xa_air_r3lp_hdr_safe_op_p(op, as_, vt, nn_m):
    if (al_truthy(xa_air_r3ds_pure_op_p(op)) or
        al_equal(op, "l.fadd") or
        al_equal(op, "l.fsub") or
        al_equal(op, "l.fmul") or
        al_equal(op, "l.fdiv") or
        al_equal(op, "l.fsqrt") or
        al_equal(op, "l.bitcast") or
        al_equal(op, "l.tag") or
        al_equal(op, "l.sdiv") or
        al_equal(op, "l.srem") or
        al_equal(op, "l.udiv") or
        al_equal(op, "l.urem") or
        al_equal(op, "l.umulh") or
        al_equal(op, "l.lshr") or
        al_equal(op, "l.fneg") or
        al_equal(op, "l.fabs") or
        al_equal(op, "l.i2f") or
        al_equal(op, "l.f2i") or
        al_equal(op, "l.feq") or
        al_equal(op, "l.flt") or
        al_equal(op, "l.fle") or
        al_equal(op, "l.fgt") or
        al_equal(op, "l.fge") or
        al_equal(op, "v.load") or
        al_equal(op, "v.add") or
        al_equal(op, "v.sub") or
        al_equal(op, "v.mul") or
        al_equal(op, "v.div") or
        al_equal(op, "v.sqrt") or
        al_equal(op, "v.broadcast") or
        al_equal(op, "v.extract")):
        return True
    elif (al_equal(op, "l.store") and
        (xa_list_len(as_) >= 3) and
        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
        al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) and
        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(2, as_))))):
        base = xa_air_v_op_arg1(nth(1, as_))
        fs = xa_air_v_val_facts(base, vt)
        esz = xa_air_r3lp_elem_sz(fs, str(xa_air_v_op_arg1(nth(0, as_))))
        d = xa_air_v_op_arg1(nth(2, as_))
        return (
            (
                (
                    (
                        lambda k:
                            al_or(
                                xa_air_r3lp_const_in_base_p(base, k, vt),
                                lambda: al_bool((xa_air_r3lp_pair_key(base, ("i:" + str(k))) in nn_m))
                            )
                    )(al_div(al_wrap((d - 11)), esz))
                    if al_num_eq(al_wrap((d - 11)), al_wrap((al_div(al_wrap((d - 11)), esz) * esz)))
                    else None
                )
                if (d >= 11)
                else None
            )
            if (esz > 0)
            else None
        )
    elif (al_equal(op, "l.storex") and
        (xa_list_len(as_) >= 5) and
        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
        al_eq(xa_air_v_op_tag(nth(3, as_)), sym("imm-i")) and
        al_eq(xa_air_v_op_tag(nth(4, as_)), sym("imm-i")) and
        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(4, as_))))):
        base = xa_air_v_op_arg1(nth(1, as_))
        fs = xa_air_v_val_facts(base, vt)
        esz = xa_air_r3lp_elem_sz(fs, str(xa_air_v_op_arg1(nth(0, as_))))
        return (
            (
                (
                    xa_air_r3lp_idx_safe_p(base, nth(2, as_), vt, nn_m)
                    if al_equal(xa_air_v_op_arg1(nth(4, as_)), 11)
                    else None
                )
                if al_equal(xa_air_v_op_arg1(nth(3, as_)), esz)
                else None
            )
            if (esz > 0)
            else None
        )
    else:
        return None

# local
def xa_air_r3lp_insts_len_safe_p(iv: list[Any], i: int, n: int, lp_m, vt, nn_m):
    if (i >= n):
        return True
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        if (al_equal(op, "call") or al_equal(op, "call.u")):
            if ((xa_list_len(as_) >= 2) and
                al_eq(xa_air_v_op_tag(head(as_)), sym("imm-sym")) and
                (str(xa_air_v_op_arg1(head(as_))) in lp_m)):
                return xa_air_r3lp_insts_len_safe_p(iv, al_wrap((i + 1)), n, lp_m, vt, nn_m)
            else:
                return None
        elif (al_equal(op, "call.rt") and
            pairp(as_) and
            al_eq(xa_air_v_op_tag(head(as_)), sym("imm-sym")) and
            al_truthy(xa_be_x64_noreturn_rt_p(str(xa_air_v_op_arg1(head(as_)))))):
            return xa_air_r3lp_insts_len_safe_p(iv, al_wrap((i + 1)), n, lp_m, vt, nn_m)
        elif al_truthy(xa_air_r3lp_hdr_safe_op_p(op, as_, vt, nn_m)):
            return xa_air_r3lp_insts_len_safe_p(iv, al_wrap((i + 1)), n, lp_m, vt, nn_m)
        else:
            return None

# Extract `(base . idx-key)` from a `br` condition `(l.ult idx len_base)` where `len_base = (l.load i64 base 3)`.
# local
def xa_air_r3lp_br_ult_pair(c_op, def_m, vt):
    if (not al_eq(xa_air_v_op_tag(c_op), sym("var"))):
        return None
    else:
        ci = def_m.get(xa_air_v_op_arg1(c_op))
        cas = (
            xa_air_inst_args(ci)
            if ((not (ci is None)) and al_equal(str(xa_air_inst_op(ci)), "l.ult"))
            else None
        )
        base = (xa_air_r3lp_len_base(nth(1, cas), def_m, vt) if al_num_eq(xa_list_len(cas), 2) else None)
        if (base is None):
            return None
        else:
            a0 = nth(0, cas)
            if al_eq(xa_air_v_op_tag(a0), sym("var")):
                return cons(base, ("v:" + xa_air_v_op_arg1(a0)))
            elif (al_eq(xa_air_v_op_tag(a0), sym("imm-i")) and
                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(a0))) and
                (xa_air_v_op_arg1(a0) >= 0)):
                return cons(base, ("i:" + str(xa_air_v_op_arg1(a0))))
            else:
                return None

# Propagate base-tied `(base, idx)` in-bounds facts down dominator tree (single-pred true branch of `l.ult idx len(base)`).
# local
def xa_air_r3lp_nn_edge(p: int, k: int, blks: list[Any], pc, def_m, vt, nn_m):
    pblk = al_vec_ref(blks, p)
    tm = xa_air_blk_term(pblk)
    knm = str(xa_air_blk_name(al_vec_ref(blks, k)))
    if ((tm is None) or (not al_equal(str(xa_air_term_op(tm)), "br")) or (not al_equal(pc.get(k), 1))):
        return nn_m
    else:
        tas = xa_air_term_args(tm)
        is_t = (
            al_bool((xa_list_len(tas) >= 3)) and
            (
                al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) and
                (
                    al_equal(str(xa_air_v_op_arg1(nth(1, tas))), knm) and
                    (
                        al_bool((not al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref")))) or
                        al_bool((not al_equal(str(xa_air_v_op_arg1(nth(2, tas))), knm)))
                    )
                )
            )
        )
        pr = (xa_air_r3lp_br_ult_pair(nth(0, tas), def_m, vt) if al_truthy(is_t) else None)
        if (pr is None):
            return nn_m
        else:
            return map_put(nn_m, xa_air_r3lp_pair_key(head(pr), tail(pr)), True)

# Also mark `(base, pn)` in `nn-m` when ALL incoming edges to `k` pass an index proven in `[0, len(base))` on that edge!
# local
def xa_air_r3lp_nn_param_base(blks: list[Any], b: int, nb: int, knm, pi: int, def_m, vt, nn_m, cand_b):
    if (b >= nb):
        return cand_b
    else:
        tm = xa_air_blk_term(al_vec_ref(blks, b))
        if (tm is None):
            return xa_air_r3lp_nn_param_base(blks, al_wrap((b + 1)), nb, knm, pi, def_m, vt, nn_m, cand_b)
        else:
            top = str(xa_air_term_op(tm))
            tas = xa_air_term_args(tm)
            bpr = (
                xa_air_r3lp_br_ult_pair(nth(0, tas), def_m, vt)
                if (al_equal(top, "br") and (xa_list_len(tas) >= 3))
                else None
            )
            nb1 = xa_air_r3lp_nn_targs(tas, knm, pi, bpr, True, vt, nn_m, cand_b)
            if al_eq(nb1, sym("bad")):
                return sym("bad")
            else:
                return xa_air_r3lp_nn_param_base(blks, al_wrap((b + 1)), nb, knm, pi, def_m, vt, nn_m, nb1)

# local
def xa_air_r3lp_nn_targs(tas, knm, pi: int, bpr, first_br_p, vt, nn_m, cand_b):
    if (tas is None):
        return cand_b
    else:
        o = head(tas)
        tg = xa_air_v_op_tag(o)
        if (al_eq(tg, sym("blk-ref")) and al_equal(str(xa_air_v_op_arg1(o)), knm)):
            as_ = nth(2, o)
            a = (nth(pi, as_) if (pi < xa_list_len(as_)) else None)
            eb = (sym("bad") if (a is None) else (head(bpr) if (al_truthy(first_br_p) and
                (not (bpr is None)) and
                al_eq(xa_air_v_op_tag(a), sym("var")) and
                al_equal(("v:" + xa_air_v_op_arg1(a)), tail(bpr))) else (cand_b if ((not (cand_b is None)) and al_truthy(xa_air_r3lp_idx_safe_p(cand_b, a, vt, nn_m))) else sym("bad"))))
            if al_eq(eb, sym("bad")):
                return sym("bad")
            elif ((not (cand_b is None)) and (not al_equal(cand_b, eb))):
                return sym("bad")
            else:
                return xa_air_r3lp_nn_targs(tail(tas), knm, pi, bpr, None, vt, nn_m, eb)
        elif al_eq(tg, sym("sw-arm")):
            return xa_air_r3lp_nn_targs(cons(nth(2, o), tail(tas)), knm, pi, None, None, vt, nn_m, cand_b)
        else:
            return xa_air_r3lp_nn_targs(tail(tas), knm, pi, bpr, (None if al_eq(tg, sym("blk-ref")) else first_br_p), vt, nn_m, cand_b)

# local
def xa_air_r3lp_nn_add_ps(ps, pi: int, blks: list[Any], nb: int, knm, def_m, vt, nn_m):
    if (ps is None):
        return nn_m
    else:
        p = head(ps)
        pn = xa_air_v_param_name(p)
        base = (
            xa_air_r3lp_nn_param_base(blks, 0, nb, knm, pi, def_m, vt, nn_m, None)
            if al_equal(str(xa_air_v_param_type(p)), "i64")
            else sym("bad")
        )
        ok = (stringp(base) and al_bool((al_len(base) > 0)))
        return xa_air_r3lp_nn_add_ps(tail(ps), al_wrap((pi + 1)), blks, nb, knm, def_m, vt, (map_put(nn_m, xa_air_r3lp_pair_key(base, ("v:" + pn)), True) if al_truthy(ok) else nn_m))

# local
def xa_air_r3lp_hdr_dfs(wl, blks: list[Any], nb: int, kids, pc, def_m, lp_m, vt):
    if (wl is None):
        return True
    else:
        e = head(wl)
        b = head(e)
        nn0 = tail(e)
        blk = al_vec_ref(blks, b)
        nn1 = (
            xa_air_r3lp_nn_add_ps(xa_air_blk_params(blk), 0, blks, nb, str(xa_air_blk_name(blk)), def_m, vt, nn0)
            if (b > 0)
            else nn0
        )
        iv = xa_air_blk_insts(blk)
        if (not al_truthy(xa_air_r3lp_insts_len_safe_p(iv, 0, al_len(iv), lp_m, vt, nn1))):
            return None
        else:
            return xa_air_r3lp_hdr_dfs(xa_air_r3lp_hdr_push(kids.get(b), b, blks, pc, def_m, vt, nn1, tail(wl)), blks, nb, kids, pc, def_m, lp_m, vt)

# local
def xa_air_r3lp_hdr_push(ks, p: int, blks: list[Any], pc, def_m, vt, nn_m, wl):
    if (ks is None):
        return wl
    else:
        k = head(ks)
        nn1 = xa_air_r3lp_nn_edge(p, k, blks, pc, def_m, vt, nn_m)
        return xa_air_r3lp_hdr_push(tail(ks), p, blks, pc, def_m, vt, nn_m, cons(cons(k, nn1), wl))

# Verify every reachable block in `blks` (and zero unreachable blocks) obeys `xa-air-r3lp-insts-len-safe-p`.
# local
def xa_air_r3lp_fn_hdr_safe_p(fn, blks: list[Any], nb: int, lp_m):
    bi = xa_air_fn_blkidx(fn)
    vt = xa_air_fn_valtbl(fn)
    pri = xa_air_opt_blks_pri(blks, bi)
    rpo = nth(1, pri)
    idom = nth(2, pri)
    if (not al_num_eq(xa_list_len(rpo), nb)):
        return None
    else:
        pc = xa_air_opt_l_dp_pred_counts(blks, 0, nb, bi, {})
        kids = xa_air_r3ic_build_kids(1, nb, idom, {})
        def_m = nth(0, xa_air_r1_scan_blks(blks, 0, nb, {}, {}, {}, {}))
        return xa_air_r3lp_hdr_dfs([cons(0, {})], blks, nb, kids, pc, def_m, lp_m, vt)

# Seed `eqm` with `p0nm` + dsts of direct calls to `lp-m` functions whose arg 0 is in `eqm`, plus phis of `eqm`.
# local
def xa_air_r3lp_eq_calls(blks: list[Any], b: int, nb: int, lp_m, eqm, chg):
    if (b >= nb):
        return cons(eqm, chg)
    else:
        r = xa_air_r3lp_eq_cis(xa_air_blk_insts(al_vec_ref(blks, b)), 0, al_len(xa_air_blk_insts(al_vec_ref(blks, b))), lp_m, eqm, chg)
        return xa_air_r3lp_eq_calls(blks, al_wrap((b + 1)), nb, lp_m, head(r), tail(r))

# local
def xa_air_r3lp_eq_cis(iv: list[Any], i: int, n: int, lp_m, eqm, chg):
    if (i >= n):
        return cons(eqm, chg)
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        dnm = (
            xa_air_v_param_name(head(ds))
            if ((al_equal(op, "call") or al_equal(op, "call.u")) and
                pairp(ds) and
                (tail(ds) is None) and
                (xa_list_len(as_) >= 2) and
                al_eq(xa_air_v_op_tag(head(as_)), sym("imm-sym")) and
                (str(xa_air_v_op_arg1(head(as_))) in lp_m) and
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
                (xa_air_v_op_arg1(nth(1, as_)) in eqm))
            else None
        )
        if ((dnm is None) or (dnm in eqm)):
            return xa_air_r3lp_eq_cis(iv, al_wrap((i + 1)), n, lp_m, eqm, chg)
        else:
            return xa_air_r3lp_eq_cis(iv, al_wrap((i + 1)), n, lp_m, map_put(eqm, dnm, True), True)

# local
def xa_air_r3lp_eq_fix(blks, nb: int, lp_m, ks, pm, eqm, rem: int):
    if (rem <= 0):
        return eqm
    else:
        r1 = xa_air_r3lp_eq_calls(blks, 0, nb, lp_m, eqm, None)
        r2 = xa_air_r3lp_eq_step(ks, pm, head(r1), tail(r1))
        if al_truthy(tail(r2)):
            return xa_air_r3lp_eq_fix(blks, nb, lp_m, ks, pm, head(r2), al_wrap((rem - 1)))
        else:
            return head(r2)

# True when every `ret` returns a value in `eqm` and every `tailcall` targets `self-nm` or a callee in `lp-m` with arg 0 in `eqm`.
# local
def xa_air_r3lp_blks_ret0_p(blocks: list[Any], b: int, nb: int, self_nm, lp_m, eqm):
    if (b >= nb):
        return True
    else:
        blk = al_vec_ref(blocks, b)
        tm = xa_air_blk_term(blk)
        top = ("" if (tm is None) else str(xa_air_term_op(tm)))
        if al_equal(top, "ret"):
            as_ = xa_air_term_args(tm)
            if (pairp(as_) and
                (tail(as_) is None) and
                al_eq(xa_air_v_op_tag(head(as_)), sym("var")) and
                (xa_air_v_op_arg1(head(as_)) in eqm)):
                return xa_air_r3lp_blks_ret0_p(blocks, al_wrap((b + 1)), nb, self_nm, lp_m, eqm)
            else:
                return None
        elif (al_equal(top, "tailcall") or al_equal(top, "tailcall.u")):
            as_ = xa_air_term_args(tm)
            if ((xa_list_len(as_) >= 2) and
                al_eq(xa_air_v_op_tag(head(as_)), sym("imm-sym")) and
                al_truthy((
                    lambda cnm:
                        (al_equal(cnm, self_nm) or al_bool((cnm in lp_m)))
                )(str(xa_air_v_op_arg1(head(as_))))) and
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
                (xa_air_v_op_arg1(nth(1, as_)) in eqm)):
                return xa_air_r3lp_blks_ret0_p(blocks, al_wrap((b + 1)), nb, self_nm, lp_m, eqm)
            else:
                return None
        elif (al_equal(top, "tailcall.ind") or al_equal(top, "tailcall.rt")):
            return None
        else:
            return xa_air_r3lp_blks_ret0_p(blocks, al_wrap((b + 1)), nb, self_nm, lp_m, eqm)

# local
def xa_air_r3lp_collect_step(fns, ptw_m, bad_m, lp_m, chg):
    if (fns is None):
        return cons(lp_m, chg)
    else:
        fn = head(fns)
        nm = xa_air_fn_name(fn)
        at = xa_air_fn_attrs(fn)
        blks = xa_air_fn_blocks(fn)
        nb = al_len(blks)
        ps0 = (xa_air_blk_params(blks[0]) if (nb >= 1) else None)
        p0nm = (xa_air_v_param_name(head(ps0)) if pairp(ps0) else None)
        vis_ok = (
            (
                (
                    True
                    if (nm in ptw_m)
                    else al_or(xa_air_v_has_attr_p(at, "mod-local"), lambda: xa_air_v_has_attr_p(at, "closed-world"))
                )
                if (not al_truthy(xa_air_v_has_attr_p(at, "ffi-export")))
                else None
            )
            if (not (nm in bad_m))
            else None
        )
        ok0 = (
            (
                (
                    (xa_air_r3lp_fn_hdr_safe_p(fn, blks, nb, lp_m) if (not (p0nm is None)) else None)
                    if al_num_eq(xa_list_len(xa_air_fn_rets(fn)), 1)
                    else None
                )
                if (not (nm in lp_m))
                else None
            )
            if al_truthy(vis_ok)
            else None
        )
        pm = (xa_air_r3lp_scan_blks(blks, 0, nb, xa_air_fn_blkidx(fn), {}) if al_truthy(ok0) else None)
        eqm = (
            xa_air_r3lp_eq_fix(blks, nb, lp_m, map_keys(pm), pm, map_put({}, p0nm, True), 8)
            if al_truthy(ok0)
            else None
        )
        p0_eds = (pm.get(p0nm) if al_truthy(ok0) else None)
        b0_ok = (
            True
            if (p0_eds is None)
            else (xa_air_r3lp_in_eq_p(p0_eds, eqm, p0nm) if (not al_eq(p0_eds, sym("bad"))) else None)
        )
        ok = (
            (xa_air_r3lp_blks_ret0_p(blks, 0, nb, nm, lp_m, eqm) if al_truthy(b0_ok) else None)
            if al_truthy(ok0)
            else None
        )
        return xa_air_r3lp_collect_step(tail(fns), ptw_m, bad_m, (map_put(lp_m, nm, True) if al_truthy(ok) else lp_m), (chg if al_truthy(chg) else ok))

# local
def xa_air_r3lp_collect(fns, ptw_m, bad_m, lp_m, rem: int):
    if (rem <= 0):
        return lp_m
    else:
        r = xa_air_r3lp_collect_step(fns, ptw_m, bad_m, lp_m, None)
        if al_truthy(tail(r)):
            return xa_air_r3lp_collect(fns, ptw_m, bad_m, head(r), al_wrap((rem - 1)))
        else:
            return head(r)

# local
def xa_air_r3lp_len_fact(fs):
    if (fs is None):
        return None
    elif (pairp(head(fs)) and al_equal(str(head(head(fs))), "len-is")):
        return head(fs)
    else:
        return xa_air_r3lp_len_fact(tail(fs))

# local
def xa_air_r3lp_add_facts(vs, fs):
    if (vs is None):
        return fs
    else:
        v = head(vs)
        vfs = xa_air_v_param_facts(v)
        lf = (xa_air_r3lp_len_fact(vfs) if al_truthy(xa_air_dp_vec_kind_p(vfs)) else None)
        return xa_air_r3lp_add_facts(tail(vs), (fs if (lf is None) else map_put(fs, xa_air_v_param_name(v), lf)))

# local
def xa_air_r3lp_init_blks(blks: list[Any], b: int, nb: int, acc):
    if (b >= nb):
        return acc
    else:
        blk = al_vec_ref(blks, b)
        a1 = xa_air_r3lp_add_facts(xa_air_blk_params(blk), acc)
        return xa_air_r3lp_init_blks(blks, al_wrap((b + 1)), nb, xa_air_r3lp_init_is(xa_air_blk_insts(blk), 0, al_len(xa_air_blk_insts(blk)), a1))

# local
def xa_air_r3lp_init_is(iv: list[Any], i: int, n: int, acc):
    if (i >= n):
        return acc
    else:
        ins = al_vec_ref(iv, i)
        ds = xa_air_inst_dsts(ins)
        ifs = xa_air_inst_facts(ins)
        lf = (xa_air_r3lp_len_fact(ifs) if al_truthy(xa_air_dp_vec_kind_p(ifs)) else None)
        return xa_air_r3lp_init_is(iv, al_wrap((i + 1)), n, (
            map_put(acc, xa_air_v_param_name(head(ds)), lf)
            if (pairp(ds) and (tail(ds) is None) and (not (lf is None)))
            else acc
        ))

# local
def xa_air_r3lp_edge_len(vs, lmap, pn, cur):
    if (vs is None):
        return cur
    elif al_equal(head(vs), pn):
        return xa_air_r3lp_edge_len(tail(vs), lmap, pn, cur)
    else:
        lf = lmap.get(head(vs))
        if (lf is None):
            return None
        elif (cur is None):
            return xa_air_r3lp_edge_len(tail(vs), lmap, pn, lf)
        elif al_equal(cur, lf):
            return xa_air_r3lp_edge_len(tail(vs), lmap, pn, cur)
        else:
            return None

# local
def xa_air_r3lp_prop_calls(blks: list[Any], b: int, nb: int, lp_m, lmap, chg):
    if (b >= nb):
        return cons(lmap, chg)
    else:
        r = xa_air_r3lp_prop_cis(xa_air_blk_insts(al_vec_ref(blks, b)), 0, al_len(xa_air_blk_insts(al_vec_ref(blks, b))), lp_m, lmap, chg)
        return xa_air_r3lp_prop_calls(blks, al_wrap((b + 1)), nb, lp_m, head(r), tail(r))

# local
def xa_air_r3lp_prop_cis(iv: list[Any], i: int, n: int, lp_m, lmap, chg):
    if (i >= n):
        return cons(lmap, chg)
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        dnm = (
            xa_air_v_param_name(head(ds))
            if ((al_equal(op, "call") or al_equal(op, "call.u")) and
                pairp(ds) and
                (tail(ds) is None) and
                (xa_list_len(as_) >= 2) and
                al_eq(xa_air_v_op_tag(head(as_)), sym("imm-sym")) and
                (str(xa_air_v_op_arg1(head(as_))) in lp_m) and
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")))
            else None
        )
        lf = (
            lmap.get(xa_air_v_op_arg1(nth(1, as_)))
            if ((not (dnm is None)) and (not (dnm in lmap)))
            else None
        )
        if (lf is None):
            return xa_air_r3lp_prop_cis(iv, al_wrap((i + 1)), n, lp_m, lmap, chg)
        else:
            return xa_air_r3lp_prop_cis(iv, al_wrap((i + 1)), n, lp_m, map_put(lmap, dnm, lf), True)

# local
def xa_air_r3lp_prop_ps(ks, pm, lmap, chg):
    if (ks is None):
        return cons(lmap, chg)
    else:
        k = head(ks)
        vs = pm.get(k)
        if ((k in lmap) or al_eq(vs, sym("bad")) or (vs is None)):
            return xa_air_r3lp_prop_ps(tail(ks), pm, lmap, chg)
        else:
            lf = xa_air_r3lp_edge_len(vs, lmap, k, None)
            if (lf is None):
                return xa_air_r3lp_prop_ps(tail(ks), pm, lmap, chg)
            else:
                return xa_air_r3lp_prop_ps(tail(ks), pm, map_put(lmap, k, lf), True)

# local
def xa_air_r3lp_fix(blks, nb: int, lp_m, pm, ks, lmap, rem: int):
    if (rem <= 0):
        return lmap
    else:
        r1 = xa_air_r3lp_prop_calls(blks, 0, nb, lp_m, lmap, None)
        r2 = xa_air_r3lp_prop_ps(ks, pm, head(r1), tail(r1))
        if al_truthy(tail(r2)):
            return xa_air_r3lp_fix(blks, nb, lp_m, pm, ks, head(r2), al_wrap((rem - 1)))
        else:
            return head(r2)

# local
def xa_air_r3lp_rw_ps(ps, lmap, acc, chg):
    if (ps is None):
        return cons((reverse(acc) if al_truthy(chg) else ps), chg)
    else:
        p = head(ps)
        pn = xa_air_v_param_name(p)
        lf = lmap.get(pn)
        if ((lf is None) or (not (xa_air_r3lp_len_fact(xa_air_v_param_facts(p)) is None))):
            return xa_air_r3lp_rw_ps(tail(ps), lmap, cons(p, acc), chg)
        else:
            return xa_air_r3lp_rw_ps(tail(ps), lmap, cons([pn, xa_air_v_param_type(p), cons(lf, xa_air_v_param_facts(p))], acc), True)

# local
def xa_air_r3lp_rw_is(iv: list[Any], i: int, n: int, lmap, acc, chg):
    if (i >= n):
        return cons((xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else iv), chg)
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        is_ll = (
            al_equal(op, "l.load") and
            (
                pairp(ds) and
                (
                    al_bool((tail(ds) is None)) and
                    (
                        al_bool(al_num_eq(xa_list_len(as_), 3)) and
                        (
                            al_bool((xa_air_inst_attrs(ins) is None)) and
                            (
                                al_bool((xa_air_inst_facts(ins) is None)) and
                                (
                                    al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
                                    (
                                        al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i64") and
                                        (
                                            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
                                            (
                                                al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) and
                                                al_equal(xa_air_v_op_arg1(nth(2, as_)), 3)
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
        llf = (lmap.get(xa_air_v_op_arg1(nth(1, as_))) if al_truthy(is_ll) else None)
        llk = (
            head(tail(llf))
            if (pairp(llf) and pairp(tail(llf)) and al_truthy(xa_air_s3_fixnum_p(head(tail(llf)))))
            else None
        )
        if (not (llk is None)):
            return xa_air_r3lp_rw_is(iv, al_wrap((i + 1)), n, lmap, cons(
                xa_air_mk_inst(
                    ds,
                    "l.add",
                    [[sym("imm-i"), llk], [sym("imm-i"), 0]],
                    None,
                    xa_air_inst_src(ins),
                    None
                ),
                acc
            ), True)
        else:
            dnm = (
                xa_air_v_param_name(head(ds))
                if (pairp(ds) and (tail(ds) is None) and (xa_air_r3lp_len_fact(xa_air_inst_facts(ins)) is None))
                else None
            )
            lf = (None if (dnm is None) else lmap.get(dnm))
            if (lf is None):
                return xa_air_r3lp_rw_is(iv, al_wrap((i + 1)), n, lmap, cons(ins, acc), chg)
            else:
                return xa_air_r3lp_rw_is(iv, al_wrap((i + 1)), n, lmap, cons(
                    xa_air_mk_inst(
                        ds,
                        xa_air_inst_op(ins),
                        as_,
                        cons(lf, xa_air_inst_facts(ins)),
                        xa_air_inst_src(ins),
                        xa_air_inst_attrs(ins)
                    ),
                    acc
                ), True)

# local
def xa_air_r3lp_rw_fn(fn, lp_m):
    if (not al_truthy(xa_air_opt_loop_enabled_p(fn))):
        return fn
    else:
        blks = xa_air_fn_blocks(fn)
        nb = al_len(blks)
        l0 = xa_air_r3lp_init_blks(blks, 0, nb, {})
        if (al_num_eq(al_len(l0), 0) or (not al_truthy(xa_air_r3lp_fn_hdr_safe_p(fn, blks, nb, lp_m)))):
            return fn
        else:
            pm = xa_air_r3lp_scan_blks(blks, 0, nb, xa_air_fn_blkidx(fn), {})
            l1 = xa_air_r3lp_fix(blks, nb, lp_m, pm, map_keys(pm), l0, 8)
            r = xa_air_r3lp_rw_blks(blks, 0, nb, l1, None, None)
            if al_truthy(tail(r)):
                return xa_air_opt_l_fn_post_ro(xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn, head(r))), None)
            else:
                return fn

# local
def xa_air_r3lp_rw_blks(blks: list[Any], b: int, nb: int, lmap, acc, chg):
    if (b >= nb):
        return cons(xa_air_list_to_vec(reverse(acc)), chg)
    else:
        blk = al_vec_ref(blks, b)
        rp = xa_air_r3lp_rw_ps(xa_air_blk_params(blk), lmap, None, None)
        ri = xa_air_r3lp_rw_is(xa_air_blk_insts(blk), 0, al_len(xa_air_blk_insts(blk)), lmap, None, None)
        c1 = al_or(tail(rp), lambda: tail(ri))
        nbk = (
            xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                (head(rp) if al_truthy(tail(rp)) else xa_air_blk_params(blk)),
                head(ri),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
            if al_truthy(c1)
            else blk
        )
        return xa_air_r3lp_rw_blks(blks, al_wrap((b + 1)), nb, lmap, cons(nbk, acc), (chg if al_truthy(chg) else c1))

# local
def xa_air_r3lp_mark_syms(ops, bad_m):
    if (ops is None):
        return bad_m
    else:
        o = head(ops)
        tg = xa_air_v_op_tag(o)
        if al_eq(tg, sym("imm-sym")):
            return xa_air_r3lp_mark_syms(tail(ops), map_put(bad_m, str(xa_air_v_op_arg1(o)), True))
        elif al_eq(tg, sym("blk-ref")):
            return xa_air_r3lp_mark_syms(xa_append_fast(nth(2, o), tail(ops)), bad_m)
        elif al_eq(tg, sym("sw-arm")):
            return xa_air_r3lp_mark_syms(cons(nth(2, o), tail(ops)), bad_m)
        else:
            return xa_air_r3lp_mark_syms(tail(ops), bad_m)

# local
def xa_air_r3lp_call_len_add(cnm, as_, self_nm, p0nm, vt, cs_m):
    if ((as_ is None) or (not al_eq(xa_air_v_op_tag(head(as_)), sym("var")))):
        return map_put(cs_m, cnm, sym("bad"))
    else:
        anm = xa_air_v_op_arg1(head(as_))
        if (al_equal(cnm, self_nm) and al_equal(anm, p0nm)):
            return cs_m
        else:
            lf = xa_air_r3lp_len_fact(xa_air_v_val_facts(anm, vt))
            cur = cs_m.get(cnm)
            if (lf is None):
                return map_put(cs_m, cnm, sym("bad"))
            elif al_eq(cur, sym("bad")):
                return cs_m
            elif (cur is None):
                return map_put(cs_m, cnm, lf)
            elif al_equal(cur, lf):
                return cs_m
            else:
                return map_put(cs_m, cnm, sym("bad"))

# local
def xa_air_r3lp_scan_c_is(iv: list[Any], i: int, n: int, self_nm, p0nm, vt, cs_m, bad_m):
    if (i >= n):
        return cons(cs_m, bad_m)
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        is_c = (
            (al_equal(op, "call") or al_equal(op, "call.u")) and
            (pairp(as_) and al_eq(xa_air_v_op_tag(head(as_)), sym("imm-sym")))
        )
        cs1 = (
            xa_air_r3lp_call_len_add(str(xa_air_v_op_arg1(head(as_))), tail(as_), self_nm, p0nm, vt, cs_m)
            if al_truthy(is_c)
            else cs_m
        )
        bm1 = xa_air_r3lp_mark_syms((tail(as_) if al_truthy(is_c) else as_), bad_m)
        return xa_air_r3lp_scan_c_is(iv, al_wrap((i + 1)), n, self_nm, p0nm, vt, cs1, bm1)

# local
def xa_air_r3lp_scan_c_blks(blks: list[Any], b: int, nb: int, self_nm, p0nm, vt, cs_m, bad_m):
    if (b >= nb):
        return cons(cs_m, bad_m)
    else:
        blk = al_vec_ref(blks, b)
        r = xa_air_r3lp_scan_c_is(xa_air_blk_insts(blk), 0, al_len(xa_air_blk_insts(blk)), self_nm, p0nm, vt, cs_m, bad_m)
        tm = xa_air_blk_term(blk)
        top = ("" if (tm is None) else str(xa_air_term_op(tm)))
        tas = (None if (tm is None) else xa_air_term_args(tm))
        is_tc = (
            (al_equal(top, "tailcall") or al_equal(top, "tailcall.u")) and
            (pairp(tas) and al_eq(xa_air_v_op_tag(head(tas)), sym("imm-sym")))
        )
        cs1 = (
            xa_air_r3lp_call_len_add(str(xa_air_v_op_arg1(head(tas))), tail(tas), self_nm, p0nm, vt, head(r))
            if al_truthy(is_tc)
            else head(r)
        )
        bm1 = xa_air_r3lp_mark_syms((tail(tas) if al_truthy(is_tc) else tas), tail(r))
        return xa_air_r3lp_scan_c_blks(blks, al_wrap((b + 1)), nb, self_nm, p0nm, vt, cs1, bm1)

# local
def xa_air_r3lp_scan_c_fns(fns, cs_m, bad_m):
    if (fns is None):
        return cons(cs_m, bad_m)
    else:
        fn = head(fns)
        blks = xa_air_fn_blocks(fn)
        nb = al_len(blks)
        ps0 = (xa_air_blk_params(blks[0]) if (nb >= 1) else None)
        p0nm = (xa_air_v_param_name(head(ps0)) if pairp(ps0) else "")
        r = xa_air_r3lp_scan_c_blks(blks, 0, nb, xa_air_fn_name(fn), p0nm, xa_air_fn_valtbl(fn), cs_m, bad_m)
        return xa_air_r3lp_scan_c_fns(tail(fns), head(r), tail(r))

# Verify every internal back-edge targeting `b0` passes a value proven equivalent in length to `p0nm` (in `eqm`).
# local
def xa_air_r3lp_b0_in_ok_p(fn, blks: list[Any], nb: int, bi, b0nm, p0nm, lp_m):
    eds = xa_air_uiv_in_edges(blks, 0, nb, b0nm, 0, None)
    if (eds is None):
        return True
    elif (not al_truthy(xa_air_r3lp_fn_hdr_safe_p(fn, blks, nb, lp_m))):
        return None
    else:
        pm = xa_air_r3lp_scan_blks(blks, 0, nb, bi, {})
        eqm = xa_air_r3lp_eq_fix(blks, nb, lp_m, map_keys(pm), pm, map_put({}, p0nm, True), 8)
        return xa_air_r3lp_eds_in_eqm_p(eds, eqm)

# local
def xa_air_r3lp_eds_in_eqm_p(eds, eqm):
    if (eds is None):
        return True
    else:
        o = tail(head(eds))
        if (al_eq(xa_air_v_op_tag(o), sym("var")) and (xa_air_v_op_arg1(o) in eqm)):
            return xa_air_r3lp_eds_in_eqm_p(tail(eds), eqm)
        else:
            return None

# local
def xa_air_r3lp_add_p0_fns(fns, ptw_m, cs_m, bad_m, lp_m, acc, chg):
    if (fns is None):
        return cons((reverse(acc) if al_truthy(chg) else None), chg)
    else:
        fn = head(fns)
        nm = xa_air_fn_name(fn)
        at = xa_air_fn_attrs(fn)
        blks = xa_air_fn_blocks(fn)
        nb = al_len(blks)
        lf = cs_m.get(nm)
        ps0 = (xa_air_blk_params(blks[0]) if (nb >= 1) else None)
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
                                                    xa_air_r3lp_b0_in_ok_p(fn, blks, nb, xa_air_fn_blkidx(fn), str(xa_air_blk_name(blks[0])), xa_air_v_param_name(head(ps0)), lp_m)
                                                    if (xa_air_r3lp_len_fact(xa_air_v_param_facts(head(ps0))) is None)
                                                    else None
                                                )
                                                if al_truthy(xa_air_dp_vec_kind_p(xa_air_v_param_facts(head(ps0))))
                                                else None
                                            )
                                            if (not al_truthy(xa_air_v_has_attr_p(at, "wproof-body")))
                                            else None
                                        )
                                        if (not al_truthy(xa_air_v_has_attr_p(at, "ffi-export")))
                                        else None
                                    )
                                    if (not al_truthy(xa_air_v_has_attr_p(at, "entry")))
                                    else None
                                )
                                if pairp(ps0)
                                else None
                            )
                            if al_truthy(xa_air_opt_loop_enabled_p(fn))
                            else None
                        )
                        if al_truthy((
                            True
                            if (nm in ptw_m)
                            else al_or(xa_air_v_has_attr_p(at, "mod-local"), lambda: xa_air_v_has_attr_p(at, "closed-world"))
                        ))
                        else None
                    )
                    if (not (nm in bad_m))
                    else None
                )
                if (not al_eq(lf, sym("bad")))
                else None
            )
            if (not (lf is None))
            else None
        )
        if (not al_truthy(ok)):
            return xa_air_r3lp_add_p0_fns(tail(fns), ptw_m, cs_m, bad_m, lp_m, cons(fn, acc), chg)
        else:
            b0 = blks[0]
            p0 = head(ps0)
            np0 = [xa_air_v_param_name(p0), xa_air_v_param_type(p0), cons(lf, xa_air_v_param_facts(p0))]
            nps0 = cons(np0, tail(ps0))
            nb0 = xa_air_mk_blk(
                0,
                xa_air_blk_name(b0),
                nps0,
                xa_air_blk_insts(b0),
                xa_air_blk_term(b0),
                xa_air_blk_attrs(b0)
            )
            nblks = xa_air_r2_apply_edits(blks, 0, nb, map_put({}, 0, nb0), None)
            fn1 = xa_air_mk_fn(
                nm,
                nps0,
                xa_air_fn_rets(fn),
                xa_air_fn_effects(fn),
                xa_air_fn_caps(fn),
                nblks,
                xa_air_fn_valtbl(fn),
                xa_air_fn_valord(fn),
                xa_air_fn_blkidx(fn),
                at
            )
            nfn = xa_air_opt_l_fn_post_ro(xa_air_opt_rebuild_fn(fn1, nblks), None)
            return xa_air_r3lp_add_p0_fns(tail(fns), ptw_m, cs_m, bad_m, lp_m, cons(nfn, acc), True)

# local
def xa_air_r3lp_rounds(fns, ptw_m, lp_m, rem: int):
    if (rem <= 0):
        return fns
    else:
        sc = xa_air_r3lp_scan_c_fns(fns, {}, {})
        r1 = xa_air_r3lp_add_p0_fns(fns, ptw_m, head(sc), tail(sc), lp_m, None, None)
        f1 = (head(r1) if al_truthy(tail(r1)) else fns)
        r2 = (cons(f1, None) if al_num_eq(al_len(lp_m), 0) else xa_air_r3lp_map_fns(f1, lp_m, None, None))
        if ((not al_truthy(tail(r1))) and (not al_truthy(tail(r2)))):
            return f1
        else:
            return xa_air_r3lp_rounds((head(r2) if al_truthy(tail(r2)) else f1), ptw_m, lp_m, al_wrap((rem - 1)))

def xa_air_opt_r3_prop_len_ret_fns(fns):
    ptw_m = xa_air_r3_ptw_twins_map(fns)
    bad0 = tail(xa_air_r3lp_scan_c_fns(fns, {}, {}))
    return xa_air_r3lp_rounds(fns, ptw_m, xa_air_r3lp_collect(fns, ptw_m, bad0, {}, 6), 6)

# local
def xa_air_r3lp_map_fns(fns, lp_m, acc, chg):
    if (fns is None):
        return cons((reverse(acc) if al_truthy(chg) else None), chg)
    else:
        f0 = head(fns)
        f1 = xa_air_r3lp_rw_fn(f0, lp_m)
        return xa_air_r3lp_map_fns(tail(fns), lp_m, cons(f1, acc), (chg if al_truthy(chg) else al_bool((not al_eq(f1, f0)))))

# R3-W5C: Intra-block & dominating redundant `l.storex` elimination: when `(l.storex (type i32) base idx 4 off v)`
# stores back the exact `i32` value already loaded from `(base, idx, 4, off)` with zero intervening aliasing writes,
# drop the no-op store (e.g. `Bounce` `x`-only bounce storing unchanged `yv` back to `b[idx+3]`).
# Uses injective length-prefixed keys `(len(base):base:len(idx):idx:off)` and stores `(list base idx off dnm)`.
# local
def xa_air_r3ds_key(base, idx, off: int):
    return (str(al_len(base)) + ":" + base + ":" + str(al_len(idx)) + ":" + idx + ":" + str(off))

# Retain ONLY entries with the EXACT same SSA `base` AND EXACT same SSA `idx` AND disjoint offset (`|e.off - off| >= 4`);
# ALL entries with any different SSA base, any different SSA index, or overlapping offset are conservatively dropped!
# local
def xa_air_r3ds_kill_base(lm, base, idx, off: int, same_idx_p):
    if (not al_truthy(same_idx_p)):
        return {}
    else:
        return xa_air_r3ds_kill_k(map_keys(lm), lm, base, idx, off, {})

# local
def xa_air_r3ds_kill_k(ks, lm, base, idx, off: int, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        e = lm.get(k)
        keep = (
            al_equal(nth(0, e), base) and
            (
                al_equal(nth(1, e), idx) and
                (al_bool((al_wrap((nth(2, e) - off)) >= 4)) or al_bool((al_wrap((off - nth(2, e))) >= 4)))
            )
        )
        return xa_air_r3ds_kill_k(tail(ks), lm, base, idx, off, (map_put(acc, k, e) if al_truthy(keep) else acc))

# local
def xa_air_r3ds_pure_op_p(op):
    return (
        al_equal(op, "l.load") or
        (
            al_equal(op, "l.loadx") or
            (
                al_equal(op, "l.val.bits") or
                (
                    al_equal(op, "l.fix.word") or
                    (
                        al_equal(op, "l.add") or
                        (
                            al_equal(op, "l.sub") or
                            (
                                al_equal(op, "l.mul") or
                                (
                                    al_equal(op, "l.sar") or
                                    (
                                        al_equal(op, "l.shl") or
                                        (
                                            al_equal(op, "l.sext") or
                                            (
                                                al_equal(op, "l.zext") or
                                                (
                                                    al_equal(op, "l.trunc") or
                                                    (
                                                        al_equal(op, "l.and") or
                                                        (
                                                            al_equal(op, "l.or") or
                                                            (
                                                                al_equal(op, "l.xor") or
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
                                                                                                    (al_equal(op, "l.uge") or (al_equal(op, "l.select") or al_equal(op, "h.const")))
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

# local
def xa_air_r3ds_scan_is(iv: list[Any], i: int, n: int, lm, sx_m, tr_m, acc, chg):
    if (i >= n):
        return cons((xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else iv), chg)
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        dnm = (xa_air_v_param_name(head(ds)) if (pairp(ds) and (tail(ds) is None)) else None)
        if (al_equal(op, "l.loadx") and
            (not (dnm is None)) and
            al_num_eq(xa_list_len(as_), 5) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
            al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i32") and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(3, as_)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(3, as_)), 4) and
            al_eq(xa_air_v_op_tag(nth(4, as_)), sym("imm-i")) and
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(4, as_))))):
            b = xa_air_v_op_arg1(nth(1, as_))
            idx = xa_air_v_op_arg1(nth(2, as_))
            off = xa_air_v_op_arg1(nth(4, as_))
            k = xa_air_r3ds_key(b, idx, off)
            return xa_air_r3ds_scan_is(iv, al_wrap((i + 1)), n, map_put(lm, k, [b, idx, off, dnm]), sx_m, tr_m, cons(ins, acc), chg)
        elif (al_equal(op, "l.sext") and
            (not (dnm is None)) and
            al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))):
            return xa_air_r3ds_scan_is(iv, al_wrap((i + 1)), n, lm, map_put(sx_m, dnm, xa_air_v_op_arg1(nth(1, as_))), tr_m, cons(ins, acc), chg)
        elif (al_equal(op, "l.trunc") and
            (not (dnm is None)) and
            al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
            al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i32") and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))):
            src = xa_air_v_op_arg1(nth(1, as_))
            orig = sx_m.get(src)
            return xa_air_r3ds_scan_is(iv, al_wrap((i + 1)), n, lm, sx_m, (tr_m if (orig is None) else map_put(tr_m, dnm, orig)), cons(ins, acc), chg)
        elif (al_equal(op, "l.storex") and
            al_num_eq(xa_list_len(as_), 6) and
            (xa_air_inst_attrs(ins) is None) and
            (xa_air_inst_facts(ins) is None) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
            al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i32") and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(3, as_)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(3, as_)), 4) and
            al_eq(xa_air_v_op_tag(nth(4, as_)), sym("imm-i")) and
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(4, as_)))) and
            al_eq(xa_air_v_op_tag(nth(5, as_)), sym("var"))):
            b = xa_air_v_op_arg1(nth(1, as_))
            idx = xa_air_v_op_arg1(nth(2, as_))
            off = xa_air_v_op_arg1(nth(4, as_))
            v = xa_air_v_op_arg1(nth(5, as_))
            orig = (lambda t0: (v if (t0 is None) else t0))(tr_m.get(v))
            e = lm.get(xa_air_r3ds_key(b, idx, off))
            if ((not (e is None)) and al_equal(nth(3, e), orig)):
                return xa_air_r3ds_scan_is(iv, al_wrap((i + 1)), n, lm, sx_m, tr_m, acc, True)
            else:
                return xa_air_r3ds_scan_is(iv, al_wrap((i + 1)), n, xa_air_r3ds_kill_base(lm, b, idx, off, True), sx_m, tr_m, cons(ins, acc), chg)
        elif al_truthy(xa_air_r3ds_pure_op_p(op)):
            return xa_air_r3ds_scan_is(iv, al_wrap((i + 1)), n, lm, sx_m, tr_m, cons(ins, acc), chg)
        else:
            return xa_air_r3ds_scan_is(iv, al_wrap((i + 1)), n, {}, sx_m, tr_m, cons(ins, acc), chg)

# local
def xa_air_r3ds_dom_chain(b: int, idom, pred_cnt, rem: int, acc):
    p = idom.get(b)
    if ((rem <= 0) or (p is None) or (p < 0) or al_num_eq(p, b)):
        return acc
    else:
        a1 = cons(p, acc)
        if al_equal(pred_cnt.get(p), 1):
            return xa_air_r3ds_dom_chain(p, idom, pred_cnt, al_wrap((rem - 1)), a1)
        else:
            return a1

# local
def xa_air_r3ds_dom_fold(ps, blks: list[Any], lm, sx_m, tr_m):
    if (ps is None):
        return [lm, sx_m, tr_m]
    else:
        piv = xa_air_blk_insts(al_vec_ref(blks, head(ps)))
        st = xa_air_r3ds_collect_blk(piv, 0, al_len(piv), lm, sx_m, tr_m)
        return xa_air_r3ds_dom_fold(tail(ps), blks, nth(0, st), nth(1, st), nth(2, st))

# local
def xa_air_r3ds_dom_in(blks: list[Any], b: int, idom, pred_cnt):
    return xa_air_r3ds_dom_fold(xa_air_r3ds_dom_chain(b, idom, pred_cnt, 4, None), blks, {}, {}, {})

# local
def xa_air_r3ds_collect_blk(iv: list[Any], i: int, n: int, lm, sx_m, tr_m):
    if (i >= n):
        return [lm, sx_m, tr_m]
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        dnm = (xa_air_v_param_name(head(ds)) if (pairp(ds) and (tail(ds) is None)) else None)
        if (al_equal(op, "l.loadx") and
            (not (dnm is None)) and
            al_num_eq(xa_list_len(as_), 5) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
            al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i32") and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(3, as_)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(3, as_)), 4) and
            al_eq(xa_air_v_op_tag(nth(4, as_)), sym("imm-i")) and
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(4, as_))))):
            b = xa_air_v_op_arg1(nth(1, as_))
            idx = xa_air_v_op_arg1(nth(2, as_))
            off = xa_air_v_op_arg1(nth(4, as_))
            k = xa_air_r3ds_key(b, idx, off)
            return xa_air_r3ds_collect_blk(iv, al_wrap((i + 1)), n, map_put(lm, k, [b, idx, off, dnm]), sx_m, tr_m)
        elif (al_equal(op, "l.sext") and
            (not (dnm is None)) and
            al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))):
            return xa_air_r3ds_collect_blk(iv, al_wrap((i + 1)), n, lm, map_put(sx_m, dnm, xa_air_v_op_arg1(nth(1, as_))), tr_m)
        elif al_truthy(xa_air_r3ds_pure_op_p(op)):
            return xa_air_r3ds_collect_blk(iv, al_wrap((i + 1)), n, lm, sx_m, tr_m)
        else:
            return xa_air_r3ds_collect_blk(iv, al_wrap((i + 1)), n, {}, sx_m, tr_m)

# local
def xa_air_r3ds_blks(blks: list[Any], b: int, nb: int, idom, pred_cnt, acc, chg):
    if (b >= nb):
        return cons((xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else blks), chg)
    else:
        blk = al_vec_ref(blks, b)
        iv = xa_air_blk_insts(blk)
        st = (
            xa_air_r3ds_dom_in(blks, b, idom, pred_cnt)
            if ((b > 0) and al_equal(pred_cnt.get(b), 1))
            else [{}, {}, {}]
        )
        r = xa_air_r3ds_scan_is(iv, 0, al_len(iv), nth(0, st), nth(1, st), nth(2, st), None, None)
        nbk = (
            xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                head(r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
            if al_truthy(tail(r))
            else blk
        )
        return xa_air_r3ds_blks(blks, al_wrap((b + 1)), nb, idom, pred_cnt, cons(nbk, acc), (chg if al_truthy(chg) else tail(r)))

def xa_air_opt_r3_dead_storex_fn(fn):
    blks = xa_air_fn_blocks(fn)
    nb = al_len(blks)
    if ((not al_truthy(xa_air_opt_loop_enabled_p(fn))) or
        (nb < 2) or
        (nb > 128) or
        al_truthy(xa_air_opt_has_handler_p(blks, 0, nb))):
        return fn
    else:
        bi = xa_air_fn_blkidx(fn)
        pc = xa_air_opt_l_dp_pred_counts(blks, 0, nb, bi, {})
        idom = nth(2, xa_air_opt_blks_pri(blks, bi))
        r = xa_air_r3ds_blks(blks, 0, nb, idom, pc, None, None)
        if al_truthy(tail(r)):
            return xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn, head(r)))
        else:
            return fn

# R3-W5D: Dominator-tree exact `i32`-range closure (`[-2^31, 2^31-1]`): folds `l.ge x -2^31`, `l.le x 2^31-1`,
# `l.lt x -2^31`, `l.gt x 2^31-1` for sign-extended `i32`/`i16`/`i8`, zero-extended `i16`/`i8`/`b1`, `l.sar`,
# bitwise `l.and`/`l.or`/`l.xor` of `i32` operands, and `l.select` of `i32` operands (eliminates ~180 overflow checks in Richards!).
# local
def xa_air_r3ic_op_ok_p(op, i32m):
    t0 = xa_air_v_op_tag(op)
    if al_eq(t0, sym("var")):
        return al_bool((xa_air_v_op_arg1(op) in i32m))
    elif al_eq(t0, sym("imm-i")):
        k = xa_air_v_op_arg1(op)
        return (
            (al_bool((k >= -2147483648)) and al_bool((k <= 2147483647)))
            if al_truthy(xa_air_s3_fixnum_p(k))
            else None
        )
    else:
        return None

# local
def xa_air_r3ic_dst_ok_p(op, as_, vt, i32m):
    if (al_equal(op, "l.sext") and
        al_num_eq(xa_list_len(as_), 2) and
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))):
        st = str(xa_air_v_val_type(xa_air_v_op_arg1(nth(1, as_)), vt))
        return (al_equal(st, "i32") or (al_equal(st, "i16") or al_equal(st, "i8")))
    elif (al_equal(op, "l.zext") and
        al_num_eq(xa_list_len(as_), 2) and
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))):
        st = str(xa_air_v_val_type(xa_air_v_op_arg1(nth(1, as_)), vt))
        return (al_equal(st, "i16") or (al_equal(st, "i8") or al_equal(st, "b1")))
    elif (al_equal(op, "l.sar") and
        al_num_eq(xa_list_len(as_), 2) and
        al_truthy(xa_air_r3ic_op_ok_p(nth(0, as_), i32m)) and
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_)))) and
        (xa_air_v_op_arg1(nth(1, as_)) >= 0) and
        (xa_air_v_op_arg1(nth(1, as_)) <= 63)):
        return True
    elif ((al_equal(op, "l.or") or al_equal(op, "l.and") or al_equal(op, "l.xor")) and
        al_num_eq(xa_list_len(as_), 2)):
        return (
            xa_air_r3ic_op_ok_p(nth(1, as_), i32m)
            if al_truthy(xa_air_r3ic_op_ok_p(nth(0, as_), i32m))
            else None
        )
    elif (al_equal(op, "l.select") and al_num_eq(xa_list_len(as_), 3)):
        return (
            xa_air_r3ic_op_ok_p(nth(2, as_), i32m)
            if al_truthy(xa_air_r3ic_op_ok_p(nth(1, as_), i32m))
            else None
        )
    else:
        return None

# local
def xa_air_r3ic_fold_cmp(op, as_, i32m):
    if (al_num_eq(xa_list_len(as_), 2) and
        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
        (xa_air_v_op_arg1(nth(0, as_)) in i32m) and
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_))))):
        k = xa_air_v_op_arg1(nth(1, as_))
        if (al_equal(op, "l.ge") and (k <= -2147483648)):
            return 1
        elif (al_equal(op, "l.le") and (k >= 2147483647)):
            return 1
        elif (al_equal(op, "l.lt") and (k <= -2147483648)):
            return 0
        elif (al_equal(op, "l.gt") and (k >= 2147483647)):
            return 0
        else:
            return -1
    else:
        return -1

# local
def xa_air_r3ic_insts(iv: list[Any], i: int, n: int, i32m, vt, acc, chg):
    if (i >= n):
        return [(xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else iv), chg, i32m]
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        dnm = (xa_air_v_param_name(head(ds)) if (pairp(ds) and (tail(ds) is None)) else None)
        i32m1 = (
            map_put(i32m, dnm, True)
            if ((not (dnm is None)) and al_truthy(xa_air_r3ic_dst_ok_p(op, as_, vt, i32m)))
            else i32m
        )
        fv = (
            xa_air_r3ic_fold_cmp(op, as_, i32m1)
            if (pairp(ds) and (tail(ds) is None) and (xa_air_inst_facts(ins) is None))
            else -1
        )
        if (fv >= 0):
            ni = xa_air_mk_inst(
                ds,
                "l.eq",
                [[sym("imm-i"), 0], [sym("imm-i"), (0 if al_num_eq(fv, 1) else 1)]],
                None,
                xa_air_inst_src(ins),
                None
            )
            return xa_air_r3ic_insts(iv, al_wrap((i + 1)), n, i32m1, vt, cons(ni, acc), True)
        else:
            return xa_air_r3ic_insts(iv, al_wrap((i + 1)), n, i32m1, vt, cons(ins, acc), chg)

# local
def xa_air_r3ic_build_kids(b: int, nb: int, idom, acc):
    if (b >= nb):
        return acc
    else:
        p = idom.get(b)
        return xa_air_r3ic_build_kids(al_wrap((b + 1)), nb, idom, (map_put(acc, p, cons(b, acc.get(p))) if ((not (p is None)) and (not al_num_eq(p, b))) else acc))

# local
def xa_air_r3ic_push(ks, i32m, wl):
    if (ks is None):
        return wl
    else:
        return xa_air_r3ic_push(tail(ks), i32m, cons(cons(head(ks), i32m), wl))

# local
def xa_air_r3ic_dfs(wl, blks: list[Any], kids, vt, edits, chg):
    if (wl is None):
        return cons(edits, chg)
    else:
        e = head(wl)
        b = head(e)
        i32m0 = tail(e)
        blk = al_vec_ref(blks, b)
        iv = xa_air_blk_insts(blk)
        r = xa_air_r3ic_insts(iv, 0, al_len(iv), i32m0, vt, None, None)
        chg1 = (chg if al_truthy(chg) else nth(1, r))
        ed1 = (
            map_put(edits, b, xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            ))
            if al_truthy(nth(1, r))
            else edits
        )
        return xa_air_r3ic_dfs(xa_air_r3ic_push(kids.get(b), nth(2, r), tail(wl)), blks, kids, vt, ed1, chg1)

def xa_air_opt_r3_fold_i32_cmp_fn(fn):
    blks = xa_air_fn_blocks(fn)
    nb = al_len(blks)
    at = xa_air_fn_attrs(fn)
    if ((not al_truthy(xa_air_opt_loop_enabled_p(fn))) or
        al_truthy(xa_air_v_has_attr_p(at, "wproof-body")) or
        (nb < 2)):
        return fn
    else:
        bi = xa_air_fn_blkidx(fn)
        vt = xa_air_fn_valtbl(fn)
        pri = xa_air_opt_blks_pri(blks, bi)
        rpo = nth(1, pri)
        idom = nth(2, pri)
        if (not al_num_eq(xa_list_len(rpo), nb)):
            return fn
        else:
            kids = xa_air_r3ic_build_kids(1, nb, idom, {})
            r = xa_air_r3ic_dfs([cons(0, {})], blks, kids, vt, {}, None)
            if (not al_truthy(tail(r))):
                return fn
            else:
                return xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn, xa_air_r2_apply_edits(blks, 0, nb, head(r), None)))

# R3-W5E: Predecessor-Store -> Merge-Block-Load Phi Forwarding (partial `jump` fallback, up to 4 rounds).
# When merge block `M` (`pred-cnt >= 2`, non-loop-header, non-handler, non-inst-tgt) starts with
# `(= (d i32) (l.load (type i32) base (i off)))`, every predecessor `P` ending in `(l.store (type i32) base_P (i off) v_P)`
# (zero intervening memory writes) passes `v_P` directly as a new `i32` block param on `M`; any remaining unconditional
# `jump` predecessor `Q` materializes the exact same `l.load` right before `(jump M ...)` (0 speculative loads!).
# local
def xa_air_r3pf_param_idx(ps, nm, idx: int):
    if (ps is None):
        return -1
    elif al_equal(xa_air_v_param_name(head(ps)), nm):
        return idx
    else:
        return xa_air_r3pf_param_idx(tail(ps), nm, al_wrap((idx + 1)))

# local
def xa_air_r3pf_find_st(iv: list[Any], i: int, bnm, off: int):
    if (i < 0):
        return None
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        if (al_equal(op, "l.store") and
            al_num_eq(xa_list_len(as_), 4) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type")) and
            al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i32") and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(1, as_)), bnm) and
            al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(2, as_)), off)):
            return nth(3, as_)
        elif al_truthy(xa_air_r3ds_pure_op_p(op)):
            return xa_air_r3pf_find_st(iv, al_wrap((i - 1)), bnm, off)
        else:
            return None

# local
def xa_air_r3pf_edge_base(as_, pidx: int, bnm):
    if (pidx >= 0):
        if ((pidx < xa_list_len(as_)) and al_eq(xa_air_v_op_tag(nth(pidx, as_)), sym("var"))):
            return xa_air_v_op_arg1(nth(pidx, as_))
        else:
            return None
    else:
        return bnm

# local
def xa_air_r3pf_edge_val(blk: list[Any], as_, pidx: int, bnm, off: int, vt):
    eb = xa_air_r3pf_edge_base(as_, pidx, bnm)
    v = (None if (eb is None) else xa_air_r3pf_find_st(blk, al_wrap((al_len(blk) - 1)), eb, off))
    if ((not (v is None)) and
        ((al_eq(xa_air_v_op_tag(v), sym("imm-i")) and
                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(v))) and
                (xa_air_v_op_arg1(v) >= -2147483648) and
                (xa_air_v_op_arg1(v) <= 2147483647)) or
            al_equal(str(xa_air_v_op_type(v, vt)), "i32"))):
        return v
    else:
        return None

# Returns `(cons hits misses)` or `nil` if any predecessor targeting `mnm` cannot safely supply the value.
# local
def xa_air_r3pf_check_preds(blks: list[Any], b: int, nb: int, mbid: int, mnm, pidx: int, bnm, off: int, vt, hits: int, miss: int):
    if (b >= nb):
        if ((hits >= 2) and (hits >= miss)):
            return cons(hits, miss)
        else:
            return None
    else:
        blk = al_vec_ref(blks, b)
        tm = xa_air_blk_term(blk)
        if (tm is None):
            return xa_air_r3pf_check_preds(blks, al_wrap((b + 1)), nb, mbid, mnm, pidx, bnm, off, vt, hits, miss)
        else:
            r = xa_air_r3pf_check_targs(xa_air_term_args(tm), str(xa_air_term_op(tm)), al_bool(al_num_eq(b, mbid)), mnm, xa_air_blk_insts(blk), pidx, bnm, off, vt, hits, miss)
            if (r is None):
                return None
            else:
                return xa_air_r3pf_check_preds(blks, al_wrap((b + 1)), nb, mbid, mnm, pidx, bnm, off, vt, head(r), tail(r))

# local
def xa_air_r3pf_check_targs(tas, top, self_p, mnm, iv: list[Any], pidx: int, bnm, off: int, vt, hits: int, miss: int):
    if (tas is None):
        return cons(hits, miss)
    else:
        o = head(tas)
        tg = xa_air_v_op_tag(o)
        if (al_eq(tg, sym("blk-ref")) and al_equal(str(xa_air_v_op_arg1(o)), mnm)):
            if al_truthy(self_p):
                return None
            else:
                v = xa_air_r3pf_edge_val(iv, nth(2, o), pidx, bnm, off, vt)
                if (not (v is None)):
                    return xa_air_r3pf_check_targs(tail(tas), top, self_p, mnm, iv, pidx, bnm, off, vt, al_wrap((hits + 1)), miss)
                elif (al_equal(top, "jump") and (not (xa_air_r3pf_edge_base(nth(2, o), pidx, bnm) is None))):
                    return xa_air_r3pf_check_targs(tail(tas), top, self_p, mnm, iv, pidx, bnm, off, vt, hits, al_wrap((miss + 1)))
                else:
                    return None
        elif (al_eq(tg, sym("sw-arm")) and
            al_truthy((
                lambda br:
                    (al_eq(xa_air_v_op_tag(br), sym("blk-ref")) and al_equal(str(xa_air_v_op_arg1(br)), mnm))
            )(nth(2, o)))):
            return None
        else:
            return xa_air_r3pf_check_targs(tail(tas), top, self_p, mnm, iv, pidx, bnm, off, vt, hits, miss)

# local
def xa_air_r3pf_scan(blks: list[Any], b: int, nb: int, pc, it, vt):
    if (b >= nb):
        return None
    else:
        blk = al_vec_ref(blks, b)
        at = xa_air_blk_attrs(blk)
        iv = xa_air_blk_insts(blk)
        mnm = str(xa_air_blk_name(blk))
        ok0 = (
            al_bool((b > 0)) and
            (
                al_bool(((lambda c: (0 if (c is None) else c))(pc.get(b)) >= 2)) and
                (
                    al_bool((not (mnm in it))) and
                    (
                        al_bool((not al_truthy(xa_air_v_has_attr_p(at, "loop-header")))) and
                        (al_bool((not al_truthy(xa_air_v_has_attr_p(at, "handler")))) and al_bool((al_len(iv) >= 1)))
                    )
                )
            )
        )
        if (not al_truthy(ok0)):
            return xa_air_r3pf_scan(blks, al_wrap((b + 1)), nb, pc, it, vt)
        else:
            ins0 = iv[0]
            op = str(xa_air_inst_op(ins0))
            as_ = xa_air_inst_args(ins0)
            ds = xa_air_inst_dsts(ins0)
            ok1 = (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(2, as_)))
                                                    if al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i"))
                                                    else None
                                                )
                                                if al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))
                                                else None
                                            )
                                            if al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i32")
                                            else None
                                        )
                                        if al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type"))
                                        else None
                                    )
                                    if (xa_air_inst_facts(ins0) is None)
                                    else None
                                )
                                if (xa_air_inst_attrs(ins0) is None)
                                else None
                            )
                            if al_num_eq(xa_list_len(as_), 3)
                            else None
                        )
                        if (tail(ds) is None)
                        else None
                    )
                    if pairp(ds)
                    else None
                )
                if al_equal(op, "l.load")
                else None
            )
            if (not al_truthy(ok1)):
                return xa_air_r3pf_scan(blks, al_wrap((b + 1)), nb, pc, it, vt)
            else:
                bnm = xa_air_v_op_arg1(nth(1, as_))
                off = xa_air_v_op_arg1(nth(2, as_))
                pidx = xa_air_r3pf_param_idx(xa_air_blk_params(blk), bnm, 0)
                if (not (xa_air_r3pf_check_preds(blks, 0, nb, b, mnm, pidx, bnm, off, vt, 0, 0) is None)):
                    return [b, mnm, pidx, bnm, off, head(ds), xa_air_inst_src(ins0)]
                else:
                    return xa_air_r3pf_scan(blks, al_wrap((b + 1)), nb, pc, it, vt)

# local
def xa_air_r3pf_rw_targs(tas, mnm, iv: list[Any], pidx: int, bnm, off: int, vt, lsrc, b: int, acc, chg, extra):
    if (tas is None):
        return [(reverse(acc) if al_truthy(chg) else tas), chg, extra]
    else:
        o = head(tas)
        if (al_eq(xa_air_v_op_tag(o), sym("blk-ref")) and al_equal(str(xa_air_v_op_arg1(o)), mnm)):
            v = xa_air_r3pf_edge_val(iv, nth(2, o), pidx, bnm, off, vt)
            if (not (v is None)):
                return xa_air_r3pf_rw_targs(tail(tas), mnm, iv, pidx, bnm, off, vt, lsrc, b, cons([sym("blk-ref"), xa_air_v_op_arg1(o), xa_append_fast(nth(2, o), [v])], acc), True, extra)
            else:
                eb = xa_air_r3pf_edge_base(nth(2, o), pidx, bnm)
                ldn = xa_air_r3ul_pick_vnm(("_pf" + str(b) + "_"), vt, 1)
                ldi = xa_air_mk_inst(
                    [[ldn, "i32"]],
                    "l.load",
                    [[sym("imm-type"), "i32"], [sym("var"), eb], [sym("imm-i"), off]],
                    None,
                    lsrc,
                    None
                )
                return xa_air_r3pf_rw_targs(tail(tas), mnm, iv, pidx, bnm, off, vt, lsrc, b, cons([sym("blk-ref"), xa_air_v_op_arg1(o), xa_append_fast(nth(2, o), [[sym("var"), ldn]])], acc), True, cons(ldi, extra))
        else:
            return xa_air_r3pf_rw_targs(tail(tas), mnm, iv, pidx, bnm, off, vt, lsrc, b, cons(o, acc), chg, extra)

# local
def xa_air_r3pf_apply_blks(blks: list[Any], b: int, nb: int, mbid: int, mnm, pidx: int, bnm, off: int, ndst, lsrc, vt, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blks, b)
        iv = xa_air_blk_insts(blk)
        tm = xa_air_blk_term(blk)
        rt = (
            [None, None, None]
            if (tm is None)
            else xa_air_r3pf_rw_targs(xa_air_term_args(tm), mnm, iv, pidx, bnm, off, vt, lsrc, b, None, None, None)
        )
        ntm = (
            xa_air_mk_term(xa_air_term_op(tm), nth(0, rt), xa_air_term_src(tm), xa_air_term_attrs(tm))
            if al_truthy(nth(1, rt))
            else tm
        )
        niv = (
            iv
            if (nth(2, rt) is None)
            else xa_air_opt_licm_vec_append(iv, 0, al_len(iv), reverse(nth(2, rt)), None)
        )
        nbk = (xa_air_mk_blk(
            b,
            xa_air_blk_name(blk),
            xa_append_fast(xa_air_blk_params(blk), [ndst]),
            xa_air_r1_vec_slice(iv, 1, al_len(iv), None),
            ntm,
            xa_air_blk_attrs(blk)
        ) if al_num_eq(b, mbid) else (xa_air_mk_blk(b, xa_air_blk_name(blk), xa_air_blk_params(blk), niv, ntm, xa_air_blk_attrs(blk)) if al_truthy(nth(1, rt)) else blk))
        return xa_air_r3pf_apply_blks(blks, al_wrap((b + 1)), nb, mbid, mnm, pidx, bnm, off, ndst, lsrc, vt, cons(nbk, acc))

# local
def xa_air_r3pf_rounds(fn, rem: int):
    blks = xa_air_fn_blocks(fn)
    nb = al_len(blks)
    at = xa_air_fn_attrs(fn)
    if ((rem <= 0) or
        (not al_truthy(xa_air_opt_loop_enabled_p(fn))) or
        al_truthy(xa_air_v_has_attr_p(at, "wproof-body")) or
        (nb < 3) or
        al_truthy(xa_air_opt_has_handler_p(blks, 0, nb))):
        return fn
    else:
        bi = xa_air_fn_blkidx(fn)
        vt = xa_air_fn_valtbl(fn)
        rpo = nth(1, xa_air_opt_blks_pri(blks, bi))
        if (not al_num_eq(xa_list_len(rpo), nb)):
            return fn
        else:
            pc = xa_air_opt_l_dp_pred_counts(blks, 0, nb, bi, {})
            it = xa_air_dbp_inst_tgts_blks(blks, 0, nb, {})
            h = xa_air_r3pf_scan(blks, 0, nb, pc, it, vt)
            if (h is None):
                return fn
            else:
                nblks = xa_air_r3pf_apply_blks(blks, 0, nb, nth(0, h), nth(1, h), nth(2, h), nth(3, h), nth(4, h), nth(5, h), nth(6, h), vt, None)
                fn1 = xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn, nblks))
                return xa_air_r3pf_rounds(fn1, al_wrap((rem - 1)))

def xa_air_opt_r3_pred_st_fwd_fn(fn):
    return xa_air_r3pf_rounds(fn, 12)

# R3-W6A: Dominated-`l.ult` Exact `sar 3` Distribution (`DeltaBlue` 98% of runtime!).
# When `s = (l.sar x (i 3))` is guarded by a dominating `(br (l.ult s len) T F)` (where `len` is a vector header length
# `< 2^56` or non-negative `imm-i < 2^56`) and `x` is provably divisible by 8 (`x & 7 == 0`), then on every block
# dominated by `T`, `0 <= x < 2^59`, so `(l.sar (l.add x (i 8*K)) (i 3))` (`|K| <= 128`) cannot overflow 64-bit signed
# and equals `(l.add s (i K))` bit-for-bit — immediately unlocking `bw-fn` and `r3-win-guard` across all struct fields!
# local
def xa_air_r3ds3_mul8_p(v, def_m, vt, fuel: int):
    if (fuel <= 0):
        return None
    else:
        ins = def_m.get(v)
        if (ins is None):
            return None
        else:
            op = str(xa_air_inst_op(ins))
            as_ = xa_air_inst_args(ins)
            if (al_equal(op, "l.val.bits") and
                al_num_eq(xa_list_len(as_), 1) and
                al_eq(xa_air_v_op_tag(head(as_)), sym("var"))):
                return xa_air_v_has_fact_p(xa_air_v_val_facts(xa_air_v_op_arg1(head(as_)), vt), "fix")
            elif (al_equal(op, "l.shl") and
                al_num_eq(xa_list_len(as_), 2) and
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_)))) and
                (xa_air_v_op_arg1(nth(1, as_)) >= 3)):
                return True
            elif ((al_equal(op, "l.add") or al_equal(op, "l.sub")) and al_num_eq(xa_list_len(as_), 2)):
                return (
                    xa_air_r3ds3_op_mul8_p(nth(1, as_), def_m, vt, al_wrap((fuel - 1)))
                    if al_truthy(xa_air_r3ds3_op_mul8_p(nth(0, as_), def_m, vt, al_wrap((fuel - 1))))
                    else None
                )
            else:
                return None

# local
def xa_air_r3ds3_op_mul8_p(op, def_m, vt, fuel: int):
    t0 = xa_air_v_op_tag(op)
    if al_eq(t0, sym("var")):
        return xa_air_r3ds3_mul8_p(xa_air_v_op_arg1(op), def_m, vt, fuel)
    elif al_eq(t0, sym("imm-i")):
        return (
            al_bool(al_num_eq((xa_air_v_op_arg1(op) & 7), 0))
            if al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(op)))
            else None
        )
    else:
        return None

# local
def xa_air_r3ds3_len_ok_p(op, def_m, vt):
    t0 = xa_air_v_op_tag(op)
    if al_eq(t0, sym("imm-i")):
        return (
            (al_bool((xa_air_v_op_arg1(op) >= 0)) and al_bool((xa_air_v_op_arg1(op) < 72057594037927936)))
            if al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(op)))
            else None
        )
    elif al_eq(t0, sym("var")):
        ins = def_m.get(xa_air_v_op_arg1(op))
        if (ins is None):
            return None
        else:
            iop = str(xa_air_inst_op(ins))
            as_ = xa_air_inst_args(ins)
            return (
                (
                    (
                        (
                            (
                                (
                                    (
                                        al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i")) and
                                        al_equal(xa_air_v_op_arg1(nth(2, as_)), 3)
                                    )
                                    if al_truthy(xa_air_dp_vec_kind_p(xa_air_v_val_facts(xa_air_v_op_arg1(nth(1, as_)), vt)))
                                    else None
                                )
                                if al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))
                                else None
                            )
                            if al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "i64")
                            else None
                        )
                        if al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type"))
                        else None
                    )
                    if al_num_eq(xa_list_len(as_), 3)
                    else None
                )
                if al_equal(iop, "l.load")
                else None
            )
    else:
        return None

# True when `wbid` is a single-pred wrap-check block `(br (l.ult (l.add s len) len) k _)` proving `-len <= s < 0` on `wbid -> k`.
# local
def xa_air_r3ds3_wrap_ok_p(wbid: int, knm, s, len_op, blks: list[Any], def_m, pc):
    if (not al_equal(pc.get(wbid), 1)):
        return None
    else:
        wblk = al_vec_ref(blks, wbid)
        tm = xa_air_blk_term(wblk)
        if ((tm is None) or (not al_equal(str(xa_air_term_op(tm)), "br"))):
            return None
        else:
            tas = xa_air_term_args(tm)
            is_t = (
                al_bool((xa_list_len(tas) >= 3)) and
                (
                    al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) and
                    (
                        al_equal(str(xa_air_v_op_arg1(nth(1, tas))), knm) and
                        (
                            al_bool((not al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref")))) or
                            al_bool((not al_equal(str(xa_air_v_op_arg1(nth(2, tas))), knm)))
                        )
                    )
                )
            )
            ci = (
                def_m.get(xa_air_v_op_arg1(nth(0, tas)))
                if (al_truthy(is_t) and al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")))
                else None
            )
            cas = (
                xa_air_inst_args(ci)
                if ((not (ci is None)) and al_equal(str(xa_air_inst_op(ci)), "l.ult"))
                else None
            )
            ai = (
                def_m.get(xa_air_v_op_arg1(nth(0, cas)))
                if (al_num_eq(xa_list_len(cas), 2) and
                    al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var")) and
                    al_equal(nth(1, cas), len_op))
                else None
            )
            aas = (
                xa_air_inst_args(ai)
                if ((not (ai is None)) and al_equal(str(xa_air_inst_op(ai)), "l.add"))
                else None
            )
            return (
                al_bool(al_num_eq(xa_list_len(aas), 2)) and
                (
                    (
                        al_eq(xa_air_v_op_tag(nth(0, aas)), sym("var")) and
                        (al_equal(xa_air_v_op_arg1(nth(0, aas)), s) and al_equal(nth(1, aas), len_op))
                    ) or
                    (
                        al_eq(xa_air_v_op_tag(nth(1, aas)), sym("var")) and
                        (al_equal(xa_air_v_op_arg1(nth(1, aas)), s) and al_equal(nth(0, aas), len_op))
                    )
                )
            )

# local
def xa_air_r3ds3_edge_add(p: int, k: int, blks: list[Any], bi, pc, def_m, vt, x2s):
    pblk = al_vec_ref(blks, p)
    tm = xa_air_blk_term(pblk)
    knm = str(xa_air_blk_name(al_vec_ref(blks, k)))
    kpc = pc.get(k)
    if ((tm is None) or
        (not al_equal(str(xa_air_term_op(tm)), "br")) or
        (not (al_equal(kpc, 1) or al_equal(kpc, 2)))):
        return x2s
    else:
        tas = xa_air_term_args(tm)
        is_t = (
            al_bool((xa_list_len(tas) >= 3)) and
            (
                al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref")) and
                (
                    al_equal(str(xa_air_v_op_arg1(nth(1, tas))), knm) and
                    (
                        al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref")) and
                        al_bool((not al_equal(str(xa_air_v_op_arg1(nth(2, tas))), knm)))
                    )
                )
            )
        )
        ci = (
            def_m.get(xa_air_v_op_arg1(nth(0, tas)))
            if (al_truthy(is_t) and al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var")))
            else None
        )
        cas = (
            xa_air_inst_args(ci)
            if ((not (ci is None)) and al_equal(str(xa_air_inst_op(ci)), "l.ult"))
            else None
        )
        s = (
            xa_air_v_op_arg1(nth(0, cas))
            if (al_num_eq(xa_list_len(cas), 2) and
                al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var")) and
                al_truthy(xa_air_r3ds3_len_ok_p(nth(1, cas), def_m, vt)))
            else None
        )
        fbid = (
            bi.get(str(xa_air_v_op_arg1(nth(2, tas))))
            if ((not (s is None)) and al_equal(kpc, 2))
            else None
        )
        edge_ok = (
            (
                True
                if al_equal(kpc, 1)
                else (
                    xa_air_r3ds3_wrap_ok_p(fbid, knm, s, nth(1, cas), blks, def_m, pc)
                    if (not (fbid is None))
                    else None
                )
            )
            if (not (s is None))
            else None
        )
        si = (def_m.get(s) if al_truthy(edge_ok) else None)
        sas = (
            xa_air_inst_args(si)
            if ((not (si is None)) and al_equal(str(xa_air_inst_op(si)), "l.sar"))
            else None
        )
        x = (
            xa_air_v_op_arg1(nth(0, sas))
            if (al_num_eq(xa_list_len(sas), 2) and
                al_eq(xa_air_v_op_tag(nth(0, sas)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, sas)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(1, sas)), 3) and
                al_truthy(xa_air_r3ds3_mul8_p(xa_air_v_op_arg1(nth(0, sas)), def_m, vt, 5)))
            else None
        )
        if (x is None):
            return x2s
        else:
            return map_put(x2s, x, s)

# local
def xa_air_r3ds3_rw_is(iv: list[Any], i: int, n: int, x2s, def_m, acc, chg):
    if (i >= n):
        return cons((xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else iv), chg)
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        ai = (
            def_m.get(xa_air_v_op_arg1(nth(0, as_)))
            if (al_equal(op, "l.sar") and
                pairp(ds) and
                (tail(ds) is None) and
                (xa_air_inst_facts(ins) is None) and
                al_num_eq(xa_list_len(as_), 2) and
                al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(1, as_)), 3))
            else None
        )
        aas = (
            xa_air_inst_args(ai)
            if ((not (ai is None)) and
                al_equal(str(xa_air_inst_op(ai)), "l.add") and
                al_num_eq(xa_list_len(xa_air_inst_args(ai)), 2))
            else None
        )
        hit = (None if (aas is None) else (cons(x2s.get(xa_air_v_op_arg1(nth(0, aas))), al_div(xa_air_v_op_arg1(nth(1, aas)), 8)) if (al_eq(xa_air_v_op_tag(nth(0, aas)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(1, aas)), sym("imm-i")) and
            (xa_air_v_op_arg1(nth(0, aas)) in x2s) and
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, aas)))) and
            al_num_eq((xa_air_v_op_arg1(nth(1, aas)) & 7), 0) and
            (xa_air_v_op_arg1(nth(1, aas)) >= -1024) and
            (xa_air_v_op_arg1(nth(1, aas)) <= 1024)) else (cons(x2s.get(xa_air_v_op_arg1(nth(1, aas))), al_div(xa_air_v_op_arg1(nth(0, aas)), 8)) if (al_eq(xa_air_v_op_tag(nth(1, aas)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(0, aas)), sym("imm-i")) and
            (xa_air_v_op_arg1(nth(1, aas)) in x2s) and
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(0, aas)))) and
            al_num_eq((xa_air_v_op_arg1(nth(0, aas)) & 7), 0) and
            (xa_air_v_op_arg1(nth(0, aas)) >= -1024) and
            (xa_air_v_op_arg1(nth(0, aas)) <= 1024)) else None)))
        if (hit is None):
            return xa_air_r3ds3_rw_is(iv, al_wrap((i + 1)), n, x2s, def_m, cons(ins, acc), chg)
        else:
            return xa_air_r3ds3_rw_is(iv, al_wrap((i + 1)), n, x2s, def_m, cons(
                xa_air_mk_inst(
                    ds,
                    "l.add",
                    [[sym("var"), head(hit)], [sym("imm-i"), tail(hit)]],
                    None,
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                ),
                acc
            ), True)

# local
def xa_air_r3ds3_push(ks, p: int, blks: list[Any], bi, pc, def_m, vt, x2s, wl):
    if (ks is None):
        return wl
    else:
        k = head(ks)
        m1 = xa_air_r3ds3_edge_add(p, k, blks, bi, pc, def_m, vt, x2s)
        return xa_air_r3ds3_push(tail(ks), p, blks, bi, pc, def_m, vt, x2s, cons(cons(k, m1), wl))

# local
def xa_air_r3ds3_dfs(wl, blks: list[Any], kids, bi, pc, def_m, vt, edits, chg):
    if (wl is None):
        return cons(edits, chg)
    else:
        e = head(wl)
        b = head(e)
        x2s = tail(e)
        blk = al_vec_ref(blks, b)
        iv = xa_air_blk_insts(blk)
        r = (
            cons(iv, None)
            if al_num_eq(al_len(x2s), 0)
            else xa_air_r3ds3_rw_is(iv, 0, al_len(iv), x2s, def_m, None, None)
        )
        ed1 = (
            map_put(edits, b, xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                head(r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            ))
            if al_truthy(tail(r))
            else edits
        )
        return xa_air_r3ds3_dfs(xa_air_r3ds3_push(kids.get(b), b, blks, bi, pc, def_m, vt, x2s, tail(wl)), blks, kids, bi, pc, def_m, vt, ed1, (chg if al_truthy(chg) else tail(r)))

# local
def xa_air_r3ds3_no_calls_is(iv: list[Any], i: int, n: int):
    if (i >= n):
        return True
    else:
        op = str(xa_air_inst_op(al_vec_ref(iv, i)))
        if (al_equal(op, "call") or al_equal(op, "call.u") or al_equal(op, "call.ind")):
            return None
        else:
            return xa_air_r3ds3_no_calls_is(iv, al_wrap((i + 1)), n)

# local
def xa_air_r3ds3_no_calls_blks(blks: list[Any], b: int, nb: int):
    if (b >= nb):
        return True
    else:
        iv = xa_air_blk_insts(al_vec_ref(blks, b))
        if al_truthy(xa_air_r3ds3_no_calls_is(iv, 0, al_len(iv))):
            return xa_air_r3ds3_no_calls_blks(blks, al_wrap((b + 1)), nb)
        else:
            return None

def xa_air_opt_r3_dom_sar3_fn(fn):
    blks = xa_air_fn_blocks(fn)
    nb = al_len(blks)
    at = xa_air_fn_attrs(fn)
    if ((not al_truthy(xa_air_opt_loop_enabled_p(fn))) or
        al_truthy(xa_air_v_has_attr_p(at, "wproof-body")) or
        (nb < 3) or
        (not al_truthy(xa_air_r3ds3_no_calls_blks(blks, 0, nb)))):
        return fn
    else:
        bi = xa_air_fn_blkidx(fn)
        vt = xa_air_fn_valtbl(fn)
        pri = xa_air_opt_blks_pri(blks, bi)
        rpo = nth(1, pri)
        idom = nth(2, pri)
        if (not al_num_eq(xa_list_len(rpo), nb)):
            return fn
        else:
            pc = xa_air_opt_l_dp_pred_counts(blks, 0, nb, bi, {})
            kids = xa_air_r3ic_build_kids(1, nb, idom, {})
            def_m = nth(0, xa_air_r1_scan_blks(blks, 0, nb, {}, {}, {}, {}))
            r = xa_air_r3ds3_dfs([cons(0, {})], blks, kids, bi, pc, def_m, vt, {}, None)
            if (not al_truthy(tail(r))):
                return fn
            else:
                return xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn, xa_air_r2_apply_edits(blks, 0, nb, head(r), None)))

# local
def xa_air_r3wc_lim_key(lim, len_m):
    if (al_eq(xa_air_v_op_tag(lim), sym("var")) and (xa_air_v_op_arg1(lim) in len_m)):
        return ("v:" + xa_air_v_op_arg1(lim))
    elif (al_eq(xa_air_v_op_tag(lim), sym("imm-i")) and
        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(lim))) and
        (xa_air_v_op_arg1(lim) > 0) and
        (xa_air_v_op_arg1(lim) < 72057594037927936)):
        return ("i:" + number_to_string(xa_air_v_op_arg1(lim)))
    else:
        return None

# Match wrap-diamond starting at block `b`: returns `(list key jid jnm p0 wid)` or nil.
# local
def xa_air_r3wc_match(b: int, blocks, blkidx, pred_cnt, def_m, len_m, inst_tgts):
    blk = al_vec_ref(blocks, b)
    tm = xa_air_blk_term(blk)
    if ((tm is None) or
        (not al_equal(str(xa_air_term_op(tm)), "br")) or
        (not (xa_air_term_attrs(tm) is None))):
        return None
    else:
        tas = xa_air_term_args(tm)
        if ((xa_list_len(tas) < 3) or
            (not al_eq(xa_air_v_op_tag(nth(0, tas)), sym("var"))) or
            (not al_eq(xa_air_v_op_tag(nth(1, tas)), sym("blk-ref"))) or
            (not al_eq(xa_air_v_op_tag(nth(2, tas)), sym("blk-ref"))) or
            (not (nth(2, nth(2, tas)) is None))):
            return None
        else:
            ci = def_m.get(xa_air_v_op_arg1(nth(0, tas)))
            cas = (
                xa_air_inst_args(ci)
                if ((not (ci is None)) and al_equal(str(xa_air_inst_op(ci)), "l.ult"))
                else None
            )
            jnm = str(xa_air_v_op_arg1(nth(1, tas)))
            wnm = str(xa_air_v_op_arg1(nth(2, tas)))
            jid = blkidx.get(jnm)
            wid = blkidx.get(wnm)
            jas = nth(2, nth(1, tas))
            if ((jid is None) or
                (wid is None) or
                al_num_eq(jid, b) or
                al_num_eq(wid, b) or
                al_num_eq(jid, wid) or
                (not al_num_eq(xa_list_len(cas), 2)) or
                (not al_eq(xa_air_v_op_tag(nth(0, cas)), sym("var"))) or
                (not pairp(jas)) or
                pairp(tail(jas)) or
                (not al_equal(head(jas), nth(0, cas))) or
                (not al_equal(pred_cnt.get(wid), 1)) or
                (wnm in inst_tgts) or
                (jnm in inst_tgts)):
                return None
            else:
                idx = xa_air_v_op_arg1(nth(0, cas))
                lim = nth(1, cas)
                lk = xa_air_r3wc_lim_key(lim, len_m)
                wblk = al_vec_ref(blocks, wid)
                wis = xa_air_blk_insts(wblk)
                wtm = xa_air_blk_term(wblk)
                jblk = al_vec_ref(blocks, jid)
                jps = xa_air_blk_params(jblk)
                jat = xa_air_blk_attrs(jblk)
                wat = xa_air_blk_attrs(wblk)
                if ((lk is None) or
                    al_num_eq(jid, 0) or
                    al_truthy(xa_air_v_has_attr_p(wat, "handler")) or
                    al_truthy(xa_air_v_has_attr_p(wat, "loop-header")) or
                    al_truthy(xa_air_v_has_attr_p(jat, "handler")) or
                    al_truthy(xa_air_v_has_attr_p(jat, "loop-header")) or
                    (not (xa_air_blk_params(wblk) is None)) or
                    (not al_num_eq(al_len(wis), 2)) or
                    (wtm is None) or
                    (not al_equal(str(xa_air_term_op(wtm)), "br")) or
                    (not (xa_air_term_attrs(wtm) is None)) or
                    (not pairp(jps)) or
                    pairp(tail(jps)) or
                    (not al_equal(str(xa_air_v_param_type(head(jps))), "i64"))):
                    return None
                else:
                    wi0 = wis[0]
                    wi1 = wis[1]
                    wa0 = xa_air_inst_args(wi0)
                    wa1 = xa_air_inst_args(wi1)
                    wd0 = xa_air_inst_dsts(wi0)
                    wd1 = xa_air_inst_dsts(wi1)
                    wtas = xa_air_term_args(wtm)
                    w_ok = (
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
                                                                                                                lambda tbid:
                                                                                                                    (xa_air_r2rl_cold_trap_p(al_vec_ref(blocks, tbid)) if (not (tbid is None)) else None)
                                                                                                            )(blkidx.get(str(xa_air_v_op_arg1(nth(2, wtas)))))
                                                                                                            if al_eq(xa_air_v_op_tag(nth(2, wtas)), sym("blk-ref"))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_equal(xa_air_v_op_arg1(head(nth(2, nth(1, wtas)))), xa_air_v_dst_name(head(wd0)))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_eq(xa_air_v_op_tag(head(nth(2, nth(1, wtas)))), sym("var"))
                                                                                                    else None
                                                                                                )
                                                                                                if (tail(nth(2, nth(1, wtas))) is None)
                                                                                                else None
                                                                                            )
                                                                                            if pairp(nth(2, nth(1, wtas)))
                                                                                            else None
                                                                                        )
                                                                                        if al_equal(str(xa_air_v_op_arg1(nth(1, wtas))), jnm)
                                                                                        else None
                                                                                    )
                                                                                    if al_eq(xa_air_v_op_tag(nth(1, wtas)), sym("blk-ref"))
                                                                                    else None
                                                                                )
                                                                                if al_equal(xa_air_v_op_arg1(nth(0, wtas)), xa_air_v_dst_name(head(wd1)))
                                                                                else None
                                                                            )
                                                                            if al_eq(xa_air_v_op_tag(nth(0, wtas)), sym("var"))
                                                                            else None
                                                                        )
                                                                        if (xa_list_len(wtas) >= 3)
                                                                        else None
                                                                    )
                                                                    if al_equal(nth(1, wa1), lim)
                                                                    else None
                                                                )
                                                                if al_equal(xa_air_v_op_arg1(nth(0, wa1)), xa_air_v_dst_name(head(wd0)))
                                                                else None
                                                            )
                                                            if al_eq(xa_air_v_op_tag(nth(0, wa1)), sym("var"))
                                                            else None
                                                        )
                                                        if al_num_eq(xa_list_len(wa1), 2)
                                                        else None
                                                    )
                                                    if (tail(wd1) is None)
                                                    else None
                                                )
                                                if pairp(wd1)
                                                else None
                                            )
                                            if al_equal(str(xa_air_inst_op(wi1)), "l.ult")
                                            else None
                                        )
                                        if ((al_equal(nth(0, wa0), nth(0, cas)) and al_equal(nth(1, wa0), lim)) or
                                            (al_equal(nth(1, wa0), nth(0, cas)) and al_equal(nth(0, wa0), lim)))
                                        else None
                                    )
                                    if al_num_eq(xa_list_len(wa0), 2)
                                    else None
                                )
                                if (tail(wd0) is None)
                                else None
                            )
                            if pairp(wd0)
                            else None
                        )
                        if al_equal(str(xa_air_inst_op(wi0)), "l.add")
                        else None
                    )
                    if al_truthy(w_ok):
                        return [xa_air_r3lp_pair_key(idx, lk), jid, jnm, xa_air_v_param_name(head(jps)), wid]
                    else:
                        return None

# RPO dominator walk recording `key -> p0` at `J` and rewriting any dominated duplicate wrap diamond `B2` to `(jump (J2 p0))`!
# local
def xa_air_r3wc_walk(rpo, blocks, blkidx, idom, pred_cnt, def_m, len_m, inst_tgts, j_in_m, ex_m, edits, chg):
    if (rpo is None):
        return cons(edits, chg)
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        is_h = al_or(
            xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"),
            lambda: al_bool((str(xa_air_blk_name(blk)) in inst_tgts))
        )
        pid = (None if (al_num_eq(b, 0) or al_truthy(is_h)) else idom.get(b))
        wm0 = ({} if (pid is None) else (lambda s: ({} if (s is None) else s))(ex_m.get(pid)))
        jadd = j_in_m.get(b)
        wm = (wm0 if (jadd is None) else map_put(wm0, head(jadd), tail(jadd)))
        m = (
            None
            if al_truthy(is_h)
            else xa_air_r3wc_match(b, blocks, blkidx, pred_cnt, def_m, len_m, inst_tgts)
        )
        if (m is None):
            return xa_air_r3wc_walk(tail(rpo), blocks, blkidx, idom, pred_cnt, def_m, len_m, inst_tgts, j_in_m, map_put(ex_m, b, wm), edits, chg)
        elif (nth(0, m) in wm):
            p0 = wm.get(nth(0, m))
            jnm = nth(2, m)
            tm = xa_air_blk_term(blk)
            nbk = xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                xa_air_blk_insts(blk),
                xa_air_mk_term("jump", [[sym("blk-ref"), jnm, [[sym("var"), p0]]]], xa_air_term_src(tm), None),
                xa_air_blk_attrs(blk)
            )
            return xa_air_r3wc_walk(tail(rpo), blocks, blkidx, idom, pred_cnt, def_m, len_m, inst_tgts, j_in_m, map_put(ex_m, b, wm), map_put(edits, b, nbk), True)
        else:
            j1 = (
                map_put(j_in_m, nth(1, m), cons(nth(0, m), nth(3, m)))
                if al_equal(pred_cnt.get(nth(1, m)), 2)
                else j_in_m
            )
            return xa_air_r3wc_walk(tail(rpo), blocks, blkidx, idom, pred_cnt, def_m, len_m, inst_tgts, j1, map_put(ex_m, b, wm), edits, chg)

def xa_air_opt_r3_wrap_cse_fn(fn):
    if (not al_truthy(xa_air_opt_loop_enabled_p(fn))):
        return fn
    else:
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        if (nb < 5):
            return fn
        else:
            bi = xa_air_fn_blkidx(fn)
            vt = xa_air_fn_valtbl(fn)
            pri = xa_air_opt_blks_pri(blocks, bi)
            if (not al_num_eq(xa_list_len(nth(1, pri)), nb)):
                return fn
            else:
                len_m = xa_air_bp_objlen_def_blk(blocks, 0, nb, vt, {})
                def_m = nth(0, xa_air_r1_scan_blks(blocks, 0, nb, {}, {}, {}, {}))
                pc = xa_air_opt_l_dp_pred_counts(blocks, 0, nb, bi, {})
                it = xa_air_dbp_inst_tgts_blks(blocks, 0, nb, {})
                wr = xa_air_r3wc_walk(nth(1, pri), blocks, bi, nth(2, pri), pc, def_m, len_m, it, {}, {}, {}, None)
                if (not al_truthy(tail(wr))):
                    return fn
                else:
                    return xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn, xa_air_r2_apply_edits(blocks, 0, nb, head(wr), None)))

# SLP load-pairing helpers (relocated from `xa_air_lower_h2l` to keep it < 3000 LOC).
def xa_air_r2v_f64_lim_scan(fs, ln: int, has_k) -> int:
    if (fs is None):
        if (al_truthy(has_k) and (ln > 0)):
            return al_wrap((11 + al_wrap((8 * ln))))
        else:
            return -1
    else:
        f = head(fs)
        if (pairp(f) and
            al_equal(str(head(f)), "len-is") and
            pairp(tail(f)) and
            numberp(head(tail(f))) and
            al_truthy(xa_air_s3_fixnum_p(head(tail(f))))):
            return xa_air_r2v_f64_lim_scan(tail(fs), head(tail(f)), has_k)
        elif (pairp(f) and
            al_equal(str(head(f)), "kind") and
            pairp(tail(f)) and
            al_equal(str(head(tail(f))), "f64-vec")):
            return xa_air_r2v_f64_lim_scan(tail(fs), ln, True)
        else:
            return xa_air_r2v_f64_lim_scan(tail(fs), ln, has_k)

# local
def xa_air_r2v_no_store_p(insts: list[Any], i: int, end: int, base, blim: int):
    if (i >= end):
        return True
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        ok = al_or(
            xa_air_r2v_ro_pure_p(op),
            lambda: (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    al_bool((xa_air_v_op_arg1(nth(2, as_)) >= 11)) and
                                                    al_bool((al_wrap((xa_air_v_op_arg1(nth(2, as_)) + 8)) <= blim))
                                                )
                                                if al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(2, as_))))
                                                else None
                                            )
                                            if al_eq(xa_air_v_op_tag(nth(2, as_)), sym("imm-i"))
                                            else None
                                        )
                                        if al_equal(xa_air_v_op_arg1(nth(1, as_)), base)
                                        else None
                                    )
                                    if al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))
                                    else None
                                )
                                if al_equal(str(xa_air_v_op_arg1(nth(0, as_))), "f64")
                                else None
                            )
                            if al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-type"))
                            else None
                        )
                        if al_num_eq(xa_list_len(as_), 3)
                        else None
                    )
                    if al_equal(op, "l.load")
                    else None
                )
                if (blim > 0)
                else None
            )
        )
        if al_truthy(ok):
            return xa_air_r2v_no_store_p(insts, al_wrap((i + 1)), end, base, blim)
        else:
            return None

def xa_air_r2v_build_ld_maps(ks, want_ld, pos_m, insts, vt, p0_m, p1_m):
    if (ks is None):
        return cons(p0_m, p1_m)
    else:
        pr = want_ld.get(head(ks))
        p0 = head(pr)
        p1 = tail(pr)
        i0 = pos_m.get(p0)
        i1 = pos_m.get(p1)
        a0 = (None if (i0 is None) else xa_air_inst_args(al_vec_ref(insts, i0)))
        base = ("" if (a0 is None) else xa_air_v_op_arg1(nth(1, a0)))
        d0 = (-1 if (a0 is None) else xa_air_v_op_arg1(nth(2, a0)))
        blim0 = (-1 if (a0 is None) else xa_air_r2v_f64_lim_scan(xa_air_v_val_facts(base, vt), -1, None))
        blim = (blim0 if ((blim0 > 0) and (d0 >= 11) and (al_wrap((d0 + 16)) <= blim0)) else -1)
        ok = (
            (
                (
                    (
                        (
                            (
                                (
                                    xa_air_r2v_no_store_p(insts, al_wrap((i0 + 1)), i1, base, blim)
                                    if (not (p1 in p1_m))
                                    else None
                                )
                                if (not (p1 in p0_m))
                                else None
                            )
                            if (not (p0 in p1_m))
                            else None
                        )
                        if (not (p0 in p0_m))
                        else None
                    )
                    if (i0 < i1)
                    else None
                )
                if (not (i1 is None))
                else None
            )
            if (not (i0 is None))
            else None
        )
        return xa_air_r2v_build_ld_maps(tail(ks), want_ld, pos_m, insts, vt, (map_put(p0_m, p0, p1) if al_truthy(ok) else p0_m), (map_put(p1_m, p1, True) if al_truthy(ok) else p1_m))

# local
def xa_air_r3i32_op_ok_p(op, pnm, def_m, vt):
    if (not al_eq(xa_air_v_op_tag(op), sym("var"))):
        return None
    elif al_equal(xa_air_v_op_arg1(op), pnm):
        return True
    else:
        vn = xa_air_v_op_arg1(op)
        fs = xa_air_v_val_facts(vn, vt)
        rg = (xa_air_opt_bw_range_fact(fs) if al_truthy(xa_air_opt_tags_has_p(fs, "fix")) else None)
        if ((not (rg is None)) and
            al_truthy(xa_air_s3_fixnum_p(head(rg))) and
            al_truthy(xa_air_s3_fixnum_p(tail(rg))) and
            (head(rg) >= -2147483648) and
            (tail(rg) <= 2147483647)):
            return True
        else:
            ins = def_m.get(vn)
            if (ins is None):
                return None
            else:
                iop = str(xa_air_inst_op(ins))
                ias = xa_air_inst_args(ins)
                if (al_equal(iop, "h.const") and
                    pairp(ias) and
                    al_eq(xa_air_v_op_tag(head(ias)), sym("imm-i")) and
                    al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(head(ias)))) and
                    (xa_air_v_op_arg1(head(ias)) >= -2147483648) and
                    (xa_air_v_op_arg1(head(ias)) <= 2147483647)):
                    return True
                elif (al_equal(iop, "l.fix.word") and
                    pairp(ias) and
                    al_eq(xa_air_v_op_tag(head(ias)), sym("imm-i")) and
                    al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(head(ias)))) and
                    al_num_eq((xa_air_v_op_arg1(head(ias)) & 7), 0) and
                    (al_div(xa_air_v_op_arg1(head(ias)), 8) >= -2147483648) and
                    (al_div(xa_air_v_op_arg1(head(ias)), 8) <= 2147483647)):
                    return True
                elif (al_equal(iop, "l.fix.word") and pairp(ias) and al_eq(xa_air_v_op_tag(head(ias)), sym("var"))):
                    sins = def_m.get(xa_air_v_op_arg1(head(ias)))
                    sas = (
                        xa_air_inst_args(sins)
                        if ((not (sins is None)) and al_equal(str(xa_air_inst_op(sins)), "l.shl"))
                        else None
                    )
                    xins = (
                        def_m.get(xa_air_v_op_arg1(nth(0, sas)))
                        if (al_num_eq(xa_list_len(sas), 2) and
                            al_eq(xa_air_v_op_tag(nth(0, sas)), sym("var")) and
                            al_eq(xa_air_v_op_tag(nth(1, sas)), sym("imm-i")) and
                            al_equal(xa_air_v_op_arg1(nth(1, sas)), 3))
                        else None
                    )
                    return (
                        (
                            (
                                (
                                    (
                                        lambda st:
                                            (al_equal(st, "i32") or (al_equal(st, "i16") or al_equal(st, "i8")))
                                    )(str(xa_air_v_val_type(xa_air_v_op_arg1(nth(1, xa_air_inst_args(xins))), vt)))
                                    if al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(xins))), sym("var"))
                                    else None
                                )
                                if al_num_eq(xa_list_len(xa_air_inst_args(xins)), 2)
                                else None
                            )
                            if al_equal(str(xa_air_inst_op(xins)), "l.sext")
                            else None
                        )
                        if (not (xins is None))
                        else None
                    )
                else:
                    return None

# local
def xa_air_r3i32_all_eds_ok(eds, pnm, def_m, vt):
    if (eds is None):
        return True
    elif al_truthy(xa_air_r3i32_op_ok_p(tail(head(eds)), pnm, def_m, vt)):
        return xa_air_r3i32_all_eds_ok(tail(eds), pnm, def_m, vt)
    else:
        return None

# local
def xa_air_r3i32_rw_params(ps, pos: int, hname, blocks: list[Any], def_m, vt, acc, chg):
    if (ps is None):
        return cons(reverse(acc), chg)
    else:
        p = head(ps)
        pn = xa_air_v_param_name(p)
        pt = str(xa_air_v_param_type(p))
        fs = xa_air_v_param_facts(p)
        need = (
            (
                al_bool((xa_air_opt_bw_range_fact(fs) is None))
                if al_truthy(xa_air_v_has_fact_p(fs, "fix"))
                else None
            )
            if al_equal(pt, "val")
            else None
        )
        eds = (xa_air_uiv_in_edges(blocks, 0, al_len(blocks), hname, pos, None) if al_truthy(need) else None)
        ok = (
            (xa_air_r3i32_all_eds_ok(eds, pn, def_m, vt) if pairp(eds) else None)
            if al_truthy(need)
            else None
        )
        np = (
            [pn, xa_air_v_param_type(p), cons(["range", -2147483648, 2147483647], fs)]
            if al_truthy(ok)
            else p
        )
        return xa_air_r3i32_rw_params(tail(ps), al_wrap((pos + 1)), hname, blocks, def_m, vt, cons(np, acc), (chg if al_truthy(chg) else ok))

# local
def xa_air_r3i32_blks(blocks: list[Any], b: int, nb: int, inst_tgts, def_m, vt, acc, chg):
    if (b >= nb):
        return cons(xa_air_list_to_vec(reverse(acc)), chg)
    else:
        blk = al_vec_ref(blocks, b)
        at = xa_air_blk_attrs(blk)
        bn = str(xa_air_blk_name(blk))
        if ((b > 0) and
            al_truthy(xa_air_v_has_attr_p(at, "loop-header")) and
            (not al_truthy(xa_air_v_has_attr_p(at, "handler"))) and
            (not (bn in inst_tgts)) and
            pairp(xa_air_blk_params(blk))):
            pr = xa_air_r3i32_rw_params(xa_air_blk_params(blk), 0, bn, blocks, def_m, vt, None, None)
            nbk = (
                xa_air_mk_blk(b, xa_air_blk_name(blk), head(pr), xa_air_blk_insts(blk), xa_air_blk_term(blk), at)
                if al_truthy(tail(pr))
                else blk
            )
            return xa_air_r3i32_blks(blocks, al_wrap((b + 1)), nb, inst_tgts, def_m, vt, cons(nbk, acc), (chg if al_truthy(chg) else tail(pr)))
        else:
            return xa_air_r3i32_blks(blocks, al_wrap((b + 1)), nb, inst_tgts, def_m, vt, cons(blk, acc), chg)

def xa_air_opt_r3_fix_i32_param_fn(fn):
    if (not al_truthy(xa_air_opt_loop_enabled_p(fn))):
        return fn
    else:
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        if (nb < 2):
            return fn
        else:
            vt = xa_air_fn_valtbl(fn)
            it = xa_air_dbp_inst_tgts_blks(blocks, 0, nb, {})
            def_m = nth(0, xa_air_r1_scan_blks(blocks, 0, nb, {}, {}, {}, {}))
            r = xa_air_r3i32_blks(blocks, 0, nb, it, def_m, vt, None, None)
            if al_truthy(tail(r)):
                return xa_air_opt_rebuild_fn(fn, head(r))
            else:
                return fn

# Relocated from `xa_comp_rec_ty` to keep it < 3000 LOC.
def xa_air_r1_shl_imm_add_p(op, as_, ctx):
    return (
        (
            (
                lambda a0:
                    (
                        lambda a1:
                            (
                                lambda swp:
                                    (
                                        lambda vo:
                                            (
                                                lambda io:
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        lambda di:
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        lambda s, wx:
                                                                                                            (al_bool((s >= 3)) and (al_bool((s <= 12)) and al_bool((al_wrap((wx + s)) <= 62))))
                                                                                                    )(xa_air_v_op_arg1(nth(1, xa_air_inst_args(di))), xa_air_r1_op_sw(nth(0, xa_air_inst_args(di)), ctx[1]))
                                                                                                    if al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, xa_air_inst_args(di)))))
                                                                                                    else None
                                                                                                )
                                                                                                if al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(di))), sym("imm-i"))
                                                                                                else None
                                                                                            )
                                                                                            if al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(di))), sym("var"))
                                                                                            else None
                                                                                        )
                                                                                        if al_num_eq(xa_list_len(xa_air_inst_args(di)), 2)
                                                                                        else None
                                                                                    )
                                                                                    if al_equal(str(xa_air_inst_op(di)), "l.shl")
                                                                                    else None
                                                                                )
                                                                                if (not (di is None))
                                                                                else None
                                                                            )
                                                                    )(ctx[0].get(xa_air_v_op_arg1(vo)))
                                                                    if al_num_eq((xa_air_v_op_arg1(io) & 7), 0)
                                                                    else None
                                                                )
                                                                if al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(io)))
                                                                else None
                                                            )
                                                            if al_eq(xa_air_v_op_tag(io), sym("imm-i"))
                                                            else None
                                                        )
                                                        if al_eq(xa_air_v_op_tag(vo), sym("var"))
                                                        else None
                                                    )
                                            )((a0 if al_truthy(swp) else a1))
                                    )((a1 if al_truthy(swp) else a0))
                            )((
                                    al_equal(op, "l.add") and
                                    (al_eq(xa_air_v_op_tag(a0), sym("imm-i")) and al_eq(xa_air_v_op_tag(a1), sym("var")))
                                ))
                    )(nth(1, as_))
            )(nth(0, as_))
            if al_num_eq(xa_list_len(as_), 2)
            else None
        )
        if (al_equal(op, "l.add") or al_equal(op, "l.sub"))
        else None
    )

# Recursively mark any `imm-sym` (including inside `blk-ref` args and `sw-arm` targets) as address-taken.
# local
def xa_air_r3ip32_collect_ops(ops, fnm, bad_m):
    return xa_air_r3lp_mark_syms(ops, bad_m)

# local
def xa_air_r3ip32_scan_insts(iv: list[Any], i: int, n: int, def_m, vt, calls_m, bad_m):
    if (i >= n):
        return cons(calls_m, bad_m)
    else:
        ins = al_vec_ref(iv, i)
        op = str(xa_air_inst_op(ins))
        as_ = xa_air_inst_args(ins)
        if ((al_equal(op, "call") or al_equal(op, "call.u")) and
            pairp(as_) and
            al_eq(xa_air_v_op_tag(head(as_)), sym("imm-sym"))):
            cnm = str(xa_air_v_op_arg1(head(as_)))
            b1 = xa_air_r3ip32_collect_ops(tail(as_), cnm, bad_m)
            c1 = map_put(calls_m, cnm, cons([tail(as_), def_m, vt], calls_m.get(cnm)))
            return xa_air_r3ip32_scan_insts(iv, al_wrap((i + 1)), n, def_m, vt, c1, b1)
        else:
            return xa_air_r3ip32_scan_insts(iv, al_wrap((i + 1)), n, def_m, vt, calls_m, xa_air_r3ip32_collect_ops(as_, "", bad_m))

# local
def xa_air_r3ip32_scan_blks(blocks: list[Any], b: int, nb: int, def_m, vt, calls_m, bad_m):
    if (b >= nb):
        return cons(calls_m, bad_m)
    else:
        blk = al_vec_ref(blocks, b)
        iv = xa_air_blk_insts(blk)
        tm = xa_air_blk_term(blk)
        r1 = xa_air_r3ip32_scan_insts(iv, 0, al_len(iv), def_m, vt, calls_m, bad_m)
        cm1 = head(r1)
        bm1 = tail(r1)
        if (tm is None):
            return xa_air_r3ip32_scan_blks(blocks, al_wrap((b + 1)), nb, def_m, vt, cm1, bm1)
        else:
            top = str(xa_air_term_op(tm))
            tas = xa_air_term_args(tm)
            if ((al_equal(top, "tailcall") or al_equal(top, "tailcall.u")) and
                pairp(tas) and
                al_eq(xa_air_v_op_tag(head(tas)), sym("imm-sym"))):
                cnm = str(xa_air_v_op_arg1(head(tas)))
                bm2 = xa_air_r3ip32_collect_ops(tail(tas), cnm, bm1)
                cm2 = map_put(cm1, cnm, cons([tail(tas), def_m, vt], cm1.get(cnm)))
                return xa_air_r3ip32_scan_blks(blocks, al_wrap((b + 1)), nb, def_m, vt, cm2, bm2)
            else:
                return xa_air_r3ip32_scan_blks(blocks, al_wrap((b + 1)), nb, def_m, vt, cm1, xa_air_r3ip32_collect_ops(tas, "", bm1))

# local
def xa_air_r3ip32_scan_fns(fns, calls_m, bad_m):
    if (fns is None):
        return cons(calls_m, bad_m)
    else:
        fn = head(fns)
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        def_m = nth(0, xa_air_r1_scan_blks(blocks, 0, nb, {}, {}, {}, {}))
        r = xa_air_r3ip32_scan_blks(blocks, 0, nb, def_m, xa_air_fn_valtbl(fn), calls_m, bad_m)
        return xa_air_r3ip32_scan_fns(tail(fns), head(r), tail(r))

# local
def xa_air_r3ip32_sites_ok(sites, pos: int, np: int):
    if (sites is None):
        return True
    else:
        s = head(sites)
        cargs = nth(0, s)
        if (al_num_eq(xa_list_len(cargs), np) and
            al_truthy(xa_air_r3i32_op_ok_p(nth(pos, cargs), "", nth(1, s), nth(2, s)))):
            return xa_air_r3ip32_sites_ok(tail(sites), pos, np)
        else:
            return None

# local
def xa_air_r3ip32_rw_ps(ps, pos: int, np: int, b0name, blocks: list[Any], sites, def_m, vt, acc, chg):
    if (ps is None):
        return cons(reverse(acc), chg)
    else:
        p = head(ps)
        pn = xa_air_v_param_name(p)
        pt = str(xa_air_v_param_type(p))
        fs = xa_air_v_param_facts(p)
        need = (
            (
                al_bool((xa_air_opt_bw_range_fact(fs) is None))
                if al_truthy(xa_air_v_has_fact_p(fs, "fix"))
                else None
            )
            if al_equal(pt, "val")
            else None
        )
        eds = (xa_air_uiv_in_edges(blocks, 0, al_len(blocks), b0name, pos, None) if al_truthy(need) else None)
        ok = (
            (
                (True if (eds is None) else xa_air_r3i32_all_eds_ok(eds, pn, def_m, vt))
                if al_truthy(xa_air_r3ip32_sites_ok(sites, pos, np))
                else None
            )
            if al_truthy(need)
            else None
        )
        np1 = (
            [pn, xa_air_v_param_type(p), cons(["range", -2147483648, 2147483647], fs)]
            if al_truthy(ok)
            else p
        )
        return xa_air_r3ip32_rw_ps(tail(ps), al_wrap((pos + 1)), np, b0name, blocks, sites, def_m, vt, cons(np1, acc), (chg if al_truthy(chg) else ok))

# local
def xa_air_r3ip32_apply_fns(fns, ptw_m, calls_m, bad_m, acc, chg):
    if (fns is None):
        return cons(reverse(acc), chg)
    else:
        fn = head(fns)
        nm = xa_air_fn_name(fn)
        at = xa_air_fn_attrs(fn)
        sites = calls_m.get(nm)
        ok0 = (
            (
                (
                    pairp(sites) and
                    (
                        al_bool((not (nm in bad_m))) and
                        (
                            al_bool((not al_truthy(xa_air_v_has_attr_p(at, "entry")))) and
                            (
                                al_bool((not al_truthy(xa_air_v_has_attr_p(at, "ffi-export")))) and
                                al_bool((not al_truthy(xa_air_v_has_attr_p(at, "wproof-body"))))
                            )
                        )
                    )
                )
                if al_truthy(xa_air_opt_loop_enabled_p(fn))
                else None
            )
            if (nm in ptw_m)
            else None
        )
        nfn = (
            fn
            if (not al_truthy(ok0))
            else (
                lambda blocks:
                    (
                        lambda nb:
                            (
                                fn
                                if (nb < 1)
                                else (
                                    lambda b0:
                                        (
                                            lambda fps:
                                                (
                                                    lambda bps:
                                                        (
                                                            fn
                                                            if (not al_num_eq(xa_list_len(fps), xa_list_len(bps)))
                                                            else (
                                                                lambda def_m:
                                                                    (
                                                                        lambda pr:
                                                                            (
                                                                                fn
                                                                                if (not al_truthy(tail(pr)))
                                                                                else (
                                                                                    lambda nb0:
                                                                                        (
                                                                                            lambda nblks:
                                                                                                (
                                                                                                    lambda fn1:
                                                                                                        xa_air_opt_rebuild_fn(fn1, nblks)
                                                                                                )(xa_air_mk_fn(
                                                                                                        nm,
                                                                                                        head(pr),
                                                                                                        xa_air_fn_rets(fn),
                                                                                                        xa_air_fn_effects(fn),
                                                                                                        xa_air_fn_caps(fn),
                                                                                                        nblks,
                                                                                                        xa_air_fn_valtbl(fn),
                                                                                                        xa_air_fn_valord(fn),
                                                                                                        xa_air_fn_blkidx(fn),
                                                                                                        xa_air_fn_attrs(fn)
                                                                                                    ))
                                                                                        )(xa_air_r2_apply_edits(blocks, 0, nb, map_put({}, 0, nb0), None))
                                                                                )(xa_air_mk_blk(
                                                                                        0,
                                                                                        xa_air_blk_name(b0),
                                                                                        head(pr),
                                                                                        xa_air_blk_insts(b0),
                                                                                        xa_air_blk_term(b0),
                                                                                        xa_air_blk_attrs(b0)
                                                                                    ))
                                                                            )
                                                                    )(xa_air_r3ip32_rw_ps(bps, 0, xa_list_len(bps), str(xa_air_blk_name(b0)), blocks, sites, def_m, xa_air_fn_valtbl(fn), None, None))
                                                            )(nth(0, xa_air_r1_scan_blks(blocks, 0, nb, {}, {}, {}, {})))
                                                        )
                                                )(xa_air_blk_params(b0))
                                        )(xa_air_fn_params(fn))
                                )(blocks[0])
                            )
                    )(al_len(blocks))
            )(xa_air_fn_blocks(fn))
        )
        return xa_air_r3ip32_apply_fns(tail(fns), ptw_m, calls_m, bad_m, cons(nfn, acc), (chg if al_truthy(chg) else al_bool((not al_eq(nfn, fn)))))

# local
def xa_air_r3ip32_rounds(fns, ptw_m, rem: int):
    if ((rem <= 0) or al_num_eq(al_len(ptw_m), 0)):
        return fns
    else:
        sr = xa_air_r3ip32_scan_fns(fns, {}, {})
        if al_num_eq(al_len(head(sr)), 0):
            return fns
        else:
            r = xa_air_r3ip32_apply_fns(fns, ptw_m, head(sr), tail(sr), None, None)
            if (not al_truthy(tail(r))):
                return fns
            else:
                return xa_air_r3ip32_rounds(head(r), ptw_m, al_wrap((rem - 1)))

def xa_air_opt_r3_ipa_i32_pwf_fns(fns):
    return xa_air_r3ip32_rounds(fns, xa_air_r3_ptw_twins_map(fns), 4)

# R3-W4D: Struct-in-Array Bounds-Check Window Fast-Path Guarding (`(base+k_min) <u (L-span)` ==> `(base+k) <u L` in Z/2^64Z).
# local
def xa_air_r3wg_base_off(v, def_m):
    ins = def_m.get(v)
    if ((not (ins is None)) and al_equal(str(xa_air_inst_op(ins)), "l.add")):
        as_ = xa_air_inst_args(ins)
        if (al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) and
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_)))) and
            (xa_air_v_op_arg1(nth(1, as_)) >= 0) and
            (xa_air_v_op_arg1(nth(1, as_)) <= 64)):
            return cons(xa_air_v_op_arg1(nth(0, as_)), xa_air_v_op_arg1(nth(1, as_)))
        elif (al_num_eq(xa_list_len(as_), 2) and
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("imm-i")) and
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(0, as_)))) and
            (xa_air_v_op_arg1(nth(0, as_)) >= 0) and
            (xa_air_v_op_arg1(nth(0, as_)) <= 64)):
            return cons(xa_air_v_op_arg1(nth(1, as_)), xa_air_v_op_arg1(nth(0, as_)))
        else:
            return cons(v, 0)
    else:
        return cons(v, 0)

# Scan all `l.ult` sites in `blocks[b..nb)` belonging to `dset` matching `(base, lk)`; returns `(list cnt kmin kmax)`.
# local
def xa_air_r3wg_scan_dom(blocks: list[Any], b: int, nb: int, dset, base, lk, def_m, len_m, cnt: int, kmin: int, kmax: int):
    if (b >= nb):
        return [cnt, kmin, kmax]
    elif ((not (b in dset)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "cold"))):
        return xa_air_r3wg_scan_dom(blocks, al_wrap((b + 1)), nb, dset, base, lk, def_m, len_m, cnt, kmin, kmax)
    else:
        iv = xa_air_blk_insts(al_vec_ref(blocks, b))
        r = xa_air_r3wg_scan_is(iv, 0, al_len(iv), base, lk, def_m, len_m, cnt, kmin, kmax)
        return xa_air_r3wg_scan_dom(blocks, al_wrap((b + 1)), nb, dset, base, lk, def_m, len_m, nth(0, r), nth(1, r), nth(2, r))

# local
def xa_air_r3wg_scan_is(iv: list[Any], i: int, n: int, base, lk, def_m, len_m, cnt: int, kmin: int, kmax: int):
    if (i >= n):
        return [cnt, kmin, kmax]
    else:
        ins = al_vec_ref(iv, i)
        as_ = xa_air_inst_args(ins)
        hit = (
            al_equal(str(xa_air_inst_op(ins)), "l.ult") and
            (
                al_bool(al_num_eq(xa_list_len(as_), 2)) and
                (
                    al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
                    al_equal(xa_air_r3wc_lim_key(nth(1, as_), len_m), lk)
                )
            )
        )
        bo = (xa_air_r3wg_base_off(xa_air_v_op_arg1(nth(0, as_)), def_m) if al_truthy(hit) else None)
        if (al_truthy(hit) and al_equal(head(bo), base)):
            k = tail(bo)
            return xa_air_r3wg_scan_is(iv, al_wrap((i + 1)), n, base, lk, def_m, len_m, al_wrap((cnt + 1)), (k if (al_num_eq(cnt, 0) or (k < kmin)) else kmin), (k if (al_num_eq(cnt, 0) or (k > kmax)) else kmax))
        else:
            return xa_air_r3wg_scan_is(iv, al_wrap((i + 1)), n, base, lk, def_m, len_m, cnt, kmin, kmax)

# Collect `dset` (all blocks dominated by `b0`) and verify no handler/inst-tgts inside `dset` and <= 900 blocks.
# Inner `loop-header`s strictly dominated by `b0` have all their back-edges inside `dset` and rename cleanly in `bset-n`.
# local
def xa_air_r3wg_dom_set(blocks: list[Any], b: int, nb: int, b0: int, idom, inst_tgts, acc, n: int):
    if (n > 1500):
        return None
    elif (b >= nb):
        return cons(acc, n)
    elif (not al_truthy(xa_air_r1_dom_p(b0, b, idom, nb))):
        return xa_air_r3wg_dom_set(blocks, al_wrap((b + 1)), nb, b0, idom, inst_tgts, acc, n)
    else:
        blk = al_vec_ref(blocks, b)
        at = xa_air_blk_attrs(blk)
        if (al_truthy(xa_air_v_has_attr_p(at, "handler")) or (str(xa_air_blk_name(blk)) in inst_tgts)):
            return None
        else:
            return xa_air_r3wg_dom_set(blocks, al_wrap((b + 1)), nb, b0, idom, inst_tgts, map_put(acc, b, True), al_wrap((n + 1)))

# Collect all SSA defs & block names in `bids`, excluding `b0`'s prefix `0..split-idx-1` and `b0`'s params.
# local
def xa_air_r3wg_dset(bids, b0: int, sp: int, blocks, dset, bset_n):
    if (bids is None):
        return cons(dset, bset_n)
    else:
        b = head(bids)
        blk = al_vec_ref(blocks, b)
        iv = xa_air_blk_insts(blk)
        d1 = (
            xa_air_opt_loop_dset_insts(iv, sp, al_len(iv), dset)
            if al_num_eq(b, b0)
            else xa_air_opt_loop_dset(xa_air_blk_params(blk), xa_air_opt_loop_dset_insts(iv, 0, al_len(iv), dset))
        )
        return xa_air_r3wg_dset(tail(bids), b0, sp, blocks, d1, map_put(bset_n, str(xa_air_blk_name(blk)), True))

# Find first `l.ult` in `b0` on `(base, lim)` where `base` & `lim` are defined strictly before `idx` (or in strict dominator of `b0`).
# local
def xa_air_r3wg_b0_ult(iv: list[Any], i: int, n: int, b0: int, dpos_m, idom, nb: int, def_m, len_m):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(iv, i)
        as_ = xa_air_inst_args(ins)
        ok = (
            al_equal(str(xa_air_inst_op(ins)), "l.ult") and
            (al_bool(al_num_eq(xa_list_len(as_), 2)) and al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")))
        )
        lk = (xa_air_r3wc_lim_key(nth(1, as_), len_m) if al_truthy(ok) else None)
        if (lk is None):
            return xa_air_r3wg_b0_ult(iv, al_wrap((i + 1)), n, b0, dpos_m, idom, nb, def_m, len_m)
        else:
            bo = xa_air_r3wg_base_off(xa_air_v_op_arg1(nth(0, as_)), def_m)
            base = head(bo)
            lim = nth(1, as_)
            bp = dpos_m.get(base)
            b_avail = (
                True
                if (bp is None)
                else (
                    True
                    if (al_num_eq(head(bp), b0) and (tail(bp) < i))
                    else (xa_air_r1_dom_p(head(bp), b0, idom, nb) if (not al_num_eq(head(bp), b0)) else None)
                )
            )
            lp = (dpos_m.get(xa_air_v_op_arg1(lim)) if al_eq(xa_air_v_op_tag(lim), sym("var")) else None)
            l_avail = (
                True
                if (not al_eq(xa_air_v_op_tag(lim), sym("var")))
                else (
                    True
                    if (lp is None)
                    else (
                        True
                        if (al_num_eq(head(lp), b0) and (tail(lp) < i))
                        else (xa_air_r1_dom_p(head(lp), b0, idom, nb) if (not al_num_eq(head(lp), b0)) else None)
                    )
                )
            )
            if (al_truthy(b_avail) and al_truthy(l_avail)):
                b_dom = (
                    True
                    if (bp is None)
                    else (xa_air_r1_dom_p(head(bp), b0, idom, nb) if (not al_num_eq(head(bp), b0)) else None)
                )
                l_dom = (
                    True
                    if (not al_eq(xa_air_v_op_tag(lim), sym("var")))
                    else (
                        True
                        if (lp is None)
                        else (xa_air_r1_dom_p(head(lp), b0, idom, nb) if (not al_num_eq(head(lp), b0)) else None)
                    )
                )
                pfx = xa_air_opt_licm_sink_pfx(iv, 0, n)
                return [(pfx if (al_truthy(b_dom) and al_truthy(l_dom)) else i), base, lim, lk]
            else:
                return xa_air_r3wg_b0_ult(iv, al_wrap((i + 1)), n, b0, dpos_m, idom, nb, def_m, len_m)

# Find best candidate `(list b0 sp base lim lk kmin kmax dset cnt)` in RPO order (`cnt >= 3`, or `cnt >= 2` for const `L` / `span <= 8`).
# local
def xa_air_r3wg_pick(rpo, fn, blocks, idom, inst_tgts, dpos_m, def_m, len_m, best):
    if (rpo is None):
        return best
    else:
        b0 = head(rpo)
        blk = al_vec_ref(blocks, b0)
        at = xa_air_blk_attrs(blk)
        nb = al_len(blocks)
        if (al_num_eq(b0, 0) or
            al_truthy(xa_air_v_has_attr_p(at, "loop-header")) or
            al_truthy(xa_air_v_has_attr_p(at, "handler")) or
            al_truthy(xa_air_v_has_attr_p(at, "cold")) or
            al_truthy(xa_air_v_has_attr_p(at, "r3wg-done")) or
            (str(xa_air_blk_name(blk)) in inst_tgts)):
            return xa_air_r3wg_pick(tail(rpo), fn, blocks, idom, inst_tgts, dpos_m, def_m, len_m, best)
        else:
            iv = xa_air_blk_insts(blk)
            u = xa_air_r3wg_b0_ult(iv, 0, al_len(iv), b0, dpos_m, idom, nb, def_m, len_m)
            if (u is None):
                return xa_air_r3wg_pick(tail(rpo), fn, blocks, idom, inst_tgts, dpos_m, def_m, len_m, best)
            else:
                sp = nth(0, u)
                base = nth(1, u)
                lim = nth(2, u)
                lk = nth(3, u)
                dsr = xa_air_r3wg_dom_set(blocks, 0, nb, b0, idom, inst_tgts, {}, 0)
                sc = (
                    None
                    if (dsr is None)
                    else xa_air_r3wg_scan_dom(blocks, 0, nb, head(dsr), base, lk, def_m, len_m, 0, 0, 0)
                )
                cnt = (0 if (sc is None) else nth(0, sc))
                kmin = (0 if (sc is None) else nth(1, sc))
                kmax = (0 if (sc is None) else nth(2, sc))
                span = al_wrap((kmax - kmin))
                lim_ok = (
                    al_bool((not al_eq(xa_air_v_op_tag(lim), sym("imm-i")))) or
                    al_bool((xa_air_v_op_arg1(lim) > span))
                )
                min_cnt = (8 if ((not (dsr is None)) and (tail(dsr) > 400)) else (4 if ((not (dsr is None)) and (tail(dsr) > 120)) else 3))
                db = (
                    xa_air_r3wg_dset(map_keys(head(dsr)), b0, sp, blocks, {}, {})
                    if (al_truthy(lim_ok) and (cnt >= min_cnt) and (span <= 32))
                    else None
                )
                ok = (
                    (
                        xa_air_r2u_facts_clean_p(fn, blocks, head(db))
                        if al_truthy(xa_air_r2u_no_esc(blocks, 0, nb, head(dsr), head(db)))
                        else None
                    )
                    if (not (db is None))
                    else None
                )
                nbest = (
                    [b0, sp, base, lim, lk, kmin, kmax, head(dsr), cnt, head(db), tail(db)]
                    if (al_truthy(ok) and ((best is None) or (cnt > nth(8, best))))
                    else best
                )
                return xa_air_r3wg_pick(tail(rpo), fn, blocks, idom, inst_tgts, dpos_m, def_m, len_m, nbest)

# Rewrite instructions in a cloned fast block: fold any `(l.ult (base + k) L)` with `kmin <= k <= kmax` to `(l.eq 0 0)`!
# local
def xa_air_r3wg_fold_is(iv: list[Any], i: int, n: int, base, lk, kmin: int, kmax: int, def_m, len_m, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = al_vec_ref(iv, i)
        as_ = xa_air_inst_args(ins)
        ds = xa_air_inst_dsts(ins)
        hit = (
            al_equal(str(xa_air_inst_op(ins)), "l.ult") and
            (
                pairp(ds) and
                (
                    al_bool((tail(ds) is None)) and
                    (
                        al_bool(al_num_eq(xa_list_len(as_), 2)) and
                        (
                            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) and
                            al_equal(xa_air_r3wc_lim_key(nth(1, as_), len_m), lk)
                        )
                    )
                )
            )
        )
        bo = (xa_air_r3wg_base_off(xa_air_v_op_arg1(nth(0, as_)), def_m) if al_truthy(hit) else None)
        fold = (
            (al_equal(head(bo), base) and (al_bool((tail(bo) >= kmin)) and al_bool((tail(bo) <= kmax))))
            if al_truthy(hit)
            else None
        )
        nins = (
            xa_air_mk_inst(
                ds,
                "l.eq",
                [[sym("imm-i"), 0], [sym("imm-i"), 0]],
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            )
            if al_truthy(fold)
            else ins
        )
        return xa_air_r3wg_fold_is(iv, al_wrap((i + 1)), n, base, lk, kmin, kmax, def_m, len_m, cons(nins, acc))

# local
def xa_air_r3wg_clone_blks(bids, b0: int, sp: int, blocks, vren, bset_n, sfx, base, lk, kmin: int, kmax: int, def_m, len_m, acc):
    if (bids is None):
        return reverse(acc)
    else:
        b = head(bids)
        blk = al_vec_ref(blocks, b)
        iv0 = xa_air_blk_insts(blk)
        iv1 = (xa_air_r1_vec_slice(iv0, sp, al_len(iv0), None) if al_num_eq(b, b0) else iv0)
        iv2 = xa_air_r3wg_fold_is(iv1, 0, al_len(iv1), base, lk, kmin, kmax, def_m, len_m, None)
        nis = xa_air_r2u_ren_insts(iv2, 0, al_len(iv2), vren, bset_n, "", "", sfx, None)
        nps = (None if al_num_eq(b, b0) else xa_air_r2u_ren_dsts(xa_air_blk_params(blk), vren, None))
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
        nat = (cons("r3wg-done", xa_air_blk_attrs(blk)) if al_num_eq(b, b0) else xa_air_blk_attrs(blk))
        return xa_air_r3wg_clone_blks(tail(bids), b0, sp, blocks, vren, bset_n, sfx, base, lk, kmin, kmax, def_m, len_m, cons(xa_air_mk_blk(-1, (str(xa_air_blk_name(blk)) + sfx), nps, nis, ntm, nat), acc))

# local
def xa_air_r3wg_mark_cold(blocks: list[Any], b: int, nb: int, b0: int, hb: int, h_is, dset, nb0, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        nblk = (nb0 if al_num_eq(b, b0) else ((
            lambda iv:
                xa_air_mk_blk(
                    b,
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    xa_air_opt_licm_vec_append(iv, 0, al_len(iv), h_is, None),
                    xa_air_blk_term(blk),
                    xa_air_blk_attrs(blk)
                )
        )(xa_air_blk_insts(blk)) if al_num_eq(b, hb) else ((
            lambda at:
                xa_air_mk_blk(
                    b,
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    xa_air_blk_insts(blk),
                    xa_air_blk_term(blk),
                    (at if al_truthy(xa_air_v_has_attr_p(at, "cold")) else cons("cold", at))
                )
        )(xa_air_blk_attrs(blk)) if (b in dset) else blk)))
        return xa_air_r3wg_mark_cold(blocks, al_wrap((b + 1)), nb, b0, hb, h_is, dset, nb0, cons(nblk, acc))

# local
def xa_air_r3wg_once(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    at = xa_air_fn_attrs(fn)
    if ((not al_truthy(xa_air_opt_loop_enabled_p(fn))) or
        al_truthy(xa_air_v_has_attr_p(at, "opt-size")) or
        al_truthy(xa_air_v_has_attr_p(at, "wproof-body")) or
        (nb < 6) or
        (nb > 2400) or
        al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb))):
        return fn
    else:
        bi = xa_air_fn_blkidx(fn)
        vt = xa_air_fn_valtbl(fn)
        pri = xa_air_opt_blks_pri(blocks, bi)
        rpo = nth(1, pri)
        idom = nth(2, pri)
        if (not al_num_eq(xa_list_len(rpo), nb)):
            return fn
        else:
            it = xa_air_dbp_inst_tgts_blks(blocks, 0, nb, {})
            sc = xa_air_r1_scan_blks(blocks, 0, nb, {}, {}, {}, {})
            len_m = xa_air_bp_objlen_def_blk(blocks, 0, nb, vt, {})
            hit = xa_air_r3wg_pick(rpo, fn, blocks, idom, it, nth(1, sc), nth(0, sc), len_m, None)
            if (hit is None):
                return fn
            else:
                b0 = nth(0, hit)
                sp = nth(1, hit)
                base = nth(2, hit)
                lim = nth(3, hit)
                lk = nth(4, hit)
                kmin = nth(5, hit)
                kmax = nth(6, hit)
                dset = nth(7, hit)
                defset = nth(9, hit)
                bset_n = nth(10, hit)
                span = al_wrap((kmax - kmin))
                blk0 = al_vec_ref(blocks, b0)
                b0nm = str(xa_air_blk_name(blk0))
                iv0 = xa_air_blk_insts(blk0)
                snm = xa_air_opt_loop_fresh_blk((b0nm + "_wgs"), "", b0, bi, {})
                anm = xa_air_opt_loop_fresh_blk("_wg_a", "", b0, vt, {})
                gnm = xa_air_opt_loop_fresh_blk("_wg_g", "", b0, vt, map_put({}, anm, True))
                dnm = xa_air_opt_loop_fresh_blk("_wg_d", "", b0, vt, map_put(map_put({}, anm, True), gnm, True))
                lnm = xa_air_opt_loop_fresh_blk(
                    "_wg_l",
                    "",
                    b0,
                    vt,
                    map_put(map_put(map_put({}, anm, True), gnm, True), dnm, True)
                )
                cnm = xa_air_opt_loop_fresh_blk(
                    "_wg_c",
                    "",
                    b0,
                    vt,
                    map_put(map_put(map_put(map_put({}, anm, True), gnm, True), dnm, True), lnm, True)
                )
                vt1 = map_put(map_put(map_put(map_put(map_put(vt, anm, True), gnm, True), dnm, True), lnm, True), cnm, True)
                bi1 = map_put(bi, snm, True)
                sfx = xa_air_r2_pick_sfx("_wgf", map_keys(defset), map_keys(bset_n), vt1, bi1, 0)
                vren = xa_air_r2u_build_vren(map_keys(defset), sfx, {})
                fnm = (b0nm + sfx)
                a_op = ([sym("var"), base] if al_num_eq(kmin, 0) else [sym("var"), anm])
                a_is = (
                    None
                    if al_num_eq(kmin, 0)
                    else [
                        xa_air_mk_inst(
                            [[anm, "i64"]],
                            "l.add",
                            [[sym("var"), base], [sym("imm-i"), kmin]],
                            None,
                            None,
                            None
                        )
                    ]
                )
                is_imm = al_eq(xa_air_v_op_tag(lim), sym("imm-i"))
                l_op = ([sym("imm-i"), (al_wrap((xa_air_v_op_arg1(lim) - span)) if (xa_air_v_op_arg1(lim) >= span) else 0)] if al_truthy(is_imm) else (lim if al_num_eq(span, 0) else [sym("var"), lnm]))
                l_is = (
                    None
                    if (al_truthy(is_imm) or al_num_eq(span, 0))
                    else [
                        xa_air_mk_inst([[gnm, "b1"]], "l.uge", [lim, [sym("imm-i"), span]], None, None, None),
                        xa_air_mk_inst([[dnm, "i64"]], "l.sub", [lim, [sym("imm-i"), span]], None, None, None),
                        xa_air_mk_inst(
                            [[lnm, "i64"]],
                            "l.select",
                            [[sym("var"), gnm], [sym("var"), dnm], [sym("imm-i"), 0]],
                            None,
                            None,
                            None
                        )
                    ]
                )
                lp = (
                    (nth(1, sc)).get(xa_air_v_op_arg1(lim))
                    if ((not (l_is is None)) and al_eq(xa_air_v_op_tag(lim), sym("var")))
                    else None
                )
                hb = (
                    head(lp)
                    if ((not (lp is None)) and
                        (not al_num_eq(head(lp), b0)) and
                        (not (head(lp) in dset)) and
                        al_truthy(xa_air_r1_dom_p(head(lp), b0, idom, nb)))
                    else -1
                )
                b0_lis = (None if (hb >= 0) else l_is)
                c_is = [xa_air_mk_inst([[cnm, "b1"]], "l.ult", [a_op, l_op], None, None, None)]
                pre_is = reverse(xa_air_opt_gvn_prefix(iv0, 0, sp, None))
                nb0 = xa_air_mk_blk(
                    b0,
                    xa_air_blk_name(blk0),
                    xa_air_blk_params(blk0),
                    xa_air_list_to_vec(xa_append_fast(pre_is, xa_append_fast(a_is, xa_append_fast(b0_lis, c_is)))),
                    xa_air_mk_term(
                        "br",
                        [[sym("var"), cnm], [sym("blk-ref"), fnm, None], [sym("blk-ref"), snm, None]],
                        None,
                        None
                    ),
                    cons("r3wg-done", xa_air_blk_attrs(blk0))
                )
                sblk = xa_air_mk_blk(
                    -1,
                    snm,
                    None,
                    xa_air_r1_vec_slice(iv0, sp, al_len(iv0), None),
                    xa_air_blk_term(blk0),
                    cons("cold", cons("r3wg-done", xa_air_blk_attrs(blk0)))
                )
                fblks = xa_air_r3wg_clone_blks(map_keys(dset), b0, sp, blocks, vren, bset_n, sfx, base, lk, kmin, kmax, nth(0, sc), len_m, None)
                blks1 = xa_air_r3wg_mark_cold(blocks, 0, nb, b0, hb, l_is, dset, nb0, None)
                blks2 = xa_air_opt_l_append_blks(blks1, 0, nb, cons(sblk, fblks), None)
                return xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn, blks2))

# local
def xa_air_r3wg_rounds(fn, rem: int):
    if (rem <= 0):
        return fn
    else:
        f1 = xa_air_r3wg_once(fn)
        if al_eq(f1, fn):
            return fn
        else:
            return xa_air_r3wg_rounds(f1, al_wrap((rem - 1)))

def xa_air_opt_r3_win_guard_fn(fn):
    return xa_air_r3wg_rounds(fn, 8)

