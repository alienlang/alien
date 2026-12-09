# [Alien pure view (python) | 147 fns, 0 structs | 0 effectful]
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

# Finds the instruction index defining SSA variable `nm` in `insts`, or -1.
def xa_air_ipa_find_def_idx(insts, i: int, n: int, nm):
    if (i >= n):
        return -1
    elif al_equal(xa_air_sroa_dst1(al_vec_ref(insts, i)), nm):
        return i
    else:
        return xa_air_ipa_find_def_idx(insts, al_wrap((i + 1)), n, nm)

# Resolves `opnd` to a constant symbol name if defined in `fn` by `(h.const (sym S))`, else nil.
def xa_air_ipa_const_sym_of(opnd, fn):
    if (not al_eq(xa_air_v_op_tag(opnd), sym("var"))):
        return None
    else:
        ve = xa_air_fn_valtbl(fn).get(xa_air_v_op_arg1(opnd))
        if ((ve is None) or (not al_equal(nth(5, ve), "h.const"))):
            return None
        else:
            ins = al_vec_ref(xa_air_blk_insts(al_vec_ref(xa_air_fn_blocks(fn), nth(3, ve))), nth(4, ve))
            args = xa_air_inst_args(ins)
            if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))):
                return str(xa_air_v_op_arg1(head(args)))
            else:
                return None

# Scans the instructions between `alloc-idx+1` and `tag-idx-1` for the stores of raw struct `pnm` whose `nf` fields
# have type `fty`. Returns `(sym-name slots-map del-map store-cnt)` or nil on any other use.
def xa_air_ipa_scan_raw_stores(insts, i: int, end: int, pnm, nf: int, fty, fn, sym_nm, slots, dels, scnt: int):
    if (i >= end):
        if ((not (sym_nm is None)) and al_num_eq(al_len(slots), nf) and al_num_eq(scnt, al_wrap((nf + 1)))):
            return [sym_nm, slots, dels, scnt]
        else:
            return None
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        p_used = xa_air_ipa_ops_ref_p(args, map_put({}, pnm, True))
        if (not al_truthy(p_used)):
            return xa_air_ipa_scan_raw_stores(insts, al_wrap((i + 1)), end, pnm, nf, fty, fn, sym_nm, slots, dels, scnt)
        elif (not (al_equal(op, "l.store") and
            al_num_eq(xa_list_len(args), 4) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(1, args)), pnm) and
            (not al_truthy(xa_air_ipa_ops_ref_p([nth(3, args)], map_put({}, pnm, True)))))):
            return None
        else:
            sty = xa_air_sroa_imm_type(nth(0, args))
            off = xa_air_sroa_imm_int(nth(2, args))
            val_op = nth(3, args)
            if (al_equal(sty, "val") and (not (off is None)) and al_num_eq(off, 8) and (sym_nm is None)):
                sn = xa_air_ipa_const_sym_of(val_op, fn)
                if (sn is None):
                    return None
                else:
                    return xa_air_ipa_scan_raw_stores(insts, al_wrap((i + 1)), end, pnm, nf, fty, fn, sn, slots, map_put(dels, i, True), al_wrap((scnt + 1)))
            elif (al_equal(sty, fty) and
                (not (off is None)) and
                (off >= 16) and
                al_num_eq((al_wrap((off - 16)) % 8), 0)):
                slot = al_wrap((al_wrap((off - 16)) // 8))
                if ((slot < 0) or (slot >= nf) or (slot in slots)):
                    return None
                else:
                    return xa_air_ipa_scan_raw_stores(insts, al_wrap((i + 1)), end, pnm, nf, fty, fn, sym_nm, map_put(slots, slot, val_op), map_put(dels, i, True), al_wrap((scnt + 1)))
            else:
                return None

# Collects ordered slot operands `0..nf-1` from `slots-map`.
def xa_air_ipa_slots_list(slots, k: int, nf: int, acc):
    if (k >= nf):
        return reverse(acc)
    else:
        return xa_air_ipa_slots_list(slots, al_wrap((k + 1)), nf, cons(slots.get(k), acc))

# Recognizes a fresh raw `i64` (header subtag 152) or `f64` (120) struct of 1..4 fields tagged at `tag-idx` of
# `insts`, returning the site record `('raw fops fty (size hdr sym) nil dels)` or nil.
def xa_air_ipa_match_raw_ret(insts, tag_idx: int, tag_ins, fn, use_cnt):
    targs = xa_air_inst_args(tag_ins)
    if (not (al_num_eq(xa_list_len(targs), 2) and
        al_eq(xa_air_v_op_tag(head(targs)), sym("var")) and
        al_equal(xa_air_sroa_imm_int(nth(1, targs)), 5))):
        return None
    else:
        pnm = xa_air_v_op_arg1(head(targs))
        aidx = xa_air_ipa_find_def_idx(insts, 0, tag_idx, pnm)
        if (aidx < 0):
            return None
        else:
            ains = al_vec_ref(insts, aidx)
            aop = str(xa_air_inst_op(ains))
            aargs = xa_air_inst_args(ains)
            sz = (
                xa_air_sroa_imm_int(nth(0, aargs))
                if (al_equal(aop, "l.alloc") and al_num_eq(xa_list_len(aargs), 2))
                else None
            )
            hdr = (xa_air_sroa_imm_int(nth(1, aargs)) if (not (sz is None)) else None)
            sub = (-1 if (hdr is None) else (hdr & 255))
            fty = ("i64" if al_num_eq(sub, 152) else ("f64" if al_num_eq(sub, 120) else None))
            nf = (
                al_wrap((al_wrap((sz - 16)) // 8))
                if ((not (sz is None)) and (sz >= 24) and al_num_eq((al_wrap((sz - 16)) % 8), 0))
                else -1
            )
            if ((nf < 1) or
                (nf > 4) or
                (fty is None) or
                (not al_num_eq(xa_air_ipa_get_cnt(use_cnt, pnm), al_wrap((nf + 2))))):
                return None
            else:
                sr = xa_air_ipa_scan_raw_stores(insts, al_wrap((aidx + 1)), tag_idx, pnm, nf, fty, fn, None, {}, map_put(map_put({}, aidx, True), tag_idx, True), 0)
                if (sr is None):
                    return None
                else:
                    return [
                        sym("raw"),
                        xa_air_ipa_slots_list(nth(1, sr), 0, nf, None),
                        fty,
                        [sz, hdr, nth(0, sr)],
                        None,
                        nth(2, sr)
                    ]

# True when `ops` are exactly `(var p)` of the parameters `ps`, in order.
def xa_air_ipa_ops_are_params_p(ops, ps):
    if ((ops is None) and (ps is None)):
        return True
    elif ((ops is None) or (ps is None)):
        return None
    elif (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) and
        al_equal(xa_air_v_op_arg1(head(ops)), xa_air_v_param_name(head(ps)))):
        return xa_air_ipa_ops_are_params_p(tail(ops), tail(ps))
    else:
        return None

# Return-join role of block `b` for `n` return slots: `t` for a root (an instruction-free, non-entry, non-handler block
# of `n` parameters whose `ret` returns exactly them), the parent block name for an inner join (one that `jump`s
# exactly its parameters to another block), or nil.
def xa_air_ipa_rj_role(blk, b: int, n: int):
    term = xa_air_blk_term(blk)
    op = ("" if (term is None) else str(xa_air_term_op(term)))
    ps = xa_air_blk_params(blk)
    targs = (None if (term is None) else xa_air_term_args(term))
    if (al_num_eq(b, 0) or
        (al_len(xa_air_blk_insts(blk)) > 0) or
        (not al_num_eq(xa_list_len(ps), n)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))):
        return None
    elif al_equal(op, "ret"):
        if al_truthy(xa_air_ipa_ops_are_params_p(targs, ps)):
            return True
        else:
            return None
    elif (al_equal(op, "jump") and
        pairp(targs) and
        (tail(targs) is None) and
        al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")) and
        al_truthy(xa_air_ipa_ops_are_params_p(xa_air_v_op_arg2(head(targs)), ps))):
        return xa_air_v_op_arg1(head(targs))
    else:
        return None

# Records each block-reference target of the operands `ops` of block `b` in `inc` (name -> list of `(b kind args)`,
# `kind` 'j for a `jump` and 'o for any other terminator or instruction).
def xa_air_ipa_inc_ops(ops, b: int, kind, inc):
    if (ops is None):
        return inc
    elif al_eq(xa_air_v_op_tag(head(ops)), sym("blk-ref")):
        nm = xa_air_v_op_arg1(head(ops))
        return xa_air_ipa_inc_ops(tail(ops), b, kind, map_put(inc, nm, cons([b, kind, xa_air_v_op_arg2(head(ops))], inc.get(nm))))
    elif al_eq(xa_air_v_op_tag(head(ops)), sym("sw-arm")):
        return xa_air_ipa_inc_ops(cons(nth(2, head(ops)), tail(ops)), b, kind, inc)
    else:
        return xa_air_ipa_inc_ops(tail(ops), b, kind, inc)

# Incoming edges of every block (`xa-air-ipa-inc-ops`); targets of instruction operands (handlers, `h.case` arms) get
# `(-1 o nil)` edges, so they never count as return joins or single-edge blocks.
def xa_air_ipa_inc_blks(blocks, b: int, nb: int, inc):
    if (b >= nb):
        return inc
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        k = (
            sym("j")
            if ((not (term is None)) and al_equal(str(xa_air_term_op(term)), "jump"))
            else sym("o")
        )
        inc1 = (inc if (term is None) else xa_air_ipa_inc_ops(xa_air_term_args(term), b, k, inc))
        return xa_air_ipa_inc_blks(blocks, al_wrap((b + 1)), nb, xa_air_ipa_inc_insts(xa_air_blk_insts(blk), 0, inc1))

# Records the block-reference targets of instruction operands as `(-1 o nil)` edges.
def xa_air_ipa_inc_insts(insts, i: int, inc):
    if (i >= al_len(insts)):
        return inc
    else:
        return xa_air_ipa_inc_insts(insts, al_wrap((i + 1)), xa_air_ipa_inc_ops(xa_air_inst_args(al_vec_ref(insts, i)), -1, sym("o"), inc))

# True when every edge of `es` comes from a `jump` terminator.
def xa_air_ipa_all_jumps_p(es):
    if (es is None):
        return True
    elif (not al_eq(nth(1, head(es)), sym("j"))):
        return None
    else:
        return xa_air_ipa_all_jumps_p(tail(es))

# Candidate return joins of `blocks` from `b`: block name -> role for each block with a role whose incoming edges are
# all `jump`s.
def xa_air_ipa_rj_cands(blocks, b: int, nb: int, n: int, inc, acc):
    if (b >= nb):
        return acc
    else:
        blk = al_vec_ref(blocks, b)
        role = xa_air_ipa_rj_role(blk, b, n)
        es = (None if (role is None) else inc.get(xa_air_blk_name(blk)))
        return xa_air_ipa_rj_cands(blocks, al_wrap((b + 1)), nb, n, inc, (
            map_put(acc, xa_air_blk_name(blk), role)
            if ((not (role is None)) and pairp(es) and al_truthy(xa_air_ipa_all_jumps_p(es)))
            else acc
        ))

# True when following the parent roles from join `nm` reaches a root within `fuel` steps.
def xa_air_ipa_rj_rooted_p(nm, cands, fuel: int):
    role = cands.get(nm)
    if al_eq(role, True):
        return True
    elif ((role is None) or (fuel <= 0)):
        return None
    else:
        return xa_air_ipa_rj_rooted_p(role, cands, al_wrap((fuel - 1)))

# The candidate joins of `ks` whose parent chain reaches a root.
def xa_air_ipa_rj_keep(ks, cands, fuel: int, acc):
    if (ks is None):
        return acc
    else:
        return xa_air_ipa_rj_keep(tail(ks), cands, fuel, (
            map_put(acc, head(ks), cands.get(head(ks)))
            if al_truthy(xa_air_ipa_rj_rooted_p(head(ks), cands, fuel))
            else acc
        ))

# Return sites of `blocks` from `b`: returns `(sites fwds)` with sites `(b ops)` (the block whose `ret`, or `jump` into
# a return join of `joins`, supplies the slot operands `ops`) and fwds `(b callee args)` (a plain `tailcall` of a
# direct callee), or nil when a path ends in any other terminator.
def xa_air_ipa_ret_sites(blocks, b: int, nb: int, joins, sites, fwds):
    if (b >= nb):
        return [sites, fwds]
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        op = ("" if (term is None) else str(xa_air_term_op(term)))
        targs = (None if (term is None) else xa_air_term_args(term))
        j_p = al_bool((xa_air_blk_name(blk) in joins))
        if (al_equal(op, "trap") or
            al_equal(op, "unreachable") or
            al_equal(op, "br") or
            al_equal(op, "switch")):
            return xa_air_ipa_ret_sites(blocks, al_wrap((b + 1)), nb, joins, sites, fwds)
        elif al_equal(op, "jump"):
            tgt = xa_air_v_op_arg1(head(targs))
            return xa_air_ipa_ret_sites(blocks, al_wrap((b + 1)), nb, joins, (
                cons([b, xa_air_v_op_arg2(head(targs))], sites)
                if ((tgt in joins) and (not al_truthy(j_p)))
                else sites
            ), fwds)
        elif al_equal(op, "ret"):
            return xa_air_ipa_ret_sites(blocks, al_wrap((b + 1)), nb, joins, (sites if al_truthy(j_p) else cons([b, targs], sites)), fwds)
        elif (al_equal(op, "tailcall") and
            (xa_air_term_attrs(term) is None) and
            pairp(targs) and
            al_eq(xa_air_v_op_tag(head(targs)), sym("imm-sym"))):
            return xa_air_ipa_ret_sites(blocks, al_wrap((b + 1)), nb, joins, sites, cons([b, str(xa_air_v_op_arg1(head(targs))), tail(targs)], fwds))
        else:
            return None

# Sole incoming argument lists: block name -> arguments, for every non-entry block of `ks` with exactly one incoming
# terminator edge.
def xa_air_ipa_inc1(ks, inc, entry, acc):
    if (ks is None):
        return acc
    else:
        es = inc.get(head(ks))
        return xa_air_ipa_inc1(tail(ks), inc, entry, (
            map_put(acc, head(ks), nth(2, head(es)))
            if (pairp(es) and
                (tail(es) is None) and
                (nth(0, head(es)) >= 0) and
                (not al_equal(head(ks), entry)))
            else acc
        ))

# Index of parameter `nm` in `ps`, or -1.
def xa_air_ipa_param_idx(ps, nm, j: int):
    if (ps is None):
        return -1
    elif al_equal(xa_air_v_param_name(head(ps)), nm):
        return j
    else:
        return xa_air_ipa_param_idx(tail(ps), nm, al_wrap((j + 1)))

# Defining instruction of variable `nm` under value table `vt` (nil for a parameter or an unknown name).
def xa_air_ipa_def_inst(nm, vt, blocks):
    ve = vt.get(nm)
    if ((ve is None) or
        (not numberp(nth(4, ve))) or
        (nth(4, ve) < 0) or
        (nth(3, ve) >= al_len(blocks))):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, nth(3, ve)))
        if (nth(4, ve) >= al_len(insts)):
            return None
        else:
            return al_vec_ref(insts, nth(4, ve))

