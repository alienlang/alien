# [Alien pure view (python) | 91 fns, 0 structs | 0 effectful]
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

# Normalizes an AIR opcode (string or symbol) to its string spelling.
def xa_air_opt_licm_opstr(op):
    if stringp(op):
        return op
    else:
        return str(op)

# Linear string membership over a short constant list.
def xa_air_opt_licm_str_in_p(s, xs):
    if (xs is None):
        return None
    elif al_equal(s, head(xs)):
        return True
    else:
        return xa_air_opt_licm_str_in_p(s, tail(xs))

# Total, effect-free, non-trapping opcodes whose speculative execution in a preheader is always safe.
def xa_air_opt_licm_pure_ops():
    return [
        "l.add",
        "l.sub",
        "l.mul",
        "l.and",
        "l.or",
        "l.xor",
        "l.shl",
        "l.shr",
        "l.sar",
        "l.neg",
        "l.not",
        "l.mulh",
        "l.umulh",
        "l.select",
        "l.zext",
        "l.sext",
        "l.trunc",
        "l.val.bits",
        "l.fix.word",
        "l.fadd",
        "l.fsub",
        "l.fmul",
        "l.fdiv",
        "l.fsqrt",
        "l.fma",
        "l.fmin",
        "l.fmax",
        "l.cvt.i64.f64",
        "l.cvt.f64.i64",
        "l.cvt.f32.f64",
        "l.cvt.f64.f32",
        "l.bitcast",
        "l.popcnt",
        "l.clz",
        "l.ctz",
        "l.bswap",
        "l.rotr32",
        "l.ptr.add",
        "l.sym.addr",
        "h.const"
    ]

# True when an AIR fact list proves a packed typed vector kind (whose +8 length word is immutable forever).
def xa_air_opt_licm_pvec_kind_p(facts):
    if (facts is None):
        return None
    elif (pairp(head(facts)) and al_equal(head(head(facts)), "kind") and pairp(tail(head(facts)))):
        k = nth(1, head(facts))
        if (al_equal(k, "i64-vec") or
            al_equal(k, "f64-vec") or
            al_equal(k, "i32-vec") or
            al_equal(k, "f32-vec") or
            al_equal(k, "u8-vec")):
            return True
        else:
            return xa_air_opt_licm_pvec_kind_p(tail(facts))
    else:
        return xa_air_opt_licm_pvec_kind_p(tail(facts))

# True when `l.tc.load` reads the immutable process-wide `sandbox` slot.
def xa_air_opt_licm_sandbox_tc_p(op, args):
    return (
        al_equal(op, "l.tc.load") and
        (
            pairp(args) and
            (
                pairp(tail(args)) and
                (al_eq(head(nth(1, args)), sym("imm-sym")) and al_equal(str(nth(1, nth(1, args))), "sandbox"))
            )
        )
    )

# True when `l.load` reads offset 3 (+8 untagged length word) of a `val` with proven packed-vector kind.
def xa_air_opt_licm_vec_len_args_p(args, valtbl):
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    xa_air_opt_licm_pvec_kind_p(xa_air_opt_licm_facts_of(nth(1, nth(1, args)), valtbl))
                                    if al_num_eq(nth(1, nth(2, args)), 3)
                                    else None
                                )
                                if al_eq(head(nth(2, args)), sym("imm-i"))
                                else None
                            )
                            if al_truthy(xa_air_opt_licm_var_p(nth(1, args)))
                            else None
                        )
                        if al_equal(str(nth(1, nth(0, args))), "i64")
                        else None
                    )
                    if al_eq(head(nth(0, args)), sym("imm-type"))
                    else None
                )
                if pairp(tail(tail(args)))
                else None
            )
            if pairp(tail(args))
            else None
        )
        if pairp(args)
        else None
    )

# Classifies an opcode as 'pure, 'div (traps only on a zero divisor), 'load (may fault), 'tc-load or nil.
def xa_air_opt_licm_op_class(op):
    if al_truthy(xa_air_opt_licm_str_in_p(op, xa_air_opt_licm_pure_ops())):
        return sym("pure")
    elif (al_equal(op, "l.sdiv") or
        al_equal(op, "l.udiv") or
        al_equal(op, "l.srem") or
        al_equal(op, "l.urem")):
        return sym("div")
    elif (al_equal(op, "l.load") or al_equal(op, "l.load.imm")):
        return sym("load")
    elif al_equal(op, "l.tc.load"):
        return sym("tc-load")
    else:
        return None

# Free re-tags that cost no machine work; like constants they move only to feed another hoisted instruction.
def xa_air_opt_licm_free_op_p(op):
    return (al_equal(op, "h.const") or (al_equal(op, "l.val.bits") or al_equal(op, "l.fix.word")))

# True when an operand is an SSA variable reference.
def xa_air_opt_licm_var_p(opnd):
    return (pairp(opnd) and al_eq(head(opnd), sym("var")))

# True when an operand list holds no SSA variable reference (an all-immediate constant computation).
def xa_air_opt_licm_no_vars_p(args):
    if (args is None):
        return True
    elif al_truthy(xa_air_opt_licm_var_p(head(args))):
        return None
    else:
        return xa_air_opt_licm_no_vars_p(tail(args))

# Bit mask of an integer type narrower than 64 bits, 0 for `i64` (full width) and -1 for any other type.
def xa_air_opt_licm_width_mask(dty):
    if al_equal(dty, "i8"):
        return 255
    elif al_equal(dty, "i16"):
        return 65535
    elif al_equal(dty, "i32"):
        return 4294967295
    elif al_equal(dty, "i64"):
        return 0
    else:
        return -1

# True when the divisor operand of a `dty` division is an integer immediate that stays non-zero after truncation
# to the `dty` width (so `(i 256)` divides an `i8` by zero and is rejected). Non-integer types, float immediates
# and narrow-type immediates outside +-2^32 are conservatively rejected.
def xa_air_opt_licm_nonzero_imm_p(opnd, dty):
    mask = xa_air_opt_licm_width_mask(dty)
    n = (
        nth(1, opnd)
        if (pairp(opnd) and al_eq(head(opnd), sym("imm-i")) and pairp(tail(opnd)))
        else None
    )
    if ((not numberp(n)) or f64p(n) or al_num_eq(mask, -1)):
        return None
    elif al_num_eq(mask, 0):
        return al_bool((not al_num_eq(n, 0)))
    elif ((n < -4294967296) or (n > 4294967296)):
        return None
    else:
        return al_bool((not al_num_eq((n & mask), 0)))

# True when an item list (attributes, facts) contains a bare or keyed entry named `key`.
def xa_air_opt_licm_tag_p(items, key):
    if (not pairp(items)):
        return None
    elif al_equal(str((head(head(items)) if pairp(head(items)) else head(items))), key):
        return True
    else:
        return xa_air_opt_licm_tag_p(tail(items), key)

# Fact list of an SSA value from the value table, or nil.
def xa_air_opt_licm_facts_of(vn, valtbl):
    e = (None if (valtbl is None) else valtbl.get(vn))
    if pairp(e):
        return nth(2, e)
    else:
        return None

# Type of an SSA value from the value table, or nil.
def xa_air_opt_licm_type_of(vn, valtbl):
    e = (None if (valtbl is None) else valtbl.get(vn))
    if pairp(e):
        return nth(1, e)
    else:
        return None

