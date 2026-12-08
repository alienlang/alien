# [Alien pure view (python) | 136 fns, 0 structs | 0 effectful]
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

# True when `fn` carries the `-O2` `loop-opt` attribute.
def xa_air_ipa_loop_opt_p(fn):
    return xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn), "loop-opt")

# True when any block of `blocks` from `b` carries a `handler` attribute.
def xa_air_ipa_has_handler_p(blocks, b: int, nb: int):
    if (b >= nb):
        return None
    elif al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "handler")):
        return True
    else:
        return xa_air_ipa_has_handler_p(blocks, al_wrap((b + 1)), nb)

# True when `fn` is eligible as an IPA callee within `max-insts` total instructions.
def xa_air_ipa_callee_ok_p(fn, max_insts: int):
    if ((fn is None) or al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(fn))):
        return None
    else:
        blks = xa_air_fn_blocks(fn)
        nb = al_len(blks)
        return (
            al_bool((nb > 0)) and
            (
                al_bool(al_num_eq(xa_list_len(xa_air_blk_params(blks[0])), xa_list_len(xa_air_fn_params(fn)))) and
                (
                    al_bool((not al_truthy(xa_air_ipa_has_handler_p(blks, 0, nb)))) and
                    al_bool((xa_air_opt_h_inline_count_insts_blks(blks, 0, nb, 0) <= max_insts))
                )
            )
        )

# True when a `call` instruction has no attributes or facts blocking IPA specialization.
def xa_air_ipa_call_ok_p(ins, vt):
    attrs = xa_air_inst_attrs(ins)
    facts = xa_air_inst_facts(ins)
    return (
        al_bool((not al_truthy(xa_air_v_has_attr_p(attrs, "noinline")))) and
        (
            al_bool((not al_truthy(xa_air_v_has_attr_p(attrs, "ret-guard")))) and
            (
                al_bool((not al_truthy(xa_air_v_has_attr_p(attrs, "cap")))) and
                (
                    al_bool((not al_truthy(xa_air_v_has_attr_p(attrs, "caps")))) and
                    (
                        al_bool((not al_truthy(xa_air_v_has_fact_p(facts, "unique")))) and
                        (
                            al_bool((not al_truthy(xa_air_v_has_fact_p(facts, "consuming")))) and
                            al_bool((not al_truthy(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(ins), vt))))
                        )
                    )
                )
            )
        )
    )

# Returns the originating source function name of `fn`, preserving any existing `ipa-owner` attribute.
def xa_air_ipa_origin_name(fn):
    a = xa_air_v_get_attr(xa_air_fn_attrs(fn), "ipa-owner")
    if (pairp(a) and stringp(tail(a))):
        return tail(a)
    else:
        return xa_air_fn_name(fn)

# Strips `entry`, `ffi-export`, and `ipa-owner` attributes from `attrs` for a specialized clone.
def xa_air_ipa_strip_clone_attrs(attrs, acc):
    if (attrs is None):
        return reverse(acc)
    elif al_truthy((
        lambda a:
            (
                True
                if al_equal(a, "entry")
                else (
                    True
                    if al_equal(a, "ffi-export")
                    else (
                        (
                            lambda k:
                                (al_equal(k, "entry") or (al_equal(k, "ffi-export") or al_equal(k, "ipa-owner")))
                        )(str(head(a)))
                        if pairp(a)
                        else None
                    )
                )
            )
    )(head(attrs))):
        return xa_air_ipa_strip_clone_attrs(tail(attrs), acc)
    else:
        return xa_air_ipa_strip_clone_attrs(tail(attrs), cons(head(attrs), acc))

# Builds clone function attributes from `attrs`, `caller-attrs`, and originating source name `own`:
# strips `entry`/`ffi-export`, copies `loop-opt`/`no-loop-vec`/`acr-preempt` from `caller-attrs`, and attaches `ipa-owner`.
def xa_air_ipa_clone_attrs(attrs, caller_attrs, own):
    base = xa_air_ipa_strip_clone_attrs(attrs, None)
    a1 = (base if al_truthy(xa_air_opt_licm_tag_p(base, "loop-opt")) else cons("loop-opt", base))
    a2 = (
        cons("no-loop-vec", a1)
        if (al_truthy(xa_air_opt_licm_tag_p(caller_attrs, "no-loop-vec")) and
            (not al_truthy(xa_air_opt_licm_tag_p(a1, "no-loop-vec"))))
        else a1
    )
    a3 = (
        cons("acr-preempt", a2)
        if (al_truthy(xa_air_opt_licm_tag_p(caller_attrs, "acr-preempt")) and
            (not al_truthy(xa_air_opt_licm_tag_p(a2, "acr-preempt"))))
        else a2
    )
    return cons([sym("ipa-owner"), own], a3)

# Drops any `(bmask ...)` attribute from `attrs` (argument positions change when HOF calls are specialized).
def xa_air_ipa_drop_bmask(attrs, acc):
    if (attrs is None):
        return reverse(acc)
    elif (pairp(head(attrs)) and al_equal(str(head(head(attrs))), "bmask")):
        return xa_air_ipa_drop_bmask(tail(attrs), acc)
    else:
        return xa_air_ipa_drop_bmask(tail(attrs), cons(head(attrs), acc))

# Allocates a fresh ASCII-safe module-private function name `__ipa_<pfx>_<id>` not in `fm`.
def xa_air_ipa_fresh_name(pfx, id: int, fm):
    cand = ("__ipa_" + (pfx + ("_" + str(id))))
    if (cand in fm):
        return xa_air_ipa_fresh_name(pfx, al_wrap((id + 1)), fm)
    else:
        return cons(cand, al_wrap((id + 1)))

# True when every operand of `ops` has type `val` in `vt` and carries neither `unique` nor `consuming`.
def xa_air_ipa_val_caps_ok_p(ops, vt):
    if (ops is None):
        return True
    elif (not al_eq(xa_air_v_op_tag(head(ops)), sym("var"))):
        return None
    else:
        nm = xa_air_v_op_arg1(head(ops))
        ty = xa_air_v_op_type(head(ops), vt)
        fs = xa_air_v_val_facts(nm, vt)
        if ((not (ty is None)) and
            al_equal(str(ty), "val") and
            (not al_truthy(xa_air_v_has_fact_p(fs, "unique"))) and
            (not al_truthy(xa_air_v_has_fact_p(fs, "consuming")))):
            return xa_air_ipa_val_caps_ok_p(tail(ops), vt)
        else:
            return None

# True when every operand of `ops` has type `val` in `vt`.
def xa_air_ipa_ops_all_val_p(ops, vt):
    if (ops is None):
        return True
    else:
        ty = xa_air_v_op_type(head(ops), vt)
        if ((not (ty is None)) and al_equal(str(ty), "val")):
            return xa_air_ipa_ops_all_val_p(tail(ops), vt)
        else:
            return None

# True when any operand of `ops` references a variable in `vset` (recursing into blk-ref/sw-arm).
def xa_air_ipa_ops_ref_p(ops, vset):
    if (ops is None):
        return None
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        if al_eq(tag, sym("var")):
            if (nth(1, op) in vset):
                return True
            else:
                return xa_air_ipa_ops_ref_p(tail(ops), vset)
        elif al_eq(tag, sym("blk-ref")):
            return xa_air_ipa_ops_ref_p(xa_append_fast(nth(2, op), tail(ops)), vset)
        elif al_eq(tag, sym("sw-arm")):
            return xa_air_ipa_ops_ref_p(cons(nth(2, op), tail(ops)), vset)
        else:
            return xa_air_ipa_ops_ref_p(tail(ops), vset)

# True when any operand of `ops` except index `skip` references a variable in `vset`.
def xa_air_ipa_ops_ref_except_p(ops, i: int, skip: int, vset):
    if (ops is None):
        return None
    elif al_num_eq(i, skip):
        return xa_air_ipa_ops_ref_except_p(tail(ops), al_wrap((i + 1)), skip, vset)
    elif (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) and (xa_air_v_op_arg1(head(ops)) in vset)):
        return True
    else:
        return xa_air_ipa_ops_ref_except_p(tail(ops), al_wrap((i + 1)), skip, vset)

# Builds a list of `n` copies of `v`.
def xa_air_ipa_repeat(n: int, v, acc):
    if (n <= 0):
        return acc
    else:
        return xa_air_ipa_repeat(al_wrap((n - 1)), v, cons(v, acc))

# Gets the integer count for `k` in map `m`, defaulting to 0.
def xa_air_ipa_get_cnt(m, k):
    v = m.get(k)
    if (v is None):
        return 0
    else:
        return v

# Resolves `opnd` to a known local `h.clo.new` closure `(lam-name lam-fn caps k)` in `caller`, or nil.
def xa_air_ipa_clo_origin(opnd, caller, fm):
    if (not al_eq(xa_air_v_op_tag(opnd), sym("var"))):
        return None
    else:
        vt = xa_air_fn_valtbl(caller)
        ve = vt.get(xa_air_v_op_arg1(opnd))
        if ((ve is None) or (not al_equal(nth(5, ve), "h.clo.new"))):
            return None
        else:
            ins = al_vec_ref(xa_air_blk_insts(al_vec_ref(xa_air_fn_blocks(caller), nth(3, ve))), nth(4, ve))
            args = xa_air_inst_args(ins)
            lname = (
                str(xa_air_v_op_arg1(head(args)))
                if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))
                else None
            )
            lfn = (None if (lname is None) else fm.get(lname))
            caps = (tail(args) if pairp(args) else None)
            nc = xa_list_len(caps)
            if ((lfn is None) or
                (nc > 4) or
                (not al_truthy(xa_air_sroa_lam_ok_p(lfn))) or
                (not al_truthy(xa_air_ipa_val_caps_ok_p(caps, vt)))):
                return None
            else:
                lblks = xa_air_fn_blocks(lfn)
                lnb = al_len(lblks)
                ok = (
                    al_bool(al_num_eq(al_len(xa_air_sroa_self_scan(lblks, 0, lnb, {})), 0))
                    if al_num_eq(nc, 0)
                    else al_bool((not al_truthy(xa_air_opt_h_inline_entry_has_pred_p(lblks, 0, lnb, xa_air_fn_blkidx(lfn)))))
                )
                if al_truthy(ok):
                    return [lname, lfn, caps, nc]
                else:
                    return None

# Records incoming block-reference argument lists for each target block name into `inc`.
def xa_air_ipa_add_inc_ops(ops, inc):
    if (ops is None):
        return inc
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        if al_eq(tag, sym("blk-ref")):
            bn = nth(1, op)
            return xa_air_ipa_add_inc_ops(tail(ops), map_put(inc, bn, cons(nth(2, op), inc.get(bn))))
        elif al_eq(tag, sym("sw-arm")):
            return xa_air_ipa_add_inc_ops(cons(nth(2, op), tail(ops)), inc)
        else:
            return xa_air_ipa_add_inc_ops(tail(ops), inc)

# Collects all incoming edge argument lists per block name across `blocks`.
def xa_air_ipa_collect_inc(blocks, b: int, nb: int, inc):
    if (b >= nb):
        return inc
    else:
        term = xa_air_blk_term(al_vec_ref(blocks, b))
        return xa_air_ipa_collect_inc(blocks, al_wrap((b + 1)), nb, (inc if (term is None) else xa_air_ipa_add_inc_ops(xa_air_term_args(term), inc)))

# True when every incoming edge list in `edges` passes a variable in `aset` at index `pos`.
def xa_air_ipa_edges_all_in_p(edges, pos: int, aset):
    if (edges is None):
        return True
    else:
        a = nth(pos, head(edges))
        if ((not (a is None)) and al_eq(xa_air_v_op_tag(a), sym("var")) and (xa_air_v_op_arg1(a) in aset)):
            return xa_air_ipa_edges_all_in_p(tail(edges), pos, aset)
        else:
            return None

# Seeds candidate alias set with `root` and every non-entry block parameter of type `val`.
def xa_air_ipa_seed_bp(params, j: int, bname, pinfo, aset):
    if (params is None):
        return cons(pinfo, aset)
    else:
        p = head(params)
        nm = xa_air_v_param_name(p)
        ty = str(xa_air_v_param_type(p))
        if al_equal(ty, "val"):
            return xa_air_ipa_seed_bp(tail(params), al_wrap((j + 1)), bname, map_put(pinfo, nm, cons(bname, j)), map_put(aset, nm, True))
        else:
            return xa_air_ipa_seed_bp(tail(params), al_wrap((j + 1)), bname, pinfo, aset)

# Seeds candidate alias block parameters across blocks `1..nb-1`.
def xa_air_ipa_seed_blks(blocks, b: int, nb: int, pinfo, aset):
    if (b >= nb):
        return cons(pinfo, aset)
    else:
        blk = al_vec_ref(blocks, b)
        r = xa_air_ipa_seed_bp(xa_air_blk_params(blk), 0, xa_air_blk_name(blk), pinfo, aset)
        return xa_air_ipa_seed_blks(blocks, al_wrap((b + 1)), nb, head(r), tail(r))

# Prunes one round of candidate block parameters whose incoming edges are not all in `aset`.
def xa_air_ipa_prune_bp(ks, pinfo, inc, aset, chg):
    if (ks is None):
        return cons(aset, chg)
    else:
        nm = head(ks)
        pj = pinfo.get(nm)
        edges = inc.get(head(pj))
        ok = (xa_air_ipa_edges_all_in_p(edges, tail(pj), aset) if pairp(edges) else None)
        if al_truthy(ok):
            return xa_air_ipa_prune_bp(tail(ks), pinfo, inc, aset, chg)
        else:
            return xa_air_ipa_prune_bp(tail(ks), pinfo, inc, map_del(aset, nm), True)

# Greatest-fixed-point computation of block-parameter aliases of entry parameter `root`.
def xa_air_ipa_alias_gfp(pinfo, inc, aset, fuel: int):
    if (fuel <= 0):
        return aset
    else:
        r = xa_air_ipa_prune_bp(map_keys(pinfo), pinfo, inc, aset, None)
        if al_truthy(tail(r)):
            return xa_air_ipa_alias_gfp(pinfo, inc, head(r), al_wrap((fuel - 1)))
        else:
            return head(r)

# Computes the alias set of entry parameter `idx` in `hof`, or nil if entry back-edges break it.
def xa_air_ipa_hof_aliases(hof, idx: int):
    blocks = xa_air_fn_blocks(hof)
    nb = al_len(blocks)
    e = blocks[0]
    p = nth(idx, xa_air_blk_params(e))
    if ((p is None) or (not al_equal(str(xa_air_v_param_type(p)), "val"))):
        return None
    else:
        root = xa_air_v_param_name(p)
        inc = xa_air_ipa_collect_inc(blocks, 0, nb, {})
        sd = xa_air_ipa_seed_blks(blocks, 1, nb, {}, map_put({}, root, True))
        aset = xa_air_ipa_alias_gfp(head(sd), inc, tail(sd), al_wrap((al_len(head(sd)) + 2)))
        e_edges = inc.get(xa_air_blk_name(e))
        if ((e_edges is None) or al_truthy(xa_air_ipa_edges_all_in_p(e_edges, idx, aset))):
            return aset
        else:
            return None