# Operand whose value `op` carries: walks `h.check` / `h.refine` sources and the parameters of single-edge blocks
# (`inc1`) for at most `fuel` steps.
def xa_air_ipa_resolve(op, vt, blocks, inc1, fuel: int):
    if ((fuel <= 0) or (not al_eq(xa_air_v_op_tag(op), sym("var")))):
        return op
    else:
        nm = xa_air_v_op_arg1(op)
        ve = vt.get(nm)
        dop = ("" if (ve is None) else nth(5, ve))
        if al_equal(dop, "param"):
            blk = al_vec_ref(blocks, nth(3, ve))
            args = inc1.get(xa_air_blk_name(blk))
            j = (-1 if (args is None) else xa_air_ipa_param_idx(xa_air_blk_params(blk), nm, 0))
            if ((j < 0) or (j >= xa_list_len(args))):
                return op
            else:
                return xa_air_ipa_resolve(nth(j, args), vt, blocks, inc1, al_wrap((fuel - 1)))
        elif (al_equal(dop, "h.check") or al_equal(dop, "h.refine")):
            ins = xa_air_ipa_def_inst(nm, vt, blocks)
            args = (None if (ins is None) else xa_air_inst_args(ins))
            src = (nth(1, args) if al_equal(dop, "h.check") else head(args))
            if (src is None):
                return op
            else:
                return xa_air_ipa_resolve(src, vt, blocks, inc1, al_wrap((fuel - 1)))
        else:
            return op

# Box class of slot operand `op` (`ctx` = `(vt blocks inc1 dk)`): 'fresh for an `h.f64.box` result or an `f64`
# runtime result that H-to-L boxes (`rt_b_f64*`, `rt_b_f32_vec*`), 'const for an `f64` datum, 'f64 for any other
# proven `f64` (a parameter or field passed through, whose box already exists), or nil.
def xa_air_ipa_f64_class(op, ctx):
    r = xa_air_ipa_resolve(op, nth(0, ctx), nth(1, ctx), nth(2, ctx), 16)
    if (not al_eq(xa_air_v_op_tag(r), sym("var"))):
        return None
    else:
        nm = xa_air_v_op_arg1(r)
        ve = (nth(0, ctx)).get(nm)
        ins = xa_air_ipa_def_inst(nm, nth(0, ctx), nth(1, ctx))
        if (ve is None):
            return None
        elif (ins is None):
            if al_truthy(xa_air_opt_h_facts_satisfy_p(nth(2, ve), "f64")):
                return sym("f64")
            else:
                return None
        else:
            opstr = str(xa_air_inst_op(ins))
            args = xa_air_inst_args(ins)
            if (not al_truthy(xa_air_sroa_bx_def_f64_p(ins, opstr, args, nth(3, ctx)))):
                return None
            elif (al_equal(opstr, "h.f64.box") or
                (al_equal(opstr, "call.rt") and al_truthy(xa_air_sroa_bx_raw_def_p(opstr, args, True)))):
                return sym("fresh")
            elif al_equal(opstr, "h.const"):
                return sym("const")
            else:
                return sym("f64")

# True when an operand of box class `c` may travel as a raw `f64` lane: a fresh box or an `f64` datum (unboxing a box
# that already exists and re-boxing it at the call site would add an allocation).
def xa_air_ipa_unboxable_p(c):
    return (al_eq(c, sym("fresh")) or al_eq(c, sym("const")))

# Constant immediate a field operand stands for (a fixnum, symbol, nil or t immediate, or the `h.const` of one), or nil.
def xa_air_ipa_const_imm(op, ctx):
    tag = xa_air_v_op_tag(op)
    if (al_eq(tag, sym("imm-sym")) or al_eq(tag, sym("imm-nil")) or al_eq(tag, sym("imm-t"))):
        return op
    elif al_eq(tag, sym("imm-i")):
        if (xa_air_sroa_imm_int(op) is None):
            return None
        else:
            return op
    elif al_eq(tag, sym("var")):
        ins = xa_air_ipa_def_inst(xa_air_v_op_arg1(op), nth(0, ctx), nth(1, ctx))
        if ((not (ins is None)) and
            al_equal(str(xa_air_inst_op(ins)), "h.const") and
            pairp(xa_air_inst_args(ins)) and
            (not al_eq(xa_air_v_op_tag(head(xa_air_inst_args(ins))), sym("var")))):
            return xa_air_ipa_const_imm(head(xa_air_inst_args(ins)), ctx)
        else:
            return None
    else:
        return None

# Record a site returns in its single slot: `(kind fops fty rinfo nil dels)` for an `h.cons` (`pair`), an
# `h.vec.new` of 1..8 elements (`vec`) or a raw struct (`raw`), defined in the site block `b` and used only by the
# site; `dels` holds the indices of its construction. Nil otherwise.
def xa_air_ipa_site_rec(op, b: int, fn, use_cnt):
    nm = (xa_air_v_op_arg1(op) if al_eq(xa_air_v_op_tag(op), sym("var")) else None)
    ve = (None if (nm is None) else xa_air_fn_valtbl(fn).get(nm))
    if ((ve is None) or
        (not al_equal(nth(3, ve), b)) or
        (not numberp(nth(4, ve))) or
        (nth(4, ve) < 0) or
        (not al_num_eq(xa_air_ipa_get_cnt(use_cnt, nm), 1))):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(xa_air_fn_blocks(fn), b))
        didx = nth(4, ve)
        ins = al_vec_ref(insts, didx)
        opstr = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        na = xa_list_len(args)
        if (al_equal(opstr, "h.cons") and al_num_eq(na, 2)):
            return [sym("pair"), args, None, None, None, map_put({}, didx, True)]
        elif (al_equal(opstr, "h.vec.new") and (na >= 1) and (na <= 8)):
            return [sym("vec"), args, None, None, None, map_put({}, didx, True)]
        elif al_equal(opstr, "l.tag"):
            return xa_air_ipa_match_raw_ret(insts, didx, ins, fn, use_cnt)
        else:
            return None

# Site records of every site of `sites` (in order), or nil when one site returns no fresh record of the first one's
# kind, arity and raw layout.
def xa_air_ipa_site_recs(sites, fn, use_cnt, r0, acc):
    if (sites is None):
        return reverse(acc)
    else:
        s = head(sites)
        ops = nth(1, s)
        r = (
            xa_air_ipa_site_rec(head(ops), nth(0, s), fn, use_cnt)
            if (pairp(ops) and (tail(ops) is None))
            else None
        )
        if ((r is None) or
            ((not (r0 is None)) and
                (not (al_eq(nth(0, r), nth(0, r0)) and
                    al_num_eq(xa_list_len(nth(1, r)), xa_list_len(nth(1, r0))) and
                    al_equal(nth(2, r), nth(2, r0)) and
                    al_equal(nth(3, r), nth(3, r0)))))):
            return None
        else:
            return xa_air_ipa_site_recs(tail(sites), fn, use_cnt, (r if (r0 is None) else r0), cons(r, acc))

# Field operands `k` of every site record of `recs`.
def xa_air_ipa_field_ops(recs, k: int, acc):
    if (recs is None):
        return reverse(acc)
    else:
        return xa_air_ipa_field_ops(tail(recs), k, cons(nth(k, nth(1, head(recs))), acc))

# True when every element of `xs` is non-nil and `equal` to `x0`.
def xa_air_ipa_all_same_p(xs, x0):
    if (xs is None):
        return True
    elif ((head(xs) is None) or (not al_equal(head(xs), x0))):
        return None
    else:
        return xa_air_ipa_all_same_p(tail(xs), x0)

# True when no element of `xs` is nil.
def xa_air_ipa_all_some_p(xs):
    if (xs is None):
        return True
    elif (head(xs) is None):
        return None
    else:
        return xa_air_ipa_all_some_p(tail(xs))

# Mapping over `ops`: the constant immediate of each operand (`xa-air-ipa-const-imm`).
def xa_air_ipa_map_const(ops, ctx, acc):
    if (ops is None):
        return reverse(acc)
    else:
        return xa_air_ipa_map_const(tail(ops), ctx, cons(xa_air_ipa_const_imm(head(ops), ctx), acc))

# Mapping over `ops`: `t` for each operand that may travel as a raw `f64` lane (`xa-air-ipa-unboxable-p`), else nil.
def xa_air_ipa_map_f64(ops, ctx, acc):
    if (ops is None):
        return reverse(acc)
    else:
        return xa_air_ipa_map_f64(tail(ops), ctx, cons(xa_air_ipa_unboxable_p(xa_air_ipa_f64_class(head(ops), ctx)), acc))

# Tags (`tags`, one per site) whose sites hold an unboxable `f64` (`fs`) when the tags decide the class consistently:
# returns `(ftags . ok)`.
def xa_air_ipa_mix_tags(tags, fs, ftags, vtags):
    if (tags is None):
        return cons(ftags, True)
    elif (not (head(fs) is None)):
        if al_truthy(xa_air_v_in_list_p(head(tags), vtags)):
            return cons(None, None)
        else:
            return xa_air_ipa_mix_tags(tail(tags), tail(fs), (ftags if al_truthy(xa_air_v_in_list_p(head(tags), ftags)) else cons(head(tags), ftags)), vtags)
    else:
        if al_truthy(xa_air_v_in_list_p(head(tags), ftags)):
            return cons(None, None)
        else:
            return xa_air_ipa_mix_tags(tail(tags), tail(fs), ftags, (vtags if al_truthy(xa_air_v_in_list_p(head(tags), vtags)) else cons(head(tags), vtags)))

# Class of field `k` of record kind `kind` over the site operands `ops` (`tags` = the per-site constant tags of field
# 0, or nil when one is not constant).
def xa_air_ipa_field_cls(kind, k: int, fty, ops, tags, ctx):
    if al_eq(kind, sym("raw")):
        if al_equal(fty, "i64"):
            return [sym("i64")]
        else:
            return [sym("rf64")]
    else:
        cs = xa_air_ipa_map_const(ops, ctx, None)
        fs = xa_air_ipa_map_f64(ops, ctx, None)
        if al_truthy(xa_air_ipa_all_same_p(cs, head(cs))):
            return [sym("const"), head(cs)]
        elif al_truthy(xa_air_ipa_all_some_p(fs)):
            return [sym("f64")]
        elif (al_eq(kind, sym("vec")) and
            (k > 0) and
            al_truthy(xa_air_ipa_all_some_p(tags)) and
            (not al_truthy(xa_air_ipa_all_same_p(tags, head(tags))))):
            mt = xa_air_ipa_mix_tags(tags, fs, None, None)
            if (al_truthy(tail(mt)) and pairp(head(mt))):
                return [sym("mix"), head(mt)]
            else:
                return [sym("val")]
        else:
            return [sym("val")]

# Classes of fields `k..nf-1` of the site records `recs`.
def xa_air_ipa_fields_cls(recs, kind, k: int, nf: int, fty, tags, ctx, acc):
    if (k >= nf):
        return reverse(acc)
    else:
        return xa_air_ipa_fields_cls(recs, kind, al_wrap((k + 1)), nf, fty, tags, ctx, cons(xa_air_ipa_field_cls(kind, k, fty, xa_air_ipa_field_ops(recs, k, None), tags, ctx), acc))

