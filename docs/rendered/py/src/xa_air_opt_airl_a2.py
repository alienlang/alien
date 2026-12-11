# [Alien pure view (python) | 97 fns, 0 structs | 0 effectful]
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Allocation Coalescing (straight-line barrier-free runs, total <= YOUNG_MAX=32768)
# Extracts the constant 8-byte-aligned size (8..YOUNG_MAX) of an l.alloc eligible for coalescing, or -1.
def xa_air_opt_l_const_alloc_size(ins):
    op = xa_air_inst_op(ins)
    if al_equal((op if stringp(op) else str(op)), "l.alloc"):
        args = xa_air_inst_args(ins)
        if (pairp(args) and
            pairp(tail(args)) and
            al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-i")) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))):
            sz = xa_air_v_op_arg1(nth(0, args))
            if ((sz >= 8) and (sz <= xa_air_young_max()) and al_num_eq((sz % 8), 0)):
                return sz
            else:
                return -1
        else:
            return -1
    else:
        return -1

# Identifies instructions that may GC, trap, call, or write-barrier, terminating an allocation-coalescing run.
def xa_air_opt_l_coalesce_barrier_p(ins):
    op = xa_air_inst_op(ins)
    opstr = str(op)
    info = xa_air_op_info(op)
    if (info is None):
        return True
    else:
        flags = xa_air_v_op_flags(info)
        eff = xa_air_opt_inst_eff_with_info(ins, info)
        return (
            True
            if (not al_num_eq((eff & 508), 0))
            else (
                True
                if (not al_num_eq((flags & 1001), 0))
                else al_or(
                    xa_air_v_any_call_op_p(opstr),
                    lambda: (
                        al_equal(opstr, "h.mv.call") or
                        (
                            al_equal(opstr, "l.alloc") or
                            (
                                al_equal(opstr, "l.alloc.fill") or
                                (
                                    al_equal(opstr, "l.store.wb") or
                                    (
                                        al_equal(opstr, "l.memcpy") or
                                        (
                                            al_equal(opstr, "l.memset") or
                                            (
                                                al_equal(opstr, "l.tc.store") or
                                                (
                                                    al_equal(opstr, "l.sys") or
                                                    (
                                                        al_equal(opstr, "h.arena.enter") or
                                                        (
                                                            al_equal(opstr, "h.arena.exit") or
                                                            (
                                                                al_equal(opstr, "h.catch.enter") or
                                                                (al_equal(opstr, "h.catch.exit") or al_equal(opstr, "h.fuel"))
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

# Strips prior alloc-batch-total and alloc-batch-member attributes so coalescing annotation stays idempotent.
def xa_air_opt_l_strip_batch_attrs(attrs):
    return xa_air_opt_attrs_del(xa_air_opt_attrs_del(attrs, "alloc-batch-total"), "alloc-batch-member")

# Clears stale allocation-coalescing attributes from an l.alloc instruction before re-marking.
def xa_air_opt_l_clear_batch_inst(ins):
    if al_equal(str(xa_air_inst_op(ins)), "l.alloc"):
        return xa_air_mk_inst(
            xa_air_inst_dsts(ins),
            xa_air_inst_op(ins),
            xa_air_inst_args(ins),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_opt_l_strip_batch_attrs(xa_air_inst_attrs(ins))
        )
    else:
        return ins

# Rewrites a block's instructions to stamp coalesced l.alloc leaders with alloc-batch-total and followers with alloc-batch-member.
def xa_air_opt_l_mark_batch_insts(insts, i, n, batch_map, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ins = xa_air_opt_l_clear_batch_inst(al_vec_ref(insts, i))
        bval = batch_map.get(i)
        nins = (
            ins
            if (bval is None)
            else (
                lambda nattrs:
                    xa_air_mk_inst(
                        xa_air_inst_dsts(ins),
                        xa_air_inst_op(ins),
                        xa_air_inst_args(ins),
                        xa_air_inst_facts(ins),
                        xa_air_inst_src(ins),
                        nattrs
                    )
            )((
                    xa_air_opt_attrs_set(xa_air_inst_attrs(ins), "alloc-batch-member", True)
                    if al_eq(bval, sym("member"))
                    else xa_air_opt_attrs_set(xa_air_inst_attrs(ins), "alloc-batch-total", bval)
                ))
        )
        return xa_air_opt_l_mark_batch_insts(insts, al_wrap((i + 1)), n, batch_map, cons(nins, acc))

# Records a completed run of 2+ barrier-free l.alloc instructions into the batch-annotation map.
def xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map):
    if ((leader_idx < 0) or (members is None)):
        return batch_map
    else:
        return xa_air_opt_l_flush_members(members, map_put(({} if (batch_map is None) else batch_map), leader_idx, total))

# Marks every follower instruction index of a coalesced allocation batch as 'member.
def xa_air_opt_l_flush_members(members, batch_map):
    if (members is None):
        return batch_map
    else:
        return xa_air_opt_l_flush_members(tail(members), map_put(batch_map, head(members), sym("member")))

# Scans a block linearly to partition barrier-free constant l.alloc runs whose total size fits in YOUNG_MAX.
def xa_air_opt_l_scan_coalesce(insts, i, n, leader_idx, members, total, batch_map):
    if (i >= n):
        return xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map)
    else:
        ins = al_vec_ref(insts, i)
        sz = xa_air_opt_l_const_alloc_size(ins)
        if (sz > 0):
            if ((leader_idx >= 0) and ((total + sz) <= xa_air_young_max())):
                return xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, leader_idx, cons(i, members), (total + sz), batch_map)
            else:
                bm1 = xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map)
                return xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, i, None, sz, bm1)
        elif ((leader_idx >= 0) and al_truthy(xa_air_opt_l_coalesce_barrier_p(ins))):
            bm1 = xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map)
            return xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, -1, None, 0, bm1)
        else:
            return xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, leader_idx, members, total, batch_map)

# Annotates coalesced allocation batches within a single basic block.
def xa_air_opt_l_coalesce_blk(blk):
    insts = xa_air_blk_insts(blk)
    n = al_len(insts)
    if (n < 2):
        return cons(blk, None)
    else:
        bm = xa_air_opt_l_scan_coalesce(insts, 0, n, -1, None, 0, None)
        if (bm is None):
            return cons(blk, None)
        else:
            ninsts = xa_air_opt_l_mark_batch_insts(insts, 0, n, bm, None)
            return cons(
                xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    ninsts,
                    xa_air_blk_term(blk),
                    xa_air_blk_attrs(blk)
                ),
                True
            )

# Runs allocation-coalescing batch annotation across every block in a block vector.
def xa_air_opt_l_coalesce_blks(blocks, b, nb, acc, changed):
    if (b >= nb):
        if (changed is None):
            return cons(blocks, None)
        else:
            return cons(xa_air_list_to_vec(reverse(acc)), True)
    else:
        br = xa_air_opt_l_coalesce_blk(al_vec_ref(blocks, b))
        return xa_air_opt_l_coalesce_blks(blocks, al_wrap((b + 1)), nb, cons(head(br), acc), (changed if al_truthy(changed) else tail(br)))

# Standalone AIR-L allocation-coalescing pass on a function (preserves valtbl/valord/blkidx).
def xa_air_opt_l_coalesce(fn):
    blocks = xa_air_fn_blocks(fn)
    cr = xa_air_opt_l_coalesce_blks(blocks, 0, al_len(blocks), None, None)
    if (tail(cr) is None):
        return fn
    else:
        return xa_air_mk_fn(
            xa_air_fn_name(fn),
            xa_air_fn_params(fn),
            xa_air_fn_rets(fn),
            xa_air_fn_effects(fn),
            xa_air_fn_caps(fn),
            head(cr),
            xa_air_fn_valtbl(fn),
            xa_air_fn_valord(fn),
            xa_air_fn_blkidx(fn),
            xa_air_fn_attrs(fn)
        )

# L-level Jump Threading, Unreachable Block Pruning & Effect-Safe DCE
# Detects an empty, parameterless, non-entry/non-handler/non-loop-header jump-only block and returns its target 'blk-ref.
def xa_air_opt_l_passthru_target(blk):
    bparams = xa_air_blk_params(blk)
    binsts = xa_air_blk_insts(blk)
    if (al_num_eq(xa_air_blk_id(blk), 0) or pairp(bparams) or (not al_num_eq(al_len(binsts), 0))):
        return None
    else:
        term = xa_air_blk_term(blk)
        battrs = xa_air_blk_attrs(blk)
        targs = (None if (term is None) else xa_air_term_args(term))
        if ((not (term is None)) and
            al_truthy((lambda top: al_equal((top if stringp(top) else str(top)), "jump"))(xa_air_term_op(term))) and
            pairp(targs) and
            (not al_truthy(xa_air_opt_tags_has_p(battrs, "handler"))) and
            (not al_truthy(xa_air_opt_tags_has_p(battrs, "loop-header")))):
            tgt = head(targs)
            if (al_eq(xa_air_v_op_tag(tgt), sym("blk-ref")) and
                (not al_equal(xa_air_v_op_arg1(tgt), xa_air_blk_name(blk)))):
                return tgt
            else:
                return None
        else:
            return None

# Finds a branch-join shape and its required single-use names before scanning any uses.
def xa_air_opt_l_cbr_candidate(blk):
    bparams = xa_air_blk_params(blk)
    insts = xa_air_blk_insts(blk)
    if (al_num_eq(xa_air_blk_id(blk), 0) or
        (not pairp(bparams)) or
        pairp(tail(bparams)) or
        (al_len(insts) > 2)):
        return None
    else:
        bname = xa_air_blk_name(blk)
        battrs = xa_air_blk_attrs(blk)
        term = xa_air_blk_term(blk)
        if ((not (term is None)) and
            al_truthy((lambda top: al_equal((top if stringp(top) else str(top)), "br"))(xa_air_term_op(term))) and
            pairp(xa_air_term_args(term)) and
            pairp(tail(xa_air_term_args(term))) and
            pairp(tail(tail(xa_air_term_args(term)))) and
            (not al_truthy(xa_air_opt_tags_has_p(battrs, "handler"))) and
            (not al_truthy(xa_air_opt_tags_has_p(battrs, "loop-header")))):
            targs = xa_air_term_args(term)
            c_op = nth(0, targs)
            t_ref = nth(1, targs)
            f_ref = nth(2, targs)
            if (al_eq(xa_air_v_op_tag(c_op), sym("var")) and
                al_eq(xa_air_v_op_tag(t_ref), sym("blk-ref")) and
                al_eq(xa_air_v_op_tag(f_ref), sym("blk-ref")) and
                (not al_equal(xa_air_v_op_arg1(t_ref), bname)) and
                (not al_equal(xa_air_v_op_arg1(f_ref), bname))):
                p = xa_air_v_param_name(head(bparams))
                pty = str(xa_air_v_param_type(head(bparams)))
                cname = xa_air_v_op_arg1(c_op)
                ni = al_len(insts)
                if (al_num_eq(ni, 0) and al_equal(pty, "b1") and al_equal(cname, p)):
                    return cons([sym("b1-direct"), t_ref, f_ref], [p])
                elif (al_num_eq(ni, 2) and al_equal(pty, "val")):
                    i0 = insts[0]
                    i1 = insts[1]
                    d0s = xa_air_inst_dsts(i0)
                    d1s = xa_air_inst_dsts(i1)
                    if (al_equal(str(xa_air_inst_op(i0)), "l.val.bits") and
                        pairp(d0s) and
                        (tail(d0s) is None) and
                        al_equal(str(xa_air_v_dst_type(head(d0s))), "i64") and
                        al_equal(xa_air_inst_args(i0), [[sym("var"), p]]) and
                        pairp(d1s) and
                        (tail(d1s) is None) and
                        al_equal(xa_air_v_dst_name(head(d1s)), cname)):
                        v1 = xa_air_v_dst_name(head(d0s))
                        op1 = str(xa_air_inst_op(i1))
                        eq7v = xa_air_opt_match_eq7_var(op1, xa_air_inst_args(i1))
                        if al_equal(eq7v, v1):
                            return cons(
                                [(sym("val-is-nil") if al_equal(op1, "l.eq") else sym("val-not-nil")), t_ref, f_ref],
                                [p, v1, cname]
                            )
                        else:
                            return None
                    else:
                        return None
                else:
                    return None
            else:
                return None
        else:
            return None

# Tests only the SSA names whose single-use status matters for a threading candidate.
def xa_air_opt_l_cbr_single_uses_p(names, uses_m):
    return (
        True
        if (names is None)
        else (
            xa_air_opt_l_cbr_single_uses_p(tail(names), uses_m)
            if al_equal(uses_m.get(head(names)), 1)
            else None
        )
    )

# Shares a whole-function use count lazily across the structurally eligible branch joins.
def xa_air_opt_l_build_pt_cbr_maps(blocks, b, nb, uses_m, pt_m, cbr_m):
    if (b >= nb):
        return cons(pt_m, cbr_m)
    else:
        blk = al_vec_ref(blocks, b)
        bname = xa_air_blk_name(blk)
        pt = xa_air_opt_l_passthru_target(blk)
        npt = (pt_m if (pt is None) else map_put(pt_m, bname, pt))
        cand = (xa_air_opt_l_cbr_candidate(blk) if (pt is None) else None)
        nu = (
            xa_air_opt_count_uses_blks(blocks, 0, nb, {})
            if ((not (cand is None)) and (uses_m is None))
            else uses_m
        )
        ncbr = (
            map_put(cbr_m, bname, head(cand))
            if ((not (cand is None)) and al_truthy(xa_air_opt_l_cbr_single_uses_p(tail(cand), nu)))
            else cbr_m
        )
        return xa_air_opt_l_build_pt_cbr_maps(blocks, al_wrap((b + 1)), nb, nu, npt, ncbr)

# First pass of xa-air-opt-l-pt-cbr-maps: the passthrough map plus the threading candidates in block order, each
# `(bname shape . names)`, with `want` giving every candidate name a distinct counter slot below `nw`.
# Returns `(pt-m cands-rev want nw)`.
def xa_air_opt_l_pt_cbr_scan(blocks, b, nb, pt_m, cands, want, nw: int):
    if (b >= nb):
        return [pt_m, cands, want, nw]
    else:
        blk = al_vec_ref(blocks, b)
        bname = xa_air_blk_name(blk)
        pt = xa_air_opt_l_passthru_target(blk)
        cand = (xa_air_opt_l_cbr_candidate(blk) if (pt is None) else None)
        if (not (pt is None)):
            return xa_air_opt_l_pt_cbr_scan(blocks, al_wrap((b + 1)), nb, map_put(pt_m, bname, pt), cands, want, nw)
        elif (cand is None):
            return xa_air_opt_l_pt_cbr_scan(blocks, al_wrap((b + 1)), nb, pt_m, cands, want, nw)
        else:
            wr = xa_air_opt_l_cbr_want_names(tail(cand), want, nw)
            return xa_air_opt_l_pt_cbr_scan(blocks, al_wrap((b + 1)), nb, pt_m, cons(cons(bname, cand), cands), head(wr), tail(wr))

# Gives each not yet wanted name a fresh counter slot; returns `(want . nw)`.
def xa_air_opt_l_cbr_want_names(names, want, nw: int):
    if (names is None):
        return cons(want, nw)
    elif (head(names) in want):
        return xa_air_opt_l_cbr_want_names(tail(names), want, nw)
    else:
        return xa_air_opt_l_cbr_want_names(tail(names), map_put(want, head(names), nw), al_wrap((nw + 1)))

# Counts the uses of wanted names into their slots of `cnt` in place, walking operands exactly like
# xa-air-opt-count-uses-ops (edge arguments of `blk-ref` and `sw-arm` operands included).
# local
# !unique: cnt: !i64-vec, -> !i64-vec
def xa_air_opt_l_cbr_count_ops(wl, want, cnt: list[int]) -> list[int]:
    if (wl is None):
        return cnt
    else:
        op = head(wl)
        rem = tail(wl)
        if (not pairp(op)):
            return xa_air_opt_l_cbr_count_ops(rem, want, cnt)
        else:
            tag = head(op)
            if al_eq(tag, sym("var")):
                k = want.get(head(tail(op)))
                if (k is None):
                    return xa_air_opt_l_cbr_count_ops(rem, want, cnt)
                else:
                    return xa_air_opt_l_cbr_count_ops(rem, want, i64_vec_set(cnt, k, al_wrap((al_vec_ref(cnt, k) + 1))))
            elif al_eq(tag, sym("blk-ref")):
                args = nth(2, op)
                return xa_air_opt_l_cbr_count_ops((args if (rem is None) else xa_rev_prepend(args, rem)), want, cnt)
            elif al_eq(tag, sym("sw-arm")):
                bref = nth(2, op)
                if (pairp(bref) and al_eq(head(bref), sym("blk-ref"))):
                    args = nth(2, bref)
                    return xa_air_opt_l_cbr_count_ops((args if (rem is None) else xa_rev_prepend(args, rem)), want, cnt)
                else:
                    return xa_air_opt_l_cbr_count_ops(rem, want, cnt)
            else:
                return xa_air_opt_l_cbr_count_ops(rem, want, cnt)

# Counts wanted-name uses over one block's instruction arguments.
# local
# !unique: cnt: !i64-vec, -> !i64-vec
def xa_air_opt_l_cbr_count_insts(insts, i: int, n: int, want, cnt: list[int]) -> list[int]:
    if (i >= n):
        return cnt
    else:
        return xa_air_opt_l_cbr_count_insts(insts, al_wrap((i + 1)), n, want, xa_air_opt_l_cbr_count_ops(xa_air_inst_args(al_vec_ref(insts, i)), want, cnt))

# Counts wanted-name uses over every block's instructions and terminator, like xa-air-opt-count-uses-blks.
# local
# !unique: cnt: !i64-vec, -> !i64-vec
def xa_air_opt_l_cbr_count_blks(blocks, b: int, nb: int, want, cnt: list[int]) -> list[int]:
    if (b >= nb):
        return cnt
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        return xa_air_opt_l_cbr_count_blks(blocks, al_wrap((b + 1)), nb, want, xa_air_opt_l_cbr_count_ops((None if (term is None) else xa_air_term_args(term)), want, xa_air_opt_l_cbr_count_insts(insts, 0, al_len(insts), want, cnt)))

# True when every name of a candidate has exactly one use in the counter slots.
def xa_air_opt_l_cbr_single_slots_p(names, want, cnt):
    return (
        True
        if (names is None)
        else (
            xa_air_opt_l_cbr_single_slots_p(tail(names), want, cnt)
            if al_num_eq(al_vec_ref(cnt, want.get(head(names))), 1)
            else None
        )
    )

# Records each candidate whose names are all single-use (one candidate per block, so the visiting order is free).
def xa_air_opt_l_cbr_collect(cands_rev, want, cnt, cbr_m):
    if (cands_rev is None):
        return cbr_m
    else:
        c = head(cands_rev)
        return xa_air_opt_l_cbr_collect(tail(cands_rev), want, cnt, (
            map_put(cbr_m, head(c), head(tail(c)))
            if al_truthy(xa_air_opt_l_cbr_single_slots_p(tail(tail(c)), want, cnt))
            else cbr_m
        ))

# Passthrough and boolean-select threading maps `(pt-m . cbr-m)`, equal to xa-air-opt-l-build-pt-cbr-maps' but counting
# only the uses of the candidates' single-use names (in a dense counter vector) instead of every SSA name.
def xa_air_opt_l_pt_cbr_maps(blocks, nb: int):
    sc = xa_air_opt_l_pt_cbr_scan(blocks, 0, nb, {}, None, {}, 0)
    cands = nth(1, sc)
    nw = nth(3, sc)
    if (cands is None):
        return cons(nth(0, sc), {})
    elif (nw > xa_air_opt_dense_cap()):
        return xa_air_opt_l_build_pt_cbr_maps(blocks, 0, nb, None, {}, {})
    else:
        cnt = xa_air_opt_l_cbr_count_blks(blocks, 0, nb, nth(2, sc), ([0] * (1 if al_num_eq(nw, 0) else nw)))
        return cons(nth(0, sc), xa_air_opt_l_cbr_collect(cands, nth(2, sc), cnt, {}))

# Scans a predecessor for selected booleans and local constants; resolves the truth of the given edge argument.
def xa_air_opt_l_scan_pred_selects(insts, i, n, def_m, sel_m, arg_op):
    if (i >= n):
        kind = xa_air_opt_val_kind(arg_op, def_m)
        if al_eq(kind, sym("k-nil")):
            return sym("nil-val")
        elif al_eq(kind, sym("k-non-nil")):
            return sym("non-nil-val")
        else:
            return sel_m.get(xa_air_v_op_arg1(arg_op))
    else:
        ins = al_vec_ref(insts, i)
        op = xa_air_inst_op(ins)
        opstr = (op if stringp(op) else str(op))
        dsts = xa_air_inst_dsts(ins)
        args = xa_air_inst_args(ins)
        d0 = (xa_air_v_dst_name(head(dsts)) if pairp(dsts) else None)
        if (not stringp(d0)):
            return xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, sel_m, arg_op)
        elif (al_equal(opstr, "h.const") and pairp(args)):
            atag = xa_air_v_op_tag(nth(0, args))
            if al_eq(atag, sym("imm-nil")):
                return xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, map_put(def_m, d0, [sym("const-nil")]), sel_m, arg_op)
            elif (al_eq(atag, sym("imm-t")) or
                al_eq(atag, sym("imm-sym")) or
                al_eq(atag, sym("imm-i")) or
                al_eq(atag, sym("imm-f")) or
                al_eq(atag, sym("imm-str")) or
                al_eq(atag, sym("imm-data"))):
                return xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, map_put(def_m, d0, [sym("const-non-nil")]), sel_m, arg_op)
            else:
                return xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, sel_m, arg_op)
        elif al_equal(opstr, "l.tag"):
            return xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, map_put(def_m, d0, [sym("const-non-nil")]), sel_m, arg_op)
        elif (al_equal(opstr, "l.select") and pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))):
            c_op = nth(0, args)
            tk = xa_air_opt_val_kind(nth(1, args), def_m)
            fk = xa_air_opt_val_kind(nth(2, args), def_m)
            nsel = (
                map_put(sel_m, d0, [c_op, al_eq(tk, sym("k-non-nil"))])
                if (al_eq(xa_air_v_op_tag(c_op), sym("var")) and
                    (not (tk is None)) and
                    (not (fk is None)) and
                    (not al_eq(tk, fk)))
                else sel_m
            )
            return xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, nsel, arg_op)
        else:
            return xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, sel_m, arg_op)

