# [Alien pure view (python) | 145 fns, 0 structs | 0 effectful]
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
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Counts the number of active arena frames currently nested on a LIFO region stack.
def xa_air_v_stack_arena_depth(rstk, acc):
    if (rstk is None):
        return acc
    elif al_eq(head(rstk), sym("arena")):
        return xa_air_v_stack_arena_depth(tail(rstk), al_wrap((acc + 1)))
    else:
        return xa_air_v_stack_arena_depth(tail(rstk), acc)

# Returns the innermost active (catch hid blk idx) frame on a LIFO region stack, or nil.
def xa_air_v_stack_catch_frame(rstk):
    if (rstk is None):
        return None
    elif (pairp(head(rstk)) and al_eq(head(head(rstk)), sym("catch"))):
        return head(rstk)
    else:
        return xa_air_v_stack_catch_frame(tail(rstk))

# Returns the arena nesting depth strictly below the innermost active catch frame on `rstk`.
def xa_air_v_stack_catch_arena_depth(rstk):
    if (rstk is None):
        return 0
    elif (pairp(head(rstk)) and al_eq(head(head(rstk)), sym("catch"))):
        return xa_air_v_stack_arena_depth(tail(rstk), 0)
    else:
        return xa_air_v_stack_catch_arena_depth(tail(rstk))

# Rejects handler uses of SSA values defined in the same block at or after the h.catch.enter site.
def xa_air_v_check_late_catch_vars(vars, ce_blk, ce_idx, valtbl, fn_name, blk_name, src, errs):
    if (vars is None):
        return errs
    else:
        vn = head(vars)
        ve = xa_air_v_val_entry(vn, valtbl)
        if (ve is None):
            return xa_air_v_check_late_catch_vars(tail(vars), ce_blk, ce_idx, valtbl, fn_name, blk_name, src, errs)
        else:
            def_blk = nth(3, ve)
            def_idx = nth(4, ve)
            if (al_num_eq(def_blk, ce_blk) and (def_idx >= ce_idx)):
                return xa_air_v_check_late_catch_vars(tail(vars), ce_blk, ce_idx, valtbl, fn_name, blk_name, src, xa_air_v_push_err(
                    errs,
                    fn_name,
                    blk_name,
                    src,
                    ("Catch handler uses value " + (str(vn) + " defined after h.catch.enter"))
                ))
            else:
                return xa_air_v_check_late_catch_vars(tail(vars), ce_blk, ce_idx, valtbl, fn_name, blk_name, src, errs)

# Audits all instruction and terminator uses in a handler block for post-h.catch.enter definitions.
def xa_air_v_check_late_handler_blk(hblk, ce_blk, ce_idx, valtbl, fn_name, errs):
    bname = xa_air_blk_name(hblk)
    insts = xa_air_blk_insts(hblk)
    n = xa_air_v_ninsts(insts)
    e1 = xa_air_v_check_late_handler_insts(insts, 0, n, ce_blk, ce_idx, valtbl, fn_name, bname, errs)
    term = xa_air_blk_term(hblk)
    if (term is None):
        return e1
    else:
        return xa_air_v_check_late_catch_vars(xa_air_v_term_vars(term), ce_blk, ce_idx, valtbl, fn_name, bname, xa_air_term_src(term), e1)

# Checks all instructions in a handler-reachable block for illegal late-catch variable uses.
def xa_air_v_check_late_handler_insts(insts, i, n, ce_blk, ce_idx, valtbl, fn_name, blk_name, errs):
    if (i >= n):
        return errs
    else:
        inst = xa_air_v_inst_at(insts, i)
        return xa_air_v_check_late_handler_insts(insts, al_wrap((i + 1)), n, ce_blk, ce_idx, valtbl, fn_name, blk_name, xa_air_v_check_late_catch_vars(xa_air_v_inst_vars(inst), ce_blk, ce_idx, valtbl, fn_name, blk_name, xa_air_inst_src(inst), errs))

# Enqueues unvisited successor blocks onto a traversal worklist while updating the visited set.
def xa_air_v_push_unvisited(succs, wl, visited):
    if (succs is None):
        return cons(wl, visited)
    else:
        s = head(succs)
        if al_truthy(xa_sb_has_p(s, visited)):
            return xa_air_v_push_unvisited(tail(succs), wl, visited)
        else:
            return xa_air_v_push_unvisited(tail(succs), cons(s, wl), xa_sb_put(s, True, visited))

# Worklist traversal checking all blocks reachable from a catch handler for post-h.catch.enter uses.
def xa_air_v_check_late_handler_wl(wl, visited, ce_blk, ce_idx, blocks, succs_m, valtbl, fn_name, errs):
    if (wl is None):
        return errs
    else:
        bid = head(wl)
        rem = tail(wl)
        blk = xa_air_v_blk_at(blocks, bid)
        e1 = xa_air_v_check_late_handler_blk(blk, ce_blk, ce_idx, valtbl, fn_name, errs)
        succs = xa_sb_get_val(bid, succs_m)
        pr = xa_air_v_push_unvisited(succs, rem, visited)
        return xa_air_v_check_late_handler_wl(head(pr), tail(pr), ce_blk, ce_idx, blocks, succs_m, valtbl, fn_name, e1)

# Initiates handler reachability checking (excluding re-entry to the catch block) for late variable uses.
def xa_air_v_check_late_handler_reach(hid, ce_blk, ce_idx, blocks, succs_m, valtbl, fn_name, errs):
    if al_num_eq(hid, ce_blk):
        return errs
    else:
        vis = xa_sb_put(hid, True, xa_sb_put(ce_blk, True, {}))
        return xa_air_v_check_late_handler_wl([hid], vis, ce_blk, ce_idx, blocks, succs_m, valtbl, fn_name, errs)

# Abstractly executes catch/arena enter and exit ops on the LIFO region stack, flagging non-LIFO mismatches.
def xa_air_v_step_region_insts(insts, i, n, b, rstk, blocks, blkidx, succs_m, valtbl, fn_name, blk_name, errs, handler_targets):
    if (i >= n):
        return [rstk, errs, reverse(handler_targets)]
    else:
        inst = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(inst)
        opstr = str(op)
        flags = xa_air_v_op_flags(xa_air_op_info(op))
        src = xa_air_inst_src(inst)
        if ((not al_num_eq((flags & 128), 0)) or al_equal(opstr, "h.catch.enter")):
            hes = xa_air_v_inst_handler_edges_args(xa_air_inst_args(inst), blkidx, None)
            hid = (head(head(hes)) if pairp(hes) else None)
            e1 = (errs if (hid is None) else (xa_air_v_check_late_handler_blk(xa_air_v_blk_at(blocks, hid), b, i, valtbl, fn_name, errs) if (succs_m is None) else xa_air_v_check_late_handler_reach(hid, b, i, blocks, succs_m, valtbl, fn_name, errs)))
            nht = (handler_targets if (hid is None) else cons([hid, rstk], handler_targets))
            nr = cons([sym("catch"), hid, b, i], rstk)
            return xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, nr, blocks, blkidx, succs_m, valtbl, fn_name, blk_name, e1, nht)
        elif ((not al_num_eq((flags & 256), 0)) or al_equal(opstr, "h.catch.exit")):
            if ((rstk is None) or (not (pairp(head(rstk)) and al_eq(head(head(rstk)), sym("catch"))))):
                return xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, rstk, blocks, blkidx, succs_m, valtbl, fn_name, blk_name, xa_air_v_push_err(
                    errs,
                    fn_name,
                    blk_name,
                    src,
                    "h.catch.exit without matching active catch frame (non-LIFO)"
                ), handler_targets)
            else:
                return xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, tail(rstk), blocks, blkidx, succs_m, valtbl, fn_name, blk_name, errs, handler_targets)
        elif ((not al_num_eq((flags & 32), 0)) or al_equal(opstr, "h.arena.enter")):
            return xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, cons(sym("arena"), rstk), blocks, blkidx, succs_m, valtbl, fn_name, blk_name, errs, handler_targets)
        elif ((not al_num_eq((flags & 64), 0)) or al_equal(opstr, "h.arena.exit")):
            if ((rstk is None) or (not al_eq(head(rstk), sym("arena")))):
                return xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, rstk, blocks, blkidx, succs_m, valtbl, fn_name, blk_name, xa_air_v_push_err(
                    errs,
                    fn_name,
                    blk_name,
                    src,
                    "h.arena.exit without matching active arena frame (non-LIFO)"
                ), handler_targets)
            else:
                return xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, tail(rstk), blocks, blkidx, succs_m, valtbl, fn_name, blk_name, errs, handler_targets)
        else:
            return xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, rstk, blocks, blkidx, succs_m, valtbl, fn_name, blk_name, errs, handler_targets)

# Propagates an exit region stack to successor blocks and flags stack mismatches at CFG merge points.
def xa_air_v_prop_rstack_targets(targets, rstk, blocks, rstack_m, wl, in_wl, fn_name, src, errs):
    if (targets is None):
        return [rstack_m, wl, in_wl, errs]
    else:
        tb = head(targets)
        rh = xa_sb_get(tb, rstack_m)
        if (rh is None):
            wp = xa_air_v_wl_push(tb, wl, in_wl)
            return xa_air_v_prop_rstack_targets(tail(targets), rstk, blocks, xa_sb_put(tb, rstk, rstack_m), head(wp), tail(wp), fn_name, src, errs)
        elif al_equal(tail(rh), rstk):
            return xa_air_v_prop_rstack_targets(tail(targets), rstk, blocks, rstack_m, wl, in_wl, fn_name, src, errs)
        else:
            tbname = xa_air_blk_name(xa_air_v_blk_at(blocks, tb))
            return xa_air_v_prop_rstack_targets(tail(targets), rstk, blocks, rstack_m, wl, in_wl, fn_name, src, xa_air_v_push_err(
                errs,
                fn_name,
                tbname,
                src,
                ("Region stack mismatch at merge block " + str(tbname))
            ))

# Propagates the pre-catch region stack to each h.catch.enter handler target.
def xa_air_v_prop_rstack_handlers(hlist, blocks, rstack_m, wl, in_wl, fn_name, errs):
    if (hlist is None):
        return [rstack_m, wl, in_wl, errs]
    else:
        h = head(hlist)
        res = xa_air_v_prop_rstack_targets([head(h)], nth(1, h), blocks, rstack_m, wl, in_wl, fn_name, None, errs)
        return xa_air_v_prop_rstack_handlers(tail(hlist), blocks, head(res), nth(1, res), nth(2, res), fn_name, nth(3, res))

# Worklist pass verifying consistent LIFO catch/arena stacks across reachable blocks and empty stacks on exit.
def xa_air_v_region_depth_loop(wl, in_wl, blocks, blkidx, succs_m, valtbl, rstack_m, fn_name, errs):
    if (wl is None):
        return cons(rstack_m, errs)
    else:
        b = head(wl)
        rem_wl = tail(wl)
        rem_iwl = xa_air_v_set_del(b, in_wl)
        rh = xa_sb_get(b, rstack_m)
        rstk = tail(rh)
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        sres = xa_air_v_step_region_insts(insts, 0, xa_air_v_ninsts(insts), b, rstk, blocks, blkidx, succs_m, valtbl, fn_name, bname, errs, None)
        orstk = head(sres)
        e1 = nth(1, sres)
        htargets = nth(2, sres)
        term = xa_air_blk_term(blk)
        e2 = (
            e1
            if (term is None)
            else (
                lambda top, tsrc:
                    ((
                        e1
                        if (orstk is None)
                        else xa_air_v_push_err(e1, fn_name, bname, tsrc, "ret with non-empty catch/arena region stack")
                    ) if al_equal(top, "ret") else ((
                        e1
                        if (orstk is None)
                        else xa_air_v_push_err(e1, fn_name, bname, tsrc, (top + " illegal inside catch/arena region"))
                    ) if al_truthy(xa_air_v_tailcall_op_p(top)) else e1))
            )(str(xa_air_term_op(term)), xa_air_term_src(term))
        )
        tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
        tsuccs = xa_air_v_edges_to_succs(tedges, None)
        pres1 = xa_air_v_prop_rstack_targets(tsuccs, orstk, blocks, rstack_m, rem_wl, rem_iwl, fn_name, (None if (term is None) else xa_air_term_src(term)), e2)
        pres2 = xa_air_v_prop_rstack_handlers(htargets, blocks, head(pres1), nth(1, pres1), nth(2, pres1), fn_name, nth(3, pres1))
        return xa_air_v_region_depth_loop(nth(1, pres2), nth(2, pres2), blocks, blkidx, succs_m, valtbl, head(pres2), fn_name, nth(3, pres2))

# Moves arena-allocated SSA values deeper than the new arena depth from live avals into the killed set.
def xa_air_v_kill_arena_above(vnames, avals, killed, new_ad):
    if (vnames is None):
        return cons(avals, killed)
    else:
        vn = head(vnames)
        ad = xa_sb_get_val(vn, avals)
        if ((not (ad is None)) and (ad > new_ad)):
            return xa_air_v_kill_arena_above(tail(vnames), xa_air_v_set_del(vn, avals), xa_sb_put(vn, True, killed), new_ad)
        else:
            return xa_air_v_kill_arena_above(tail(vnames), avals, killed, new_ad)

# Records newly defined val destinations at the current arena depth and clears them from the killed set.
def xa_air_v_add_arena_dsts(dsts, ad, avals, killed):
    if (dsts is None):
        return cons(avals, killed)
    else:
        d = head(dsts)
        nm = xa_air_v_dst_name(d)
        ty = xa_air_v_dst_type(d)
        k2 = xa_air_v_set_del(nm, killed)
        a2 = (xa_sb_put(nm, ad, avals) if ((ad > 0) and al_truthy(xa_air_v_type_is_p(ty, "val"))) else avals)
        return xa_air_v_add_arena_dsts(tail(dsts), ad, a2, k2)

# Reports verifier errors whenever an instruction or terminator references an arena val killed by h.arena.exit.
def xa_air_v_check_killed_vars(vars, killed, emit_p, fn_name, blk_name, src, errs):
    if ((emit_p is None) or (vars is None)):
        return errs
    else:
        vn = head(vars)
        if (not al_truthy(xa_sb_has_p(vn, killed))):
            return xa_air_v_check_killed_vars(tail(vars), killed, emit_p, fn_name, blk_name, src, errs)
        else:
            return xa_air_v_check_killed_vars(tail(vars), killed, emit_p, fn_name, blk_name, src, xa_air_v_push_err(
                errs,
                fn_name,
                blk_name,
                src,
                ("Use of killed arena val " + (str(vn) + " after h.arena.exit"))
            ))

# Steps arena-lifetime tracking across a block, killing values on h.arena.exit and collecting handler snapshots.
def xa_air_v_step_arena_insts(insts, i, n, rstk, avals, killed, ordered_vars, blkidx, emit_p, fn_name, blk_name, errs, handler_outs):
    if (i >= n):
        return [rstk, avals, killed, errs, handler_outs]
    else:
        inst = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(inst)
        opstr = str(op)
        flags = xa_air_v_op_flags(xa_air_op_info(op))
        dsts = xa_air_inst_dsts(inst)
        src = xa_air_inst_src(inst)
        ad = xa_air_v_stack_arena_depth(rstk, 0)
        e1 = xa_air_v_check_killed_vars(xa_air_v_inst_vars(inst), killed, emit_p, fn_name, blk_name, src, errs)
        cf = xa_air_v_stack_catch_frame(rstk)
        nh1 = (
            (
                lambda hid:
                    (
                        lambda h_ad:
                            (
                                lambda akeys:
                                    (
                                        lambda kres:
                                            cons([[[hid, None, True]], head(kres), tail(kres)], handler_outs)
                                    )(xa_air_v_kill_arena_above(akeys, avals, killed, h_ad))
                            )((None if ((avals is None) or al_num_eq(al_len(avals), 0)) else map_keys(avals)))
                    )(xa_air_v_stack_catch_arena_depth(rstk))
            )(nth(1, cf))
            if ((not (cf is None)) and (not (nth(1, cf) is None)) and al_truthy(xa_air_v_any_call_op_p(opstr)))
            else handler_outs
        )
        if ((not al_num_eq((flags & 128), 0)) or al_equal(opstr, "h.catch.enter")):
            hedges = xa_air_v_inst_handler_edges_args(xa_air_inst_args(inst), blkidx, None)
            akeys = (None if ((avals is None) or al_num_eq(al_len(avals), 0)) else map_keys(avals))
            res = xa_air_v_kill_arena_above(akeys, avals, killed, ad)
            hout = [hedges, head(res), tail(res)]
            dk = xa_air_v_add_arena_dsts(dsts, ad, avals, killed)
            hid = (head(head(hedges)) if pairp(hedges) else None)
            nr = cons([sym("catch"), hid, 0, 0], rstk)
            return xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, nr, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, cons(hout, nh1))
        elif ((not al_num_eq((flags & 256), 0)) or al_equal(opstr, "h.catch.exit")):
            nr = (
                tail(rstk)
                if (pairp(rstk) and pairp(head(rstk)) and al_eq(head(head(rstk)), sym("catch")))
                else rstk
            )
            nad = xa_air_v_stack_arena_depth(nr, 0)
            dk = xa_air_v_add_arena_dsts(dsts, nad, avals, killed)
            return xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, nr, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, nh1)
        elif ((not al_num_eq((flags & 32), 0)) or al_equal(opstr, "h.arena.enter")):
            nr = cons(sym("arena"), rstk)
            nad = al_wrap((ad + 1))
            dk = xa_air_v_add_arena_dsts(dsts, nad, avals, killed)
            return xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, nr, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, nh1)
        elif ((not al_num_eq((flags & 64), 0)) or al_equal(opstr, "h.arena.exit")):
            nr = (tail(rstk) if (pairp(rstk) and al_eq(head(rstk), sym("arena"))) else rstk)
            nad = xa_air_v_stack_arena_depth(nr, 0)
            akeys = (None if ((avals is None) or al_num_eq(al_len(avals), 0)) else map_keys(avals))
            kres = xa_air_v_kill_arena_above(akeys, avals, killed, nad)
            dk = xa_air_v_add_arena_dsts(dsts, nad, head(kres), tail(kres))
            return xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, nr, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, nh1)
        else:
            dk = xa_air_v_add_arena_dsts(dsts, ad, avals, killed)
            return xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, rstk, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, nh1)

# Joins two arena-depth maps at a merge point by taking the maximum (deepest) arena depth per value.
def xa_air_v_merge_arena_vals_loop(keys, m1, m2, acc):
    if (keys is None):
        return acc
    else:
        k = head(keys)
        v1 = xa_sb_get_val(k, m1)
        v2 = xa_sb_get_val(k, m2)
        if ((v1 is None) and (v2 is None)):
            return xa_air_v_merge_arena_vals_loop(tail(keys), m1, m2, acc)
        elif (v1 is None):
            return xa_air_v_merge_arena_vals_loop(tail(keys), m1, m2, xa_sb_put(k, v2, acc))
        elif (v2 is None):
            return xa_air_v_merge_arena_vals_loop(tail(keys), m1, m2, xa_sb_put(k, v1, acc))
        else:
            v = (v1 if (v1 >= v2) else v2)
            return xa_air_v_merge_arena_vals_loop(tail(keys), m1, m2, xa_sb_put(k, v, acc))

# Checks key-by-key depth equality between two arena-value depth maps of equal size.
def xa_air_v_arena_vals_eq_loop(keys, m1, m2):
    if (keys is None):
        return True
    else:
        k = head(keys)
        v1 = xa_sb_get_val(k, m1)
        v2 = xa_sb_get_val(k, m2)
        if ((v1 is None) and (v2 is None)):
            return xa_air_v_arena_vals_eq_loop(tail(keys), m1, m2)
        elif ((v1 is None) or (v2 is None)):
            return None
        elif al_num_eq(v1, v2):
            return xa_air_v_arena_vals_eq_loop(tail(keys), m1, m2)
        else:
            return None

# Tests whether two arena-value depth maps are identical for dataflow fixpoint convergence.
def xa_air_v_arena_vals_eq_p(m1, m2, ordered_vars):
    n1 = (0 if (m1 is None) else al_len(m1))
    n2 = (0 if (m2 is None) else al_len(m2))
    if (not al_num_eq(n1, n2)):
        return None
    elif al_num_eq(n1, 0):
        return True
    else:
        return xa_air_v_arena_vals_eq_loop(map_keys(m1), m1, m2)

# Transfers arena-depth and killed status from edge arguments to a successor block's parameters.
def xa_air_v_arena_edge_params(arg_ops, params, tb_ad, aout, kout, aacc, kacc):
    if ((arg_ops is None) or (params is None)):
        return cons(aacc, kacc)
    else:
        aop = head(arg_ops)
        bp = head(params)
        bnm = xa_air_v_param_name(bp)
        bty = xa_air_v_param_type(bp)
        if al_eq(xa_air_v_op_tag(aop), sym("var")):
            anm = xa_air_v_op_arg1(aop)
            k2 = (kacc if (not al_truthy(xa_sb_has_p(anm, kout))) else xa_sb_put(bnm, True, kacc))
            ad = xa_sb_get_val(anm, aout)
            a2 = (
                xa_sb_put(bnm, ad, aacc)
                if (al_truthy(xa_air_v_type_is_p(bty, "val")) and (not (ad is None)))
                else aacc
            )
            return xa_air_v_arena_edge_params(tail(arg_ops), tail(params), tb_ad, aout, kout, a2, k2)
        else:
            return xa_air_v_arena_edge_params(tail(arg_ops), tail(params), tb_ad, aout, kout, aacc, kacc)

# Propagates arena-value and killed sets across outgoing CFG edges, enqueuing successors on changes.
def xa_air_v_prop_arena_edges(edges, aout, kout, blocks, rstack_m, ain_m, kin_m, wl, in_wl, ordered_vars):
    if (edges is None):
        return [ain_m, kin_m, wl, in_wl]
    else:
        ed = head(edges)
        tb = head(ed)
        arg_ops = nth(1, ed)
        tblk = xa_air_v_blk_at(blocks, tb)
        tparams = xa_air_blk_params(tblk)
        rh = xa_sb_get(tb, rstack_m)
        tb_ad = (0 if (rh is None) else xa_air_v_stack_arena_depth(tail(rh), 0))
        aclean = xa_air_v_set_del_params(tparams, aout)
        kclean = xa_air_v_set_del_params(tparams, kout)
        ep = xa_air_v_arena_edge_params(arg_ops, tparams, tb_ad, aout, kout, aclean, kclean)
        edge_a = head(ep)
        edge_k = tail(ep)
        old_ah = xa_sb_get(tb, ain_m)
        old_kh = xa_sb_get(tb, kin_m)
        seen_p = al_bool((not (old_ah is None)))
        new_a = (edge_a if (seen_p is None) else (edge_a if ((tail(old_ah) is None) or al_num_eq(al_len(tail(old_ah)), 0)) else (tail(old_ah) if ((edge_a is None) or al_num_eq(al_len(edge_a), 0)) else xa_air_v_merge_arena_vals_loop(map_keys(edge_a), tail(old_ah), edge_a, tail(old_ah)))))
        new_k = (edge_k if (seen_p is None) else xa_air_v_set_union(tail(old_kh), edge_k, ordered_vars))
        changed = (
            True
            if (seen_p is None)
            else (
                True
                if (not al_truthy(xa_air_v_arena_vals_eq_p(tail(old_ah), new_a, ordered_vars)))
                else xa_air_v_set_grew_p(tail(old_kh), new_k)
            )
        )
        wp = (xa_air_v_wl_push(tb, wl, in_wl) if al_truthy(changed) else cons(wl, in_wl))
        return xa_air_v_prop_arena_edges(tail(edges), aout, kout, blocks, rstack_m, xa_sb_put(tb, new_a, ain_m), xa_sb_put(tb, new_k, kin_m), head(wp), tail(wp), ordered_vars)