# Distinct elements of `xs` in first-seen order.
def xa_air_ipa_distinct(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif al_truthy(xa_air_v_in_list_p(head(xs), acc)):
        return xa_air_ipa_distinct(tail(xs), acc)
    else:
        return xa_air_ipa_distinct(tail(xs), cons(head(xs), acc))

# True when some field class of `fcls` is `mix`.
def xa_air_ipa_has_mix_p(fcls):
    if (fcls is None):
        return None
    elif al_eq(head(head(fcls)), sym("mix")):
        return True
    else:
        return xa_air_ipa_has_mix_p(tail(fcls))

# Return lane types of a spec: one per `val` / `f64` / `i64` / `rf64` lane, two for `mix`, none for `const`.
def xa_air_ipa_spec_rets(sp):
    if al_eq(head(sp), sym("mv")):
        return xa_air_ipa_mv_rets(nth(1, sp), None)
    else:
        return xa_air_ipa_agg_rets(nth(3, sp), None)

# Lane types of `mv` slot classes.
def xa_air_ipa_mv_rets(cls, acc):
    if (cls is None):
        return reverse(acc)
    else:
        return xa_air_ipa_mv_rets(tail(cls), cons(("f64" if al_eq(head(cls), sym("f64")) else "val"), acc))

# Lane types of aggregate field classes.
def xa_air_ipa_agg_rets(fcls, acc):
    if (fcls is None):
        return reverse(acc)
    else:
        c = head(head(fcls))
        return xa_air_ipa_agg_rets(tail(fcls), (acc if al_eq(c, sym("const")) else (cons("f64", cons("val", acc)) if al_eq(c, sym("mix")) else (cons("f64", acc) if (al_eq(c, sym("f64")) or al_eq(c, sym("rf64"))) else (cons("i64", acc) if al_eq(c, sym("i64")) else cons("val", acc))))))

# Number of lanes of type `f64` (`fp` true) or of any other type among `rets`.
def xa_air_ipa_count_lanes(rets, fp, n: int):
    if (rets is None):
        return n
    else:
        return xa_air_ipa_count_lanes(tail(rets), fp, (al_wrap((n + 1)) if al_eq(al_equal(head(rets), "f64"), fp) else n))

# True when the lanes of spec `sp` fit every target's return registers (1..4 GPR-class and 0..4 `f64` lanes; the
# x86-64, AArch64 and wasm32 conventions all return up to 4 of each without spilling).
def xa_air_ipa_lanes_ok_p(sp):
    rets = xa_air_ipa_spec_rets(sp)
    return (
        pairp(rets) and
        (
            al_bool((xa_air_ipa_count_lanes(rets, None, 0) <= 4)) and
            al_bool((xa_air_ipa_count_lanes(rets, True, 0) <= 4))
        )
    )

# Per-site tags `cs` when every one is a fixnum immediate (an ADT constructor tag, compared by value), else nil, so a
# `mix` field never has to tell two spellings of one symbol apart.
def xa_air_ipa_fix_tags(cs, acc):
    if (cs is None):
        return reverse(acc)
    elif (not al_eq(xa_air_v_op_tag(head(cs)), sym("imm-i"))):
        return None
    else:
        return xa_air_ipa_fix_tags(tail(cs), cons(head(cs), acc))

# Aggregate spec of the site records `recs`, or nil (more than 4 tags, or no lane to return).
def xa_air_ipa_agg_spec(recs, ctx):
    r0 = head(recs)
    kind = nth(0, r0)
    nf = xa_list_len(nth(1, r0))
    tags = (
        xa_air_ipa_fix_tags(xa_air_ipa_map_const(xa_air_ipa_field_ops(recs, 0, None), ctx, None), None)
        if al_eq(kind, sym("vec"))
        else None
    )
    fcls = xa_air_ipa_fields_cls(recs, kind, 0, nf, nth(2, r0), tags, ctx, None)
    dtags = (xa_air_ipa_distinct(tags, None) if al_truthy(xa_air_ipa_has_mix_p(fcls)) else None)
    sp = [sym("agg"), kind, nf, fcls, nth(3, r0), dtags]
    if ((xa_list_len(dtags) > 4) or (not al_truthy(xa_air_ipa_lanes_ok_p(sp)))):
        return None
    else:
        return sp

# Slot classes of an `mv` spec over `sites` from slot `j`: 'f64 when every site's operand is a fresh box.
def xa_air_ipa_mv_cls(sites, j: int, n: int, ctx, acc):
    if (j >= n):
        return reverse(acc)
    else:
        return xa_air_ipa_mv_cls(sites, al_wrap((j + 1)), n, ctx, cons((sym("f64") if al_truthy(xa_air_ipa_sites_fresh_p(sites, j, ctx)) else sym("val")), acc))

# True when slot `j` of every site of `sites` is a fresh `f64` box.
def xa_air_ipa_sites_fresh_p(sites, j: int, ctx):
    if (sites is None):
        return True
    elif (not al_eq(xa_air_ipa_f64_class(nth(j, nth(1, head(sites))), ctx), sym("fresh"))):
        return None
    else:
        return xa_air_ipa_sites_fresh_p(tail(sites), j, ctx)

# True when every site of `sites` supplies exactly `n` operands.
def xa_air_ipa_sites_arity_p(sites, n: int):
    if (sites is None):
        return True
    elif (not al_num_eq(xa_list_len(nth(1, head(sites))), n)):
        return None
    else:
        return xa_air_ipa_sites_arity_p(tail(sites), n)

# Spec of the local return sites `sites` of a function with `n` slots: an aggregate spec when `n` = 1 and every site
# returns a fresh record, else an `mv` spec when some slot unboxes; nil otherwise.
def xa_air_ipa_sites_spec(sites, n: int, fn, use_cnt, ctx):
    if (not al_truthy(xa_air_ipa_sites_arity_p(sites, n))):
        return None
    else:
        recs = (xa_air_ipa_site_recs(sites, fn, use_cnt, None, None) if al_num_eq(n, 1) else None)
        if pairp(recs):
            return xa_air_ipa_agg_spec(recs, ctx)
        else:
            cls = xa_air_ipa_mv_cls(sites, 0, n, ctx, None)
            sp = [sym("mv"), cls]
            if (al_truthy(xa_air_v_in_list_p(sym("f64"), cls)) and al_truthy(xa_air_ipa_lanes_ok_p(sp))):
                return sp
            else:
                return None

# Local return analysis of `fn`: `(sites fwds joins spec ctx use-cnt)` (`spec` from the local sites alone, nil when they
# do not agree on one), or nil when `fn` returns a non-`val` slot, holds a handler, exceeds 600 instructions or ends a
# path in an unsupported terminator.
def xa_air_ipa_ret_local(fn, dk):
    rets = xa_air_fn_rets(fn)
    if ((rets is None) or
        (not al_truthy(xa_air_ipa_all_val_p(rets))) or
        (xa_list_len(rets) > 4) or
        (not al_truthy(xa_air_ipa_callee_ok_p(fn, 600)))):
        return None
    else:
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        n = xa_list_len(rets)
        inc = xa_air_ipa_inc_blks(blocks, 0, nb, {})
        rc = xa_air_ipa_rj_cands(blocks, 0, nb, n, inc, {})
        joins = xa_air_ipa_rj_keep(map_keys(rc), rc, al_wrap((al_len(rc) + 1)), {})
        sf = xa_air_ipa_ret_sites(blocks, 0, nb, joins, None, None)
        if ((sf is None) or ((nth(0, sf) is None) and (nth(1, sf) is None))):
            return None
        else:
            vt = xa_air_fn_valtbl(fn)
            use_cnt = xa_air_opt_count_uses_blks(blocks, 0, nb, {})
            ctx = [vt, blocks, xa_air_ipa_inc1(map_keys(inc), inc, xa_air_blk_name(blocks[0]), {}), dk]
            sp = (None if (nth(0, sf) is None) else xa_air_ipa_sites_spec(nth(0, sf), n, fn, use_cnt, ctx))
            return [nth(0, sf), nth(1, sf), joins, sp, ctx, use_cnt]

# True when every type of `tys` is `val`.
def xa_air_ipa_all_val_p(tys):
    if (tys is None):
        return True
    elif (not al_equal(str(head(tys)), "val")):
        return None
    else:
        return xa_air_ipa_all_val_p(tail(tys))

# Spec of a function from its local analysis `lc` and the specs `specs` known so far: 'pending while a forwarding
# target is unresolved, 'none when no spec exists, else the spec its own sites and every target agree on.
def xa_air_ipa_fn_spec(nm, lc, specs, fm, lcs):
    fw = xa_air_ipa_fwd_spec(nth(1, lc), nm, specs, fm, lcs, None)
    own = nth(3, lc)
    if al_eq(fw, sym("none")):
        return sym("none")
    elif al_eq(fw, sym("pending")):
        return sym("pending")
    elif (fw is None):
        if (own is None):
            return sym("none")
        else:
            return own
    elif (nth(0, lc) is None):
        return fw
    elif al_equal(own, fw):
        return fw
    else:
        return sym("none")

# Common spec of the forwarding sites `fwds` of function `nm` (self-forwards skipped): nil without other targets,
# 'pending while one is unknown, 'none when one disagrees or is ineligible, else the spec.
def xa_air_ipa_fwd_spec(fwds, nm, specs, fm, lcs, acc):
    if (fwds is None):
        return acc
    else:
        g = nth(1, head(fwds))
        gs = specs.get(g)
        gfn = fm.get(g)
        if al_equal(g, nm):
            return xa_air_ipa_fwd_spec(tail(fwds), nm, specs, fm, lcs, acc)
        elif ((gfn is None) or
            (lcs.get(g) is None) or
            al_eq(gs, sym("none")) or
            (not al_equal(xa_air_fn_rets(gfn), xa_air_fn_rets(fm.get(nm)))) or
            (not al_truthy(xa_air_opt_h_inline_args_match_p(
                nth(2, head(fwds)),
                xa_air_fn_params(gfn),
                xa_air_fn_valtbl(fm.get(nm))
            )))):
            return sym("none")
        elif ((gs is None) or al_eq(gs, sym("pending"))):
            return sym("pending")
        elif ((not (acc is None)) and (not al_equal(acc, gs))):
            return sym("none")
        else:
            return xa_air_ipa_fwd_spec(tail(fwds), nm, specs, fm, lcs, gs)

# Direct callees named by `call` instructions of the `loop-opt` functions of `fs` (the only sites Pass B rewrites).
def xa_air_ipa_called_names(fs, acc):
    if (fs is None):
        return acc
    else:
        fn = head(fs)
        return xa_air_ipa_called_names(tail(fs), (
            xa_air_ipa_called_blks(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), acc)
            if al_truthy(xa_air_ipa_loop_opt_p(fn))
            else acc
        ))

# Adds the direct `call` callees of `blocks` from `b` to the set `acc`.
def xa_air_ipa_called_blks(blocks, b: int, nb: int, acc):
    if (b >= nb):
        return acc
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        return xa_air_ipa_called_blks(blocks, al_wrap((b + 1)), nb, xa_air_ipa_called_insts(insts, 0, al_len(insts), acc))

# Adds the direct `call` callees of `insts` from `i` to the set `acc`.
def xa_air_ipa_called_insts(insts, i: int, n: int, acc):
    if (i >= n):
        return acc
    else:
        ins = al_vec_ref(insts, i)
        args = xa_air_inst_args(ins)
        return xa_air_ipa_called_insts(insts, al_wrap((i + 1)), n, (
            map_put(acc, str(xa_air_v_op_arg1(head(args))), True)
            if (al_equal(str(xa_air_inst_op(ins)), "call") and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))
            else acc
        ))

# Local analyses of the functions named in `work` and, transitively, of their forwarding targets: name -> analysis
# (absent when ineligible). `seen` bounds the walk.
def xa_air_ipa_ret_locals(work, fm, dk, seen, acc):
    if (work is None):
        return acc
    elif (head(work) in seen):
        return xa_air_ipa_ret_locals(tail(work), fm, dk, seen, acc)
    else:
        nm = head(work)
        fn = fm.get(nm)
        lc = (None if (fn is None) else xa_air_ipa_ret_local(fn, dk))
        return xa_air_ipa_ret_locals((tail(work) if (lc is None) else xa_air_ipa_fwd_names(nth(1, lc), tail(work))), fm, dk, map_put(seen, nm, True), (acc if (lc is None) else map_put(acc, nm, lc)))

# Pushes the forwarding target names of `fwds` onto `work`.
def xa_air_ipa_fwd_names(fwds, work):
    if (fwds is None):
        return work
    else:
        return xa_air_ipa_fwd_names(tail(fwds), cons(nth(1, head(fwds)), work))

# One resolution round over `ks`: records every spec or 'none that can now be decided. Returns `(specs . changed)`.
def xa_air_ipa_spec_round(ks, lcs, specs, fm, chg):
    if (ks is None):
        return cons(specs, chg)
    else:
        nm = head(ks)
        cur = specs.get(nm)
        if ((not (cur is None)) and (not al_eq(cur, sym("pending")))):
            return xa_air_ipa_spec_round(tail(ks), lcs, specs, fm, chg)
        else:
            sp = xa_air_ipa_fn_spec(nm, lcs.get(nm), specs, fm, lcs)
            return xa_air_ipa_spec_round(tail(ks), lcs, map_put(specs, nm, sp), fm, (chg if al_truthy(chg) else al_bool((not al_equal(sp, cur)))))

# Specs of every analyzed function: rounds until stable (bounded by `fuel`); a still-pending forwarder gets 'none.
def xa_air_ipa_spec_fix(ks, lcs, specs, fm, fuel: int):
    r = xa_air_ipa_spec_round(ks, lcs, specs, fm, None)
    if (al_truthy(tail(r)) and (fuel > 0)):
        return xa_air_ipa_spec_fix(ks, lcs, head(r), fm, al_wrap((fuel - 1)))
    else:
        return xa_air_ipa_spec_settle(ks, head(r))

# Replaces every 'pending spec of `ks` by 'none.
def xa_air_ipa_spec_settle(ks, specs):
    if (ks is None):
        return specs
    elif al_eq(specs.get(head(ks)), sym("pending")):
        return xa_air_ipa_spec_settle(tail(ks), map_put(specs, head(ks), sym("none")))
    else:
        return xa_air_ipa_spec_settle(tail(ks), specs)

# Fresh SSA name `base` + n in neither `vt` nor `taken`; returns `(name . taken2)`.
def xa_air_ipa_fresh(base, vt, taken):
    nm = xa_air_opt_licm_fresh(base, "", 0, vt, taken)
    return cons(nm, map_put(taken, nm, True))

# Unboxes operand `op` into a fresh `f64` lane. Returns `(lane-op insts-rev taken)`.
def xa_air_ipa_unbox_lane(op, src, vt, taken, acc):
    fr = xa_air_ipa_fresh("ipa_u", vt, taken)
    return [
        [sym("var"), head(fr)],
        cons(xa_air_mk_inst([[head(fr), "f64"]], "h.f64.unbox", [op], None, src, None), acc),
        tail(fr)
    ]

# Materializes a raw `0.0` lane (the unused `f64` lane of a `mix` field holding a `val`). Returns `(lane-op insts-rev
# taken)`.
def xa_air_ipa_zero_lane(src, vt, taken, acc):
    fr = xa_air_ipa_fresh("ipa_z", vt, taken)
    return [
        [sym("var"), head(fr)],
        cons(
            xa_air_mk_inst(
                [[head(fr), "f64"]],
                "l.bitcast",
                [[sym("imm-type"), "f64"], [sym("imm-i"), 0]],
                None,
                src,
                None
            ),
            acc
        ),
        tail(fr)
    ]

# Lanes of an `mv` site: slot operands `ops` under classes `cls`. Returns `(lanes-rev insts-rev taken)`.
def xa_air_ipa_mv_lanes(cls, ops, src, vt, taken, lanes, acc):
    if (cls is None):
        return [lanes, acc, taken]
    elif al_eq(head(cls), sym("f64")):
        u = xa_air_ipa_unbox_lane(head(ops), src, vt, taken, acc)
        return xa_air_ipa_mv_lanes(tail(cls), tail(ops), src, vt, nth(2, u), cons(nth(0, u), lanes), nth(1, u))
    else:
        return xa_air_ipa_mv_lanes(tail(cls), tail(ops), src, vt, taken, cons(head(ops), lanes), acc)

# Lanes of an aggregate site: the field operands `fops` under the field classes `fcls` (`ctx` decides each `mix`
# operand's lane). Returns `(lanes-rev insts-rev taken)`.
def xa_air_ipa_agg_lanes(fcls, fops, ctx, src, vt, taken, lanes, acc):
    if (fcls is None):
        return [lanes, acc, taken]
    else:
        c = head(head(fcls))
        o = head(fops)
        if al_eq(c, sym("const")):
            return xa_air_ipa_agg_lanes(tail(fcls), tail(fops), ctx, src, vt, taken, lanes, acc)
        elif al_eq(c, sym("f64")):
            u = xa_air_ipa_unbox_lane(o, src, vt, taken, acc)
            return xa_air_ipa_agg_lanes(tail(fcls), tail(fops), ctx, src, vt, nth(2, u), cons(nth(0, u), lanes), nth(1, u))
        elif al_eq(c, sym("mix")):
            if (not al_truthy(xa_air_ipa_unboxable_p(xa_air_ipa_f64_class(o, ctx)))):
                z = xa_air_ipa_zero_lane(src, vt, taken, acc)
                return xa_air_ipa_agg_lanes(tail(fcls), tail(fops), ctx, src, vt, nth(2, z), cons(nth(0, z), cons(o, lanes)), nth(1, z))
            else:
                u = xa_air_ipa_unbox_lane(o, src, vt, taken, acc)
                return xa_air_ipa_agg_lanes(tail(fcls), tail(fops), ctx, src, vt, nth(2, u), cons(nth(0, u), cons([sym("imm-nil")], lanes)), nth(1, u))
        else:
            return xa_air_ipa_agg_lanes(tail(fcls), tail(fops), ctx, src, vt, taken, cons(o, lanes), acc)