# Follows chains of parameterless passthrough-jump blocks (up to 32 hops, cycle-guarded) to the final 'blk-ref.
def xa_air_opt_l_resolve_blkref(bref, pt_m, visited, steps):
    if ((steps >= 32) or (not (pairp(bref) and al_eq(head(bref), sym("blk-ref"))))):
        return bref
    else:
        bname = nth(1, bref)
        bargs = nth(2, bref)
        if ((not (bargs is None)) or (bname in visited)):
            return bref
        else:
            tgt = pt_m.get(bname)
            if (tgt is None):
                return bref
            else:
                return xa_air_opt_l_resolve_blkref(tgt, pt_m, map_put(visited, bname, True), al_wrap((steps + 1)))

# Threads passthrough targets inside a single 'blk-ref or 'sw-arm operand.
def xa_air_opt_l_thread_op(opnd, pt_m):
    if (not pairp(opnd)):
        return cons(opnd, None)
    else:
        tag = head(opnd)
        if al_eq(tag, sym("blk-ref")):
            res = xa_air_opt_l_resolve_blkref(opnd, pt_m, {}, 0)
            return cons(res, al_bool((not al_eq(res, opnd))))
        elif al_eq(tag, sym("sw-arm")):
            bref = nth(2, opnd)
            res = xa_air_opt_l_resolve_blkref(bref, pt_m, {}, 0)
            if al_eq(res, bref):
                return cons(opnd, None)
            else:
                return cons([sym("sw-arm"), nth(1, opnd), res], True)
        else:
            return cons(opnd, None)

# Threads passthrough targets across an operand list for terminators or h.case instructions.
def xa_air_opt_l_thread_ops(ops, pt_m, acc, chg):
    if (ops is None):
        return cons(reverse(acc), chg)
    else:
        r = xa_air_opt_l_thread_op(head(ops), pt_m)
        return xa_air_opt_l_thread_ops(tail(ops), pt_m, cons(head(r), acc), (chg if al_truthy(chg) else tail(r)))

# Threads one `br` arm passing branch condition `cname` (known `truth-p` on this arm) into a `b1-direct` cbr block.
def xa_air_opt_l_thread_br_arm(bref, cname, truth_p, pt_m, cbr_m):
    if (not al_eq(xa_air_v_op_tag(bref), sym("blk-ref"))):
        return cons(bref, None)
    else:
        bname = xa_air_v_op_arg1(bref)
        bargs = xa_air_v_op_arg2(bref)
        if (pairp(bargs) and
            (tail(bargs) is None) and
            al_eq(xa_air_v_op_tag(head(bargs)), sym("var")) and
            al_equal(xa_air_v_op_arg1(head(bargs)), cname)):
            cbr = cbr_m.get(bname)
            if ((not (cbr is None)) and al_eq(nth(0, cbr), sym("b1-direct"))):
                raw = (nth(1, cbr) if al_truthy(truth_p) else nth(2, cbr))
                res = (raw if al_num_eq(al_len(pt_m), 0) else xa_air_opt_l_resolve_blkref(raw, pt_m, {}, 0))
                return cons(res, True)
            else:
                return cons(bref, None)
        else:
            return cons(bref, None)