# Propagates mid-block catch/call arena snapshots to handler targets during arena dataflow.
def xa_air_v_prop_arena_handlers(houts, blocks, rstack_m, ain_m, kin_m, wl, in_wl, ordered_vars):
    if (houts is None):
        return [ain_m, kin_m, wl, in_wl]
    else:
        ho = head(houts)
        res = xa_air_v_prop_arena_edges(head(ho), nth(1, ho), nth(2, ho), blocks, rstack_m, ain_m, kin_m, wl, in_wl, ordered_vars)
        return xa_air_v_prop_arena_handlers(tail(houts), blocks, rstack_m, head(res), nth(1, res), nth(2, res), nth(3, res), ordered_vars)

# Forward fixpoint dataflow computing may-be-arena-allocated and may-be-killed value sets across blocks.
def xa_air_v_arena_df_loop(wl, in_wl, blocks, blkidx, rstack_m, ain_m, kin_m, ordered_vars):
    if (wl is None):
        return cons(ain_m, kin_m)
    else:
        b = head(wl)
        rem_wl = tail(wl)
        rem_iwl = xa_air_v_set_del(b, in_wl)
        rh = xa_sb_get(b, rstack_m)
        if (rh is None):
            return xa_air_v_arena_df_loop(rem_wl, rem_iwl, blocks, blkidx, rstack_m, ain_m, kin_m, ordered_vars)
        else:
            rstk = tail(rh)
            blk = xa_air_v_blk_at(blocks, b)
            insts = xa_air_blk_insts(blk)
            ai = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, ain_m))
            ki = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, kin_m))
            sres = xa_air_v_step_arena_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ai, ki, ordered_vars, blkidx, None, None, None, None, None)
            orstk = head(sres)
            aout = nth(1, sres)
            kout = nth(2, sres)
            houts0 = nth(4, sres)
            term = xa_air_blk_term(blk)
            cf = xa_air_v_stack_catch_frame(orstk)
            houts = (
                (
                    lambda hid:
                        (
                            lambda h_ad:
                                (
                                    lambda akeys:
                                        (
                                            lambda kres:
                                                cons([[[hid, None, True]], head(kres), tail(kres)], houts0)
                                        )(xa_air_v_kill_arena_above(akeys, aout, kout, h_ad))
                                )((None if ((aout is None) or al_num_eq(al_len(aout), 0)) else map_keys(aout)))
                        )(xa_air_v_stack_catch_arena_depth(orstk))
                )(nth(1, cf))
                if ((not (term is None)) and
                    (not (cf is None)) and
                    (not (nth(1, cf) is None)) and
                    al_equal(str(xa_air_term_op(term)), "h.catch-ret"))
                else houts0
            )
            tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
            p1 = xa_air_v_prop_arena_edges(tedges, aout, kout, blocks, rstack_m, ain_m, kin_m, rem_wl, rem_iwl, ordered_vars)
            p2 = xa_air_v_prop_arena_handlers(houts, blocks, rstack_m, head(p1), nth(1, p1), nth(2, p1), nth(3, p1), ordered_vars)
            return xa_air_v_arena_df_loop(nth(2, p2), nth(3, p2), blocks, blkidx, rstack_m, head(p2), nth(1, p2), ordered_vars)

# Emits final use-after-h.arena.exit diagnostics across all blocks using the converged arena dataflow result.
def xa_air_v_arena_emit_blks(blocks, b, nb, rstack_m, ain_m, kin_m, ordered_vars, blkidx, fn_name, errs):
    if (b >= nb):
        return errs
    else:
        rh = xa_sb_get(b, rstack_m)
        rstk = (None if (rh is None) else tail(rh))
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        ai = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, ain_m))
        ki = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, kin_m))
        sres = xa_air_v_step_arena_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ai, ki, ordered_vars, blkidx, True, fn_name, bname, errs, None)
        kout = nth(2, sres)
        e1 = nth(3, sres)
        term = xa_air_blk_term(blk)
        e2 = (
            e1
            if (term is None)
            else xa_air_v_check_killed_vars(xa_air_v_term_vars(term), kout, True, fn_name, bname, xa_air_term_src(term), e1)
        )
        return xa_air_v_arena_emit_blks(blocks, al_wrap((b + 1)), nb, rstack_m, ain_m, kin_m, ordered_vars, blkidx, fn_name, e2)

# Checks unreachable blocks in isolation for non-LIFO region ops and ret/tailcall with open regions.
def xa_air_v_check_unreach_regions(blocks, b, nb, rstack_m, blkidx, succs_m, valtbl, fn_name, errs):
    if (b >= nb):
        return errs
    elif al_truthy(xa_sb_has_p(b, rstack_m)):
        return xa_air_v_check_unreach_regions(blocks, al_wrap((b + 1)), nb, rstack_m, blkidx, succs_m, valtbl, fn_name, errs)
    else:
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        sres = xa_air_v_step_region_insts(insts, 0, xa_air_v_ninsts(insts), b, None, blocks, blkidx, succs_m, valtbl, fn_name, bname, errs, None)
        orstk = head(sres)
        e1 = nth(1, sres)
        term = xa_air_blk_term(blk)
        e2 = (
            e1
            if (term is None)
            else (
                lambda top, tsrc:
                    (xa_air_v_push_err(e1, fn_name, bname, tsrc, "ret with non-empty catch/arena region stack") if (al_equal(top, "ret") and (not (orstk is None))) else (xa_air_v_push_err(e1, fn_name, bname, tsrc, (top + " illegal inside catch/arena region")) if (al_truthy(xa_air_v_tailcall_op_p(top)) and (not (orstk is None))) else e1))
            )(str(xa_air_term_op(term)), xa_air_term_src(term))
        )
        return xa_air_v_check_unreach_regions(blocks, al_wrap((b + 1)), nb, rstack_m, blkidx, succs_m, valtbl, fn_name, e2)

# Orchestrates LIFO catch/arena stack verification and (when arena ops exist) arena lifetime kill checking.
def xa_air_v_check_regions_cfg(fn, ordered_vars, check_arena_p, succs_m, errs):
    blocks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blocks)
    blkidx = xa_air_fn_blkidx(fn)
    valtbl = xa_air_fn_valtbl(fn)
    fn_name = xa_air_fn_name(fn)
    dres = xa_air_v_region_depth_loop([0], xa_sb_put(0, True, {}), blocks, blkidx, succs_m, valtbl, xa_sb_put(0, None, {}), fn_name, errs)
    rstack_m = head(dres)
    e1 = tail(dres)
    e2 = xa_air_v_check_unreach_regions(blocks, 0, nb, rstack_m, blkidx, succs_m, valtbl, fn_name, e1)
    if (check_arena_p is None):
        return cons(rstack_m, e2)
    else:
        ares = xa_air_v_arena_df_loop([0], xa_sb_put(0, True, {}), blocks, blkidx, rstack_m, xa_sb_put(0, {}, {}), xa_sb_put(0, {}, {}), ordered_vars)
        return cons(
            rstack_m,
            xa_air_v_arena_emit_blks(blocks, 0, nb, rstack_m, head(ares), tail(ares), ordered_vars, blkidx, fn_name, e2)
        )

# Builds the CFG and runs region verification with optional arena-kill checking.
def xa_air_v_check_regions_ext(fn, ordered_vars, check_arena_p, errs):
    blocks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blocks)
    blkidx = xa_air_fn_blkidx(fn)
    cfg = xa_air_v_build_cfg_loop(blocks, 0, nb, blkidx, {}, {}, {}, {}, {})
    return xa_air_v_check_regions_cfg(fn, ordered_vars, check_arena_p, nth(1, cfg), errs)

# Runs full catch/arena region and arena-kill verification on a function.
def xa_air_v_check_regions(fn, ordered_vars, errs):
    return xa_air_v_check_regions_ext(fn, ordered_vars, True, errs)

# Tests whether any var operand in an argument list is present in a taint or tracking map.
def xa_air_v_args_any_in_map_p(args, m):
    if (args is None):
        return None
    else:
        a = head(args)
        if (al_eq(xa_air_v_op_tag(a), sym("var")) and al_truthy(xa_sb_has_p(xa_air_v_op_arg1(a), m))):
            return True
        else:
            return xa_air_v_args_any_in_map_p(tail(args), m)

# Tests whether an instruction introduces or propagates a raw heap ptr (l.addr/l.alloc or tainted ptr input).
def xa_air_v_inst_defines_heap_ptr_p(inst, hptrs):
    dsts = xa_air_inst_dsts(inst)
    opstr = str(xa_air_inst_op(inst))
    if (dsts is None):
        return None
    elif (al_equal(opstr, "l.addr") or al_equal(opstr, "l.alloc") or al_equal(opstr, "l.alloc.fill")):
        return True
    elif al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(head(dsts)), "ptr")):
        return xa_air_v_args_any_in_map_p(xa_air_inst_args(inst), hptrs)
    else:
        return None

# Scans a block's instructions to taint newly defined heap-derived ptr SSA values.
def xa_air_v_heap_ptr_insts(insts, i, n, m, changed):
    if (i >= n):
        return cons(m, changed)
    else:
        inst = xa_air_v_inst_at(insts, i)
        dsts = xa_air_inst_dsts(inst)
        if (pairp(dsts) and al_truthy(xa_air_v_inst_defines_heap_ptr_p(inst, m))):
            dnm = xa_air_v_dst_name(head(dsts))
            if (not al_truthy(xa_sb_has_p(dnm, m))):
                return xa_air_v_heap_ptr_insts(insts, al_wrap((i + 1)), n, xa_sb_put(dnm, True, m), True)
            else:
                return xa_air_v_heap_ptr_insts(insts, al_wrap((i + 1)), n, m, changed)
        else:
            return xa_air_v_heap_ptr_insts(insts, al_wrap((i + 1)), n, m, changed)

# Propagates heap-pointer taint from CFG edge arguments into successor block parameters.
def xa_air_v_heap_ptr_edge_params(arg_ops, params, hptrs, changed):
    if ((arg_ops is None) or (params is None)):
        return cons(hptrs, changed)
    else:
        aop = head(arg_ops)
        pname = xa_air_v_param_name(head(params))
        if (al_eq(xa_air_v_op_tag(aop), sym("var")) and
            al_truthy(xa_sb_has_p(xa_air_v_op_arg1(aop), hptrs)) and
            (not al_truthy(xa_sb_has_p(pname, hptrs)))):
            return xa_air_v_heap_ptr_edge_params(tail(arg_ops), tail(params), xa_sb_put(pname, True, hptrs), True)
        else:
            return xa_air_v_heap_ptr_edge_params(tail(arg_ops), tail(params), hptrs, changed)

# Propagates heap-pointer taint along all outgoing CFG edges of a block.
def xa_air_v_heap_ptr_prop_edges(edges, blocks, hptrs, changed):
    if (edges is None):
        return cons(hptrs, changed)
    else:
        ed = head(edges)
        tb = head(ed)
        tparams = xa_air_blk_params(xa_air_v_blk_at(blocks, tb))
        res = xa_air_v_heap_ptr_edge_params(nth(1, ed), tparams, hptrs, changed)
        return xa_air_v_heap_ptr_prop_edges(tail(edges), blocks, head(res), tail(res))

# Iterates heap-pointer taint propagation over all blocks and edges until fixpoint.
def xa_air_v_heap_ptr_fixpoint(blocks, b, nb, edges_m, hptrs, changed):
    if (b >= nb):
        if (changed is None):
            return hptrs
        else:
            return xa_air_v_heap_ptr_fixpoint(blocks, 0, nb, edges_m, hptrs, None)
    else:
        blk = xa_air_v_blk_at(blocks, b)
        insts = xa_air_blk_insts(blk)
        r1 = xa_air_v_heap_ptr_insts(insts, 0, xa_air_v_ninsts(insts), hptrs, changed)
        edges = xa_sb_get_val(b, edges_m)
        r2 = xa_air_v_heap_ptr_prop_edges(edges, blocks, head(r1), tail(r1))
        return xa_air_v_heap_ptr_fixpoint(blocks, al_wrap((b + 1)), nb, edges_m, head(r2), tail(r2))

# Computes the set of all SSA ptr values that may point into the GC-managed heap.
def xa_air_v_compute_heap_ptrs(blocks, edges_m):
    return xa_air_v_heap_ptr_fixpoint(blocks, 0, xa_air_v_nblks(blocks), edges_m, {}, None)

# Lists low-level store/atomic opcodes that bypass the GC write barrier and require a young base for val stores.
def xa_air_v_wb_op_p(opstr):
    return (
        al_equal(opstr, "l.store") or
        (
            al_equal(opstr, "l.store.vol") or
            (
                al_equal(opstr, "l.storex") or
                (
                    al_equal(opstr, "l.store.rel") or
                    (
                        al_equal(opstr, "l.store.sc") or
                        (al_equal(opstr, "l.cas") or (al_equal(opstr, "l.xchg") or al_equal(opstr, "v.store")))
                    )
                )
            )
        )
    )

# Extracts the stored value operand(s) from a barrier-less store, l.xchg, or l.cas instruction.
def xa_air_v_wb_val_ops(opstr, args):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    if (al_equal(opstr, "l.store") or
        al_equal(opstr, "l.store.vol") or
        al_equal(opstr, "l.store.rel") or
        al_equal(opstr, "l.store.sc") or
        al_equal(opstr, "l.xchg")):
        if (pairp(rem) and pairp(tail(tail(rem)))):
            return [nth(2, rem)]
        else:
            return None
    elif al_equal(opstr, "l.cas"):
        if (pairp(rem) and pairp(tail(tail(tail(rem))))):
            return [nth(2, rem), nth(3, rem)]
        else:
            return None
    elif (al_equal(opstr, "l.storex") or al_equal(opstr, "v.store")):
        if pairp(rem):
            return [head(reverse(rem))]
        else:
            return None
    else:
        return None

# Tests whether any operand in a list has GC-managed val type.
def xa_air_v_any_op_is_val_p(ops, valtbl):
    if (ops is None):
        return None
    elif al_truthy(xa_air_v_type_is_p(xa_air_v_op_type(head(ops), valtbl), "val")):
        return True
    else:
        return xa_air_v_any_op_is_val_p(tail(ops), valtbl)

# Rejects barrier-less val stores into a val or heap-ptr base not provably young (requiring l.store.wb).
def xa_air_v_check_wb_inst(inst, valtbl, hptrs, yset, emit_p, fn_name, blk_name, errs):
    if (emit_p is None):
        return errs
    else:
        opstr = str(xa_air_inst_op(inst))
        if (xa_air_v_wb_op_p(opstr) is None):
            return errs
        else:
            args = xa_air_inst_args(inst)
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
            rem = (tail(args) if al_truthy(has_ty) else args)
            base_op = (head(rem) if pairp(rem) else None)
            val_ops = xa_air_v_wb_val_ops(opstr, args)
            is_val_store = al_or(xa_air_v_type_is_p(mty, "val"), lambda: xa_air_v_any_op_is_val_p(val_ops, valtbl))
            if ((is_val_store is None) or (not al_eq(xa_air_v_op_tag(base_op), sym("var")))):
                return errs
            else:
                bname = xa_air_v_op_arg1(base_op)
                bty = xa_air_v_val_type(bname, valtbl)
                needs_young = al_or(xa_air_v_type_is_p(bty, "val"), lambda: xa_sb_has_p(bname, hptrs))
                if (al_truthy(needs_young) and (not al_truthy(xa_sb_has_p(bname, yset)))):
                    return xa_air_v_push_err(
                        errs,
                        fn_name,
                        blk_name,
                        xa_air_inst_src(inst),
                        xa_cat4("Plain ", opstr, " of val into non-young base ", (str(bname) + " (requires l.store.wb)"))
                    )
                else:
                    return errs

# Tests whether an h.refine operand list attempts to assert the young fact.
def xa_air_v_args_have_young_fact_p(args):
    if (args is None):
        return None
    else:
        a = head(args)
        if (al_eq(xa_air_v_op_tag(a), sym("imm-fact")) and al_equal(str(xa_air_v_op_arg1(a)), "young")):
            return True
        else:
            return xa_air_v_args_have_young_fact_p(tail(args))

# Rejects destinations carrying a young fact not backed by the verifier's recomputed young set.
def xa_air_v_check_young_dsts(dsts, opstr, args, valtbl, inst_facts, yset, emit_p, fn_name, blk_name, src, errs):
    if ((emit_p is None) or (dsts is None)):
        return errs
    else:
        dname = xa_air_v_dst_name(head(dsts))
        vfacts = xa_air_v_val_facts(dname, valtbl)
        has_y = al_or(
            xa_air_v_has_fact_p(vfacts, "young"),
            lambda: al_or(
                xa_air_v_has_fact_p(inst_facts, "young"),
                lambda: (xa_air_v_args_have_young_fact_p(args) if al_equal(opstr, "h.refine") else None)
            )
        )
        if (al_truthy(has_y) and (not al_truthy(xa_sb_has_p(dname, yset)))):
            return xa_air_v_check_young_dsts(tail(dsts), opstr, args, valtbl, inst_facts, yset, emit_p, fn_name, blk_name, src, xa_air_v_push_err(
                errs,
                fn_name,
                blk_name,
                src,
                ("Value " + (str(dname) + " carries young fact but is not provably young"))
            ))
        else:
            return xa_air_v_check_young_dsts(tail(dsts), opstr, args, valtbl, inst_facts, yset, emit_p, fn_name, blk_name, src, errs)

# Recomputes provably young values through a block, killing at safepoints/arenas and birthing on small l.alloc.
def xa_air_v_step_young_insts(insts, i, n, yset, valtbl, hptrs, fn_map, priv_p, emit_p, fn_name, blk_name, errs):
    if (i >= n):
        return cons(yset, errs)
    else:
        inst = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(inst)
        opstr = str(op)
        args = xa_air_inst_args(inst)
        dsts = xa_air_inst_dsts(inst)
        ifacts = xa_air_inst_facts(inst)
        src = xa_air_inst_src(inst)
        flags = xa_air_v_op_flags(xa_air_op_info(op))
        e1 = (
            errs
            if al_truthy(priv_p)
            else xa_air_v_check_wb_inst(inst, valtbl, hptrs, yset, emit_p, fn_name, blk_name, errs)
        )
        kills_y = al_or(
            xa_air_v_safepoint_op_p(inst, opstr, flags, fn_map, priv_p),
            lambda: (
                al_bool((not al_num_eq((flags & 96), 0))) or
                (al_equal(opstr, "h.arena.enter") or al_equal(opstr, "h.arena.exit"))
            )
        )
        y1 = ({} if al_truthy(kills_y) else yset)
        y2 = ((
            (
                lambda sz:
                    (
                        xa_sb_put(xa_air_v_dst_name(head(dsts)), True, y1)
                        if ((sz > 0) and (sz <= xa_air_young_max()) and al_num_eq((sz % 8), 0))
                        else y1
                    )
            )(xa_air_v_op_arg1(head(args)))
            if (pairp(dsts) and pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-i")))
            else y1
        ) if (al_equal(opstr, "l.alloc") or al_equal(opstr, "l.alloc.fill")) else ((
            xa_sb_put(xa_air_v_dst_name(head(dsts)), True, y1)
            if (pairp(dsts) and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
                al_truthy(xa_sb_has_p(xa_air_v_op_arg1(head(args)), y1)))
            else y1
        ) if al_equal(opstr, "l.tag") else xa_air_v_set_del_dsts(dsts, y1)))
        e2 = xa_air_v_check_young_dsts(dsts, opstr, args, valtbl, ifacts, y2, emit_p, fn_name, blk_name, src, e1)
        return xa_air_v_step_young_insts(insts, al_wrap((i + 1)), n, y2, valtbl, hptrs, fn_map, priv_p, emit_p, fn_name, blk_name, e2)

# Propagates provably young membership from CFG edge arguments to successor block parameters.
def xa_air_v_young_edge_params(arg_ops, params, yout, m):
    if ((arg_ops is None) or (params is None)):
        return m
    else:
        aop = head(arg_ops)
        pname = xa_air_v_param_name(head(params))
        if (al_eq(xa_air_v_op_tag(aop), sym("var")) and
            al_truthy(xa_sb_has_p(xa_air_v_op_arg1(aop), yout))):
            return xa_air_v_young_edge_params(tail(arg_ops), tail(params), yout, xa_sb_put(pname, True, m))
        else:
            return xa_air_v_young_edge_params(tail(arg_ops), tail(params), yout, m)

# Computes the must-be-young set at block entry by intersecting incoming edges (emptying on handler edges).
def xa_air_v_young_meet_in(in_edges, bparams, yout_m, ordered_vars, acc, has_any):
    if (in_edges is None):
        if al_truthy(has_any):
            return acc
        else:
            return {}
    else:
        ed = head(in_edges)
        pred = head(ed)
        arg_ops = nth(1, ed)
        handler_p = nth(2, ed)
        ph = xa_sb_get(pred, yout_m)
        if (ph is None):
            return xa_air_v_young_meet_in(tail(in_edges), bparams, yout_m, ordered_vars, acc, has_any)
        elif al_truthy(handler_p):
            return {}
        else:
            py = tail(ph)
            clean_py = xa_air_v_set_del_params(bparams, py)
            edge_y = xa_air_v_young_edge_params(arg_ops, bparams, py, clean_py)
            if (has_any is None):
                return xa_air_v_young_meet_in(tail(in_edges), bparams, yout_m, ordered_vars, edge_y, True)
            else:
                return xa_air_v_young_meet_in(tail(in_edges), bparams, yout_m, ordered_vars, xa_air_v_set_inter(acc, edge_y, ordered_vars), True)

# Tests whether a block's instruction sequence contains any non-tail call instruction.
def xa_air_v_blk_has_catch_call_p(insts, i, n):
    if (i >= n):
        return None
    else:
        opstr = str(xa_air_inst_op(xa_air_v_inst_at(insts, i)))
        if al_truthy(xa_air_v_any_call_op_p(opstr)):
            return True
        else:
            return xa_air_v_blk_has_catch_call_p(insts, al_wrap((i + 1)), n)

# Forward must-analysis worklist computing provably young entry and exit sets across reachable blocks.
def xa_air_v_young_df_loop(wl, in_wl, blocks, succs_m, in_edges_m, yin_m, yout_m, valtbl, hptrs, fn_map, priv_p, ordered_vars):
    if (wl is None):
        return cons(yin_m, yout_m)
    else:
        b = head(wl)
        rem_wl = tail(wl)
        rem_iwl = xa_air_v_set_del(b, in_wl)
        blk = xa_air_v_blk_at(blocks, b)
        bparams = xa_air_blk_params(blk)
        new_yin = (
            {}
            if al_num_eq(b, 0)
            else (
                lambda ies:
                    xa_air_v_young_meet_in(ies, bparams, yout_m, ordered_vars, None, None)
            )(xa_sb_get_val(b, in_edges_m))
        )
        old_yin_h = xa_sb_get(b, yin_m)
        old_yout_h = xa_sb_get(b, yout_m)
        need_run = (
            al_bool((old_yout_h is None)) or
            (
                al_bool((old_yin_h is None)) or
                al_bool((not al_truthy(xa_air_v_set_eq_p(tail(old_yin_h), new_yin, ordered_vars))))
            )
        )
        if (need_run is None):
            return xa_air_v_young_df_loop(rem_wl, rem_iwl, blocks, succs_m, in_edges_m, yin_m, yout_m, valtbl, hptrs, fn_map, priv_p, ordered_vars)
        else:
            insts = xa_air_blk_insts(blk)
            sres = xa_air_v_step_young_insts(insts, 0, xa_air_v_ninsts(insts), new_yin, valtbl, hptrs, fn_map, priv_p, None, None, None, None)
            new_yout = head(sres)
            succs = xa_sb_get_val(b, succs_m)
            wp = (
                xa_air_v_wl_push_list(succs, rem_wl, rem_iwl)
                if ((old_yout_h is None) or
                    (not al_truthy(xa_air_v_set_eq_p(tail(old_yout_h), new_yout, ordered_vars))))
                else cons(rem_wl, rem_iwl)
            )
            return xa_air_v_young_df_loop(head(wp), tail(wp), blocks, succs_m, in_edges_m, xa_sb_put(b, new_yin, yin_m), xa_sb_put(b, new_yout, yout_m), valtbl, hptrs, fn_map, priv_p, ordered_vars)

# Rejects block parameters carrying a young fact that does not hold on all incoming paths.
def xa_air_v_check_young_blk_params(params, yin, valtbl, fn_name, blk_name, errs):
    if (params is None):
        return errs
    else:
        p = head(params)
        nm = xa_air_v_param_name(p)
        pfacts = xa_air_v_param_facts(p)
        vfacts = xa_air_v_val_facts(nm, valtbl)
        has_y = al_or(xa_air_v_has_fact_p(pfacts, "young"), lambda: xa_air_v_has_fact_p(vfacts, "young"))
        if (al_truthy(has_y) and (not al_truthy(xa_sb_has_p(nm, yin)))):
            return xa_air_v_check_young_blk_params(tail(params), yin, valtbl, fn_name, blk_name, xa_air_v_push_err(
                errs,
                fn_name,
                blk_name,
                None,
                ("Parameter " + (str(nm) + " carries young fact but is not provably young on all paths"))
            ))
        else:
            return xa_air_v_check_young_blk_params(tail(params), yin, valtbl, fn_name, blk_name, errs)

# Emits young-fact and write-barrier violations across all blocks using converged young entry sets.
def xa_air_v_young_emit_blks(blocks, b, nb, rpo_num, yin_m, valtbl, hptrs, fn_map, priv_p, fn_name, errs):
    if (b >= nb):
        return errs
    else:
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        yin = (
            {}
            if (not al_truthy(xa_sb_has_p(b, rpo_num)))
            else (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, yin_m))
        )
        e1 = xa_air_v_check_young_blk_params(xa_air_blk_params(blk), yin, valtbl, fn_name, bname, errs)
        insts = xa_air_blk_insts(blk)
        sres = xa_air_v_step_young_insts(insts, 0, xa_air_v_ninsts(insts), yin, valtbl, hptrs, fn_map, priv_p, True, fn_name, bname, e1)
        return xa_air_v_young_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, yin_m, valtbl, hptrs, fn_map, priv_p, fn_name, tail(sres))