# Rewrites site block `blk` (index `b`, slot operands `ops`) of the clone: the record construction is dropped and its
# terminator returns or forwards the lanes of spec `sp`. Returns `(block . taken)`.
def xa_air_ipa_clone_site(blk, b: int, ops, sp, lc, fn, taken):
    vt = xa_air_fn_valtbl(fn)
    term = xa_air_blk_term(blk)
    src = xa_air_term_src(term)
    agg_p = al_eq(head(sp), sym("agg"))
    rec = (xa_air_ipa_site_rec(head(ops), b, fn, nth(5, lc)) if al_truthy(agg_p) else None)
    lr = (
        xa_air_ipa_agg_lanes(nth(3, sp), nth(1, rec), nth(4, lc), src, vt, taken, None, None)
        if al_truthy(agg_p)
        else xa_air_ipa_mv_lanes(nth(1, sp), ops, src, vt, taken, None, None)
    )
    insts = xa_air_blk_insts(blk)
    kept = (
        xa_air_ipa_drop_inst_idxs(insts, 0, al_len(insts), nth(5, rec), None)
        if al_truthy(agg_p)
        else insts
    )
    ninsts = xa_air_list_to_vec(
        xa_append_fast(
            xa_air_opt_licm_vec_to_list(kept, al_wrap((al_len(kept) - 1)), None),
            reverse(nth(1, lr))
        )
    )
    lanes = reverse(nth(0, lr))
    targs = xa_air_term_args(term)
    nterm = (
        xa_air_mk_term("ret", lanes, src, None)
        if al_equal(str(xa_air_term_op(term)), "ret")
        else xa_air_mk_term("jump", [[sym("blk-ref"), xa_air_v_op_arg1(head(targs)), lanes]], src, None)
    )
    return cons(
        xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            ninsts,
            nterm,
            xa_air_blk_attrs(blk)
        ),
        nth(2, lr)
    )

# Fresh return-join parameters for the lane types `tys`. Returns `(params vars taken)`.
def xa_air_ipa_join_params(tys, vt, taken, ps, vs):
    if (tys is None):
        return [reverse(ps), reverse(vs), taken]
    else:
        fr = xa_air_ipa_fresh("ipa_j", vt, taken)
        return xa_air_ipa_join_params(tail(tys), vt, tail(fr), cons([head(fr), head(tys)], ps), cons([sym("var"), head(fr)], vs))

# Rewrites return join `blk` (role `role`) of the clone to carry the lanes `tys`. Returns `(block . taken)`.
def xa_air_ipa_clone_join(blk, role, tys, vt, taken):
    jp = xa_air_ipa_join_params(tys, vt, taken, None, None)
    src = xa_air_term_src(xa_air_blk_term(blk))
    nterm = (
        xa_air_mk_term("ret", nth(1, jp), src, None)
        if al_eq(role, True)
        else xa_air_mk_term("jump", [[sym("blk-ref"), role, nth(1, jp)]], src, None)
    )
    return cons(
        xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            nth(0, jp),
            xa_air_blk_insts(blk),
            nterm,
            xa_air_blk_attrs(blk)
        ),
        nth(2, jp)
    )