# True when every fact of `need` also appears in `have` (structural equality).
def xa_air_opt_licm_facts_sub_p(need, have):
    if (need is None):
        return True
    elif al_truthy(xa_air_opt_list_has_eq_p(have, head(need))):
        return xa_air_opt_licm_facts_sub_p(tail(need), have)
    else:
        return None

# True when a fact list proves its value a non-pointer word (fixnum, or tag 0 / tag 7 immediate).
def xa_air_opt_licm_nonptr_facts_p(facts):
    if (facts is None):
        return None
    elif al_equal(head(facts), "fix"):
        return True
    elif al_equal(head(facts), ["tag", 0]):
        return True
    elif al_equal(head(facts), ["tag", 7]):
        return True
    else:
        return xa_air_opt_licm_nonptr_facts_p(tail(facts))

# Fresh name `base` + `sfx` + n (n >= 0) not present in valtbl or the `taken` map.
def xa_air_opt_licm_fresh(base, sfx, n: int, valtbl, taken):
    cand = (base + (sfx + number_to_string(n)))
    if ((cand in valtbl) or (cand in taken)):
        return xa_air_opt_licm_fresh(base, sfx, al_wrap((n + 1)), valtbl, taken)
    else:
        return cand

# Fresh block name `pfx` + n not present in the block-name index.
def xa_air_opt_licm_fresh_blk(pfx, n: int, blkidx):
    cand = (pfx + number_to_string(n))
    if (cand in blkidx):
        return xa_air_opt_licm_fresh_blk(pfx, al_wrap((n + 1)), blkidx)
    else:
        return cand

# True when an instruction defines a word that is never a heap pointer: `l.fix.word`, or `h.const` of an integer
# or nil immediate.
def xa_air_opt_licm_nonptr_def_p(op, args):
    if al_equal(op, "l.fix.word"):
        return True
    elif al_equal(op, "h.const"):
        a = (head(args) if pairp(args) else None)
        return (pairp(a) and (al_eq(head(a), sym("imm-i")) or al_eq(head(a), sym("imm-nil"))))
    else:
        return None

# True when some id in a successor list is at or before block `b` (every CFG cycle has such an edge).
def xa_air_opt_licm_any_le_p(ss, b: int):
    if (ss is None):
        return None
    elif (head(ss) <= b):
        return True
    else:
        return xa_air_opt_licm_any_le_p(tail(ss), b)

# Cheap necessary condition for a natural loop: some terminator edge retreats in block order.
def xa_air_opt_licm_has_retreat_p(blocks, b: int, nb: int, blkidx):
    if (b >= nb):
        return None
    elif al_truthy(xa_air_opt_licm_any_le_p(xa_air_opt_blk_succs_opt(al_vec_ref(blocks, b), blkidx, None), b)):
        return True
    else:
        return xa_air_opt_licm_has_retreat_p(blocks, al_wrap((b + 1)), nb, blkidx)

# Adds the backedges `b -> s` (s dominates b) of one block to the header -> latches map.
def xa_air_opt_licm_be_succs(ss, b, idom, hm):
    if (ss is None):
        return hm
    elif al_truthy(xa_air_v_dom_p(head(ss), b, idom)):
        h = head(ss)
        return xa_air_opt_licm_be_succs(tail(ss), b, idom, map_put(hm, h, cons(b, hm.get(h))))
    else:
        return xa_air_opt_licm_be_succs(tail(ss), b, idom, hm)

# Collects the header -> latches map over all reachable blocks in RPO.
def xa_air_opt_licm_backedges(rpo, blocks, blkidx, idom, hm):
    if (rpo is None):
        return hm
    else:
        b = head(rpo)
        return xa_air_opt_licm_backedges(tail(rpo), blocks, blkidx, idom, xa_air_opt_licm_be_succs(xa_air_opt_blk_succs_opt(al_vec_ref(blocks, b), blkidx, None), b, idom, hm))

# Loop headers in reverse RPO, so inner loops are processed before the loops that contain them.
def xa_air_opt_licm_headers(rpo, hm, acc):
    if (rpo is None):
        return acc
    elif (head(rpo) in hm):
        return xa_air_opt_licm_headers(tail(rpo), hm, cons(head(rpo), acc))
    else:
        return xa_air_opt_licm_headers(tail(rpo), hm, acc)

# Pushes the reachable predecessors of a block onto a worklist.
def xa_air_opt_licm_push_preds(ps, rn, wl):
    if (ps is None):
        return wl
    elif (head(ps) in rn):
        return xa_air_opt_licm_push_preds(tail(ps), rn, cons(head(ps), wl))
    else:
        return xa_air_opt_licm_push_preds(tail(ps), rn, wl)

# Grows a loop body backwards from its latches, stopping at blocks already in the body (the header first).
def xa_air_opt_licm_body_wl(wl, body, preds_m, rn):
    if (wl is None):
        return body
    elif (head(wl) in body):
        return xa_air_opt_licm_body_wl(tail(wl), body, preds_m, rn)
    else:
        b = head(wl)
        return xa_air_opt_licm_body_wl(xa_air_opt_licm_push_preds(preds_m.get(b), rn, tail(wl)), map_put(body, b, True), preds_m, rn)

# Body blocks in RPO order.
def xa_air_opt_licm_body_order(rpo, body, acc):
    if (rpo is None):
        return reverse(acc)
    elif (head(rpo) in body):
        return xa_air_opt_licm_body_order(tail(rpo), body, cons(head(rpo), acc))
    else:
        return xa_air_opt_licm_body_order(tail(rpo), body, acc)

# Predecessors of the header that lie outside the loop body (reachable or not).
def xa_air_opt_licm_outside_preds(ps, body, acc):
    if (ps is None):
        return acc
    elif (head(ps) in body):
        return xa_air_opt_licm_outside_preds(tail(ps), body, acc)
    else:
        return xa_air_opt_licm_outside_preds(tail(ps), body, cons(head(ps), acc))

# Folds one opcode into a loop summary `(sp mem bar)`: safepoint/alloc, memory write/call/volatile, region barrier.
def xa_air_opt_licm_sum_op(op, sum_2):
    info = xa_air_op_info(op)
    if (info is None):
        return [nth(0, sum_2), nth(1, sum_2), True]
    else:
        eff = nth(4, info)
        fl = nth(5, info)
        sp = (al_bool((not al_num_eq((fl & 1), 0))) or al_bool((not al_num_eq((eff & 28), 0))))
        mem = (al_bool((not al_num_eq((eff & 130), 0))) or al_bool((not al_num_eq((fl & 514), 0))))
        bar = al_bool((not al_num_eq((fl & 480), 0)))
        return [
            (sp if al_truthy(sp) else nth(0, sum_2)),
            (mem if al_truthy(mem) else nth(1, sum_2)),
            (bar if al_truthy(bar) else nth(2, sum_2))
        ]

# Folds every instruction of one block into a loop summary.
def xa_air_opt_licm_sum_insts(insts, i: int, n: int, sum_2):
    if (i >= n):
        return sum_2
    else:
        return xa_air_opt_licm_sum_insts(insts, al_wrap((i + 1)), n, xa_air_opt_licm_sum_op(xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i))), sum_2))