# Rewrites a jump passing a b1 or boolean-selected val, or a br arm passing its own condition, into a cbr-m join block.
def xa_air_opt_l_thread_cbr_term(term, insts, pt_m, cbr_m):
    if ((term is None) or al_num_eq(al_len(cbr_m), 0)):
        return cons(term, None)
    else:
        top = str(xa_air_term_op(term))
        targs = xa_air_term_args(term)
        if (al_equal(top, "br") and
            pairp(targs) and
            pairp(tail(targs)) and
            pairp(tail(tail(targs))) and
            al_eq(xa_air_v_op_tag(nth(0, targs)), sym("var"))):
            cname = xa_air_v_op_arg1(nth(0, targs))
            tr = xa_air_opt_l_thread_br_arm(nth(1, targs), cname, True, pt_m, cbr_m)
            fr = xa_air_opt_l_thread_br_arm(nth(2, targs), cname, None, pt_m, cbr_m)
            if (al_truthy(tail(tr)) or al_truthy(tail(fr))):
                return cons(
                    xa_air_mk_term(
                        "br",
                        [nth(0, targs), head(tr), head(fr)],
                        xa_air_term_src(term),
                        xa_air_term_attrs(term)
                    ),
                    True
                )
            else:
                return cons(term, None)
        elif (not (al_equal(top, "jump") and
            pairp(targs) and
            (tail(targs) is None) and
            al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")))):
            return cons(term, None)
        else:
            bref = head(targs)
            bname = xa_air_v_op_arg1(bref)
            bargs = xa_air_v_op_arg2(bref)
            cbr = (cbr_m.get(bname) if (pairp(bargs) and (tail(bargs) is None)) else None)
            if (cbr is None):
                return cons(term, None)
            else:
                arg_op = head(bargs)
                ckind = nth(0, cbr)
                t_ref0 = nth(1, cbr)
                f_ref0 = nth(2, cbr)
                t_ref = (t_ref0 if al_num_eq(al_len(pt_m), 0) else xa_air_opt_l_resolve_blkref(t_ref0, pt_m, {}, 0))
                f_ref = (f_ref0 if al_num_eq(al_len(pt_m), 0) else xa_air_opt_l_resolve_blkref(f_ref0, pt_m, {}, 0))
                if (not al_eq(xa_air_v_op_tag(arg_op), sym("var"))):
                    return cons(term, None)
                elif al_eq(ckind, sym("b1-direct")):
                    return cons(
                        xa_air_mk_term("br", [arg_op, t_ref, f_ref], xa_air_term_src(term), xa_air_term_attrs(term)),
                        True
                    )
                else:
                    si = xa_air_opt_l_scan_pred_selects(insts, 0, al_len(insts), {}, {}, arg_op)
                    want_non_nil_for_t = al_eq(ckind, sym("val-not-nil"))
                    if (si is None):
                        return cons(term, None)
                    elif (al_eq(si, sym("nil-val")) or al_eq(si, sym("non-nil-val"))):
                        target = (t_ref if al_eq(al_eq(si, sym("non-nil-val")), want_non_nil_for_t) else f_ref)
                        return cons(xa_air_mk_term("jump", [target], xa_air_term_src(term), xa_air_term_attrs(term)), True)
                    else:
                        flag_op = nth(0, si)
                        flag_to_t = al_eq(nth(1, si), want_non_nil_for_t)
                        return cons(
                            xa_air_mk_term(
                                "br",
                                [flag_op, (t_ref if al_truthy(flag_to_t) else f_ref), (f_ref if al_truthy(flag_to_t) else t_ref)],
                                xa_air_term_src(term),
                                xa_air_term_attrs(term)
                            ),
                            True
                        )

# Applies conditional-branch threading first and falls back to passthrough threading on jump/br/switch terminators.
def xa_air_opt_l_thread_term(term, insts, pt_m, cbr_m):
    if (term is None):
        return cons(None, None)
    else:
        cr = xa_air_opt_l_thread_cbr_term(term, insts, pt_m, cbr_m)
        t1 = head(cr)
        cchg = tail(cr)
        if (not (cchg is None)):
            return cons(xa_air_opt_collapse_same_br(t1), True)
        else:
            opstr = str(xa_air_term_op(t1))
            if ((al_len(pt_m) > 0) and
                (al_equal(opstr, "jump") or al_equal(opstr, "br") or al_equal(opstr, "switch"))):
                r = xa_air_opt_l_thread_ops(xa_air_term_args(t1), pt_m, None, None)
                if (tail(r) is None):
                    return cons(t1, None)
                else:
                    nt = xa_air_mk_term(xa_air_term_op(t1), head(r), xa_air_term_src(t1), xa_air_term_attrs(t1))
                    return cons((xa_air_opt_collapse_same_br(nt) if al_equal(opstr, "br") else nt), True)
            else:
                return cons(t1, None)

# Threads passthrough block references embedded inside h.case instructions within a block.
def xa_air_opt_l_thread_insts(insts, i, n, pt_m, acc, chg):
    if ((i >= n) or al_num_eq(al_len(pt_m), 0)):
        if ((chg is None) or al_num_eq(al_len(pt_m), 0)):
            return cons(insts, None)
        else:
            return cons(xa_air_list_to_vec(reverse(acc)), chg)
    else:
        ins = al_vec_ref(insts, i)
        op = xa_air_inst_op(ins)
        ir = (
            (
                lambda r:
                    (
                        cons(ins, None)
                        if (tail(r) is None)
                        else cons(
                            xa_air_mk_inst(
                                xa_air_inst_dsts(ins),
                                op,
                                head(r),
                                xa_air_inst_facts(ins),
                                xa_air_inst_src(ins),
                                xa_air_inst_attrs(ins)
                            ),
                            True
                        )
                    )
            )(xa_air_opt_l_thread_ops(xa_air_inst_args(ins), pt_m, None, None))
            if (al_equal(op, "h.case") or al_eq(op, sym("h.case")))
            else cons(ins, None)
        )
        return xa_air_opt_l_thread_insts(insts, al_wrap((i + 1)), n, pt_m, cons(head(ir), acc), (chg if al_truthy(chg) else tail(ir)))

# Applies instruction (optional h.case scan) and terminator jump threading across every block in a function.
def xa_air_opt_l_thread_blks_opt(blocks, b, nb, pt_m, cbr_m, scan_insts_p, acc, chg):
    if (b >= nb):
        return cons(xa_air_list_to_vec(reverse(acc)), chg)
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        ir = (
            xa_air_opt_l_thread_insts(insts, 0, al_len(insts), pt_m, None, None)
            if al_truthy(scan_insts_p)
            else cons(insts, None)
        )
        tr = xa_air_opt_l_thread_term(xa_air_blk_term(blk), insts, pt_m, cbr_m)
        bchg = al_or(tail(ir), lambda: tail(tr))
        nblk = (
            blk
            if (bchg is None)
            else xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                head(ir),
                head(tr),
                xa_air_blk_attrs(blk)
            )
        )
        return xa_air_opt_l_thread_blks_opt(blocks, al_wrap((b + 1)), nb, pt_m, cbr_m, scan_insts_p, cons(nblk, acc), (chg if al_truthy(chg) else bchg))

# Applies instruction and terminator jump threading across every block in a function.
def xa_air_opt_l_thread_blks(blocks, b, nb, pt_m, cbr_m, acc, chg):
    return xa_air_opt_l_thread_blks_opt(blocks, b, nb, pt_m, cbr_m, True, acc, chg)

# Orchestrates AIR-L passthrough and boolean-select conditional jump threading, optionally skipping h.case scans.
def xa_air_opt_l_jump_thread_core_opt(blocks, scan_insts_p):
    nb = al_len(blocks)
    maps = xa_air_opt_l_pt_cbr_maps(blocks, nb)
    pt_m = head(maps)
    cbr_m = tail(maps)
    if (al_num_eq(al_len(pt_m), 0) and al_num_eq(al_len(cbr_m), 0)):
        return cons(blocks, None)
    else:
        return xa_air_opt_l_thread_blks_opt(blocks, 0, nb, pt_m, cbr_m, scan_insts_p, None, None)

# Orchestrates AIR-L passthrough and boolean-select conditional jump threading over a block vector.
def xa_air_opt_l_jump_thread_core(blocks):
    return xa_air_opt_l_jump_thread_core_opt(blocks, True)

# Standalone AIR-L jump-threading pass on a function.
def xa_air_opt_l_jump_thread(fn):
    tr = xa_air_opt_l_jump_thread_core(xa_air_fn_blocks(fn))
    if (tail(tr) is None):
        return fn
    else:
        return xa_air_opt_rebuild_fn(fn, head(tr))

# Combined AIR-L CFG cleanup pass: jump threading -> unreachable block pruning -> reverse-RPO DCE.
def xa_air_opt_l_cfg_dce(fn):
    blocks0 = xa_air_fn_blocks(fn)
    blkidx0 = xa_air_fn_blkidx(fn)
    tr = xa_air_opt_l_jump_thread_core(blocks0)
    pr = xa_air_opt_prune_unreachable_core(head(tr), blkidx0)
    dr = xa_air_opt_dce_core(nth(0, pr), nth(1, pr))
    if (al_truthy(tail(tr)) or al_truthy(nth(2, pr)) or al_truthy(tail(dr))):
        return xa_air_opt_rebuild_fn(fn, head(dr))
    else:
        return fn

# True for FFI runtime calls that enforce the Tier-1 `sandbox == 2` trap on entry and never mutate TC[sandbox].
def xa_air_opt_l_sbpos_rt_gated_p(rtn):
    return (
        al_equal(rtn, "rt_ffi_find_json_special") or
        (
            al_equal(rtn, "rt_ffi_skip_json_ws") or
            (
                al_equal(rtn, "rt_ffi_span_eq") or
                (
                    al_equal(rtn, "rt_ffi_memeq") or
                    (
                        al_equal(rtn, "rt_ffi_copy_at") or
                        (
                            al_equal(rtn, "rt_ffi_memcpy") or
                            (
                                al_equal(rtn, "rt_ffi_memset") or
                                (
                                    al_equal(rtn, "rt_ffi_read_u8") or
                                    (
                                        al_equal(rtn, "rt_ffi_write_u8") or
                                        (
                                            al_equal(rtn, "rt_ffi_read_i64") or
                                            (
                                                al_equal(rtn, "rt_ffi_read_i64_fx") or
                                                (
                                                    al_equal(rtn, "rt_ffi_write_i64") or
                                                    (
                                                        al_equal(rtn, "rt_ffi_read_i32") or
                                                        (
                                                            al_equal(rtn, "rt_ffi_read_u32") or
                                                            (
                                                                al_equal(rtn, "rt_ffi_write_i32") or
                                                                (
                                                                    al_equal(rtn, "rt_ffi_read_u32_be") or
                                                                    (
                                                                        al_equal(rtn, "rt_ffi_write_u32_be") or
                                                                        (
                                                                            al_equal(rtn, "rt_ffi_read_u64_be") or
                                                                            (
                                                                                al_equal(rtn, "rt_ffi_write_u64_be") or
                                                                                (
                                                                                    al_equal(rtn, "rt_ffi_read_f64") or
                                                                                    (
                                                                                        al_equal(rtn, "rt_ffi_write_f64") or
                                                                                        (
                                                                                            al_equal(rtn, "rt_ffi_read_f32") or
                                                                                            (
                                                                                                al_equal(rtn, "rt_ffi_write_f32") or
                                                                                                (
                                                                                                    al_equal(rtn, "rt_ffi_f64_dot_ptr_u") or
                                                                                                    (
                                                                                                        al_equal(rtn, "rt_ffi_parse_f64_to") or
                                                                                                        (
                                                                                                            al_equal(rtn, "rt_ffi_scan_copy_json_str") or
                                                                                                            (
                                                                                                                al_equal(rtn, "rt_ffi_parse_i64_to") or
                                                                                                                (
                                                                                                                    al_equal(rtn, "rt_ffi_read_leb128_to") or
                                                                                                                    (
                                                                                                                        al_equal(rtn, "rt_ffi_read_zigzag_to") or
                                                                                                                        (
                                                                                                                            al_equal(rtn, "rt_ffi_read_zigzag_array") or
                                                                                                                            (
                                                                                                                                al_equal(rtn, "rt_ffi_write_leb128") or
                                                                                                                                (
                                                                                                                                    al_equal(rtn, "rt_ffi_write_zigzag") or
                                                                                                                                    (
                                                                                                                                        al_equal(rtn, "rt_ffi_write_zigzag_from") or
                                                                                                                                        (
                                                                                                                                            al_equal(rtn, "rt_ffi_write_zigzag_array") or
                                                                                                                                            (al_equal(rtn, "rt_ffi_write_bytes") or al_equal(rtn, "rt_ffi_write_i64_dec"))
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

# True for verified call.rt targets that cannot mutate TC[sandbox] (Tier-1 FFI, read-only scan/string, pure numeric).
def xa_air_opt_l_sbpos_rt_pure_p(rtn):
    return al_or(
        xa_air_opt_l_sbpos_rt_gated_p(rtn),
        lambda: (
            al_equal(rtn, "rt_b_bytes_find_json_special") or
            (
                al_equal(rtn, "rt_b_bytes_skip_json_ws") or
                (
                    al_equal(rtn, "rt_b_bytes_find_byte") or
                    (
                        al_equal(rtn, "rt_b_bytes_find_byte_in") or
                        (
                            al_equal(rtn, "rt_b_bytes_find_html_special") or
                            (
                                al_equal(rtn, "rt_b_bytes_u32_at") or
                                (
                                    al_equal(rtn, "rt_b_string_eq_at") or
                                    (
                                        al_equal(rtn, "rt_b_char_code_at") or
                                        (
                                            al_equal(rtn, "rt_add2") or
                                            (
                                                al_equal(rtn, "rt_sub2") or
                                                (
                                                    al_equal(rtn, "rt_mul2") or
                                                    (
                                                        al_equal(rtn, "rt_add2_fold") or
                                                        (
                                                            al_equal(rtn, "rt_sub2_fold") or
                                                            (
                                                                al_equal(rtn, "rt_mul2_fold") or
                                                                (
                                                                    al_equal(rtn, "rt_b_lt") or
                                                                    (
                                                                        al_equal(rtn, "rt_b_le") or
                                                                        (
                                                                            al_equal(rtn, "rt_b_gt") or
                                                                            (al_equal(rtn, "rt_b_ge") or (al_equal(rtn, "rt_b_eq") or al_equal(rtn, "rt_f64_unbox")))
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

# Allowlist of non-call AIR-L/AIR-H instructions that cannot mutate TC[sandbox] (all stores/calls clear by default).
def xa_air_opt_l_sbpos_safe_op_p(op):
    if (al_len(op) < 3):
        return None
    else:
        c0 = al_at(op, 0)
        c2 = al_at(op, 2)
        if al_num_eq(c0, 104):
            return (
                al_equal(op, "h.const") or
                (
                    al_equal(op, "h.refine") or
                    (al_equal(op, "h.check") or (al_equal(op, "h.is") or al_equal(op, "h.copy")))
                )
            )
        elif (not al_num_eq(c0, 108)):
            return None
        elif al_num_eq(c2, 97):
            return (al_equal(op, "l.add") or (al_equal(op, "l.add.ovf") or al_equal(op, "l.and")))
        elif al_num_eq(c2, 98):
            return (al_equal(op, "l.bits.f64") or (al_equal(op, "l.bitcast") or al_equal(op, "l.bswap")))
        elif al_num_eq(c2, 99):
            return (
                al_equal(op, "l.copy") or
                (
                    al_equal(op, "l.clz") or
                    (
                        al_equal(op, "l.ctz") or
                        (
                            al_equal(op, "l.cvt.f64.f32") or
                            (
                                al_equal(op, "l.cvt.f32.f64") or
                                (al_equal(op, "l.cvt.f64.i64") or al_equal(op, "l.cvt.i64.f64"))
                            )
                        )
                    )
                )
            )
        elif al_num_eq(c2, 101):
            return al_equal(op, "l.eq")
        elif al_num_eq(c2, 102):
            return (
                al_equal(op, "l.fix.word") or
                (
                    al_equal(op, "l.fadd") or
                    (
                        al_equal(op, "l.fsub") or
                        (
                            al_equal(op, "l.fmul") or
                            (
                                al_equal(op, "l.fdiv") or
                                (
                                    al_equal(op, "l.feq") or
                                    (
                                        al_equal(op, "l.flt") or
                                        (
                                            al_equal(op, "l.fle") or
                                            (
                                                al_equal(op, "l.fgt") or
                                                (
                                                    al_equal(op, "l.fge") or
                                                    (
                                                        al_equal(op, "l.fne") or
                                                        (
                                                            al_equal(op, "l.f64.to.i64") or
                                                            (
                                                                al_equal(op, "l.f64.bits") or
                                                                (
                                                                    al_equal(op, "l.fmin") or
                                                                    (
                                                                        al_equal(op, "l.fmax") or
                                                                        (
                                                                            al_equal(op, "l.fcmp") or
                                                                            (al_equal(op, "l.fsqrt") or (al_equal(op, "l.fma") or al_equal(op, "l.fmsub")))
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
        elif al_num_eq(c2, 103):
            return (al_equal(op, "l.gt") or al_equal(op, "l.ge"))
        elif al_num_eq(c2, 105):
            return (al_equal(op, "l.i64.to.ptr") or al_equal(op, "l.i64.to.f64"))
        elif al_num_eq(c2, 108):
            return (
                al_equal(op, "l.load") or
                (
                    al_equal(op, "l.loadx") or
                    (al_equal(op, "l.load.imm") or (al_equal(op, "l.lt") or al_equal(op, "l.le")))
                )
            )
        elif al_num_eq(c2, 109):
            return (al_equal(op, "l.mul") or (al_equal(op, "l.mul.ovf") or al_equal(op, "l.memcpy")))
        elif al_num_eq(c2, 110):
            return (
                al_equal(op, "l.ne") or
                (al_equal(op, "l.neg") or (al_equal(op, "l.not") or al_equal(op, "l.nop")))
            )
        elif al_num_eq(c2, 111):
            return al_equal(op, "l.or")
        elif al_num_eq(c2, 112):
            return (al_equal(op, "l.ptr.to.i64") or al_equal(op, "l.popcnt"))
        elif al_num_eq(c2, 115):
            return (
                al_equal(op, "l.sub") or
                (
                    al_equal(op, "l.sub.ovf") or
                    (
                        al_equal(op, "l.shl") or
                        (
                            al_equal(op, "l.shr") or
                            (
                                al_equal(op, "l.sar") or
                                (
                                    al_equal(op, "l.select") or
                                    (al_equal(op, "l.sext") or (al_equal(op, "l.store") or al_equal(op, "l.storex")))
                                )
                            )
                        )
                    )
                )
            )
        elif al_num_eq(c2, 116):
            return (al_equal(op, "l.tag") or (al_equal(op, "l.tc.load") or al_equal(op, "l.trunc")))
        elif al_num_eq(c2, 117):
            return (
                al_equal(op, "l.untag") or
                (
                    al_equal(op, "l.ult") or
                    (al_equal(op, "l.ule") or (al_equal(op, "l.ugt") or al_equal(op, "l.uge")))
                )
            )
        elif al_num_eq(c2, 118):
            return al_equal(op, "l.val.bits")
        elif al_num_eq(c2, 120):
            return al_equal(op, "l.xor")
        elif al_num_eq(c2, 122):
            return al_equal(op, "l.zext")
        else:
            return None

# True when an instruction is a canonical unindexed `(l.tc.load (type i64) (sym sandbox))` with no special attrs.
def xa_air_opt_l_sbpos_tc_sb_p(op, args, attrs):
    return (
        al_equal(op, "l.tc.load") and
        (
            al_bool((attrs is None)) and
            (
                pairp(args) and
                (
                    pairp(tail(args)) and
                    (
                        al_bool((tail(tail(args)) is None)) and
                        (
                            al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) and
                            (
                                al_equal(str(xa_air_v_op_arg1(head(args))), "i64") and
                                (
                                    al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-sym")) and
                                    al_equal(str(xa_air_v_op_arg1(nth(1, args))), "sandbox")
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Returns the SSA var name when `args` holds one `'var` and one `(imm-i want)` in either order, else nil.
def xa_air_opt_l_sbpos_var_imm(args, want):
    if (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
        a = head(args)
        b = nth(1, args)
        if (al_eq(xa_air_v_op_tag(a), sym("var")) and
            al_eq(xa_air_v_op_tag(b), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(b), want)):
            return xa_air_v_op_arg1(a)
        elif (al_eq(xa_air_v_op_tag(b), sym("var")) and
            al_eq(xa_air_v_op_tag(a), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(a), want)):
            return xa_air_v_op_arg1(b)
        else:
            return None
    else:
        return None

# Returns the SSA var name `v` for `(l.gt v (i 0))` or `(l.lt (i 0) v)`, else nil.
def xa_air_opt_l_sbpos_gt0_var(op, args):
    if (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
        a = head(args)
        b = nth(1, args)
        if (al_equal(op, "l.gt") and
            al_eq(xa_air_v_op_tag(a), sym("var")) and
            al_eq(xa_air_v_op_tag(b), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(b), 0)):
            return xa_air_v_op_arg1(a)
        elif (al_equal(op, "l.lt") and
            al_eq(xa_air_v_op_tag(a), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(a), 0) and
            al_eq(xa_air_v_op_tag(b), sym("var"))):
            return xa_air_v_op_arg1(b)
        else:
            return None
    else:
        return None

# Extracts an SSA var name from `(nth k args)` when the operand is `'var`, else nil. Used to record proven
# non-null pointer slots on return from verified FFI runtime calls.
def xa_air_opt_l_sbpos_nth_var_name(args, k):
    n = xa_list_len(args)
    if (k < n):
        a = nth(k, args)
        if ((not (a is None)) and al_eq(xa_air_v_op_tag(a), sym("var"))):
            return xa_air_v_op_arg1(a)
        else:
            return None
    else:
        return None

# Puts `v` into `m` when `v` is non-nil; returns `m` unchanged otherwise.
def xa_air_opt_l_sbpos_maybe_put(m, v):
    if (v is None):
        return m
    else:
        return map_put(m, v, True)

# Records proven (val.bits p) > 0 on canonical user-space platforms (< 2^63); never populate with weaker !=0 facts pointer arguments guaranteed on normal return from verified FFI runtime calls.
def xa_air_opt_l_sbpos_rt_nz_args(rtn, args, zero_m, nz_m):
    a1 = (nth(1, args) if pairp(tail(args)) else None)
    p1 = (
        xa_air_v_op_arg1(a1)
        if ((not (a1 is None)) and al_eq(xa_air_v_op_tag(a1), sym("var")))
        else None
    )
    if (p1 is None):
        return nz_m
    elif (al_equal(rtn, "rt_ffi_find_json_special") or
        al_equal(rtn, "rt_ffi_skip_json_ws") or
        al_equal(rtn, "rt_ffi_span_eq") or
        al_equal(rtn, "rt_ffi_memset")):
        return map_put(nz_m, p1, True)
    elif al_equal(rtn, "rt_ffi_memcpy"):
        m1 = map_put(nz_m, p1, True)
        a2 = (nth(2, args) if pairp(tail(tail(args))) else None)
        if ((not (a2 is None)) and al_eq(xa_air_v_op_tag(a2), sym("var"))):
            return map_put(m1, xa_air_v_op_arg1(a2), True)
        else:
            return m1
    elif (al_equal(rtn, "rt_ffi_copy_at") or
        al_equal(rtn, "rt_ffi_memeq") or
        al_equal(rtn, "rt_ffi_write_zigzag_from") or
        al_equal(rtn, "rt_ffi_write_zigzag_array")):
        m1 = map_put(nz_m, p1, True)
        a3 = (nth(3, args) if (pairp(tail(tail(args))) and pairp(tail(tail(tail(args))))) else None)
        if ((not (a3 is None)) and al_eq(xa_air_v_op_tag(a3), sym("var"))):
            return map_put(m1, xa_air_v_op_arg1(a3), True)
        else:
            return m1
    elif (al_equal(rtn, "rt_ffi_scan_copy_json_str") or
        al_equal(rtn, "rt_ffi_parse_i64_to") or
        al_equal(rtn, "rt_ffi_parse_f64_to") or
        al_equal(rtn, "rt_ffi_read_leb128_to") or
        al_equal(rtn, "rt_ffi_read_zigzag_to") or
        al_equal(rtn, "rt_ffi_read_zigzag_array")):
        m1 = map_put(nz_m, p1, True)
        return xa_air_opt_l_sbpos_maybe_put(m1, xa_air_opt_l_sbpos_nth_var_name(args, 4))
    elif (al_equal(rtn, "rt_ffi_read_u8") or
        al_equal(rtn, "rt_ffi_write_u8") or
        al_equal(rtn, "rt_ffi_read_i64") or
        al_equal(rtn, "rt_ffi_read_i64_fx") or
        al_equal(rtn, "rt_ffi_write_i64") or
        al_equal(rtn, "rt_ffi_read_i32") or
        al_equal(rtn, "rt_ffi_read_u32") or
        al_equal(rtn, "rt_ffi_write_i32") or
        al_equal(rtn, "rt_ffi_read_u32_be") or
        al_equal(rtn, "rt_ffi_write_u32_be") or
        al_equal(rtn, "rt_ffi_read_u64_be") or
        al_equal(rtn, "rt_ffi_write_u64_be") or
        al_equal(rtn, "rt_ffi_read_f64") or
        al_equal(rtn, "rt_ffi_write_f64") or
        al_equal(rtn, "rt_ffi_read_f32") or
        al_equal(rtn, "rt_ffi_write_f32") or
        al_equal(rtn, "rt_ffi_write_leb128") or
        al_equal(rtn, "rt_ffi_write_zigzag") or
        al_equal(rtn, "rt_ffi_write_bytes") or
        al_equal(rtn, "rt_ffi_write_i64_dec") or
        al_equal(rtn, "rt_ffi_ptr_add")):
        return map_put(nz_m, p1, True)
    else:
        return nz_m

# True when a `call.rt` target is verified to return a tagged fixnum on every normal-return path.
def xa_air_opt_l_sbpos_rt_fix_ret_p(rtn):
    return (
        al_equal(rtn, "rt_ffi_read_u8") or
        (
            al_equal(rtn, "rt_ffi_read_i64_fx") or
            (
                al_equal(rtn, "rt_ffi_read_i32") or
                (
                    al_equal(rtn, "rt_ffi_read_u32") or
                    (
                        al_equal(rtn, "rt_ffi_read_u32_be") or
                        (
                            al_equal(rtn, "rt_ffi_scan_copy_json_str") or
                            (
                                al_equal(rtn, "rt_ffi_parse_i64_to") or
                                (
                                    al_equal(rtn, "rt_ffi_parse_f64_to") or
                                    (
                                        al_equal(rtn, "rt_ffi_read_leb128_to") or
                                        (
                                            al_equal(rtn, "rt_ffi_read_zigzag_to") or
                                            (
                                                al_equal(rtn, "rt_ffi_read_zigzag_array") or
                                                (
                                                    al_equal(rtn, "rt_ffi_write_leb128") or
                                                    (
                                                        al_equal(rtn, "rt_ffi_write_zigzag") or
                                                        (
                                                            al_equal(rtn, "rt_ffi_write_zigzag_from") or
                                                            (
                                                                al_equal(rtn, "rt_ffi_write_zigzag_array") or
                                                                (
                                                                    al_equal(rtn, "rt_ffi_write_bytes") or
                                                                    (
                                                                        al_equal(rtn, "rt_ffi_write_i64_dec") or
                                                                        (al_equal(rtn, "rt_ffi_find_json_special") or al_equal(rtn, "rt_ffi_skip_json_ws"))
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

# True when operand `opnd` is a proven fixnum SSA variable under `fix-v` (raw `'imm-i` immediates are never
# treated as tagged `val` fixnums, preventing any unboxed-immediate confusion on `l.select` or block edges).
def xa_air_opt_l_sbpos_op_is_fix_p(opnd, ptype, fix_v):
    return (al_eq(xa_air_v_op_tag(opnd), sym("var")) and al_bool((xa_air_v_op_arg1(opnd) in fix_v)))

# True for instruction forms that introduce a fresh provably-fix-tagged value: `l.fix.word`, any
# instruction whose refinement facts already carry the "fix" bit, fixnum `h.const` / copy / refine / select,
# or single-dst `call.rt` to a runtime routine proven to always return a tagged fixnum on normal return.
def xa_air_opt_l_sbpos_def_adds_fix_p(op, ins, fix_v):
    if al_equal(op, "l.fix.word"):
        return True
    elif al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "fix")):
        return True
    elif al_equal(op, "h.const"):
        dsts = xa_air_inst_dsts(ins)
        args = xa_air_inst_args(ins)
        return (
            (
                (
                    (
                        (
                            (
                                xa_air_l_fixnum_fits(xa_air_v_op_arg1(head(args)))
                                if al_eq(xa_air_v_op_tag(head(args)), sym("imm-i"))
                                else None
                            )
                            if al_equal(str(xa_air_v_dst_type(head(dsts))), "val")
                            else None
                        )
                        if (tail(args) is None)
                        else None
                    )
                    if pairp(args)
                    else None
                )
                if (tail(dsts) is None)
                else None
            )
            if pairp(dsts)
            else None
        )
    elif (al_equal(op, "h.refine") or al_equal(op, "h.copy") or al_equal(op, "l.copy")):
        args = xa_air_inst_args(ins)
        return (
            pairp(args) and
            (
                al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
                al_bool((xa_air_v_op_arg1(head(args)) in fix_v))
            )
        )
    elif al_equal(op, "l.select"):
        dsts = xa_air_inst_dsts(ins)
        args = xa_air_inst_args(ins)
        return (
            (
                (
                    (
                        (
                            (
                                lambda dty:
                                    (
                                        (
                                            xa_air_opt_l_sbpos_op_is_fix_p(nth(2, args), dty, fix_v)
                                            if al_truthy(xa_air_opt_l_sbpos_op_is_fix_p(nth(1, args), dty, fix_v))
                                            else None
                                        )
                                        if al_equal(str(dty), "val")
                                        else None
                                    )
                            )(xa_air_v_dst_type(head(dsts)))
                            if pairp(tail(tail(args)))
                            else None
                        )
                        if pairp(tail(args))
                        else None
                    )
                    if pairp(args)
                    else None
                )
                if (tail(dsts) is None)
                else None
            )
            if pairp(dsts)
            else None
        )
    elif al_equal(op, "call.rt"):
        args = xa_air_inst_args(ins)
        a0 = (head(args) if pairp(args) else None)
        return (
            (
                xa_air_opt_l_sbpos_rt_fix_ret_p(str(xa_air_v_op_arg1(a0)))
                if al_eq(xa_air_v_op_tag(a0), sym("imm-sym"))
                else None
            )
            if (not (a0 is None))
            else None
        )
    else:
        return None

# Seeds the entry fix-v set from function parameters (block 0's params) that carry the "fix" refinement fact,
# so closed-world guard-elided `i64`/fixnum params participate in the `(l.gt (l.val.bits p) 0)` fold.
def xa_air_opt_l_sbpos_init_fix_v_params(params, acc):
    if (params is None):
        return acc
    else:
        p = head(params)
        return xa_air_opt_l_sbpos_init_fix_v_params(tail(params), (
            map_put(acc, xa_air_v_param_name(p), True)
            if al_truthy(xa_air_v_has_fact_p(xa_air_v_param_facts(p), "fix"))
            else acc
        ))

# Unified in-place `!map` prescan over reachable blocks in RPO order, tracking `has-cand` and `has-sb` (`l.tc.load sandbox`).
# local
# !unique: zero_m: !map, vb_m: !map, a7_m: !map, fix_m: !map, nfix_m: !map, gt0_m: !map
def xa_air_opt_l_sbpos_prescan_u(rpo, blocks: list[Any], insts, i: int, ni: int, has_cand, has_sb, zero_m: dict[Any, Any], vb_m: dict[Any, Any], a7_m: dict[Any, Any], fix_m: dict[Any, Any], nfix_m: dict[Any, Any], gt0_m: dict[Any, Any]):
    if (i < ni):
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        c0 = (al_at(op, 0) if (al_len(op) > 2) else 0)
        c2 = (al_at(op, 2) if (al_len(op) > 2) else 0)
        if (not ((al_num_eq(c0, 104) and al_num_eq(c2, 99)) or
            (al_num_eq(c0, 108) and
                (al_num_eq(c2, 118) or
                    al_num_eq(c2, 97) or
                    al_num_eq(c2, 101) or
                    al_num_eq(c2, 110) or
                    al_num_eq(c2, 103) or
                    al_num_eq(c2, 108) or
                    al_num_eq(c2, 116))))):
            return xa_air_opt_l_sbpos_prescan_u(rpo, blocks, insts, al_wrap((i + 1)), ni, has_cand, has_sb, zero_m, vb_m, a7_m, fix_m, nfix_m, gt0_m)
        else:
            dsts = xa_air_inst_dsts(ins)
            d0 = (xa_air_v_dst_name(head(dsts)) if (pairp(dsts) and (tail(dsts) is None)) else None)
            args = xa_air_inst_args(ins)
            z_hit = (
                al_bool((not (d0 is None))) and
                (
                    al_bool(al_num_eq(c0, 104)) and
                    (
                        al_equal(op, "h.const") and
                        (
                            pairp(args) and
                            (
                                al_bool((tail(args) is None)) and
                                (al_eq(xa_air_v_op_tag(head(args)), sym("imm-i")) and al_equal(xa_air_v_op_arg1(head(args)), 0))
                            )
                        )
                    )
                )
            )
            vb_hit = (
                al_bool((not (d0 is None))) and
                (
                    al_bool(al_num_eq(c2, 118)) and
                    (
                        al_equal(op, "l.val.bits") and
                        (
                            pairp(args) and
                            (al_bool((tail(args) is None)) and al_eq(xa_air_v_op_tag(head(args)), sym("var")))
                        )
                    )
                )
            )
            vb1: dict[Any, Any] = (map_put(vb_m, d0, xa_air_v_op_arg1(head(args))) if al_truthy(vb_hit) else vb_m)  # !unique
            a7v = (
                xa_air_opt_l_sbpos_var_imm(args, 7)
                if ((not (d0 is None)) and al_num_eq(c2, 97) and al_equal(op, "l.and"))
                else None
            )
            a71: dict[Any, Any] = (map_put(a7_m, d0, vb1.get(a7v)) if ((not (a7v is None)) and (a7v in vb1)) else a7_m)  # !unique
            eq0v = (
                xa_air_opt_l_sbpos_var_imm(args, 0)
                if ((not (d0 is None)) and al_num_eq(c2, 101) and al_equal(op, "l.eq"))
                else None
            )
            fix_val = (a71.get(eq0v) if (not (eq0v is None)) else None)
            fix_hit = al_bool((not (fix_val is None)))
            ne0v = (
                xa_air_opt_l_sbpos_var_imm(args, 0)
                if ((not (d0 is None)) and al_num_eq(c2, 110) and al_equal(op, "l.ne"))
                else None
            )
            nfix_val = (a71.get(ne0v) if (not (ne0v is None)) else None)
            nfix_hit = al_bool((not (nfix_val is None)))
            gtv = (
                xa_air_opt_l_sbpos_gt0_var(op, args)
                if ((al_num_eq(c2, 103) or al_num_eq(c2, 108)) and (not (d0 is None)))
                else None
            )
            sb_hit = (xa_air_opt_l_sbpos_tc_sb_p(op, args, xa_air_inst_attrs(ins)) if al_num_eq(c2, 116) else None)
            return xa_air_opt_l_sbpos_prescan_u(rpo, blocks, insts, al_wrap((i + 1)), ni, (
                has_cand
                if al_truthy(has_cand)
                else (
                    sb_hit
                    if al_truthy(sb_hit)
                    else (True if (not (gtv is None)) else (fix_hit if al_truthy(fix_hit) else nfix_hit))
                )
            ), (has_sb if al_truthy(has_sb) else sb_hit), (map_put(zero_m, d0, True) if al_truthy(z_hit) else zero_m), vb1, a71, (map_put(fix_m, d0, fix_val) if al_truthy(fix_hit) else fix_m), (map_put(nfix_m, d0, nfix_val) if al_truthy(nfix_hit) else nfix_m), (map_put(gt0_m, d0, gtv) if (not (gtv is None)) else gt0_m))
    elif (rpo is None):
        return [has_cand, zero_m, vb_m, fix_m, nfix_m, gt0_m, has_sb]
    else:
        nis = xa_air_blk_insts(al_vec_ref(blocks, head(rpo)))
        return xa_air_opt_l_sbpos_prescan_u(tail(rpo), blocks, nis, 0, al_len(nis), has_cand, has_sb, zero_m, vb_m, a7_m, fix_m, nfix_m, gt0_m)

# Prescans all reachable blocks in RPO order using in-place `!map`s so every SSA def is seen before its uses.
def xa_air_opt_l_sbpos_prescan_rpo(rpo, blocks, has_cand, zero_m, vb_m, a7_m, fix_m, nfix_m, gt0_m):
    return xa_air_opt_l_sbpos_prescan_u(rpo, blocks, None, 0, 0, has_cand, None, {}, {}, {}, {}, {}, {})

# Intersects keys of `ks` against `other`, accumulating matching entries into `acc`.
def xa_air_opt_l_sbpos_map_inter_loop(ks, other, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        return xa_air_opt_l_sbpos_map_inter_loop(tail(ks), other, (map_put(acc, k, True) if (k in other) else acc))

# True when every key of the boolean fact map `m1` is in `m2`: one native unsorted merge, no sorted `map-keys`.
def xa_air_opt_l_sbpos_sub_p(m1, m2):
    return (al_eq(m1, m2) or al_bool(al_num_eq(al_len(map_merge(m2, m1)), al_len(m2))))

# Computes the key intersection of two boolean fact maps (every value is `t`): an operand contained in the other is
# the result as is; otherwise the smaller map's keys are scanned.
def xa_air_opt_l_sbpos_map_inter(m1, m2):
    n1 = al_len(m1)
    n2 = al_len(m2)
    if al_eq(m1, m2):
        return m1
    elif (al_num_eq(n1, 0) or al_num_eq(n2, 0)):
        return {}
    elif (n1 <= n2):
        if al_truthy(xa_air_opt_l_sbpos_sub_p(m1, m2)):
            return m1
        else:
            return xa_air_opt_l_sbpos_map_inter_loop(map_keys(m1), m2, {})
    elif al_truthy(xa_air_opt_l_sbpos_sub_p(m2, m1)):
        return m2
    else:
        return xa_air_opt_l_sbpos_map_inter_loop(map_keys(m2), m1, {})

# True when two boolean fact maps contain the exact same key set.
def xa_air_opt_l_sbpos_map_eq_p(m1, m2):
    return (xa_air_opt_l_sbpos_sub_p(m1, m2) if al_num_eq(al_len(m1), al_len(m2)) else None)

# Lattice bottom state: nothing known about TC[sandbox] or positive/fixnum SSA values.
def xa_air_opt_l_sbpos_bot():
    return [None, {}, {}, {}, {}]

# Lattice meet of two dataflow states (`'top` is the identity element).
def xa_air_opt_l_sbpos_meet(s1, s2):
    if (al_eq(s1, sym("top")) or al_eq(s1, s2)):
        return s2
    elif al_eq(s2, sym("top")):
        return s1
    else:
        return [
            (nth(0, s2) if al_truthy(nth(0, s1)) else None),
            xa_air_opt_l_sbpos_map_inter(nth(1, s1), nth(1, s2)),
            xa_air_opt_l_sbpos_map_inter(nth(2, s1), nth(2, s2)),
            xa_air_opt_l_sbpos_map_inter(nth(3, s1), nth(3, s2)),
            xa_air_opt_l_sbpos_map_inter(nth(4, s1), nth(4, s2))
        ]

# Exact structural equality on two concrete dataflow states (for fixpoint convergence).
def xa_air_opt_l_sbpos_state_eq_p(s1, s2):
    if al_eq(s1, s2):
        return True
    elif (al_eq(s1, sym("top")) or al_eq(s2, sym("top"))):
        return None
    else:
        return (
            (
                (
                    (
                        xa_air_opt_l_sbpos_map_eq_p(nth(4, s1), nth(4, s2))
                        if al_truthy(xa_air_opt_l_sbpos_map_eq_p(nth(3, s1), nth(3, s2)))
                        else None
                    )
                    if al_truthy(xa_air_opt_l_sbpos_map_eq_p(nth(2, s1), nth(2, s2)))
                    else None
                )
                if al_truthy(xa_air_opt_l_sbpos_map_eq_p(nth(1, s1), nth(1, s2)))
                else None
            )
            if al_eq(nth(0, s1), nth(0, s2))
            else None
        )

# Transfers `(sb-not2 pos-m pos-v nz-v fix-v)` plus intra-block `sb-loads`/`sb-eq2s` across one block's instructions.
def xa_air_opt_l_sbpos_xfer_insts(insts, i, n, sb, pos_m, pos_v, nz_v, fix_v, sb_loads, sb_eq2s, zero_m):
    if (i >= n):
        return cons([sb, pos_m, pos_v, nz_v, fix_v], sb_eq2s)
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        dsts = xa_air_inst_dsts(ins)
        d0 = (xa_air_v_dst_name(head(dsts)) if (pairp(dsts) and (tail(dsts) is None)) else None)
        args = xa_air_inst_args(ins)
        attrs = xa_air_inst_attrs(ins)
        fix_v_2 = (
            map_put(fix_v, d0, True)
            if ((not (d0 is None)) and al_truthy(xa_air_opt_l_sbpos_def_adds_fix_p(op, ins, fix_v)))
            else fix_v
        )
        if ((not (d0 is None)) and
            al_equal(op, "call.rt") and
            pairp(args) and
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))):
            rtn = str(xa_air_v_op_arg1(head(args)))
            nz1 = xa_air_opt_l_sbpos_rt_nz_args(rtn, args, zero_m, nz_v)
            if al_truthy(xa_air_opt_l_sbpos_rt_gated_p(rtn)):
                return xa_air_opt_l_sbpos_xfer_insts(insts, al_wrap((i + 1)), n, True, pos_m, pos_v, nz1, fix_v_2, sb_loads, sb_eq2s, zero_m)
            elif al_truthy(xa_air_opt_l_sbpos_rt_pure_p(rtn)):
                return xa_air_opt_l_sbpos_xfer_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz1, fix_v_2, sb_loads, sb_eq2s, zero_m)
            else:
                return xa_air_opt_l_sbpos_xfer_insts(insts, al_wrap((i + 1)), n, None, pos_m, pos_v, nz1, fix_v_2, {}, {}, zero_m)
        elif ((not (d0 is None)) and al_truthy(xa_air_opt_l_sbpos_tc_sb_p(op, args, attrs))):
            return xa_air_opt_l_sbpos_xfer_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, map_put(sb_loads, d0, True), sb_eq2s, zero_m)
        elif ((not (d0 is None)) and al_equal(op, "l.eq")):
            sbm = xa_air_opt_l_sbpos_var_imm(args, 2)
            eq1 = (map_put(sb_eq2s, d0, True) if ((not (sbm is None)) and (sbm in sb_loads)) else sb_eq2s)
            return xa_air_opt_l_sbpos_xfer_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, sb_loads, eq1, zero_m)
        elif al_truthy(xa_air_opt_l_sbpos_safe_op_p(op)):
            return xa_air_opt_l_sbpos_xfer_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, sb_loads, sb_eq2s, zero_m)
        else:
            return xa_air_opt_l_sbpos_xfer_insts(insts, al_wrap((i + 1)), n, None, pos_m, pos_v, nz_v, fix_v_2, {}, {}, zero_m)

# Removes all block-parameter names in `params` from `fix-v` (conservative fallback for unmatched/mismatched edges).
def xa_air_opt_l_sbpos_del_params(params, fix_v):
    if (params is None):
        return fix_v
    else:
        pn = xa_air_v_param_name(head(params))
        return xa_air_opt_l_sbpos_del_params(tail(params), (map_del(fix_v, pn) if (pn in fix_v) else fix_v))

# Simultaneously binds `params` from incoming `eargs` against snapshot `old-fix`, setting proven-fix params and
# clearing non-fix params so backedges cannot retain stale loop-header facts from prior fixpoint iterations.
def xa_air_opt_l_sbpos_bind_params_loop(params, eargs, old_fix, cur_fix):
    if (params is None):
        return cur_fix
    else:
        p = head(params)
        pn = xa_air_v_param_name(p)
        pt = xa_air_v_param_type(p)
        ok = al_or(
            xa_air_v_has_fact_p(xa_air_v_param_facts(p), "fix"),
            lambda: xa_air_opt_l_sbpos_op_is_fix_p(head(eargs), pt, old_fix)
        )
        nf = (map_put(cur_fix, pn, True) if al_truthy(ok) else (map_del(cur_fix, pn) if (pn in cur_fix) else cur_fix))
        return xa_air_opt_l_sbpos_bind_params_loop(tail(params), tail(eargs), old_fix, nf)

# Applies incoming edge argument list `eargs` to target block parameters `bparams` on state `st`.
def xa_air_opt_l_sbpos_with_edge_params(st, bparams, eargs):
    if (bparams is None):
        return st
    else:
        old_fx = nth(4, st)
        new_fx = (
            xa_air_opt_l_sbpos_bind_params_loop(bparams, eargs, old_fx, old_fx)
            if al_num_eq(xa_list_len(bparams), xa_list_len(eargs))
            else xa_air_opt_l_sbpos_del_params(bparams, old_fx)
        )
        return [nth(0, st), nth(1, st), nth(2, st), nth(3, st), new_fx]

# Conservatively clears all `bparams` from `st`'s `fix-v` when no matching edge-argument list is available.
def xa_air_opt_l_sbpos_clear_edge_params(st, bparams):
    if (bparams is None):
        return st
    else:
        return [nth(0, st), nth(1, st), nth(2, st), nth(3, st), xa_air_opt_l_sbpos_del_params(bparams, nth(4, st))]

# Refines a `br` predecessor's exit state for its true (`is-true-p=t`) or false arm when `bt != bf`.
def xa_air_opt_l_sbpos_br_arm_state(out_pair, c_op, is_true_p, bt, bf, info):
    st = head(out_pair)
    sb_eq2s = tail(out_pair)
    if ((not al_eq(xa_air_v_op_tag(c_op), sym("var"))) or
        (bt is None) or
        (bf is None) or
        al_num_eq(bt, bf)):
        return st
    else:
        cn = xa_air_v_op_arg1(c_op)
        sb = nth(0, st)
        pos_m = nth(1, st)
        pos_v = nth(2, st)
        nz_v = nth(3, st)
        fix_v = nth(4, st)
        vb_m = nth(2, info)
        fix_m = nth(3, info)
        gt0_m = nth(5, info)
        if (not al_truthy(is_true_p)):
            if (cn in sb_eq2s):
                return [True, pos_m, pos_v, nz_v, fix_v]
            else:
                return st
        else:
            gv = gt0_m.get(cn)
            gp = (None if (gv is None) else vb_m.get(gv))
            pos1 = (pos_m if (gv is None) else map_put(pos_m, gv, True))
            pv1 = (pos_v if (gp is None) else map_put(pos_v, gp, True))
            nz1 = (nz_v if (gp is None) else map_put(nz_v, gp, True))
            fp = fix_m.get(cn)
            fx1 = (fix_v if (fp is None) else map_put(fix_v, fp, True))
            return [sb, pos1, pv1, nz1, fx1]

# Meets all `switch` outgoing arms targeting `dst-b` (with their edge argument lists) into `acc`, returning `(cons acc hit-p)`.
def xa_air_opt_l_sbpos_meet_sw_edges(sargs, st, blkidx, dst_b, bparams, acc, hit_p):
    if (sargs is None):
        return cons(acc, hit_p)
    else:
        a = head(sargs)
        tag = xa_air_v_op_tag(a)
        bref = (a if al_eq(tag, sym("blk-ref")) else (xa_air_v_op_arg2(a) if al_eq(tag, sym("sw-arm")) else None))
        if ((not (bref is None)) and
            al_eq(xa_air_v_op_tag(bref), sym("blk-ref")) and
            al_equal(blkidx.get(xa_air_v_op_arg1(bref)), dst_b)):
            return xa_air_opt_l_sbpos_meet_sw_edges(tail(sargs), st, blkidx, dst_b, bparams, xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_with_edge_params(st, bparams, xa_air_v_op_arg2(bref))), True)
        else:
            return xa_air_opt_l_sbpos_meet_sw_edges(tail(sargs), st, blkidx, dst_b, bparams, acc, hit_p)

# Meets every outgoing CFG edge from one predecessor `term` targeting `dst-b`, refining branch guards before
# binding `bparams` from each edge's argument list (handling multi-edge `br`/`switch` joins soundly).
def xa_air_opt_l_sbpos_meet_pred_edges(out_pair, term, blkidx, info, dst_b, bparams, acc):
    st = head(out_pair)
    top = ("" if (term is None) else str(xa_air_term_op(term)))
    targs = (None if (term is None) else xa_air_term_args(term))
    if (al_equal(top, "jump") and
        pairp(targs) and
        al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")) and
        al_equal(blkidx.get(xa_air_v_op_arg1(head(targs))), dst_b)):
        return xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_with_edge_params(st, bparams, xa_air_v_op_arg2(head(targs))))
    elif (al_equal(top, "br") and pairp(targs) and pairp(tail(targs)) and pairp(tail(tail(targs)))):
        c_op = nth(0, targs)
        bt_op = nth(1, targs)
        bf_op = nth(2, targs)
        bt = (blkidx.get(xa_air_v_op_arg1(bt_op)) if al_eq(xa_air_v_op_tag(bt_op), sym("blk-ref")) else None)
        bf = (blkidx.get(xa_air_v_op_arg1(bf_op)) if al_eq(xa_air_v_op_tag(bf_op), sym("blk-ref")) else None)
        hit_t = al_equal(bt, dst_b)
        hit_f = al_equal(bf, dst_b)
        acc1 = (
            xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_with_edge_params(xa_air_opt_l_sbpos_br_arm_state(out_pair, c_op, True, bt, bf, info), bparams, xa_air_v_op_arg2(bt_op)))
            if al_truthy(hit_t)
            else acc
        )
        acc2 = (
            xa_air_opt_l_sbpos_meet(acc1, xa_air_opt_l_sbpos_with_edge_params(xa_air_opt_l_sbpos_br_arm_state(out_pair, c_op, None, bt, bf, info), bparams, xa_air_v_op_arg2(bf_op)))
            if al_truthy(hit_f)
            else acc1
        )
        if (al_truthy(hit_t) or al_truthy(hit_f)):
            return acc2
        else:
            return xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_clear_edge_params(st, bparams))
    elif (al_equal(top, "switch") and pairp(targs)):
        r = xa_air_opt_l_sbpos_meet_sw_edges(tail(targs), st, blkidx, dst_b, bparams, acc, None)
        if al_truthy(tail(r)):
            return head(r)
        else:
            return xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_clear_edge_params(st, bparams))
    else:
        return xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_clear_edge_params(st, bparams))

# Meets incoming edge states from predecessor list `ps` into accumulator `acc` (`'top` until a visited pred is seen).
def xa_air_opt_l_sbpos_meet_preds(ps, dst_b, bparams, blocks, out_m, blkidx, info, acc):
    if (ps is None):
        return acc
    else:
        p = head(ps)
        op = out_m.get(p)
        if (op is None):
            return xa_air_opt_l_sbpos_meet_preds(tail(ps), dst_b, bparams, blocks, out_m, blkidx, info, acc)
        else:
            return xa_air_opt_l_sbpos_meet_preds(tail(ps), dst_b, bparams, blocks, out_m, blkidx, info, xa_air_opt_l_sbpos_meet_pred_edges(op, xa_air_blk_term(al_vec_ref(blocks, p)), blkidx, info, dst_b, bparams, acc))

# Entry/handler/unreachable fallback: carries the per-fn `init-fix-v` seeded from (facts fix) params so
# immutable parameter facts hold on every reachable block including handlers.
def xa_air_opt_l_sbpos_bot_init(init_fix_v):
    return [None, {}, {}, {}, init_fix_v]

# Fast transfer over one block when `has-sb == nil` and `gt0-m` is empty: only tracks `fix-v` additions (zero map allocs).
# local
def xa_air_opt_l_sbpos_xfer_fix_only(insts, i: int, n: int, fix_v):
    if (i >= n):
        return fix_v
    else:
        ins = al_vec_ref(insts, i)
        dsts = xa_air_inst_dsts(ins)
        d0 = (xa_air_v_dst_name(head(dsts)) if (pairp(dsts) and (tail(dsts) is None)) else None)
        if (d0 is None):
            return xa_air_opt_l_sbpos_xfer_fix_only(insts, al_wrap((i + 1)), n, fix_v)
        else:
            op0 = xa_air_inst_op(ins)
            op = (op0 if stringp(op0) else str(op0))
            return xa_air_opt_l_sbpos_xfer_fix_only(insts, al_wrap((i + 1)), n, (
                map_put(fix_v, d0, True)
                if al_truthy(xa_air_opt_l_sbpos_def_adds_fix_p(op, ins, fix_v))
                else fix_v
            ))

# Fused `!map` (`in-m`) bounded optimistic fixpoint solver (up to `max-iter` RPO sweeps).
# local
# !unique: in_m: !map
def xa_air_opt_l_sbpos_fix_u(iter, max_iter, full_rpo, rpo, blocks, preds, blkidx, info, init_bot, in_m: dict[Any, Any], out_m, chg):
    if (rpo is None):
        if (not al_truthy(chg)):
            return cons(in_m, out_m)
        elif (al_wrap((iter + 1)) >= max_iter):
            return None
        else:
            return xa_air_opt_l_sbpos_fix_u(al_wrap((iter + 1)), max_iter, full_rpo, full_rpo, blocks, preds, blkidx, info, init_bot, in_m, out_m, None)
    else:
        b = head(rpo)
        ps = preds.get(b)
        bparams = (None if al_num_eq(b, 0) else xa_air_blk_params(al_vec_ref(blocks, b)))
        st_in0 = (init_bot if (al_num_eq(b, 0) or al_eq(ps, sym("handler")) or (ps is None)) else (
            lambda m:
                (init_bot if al_eq(m, sym("top")) else m)
        )(xa_air_opt_l_sbpos_meet_preds(ps, b, bparams, blocks, out_m, blkidx, info, sym("top"))))
        st_in = (
            st_in0
            if (bparams is None)
            else [
                nth(0, st_in0),
                nth(1, st_in0),
                nth(2, st_in0),
                nth(3, st_in0),
                xa_air_opt_l_sbpos_init_fix_v_params(bparams, nth(4, st_in0))
            ]
        )
        prev_in = in_m.get(b)
        bchg = (
            al_bool((prev_in is None)) or
            al_bool((not al_truthy(xa_air_opt_l_sbpos_state_eq_p(prev_in, st_in))))
        )
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        fix_only = (al_bool((not al_truthy(nth(6, info)))) and al_bool(al_num_eq(al_len(nth(5, info)), 0)))
        out_pair = (
            (
                (
                    lambda fx1:
                        cons(
                            (
                                st_in
                                if al_eq(fx1, nth(4, st_in))
                                else [None, nth(1, st_in), nth(2, st_in), nth(3, st_in), fx1]
                            ),
                            {}
                        )
                )(xa_air_opt_l_sbpos_xfer_fix_only(insts, 0, al_len(insts), nth(4, st_in)))
                if al_truthy(fix_only)
                else xa_air_opt_l_sbpos_xfer_insts(insts, 0, al_len(insts), nth(0, st_in), nth(1, st_in), nth(2, st_in), nth(3, st_in), nth(4, st_in), {}, {}, nth(1, info))
            )
            if (al_truthy(bchg) or (out_m.get(b) is None))
            else out_m.get(b)
        )
        return xa_air_opt_l_sbpos_fix_u(iter, max_iter, full_rpo, tail(rpo), blocks, preds, blkidx, info, init_bot, (map_put(in_m, b, st_in) if al_truthy(bchg) else in_m), (map_put(out_m, b, out_pair) if al_truthy(bchg) else out_m), (chg if al_truthy(chg) else bchg))

# Bounded optimistic fixpoint solver (up to `max-iter` RPO sweeps); returns `(cons in-m out-m)` or nil.
def xa_air_opt_l_sbpos_fixpoint(iter, max_iter, rpo, blocks, preds, blkidx, info, init_bot, in_m, out_m):
    if (iter >= max_iter):
        return None
    else:
        return xa_air_opt_l_sbpos_fix_u(iter, max_iter, rpo, rpo, blocks, preds, blkidx, info, init_bot, ({} if al_num_eq(al_len(in_m), 0) else xa_air_copy_to_umap(map_keys(in_m), in_m, {})), out_m, None)

# True when `(signed-i64 v) > 0` is guaranteed by `pos-m`, `pos-v`, or `nz-v` + `fix-v`.
def xa_air_opt_l_sbpos_pos_proven_p(v, pos_m, pos_v, nz_v, fix_v, vb_m):
    if (v in pos_m):
        return True
    else:
        p = vb_m.get(v)
        if (p is None):
            return None
        else:
            return (al_bool((p in pos_v)) or (al_bool((p in nz_v)) and al_bool((p in fix_v))))

# Rewrites one block's instructions using the converged entry state, folding proven `sandbox == 2` and `v > 0` tests.
def xa_air_opt_l_sbpos_rw_insts(insts, i, n, sb, pos_m, pos_v, nz_v, fix_v, sb_loads, info, folded_b1, acc, chg):
    if (i >= n):
        return [(xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts), folded_b1, chg]
    else:
        ins = al_vec_ref(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        dsts = xa_air_inst_dsts(ins)
        d0 = (xa_air_v_dst_name(head(dsts)) if (pairp(dsts) and (tail(dsts) is None)) else None)
        args = xa_air_inst_args(ins)
        attrs = xa_air_inst_attrs(ins)
        zero_m = nth(1, info)
        vb_m = nth(2, info)
        fix_v_2 = (
            map_put(fix_v, d0, True)
            if ((not (d0 is None)) and al_truthy(xa_air_opt_l_sbpos_def_adds_fix_p(op, ins, fix_v)))
            else fix_v
        )
        if ((not (d0 is None)) and
            al_truthy(sb) and
            al_equal(op, "l.eq") and
            al_truthy((
                lambda sbm:
                    (al_bool((not (sbm is None))) and al_bool((sbm in sb_loads)))
            )(xa_air_opt_l_sbpos_var_imm(args, 2)))):
            acc0 = (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None))
            nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, None)
            return xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, sb_loads, info, map_put(folded_b1, d0, sym("false")), cons(nins, acc0), True)
        elif ((not (d0 is None)) and
            al_truthy((
                lambda gv:
                    (
                        xa_air_opt_l_sbpos_pos_proven_p(gv, pos_m, pos_v, nz_v, fix_v_2, vb_m)
                        if (not (gv is None))
                        else None
                    )
            )(xa_air_opt_l_sbpos_gt0_var(op, args)))):
            acc0 = (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None))
            nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, True)
            return xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, sb_loads, info, map_put(folded_b1, d0, sym("true")), cons(nins, acc0), True)
        elif ((not (d0 is None)) and
            al_truthy((
                lambda fix_m:
                    (lambda fv: (al_bool((not (fv is None))) and al_bool((fv in fix_v_2))))(fix_m.get(d0))
            )(nth(3, info)))):
            acc0 = (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None))
            nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, True)
            return xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, sb_loads, info, map_put(folded_b1, d0, sym("true")), cons(nins, acc0), True)
        elif ((not (d0 is None)) and
            al_truthy((
                lambda nfix_m:
                    (lambda nfv: (al_bool((not (nfv is None))) and al_bool((nfv in fix_v_2))))(nfix_m.get(d0))
            )(nth(4, info)))):
            acc0 = (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None))
            nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, None)
            return xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, sb_loads, info, map_put(folded_b1, d0, sym("false")), cons(nins, acc0), True)
        elif ((not (d0 is None)) and
            al_equal(op, "call.rt") and
            pairp(args) and
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))):
            rtn = str(xa_air_v_op_arg1(head(args)))
            nz1 = xa_air_opt_l_sbpos_rt_nz_args(rtn, args, zero_m, nz_v)
            sb1 = (True if al_truthy(xa_air_opt_l_sbpos_rt_gated_p(rtn)) else (sb if al_truthy(xa_air_opt_l_sbpos_rt_pure_p(rtn)) else None))
            sl1 = (sb_loads if al_truthy(xa_air_opt_l_sbpos_rt_pure_p(rtn)) else {})
            return xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, sb1, pos_m, pos_v, nz1, fix_v_2, sl1, info, folded_b1, (cons(ins, acc) if al_truthy(chg) else acc), chg)
        elif ((not (d0 is None)) and al_truthy(xa_air_opt_l_sbpos_tc_sb_p(op, args, attrs))):
            return xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, map_put(sb_loads, d0, True), info, folded_b1, (cons(ins, acc) if al_truthy(chg) else acc), chg)
        elif al_truthy(xa_air_opt_l_sbpos_safe_op_p(op)):
            return xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, sb_loads, info, folded_b1, (cons(ins, acc) if al_truthy(chg) else acc), chg)
        else:
            return xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, None, pos_m, pos_v, nz_v, fix_v_2, {}, info, folded_b1, (cons(ins, acc) if al_truthy(chg) else acc), chg)

# Rewrites all reachable blocks in RPO order using the converged dataflow states and folds `br` on folded b1s.
def xa_air_opt_l_sbpos_rw_rpo(rpo, blocks, in_m, info, folded_b1, blks_m):
    if (rpo is None):
        return blks_m
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        st = in_m.get(b)
        insts = xa_air_blk_insts(blk)
        rr = xa_air_opt_l_sbpos_rw_insts(insts, 0, al_len(insts), nth(0, st), nth(1, st), nth(2, st), nth(3, st), nth(4, st), {}, info, folded_b1, None, None)
        ninsts = nth(0, rr)
        fb1 = nth(1, rr)
        ichg = nth(2, rr)
        term = xa_air_blk_term(blk)
        nterm = (term if al_num_eq(al_len(fb1), 0) else xa_air_opt_cfold_term(term, fb1))
        tchg = al_bool((not al_eq(nterm, term)))
        bm1 = (
            map_put(blks_m, b, xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                ninsts,
                nterm,
                xa_air_blk_attrs(blk)
            ))
            if (al_truthy(ichg) or al_truthy(tchg))
            else blks_m
        )
        return xa_air_opt_l_sbpos_rw_rpo(tail(rpo), blocks, in_m, info, fb1, bm1)

# Builds a block-name -> block-index map across `blocks[i..n)`.
def xa_air_opt_l_build_blkidx(blocks, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_opt_l_build_blkidx(blocks, al_wrap((i + 1)), n, map_put(acc, xa_air_blk_name(al_vec_ref(blocks, i)), i))

# Copies `blocks[0..nb)` into a list with `extra` appended.
def xa_air_opt_l_append_blks(blocks, i, nb, extra, acc):
    if (i >= nb):
        return xa_air_list_to_vec(xa_append_fast(reverse(acc), extra))
    else:
        return xa_air_opt_l_append_blks(blocks, al_wrap((i + 1)), nb, extra, cons(al_vec_ref(blocks, i), acc))

# True when operand list `ops` references SSA name `v1` or `v2` (strictly tail-recursive worklist).
def xa_air_opt_l_sbpos_ops_use2_p(ops, v1, v2):
    if (ops is None):
        return None
    else:
        o = head(ops)
        tg = xa_air_v_op_tag(o)
        if (al_eq(tg, sym("var")) and
            al_truthy((lambda nm: (al_equal(nm, v1) or al_equal(nm, v2)))(xa_air_v_op_arg1(o)))):
            return True
        elif al_eq(tg, sym("blk-ref")):
            return xa_air_opt_l_sbpos_ops_use2_p(xa_append_fast(xa_air_v_op_arg2(o), tail(ops)), v1, v2)
        elif al_eq(tg, sym("sw-arm")):
            return xa_air_opt_l_sbpos_ops_use2_p(cons(xa_air_v_op_arg2(o), tail(ops)), v1, v2)
        else:
            return xa_air_opt_l_sbpos_ops_use2_p(tail(ops), v1, v2)

# True when any instruction in `insts[i..n)` references SSA name `v1` or `v2`.
# local
def xa_air_opt_l_sbpos_insts_use2_p(insts, i, n, v1, v2):
    if (i >= n):
        return None
    elif al_truthy(xa_air_opt_l_sbpos_ops_use2_p(xa_air_inst_args(al_vec_ref(insts, i)), v1, v2)):
        return True
    else:
        return xa_air_opt_l_sbpos_insts_use2_p(insts, al_wrap((i + 1)), n, v1, v2)

# True when any name in `(name ...)` entry list `es` starts with `pfx` or equals `v1` or `v2` (allocation-free prefix
# test: this scan runs over every SSA definition once per sandbox-peeling candidate header).
# local
def xa_air_opt_l_sbpos_entries_hit_p(es, pfx, pn, v1, v2):
    if (es is None):
        return None
    else:
        nm = head(head(es))
        if (al_equal(nm, v1) or
            al_equal(nm, v2) or
            (stringp(nm) and (al_len(nm) >= pn) and al_truthy(string_eq_at(nm, 0, pfx)))):
            return True
        else:
            return xa_air_opt_l_sbpos_entries_hit_p(tail(es), pfx, pn, v1, v2)

# True when any instruction in `insts[i..n)` defines a name hitting `pfx`/`v1`/`v2`.
# local
def xa_air_opt_l_sbpos_insts_def_hit_p(insts, i, n, pfx, pn, v1, v2):
    if (i >= n):
        return None
    elif al_truthy(xa_air_opt_l_sbpos_entries_hit_p(xa_air_inst_dsts(al_vec_ref(insts, i)), pfx, pn, v1, v2)):
        return True
    else:
        return xa_air_opt_l_sbpos_insts_def_hit_p(insts, al_wrap((i + 1)), n, pfx, pn, v1, v2)

# True when any block in `blocks[i..nb)` defines an SSA param/dst colliding with `pfx`/`v1`/`v2`.
def xa_air_opt_l_sbpos_ssa_clash_p(blocks, i, nb, pfx, pn, v1, v2):
    if (i >= nb):
        return None
    else:
        blk = al_vec_ref(blocks, i)
        insts = xa_air_blk_insts(blk)
        if (al_truthy(xa_air_opt_l_sbpos_entries_hit_p(xa_air_blk_params(blk), pfx, pn, v1, v2)) or
            al_truthy(xa_air_opt_l_sbpos_insts_def_hit_p(insts, 0, al_len(insts), pfx, pn, v1, v2))):
            return True
        else:
            return xa_air_opt_l_sbpos_ssa_clash_p(blocks, al_wrap((i + 1)), nb, pfx, pn, v1, v2)

# True when any block other than `skip-b` references `v1` or `v2`.
def xa_air_opt_l_sbpos_used_other_p(blocks, i, nb, skip_b, v1, v2):
    if (i >= nb):
        return None
    elif al_num_eq(i, skip_b):
        return xa_air_opt_l_sbpos_used_other_p(blocks, al_wrap((i + 1)), nb, skip_b, v1, v2)
    else:
        blk = al_vec_ref(blocks, i)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        if (al_truthy(xa_air_opt_l_sbpos_insts_use2_p(insts, 0, al_len(insts), v1, v2)) or
            ((not (term is None)) and
                al_truthy(xa_air_opt_l_sbpos_ops_use2_p(xa_air_term_args(term), v1, v2)))):
            return True
        else:
            return xa_air_opt_l_sbpos_used_other_p(blocks, al_wrap((i + 1)), nb, skip_b, v1, v2)

# Scans `insts[i..n)` skipping pure ops (`xa-air-opt-l-sbpos-safe-op-p`) for a leading sandbox-gated `call.rt`.
# local
def xa_air_opt_l_sbpos_lead_gated_call_p(insts, i, n):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        if ((al_equal(op, "call.rt") or al_equal(op, "tailcall.rt")) and
            pairp(args) and
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))):
            return xa_air_opt_l_sbpos_rt_gated_p(str(xa_air_v_op_arg1(head(args))))
        elif al_truthy(xa_air_opt_l_sbpos_safe_op_p(op)):
            return xa_air_opt_l_sbpos_lead_gated_call_p(insts, al_wrap((i + 1)), n)
        else:
            return None

# True when block `lt-idx` unconditionally raises a Tier-1 sandbox capability trap when `sandbox == 2`.
def xa_air_opt_l_sbpos_is_sbtrap_blk_p(blocks, lt_idx):
    if (lt_idx is None):
        return None
    else:
        blk = al_vec_ref(blocks, lt_idx)
        insts = xa_air_blk_insts(blk)
        n = al_len(insts)
        term = xa_air_blk_term(blk)
        if (al_num_eq(n, 0) and
            (not (term is None)) and
            al_equal(str(xa_air_term_op(term)), "trap") and
            pairp(xa_air_term_args(term)) and
            al_eq(xa_air_v_op_tag(head(xa_air_term_args(term))), sym("imm-sym")) and
            al_equal(str(xa_air_v_op_arg1(head(xa_air_term_args(term)))), "cap")):
            return True
        elif (n >= 1):
            return xa_air_opt_l_sbpos_lead_gated_call_p(insts, 0, n)
        else:
            return None

# Inspects all incoming edges from `ps` into `dst-b`: returns `(cons has-t has-nil)` if every edge is `jump`/`br`
# with computed exit state, else `nil`.
def xa_air_opt_l_sbpos_pred_sb_mix(ps, dst_b, blocks, out_m, blkidx, info, has_t, has_nil):
    if (ps is None):
        if (al_truthy(has_t) and al_truthy(has_nil)):
            return cons(has_t, has_nil)
        else:
            return None
    else:
        p = head(ps)
        op = out_m.get(p)
        term = xa_air_blk_term(al_vec_ref(blocks, p))
        top = ("" if (term is None) else str(xa_air_term_op(term)))
        targs = (None if (term is None) else xa_air_term_args(term))
        if (op is None):
            return None
        elif (al_equal(top, "jump") and
            pairp(targs) and
            al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")) and
            al_equal(blkidx.get(xa_air_v_op_arg1(head(targs))), dst_b)):
            sb = nth(0, head(op))
            return xa_air_opt_l_sbpos_pred_sb_mix(tail(ps), dst_b, blocks, out_m, blkidx, info, (has_t if al_truthy(has_t) else sb), (has_nil if al_truthy(has_nil) else al_bool((not al_truthy(sb)))))
        elif (al_equal(top, "br") and pairp(targs) and pairp(tail(targs)) and pairp(tail(tail(targs)))):
            c_op = nth(0, targs)
            bt = (
                blkidx.get(xa_air_v_op_arg1(nth(1, targs)))
                if al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref"))
                else None
            )
            bf = (
                blkidx.get(xa_air_v_op_arg1(nth(2, targs)))
                if al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref"))
                else None
            )
            ht = al_equal(bt, dst_b)
            hf = al_equal(bf, dst_b)
            sbt = (
                nth(0, xa_air_opt_l_sbpos_br_arm_state(op, c_op, True, bt, bf, info))
                if al_truthy(ht)
                else None
            )
            sbf = (
                nth(0, xa_air_opt_l_sbpos_br_arm_state(op, c_op, None, bt, bf, info))
                if al_truthy(hf)
                else None
            )
            if (not (al_truthy(ht) or al_truthy(hf))):
                return None
            else:
                return xa_air_opt_l_sbpos_pred_sb_mix(tail(ps), dst_b, blocks, out_m, blkidx, info, (
                    has_t
                    if al_truthy(has_t)
                    else al_or((sbt if al_truthy(ht) else None), lambda: (sbf if al_truthy(hf) else None))
                ), (
                    has_nil
                    if al_truthy(has_nil)
                    else al_or(
                        (al_bool((not al_truthy(sbt))) if al_truthy(ht) else None),
                        lambda: (al_bool((not al_truthy(sbf))) if al_truthy(hf) else None)
                    )
                ))
        else:
            return None

# Builds fresh pre-check block params and forwarding var args mirroring `bparams`.
def xa_air_opt_l_sbpos_mk_pre_params(bparams, pfx, k, pacc, aacc):
    if (bparams is None):
        return cons(reverse(pacc), reverse(aacc))
    else:
        p = head(bparams)
        qnm = (pfx + str(k))
        pt = xa_air_v_param_type(p)
        pf = xa_air_v_param_facts(p)
        qp = ([qnm, pt] if (pf is None) else [qnm, pt, pf])
        return xa_air_opt_l_sbpos_mk_pre_params(tail(bparams), pfx, al_wrap((k + 1)), cons(qp, pacc), cons([sym("var"), qnm], aacc))

# Redirects `sb == nil` edges targeting `dst-b` inside predecessor `p` to `pre-name`.
def xa_air_opt_l_sbpos_redir_preds(ps, dst_b, pre_name, blocks, out_m, blkidx, info, blks_m):
    if (ps is None):
        return blks_m
    else:
        p = head(ps)
        blk = (lambda m: (al_vec_ref(blocks, p) if (m is None) else m))(blks_m.get(p))
        op = out_m.get(p)
        term = xa_air_blk_term(blk)
        top = str(xa_air_term_op(term))
        targs = xa_air_term_args(term)
        nterm = ((
            term
            if (al_truthy(nth(0, head(op))) or
                (not (pairp(targs) and
                    al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")) and
                    al_equal(blkidx.get(xa_air_v_op_arg1(head(targs))), dst_b))))
            else xa_air_mk_term(
                "jump",
                [[sym("blk-ref"), pre_name, xa_air_v_op_arg2(head(targs))]],
                xa_air_term_src(term),
                xa_air_term_attrs(term)
            )
        ) if al_equal(top, "jump") else ((
            lambda c_op:
                (
                    lambda bt_op:
                        (
                            lambda bf_op:
                                (
                                    lambda bt:
                                        (
                                            lambda bf:
                                                (
                                                    lambda rt:
                                                        (
                                                            lambda rf:
                                                                (
                                                                    xa_air_mk_term(
                                                                        "br",
                                                                        [
                                                                            c_op,
                                                                            ([sym("blk-ref"), pre_name, xa_air_v_op_arg2(bt_op)] if al_truthy(rt) else bt_op),
                                                                            ([sym("blk-ref"), pre_name, xa_air_v_op_arg2(bf_op)] if al_truthy(rf) else bf_op)
                                                                        ],
                                                                        xa_air_term_src(term),
                                                                        xa_air_term_attrs(term)
                                                                    )
                                                                    if (al_truthy(rt) or al_truthy(rf))
                                                                    else term
                                                                )
                                                        )((
                                                                al_equal(bf, dst_b) and
                                                                al_bool((not al_truthy(nth(0, xa_air_opt_l_sbpos_br_arm_state(op, c_op, None, bt, bf, info)))))
                                                            ))
                                                )((
                                                        al_equal(bt, dst_b) and
                                                        al_bool((not al_truthy(nth(0, xa_air_opt_l_sbpos_br_arm_state(op, c_op, True, bt, bf, info)))))
                                                    ))
                                        )(blkidx.get(xa_air_v_op_arg1(bf_op)))
                                )(blkidx.get(xa_air_v_op_arg1(bt_op)))
                        )(nth(2, targs))
                )(nth(1, targs))
        )(nth(0, targs)) if al_equal(top, "br") else term))
        return xa_air_opt_l_sbpos_redir_preds(tail(ps), dst_b, pre_name, blocks, out_m, blkidx, info, (
            blks_m
            if al_eq(nterm, term)
            else map_put(blks_m, p, xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                xa_air_blk_insts(blk),
                nterm,
                xa_air_blk_attrs(blk)
            ))
        ))

# Finds the first loop-header sandbox-check block with mixed `sb == nil` (entry) and `sb == t` (back-edge)
# predecessors and peels a pre-check block on entry edges so back-edges skip `tc.load sandbox` (W12C).
# local
def xa_air_opt_l_sbpos_try_split_loop(rpo, blocks, preds, in_m, out_m, blkidx, info, nb):
    if (rpo is None):
        return None
    else:
        b = head(rpo)
        st = in_m.get(b)
        ps = preds.get(b)
        if (al_num_eq(b, 0) or
            (st is None) or
            al_truthy(nth(0, st)) or
            al_eq(ps, sym("handler")) or
            (not pairp(ps)) or
            (not pairp(tail(ps)))):
            return xa_air_opt_l_sbpos_try_split_loop(tail(rpo), blocks, preds, in_m, out_m, blkidx, info, nb)
        else:
            blk = al_vec_ref(blocks, b)
            bn = xa_air_blk_name(blk)
            insts = xa_air_blk_insts(blk)
            term = xa_air_blk_term(blk)
            pre_name = ("__sbpre_" + str(nb))
            trp_name = ("__sbtrp_" + str(nb))
            ppfx = ("__sbp_" + str(nb) + "_")
            v_sb2 = ("__sbv_" + str(nb))
            v_eq2 = ("__sbe_" + str(nb))
            if ((not al_num_eq(al_len(insts), 2)) or
                (term is None) or
                (not al_equal(str(xa_air_term_op(term)), "br")) or
                (pre_name in blkidx) or
                (trp_name in blkidx)):
                return xa_air_opt_l_sbpos_try_split_loop(tail(rpo), blocks, preds, in_m, out_m, blkidx, info, nb)
            else:
                i0 = insts[0]
                i1 = insts[1]
                d0s = xa_air_inst_dsts(i0)
                d1s = xa_air_inst_dsts(i1)
                vsb = (xa_air_v_dst_name(head(d0s)) if (pairp(d0s) and (tail(d0s) is None)) else None)
                veq = (xa_air_v_dst_name(head(d1s)) if (pairp(d1s) and (tail(d1s) is None)) else None)
                targs = xa_air_term_args(term)
                c_op = nth(0, targs)
                bt_op = nth(1, targs)
                bf_op = nth(2, targs)
                if ((not (vsb is None)) and
                    (not (veq is None)) and
                    al_truthy(xa_air_opt_l_sbpos_tc_sb_p(str(xa_air_inst_op(i0)), xa_air_inst_args(i0), xa_air_inst_attrs(i0))) and
                    al_equal(str(xa_air_inst_op(i1)), "l.eq") and
                    al_equal(xa_air_opt_l_sbpos_var_imm(xa_air_inst_args(i1), 2), vsb) and
                    al_eq(xa_air_v_op_tag(c_op), sym("var")) and
                    al_equal(xa_air_v_op_arg1(c_op), veq) and
                    al_eq(xa_air_v_op_tag(bt_op), sym("blk-ref")) and
                    al_eq(xa_air_v_op_tag(bf_op), sym("blk-ref")) and
                    (not al_equal(xa_air_v_op_arg1(bt_op), bn)) and
                    (not al_equal(xa_air_v_op_arg1(bf_op), bn)) and
                    (not al_equal(xa_air_v_op_arg1(bt_op), xa_air_v_op_arg1(bf_op))) and
                    al_truthy(xa_air_opt_l_sbpos_is_sbtrap_blk_p(blocks, blkidx.get(xa_air_v_op_arg1(bt_op)))) and
                    (not al_truthy(xa_air_opt_l_sbpos_ops_use2_p(xa_air_v_op_arg2(bt_op), vsb, veq))) and
                    (not al_truthy(xa_air_opt_l_sbpos_ops_use2_p(xa_air_v_op_arg2(bf_op), vsb, veq))) and
                    (not al_truthy(xa_air_opt_l_sbpos_used_other_p(blocks, 0, nb, b, vsb, veq))) and
                    (not (xa_air_opt_l_sbpos_pred_sb_mix(ps, b, blocks, out_m, blkidx, info, None, None) is None)) and
                    (not al_truthy(xa_air_opt_l_sbpos_ssa_clash_p(blocks, 0, nb, ppfx, al_len(ppfx), v_sb2, v_eq2)))):
                    pp = xa_air_opt_l_sbpos_mk_pre_params(xa_air_blk_params(blk), ppfx, 0, None, None)
                    pi0 = xa_air_mk_inst(
                        [[v_sb2, "i64"]],
                        "l.tc.load",
                        [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]],
                        None,
                        None,
                        None
                    )
                    pi1 = xa_air_mk_inst([[v_eq2, "b1"]], "l.eq", [[sym("var"), v_sb2], [sym("imm-i"), 2]], None, None, None)
                    pterm = xa_air_mk_term(
                        "br",
                        [[sym("var"), v_eq2], [sym("blk-ref"), trp_name, None], [sym("blk-ref"), bn, tail(pp)]],
                        None,
                        None
                    )
                    b_pre = xa_air_mk_blk(nb, pre_name, head(pp), xa_air_list_to_vec([pi0, pi1]), pterm, None)
                    b_trp = xa_air_mk_blk(
                        al_wrap((nb + 1)),
                        trp_name,
                        None,
                        xa_air_list_to_vec(None),
                        xa_air_mk_term("trap", [[sym("imm-sym"), "cap"]], None, None),
                        ["cold"]
                    )
                    b_new = xa_air_mk_blk(
                        xa_air_blk_id(blk),
                        bn,
                        xa_air_blk_params(blk),
                        xa_air_list_to_vec(None),
                        xa_air_mk_term("jump", [bf_op], xa_air_term_src(term), xa_air_term_attrs(term)),
                        xa_air_blk_attrs(blk)
                    )
                    bm0 = xa_air_opt_l_sbpos_redir_preds(ps, b, pre_name, blocks, out_m, blkidx, info, map_put({}, b, b_new))
                    merged = xa_air_opt_h_merge_blks(blocks, 0, nb, bm0, None)
                    return xa_air_opt_l_append_blks(merged, 0, nb, [b_pre, b_trp], None)
                else:
                    return xa_air_opt_l_sbpos_try_split_loop(tail(rpo), blocks, preds, in_m, out_m, blkidx, info, nb)

# Forward dataflow pass folding dominated `sandbox == 2` and `wp > 0` guards to compile-time b1 constants,
# plus W12C loop-header sandbox pre-check peeling when entry has `sb=nil` and back-edges prove `sb=t`.
def xa_air_opt_l_sb_pos_core(blocks, blkidx, rr_opt, has_hnd, has_hcase):
    nb = al_len(blocks)
    if ((nb <= 1) or al_truthy(has_hcase)):
        return cons(blocks, None)
    else:
        rr = (xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd) if (rr_opt is None) else rr_opt)
        rpo = head(rr)
        info = xa_air_opt_l_sbpos_prescan_rpo(rpo, blocks, None, {}, {}, {}, {}, {}, {})
        if (not al_truthy(nth(0, info))):
            return cons(blocks, None)
        else:
            preds = xa_air_opt_gvn_preds_opt(rpo, blocks, blkidx, {}, (has_hnd if al_truthy(has_hnd) else has_hcase))
            if (preds is None):
                return cons(blocks, None)
            else:
                init_fix_v = xa_air_opt_l_sbpos_init_fix_v_params(xa_air_blk_params(blocks[0]), {})
                init_bot = xa_air_opt_l_sbpos_bot_init(init_fix_v)
                fxp = xa_air_opt_l_sbpos_fixpoint(0, 12, rpo, blocks, preds, blkidx, info, init_bot, {}, {})
                if (fxp is None):
                    return cons(blocks, None)
                else:
                    in_m = head(fxp)
                    out_m = tail(fxp)
                    blks_m = xa_air_opt_l_sbpos_rw_rpo(rpo, blocks, in_m, info, {}, {})
                    if (al_len(blks_m) > 0):
                        return cons(xa_air_opt_h_merge_blks(blocks, 0, nb, blks_m, None), True)
                    elif (not al_truthy(nth(6, info))):
                        return cons(blocks, None)
                    else:
                        cands = xa_air_opt_l_sbpos_split_cands(rpo, blocks, preds, in_m, out_m, blkidx, info, None)
                        s1 = (
                            None
                            if (cands is None)
                            else xa_air_opt_l_sbpos_try_split_loop(cands, blocks, preds, in_m, out_m, blkidx, info, nb)
                        )
                        sblks = (
                            s1
                            if (al_truthy(s1) or (cands is None))
                            else xa_air_opt_l_sbpos_try_split_hdr(cands, blocks, preds, in_m, out_m, blkidx, info, nb)
                        )
                        if (sblks is None):
                            return cons(blocks, None)
                        else:
                            return cons(sblks, True)

# Find 0-based parameter slot index of `pname` in `bparams`, or -1 if absent.
# local
def xa_air_opt_l_sc_param_pos(bparams, pname, j):
    if (bparams is None):
        return -1
    elif al_equal(xa_air_v_param_name(head(bparams)), pname):
        return j
    else:
        return xa_air_opt_l_sc_param_pos(tail(bparams), pname, al_wrap((j + 1)))

# Push every incoming `'var` argument at slot `j` across `edges` onto `(wl . m)` when not yet visited.
# local
def xa_air_opt_l_sc_push_edges(edges, j, wl, m):
    if (edges is None):
        return cons(wl, m)
    else:
        ea = head(edges)
        arg = (nth(j, ea) if (j < xa_list_len(ea)) else None)
        if ((not (arg is None)) and al_eq(xa_air_v_op_tag(arg), sym("var"))):
            an = xa_air_v_op_arg1(arg)
            if (an in m):
                return xa_air_opt_l_sc_push_edges(tail(edges), j, wl, m)
            else:
                return xa_air_opt_l_sc_push_edges(tail(edges), j, cons(an, wl), map_put(m, an, True))
        else:
            return xa_air_opt_l_sc_push_edges(tail(edges), j, wl, m)

# Full O(V+E) backward worklist closure from mutating base vars across both `h.refine` origins and CFG block-param
# edges (`in-edges-m`), guaranteeing no single or composed substitution can feed an immutable value to `l.store.wb`,
# `l.memcpy`, or `l.memset`.
# local
def xa_air_opt_l_sc_mut_wl(wl, m, valtbl, orig_blocks, in_edges_m):
    if (wl is None):
        return m
    else:
        vn = head(wl)
        rest = tail(wl)
        ri = xa_air_v_refine_info(vn, valtbl, orig_blocks)
        p1 = (
            cons(cons(head(ri), rest), map_put(m, head(ri), True))
            if ((not (ri is None)) and (not (head(ri) is None)) and (not (head(ri) in m)))
            else cons(rest, m)
        )
        ve = valtbl.get(vn)
        if ((not (ve is None)) and al_equal(str(nth(5, ve)), "param")):
            b = nth(3, ve)
            edges = in_edges_m.get(b)
            j = (
                -1
                if (edges is None)
                else xa_air_opt_l_sc_param_pos(xa_air_blk_params(al_vec_ref(orig_blocks, b)), vn, 0)
            )
            p2 = (xa_air_opt_l_sc_push_edges(edges, j, head(p1), tail(p1)) if (j >= 0) else p1)
            return xa_air_opt_l_sc_mut_wl(head(p2), tail(p2), valtbl, orig_blocks, in_edges_m)
        else:
            return xa_air_opt_l_sc_mut_wl(head(p1), tail(p1), valtbl, orig_blocks, in_edges_m)

# Collect direct `'var` base operands of `l.store.wb`/`l.memcpy`/`l.memset` in instructions `[i, ni)` onto `(wl . m)`.
# local
def xa_air_opt_l_sc_seed_insts(insts, i, ni, wl, m):
    if (i >= ni):
        return cons(wl, m)
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        base = (nth(1, xa_air_v_mem_operands(args)) if al_equal(op, "l.store.wb") else ((head(args) if pairp(args) else None) if (al_equal(op, "l.memcpy") or al_equal(op, "l.memset")) else None))
        if ((not (base is None)) and al_eq(xa_air_v_op_tag(base), sym("var"))):
            bn = xa_air_v_op_arg1(base)
            if (bn in m):
                return xa_air_opt_l_sc_seed_insts(insts, al_wrap((i + 1)), ni, wl, m)
            else:
                return xa_air_opt_l_sc_seed_insts(insts, al_wrap((i + 1)), ni, cons(bn, wl), map_put(m, bn, True))
        else:
            return xa_air_opt_l_sc_seed_insts(insts, al_wrap((i + 1)), ni, wl, m)

# Scan all blocks `[b, nb)` once to collect initial mutating base seeds.
# local
def xa_air_opt_l_sc_seed_blks(blocks, b, nb, wl, m):
    if (b >= nb):
        return cons(wl, m)
    else:
        is_ = xa_air_blk_insts(al_vec_ref(blocks, b))
        p = xa_air_opt_l_sc_seed_insts(is_, 0, al_len(is_), wl, m)
        return xa_air_opt_l_sc_seed_blks(blocks, al_wrap((b + 1)), nb, head(p), tail(p))

# Compute once per function the backward closure of all SSA vars that can reach `l.store.wb`/`l.memcpy`/`l.memset`.
def xa_air_opt_l_sc_build_mut_set(orig_blocks, in_edges_m, valtbl):
    seeds = xa_air_opt_l_sc_seed_blks(orig_blocks, 0, al_len(orig_blocks), None, {})
    if (head(seeds) is None):
        return tail(seeds)
    else:
        return xa_air_opt_l_sc_mut_wl(head(seeds), tail(seeds), valtbl, orig_blocks, in_edges_m)

# True when substituting `pname` with `root-nm` preserves AIR verifier immutability rules: always true for non-immutable
# values, and also true for immediate fixnum constants (`(facts fix)`) provided `pname` is not in `mut-m`.
def xa_air_opt_l_sc_imm_ok_p(pname, root_nm, ve, valtbl, orig_blocks, mut_m):
    if (not al_truthy(xa_air_v_val_immutable_p(root_nm, valtbl, orig_blocks))):
        return True
    else:
        return (
            al_bool((not (pname in mut_m)))
            if al_truthy(xa_air_opt_tags_has_p(nth(2, ve), "fix"))
            else None
        )