# Map of the blocks of `xs` (`(b ...)` records) by block index.
def xa_air_ipa_by_blk(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_air_ipa_by_blk(tail(xs), map_put(acc, nth(0, head(xs)), head(xs)))

# Rewrites every block of `fn` from `b` for its clone: sites (`sm`), return joins (`joins`) and forwarding tail calls
# (`fwm`, retargeted through `names`). Returns the block list (reversed in `acc`).
def xa_air_ipa_clone_blks(blocks, b: int, nb: int, fn, sp, lc, sm, fwm, names, tys, taken, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        site = sm.get(b)
        fwd = fwm.get(b)
        role = (nth(2, lc)).get(xa_air_blk_name(blk))
        r = (xa_air_ipa_clone_site(blk, b, nth(1, site), sp, lc, fn, taken) if (not (site is None)) else (xa_air_ipa_clone_join(blk, role, tys, xa_air_fn_valtbl(fn), taken) if (not (role is None)) else ((
            lambda t0:
                cons(
                    xa_air_mk_blk(
                        xa_air_blk_id(blk),
                        xa_air_blk_name(blk),
                        xa_air_blk_params(blk),
                        xa_air_blk_insts(blk),
                        xa_air_mk_term(
                            "tailcall",
                            cons([sym("imm-sym"), names.get(nth(1, fwd))], nth(2, fwd)),
                            xa_air_term_src(t0),
                            None
                        ),
                        xa_air_blk_attrs(blk)
                    ),
                    taken
                )
        )(xa_air_blk_term(blk)) if (not (fwd is None)) else cons(blk, taken))))
        return xa_air_ipa_clone_blks(blocks, al_wrap((b + 1)), nb, fn, sp, lc, sm, fwm, names, tys, tail(r), cons(head(r), acc))

# Clones `fn` (local analysis `lc`, spec `sp`) into `new-name` returning the lanes of `sp`; forwarding tail calls
# target the clones named in `names` (original name -> clone name).
def xa_air_ipa_ret_clone(fn, new_name, sp, lc, names, caller_attrs):
    blocks = xa_air_fn_blocks(fn)
    tys = xa_air_ipa_spec_rets(sp)
    nblks = xa_air_ipa_clone_blks(blocks, 0, al_len(blocks), fn, sp, lc, xa_air_ipa_by_blk(nth(0, lc), {}), xa_air_ipa_by_blk(nth(1, lc), {}), names, tys, {}, None)
    nattrs = xa_air_ipa_clone_attrs(xa_air_fn_attrs(fn), caller_attrs, xa_air_ipa_origin_name(fn))
    return xa_air_opt_rebuild_fn(
        xa_air_mk_fn(
            new_name,
            xa_air_fn_params(fn),
            tys,
            (
                (xa_air_fn_effects(fn) | xa_air_eff_bit("trap"))
                if al_truthy(xa_air_ipa_spec_unbox_p(sp))
                else xa_air_fn_effects(fn)
            ),
            xa_air_fn_caps(fn),
            nblks,
            {},
            None,
            {},
            nattrs
        ),
        nblks
    )

# True when a clone under spec `sp` unboxes a site value into an `f64` lane (`h.f64.unbox`, which carries the trap
# effect): an `f64` slot of an `mv` spec, or an `f64` or `mix` field of an aggregate one.
def xa_air_ipa_spec_unbox_p(sp):
    if al_eq(head(sp), sym("mv")):
        return al_bool((not (xa_air_ipa_memq_sym(sym("f64"), nth(1, sp)) is None)))
    else:
        return xa_air_ipa_fcls_unbox_p(nth(3, sp))

# True when a field class of `fcls` is `f64` or `mix`.
def xa_air_ipa_fcls_unbox_p(fcls):
    if (fcls is None):
        return None
    elif (al_eq(head(head(fcls)), sym("f64")) or al_eq(head(head(fcls)), sym("mix"))):
        return True
    else:
        return xa_air_ipa_fcls_unbox_p(tail(fcls))

# Tail of `xs` starting at the symbol `x`, or nil.
def xa_air_ipa_memq_sym(x, xs):
    if (xs is None):
        return None
    elif al_eq(head(xs), x):
        return xs
    else:
        return xa_air_ipa_memq_sym(x, tail(xs))

# Drops instruction indices in `dels` from `insts`.
def xa_air_ipa_drop_inst_idxs(insts, i: int, n: int, dels, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_ipa_drop_inst_idxs(insts, al_wrap((i + 1)), n, dels, (acc if (i in dels) else cons(al_vec_ref(insts, i), acc)))

# Names of `fs` not yet cloned (`rc`) plus, transitively, their forwarding targets, in discovery order.
def xa_air_ipa_clone_closure(work, lcs, rc, seen, acc):
    if (work is None):
        return reverse(acc)
    elif ((head(work) in seen) or (head(work) in rc)):
        return xa_air_ipa_clone_closure(tail(work), lcs, rc, seen, acc)
    else:
        lc = lcs.get(head(work))
        return xa_air_ipa_clone_closure(xa_air_ipa_fwd_names(nth(1, lc), tail(work)), lcs, rc, map_put(seen, head(work), True), cons(head(work), acc))

# Total instruction count of the functions named by `ns`.
def xa_air_ipa_names_insts(ns, fm, acc: int):
    if (ns is None):
        return acc
    else:
        blks = xa_air_fn_blocks(fm.get(head(ns)))
        return xa_air_ipa_names_insts(tail(ns), fm, al_wrap((acc + xa_air_opt_h_inline_count_insts_blks(blks, 0, al_len(blks), 0))))

# Allocates a fresh clone name for each of `ns`. Returns `(names . next-id)`.
def xa_air_ipa_alloc_names(ns, fm, names, id: int):
    if (ns is None):
        return cons(names, id)
    else:
        fr = xa_air_ipa_fresh_name("ret", id, fm)
        return xa_air_ipa_alloc_names(tail(ns), map_put(fm, head(fr), True), map_put(names, head(ns), head(fr)), tail(fr))

# Builds the clones of `ns` under `names`, adding them to `fm` and `new-fns`. Returns `(fm . new-fns)`.
def xa_air_ipa_build_clones(ns, st, names, caller_attrs, fm, new_fns):
    if (ns is None):
        return cons(fm, new_fns)
    else:
        nm = head(ns)
        cf = xa_air_ipa_ret_clone((nth(0, st)).get(nm), names.get(nm), (nth(1, st)).get(nm), (nth(7, st)).get(nm), names, caller_attrs)
        return xa_air_ipa_build_clones(tail(ns), st, names, caller_attrs, map_put(fm, xa_air_fn_name(cf), cf), cons(cf, new_fns))

# Obtains or builds the unboxed clone of `hname` (and of the forwarding targets it reaches) in state
# `st = (fm specs rcache nclones ninsts next-id new-fns lcs)`, within 64 clones and 24000 cloned instructions per module.
# Returns `(clone-name . st2)` or nil.
def xa_air_ipa_get_ret_spec(hname, caller_attrs, st):
    hit = (nth(2, st)).get(hname)
    if (not (hit is None)):
        return cons(hit, st)
    else:
        ns = xa_air_ipa_clone_closure([hname], nth(7, st), nth(2, st), {}, None)
        ni = xa_air_ipa_names_insts(ns, nth(0, st), 0)
        if ((al_wrap((nth(3, st) + xa_list_len(ns))) > 64) or (al_wrap((nth(4, st) + ni)) > 24000)):
            return None
        else:
            an = xa_air_ipa_alloc_names(ns, nth(0, st), nth(2, st), nth(5, st))
            bc = xa_air_ipa_build_clones(ns, st, head(an), caller_attrs, nth(0, st), nth(6, st))
            return cons(
                head(an).get(hname),
                [
                    head(bc),
                    nth(1, st),
                    head(an),
                    al_wrap((nth(3, st) + xa_list_len(ns))),
                    al_wrap((nth(4, st) + ni)),
                    tail(an),
                    tail(bc),
                    nth(7, st)
                ]
            )

# True when `nm` immediately escapes in `insts` (passed to any call or compared by `h.eq`).
def xa_air_ipa_var_escapes_insts_p(insts, i: int, n: int, vset):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        if ((al_equal(op, "call") or
                al_equal(op, "call.u") or
                al_equal(op, "call.rt") or
                al_equal(op, "call.clo") or
                al_equal(op, "h.mv.call") or
                al_equal(op, "h.eq")) and
            al_truthy(xa_air_ipa_ops_ref_p(xa_air_inst_args(ins), vset))):
            return True
        else:
            return xa_air_ipa_var_escapes_insts_p(insts, al_wrap((i + 1)), n, vset)

# True when `nm` immediately escapes in non-cold `blocks` (direct `ret`, `tailcall*`, call arg, or `h.eq`).
def xa_air_ipa_var_escapes_p(blocks, b: int, nb: int, vset):
    if (b >= nb):
        return None
    else:
        blk = al_vec_ref(blocks, b)
        cold_p = xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold")
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        top = ("" if (term is None) else str(xa_air_term_op(term)))
        if ((not al_truthy(cold_p)) and
            (al_truthy(xa_air_ipa_var_escapes_insts_p(insts, 0, al_len(insts), vset)) or
                ((al_equal(top, "ret") or
                        al_equal(top, "tailcall") or
                        al_equal(top, "tailcall.u") or
                        al_equal(top, "tailcall.clo")) and
                    al_truthy(xa_air_ipa_ops_ref_p(xa_air_term_args(term), vset))))):
            return True
        else:
            return xa_air_ipa_var_escapes_p(blocks, al_wrap((b + 1)), nb, vset)

# Allocates fresh SSA destination specs `(name ty)` for each lane type in `ftys`.
def xa_air_ipa_fresh_dsts(ftys, used, cnt: int, dsts, vars):
    if (ftys is None):
        return [reverse(dsts), reverse(vars), used, cnt]
    else:
        fr = xa_air_opt_fresh_var("ipa_f", cnt, used)
        nm = head(fr)
        ncnt = tail(fr)
        return xa_air_ipa_fresh_dsts(tail(ftys), map_put(used, nm, True), ncnt, cons([nm, head(ftys)], dsts), cons([sym("var"), nm], vars))

# Element of field class `c` rebuilt from `lanes`: a fresh `h.const` for `const`, a fresh box for `f64`, else the lane.
# Returns `(elem lanes-rest insts-rev used cnt)`.
def xa_air_ipa_recon_elem(c, lanes, src, used, cnt: int, acc):
    k = head(c)
    if al_eq(k, sym("const")):
        fr = xa_air_opt_fresh_var("ipa_s", cnt, used)
        return [
            [sym("var"), head(fr)],
            lanes,
            cons(xa_air_mk_inst([[head(fr), "val"]], "h.const", [nth(1, c)], None, src, None), acc),
            map_put(used, head(fr), True),
            tail(fr)
        ]
    elif al_eq(k, sym("f64")):
        fr = xa_air_opt_fresh_var("ipa_b", cnt, used)
        return [
            [sym("var"), head(fr)],
            tail(lanes),
            cons(
                xa_air_mk_inst([[head(fr), "val"]], "h.f64.box", [head(lanes)], [["kind", "f64"]], src, None),
                acc
            ),
            map_put(used, head(fr), True),
            tail(fr)
        ]
    else:
        return [head(lanes), tail(lanes), acc, used, cnt]

# Elements of a record rebuilt from `lanes` under the field classes `fcls`; the constant `tag` of a dispatch arm (or
# nil) decides each `mix` field. Returns `(elems insts-rev used cnt)`.
def xa_air_ipa_recon_elems(fcls, lanes, tag, src, used, cnt: int, elems, acc):
    if (fcls is None):
        return [reverse(elems), acc, used, cnt]
    else:
        c = head(fcls)
        mix_p = al_eq(head(c), sym("mix"))
        r = (xa_air_ipa_recon_elem(c, lanes, src, used, cnt, acc) if (not al_truthy(mix_p)) else (xa_air_ipa_recon_elem([sym("f64")], tail(lanes), src, used, cnt, acc) if al_truthy(xa_air_v_in_list_p(tag, nth(1, c))) else [head(lanes), tail(tail(lanes)), acc, used, cnt]))
        return xa_air_ipa_recon_elems(tail(fcls), nth(1, r), tag, src, nth(3, r), nth(4, r), cons(nth(0, r), elems), nth(2, r))

# Emits raw struct field stores of type `fty` at offsets `16 + 8k` onto reversed `acc`.
def xa_air_ipa_emit_raw_stores(fvars, pvar, k: int, fty, src, acc):
    if (fvars is None):
        return acc
    else:
        return xa_air_ipa_emit_raw_stores(tail(fvars), pvar, al_wrap((k + 1)), fty, src, cons(
            xa_air_mk_inst(
                None,
                "l.store",
                [[sym("imm-type"), fty], pvar, [sym("imm-i"), al_wrap((16 + al_wrap((k * 8))))], head(fvars)],
                None,
                src,
                None
            ),
            acc
        ))

# Instructions (reversed onto `acc`) rebuilding record `r-dst` of aggregate spec `sp` from `elems`. Returns
# `(insts-rev used cnt)`.
def xa_air_ipa_recon_rec(sp, r_dst, elems, src, used, cnt: int, acc):
    kind = nth(1, sp)
    if al_eq(kind, sym("pair")):
        return [cons(xa_air_mk_inst([r_dst], "h.cons", elems, None, src, None), acc), used, cnt]
    elif al_eq(kind, sym("vec")):
        return [cons(xa_air_mk_inst([r_dst], "h.vec.new", elems, None, src, None), acc), used, cnt]
    else:
        ri = nth(4, sp)
        f1 = xa_air_opt_fresh_var("ipa_s", cnt, used)
        u1 = map_put(used, head(f1), True)
        f2 = xa_air_opt_fresh_var("ipa_p", tail(f1), u1)
        pvar = [sym("var"), head(f2)]
        fty = ("i64" if al_eq(head(head(nth(3, sp))), sym("i64")) else "f64")
        cins = xa_air_mk_inst([[head(f1), "val"]], "h.const", [[sym("imm-sym"), nth(2, ri)]], None, src, None)
        ains = xa_air_mk_inst(
            [[head(f2), "ptr"]],
            "l.alloc",
            [[sym("imm-i"), nth(0, ri)], [sym("imm-i"), nth(1, ri)]],
            None,
            src,
            None
        )
        s0 = xa_air_mk_inst(
            None,
            "l.store",
            [[sym("imm-type"), "val"], pvar, [sym("imm-i"), 8], [sym("var"), head(f1)]],
            None,
            src,
            None
        )
        acc1 = xa_air_ipa_emit_raw_stores(elems, pvar, 0, fty, src, cons(s0, cons(ains, cons(cins, acc))))
        return [
            cons(xa_air_mk_inst([r_dst], "l.tag", [pvar, [sym("imm-i"), 5]], None, src, None), acc1),
            map_put(u1, head(f2), True),
            tail(f2)
        ]

# Destinations of an `mv` call (the original `dsts`, with a fresh `f64` lane for each unboxed slot) and the re-boxing
# of those slots. Returns `(dsts insts-rev used cnt)`.
def xa_air_ipa_mv_dsts(cls, dsts, src, used, cnt: int, nd, acc):
    if (cls is None):
        return [reverse(nd), acc, used, cnt]
    elif al_eq(head(cls), sym("f64")):
        fr = xa_air_opt_fresh_var("ipa_f", cnt, used)
        return xa_air_ipa_mv_dsts(tail(cls), tail(dsts), src, map_put(used, head(fr), True), tail(fr), cons([head(fr), "f64"], nd), cons(
            xa_air_mk_inst(
                [[xa_air_v_dst_name(head(dsts)), "val"]],
                "h.f64.box",
                [[sym("var"), head(fr)]],
                [["kind", "f64"]],
                src,
                None
            ),
            acc
        ))
    else:
        return xa_air_ipa_mv_dsts(tail(cls), tail(dsts), src, used, cnt, cons(head(dsts), nd), acc)

# Call-site entry of `ins` in caller `caller`: `(callee spec)` for a plain direct `call` of a callee with a spec other
# than `caller` itself, whose capabilities, arguments and `val` results match, or nil.
def xa_air_ipa_site_spec(ins, caller, vt, ccaps, st):
    args = xa_air_inst_args(ins)
    hname = (
        str(xa_air_v_op_arg1(head(args)))
        if (al_equal(str(xa_air_inst_op(ins)), "call") and
            pairp(args) and
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))
        else None
    )
    sp = (
        None
        if ((hname is None) or al_equal(hname, xa_air_fn_name(caller)))
        else (nth(1, st)).get(hname)
    )
    hfn = (
        None
        if ((not pairp(sp)) or al_eq(sp, sym("none")) or al_eq(sp, sym("pending")))
        else (nth(0, st)).get(hname)
    )
    if ((not (hfn is None)) and
        al_truthy(xa_air_ipa_call_ok_p(ins, vt)) and
        al_truthy(xa_air_cap_allowed_p((lambda c: (c if numberp(c) else 0))(xa_air_fn_caps(hfn)), ccaps)) and
        al_truthy(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(hfn), vt)) and
        al_truthy(xa_air_opt_h_inline_dsts_match_p(xa_air_inst_dsts(ins), xa_air_fn_rets(hfn)))):
        return [hname, sp]
    else:
        return None

# Block under construction `(name params attrs insts-rev)` with `ins` appended.
def xa_air_ipa_rc_push(cur, ins):
    return [nth(0, cur), nth(1, cur), nth(2, cur), cons(ins, nth(3, cur))]

# Block under construction with the reversed instructions `insts-rev` appended.
def xa_air_ipa_rc_push_all(cur, insts_rev):
    return [nth(0, cur), nth(1, cur), nth(2, cur), xa_append_fast(insts_rev, nth(3, cur))]

# Finished block of `cur` ending in `term` (the rebuild renumbers ids).
def xa_air_ipa_rc_close(cur, term):
    return xa_air_mk_blk(
        0,
        nth(0, cur),
        nth(1, cur),
        xa_air_list_to_vec(reverse(nth(3, cur))),
        term,
        nth(2, cur)
    )

# Fresh block names for `k` blocks. Returns `(names used cnt)`.
def xa_air_ipa_fresh_blks(k: int, used, cnt: int, acc):
    if (k <= 0):
        return [reverse(acc), used, cnt]
    else:
        fr = xa_air_opt_fresh_var("ipa_rb", cnt, used)
        return xa_air_ipa_fresh_blks(al_wrap((k - 1)), map_put(used, head(fr), True), tail(fr), cons(head(fr), acc))

# Dispatch arm rebuilding the `mix` record with constant `tag` from the call `lanes` (the tag lane first) and jumping
# to `kname` with it. Returns `(block used cnt)`.
def xa_air_ipa_rc_arm(sp, tag, lanes, aname, kname, src, attrs, used, cnt: int):
    er = xa_air_ipa_recon_elems(cons([sym("const"), tag], tail(nth(3, sp))), tail(lanes), tag, src, used, cnt, None, None)
    fr = xa_air_opt_fresh_var("ipa_r", nth(3, er), nth(2, er))
    rr = xa_air_ipa_recon_rec(sp, [head(fr), "val"], nth(0, er), src, map_put(nth(2, er), head(fr), True), tail(fr), nth(1, er))
    term = xa_air_mk_term("jump", [[sym("blk-ref"), kname, [[sym("var"), head(fr)]]]], src, None)
    return [xa_air_ipa_rc_close([aname, None, attrs, nth(0, rr)], term), nth(1, rr), nth(2, rr)]

# Test instructions (reversed onto `acc`) and branch of one dispatch step: `tag-lane == tag` goes to `then`.
# Returns `(insts-rev term used cnt)`.
def xa_air_ipa_rc_test(tag, tag_lane, then, els, src, used, cnt: int, acc):
    f1 = xa_air_opt_fresh_var("ipa_k", cnt, used)
    u1 = map_put(used, head(f1), True)
    f2 = xa_air_opt_fresh_var("ipa_q", tail(f1), u1)
    return [
        cons(
            xa_air_mk_inst([[head(f2), "b1"]], "h.eq", [tag_lane, [sym("var"), head(f1)]], None, src, None),
            cons(xa_air_mk_inst([[head(f1), "val"]], "h.const", [tag], None, src, None), acc)
        ),
        xa_air_mk_term(
            "br",
            [[sym("var"), head(f2)], [sym("blk-ref"), then, None], [sym("blk-ref"), els, None]],
            src,
            None
        ),
        map_put(u1, head(f2), True),
        tail(f2)
    ]

# Emits the dispatch of the remaining tags `tags` (arm names `anames`, test block names `tnames`): `cur` is closed with
# the test of the first tag, the later tests and every arm are added to `out`. Returns `(out used cnt)`.
def xa_air_ipa_rc_chain(sp, tags, anames, tnames, lanes, kname, cur, out, src, attrs, used, cnt: int):
    ar = xa_air_ipa_rc_arm(sp, head(tags), lanes, head(anames), kname, src, attrs, used, cnt)
    if (tail(tags) is None):
        return [
            cons(
                nth(0, ar),
                cons(
                    xa_air_ipa_rc_close(cur, xa_air_mk_term("jump", [[sym("blk-ref"), head(anames), None]], src, None)),
                    out
                )
            ),
            nth(1, ar),
            nth(2, ar)
        ]
    else:
        els = (head(tail(anames)) if (tail(tail(tags)) is None) else head(tnames))
        tr = xa_air_ipa_rc_test(head(tags), head(lanes), head(anames), els, src, nth(1, ar), nth(2, ar), nth(3, cur))
        closed = xa_air_ipa_rc_close([nth(0, cur), nth(1, cur), nth(2, cur), nth(0, tr)], nth(1, tr))
        out1 = cons(nth(0, ar), cons(closed, out))
        if (tail(tail(tags)) is None):
            lr = xa_air_ipa_rc_arm(sp, head(tail(tags)), lanes, head(tail(anames)), kname, src, attrs, nth(2, tr), nth(3, tr))
            return [cons(nth(0, lr), out1), nth(1, lr), nth(2, lr)]
        else:
            return xa_air_ipa_rc_chain(sp, tail(tags), tail(anames), tail(tnames), lanes, kname, [head(tnames), None, attrs, None], out1, src, attrs, nth(2, tr), nth(3, tr))

# Rewrites call `ins` (callee `snm`, spec `sp`) onto block `cur`: an `mv` or plain aggregate site in place; a `mix`
# site closes `cur` with its tag dispatch and continues in a fresh block taking the record. Returns
# `(cur out used cnt)`.
def xa_air_ipa_rc_site(ins, snm, sp, cur, out, attrs, used, cnt: int):
    dsts = xa_air_inst_dsts(ins)
    src = xa_air_inst_src(ins)
    tys = xa_air_ipa_spec_rets(sp)
    cattrs = ([["mv-exact", True]] if (xa_list_len(tys) >= 2) else None)
    cargs = cons([sym("imm-sym"), snm], tail(xa_air_inst_args(ins)))
    if al_eq(head(sp), sym("mv")):
        md = xa_air_ipa_mv_dsts(nth(1, sp), dsts, src, used, cnt, None, None)
        cins = xa_air_mk_inst(nth(0, md), "call", cargs, None, src, cattrs)
        return [xa_air_ipa_rc_push_all(cur, xa_append_fast(nth(1, md), [cins])), out, nth(2, md), nth(3, md)]
    else:
        fd = xa_air_ipa_fresh_dsts(tys, used, cnt, None, None)
        cins = xa_air_mk_inst(nth(0, fd), "call", cargs, None, src, cattrs)
        cur1 = xa_air_ipa_rc_push(cur, cins)
        if (nth(5, sp) is None):
            er = xa_air_ipa_recon_elems(nth(3, sp), nth(1, fd), None, src, nth(2, fd), nth(3, fd), None, None)
            rr = xa_air_ipa_recon_rec(sp, head(dsts), nth(0, er), src, nth(2, er), nth(3, er), nth(1, er))
            return [xa_air_ipa_rc_push_all(cur1, nth(0, rr)), out, nth(1, rr), nth(2, rr)]
        else:
            m = xa_list_len(nth(5, sp))
            bn = xa_air_ipa_fresh_blks(al_wrap((al_wrap((m + al_wrap((m - 2)))) + 1)), nth(2, fd), nth(3, fd), None)
            names = nth(0, bn)
            kname = head(names)
            anames = xa_air_ipa_take(tail(names), m, None)
            tnames = xa_air_ipa_drop(tail(names), m)
            cr = xa_air_ipa_rc_chain(sp, nth(5, sp), anames, tnames, nth(1, fd), kname, cur1, out, src, attrs, nth(1, bn), nth(2, bn))
            return [[kname, [[xa_air_v_dst_name(head(dsts)), "val"]], attrs, None], nth(0, cr), nth(1, cr), nth(2, cr)]

# First `k` elements of `xs`.
def xa_air_ipa_take(xs, k: int, acc):
    if ((k <= 0) or (xs is None)):
        return reverse(acc)
    else:
        return xa_air_ipa_take(tail(xs), al_wrap((k - 1)), cons(head(xs), acc))

# `xs` without its first `k` elements.
def xa_air_ipa_drop(xs, k: int):
    if ((k <= 0) or (xs is None)):
        return xs
    else:
        return xa_air_ipa_drop(tail(xs), al_wrap((k - 1)))

# True when an aggregate call site with destination record `r` may be rewritten under spec `sp` in caller context `cx`:
# the record must not escape, and a `mix` site needs a caller whose blocks may be split.
def xa_air_ipa_agg_site_ok_p(sp, r, cx):
    return (
        (True if (nth(5, sp) is None) else nth(5, cx))
        if (not al_truthy(xa_air_ipa_var_escapes_p(nth(2, cx), 0, nth(3, cx), map_put({}, r, True))))
        else None
    )

# Rewrites the call sites of `insts` from `i` in the non-cold caller block `blk` (`cx` = `(caller ccaps cblocks cnb vt
# split-ok)`): `cur` is the block being built `(name params attrs insts-rev)` and `out` the finished blocks
# (reversed). Returns `(out st used cnt chg)`.
def xa_air_ipa_rc_insts(insts, i: int, n: int, blk, cx, cur, out, st, used, cnt: int, chg):
    if (i >= n):
        return [cons(xa_air_ipa_rc_close(cur, xa_air_blk_term(blk)), out), st, used, cnt, chg]
    else:
        ins = al_vec_ref(insts, i)
        ss = (
            None
            if al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold"))
            else xa_air_ipa_site_spec(ins, nth(0, cx), nth(4, cx), nth(1, cx), st)
        )
        sp = (None if (ss is None) else nth(1, ss))
        ok = (
            (
                True
                if al_eq(head(sp), sym("mv"))
                else xa_air_ipa_agg_site_ok_p(sp, xa_air_v_dst_name(head(xa_air_inst_dsts(ins))), cx)
            )
            if (not (sp is None))
            else None
        )
        sr = (
            xa_air_ipa_get_ret_spec(nth(0, ss), xa_air_fn_attrs(nth(0, cx)), st)
            if al_truthy(ok)
            else None
        )
        if (sr is None):
            return xa_air_ipa_rc_insts(insts, al_wrap((i + 1)), n, blk, cx, xa_air_ipa_rc_push(cur, ins), out, st, used, cnt, chg)
        else:
            r = xa_air_ipa_rc_site(ins, head(sr), sp, cur, out, (["cold"] if al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold")) else None), used, cnt)
            return xa_air_ipa_rc_insts(insts, al_wrap((i + 1)), n, blk, cx, nth(0, r), nth(1, r), tail(sr), nth(2, r), nth(3, r), True)

# Rewrites the call sites of every block of the caller from `b`. Returns `(blocks-rev st used cnt chg)`.
def xa_air_ipa_rc_blks(blocks, b: int, nb: int, cx, st, used, cnt: int, acc, chg):
    if (b >= nb):
        return [acc, st, used, cnt, chg]
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        r = xa_air_ipa_rc_insts(insts, 0, al_len(insts), blk, cx, [xa_air_blk_name(blk), xa_air_blk_params(blk), xa_air_blk_attrs(blk), None], None, st, used, cnt, None)
        return xa_air_ipa_rc_blks(blocks, al_wrap((b + 1)), nb, cx, nth(1, r), nth(2, r), nth(3, r), (xa_append_fast(nth(0, r), acc) if al_truthy(nth(4, r)) else cons(blk, acc)), (chg if al_truthy(chg) else nth(4, r)))

# True when a caller may have blocks split at call sites: no handler block and no catch, arena or `h.case` op.
def xa_air_ipa_split_ok_p(blocks, b: int, nb: int):
    if (b >= nb):
        return True
    elif al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "handler")):
        return None
    elif al_truthy(xa_air_ipa_region_insts_p(xa_air_blk_insts(al_vec_ref(blocks, b)), 0)):
        return None
    else:
        return xa_air_ipa_split_ok_p(blocks, al_wrap((b + 1)), nb)

# True when an instruction of `insts` from `i` opens or closes a catch or arena region or is an `h.case`.
def xa_air_ipa_region_insts_p(insts, i: int):
    if (i >= al_len(insts)):
        return None
    elif al_truthy((
        lambda op:
            al_or(xa_air_sroa_bx_region_op_p(op), lambda: al_equal(op, "h.case"))
    )(str(xa_air_inst_op(al_vec_ref(insts, i))))):
        return True
    else:
        return xa_air_ipa_region_insts_p(insts, al_wrap((i + 1)))

# Adds every block name of `blocks` from `b` to the name set `used`.
def xa_air_ipa_blk_names(blocks, b: int, nb: int, used):
    if (b >= nb):
        return used
    else:
        return xa_air_ipa_blk_names(blocks, al_wrap((b + 1)), nb, map_put(used, xa_air_blk_name(al_vec_ref(blocks, b)), True))

# Applies return-value rewriting to the call sites of one `-O2` (`loop-opt`) caller.
def xa_air_ipa_ret_caller(fn, st):
    if (not al_truthy(xa_air_ipa_loop_opt_p(fn))):
        return cons(fn, st)
    else:
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        vt = xa_air_fn_valtbl(fn)
        ccaps = (lambda c: (c if numberp(c) else 0))(xa_air_fn_caps(fn))
        cx = [fn, ccaps, blocks, nb, vt, xa_air_ipa_split_ok_p(blocks, 0, nb)]
        used = xa_air_ipa_blk_names(blocks, 0, nb, (vt if mapp(vt) else {}))
        r = xa_air_ipa_rc_blks(blocks, 0, nb, cx, st, used, 0, None, None)
        if al_truthy(nth(4, r)):
            return cons(xa_air_opt_rebuild_fn(fn, xa_air_list_to_vec(reverse(nth(0, r)))), nth(1, r))
        else:
            return cons(fn, nth(1, r))

# True when a block of `blocks` from `b` is a `loop-header` (the caller is a loop).
def xa_air_ipa_loop_fn_p(blocks, b: int, nb: int):
    if (b >= nb):
        return None
    elif al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "loop-header")):
        return True
    else:
        return xa_air_ipa_loop_fn_p(blocks, al_wrap((b + 1)), nb)