# Summary `(sp mem bar)` of all loop body blocks; a terminator with effects counts as a barrier.
def xa_air_opt_licm_summary(bids, bm, blocks, sum_2):
    if (bids is None):
        return sum_2
    else:
        b = head(bids)
        insts = bm.get(b)
        term = xa_air_blk_term(al_vec_ref(blocks, b))
        tinfo = (None if (term is None) else xa_air_op_info(xa_air_opt_licm_opstr(xa_air_term_op(term))))
        tbar = (al_bool((tinfo is None)) or al_bool((not al_num_eq(nth(4, tinfo), 0))))
        s1 = xa_air_opt_licm_sum_insts(insts, 0, al_len(insts), sum_2)
        return xa_air_opt_licm_summary(tail(bids), bm, blocks, ([nth(0, s1), nth(1, s1), True] if al_truthy(tbar) else s1))

# Edge-argument lists of every `blk-ref` / `sw-arm` operand of a terminator that targets block `hname`.
def xa_air_opt_licm_refs_to(args, hname, acc):
    if (args is None):
        return acc
    else:
        a = head(args)
        r = (a if (pairp(a) and al_eq(head(a), sym("blk-ref"))) else (nth(2, a) if (pairp(a) and al_eq(head(a), sym("sw-arm"))) else None))
        if (pairp(r) and al_eq(head(r), sym("blk-ref")) and al_equal(nth(1, r), hname)):
            return xa_air_opt_licm_refs_to(tail(args), hname, cons(nth(2, r), acc))
        else:
            return xa_air_opt_licm_refs_to(tail(args), hname, acc)

# Edge-argument lists of every edge from the blocks `bids` into the header `hname`.
def xa_air_opt_licm_edge_args(bids, blocks, hname, acc):
    if (bids is None):
        return acc
    else:
        term = xa_air_blk_term(al_vec_ref(blocks, head(bids)))
        return xa_air_opt_licm_edge_args(tail(bids), blocks, hname, (acc if (term is None) else xa_air_opt_licm_refs_to(xa_air_term_args(term), hname, acc)))

# True when argument `k` of every edge-argument list is exactly the variable `pname`.
def xa_air_opt_licm_all_pass_p(arg_lists, k: int, pname):
    if (arg_lists is None):
        return True
    elif al_equal(nth(k, head(arg_lists)), [sym("var"), pname]):
        return xa_air_opt_licm_all_pass_p(tail(arg_lists), k, pname)
    else:
        return None

# True when argument `k` of every edge-argument list equals the operand `x`.
def xa_air_opt_licm_all_same_p(arg_lists, k: int, x):
    if (arg_lists is None):
        return True
    elif al_equal(nth(k, head(arg_lists)), x):
        return xa_air_opt_licm_all_same_p(tail(arg_lists), k, x)
    else:
        return None

# Maps each header parameter that every latch passes back unchanged to its preheader value: the variable on every
# preheader edge (same type, facts covering the parameter's facts), or the parameter itself for a new entry preheader.
def xa_air_opt_licm_inv_params(params, k: int, latch_args, pre_args, entry_p, valtbl, ps):
    if (params is None):
        return ps
    else:
        p = head(params)
        pn = nth(0, p)
        pass_ = xa_air_opt_licm_all_pass_p(latch_args, k, pn)
        x = (None if (not al_truthy(pass_)) else ([sym("var"), pn] if al_truthy(entry_p) else (None if (pre_args is None) else nth(k, head(pre_args)))))
        ok = (
            (
                entry_p
                if al_truthy(entry_p)
                else (
                    (
                        (
                            xa_air_opt_licm_facts_sub_p(nth(2, p), xa_air_opt_licm_facts_of(nth(1, x), valtbl))
                            if al_equal(xa_air_opt_licm_type_of(nth(1, x), valtbl), nth(1, p))
                            else None
                        )
                        if al_truthy(xa_air_opt_licm_all_same_p(pre_args, k, x))
                        else None
                    )
                    if al_truthy(xa_air_opt_licm_var_p(x))
                    else None
                )
            )
            if (not (x is None))
            else None
        )
        return xa_air_opt_licm_inv_params(tail(params), al_wrap((k + 1)), latch_args, pre_args, entry_p, valtbl, (map_put(ps, pn, x) if al_truthy(ok) else ps))

# Loop context: (vec body hoist-overrides param-subst valtbl blocks sp mem jump-p).
def xa_air_opt_licm_mk_cx(body, ovr, ps, valtbl, blocks, sp, mem, jump_p):
    return [body, ovr, ps, valtbl, blocks, sp, mem, jump_p]

# True when a block parameter list declares `vn`.
def xa_air_opt_licm_param_has_p(params, vn):
    if (params is None):
        return None
    elif al_equal(nth(0, head(params)), vn):
        return True
    else:
        return xa_air_opt_licm_param_has_p(tail(params), vn)

# Validated definition site `(blk inst-or-nil)` of `vn`: the value-table coordinates, accepted only when the
# parameter list or instruction found there in the original blocks really defines `vn`; nil otherwise.
def xa_air_opt_licm_site(vn, valtbl, blocks):
    e = (None if (valtbl is None) else valtbl.get(vn))
    if (not (pairp(e) and
        numberp(nth(3, e)) and
        numberp(nth(4, e)) and
        (nth(3, e) >= 0) and
        (nth(3, e) < al_len(blocks)))):
        return None
    else:
        blk = al_vec_ref(blocks, nth(3, e))
        i = nth(4, e)
        if (i < 0):
            if al_truthy(xa_air_opt_licm_param_has_p(xa_air_blk_params(blk), vn)):
                return [nth(3, e), None]
            else:
                return None
        elif (i >= al_len(xa_air_blk_insts(blk))):
            return None
        else:
            ins = al_vec_ref(xa_air_blk_insts(blk), i)
            if al_truthy(xa_air_opt_licm_param_has_p(xa_air_inst_dsts(ins), vn)):
                return [nth(3, e), ins]
            else:
                return None

# Defining block of `vn`: the preheader it was hoisted into, else its validated site, else nil (loop variant).
def xa_air_opt_licm_dblk(vn, cx):
    if (vn in cx[1]):
        return cx[1].get(vn)
    else:
        site = xa_air_opt_licm_site(vn, cx[3], cx[4])
        if (site is None):
            return None
        else:
            return nth(0, site)

# True when `vn` is defined outside the loop body.
def xa_air_opt_licm_outside_p(vn, cx):
    db = xa_air_opt_licm_dblk(vn, cx)
    return (numberp(db) and al_bool((not (db in cx[0]))))

# True when the instruction defining `vn` yields a non-pointer word (see xa-air-opt-licm-nonptr-def-p).
def xa_air_opt_licm_nonptr_vn_p(vn, cx):
    site = xa_air_opt_licm_site(vn, cx[3], cx[4])
    ins = (None if (site is None) else nth(1, site))
    return (
        xa_air_opt_licm_nonptr_def_p(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), xa_air_inst_args(ins))
        if (not (ins is None))
        else None
    )

# Rewrites one operand through the invariant-parameter map, or returns 'no when it is not loop invariant.
def xa_air_opt_licm_map_opnd(a, cx, sel):
    if (not al_truthy(xa_air_opt_licm_var_p(a))):
        return a
    else:
        vn = nth(1, a)
        ps = cx[2]
        if (vn in ps):
            return ps.get(vn)
        elif (vn in sel):
            return a
        elif al_truthy(xa_air_opt_licm_outside_p(vn, cx)):
            return a
        else:
            return sym("no")