# Classifies one instruction's uses of `aset` inside `hof`; returns updated `sites` or nil on escape.
def xa_air_ipa_hof_cls_inst(ins, key, hof_name, hof_params, hof_rets, idx: int, larity: int, vt, aset, sites):
    args = xa_air_inst_args(ins)
    if (not al_truthy(xa_air_ipa_ops_ref_p(args, aset))):
        return sites
    else:
        op = str(xa_air_inst_op(ins))
        dsts = xa_air_inst_dsts(ins)
        if (al_equal(op, "call.clo") and
            pairp(args) and
            al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
            (xa_air_v_op_arg1(head(args)) in aset) and
            (not al_truthy(xa_air_ipa_ops_ref_p(tail(args), aset))) and
            pairp(dsts) and
            (tail(dsts) is None) and
            al_equal(str(xa_air_v_dst_type(head(dsts))), "val") and
            al_truthy(xa_air_sroa_clo_attrs_ok(xa_air_inst_attrs(ins))) and
            al_num_eq(xa_list_len(tail(args)), larity) and
            al_truthy(xa_air_ipa_ops_all_val_p(tail(args), vt))):
            return map_put(sites, key, sym("clo"))
        elif (al_equal(op, "call.rt") and
            pairp(args) and
            pairp(tail(args)) and
            al_equal(xa_air_v_callee_name(args), "rt_b_funcall") and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
            (xa_air_v_op_arg1(nth(1, args)) in aset) and
            (not al_truthy(xa_air_ipa_ops_ref_p(tail(tail(args)), aset))) and
            pairp(dsts) and
            (tail(dsts) is None) and
            al_equal(str(xa_air_v_dst_type(head(dsts))), "val") and
            al_truthy(xa_air_sroa_clo_attrs_ok(xa_air_inst_attrs(ins))) and
            al_num_eq(xa_list_len(tail(tail(args))), larity) and
            al_truthy(xa_air_ipa_ops_all_val_p(tail(tail(args)), vt))):
            return map_put(sites, key, sym("fc"))
        elif (al_equal(op, "call") and
            pairp(args) and
            al_equal(xa_air_v_callee_name(args), hof_name) and
            al_truthy(xa_air_ipa_call_ok_p(ins, vt)) and
            al_truthy(xa_air_opt_h_inline_args_match_p(tail(args), hof_params, vt)) and
            al_truthy(xa_air_opt_h_inline_dsts_match_p(dsts, hof_rets)) and
            al_truthy((
                lambda a:
                    (
                        al_bool((not (a is None))) and
                        (al_eq(xa_air_v_op_tag(a), sym("var")) and al_bool((xa_air_v_op_arg1(a) in aset)))
                    )
            )(nth(idx, tail(args)))) and
            (not al_truthy(xa_air_ipa_ops_ref_except_p(tail(args), 0, idx, aset)))):
            return map_put(sites, key, sym("self"))
        else:
            return None

# Classifies all instructions of block `b` inside `hof`.
def xa_air_ipa_hof_cls_insts(insts, i: int, n: int, b: int, hof_name, hof_params, hof_rets, idx: int, larity: int, vt, aset, sites):
    if (sites is None):
        return None
    elif (i >= n):
        return sites
    else:
        ns = xa_air_ipa_hof_cls_inst(al_vec_ref(insts, i), xa_air_sroa_key(b, i), hof_name, hof_params, hof_rets, idx, larity, vt, aset, sites)
        return xa_air_ipa_hof_cls_insts(insts, al_wrap((i + 1)), n, b, hof_name, hof_params, hof_rets, idx, larity, vt, aset, ns)

# Checks that every edge argument in `bargs` that belongs to `aset` lands on a target param in `aset`.
def xa_air_ipa_hof_edge_ok_p(bargs, tparams, aset):
    if ((bargs is None) and (tparams is None)):
        return True
    elif ((bargs is None) or (tparams is None)):
        return None
    else:
        a = head(bargs)
        tp = head(tparams)
        if (al_eq(xa_air_v_op_tag(a), sym("var")) and
            (xa_air_v_op_arg1(a) in aset) and
            (not (xa_air_v_param_name(tp) in aset))):
            return None
        else:
            return xa_air_ipa_hof_edge_ok_p(tail(bargs), tail(tparams), aset)

# Checks all `blk-ref` targets of a jump/br/switch terminator for `aset` escapes.
def xa_air_ipa_hof_branch_ok_p(ops, blocks, blkidx, aset):
    if (ops is None):
        return True
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        if al_eq(tag, sym("var")):
            if (nth(1, op) in aset):
                return None
            else:
                return xa_air_ipa_hof_branch_ok_p(tail(ops), blocks, blkidx, aset)
        elif al_eq(tag, sym("blk-ref")):
            bi = blkidx.get(nth(1, op))
            if ((bi is None) or
                (not al_truthy(xa_air_ipa_hof_edge_ok_p(nth(2, op), xa_air_blk_params(al_vec_ref(blocks, bi)), aset)))):
                return None
            else:
                return xa_air_ipa_hof_branch_ok_p(tail(ops), blocks, blkidx, aset)
        elif al_eq(tag, sym("sw-arm")):
            return xa_air_ipa_hof_branch_ok_p(cons(nth(2, op), tail(ops)), blocks, blkidx, aset)
        else:
            return xa_air_ipa_hof_branch_ok_p(tail(ops), blocks, blkidx, aset)

# Classifies one block's terminator for `aset`; returns updated `tsites` or nil on escape.
def xa_air_ipa_hof_cls_term(term, b: int, blocks, blkidx, hof_name, hof_params, hof_rets, idx: int, larity: int, vt, aset, tsites):
    if (term is None):
        return tsites
    else:
        args = xa_air_term_args(term)
        if (not al_truthy(xa_air_ipa_ops_ref_p(args, aset))):
            return tsites
        else:
            op = str(xa_air_term_op(term))
            if (al_equal(op, "jump") or al_equal(op, "br") or al_equal(op, "switch")):
                if al_truthy(xa_air_ipa_hof_branch_ok_p(args, blocks, blkidx, aset)):
                    return tsites
                else:
                    return None
            elif (al_equal(op, "tailcall.clo") and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
                (xa_air_v_op_arg1(head(args)) in aset) and
                (not al_truthy(xa_air_ipa_ops_ref_p(tail(args), aset))) and
                al_equal(hof_rets, ["val"]) and
                al_truthy(xa_air_sroa_clo_attrs_ok(xa_air_term_attrs(term))) and
                al_num_eq(xa_list_len(tail(args)), larity) and
                al_truthy(xa_air_ipa_ops_all_val_p(tail(args), vt))):
                return map_put(tsites, b, sym("tail-clo"))
            elif (al_equal(op, "tailcall") and
                pairp(args) and
                al_equal(xa_air_v_callee_name(args), hof_name) and
                (xa_air_term_attrs(term) is None) and
                al_truthy(xa_air_opt_h_inline_args_match_p(tail(args), hof_params, vt)) and
                al_truthy((
                    lambda a:
                        (
                            al_bool((not (a is None))) and
                            (al_eq(xa_air_v_op_tag(a), sym("var")) and al_bool((xa_air_v_op_arg1(a) in aset)))
                        )
                )(nth(idx, tail(args)))) and
                (not al_truthy(xa_air_ipa_ops_ref_except_p(tail(args), 0, idx, aset)))):
                return map_put(tsites, b, sym("tail-self"))
            else:
                return None

# True when `sites` or `tsites` contains at least one actual closure invocation (`clo`/`fc`/`tail-clo`).
def xa_air_ipa_has_invoke_p(ks, m):
    if (ks is None):
        return None
    elif al_truthy((
        lambda v:
            (al_eq(v, sym("clo")) or (al_eq(v, sym("fc")) or al_eq(v, sym("tail-clo"))))
    )(m.get(head(ks)))):
        return True
    else:
        return xa_air_ipa_has_invoke_p(tail(ks), m)

# Walks all blocks of `hof` classifying uses of `aset`; returns `(aset sites tsites)` or nil.
def xa_air_ipa_hof_scan_blks(blocks, b: int, nb: int, blkidx, hof_name, hof_params, hof_rets, idx: int, larity: int, vt, aset, sites, tsites):
    if (b >= nb):
        if (al_truthy(xa_air_ipa_has_invoke_p(map_keys(sites), sites)) or
            al_truthy(xa_air_ipa_has_invoke_p(map_keys(tsites), tsites))):
            return [aset, sites, tsites]
        else:
            return None
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        s1 = xa_air_ipa_hof_cls_insts(insts, 0, al_len(insts), b, hof_name, hof_params, hof_rets, idx, larity, vt, aset, sites)
        if (s1 is None):
            return None
        else:
            t1 = xa_air_ipa_hof_cls_term(xa_air_blk_term(blk), b, blocks, blkidx, hof_name, hof_params, hof_rets, idx, larity, vt, aset, tsites)
            if (t1 is None):
                return None
            else:
                return xa_air_ipa_hof_scan_blks(blocks, al_wrap((b + 1)), nb, blkidx, hof_name, hof_params, hof_rets, idx, larity, vt, aset, s1, t1)

# Analyzes whether `hof` can be specialized for parameter `idx` with a lambda of arity `larity`.
def xa_air_ipa_hof_analyze(hof, idx: int, larity: int):
    aset = xa_air_ipa_hof_aliases(hof, idx)
    if (aset is None):
        return None
    else:
        blocks = xa_air_fn_blocks(hof)
        return xa_air_ipa_hof_scan_blks(blocks, 0, al_len(blocks), xa_air_fn_blkidx(hof), xa_air_fn_name(hof), xa_air_fn_params(hof), xa_air_fn_rets(hof), idx, larity, xa_air_fn_valtbl(hof), aset, {}, {})

# Drops parameters whose names belong to `aset` from `params`.
def xa_air_ipa_drop_alias_params(params, aset, acc):
    if (params is None):
        return reverse(acc)
    else:
        p = head(params)
        return xa_air_ipa_drop_alias_params(tail(params), aset, (acc if (xa_air_v_param_name(p) in aset) else cons(p, acc)))

# Drops edge arguments corresponding to target block parameters in `aset`.
def xa_air_ipa_drop_alias_args(bargs, tparams, aset, acc):
    if ((bargs is None) or (tparams is None)):
        return reverse(acc)
    else:
        return xa_air_ipa_drop_alias_args(tail(bargs), tail(tparams), aset, (acc if (xa_air_v_param_name(head(tparams)) in aset) else cons(head(bargs), acc)))

# Rewrites one `blk-ref` operand for a cloned HOF terminator: drops alias args and prepends `cap-vars` on entry edges.
def xa_air_ipa_hof_rw_blk_ref(op, blocks, blkidx, entry_name, cap_vars, aset):
    bn = nth(1, op)
    bi = blkidx.get(bn)
    tparams = xa_air_blk_params(al_vec_ref(blocks, bi))
    kept = xa_air_ipa_drop_alias_args(nth(2, op), tparams, aset, None)
    nargs = (xa_append_fast(cap_vars, kept) if al_equal(bn, entry_name) else kept)
    return [sym("blk-ref"), bn, nargs]

# Rewrites `blk-ref` / `sw-arm` operands in a cloned HOF terminator: drops alias args and prepends `cap-vars` on entry edges.
def xa_air_ipa_hof_rw_term_ops(ops, blocks, blkidx, entry_name, cap_vars, aset, acc):
    if (ops is None):
        return reverse(acc)
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        if al_eq(tag, sym("blk-ref")):
            return xa_air_ipa_hof_rw_term_ops(tail(ops), blocks, blkidx, entry_name, cap_vars, aset, cons(xa_air_ipa_hof_rw_blk_ref(op, blocks, blkidx, entry_name, cap_vars, aset), acc))
        elif al_eq(tag, sym("sw-arm")):
            tgt = nth(2, op)
            nr = (
                xa_air_ipa_hof_rw_blk_ref(tgt, blocks, blkidx, entry_name, cap_vars, aset)
                if (pairp(tgt) and al_eq(head(tgt), sym("blk-ref")))
                else tgt
            )
            return xa_air_ipa_hof_rw_term_ops(tail(ops), blocks, blkidx, entry_name, cap_vars, aset, cons([sym("sw-arm"), nth(1, op), nr], acc))
        else:
            return xa_air_ipa_hof_rw_term_ops(tail(ops), blocks, blkidx, entry_name, cap_vars, aset, cons(op, acc))

# Rewrites one block's instructions for a specialized HOF clone.
def xa_air_ipa_hof_rw_insts(insts, i: int, n: int, b: int, sites, lam_tgt, new_name, cap_vars, idx: int, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = al_vec_ref(insts, i)
        s = sites.get(xa_air_sroa_key(b, i))
        args = xa_air_inst_args(ins)
        nins = (xa_air_mk_inst(
            xa_air_inst_dsts(ins),
            "call",
            cons([sym("imm-sym"), lam_tgt], xa_append_fast(cap_vars, tail(args))),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            None
        ) if al_eq(s, sym("clo")) else (xa_air_mk_inst(
            xa_air_inst_dsts(ins),
            "call",
            cons([sym("imm-sym"), lam_tgt], xa_append_fast(cap_vars, tail(tail(args)))),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            None
        ) if al_eq(s, sym("fc")) else (xa_air_mk_inst(
            xa_air_inst_dsts(ins),
            "call",
            cons(
                [sym("imm-sym"), new_name],
                xa_append_fast(cap_vars, xa_air_sroa_drop_nth(tail(args), idx, None))
            ),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_ipa_drop_bmask(xa_air_inst_attrs(ins), None)
        ) if al_eq(s, sym("self")) else ins)))
        return xa_air_ipa_hof_rw_insts(insts, al_wrap((i + 1)), n, b, sites, lam_tgt, new_name, cap_vars, idx, cons(nins, acc))

# Rewrites all blocks of `hof` into its specialized clone body.
def xa_air_ipa_hof_rw_blks(blocks, b: int, nb: int, blkidx, entry_name, pre, cap_vars, idx: int, lam_tgt, new_name, aset, sites, tsites, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        ninsts = xa_air_ipa_hof_rw_insts(insts, 0, al_len(insts), b, sites, lam_tgt, new_name, cap_vars, idx, None)
        bparams0 = xa_air_ipa_drop_alias_params(xa_air_blk_params(blk), aset, None)
        nbparams = (xa_append_fast(pre, bparams0) if al_num_eq(b, 0) else bparams0)
        t0 = xa_air_blk_term(blk)
        ts = tsites.get(b)
        nterm = (xa_air_mk_term(
            "tailcall",
            cons([sym("imm-sym"), lam_tgt], xa_append_fast(cap_vars, tail(xa_air_term_args(t0)))),
            xa_air_term_src(t0),
            None
        ) if al_eq(ts, sym("tail-clo")) else (xa_air_mk_term(
            "tailcall",
            cons(
                [sym("imm-sym"), new_name],
                xa_append_fast(cap_vars, xa_air_sroa_drop_nth(tail(xa_air_term_args(t0)), idx, None))
            ),
            xa_air_term_src(t0),
            None
        ) if al_eq(ts, sym("tail-self")) else (t0 if (t0 is None) else xa_air_mk_term(
            xa_air_term_op(t0),
            xa_air_ipa_hof_rw_term_ops(xa_air_term_args(t0), blocks, blkidx, entry_name, cap_vars, aset, None),
            xa_air_term_src(t0),
            xa_air_term_attrs(t0)
        ))))
        return xa_air_ipa_hof_rw_blks(blocks, al_wrap((b + 1)), nb, blkidx, entry_name, pre, cap_vars, idx, lam_tgt, new_name, aset, sites, tsites, cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                nbparams,
                ninsts,
                nterm,
                xa_air_blk_attrs(blk)
            ),
            acc
        ))