# Runs the young recomputation dataflow pass and checks young facts and write-barrier invariants.
def xa_air_v_check_young_and_wb(fn, rpo, rpo_num, succs_m, in_edges_m, hptrs, fn_map, priv_p, ordered_vars, errs):
    blocks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blocks)
    valtbl = xa_air_fn_valtbl(fn)
    fn_name = xa_air_fn_name(fn)
    winit = xa_air_v_wl_init_loop(rpo, None, {})
    dfres = xa_air_v_young_df_loop(head(winit), tail(winit), blocks, succs_m, in_edges_m, {}, {}, valtbl, hptrs, fn_map, priv_p, ordered_vars)
    return xa_air_v_young_emit_blks(blocks, 0, nb, rpo_num, head(dfres), valtbl, hptrs, fn_map, priv_p, fn_name, errs)

# Reports Rule P1 violations when an instruction or terminator reads a raw ptr poisoned by a safepoint.
def xa_air_v_check_p1_vars(vars, poisoned, emit_p, fn_name, blk_name, src, errs):
    if ((emit_p is None) or (vars is None)):
        return errs
    else:
        vn = head(vars)
        if (not al_truthy(xa_sb_has_p(vn, poisoned))):
            return xa_air_v_check_p1_vars(tail(vars), poisoned, emit_p, fn_name, blk_name, src, errs)
        else:
            return xa_air_v_check_p1_vars(tail(vars), poisoned, emit_p, fn_name, blk_name, src, xa_air_v_push_err(
                errs,
                fn_name,
                blk_name,
                src,
                ("Rule P1 violation: ptr " + (str(vn) + " used after a safepoint"))
            ))

# Reports Rule P1 violations when a live heap ptr is passed to a safepointing external or closure call.
def xa_air_v_check_p1_call_ptrs(vars, defd, emit_p, opstr, fn_name, blk_name, src, errs):
    if ((emit_p is None) or (vars is None)):
        return errs
    else:
        vn = head(vars)
        if (not al_truthy(xa_sb_has_p(vn, defd))):
            return xa_air_v_check_p1_call_ptrs(tail(vars), defd, emit_p, opstr, fn_name, blk_name, src, errs)
        else:
            return xa_air_v_check_p1_call_ptrs(tail(vars), defd, emit_p, opstr, fn_name, blk_name, src, xa_air_v_push_err(
                errs,
                fn_name,
                blk_name,
                src,
                xa_cat4("Rule P1 violation: live heap ptr ", str(vn), " passed to safepointing ", opstr)
            ))

# Marks all currently live ptr variables in defd as poisoned upon crossing a GC safepoint.
def xa_air_v_poison_all(keys, defd, poisoned):
    if (keys is None):
        return poisoned
    else:
        k = head(keys)
        if (not al_truthy(xa_sb_has_p(k, defd))):
            return xa_air_v_poison_all(tail(keys), defd, poisoned)
        else:
            return xa_air_v_poison_all(tail(keys), defd, xa_sb_put(k, True, poisoned))

# Records newly defined ptr-typed instruction destinations into the live defd set.
def xa_air_v_add_ptr_dsts(dsts, defd):
    if (dsts is None):
        return defd
    else:
        d = head(dsts)
        nd = (
            xa_sb_put(xa_air_v_dst_name(d), True, defd)
            if al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(d), "ptr"))
            else defd
        )
        return xa_air_v_add_ptr_dsts(tail(dsts), nd)

# Propagates safepoint poisoning to ptr destinations derived from already-poisoned operands.
def xa_air_v_poison_ptr_dsts(dsts, poisoned):
    if (dsts is None):
        return poisoned
    else:
        d = head(dsts)
        np = (
            xa_sb_put(xa_air_v_dst_name(d), True, poisoned)
            if al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(d), "ptr"))
            else poisoned
        )
        return xa_air_v_poison_ptr_dsts(tail(dsts), np)

# Rule P1 pseudo-root standing for every memory word that may hold a stored raw ptr: a safepoint poisons it like a
# live SSA ptr, and a ptr reloaded from memory afterwards inherits that poison ("(mem)" is never an AIR SSA name).
def xa_air_v_p1_mem_key():
    return "(mem)"

# True when a store or atomic writes a live SSA ptr (a member of `defd`) into memory.
def xa_air_v_p1_stores_ptr_p(opstr, args, defd):
    return (
        (
            lambda v:
                (xa_sb_has_p(xa_air_v_op_arg1(v), defd) if al_eq(xa_air_v_op_tag(v), sym("var")) else None)
        )(xa_air_v_last_arg(args))
        if al_truthy(xa_air_v_ptr_mem_store_op_p(opstr))
        else None
    )

# Abstractly executes Rule P1 across a block, poisoning raw ptrs at safepoints and snapshotting catch edges.
def xa_air_v_step_p1_insts(insts, i, n, rstk, defd, poisoned, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, errs, handler_states):
    if (i >= n):
        return [rstk, defd, poisoned, errs, handler_states]
    else:
        inst = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(inst)
        opstr = str(op)
        args = xa_air_inst_args(inst)
        dsts = xa_air_inst_dsts(inst)
        src = xa_air_inst_src(inst)
        flags = xa_air_v_op_flags(xa_air_op_info(op))
        ivars = xa_air_v_inst_vars(inst)
        e1 = xa_air_v_check_p1_vars(ivars, poisoned, emit_p, fn_name, blk_name, src, errs)
        sp_p = xa_air_v_is_safepoint_p(inst, fn_map, priv_p)
        is_call = xa_air_v_any_call_op_p(opstr)
        callee_known = (
            (
                lambda cn:
                    (xa_sb_has_p(cn, fn_map) if (not (cn is None)) else None)
            )(xa_air_v_callee_name(args))
            if (al_equal(opstr, "call") or al_equal(opstr, "call.u"))
            else None
        )
        e2 = (
            xa_air_v_check_p1_call_ptrs(ivars, defd, emit_p, opstr, fn_name, blk_name, src, e1)
            if (al_truthy(sp_p) and al_truthy(is_call) and (callee_known is None))
            else e1
        )
        p1 = (
            (
                poisoned
                if ((defd is None) or al_num_eq(al_len(defd), 0))
                else xa_air_v_poison_all(map_keys(defd), defd, poisoned)
            )
            if al_truthy(sp_p)
            else poisoned
        )
        p2 = xa_air_v_set_del_dsts(dsts, p1)
        defd_base = ({} if al_truthy(sp_p) else defd)
        d0 = xa_air_v_add_ptr_dsts(dsts, defd_base)
        d1 = (
            xa_sb_put(xa_air_v_p1_mem_key(), True, d0)
            if al_truthy(xa_air_v_p1_stores_ptr_p(opstr, args, defd))
            else d0
        )
        p3 = (
            xa_air_v_poison_ptr_dsts(dsts, p2)
            if (al_truthy(xa_air_v_args_any_in_map_p(args, poisoned)) or
                (al_truthy(xa_air_v_ptr_mem_load_op_p(opstr)) and
                    al_truthy(xa_sb_has_p(xa_air_v_p1_mem_key(), poisoned))))
            else p2
        )
        cf = xa_air_v_stack_catch_frame(rstk)
        is_ce = (al_bool((not al_num_eq((flags & 128), 0))) or al_equal(opstr, "h.catch.enter"))
        need_hs = (
            is_ce
            if al_truthy(is_ce)
            else ((is_call if (not (nth(1, cf) is None)) else None) if (not (cf is None)) else None)
        )
        p3_catch = (
            (
                p3
                if ((d1 is None) or al_num_eq(al_len(d1), 0))
                else xa_air_v_poison_all(map_keys(d1), d1, p3)
            )
            if al_truthy(need_hs)
            else p3
        )
        hs1 = (
            (lambda hid: cons([[[hid, None, True]], d1, p3_catch], handler_states))(nth(1, cf))
            if ((not (cf is None)) and (not (nth(1, cf) is None)) and al_truthy(is_call))
            else handler_states
        )
        if al_truthy(is_ce):
            hes = xa_air_v_inst_handler_edges_args(args, blkidx, None)
            hid = (head(head(hes)) if pairp(hes) else None)
            hs2 = cons([hes, d1, p3_catch], hs1)
            nr = cons([sym("catch"), hid, 0, 0], rstk)
            return xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, nr, d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs2)
        elif ((not al_num_eq((flags & 256), 0)) or al_equal(opstr, "h.catch.exit")):
            nr = (
                tail(rstk)
                if (pairp(rstk) and pairp(head(rstk)) and al_eq(head(head(rstk)), sym("catch")))
                else rstk
            )
            return xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, nr, d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs1)
        elif ((not al_num_eq((flags & 32), 0)) or al_equal(opstr, "h.arena.enter")):
            return xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, cons(sym("arena"), rstk), d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs1)
        elif ((not al_num_eq((flags & 64), 0)) or al_equal(opstr, "h.arena.exit")):
            nr = (tail(rstk) if (pairp(rstk) and al_eq(head(rstk), sym("arena"))) else rstk)
            return xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, nr, d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs1)
        else:
            return xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, rstk, d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs1)

# Transfers live and poisoned ptr status from CFG edge arguments to successor block parameters.
def xa_air_v_p1_edge_params(arg_ops, params, dout, pout, dacc, pacc):
    if ((arg_ops is None) or (params is None)):
        return cons(dacc, pacc)
    else:
        aop = head(arg_ops)
        pname = xa_air_v_param_name(head(params))
        if al_eq(xa_air_v_op_tag(aop), sym("var")):
            anm = xa_air_v_op_arg1(aop)
            d2 = (dacc if (not al_truthy(xa_sb_has_p(anm, dout))) else xa_sb_put(pname, True, dacc))
            p2 = (pacc if (not al_truthy(xa_sb_has_p(anm, pout))) else xa_sb_put(pname, True, pacc))
            return xa_air_v_p1_edge_params(tail(arg_ops), tail(params), dout, pout, d2, p2)
        else:
            return xa_air_v_p1_edge_params(tail(arg_ops), tail(params), dout, pout, dacc, pacc)

# Propagates Rule P1 defd and poisoned sets along outgoing CFG edges, enqueuing successors on growth.
def xa_air_v_p1_prop_edges(edges, dout, pout, blocks, din_m, pin_m, wl, in_wl, ordered_vars):
    if (edges is None):
        return [din_m, pin_m, wl, in_wl]
    else:
        ed = head(edges)
        tb = head(ed)
        arg_ops = nth(1, ed)
        tblk = xa_air_v_blk_at(blocks, tb)
        tparams = xa_air_blk_params(tblk)
        dclean = xa_air_v_set_del_params(tparams, dout)
        pclean = xa_air_v_set_del_params(tparams, pout)
        ep = xa_air_v_p1_edge_params(arg_ops, tparams, dout, pout, dclean, pclean)
        edge_d = head(ep)
        edge_p = tail(ep)
        old_dh = xa_sb_get(tb, din_m)
        old_ph = xa_sb_get(tb, pin_m)
        seen_p = al_bool((not (old_dh is None)))
        new_d = (edge_d if (seen_p is None) else xa_air_v_set_union(tail(old_dh), edge_d, ordered_vars))
        new_p = (edge_p if (seen_p is None) else xa_air_v_set_union(tail(old_ph), edge_p, ordered_vars))
        changed = (
            True
            if (seen_p is None)
            else al_or(
                xa_air_v_set_grew_p(tail(old_dh), new_d),
                lambda: xa_air_v_set_grew_p(tail(old_ph), new_p)
            )
        )
        wp = (xa_air_v_wl_push(tb, wl, in_wl) if al_truthy(changed) else cons(wl, in_wl))
        return xa_air_v_p1_prop_edges(tail(edges), dout, pout, blocks, xa_sb_put(tb, new_d, din_m), xa_sb_put(tb, new_p, pin_m), head(wp), tail(wp), ordered_vars)

# Propagates mid-block catch/call Rule P1 states (with live ptrs poisoned) to handler targets.
def xa_air_v_p1_prop_handlers(hstates, blkidx, blocks, din_m, pin_m, wl, in_wl, ordered_vars):
    if (hstates is None):
        return [din_m, pin_m, wl, in_wl]
    else:
        hs = head(hstates)
        raw = head(hs)
        hedges = (
            raw
            if (pairp(raw) and pairp(head(raw)) and numberp(head(head(raw))))
            else xa_air_v_inst_handler_edges_args(raw, blkidx, None)
        )
        res = xa_air_v_p1_prop_edges(hedges, nth(1, hs), nth(2, hs), blocks, din_m, pin_m, wl, in_wl, ordered_vars)
        return xa_air_v_p1_prop_handlers(tail(hstates), blkidx, blocks, head(res), nth(1, res), nth(2, res), nth(3, res), ordered_vars)

# Forward fixpoint dataflow computing live and safepoint-poisoned ptr sets across reachable blocks.
def xa_air_v_p1_df_loop(wl, in_wl, blocks, blkidx, rstack_m, din_m, pin_m, fn_map, priv_p, ordered_vars):
    if (wl is None):
        return cons(din_m, pin_m)
    else:
        b = head(wl)
        rem_wl = tail(wl)
        rem_iwl = xa_air_v_set_del(b, in_wl)
        rh = xa_sb_get(b, rstack_m)
        rstk = (None if (rh is None) else tail(rh))
        blk = xa_air_v_blk_at(blocks, b)
        insts = xa_air_blk_insts(blk)
        di = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, din_m))
        pi = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, pin_m))
        sres = xa_air_v_step_p1_insts(insts, 0, xa_air_v_ninsts(insts), rstk, di, pi, fn_map, priv_p, ordered_vars, blkidx, None, None, None, None, None)
        orstk = head(sres)
        dout = nth(1, sres)
        pout = nth(2, sres)
        hstates0 = nth(4, sres)
        term = xa_air_blk_term(blk)
        cf = xa_air_v_stack_catch_frame(orstk)
        hstates = (
            (
                lambda dkeys:
                    cons([[[nth(1, cf), None, True]], dout, xa_air_v_poison_all(dkeys, dout, pout)], hstates0)
            )((None if ((dout is None) or al_num_eq(al_len(dout), 0)) else map_keys(dout)))
            if ((not (term is None)) and
                (not (cf is None)) and
                (not (nth(1, cf) is None)) and
                al_equal(str(xa_air_term_op(term)), "h.catch-ret"))
            else hstates0
        )
        tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
        r1 = xa_air_v_p1_prop_edges(tedges, dout, pout, blocks, din_m, pin_m, rem_wl, rem_iwl, ordered_vars)
        r2 = xa_air_v_p1_prop_handlers(hstates, blkidx, blocks, head(r1), nth(1, r1), nth(2, r1), nth(3, r1), ordered_vars)
        return xa_air_v_p1_df_loop(nth(2, r2), nth(3, r2), blocks, blkidx, rstack_m, head(r2), nth(1, r2), fn_map, priv_p, ordered_vars)

# Determines whether a tailcall terminator may trigger GC, honoring callee effects and privileged nogc.
def xa_air_v_tailcall_safepoint_p(term, fn_map, priv_p):
    opstr = str(xa_air_term_op(term))
    args = xa_air_term_args(term)
    attrs = xa_air_term_attrs(term)
    if (al_equal(opstr, "tailcall") or al_equal(opstr, "tailcall.u")):
        cname = xa_air_v_callee_name(args)
        if (cname is None):
            return True
        else:
            callee = xa_sb_get_val(cname, fn_map)
            if (callee is None):
                return True
            else:
                ceff = xa_air_fn_effects(callee)
                if (ceff is None):
                    return None
                else:
                    return al_bool((not al_num_eq((ceff & 28), 0)))
    elif al_equal(opstr, "tailcall.clo"):
        return True
    elif al_equal(opstr, "tailcall.rt"):
        ng = xa_air_v_get_attr(attrs, "nogc")
        aeres = xa_air_v_attr_eff_mask(attrs, 0, None)
        if (al_truthy(priv_p) and
            (not (ng is None)) and
            (not (tail(ng) is None)) and
            al_num_eq((tail(aeres) & 28), 0)):
            return None
        else:
            return True
    else:
        return None

# Emits final Rule P1 diagnostics for instructions and terminators across all blocks.
def xa_air_v_p1_emit_blks(blocks, b, nb, rpo_num, rstack_m, din_m, pin_m, blkidx, fn_map, priv_p, ordered_vars, fn_name, errs):
    if (b >= nb):
        return errs
    else:
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        rh = xa_sb_get(b, rstack_m)
        rstk = (None if (rh is None) else tail(rh))
        reach = xa_sb_has_p(b, rpo_num)
        di = ((lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, din_m)) if al_truthy(reach) else {})
        pi = ((lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, pin_m)) if al_truthy(reach) else {})
        sres = xa_air_v_step_p1_insts(insts, 0, xa_air_v_ninsts(insts), rstk, di, pi, fn_map, priv_p, ordered_vars, blkidx, True, fn_name, bname, errs, None)
        dout = nth(1, sres)
        pout = nth(2, sres)
        e1 = nth(3, sres)
        term = xa_air_blk_term(blk)
        if (term is None):
            return xa_air_v_p1_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, din_m, pin_m, blkidx, fn_map, priv_p, ordered_vars, fn_name, e1)
        else:
            tvars = xa_air_v_term_vars(term)
            e2 = xa_air_v_check_p1_vars(tvars, pout, True, fn_name, bname, xa_air_term_src(term), e1)
            tc_op = str(xa_air_term_op(term))
            tc_known = (
                (
                    lambda cn:
                        (xa_sb_has_p(cn, fn_map) if (not (cn is None)) else None)
                )(xa_air_v_callee_name(xa_air_term_args(term)))
                if (al_equal(tc_op, "tailcall") or al_equal(tc_op, "tailcall.u"))
                else None
            )
            e3 = (
                xa_air_v_check_p1_call_ptrs(tvars, dout, True, tc_op, fn_name, bname, xa_air_term_src(term), e2)
                if ((tc_known is None) and al_truthy(xa_air_v_tailcall_safepoint_p(term, fn_map, priv_p)))
                else e2
            )
            return xa_air_v_p1_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, din_m, pin_m, blkidx, fn_map, priv_p, ordered_vars, fn_name, e3)

# Maps a numeric heap header kind byte (8, 16, 24, 32, 48, or default) to its 3-bit runtime pointer tag.
def xa_air_v_hdr_kind_tag(kind):
    if al_num_eq(kind, 8):
        return 1
    elif al_num_eq(kind, 16):
        return 2
    elif al_num_eq(kind, 24):
        return 3
    elif al_num_eq(kind, 32):
        return 4
    elif al_num_eq(kind, 48):
        return 6
    else:
        return 5