# Rewrites an operand list for the preheader, or returns 'no when any operand varies inside the loop.
def xa_air_opt_licm_map_args(args, cx, sel, acc):
    if (args is None):
        return reverse(acc)
    else:
        m = xa_air_opt_licm_map_opnd(head(args), cx, sel)
        if al_eq(m, sym("no")):
            return sym("no")
        else:
            return xa_air_opt_licm_map_args(tail(args), cx, sel, cons(m, acc))

# True when every `len-of` fact names a value available in the preheader.
def xa_air_opt_licm_facts_ok_p(facts, cx, sel):
    if (facts is None):
        return True
    elif (pairp(head(facts)) and al_equal(head(head(facts)), "len-of")):
        vn = nth(1, head(facts))
        if ((vn in sel) or (al_truthy(xa_air_opt_licm_outside_p(vn, cx)) and (not (vn in cx[2])))):
            return xa_air_opt_licm_facts_ok_p(tail(facts), cx, sel)
        else:
            return None
    else:
        return xa_air_opt_licm_facts_ok_p(tail(facts), cx, sel)

# True when an operand of type `val` is a proven non-pointer, so its raw bits survive a moving GC.
def xa_air_opt_licm_stable_p(orig, mapped, cx):
    valtbl = cx[3]
    return (
        True
        if (not al_truthy(xa_air_opt_licm_var_p(mapped)))
        else (
            True
            if (not al_equal(xa_air_opt_licm_type_of(nth(1, mapped), valtbl), "val"))
            else al_or(
                xa_air_opt_licm_nonptr_vn_p(nth(1, mapped), cx),
                lambda: al_or(
                    xa_air_opt_licm_nonptr_vn_p(nth(1, orig), cx),
                    lambda: al_or(
                        xa_air_opt_licm_nonptr_facts_p(xa_air_opt_licm_facts_of(nth(1, orig), valtbl)),
                        lambda: xa_air_opt_licm_nonptr_facts_p(xa_air_opt_licm_facts_of(nth(1, mapped), valtbl))
                    )
                )
            )
        )
    )

# True when every original/mapped operand pair is GC-stable (see xa-air-opt-licm-stable-p).
def xa_air_opt_licm_all_stable_p(origs, mapped, cx):
    if (origs is None):
        return True
    elif al_truthy(xa_air_opt_licm_stable_p(head(origs), head(mapped), cx)):
        return xa_air_opt_licm_all_stable_p(tail(origs), tail(mapped), cx)
    else:
        return None

# True when the opcode class and loop summary allow executing the instruction once in the preheader.
def xa_air_opt_licm_class_ok_p(cls, args, dty, cx, prefix_ok):
    if al_eq(cls, sym("pure")):
        return True
    elif al_eq(cls, sym("div")):
        return (
            (xa_air_opt_licm_nonzero_imm_p(nth(1, args), dty) if pairp(tail(args)) else None)
            if pairp(args)
            else None
        )
    elif al_eq(cls, sym("load")):
        return (
            (
                (al_bool((not al_truthy(cx[5]))) and al_bool((not al_truthy(cx[6]))))
                if al_truthy(cx[7])
                else None
            )
            if al_truthy(prefix_ok)
            else None
        )
    else:
        return None

# The preheader copy of a loop-invariant instruction (operands rewritten through invariant parameters), or nil.
# The cheap destination test runs before the opcode classification.
def xa_air_opt_licm_cand(ins, cx, sel, prefix_ok):
    dsts = xa_air_inst_dsts(ins)
    d0 = (head(dsts) if (pairp(dsts) and (tail(dsts) is None)) else None)
    dty = (nth(1, d0) if pairp(d0) else None)
    if ((not stringp(dty)) or al_equal(dty, "b1") or (al_equal(dty, "ptr") and al_truthy(cx[5]))):
        return None
    else:
        return xa_air_opt_licm_cand_op(ins, dsts, dty, xa_air_opt_licm_opstr(xa_air_inst_op(ins)), cx, sel, prefix_ok)

# Second half of xa-air-opt-licm-cand for a single-result, non-`b1` instruction with opcode string `op`.
# Also hoists `(l.tc.load i64 sandbox)` when the loop has no non-nogc calls (so sandbox mode cannot toggle),
# and immutable packed-vector lengths `(l.load i64 v 3)` when `prefix-ok` and `v` has a proven packed-vector kind.
def xa_air_opt_licm_cand_op(ins, dsts, dty, op, cx, sel, prefix_ok):
    cls = xa_air_opt_licm_op_class(op)
    args = xa_air_inst_args(ins)
    sb_p = (
        (xa_air_opt_licm_sandbox_tc_p(op, args) if al_eq(cls, sym("tc-load")) else None)
        if (not al_truthy(cx[5]))
        else None
    )
    vl_p = (
        (
            (xa_air_opt_licm_vec_len_args_p(args, cx[3]) if al_equal(dty, "i64") else None)
            if al_equal(op, "l.load")
            else None
        )
        if al_truthy(prefix_ok)
        else None
    )
    if ((cls is None) or
        ((not al_truthy(sb_p)) and
            (not al_truthy(vl_p)) and
            (not al_truthy(xa_air_opt_licm_class_ok_p(cls, args, dty, cx, prefix_ok)))) or
        (not al_truthy(xa_air_opt_licm_facts_ok_p(xa_air_inst_facts(ins), cx, sel)))):
        return None
    else:
        nargs = xa_air_opt_licm_map_args(args, cx, sel, None)
        if al_eq(nargs, sym("no")):
            return None
        elif (al_truthy(vl_p) and (not al_truthy(xa_air_opt_licm_vec_len_args_p(nargs, cx[3])))):
            return None
        elif ((not al_truthy(sb_p)) and
            (not al_truthy(vl_p)) and
            al_truthy(cx[5]) and
            (not al_equal(dty, "val")) and
            (not al_truthy(xa_air_opt_licm_all_stable_p(args, nargs, cx)))):
            return None
        else:
            return xa_air_mk_inst(
                dsts,
                xa_air_inst_op(ins),
                nargs,
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            )

# True when an instruction cannot fault or have effects, so a later header load may still be hoisted past it.
def xa_air_opt_licm_prefix_safe_p(ins):
    op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
    info = xa_air_op_info(op)
    return (
        al_bool((not (info is None))) and
        (
            al_bool(al_num_eq(nth(4, info), 0)) and
            al_bool((not al_eq(xa_air_opt_licm_op_class(op), sym("load"))))
        )
    )

# Walks one body block's instructions, collecting preheader copies of invariant instructions in order.
# State `st` is (list sel-rev sel-set); `skip-p` marks a cold block (only constant computations considered).
def xa_air_opt_licm_sel_insts(insts, i: int, n: int, cx, st, prefix_ok, skip_p):
    if (i >= n):
        return st
    else:
        ins = al_vec_ref(insts, i)
        const_p = xa_air_opt_licm_no_vars_p(xa_air_inst_args(ins))
        c = (
            None
            if (al_truthy(skip_p) and (not al_truthy(const_p)))
            else xa_air_opt_licm_cand(ins, cx, nth(1, st), prefix_ok)
        )
        st1 = (
            st
            if (c is None)
            else [cons(c, nth(0, st)), map_put(nth(1, st), nth(0, head(xa_air_inst_dsts(ins))), True)]
        )
        pok = (
            (True if (not (c is None)) else xa_air_opt_licm_prefix_safe_p(ins))
            if al_truthy(prefix_ok)
            else None
        )
        return xa_air_opt_licm_sel_insts(insts, al_wrap((i + 1)), n, cx, st1, pok, skip_p)