# One Pass B sweep over `fs` rewriting the callers whose loop-ness is `loops` (loops first, so the module clone
# budget goes to the call sites that repeat). Returns `(funcs st changed)`.
def xa_air_ipa_ret_sroa_loop(fs, loops, st, acc, chg):
    if (fs is None):
        return [reverse(acc), st, chg]
    else:
        fn = head(fs)
        blks = xa_air_fn_blocks(fn)
        r = (
            xa_air_ipa_ret_caller(fn, st)
            if al_eq(loops, xa_air_ipa_loop_fn_p(blks, 0, al_len(blks)))
            else cons(fn, st)
        )
        nfn = head(r)
        return xa_air_ipa_ret_sroa_loop(tail(fs), loops, tail(r), cons(nfn, acc), (chg if al_truthy(chg) else al_bool((not al_eq(nfn, fn)))))

# True when some name of `ks` has a spec in `specs`.
def xa_air_ipa_any_spec_p(ks, specs):
    if (ks is None):
        return None
    elif pairp(specs.get(head(ks))):
        return True
    else:
        return xa_air_ipa_any_spec_p(tail(ks), specs)

# Pass B entry point: unboxes the returns of the callees of `-O2` (`loop-opt`) callers (module data kinds
# `data-kinds` name the `f64` literals).
def xa_air_ipa_ret_sroa(funcs, data_kinds):
    fm = xa_air_sroa_fn_map(funcs, {})
    lcs = xa_air_ipa_ret_locals(map_keys(xa_air_ipa_called_names(funcs, {})), fm, data_kinds, {}, {})
    if al_num_eq(al_len(lcs), 0):
        return funcs
    else:
        specs = xa_air_ipa_spec_fix(map_keys(lcs), lcs, {}, fm, al_wrap((al_len(lcs) + 1)))
        if (not al_truthy(xa_air_ipa_any_spec_p(map_keys(specs), specs))):
            return funcs
        else:
            p1 = xa_air_ipa_ret_sroa_loop(funcs, True, [fm, specs, {}, 0, 0, 0, None, lcs], None, None)
            p2 = xa_air_ipa_ret_sroa_loop(nth(0, p1), None, nth(1, p1), None, None)
            c1 = reverse(nth(6, nth(1, p2)))
            st2 = xa_air_ipa_st_new_fns(nth(1, p2), None)
            p3 = xa_air_ipa_ret_sroa_loop(c1, True, st2, None, None)
            p4 = xa_air_ipa_ret_sroa_loop(nth(0, p3), None, nth(1, p3), None, None)
            if (al_truthy(nth(2, p1)) or al_truthy(nth(2, p2))):
                return xa_append_fast(nth(0, p2), xa_append_fast(nth(0, p4), reverse(nth(6, nth(1, p4)))))
            else:
                return funcs

# Pass B state `st` with its list of new clones replaced by `fns`.
def xa_air_ipa_st_new_fns(st, fns):
    return [nth(0, st), nth(1, st), nth(2, st), nth(3, st), nth(4, st), nth(5, st), fns, nth(7, st)]

# Operand `op` as a comparable immediate (a fixnum, symbol, `nil` or `t`), or nil.
def xa_air_sroa_tt_imm(op):
    tag = (head(op) if pairp(op) else None)
    if al_eq(tag, sym("imm-i")):
        if (xa_air_sroa_imm_int(op) is None):
            return None
        else:
            return op
    elif (al_eq(tag, sym("imm-sym")) or al_eq(tag, sym("imm-nil")) or al_eq(tag, sym("imm-t"))):
        return op
    else:
        return None

# Value of operand `op` during a thread walk: its binding in `env` (an operand, `(cst imm)` for a skipped `h.const`, or
# 'true / 'false for a decided test), then the `h.const` immediate `cvm` records for a variable, else the operand.
def xa_air_sroa_tt_val(op, env, cvm):
    nm = xa_air_sroa_vname(op)
    v0 = (env.get(nm) if ((not (nm is None)) and (nm in env)) else op)
    v = (nth(1, v0) if (pairp(v0) and al_eq(head(v0), sym("cst"))) else v0)
    vn = (None if symbolp(v) else xa_air_sroa_vname(v))
    if ((not (vn is None)) and (vn in cvm)):
        return cvm.get(vn)
    else:
        return v

# Truth ('true / 'false) of `h.eq` on two walk values, decided like AIR-H constant folding (`xa-air-opt-h-eval-eq`:
# symbols compare case-insensitively and `t` is the symbol `t`), or nil unless both are comparable immediates.
def xa_air_sroa_tt_eq(a, b):
    ia = (None if symbolp(a) else xa_air_sroa_tt_imm(a))
    ib = (None if symbolp(b) else xa_air_sroa_tt_imm(b))
    if ((ia is None) or (ib is None)):
        return None
    else:
        r = xa_air_opt_h_eval_eq(ia, ib, {})
        if (r is None):
            return None
        elif al_truthy(tail(r)):
            return sym("true")
        else:
            return sym("false")

# Walk environment after the constant and test instructions of a skipped block: constants bind `(cst imm)` (their
# immediate for tests only: an edge argument never becomes an immediate, which a `val` parameter would read as a raw
# word), decided tests their truth and undecided ones their own name. Returns nil at any other instruction (the walk
# stops before such a block).
def xa_air_sroa_tt_insts(insts, i, n, env, cvm):
    if (i >= n):
        return env
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        d = xa_air_sroa_dst1(ins)
        args = xa_air_inst_args(ins)
        if ((d is None) or (not pairp(args))):
            return None
        elif al_equal(op, "h.const"):
            c = xa_air_sroa_tt_imm(head(args))
            return xa_air_sroa_tt_insts(insts, al_wrap((i + 1)), n, map_put(env, d, ([sym("var"), d] if (c is None) else [sym("cst"), c])), cvm)
        elif ((al_equal(op, "h.eq") or al_equal(op, "h.ne")) and pairp(tail(args))):
            r = xa_air_sroa_tt_eq(xa_air_sroa_tt_val(nth(0, args), env, cvm), xa_air_sroa_tt_val(nth(1, args), env, cvm))
            return xa_air_sroa_tt_insts(insts, al_wrap((i + 1)), n, map_put(env, d, ([sym("var"), d] if (r is None) else (r if al_equal(op, "h.eq") else (sym("false") if al_eq(r, sym("true")) else sym("true"))))), cvm)
        else:
            return None

# Edge arguments `args` under the walk environment (a decided test or a skipped constant stands for its own,
# region-local, name, which the safety check then rejects).
def xa_air_sroa_tt_args(args, env, acc):
    if (args is None):
        return reverse(acc)
    else:
        a = head(args)
        nm = xa_air_sroa_vname(a)
        v = (env.get(nm) if ((not (nm is None)) and (nm in env)) else a)
        return xa_air_sroa_tt_args(tail(args), env, cons((a if (symbolp(v) or al_eq(head(v), sym("cst"))) else v), acc))

# Successor edge `(name args decided)` of a skipped block's terminator under `env`: a `jump`, or the arm of a `br`
# whose condition the walk decided. Nil for any other terminator or an undecided `br`.
def xa_air_sroa_tt_next(term, env):
    op = str(xa_air_term_op(term))
    args = xa_air_term_args(term)
    c = (xa_air_sroa_tt_val(head(args), env, {}) if (al_equal(op, "br") and pairp(args)) else None)
    e = (head(args) if al_equal(op, "jump") else (nth(1, args) if al_eq(c, sym("true")) else (nth(2, args) if al_eq(c, sym("false")) else None)))
    if al_eq(xa_air_v_op_tag(e), sym("blk-ref")):
        return [nth(1, e), xa_air_sroa_tt_args(nth(2, e), env, None), al_bool((not al_equal(op, "jump")))]
    else:
        return None

# Binds block parameters to the walk values of their edge arguments.
def xa_air_sroa_tt_bind(ps, args, env):
    if ((ps is None) or (args is None)):
        return env
    else:
        return xa_air_sroa_tt_bind(tail(ps), tail(args), map_put(env, xa_air_v_param_name(head(ps)), head(args)))

# Follows the edge into block `name` carrying `args` (`cx` = `(blocks blkidx inc badt cvm)`). The first block (the
# join) may have any number of predecessors; each later one is skipped only when the previous block is its sole
# predecessor and it holds nothing but constants and tests. Returns `(target targs decided region)` for the first block
# the walk cannot skip, or nil to abort (a loop header, a special block, an arity mismatch, a cycle, or too long a
# chain). A loop header is never walked through: the retargeted edge would enter its loop below the header, leaving a
# cycle without one.
def xa_air_sroa_tt_walk(name, args, env, cx, steps: int, decided, region):
    bi = (nth(1, cx)).get(name)
    blk = (None if (bi is None) else al_vec_ref(nth(0, cx), bi))
    first = al_bool(al_num_eq(al_len(region), 0))
    if ((blk is None) or
        (name in nth(3, cx)) or
        (name in region) or
        (steps <= 0) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "loop-header")) or
        (not al_num_eq(xa_list_len(xa_air_blk_params(blk)), xa_list_len(args)))):
        return None
    else:
        single = (first if al_truthy(first) else al_bool(al_num_eq(xa_list_len((nth(2, cx)).get(name)), 1)))
        insts = xa_air_blk_insts(blk)
        env1 = xa_air_sroa_tt_bind(xa_air_blk_params(blk), args, env)
        env2 = (xa_air_sroa_tt_insts(insts, 0, al_len(insts), env1, nth(4, cx)) if al_truthy(single) else None)
        nx = (None if (env2 is None) else xa_air_sroa_tt_next(xa_air_blk_term(blk), env2))
        if (not (nx is None)):
            return xa_air_sroa_tt_walk(nth(0, nx), nth(1, nx), env2, cx, al_wrap((steps - 1)), (decided if al_truthy(decided) else nth(2, nx)), map_put(region, name, True))
        elif al_truthy(first):
            return None
        else:
            return [name, args, decided, region]

# Adds the parameters and destinations of the region blocks `names` to the set `s`.
def xa_air_sroa_tt_defs(names, cx, s):
    if (names is None):
        return s
    else:
        blk = al_vec_ref(nth(0, cx), (nth(1, cx)).get(head(names)))
        return xa_air_sroa_tt_defs(tail(names), cx, xa_air_sroa_defs_insts(
            xa_air_blk_insts(blk),
            0,
            al_len(xa_air_blk_insts(blk)),
            xa_air_sroa_defs_dsts(xa_air_blk_params(blk), s)
        ))

# True when an operand of `ops` (block-reference arguments included) names a member of `rn`.
def xa_air_sroa_tt_ops_use_p(ops, rn):
    if (ops is None):
        return None
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        if (al_eq(tag, sym("var")) and (nth(1, op) in rn)):
            return True
        elif al_eq(tag, sym("blk-ref")):
            return xa_air_sroa_tt_ops_use_p(xa_append_fast(nth(2, op), tail(ops)), rn)
        elif al_eq(tag, sym("sw-arm")):
            return xa_air_sroa_tt_ops_use_p(cons(nth(2, op), tail(ops)), rn)
        else:
            return xa_air_sroa_tt_ops_use_p(tail(ops), rn)

# True when a `len-of` fact of `facts` names a member of `rn`.
def xa_air_sroa_tt_facts_use_p(facts, rn):
    if (facts is None):
        return None
    elif (pairp(head(facts)) and al_equal(head(head(facts)), "len-of") and (nth(1, head(facts)) in rn)):
        return True
    else:
        return xa_air_sroa_tt_facts_use_p(tail(facts), rn)

# True when an instruction of `insts` from `i` reads a member of `rn`.
def xa_air_sroa_tt_insts_use_p(insts, i, n, rn):
    if (i >= n):
        return None
    elif (al_truthy(xa_air_sroa_tt_ops_use_p(xa_air_inst_args(al_vec_ref(insts, i)), rn)) or
        al_truthy(xa_air_sroa_tt_facts_use_p(xa_air_inst_facts(al_vec_ref(insts, i)), rn))):
        return True
    else:
        return xa_air_sroa_tt_insts_use_p(insts, al_wrap((i + 1)), n, rn)