# Validates that an allocation header's low kind byte matches a defined heap object kind.
def xa_air_v_hdr_kind_valid_p(kind):
    return (
        al_bool(al_num_eq(kind, 8)) or
        (
            al_bool(al_num_eq(kind, 16)) or
            (
                al_bool(al_num_eq(kind, 24)) or
                (
                    al_bool(al_num_eq(kind, 32)) or
                    (
                        al_bool(al_num_eq(kind, 40)) or
                        (
                            al_bool(al_num_eq(kind, 48)) or
                            (
                                al_bool(al_num_eq(kind, 56)) or
                                (
                                    al_bool(al_num_eq(kind, 72)) or
                                    (
                                        al_bool(al_num_eq(kind, 88)) or
                                        (
                                            al_bool(al_num_eq(kind, 104)) or
                                            (
                                                al_bool(al_num_eq(kind, 120)) or
                                                (
                                                    al_bool(al_num_eq(kind, 136)) or
                                                    (
                                                        al_bool(al_num_eq(kind, 152)) or
                                                        (
                                                            al_bool(al_num_eq(kind, 168)) or
                                                            (
                                                                al_bool(al_num_eq(kind, 176)) or
                                                                (
                                                                    al_bool(al_num_eq(kind, 184)) or
                                                                    (
                                                                        al_bool(al_num_eq(kind, 200)) or
                                                                        (
                                                                            al_bool(al_num_eq(kind, 216)) or
                                                                            (
                                                                                al_bool(al_num_eq(kind, 208)) or
                                                                                (al_bool(al_num_eq(kind, 232)) or al_bool(al_num_eq(kind, 248)))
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

# Identifies heap object header kinds that contain at least one GC-traced `val` field.
def xa_air_v_hdr_kind_has_val_p(kind):
    return (
        al_bool(al_num_eq(kind, 8)) or
        (
            al_bool(al_num_eq(kind, 24)) or
            (
                al_bool(al_num_eq(kind, 32)) or
                (
                    al_bool(al_num_eq(kind, 40)) or
                    (
                        al_bool(al_num_eq(kind, 104)) or
                        (
                            al_bool(al_num_eq(kind, 120)) or
                            (
                                al_bool(al_num_eq(kind, 152)) or
                                (
                                    al_bool(al_num_eq(kind, 168)) or
                                    (
                                        al_bool(al_num_eq(kind, 176)) or
                                        (al_bool(al_num_eq(kind, 200)) or al_bool(al_num_eq(kind, 232)))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Validates that an allocation byte size satisfies the exact or minimum size rule for a heap header kind.
def xa_air_v_hdr_kind_size_ok_p(kind, sz):
    if al_num_eq(kind, 8):
        return al_bool(al_num_eq(sz, 24))
    elif (al_num_eq(kind, 40) or al_num_eq(kind, 72) or al_num_eq(kind, 216)):
        return al_bool(al_num_eq(sz, 16))
    elif (al_num_eq(kind, 168) or al_num_eq(kind, 176)):
        return al_bool(al_num_eq(sz, 24))
    elif (al_num_eq(kind, 24) or al_num_eq(kind, 200)):
        return al_bool(al_num_eq(sz, 32))
    elif al_num_eq(kind, 48):
        return al_bool((sz >= 24))
    elif al_num_eq(kind, 32):
        return al_bool((sz >= 40))
    elif al_num_eq(kind, 208):
        return al_bool((sz >= 56))
    elif (al_num_eq(kind, 16) or
        al_num_eq(kind, 56) or
        al_num_eq(kind, 88) or
        al_num_eq(kind, 104) or
        al_num_eq(kind, 120) or
        al_num_eq(kind, 136) or
        al_num_eq(kind, 152) or
        al_num_eq(kind, 184) or
        al_num_eq(kind, 232) or
        al_num_eq(kind, 248)):
        return al_bool((sz >= 16))
    else:
        return None

# Identifies internal runtime header kinds whose allocation is restricted to privileged modules.
def xa_air_v_hdr_kind_priv_alloc_p(kind):
    return (
        al_bool(al_num_eq(kind, 24)) or
        (
            al_bool(al_num_eq(kind, 32)) or
            (
                al_bool(al_num_eq(kind, 168)) or
                (
                    al_bool(al_num_eq(kind, 176)) or
                    (
                        al_bool(al_num_eq(kind, 200)) or
                        (al_bool(al_num_eq(kind, 208)) or al_bool(al_num_eq(kind, 232)))
                    )
                )
            )
        )
    )

# Identifies header kinds with non-`val` payload fields that cannot be initialized solely via `l.alloc.fill`.
def xa_air_v_hdr_kind_no_fill_p(kind):
    return al_or(
        xa_air_v_hdr_kind_priv_alloc_p(kind),
        lambda: (al_bool(al_num_eq(kind, 120)) or al_bool(al_num_eq(kind, 152)))
    )

# Checks whether a byte range `[off, off + width)` overlaps any GC-traced `val` field for a header kind and size.
def xa_air_v_hdr_range_hits_val_p(kind, hsz, off, width):
    end = (off + width)
    if al_num_eq(kind, 8):
        return (al_bool((off < 24)) and al_bool((end > 8)))
    elif (al_num_eq(kind, 24) or
        al_num_eq(kind, 40) or
        al_num_eq(kind, 120) or
        al_num_eq(kind, 152) or
        al_num_eq(kind, 176) or
        al_num_eq(kind, 200)):
        return (al_bool((off < 16)) and al_bool((end > 8)))
    elif al_num_eq(kind, 168):
        return (al_bool((off < 24)) and al_bool((end > 16)))
    elif al_num_eq(kind, 32):
        return (al_bool((off < hsz)) and al_bool((end > 32)))
    elif (al_num_eq(kind, 104) or al_num_eq(kind, 232)):
        return (al_bool((off < hsz)) and al_bool((end > 16)))
    else:
        return None

# Extracts the destination base-pointer operand from bulk, indexed, vector, or atomic write ops, or nil.
def xa_air_v_write_base_op(opstr, args):
    if (al_equal(opstr, "l.memset") or al_equal(opstr, "l.memcpy")):
        if pairp(args):
            return head(args)
        else:
            return None
    elif (al_equal(opstr, "l.storex") or
        al_equal(opstr, "v.store") or
        al_equal(opstr, "l.cas") or
        al_equal(opstr, "l.xadd") or
        al_equal(opstr, "l.xchg")):
        rem = (tail(args) if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))) else args)
        if pairp(rem):
            return head(rem)
        else:
            return None
    else:
        return None

# Generates an 8-byte-stepped list of field byte offsets up to a size limit for init checking.
def xa_air_v_seq_offs(off, lim, acc):
    if (off >= lim):
        return reverse(acc)
    else:
        return xa_air_v_seq_offs(al_wrap((off + 8)), lim, cons(off, acc))

# Computes required val field offsets to initialize before l.tag (or fill-only for large variable objects).
def xa_air_v_req_init_offsets(hdr):
    if ((hdr is None) or (not numberp(hdr)) or (hdr < 0) or (not al_num_eq((hdr % 8), 0))):
        return None
    else:
        kind = (hdr % 256)
        sz = al_div((hdr - (hdr % 256)), 256)
        if al_num_eq(kind, 8):
            return [8, 16]
        elif al_num_eq(kind, 24):
            return [8]
        elif al_num_eq(kind, 40):
            return [8]
        elif al_num_eq(kind, 120):
            return [8]
        elif al_num_eq(kind, 152):
            return [8]
        elif al_num_eq(kind, 168):
            return [16]
        elif al_num_eq(kind, 176):
            return [8]
        elif al_num_eq(kind, 200):
            return [8]
        elif al_num_eq(kind, 32):
            if (sz > 4096):
                return [sym("fill-only")]
            elif (sz >= 40):
                return xa_air_v_seq_offs(32, sz, None)
            else:
                return None
        elif (al_num_eq(kind, 104) or al_num_eq(kind, 232)):
            if (sz > 4096):
                return [sym("fill-only")]
            elif (sz >= 24):
                return xa_air_v_seq_offs(16, sz, None)
            else:
                return None
        else:
            return None

# Verifies that every required val field offset of an l.alloc pointer was initialized before l.tag.
def xa_air_v_check_req_offs(req, wmap, any_p, pname, fn_name, blk_name, src, errs):
    if (al_truthy(any_p) or (req is None)):
        return errs
    elif al_eq(head(req), sym("fill-only")):
        return xa_air_v_push_err(
            errs,
            fn_name,
            blk_name,
            src,
            ("Large variable-size val allocation " + (str(pname) + " requires l.alloc.fill before l.tag"))
        )
    else:
        off = head(req)
        if (not al_truthy(xa_sb_has_p(off, wmap))):
            return xa_air_v_check_req_offs(tail(req), wmap, any_p, pname, fn_name, blk_name, src, xa_air_v_push_err(
                errs,
                fn_name,
                blk_name,
                src,
                xa_cat4(
                    "l.alloc ptr ",
                    str(pname),
                    " missing val l.store init at offset ",
                    xa_cat3(str(off), " before l.tag", "")
                )
            ))
        else:
            return xa_air_v_check_req_offs(tail(req), wmap, any_p, pname, fn_name, blk_name, src, errs)

# Emits diagnostics for any l.alloc pointers left untagged at a safepoint, catch edge, or exit.
def xa_air_v_emit_untagged_errs(keys, untagged, msg_sfx, fn_name, blk_name, src, errs):
    if (keys is None):
        return errs
    else:
        k = head(keys)
        if (not al_truthy(xa_sb_has_p(k, untagged))):
            return xa_air_v_emit_untagged_errs(tail(keys), untagged, msg_sfx, fn_name, blk_name, src, errs)
        else:
            return xa_air_v_emit_untagged_errs(tail(keys), untagged, msg_sfx, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat3("l.alloc result ", str(k), msg_sfx)))

# Validates constant l.alloc/l.alloc.fill size alignment, header kind validity, and header/size agreement.
def xa_air_v_check_alloc_imm_args(opstr, args, valtbl, data_map, priv_p, fn_name, blk_name, src, errs):
    a0 = (nth(0, args) if pairp(args) else None)
    a1 = (nth(1, args) if (pairp(args) and pairp(tail(args))) else None)
    a2 = (nth(2, args) if (pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))) else None)
    is_fill = al_equal(opstr, "l.alloc.fill")
    fill_val_p = (xa_air_v_op_is_val_p(a2, valtbl, data_map) if al_truthy(is_fill) else None)
    has_sz = al_eq(xa_air_v_op_tag(a0), sym("imm-i"))
    sz = (xa_air_v_op_arg1(a0) if al_truthy(has_sz) else None)
    e1 = (
        xa_air_v_push_err(
            errs,
            fn_name,
            blk_name,
            src,
            (opstr + " constant size must be >= 8 and 8-byte aligned")
        )
        if (al_truthy(has_sz) and ((sz < 8) or (not al_num_eq((sz % 8), 0))))
        else errs
    )
    has_hdr = al_eq(xa_air_v_op_tag(a1), sym("imm-i"))
    hdr = (xa_air_v_op_arg1(a1) if al_truthy(has_hdr) else None)
    if (has_hdr is None):
        if (priv_p is None):
            return xa_air_v_push_err(
                e1,
                fn_name,
                blk_name,
                src,
                (opstr + " requires constant header in unprivileged mode")
            )
        else:
            return e1
    elif ((hdr < 0) or (not al_num_eq((hdr % 8), 0))):
        return xa_air_v_push_err(
            e1,
            fn_name,
            blk_name,
            src,
            (opstr + " constant header must be >= 0 and multiple of 8")
        )
    else:
        kind = (hdr % 256)
        hsz = al_div((hdr - kind), 256)
        ea = (
            e1
            if al_truthy(xa_air_v_hdr_kind_valid_p(kind))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, (opstr + (" unknown header kind " + str(kind))))
        )
        ea2 = (
            xa_air_v_push_err(
                ea,
                fn_name,
                blk_name,
                src,
                xa_cat4(opstr, " header kind ", str(kind), (" invalid size " + str(hsz)))
            )
            if (al_truthy(xa_air_v_hdr_kind_valid_p(kind)) and
                (not al_truthy(xa_air_v_hdr_kind_size_ok_p(kind, hsz))))
            else ea
        )
        eb = (xa_air_v_push_err(
            ea2,
            fn_name,
            blk_name,
            src,
            xa_cat4(opstr, " header size ", str(hsz), (" does not match alloc size " + str(sz)))
        ) if (al_truthy(has_sz) and (not al_num_eq(hsz, sz))) else (xa_air_v_push_err(
            ea2,
            fn_name,
            blk_name,
            src,
            (opstr + " with constant header requires matching constant size")
        ) if ((has_sz is None) and (priv_p is None)) else ea2))
        ec = (xa_air_v_push_err(
            eb,
            fn_name,
            blk_name,
            src,
            xa_cat4(opstr, " on header kind ", str(kind), " requires privileged module")
        ) if ((priv_p is None) and al_truthy(xa_air_v_hdr_kind_priv_alloc_p(kind))) else (xa_air_v_push_err(
            eb,
            fn_name,
            blk_name,
            src,
            ("l.alloc.fill not allowed on mixed-layout header kind " + str(kind))
        ) if ((priv_p is None) and al_truthy(is_fill) and al_truthy(xa_air_v_hdr_kind_no_fill_p(kind))) else eb))
        if (al_truthy(is_fill) and
            (not al_truthy(fill_val_p)) and
            (al_truthy(xa_air_v_hdr_kind_has_val_p(kind)) or (not (xa_air_v_req_init_offsets(hdr) is None)))):
            return xa_air_v_push_err(
                ec,
                fn_name,
                blk_name,
                src,
                ("l.alloc.fill on GC-scanned header kind " + (str(kind) + " requires tagged val fill operand"))
            )
        elif ((priv_p is None) and
            al_truthy(is_fill) and
            al_truthy(fill_val_p) and
            (not al_truthy(xa_air_v_hdr_kind_has_val_p(kind)))):
            return xa_air_v_push_err(
                ec,
                fn_name,
                blk_name,
                src,
                ("l.alloc.fill with tagged val fill not allowed on raw header kind " + str(kind))
            )
        else:
            return ec

# Validates writes to an untagged unprivileged allocation before `l.tag`, blocking header/OOB/raw-into-val stores.
def xa_air_v_check_untagged_store(opstr, args, st, valtbl, data_map, priv_p, fn_name, blk_name, src, emit_p, errs):
    mops = xa_air_v_mem_operands(args)
    mty = nth(0, mops)
    off_op = nth(2, mops)
    val_op = nth(3, mops)
    vty = xa_air_v_op_type(val_op, valtbl)
    val_store_ok = (
        xa_air_v_op_is_val_p(val_op, valtbl, data_map)
        if al_truthy((
            True
            if al_equal(opstr, "l.store.wb")
            else (True if (mty is None) else xa_air_v_type_is_p(mty, "val"))
        ))
        else None
    )
    hdr = head(st)
    wmap = nth(1, st)
    pref = nth(2, st)
    has_hdr = (numberp(hdr) and (al_bool((hdr >= 0)) and al_bool(al_num_eq((hdr % 8), 0))))
    kind = ((hdr % 256) if al_truthy(has_hdr) else -1)
    hsz = (al_div((hdr - kind), 256) if al_truthy(has_hdr) else 0)
    tb = (xa_air_type_bytes(mty) if (not (mty is None)) else (xa_air_type_bytes(vty) if (not (vty is None)) else 8))
    sw = (tb if (tb > 0) else 8)
    if (not al_eq(xa_air_v_op_tag(off_op), sym("imm-i"))):
        e1 = (
            xa_air_v_push_err(
                errs,
                fn_name,
                blk_name,
                src,
                (opstr + " to untagged l.alloc ptr requires constant offset")
            )
            if (al_truthy(emit_p) and (priv_p is None))
            else errs
        )
        return cons(st, e1)
    else:
        off = xa_air_v_op_arg1(off_op)
        if ((priv_p is None) and al_truthy(has_hdr) and ((off < 8) or ((off + sw) > hsz))):
            e1 = (
                xa_air_v_push_err(
                    errs,
                    fn_name,
                    blk_name,
                    src,
                    xa_cat4(opstr, " to untagged l.alloc ptr offset ", str(off), " out of payload bounds")
                )
                if al_truthy(emit_p)
                else errs
            )
            return cons(st, e1)
        elif (al_truthy(has_hdr) and al_truthy(xa_air_v_hdr_range_hits_val_p(kind, hsz, off, sw))):
            if (al_truthy(val_store_ok) and al_num_eq(sw, 8) and al_num_eq((off % 8), 0)):
                return cons([hdr, xa_sb_put(off, True, wmap), pref], errs)
            else:
                e1 = (
                    xa_air_v_push_err(
                        errs,
                        fn_name,
                        blk_name,
                        src,
                        xa_cat4(
                            opstr,
                            " non-val or unaligned write to GC-scanned offset ",
                            str(off),
                            " of untagged l.alloc ptr"
                        )
                    )
                    if (al_truthy(emit_p) and (priv_p is None))
                    else errs
                )
                return cons([hdr, xa_air_v_set_del(off, wmap), pref], e1)
        elif ((priv_p is None) and al_truthy(has_hdr) and al_num_eq(kind, 104) and (off < 16)):
            if (al_num_eq(off, 8) and
                al_num_eq(sw, 8) and
                al_truthy(xa_air_v_type_is_p(vty, "i64")) and
                al_eq(xa_air_v_op_tag(val_op), sym("imm-i")) and
                (xa_air_v_op_arg1(val_op) >= 0) and
                (xa_air_v_op_arg1(val_op) <= al_div((hsz - 16), 8))):
                return cons([hdr, xa_sb_put(sym("vec-len-ok"), True, wmap), pref], errs)
            else:
                e1 = (
                    xa_air_v_push_err(
                        errs,
                        fn_name,
                        blk_name,
                        src,
                        (opstr + " to untagged vec length at offset 8 must be constant i64 in 0..(sz-16)/8")
                    )
                    if al_truthy(emit_p)
                    else errs
                )
                return cons([hdr, xa_air_v_set_del(sym("vec-len-ok"), wmap), pref], e1)
        elif al_truthy(val_store_ok):
            return cons([hdr, xa_sb_put(off, True, wmap), pref], errs)
        else:
            return cons(st, errs)

# Steps through one block tracking untagged `l.alloc` pointers and checking pre-`l.tag` init and safepoint safety.
def xa_air_v_step_alloc_insts(insts, i, n, rstk, untagged, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, errs):
    if (i >= n):
        return [rstk, untagged, errs]
    else:
        inst = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(inst)
        opstr = str(op)
        args = xa_air_inst_args(inst)
        dsts = xa_air_inst_dsts(inst)
        src = xa_air_inst_src(inst)
        flags = xa_air_v_op_flags(xa_air_op_info(op))
        sp_p = xa_air_v_is_safepoint_p(inst, fn_map, priv_p)
        if (al_equal(opstr, "l.alloc") or al_equal(opstr, "l.alloc.fill")):
            e0 = (
                xa_air_v_check_alloc_imm_args(opstr, args, valtbl, data_map, priv_p, fn_name, blk_name, src, errs)
                if al_truthy(emit_p)
                else errs
            )
            e1 = (
                xa_air_v_emit_untagged_errs(ordered_vars, untagged, " not tagged with l.tag before safepoint", fn_name, blk_name, src, e0)
                if (al_truthy(emit_p) and (al_len(untagged) > 0))
                else e0
            )
            u1 = ({} if al_truthy(sp_p) else untagged)
            hdr = (
                xa_air_v_op_arg1(nth(1, args))
                if (pairp(args) and pairp(tail(args)) and al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")))
                else None
            )
            prefilled = (
                (
                    (
                        (xa_air_v_op_is_val_p(nth(2, args), valtbl, data_map) if pairp(tail(tail(args))) else None)
                        if pairp(tail(args))
                        else None
                    )
                    if pairp(args)
                    else None
                )
                if al_equal(opstr, "l.alloc.fill")
                else None
            )
            u2 = (xa_sb_put(xa_air_v_dst_name(head(dsts)), [hdr, {}, prefilled], u1) if pairp(dsts) else u1)
            return xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, rstk, u2, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, e1)
        elif (al_equal(opstr, "l.store") or
            al_equal(opstr, "l.store.vol") or
            al_equal(opstr, "l.store.rel") or
            al_equal(opstr, "l.store.sc") or
            al_equal(opstr, "l.store.wb")):
            mops = xa_air_v_mem_operands(args)
            base_op = nth(1, mops)
            bnm = (xa_air_v_op_arg1(base_op) if al_eq(xa_air_v_op_tag(base_op), sym("var")) else None)
            st = (None if (bnm is None) else xa_sb_get_val(bnm, untagged))
            if (st is None):
                return xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, rstk, untagged, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, errs)
            else:
                sr = xa_air_v_check_untagged_store(opstr, args, st, valtbl, data_map, priv_p, fn_name, blk_name, src, emit_p, errs)
                u1 = xa_sb_put(bnm, head(sr), untagged)
                return xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, rstk, u1, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, tail(sr))
        elif al_equal(opstr, "l.tag"):
            p_op = (head(args) if pairp(args) else None)
            t_op = (nth(1, args) if (pairp(args) and pairp(tail(args))) else None)
            pname = (xa_air_v_op_arg1(p_op) if al_eq(xa_air_v_op_tag(p_op), sym("var")) else None)
            st = (None if (pname is None) else xa_sb_get_val(pname, untagged))
            e1 = (
                errs
                if ((emit_p is None) or (st is None))
                else (
                    lambda hdr:
                        (
                            lambda e_tag:
                                (
                                    lambda e_vlen:
                                        (
                                            lambda req:
                                                xa_air_v_check_req_offs(req, nth(1, st), nth(2, st), pname, fn_name, blk_name, src, e_vlen)
                                        )((None if al_truthy(nth(2, st)) else xa_air_v_req_init_offsets(hdr)))
                                )((
                                        xa_air_v_push_err(
                                            e_tag,
                                            fn_name,
                                            blk_name,
                                            src,
                                            ("vec allocation " + (str(pname) + " missing valid i64 length store at offset 8 before l.tag"))
                                        )
                                        if ((priv_p is None) and
                                            numberp(hdr) and
                                            (hdr >= 0) and
                                            al_num_eq((hdr % 8), 0) and
                                            al_num_eq((hdr % 256), 104) and
                                            (not al_truthy(xa_sb_has_p(sym("vec-len-ok"), nth(1, st)))))
                                        else e_tag
                                    ))
                        )((
                                (
                                    lambda kind:
                                        (
                                            lambda exp_tg:
                                                (
                                                    lambda got_tg:
                                                        (
                                                            errs
                                                            if al_num_eq(got_tg, exp_tg)
                                                            else xa_air_v_push_err(
                                                                errs,
                                                                fn_name,
                                                                blk_name,
                                                                src,
                                                                xa_cat5(
                                                                    "l.tag tag ",
                                                                    str(got_tg),
                                                                    " does not match header kind ",
                                                                    str(kind),
                                                                    (" (expected " + (str(exp_tg) + ")"))
                                                                )
                                                            )
                                                        )
                                                )(xa_air_v_op_arg1(t_op))
                                        )(xa_air_v_hdr_kind_tag(kind))
                                )((hdr % 256))
                                if (numberp(hdr) and
                                    (hdr >= 0) and
                                    al_num_eq((hdr % 8), 0) and
                                    al_eq(xa_air_v_op_tag(t_op), sym("imm-i")))
                                else errs
                            ))
                )(head(st))
            )
            u1 = (untagged if (pname is None) else xa_air_v_set_del(pname, untagged))
            return xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, rstk, u1, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, e1)
        else:
            wbase = (xa_air_v_write_base_op(opstr, args) if (al_truthy(emit_p) and (priv_p is None)) else None)
            e0 = (
                xa_air_v_push_err(
                    errs,
                    fn_name,
                    blk_name,
                    src,
                    xa_cat3("Illegal ", opstr, " on untagged l.alloc ptr before l.tag")
                )
                if ((not (wbase is None)) and
                    al_eq(xa_air_v_op_tag(wbase), sym("var")) and
                    al_truthy(xa_sb_has_p(xa_air_v_op_arg1(wbase), untagged)))
                else errs
            )
            is_ce = (al_bool((not al_num_eq((flags & 128), 0))) or al_equal(opstr, "h.catch.enter"))
            in_catch = al_bool((not (xa_air_v_stack_catch_frame(rstk) is None)))
            is_catch_call = (xa_air_v_any_call_op_p(opstr) if al_truthy(in_catch) else None)
            e1 = (
                xa_air_v_emit_untagged_errs(ordered_vars, untagged, (
                    " not tagged with l.tag before catch handler edge"
                    if (al_truthy(is_ce) or al_truthy(is_catch_call))
                    else " not tagged with l.tag before safepoint"
                ), fn_name, blk_name, src, e0)
                if (al_truthy(emit_p) and
                    (al_truthy(sp_p) or al_truthy(is_ce) or al_truthy(is_catch_call)) and
                    (al_len(untagged) > 0))
                else e0
            )
            nr = (cons([sym("catch"), None, 0, 0], rstk) if al_truthy(is_ce) else ((
                tail(rstk)
                if (pairp(rstk) and pairp(head(rstk)) and al_eq(head(head(rstk)), sym("catch")))
                else rstk
            ) if ((not al_num_eq((flags & 256), 0)) or al_equal(opstr, "h.catch.exit")) else (cons(sym("arena"), rstk) if ((not al_num_eq((flags & 32), 0)) or al_equal(opstr, "h.arena.enter")) else ((tail(rstk) if (pairp(rstk) and al_eq(head(rstk), sym("arena"))) else rstk) if ((not al_num_eq((flags & 64), 0)) or al_equal(opstr, "h.arena.exit")) else rstk))))
            u1 = ({} if al_truthy(sp_p) else xa_air_v_set_del_dsts(dsts, untagged))
            return xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, nr, u1, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, e1)

# Intersects two initialized-offset maps so only offsets written on all incoming paths stay proven.
def xa_air_v_alloc_merge_wmap_loop(offs, w1, w2, acc):
    if (offs is None):
        return acc
    else:
        off = head(offs)
        if (al_truthy(xa_sb_has_p(off, w1)) and al_truthy(xa_sb_has_p(off, w2))):
            return xa_air_v_alloc_merge_wmap_loop(tail(offs), w1, w2, xa_sb_put(off, True, acc))
        else:
            return xa_air_v_alloc_merge_wmap_loop(tail(offs), w1, w2, acc)

# Tests equality between two initialized-offset sets for allocation dataflow convergence.
def xa_air_v_alloc_wmap_eq_p(w1, w2):
    n1 = al_len(w1)
    n2 = al_len(w2)
    if (not al_num_eq(n1, n2)):
        return None
    elif al_num_eq(n1, 0):
        return True
    else:
        return al_bool(al_num_eq(al_len(xa_air_v_alloc_merge_wmap_loop(map_keys(w1), w1, w2, {})), n1))

# Merges two (hdr wmap prefilled) tracking records for the same untagged allocation at a CFG join.
def xa_air_v_alloc_merge_one(st1, st2):
    hdr = (head(st1) if al_equal(head(st1), head(st2)) else None)
    w1 = nth(1, st1)
    w2 = nth(1, st2)
    w = xa_air_v_alloc_merge_wmap_loop(map_keys(w1), w1, w2, {})
    anyp = (nth(2, st2) if al_truthy(nth(2, st1)) else None)
    return [hdr, w, anyp]

# Joins two untagged-allocation maps at a merge point, combining records for shared pointers.
def xa_air_v_alloc_merge_loop(keys, u1, u2, acc):
    if (keys is None):
        return acc
    else:
        k = head(keys)
        s1 = xa_sb_get_val(k, u1)
        s2 = xa_sb_get_val(k, u2)
        if ((s1 is None) and (s2 is None)):
            return xa_air_v_alloc_merge_loop(tail(keys), u1, u2, acc)
        elif (s1 is None):
            return xa_air_v_alloc_merge_loop(tail(keys), u1, u2, xa_sb_put(k, s2, acc))
        elif (s2 is None):
            return xa_air_v_alloc_merge_loop(tail(keys), u1, u2, xa_sb_put(k, s1, acc))
        else:
            return xa_air_v_alloc_merge_loop(tail(keys), u1, u2, xa_sb_put(k, xa_air_v_alloc_merge_one(s1, s2), acc))

# Checks key-by-key equality between two untagged-allocation tracking maps of equal size.
def xa_air_v_alloc_eq_loop(keys, u1, u2):
    if (keys is None):
        return True
    else:
        k = head(keys)
        s1 = xa_sb_get_val(k, u1)
        s2 = xa_sb_get_val(k, u2)
        if ((s1 is None) and (s2 is None)):
            return xa_air_v_alloc_eq_loop(tail(keys), u1, u2)
        elif ((s1 is None) or (s2 is None)):
            return None
        else:
            if (al_equal(head(s1), head(s2)) and
                al_equal(nth(2, s1), nth(2, s2)) and
                al_truthy(xa_air_v_alloc_wmap_eq_p(nth(1, s1), nth(1, s2)))):
                return xa_air_v_alloc_eq_loop(tail(keys), u1, u2)
            else:
                return None

# Tests whether two untagged-allocation maps are identical for fixpoint termination.
def xa_air_v_alloc_eq_p(u1, u2, ordered_vars):
    n1 = (0 if (u1 is None) else al_len(u1))
    n2 = (0 if (u2 is None) else al_len(u2))
    if (not al_num_eq(n1, n2)):
        return None
    elif al_num_eq(n1, 0):
        return True
    else:
        return xa_air_v_alloc_eq_loop(map_keys(u1), u1, u2)

# Transfers untagged-allocation tracking state from CFG edge arguments into successor block parameters.
def xa_air_v_alloc_edge_params(arg_ops, params, uout, acc):
    if ((arg_ops is None) or (params is None)):
        return acc
    else:
        aop = head(arg_ops)
        pname = xa_air_v_param_name(head(params))
        if al_eq(xa_air_v_op_tag(aop), sym("var")):
            st = xa_sb_get_val(xa_air_v_op_arg1(aop), uout)
            if (st is None):
                return xa_air_v_alloc_edge_params(tail(arg_ops), tail(params), uout, acc)
            else:
                return xa_air_v_alloc_edge_params(tail(arg_ops), tail(params), uout, xa_sb_put(pname, st, acc))
        else:
            return xa_air_v_alloc_edge_params(tail(arg_ops), tail(params), uout, acc)

# Propagates untagged-allocation tracking across outgoing CFG edges, enqueuing successors on changes.
def xa_air_v_alloc_prop_edges(edges, uout, blocks, uin_m, wl, in_wl, ordered_vars):
    if (edges is None):
        return [uin_m, wl, in_wl]
    else:
        ed = head(edges)
        tb = head(ed)
        arg_ops = nth(1, ed)
        tparams = xa_air_blk_params(xa_air_v_blk_at(blocks, tb))
        uclean = xa_air_v_set_del_params(tparams, uout)
        edge_u = xa_air_v_alloc_edge_params(arg_ops, tparams, uout, uclean)
        old_h = xa_sb_get(tb, uin_m)
        new_u = (edge_u if (old_h is None) else (edge_u if ((tail(old_h) is None) or al_num_eq(al_len(tail(old_h)), 0)) else (tail(old_h) if ((edge_u is None) or al_num_eq(al_len(edge_u), 0)) else xa_air_v_alloc_merge_loop(map_keys(edge_u), tail(old_h), edge_u, tail(old_h)))))
        changed = (
            al_bool((old_h is None)) or
            al_bool((not al_truthy(xa_air_v_alloc_eq_p(tail(old_h), new_u, ordered_vars))))
        )
        wp = (xa_air_v_wl_push(tb, wl, in_wl) if al_truthy(changed) else cons(wl, in_wl))
        return xa_air_v_alloc_prop_edges(tail(edges), uout, blocks, xa_sb_put(tb, new_u, uin_m), head(wp), tail(wp), ordered_vars)

# Forward fixpoint dataflow tracking untagged l.alloc pointers and initialized offsets across blocks.
def xa_air_v_alloc_df_loop(wl, in_wl, blocks, blkidx, rstack_m, uin_m, valtbl, data_map, fn_map, priv_p, ordered_vars):
    if (wl is None):
        return uin_m
    else:
        b = head(wl)
        rem_wl = tail(wl)
        rem_iwl = xa_air_v_set_del(b, in_wl)
        rh = xa_sb_get(b, rstack_m)
        rstk = (None if (rh is None) else tail(rh))
        blk = xa_air_v_blk_at(blocks, b)
        insts = xa_air_blk_insts(blk)
        ui = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, uin_m))
        sres = xa_air_v_step_alloc_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ui, valtbl, data_map, fn_map, priv_p, ordered_vars, None, None, None, None)
        uout = nth(1, sres)
        term = xa_air_blk_term(blk)
        tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
        r1 = xa_air_v_alloc_prop_edges(tedges, uout, blocks, uin_m, rem_wl, rem_iwl, ordered_vars)
        return xa_air_v_alloc_df_loop(nth(1, r1), nth(2, r1), blocks, blkidx, rstack_m, head(r1), valtbl, data_map, fn_map, priv_p, ordered_vars)

# Identifies function-exiting terminators (ret, trap, h.catch-ret, tailcalls) where untagged allocs are forbidden.
def xa_air_v_alloc_exit_term_p(top):
    return (
        True
        if al_equal(top, "ret")
        else (
            True
            if al_equal(top, "trap")
            else (True if al_equal(top, "h.catch-ret") else xa_air_v_tailcall_op_p(top))
        )
    )

# Emits final allocation-initialization and untagged-pointer diagnostics across all blocks.
def xa_air_v_alloc_emit_blks(blocks, b, nb, rpo_num, rstack_m, uin_m, valtbl, data_map, fn_map, priv_p, ordered_vars, fn_name, errs):
    if (b >= nb):
        return errs
    else:
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        rh = xa_sb_get(b, rstack_m)
        rstk = (None if (rh is None) else tail(rh))
        ui = (
            {}
            if (not al_truthy(xa_sb_has_p(b, rpo_num)))
            else (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, uin_m))
        )
        sres = xa_air_v_step_alloc_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ui, valtbl, data_map, fn_map, priv_p, ordered_vars, True, fn_name, bname, errs)
        uout = nth(1, sres)
        e1 = nth(2, sres)
        term = xa_air_blk_term(blk)
        if ((not (term is None)) and
            al_truthy(xa_air_v_alloc_exit_term_p(str(xa_air_term_op(term)))) and
            (al_len(uout) > 0)):
            return xa_air_v_alloc_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, uin_m, valtbl, data_map, fn_map, priv_p, ordered_vars, fn_name, xa_air_v_emit_untagged_errs(ordered_vars, uout, (" not tagged with l.tag before " + str(xa_air_term_op(term))), fn_name, bname, xa_air_term_src(term), e1))
        else:
            return xa_air_v_alloc_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, uin_m, valtbl, data_map, fn_map, priv_p, ordered_vars, fn_name, e1)

# Seeds the entry block's Rule P1 live-pointer set with any ptr-typed function or entry-block parameters.
def xa_air_v_seed_ptr_params(params, valtbl, acc):
    if (params is None):
        return acc
    else:
        p = head(params)
        nm = xa_air_v_param_name(p)
        ty = xa_air_v_param_type(p)
        vty = xa_air_v_val_type(nm, valtbl)
        nacc = (
            xa_sb_put(nm, True, acc)
            if (al_truthy(xa_air_v_type_is_p(ty, "ptr")) or al_truthy(xa_air_v_type_is_p(vty, "ptr")))
            else acc
        )
        return xa_air_v_seed_ptr_params(tail(params), valtbl, nacc)

# Runs Rule P1 safepoint checking and/or l.alloc -> init -> l.tag verification as gated by flags.
def xa_air_v_check_p1_and_alloc_ext(fn, rpo_num, rstack_m, data_map, fn_map, priv_p, ordered_vars, do_p1, do_alloc, errs):
    blocks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blocks)
    blkidx = xa_air_fn_blkidx(fn)
    valtbl = xa_air_fn_valtbl(fn)
    fn_name = xa_air_fn_name(fn)
    e1 = (
        errs
        if (do_p1 is None)
        else (
            lambda p1_b0_in0:
                (
                    lambda p1_b0_in:
                        (
                            lambda p1res:
                                xa_air_v_p1_emit_blks(blocks, 0, nb, rpo_num, rstack_m, head(p1res), tail(p1res), blkidx, fn_map, priv_p, ordered_vars, fn_name, errs)
                        )(xa_air_v_p1_df_loop([0], xa_sb_put(0, True, {}), blocks, blkidx, rstack_m, xa_sb_put(0, p1_b0_in, {}), xa_sb_put(0, {}, {}), fn_map, priv_p, ordered_vars))
                )((
                        xa_air_v_seed_ptr_params(xa_air_blk_params(xa_air_v_blk_at(blocks, 0)), valtbl, p1_b0_in0)
                        if (nb > 0)
                        else p1_b0_in0
                    ))
        )(xa_air_v_seed_ptr_params(xa_air_fn_params(fn), valtbl, {}))
    )
    if (do_alloc is None):
        return e1
    else:
        uin_m = xa_air_v_alloc_df_loop([0], xa_sb_put(0, True, {}), blocks, blkidx, rstack_m, xa_sb_put(0, {}, {}), valtbl, data_map, fn_map, priv_p, ordered_vars)
        return xa_air_v_alloc_emit_blks(blocks, 0, nb, rpo_num, rstack_m, uin_m, valtbl, data_map, fn_map, priv_p, ordered_vars, fn_name, e1)

# Runs both Rule P1 and allocation-lifecycle verification unconditionally on a function.
def xa_air_v_check_p1_and_alloc(fn, rpo_num, rstack_m, fn_map, priv_p, ordered_vars, errs):
    return xa_air_v_check_p1_and_alloc_ext(fn, rpo_num, rstack_m, {}, fn_map, priv_p, ordered_vars, True, True, errs)

# Tests whether an SSA variable or its h.refine root has been consumed by an in-place reuse op.
def xa_air_v_var_consumed_p(vn, consumed, valtbl, blocks):
    root = xa_air_v_refine_root(vn, valtbl, blocks, {}, 0)
    return al_or(xa_sb_has_p(vn, consumed), lambda: xa_sb_has_p(root, consumed))

# Emits diagnostics when an instruction or terminator reads a value already consumed by a reuse op.
def xa_air_v_check_consumed_vars(vars, consumed, valtbl, blocks, emit_p, fn_name, blk_name, src, errs):
    if ((emit_p is None) or (vars is None)):
        return errs
    else:
        vn = head(vars)
        if (xa_air_v_var_consumed_p(vn, consumed, valtbl, blocks) is None):
            return xa_air_v_check_consumed_vars(tail(vars), consumed, valtbl, blocks, emit_p, fn_name, blk_name, src, errs)
        else:
            return xa_air_v_check_consumed_vars(tail(vars), consumed, valtbl, blocks, emit_p, fn_name, blk_name, src, xa_air_v_push_err(
                errs,
                fn_name,
                blk_name,
                src,
                ("Use of consumed value " + (str(vn) + " after reuse op"))
            ))

# Increments root SSA use counts for each variable operand after resolving through h.refine chains.
def xa_air_v_inc_use_vars(vars, valtbl, blocks, uses_m):
    if (vars is None):
        return uses_m
    else:
        root = xa_air_v_refine_root(head(vars), valtbl, blocks, {}, 0)
        cur = xa_sb_get_val(root, uses_m)
        nuses = xa_sb_put(root, (1 if (cur is None) else al_wrap((cur + 1))), uses_m)
        return xa_air_v_inc_use_vars(tail(vars), valtbl, blocks, nuses)

# Tallies non-h.refine root SSA uses across all instructions in a block for single-use uniqueness checks.
def xa_air_v_count_uses_insts(insts, i, n, valtbl, blocks, uses_m):
    if (i >= n):
        return uses_m
    else:
        inst = xa_air_v_inst_at(insts, i)
        opstr = str(xa_air_inst_op(inst))
        nuses = (
            uses_m
            if al_equal(opstr, "h.refine")
            else xa_air_v_inc_use_vars(xa_air_v_inst_vars(inst), valtbl, blocks, uses_m)
        )
        return xa_air_v_count_uses_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nuses)

# Computes total root SSA use counts across all blocks' instructions and terminators in a function.
def xa_air_v_count_fn_uses(blocks, b, nb, valtbl, uses_m):
    if (b >= nb):
        return uses_m
    else:
        blk = xa_air_v_blk_at(blocks, b)
        insts = xa_air_blk_insts(blk)
        u1 = xa_air_v_count_uses_insts(insts, 0, xa_air_v_ninsts(insts), valtbl, blocks, uses_m)
        term = xa_air_blk_term(blk)
        u2 = (u1 if (term is None) else xa_air_v_inc_use_vars(xa_air_v_term_vars(term), valtbl, blocks, u1))
        return xa_air_v_count_fn_uses(blocks, al_wrap((b + 1)), nb, valtbl, u2)

# Verifies consuming reuse ops (unique non-constant single-use operand, no same-inst reuse) and tracks consumed roots.
def xa_air_v_step_consume_insts(insts, i, n, rstk, consumed, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, errs, houts):
    if (i >= n):
        return [rstk, consumed, errs, houts]
    else:
        inst = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(inst)
        opstr = str(op)
        flags = xa_air_v_op_flags(xa_air_op_info(op))
        args = xa_air_inst_args(inst)
        dsts = xa_air_inst_dsts(inst)
        src = xa_air_inst_src(inst)
        e1 = xa_air_v_check_consumed_vars(xa_air_v_inst_vars(inst), consumed, valtbl, blocks, emit_p, fn_name, blk_name, src, errs)
        is_cons = xa_air_v_is_consuming_p(inst)
        cargs = (
            tail(args)
            if ((al_equal(opstr, "call.rt") or
                    al_equal(opstr, "tailcall.rt") or
                    al_equal(opstr, "call") or
                    al_equal(opstr, "call.u") or
                    al_equal(opstr, "tailcall")) and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))
            else args
        )
        e2 = (
            (
                (
                    lambda xnm:
                        (
                            lambda ea:
                                (
                                    lambda rest_vars:
                                        (
                                            lambda eb:
                                                (
                                                    lambda root:
                                                        (
                                                            lambda uc:
                                                                (
                                                                    xa_air_v_push_err(
                                                                        eb,
                                                                        fn_name,
                                                                        blk_name,
                                                                        src,
                                                                        ("Consuming reuse op requires single-use unique operand on " + (str(xnm) + (" (uses=" + (str(uc) + ")"))))
                                                                    )
                                                                    if (uc > 1)
                                                                    else eb
                                                                )
                                                        )((lambda u: (0 if (u is None) else u))(xa_sb_get_val(root, uses_m)))
                                                )(xa_air_v_refine_root(xnm, valtbl, blocks, {}, 0))
                                        )((
                                                xa_air_v_push_err(
                                                    ea,
                                                    fn_name,
                                                    blk_name,
                                                    src,
                                                    ("Consumed value " + (str(xnm) + " reused in same instruction args"))
                                                )
                                                if al_truthy(xa_air_v_in_list_p(xnm, rest_vars))
                                                else ea
                                            ))
                                )(xa_air_v_collect_vars_wl(tail(cargs), None))
                        )((
                                e1
                                if (al_truthy(xa_air_v_chain_has_fact_loop(xnm, "unique", valtbl, blocks, {}, 0)) and
                                    (xa_air_v_val_const_origin_loop(xnm, valtbl, blocks, {}, 0) is None))
                                else xa_air_v_push_err(
                                    e1,
                                    fn_name,
                                    blk_name,
                                    src,
                                    ("Consuming reuse op requires unique non-constant operand on " + str(xnm))
                                )
                            ))
                )(xa_air_v_op_arg1(head(cargs)))
                if (pairp(cargs) and al_eq(xa_air_v_op_tag(head(cargs)), sym("var")))
                else xa_air_v_push_err(e1, fn_name, blk_name, src, "Consuming reuse op requires var as first operand")
            )
            if (al_truthy(emit_p) and al_truthy(is_cons))
            else e1
        )
        c1 = xa_air_v_set_del_dsts(dsts, consumed)
        c2 = (
            (
                lambda xnm:
                    (
                        lambda root:
                            xa_sb_put(root, True, xa_sb_put(xnm, True, c1))
                    )(xa_air_v_refine_root(xnm, valtbl, blocks, {}, 0))
            )(xa_air_v_op_arg1(head(cargs)))
            if (al_truthy(is_cons) and pairp(cargs) and al_eq(xa_air_v_op_tag(head(cargs)), sym("var")))
            else c1
        )
        cf = xa_air_v_stack_catch_frame(rstk)
        nh1 = (
            cons([[[nth(1, cf), None, True]], c2], houts)
            if ((not (cf is None)) and (not (nth(1, cf) is None)) and al_truthy(xa_air_v_any_call_op_p(opstr)))
            else houts
        )
        if ((not al_num_eq((flags & 128), 0)) or al_equal(opstr, "h.catch.enter")):
            hes = xa_air_v_inst_handler_edges_args(args, blkidx, None)
            hid = (head(head(hes)) if pairp(hes) else None)
            return xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, cons([sym("catch"), hid, 0, 0], rstk), c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, cons([hes, c2], nh1))
        elif ((not al_num_eq((flags & 256), 0)) or al_equal(opstr, "h.catch.exit")):
            nr = (
                tail(rstk)
                if (pairp(rstk) and pairp(head(rstk)) and al_eq(head(head(rstk)), sym("catch")))
                else rstk
            )
            return xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, nr, c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, nh1)
        elif ((not al_num_eq((flags & 32), 0)) or al_equal(opstr, "h.arena.enter")):
            return xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, cons(sym("arena"), rstk), c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, nh1)
        elif ((not al_num_eq((flags & 64), 0)) or al_equal(opstr, "h.arena.exit")):
            nr = (tail(rstk) if (pairp(rstk) and al_eq(head(rstk), sym("arena"))) else rstk)
            return xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, nr, c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, nh1)
        else:
            return xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, rstk, c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, nh1)

# Propagates consumed-value status from CFG edge arguments to successor block parameters.
def xa_air_v_consume_edge_params(arg_ops, params, cout, valtbl, blocks, acc):
    if ((arg_ops is None) or (params is None)):
        return acc
    else:
        aop = head(arg_ops)
        pname = xa_air_v_param_name(head(params))
        if (al_eq(xa_air_v_op_tag(aop), sym("var")) and
            al_truthy(xa_air_v_var_consumed_p(xa_air_v_op_arg1(aop), cout, valtbl, blocks))):
            return xa_air_v_consume_edge_params(tail(arg_ops), tail(params), cout, valtbl, blocks, xa_sb_put(pname, True, acc))
        else:
            return xa_air_v_consume_edge_params(tail(arg_ops), tail(params), cout, valtbl, blocks, acc)

# Propagates the may-be-consumed value set along outgoing CFG edges, enqueuing successors on growth.
def xa_air_v_consume_prop(edges, cout, blocks, cin_m, wl, in_wl, valtbl, ordered_vars):
    if (edges is None):
        return [cin_m, wl, in_wl]
    else:
        ed = head(edges)
        tb = head(ed)
        arg_ops = nth(1, ed)
        tparams = xa_air_blk_params(xa_air_v_blk_at(blocks, tb))
        cclean = xa_air_v_set_del_params(tparams, cout)
        edge_c = xa_air_v_consume_edge_params(arg_ops, tparams, cout, valtbl, blocks, cclean)
        old_h = xa_sb_get(tb, cin_m)
        new_c = (edge_c if (old_h is None) else xa_air_v_set_union(tail(old_h), edge_c, ordered_vars))
        changed = (True if (old_h is None) else xa_air_v_set_grew_p(tail(old_h), new_c))
        wp = (xa_air_v_wl_push(tb, wl, in_wl) if al_truthy(changed) else cons(wl, in_wl))
        return xa_air_v_consume_prop(tail(edges), cout, blocks, xa_sb_put(tb, new_c, cin_m), head(wp), tail(wp), valtbl, ordered_vars)

# Propagates mid-block consumed sets to catch handler targets along exception edges.
def xa_air_v_consume_prop_handlers(houts, blocks, cin_m, wl, in_wl, valtbl, ordered_vars):
    if (houts is None):
        return [cin_m, wl, in_wl]
    else:
        ho = head(houts)
        res = xa_air_v_consume_prop(head(ho), nth(1, ho), blocks, cin_m, wl, in_wl, valtbl, ordered_vars)
        return xa_air_v_consume_prop_handlers(tail(houts), blocks, head(res), nth(1, res), nth(2, res), valtbl, ordered_vars)

# Forward fixpoint dataflow computing may-be-consumed SSA values across all reachable blocks.
def xa_air_v_consume_df_loop(wl, in_wl, blocks, blkidx, rstack_m, cin_m, valtbl, ordered_vars):
    if (wl is None):
        return cin_m
    else:
        b = head(wl)
        rem_wl = tail(wl)
        rem_iwl = xa_air_v_set_del(b, in_wl)
        rh = xa_sb_get(b, rstack_m)
        rstk = (None if (rh is None) else tail(rh))
        blk = xa_air_v_blk_at(blocks, b)
        insts = xa_air_blk_insts(blk)
        ci = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, cin_m))
        sres = xa_air_v_step_consume_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ci, valtbl, blocks, blkidx, None, None, None, None, None, None)
        orstk = head(sres)
        cout = nth(1, sres)
        houts0 = nth(3, sres)
        term = xa_air_blk_term(blk)
        cf = xa_air_v_stack_catch_frame(orstk)
        houts = (
            cons([[[nth(1, cf), None, True]], cout], houts0)
            if ((not (term is None)) and
                (not (cf is None)) and
                (not (nth(1, cf) is None)) and
                al_equal(str(xa_air_term_op(term)), "h.catch-ret"))
            else houts0
        )
        tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
        p1 = xa_air_v_consume_prop(tedges, cout, blocks, cin_m, rem_wl, rem_iwl, valtbl, ordered_vars)
        p2 = xa_air_v_consume_prop_handlers(houts, blocks, head(p1), nth(1, p1), nth(2, p1), valtbl, ordered_vars)
        return xa_air_v_consume_df_loop(nth(1, p2), nth(2, p2), blocks, blkidx, rstack_m, head(p2), valtbl, ordered_vars)