# Walks the loop body in RPO; only the header starts with an open load prefix.
def xa_air_opt_licm_sel_blks(bids, hdr, bm, blocks, cx, st):
    if (bids is None):
        return st
    else:
        b = head(bids)
        insts = bm.get(b)
        cold = xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "cold")
        return xa_air_opt_licm_sel_blks(tail(bids), hdr, bm, blocks, cx, xa_air_opt_licm_sel_insts(insts, 0, al_len(insts), cx, st, al_bool(al_num_eq(b, hdr)), cold))

# Adds the variable operands of an instruction to a name set.
def xa_air_opt_licm_add_uses(args, need):
    if (args is None):
        return need
    elif al_truthy(xa_air_opt_licm_var_p(head(args))):
        return xa_air_opt_licm_add_uses(tail(args), map_put(need, nth(1, head(args)), True))
    else:
        return xa_air_opt_licm_add_uses(tail(args), need)

# Adds the variables named by `len-of` facts to a name set (a hoisted fact must keep its referent dominating it).
def xa_air_opt_licm_add_fact_uses(facts, need):
    if (facts is None):
        return need
    elif (pairp(head(facts)) and al_equal(head(head(facts)), "len-of") and pairp(tail(head(facts)))):
        return xa_air_opt_licm_add_fact_uses(tail(facts), map_put(need, nth(1, head(facts)), True))
    else:
        return xa_air_opt_licm_add_fact_uses(tail(facts), need)

# Cost filter over the selection in reverse order (users before defs): constants and free re-tags stay only when a
# kept instruction uses them as an operand or `len-of` fact. Loads are never free, since dropping one would let a
# later kept load move ahead of it. Returns the kept instructions in original order.
def xa_air_opt_licm_keep(sel_rev, need, acc):
    if (sel_rev is None):
        return acc
    else:
        ins = head(sel_rev)
        args = xa_air_inst_args(ins)
        op = xa_air_opt_licm_opstr(xa_air_inst_op(ins))
        dn = nth(0, head(xa_air_inst_dsts(ins)))
        free = (
            (
                al_or(xa_air_opt_licm_no_vars_p(args), lambda: xa_air_opt_licm_free_op_p(op))
                if (not al_eq(xa_air_opt_licm_op_class(op), sym("tc-load")))
                else None
            )
            if (not al_eq(xa_air_opt_licm_op_class(op), sym("load")))
            else None
        )
        if (al_truthy(free) and (not (dn in need))):
            return xa_air_opt_licm_keep(tail(sel_rev), need, acc)
        else:
            return xa_air_opt_licm_keep(tail(sel_rev), xa_air_opt_licm_add_fact_uses(xa_air_inst_facts(ins), xa_air_opt_licm_add_uses(args, need)), cons(ins, acc))

# Name set of the destinations of a list of instructions.
def xa_air_opt_licm_dst_set(insts, m):
    if (insts is None):
        return m
    else:
        return xa_air_opt_licm_dst_set(tail(insts), map_put(m, nth(0, head(xa_air_inst_dsts(head(insts)))), True))

# Copies the instructions of a block whose single destination is not in the hoisted set.
def xa_air_opt_licm_drop_insts(insts, i: int, n: int, hs, acc, changed):
    if (i >= n):
        if al_truthy(changed):
            return xa_air_list_to_vec(reverse(acc))
        else:
            return insts
    else:
        ins = al_vec_ref(insts, i)
        dsts = xa_air_inst_dsts(ins)
        hit = (pairp(dsts) and (al_bool((tail(dsts) is None)) and al_bool((nth(0, head(dsts)) in hs))))
        return xa_air_opt_licm_drop_insts(insts, al_wrap((i + 1)), n, hs, (acc if al_truthy(hit) else cons(ins, acc)), (changed if al_truthy(changed) else hit))

# Removes hoisted instructions from every body block in the block -> instructions map.
def xa_air_opt_licm_drop_blks(bids, bm, hs):
    if (bids is None):
        return bm
    else:
        insts = bm.get(head(bids))
        return xa_air_opt_licm_drop_blks(tail(bids), map_put(bm, head(bids), xa_air_opt_licm_drop_insts(insts, 0, al_len(insts), hs, None, None)), hs)

# Points the def-block entries of hoisted destinations at the preheader.
def xa_air_opt_licm_move_defs(kept, pre, dm):
    if (kept is None):
        return dm
    else:
        return xa_air_opt_licm_move_defs(tail(kept), pre, map_put(dm, nth(0, head(xa_air_inst_dsts(head(kept)))), pre))

# Appends a list to the elements of a vector, returning a new vector.
def xa_air_opt_licm_vec_append(v, i: int, n: int, tail_2, acc):
    if (i >= n):
        return xa_air_list_to_vec(xa_rev_prepend(acc, tail_2))
    else:
        return xa_air_opt_licm_vec_append(v, al_wrap((i + 1)), n, tail_2, cons(al_vec_ref(v, i), acc))

# Loop analysis for header `h`: `(bids pre ps sp mem bar)` with pre = preheader id, 'entry or nil (not transformable).
def xa_air_opt_licm_loop_info(h, hm, preds_m, rn, rpo, bm, blocks, blkidx, valtbl):
    body = xa_air_opt_licm_body_wl(hm.get(h), map_put({}, h, True), preds_m, rn)
    bids = xa_air_opt_licm_body_order(rpo, body, None)
    outs = xa_air_opt_licm_outside_preds(preds_m.get(h), body, None)
    entry_p = al_bool(al_num_eq(h, 0))
    pre = ((sym("entry") if (outs is None) else None) if al_truthy(entry_p) else (head(outs) if (pairp(outs) and (tail(outs) is None)) else None))
    sum_2 = xa_air_opt_licm_summary(bids, bm, blocks, [None, None, None])
    hblk = al_vec_ref(blocks, h)
    hname = xa_air_blk_name(hblk)
    latch_args = xa_air_opt_licm_edge_args(hm.get(h), blocks, hname, None)
    pre_args = (xa_air_opt_licm_edge_args([pre], blocks, hname, None) if numberp(pre) else None)
    ps = (
        {}
        if ((pre is None) or al_truthy(nth(2, sum_2)))
        else xa_air_opt_licm_inv_params(xa_air_blk_params(hblk), 0, latch_args, pre_args, entry_p, valtbl, {})
    )
    return [body, bids, (None if al_truthy(nth(2, sum_2)) else pre), ps, nth(0, sum_2), nth(1, sum_2)]

# True when the preheader's terminator is an unconditional `jump` (so its only successor is the header).
def xa_air_opt_licm_pre_jump_p(pre, blocks):
    if al_eq(pre, sym("entry")):
        return True
    else:
        term = xa_air_blk_term(al_vec_ref(blocks, pre))
        return (
            al_bool((not (term is None))) and
            al_equal(xa_air_opt_licm_opstr(xa_air_term_op(term)), "jump")
        )