# Clones `hof` specialized for parameter `idx` -> direct calls to `lam-tgt` with `ncaps` leading capture params.
def xa_air_ipa_hof_clone(hof, idx: int, new_name, lam_tgt, ncaps: int, an, caller_attrs):
    blocks = xa_air_fn_blocks(hof)
    nb = al_len(blocks)
    blkidx = xa_air_fn_blkidx(hof)
    entry_name = xa_air_blk_name(blocks[0])
    pre = xa_air_sroa_cap_params(ncaps, 0, xa_air_sroa_defnames(blocks, 0, nb, {}), {}, None)
    cap_vars = xa_air_sroa_param_vars(pre, None)
    nblks = xa_air_ipa_hof_rw_blks(blocks, 0, nb, blkidx, entry_name, pre, cap_vars, idx, lam_tgt, new_name, nth(0, an), nth(1, an), nth(2, an), None)
    nparams = xa_append_fast(pre, xa_air_sroa_drop_nth(xa_air_fn_params(hof), idx, None))
    nattrs = xa_air_ipa_clone_attrs(xa_air_fn_attrs(hof), caller_attrs, xa_air_ipa_origin_name(hof))
    return xa_air_opt_rebuild_fn(
        xa_air_mk_fn(
            new_name,
            nparams,
            xa_air_fn_rets(hof),
            xa_air_fn_effects(hof),
            xa_air_fn_caps(hof),
            nblks,
            {},
            None,
            {},
            nattrs
        ),
        nblks
    )

# Finds the first argument index `idx` of `cargs` backed by a known local closure whose HOF parameter is specializable.
# Returns `(idx lam-name lam-fn caps nc an)` or nil.
def xa_air_ipa_pick_hof_arg(cargs, idx: int, caller, hof, fm):
    if (cargs is None):
        return None
    else:
        orig = xa_air_ipa_clo_origin(head(cargs), caller, fm)
        if (orig is None):
            return xa_air_ipa_pick_hof_arg(tail(cargs), al_wrap((idx + 1)), caller, hof, fm)
        else:
            lfn = nth(1, orig)
            hcaps = (lambda c: (c if numberp(c) else 0))(xa_air_fn_caps(hof))
            lcaps = (lambda c: (c if numberp(c) else 0))(xa_air_fn_caps(lfn))
            an = (
                xa_air_ipa_hof_analyze(hof, idx, xa_list_len(xa_air_fn_params(lfn)))
                if al_truthy(xa_air_cap_allowed_p(lcaps, hcaps))
                else None
            )
            if (not (an is None)):
                return [idx, nth(0, orig), lfn, nth(2, orig), nth(3, orig), an]
            else:
                return xa_air_ipa_pick_hof_arg(tail(cargs), al_wrap((idx + 1)), caller, hof, fm)

# Obtains or builds the unpacked lambda target for `(lam-name lfn nc)` in HOF pass state `st`.
# State `st` is `(fm lam-cache hof-cache per-cnt tot-cnt next-id new-fns)`. Returns `(tgt-name . st2)` or nil.
def xa_air_ipa_get_lam_tgt(lname, lfn, nc: int, caller_attrs, st):
    if al_num_eq(nc, 0):
        return cons(lname, st)
    else:
        lcache = nth(1, st)
        lkey = (lname + (":" + str(nc)))
        hit = lcache.get(lkey)
        if (not (hit is None)):
            return cons(hit, st)
        else:
            fr = xa_air_ipa_fresh_name("lam", nth(5, st), nth(0, st))
            enm = head(fr)
            nid = tail(fr)
            ef0 = xa_air_sroa_env_fn(lfn, nc, enm)
            if (ef0 is None):
                return None
            else:
                ef = xa_air_mk_fn(
                    xa_air_fn_name(ef0),
                    xa_air_fn_params(ef0),
                    xa_air_fn_rets(ef0),
                    xa_air_fn_effects(ef0),
                    xa_air_fn_caps(ef0),
                    xa_air_fn_blocks(ef0),
                    xa_air_fn_valtbl(ef0),
                    xa_air_fn_valord(ef0),
                    xa_air_fn_blkidx(ef0),
                    xa_air_ipa_clone_attrs(xa_air_fn_attrs(ef0), caller_attrs, xa_air_ipa_origin_name(lfn))
                )
                st2 = [
                    map_put(nth(0, st), enm, ef),
                    map_put(lcache, lkey, enm),
                    nth(2, st),
                    nth(3, st),
                    nth(4, st),
                    nid,
                    cons(ef, nth(6, st))
                ]
                return cons(enm, st2)

# Obtains or builds the specialized HOF clone for `(hof idx lname lfn nc an)` within clone budgets (<=4/callee, <=24/mod).
# Returns `(spec-name . st2)` or nil. The cache key `<idx>:<nc>:<len hname>:<hname><lname>` is injective (decimal
# integers, length-prefixed `hname`), so no function-name text can make two specializations share one clone.
def xa_air_ipa_get_hof_spec(hof, idx: int, lname, lfn, nc: int, an, caller_attrs, st):
    hname = xa_air_fn_name(hof)
    hcache = nth(2, st)
    hkey = (str(idx) + (":" + (str(nc) + (":" + (str(al_len(hname)) + (":" + (hname + lname)))))))
    hit = hcache.get(hkey)
    if (not (hit is None)):
        return cons(hit, st)
    else:
        pc = xa_air_ipa_get_cnt(nth(3, st), hname)
        tc = nth(4, st)
        if ((pc >= 4) or (tc >= 24)):
            return None
        else:
            lr = xa_air_ipa_get_lam_tgt(lname, lfn, nc, caller_attrs, st)
            if (lr is None):
                return None
            else:
                ltgt = head(lr)
                st1 = tail(lr)
                fr = xa_air_ipa_fresh_name("hof", nth(5, st1), nth(0, st1))
                snm = head(fr)
                nid = tail(fr)
                sfn = xa_air_ipa_hof_clone(hof, idx, snm, ltgt, nc, an, caller_attrs)
                st2 = [
                    map_put(nth(0, st1), snm, sfn),
                    nth(1, st1),
                    map_put(nth(2, st1), hkey, snm),
                    map_put(nth(3, st1), hname, al_wrap((pc + 1))),
                    al_wrap((tc + 1)),
                    nid,
                    cons(sfn, nth(6, st1))
                ]
                return cons(snm, st2)

# Attempts to specialize one `call` instruction in `caller`; returns `(new-inst st2 changed)`.
def xa_air_ipa_hof_rw_call(ins, caller, caller_caps, st):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    vt = xa_air_fn_valtbl(caller)
    if (not (al_equal(op, "call") and
        pairp(args) and
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) and
        al_truthy(xa_air_ipa_call_ok_p(ins, vt)))):
        return [ins, st, None]
    else:
        hname = str(xa_air_v_op_arg1(head(args)))
        hof = (None if al_equal(hname, xa_air_fn_name(caller)) else (nth(0, st)).get(hname))
        if ((hof is None) or
            (not al_truthy(xa_air_ipa_callee_ok_p(hof, 180))) or
            (not al_truthy(xa_air_cap_allowed_p((lambda c: (c if numberp(c) else 0))(xa_air_fn_caps(hof)), caller_caps))) or
            (not al_truthy(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(hof), vt))) or
            (not al_truthy(xa_air_opt_h_inline_dsts_match_p(xa_air_inst_dsts(ins), xa_air_fn_rets(hof))))):
            return [ins, st, None]
        else:
            pick = xa_air_ipa_pick_hof_arg(tail(args), 0, caller, hof, nth(0, st))
            if (pick is None):
                return [ins, st, None]
            else:
                sr = xa_air_ipa_get_hof_spec(hof, nth(0, pick), nth(1, pick), nth(2, pick), nth(4, pick), nth(5, pick), xa_air_fn_attrs(caller), st)
                if (sr is None):
                    return [ins, st, None]
                else:
                    snm = head(sr)
                    nargs = cons(
                        [sym("imm-sym"), snm],
                        xa_append_fast(nth(3, pick), xa_air_sroa_drop_nth(tail(args), nth(0, pick), None))
                    )
                    nins = xa_air_mk_inst(
                        xa_air_inst_dsts(ins),
                        "call",
                        nargs,
                        xa_air_inst_facts(ins),
                        xa_air_inst_src(ins),
                        xa_air_ipa_drop_bmask(xa_air_inst_attrs(ins), None)
                    )
                    return [nins, tail(sr), True]

# Attempts to specialize one `tailcall` terminator in `caller`; returns `(new-term st2 changed)`.
def xa_air_ipa_hof_rw_tail(term, caller, caller_caps, st):
    if ((term is None) or
        (not al_equal(str(xa_air_term_op(term)), "tailcall")) or
        (not (xa_air_term_attrs(term) is None))):
        return [term, st, None]
    else:
        args = xa_air_term_args(term)
        vt = xa_air_fn_valtbl(caller)
        if (not (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))):
            return [term, st, None]
        else:
            hname = str(xa_air_v_op_arg1(head(args)))
            hof = (None if al_equal(hname, xa_air_fn_name(caller)) else (nth(0, st)).get(hname))
            if ((hof is None) or
                (not al_truthy(xa_air_ipa_callee_ok_p(hof, 180))) or
                (not al_truthy(xa_air_cap_allowed_p((lambda c: (c if numberp(c) else 0))(xa_air_fn_caps(hof)), caller_caps))) or
                (not al_truthy(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(hof), vt))) or
                (not al_equal(xa_air_fn_rets(hof), xa_air_fn_rets(caller)))):
                return [term, st, None]
            else:
                pick = xa_air_ipa_pick_hof_arg(tail(args), 0, caller, hof, nth(0, st))
                if (pick is None):
                    return [term, st, None]
                else:
                    sr = xa_air_ipa_get_hof_spec(hof, nth(0, pick), nth(1, pick), nth(2, pick), nth(4, pick), nth(5, pick), xa_air_fn_attrs(caller), st)
                    if (sr is None):
                        return [term, st, None]
                    else:
                        snm = head(sr)
                        nargs = cons(
                            [sym("imm-sym"), snm],
                            xa_append_fast(nth(3, pick), xa_air_sroa_drop_nth(tail(args), nth(0, pick), None))
                        )
                        nterm = xa_air_mk_term("tailcall", nargs, xa_air_term_src(term), None)
                        return [nterm, tail(sr), True]

# Rewrites instructions of one caller block for HOF specialization.
def xa_air_ipa_hof_caller_insts(insts, i: int, n: int, caller, caller_caps, st, acc, chg):
    if (i >= n):
        return [(xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts), st, chg]
    else:
        r = xa_air_ipa_hof_rw_call(al_vec_ref(insts, i), caller, caller_caps, st)
        return xa_air_ipa_hof_caller_insts(insts, al_wrap((i + 1)), n, caller, caller_caps, nth(1, r), cons(nth(0, r), acc), (chg if al_truthy(chg) else nth(2, r)))

# Rewrites all blocks of `caller` for HOF specialization.
def xa_air_ipa_hof_caller_blks(blocks, b: int, nb: int, caller, caller_caps, st, acc, chg):
    if (b >= nb):
        return [(xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else blocks), st, chg]
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        ir = xa_air_ipa_hof_caller_insts(insts, 0, al_len(insts), caller, caller_caps, st, None, None)
        tr = xa_air_ipa_hof_rw_tail(xa_air_blk_term(blk), caller, caller_caps, nth(1, ir))
        bchg = al_or(nth(2, ir), lambda: nth(2, tr))
        nblk = (
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, ir),
                nth(0, tr),
                xa_air_blk_attrs(blk)
            )
            if al_truthy(bchg)
            else blk
        )
        return xa_air_ipa_hof_caller_blks(blocks, al_wrap((b + 1)), nb, caller, caller_caps, nth(1, tr), cons(nblk, acc), (chg if al_truthy(chg) else bchg))

# Drops unused `h.clo.new` instructions in one block after HOF specialization.
def xa_air_ipa_drop_dead_clo_insts(insts, i: int, n: int, uses, acc, chg):
    if (i >= n):
        return cons((xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts), chg)
    else:
        ins = al_vec_ref(insts, i)
        d0 = xa_air_sroa_dst1(ins)
        dead = (
            al_bool((not (d0 is None))) and
            (al_equal(str(xa_air_inst_op(ins)), "h.clo.new") and al_bool((not (d0 in uses))))
        )
        return xa_air_ipa_drop_dead_clo_insts(insts, al_wrap((i + 1)), n, uses, (acc if al_truthy(dead) else cons(ins, acc)), (chg if al_truthy(chg) else dead))

# Drops unused `h.clo.new` instructions across all blocks of a rewritten caller.
def xa_air_ipa_drop_dead_clo_blks(blocks, b: int, nb: int, uses, acc, chg):
    if (b >= nb):
        if al_truthy(chg):
            return xa_air_list_to_vec(reverse(acc))
        else:
            return blocks
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        r = xa_air_ipa_drop_dead_clo_insts(insts, 0, al_len(insts), uses, None, None)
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
        return xa_air_ipa_drop_dead_clo_blks(blocks, al_wrap((b + 1)), nb, uses, cons(nblk, acc), (chg if al_truthy(chg) else tail(r)))

# True when `fn` is a synthetic one-shot top-level init function (`__air_top_init` or `__air_top_init_<N>`).
def xa_air_ipa_top_init_p(fn):
    nm = xa_air_fn_name(fn)
    n = al_len(nm)
    return (
        True
        if al_equal(nm, "__air_top_init")
        else (string_eq_at(nm, 0, "__air_top_init_") if (n > 15) else None)
    )

# True when a block of `blocks` from `b` makes a closure (`h.clo.new`): every HOF specialization needs a known local
# closure argument (xa-air-ipa-clo-origin), so a caller without one is skipped before any call site is screened.
def xa_air_ipa_blks_clo_new_p(blocks, b: int, nb: int):
    if (b >= nb):
        return None
    elif al_truthy((
        lambda insts:
            xa_air_ipa_insts_clo_new_p(insts, 0, al_len(insts))
    )(xa_air_blk_insts(al_vec_ref(blocks, b)))):
        return True
    else:
        return xa_air_ipa_blks_clo_new_p(blocks, al_wrap((b + 1)), nb)

# True when an instruction of `insts` from `i` is an `h.clo.new`.
def xa_air_ipa_insts_clo_new_p(insts, i: int, n: int):
    if (i >= n):
        return None
    elif al_equal(str(xa_air_inst_op(al_vec_ref(insts, i))), "h.clo.new"):
        return True
    else:
        return xa_air_ipa_insts_clo_new_p(insts, al_wrap((i + 1)), n)

# Specializes HOF call sites inside one `-O2` (`loop-opt`) caller function, skipping one-shot `__air_top_init`.
def xa_air_ipa_hof_caller(fn, st):
    if ((not al_truthy(xa_air_ipa_loop_opt_p(fn))) or
        al_truthy(xa_air_ipa_top_init_p(fn)) or
        (not al_truthy(xa_air_ipa_blks_clo_new_p(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)))))):
        return cons(fn, st)
    else:
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        ccaps = (lambda c: (c if numberp(c) else 0))(xa_air_fn_caps(fn))
        r = xa_air_ipa_hof_caller_blks(blocks, 0, nb, fn, ccaps, st, None, None)
        if (not al_truthy(nth(2, r))):
            return cons(fn, nth(1, r))
        else:
            b1 = nth(0, r)
            uses = xa_air_opt_count_uses_blks(b1, 0, nb, {})
            b2 = xa_air_ipa_drop_dead_clo_blks(b1, 0, nb, uses, None, None)
            return cons(xa_air_opt_rebuild_fn(fn, b2), nth(1, r))