# Emits final use-after-consume and reuse-precondition diagnostics across all blocks.
def xa_air_v_consume_emit_blks(blocks, b, nb, rpo_num, rstack_m, cin_m, valtbl, blkidx, uses_m, fn_name, errs):
    if (b >= nb):
        return errs
    else:
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        rh = xa_sb_get(b, rstack_m)
        rstk = (None if (rh is None) else tail(rh))
        ci = (
            {}
            if (not al_truthy(xa_sb_has_p(b, rpo_num)))
            else (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, cin_m))
        )
        sres = xa_air_v_step_consume_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ci, valtbl, blocks, blkidx, uses_m, True, fn_name, bname, errs, None)
        cout = nth(1, sres)
        e1 = nth(2, sres)
        term = xa_air_blk_term(blk)
        e2 = (
            e1
            if (term is None)
            else xa_air_v_check_consumed_vars(xa_air_v_term_vars(term), cout, valtbl, blocks, True, fn_name, bname, xa_air_term_src(term), e1)
        )
        return xa_air_v_consume_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, cin_m, valtbl, blkidx, uses_m, fn_name, e2)

# Runs consume-on-reuse dataflow and error emission using a precomputed root use-count map.
def xa_air_v_check_consume_uses(fn, rpo_num, rstack_m, ordered_vars, uses_m, errs):
    blocks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blocks)
    blkidx = xa_air_fn_blkidx(fn)
    valtbl = xa_air_fn_valtbl(fn)
    fn_name = xa_air_fn_name(fn)
    cin_m = xa_air_v_consume_df_loop([0], xa_sb_put(0, True, {}), blocks, blkidx, rstack_m, xa_sb_put(0, {}, {}), valtbl, ordered_vars)
    return xa_air_v_consume_emit_blks(blocks, 0, nb, rpo_num, rstack_m, cin_m, valtbl, blkidx, uses_m, fn_name, errs)