# Processes one loop. State `gs` is (vec bm overrides entry-hoisted count); returns the updated state.
def xa_air_opt_licm_one(h, hm, preds_m, rn, rpo, blocks, blkidx, valtbl, gs):
    bm = gs[0]
    dm = gs[1]
    li = xa_air_opt_licm_loop_info(h, hm, preds_m, rn, rpo, bm, blocks, blkidx, valtbl)
    pre = nth(2, li)
    if (pre is None):
        return gs
    else:
        cx = xa_air_opt_licm_mk_cx(nth(0, li), dm, nth(3, li), valtbl, blocks, nth(4, li), nth(5, li), xa_air_opt_licm_pre_jump_p(pre, blocks))
        st = xa_air_opt_licm_sel_blks(nth(1, li), h, bm, blocks, cx, [None, {}])
        kept = xa_air_opt_licm_keep(nth(0, st), {}, None)
        if (kept is None):
            return gs
        else:
            hs = xa_air_opt_licm_dst_set(kept, {})
            bm1 = xa_air_opt_licm_drop_blks(nth(1, li), bm, hs)
            cnt = al_wrap((gs[3] + xa_list_len(kept)))
            if al_eq(pre, sym("entry")):
                return [bm1, dm, kept, cnt]
            else:
                pv = bm1.get(pre)
                return [
                    map_put(bm1, pre, xa_air_opt_licm_vec_append(pv, 0, al_len(pv), kept, None)),
                    xa_air_opt_licm_move_defs(kept, pre, dm),
                    gs[2],
                    cnt
                ]

# Runs xa-air-opt-licm-one over the headers (inner loops first, the entry loop last).
def xa_air_opt_licm_loops(hdrs, hm, preds_m, rn, rpo, blocks, blkidx, valtbl, gs):
    if (hdrs is None):
        return gs
    else:
        return xa_air_opt_licm_loops(tail(hdrs), hm, preds_m, rn, rpo, blocks, blkidx, valtbl, xa_air_opt_licm_one(head(hdrs), hm, preds_m, rn, rpo, blocks, blkidx, valtbl, gs))

# Initial block -> instructions map.
def xa_air_opt_licm_bm_init(blocks, b: int, nb: int, bm):
    if (b >= nb):
        return bm
    else:
        return xa_air_opt_licm_bm_init(blocks, al_wrap((b + 1)), nb, map_put(bm, b, xa_air_blk_insts(al_vec_ref(blocks, b))))

# Rebuilds the block vector from the instruction map (blocks whose instructions did not change are reused).
def xa_air_opt_licm_blks_from_bm(blocks, b: int, nb: int, bm, acc):
    if (b >= nb):
        return reverse(acc)
    else:
        blk = al_vec_ref(blocks, b)
        insts = bm.get(b)
        nblk = (
            blk
            if al_eq(insts, xa_air_blk_insts(blk))
            else xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                insts,
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
        )
        return xa_air_opt_licm_blks_from_bm(blocks, al_wrap((b + 1)), nb, bm, cons(nblk, acc))

# Renames the old entry parameters to fresh names: returns `(new-params subst taken)`.
def xa_air_opt_licm_rename_params(params, valtbl, taken, subst, acc):
    if (params is None):
        return [reverse(acc), subst, taken]
    else:
        p = head(params)
        pn = nth(0, p)
        nn = xa_air_opt_licm_fresh(pn, "_lh", 0, valtbl, taken)
        return xa_air_opt_licm_rename_params(tail(params), valtbl, map_put(taken, nn, True), map_put(subst, pn, [sym("var"), nn]), cons(cons(nn, tail(p)), acc))

# Variable operands passing each entry parameter unchanged (the new preheader's jump arguments).
def xa_air_opt_licm_param_vars(params, acc):
    if (params is None):
        return reverse(acc)
    else:
        return xa_air_opt_licm_param_vars(tail(params), cons([sym("var"), nth(0, head(params))], acc))

# Creates the entry preheader holding `kept`: the new block 0 takes the function parameters and jumps to the old
# entry, whose parameters (and every use of them) are renamed. Returns the new block list.
def xa_air_opt_licm_entry_pre(blks, kept, blkidx, valtbl):
    old = head(blks)
    params = xa_air_blk_params(old)
    rn = xa_air_opt_licm_rename_params(params, valtbl, {}, {}, None)
    renamed = xa_air_mk_blk(
        xa_air_blk_id(old),
        xa_air_blk_name(old),
        nth(0, rn),
        xa_air_blk_insts(old),
        xa_air_blk_term(old),
        xa_air_blk_attrs(old)
    )
    bv = xa_air_list_to_vec(cons(renamed, tail(blks)))
    sv = xa_air_opt_apply_subst_blks(bv, 0, al_len(bv), nth(1, rn), None)
    pname = xa_air_opt_licm_fresh_blk("licm_pre", 0, blkidx)
    pterm = xa_air_mk_term(
        "jump",
        [[sym("blk-ref"), xa_air_blk_name(old), xa_air_opt_licm_param_vars(params, None)]],
        None,
        None
    )
    pblk = xa_air_mk_blk(-1, pname, params, xa_air_list_to_vec(kept), pterm, None)
    return cons(pblk, xa_air_opt_licm_vec_to_list(sv, al_wrap((al_len(sv) - 1)), None))

# Converts a vector to a list.
def xa_air_opt_licm_vec_to_list(v, i: int, acc):
    if (i < 0):
        return acc
    else:
        return xa_air_opt_licm_vec_to_list(v, al_wrap((i - 1)), cons(al_vec_ref(v, i), acc))

# Full analysis and rewrite of a multi-block function known to contain a retreating edge.
def xa_air_opt_licm_run(fn, blocks, blkidx, valtbl):
    nb = al_len(blocks)
    pri = xa_air_opt_blks_pri(blocks, blkidx)
    preds_m = nth(0, pri)
    rpo = nth(1, pri)
    idom = nth(2, pri)
    hm = xa_air_opt_licm_backedges(rpo, blocks, blkidx, idom, {})
    if al_num_eq(al_len(hm), 0):
        return fn
    else:
        rn = xa_air_opt_build_rpo_num(rpo, 0, {})
        gs = xa_air_opt_licm_loops(xa_air_opt_licm_headers(rpo, hm, None), hm, preds_m, rn, rpo, blocks, blkidx, valtbl, [xa_air_opt_licm_bm_init(blocks, 0, nb, {}), {}, None, 0])
        if al_num_eq(gs[3], 0):
            return fn
        else:
            blks = xa_air_opt_licm_blks_from_bm(blocks, 0, nb, gs[0], None)
            blks2 = (blks if (gs[2] is None) else xa_air_opt_licm_entry_pre(blks, gs[2], blkidx, valtbl))
            return xa_air_opt_rebuild_fn(fn, xa_air_list_to_vec(blks2))

# Public AIR-L LICM entry point: hoists loop-invariant, speculation-safe instructions into loop preheaders.
# Returns the input function unchanged when nothing moves; skips handler and `h.case` functions entirely.
def xa_air_opt_licm_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = (al_len(blocks) if vecp(blocks) else 0)
    blkidx = xa_air_fn_blkidx(fn)
    if (nb <= 1):
        return fn
    elif (blkidx is None):
        return fn
    elif (not al_truthy(xa_air_opt_licm_has_retreat_p(blocks, 0, nb, blkidx))):
        return fn
    elif al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb)):
        return fn
    elif al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, nb, None), blocks)):
        return fn
    else:
        return xa_air_opt_licm_run(fn, blocks, blkidx, xa_air_fn_valtbl(fn))