# Iterates Pass A across all module functions, returning `(funcs . final-st)`.
def xa_air_ipa_spec_hof_loop(fs, orig, st, acc, chg):
    if (fs is None):
        if (not al_truthy(chg)):
            return cons(orig, st)
        else:
            return cons(xa_append_fast(reverse(acc), reverse(nth(6, st))), st)
    else:
        fn = head(fs)
        r = xa_air_ipa_hof_caller(fn, st)
        nfn = head(r)
        return xa_air_ipa_spec_hof_loop(tail(fs), orig, tail(r), cons(nfn, acc), (chg if al_truthy(chg) else al_bool((not al_eq(nfn, fn)))))

# Pass A entry point: specializes HOF call sites in `-O2` (`loop-opt`) callers (up to 2 rounds, <= 24 HOF clones total).
def xa_air_ipa_spec_hof(funcs, data_kinds):
    fm = xa_air_sroa_fn_map(funcs, {})
    st = [fm, {}, {}, {}, 0, 0, None]
    p1 = xa_air_ipa_spec_hof_loop(funcs, funcs, st, None, None)
    r1 = head(p1)
    st1 = tail(p1)
    if al_eq(r1, funcs):
        return funcs
    else:
        fm2 = xa_air_sroa_fn_map(r1, {})
        st2 = [fm2, nth(1, st1), nth(2, st1), nth(3, st1), nth(4, st1), nth(5, st1), None]
        return head(xa_air_ipa_spec_hof_loop(r1, r1, st2, None, None))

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

# Scans instructions between `alloc-idx+1` and `tag-idx-1` for stores into raw-i64-struct `pnm`.
# Returns `(sym-name slots-map del-map store-cnt)` or nil on mismatch.
def xa_air_ipa_scan_raw_stores(insts, i: int, end: int, pnm, nf: int, fn, sym_nm, slots, dels, scnt: int):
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
            return xa_air_ipa_scan_raw_stores(insts, al_wrap((i + 1)), end, pnm, nf, fn, sym_nm, slots, dels, scnt)
        elif (not (al_equal(op, "l.store") and
            al_num_eq(xa_list_len(args), 4) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(1, args)), pnm))):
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
                    return xa_air_ipa_scan_raw_stores(insts, al_wrap((i + 1)), end, pnm, nf, fn, sn, slots, map_put(dels, i, True), al_wrap((scnt + 1)))
            elif (al_equal(sty, "i64") and
                (not (off is None)) and
                (off >= 16) and
                al_num_eq((al_wrap((off - 16)) % 8), 0)):
                slot = al_wrap((al_wrap((off - 16)) // 8))
                if ((slot < 0) or (slot >= nf) or (slot in slots)):
                    return None
                else:
                    return xa_air_ipa_scan_raw_stores(insts, al_wrap((i + 1)), end, pnm, nf, fn, sym_nm, map_put(slots, slot, val_op), map_put(dels, i, True), al_wrap((scnt + 1)))
            else:
                return None

# Collects ordered slot operands `0..nf-1` from `slots-map`.
def xa_air_ipa_slots_list(slots, k: int, nf: int, acc):
    if (k >= nf):
        return reverse(acc)
    else:
        return xa_air_ipa_slots_list(slots, al_wrap((k + 1)), nf, cons(slots.get(k), acc))

# Recognizes a fresh `raw-i64-struct` allocation ending at `tag-idx` in `insts`, returning `(shape ftys fops dels)` or nil.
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
            nf = (
                al_wrap((al_wrap((sz - 16)) // 8))
                if ((not (sz is None)) and (sz >= 24) and al_num_eq((al_wrap((sz - 16)) % 8), 0))
                else -1
            )
            if ((nf < 1) or
                (nf > 4) or
                (hdr is None) or
                (not al_num_eq((hdr & 255), 152)) or
                (not al_num_eq(xa_air_ipa_get_cnt(use_cnt, pnm), al_wrap((nf + 2))))):
                return None
            else:
                sr = xa_air_ipa_scan_raw_stores(insts, al_wrap((aidx + 1)), tag_idx, pnm, nf, fn, None, {}, map_put(map_put({}, aidx, True), tag_idx, True), 0)
                if (sr is None):
                    return None
                else:
                    return [
                        [sym("raw-i64"), sz, hdr, nth(0, sr), nf],
                        xa_air_ipa_repeat(nf, "i64", None),
                        xa_air_ipa_slots_list(nth(1, sr), 0, nf, None),
                        nth(2, sr)
                    ]

# Recognizes a single `ret` block's fresh aggregate return `(shape ftys fops dels)` or nil.
def xa_air_ipa_match_ret_blk(blk, fn, use_cnt):
    term = xa_air_blk_term(blk)
    targs = xa_air_term_args(term)
    if (not (pairp(targs) and (tail(targs) is None) and al_eq(xa_air_v_op_tag(head(targs)), sym("var")))):
        return None
    else:
        rv = xa_air_v_op_arg1(head(targs))
        insts = xa_air_blk_insts(blk)
        ni = al_len(insts)
        didx = (
            xa_air_ipa_find_def_idx(insts, 0, ni, rv)
            if al_num_eq(xa_air_ipa_get_cnt(use_cnt, rv), 1)
            else -1
        )
        if (didx < 0):
            return None
        else:
            ins = al_vec_ref(insts, didx)
            op = str(xa_air_inst_op(ins))
            args = xa_air_inst_args(ins)
            na = xa_list_len(args)
            if (al_equal(op, "h.cons") and al_num_eq(na, 2)):
                return [[sym("cons")], ["val", "val"], args, map_put({}, didx, True)]
            elif (al_equal(op, "h.vec.new") and (na >= 1) and (na <= 5)):
                sym0 = (xa_air_ipa_const_sym_of(head(args), fn) if (na >= 2) else None)
                if (not (sym0 is None)):
                    return [
                        [sym("vec"), na, sym0],
                        xa_air_ipa_repeat(al_wrap((na - 1)), "val", None),
                        tail(args),
                        map_put({}, didx, True)
                    ]
                elif (na <= 4):
                    return [[sym("vec"), na, None], xa_air_ipa_repeat(na, "val", None), args, map_put({}, didx, True)]
                else:
                    return None
            elif al_equal(op, "l.tag"):
                return xa_air_ipa_match_raw_ret(insts, didx, ins, fn, use_cnt)
            else:
                return None

# Walks all blocks of `fn` verifying every `ret` returns the same fresh aggregate shape; returns `(shape ftys rmap)` or nil.
def xa_air_ipa_ret_scan_blks(blocks, b: int, nb: int, fn, use_cnt, shape, ftys, rmap):
    if (b >= nb):
        if ((shape is None) or al_num_eq(al_len(rmap), 0)):
            return None
        else:
            return [shape, ftys, rmap]
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        op = ("" if (term is None) else str(xa_air_term_op(term)))
        if (al_equal(op, "jump") or al_equal(op, "br") or al_equal(op, "switch") or al_equal(op, "trap")):
            return xa_air_ipa_ret_scan_blks(blocks, al_wrap((b + 1)), nb, fn, use_cnt, shape, ftys, rmap)
        elif al_equal(op, "ret"):
            m = xa_air_ipa_match_ret_blk(blk, fn, use_cnt)
            if ((m is None) or ((not (shape is None)) and (not al_equal(shape, nth(0, m))))):
                return None
            else:
                return xa_air_ipa_ret_scan_blks(blocks, al_wrap((b + 1)), nb, fn, use_cnt, nth(0, m), nth(1, m), map_put(rmap, b, cons(nth(2, m), nth(3, m))))
        else:
            return None

# True when every terminator of `blocks` from `b` is a `jump` / `br` / `switch` / `trap`, or a `ret` of one variable
# its own block defines by `h.cons`, `h.vec.new` or `l.tag`: the use-count-free shape test xa-air-ipa-ret-scan-blks
# needs to pass, so the whole-function use count is only taken for a function that can still match.
def xa_air_ipa_ret_shape_p(blocks, b: int, nb: int):
    if (b >= nb):
        return True
    else:
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        op = ("" if (term is None) else str(xa_air_term_op(term)))
        if (al_equal(op, "jump") or al_equal(op, "br") or al_equal(op, "switch") or al_equal(op, "trap")):
            return xa_air_ipa_ret_shape_p(blocks, al_wrap((b + 1)), nb)
        elif (not al_equal(op, "ret")):
            return None
        else:
            targs = xa_air_term_args(term)
            insts = xa_air_blk_insts(blk)
            di = (
                xa_air_ipa_find_def_idx(insts, 0, al_len(insts), xa_air_v_op_arg1(head(targs)))
                if (pairp(targs) and (tail(targs) is None) and al_eq(xa_air_v_op_tag(head(targs)), sym("var")))
                else -1
            )
            dop = ("" if (di < 0) else str(xa_air_inst_op(al_vec_ref(insts, di))))
            if (al_equal(dop, "h.cons") or al_equal(dop, "h.vec.new") or al_equal(dop, "l.tag")):
                return xa_air_ipa_ret_shape_p(blocks, al_wrap((b + 1)), nb)
            else:
                return None

# Analyzes `fn` as a single-shape fresh-aggregate returner; returns `(shape ftys rmap)` or nil.
def xa_air_ipa_ret_analyze(fn):
    if ((not al_equal(xa_air_fn_rets(fn), ["val"])) or
        (not al_truthy(xa_air_ipa_ret_shape_p(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn))))) or
        (not al_truthy(xa_air_ipa_callee_ok_p(fn, 600)))):
        return None
    else:
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        use_cnt = xa_air_opt_count_uses_blks(blocks, 0, nb, {})
        return xa_air_ipa_ret_scan_blks(blocks, 0, nb, fn, use_cnt, None, None, {})

# Drops instruction indices in `dels` from `insts`.
def xa_air_ipa_drop_inst_idxs(insts, i: int, n: int, dels, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_ipa_drop_inst_idxs(insts, al_wrap((i + 1)), n, dels, (acc if (i in dels) else cons(al_vec_ref(insts, i), acc)))

# Rewrites blocks of `fn` into its unboxed multi-return clone body.
def xa_air_ipa_ret_clone_blks(blocks, b: int, nb: int, rmap, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        ri = rmap.get(b)
        if (ri is None):
            return xa_air_ipa_ret_clone_blks(blocks, al_wrap((b + 1)), nb, rmap, cons(blk, acc))
        else:
            insts = xa_air_blk_insts(blk)
            ninsts = xa_air_ipa_drop_inst_idxs(insts, 0, al_len(insts), tail(ri), None)
            t0 = xa_air_blk_term(blk)
            nterm = xa_air_mk_term("ret", head(ri), xa_air_term_src(t0), None)
            return xa_air_ipa_ret_clone_blks(blocks, al_wrap((b + 1)), nb, rmap, cons(
                xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    ninsts,
                    nterm,
                    xa_air_blk_attrs(blk)
                ),
                acc
            ))

# Clones `fn` into an unboxed multi-return function `new-name` returning `ftys`.
def xa_air_ipa_ret_clone(fn, new_name, ftys, rmap, caller_attrs):
    blocks = xa_air_fn_blocks(fn)
    nblks = xa_air_ipa_ret_clone_blks(blocks, 0, al_len(blocks), rmap, None)
    nattrs = xa_air_ipa_clone_attrs(xa_air_fn_attrs(fn), caller_attrs, xa_air_ipa_origin_name(fn))
    return xa_air_opt_rebuild_fn(
        xa_air_mk_fn(
            new_name,
            xa_air_fn_params(fn),
            ftys,
            xa_air_fn_effects(fn),
            xa_air_fn_caps(fn),
            nblks,
            {},
            None,
            {},
            nattrs
        ),
        nblks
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

# Allocates fresh SSA destination specs `(name ty)` for each field type in `ftys`.
def xa_air_ipa_fresh_dsts(ftys, used, cnt: int, dsts, vars):
    if (ftys is None):
        return [reverse(dsts), reverse(vars), used, cnt]
    else:
        fr = xa_air_opt_fresh_var("ipa_f", cnt, used)
        nm = head(fr)
        ncnt = tail(fr)
        return xa_air_ipa_fresh_dsts(tail(ftys), map_put(used, nm, True), ncnt, cons([nm, head(ftys)], dsts), cons([sym("var"), nm], vars))

# Emits raw-i64-struct field stores `off = 16 + 8*k` onto reversed `acc`.
def xa_air_ipa_emit_raw_stores(fvars, pvar, k: int, src, acc):
    if (fvars is None):
        return acc
    else:
        return xa_air_ipa_emit_raw_stores(tail(fvars), pvar, al_wrap((k + 1)), src, cons(
            xa_air_mk_inst(
                None,
                "l.store",
                [[sym("imm-type"), "i64"], pvar, [sym("imm-i"), al_wrap((16 + al_wrap((k * 8))))], head(fvars)],
                None,
                src,
                None
            ),
            acc
        ))

# Emits local reconstruction of `r-dst` from unboxed field vars `fvars` according to `shape`, onto reversed `acc`.
def xa_air_ipa_emit_recon(shape, r_dst, fvars, src, used, cnt: int, acc):
    kind = head(shape)
    if al_eq(kind, sym("cons")):
        return [cons(xa_air_mk_inst([r_dst], "h.cons", fvars, None, src, None), acc), used, cnt]
    elif al_eq(kind, sym("vec")):
        sym0 = nth(2, shape)
        if (sym0 is None):
            return [cons(xa_air_mk_inst([r_dst], "h.vec.new", fvars, None, src, None), acc), used, cnt]
        else:
            fr = xa_air_opt_fresh_var("ipa_s", cnt, used)
            snm = head(fr)
            ncnt = tail(fr)
            u1 = map_put(used, snm, True)
            cins = xa_air_mk_inst([[snm, "val"]], "h.const", [[sym("imm-sym"), sym0]], None, src, None)
            vins = xa_air_mk_inst([r_dst], "h.vec.new", cons([sym("var"), snm], fvars), None, src, None)
            return [cons(vins, cons(cins, acc)), u1, ncnt]
    elif al_eq(kind, sym("raw-i64")):
        sz = nth(1, shape)
        hdr = nth(2, shape)
        sym0 = nth(3, shape)
        f1 = xa_air_opt_fresh_var("ipa_s", cnt, used)
        snm = head(f1)
        u1 = map_put(used, snm, True)
        f2 = xa_air_opt_fresh_var("ipa_p", tail(f1), u1)
        pnm = head(f2)
        u2 = map_put(u1, pnm, True)
        pvar = [sym("var"), pnm]
        cins = xa_air_mk_inst([[snm, "val"]], "h.const", [[sym("imm-sym"), sym0]], None, src, None)
        ains = xa_air_mk_inst(
            [[pnm, "ptr"]],
            "l.alloc",
            [[sym("imm-i"), sz], [sym("imm-i"), hdr]],
            None,
            src,
            None
        )
        s0 = xa_air_mk_inst(
            None,
            "l.store",
            [[sym("imm-type"), "val"], pvar, [sym("imm-i"), 8], [sym("var"), snm]],
            None,
            src,
            None
        )
        acc1 = xa_air_ipa_emit_raw_stores(fvars, pvar, 0, src, cons(s0, cons(ains, cons(cins, acc))))
        tins = xa_air_mk_inst([r_dst], "l.tag", [pvar, [sym("imm-i"), 5]], None, src, None)
        return [cons(tins, acc1), u2, tail(f2)]
    else:
        return [acc, used, cnt]

# Obtains or builds the unboxed multi-return clone of `helper` in state `st = (fm ret-info rcache tot next-id new-fns)`.
def xa_air_ipa_get_ret_spec(hname, hfn, info, caller_attrs, st):
    rcache = nth(2, st)
    hit = rcache.get(hname)
    if (not (hit is None)):
        return cons(hit, st)
    elif (nth(3, st) >= 24):
        return None
    else:
        fr = xa_air_ipa_fresh_name("ret", nth(4, st), nth(0, st))
        snm = head(fr)
        nid = tail(fr)
        sfn = xa_air_ipa_ret_clone(hfn, snm, nth(1, info), nth(2, info), caller_attrs)
        st2 = [
            map_put(nth(0, st), snm, sfn),
            nth(1, st),
            map_put(rcache, hname, snm),
            al_wrap((nth(3, st) + 1)),
            nid,
            cons(sfn, nth(5, st))
        ]
        return cons(snm, st2)

# Rewrites eligible fresh-aggregate return calls in one caller block.
def xa_air_ipa_ret_caller_insts(insts, i: int, n: int, caller, caller_caps, cblocks, cnb, st, used, cnt: int, acc, chg):
    if (i >= n):
        return [(xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts), st, used, cnt, chg]
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        dsts = xa_air_inst_dsts(ins)
        vt = xa_air_fn_valtbl(caller)
        hname = (
            str(xa_air_v_op_arg1(head(args)))
            if (al_equal(op, "call") and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) and
                pairp(dsts) and
                (tail(dsts) is None) and
                al_equal(str(xa_air_v_dst_type(head(dsts))), "val") and
                al_truthy(xa_air_ipa_call_ok_p(ins, vt)))
            else None
        )
        info = (
            None
            if ((hname is None) or al_equal(hname, xa_air_fn_name(caller)))
            else (nth(1, st)).get(hname)
        )
        hfn = (None if (info is None) else (nth(0, st)).get(hname))
        if ((hfn is None) or
            (not al_truthy(xa_air_cap_allowed_p((lambda c: (c if numberp(c) else 0))(xa_air_fn_caps(hfn)), caller_caps))) or
            (not al_truthy(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(hfn), vt))) or
            al_truthy(xa_air_ipa_var_escapes_p(cblocks, 0, cnb, map_put({}, xa_air_v_dst_name(head(dsts)), True)))):
            return xa_air_ipa_ret_caller_insts(insts, al_wrap((i + 1)), n, caller, caller_caps, cblocks, cnb, st, used, cnt, cons(ins, acc), chg)
        else:
            sr = xa_air_ipa_get_ret_spec(hname, hfn, info, xa_air_fn_attrs(caller), st)
            if (sr is None):
                return xa_air_ipa_ret_caller_insts(insts, al_wrap((i + 1)), n, caller, caller_caps, cblocks, cnb, st, used, cnt, cons(ins, acc), chg)
            else:
                snm = head(sr)
                st2 = tail(sr)
                ftys = nth(1, info)
                fd = xa_air_ipa_fresh_dsts(ftys, used, cnt, None, None)
                cattrs = ([["mv-exact", True]] if (xa_list_len(ftys) >= 2) else None)
                cins = xa_air_mk_inst(
                    nth(0, fd),
                    "call",
                    cons([sym("imm-sym"), snm], tail(args)),
                    None,
                    xa_air_inst_src(ins),
                    cattrs
                )
                rc = xa_air_ipa_emit_recon(nth(0, info), head(dsts), nth(1, fd), xa_air_inst_src(ins), nth(2, fd), nth(3, fd), cons(cins, acc))
                return xa_air_ipa_ret_caller_insts(insts, al_wrap((i + 1)), n, caller, caller_caps, cblocks, cnb, st2, nth(1, rc), nth(2, rc), nth(0, rc), True)

# Rewrites all blocks of `caller` for return-value SROA.
def xa_air_ipa_ret_caller_blks(blocks, b: int, nb: int, caller, caller_caps, st, used, cnt: int, acc, chg):
    if (b >= nb):
        return [(xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else blocks), st, chg]
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        ir = xa_air_ipa_ret_caller_insts(insts, 0, al_len(insts), caller, caller_caps, blocks, nb, st, used, cnt, None, None)
        nblk = (
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, ir),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
            if al_truthy(nth(4, ir))
            else blk
        )
        return xa_air_ipa_ret_caller_blks(blocks, al_wrap((b + 1)), nb, caller, caller_caps, nth(1, ir), nth(2, ir), nth(3, ir), cons(nblk, acc), (chg if al_truthy(chg) else nth(4, ir)))

# Applies return-value SROA call-site rewriting to one `-O2` (`loop-opt`) caller.
def xa_air_ipa_ret_caller(fn, st):
    if (not al_truthy(xa_air_ipa_loop_opt_p(fn))):
        return cons(fn, st)
    else:
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        ccaps = (lambda c: (c if numberp(c) else 0))(xa_air_fn_caps(fn))
        used = (lambda v: (v if mapp(v) else {}))(xa_air_fn_valtbl(fn))
        r = xa_air_ipa_ret_caller_blks(blocks, 0, nb, fn, ccaps, st, used, 0, None, None)
        if al_truthy(nth(2, r)):
            return cons(xa_air_opt_rebuild_fn(fn, nth(0, r)), nth(1, r))
        else:
            return cons(fn, nth(1, r))

# Builds the map of single-shape fresh-aggregate returners across `funcs`.
def xa_air_ipa_build_ret_info(fs, acc):
    if (fs is None):
        return acc
    else:
        fn = head(fs)
        an = xa_air_ipa_ret_analyze(fn)
        return xa_air_ipa_build_ret_info(tail(fs), (acc if (an is None) else map_put(acc, xa_air_fn_name(fn), an)))

# Iterates Pass B across all module functions, appending cloned unboxed return helpers.
def xa_air_ipa_ret_sroa_loop(fs, orig, st, acc, chg):
    if (fs is None):
        if (not al_truthy(chg)):
            return orig
        else:
            return xa_append_fast(reverse(acc), reverse(nth(5, st)))
    else:
        fn = head(fs)
        r = xa_air_ipa_ret_caller(fn, st)
        nfn = head(r)
        return xa_air_ipa_ret_sroa_loop(tail(fs), orig, tail(r), cons(nfn, acc), (chg if al_truthy(chg) else al_bool((not al_eq(nfn, fn)))))

# Pass B entry point: specializes fresh-aggregate returners for `-O2` (`loop-opt`) callers.
def xa_air_ipa_ret_sroa(funcs, data_kinds):
    rinfo = xa_air_ipa_build_ret_info(funcs, {})
    if al_num_eq(al_len(rinfo), 0):
        return funcs
    else:
        fm = xa_air_sroa_fn_map(funcs, {})
        st = [fm, rinfo, {}, 0, 0, None]
        return xa_air_ipa_ret_sroa_loop(funcs, funcs, st, None, None)

# The callee map of xa-air-opt-h-inline-build-cands over `new`, given the map `cands` it returned for the same-length,
# same-order `old` list: a pass that keeps a function `eq` keeps its candidacy (callee-ok-p reads only the function and
# `data-kinds`, and no pass changes a signature, so the return map is the same), so only rewritten functions are
# screened again. Returns `cands` itself when no function changed.
def xa_air_opt_h_inline_update_cands(old, new, data_kinds, rets_map, cands):
    if ((old is None) or (new is None)):
        return cands
    elif al_eq(head(old), head(new)):
        return xa_air_opt_h_inline_update_cands(tail(old), tail(new), data_kinds, rets_map, cands)
    else:
        fn = head(new)
        nm = xa_air_fn_name(fn)
        r = xa_air_opt_h_inline_build_cands_loop([fn], data_kinds, rets_map, {})
        nc = (map_put(cands, nm, r.get(nm)) if (nm in r) else (map_del(cands, nm) if (nm in cands) else cands))
        return xa_air_opt_h_inline_update_cands(tail(old), tail(new), data_kinds, rets_map, nc)

# True when a block of `blocks` from `b` holds a direct `call` to a `cand-map` name other than `self`: the only sites
# xa-air-opt-h-inline-insts can splice, so a caller without one skips the RPO walk and name seeding.
def xa_air_opt_h_inline_has_site_p(blocks, b: int, nb: int, cand_map, self):
    if (b >= nb):
        return None
    elif al_truthy((
        lambda insts:
            xa_air_opt_h_inline_insts_site_p(insts, 0, al_len(insts), cand_map, self)
    )(xa_air_blk_insts(al_vec_ref(blocks, b)))):
        return True
    else:
        return xa_air_opt_h_inline_has_site_p(blocks, al_wrap((b + 1)), nb, cand_map, self)

# True when an instruction of `insts` from `i` is a direct `call` to a `cand-map` name other than `self`.
def xa_air_opt_h_inline_insts_site_p(insts, i: int, n: int, cand_map, self):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(insts, i)
        args = xa_air_inst_args(ins)
        if (al_equal(str(xa_air_inst_op(ins)), "call") and
            pairp(args) and
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) and
            al_truthy((
                lambda cn:
                    (al_bool((cn in cand_map)) and al_bool((not al_equal(cn, self))))
            )(str(xa_air_v_op_arg1(head(args)))))):
            return True
        else:
            return xa_air_opt_h_inline_insts_site_p(insts, al_wrap((i + 1)), n, cand_map, self)