# Counts root SSA uses and runs full consume-on-reuse verification on a function.
def xa_air_v_check_consume(fn, rpo_num, rstack_m, ordered_vars, errs):
    blocks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blocks)
    valtbl = xa_air_fn_valtbl(fn)
    uses_m = xa_air_v_count_fn_uses(blocks, 0, nb, valtbl, {})
    return xa_air_v_check_consume_uses(fn, rpo_num, rstack_m, ordered_vars, uses_m, errs)

# Self-test helper verifying expected byte offsets and non-scanned flags for M4a privileged TC slots.
def xa_air_m4a_check_tc_slots(slots, errs):
    if (slots is None):
        return errs
    else:
        s = head(slots)
        nm = head(s)
        off = nth(1, s)
        info = xa_air_tc_slot_info(nm)
        e1 = (
            errs
            if (pairp(info) and al_equal(head(info), off) and (nth(1, info) is None))
            else cons(("tc-slot mismatch: " + nm), errs)
        )
        return xa_air_m4a_check_tc_slots(tail(slots), e1)

# Self-test helper asserting that every negative AIR test case parses cleanly but fails verification.
def xa_air_m4a_check_reject_all(cases, priv_opt, errs):
    if (cases is None):
        return errs
    else:
        c = head(cases)
        tag = head(c)
        src = nth(1, c)
        pr = xa_air_parse_str(src)
        e1 = (
            cons((tag + ": parse failed"), errs)
            if (head(pr) is None)
            else (
                lambda vr:
                    (errs if (head(vr) is None) else cons((tag + ": expected reject, got pass"), errs))
            )(xa_air_verify_mod_opts(tail(pr), priv_opt))
        )
        return xa_air_m4a_check_reject_all(tail(cases), priv_opt, e1)

# Self-test helper asserting that every positive AIR test case parses and passes verification cleanly.
def xa_air_m4a_check_pass_all(cases, priv_opt, errs):
    if (cases is None):
        return errs
    else:
        c = head(cases)
        tag = head(c)
        src = nth(1, c)
        pr = xa_air_parse_str(src)
        e1 = (
            cons(xa_cat3(tag, ": parse failed: ", str(tail(pr))), errs)
            if (head(pr) is None)
            else (
                lambda vr:
                    (
                        errs
                        if al_truthy(head(vr))
                        else cons(xa_cat3(tag, ": expected pass, got ", str(nth(1, vr))), errs)
                    )
            )(xa_air_verify_mod_opts(tail(pr), priv_opt))
        )
        return xa_air_m4a_check_pass_all(tail(cases), priv_opt, e1)

# Self-test helper asserting that every malformed AIR test case is rejected by the parser.
def xa_air_m4a_check_parse_reject(cases, errs):
    if (cases is None):
        return errs
    else:
        c = head(cases)
        tag = head(c)
        src = nth(1, c)
        pr = xa_air_parse_str(src)
        e1 = (errs if (head(pr) is None) else cons((tag + ": expected parse reject, got pass"), errs))
        return xa_air_m4a_check_parse_reject(tail(cases), e1)

# True when some verifier error string in `vr-errs` contains `needle`.
def xa_air_m4a_errs_have_p(vr_errs, needle):
    if (not pairp(vr_errs)):
        return None
    elif (stringp(head(vr_errs)) and (string_find(head(vr_errs), needle, 0) >= 0)):
        return True
    else:
        return xa_air_m4a_errs_have_p(tail(vr_errs), needle)

# Self-test helper asserting each `(tag src needle)` case is rejected with an error containing `needle`, so an
# unrelated rejection cannot mask a missing check.
def xa_air_m4a_check_reject_msg(cases, priv_opt, errs):
    if (cases is None):
        return errs
    else:
        c = head(cases)
        tag = head(c)
        pr = xa_air_parse_str(nth(1, c))
        e1 = (
            cons((tag + ": parse failed"), errs)
            if (head(pr) is None)
            else (
                lambda vr:
                    (cons((tag + ": expected reject, got pass"), errs) if al_truthy(head(vr)) else (errs if al_truthy(xa_air_m4a_errs_have_p(nth(1, vr), nth(2, c))) else cons(xa_cat3(tag, ": rejected without the expected error: ", str(nth(1, vr))), errs)))
            )(xa_air_verify_mod_opts(tail(pr), priv_opt))
        )
        return xa_air_m4a_check_reject_msg(tail(cases), priv_opt, e1)

# Raw ptr moved through memory: unprivileged rejects at the access, privileged Rule P1 poisons the reload after a
# safepoint, and a reload before any safepoint (or as a laundered i64) stays legal privileged runtime code.
def xa_air_m4a_ptr_mem_errs(errs):
    helper = "(func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))"
    sig = "(func f ((x val)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) (block entry ((x val)) "
    via_mem = (sig + "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) " + "(= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w)))")
    neg_unpriv = [
        [
            "unpriv-ptr-through-memory",
            ("(air-module m " + helper + " " + via_mem + ")"),
            "moves a raw ptr through memory"
        ],
        [
            "unpriv-ptr-loadx",
            ("(air-module m " + sig + "(= (q ptr) (l.loadx (type ptr) x (i 0) (i 8) (i 7))) " + "(= (w i64) (l.load (type i64) q (i 0))) (ret w))))"),
            "l.loadx moves a raw ptr"
        ],
        [
            "unpriv-ptr-storex",
            ("(air-module m " + sig + "(= (p ptr) (l.addr x)) (l.storex (type ptr) x (i 0) (i 8) (i 7) p) (ret (i 0)))))"),
            "l.storex moves a raw ptr"
        ]
    ]
    neg_priv = [
        [
            "p1-ptr-through-memory",
            ("(air-module m (attrs privileged) " + helper + " " + via_mem + ")"),
            "Rule P1 violation: ptr p2 used after a safepoint"
        ],
        [
            "p1-ptr-through-memory-join",
            ("(air-module m (attrs privileged) " + helper + " " + "(func f ((x val) (k i64)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) " + "(block entry ((x val) (k i64)) (= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) " + "(= (c b1) (l.eq k (i 0))) (br c sp nosp)) " + "(block sp () (= (_c val) (call helper x)) (jump j)) (block nosp () (jump j)) " + "(block j () (= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w))))"),
            "Rule P1 violation: ptr p2 used after a safepoint"
        ]
    ]
    pos_priv = [
        [
            "p1-ptr-memory-before-safepoint",
            ("(air-module m (attrs privileged) " + helper + " " + sig + "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (p2 ptr) (l.load (type ptr) x (i 8))) " + "(= (w i64) (l.load (type i64) p2 (i 0))) (= (_c val) (call helper x)) (ret w))))")
        ],
        [
            "p1-ptr-memory-laundered-i64",
            ("(air-module m (attrs privileged) " + helper + " " + sig + "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) " + "(= (w i64) (l.load (type i64) x (i 8))) (ret w))))")
        ]
    ]
    return xa_air_m4a_check_pass_all(pos_priv, True, xa_air_m4a_check_reject_msg(neg_priv, True, xa_air_m4a_check_reject_msg(neg_unpriv, None, errs)))

# Negative unprivileged-operation AIR cases.
def xa_air_m4a_neg_unpriv_cases():
    return [
        [
            "unpriv-ptr-to-i64",
            "(air-module m (func f ((p ptr)) -> (i64) (attrs (effects) (caps)) (block entry ((p ptr)) (= (r i64) (l.ptr.to.i64 p)) (ret r))))"
        ],
        [
            "unpriv-i64-to-ptr",
            "(air-module m (func f ((n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((n i64)) (= (p ptr) (l.i64.to.ptr n)) (ret p))))"
        ],
        [
            "unpriv-ptr-add",
            "(air-module m (func f ((p ptr) (n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((p ptr) (n i64)) (= (r ptr) (l.ptr.add p n)) (ret r))))"
        ],
        [
            "unpriv-val-from-i64",
            "(air-module m (func f ((n i64)) -> (val) (attrs (effects) (caps)) (block entry ((n i64)) (= (r val) (l.val.from.i64 n)) (ret r))))"
        ],
        [
            "unpriv-hp-get",
            "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hp.get)) (ret r))))"
        ],
        [
            "unpriv-hp-set",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hp.set n) (ret n))))"
        ],
        [
            "unpriv-hl-get",
            "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hl.get)) (ret r))))"
        ],
        [
            "unpriv-hl-set",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hl.set n) (ret n))))"
        ],
        [
            "unpriv-fp-get",
            "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.fp.get)) (ret r))))"
        ],
        [
            "unpriv-sym-addr",
            "(air-module m (func f () -> (i64) (attrs (effects) (caps)) (block entry () (= (r i64) (l.sym.addr (sym rt_symtab))) (ret r))))"
        ],
        [
            "unpriv-noguard",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) noguard (caps)) (block entry ((n i64)) (ret n))))"
        ],
        [
            "unpriv-entry",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (entry \"bad\") (caps)) (block entry ((n i64)) (ret n))))"
        ],
        [
            "unpriv-entry-upper",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (\"ENTRY\" \"foo\") (caps)) (block entry ((n i64)) (ret n))))"
        ],
        [
            "unpriv-tc-caps-mask",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store caps-mask n) (ret n))))"
        ],
        [
            "unpriv-tc-sandbox-store",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store sandbox n) (ret n))))"
        ],
        [
            "unpriv-tc-sandbox-index",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects read) (caps)) (block entry ((n i64)) (= (r i64) (l.tc.load sandbox n)) (ret r))))"
        ],
        [
            "unpriv-tc-neg-idx",
            "(air-module m (func f ((v val)) -> (val) (attrs (effects write) (caps)) (block entry ((v val)) (l.tc.store extra-args (i -2) v) (ret v))))"
        ],
        [
            "unpriv-tc-oob-idx",
            "(air-module m (func f () -> (val) (attrs (effects read) (caps)) (block entry () (= (v val) (l.tc.load extra-args (i 1024))) (ret v))))"
        ],
        [
            "unpriv-tc-dyn-idx",
            "(air-module m (func f ((dyn_i i64)) -> (val) (attrs (effects read) (caps)) (block entry ((dyn_i i64)) (= (v val) (l.tc.load extra-args dyn_i)) (ret v))))"
        ],
        [
            "unpriv-alloca",
            "(air-module m (func f () -> (ptr) (attrs (effects) (caps)) (block entry () (= (p ptr) (l.alloca (i 16))) (ret p))))"
        ],
        [
            "unpriv-icache-flush",
            "(air-module m (func f ((a i64) (n i64)) -> (i64) (attrs (effects sync) (caps)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))"
        ]
    ]

# Negative privileged-operation AIR cases. (part a).
def xa_air_m4a_neg_priv_cases_a():
    return [
        [
            "p1-i64-to-ptr",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (a i64)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (a i64))\n                      (= (p ptr) (l.i64.to.ptr a))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
        ],
        [
            "p1-ptr-param",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
        ],
        [
            "p1-ptr-add-param",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.ptr.add p (i 8)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))"
        ],
        [
            "p1-load-ptr",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.load ptr p (i 0)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))"
        ],
        [
            "priv-tc-scalar-idx",
            "(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((n i64))\n                      (l.tc.store gc-minor-cnt (i 0) n)\n                      (ret n))))"
        ],
        [
            "priv-tc-mv-oob",
            "(air-module m (attrs privileged)\n                  (func f () -> (val)\n                    (attrs (effects read) (caps))\n                    (block entry ()\n                      (= (v val) (l.tc.load val mv-roots (i 4)))\n                      (ret v))))"
        ],
        [
            "bad-sym-addr-imm",
            "(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sym.addr (i 42)))\n                      (ret r))))"
        ],
        [
            "bad-ptr-to-i64",
            "(air-module m (attrs privileged)\n                  (func f ((a i64)) -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ((a i64))\n                      (= (r i64) (l.ptr.to.i64 a))\n                      (ret r))))"
        ],
        [
            "bad-sys-arg-val",
            "(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((x val))\n                      (= (r i64) (l.sys write x))\n                      (ret r))))"
        ],
        [
            "bad-sys-too-many",
            "(air-module m (attrs privileged)\n                  (func f ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64))\n                      (= (r i64) (l.sys write a b c d e g extra))\n                      (ret r))))"
        ],
        [
            "bad-sys-bogus",
            "(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sys bogus_sys))\n                      (ret r))))"
        ],
        [
            "bad-memcpy-arg",
            "(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((p ptr))\n                      (l.memcpy p p p)\n                      (ret (i 0)))))"
        ],
        [
            "bad-memcpy-val",
            "(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((x val))\n                      (l.memcpy x x (i 4))\n                      (ret (i 0)))))"
        ]
    ]

# Negative privileged-operation AIR cases. (part b).
def xa_air_m4a_neg_priv_cases_b():
    return [
        [
            "bad-memset-arg",
            "(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((p ptr))\n                      (l.memset p p (i 8))\n                      (ret (i 0)))))"
        ],
        [
            "bad-memset-data",
            "(air-module m (attrs privileged)\n                  (data d string \"abc\")\n                  (func f () -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ()\n                      (l.memset (data d) (i 65) (i 4))\n                      (ret (i 0)))))"
        ],
        [
            "dup-entry-alias",
            "(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 1))))\n                  (func f2 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 2)))))"
        ],
        [
            "entry-fn-collision",
            "(air-module m (attrs privileged)\n                  (func foo () -> (i64) (attrs (effects)) (block entry () (ret (i 1))))\n                  (func bar () -> (i64) (attrs (effects) (entry \"foo\")) (block entry () (ret (i 2)))))"
        ],
        [
            "entry-reserved-collision",
            "(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"_start\")) (block entry () (ret (i 1)))))"
        ],
        [
            "bad-alloca-zero",
            "(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 0))) (ret p))))"
        ],
        [
            "bad-alloca-too-big",
            "(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 99999))) (ret p))))"
        ],
        [
            "bad-alloca-dyn",
            "(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (ptr) (attrs (effects)) (block entry ((n i64)) (= (p ptr) (l.alloca n)) (ret p))))"
        ],
        [
            "bad-alloca-dst-i64",
            "(air-module m (attrs privileged)\n                  (func f () -> (i64) (attrs (effects)) (block entry () (= (p i64) (l.alloca (i 16))) (ret p))))"
        ],
        [
            "bad-icache-arg0-ptr",
            "(air-module m (attrs privileged)\n                  (func f ((p ptr) (n i64)) -> (i64) (attrs (effects sync)) (block entry ((p ptr) (n i64)) (l.icache.flush p n) (ret n))))"
        ],
        [
            "bad-icache-no-sync",
            "(air-module m (attrs privileged)\n                  (func f ((a i64) (n i64)) -> (i64) (attrs (effects)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))"
        ],
        [
            "p1-alloca-across-call",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val))\n                      (= (p ptr) (l.alloca (i 16)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
        ]
    ]

# Negative privileged-operation AIR cases.
def xa_air_m4a_neg_priv_cases():
    return append(xa_air_m4a_neg_priv_cases_a(), xa_air_m4a_neg_priv_cases_b())

# Malformed data-declaration AIR cases.
def xa_air_m4a_bad_data_parse_cases():
    return [
        [
            "bad-bytes-int",
            "(air-module m (data b bytes 123) (func f () -> () (attrs (effects)) (block entry () (ret))))"
        ],
        [
            "bad-bytes-300",
            "(air-module m (data b bytes (300)) (func f () -> () (attrs (effects)) (block entry () (ret))))"
        ],
        [
            "bad-raw-sym",
            "(air-module m (data r raw bad_sym) (func f () -> () (attrs (effects)) (block entry () (ret))))"
        ]
    ]