# Block id list `[i, n)` in descending construction order (reversed back to ascending).
def xa_air_opt_licm_iota(i: int, n: int, acc):
    if (i >= n):
        return reverse(acc)
    else:
        return xa_air_opt_licm_iota(al_wrap((i + 1)), n, cons(i, acc))

# Applies xa-air-opt-licm-fn to every function of an AIR-L module record (verification is the caller's job).
def xa_air_opt_licm_mod(lmod):
    return xa_air_mk_mod(
        xa_air_mod_name(lmod),
        xa_air_mod_data(lmod),
        xa_air_opt_licm_fns(xa_air_mod_funcs(lmod), None),
        xa_air_mod_attrs(lmod)
    )

# Tail-recursive function-list loop backing xa-air-opt-licm-mod.
def xa_air_opt_licm_fns(fns, acc):
    if (fns is None):
        return reverse(acc)
    else:
        return xa_air_opt_licm_fns(tail(fns), cons(xa_air_opt_licm_fn(head(fns)), acc))

# Self-test assertion: nil on pass, the check name on failure.
def xa_air_opt_licm_st_check(ok, name):
    if al_truthy(ok):
        return None
    else:
        return name

# Failing check names of a self-test result list, in order.
def xa_air_opt_licm_st_fails(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif (head(xs) is None):
        return xa_air_opt_licm_st_fails(tail(xs), acc)
    else:
        return xa_air_opt_licm_st_fails(tail(xs), cons(head(xs), acc))

# Function record named `fname` in a module's function list, or nil.
def xa_air_opt_licm_st_find_fn_loop(fns, fname):
    if (fns is None):
        return None
    elif al_equal(xa_air_fn_name(head(fns)), fname):
        return head(fns)
    else:
        return xa_air_opt_licm_st_find_fn_loop(tail(fns), fname)

# Function record named `fname` in an AIR module, or nil.
def xa_air_opt_licm_st_find_fn(mod, fname):
    return xa_air_opt_licm_st_find_fn_loop(xa_air_mod_funcs(mod), fname)

# True when an instruction vector defines `dn`.
def xa_air_opt_licm_st_insts_def_p(insts, i: int, n: int, dn):
    if (i >= n):
        return None
    elif al_truthy(xa_air_opt_licm_param_has_p(xa_air_inst_dsts(al_vec_ref(insts, i)), dn)):
        return True
    else:
        return xa_air_opt_licm_st_insts_def_p(insts, al_wrap((i + 1)), n, dn)

# Name of the block defining SSA value `dn` (parameter or instruction) among blocks `b..nb-1`, or nil.
def xa_air_opt_licm_st_def_loop(blocks, b: int, nb: int, dn):
    if (b >= nb):
        return None
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        if (al_truthy(xa_air_opt_licm_param_has_p(xa_air_blk_params(blk), dn)) or
            al_truthy(xa_air_opt_licm_st_insts_def_p(insts, 0, al_len(insts), dn))):
            return xa_air_blk_name(blk)
        else:
            return xa_air_opt_licm_st_def_loop(blocks, al_wrap((b + 1)), nb, dn)

# Name of the block defining SSA value `dn` in a function, or nil.
def xa_air_opt_licm_st_def_blk(fn, dn):
    blocks = xa_air_fn_blocks(fn)
    return xa_air_opt_licm_st_def_loop(blocks, 0, al_len(blocks), dn)

# Positive fixtures: simple, entry-header, nested, constant-divisor, header-load and fixnum-bits hoisting.
def xa_air_opt_licm_st_pos_src():
    return ("  (func licm_simple ((n i64) (k i64)) -> (i64)\n" + "    (attrs (effects trap div))\n" + "    (block entry ((n i64) (k i64))\n" + "      (= (k3 i64) (l.mul k (i 3)))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (kk i64) (l.mul k (i 7)))\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (t1 i64) (l.add kk k3))\n" + "      (= (q5 i64) (l.sdiv t1 (i 5)))\n" + "      (= (t2 i64) (l.add acc q5))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 t2)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func licm_entry ((i i64) (n i64) (a i64) (acc i64)) -> (i64)\n" + "    (attrs (effects div))\n" + "    (block entry ((i i64) (n i64) (a i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (a2 i64) (l.mul a a))\n" + "      (= (a3 i64) (l.add a2 (i 5)))\n" + "      (= (s i64) (l.add acc a3))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (entry i2 n a s)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func licm_nested ((n i64) (m i64) (k i64)) -> (i64)\n" + "    (attrs (effects div))\n" + "    (block entry ((n i64) (m i64) (k i64))\n" + "      (jump (oh (i 0) (i 0))))\n" + "    (block oh ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c opre done))\n" + "    (block opre ()\n" + "      (jump (ih (i 0) acc)))\n" + "    (block ih ((j i64) (acc2 i64)) (attrs loop-header)\n" + "      (= (c2 b1) (l.lt j m))\n" + "      (br c2 ibody olatch))\n" + "    (block ibody ()\n" + "      (= (kk i64) (l.mul k (i 9)))\n" + "      (= (ik i64) (l.mul i kk))\n" + "      (= (s i64) (l.add acc2 ik))\n" + "      (= (j2 i64) (l.add j (i 1)))\n" + "      (jump (ih j2 s)))\n" + "    (block olatch ()\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (oh i2 acc2)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func licm_load ((p ptr) (n i64)) -> (i64)\n" + "    (attrs (effects read div))\n" + "    (block entry ((p ptr) (n i64))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (ln i64) (l.load (type i64) p (i 8)))\n" + "      (= (q ptr) (l.ptr.add p (i 16)))\n" + "      (= (c b1) (l.lt i ln))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (w i64) (l.load (type i64) q (i 0)))\n" + "      (= (s i64) (l.add acc w))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 s)))\n" + "    (block done ()\n" + "      (ret acc)))\n")

# Negative fixtures: guarded/zero division, loads across a store or call, missing preheader, GC-moved pointer bits.
def xa_air_opt_licm_st_neg_src():
    return ("  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps))\n" + "    (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n" + "  (func licm_div ((n i64) (d i64)) -> (i64)\n" + "    (attrs (effects trap div))\n" + "    (block entry ((n i64) (d i64))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c chk done))\n" + "    (block chk ()\n" + "      (= (nz b1) (l.ne d (i 0)))\n" + "      (br nz dv skip))\n" + "    (block dv ()\n" + "      (= (qd i64) (l.sdiv n d))\n" + "      (= (q0 i64) (l.sdiv n (i 0)))\n" + "      (= (s i64) (l.add qd q0))\n" + "      (jump (lt s)))\n" + "    (block skip ()\n" + "      (jump (lt acc)))\n" + "    (block lt ((a2 i64))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 a2)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func licm_store ((p ptr) (n i64)) -> (i64)\n" + "    (attrs (effects read write div))\n" + "    (block entry ((p ptr) (n i64))\n" + "      (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (ln i64) (l.load (type i64) p (i 8)))\n" + "      (= (c b1) (l.lt i ln))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (l.store (type i64) p (i 8) i)\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2)))\n" + "    (block done ()\n" + "      (ret i)))\n" + "  (func licm_call ((x val) (fx val (fix)) (n i64)) -> (i64)\n" + "    (attrs (effects read alloc move hp trap div))\n" + "    (block entry ((x val) (fx val (fix)) (n i64))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (ln i64) (l.load (type i64) x (i 7)))\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (xb i64) (l.val.bits x))\n" + "      (= (xm i64) (l.and xb (i 4095)))\n" + "      (= (fb i64) (l.val.bits fx))\n" + "      (= (fm i64) (l.sar fb (i 3)))\n" + "      (= (r val) (call helper x))\n" + "      (= (s1 i64) (l.add acc xm))\n" + "      (= (s2 i64) (l.add s1 fm))\n" + "      (= (s i64) (l.add s2 ln))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 s)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func licm_nopre ((n i64) (k i64) (f b1)) -> (i64)\n" + "    (attrs (effects div))\n" + "    (block entry ((n i64) (k i64) (f b1))\n" + "      (br f a b))\n" + "    (block a ()\n" + "      (jump (hdr (i 0))))\n" + "    (block b ()\n" + "      (jump (hdr (i 1))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (kk i64) (l.mul k (i 7)))\n" + "      (= (i2 i64) (l.add i kk))\n" + "      (= (c b1) (l.lt i2 n))\n" + "      (br c (hdr i2) done))\n" + "    (block done ()\n" + "      (ret i)))\n")

# Round-2 regression fixtures: narrow divisors that truncate to zero, a hoisted `len-of` fact whose referent is a
# free re-tag, and an all-immediate header load ahead of a variable header load.
def xa_air_opt_licm_st_r2_src():
    return ("  (func licm_divw ((x8 i8) (x16 i16) (x32 i32) (x64 i64) (n i64)) -> (i64)\n" + "    (attrs (effects trap div))\n" + "    (block entry ((x8 i8) (x16 i16) (x32 i32) (x64 i64) (n i64))\n" + "      (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (q8 i8) (l.sdiv x8 (i 256)))\n" + "      (= (q16 i16) (l.udiv x16 (i 65536)))\n" + "      (= (q32 i32) (l.srem x32 (i 4294967296)))\n" + "      (= (q8n i8) (l.urem x8 (i -256)))\n" + "      (= (q8ok i8) (l.sdiv x8 (i 3)))\n" + "      (= (q64ok i64) (l.sdiv x64 (i 4294967296)))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2)))\n" + "    (block done ()\n" + "      (ret i)))\n" + "  (func licm_lenof ((x val) (k i64) (n i64)) -> (i64)\n" + "    (attrs (effects div))\n" + "    (block entry ((x val) (k i64) (n i64))\n" + "      (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (xb i64) (l.val.bits x))\n" + "      (= (y i64) (l.and k (i 7)) (facts (len-of xb)))\n" + "      (= (i2 i64) (l.add i y))\n" + "      (jump (hdr i2)))\n" + "    (block done ()\n" + "      (ret i)))\n" + "  (func licm_ldimm ((p ptr) (n i64)) -> (i64)\n" + "    (attrs (effects read div))\n" + "    (block entry ((p ptr) (n i64))\n" + "      (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (g i64) (l.load (type i64) (data licm_d) (i 0)))\n" + "      (= (ln i64) (l.load (type i64) p (i 8)))\n" + "      (= (c b1) (l.lt i ln))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2)))\n" + "    (block done ()\n" + "      (ret i)))\n")

# Parses, hoists and verifies the privileged fixture module, returning `(fn-or-nil verify-ok)` lookups by name.
def xa_air_opt_licm_st_mod():
    src = ("(air-module licm_st (attrs privileged) (data licm_d string \"abcdefgh\")\n" + (xa_air_opt_licm_st_pos_src() + (xa_air_opt_licm_st_neg_src() + (xa_air_opt_licm_st_r2_src() + ")\n"))))
    pr = xa_air_parse_str(src)
    if al_truthy(xa_air_err_p(pr)):
        return None
    else:
        m = xa_air_opt_licm_mod(tail(pr))
        v0 = xa_air_verify_mod_opts(tail(pr), True)
        v1 = xa_air_verify_mod_opts(m, True)
        return [m, al_bool((not (head(v0) is None))), al_bool((not (head(v1) is None)))]

# True when SSA value `dn` of function `fname` is defined in a block named `bname` (nil `bname`: any block 0).
def xa_air_opt_licm_st_at_p(m, fname, dn, bname):
    fn = xa_air_opt_licm_st_find_fn(m, fname)
    return (
        al_bool((not (fn is None))) and
        al_equal(xa_air_opt_licm_st_def_blk(fn, dn), (xa_air_blk_name(xa_air_fn_blocks(fn)[0]) if (bname is None) else bname))
    )

# Round-2 checks over the transformed module `m`: truncated-zero divisors stay, non-zero ones move, a `len-of`
# referent moves with its user, and an immediate header load stays ordered before the variable load it precedes.
def xa_air_opt_licm_st_r2_checks(m):
    return [
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_divw", "q8", "body"), "licm-div-i8-256"),
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_divw", "q16", "body"), "licm-div-i16-65536"),
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_divw", "q32", "body"), "licm-div-i32-2^32"),
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_divw", "q8n", "body"), "licm-div-i8-neg256"),
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_divw", "q8ok", "entry"), "licm-div-i8-3"),
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_divw", "q64ok", "entry"), "licm-div-i64-2^32"),
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_lenof", "y", "entry"), "licm-lenof-user"),
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_lenof", "xb", "entry"), "licm-lenof-referent"),
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_ldimm", "g", "entry"), "licm-ldimm-kept"),
        xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_ldimm", "ln", "entry"), "licm-ldimm-next")
    ]

# Runs the LICM self-test: positive hoists land in the expected preheaders, every negative stays put, and the
# transformed module passes the privileged AIR verifier. Returns nil on success or a list of failing check names.
def xa_air_opt_licm_selftest():
    r = xa_air_opt_licm_st_mod()
    if (r is None):
        return ["licm-parse"]
    else:
        m = nth(0, r)
        entry_fn = xa_air_opt_licm_st_find_fn(m, "licm_entry")
        checks = [
            xa_air_opt_licm_st_check(nth(1, r), "licm-fixture-verify"),
            xa_air_opt_licm_st_check(nth(2, r), "licm-out-verify"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_simple", "kk", "entry"), "licm-simple-kk"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_simple", "t1", "entry"), "licm-simple-t1"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_simple", "q5", "entry"), "licm-simple-div5"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_simple", "c", "hdr"), "licm-simple-b1-stays"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_simple", "i2", "body"), "licm-simple-iv-stays"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_entry", "a3", None), "licm-entry-a3"),
            xa_air_opt_licm_st_check((
                al_bool((not (entry_fn is None))) and
                al_bool((not al_equal(xa_air_blk_name(xa_air_fn_blocks(entry_fn)[0]), "entry")))
            ), "licm-entry-preheader"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_nested", "kk", "entry"), "licm-nested-outer"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_nested", "ik", "opre"), "licm-nested-inner"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_load", "ln", "entry"), "licm-load-hdr"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_load", "q", "entry"), "licm-ptr-add"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_load", "w", "body"), "licm-load-body-stays"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_div", "qd", "dv"), "licm-div-guarded"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_div", "q0", "dv"), "licm-div-zero"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_store", "ln", "hdr"), "licm-load-store"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_call", "ln", "hdr"), "licm-load-call"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_call", "xm", "body"), "licm-gc-ptr-bits"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_call", "fm", "entry"), "licm-gc-fix-bits"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_nopre", "kk", "hdr"), "licm-no-preheader")
        ]
        return xa_air_opt_licm_st_fails(append(checks, xa_air_opt_licm_st_r2_checks(m)), None)