# Runtime routines that read only the `f64` payload of their `val` arguments, never their identity.
def xa_air_sroa_bx_rt_p(rtn):
    return (
        al_equal(rtn, "rt_b_f64_add") or
        (
            al_equal(rtn, "rt_b_f64_sub") or
            (
                al_equal(rtn, "rt_b_f64_mul") or
                (
                    al_equal(rtn, "rt_b_f64_div") or
                    (
                        al_equal(rtn, "rt_b_f64_lt") or
                        (
                            al_equal(rtn, "rt_b_f64_gt") or
                            (
                                al_equal(rtn, "rt_b_f64_eq") or
                                (
                                    al_equal(rtn, "rt_b_f64_sqrt") or
                                    (
                                        al_equal(rtn, "rt_b_f64_to_bits") or
                                        (al_equal(rtn, "rt_b_f64_to_int") or al_equal(rtn, "rt_b_f64_to_str"))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Identity class of an instruction's variable operands: 'value when each is read only for its numeric value or kind,
# 'alias for `h.check` / `h.refine` (whose result is the operand itself), 'load for an `f64` payload read at tagged
# offset 3, 'lane for a packed f64/f32 setter (its lane value stored raw), or nil when an operand may escape.
def xa_air_sroa_bx_use_class(opstr, args):
    if (al_equal(opstr, "h.f64.unbox") or
        al_equal(opstr, "h.is") or
        al_equal(opstr, "h.null?") or
        al_equal(opstr, "h.add") or
        al_equal(opstr, "h.sub") or
        al_equal(opstr, "h.mul") or
        al_equal(opstr, "h.div") or
        al_equal(opstr, "h.lt") or
        al_equal(opstr, "h.le") or
        al_equal(opstr, "h.gt") or
        al_equal(opstr, "h.ge")):
        return sym("value")
    elif (al_equal(opstr, "call.rt") and
        pairp(args) and
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) and
        al_truthy(xa_air_sroa_bx_rt_p(str(xa_air_v_op_arg1(head(args)))))):
        return sym("value")
    elif (al_equal(opstr, "call.rt") and
        al_num_eq(xa_list_len(args), 4) and
        al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) and
        al_truthy(xa_air_opt_fset_rt_p(str(xa_air_v_op_arg1(head(args)))))):
        return sym("lane")
    elif (al_equal(opstr, "h.check") or al_equal(opstr, "h.refine")):
        return sym("alias")
    elif (al_equal(opstr, "l.load") and
        al_num_eq(xa_list_len(args), 3) and
        al_equal(xa_air_sroa_imm_type(nth(0, args)), "f64") and
        al_equal(xa_air_sroa_imm_int(nth(2, args)), 3)):
        return sym("load")
    else:
        return None

# True when an instruction's single result is a proven `f64`: by its facts, by its defining operation, or as an
# `h.const` of a datum that the module data kinds `dk` (label -> kind, or nil) declare `f64`.
def xa_air_sroa_bx_def_f64_p(ins, opstr, args, dk):
    return al_or(
        xa_air_opt_h_facts_satisfy_p(xa_air_inst_facts(ins), "f64"),
        lambda: al_or(
            (
                lambda pf:
                    (xa_air_opt_h_fact_satisfy_p(pf, "f64") if (not (pf is None)) else None)
            )(xa_air_opt_h_def_proven_fact(opstr, args)),
            lambda: (
                al_equal(opstr, "h.const") and
                (
                    mapp(dk) and
                    (
                        pairp(args) and
                        (
                            al_eq(xa_air_v_op_tag(head(args)), sym("imm-data")) and
                            al_equal(dk.get(str(xa_air_v_op_arg1(head(args)))), "f64")
                        )
                    )
                )
            )
        )
    )

# True for an op that opens or closes a catch or arena region (the pass leaves such functions alone: values live into a
# handler or across an arena exit keep the representation the region lowering expects).
def xa_air_sroa_bx_region_op_p(opstr):
    return (
        al_equal(opstr, "h.catch.enter") or
        (
            al_equal(opstr, "h.catch.exit") or
            (al_equal(opstr, "h.arena.enter") or al_equal(opstr, "h.arena.exit"))
        )
    )

# Adds the parameters whose facts prove `f64` to the set `fs`.
def xa_air_sroa_bx_param_f64s(ps, fs):
    if (ps is None):
        return fs
    elif (pairp(tail(head(ps))) and
        pairp(tail(tail(head(ps)))) and
        al_truthy(xa_air_opt_h_facts_satisfy_p(nth(2, head(ps)), "f64"))):
        return xa_air_sroa_bx_param_f64s(tail(ps), map_put(fs, nth(0, head(ps)), True))
    else:
        return xa_air_sroa_bx_param_f64s(tail(ps), fs)

# Adds every parameter of `ps` (a non-entry block's: H-to-L keeps an `f64` join or loop parameter unboxed, while a
# boxed function argument is reloaded) to the raw-available set `ra`.
def xa_air_sroa_bx_param_names(ps, ra):
    if (ps is None):
        return ra
    else:
        return xa_air_sroa_bx_param_names(tail(ps), map_put(ra, nth(0, head(ps)), True))

# True when an instruction's result is a value whose raw payload H-to-L keeps in a register wherever it is used: an
# `h.const`, an `h.f64.box`, or a proven `f64` result of an `f64` arithmetic or `f64` / `f32` vector read routine
# (the box producers H-to-L may elide).
def xa_air_sroa_bx_raw_def_p(opstr, args, f64_p):
    return (
        True
        if al_equal(opstr, "h.const")
        else (
            True
            if al_equal(opstr, "h.f64.box")
            else (
                (
                    (
                        (
                            (
                                lambda rtn:
                                    al_or(string_eq_at(rtn, 0, "rt_b_f64"), lambda: string_eq_at(rtn, 0, "rt_b_f32_vec"))
                            )(str(xa_air_v_op_arg1(head(args))))
                            if al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))
                            else None
                        )
                        if pairp(args)
                        else None
                    )
                    if al_equal(opstr, "call.rt")
                    else None
                )
                if al_truthy(f64_p)
                else None
            )
        )
    )

# Scan over one block's instructions: `h.f64.box` operands `bx` (box -> raw operand), `h.f64.unbox` operands `ub`, alias
# sources `al` (`h.check` / `h.refine` result -> operand), proven `f64` results `fs`, whether a region op occurs, and
# the raw-available results `ra`. Returns `(bx ub al fs region ra)`.
def xa_air_sroa_bx_scan_insts(insts, i, n, dk, st):
    if (i >= n):
        return st
    else:
        ins = al_vec_ref(insts, i)
        d0 = xa_air_sroa_dst1(ins)
        opstr = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        a0 = (xa_air_sroa_vname(head(args)) if pairp(args) else None)
        a1 = (xa_air_sroa_vname(nth(1, args)) if (pairp(args) and pairp(tail(args))) else None)
        one = (al_bool((not (a0 is None))) and al_bool((tail(args) is None)))
        rg = al_or(nth(4, st), lambda: xa_air_sroa_bx_region_op_p(opstr))
        f64_p = (xa_air_sroa_bx_def_f64_p(ins, opstr, args, dk) if (not (d0 is None)) else None)
        return xa_air_sroa_bx_scan_insts(insts, al_wrap((i + 1)), n, dk, (
            [nth(0, st), nth(1, st), nth(2, st), nth(3, st), rg, nth(5, st)]
            if (d0 is None)
            else [
                (
                    map_put(nth(0, st), d0, a0)
                    if (al_truthy(one) and al_equal(opstr, "h.f64.box"))
                    else nth(0, st)
                ),
                (
                    map_put(nth(1, st), d0, a0)
                    if (al_truthy(one) and al_equal(opstr, "h.f64.unbox"))
                    else nth(1, st)
                ),
                (map_put(nth(2, st), d0, a0) if (al_equal(opstr, "h.refine") and (not (a0 is None))) else (map_put(nth(2, st), d0, a1) if (al_equal(opstr, "h.check") and (not (a1 is None))) else nth(2, st))),
                (map_put(nth(3, st), d0, True) if al_truthy(f64_p) else nth(3, st)),
                rg,
                (
                    map_put(nth(5, st), d0, True)
                    if al_truthy(xa_air_sroa_bx_raw_def_p(opstr, args, f64_p))
                    else nth(5, st)
                )
            ]
        ))

# Scan over all blocks (a handler block counts as a region). Returns `(bx ub al fs region bps ra)`, `bps` mapping each
# block name to its parameter list.
def xa_air_sroa_bx_scan(blocks, b, nb, dk, st, bps):
    if (b >= nb):
        return [nth(0, st), nth(1, st), nth(2, st), nth(3, st), nth(4, st), bps, nth(5, st)]
    else:
        blk = al_vec_ref(blocks, b)
        ps = xa_air_blk_params(blk)
        insts = xa_air_blk_insts(blk)
        st1 = [
            nth(0, st),
            nth(1, st),
            nth(2, st),
            xa_air_sroa_bx_param_f64s(ps, nth(3, st)),
            al_or(nth(4, st), lambda: xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")),
            (nth(5, st) if al_num_eq(b, 0) else xa_air_sroa_bx_param_names(ps, nth(5, st)))
        ]
        return xa_air_sroa_bx_scan(blocks, al_wrap((b + 1)), nb, dk, xa_air_sroa_bx_scan_insts(insts, 0, al_len(insts), dk, st1), map_put(bps, xa_air_blk_name(blk), ps))

# Marks every variable of `ops` (block-reference arguments included) in the set `bad`.
def xa_air_sroa_bx_bad_ops(ops, bad):
    if (ops is None):
        return bad
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        if al_eq(tag, sym("var")):
            return xa_air_sroa_bx_bad_ops(tail(ops), map_put(bad, nth(1, op), True))
        elif al_eq(tag, sym("blk-ref")):
            return xa_air_sroa_bx_bad_ops(xa_append_fast(nth(2, op), tail(ops)), bad)
        elif al_eq(tag, sym("sw-arm")):
            return xa_air_sroa_bx_bad_ops(cons(nth(2, op), tail(ops)), bad)
        else:
            return xa_air_sroa_bx_bad_ops(tail(ops), bad)

# Adds `n` to the dependents of `m` in `deps` (`n` stays value-only only while `m` does).
def xa_air_sroa_bx_dep(deps, m, n):
    return map_put(deps, m, cons(n, deps.get(m)))

# True when `facts` pin the identity of their value (`unique` or `young`): the verifier requires every edge into such a
# parameter to pass a matching value, so neither the value nor what flows into it may be replaced.
def xa_air_sroa_bx_pinned_p(facts):
    return al_or(xa_air_v_has_fact_p(facts, "unique"), lambda: xa_air_v_has_fact_p(facts, "young"))

# Marks the parameters of `ps` with pinned facts in the set `bad`.
def xa_air_sroa_bx_pinned_params(ps, bad):
    if (ps is None):
        return bad
    elif (pairp(tail(head(ps))) and
        pairp(tail(tail(head(ps)))) and
        al_truthy(xa_air_sroa_bx_pinned_p(nth(2, head(ps))))):
        return xa_air_sroa_bx_pinned_params(tail(ps), map_put(bad, nth(0, head(ps)), True))
    else:
        return xa_air_sroa_bx_pinned_params(tail(ps), bad)

# Use scan over one block's instructions. `st` is `(bad . deps)`: `bad` holds the names some use may observe by
# identity (and results with pinned facts), `deps` maps a name to the names that depend on it (alias sources on their
# results).
def xa_air_sroa_bx_use_insts(insts, i, n, st):
    if (i >= n):
        return st
    else:
        ins = al_vec_ref(insts, i)
        opstr = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        cls = xa_air_sroa_bx_use_class(opstr, args)
        d0 = xa_air_sroa_dst1(ins)
        w = (None if (not al_eq(cls, sym("alias"))) else (xa_air_sroa_vname(head(args)) if al_equal(opstr, "h.refine") else xa_air_sroa_vname(nth(1, args))))
        st1 = (st if (al_eq(cls, sym("value")) or al_eq(cls, sym("load"))) else (cons(xa_air_sroa_bx_bad_ops([nth(1, args), nth(2, args)], head(st)), tail(st)) if al_eq(cls, sym("lane")) else (cons(head(st), xa_air_sroa_bx_dep(tail(st), d0, w)) if (al_eq(cls, sym("alias")) and (not (d0 is None)) and (not (w is None))) else cons(xa_air_sroa_bx_bad_ops(args, head(st)), tail(st)))))
        return xa_air_sroa_bx_use_insts(insts, al_wrap((i + 1)), n, (
            cons(map_put(head(st1), d0, True), tail(st1))
            if ((not (d0 is None)) and al_truthy(xa_air_sroa_bx_pinned_p(xa_air_inst_facts(ins))))
            else st1
        ))

# One edge's arguments against its target's parameters `ps`: a variable argument depends on its parameter, and one
# without a parameter is marked in `bad`.
def xa_air_sroa_bx_use_edge(args, ps, st):
    if (args is None):
        return st
    else:
        an = xa_air_sroa_vname(head(args))
        rest = (tail(ps) if pairp(ps) else None)
        if (an is None):
            return xa_air_sroa_bx_use_edge(tail(args), rest, st)
        elif (not pairp(ps)):
            return xa_air_sroa_bx_use_edge(tail(args), None, cons(map_put(head(st), an, True), tail(st)))
        else:
            return xa_air_sroa_bx_use_edge(tail(args), rest, cons(head(st), xa_air_sroa_bx_dep(tail(st), nth(0, head(ps)), an)))

# Use scan over a terminator's operands: edge arguments depend on the target parameters (`bps`), every other variable
# operand (a `ret` or tail-call value, a branch condition) is marked in `bad`.
def xa_air_sroa_bx_use_term(ops, bps, st):
    if (ops is None):
        return st
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        if al_eq(tag, sym("var")):
            return xa_air_sroa_bx_use_term(tail(ops), bps, cons(map_put(head(st), nth(1, op), True), tail(st)))
        elif al_eq(tag, sym("blk-ref")):
            return xa_air_sroa_bx_use_term(tail(ops), bps, xa_air_sroa_bx_use_edge(nth(2, op), bps.get(nth(1, op)), st))
        elif al_eq(tag, sym("sw-arm")):
            return xa_air_sroa_bx_use_term(cons(nth(2, op), tail(ops)), bps, st)
        else:
            return xa_air_sroa_bx_use_term(tail(ops), bps, st)

# Use scan over all blocks (parameters with pinned facts are bad). Returns `(bad . deps)`.
def xa_air_sroa_bx_uses(blocks, b, nb, bps, st):
    if (b >= nb):
        return st
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        st0 = cons(xa_air_sroa_bx_pinned_params(xa_air_blk_params(blk), head(st)), tail(st))
        st1 = xa_air_sroa_bx_use_insts(insts, 0, al_len(insts), st0)
        term = xa_air_blk_term(blk)
        return xa_air_sroa_bx_uses(blocks, al_wrap((b + 1)), nb, bps, (st1 if (term is None) else xa_air_sroa_bx_use_term(xa_air_term_args(term), bps, st1)))

# Closes `bad` under the dependencies: every dependent of a bad name is bad. `work` queues bad names whose dependents
# are still to visit and `ns` holds the dependents of the name being visited. Linear in the dependency edges.
def xa_air_sroa_bx_close(work, ns, bad, deps):
    if pairp(ns):
        if (head(ns) in bad):
            return xa_air_sroa_bx_close(work, tail(ns), bad, deps)
        else:
            return xa_air_sroa_bx_close(cons(head(ns), work), tail(ns), map_put(bad, head(ns), True), deps)
    elif (work is None):
        return bad
    else:
        return xa_air_sroa_bx_close(tail(work), deps.get(head(work)), bad, deps)

# The names among `ks` that `bad` holds (the seeds of the closure).
def xa_air_sroa_bx_seeds(ks, bad, acc):
    if (ks is None):
        return acc
    elif (head(ks) in bad):
        return xa_air_sroa_bx_seeds(tail(ks), bad, cons(head(ks), acc))
    else:
        return xa_air_sroa_bx_seeds(tail(ks), bad, acc)

# Source of `w` through `h.check` / `h.refine` aliases (bounded walk).
def xa_air_sroa_bx_root(w, al, fuel: int):
    s = al.get(w)
    if ((s is None) or (fuel <= 0)):
        return w
    else:
        return xa_air_sroa_bx_root(s, al, al_wrap((fuel - 1)))

# True when `w` (or the source it aliases) is a proven `f64`.
def xa_air_sroa_bx_proven_p(w, ctx):
    return (
        al_bool((not (w is None))) and
        (
            al_bool((w in nth(3, ctx))) or
            al_bool((xa_air_sroa_bx_root(w, nth(2, ctx), 16) in nth(3, ctx)))
        )
    )

# True when the source of `w` is raw-available (`ra`, ctx index 6): reading it in any block costs no reload.
def xa_air_sroa_bx_raw_p(w, ctx):
    return (
        al_bool((not (w is None))) and
        al_bool((xa_air_sroa_bx_root(w, nth(2, ctx), 16) in nth(6, ctx)))
    )

# Forwarding target of an unbox of `b`: `(raw . x)` when `b` resolves through aliases to a box of a raw value `x` that is
# not itself an unbox result, `(op . w)` when that chain of boxes of unboxes ends at a value `w` the unbox can read
# instead, or nil when `b` is no box. `hit` says a box was already passed.
def xa_air_sroa_bx_chase(b, ctx, hit, fuel: int):
    x = (nth(0, ctx)).get(xa_air_sroa_bx_root(b, nth(2, ctx), 16))
    if (x is None):
        if al_truthy(hit):
            return cons(sym("op"), b)
        else:
            return None
    elif ((fuel <= 0) or (not (x in nth(1, ctx)))):
        return cons(sym("raw"), x)
    else:
        return xa_air_sroa_bx_chase((nth(1, ctx)).get(x), ctx, True, al_wrap((fuel - 1)))

# Plans the unboxes `us`: one whose box chain ends at a raw value is replaced by that value (`subst`), one whose chain
# ends at a raw-available boxed value reads that value instead (`uop`, unbox -> new operand name). Returns
# `(subst . uop)`.
def xa_air_sroa_bx_plan_ub(us, ctx, subst, uop):
    if (us is None):
        return cons(subst, uop)
    else:
        f = xa_air_sroa_bx_chase((nth(1, ctx)).get(head(us)), ctx, None, 16)
        return xa_air_sroa_bx_plan_ub(tail(us), ctx, (
            map_put(subst, head(us), [sym("var"), tail(f)])
            if (pairp(f) and al_eq(head(f), sym("raw")))
            else subst
        ), (
            map_put(uop, head(us), tail(f))
            if (pairp(f) and al_eq(head(f), sym("op")) and al_truthy(xa_air_sroa_bx_raw_p(tail(f), ctx)))
            else uop
        ))

# Replaces each value-only box of `bs` that re-boxes the unbox of a proven, raw-available `f64` value by that value.
def xa_air_sroa_bx_plan_bx(bs, ctx, bad, subst):
    if (bs is None):
        return subst
    else:
        w = (nth(1, ctx)).get((nth(0, ctx)).get(head(bs)))
        return xa_air_sroa_bx_plan_bx(tail(bs), ctx, bad, (
            map_put(subst, head(bs), [sym("var"), w])
            if ((not (w is None)) and
                (not (head(bs) in bad)) and
                al_truthy(xa_air_sroa_bx_proven_p(w, ctx)) and
                al_truthy(xa_air_sroa_bx_raw_p(w, ctx)))
            else subst
        ))

# Maps every name of `path` to the operand `op` in `out`.
def xa_air_sroa_bx_flat_put(path, op, out):
    if (path is None):
        return out
    else:
        return xa_air_sroa_bx_flat_put(tail(path), op, map_put(out, head(path), op))

# Follows the substitution chain from name `k` (`path` holds the names walked) to its first operand that is not
# substituted, or to a name `out` already resolved, and maps the whole path there (`fuel` bounds the walk).
def xa_air_sroa_bx_flat_one(k, subst, out, path, fuel: int):
    op = subst.get(k)
    nm = xa_air_sroa_vname(op)
    if (k in out):
        return xa_air_sroa_bx_flat_put(path, out.get(k), out)
    elif ((nm is None) or (not (nm in subst)) or (fuel <= 0)):
        return xa_air_sroa_bx_flat_put(cons(k, path), op, out)
    else:
        return xa_air_sroa_bx_flat_one(nm, subst, out, cons(k, path), al_wrap((fuel - 1)))

# `subst` with every chain resolved to its final operand (SSA keeps the chains acyclic), so each rewrite and use count
# reads one step however long a chain of re-boxes is. Linear in the substituted names.
def xa_air_sroa_bx_flatten(ks, subst, out):
    if (ks is None):
        return out
    else:
        return xa_air_sroa_bx_flatten(tail(ks), subst, xa_air_sroa_bx_flat_one(head(ks), subst, out, None, al_len(subst)))

# Collects base variable names of `f64` payload loads (`l.load (type f64) base (i 3)`) in `insts` from `i`.
def xa_air_sroa_bx_loads_insts(insts, i, n, acc):
    if (i >= n):
        return acc
    else:
        ins = al_vec_ref(insts, i)
        args = xa_air_inst_args(ins)
        bn = (
            xa_air_sroa_vname(nth(1, args))
            if al_eq(xa_air_sroa_bx_use_class(str(xa_air_inst_op(ins)), args), sym("load"))
            else None
        )
        return xa_air_sroa_bx_loads_insts(insts, al_wrap((i + 1)), n, (acc if (bn is None) else cons(bn, acc)))

# Collects base variable names of all `f64` payload loads across `blocks` from `b` to `nb`.
def xa_air_sroa_bx_loads(blocks, b, nb, acc):
    if (b >= nb):
        return acc
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        return xa_air_sroa_bx_loads(blocks, al_wrap((b + 1)), nb, xa_air_sroa_bx_loads_insts(insts, 0, al_len(insts), acc))

# True when verifier kind/tag facts `(kf, tf)` permit an 8-byte `f64` payload load at tagged offset 3 on a `val` base,
# matching `xa-air-v-offset-window` and `xa-air-v-check-const-offset`.
def xa_air_sroa_bx_win_ok_p(kf, tf):
    if (kf is None):
        return True
    else:
        ki = xa_air_kind_info(tail(kf))
        if (ki is None):
            return True
        else:
            tg = (None if (tf is None) else tail(tf))
            return (
                (al_bool((not numberp(tg))) or al_bool(al_num_eq(tg, nth(1, ki)))) and
                (
                    al_bool((nth(2, ki) <= 3)) and
                    (al_bool((not (nth(4, ki) is None))) or al_bool((11 <= al_wrap((nth(3, ki) + 8)))))
                )
            )

# Walks `cur`'s `h.refine` chain under flattened substitution `subst` (up to 64 steps, cycle-guarded), matching
# `xa-air-v-chain-get-fact-loop` for both `"kind"` (`kf`) and `"tag"` (`tf`), and recording every substituted box name
# crossed in `crossed` (deepest first). Returns `(kf tf crossed)`.
def xa_air_sroa_bx_walk(cur, vt, blocks, subst, kf, tf, crossed, vis, steps):
    if ((cur is None) or (steps >= 64) or al_truthy(xa_sb_has_p(cur, vis))):
        return [kf, tf, crossed]
    else:
        vf = xa_air_v_val_facts(cur, vt)
        kf1 = (xa_air_v_get_fact(vf, "kind") if (kf is None) else kf)
        tf1 = (xa_air_v_get_fact(vf, "tag") if (tf is None) else tf)
        if ((not (kf1 is None)) and (not (tf1 is None))):
            return [kf1, tf1, crossed]
        else:
            ri = xa_air_v_refine_info(cur, vt, blocks)
            if (ri is None):
                ve = (xa_air_v_val_entry(cur, vt) if (kf1 is None) else None)
                return [
                    (cons(True, "f64") if ((not (ve is None)) and al_equal(str(nth(5, ve)), "h.f64.box")) else kf1),
                    tf1,
                    crossed
                ]
            else:
                rf = tail(ri)
                rfs = (None if (rf is None) else [rf])
                kf2 = (xa_air_v_get_fact(rfs, "kind") if ((kf1 is None) and (not (rfs is None))) else kf1)
                tf2 = (xa_air_v_get_fact(rfs, "tag") if ((tf1 is None) and (not (rfs is None))) else tf1)
                if ((not (kf2 is None)) and (not (tf2 is None))):
                    return [kf2, tf2, crossed]
                else:
                    p = head(ri)
                    hit = (al_bool((not (p is None))) and al_bool((p in subst)))
                    nxt = (xa_air_sroa_vname(subst.get(p)) if al_truthy(hit) else p)
                    cr1 = (cons(p, crossed) if al_truthy(hit) else crossed)
                    return xa_air_sroa_bx_walk(nxt, vt, blocks, subst, kf2, tf2, cr1, xa_sb_put(cur, True, vis), al_wrap((steps + 1)))

# Checks every payload load base in `lds` under flattened `subst`; drops the deepest crossed box from `subst0` for each
# load whose rewritten offset window fails. Returns `(subst0 . changed-p)`.
def xa_air_sroa_bx_check_loads(lds, vt, blocks, subst, subst0, chg):
    if (lds is None):
        return cons(subst0, chg)
    else:
        bn = head(lds)
        hit = al_bool((bn in subst))
        cur = (xa_air_sroa_vname(subst.get(bn)) if al_truthy(hit) else bn)
        cr0 = ([bn] if al_truthy(hit) else None)
        res = xa_air_sroa_bx_walk(cur, vt, blocks, subst, None, None, cr0, {}, 0)
        cr = nth(2, res)
        if (pairp(cr) and (not al_truthy(xa_air_sroa_bx_win_ok_p(nth(0, res), nth(1, res))))):
            return xa_air_sroa_bx_check_loads(tail(lds), vt, blocks, subst, map_del(subst0, head(cr)), True)
        else:
            return xa_air_sroa_bx_check_loads(tail(lds), vt, blocks, subst, subst0, chg)

# Iteratively flattens `subst0` and drops any box forwarding whose rewritten payload-load offset window breaks
# `xa-air-v-check-const-offset`, until every payload load verifies or no offending box substitution remains.
def xa_air_sroa_bx_prune_loop(lds, vt, blocks, subst0):
    subst = xa_air_sroa_bx_flatten(map_keys(subst0), subst0, {})
    chk = xa_air_sroa_bx_check_loads(lds, vt, blocks, subst, subst0, None)
    if al_truthy(tail(chk)):
        return xa_air_sroa_bx_prune_loop(lds, vt, blocks, head(chk))
    else:
        return subst

# Flattens `subst0` and prunes box forwardings that would violate a payload load's verifier offset window (including
# through `h.refine` chains). Functions without `f64` payload loads skip the walk and return the flattened plan directly.
def xa_air_sroa_bx_prune_loads(blocks, nb, vt, subst0):
    if (al_num_eq(al_len(subst0), 0) or (not mapp(vt))):
        return xa_air_sroa_bx_flatten(map_keys(subst0), subst0, {})
    else:
        lds = xa_air_sroa_bx_loads(blocks, 0, nb, None)
        if (lds is None):
            return xa_air_sroa_bx_flatten(map_keys(subst0), subst0, {})
        else:
            return xa_air_sroa_bx_prune_loop(lds, vt, blocks, subst0)

# Remaining use count of `nm` in `cnt` (0 when absent).
def xa_air_sroa_bx_nuse(nm, cnt):
    c = cnt.get(nm)
    if (c is None):
        return 0
    else:
        return c

# Adds one use to `cnt` for the substituted name of each variable of `ops` (block-reference arguments included).
def xa_air_sroa_bx_count_ops(ops, subst, cnt):
    if (ops is None):
        return cnt
    else:
        op = head(ops)
        tag = (head(op) if pairp(op) else None)
        if al_eq(tag, sym("var")):
            nm = xa_air_sroa_vname(xa_air_sroa_resolve(op, subst, 64))
            return xa_air_sroa_bx_count_ops(tail(ops), subst, (cnt if (nm is None) else map_put(cnt, nm, al_wrap((xa_air_sroa_bx_nuse(nm, cnt) + 1)))))
        elif al_eq(tag, sym("blk-ref")):
            return xa_air_sroa_bx_count_ops(xa_append_fast(nth(2, op), tail(ops)), subst, cnt)
        elif al_eq(tag, sym("sw-arm")):
            return xa_air_sroa_bx_count_ops(cons(nth(2, op), tail(ops)), subst, cnt)
        else:
            return xa_air_sroa_bx_count_ops(tail(ops), subst, cnt)

# Operands an instruction reads after the rewrite (before substitution): a re-targeted unbox (`uop`, ctx index 5)
# reads its new operand.
def xa_air_sroa_bx_inst_args(ins, d0, ctx):
    w = (None if (d0 is None) else (nth(5, ctx)).get(d0))
    if (w is None):
        return xa_air_inst_args(ins)
    else:
        return [[sym("var"), w]]

# Use counts after substitution over one block's surviving instructions (`dd` holds the deleted results).
def xa_air_sroa_bx_count_insts(insts, i, n, ctx, subst, dd, cnt):
    if (i >= n):
        return cnt
    else:
        ins = al_vec_ref(insts, i)
        d0 = xa_air_sroa_dst1(ins)
        return xa_air_sroa_bx_count_insts(insts, al_wrap((i + 1)), n, ctx, subst, dd, (
            cnt
            if ((not (d0 is None)) and (d0 in dd))
            else xa_air_sroa_bx_count_ops(xa_air_sroa_bx_inst_args(ins, d0, ctx), subst, cnt)
        ))

# Use counts after substitution over all blocks, terminators included.
def xa_air_sroa_bx_count(blocks, b, nb, ctx, subst, dd, cnt):
    if (b >= nb):
        return cnt
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        c1 = xa_air_sroa_bx_count_insts(insts, 0, al_len(insts), ctx, subst, dd, cnt)
        term = xa_air_blk_term(blk)
        return xa_air_sroa_bx_count(blocks, al_wrap((b + 1)), nb, ctx, subst, dd, (c1 if (term is None) else xa_air_sroa_bx_count_ops(xa_air_term_args(term), subst, c1)))

# Substituted operand name of a box or unbox `nm` after the rewrite.
def xa_air_sroa_bx_src(nm, ctx, subst):
    s = ((nth(0, ctx)).get(nm) if (nm in nth(0, ctx)) else ((nth(5, ctx)).get(nm) if (nm in nth(5, ctx)) else (nth(1, ctx)).get(nm)))
    if (s is None):
        return None
    else:
        return xa_air_sroa_vname(xa_air_sroa_resolve([sym("var"), s], subst, 64))

# True when `nm` is a box, or an unbox of a proven `f64` value (it cannot trap), that is not yet deleted.
def xa_air_sroa_bx_deletable_p(nm, ctx, subst, dd):
    return (
        (
            (
                True
                if (nm in nth(0, ctx))
                else (
                    xa_air_sroa_bx_proven_p(xa_air_sroa_bx_src(nm, ctx, subst), ctx)
                    if (nm in nth(1, ctx))
                    else None
                )
            )
            if (not (nm in dd))
            else None
        )
        if (not (nm is None))
        else None
    )

# The names among `ks` that are deletable and have no uses left in `cnt`.
def xa_air_sroa_bx_dead_seeds(ks, ctx, subst, dd, cnt, acc):
    if (ks is None):
        return acc
    elif (al_num_eq(xa_air_sroa_bx_nuse(head(ks), cnt), 0) and
        al_truthy(xa_air_sroa_bx_deletable_p(head(ks), ctx, subst, dd))):
        return xa_air_sroa_bx_dead_seeds(tail(ks), ctx, subst, dd, cnt, cons(head(ks), acc))
    else:
        return xa_air_sroa_bx_dead_seeds(tail(ks), ctx, subst, dd, cnt, acc)

# Deletes the dead boxes and unboxes queued in `work`, releasing one use of each operand and queueing an operand that
# is left deletable and unused. Returns the deleted set.
def xa_air_sroa_bx_dead(work, ctx, subst, dd, cnt):
    if (work is None):
        return dd
    elif (head(work) in dd):
        return xa_air_sroa_bx_dead(tail(work), ctx, subst, dd, cnt)
    else:
        nm = head(work)
        dd1 = map_put(dd, nm, True)
        s = xa_air_sroa_bx_src(nm, ctx, subst)
        c1 = (0 if (s is None) else al_wrap((xa_air_sroa_bx_nuse(s, cnt) - 1)))
        return xa_air_sroa_bx_dead((
            cons(s, tail(work))
            if (al_num_eq(c1, 0) and
                (not (s is None)) and
                al_truthy(xa_air_sroa_bx_deletable_p(s, ctx, subst, dd1)))
            else tail(work)
        ), ctx, subst, dd1, (cnt if (s is None) else map_put(cnt, s, (0 if (c1 < 0) else c1))))

# The deleted set: every substituted name, then the boxes and unboxes left without uses.
def xa_air_sroa_bx_dels(blocks, nb, ctx, subst):
    del0 = xa_air_sroa_bx_flat_put(map_keys(subst), True, {})
    cnt = xa_air_sroa_bx_count(blocks, 0, nb, ctx, subst, del0, {})
    ks = xa_append_fast(map_keys(nth(0, ctx)), map_keys(nth(1, ctx)))
    return xa_air_sroa_bx_dead(xa_air_sroa_bx_dead_seeds(ks, ctx, subst, del0, cnt, None), ctx, subst, del0, cnt)

# Rewrites one block's instructions: deleted results are dropped, every operand is substituted under the plan `tb`
# (`xa-air-sroa-subst-ops`), and a re-targeted unbox reads its new operand without the `k0` attribute of the old one.
def xa_air_sroa_bx_rw_insts(insts, i, n, ctx, tb, dd, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = al_vec_ref(insts, i)
        d0 = xa_air_sroa_dst1(ins)
        re = (al_bool((not (d0 is None))) and al_bool((d0 in nth(5, ctx))))
        return xa_air_sroa_bx_rw_insts(insts, al_wrap((i + 1)), n, ctx, tb, dd, (
            acc
            if ((not (d0 is None)) and (d0 in dd))
            else cons(
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    xa_air_inst_op(ins),
                    xa_air_sroa_subst_ops(xa_air_sroa_bx_inst_args(ins, d0, ctx), tb, None),
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    (
                        xa_air_opt_attrs_del(xa_air_inst_attrs(ins), "k0")
                        if al_truthy(re)
                        else xa_air_inst_attrs(ins)
                    )
                ),
                acc
            )
        ))

# Rewrites every block under the plan `tb`.
def xa_air_sroa_bx_rw_blocks(blocks, b, nb, ctx, tb, dd, acc):
    if (b >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        nterm = (
            term
            if (term is None)
            else xa_air_mk_term(
                xa_air_term_op(term),
                xa_air_sroa_subst_ops(xa_air_term_args(term), tb, None),
                xa_air_term_src(term),
                xa_air_term_attrs(term)
            )
        )
        return xa_air_sroa_bx_rw_blocks(blocks, al_wrap((b + 1)), nb, ctx, tb, dd, cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                xa_air_sroa_bx_rw_insts(insts, 0, al_len(insts), ctx, tb, dd, None),
                nterm,
                xa_air_blk_attrs(blk)
            ),
            acc
        ))

# Plans and applies the forwarding to a function whose scan `sc` found boxes and no region; `ctx` is
# `(bx ub al fs bps uop ra)`, `fs` also holding each reachable join or loop parameter every reachable edge feeds a
# proven `f64` (xa-air-opt-edge-fed-params). Prunes any box forwarding whose rewritten `f64` payload load (including
# through `h.refine` chains) would break `xa-air-v-check-const-offset`. Returns `fn` itself when nothing changes.
def xa_air_sroa_bx_apply(fn, blocks, nb, sc):
    us = xa_air_sroa_bx_uses(blocks, 0, nb, nth(5, sc), cons({}, {}))
    bad = xa_air_sroa_bx_close(xa_air_sroa_bx_seeds(map_keys(tail(us)), head(us), None), None, head(us), tail(us))
    fs = xa_air_opt_edge_fed_params(blocks, nb, nth(5, sc), nth(3, sc))
    ctx0 = [nth(0, sc), nth(1, sc), nth(2, sc), fs, nth(5, sc), {}, nth(6, sc)]
    pu = xa_air_sroa_bx_plan_ub(map_keys(nth(1, sc)), ctx0, {}, {})
    ctx = [nth(0, sc), nth(1, sc), nth(2, sc), fs, nth(5, sc), tail(pu), nth(6, sc)]
    subst0 = xa_air_sroa_bx_plan_bx(map_keys(nth(0, sc)), ctx, bad, head(pu))
    subst = xa_air_sroa_bx_prune_loads(blocks, nb, xa_air_fn_valtbl(fn), subst0)
    dd = xa_air_sroa_bx_dels(blocks, nb, ctx, subst)
    if (al_num_eq(al_len(dd), 0) and al_num_eq(al_len(tail(pu)), 0)):
        return fn
    else:
        return xa_air_opt_rebuild_fn(
            fn,
            xa_air_sroa_bx_rw_blocks(blocks, 0, nb, ctx, [{}, subst, {}, {}, {}, None], dd, None)
        )

# True when an instruction of `insts` from `i` is an `h.f64.box`.
def xa_air_sroa_bx_has_box_insts(insts, i, n):
    if (i >= n):
        return None
    elif al_equal(str(xa_air_inst_op(al_vec_ref(insts, i))), "h.f64.box"):
        return True
    else:
        return xa_air_sroa_bx_has_box_insts(insts, al_wrap((i + 1)), n)

# True when a block of `blocks` from `b` holds an `h.f64.box` (the allocation-free gate in front of the scan).
def xa_air_sroa_bx_has_box_p(blocks, b, nb):
    if (b >= nb):
        return None
    elif al_truthy((
        lambda insts:
            xa_air_sroa_bx_has_box_insts(insts, 0, al_len(insts))
    )(xa_air_blk_insts(al_vec_ref(blocks, b)))):
        return True
    else:
        return xa_air_sroa_bx_has_box_p(blocks, al_wrap((b + 1)), nb)

# f64 box forwarding over one function, with module data kinds `dk` (label -> kind, or nil). Returns `fn` itself when
# it has no box, has a catch or arena region or a handler block, or nothing changes.
def xa_air_sroa_bx_fn(fn, dk):
    blocks = xa_air_fn_blocks(fn)
    nb = al_len(blocks)
    if (not al_truthy(xa_air_sroa_bx_has_box_p(blocks, 0, nb))):
        return fn
    else:
        sc = xa_air_sroa_bx_scan(blocks, 0, nb, dk, [{}, {}, {}, {}, None, {}], {})
        if (al_num_eq(al_len(nth(0, sc)), 0) or al_truthy(nth(4, sc))):
            return fn
        else:
            return xa_air_sroa_bx_apply(fn, blocks, nb, sc)

# Self-test IR fixture part 1: looping HOF called with a capturing lambda (specialized), a zero-capture
# function (specialized), a non-`loop-opt` caller (untouched), and a wrong-arity HOF (untouched).
def xa_air_ipa_st_src_a():
    lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
    nolo = "    (attrs (effects read write alloc move hp trap div))\n"
    return ("  (func hof_loop ((f val) (n i64) (acc val)) -> (val)\n" + lo + "    (block entry ((f val) (n i64) (acc val))\n      (jump hd f (i 0) acc))\n" + "    (block hd ((fp val) (i i64) (a val))\n      (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n      (br c bd ex))\n" + "    (block bd ()\n      (= (iv val) (l.fix.word i))\n" + "      (= (r val) (call.rt (sym rt_b_funcall) fp a iv))\n" + "      (= (i1 i64) (l.add i (i 1)))\n      (jump hd fp i1 r))\n" + "    (block ex ()\n      (ret a)))\n" + "  (func hof_bad_arity ((f val) (a val)) -> (val)\n" + lo + "    (block entry ((f val) (a val))\n      (= (r val) (call.rt (sym rt_b_funcall) f a a))\n      (ret r)))\n" + "  (func lam_cap ((a val) (x val)) -> (val)\n    (attrs (effects read trap))\n" + "    (block entry ((a val) (x val))\n      (= (s val) (l.clo.self))\n" + "      (= (k val) (l.load (type val) s (i 36)))\n      (= (m val) (h.fx.mul x k))\n" + "      (= (y val) (h.fx.add a m))\n      (ret y)))\n" + "  (func fn_add ((a val) (x val)) -> (val)\n    (attrs (effects trap))\n" + "    (block entry ((a val) (x val))\n      (= (y val) (h.fx.add a x))\n      (ret y)))\n" + "  (func fn_one ((a val)) -> (val)\n    (attrs (effects trap))\n" + "    (block entry ((a val))\n      (ret a)))\n" + "  (func call_hof_cap ((n i64) (k val)) -> (val)\n" + lo + "    (block entry ((n i64) (k val))\n      (= (c val) (h.clo.new (sym lam_cap) k))\n" + "      (= (z val) (h.const (i 0)))\n      (tailcall (sym hof_loop) c n z)))\n" + "  (func call_hof_fn ((n i64)) -> (val)\n" + lo + "    (block entry ((n i64))\n      (= (c val) (h.clo.new (sym fn_add)))\n" + "      (= (z val) (h.const (i 0)))\n      (= (r val) (call (sym hof_loop) c n z))\n      (ret r)))\n" + "  (func call_hof_noattr ((n i64)) -> (val)\n" + nolo + "    (block entry ((n i64))\n      (= (c val) (h.clo.new (sym fn_add)))\n" + "      (= (z val) (h.const (i 0)))\n      (= (r val) (call (sym hof_loop) c n z))\n      (ret r)))\n" + "  (func call_hof_arity ((a val)) -> (val)\n" + lo + "    (block entry ((a val))\n      (= (c val) (h.clo.new (sym fn_one)))\n" + "      (= (r val) (call (sym hof_bad_arity) c a))\n      (ret r)))\n")

# Self-test IR fixture part 2: cyclic fresh-aggregate returners (raw-i64-struct and pair), a mixed-shape
# returner (kept), a `-O2` loop consumer (0 alloc after SROA), an escaping caller (kept), and non-`loop-opt` (kept).
def xa_air_ipa_st_src_b():
    lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
    nolo = "    (attrs (effects read write alloc move hp trap div))\n"
    return ("  (func mk_pt_loop ((a i64) (b i64)) -> (val)\n" + lo + "    (block entry ((a i64) (b i64))\n      (jump lp a b (i 2)))\n" + "    (block lp ((x i64) (y i64) (k i64))\n      (attrs loop-header)\n" + "      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n" + "    (block bd ()\n      (= (x1 i64) (l.add x (i 1)))\n      (= (y1 i64) (l.add y (i 2)))\n" + "      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y1 k1))\n" + "    (block dn ()\n      (= (s val) (h.const (sym __struct_pt)))\n" + "      (= (p ptr) (l.alloc (i 32) (i 8344)))\n      (l.store (type val) p (i 8) s)\n" + "      (l.store (type i64) p (i 16) x)\n      (l.store (type i64) p (i 24) y)\n" + "      (= (r val) (l.tag p (i 5)))\n      (ret r)))\n" + "  (func mk_pair_loop ((a val) (b val)) -> (val)\n" + lo + "    (block entry ((a val) (b val))\n      (jump lp a b (i 1)))\n" + "    (block lp ((x val) (y val) (k i64))\n      (attrs loop-header)\n" + "      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n" + "    (block bd ()\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp y x k1))\n" + "    (block dn ()\n      (= (c val) (h.cons x y))\n      (ret c)))\n" + "  (func mk_mixed ((f b1) (a val) (b val)) -> (val)\n" + lo + "    (block entry ((f b1) (a val) (b val))\n      (br f t1 t2))\n" + "    (block t1 ()\n      (= (c val) (h.cons a b))\n      (ret c))\n" + "    (block t2 ()\n      (= (v val) (h.vec.new a b))\n      (ret v)))\n" + "  (func use_pt ((a i64) (b i64)) -> (val)\n" + lo + "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n" + "      (= (x i64) (l.load (type i64) r (i 11)))\n      (= (y i64) (l.load (type i64) r (i 19)))\n" + "      (= (z i64) (l.add x y))\n      (= (zv val) (l.fix.word z))\n      (ret zv)))\n" + "  (func use_pair ((a val) (b val)) -> (val)\n" + lo + "    (block entry ((a val) (b val))\n      (= (r val) (call (sym mk_pair_loop) a b))\n" + "      (= (x val) (h.car r))\n      (ret x)))\n" + "  (func use_pt_esc ((a i64) (b i64)) -> (val)\n" + lo + "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n      (ret r)))\n" + "  (func use_pt_noattr ((a i64) (b i64)) -> (val)\n" + nolo + "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n" + "      (= (x i64) (l.load (type i64) r (i 11)))\n      (= (xv val) (l.fix.word x))\n      (ret xv)))\n" + "  (func use_mixed ((f b1) (a val) (b val)) -> (val)\n" + lo + "    (block entry ((f b1) (a val) (b val))\n      (= (r val) (call (sym mk_mixed) f a b))\n      (ret r))))\n")

# Runs the IPA self-test: checks HOF specialization, return-value SROA, gating, arity safety, `ipa-owner`,
# mode-attr propagation (`no-loop-vec`, `acr-preempt`), `bmask` stripping, and AIR verifier.
# Returns nil on success or a list of failing check names.
def xa_air_ipa_selftest():
    pr = xa_air_parse_str(("(air-module st_ipa\n" + (xa_air_ipa_st_src_a() + xa_air_ipa_st_src_b())))
    if al_truthy(xa_air_err_p(pr)):
        return [("ipa-parse: " + str(tail(pr)))]
    else:
        m0 = tail(pr)
        f1 = xa_air_ipa_spec_hof(xa_air_mod_funcs(m0), {})
        f2 = xa_air_ipa_ret_sroa(f1, {})
        f3 = xa_air_sroa_st_map(f2, None)
        m = xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), f3, xa_air_mod_attrs(m0))
        v0 = xa_air_verify_mod(m0)
        v1 = xa_air_verify_mod(m)
        h1 = xa_air_opt_licm_st_find_fn(m, "__ipa_hof_1")
        l0 = xa_air_opt_licm_st_find_fn(m, "__ipa_lam_0")
        r0 = xa_air_opt_licm_st_find_fn(m, "__ipa_ret_0")
        ma = xa_air_ipa_clone_attrs(["entry"], ["loop-opt", "no-loop-vec", "acr-preempt"], "orig_fn")
        bm = xa_air_ipa_drop_bmask([["bmask", 3], ["pure", True]], None)
        return xa_air_opt_licm_st_fails(
            [
                xa_air_opt_licm_st_check(al_bool((not (head(v0) is None))), "ipa-fixture-verify"),
                xa_air_opt_licm_st_check(al_bool((not (head(v1) is None))), "ipa-out-verify"),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "call_hof_cap", "h.clo.new"), 0)),
                    "ipa-hof-cap-clo-gone"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "call_hof_fn", "h.clo.new"), 0)),
                    "ipa-hof-fn-clo-gone"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "__ipa_hof_1", "call.rt"), 0)),
                    "ipa-hof-spec1-direct"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "__ipa_hof_2", "call.rt"), 0)),
                    "ipa-hof-spec2-direct"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "call_hof_noattr", "h.clo.new"), 1)),
                    "ipa-hof-noattr-kept"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "call_hof_arity", "h.clo.new"), 1)),
                    "ipa-hof-wrong-arity-kept"
                ),
                xa_air_opt_licm_st_check(
                    (
                        al_bool(al_num_eq(xa_air_sroa_st_n(m, "use_pt", "l.alloc"), 0)) and
                        al_bool(al_num_eq(xa_air_sroa_st_n(m, "__ipa_ret_0", "l.alloc"), 0))
                    ),
                    "ipa-ret-pt-zero-alloc"
                ),
                xa_air_opt_licm_st_check(
                    (
                        al_bool(al_num_eq(xa_air_sroa_st_n(m, "use_pair", "h.cons"), 0)) and
                        al_bool(al_num_eq(xa_air_sroa_st_n(m, "__ipa_ret_1", "h.cons"), 0))
                    ),
                    "ipa-ret-pair-zero-alloc"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "use_pt_esc", "l.alloc"), 0)),
                    "ipa-ret-esc-not-rewritten"
                ),
                xa_air_opt_licm_st_check(
                    al_eq(xa_air_opt_licm_st_find_fn(m, "use_pt_noattr"), xa_air_opt_licm_st_find_fn(m0, "use_pt_noattr")),
                    "ipa-ret-noattr-untouched"
                ),
                xa_air_opt_licm_st_check(
                    al_bool((xa_air_opt_licm_st_find_fn(m, "__ipa_ret_2") is None)),
                    "ipa-ret-mixed-not-cloned"
                ),
                xa_air_opt_licm_st_check(
                    (
                        al_bool((not (h1 is None))) and
                        (
                            al_equal(xa_air_v_get_attr(xa_air_fn_attrs(h1), "ipa-owner"), cons(True, "hof_loop")) and
                            (
                                al_bool((not (l0 is None))) and
                                (
                                    al_equal(xa_air_v_get_attr(xa_air_fn_attrs(l0), "ipa-owner"), cons(True, "lam_cap")) and
                                    (
                                        al_bool((not (r0 is None))) and
                                        al_equal(xa_air_v_get_attr(xa_air_fn_attrs(r0), "ipa-owner"), cons(True, "mk_pt_loop"))
                                    )
                                )
                            )
                        )
                    ),
                    "ipa-owner-attrs"
                ),
                xa_air_opt_licm_st_check(
                    (
                        (
                            (
                                (
                                    al_bool((not al_truthy(xa_air_opt_licm_tag_p(ma, "entry")))) and
                                    al_equal(xa_air_v_get_attr(ma, "ipa-owner"), cons(True, "orig_fn"))
                                )
                                if al_truthy(xa_air_opt_licm_tag_p(ma, "acr-preempt"))
                                else None
                            )
                            if al_truthy(xa_air_opt_licm_tag_p(ma, "no-loop-vec"))
                            else None
                        )
                        if al_truthy(xa_air_opt_licm_tag_p(ma, "loop-opt"))
                        else None
                    ),
                    "ipa-clone-mode-attrs"
                ),
                xa_air_opt_licm_st_check(
                    (
                        al_bool((xa_air_v_get_attr(bm, "bmask") is None)) and
                        al_bool((not (xa_air_v_get_attr(bm, "pure") is None)))
                    ),
                    "ipa-drop-bmask"
                )
            ],
            None
        )