# True when the facts of a block parameter of `ps` name a member of `rn` (a `len-of` fact).
def xa_air_sroa_tt_params_use_p(ps, rn):
    if (ps is None):
        return None
    elif al_truthy(xa_air_sroa_tt_facts_use_p((nth(2, head(ps)) if (pairp(tail(head(ps))) and pairp(tail(tail(head(ps))))) else None), rn)):
        return True
    else:
        return xa_air_sroa_tt_params_use_p(tail(ps), rn)

# Worklist search from the thread target: true when a block reachable without entering the region reads a region
# name in an instruction, a terminator or a parameter fact (the retargeted edge would bypass its definition).
def xa_air_sroa_tt_unsafe_p(work, cx, region, rn, seen):
    if (work is None):
        return None
    else:
        nm = head(work)
        bi = (nth(1, cx)).get(nm)
        if ((nm in seen) or (nm in region) or (bi is None)):
            return xa_air_sroa_tt_unsafe_p(tail(work), cx, region, rn, seen)
        else:
            blk = al_vec_ref(nth(0, cx), bi)
            insts = xa_air_blk_insts(blk)
            if (al_truthy(xa_air_sroa_tt_insts_use_p(insts, 0, al_len(insts), rn)) or
                al_truthy(xa_air_sroa_tt_params_use_p(xa_air_blk_params(blk), rn)) or
                al_truthy(xa_air_sroa_tt_ops_use_p(xa_air_term_args(xa_air_blk_term(blk)), rn))):
                return True
            else:
                return xa_air_sroa_tt_unsafe_p(xa_append_fast(xa_air_sroa_succ_names(blk, {}), tail(work)), cx, region, rn, map_put(seen, nm, True))

# Threaded replacement of the edge `e` leaving block `pname`, or nil: the walk must decide a branch, end at an
# ordinary block other than `pname` that is not a loop header, pass it only values defined outside the region, and no
# block it reaches without re-entering the region may read a region name.
def xa_air_sroa_tt_edge(e, pname, cx):
    w = (
        xa_air_sroa_tt_walk(nth(1, e), nth(2, e), {}, cx, 12, None, {})
        if al_eq(xa_air_v_op_tag(e), sym("blk-ref"))
        else None
    )
    if ((w is None) or
        (not al_truthy(nth(2, w))) or
        al_equal(nth(0, w), pname) or
        (pname in nth(3, w))):
        return None
    else:
        tb = al_vec_ref(nth(0, cx), (nth(1, cx)).get(nth(0, w)))
        rn = xa_air_sroa_tt_defs(map_keys(nth(3, w)), cx, {})
        if (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(tb), "loop-header")) or
            al_truthy(xa_air_sroa_tt_ops_use_p(nth(1, w), rn)) or
            al_truthy(xa_air_sroa_tt_unsafe_p([nth(0, w)], cx, nth(3, w), rn, {}))):
            return None
        else:
            return [sym("blk-ref"), nth(0, w), nth(1, w)]

# Terminator arguments `ops` with the first threadable block reference replaced. Returns `(ops . changed)`.
def xa_air_sroa_tt_term_ops(ops, pname, cx, acc):
    if (ops is None):
        return cons(reverse(acc), None)
    else:
        ne = xa_air_sroa_tt_edge(head(ops), pname, cx)
        if (ne is None):
            return xa_air_sroa_tt_term_ops(tail(ops), pname, cx, cons(head(ops), acc))
        else:
            return cons(xa_append_fast(reverse(acc), cons(ne, tail(ops))), True)

# Blocks with the first threadable `jump` / `br` edge (from block `b`) retargeted, or nil when no edge threads.
def xa_air_sroa_tt_scan(blocks, b: int, nb: int, cx):
    if (b >= nb):
        return None
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        op = str(xa_air_term_op(term))
        r = (
            xa_air_sroa_tt_term_ops(xa_air_term_args(term), xa_air_blk_name(blk), cx, None)
            if (al_equal(op, "jump") or al_equal(op, "br"))
            else None
        )
        if ((r is None) or (not al_truthy(tail(r)))):
            return xa_air_sroa_tt_scan(blocks, al_wrap((b + 1)), nb, cx)
        else:
            return xa_air_opt_h_merge_blks(
                blocks,
                0,
                nb,
                map_put({}, b, xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    xa_air_blk_insts(blk),
                    xa_air_mk_term(op, head(r), xa_air_term_src(term), xa_air_term_attrs(term)),
                    xa_air_blk_attrs(blk)
                )),
                None
            )

# Threads up to `fuel` edges, one per round over a freshly indexed CFG. Returns the new blocks, or nil if none threads.
def xa_air_sroa_tt_loop(blocks, nb: int, blkidx, cvm, fuel: int, chg):
    if (fuel <= 0):
        if al_truthy(chg):
            return blocks
        else:
            return None
    else:
        cfg = xa_air_sroa_cfg_loop(blocks, 0, nb, {}, {})
        r = xa_air_sroa_tt_scan(blocks, 0, nb, [blocks, blkidx, head(cfg), tail(cfg), cvm])
        if (r is None):
            if al_truthy(chg):
                return blocks
            else:
                return None
        else:
            return xa_air_sroa_tt_loop(r, nb, blkidx, cvm, al_wrap((fuel - 1)), True)

# Constant-tag jump threading of a handler-free function of at most 600 blocks (`fn` itself when nothing threads).
def xa_air_sroa_tt_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    if ((nb < 3) or (nb > 600) or al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb))):
        return fn
    else:
        r = xa_air_sroa_tt_loop(blocks, nb, xa_air_sroa_blkidx(blocks, 0, nb, {}), xa_air_sroa_cv_scan(blocks, 0, nb, {}), 8, None)
        if (r is None):
            return fn
        else:
            return xa_air_opt_rebuild_fn(fn, r)

# Adds, for each fact-free parameter of `ps` whose argument is a variable, `param -> argument` to `subst` and its index
# to the dropped list of block `bname` in `drop`. Returns `(subst . drop)`.
def xa_air_sroa_f1_params(ps, args, j: int, bname, acc):
    if ((ps is None) or (args is None)):
        return acc
    else:
        p = head(ps)
        a = head(args)
        ok = (
            al_bool(((nth(2, p) if (pairp(tail(p)) and pairp(tail(tail(p)))) else None) is None)) and
            (
                al_bool((not (xa_air_sroa_vname(a) is None))) and
                al_bool((not al_equal(xa_air_sroa_vname(a), xa_air_v_param_name(p))))
            )
        )
        return xa_air_sroa_f1_params(tail(ps), tail(args), al_wrap((j + 1)), bname, (
            cons(
                map_put(head(acc), xa_air_v_param_name(p), a),
                map_put(tail(acc), bname, cons(j, tail(acc).get(bname)))
            )
            if al_truthy(ok)
            else acc
        ))

# Folding plan of blocks `b`.. with exactly one incoming terminator edge (`inc` maps a block to its incoming argument
# lists; entry, handler and instruction-target blocks excluded). Returns `(subst . drop)`.
def xa_air_sroa_f1_plan(blocks, b: int, nb: int, inc, badt, acc):
    if (b >= nb):
        return acc
    else:
        blk = al_vec_ref(blocks, b)
        nm = xa_air_blk_name(blk)
        es = inc.get(nm)
        return xa_air_sroa_f1_plan(blocks, al_wrap((b + 1)), nb, inc, badt, (
            acc
            if ((xa_air_blk_params(blk) is None) or
                (nm in badt) or
                (not pairp(es)) or
                (not (tail(es) is None)))
            else xa_air_sroa_f1_params(xa_air_blk_params(blk), head(es), 0, nm, acc)
        ))

# Final operand of the substitution chain from `op` (at most `fuel` steps), or nil when the chain does not end within
# them (a cycle).
def xa_air_sroa_f1_final(op, subst, fuel: int):
    nm = xa_air_sroa_vname(op)
    rep = (None if (nm is None) else subst.get(nm))
    if (rep is None):
        return op
    elif (fuel <= 0):
        return None
    else:
        return xa_air_sroa_f1_final(rep, subst, al_wrap((fuel - 1)))

# `subst` with every chain of `keys` resolved to its final operand, or nil when one does not end. Flattening first
# keeps the rewrite independent of `xa-air-sroa-resolve`'s fixed step bound, which a longer chain of folded
# single-predecessor parameters would exceed and leave a dropped parameter in use.
def xa_air_sroa_f1_flatten(keys, subst, out):
    if (keys is None):
        return out
    else:
        fin = xa_air_sroa_f1_final(subst.get(head(keys)), subst, al_len(subst))
        if (fin is None):
            return None
        else:
            return xa_air_sroa_f1_flatten(tail(keys), subst, map_put(out, head(keys), fin))

# Replaces the fact-free parameters of every single-predecessor block by the arguments of its incoming edge (`fn`
# itself when none folds, or when a substitution chain is cyclic: unreachable blocks are pruned first, so none is).
def xa_air_sroa_f1_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    cfg = xa_air_sroa_cfg_loop(blocks, 0, nb, {}, {})
    pl = xa_air_sroa_f1_plan(blocks, 1, nb, head(cfg), tail(cfg), cons({}, {}))
    flat = (
        None
        if al_num_eq(al_len(head(pl)), 0)
        else xa_air_sroa_f1_flatten(map_keys(head(pl)), head(pl), {})
    )
    if (flat is None):
        return fn
    else:
        return xa_air_opt_rebuild_fn(
            fn,
            xa_air_sroa_rw_blocks(
                blocks,
                0,
                nb,
                xa_air_sroa_blkidx(blocks, 0, nb, {}),
                {},
                [{}, flat, {}, tail(pl), {}, None],
                None
            )
        )

# Parameter folding, constant folding and pruning, repeated (at most `fuel` more times) while one of them changes
# the function: a dispatch whose tag a fold made constant then loses its dead arm and its join a predecessor.
def xa_air_sroa_tt_settle(fn, fuel: int):
    f1 = xa_air_sroa_f1_fn(fn)
    cf = xa_air_opt_h_cfold(f1)
    pr = xa_air_opt_prune_unreachable(cf)
    if ((fuel <= 0) or (al_eq(f1, fn) and al_eq(cf, f1) and al_eq(pr, cf))):
        return pr
    else:
        return xa_air_sroa_tt_settle(pr, al_wrap((fuel - 1)))

# Constant-tag threading of `fn` followed by the settle loop, or `fn` itself when nothing threads.
def xa_air_sroa_tt_clean(fn):
    t1 = xa_air_sroa_tt_fn(fn)
    if al_eq(t1, fn):
        return fn
    else:
        return xa_air_sroa_tt_settle(xa_air_opt_prune_unreachable(t1), 4)

# Self-test fixture functions, part 1: an `f64` pair returner, its tailcall forwarder and their callers (unboxed
# `(f64 f64)` lanes), and a raw-f64-struct constructor read field by field (unboxed fields, no allocation left).
def xa_air_ipa_ret_st_src_a():
    lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
    return ("  (func rmv_loop ((a f64) (b f64)) -> (val val)\n" + lo + "    (block entry ((a f64) (b f64))\n      (jump lp a b (i 2)))\n" + "    (block lp ((x f64) (y f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n" + "    (block bd ()\n      (= (x1 f64) (l.fadd x y))\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y k1))\n" + "    (block dn ()\n      (= (bx val) (h.f64.box x) (facts (kind f64)))\n      (= (by val) (h.f64.box y) (facts (kind f64)))\n" + "      (ret bx by)))\n" + "  (func rmv_fwd ((a f64) (b f64)) -> (val val)\n" + lo + "    (block entry ((a f64) (b f64))\n      (tailcall (sym rmv_loop) a b)))\n" + "  (func use_rmv ((a f64) (b f64)) -> (f64)\n" + lo + "    (block entry ((a f64) (b f64))\n      (= ((p val) (q val)) (call (sym rmv_fwd) a b) (attr mv-exact t))\n" + "      (= (u f64) (h.f64.unbox p))\n      (= (w f64) (h.f64.unbox q))\n      (= (s f64) (l.fadd u w))\n      (ret s)))\n" + "  (func rv2_loop ((a f64) (b f64)) -> (val)\n" + lo + "    (block entry ((a f64) (b f64))\n      (jump lp a b (i 2)))\n" + "    (block lp ((x f64) (y f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n" + "    (block bd ()\n      (= (x1 f64) (l.fmul x y))\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y k1))\n" + "    (block dn ()\n      (= (s val) (h.const (sym __struct_v2)))\n      (= (p ptr) (l.alloc (i 32) (i 8312)))\n" + "      (l.store (type val) p (i 8) s)\n      (l.store (type f64) p (i 16) x)\n      (l.store (type f64) p (i 24) y)\n" + "      (= (r val) (l.tag p (i 5)))\n      (ret r)))\n" + "  (func use_rv2 ((a f64) (b f64)) -> (f64)\n" + lo + "    (block entry ((a f64) (b f64))\n      (= (r val) (call (sym rv2_loop) a b))\n" + "      (= (x f64) (l.load (type f64) r (i 11)))\n      (= (y f64) (l.load (type f64) r (i 19)))\n" + "      (= (z f64) (l.fadd x y))\n      (ret z)))\n")

# Self-test fixture functions, part 2: a `Result`-shaped returner (`Ok` tag 7 with a fresh `f64` box, `Err` tag 8 with
# a symbol) read by a caller (a `(val val f64)` clone and a tag dispatch at the call site), the same returner whose
# record escapes (kept), and a join of two such records dispatched on their constant tags (threaded: no box left).
def xa_air_ipa_ret_st_src_b():
    lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
    return ("  (func rres_loop ((a f64) (n i64)) -> (val)\n" + lo + "    (block entry ((a f64) (n i64))\n      (jump lp a n))\n" + "    (block lp ((x f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n" + "    (block bd ()\n      (= (k1 i64) (l.sub k (i 1)))\n      (= (ng b1) (l.lt k1 (i 0)))\n      (br ng er lp2))\n" + "    (block lp2 ()\n      (jump lp x k1))\n" + "    (block er ()\n      (= (te val) (h.const (i 8)))\n      (= (m val) (h.const (sym oops)))\n" + "      (= (e val) (h.vec.new te m))\n      (ret e))\n" + "    (block dn ()\n      (= (to val) (h.const (i 7)))\n      (= (bx val) (h.f64.box x) (facts (kind f64)))\n" + "      (= (o val) (h.vec.new to bx))\n      (ret o)))\n" + "  (func use_rres ((a f64)) -> (val)\n" + lo + "    (block entry ((a f64))\n      (= (r val) (call (sym rres_loop) a (i 2)))\n" + "      (= (i1 val) (h.const (i 1)))\n      (= (pv val) (h.vec.ref r i1))\n      (ret pv)))\n" + "  (func use_rres_esc ((a f64)) -> (val)\n" + lo + "    (block entry ((a f64))\n      (= (r val) (call (sym rres_loop) a (i 2)))\n      (ret r)))\n" + "  (func tt_join ((a f64) (f b1)) -> (f64)\n" + lo + "    (block entry ((a f64) (f b1))\n      (br f ok er))\n" + "    (block ok ()\n      (= (t1 val) (h.const (i 7)))\n      (= (bx val) (h.f64.box a) (facts (kind f64)))\n" + "      (= (r1 val) (h.vec.new t1 bx))\n      (jump j r1))\n" + "    (block er ()\n      (= (t2 val) (h.const (i 8)))\n      (= (m val) (h.const (sym oops)))\n" + "      (= (r2 val) (h.vec.new t2 m))\n      (jump j r2))\n" + "    (block j ((r val))\n      (= (i0 val) (h.const (i 0)))\n      (= (tg val) (h.vec.ref r i0))\n      (jump d tg))\n" + "    (block d ((g val))\n      (= (k7 val) (h.const (i 7)))\n      (= (c b1) (h.eq g k7))\n      (br c hit miss))\n" + "    (block hit ()\n      (= (i1 val) (h.const (i 1)))\n      (= (pv val) (h.vec.ref r i1))\n" + "      (= (u f64) (h.f64.unbox pv))\n      (ret u))\n" + "    (block miss ()\n      (= (w f64) (l.fadd a a))\n      (ret w))))\n")