# Negative R1 allocation and vector AIR cases. (part a).
def xa_air_m4a_r1_neg_cases_a():
    return [
        [
            "r1-3a-fill-raw-pair",
            "(air-module t_af\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (i 1)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-3a-fill-raw-vec",
            "(air-module t_af_vec\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 65536) (i 16777320) (i 1)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "r1-3b-dyn-sz-const-hdr",
            "(air-module t_af2\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc n (i 6152)))\n                      (l.store.wb (type val) p (i 8) nil)\n                      (l.store.wb (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-3b-fill-dyn-sz-const-hdr",
            "(air-module t_af2b\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc.fill n (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-3c-dyn-hdr-unpriv",
            "(air-module t_af3\n                  (func f ((h i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((h i64))\n                      (= (p ptr) (l.alloc (i 24) h))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-7-vmovemask-bad-imm-type",
            "(air-module t_mm_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask (type (vec i32 4)) v))\n                      (ret m))))"
        ],
        [
            "r1-7-vreduce-bad-imm-type",
            "(air-module t_red_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) (type (vec i32 4)) v))\n                      (ret r))))"
        ],
        [
            "rev-c1-fill-raw-data",
            "(air-module e1\n                  (data bad raw 956347510529)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data bad)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c1-fill-f64-data",
            "(air-module e1f\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data badf)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c1-store-f64-data",
            "(air-module e1s\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store (type val) p (i 8) (data badf))\n                      (l.store (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c2-small-pair",
            "(air-module e3\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2056) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c2-small-cell",
            "(air-module e3c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2088) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c3-vec-fill-no-len",
            "(air-module e4\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (big val) (h.const (i 10000)))\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) big))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ]
    ]

# Negative R1 allocation and vector AIR cases. (part b).
def xa_air_m4a_r1_neg_cases_b():
    return [
        [
            "rev-c3-vec-fill-oob-len",
            "(air-module e4b\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 3))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c3-empty-vec-no-len",
            "(air-module e4c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 4200)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c3-clo-fill",
            "(air-module e5b\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (z val) (h.const (i 0)))\n                      (= (p ptr) (l.alloc.fill (i 40) (i 10272) z))\n                      (= (clo val) (l.tag p (i 4)))\n                      (ret clo))))"
        ],
        [
            "rev-c3-rawstruct-fill",
            "(air-module e5r\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6264) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c4-raw-store-untagged-pair",
            "(air-module e8\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 8) (i 956347510529))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c4-hdr-store-untagged",
            "(air-module e8h\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 0) (i 0))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-h1-fill-ptr",
            "(air-module e6\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (vp val) (l.tag p (i 1)))\n                      (= (xp ptr) (l.addr vp))\n                      (= (q ptr) (l.alloc.fill (i 32) (i 8328) xp))\n                      (= (vq val) (l.tag q (i 5)))\n                      (ret vq))))"
        ],
        [
            "rev-h2-vreduce-bogus-op",
            "(air-module h2a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym bogus) v))\n                      (ret r))))"
        ],
        [
            "rev-h2-vreduce-two-vecs",
            "(air-module h2b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v1 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (v2 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce v1 v2))\n                      (ret r))))"
        ],
        [
            "rev-h2-vreduce-float-and",
            "(air-module h2c\n                  (func f ((p ptr)) -> (f64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (vf (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n                      (= (r f64) (v.reduce (sym and) vf))\n                      (ret r))))"
        ],
        [
            "rev-h3-vmovemask-extra-arg",
            "(air-module h3a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask v (i 999)))\n                      (ret m))))"
        ],
        [
            "rev-h3-vreduce-extra-arg",
            "(air-module h3b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) v (i 999)))\n                      (ret r))))"
        ],
        [
            "rev-h3-vreduce-type-extra-arg",
            "(air-module h3c\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (type (vec i64 2)) v (i 999)))\n                      (ret r))))"
        ]
    ]

# Negative R1 allocation and vector AIR cases.
def xa_air_m4a_r1_neg_cases():
    return append(xa_air_m4a_r1_neg_cases_a(), xa_air_m4a_r1_neg_cases_b())

# Positive R1 allocation and vector AIR cases.
def xa_air_m4a_r1_pos_cases():
    return [
        [
            "r1-3-pos-fill-val-pair",
            "(air-module t_af_ok1\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-3-pos-fill-raw-i64vec",
            "(air-module t_af_ok2\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8328) (i 0)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c3-pos-vec-fill-with-len",
            "(air-module t_af_vec_ok\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 2))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-h2-pos-vreduce-upper-min",
            "(air-module t_red_upper\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce \"MIN\" v))\n                      (ret r))))"
        ],
        [
            "r1-7-pos-vreduce-sym",
            "(air-module t_red\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r1 i64) (v.reduce (sym min) v))\n                      (= (r2 i64) (v.reduce (sym add) (type (vec i64 2)) v))\n                      (= (r3 i64) (v.reduce (type (vec i64 2)) v))\n                      (= (r4 i64) (v.reduce v))\n                      (= (s1 i64) (l.add r1 r2))\n                      (= (s2 i64) (l.add r3 r4))\n                      (= (s3 i64) (l.add s1 s2))\n                      (ret s3))))"
        ],
        [
            "r1-7-pos-vmovemask-type",
            "(air-module t_mm\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m1 i64) (v.movemask (type (vec i64 2)) v))\n                      (= (m2 i64) (v.movemask v))\n                      (= (s i64) (l.add m1 m2))\n                      (ret s))))"
        ]
    ]

# A `tag` refinement contradicting the value's `kind` admits only the header word of a tag-N object (the union
# member guard's subtag probe); offsets past it and any access through a non-pointer tag fail closed.
# Negative tag-refinement offset AIR cases.
def xa_air_m4a_ow_neg_cases():
    return [
        [
            "rev-ow-pair-tag5-far",
            "(air-module ow1 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 4096))) (ret w))))"
        ],
        [
            "rev-ow-pair-tag5-car",
            "(air-module ow2 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w val) (l.load val q (i 7))) (ret w))))"
        ],
        [
            "rev-ow-string-tag5-past-hdr",
            "(air-module ow3 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 3))) (ret w))))"
        ],
        [
            "rev-ow-pair-tag0-word",
            "(air-module ow4 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 0)))\n                    (= (w i64) (l.load i64 q (i 8))) (ret w))))"
        ]
    ]

# Positive tag-refinement offset AIR cases.
def xa_air_m4a_ow_pos_cases():
    return [
        [
            "rev-ow-pos-string-tag5-hdr",
            "(air-module ow5 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i -5))) (ret w))))"
        ],
        [
            "rev-ow-pos-pair-tag1-cdr",
            "(air-module ow6 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 1)))\n                    (= (w val) (l.load val q (i 15))) (ret w))))"
        ]
    ]

# Privileged AIR module source exercised by the M4a self-test.
def xa_air_m4a_priv_src():
    return "(air-module m4a_priv\n              (attrs privileged)\n              (data d_bytes bytes \"abc\")\n              (data d_bytes_list bytes (65 66 67))\n              (data d_raw raw (1 2 3 4))\n              (data d_str string \"ok\")\n              (func helper ((x val)) -> (val)\n                (attrs (effects alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.cons x x))\n                  (ret c)))\n              (func rt_priv_fn ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) noguard (entry \"rt_b_not\" \"rt_b_not2\"))\n                (block entry ((x val) (n i64))\n                  (= (hp0 i64) (l.hp.get))\n                  (= (hl0 i64) (l.hl.get))\n                  (= (fp0 i64) (l.fp.get))\n                  (= (sa i64) (l.sym.addr (sym rt_symtab)))\n                  (= (p0 ptr) (l.i64.to.ptr hp0))\n                  (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                  (= (i1 i64) (l.ptr.to.i64 p1))\n                  (l.hp.set hp0)\n                  (l.hl.set hl0)\n                  (l.memcpy p1 p0 (i 8))\n                  (l.memset p1 (i 0) (i 8))\n                  (= (_wr i64) (l.sys write (i 1) p0 (i 8)))\n                  (= (ap ptr) (l.addr x))\n                  (= (ai i64) (l.ptr.to.i64 ap))\n                  (= (_c val) (call helper x))\n                  (= (ap2 ptr) (l.i64.to.ptr ai))\n                  (= (ap3 ptr) (l.ptr.add ap2 (i 8)))\n                  (l.store val ap3 (i 0) x)\n                  (= (abuf ptr) (l.alloca (i 24)))\n                  (l.store i64 abuf (i 0) (i 99))\n                  (= (abuf_i i64) (l.ptr.to.i64 abuf))\n                  (l.icache.flush abuf_i (i 32))\n                  (= (_stx i64) (l.sys statx (i -100) abuf (i 0) (i 0) abuf))\n                  (= (_prc i64) (l.sys prctl (i 15) abuf_i (i 0) (i 0) (i 0)))\n                  (= (_sec i64) (l.sys seccomp (i 0) (i 0) abuf))\n                  (= (_cr i64) (l.sys close_range (i 3) (i 10) (i 0)))\n                  (= (_fc i64) (l.sys fchmod (i 3) (i 420)))\n                  (= (_fca i64) (l.sys fchmodat (i -100) abuf (i 420) (i 0)))\n                  (= (_ac4 i64) (l.sys accept4 (i 3) abuf abuf (i 0)))\n                  (= (_prl i64) (l.sys prlimit64 (i 0) (i 7) abuf abuf))\n                  (= (v0 val) (l.val.from.i64 n))\n                  (= (tc0 i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                  (l.tc.store i64 (sym gc-minor-cnt) tc0)\n                  (l.tc.store i64 (sym old-alt-start) n)\n                  (ret v0))))"

# Checks privileged-module parsing, round-trip printing, and verification.
def xa_air_m4a_priv_stage(e0):
    p1 = xa_air_parse_str(xa_air_m4a_priv_src())
    e1 = (
        cons(("priv-parse: " + str(tail(p1))), e0)
        if (head(p1) is None)
        else (
            lambda s1:
                (
                    lambda p2:
                        (
                            lambda vpriv:
                                (
                                    lambda vunpriv:
                                        (
                                            lambda e_rt:
                                                (
                                                    lambda e_vp:
                                                        (e_vp if (head(vunpriv) is None) else cons("priv-mod unexpectedly passed unpriv verify", e_vp))
                                                )((e_rt if al_truthy(head(vpriv)) else cons(("priv-verify failed: " + str(nth(1, vpriv))), e_rt)))
                                        )((
                                                e0
                                                if (al_truthy(head(p2)) and al_equal(s1, xa_air_print_mod(tail(p2))))
                                                else cons("priv-roundtrip mismatch", e0)
                                            ))
                                )(xa_air_verify_str(s1))
                        )(xa_air_verify_str_priv(s1))
                )(xa_air_parse_str(s1))
        )(xa_air_print_mod(tail(p1)))
    )
    return e1

# Checks the positive TC case and rejects unprivileged operations.
def xa_air_m4a_unpriv_stage(e1):
    pos_unpriv_tc = xa_air_verify_str("(air-module m_unpriv_tc\n                (func f () -> (val)\n                  (attrs (effects read) (caps))\n                  (block entry ()\n                    (= (v val) (l.tc.load extra-args (i 0)))\n                    (ret v))))")
    e1b = (
        e1
        if al_truthy(head(pos_unpriv_tc))
        else cons(("pos-unpriv-tc failed: " + str(nth(1, pos_unpriv_tc))), e1)
    )
    neg_unpriv = xa_air_m4a_neg_unpriv_cases()
    e2 = xa_air_m4a_check_reject_all(neg_unpriv, True, e1b)
    return e2

# Rejects privileged P1, TC, entry, and allocation cases, then checks raw-pointer memory cases.
def xa_air_m4a_priv_neg_stage(e2):
    neg_priv = xa_air_m4a_neg_priv_cases()
    e3 = xa_air_m4a_ptr_mem_errs(xa_air_m4a_check_reject_all(neg_priv, True, e2))
    return e3

# Checks malformed data and empty-entry rejections.
def xa_air_m4a_data_stage(e3):
    bad_data_parse = xa_air_m4a_bad_data_parse_cases()
    e3b = xa_air_m4a_check_parse_reject(bad_data_parse, e3)
    ast_bad_data = xa_air_verify_mod(xa_air_mk_mod("m_bad_data", [["b", "bytes", 123]], None, None))
    e3c = (e3b if (head(ast_bad_data) is None) else cons("ast-bad-data unexpectedly verified", e3b))
    bad_entry = xa_air_parse_str("(air-module m (func f () -> () (attrs (entry)) (block entry () (ret))))")
    e4 = (e3c if (head(bad_entry) is None) else cons("empty (entry) unexpectedly parsed", e3c))
    return e4

# Checks R1 allocation and vector negative and positive cases.
def xa_air_m4a_r1_stage(e4):
    r1_neg_unpriv = xa_air_m4a_r1_neg_cases()
    e5 = xa_air_m4a_check_reject_all(r1_neg_unpriv, None, e4)
    r1_pos_unpriv = xa_air_m4a_r1_pos_cases()
    e6 = xa_air_m4a_check_pass_all(r1_pos_unpriv, None, e5)
    return e6

# Checks tag-refinement offset negative and positive cases.
def xa_air_m4a_ow_stage(e6):
    ow_neg = xa_air_m4a_ow_neg_cases()
    e7 = xa_air_m4a_check_reject_all(ow_neg, None, e6)
    ow_pos = xa_air_m4a_ow_pos_cases()
    e8 = xa_air_m4a_check_pass_all(ow_pos, None, e7)
    return e8

# Covers device fence syntax, op-specific ordering and the volatile-store write barrier invariant.
def xa_air_m4a_mmio_stage(errs):
    prefix = "(air-module mmio (func f ((dst val) (v val) (p ptr) (n i64)) -> ()\n                   (attrs (effects write sync)) (block entry ((dst val) (v val) (p ptr) (n i64)) "
    suffix = " (ret))))"
    good = [
        [
            "volatile-store-and-fence",
            (prefix + "(l.store.vol i64 p (i 0) n) (l.fence (ord io-rel)) (l.fence io-seq)" + suffix)
        ]
    ]
    bad = [
        ["volatile-val-store-needs-wb", (prefix + "(l.store.vol val dst (i 8) v)" + suffix)],
        ["io-order-is-not-atomic-order", (prefix + "(l.store.rel i64 p (i 0) n (ord io-rel))" + suffix)],
        ["fence-has-no-result", (prefix + "(= (u i64) (l.fence) (ord io-acq))" + suffix)],
        ["mixed-fence-orders", (prefix + "(l.fence io-acq (ord io-seq))" + suffix)],
        ["fence-does-not-ignore-operand", (prefix + "(l.fence (i 42) (ord io-seq))" + suffix)],
        ["fence-must-name-order", (prefix + "(l.fence n)" + suffix)],
        ["volatile-store-has-no-order", (prefix + "(l.store.vol i64 p (i 0) n (ord sc))" + suffix)],
        [
            "io-order-cannot-hide",
            (prefix + "(l.store.vol i64 p (i 0) n (ord sc) (attr ordering io-rel))" + suffix)
        ],
        ["term-has-no-order", (prefix + "(ret (ord io-seq)))))")]
    ]
    return xa_air_m4a_check_reject_all(bad, None, xa_air_m4a_check_pass_all(good, None, errs))

# Tail calls hand the callee's results to the caller's caller unchanged, so a closure or `rt_b_*` target (tagged
# `val`s) and a direct or module-defined `tailcall.rt` callee must match the caller's return types: a raw `f64` return
# (the unboxed convention) or no results take neither a `ret-guard` nor a `val` result, while `val` callers, matching
# raw tail calls and the never-returning `rt_b_error` stay legal.
def xa_air_m4a_tailcall_stage(errs):
    eff = "(attrs (effects read write alloc move hp trap div noreturn))"
    g_val = ("(func g ((y val)) -> (val) " + eff + " (block entry ((y val)) (ret y)))")
    g_f64 = ("(func g ((y f64)) -> (f64) " + eff + " (block entry ((y f64)) (ret y)))")
    r_f64 = ("(func rt_raw_f64 ((y f64)) -> (f64) " + eff + " (block entry ((y f64)) (ret y)))")
    r_i64 = ("(func rt_raw_i64 ((y i64)) -> (i64) " + eff + " (block entry ((y i64)) (ret y)))")
    r_val2 = ("(func rt_val2 ((y val)) -> (val val) " + eff + " (block entry ((y val)) (ret y y)))")
    fv = ("(func f ((c val) (x val)) -> (f64) " + eff + " (block entry ((c val) (x val)) ")
    vv = ("(func f ((c val) (x val)) -> (val) " + eff + " (block entry ((c val) (x val)) ")
    v0 = ("(func f ((c val) (x val)) -> () " + eff + " (block entry ((c val) (x val)) ")
    bad = [
        [
            "tcclo-guard-raw-f64-ret",
            ("(air-module m " + fv + "(tailcall.clo c x (attr ret-guard \"f64\") (attr pure t)))))"),
            "tailcall.clo ret-guard requires single val return signature"
        ],
        [
            "tcclo-raw-f64-ret",
            ("(air-module m " + fv + "(tailcall.clo c x (attr pure t)))))"),
            "tailcall.clo requires an all-val caller return signature"
        ],
        [
            "tcclo-void-ret",
            ("(air-module m " + v0 + "(tailcall.clo c x (attr pure t)))))"),
            "tailcall.clo requires an all-val caller return signature (the caller returns no values)"
        ],
        [
            "tcrt-funcall-raw-f64-ret",
            ("(air-module m " + fv + "(tailcall.rt (sym rt_b_funcall) c x))))"),
            "tailcall.rt to rt_b_funcall requires an all-val caller return signature"
        ],
        [
            "tcrt-funcall-void-ret",
            ("(air-module m " + v0 + "(tailcall.rt (sym rt_b_funcall) c x))))"),
            "tailcall.rt to rt_b_funcall requires an all-val caller return signature (the caller returns no values)"
        ],
        [
            "tcrt-apply-guard-raw-f64-ret",
            ("(air-module m " + fv + "(tailcall.rt (sym rt_b_apply) c x (attr ret-guard \"f64\")))))"),
            "tailcall.rt ret-guard requires single val return signature"
        ],
        [
            "tcrt-module-raw-f64-callee-val-ret",
            ("(air-module m " + r_f64 + " (func f ((x f64)) -> (val) " + eff + " (block entry ((x f64)) (tailcall.rt (sym rt_raw_f64) x))))"),
            "tailcall.rt to rt_raw_f64 ret #0 does not match caller return type"
        ],
        [
            "tcrt-module-raw-i64-callee-f64-ret",
            ("(air-module m " + r_i64 + " (func f ((x i64)) -> (f64) " + eff + " (block entry ((x i64)) (tailcall.rt (sym rt_raw_i64) x))))"),
            "tailcall.rt to rt_raw_i64 ret #0 does not match caller return type"
        ],
        [
            "tcrt-module-val2-callee-val-ret",
            ("(air-module m " + r_val2 + " (func f ((x val)) -> (val) " + eff + " (block entry ((x val)) (tailcall.rt (sym rt_val2) x))))"),
            "tailcall.rt to rt_val2 return arity does not match caller"
        ],
        [
            "tc-val-callee-raw-f64-ret",
            ("(air-module m " + g_val + " " + fv + "(tailcall (sym g) x))))"),
            "tailcall to g ret #0 does not match caller return type"
        ],
        [
            "tc-raw-f64-callee-val-ret",
            ("(air-module m " + g_f64 + " (func f ((x f64)) -> (val) " + eff + " (block entry ((x f64)) (tailcall (sym g) x))))"),
            "tailcall to g ret #0 does not match caller return type"
        ]
    ]
    good = [
        [
            "tcclo-guard-val-ret",
            ("(air-module m " + vv + "(tailcall.clo c x (attr ret-guard \"f64\") (attr pure t)))))")
        ],
        ["tcrt-funcall-val-ret", ("(air-module m " + vv + "(tailcall.rt (sym rt_b_funcall) c x))))")],
        ["tcrt-error-void-ret", ("(air-module m " + v0 + "(tailcall.rt (sym rt_b_error) c x))))")],
        [
            "tcrt-module-raw-f64-callee-raw-f64-ret",
            ("(air-module m " + r_f64 + " (func f ((x f64)) -> (f64) " + eff + " (block entry ((x f64)) (tailcall.rt (sym rt_raw_f64) x))))")
        ],
        [
            "tcrt-module-val-callee-val2-ret",
            ("(air-module m " + g_val + " (func f ((x val)) -> (val val) " + eff + " (block entry ((x val)) (tailcall.rt (sym g) x))))")
        ],
        [
            "tc-raw-f64-callee-raw-f64-ret",
            ("(air-module m " + g_f64 + " (func f ((x f64)) -> (f64) " + eff + " (block entry ((x f64)) (tailcall (sym g) x))))")
        ]
    ]
    return xa_air_m4a_check_pass_all(good, None, xa_air_m4a_check_reject_msg(bad, None, errs))

# Effective capability masks: a call or closure of a module function charges what its body transitively uses (the
# frontend's rule), so an over-declared pure helper verifies, while a transitive or mutually recursive print, a closure
# of a printing function, a declared !dyn and a call out of the module still charge their callers.
def xa_air_m4a_eff_caps_stage(errs):
    e = "(attrs (effects read write alloc move hp trap div) (caps io))"
    pr = "(= (r0 val) (call.rt (sym rt_b_print) x) (cap io))"
    gp = ("(func g ((x val)) -> (val) " + e + " (block entry ((x val)) " + pr + " (ret x)))")
    gq = ("(func g ((x val)) -> (val) " + e + " (block entry ((x val)) (ret x)))")
    gm = ("(func g ((x val)) -> (val) " + e + " (block entry ((x val)) (= (r val) (call (sym f) x)) (ret r)))")
    gmp = ("(func g ((x val)) -> (val) " + e + " (block entry ((x val)) " + pr + " (= (r val) (call (sym f) x)) (ret r)))")
    f = ("(func f ((x val)) -> (val) " + e + " (block entry ((x val)) (tailcall (sym g) x)))")
    m0 = "(func main () -> (val) (attrs (effects read write alloc move hp trap div) (caps)) (block entry () "
    cf = (m0 + "(= (v val) (h.const (i 3))) (tailcall (sym f) v)))")
    cg = (m0 + "(= (c val) (h.clo.new (sym g)) (cap io)) (ret c)))")
    fd = "(func f ((x val)) -> (val) (attrs (effects read write alloc move hp trap div) (caps io dyn)) (block entry ((x val)) (ret x)))"
    fx = ("(func f ((x val)) -> (val) " + e + " (block entry ((x val)) (= (r val) (call (sym ext_fn) x)) (ret r)))")
    return xa_air_m4a_check_pass_all([
        ["effcap-overdeclared-call", ("(air-module m " + gq + " " + f + " " + cf + ")")],
        ["effcap-overdeclared-closure", ("(air-module m " + gq + " " + cg + ")")],
        ["effcap-overdeclared-mutual", ("(air-module m " + gm + " " + f + " " + cf + ")")]
    ], None, xa_air_m4a_check_reject_msg([
        [
            "effcap-transitive-print",
            ("(air-module m " + gp + " " + f + " " + cf + ")"),
            "tailcall f: requires 1"
        ],
        ["effcap-closure-print", ("(air-module m " + gp + " " + cg + ")"), "h.clo.new g: requires 1"],
        [
            "effcap-mutual-print",
            ("(air-module m " + gmp + " " + f + " " + cf + ")"),
            "tailcall f: requires 1"
        ],
        ["effcap-declared-dyn", ("(air-module m " + fd + " " + cf + ")"), "tailcall f: requires 256"],
        ["effcap-outside-call", ("(air-module m " + fx + " " + cf + ")"), "tailcall f: requires 1"]
    ], None, errs))

# Verify AIR text as an unprivileged module given the compiler's sibling closure signatures `ext` (name -> sig).
def xa_air_m4a_verify_ext(src, ext):
    pr = xa_air_parse_str(src)
    if al_truthy(head(pr)):
        return xa_air_verify_mod_ext_opts(tail(pr), None, ext)
    else:
        return [None, ["parse failed"]]

# Effective-mask closures stay sealed: a `__xa_b_*` or `__acr_b_*` closure is the builtin's even beside a same-named
# decoy (pure, or declaring the cap it never uses), the caps attrs of a module function's closure may only name valid
# caps the creator holds or the target declares (bits beyond the target's are charged to the creator's own mask), and a
# sibling (dyn Trait) thunk charges nothing.
def xa_air_m4a_eff_caps_clo_stage(errs):
    e = "(attrs (effects read write alloc move hp trap div) (caps"
    xp = (" ((a val) (b val)) -> (val) " + e + " exec)) (block entry ((a val) (b val)) (ret a)))")
    dp = ("(func __xa_b_print ((x val)) -> (val) " + e + ")) (block entry ((x val)) (ret x)))")
    m2 = ("(func main ((a val) (b val)) -> (val) " + e + ")) (block entry ((a val) (b val)) " + "(= (c val) (h.clo.new (sym ")
    m2e = ")) (cap exec)) (= (r val) (call.clo c a b) (attr pure t)) (ret r)))"
    g0 = ("(func g ((x val)) -> (val) " + e + ")) (block entry ((x val)) (ret x)))")
    gq = ("(func g ((x val)) -> (val) " + e + " io)) (block entry ((x val)) (ret x)))")
    m0 = ("(func main () -> (val) " + e + ")) (block entry () (= (c val) (h.clo.new (sym ")
    cn = "(= (c val) (h.clo.new (sym g)) (cap net)) (ret c)))"
    mn = ("(func main () -> (val) " + e + " net)) (block entry () " + cn)
    mk = ("(func mk () -> (val) " + e + " io)) (block entry () (= (c val) (h.clo.new (sym g)) (cap io)) (ret c)))")
    mkn = ("(func mk () -> (val) " + e + " net)) (block entry () " + cn)
    mm = ("(func main () -> (val) " + e + ")) (block entry () (= (r val) (call (sym mk))) (ret r)))")
    sigs = xa_sb_put("__xat_dyn_t_u", [0, 1, 1], xa_sb_put("sib_io", [0, 1, 1], {}))
    vt = xa_air_m4a_verify_ext(("(air-module m (func mk () -> (val) " + e + ")) (block entry () (= (c val) " + "(h.clo.new (sym __xat_dyn_t_u))) (ret c))) " + mm + ")"), sigs)
    vs = xa_air_m4a_verify_ext(("(air-module m (func mk () -> (val) " + e + " io)) (block entry () (= (c val) " + "(h.clo.new (sym sib_io))) (ret c))) " + mm + ")"), sigs)
    e1 = (cons(("effcap-ext-dyn-thunk: expected pass, got " + str(nth(1, vt))), errs) if (not al_truthy(head(vt))) else (cons(("effcap-ext-sibling: expected call mk: requires 1, got " + str(nth(1, vs))), errs) if (al_truthy(head(vs)) or
        (not al_truthy(xa_air_m4a_errs_have_p(nth(1, vs), "call mk: requires 1")))) else errs))
    return xa_air_m4a_check_pass_all([
        ["effcap-clo-attr-held", ("(air-module m " + g0 + " " + mn + ")")],
        ["effcap-clo-attr-forgiven", ("(air-module m " + gq + " " + mk + " " + mm + ")")]
    ], None, xa_air_m4a_check_reject_msg([
        [
            "effcap-alias-decoy-exec",
            ("(air-module m (func __xa_b_sys-exec" + xp + " " + m2 + "__xa_b_sys-exec" + m2e + ")"),
            "h.clo.new: requires exec"
        ],
        [
            "effcap-acr-decoy-exec",
            ("(air-module m (func __acr_b_sys_exec" + xp + " " + m2 + "__acr_b_sys_exec" + m2e + ")"),
            "h.clo.new: requires exec"
        ],
        [
            "effcap-alias-decoy-print",
            ("(air-module m " + dp + " " + m0 + "__xa_b_print)) (cap io)) (ret c)))" + ")"),
            "h.clo.new: requires io"
        ],
        [
            "effcap-clo-attr-excess",
            ("(air-module m " + g0 + " " + m0 + "g)) (cap net)) (ret c))))"),
            "h.clo.new: requires net"
        ],
        [
            "effcap-clo-attr-unknown",
            ("(air-module m " + g0 + " " + m0 + "g)) (attr caps bogus)) (ret c))))"),
            "Unknown capability bogus"
        ],
        [
            "effcap-clo-attr-unknown-forgiven",
            ("(air-module m " + gq + " " + m0 + "g)) (cap io) (attr caps bogus)) (ret c))))"),
            "Unknown capability bogus"
        ],
        [
            "effcap-clo-attr-beyond-target",
            ("(air-module m " + gq + " " + m0 + "g)) (attr caps 9)) (ret c))))"),
            "h.clo.new: requires (9)"
        ],
        [
            "effcap-clo-attr-charged",
            ("(air-module m " + g0 + " " + mkn + " " + mm + ")"),
            "call mk: requires 8"
        ]
    ], None, e1))

# AIR text of trivial pure filler functions f_<i>..f_<n-1>, padding a module to the parallel verifier's size.
def xa_air_m4a_air_fill(i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_m4a_air_fill(al_wrap((i + 1)), n, (acc + " (func f_" + number_to_string(i) + " ((x val)) -> (val) (attrs (effects read write alloc move hp trap div) " + "(caps)) (block entry ((x val)) (ret x)))"))

# The ACR pass's parallel module verifier (xa-acr-verify-mod-par) returns exactly the sequential result, effective
# masks included: at its parallel size a pure caller of an over-declared helper passes, and a printing one fails alike.
def xa_air_m4a_eff_caps_par_stage(errs):
    e = "(attrs (effects read write alloc move hp trap div) (caps"
    fill = xa_air_m4a_air_fill(0, xa_acr_pg_min_fns(), "")
    main = ("(func main () -> (val) " + e + ")) (block entry () (= (v val) (h.const (i 3))) (tailcall (sym g) v)))")
    pq = xa_air_parse_str(("(air-module m" + fill + " (func g ((x val)) -> (val) " + e + " io)) (block entry ((x val)) " + "(ret x))) " + main + ")"))
    pp = xa_air_parse_str(("(air-module m" + fill + " (func g ((x val)) -> (val) " + e + " io)) (block entry ((x val)) " + "(= (r val) (call.rt (sym rt_b_print) x) (cap io)) (ret x))) " + main + ")"))
    ok = (
        (xa_acr_pg_p(xa_air_mod_funcs(tail(pq))) if al_truthy(head(pp)) else None)
        if al_truthy(head(pq))
        else None
    )
    vq = (xa_acr_verify_mod_par(tail(pq), None) if al_truthy(ok) else None)
    vp = (xa_acr_verify_mod_par(tail(pp), None) if al_truthy(ok) else None)
    if (not al_truthy(ok)):
        return cons("effcap-par: parity modules did not parse at the parallel size", errs)
    elif (not (al_equal(vq, [True, None]) and al_equal(vq, xa_air_verify_mod_opts(tail(pq), None)))):
        return cons(("effcap-par-overdeclared: expected (t nil), got " + str(vq)), errs)
    elif (not ((head(vp) is None) and al_equal(vp, xa_air_verify_mod_opts(tail(pp), None)))):
        return cons(("effcap-par-print: parallel and sequential results differ: " + str(vp)), errs)
    else:
        return errs

# End-to-end M4a self-test covering privileged ops, round-trip printing, negative privilege/P1/TC/data/entry cases
# and tail-call return signatures.
def xa_air_m4a_selftest():
    e0 = xa_air_m4a_check_tc_slots([
        ["thread-kind", 8],
        ["old-alt-start", 64],
        ["old-alt-end", 72],
        ["semi-size", 80],
        ["is-major", 96],
        ["weak-sym-head", 104],
        ["weak-sym-dirty", 112],
        ["gc-minor-cnt", 144],
        ["gc-major-cnt", 152],
        ["gc-bytes-alloc", 160],
        ["gc-bytes-live", 168],
        ["non-main", 272],
        ["equal-depth", 440],
        ["fmt-depth", 448],
        ["errbuf", 65536],
        ["efw", 66560]
    ], None)
    e8 = xa_air_m4a_ow_stage(xa_air_m4a_r1_stage(xa_air_m4a_data_stage(xa_air_m4a_priv_neg_stage(xa_air_m4a_unpriv_stage(xa_air_m4a_priv_stage(e0))))))
    e9 = xa_air_m4a_eff_caps_par_stage(xa_air_m4a_eff_caps_clo_stage(xa_air_m4a_eff_caps_stage(xa_air_m4a_tailcall_stage(xa_air_m4a_mmio_stage(e8)))))
    if (e9 is None):
        return [True, "xa-air-m4a-selftest"]
    else:
        return [None, "xa-air-m4a-selftest", reverse(e9)]

# Audit every audited B3 cold-sink routine in `xa-air-dual-b3-sinks` from its actual AIR-L body in `xa-air-rt-core-mod`,
# and confirm non-sinks (`rt_add2`, `rt_b_cons`) fail the body audit.
def xa_air_w13b_audit_sinks(sinks, errs):
    rm = xa_air_rt_core_mod("x86-64")
    if al_truthy(xa_air_err_p(rm)):
        return cons("b3-rt-core-mod-err", errs)
    else:
        rt_m = (rm if (pairp(rm) and al_eq(head(rm), sym("air-mod"))) else tail(rm))
        rt_fm = xa_air_sroa_fn_map(xa_air_mod_funcs(rt_m), {})
        e1 = xa_air_w13b_audit_sink_list(sinks, rt_fm, errs)
        e2 = (
            cons("b3-non-sink-rt_add2-passed", e1)
            if (("rt_add2" in rt_fm) and al_truthy(xa_air_w13b_audit_sink_fn(rt_fm.get("rt_add2"))))
            else e1
        )
        if (("rt_b_cons" in rt_fm) and al_truthy(xa_air_w13b_audit_sink_fn(rt_fm.get("rt_b_cons")))):
            return cons("b3-non-sink-rt_b_cons-passed", e2)
        else:
            return e2

# Build a list of `n` copies of `v`.
def xa_air_w13b_rep_n(n, v, acc):
    if (n <= 0):
        return acc
    else:
        return xa_air_w13b_rep_n(al_wrap((n - 1)), v, cons(v, acc))

# W13-B unit selftest: layout engine (x64 SysV, AArch64, Win64; Tier-1, Tier-2, raw-mv, standalone raw-mv, legacy
# SIMD overflow), real AIR-body B3 sink audit & placement, `xa-air-dual-abi-desc` (XAO1 & XAO7), and ABI verifier.
def xa_air_w13b_selftest():
    x64 = xa_air_ra_target_x64()
    a64 = xa_air_ra_target_a64()
    w64 = xa_air_ra_target_win64()
    f17 = xa_air_w13b_rep_n(17, "f64", None)
    f33 = xa_air_w13b_rep_n(33, "f64", None)
    lx17 = xa_air_int_arg_layout(x64, sym("raw-f64-v2"), f17, ["f64"])
    la17 = xa_air_int_arg_layout(a64, sym("raw-f64-v2"), f17, ["f64"])
    lw17 = xa_air_int_arg_layout(w64, sym("raw-f64-v2"), f17, ["f64"])
    lx33 = xa_air_int_arg_layout(x64, sym("raw-f64-v2"), f33, ["f64"])
    lmv = xa_air_int_arg_layout(x64, sym("raw-mv"), ["val", "val"], ["i64", "f64", "val", "f64"])
    lmvw = xa_air_int_arg_layout(
        w64,
        sym("raw-mv"),
        ["val"],
        ["f64", "f64", "f64", "f64", "f64", "f64", "f64"]
    )
    e0 = xa_air_w13b_audit_sinks(xa_air_dual_b3_sinks(), None)
    e1 = (
        e0
        if (al_equal(xa_air_int_arg_slot(lx17, 8), [sym("fp"), "xmm8"]) and
            al_equal(xa_air_int_arg_slot(lx17, 14), [sym("fp"), "xmm14"]) and
            al_equal(xa_air_int_arg_slot(lx17, 15), [sym("tier2"), 0]) and
            al_equal(xa_air_int_arg_slot(lx17, 16), [sym("tier2"), 1]) and
            al_num_eq(xa_air_int_tier2_count(lx17), 2))
        else cons("x64-v2-17", e0)
    )
    e2 = (
        e1
        if (al_equal(xa_air_int_arg_slot(la17, 8), [sym("fp"), "d16"]) and
            al_equal(xa_air_int_arg_slot(la17, 15), [sym("fp"), "d23"]) and
            al_equal(xa_air_int_arg_slot(la17, 16), [sym("tier2"), 0]) and
            al_num_eq(xa_air_int_tier2_count(la17), 1))
        else cons("a64-v2-17", e1)
    )
    e3 = (
        e2
        if (al_equal(xa_air_int_arg_slot(lw17, 5), [sym("fp"), "xmm5"]) and
            al_equal(xa_air_int_arg_slot(lw17, 6), [sym("extra"), 0, sym("fp")]) and
            al_num_eq(xa_air_int_tier2_count(lw17), 0))
        else cons("win64-v2-unchanged", e2)
    )
    e4 = (
        e3
        if (al_equal(xa_air_int_arg_slot(lx33, 31), [sym("tier2"), 16]) and
            al_equal(xa_air_int_arg_slot(lx33, 32), [sym("boxed")]) and
            al_num_eq(xa_air_int_tier2_count(lx33), 17))
        else cons("x64-v2-33-boxed", e3)
    )
    e5 = (
        e4
        if (al_equal(xa_air_int_arg_slot(lmv, 0), [sym("gpr"), 0]) and
            al_equal(xa_air_int_ret_slot(lmv, 0), [sym("gpr"), "rax"]) and
            al_equal(xa_air_int_ret_slot(lmv, 1), [sym("fp"), "xmm0"]) and
            al_equal(xa_air_int_ret_slot(lmv, 2), [sym("gpr"), "rdx"]) and
            al_equal(xa_air_int_ret_slot(lmv, 3), [sym("fp"), "xmm1"]) and
            al_equal(xa_air_int_ret_slot(lmvw, 5), [sym("fp"), "xmm5"]) and
            al_equal(xa_air_int_ret_slot(lmvw, 6), [sym("fp-overflow"), 6]))
        else cons("raw-mv-layout", e4)
    )
    b3_blk = xa_air_mk_blk(
        0,
        "cold_err",
        None,
        [
            xa_air_mk_inst(
                [["p0", "ptr"]],
                "l.alloc",
                [[sym("imm-i"), 16], [sym("imm-i"), 0]],
                None,
                None,
                None
            ),
            xa_air_mk_inst(None, "call.rt", [[sym("imm-sym"), "rt_err_type"]], None, None, None),
            xa_air_mk_inst(
                None,
                "call.rt",
                [[sym("imm-sym"), "rt_err_len_type"], [sym("var"), "x"]],
                None,
                None,
                None
            )
        ],
        xa_air_mk_term("unreachable", None, None, None),
        ["cold"]
    )
    b3_rw = xa_air_h2l_b3_box_at_sink(b3_blk, map_put({}, "x", True))
    b3_is = xa_air_blk_insts(b3_rw)
    e6 = (
        e5
        if (al_num_eq(al_len(b3_is), 4) and
            al_equal(str(xa_air_inst_op(b3_is[0])), "l.alloc") and
            al_equal(str(xa_air_inst_op(b3_is[1])), "call.rt") and
            al_equal(str(xa_air_inst_op(b3_is[2])), "h.f64.box") and
            al_equal(str(xa_air_inst_op(b3_is[3])), "call.rt"))
        else cons("b3-box-placement", e5)
    )
    wmod0 = xa_air_parse_mod(head(xa_std_parse_lisp("(air-module m (func __air_lam_pt-x_f64 ((x f64)) -> (f64) (block entry ((x f64)) (ret x))))")))
    wfn0 = (None if al_truthy(xa_air_err_p(wmod0)) else head(xa_air_mod_funcs(tail(wmod0))))
    wmod = (
        wmod0
        if (wfn0 is None)
        else xa_air_ok(
            xa_air_mk_mod(
                "m",
                None,
                [
                    xa_air_mk_fn(
                        xa_air_fn_name(wfn0),
                        xa_air_fn_params(wfn0),
                        xa_air_fn_rets(wfn0),
                        xa_air_fn_effects(wfn0),
                        xa_air_fn_caps(wfn0),
                        xa_air_fn_blocks(wfn0),
                        xa_air_fn_valtbl(wfn0),
                        xa_air_fn_valord(wfn0),
                        xa_air_fn_blkidx(wfn0),
                        ["closed-world"]
                    )
                ],
                None
            )
        )
    )
    umod = xa_air_parse_mod(head(xa_std_parse_lisp("(air-module m (func __air_lam_q_f64 ((x f64)) -> (f64) (block entry ((x f64)) (ret x))))")))
    xao7_min = bytes_concat(["XAO7", bytes_u32(0), xa_air_st_zeros(88, None)])
    d1 = ("" if al_truthy(xa_air_err_p(wmod)) else xa_air_dual_abi_desc(None, tail(wmod), None, "OBJ"))
    d7 = (
        ""
        if al_truthy(xa_air_err_p(wmod))
        else xa_air_dual_abi_desc(None, tail(wmod), True, xao7_min)
    )
    du = ("" if al_truthy(xa_air_err_p(umod)) else xa_air_dual_abi_desc(None, tail(umod), None, "OBJ"))
    p1 = xa_air_dual_abi_desc_extract(None, d1)
    recs = (head(xa_std_parse_lisp(p1)) if stringp(p1) else None)
    rec0 = (head(recs) if pairp(recs) else None)
    wsym = (nth(1, rec0) if (pairp(rec0) and al_num_eq(xa_list_len(rec0), 5)) else "")
    e7 = (cons(["b4-p1-nil", d1], e6) if (not stringp(p1)) else (cons("b4-xao7-modified", e6) if (not al_equal(d7, xao7_min)) else (cons(["b4-user-name-spoof", du], e6) if (not al_equal(du, "OBJ")) else (cons(["b4-shape", rec0], e6) if (not (pairp(rec0) and
        al_num_eq(xa_list_len(rec0), 5) and
        al_eq(nth(0, rec0), sym("abi-desc")) and
        stringp(wsym) and
        (al_len(wsym) > 24) and
        al_truthy(string_eq_at(wsym, 0, "__air_w_")) and
        al_equal(al_sub(wsym, al_wrap((al_len(wsym) - 5)), al_len(wsym)), "_pt-x") and
        al_equal(nth(2, rec0), [sym("params"), [0, "f64", sym("fp"), "xmm0"]]) and
        al_equal(nth(3, rec0), [sym("rets"), [0, "f64", sym("fp"), "xmm0"]]) and
        al_equal(nth(4, rec0), [sym("dropped-guards")]))) else e6))))
    w64_fn = xa_air_mk_fn(
        "__air_lam_w64_f7",
        [
            ["a0", "f64", None],
            ["a1", "f64", None],
            ["a2", "f64", None],
            ["a3", "f64", None],
            ["a4", "f64", None],
            ["a5", "f64", None],
            ["a6", "f64", None]
        ],
        ["f64"],
        0,
        0,
        [],
        {},
        None,
        {},
        ["raw-f64-v2"]
    )
    w64_ev = xa_be_x64_tier2_dump_ev_tgt(w64_fn, None, w64)
    e8 = (
        e7
        if ((string_find(w64_ev, "(5 f64 fp xmm5)", 0) >= 0) and
            (string_find(w64_ev, "(6 f64 extra (0 fp))", 0) >= 0) and
            (string_find(w64_ev, "xmm6", 0) < 0))
        else cons("win64-mir-dump-ev", e7)
    )
    e9 = xa_air_w13b_verify_st(e8)
    if (e9 is None):
        return [True, "xa-air-w13b-selftest"]
    else:
        return [None, "xa-air-w13b-selftest", reverse(e9)]

# Build a copy of caller function `fc` with `(attr abi abiv)` attached to its first instruction `ci0`.
def xa_air_w13b_mk_abi_c(fc, cb0, ci0, abiv):
    nb = xa_air_mk_blk(
        0,
        "e",
        xa_air_blk_params(cb0),
        [
            xa_air_mk_inst(
                xa_air_inst_dsts(ci0),
                xa_air_inst_op(ci0),
                xa_air_inst_args(ci0),
                xa_air_inst_facts(ci0),
                xa_air_inst_src(ci0),
                [cons("abi", abiv)]
            )
        ],
        xa_air_blk_term(cb0),
        None
    )
    return xa_air_mk_fn(
        xa_air_fn_name(fc),
        xa_air_fn_params(fc),
        xa_air_fn_rets(fc),
        xa_air_fn_effects(fc),
        xa_air_fn_caps(fc),
        [nb],
        xa_air_fn_valtbl(fc),
        xa_air_fn_valord(fc),
        xa_air_fn_blkidx(fc),
        None
    )

# M1-Opus unit check: parsed W13-B internal attrs fail `xa-air-verify-str` and inconsistent `(attr abi ...)` fails `xa-air-verify-mod`.
def xa_air_w13b_verify_st(acc):
    p_rmv = xa_air_verify_str("(air-module m (func f ((a val)) -> (val) (attrs raw-mv) (block e ((a val)) (ret a))))")
    p_v2 = xa_air_verify_str("(air-module m (func f ((a val)) -> (val) (attrs raw-f64-v2) (block e ((a val)) (ret a))))")
    p_cw = xa_air_verify_str("(air-module m (func f ((a val)) -> (val) (attrs closed-world) (block e ((a val)) (ret a))))")
    pr = xa_air_parse_str("(air-module m (func g ((a val)) -> (val val) (block e ((a val)) (ret a a))) (func c ((a val)) -> (val) (block e ((a val)) (= ((x val) (y val)) (call.u (sym g) a)) (ret x))))")
    fns = (xa_air_mod_funcs(tail(pr)) if al_truthy(head(pr)) else None)
    fg = nth(0, fns)
    fc = nth(1, fns)
    fg_rmv = xa_air_mk_fn(
        xa_air_fn_name(fg),
        xa_air_fn_params(fg),
        xa_air_fn_rets(fg),
        xa_air_fn_effects(fg),
        xa_air_fn_caps(fg),
        xa_air_fn_blocks(fg),
        xa_air_fn_valtbl(fg),
        xa_air_fn_valord(fg),
        xa_air_fn_blkidx(fg),
        ["closed-world", "raw-mv"]
    )
    cb0 = xa_air_fn_blocks(fc)[0]
    ci0 = xa_air_blk_insts(cb0)[0]
    v_miss = xa_air_verify_mod(xa_air_mk_mod("m", None, [fg_rmv, fc], None))
    v_bad = xa_air_verify_mod(
        xa_air_mk_mod(
            "m",
            None,
            [
                fg_rmv,
                xa_air_w13b_mk_abi_c(fc, cb0, ci0, [[sym("raw-f64-v2")], [sym("params"), "val"], [sym("rets"), "val", "val"]])
            ],
            None
        )
    )
    v_swap = xa_air_verify_mod(
        xa_air_mk_mod(
            "m",
            None,
            [
                fg_rmv,
                xa_air_w13b_mk_abi_c(fc, cb0, ci0, [[sym("raw-mv")], [sym("rets"), "val"], [sym("params"), "val", "val"]])
            ],
            None
        )
    )
    v_stale = xa_air_verify_mod(
        xa_air_mk_mod(
            "m",
            None,
            [
                fg,
                xa_air_w13b_mk_abi_c(fc, cb0, ci0, [[sym("raw-mv")], [sym("params"), "val"], [sym("rets"), "val", "val"]])
            ],
            None
        )
    )
    e1 = (
        acc
        if ((head(p_rmv) is None) and (head(p_v2) is None) and (head(p_cw) is None))
        else cons("w13b-reserved-attr-parse", acc)
    )
    e2 = (
        e1
        if ((head(v_miss) is None) and
            (head(v_bad) is None) and
            (head(v_swap) is None) and
            (head(v_stale) is None))
        else cons("w13b-verify-abi-mod", e1)
    )
    return e2

# Build a string of `n` NUL bytes for minimal XAO7 framing selftest fixtures.
def xa_air_st_zeros(n, acc):
    if (n <= 0):
        return bytes_concat(acc)
    else:
        return xa_air_st_zeros(al_wrap((n - 1)), cons(bytes_byte(0), acc))