# Blocks of `rpo` (in order) passing the cheap tests both sandbox peelings (try-split-loop / -hdr) require: non-entry,
# `sb == nil` entry state, >= 2 non-handler preds mixing `sb` states (pred-sb-mix), <= 8 insts ending in `br`. Both
# skip every other block, so walking only these finds the same first match without per-block name-clash scans.
def xa_air_opt_l_sbpos_split_cands(rpo, blocks, preds, in_m, out_m, blkidx, info, acc):
    if (rpo is None):
        return reverse(acc)
    else:
        b = head(rpo)
        st = in_m.get(b)
        ps = preds.get(b)
        blk = al_vec_ref(blocks, b)
        term = xa_air_blk_term(blk)
        ok = (
            al_bool((not al_num_eq(b, 0))) and
            (
                al_bool((not (st is None))) and
                (
                    al_bool((not al_truthy(nth(0, st)))) and
                    (
                        al_bool((not al_eq(ps, sym("handler")))) and
                        (
                            pairp(ps) and
                            (
                                pairp(tail(ps)) and
                                (
                                    al_bool((al_len(xa_air_blk_insts(blk)) <= 8)) and
                                    (
                                        al_bool((not (term is None))) and
                                        (
                                            al_equal(str(xa_air_term_op(term)), "br") and
                                            al_bool((not (xa_air_opt_l_sbpos_pred_sb_mix(ps, b, blocks, out_m, blkidx, info, None, None) is None)))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
        return xa_air_opt_l_sbpos_split_cands(tail(rpo), blocks, preds, in_m, out_m, blkidx, info, (cons(b, acc) if al_truthy(ok) else acc))

