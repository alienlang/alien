# [Alien pure view (python) | 85 fns, 0 structs | 0 effectful]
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
# Returns `(spec-name . st2)` or nil.
def xa_air_ipa_get_hof_spec(hof, idx: int, lname, lfn, nc: int, an, caller_attrs, st):
    hname = xa_air_fn_name(hof)
    hcache = nth(2, st)
    hkey = (hname + ("x01" + (str(idx) + ("x01" + (lname + ("x01" + str(nc)))))))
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