# Self-test fixture functions, part 3: a loop whose back edge passes the constant its header dispatches on (never
# threaded past the header), a dispatch whose target block carries a `len-of` fact on a join parameter (never
# threaded), and an `f64` pair returner declared without the trap effect (its clone unboxes, so it gains it).
def xa_air_ipa_ret_st_src_c():
    lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
    return ("  (func tt_work ((x val)) -> (val)\n    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val))\n      (ret x)))\n" + "  (func tt_hdr ((k val) (tag val)) -> (val)\n" + lo + "    (block entry ((k val) (tag val))\n      (jump hd k tag))\n" + "    (block hd ((a val) (tv val))\n      (attrs loop-header)\n      (= (g val) (h.const (sym go)))\n" + "      (= (c b1) (h.eq tv g))\n      (br c th el))\n" + "    (block th ()\n      (= (z val) (h.const (i 0)))\n      (= (r val) (call (sym tt_work) z))\n" + "      (= (n val) (h.const (i 999)))\n      (= (d b1) (h.eq r n))\n      (br d dn bk))\n" + "    (block dn ()\n      (ret r))\n" + "    (block bk ()\n      (= (o val) (h.const (i 1)))\n      (= (g2 val) (h.const (sym go)))\n      (jump hd o g2))\n" + "    (block el ()\n      (= (q val) (h.const (i 0)))\n      (ret q)))\n" + "  (func tt_lenf ((x val) (c b1)) -> (val)\n" + lo + "    (block entry ((x val) (c b1))\n      (br c pa pb))\n" + "    (block pa ()\n      (= (k7 val) (h.const (i 7)))\n      (jump jn k7 x))\n" + "    (block pb ()\n      (= (k8 val) (h.const (i 8)))\n      (jump jn k8 x))\n" + "    (block jn ((tv val) (v val))\n      (= (s7 val) (h.const (i 7)))\n      (= (e b1) (h.eq tv s7))\n" + "      (br e (tg x) (ot x)))\n" + "    (block tg ((w val ((len-of v))))\n      (ret w))\n" + "    (block ot ((u val))\n      (ret u)))\n" + "  (func rmv_nt ((a f64) (b f64)) -> (val val)\n    (attrs (effects read write alloc move hp div) loop-opt)\n" + "    (block entry ((a f64) (b f64))\n      (jump lp a b (i 2)))\n" + "    (block lp ((x f64) (y f64) (k i64))\n      (attrs loop-header)\n      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n" + "    (block bd ()\n      (= (x1 f64) (l.fadd x y))\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y k1))\n" + "    (block dn ()\n      (= (bx val) (h.f64.box x) (facts (kind f64)))\n      (= (by val) (h.f64.box y) (facts (kind f64)))\n" + "      (ret bx by)))\n" + "  (func use_rmv_nt ((a f64) (b f64)) -> (f64)\n" + lo + "    (block entry ((a f64) (b f64))\n      (= ((p val) (q val)) (call (sym rmv_nt) a b) (attr mv-exact t))\n" + "      (= (u f64) (h.f64.unbox p))\n      (= (w f64) (h.f64.unbox q))\n      (= (s f64) (l.fadd u w))\n      (ret s)))\n")

# Blocks `c<k>`..`c<n>` of the chain fixture, each passing its parameter to the next and the last returning it.
def xa_air_ipa_ret_st_chain_blks(k: int, n: int, acc):
    if (k > n):
        return acc
    else:
        ks = str(k)
        hdr = ("    (block c" + (ks + (" ((p" + (ks + " val))\n"))))
        term = (
            ("      (ret p" + (ks + ")))\n"))
            if al_num_eq(k, n)
            else ("      (jump c" + (str(al_wrap((k + 1))) + (" p" + (ks + "))\n"))))
        )
        return xa_air_ipa_ret_st_chain_blks(al_wrap((k + 1)), n, (acc + (hdr + term)))

# Self-test fixture: `f1_chain`, a chain of `n` single-predecessor blocks each forwarding one parameter, longer than
# the step bound of `xa-air-sroa-resolve`, so folding them must flatten the substitution first.
def xa_air_ipa_ret_st_chain_src(n: int):
    return ("  (func f1_chain ((x val)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n" + ("    (block entry ((x val))\n      (jump c1 x))\n" + xa_air_ipa_ret_st_chain_blks(1, n, "")))

# First block-reference target of the terminator of block `bname` in `fn`, or nil.
def xa_air_ipa_ret_st_target(fn, bname):
    blocks = xa_air_fn_blocks(fn)
    bi = (xa_air_sroa_blkidx(blocks, 0, al_len(blocks), {})).get(bname)
    ops = (None if (bi is None) else xa_air_term_args(xa_air_blk_term(al_vec_ref(blocks, bi))))
    ref = xa_air_ipa_ret_st_first_ref(ops)
    if (ref is None):
        return None
    else:
        return nth(1, ref)

# First block reference among the terminator operands `ops`, or nil.
def xa_air_ipa_ret_st_first_ref(ops):
    if (ops is None):
        return None
    elif al_eq(xa_air_v_op_tag(head(ops)), sym("blk-ref")):
        return head(ops)
    else:
        return xa_air_ipa_ret_st_first_ref(tail(ops))

# Operand returned by the last block of `fn`.
def xa_air_ipa_ret_st_last_ret(fn):
    blocks = xa_air_fn_blocks(fn)
    return head(xa_air_term_args(xa_air_blk_term(al_vec_ref(blocks, al_wrap((al_len(blocks) - 1))))))

# Second half of the return-slot self-test: a 75-block parameter chain folds to the entry parameter and verifies,
# threading never passes a loop header or a `len-of` parameter fact naming a skipped value, and a clone that unboxes
# declares the trap effect. Returns the failing check names consed onto `acc`.
def xa_air_ipa_ret_selftest_b(acc):
    pr = xa_air_parse_str(("(air-module st_ipa_ret_b\n" + (xa_air_ipa_ret_st_src_c() + (xa_air_ipa_ret_st_chain_src(75) + ")\n"))))
    if al_truthy(xa_air_err_p(pr)):
        return cons(("ipa-ret-b-parse: " + str(tail(pr))), acc)
    else:
        m0 = tail(pr)
        ch = xa_air_sroa_f1_fn(xa_air_opt_licm_st_find_fn(m0, "f1_chain"))
        hd = xa_air_sroa_tt_clean(xa_air_opt_licm_st_find_fn(m0, "tt_hdr"))
        lf = xa_air_sroa_tt_clean(xa_air_opt_licm_st_find_fn(m0, "tt_lenf"))
        f1 = xa_air_ipa_ret_sroa(xa_air_mod_funcs(m0), {})
        nt = xa_air_ipa_ret_st_clone(f1, "rmv_nt")
        v0 = xa_air_verify_mod(m0)
        v1 = xa_air_verify_mod(xa_air_ipa_ret_st_mod(m0, [xa_air_opt_licm_st_find_fn(m0, "tt_work"), ch, hd, lf]))
        v2 = xa_air_verify_mod(xa_air_ipa_ret_st_mod(m0, f1))
        return xa_append_fast(
            xa_air_opt_licm_st_fails(
                [
                    xa_air_opt_licm_st_check(al_bool((not (head(v0) is None))), "ipa-ret-b-fixture-verify"),
                    xa_air_opt_licm_st_check(
                        al_equal(xa_air_ipa_ret_st_last_ret(ch), [sym("var"), "x"]),
                        "ipa-ret-f1-chain75-flattened"
                    ),
                    xa_air_opt_licm_st_check(al_bool((not (head(v1) is None))), "ipa-ret-f1-thread-verify"),
                    xa_air_opt_licm_st_check(
                        al_equal(xa_air_ipa_ret_st_target(hd, "bk"), "hd"),
                        "ipa-ret-thread-keeps-loop-header"
                    ),
                    xa_air_opt_licm_st_check(
                        al_equal(xa_air_ipa_ret_st_target(lf, "pa"), "jn"),
                        "ipa-ret-thread-param-fact-use"
                    ),
                    xa_air_opt_licm_st_check(
                        (
                            al_bool((not (nt is None))) and
                            al_bool((not al_num_eq((xa_air_fn_effects(nt) & xa_air_eff_bit("trap")), 0)))
                        ),
                        "ipa-ret-clone-trap-effect"
                    ),
                    xa_air_opt_licm_st_check(al_bool((not (head(v2) is None))), "ipa-ret-b-out-verify")
                ],
                None
            ),
            acc
        )

# Module `m0` with its functions replaced by `fs`.
def xa_air_ipa_ret_st_mod(m0, fs):
    return xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), fs, xa_air_mod_attrs(m0))

# First Pass B clone in `fns` whose `ipa-owner` is `owner`, or nil.
def xa_air_ipa_ret_st_clone(fns, owner):
    if (fns is None):
        return None
    elif al_equal(xa_air_v_get_attr(xa_air_fn_attrs(head(fns)), "ipa-owner"), cons(True, owner)):
        return head(fns)
    else:
        return xa_air_ipa_ret_st_clone(tail(fns), owner)

# Return types of the first function of `fns` whose `ipa-owner` attribute is `owner` (a Pass B clone), or nil.
def xa_air_ipa_ret_st_rets(fns, owner):
    if (fns is None):
        return None
    elif al_equal(xa_air_v_get_attr(xa_air_fn_attrs(head(fns)), "ipa-owner"), cons(True, owner)):
        return xa_air_fn_rets(head(fns))
    else:
        return xa_air_ipa_ret_st_rets(tail(fns), owner)

# Runs the return-slot self-test: Pass B over the fixtures (clone lane types, rewritten and kept call sites), SROA
# after it (no allocation left in the readers), the threading pipeline on the merged dispatch, and the AIR verifier on
# every result. Returns nil on success or a list of failing check names.
def xa_air_ipa_ret_selftest():
    pr = xa_air_parse_str(("(air-module st_ipa_ret\n" + (xa_air_ipa_ret_st_src_a() + xa_air_ipa_ret_st_src_b())))
    if al_truthy(xa_air_err_p(pr)):
        return [("ipa-ret-parse: " + str(tail(pr)))]
    else:
        m0 = tail(pr)
        f1 = xa_air_ipa_ret_sroa(xa_air_mod_funcs(m0), {})
        f2 = xa_air_sroa_st_map(f1, None)
        mb = xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), f1, xa_air_mod_attrs(m0))
        m = xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), f2, xa_air_mod_attrs(m0))
        tj = xa_air_opt_h_fn_dk(xa_air_opt_licm_st_find_fn(m0, "tt_join"), {})
        mt = xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), [tj], xa_air_mod_attrs(m0))
        v0 = xa_air_verify_mod(m0)
        v1 = xa_air_verify_mod(m)
        v2 = xa_air_verify_mod(mt)
        return xa_air_opt_licm_st_fails(
            [
                xa_air_opt_licm_st_check(al_bool((not (head(v0) is None))), "ipa-ret-fixture-verify"),
                xa_air_opt_licm_st_check(al_bool((not (head(v1) is None))), "ipa-ret-out-verify"),
                xa_air_opt_licm_st_check(
                    al_equal(xa_air_ipa_ret_st_rets(f1, "rmv_loop"), ["f64", "f64"]),
                    "ipa-ret-mv-f64-lanes"
                ),
                xa_air_opt_licm_st_check(
                    al_equal(xa_air_ipa_ret_st_rets(f1, "rmv_fwd"), ["f64", "f64"]),
                    "ipa-ret-mv-forwarder"
                ),
                xa_air_opt_licm_st_check(
                    (
                        al_bool(al_num_eq(xa_air_sroa_st_n(m, "use_rmv", "call"), 1)) and
                        al_bool(al_num_eq(xa_air_sroa_st_n(m, "use_rmv", "h.f64.box"), 0))
                    ),
                    "ipa-ret-mv-caller-unboxed"
                ),
                xa_air_opt_licm_st_check(
                    al_equal(xa_air_ipa_ret_st_rets(f1, "rv2_loop"), ["f64", "f64"]),
                    "ipa-ret-raw-f64-lanes"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "use_rv2", "l.alloc"), 0)),
                    "ipa-ret-raw-f64-zero-alloc"
                ),
                xa_air_opt_licm_st_check(
                    al_equal(xa_air_ipa_ret_st_rets(f1, "rres_loop"), ["val", "val", "f64"]),
                    "ipa-ret-mix-lanes"
                ),
                xa_air_opt_licm_st_check(
                    (
                        al_bool(al_num_eq(xa_air_sroa_st_n(mb, "use_rres", "h.vec.new"), 2)) and
                        al_bool(al_num_eq(xa_air_sroa_st_n(mb, "use_rres", "h.eq"), 1))
                    ),
                    "ipa-ret-mix-tag-dispatch"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "use_rres", "h.vec.new"), 0)),
                    "ipa-ret-mix-record-gone"
                ),
                xa_air_opt_licm_st_check(
                    (
                        al_bool(al_num_eq(xa_air_sroa_st_n(mb, "use_rres_esc", "h.vec.new"), 0)) and
                        al_eq(xa_air_opt_licm_st_find_fn(mb, "use_rres_esc"), xa_air_opt_licm_st_find_fn(m0, "use_rres_esc"))
                    ),
                    "ipa-ret-mix-escape-not-rewritten"
                ),
                xa_air_opt_licm_st_check(al_bool((not (head(v2) is None))), "ipa-ret-thread-verify"),
                xa_air_opt_licm_st_check(
                    (
                        al_bool(al_num_eq(xa_air_sroa_st_n(mt, "tt_join", "h.f64.box"), 0)) and
                        al_bool(al_num_eq(xa_air_sroa_st_n(mt, "tt_join", "h.vec.new"), 0))
                    ),
                    "ipa-ret-thread-box-gone"
                )
            ],
            xa_air_ipa_ret_selftest_b(None)
        )

