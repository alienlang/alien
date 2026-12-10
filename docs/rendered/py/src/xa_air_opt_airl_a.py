# [Alien pure view (python) | 150 fns, 0 structs | 0 effectful]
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Tag-0 & constant-i64 helpers
# Checks whether an i64 operand is provably a multiple of 8 (low 3 tag bits == 0) for tag0/mask optimizations.
def xa_air_opt_l_op_tag0_p(opnd, tag0_m):
    if (not pairp(opnd)):
        return None
    else:
        tag = head(opnd)
        if al_eq(tag, sym("imm-i")):
            return al_bool(al_num_eq((nth(1, opnd) % 8), 0))
        elif al_eq(tag, sym("var")):
            return al_bool((nth(1, opnd) in tag0_m))
        else:
            return None

# Tail-recursive helper searching for an unsigned 64-bit power-of-two exponent in 1..63, or -1.
def xa_air_opt_u64_pow2_exp_loop(n, p, k):
    if (k > 63):
        return -1
    elif al_num_eq(n, p):
        return k
    elif (n < p):
        return -1
    else:
        return xa_air_opt_u64_pow2_exp_loop(n, (p * 2), al_wrap((k + 1)))

# Returns the base-2 exponent for powers of two in 2..2^63, or -1; used by constant div/rem strength reduction.
def xa_air_opt_u64_pow2_exp(n):
    if ((not numberp(n)) or f64p(n) or (n < 2)):
        return -1
    else:
        return xa_air_opt_u64_pow2_exp_loop(n, 2, 1)

# Computes (ceil(log2(d)) . 2^ceil(log2(d))) for Granlund-Montgomery unsigned division magic synthesis.
def xa_air_opt_ceil_log2_pair(d, p, k):
    if (d < p):
        return cons(k, p)
    else:
        return xa_air_opt_ceil_log2_pair(d, (p * 2), al_wrap((k + 1)))

# Reinterprets a signed 64-bit integer as its unsigned [0, 2^64-1] value for udiv/urem constant folding.
def xa_air_opt_u64_wrap(n):
    if (n < 0):
        return (n + 18446744073709551616)
    else:
        return n

# Wraps an unsigned 64-bit value [0, 2^64-1] back into signed two's-complement 64-bit range.
def xa_air_opt_i64_wrap(n):
    if (n >= 9223372036854775808):
        return (n - 18446744073709551616)
    else:
        return n

# Allocates a fresh suffixed SSA or block name that does not collide with existing keys in valtbl.
def xa_air_opt_fresh_var(pfx, id, valtbl):
    cand = (pfx + number_to_string(id))
    if ((not (valtbl is None)) and (cand in valtbl)):
        return xa_air_opt_fresh_var(pfx, al_wrap((id + 1)), valtbl)
    else:
        return cons(cand, al_wrap((id + 1)))

# Classifies an AIR-L val operand as statically 'k-nil or 'k-non-nil to detect boolean l.select patterns.
def xa_air_opt_val_kind(opnd, def_m):
    if (not pairp(opnd)):
        return None
    else:
        tag = head(opnd)
        if al_eq(tag, sym("imm-nil")):
            return sym("k-nil")
        elif (al_eq(tag, sym("imm-t")) or
            al_eq(tag, sym("imm-sym")) or
            al_eq(tag, sym("imm-i")) or
            al_eq(tag, sym("imm-f")) or
            al_eq(tag, sym("imm-str")) or
            al_eq(tag, sym("imm-data"))):
            return sym("k-non-nil")
        elif al_eq(tag, sym("var")):
            d = def_m.get(nth(1, opnd))
            if (d is None):
                return None
            elif al_eq(head(d), sym("const-nil")):
                return sym("k-nil")
            elif (al_eq(head(d), sym("const-fix")) or
                al_eq(head(d), sym("const-non-nil")) or
                al_eq(head(d), sym("fix-word"))):
                return sym("k-non-nil")
            else:
                return None
        else:
            return None

# Matches (l.eq v 7) or (l.ne v 7) (either argument order) representing a runtime nil-tag test.
def xa_air_opt_match_eq7_var(opstr, args):
    if ((al_equal(opstr, "l.eq") or al_equal(opstr, "l.ne")) and
        pairp(args) and
        pairp(tail(args)) and
        (tail(tail(args)) is None)):
        a0 = nth(0, args)
        a1 = nth(1, args)
        if (al_eq(xa_air_v_op_tag(a0), sym("var")) and
            al_eq(xa_air_v_op_tag(a1), sym("imm-i")) and
            al_num_eq(xa_air_v_op_arg1(a1), 7)):
            return xa_air_v_op_arg1(a0)
        elif (al_eq(xa_air_v_op_tag(a1), sym("var")) and
            al_eq(xa_air_v_op_tag(a0), sym("imm-i")) and
            al_num_eq(xa_air_v_op_arg1(a0), 7)):
            return xa_air_v_op_arg1(a1)
        else:
            return None
    else:
        return None

# Resolves an AIR-L i64 operand to a known integer constant from 'imm-i or the propagated ci64-m map.
def xa_air_opt_l_op_const_i64(opnd, ci64_m):
    if (not pairp(opnd)):
        return None
    else:
        tag = head(opnd)
        if al_eq(tag, sym("imm-i")):
            return cons(True, nth(1, opnd))
        elif al_eq(tag, sym("var")):
            return xa_sb_get(nth(1, opnd), ci64_m)
        else:
            return None

# Constant-folds AIR-L binary i64 arithmetic/bitwise/shift ops (61-bit fast path + full 64-bit bitwise/shift).
def xa_air_opt_l_eval_bin(opstr, a, b):
    if (not (al_truthy(xa_air_l_fixnum_fits(a)) and al_truthy(xa_air_l_fixnum_fits(b)))):
        return xa_air_opt_l_eval_bin64(opstr, a, b)
    elif al_equal(opstr, "l.add"):
        r = (a + b)
        if al_truthy(xa_air_l_fixnum_fits(r)):
            return cons(True, r)
        else:
            return None
    elif al_equal(opstr, "l.sub"):
        r = (a - b)
        if al_truthy(xa_air_l_fixnum_fits(r)):
            return cons(True, r)
        else:
            return None
    elif al_equal(opstr, "l.mul"):
        r = (a * b)
        if al_truthy(xa_air_l_fixnum_fits(r)):
            return cons(True, r)
        else:
            return None
    elif al_equal(opstr, "l.and"):
        return cons(True, (a & b))
    elif al_equal(opstr, "l.or"):
        return cons(True, (a | b))
    elif al_equal(opstr, "l.xor"):
        return cons(True, (a ^ b))
    elif al_equal(opstr, "l.sar"):
        return cons(True, (a >> ((b & 63) & 63)))
    elif al_equal(opstr, "l.shr"):
        if (a >= 0):
            return cons(True, (a >> ((b & 63) & 63)))
        else:
            return xa_air_opt_l_eval_bin64(opstr, a, b)
    elif al_equal(opstr, "l.shl"):
        s = (b & 63)
        if al_num_eq(s, 0):
            return cons(True, a)
        elif al_num_eq(a, 0):
            return cons(True, 0)
        elif (s > 60):
            return xa_air_opt_l_eval_bin64(opstr, a, b)
        else:
            r = (a * xa_air_opt_pow2_val(s, 1))
            if al_truthy(xa_air_l_fixnum_fits(r)):
                return cons(True, r)
            else:
                return xa_air_opt_l_eval_bin64(opstr, a, b)
    else:
        return None

# Constant-folds signed and unsigned AIR-L integer comparisons (l.eq..l.uge) on two integer constants.
def xa_air_opt_l_eval_cmp(opstr, a, b):
    if al_equal(opstr, "l.eq"):
        return cons(True, al_bool(al_num_eq(a, b)))
    elif al_equal(opstr, "l.ne"):
        return cons(True, al_bool((not al_num_eq(a, b))))
    elif al_equal(opstr, "l.lt"):
        return cons(True, al_bool((a < b)))
    elif al_equal(opstr, "l.le"):
        return cons(True, al_bool((a <= b)))
    elif al_equal(opstr, "l.gt"):
        return cons(True, al_bool((a > b)))
    elif al_equal(opstr, "l.ge"):
        return cons(True, al_bool((a >= b)))
    elif al_equal(opstr, "l.ult"):
        return cons(True, xa_air_opt_u64_lt(a, b))
    elif al_equal(opstr, "l.ule"):
        return cons(True, (True if al_num_eq(a, b) else xa_air_opt_u64_lt(a, b)))
    elif al_equal(opstr, "l.ugt"):
        return cons(True, xa_air_opt_u64_lt(b, a))
    elif al_equal(opstr, "l.uge"):
        return cons(True, (True if al_num_eq(a, b) else xa_air_opt_u64_lt(b, a)))
    else:
        return None

# Returns the static boolean truth value for reflexive integer comparisons (x op x).
def xa_air_opt_l_same_cmp_truth(opstr):
    if (al_equal(opstr, "l.eq") or
        al_equal(opstr, "l.le") or
        al_equal(opstr, "l.ge") or
        al_equal(opstr, "l.ule") or
        al_equal(opstr, "l.uge")):
        return cons(True, True)
    elif (al_equal(opstr, "l.ne") or
        al_equal(opstr, "l.lt") or
        al_equal(opstr, "l.gt") or
        al_equal(opstr, "l.ult") or
        al_equal(opstr, "l.ugt")):
        return cons(True, None)
    else:
        return None

# Materializes a folded AIR-L b1 constant as (l.eq 0 0) for true or (l.eq 0 1) for false.
def xa_air_opt_l_b1_fold_inst(dsts, src, attrs, truth_p):
    rhs = (
        [[sym("imm-i"), 0], [sym("imm-i"), 0]]
        if al_truthy(truth_p)
        else [[sym("imm-i"), 0], [sym("imm-i"), 1]]
    )
    return xa_air_mk_inst(dsts, "l.eq", rhs, None, src, attrs)

# Recognizes values that have a fixnum fact or are made by l.fix.word, which masks off the tag bits.
def xa_air_opt_l_val_has_fix_p(opnd, valtbl, blocks):
    if (not al_eq(xa_air_v_op_tag(opnd), sym("var"))):
        return None
    else:
        vn = xa_air_v_op_arg1(opnd)
        ent = xa_air_v_val_entry(vn, valtbl)
        if (ent is None):
            return None
        elif al_truthy(xa_air_v_has_fact_p(nth(2, ent), "fix")):
            return True
        else:
            op0 = nth(5, ent)
            op = (op0 if stringp(op0) else str(op0))
            return (
                True
                if al_equal(op, "l.fix.word")
                else (
                    xa_air_v_chain_has_fact_loop(vn, "fix", valtbl, blocks, {}, 0)
                    if (al_equal(op, "h.refine") or al_equal(op, "h.check"))
                    else None
                )
            )

# Predicate matching the AIR-L binary i64 arithmetic, bitwise, and shift opcodes handled by strength reduction.
def xa_air_opt_l_bin_op_p(opstr):
    if ((al_len(opstr) < 3) or (not al_num_eq(al_at(opstr, 0), 108))):
        return None
    else:
        c2 = al_at(opstr, 2)
        if al_num_eq(c2, 97):
            return (al_equal(opstr, "l.add") or al_equal(opstr, "l.and"))
        elif al_num_eq(c2, 109):
            return al_equal(opstr, "l.mul")
        elif al_num_eq(c2, 111):
            return al_equal(opstr, "l.or")
        elif al_num_eq(c2, 115):
            return (
                al_equal(opstr, "l.sub") or
                (al_equal(opstr, "l.shl") or (al_equal(opstr, "l.sar") or al_equal(opstr, "l.shr")))
            )
        elif al_num_eq(c2, 120):
            return al_equal(opstr, "l.xor")
        else:
            return None

# Predicate matching the ten signed and unsigned AIR-L integer comparison opcodes.
def xa_air_opt_l_cmp_op_p(opstr):
    if ((al_len(opstr) < 3) or (not al_num_eq(al_at(opstr, 0), 108))):
        return None
    else:
        c2 = al_at(opstr, 2)
        if al_num_eq(c2, 101):
            return al_equal(opstr, "l.eq")
        elif al_num_eq(c2, 103):
            return (al_equal(opstr, "l.gt") or al_equal(opstr, "l.ge"))
        elif al_num_eq(c2, 108):
            return (al_equal(opstr, "l.lt") or al_equal(opstr, "l.le"))
        elif al_num_eq(c2, 110):
            return al_equal(opstr, "l.ne")
        elif al_num_eq(c2, 117):
            return (
                al_equal(opstr, "l.ult") or
                (al_equal(opstr, "l.ule") or (al_equal(opstr, "l.ugt") or al_equal(opstr, "l.uge")))
            )
        else:
            return None

# Identify comparison results that the native backends already materialize as full-width 0 or 1.
def xa_air_opt_l_cmp_result_p(op, valtbl):
    return (
        (
            lambda def_op:
                al_or(xa_air_opt_l_cmp_op_p(def_op), lambda: al_equal(def_op, "l.fcmp"))
        )(str(nth(5, xa_air_v_val_entry(xa_air_v_op_arg1(op), valtbl))))
        if al_eq(xa_air_v_op_tag(op), sym("var"))
        else None
    )

# Bypass an SSA count mask at the shift use. AIR reduces every shift count modulo 64,
# including shifts of narrow integers. Normal DCE handles an otherwise unused mask.
def xa_air_opt_l_unmask_shift_count(op, valtbl, blocks):
    if (not al_eq(xa_air_v_op_tag(op), sym("var"))):
        return op
    else:
        ent = xa_air_v_val_entry(xa_air_v_op_arg1(op), valtbl)
        if (not al_equal(str(nth(5, ent)), "l.and")):
            return op
        else:
            blk = xa_air_v_blk_at(blocks, nth(3, ent))
            ins = xa_air_v_inst_at(xa_air_blk_insts(blk), nth(4, ent))
            args = xa_air_inst_args(ins)
            a = nth(0, args)
            b = nth(1, args)
            if al_equal(a, [sym("imm-i"), 63]):
                return b
            elif al_equal(b, [sym("imm-i"), 63]):
                return a
            else:
                return op

# Remove a nearby block from the remaining layout, rebuilding only the short prefix scanned.
def xa_air_opt_remove_nearby_block(ord, bid, budget, prefix):
    if ((ord is None) or al_num_eq(budget, 0)):
        return None
    elif al_num_eq(head(ord), bid):
        return cons(True, xa_rev_prepend(prefix, tail(ord)))
    else:
        return xa_air_opt_remove_nearby_block(tail(ord), bid, al_wrap((budget - 1)), cons(head(ord), prefix))

# Recognize a hot single-block loop whose body can fall through to the condition.
# Leave the exit immediately after the condition so the only loop branch is the backedge.
def xa_air_opt_loop_layout_body(head_2, ord, blks, bmap):
    term = xa_air_blk_term(head_2)
    args = xa_air_term_args(term)
    take = nth(1, args)
    if (al_equal(str(xa_air_term_op(term)), "br") and (xa_air_v_op_arg2(take) is None)):
        body_id = bmap.get(xa_air_v_op_arg1(take))
        exit_id = bmap.get(xa_air_v_op_arg1(nth(2, args)))
        rest = (
            None
            if ((body_id is None) or al_num_eq(body_id, 0))
            else xa_air_opt_remove_nearby_block(ord, body_id, 8, None)
        )
        if (pairp(tail(rest)) and al_equal(head(tail(rest)), exit_id)):
            body = xa_air_v_blk_at(blks, body_id)
            attrs = xa_air_blk_attrs(body)
            back = xa_air_blk_term(body)
            if ((xa_air_blk_params(body) is None) and
                (not al_truthy(xa_air_v_has_attr_p(attrs, "cold"))) and
                (not al_truthy(xa_air_v_has_attr_p(attrs, "handler"))) and
                (not al_truthy(xa_air_v_has_attr_p(attrs, "loop-header"))) and
                al_equal(str(xa_air_term_op(back)), "jump") and
                al_equal(xa_air_v_op_arg1(head(xa_air_term_args(back))), xa_air_blk_name(head_2))):
                return cons(body_id, tail(rest))
            else:
                return None
        else:
            return None
    else:
        return None

# Rotate native block layout while leaving every CFG edge and its copies in place.
# Record new loop-body alignment in the returned map for the x86-64 emitter.
def xa_air_opt_loop_layout(ord, blks, bmap, acc, align_m):
    if (ord is None):
        return cons(reverse(acc), align_m)
    else:
        bid = head(ord)
        blk = xa_air_v_blk_at(blks, bid)
        attrs = xa_air_blk_attrs(blk)
        rot = (
            xa_air_opt_loop_layout_body(blk, tail(ord), blks, bmap)
            if ((bid > 0) and
                pairp(attrs) and
                al_truthy(xa_air_v_has_attr_p(attrs, "loop-header")) and
                (not al_truthy(xa_air_v_has_attr_p(attrs, "cold"))) and
                (not al_truthy(xa_air_v_has_attr_p(attrs, "handler"))))
            else None
        )
        if (rot is None):
            return xa_air_opt_loop_layout(tail(ord), blks, bmap, cons(bid, acc), align_m)
        else:
            m = ({} if (align_m is None) else align_m)
            return xa_air_opt_loop_layout(tail(rot), blks, bmap, cons(bid, cons(head(rot), acc)), map_put(map_put(m, bid, sym("head")), head(rot), sym("body")))

# Checks whether a single fact ("fix" or fixnum-bounded range) proves an i64 value fits in signed 61 bits.
def xa_air_opt_l_fact_fit61_p(f):
    if al_equal(f, "fix"):
        return True
    elif (pairp(f) and al_equal(head(f), "range") and pairp(tail(f)) and pairp(tail(tail(f)))):
        return (xa_air_l_fixnum_fits(nth(2, f)) if al_truthy(xa_air_l_fixnum_fits(nth(1, f))) else None)
    else:
        return None

# Checks whether any fact in a list proves an i64 value fits in signed 61 bits.
def xa_air_opt_l_facts_fit61_p(flist):
    if (flist is None):
        return None
    elif al_truthy(xa_air_opt_l_fact_fit61_p(head(flist))):
        return True
    else:
        return xa_air_opt_l_facts_fit61_p(tail(flist))

# Tests whether an i64 operand is provably signed 61-bit so (l.sar (l.shl x 3) 3) can safely fold to x.
def xa_air_opt_l_op_fit61_p(opnd, fit61_m, valtbl):
    if (not pairp(opnd)):
        return None
    else:
        tag = head(opnd)
        if al_eq(tag, sym("imm-i")):
            return xa_air_l_fixnum_fits(nth(1, opnd))
        elif al_eq(tag, sym("var")):
            vn = nth(1, opnd)
            return (True if (vn in fit61_m) else xa_air_opt_l_facts_fit61_p(xa_air_v_val_facts(vn, valtbl)))
        else:
            return None

# Identifies instructions that may mutate heap memory or trigger GC/calls, invalidating intra-block f64 forwarding.
def xa_air_opt_l_sr_kills_mem_p(ins):
    op = xa_air_inst_op(ins)
    opstr = str(op)
    info = xa_air_op_info(op)
    if (info is None):
        return True
    else:
        eff = xa_air_opt_inst_eff_with_info(ins, info)
        return al_or(
            xa_air_v_any_call_op_p(opstr),
            lambda: (
                al_equal(opstr, "h.mv.call") or
                (
                    al_equal(opstr, "l.alloc.fill") or
                    (
                        al_equal(opstr, "l.store") or
                        (
                            al_equal(opstr, "l.storex") or
                            (
                                al_equal(opstr, "l.store.wb") or
                                (
                                    al_equal(opstr, "l.store.rel") or
                                    (
                                        al_equal(opstr, "l.store.sc") or
                                        (
                                            al_equal(opstr, "l.memcpy") or
                                            (
                                                al_equal(opstr, "l.memset") or
                                                (
                                                    al_equal(opstr, "l.tc.store") or
                                                    (
                                                        al_equal(opstr, "v.store") or
                                                        (
                                                            al_equal(opstr, "l.cas") or
                                                            (
                                                                al_equal(opstr, "l.xchg") or
                                                                (
                                                                    al_equal(opstr, "l.xadd") or
                                                                    (
                                                                        al_equal(opstr, "l.sys") or
                                                                        (
                                                                            al_equal(opstr, "h.arena.enter") or
                                                                            (
                                                                                al_equal(opstr, "h.arena.exit") or
                                                                                (
                                                                                    al_equal(opstr, "h.catch.enter") or
                                                                                    (
                                                                                        al_equal(opstr, "h.catch.exit") or
                                                                                        (al_bool((not al_equal(opstr, "l.alloc"))) and al_bool((not al_num_eq((eff & 130), 0))))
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

# Matches (l.val.bits (l.tag p k)) via def-m and returns tag k so (l.and ... 7) folds to a constant.
def xa_air_opt_l_match_tag_valbits(x_op, def_m):
    if (not al_eq(xa_air_v_op_tag(x_op), sym("var"))):
        return None
    else:
        dx = def_m.get(xa_air_v_op_arg1(x_op))
        if ((not (dx is None)) and
            al_eq(head(dx), sym("val-bits")) and
            al_eq(xa_air_v_op_tag(nth(1, dx)), sym("var"))):
            dv = def_m.get(xa_air_v_op_arg1(nth(1, dx)))
            if ((not (dv is None)) and al_eq(head(dv), sym("tag"))):
                return cons(True, nth(2, dv))
            else:
                return None
        else:
            return None

# Matches chained wrapping i64 l.add/l.sub with constants via def-m, returning (base-op combined-imm) when signed 32-bit.
def xa_air_opt_l_match_add_imm(opstr, a0, a1, ca, cb, def_m):
    if ((al_equal(opstr, "l.add") or al_equal(opstr, "l.sub")) and
        al_eq(xa_air_v_op_tag(a0), sym("var")) and
        (not (cb is None)) and
        numberp(tail(cb)) and
        (not f64p(tail(cb)))):
        da = def_m.get(xa_air_v_op_arg1(a0))
        if ((not (da is None)) and al_eq(head(da), sym("add-imm"))):
            d1 = nth(2, da)
            k2 = tail(cb)
            comb = ((d1 + k2) if al_equal(opstr, "l.add") else (d1 - k2))
            if ((comb >= -2147483648) and (comb <= 2147483647)):
                return [nth(1, da), comb]
            else:
                return None
        else:
            return None
    elif (al_equal(opstr, "l.add") and
        al_eq(xa_air_v_op_tag(a1), sym("var")) and
        (not (ca is None)) and
        numberp(tail(ca)) and
        (not f64p(tail(ca)))):
        db = def_m.get(xa_air_v_op_arg1(a1))
        if ((not (db is None)) and al_eq(head(db), sym("add-imm"))):
            comb = (nth(2, db) + tail(ca))
            if ((comb >= -2147483648) and (comb <= 2147483647)):
                return [nth(1, db), comb]
            else:
                return None
        else:
            return None
    else:
        return None

# Matches an f64 l.load against a tracked f64 store to a fresh l.alloc (directly or via l.tag) for box forwarding.
def xa_air_opt_l_match_f64_load(args, valtbl, def_m, fstore_m):
    mops = xa_air_v_mem_operands(args)
    mty = nth(0, mops)
    base_op = nth(1, mops)
    off_op = nth(2, mops)
    if (((mty is None) or al_equal(str(mty), "f64")) and
        al_eq(xa_air_v_op_tag(base_op), sym("var")) and
        al_eq(xa_air_v_op_tag(off_op), sym("imm-i"))):
        bname = xa_air_v_op_arg1(base_op)
        loff = xa_air_v_op_arg1(off_op)
        dh = fstore_m.get(bname)
        if ((not (dh is None)) and al_num_eq(loff, head(dh))):
            return tail(dh)
        else:
            dv = def_m.get(bname)
            if ((not (dv is None)) and
                al_eq(head(dv), sym("tag")) and
                al_eq(xa_air_v_op_tag(nth(1, dv)), sym("var"))):
                th = fstore_m.get(xa_air_v_op_arg1(nth(1, dv)))
                if ((not (th is None)) and al_num_eq((loff + nth(2, dv)), head(th))):
                    return tail(th)
                else:
                    return None
            else:
                return None
    else:
        return None

# Tracks a single-entry f64 store to a freshly allocated l.alloc base at a constant offset for load forwarding.
def xa_air_opt_l_update_fstore(args, valtbl, alloc_m):
    if (alloc_m is None):
        return None
    else:
        mops = xa_air_v_mem_operands(args)
        mty = nth(0, mops)
        base_op = nth(1, mops)
        off_op = nth(2, mops)
        val_op = nth(3, mops)
        if (((mty is None) or al_equal(str(mty), "f64")) and
            (not (val_op is None)) and
            al_equal(str(xa_air_v_op_type(val_op, valtbl)), "f64") and
            al_eq(xa_air_v_op_tag(base_op), sym("var")) and
            al_eq(xa_air_v_op_tag(off_op), sym("imm-i")) and
            (xa_air_v_op_arg1(base_op) in alloc_m)):
            return map_put({}, xa_air_v_op_arg1(base_op), cons(xa_air_v_op_arg1(off_op), val_op))
        else:
            return None

# Records a type-safe copy/immediate replacement in subst and propagates tag0, ci64, def, and fit61 metadata.
def xa_air_opt_l_copy_to_op(d0, rep_op, d0ty, valtbl, tag0_m, ci64_m, def_m, fit61_m, subst):
    is_var = al_eq(xa_air_v_op_tag(rep_op), sym("var"))
    same_ty = (al_equal(str(xa_air_v_op_type(rep_op, valtbl)), d0ty) if al_truthy(is_var) else None)
    is_i64_imm = (al_equal(d0ty, "i64") and al_eq(xa_air_v_op_tag(rep_op), sym("imm-i")))
    is_f64_imm = (al_equal(d0ty, "f64") and al_eq(xa_air_v_op_tag(rep_op), sym("imm-f")))
    can_subst = (same_ty if al_truthy(same_ty) else (is_i64_imm if al_truthy(is_i64_imm) else is_f64_imm))
    nsubst = (map_put(subst, d0, rep_op) if al_truthy(can_subst) else subst)
    ntag0 = (
        map_put(tag0_m, d0, True)
        if (al_equal(d0ty, "i64") and al_truthy(xa_air_opt_l_op_tag0_p(rep_op, tag0_m)))
        else tag0_m
    )
    rc = xa_air_opt_l_op_const_i64(rep_op, ci64_m)
    nci64 = (map_put(ci64_m, d0, tail(rc)) if (al_equal(d0ty, "i64") and (not (rc is None))) else ci64_m)
    ndef = (
        (
            lambda d:
                (def_m if (d is None) else map_put(def_m, d0, d))
        )(def_m.get(xa_air_v_op_arg1(rep_op)))
        if al_truthy(is_var)
        else def_m
    )
    nfit = (
        map_put(fit61_m, d0, True)
        if (al_equal(d0ty, "i64") and al_truthy(xa_air_opt_l_op_fit61_p(rep_op, fit61_m, valtbl)))
        else fit61_m
    )
    return [nsubst, ntag0, nci64, ndef, nfit]

# Strength-reduces unsigned l.udiv/l.urem by constant d>1 into shift/mask (pow2) or Granlund-Montgomery
# l.umulh multiply-shift sequences (with a - q*d subtraction for remainder).
def xa_air_opt_l_emit_udivrem_sr(is_rem, dsts, a0, d, facts, src, attrs, valtbl, tmp_id, acc):
    p2k = xa_air_opt_u64_pow2_exp(d)
    if (p2k >= 1):
        nins = (
            xa_air_mk_inst(dsts, "l.and", [a0, [sym("imm-i"), (d - 1)]], facts, src, attrs)
            if al_truthy(is_rem)
            else xa_air_mk_inst(dsts, "l.shr", [a0, [sym("imm-i"), p2k]], facts, src, attrs)
        )
        return cons(cons(nins, acc), tmp_id)
    else:
        lp = xa_air_opt_ceil_log2_pair(d, 2, 1)
        l = head(lp)
        p_l = tail(lp)
        s = al_wrap((l - 1))
        p_s = al_div(p_l, 2)
        w64 = 18446744073709551616
        p64s = (w64 * p_s)
        r2 = (d - (p64s % d))
        nworst = ((w64 - 1) - (w64 % d))
        use_2op = al_bool(((nworst * r2) < p64s))
        qr = (xa_air_opt_fresh_var("_sr_q_", tmp_id, valtbl) if al_truthy(is_rem) else cons(None, tmp_id))
        qv = head(qr)
        id1 = tail(qr)
        q_dsts = ([[qv, "i64"]] if al_truthy(is_rem) else dsts)
        q_facts = (None if al_truthy(is_rem) else facts)
        q_attrs = (None if al_truthy(is_rem) else attrs)
        qres = (
            (
                lambda m2:
                    (
                        lambda tr1:
                            (
                                lambda t1:
                                    (
                                        lambda id2:
                                            (
                                                lambda i1:
                                                    (
                                                        lambda i2:
                                                            cons(cons(i2, cons(i1, acc)), id2)
                                                    )(xa_air_mk_inst(q_dsts, "l.shr", [[sym("var"), t1], [sym("imm-i"), s]], q_facts, src, q_attrs))
                                            )(xa_air_mk_inst([[t1, "i64"]], "l.umulh", [a0, [sym("imm-i"), m2]], None, src, None))
                                    )(tail(tr1))
                            )(head(tr1))
                    )(xa_air_opt_fresh_var("_sr_t_", id1, valtbl))
            )((al_div(p64s, d) + 1))
            if al_truthy(use_2op)
            else (
                lambda m1:
                    (
                        lambda tr1:
                            (
                                lambda t1:
                                    (
                                        lambda tr2:
                                            (
                                                lambda t2:
                                                    (
                                                        lambda tr3:
                                                            (
                                                                lambda t3:
                                                                    (
                                                                        lambda tr4:
                                                                            (
                                                                                lambda t4:
                                                                                    (
                                                                                        lambda id2:
                                                                                            (
                                                                                                lambda i1:
                                                                                                    (
                                                                                                        lambda i2:
                                                                                                            (
                                                                                                                lambda i3:
                                                                                                                    (
                                                                                                                        lambda i4:
                                                                                                                            (
                                                                                                                                lambda i5:
                                                                                                                                    cons(cons(i5, cons(i4, cons(i3, cons(i2, cons(i1, acc))))), id2)
                                                                                                                            )(xa_air_mk_inst(q_dsts, "l.shr", [[sym("var"), t4], [sym("imm-i"), s]], q_facts, src, q_attrs))
                                                                                                                    )(xa_air_mk_inst([[t4, "i64"]], "l.add", [[sym("var"), t1], [sym("var"), t3]], None, src, None))
                                                                                                            )(xa_air_mk_inst([[t3, "i64"]], "l.shr", [[sym("var"), t2], [sym("imm-i"), 1]], None, src, None))
                                                                                                    )(xa_air_mk_inst([[t2, "i64"]], "l.sub", [a0, [sym("var"), t1]], None, src, None))
                                                                                            )(xa_air_mk_inst([[t1, "i64"]], "l.umulh", [a0, [sym("imm-i"), m1]], None, src, None))
                                                                                    )(tail(tr4))
                                                                            )(head(tr4))
                                                                    )(xa_air_opt_fresh_var("_sr_t_", tail(tr3), valtbl))
                                                            )(head(tr3))
                                                    )(xa_air_opt_fresh_var("_sr_t_", tail(tr2), valtbl))
                                            )(head(tr2))
                                    )(xa_air_opt_fresh_var("_sr_t_", tail(tr1), valtbl))
                            )(head(tr1))
                    )(xa_air_opt_fresh_var("_sr_t_", id1, valtbl))
            )((al_div((w64 * (p_l - d)), d) + 1))
        )
        if (not al_truthy(is_rem)):
            return qres
        else:
            qdr = xa_air_opt_fresh_var("_sr_qd_", tail(qres), valtbl)
            qd = head(qdr)
            ir1 = xa_air_mk_inst([[qd, "i64"]], "l.mul", [[sym("var"), qv], [sym("imm-i"), d]], None, src, None)
            ir2 = xa_air_mk_inst(dsts, "l.sub", [a0, [sym("var"), qd]], facts, src, attrs)
            return cons(cons(ir2, cons(ir1, head(qres))), tail(qdr))

# Searches for the minimal shift and magic multiplier (s . m) for signed 64-bit division by constant d.
def xa_air_opt_sdiv_magic_loop(d, anc, p, p2):
    r = (p2 % d)
    e = (d - r)
    if ((p >= 127) or ((e * anc) < p2)):
        return cons(al_wrap((p - 64)), al_div((p2 + e), d))
    else:
        return xa_air_opt_sdiv_magic_loop(d, anc, al_wrap((p + 1)), (p2 * 2))

# Computes Hacker's Delight signed 64-bit division magic parameters for a positive constant divisor.
def xa_air_opt_sdiv_magic(d):
    h = 9223372036854775808
    anc = ((h - 1) - (h % d))
    return xa_air_opt_sdiv_magic_loop(d, anc, 64, 18446744073709551616)

# Truncate-toward-zero signed integer division matching x86-64 idiv semantics for l.sdiv constant folding.
def xa_air_opt_trunc_sdiv(a, d):
    if (a >= 0):
        return al_div(a, d)
    else:
        return (0 - al_div((0 - a), d))

# Truncate-toward-zero signed remainder matching x86-64 idiv semantics for l.srem constant folding.
def xa_air_opt_trunc_srem(a, d):
    if (a >= 0):
        return (a % d)
    else:
        return (0 - ((0 - a) % d))

# Strength-reduces signed l.sdiv/l.srem by constant d>1 into sign-biased shifts (pow2) or l.mulh plus
# sign-correction sequences (with a - q*d subtraction for remainder).
def xa_air_opt_l_emit_sdivrem_sr(is_rem, dsts, a0, d, facts, src, attrs, valtbl, tmp_id, acc):
    p2k = xa_air_opt_u64_pow2_exp(d)
    qr = (xa_air_opt_fresh_var("_sr_sq_", tmp_id, valtbl) if al_truthy(is_rem) else cons(None, tmp_id))
    qv = head(qr)
    id1 = tail(qr)
    q_dsts = ([[qv, "i64"]] if al_truthy(is_rem) else dsts)
    q_facts = (None if al_truthy(is_rem) else facts)
    q_attrs = (None if al_truthy(is_rem) else attrs)
    if (p2k >= 1):
        qres = (
            (
                lambda tr1:
                    (
                        lambda t1:
                            (
                                lambda tr2:
                                    (
                                        lambda t2:
                                            (
                                                lambda id2:
                                                    (
                                                        lambda i1:
                                                            (
                                                                lambda i2:
                                                                    (
                                                                        lambda i3:
                                                                            cons(cons(i3, cons(i2, cons(i1, acc))), id2)
                                                                    )(xa_air_mk_inst(q_dsts, "l.sar", [[sym("var"), t2], [sym("imm-i"), 1]], q_facts, src, q_attrs))
                                                            )(xa_air_mk_inst([[t2, "i64"]], "l.add", [a0, [sym("var"), t1]], None, src, None))
                                                    )(xa_air_mk_inst([[t1, "i64"]], "l.shr", [a0, [sym("imm-i"), 63]], None, src, None))
                                            )(tail(tr2))
                                    )(head(tr2))
                            )(xa_air_opt_fresh_var("_sr_st_", tail(tr1), valtbl))
                    )(head(tr1))
            )(xa_air_opt_fresh_var("_sr_st_", id1, valtbl))
            if al_num_eq(p2k, 1)
            else (
                lambda tr1:
                    (
                        lambda t1:
                            (
                                lambda tr2:
                                    (
                                        lambda t2:
                                            (
                                                lambda tr3:
                                                    (
                                                        lambda t3:
                                                            (
                                                                lambda id2:
                                                                    (
                                                                        lambda i1:
                                                                            (
                                                                                lambda i2:
                                                                                    (
                                                                                        lambda i3:
                                                                                            (
                                                                                                lambda i4:
                                                                                                    cons(cons(i4, cons(i3, cons(i2, cons(i1, acc)))), id2)
                                                                                            )(xa_air_mk_inst(q_dsts, "l.sar", [[sym("var"), t3], [sym("imm-i"), p2k]], q_facts, src, q_attrs))
                                                                                    )(xa_air_mk_inst([[t3, "i64"]], "l.add", [a0, [sym("var"), t2]], None, src, None))
                                                                            )(xa_air_mk_inst(
                                                                                    [[t2, "i64"]],
                                                                                    "l.shr",
                                                                                    [[sym("var"), t1], [sym("imm-i"), al_wrap((64 - p2k))]],
                                                                                    None,
                                                                                    src,
                                                                                    None
                                                                                ))
                                                                    )(xa_air_mk_inst([[t1, "i64"]], "l.sar", [a0, [sym("imm-i"), 63]], None, src, None))
                                                            )(tail(tr3))
                                                    )(head(tr3))
                                            )(xa_air_opt_fresh_var("_sr_st_", tail(tr2), valtbl))
                                    )(head(tr2))
                            )(xa_air_opt_fresh_var("_sr_st_", tail(tr1), valtbl))
                    )(head(tr1))
            )(xa_air_opt_fresh_var("_sr_st_", id1, valtbl))
        )
        if (not al_truthy(is_rem)):
            return qres
        else:
            qdr = xa_air_opt_fresh_var("_sr_sqd_", tail(qres), valtbl)
            qd = head(qdr)
            ir1 = xa_air_mk_inst([[qd, "i64"]], "l.shl", [[sym("var"), qv], [sym("imm-i"), p2k]], None, src, None)
            ir2 = xa_air_mk_inst(dsts, "l.sub", [a0, [sym("var"), qd]], facts, src, attrs)
            return cons(cons(ir2, cons(ir1, head(qres))), tail(qdr))
    else:
        mg = xa_air_opt_sdiv_magic(d)
        s = head(mg)
        ms = xa_air_opt_i64_wrap(tail(mg))
        tr0 = xa_air_opt_fresh_var("_sr_sm_", id1, valtbl)
        t0 = head(tr0)
        id2 = tail(tr0)
        i0 = xa_air_mk_inst([[t0, "i64"]], "l.mulh", [a0, [sym("imm-i"), ms]], None, src, None)
        acc0 = cons(i0, acc)
        fix_pair = (
            (
                lambda tr1:
                    (
                        lambda t1:
                            (
                                lambda ia:
                                    [t1, cons(ia, acc0), tail(tr1)]
                            )(xa_air_mk_inst([[t1, "i64"]], "l.add", [[sym("var"), t0], a0], None, src, None))
                    )(head(tr1))
            )(xa_air_opt_fresh_var("_sr_sm_", id2, valtbl))
            if (ms < 0)
            else [t0, acc0, id2]
        )
        v1 = nth(0, fix_pair)
        acc1 = nth(1, fix_pair)
        id3 = nth(2, fix_pair)
        sh_pair = (
            (
                lambda tr2:
                    (
                        lambda t2:
                            (
                                lambda ish:
                                    [t2, cons(ish, acc1), tail(tr2)]
                            )(xa_air_mk_inst([[t2, "i64"]], "l.sar", [[sym("var"), v1], [sym("imm-i"), s]], None, src, None))
                    )(head(tr2))
            )(xa_air_opt_fresh_var("_sr_sm_", id3, valtbl))
            if (s > 0)
            else [v1, acc1, id3]
        )
        v2 = nth(0, sh_pair)
        acc2 = nth(1, sh_pair)
        id4 = nth(2, sh_pair)
        trs = xa_air_opt_fresh_var("_sr_ss_", id4, valtbl)
        ts = head(trs)
        id5 = tail(trs)
        isgn = xa_air_mk_inst([[ts, "i64"]], "l.shr", [a0, [sym("imm-i"), 63]], None, src, None)
        iq = xa_air_mk_inst(q_dsts, "l.add", [[sym("var"), v2], [sym("var"), ts]], q_facts, src, q_attrs)
        qres = cons(cons(iq, cons(isgn, acc2)), id5)
        if (not al_truthy(is_rem)):
            return qres
        else:
            qdr = xa_air_opt_fresh_var("_sr_sqd_", tail(qres), valtbl)
            qd = head(qdr)
            ir1 = xa_air_mk_inst([[qd, "i64"]], "l.mul", [[sym("var"), qv], [sym("imm-i"), d]], None, src, None)
            ir2 = xa_air_mk_inst(dsts, "l.sub", [a0, [sym("var"), qd]], facts, src, attrs)
            return cons(cons(ir2, cons(ir1, head(qres))), tail(qdr))

# Finds the b1 underlying an i64 zero-extension tested against a bit constant.
def xa_air_opt_l_match_zext_b1(op, a, b, ca, cb, def_m):
    if (al_equal(op, "l.eq") or al_equal(op, "l.ne")):
        rhs_const = (al_bool((not (cb is None))) and al_eq(xa_air_v_op_tag(a), sym("var")))
        lhs_const = (al_bool((not (ca is None))) and al_eq(xa_air_v_op_tag(b), sym("var")))
        d = (def_m.get(xa_air_v_op_arg1(a)) if al_truthy(rhs_const) else (def_m.get(xa_air_v_op_arg1(b)) if al_truthy(lhs_const) else None))
        k = (cb if al_truthy(rhs_const) else ca)
        if (pairp(d) and
            al_eq(head(d), sym("zext-b1")) and
            (not (k is None)) and
            (al_num_eq(tail(k), 0) or al_num_eq(tail(k), 1))):
            return cons(nth(1, d), al_eq(al_equal(op, "l.eq"), al_bool(al_num_eq(tail(k), 1))))
        else:
            return None
    else:
        return None

# Appends an instruction into the lazy-copied block accumulator, materializing the prefix only on first edit.
def xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, new_chg):
    if al_truthy(chg):
        return cons(ins, acc)
    elif al_truthy(new_chg):
        return cons(ins, xa_air_opt_gvn_prefix(insts, 0, i, None))
    else:
        return None

# Carries tag0 through overflow arithmetic without rewriting the instruction.
# local
def xa_air_opt_l_sr_overflow(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep, opstr, args, d0):
    t0_a = xa_air_opt_l_op_tag0_p(nth(0, args), tag0_m)
    t0_b = xa_air_opt_l_op_tag0_p(nth(1, args), tag0_m)
    is_t0 = (
        (t0_a if al_truthy(t0_a) else t0_b)
        if al_equal(opstr, "l.mul.ovf")
        else (t0_b if al_truthy(t0_a) else None)
    )
    ntag0 = (map_put(tag0_m, d0, True) if al_truthy(is_t0) else tag0_m)
    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)

# Intra-block AIR-L strength reduction and simplification: constant folding, algebraic identities, tag0/fit61
# tracking, val.bits/fix.word and sar/shl round-trips, add/sub reassociation, f64 box forwarding, and div/rem lowering.
def xa_air_opt_l_sr_insts(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext, tmp_id, acc, chg):
    if (i >= n):
        return [
            (xa_air_list_to_vec(reverse(acc)) if al_truthy(chg) else insts),
            tag0_m,
            ci64_m,
            cb1_m,
            not_b1_m,
            def_m,
            subst,
            nth(0, ext),
            tmp_id,
            chg,
            (al_bool((not (nth(1, ext) is None))) and al_bool(("__hcase__" in nth(1, ext))))
        ]
    else:
        orig = al_vec_ref(insts, i)
        ins = (orig if al_num_eq(al_len(subst), 0) else xa_air_opt_subst_inst(orig, subst))
        sub_chg = al_bool((not al_eq(ins, orig)))
        dsts = xa_air_inst_dsts(ins)
        iop = xa_air_inst_op(ins)
        iargs = xa_air_inst_args(ins)
        ifacts = xa_air_inst_facts(ins)
        isrc = xa_air_inst_src(ins)
        iattrs = xa_air_inst_attrs(ins)
        d0 = (xa_air_v_dst_name(head(dsts)) if pairp(dsts) else None)
        fit61_m = nth(0, ext)
        alloc_m = nth(1, ext)
        fstore_m = nth(2, ext)
        if (not stringp(d0)):
            return xa_air_opt_l_sr_void_inst(
                insts,
                i,
                n,
                valtbl,
                blocks,
                tag0_m,
                ci64_m,
                cb1_m,
                not_b1_m,
                def_m,
                subst,
                ext,
                tmp_id,
                acc,
                chg,
                iop,
                iargs,
                ifacts,
                isrc,
                iattrs,
                ins,
                sub_chg,
                fit61_m,
                alloc_m,
                fstore_m
            )
        else:
            op = iop
            opstr = (op if stringp(op) else str(op))
            olen = al_len(opstr)
            c0 = (al_at(opstr, 0) if (olen >= 3) else 0)
            c2 = (al_at(opstr, 2) if (olen >= 3) else 0)
            args0 = iargs
            count0 = (
                nth(1, args0)
                if (al_num_eq(c0, 108) and
                    al_num_eq(c2, 115) and
                    (al_equal(opstr, "l.shl") or al_equal(opstr, "l.shr") or al_equal(opstr, "l.sar")))
                else None
            )
            count1 = (None if (count0 is None) else xa_air_opt_l_unmask_shift_count(count0, valtbl, blocks))
            args = (args0 if al_eq(count0, count1) else [head(args0), xa_air_opt_subst_op(count1, subst)])
            facts = ifacts
            attrs = iattrs
            sub_chg_2 = (sub_chg if al_truthy(sub_chg) else al_bool((not al_eq(args, args0))))
            ins_2 = (ins if al_eq(args, args0) else xa_air_mk_inst(dsts, op, args, facts, isrc, attrs))
            fstore1 = (
                None
                if ((not (fstore_m is None)) and al_truthy(xa_air_opt_l_sr_kills_mem_p(ins_2)))
                else fstore_m
            )
            ext1 = (ext if al_eq(fstore1, fstore_m) else [fit61_m, alloc_m, fstore1])
            acc_keep = xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, sub_chg_2)
            nchg_keep = (chg if al_truthy(chg) else sub_chg_2)
            if al_num_eq(c0, 104):
                return xa_air_opt_l_sr_high(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, op, opstr, c2, args, facts, isrc, attrs, ins_2, sub_chg_2, fit61_m, alloc_m, fstore1)
            elif (not al_num_eq(c0, 108)):
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
            elif (al_num_eq(c2, 118) and al_equal(opstr, "l.val.bits") and pairp(args)):
                return xa_air_opt_l_sr_val_bits(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, args, facts, isrc, attrs, ins_2, fit61_m, alloc_m, fstore1)
            elif (al_num_eq(c2, 102) and al_equal(opstr, "l.fix.word") and pairp(args)):
                return xa_air_opt_l_sr_fix_word(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, op, args, facts, isrc, attrs, ins_2, sub_chg_2, fit61_m)
            elif (al_num_eq(c2, 97) and al_equal(opstr, "l.alloc")):
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, [fit61_m, map_put(({} if (alloc_m is None) else alloc_m), d0, True), fstore1], tmp_id, acc_keep, nchg_keep)
            elif (al_num_eq(c2, 116) and
                al_equal(opstr, "l.tag") and
                pairp(args) and
                pairp(tail(args)) and
                al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))):
                ndef = map_put(def_m, d0, [sym("tag"), nth(0, args), xa_air_v_op_arg1(nth(1, args))])
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
            elif (al_num_eq(c2, 108) and
                al_equal(opstr, "l.load") and
                (not (fstore1 is None)) and
                al_equal(str(xa_air_v_dst_type(head(dsts))), "f64") and
                pairp(args)):
                return xa_air_opt_l_sr_f64_load(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, args, ins_2, fit61_m, fstore1)
            elif (al_num_eq(c2, 108) and
                al_equal(opstr, "l.load") and
                al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(head(dsts)), "i64")) and
                pairp(tail(tail(args))) and
                al_truthy(xa_air_opt_l_sr_len_load_fit61_p(args, valtbl))):
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, [map_put(fit61_m, d0, True), alloc_m, fstore1], tmp_id, acc_keep, nchg_keep)
            elif (al_num_eq(c2, 108) and al_equal(opstr, "l.loadx") and pairp(args)):
                lxf = xa_air_opt_l_fold_loadx_inst(dsts, args, facts, isrc, attrs, ci64_m)
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, (acc_keep if (lxf is None) else xa_air_opt_l_sr_acc(insts, i, lxf, acc, chg, True)), (nchg_keep if al_truthy(nchg_keep) else al_bool((not (lxf is None)))))
            elif (al_num_eq(c2, 117) and
                al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") and
                (al_equal(opstr, "l.udiv") or al_equal(opstr, "l.urem")) and
                pairp(args) and
                pairp(tail(args)) and
                al_equal(str(xa_air_v_op_type(nth(0, args), valtbl)), "i64")):
                return xa_air_opt_l_sr_unsigned_divrem(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, args, facts, isrc, attrs, fit61_m, alloc_m, fstore1)
            elif (al_num_eq(c2, 115) and
                al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") and
                (al_equal(opstr, "l.sdiv") or al_equal(opstr, "l.srem")) and
                pairp(args) and
                pairp(tail(args)) and
                al_equal(str(xa_air_v_op_type(nth(0, args), valtbl)), "i64")):
                return xa_air_opt_l_sr_signed_divrem(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, args, facts, isrc, attrs, fit61_m, alloc_m, fstore1)
            elif (al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") and
                pairp(args) and
                pairp(tail(args)) and
                al_truthy(xa_air_opt_l_bin_op_p(opstr))):
                return xa_air_opt_l_sr_binop(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, args, facts, isrc, attrs, ins_2, fit61_m, alloc_m, fstore1)
            elif ((al_equal(opstr, "l.add.ovf") or al_equal(opstr, "l.sub.ovf") or al_equal(opstr, "l.mul.ovf")) and
                pairp(args) and
                pairp(tail(args))):
                return xa_air_opt_l_sr_overflow(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep, opstr, args, d0)
            elif (pairp(args) and pairp(tail(args)) and al_truthy(xa_air_opt_l_cmp_op_p(opstr))):
                return xa_air_opt_l_sr_compare(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, args, isrc, attrs, ins_2, fit61_m)
            elif (al_num_eq(c2, 115) and
                al_equal(opstr, "l.select") and
                pairp(args) and
                pairp(tail(args)) and
                pairp(tail(tail(args)))):
                return xa_air_opt_l_sr_select(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, args, ins_2, fit61_m, alloc_m, fstore1)
            elif (al_num_eq(c2, 122) and
                al_equal(opstr, "l.zext") and
                al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") and
                pairp(args)):
                return xa_air_opt_l_sr_zext(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, args, facts, isrc, attrs, fit61_m, alloc_m, fstore1)
            elif (al_num_eq(c2, 115) and
                al_equal(opstr, "l.sext") and
                al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") and
                pairp(args)):
                return xa_air_opt_l_sr_sext(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep, d0, args, fit61_m, alloc_m, fstore1)
            elif (al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") and
                pairp(args) and
                (al_equal(opstr, "l.ctz") or al_equal(opstr, "l.not"))):
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, map_put(def_m, d0, [(sym("ctz") if al_equal(opstr, "l.ctz") else sym("not")), nth(0, args)]), subst, ext1, tmp_id, acc_keep, nchg_keep)
            else:
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)

# Records high-level constant definitions and marks blocks containing h.case.
# local
def xa_air_opt_l_sr_high(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, op, opstr, c2, args, facts, isrc, attrs, ins, sub_chg, fit61_m, alloc_m, fstore1):
    if (al_num_eq(c2, 99) and al_equal(opstr, "h.const") and pairp(args)):
        a0 = nth(0, args)
        atag = xa_air_v_op_tag(a0)
        if (al_eq(atag, sym("imm-i")) and al_truthy(xa_air_l_fixnum_fits(xa_air_v_op_arg1(a0)))):
            nval = xa_air_v_op_arg1(a0)
            nfacts = xa_air_opt_facts_add(facts, "fix")
            fchg = al_bool((not al_equal(nfacts, facts)))
            nins = (xa_air_mk_inst(dsts, op, args, nfacts, isrc, attrs) if al_truthy(fchg) else ins)
            ndef = map_put(def_m, d0, [sym("const-fix"), nval])
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, (sub_chg if al_truthy(sub_chg) else fchg)), (nchg_keep if al_truthy(nchg_keep) else fchg))
        elif al_eq(atag, sym("imm-nil")):
            ndef = map_put(def_m, d0, [sym("const-nil")])
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
        elif (al_eq(atag, sym("imm-t")) or
            al_eq(atag, sym("imm-sym")) or
            al_eq(atag, sym("imm-i")) or
            al_eq(atag, sym("imm-f")) or
            al_eq(atag, sym("imm-str")) or
            al_eq(atag, sym("imm-data"))):
            ndef = map_put(def_m, d0, [sym("const-non-nil")])
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
        else:
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
    elif (al_num_eq(c2, 99) and al_equal(opstr, "h.case")):
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, [fit61_m, map_put(({} if (alloc_m is None) else alloc_m), "__hcase__", True), fstore1], tmp_id, acc_keep, nchg_keep)
    else:
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)

# Folds fixnum and nil bit patterns and records facts for remaining l.val.bits.
# local
def xa_air_opt_l_sr_val_bits(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, args, facts, isrc, attrs, ins, fit61_m, alloc_m, fstore1):
    a0 = nth(0, args)
    a0_is_var = al_eq(xa_air_v_op_tag(a0), sym("var"))
    d = (def_m.get(xa_air_v_op_arg1(a0)) if al_truthy(a0_is_var) else None)
    if ((not (d is None)) and al_eq(head(d), sym("fix-word"))):
        w_op = nth(1, d)
        if al_truthy(xa_air_opt_l_op_tag0_p(w_op, tag0_m)):
            cr = xa_air_opt_l_copy_to_op(d0, w_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
            next = [nth(4, cr), alloc_m, fstore1]
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), next, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, True), True)
        else:
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, map_put(tag0_m, d0, True), ci64_m, cb1_m, not_b1_m, map_put(def_m, d0, [sym("val-bits"), a0]), subst, ext1, tmp_id, acc_keep, nchg_keep)
    elif ((not (d is None)) and al_eq(head(d), sym("const-fix"))):
        w = (nth(1, d) * 8)
        nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), w], [sym("imm-i"), 0]], facts, isrc, attrs)
        nsubst = map_put(subst, d0, [sym("imm-i"), w])
        nci64 = map_put(ci64_m, d0, w)
        ntag0 = map_put(tag0_m, d0, True)
        nfit = (map_put(fit61_m, d0, True) if al_truthy(xa_air_l_fixnum_fits(w)) else fit61_m)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
    elif (al_eq(xa_air_v_op_tag(a0), sym("imm-nil")) or
        ((not (d is None)) and al_eq(head(d), sym("const-nil")))):
        nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), 7], [sym("imm-i"), 0]], facts, isrc, attrs)
        nsubst = map_put(subst, d0, [sym("imm-i"), 7])
        nci64 = map_put(ci64_m, d0, 7)
        nfit = map_put(fit61_m, d0, True)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
    elif al_truthy(xa_air_opt_l_val_has_fix_p(a0, valtbl, blocks)):
        ntag0 = map_put(tag0_m, d0, True)
        ndef = map_put(def_m, d0, [sym("val-bits"), a0])
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
    else:
        ndef = map_put(def_m, d0, [sym("val-bits"), a0])
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)

# Cancels a proven fixnum bit round-trip or records the l.fix.word definition.
# local
def xa_air_opt_l_sr_fix_word(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, op, args, facts, isrc, attrs, ins, sub_chg, fit61_m):
    a0 = nth(0, args)
    a0_is_var = al_eq(xa_air_v_op_tag(a0), sym("var"))
    d = (def_m.get(xa_air_v_op_arg1(a0)) if al_truthy(a0_is_var) else None)
    if ((not (d is None)) and
        al_eq(head(d), sym("val-bits")) and
        al_truthy(xa_air_opt_l_val_has_fix_p(nth(1, d), valtbl, blocks))):
        x_op = nth(1, d)
        cr = xa_air_opt_l_copy_to_op(d0, x_op, "val", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, True), True)
    elif al_truthy(xa_air_opt_l_op_tag0_p(a0, tag0_m)):
        has_t0 = xa_air_opt_tags_has_p(attrs, "tag0")
        nattrs = (attrs if al_truthy(has_t0) else xa_air_opt_attrs_set(attrs, "tag0", True))
        nins = (ins if al_truthy(has_t0) else xa_air_mk_inst(dsts, op, args, facts, isrc, nattrs))
        ndef = map_put(def_m, d0, [sym("fix-word"), a0])
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, (sub_chg if al_truthy(sub_chg) else al_bool((not al_truthy(has_t0))))), (nchg_keep if al_truthy(nchg_keep) else al_bool((not al_truthy(has_t0)))))
    else:
        ndef = map_put(def_m, d0, [sym("fix-word"), a0])
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)

# Forwards a tracked f64 box store to a matching load when available.
# local
def xa_air_opt_l_sr_f64_load(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, args, ins, fit61_m, fstore1):
    fwd = xa_air_opt_l_match_f64_load(args, valtbl, def_m, fstore1)
    if (fwd is None):
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
    else:
        cr = xa_air_opt_l_copy_to_op(d0, fwd, "f64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, True), True)

# Folds or lowers unsigned division and remainder by supported positive constants.
# local
def xa_air_opt_l_sr_unsigned_divrem(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, args, facts, isrc, attrs, fit61_m, alloc_m, fstore1):
    a0 = nth(0, args)
    a1 = nth(1, args)
    ca = xa_air_opt_l_op_const_i64(a0, ci64_m)
    cb = xa_air_opt_l_op_const_i64(a1, ci64_m)
    d = (None if (cb is None) else tail(cb))
    d_ok = (
        al_bool((not (d is None))) and
        (
            numberp(d) and
            (al_bool((not f64p(d))) and (al_bool((d > 0)) and al_bool((d < 18446744073709551616))))
        )
    )
    is_rem = al_equal(opstr, "l.urem")
    if (not al_truthy(d_ok)):
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
    elif ((not (ca is None)) and
        numberp(tail(ca)) and
        (not f64p(tail(ca))) and
        (xa_air_opt_u64_wrap(tail(ca)) >= 0) and
        (xa_air_opt_u64_wrap(tail(ca)) < 18446744073709551616)):
        ua = xa_air_opt_u64_wrap(tail(ca))
        urv = ((ua % d) if al_truthy(is_rem) else al_div(ua, d))
        rv = xa_air_opt_i64_wrap(urv)
        nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0]], facts, isrc, attrs)
        nsubst = map_put(subst, d0, [sym("imm-i"), rv])
        nci64 = map_put(ci64_m, d0, rv)
        ntag0 = (map_put(tag0_m, d0, True) if al_num_eq((rv % 8), 0) else tag0_m)
        nfit = (map_put(fit61_m, d0, True) if al_truthy(xa_air_l_fixnum_fits(rv)) else fit61_m)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
    elif al_num_eq(d, 1):
        if al_truthy(is_rem):
            nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), 0], [sym("imm-i"), 0]], facts, isrc, attrs)
            nsubst = map_put(subst, d0, [sym("imm-i"), 0])
            nci64 = map_put(ci64_m, d0, 0)
            ntag0 = map_put(tag0_m, d0, True)
            nfit = map_put(fit61_m, d0, True)
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
        else:
            nins = xa_air_mk_inst(dsts, "l.add", [a0, [sym("imm-i"), 0]], facts, isrc, attrs)
            cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
    else:
        acc0 = (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None))
        sr = xa_air_opt_l_emit_udivrem_sr(is_rem, dsts, a0, d, facts, isrc, attrs, valtbl, tmp_id, acc0)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tail(sr), head(sr), True)

# Folds or lowers signed division and remainder by supported positive constants.
# local
def xa_air_opt_l_sr_signed_divrem(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, args, facts, isrc, attrs, fit61_m, alloc_m, fstore1):
    a0 = nth(0, args)
    a1 = nth(1, args)
    ca = xa_air_opt_l_op_const_i64(a0, ci64_m)
    cb = xa_air_opt_l_op_const_i64(a1, ci64_m)
    d = (None if (cb is None) else xa_air_opt_i64_wrap(tail(cb)))
    d_ok = (
        al_bool((not (d is None))) and
        (
            numberp(d) and
            (al_bool((not f64p(d))) and (al_bool((d > 0)) and al_bool((d < 9223372036854775808))))
        )
    )
    is_rem = al_equal(opstr, "l.srem")
    if (not al_truthy(d_ok)):
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
    elif ((not (ca is None)) and numberp(tail(ca)) and (not f64p(tail(ca)))):
        sa = xa_air_opt_i64_wrap(tail(ca))
        rv = (xa_air_opt_trunc_srem(sa, d) if al_truthy(is_rem) else xa_air_opt_trunc_sdiv(sa, d))
        nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0]], facts, isrc, attrs)
        nsubst = map_put(subst, d0, [sym("imm-i"), rv])
        nci64 = map_put(ci64_m, d0, rv)
        ntag0 = (map_put(tag0_m, d0, True) if al_num_eq((rv % 8), 0) else tag0_m)
        nfit = (map_put(fit61_m, d0, True) if al_truthy(xa_air_l_fixnum_fits(rv)) else fit61_m)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
    elif al_num_eq(d, 1):
        if al_truthy(is_rem):
            nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), 0], [sym("imm-i"), 0]], facts, isrc, attrs)
            nsubst = map_put(subst, d0, [sym("imm-i"), 0])
            nci64 = map_put(ci64_m, d0, 0)
            ntag0 = map_put(tag0_m, d0, True)
            nfit = map_put(fit61_m, d0, True)
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
        else:
            nins = xa_air_mk_inst(dsts, "l.add", [a0, [sym("imm-i"), 0]], facts, isrc, attrs)
            cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
    else:
        acc0 = (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None))
        sr = xa_air_opt_l_emit_sdivrem_sr(is_rem, dsts, a0, d, facts, isrc, attrs, valtbl, tmp_id, acc0)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tail(sr), head(sr), True)

# Tracks tag0, defining operations, and fit61 on binops left unchanged.
# local
def xa_air_opt_l_sr_binop_facts(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep, d0, opstr, fit61_m, alloc_m, fstore1, a0, a1, ca, cb):
    is_t0 = (al_or(
        (
            (al_bool(((tail(cb) & 63) >= 3)) if al_truthy(xa_air_l_fixnum_fits(tail(cb))) else None)
            if (not (cb is None))
            else None
        ),
        lambda: xa_air_opt_l_op_tag0_p(a0, tag0_m)
    ) if al_equal(opstr, "l.shl") else (al_or(
        xa_air_opt_l_op_tag0_p(a0, tag0_m),
        lambda: al_or(
            xa_air_opt_l_op_tag0_p(a1, tag0_m),
            lambda: (
                (al_bool((not (ca is None))) and al_bool(al_num_eq((tail(ca) % 8), 0))) or
                (al_bool((not (cb is None))) and al_bool(al_num_eq((tail(cb) % 8), 0)))
            )
        )
    ) if (al_equal(opstr, "l.mul") or al_equal(opstr, "l.and")) else ((xa_air_opt_l_op_tag0_p(a1, tag0_m) if al_truthy(xa_air_opt_l_op_tag0_p(a0, tag0_m)) else None) if (al_equal(opstr, "l.add") or
        al_equal(opstr, "l.sub") or
        al_equal(opstr, "l.or") or
        al_equal(opstr, "l.xor")) else None)))
    ntag0 = (map_put(tag0_m, d0, True) if al_truthy(is_t0) else tag0_m)
    ndef = ((
        lambda sh:
            (
                map_put(map_put(def_m, d0, [sym("shl"), a0, sh]), "!s3!", True)
                if al_num_eq(sh, 3)
                else map_put(def_m, d0, [sym("shl"), a0, sh])
            )
    )((tail(cb) & 63)) if (al_equal(opstr, "l.shl") and (not (cb is None)) and al_truthy(xa_air_l_fixnum_fits(tail(cb)))) else (map_put(def_m, d0, [sym("add-imm"), a0, tail(cb)]) if (al_equal(opstr, "l.add") and
        al_eq(xa_air_v_op_tag(a0), sym("var")) and
        (not (cb is None)) and
        numberp(tail(cb)) and
        (not f64p(tail(cb))) and
        al_equal(str(xa_air_v_op_type(a0, valtbl)), "i64")) else (map_put(def_m, d0, [sym("add-imm"), a1, tail(ca)]) if (al_equal(opstr, "l.add") and
        al_eq(xa_air_v_op_tag(a1), sym("var")) and
        (not (ca is None)) and
        numberp(tail(ca)) and
        (not f64p(tail(ca))) and
        al_equal(str(xa_air_v_op_type(a1, valtbl)), "i64")) else (map_put(def_m, d0, [sym("add-imm"), a0, (0 - tail(cb))]) if (al_equal(opstr, "l.sub") and
        al_eq(xa_air_v_op_tag(a0), sym("var")) and
        (not (cb is None)) and
        numberp(tail(cb)) and
        (not f64p(tail(cb))) and
        al_equal(str(xa_air_v_op_type(a0, valtbl)), "i64")) else xa_air_opt_l_sr_record_bit_def(def_m, d0, opstr, a0, a1, ca, cb, valtbl)))))
    is_f61 = ((
        (al_bool(((tail(cb) & 63) >= 3)) if al_truthy(xa_air_l_fixnum_fits(tail(cb))) else None)
        if (not (cb is None))
        else None
    ) if al_equal(opstr, "l.sar") else ((
        (al_bool(((tail(cb) & 63) >= 4)) if al_truthy(xa_air_l_fixnum_fits(tail(cb))) else None)
        if (not (cb is None))
        else None
    ) if al_equal(opstr, "l.shr") else ((
        True
        if ((not (ca is None)) and (tail(ca) >= 0) and (tail(ca) <= 1152921504606846975))
        else (
            True
            if ((not (cb is None)) and (tail(cb) >= 0) and (tail(cb) <= 1152921504606846975))
            else (
                xa_air_opt_l_op_fit61_p(a1, fit61_m, valtbl)
                if al_truthy(xa_air_opt_l_op_fit61_p(a0, fit61_m, valtbl))
                else None
            )
        )
    ) if al_equal(opstr, "l.and") else ((
        xa_air_opt_l_op_fit61_p(a1, fit61_m, valtbl)
        if al_truthy(xa_air_opt_l_op_fit61_p(a0, fit61_m, valtbl))
        else None
    ) if (al_equal(opstr, "l.or") or al_equal(opstr, "l.xor")) else None))))
    nfit = (map_put(fit61_m, d0, True) if al_truthy(is_f61) else fit61_m)
    next = (ext1 if al_eq(nfit, fit61_m) else [nfit, alloc_m, fstore1])
    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, next, tmp_id, acc_keep, nchg_keep)

# Applies tag and shift rewrites before falling back to binop fact tracking.
# local
def xa_air_opt_l_sr_binop_bits(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, facts, isrc, attrs, ins, fit61_m, alloc_m, fstore1, a0, a1, ca, cb):
    if (al_equal(opstr, "l.and") and
        (((not (cb is None)) and
                al_num_eq(tail(cb), 7) and
                (not (xa_air_opt_l_match_tag_valbits(a0, def_m) is None))) or
            ((not (ca is None)) and
                al_num_eq(tail(ca), 7) and
                (not (xa_air_opt_l_match_tag_valbits(a1, def_m) is None))))):
        tv = (
            xa_air_opt_l_match_tag_valbits(a0, def_m)
            if ((not (cb is None)) and al_num_eq(tail(cb), 7))
            else xa_air_opt_l_match_tag_valbits(a1, def_m)
        )
        rv = tail(tv)
        nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0]], facts, isrc, attrs)
        nsubst = map_put(subst, d0, [sym("imm-i"), rv])
        nci64 = map_put(ci64_m, d0, rv)
        nfit = map_put(fit61_m, d0, True)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
    elif (al_equal(opstr, "l.and") and
        (((not (cb is None)) and
                (tail(cb) >= 0) and
                (tail(cb) <= 7) and
                al_truthy(xa_air_opt_l_op_tag0_p(a0, tag0_m))) or
            ((not (ca is None)) and
                (tail(ca) >= 0) and
                (tail(ca) <= 7) and
                al_truthy(xa_air_opt_l_op_tag0_p(a1, tag0_m))))):
        nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), 0], [sym("imm-i"), 0]], facts, isrc, attrs)
        nsubst = map_put(subst, d0, [sym("imm-i"), 0])
        nci64 = map_put(ci64_m, d0, 0)
        ntag0 = map_put(tag0_m, d0, True)
        nfit = map_put(fit61_m, d0, True)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
    elif (al_equal(opstr, "l.sar") and
        (not (cb is None)) and
        al_num_eq(tail(cb), 3) and
        al_eq(xa_air_v_op_tag(a0), sym("var")) and
        al_truthy((
            lambda da0:
                (
                    (
                        (xa_air_opt_l_op_fit61_p(nth(1, da0), fit61_m, valtbl) if al_num_eq(nth(2, da0), 3) else None)
                        if al_eq(head(da0), sym("shl"))
                        else None
                    )
                    if (not (da0 is None))
                    else None
                )
        )(def_m.get(xa_air_v_op_arg1(a0))))):
        x_op = nth(1, def_m.get(xa_air_v_op_arg1(a0)))
        cr = xa_air_opt_l_copy_to_op(d0, x_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, True), True)
    elif (al_equal(opstr, "l.mul") and
        (((not (cb is None)) and (xa_air_opt_pow2_exp(tail(cb)) >= 1)) or
            ((not (ca is None)) and (xa_air_opt_pow2_exp(tail(ca)) >= 1)))):
        right_p = (al_bool((not (cb is None))) and al_bool((xa_air_opt_pow2_exp(tail(cb)) >= 1)))
        x_op = (a0 if al_truthy(right_p) else a1)
        k = xa_air_opt_pow2_exp((tail(cb) if al_truthy(right_p) else tail(ca)))
        nins = xa_air_mk_inst(dsts, "l.shl", [x_op, [sym("imm-i"), k]], facts, isrc, attrs)
        is_t0 = (True if (k >= 3) else xa_air_opt_l_op_tag0_p(x_op, tag0_m))
        ntag0 = (map_put(tag0_m, d0, True) if al_truthy(is_t0) else tag0_m)
        ndef = map_put(def_m, d0, [sym("shl"), x_op, k])
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
    elif (not (xa_air_opt_l_match_mul_k(opstr, a0, a1, ca, cb, def_m, tag0_m) is None)):
        return xa_air_opt_l_sr_mul_k(
            insts,
            i,
            n,
            valtbl,
            blocks,
            tag0_m,
            ci64_m,
            cb1_m,
            not_b1_m,
            def_m,
            subst,
            ext1,
            tmp_id,
            acc,
            chg,
            d0,
            dsts,
            facts,
            isrc,
            attrs,
            xa_air_opt_l_match_mul_k(opstr, a0, a1, ca, cb, def_m, tag0_m)
        )
    elif (not (xa_air_opt_l_match_bit_reassoc(opstr, a0, a1, ca, cb, def_m, tag0_m) is None)):
        br = xa_air_opt_l_match_bit_reassoc(opstr, a0, a1, ca, cb, def_m, tag0_m)
        bk = head(br)
        bx = nth(1, br)
        bv = nth(2, br)
        if al_eq(bk, sym("const")):
            nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), bv], [sym("imm-i"), 0]], facts, isrc, attrs)
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, (map_put(tag0_m, d0, True) if al_num_eq((bv % 8), 0) else tag0_m), map_put(ci64_m, d0, bv), cb1_m, not_b1_m, def_m, map_put(subst, d0, [sym("imm-i"), bv]), [(map_put(fit61_m, d0, True) if al_truthy(xa_air_l_fixnum_fits(bv)) else fit61_m), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
        elif al_eq(bk, sym("copy")):
            cr = xa_air_opt_l_copy_to_op(d0, bx, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, True), True)
        else:
            nins = xa_air_mk_inst(dsts, opstr, [bx, [sym("imm-i"), bv]], facts, isrc, attrs)
            ndef = xa_air_opt_l_sr_record_bit_def(
                def_m,
                d0,
                opstr,
                bx,
                [sym("imm-i"), bv],
                None,
                cons(True, bv),
                valtbl
            )
            nt0 = (
                map_put(tag0_m, d0, True)
                if ((al_equal(opstr, "l.shl") and (bv >= 3)) or
                    (al_equal(opstr, "l.and") and al_num_eq((bv % 8), 0)))
                else tag0_m
            )
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nt0, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
    elif (not (xa_air_opt_l_match_ctz_bit(opstr, a0, a1, def_m, valtbl) is None)):
        cm = xa_air_opt_l_match_ctz_bit(opstr, a0, a1, def_m, valtbl)
        w_op = tail(cm)
        tr = xa_air_opt_fresh_var("_sr_bt_", tmp_id, valtbl)
        tv = head(tr)
        i1 = xa_air_mk_inst(
            [[tv, "i64"]],
            ("l.add" if al_eq(head(cm), sym("set-low0")) else "l.sub"),
            [w_op, [sym("imm-i"), 1]],
            None,
            isrc,
            None
        )
        i2 = xa_air_mk_inst(dsts, opstr, [w_op, [sym("var"), tv]], facts, isrc, attrs)
        acc0 = (acc if al_truthy(chg) else xa_air_opt_gvn_prefix(insts, 0, i, None))
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tail(tr), cons(i2, cons(i1, acc0)), True)
    else:
        return xa_air_opt_l_sr_binop_facts(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep, d0, opstr, fit61_m, alloc_m, fstore1, a0, a1, ca, cb)

# Folds raw integer binops and applies algebraic identities and reassociation first.
# local
def xa_air_opt_l_sr_binop(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, args, facts, isrc, attrs, ins, fit61_m, alloc_m, fstore1):
    a0 = nth(0, args)
    a1 = nth(1, args)
    ca = xa_air_opt_l_op_const_i64(a0, ci64_m)
    cb = xa_air_opt_l_op_const_i64(a1, ci64_m)
    cfold = (
        xa_air_opt_l_eval_bin(opstr, tail(ca), tail(cb))
        if ((not (ca is None)) and (not (cb is None)))
        else None
    )
    add_re = (
        xa_air_opt_l_match_add_imm(opstr, a0, a1, ca, cb, def_m)
        if ((cfold is None) and (al_equal(opstr, "l.add") or al_equal(opstr, "l.sub")))
        else None
    )
    if (not (cfold is None)):
        rv = tail(cfold)
        nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0]], facts, isrc, attrs)
        nsubst = map_put(subst, d0, [sym("imm-i"), rv])
        nci64 = map_put(ci64_m, d0, rv)
        ntag0 = (map_put(tag0_m, d0, True) if al_num_eq((rv % 8), 0) else tag0_m)
        nfit = (map_put(fit61_m, d0, True) if al_truthy(xa_air_l_fixnum_fits(rv)) else fit61_m)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
    elif ((al_equal(opstr, "l.mul") and
            (((not (ca is None)) and al_num_eq(tail(ca), 0)) or
                ((not (cb is None)) and al_num_eq(tail(cb), 0)))) or
        (al_equal(opstr, "l.and") and
            (((not (ca is None)) and al_num_eq(tail(ca), 0)) or
                ((not (cb is None)) and al_num_eq(tail(cb), 0)))) or
        ((al_equal(opstr, "l.sub") or al_equal(opstr, "l.xor")) and
            al_eq(xa_air_v_op_tag(a0), sym("var")) and
            al_eq(xa_air_v_op_tag(a1), sym("var")) and
            al_equal(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1)))):
        nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), 0], [sym("imm-i"), 0]], facts, isrc, attrs)
        nsubst = map_put(subst, d0, [sym("imm-i"), 0])
        nci64 = map_put(ci64_m, d0, 0)
        ntag0 = map_put(tag0_m, d0, True)
        nfit = map_put(fit61_m, d0, True)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
    elif (((al_equal(opstr, "l.add") or
                al_equal(opstr, "l.sub") or
                al_equal(opstr, "l.or") or
                al_equal(opstr, "l.xor")) and
            (not (cb is None)) and
            al_num_eq(tail(cb), 0)) or
        ((al_equal(opstr, "l.shl") or al_equal(opstr, "l.sar") or al_equal(opstr, "l.shr")) and
            (not (cb is None)) and
            al_truthy(xa_air_l_fixnum_fits(tail(cb))) and
            al_num_eq((tail(cb) & 63), 0)) or
        (al_equal(opstr, "l.mul") and (not (cb is None)) and al_num_eq(tail(cb), 1)) or
        (al_equal(opstr, "l.and") and (not (cb is None)) and al_num_eq(tail(cb), -1)) or
        ((al_equal(opstr, "l.and") or al_equal(opstr, "l.or")) and
            al_eq(xa_air_v_op_tag(a0), sym("var")) and
            al_eq(xa_air_v_op_tag(a1), sym("var")) and
            al_equal(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1)))):
        cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, True), True)
    elif (((al_equal(opstr, "l.add") or al_equal(opstr, "l.or") or al_equal(opstr, "l.xor")) and
            (not (ca is None)) and
            al_num_eq(tail(ca), 0)) or
        (al_equal(opstr, "l.mul") and (not (ca is None)) and al_num_eq(tail(ca), 1)) or
        (al_equal(opstr, "l.and") and (not (ca is None)) and al_num_eq(tail(ca), -1))):
        cr = xa_air_opt_l_copy_to_op(d0, a1, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, True), True)
    elif (not (add_re is None)):
        x_op = nth(0, add_re)
        comb = nth(1, add_re)
        if al_num_eq(comb, 0):
            cr = xa_air_opt_l_copy_to_op(d0, x_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, True), True)
        else:
            use_sub = (al_bool((comb < 0)) and al_bool((comb >= -2147483647)))
            nins = (
                xa_air_mk_inst(dsts, "l.sub", [x_op, [sym("imm-i"), (0 - comb)]], facts, isrc, attrs)
                if al_truthy(use_sub)
                else xa_air_mk_inst(dsts, "l.add", [x_op, [sym("imm-i"), comb]], facts, isrc, attrs)
            )
            is_t0 = (al_bool(al_num_eq((comb % 8), 0)) if al_truthy(xa_air_opt_l_op_tag0_p(x_op, tag0_m)) else None)
            ntag0 = (map_put(tag0_m, d0, True) if al_truthy(is_t0) else tag0_m)
            ndef = map_put(def_m, d0, [sym("add-imm"), x_op, comb])
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
    else:
        return xa_air_opt_l_sr_binop_bits(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, facts, isrc, attrs, ins, fit61_m, alloc_m, fstore1, a0, a1, ca, cb)

# Folds integer comparisons and tracks direct or negated b1 equivalents.
# local
def xa_air_opt_l_sr_compare(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, args, isrc, attrs, ins, fit61_m):
    a0 = nth(0, args)
    a1 = nth(1, args)
    ca = xa_air_opt_l_op_const_i64(a0, ci64_m)
    cb = xa_air_opt_l_op_const_i64(a1, ci64_m)
    res = (xa_air_opt_l_same_cmp_truth(opstr) if (al_eq(xa_air_v_op_tag(a0), sym("var")) and
        al_eq(xa_air_v_op_tag(a1), sym("var")) and
        al_equal(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1))) else (xa_air_opt_l_eval_cmp(opstr, tail(ca), tail(cb)) if ((not (ca is None)) and
        (not (cb is None)) and
        al_truthy(xa_air_l_fixnum_fits(tail(ca))) and
        al_truthy(xa_air_l_fixnum_fits(tail(cb)))) else None))
    if (not (res is None)):
        truth = tail(res)
        nins = xa_air_opt_l_b1_fold_inst(dsts, isrc, attrs, truth)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, map_put(cb1_m, d0, (sym("true") if al_truthy(truth) else sym("false"))), not_b1_m, def_m, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)
    else:
        zb = xa_air_opt_l_match_zext_b1(opstr, a0, a1, ca, cb, def_m)
        eq7v = (xa_air_opt_match_eq7_var(opstr, args) if (zb is None) else None)
        vb = (None if (eq7v is None) else def_m.get(eq7v))
        sel_op = (
            def_m.get(xa_air_v_op_arg1(nth(1, vb)))
            if ((not (vb is None)) and
                al_eq(head(vb), sym("val-bits")) and
                al_eq(xa_air_v_op_tag(nth(1, vb)), sym("var")))
            else None
        )
        shl3_r = (
            xa_air_opt_l_sr_cmp_shl3(opstr, a0, a1, ca, cb, attrs, def_m, fit61_m, valtbl, blocks)
            if ((zb is None) and (sel_op is None) and al_num_eq(al_len(opstr), 4) and ("!s3!" in def_m))
            else None
        )
        def_m1 = (head(shl3_r) if pairp(shl3_r) else def_m)
        shl3 = (tail(shl3_r) if pairp(shl3_r) else None)
        if (pairp(zb) and al_truthy(tail(zb))):
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, map_put(subst, d0, head(zb)), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, True), True)
        elif pairp(zb):
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, map_put(not_b1_m, d0, head(zb)), def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
        elif ((not (sel_op is None)) and
            al_eq(head(sel_op), sym("select-bool")) and
            al_eq(xa_air_v_op_tag(nth(1, sel_op)), sym("var"))):
            flag_op = nth(1, sel_op)
            t_is_nil = nth(2, sel_op)
            is_eq = al_equal(opstr, "l.eq")
            if al_eq(is_eq, t_is_nil):
                cr = xa_air_opt_l_copy_to_op(d0, flag_op, "b1", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, True), True)
            else:
                return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, map_put(not_b1_m, d0, flag_op), def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
        elif (pairp(shl3) and al_eq(head(shl3), sym("const"))):
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, map_put(cb1_m, d0, (sym("true") if al_truthy(tail(shl3)) else sym("false"))), not_b1_m, def_m1, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, xa_air_opt_l_b1_fold_inst(dsts, isrc, None, tail(shl3)), acc, chg, True), True)
        elif (pairp(shl3) and al_eq(head(shl3), sym("cmp"))):
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m1, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, xa_air_mk_inst(dsts, nth(1, shl3), [nth(2, shl3), nth(3, shl3)], None, isrc, None), acc, chg, True), True)
        else:
            return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m1, subst, ext1, tmp_id, acc_keep, nchg_keep)

# Eliminates constant selects or records boolean and fit61 facts about their arms.
# local
def xa_air_opt_l_sr_select(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, args, ins, fit61_m, alloc_m, fstore1):
    c_op = nth(0, args)
    cv = (cb1_m.get(xa_air_v_op_arg1(c_op)) if al_eq(xa_air_v_op_tag(c_op), sym("var")) else None)
    if (not (cv is None)):
        arm = (nth(1, args) if al_eq(cv, sym("true")) else nth(2, args))
        cr = xa_air_opt_l_copy_to_op(d0, arm, str(xa_air_v_dst_type(head(dsts))), valtbl, tag0_m, ci64_m, def_m, fit61_m, subst)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), [nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, True), True)
    else:
        tk = xa_air_opt_val_kind(nth(1, args), def_m)
        fk = xa_air_opt_val_kind(nth(2, args), def_m)
        ndef = (
            map_put(def_m, d0, [sym("select-bool"), c_op, al_eq(tk, sym("k-nil"))])
            if ((not (tk is None)) and (not (fk is None)) and (not al_eq(tk, fk)))
            else def_m
        )
        nfit = (
            map_put(fit61_m, d0, True)
            if (al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") and
                al_truthy(xa_air_opt_l_op_fit61_p(nth(1, args), fit61_m, valtbl)) and
                al_truthy(xa_air_opt_l_op_fit61_p(nth(2, args), fit61_m, valtbl)))
            else fit61_m
        )
        next = (ext1 if al_eq(nfit, fit61_m) else [nfit, alloc_m, fstore1])
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, next, tmp_id, acc_keep, nchg_keep)

# Folds zero-extended b1 constants and tracks the width of narrow extensions.
# local
def xa_air_opt_l_sr_zext(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, args, facts, isrc, attrs, fit61_m, alloc_m, fstore1):
    s_op = (nth(1, args) if al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) else head(args))
    cv = (
        cb1_m.get(xa_air_v_op_arg1(s_op))
        if ((not (s_op is None)) and al_eq(xa_air_v_op_tag(s_op), sym("var")))
        else None
    )
    if (cv is None):
        sty = (None if (s_op is None) else str(xa_air_v_op_type(s_op, valtbl)))
        is_small = (al_equal(sty, "b1") or (al_equal(sty, "i8") or (al_equal(sty, "i16") or al_equal(sty, "i32"))))
        nfit = (map_put(fit61_m, d0, True) if al_truthy(is_small) else fit61_m)
        ndef = (
            map_put(def_m, d0, [sym("zext-b1"), s_op])
            if (al_equal(sty, "b1") and al_eq(xa_air_v_op_tag(s_op), sym("var")))
            else def_m
        )
        next = (ext1 if al_eq(nfit, fit61_m) else [nfit, alloc_m, fstore1])
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, next, tmp_id, acc_keep, nchg_keep)
    else:
        rv = (1 if al_eq(cv, sym("true")) else 0)
        nins = xa_air_mk_inst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0]], facts, isrc, attrs)
        nsubst = map_put(subst, d0, [sym("imm-i"), rv])
        nci64 = map_put(ci64_m, d0, rv)
        nfit = map_put(fit61_m, d0, True)
        return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, nci64, cb1_m, not_b1_m, def_m, nsubst, [nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, True), True)

# Marks narrow sign extensions as fitting within a signed fixnum.
# local
def xa_air_opt_l_sr_sext(insts: list[Any], i: int, n: int, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep, d0, args, fit61_m, alloc_m, fstore1):
    s_op = (nth(1, args) if al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) else head(args))
    sty = (None if (s_op is None) else str(xa_air_v_op_type(s_op, valtbl)))
    is_small = (al_equal(sty, "i8") or (al_equal(sty, "i16") or al_equal(sty, "i32")))
    nfit = (map_put(fit61_m, d0, True) if al_truthy(is_small) else fit61_m)
    next = (ext1 if al_eq(nfit, fit61_m) else [nfit, alloc_m, fstore1])
    return xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, next, tmp_id, acc_keep, nchg_keep)

# Inverts br targets when branching on a tracked negated b1, then folds constant branches into jumps.
def xa_air_opt_l_sr_term(term, not_b1_m, cb1_m):
    t1 = (
        (
            lambda args:
                (
                    lambda c_op:
                        (
                            (
                                lambda orig_c:
                                    (
                                        term
                                        if (orig_c is None)
                                        else xa_air_mk_term(
                                            "br",
                                            [orig_c, nth(2, args), nth(1, args)],
                                            xa_air_term_src(term),
                                            xa_air_term_attrs(term)
                                        )
                                    )
                            )(not_b1_m.get(xa_air_v_op_arg1(c_op)))
                            if al_eq(xa_air_v_op_tag(c_op), sym("var"))
                            else term
                        )
                )(nth(0, args))
        )(xa_air_term_args(term))
        if ((not (term is None)) and al_equal(str(xa_air_term_op(term)), "br") and (al_len(not_b1_m) > 0))
        else term
    )
    return xa_air_opt_cfold_term(t1, cb1_m)

# Drives AIR-L strength reduction across blocks in RPO order while keeping alloc/fstore tracking block-local.
def xa_air_opt_l_sr_rpo_loop(rpo, blocks, valtbl, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, fit61_m, subst, tmp_id, blks_m, cfg_chg, has_hcase):
    if (rpo is None):
        return [subst, blks_m, cfg_chg, has_hcase]
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        bname = xa_air_blk_name(blk)
        bparams = xa_air_blk_params(blk)
        insts = xa_air_blk_insts(blk)
        orig_term = xa_air_blk_term(blk)
        battrs = xa_air_blk_attrs(blk)
        ir = xa_air_opt_l_sr_insts(insts, 0, al_len(insts), valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, [fit61_m, None, None], tmp_id, None, None)
        ir1 = tail(ir)
        nt0 = head(ir1)
        ir2 = tail(ir1)
        nci = head(ir2)
        ir3 = tail(ir2)
        ncb1 = head(ir3)
        ir4 = tail(ir3)
        nnotb1 = head(ir4)
        ir5 = tail(ir4)
        ndef = head(ir5)
        ir6 = tail(ir5)
        nsubst = head(ir6)
        ir7 = tail(ir6)
        nfit = head(ir7)
        ir8 = tail(ir7)
        ntmp = head(ir8)
        ir9 = tail(ir8)
        ichg = head(ir9)
        nhcase = (has_hcase if al_truthy(has_hcase) else head(tail(ir9)))
        term0 = (orig_term if al_num_eq(al_len(nsubst), 0) else xa_air_opt_subst_term(orig_term, nsubst))
        nterm = xa_air_opt_l_sr_term(term0, nnotb1, ncb1)
        tchg = al_bool((not al_eq(nterm, term0)))
        bchg = (ichg if al_truthy(ichg) else al_bool((not al_eq(nterm, orig_term))))
        nblks_m = (
            map_put(blks_m, b, xa_air_mk_blk(b, bname, bparams, nth(0, ir), nterm, battrs))
            if al_truthy(bchg)
            else blks_m
        )
        return xa_air_opt_l_sr_rpo_loop(tail(rpo), blocks, valtbl, nt0, nci, ncb1, nnotb1, ndef, nfit, nsubst, ntmp, nblks_m, (cfg_chg if al_truthy(cfg_chg) else tchg), nhcase)

# Runs AIR-L strength reduction with a precomputed has-hnd flag so RPO avoids re-scanning handler attrs.
# Returns (blocks changed rpo-pair has-hcase).
def xa_air_opt_l_sr_with_rpo_opt(blocks, valtbl, blkidx, has_hnd):
    nb = al_len(blocks)
    if (nb <= 0):
        return [blocks, None, None, None]
    else:
        rpo_pair = (
            cons([0], map_put({}, 0, 0))
            if al_num_eq(nb, 1)
            else xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd)
        )
        rpo = head(rpo_pair)
        rr = xa_air_opt_l_sr_rpo_loop(rpo, blocks, valtbl, {}, {}, {}, {}, {}, {}, {}, 0, {}, None, None)
        subst = nth(0, rr)
        blks_m = nth(1, rr)
        cfg_chg = nth(2, rr)
        has_hcase = nth(3, rr)
        if (al_num_eq(al_len(blks_m), 0) and al_num_eq(al_len(subst), 0)):
            return [blocks, None, rpo_pair, has_hcase]
        else:
            blks0 = (
                blocks
                if al_num_eq(al_len(blks_m), 0)
                else xa_air_opt_h_merge_blks(blocks, 0, nb, blks_m, None)
            )
            all_vis = al_bool(al_num_eq(xa_air_opt_rn_count(tail(rpo_pair)), nb))
            blks1 = (
                blks0
                if (al_num_eq(al_len(subst), 0) or al_truthy(all_vis))
                else xa_air_opt_apply_subst_blks(blks0, 0, al_len(blks0), subst, None)
            )
            return [blks1, True, (None if al_truthy(cfg_chg) else rpo_pair), has_hcase]

# Runs AIR-L strength reduction over a block vector, merges edited blocks, and applies deferred substitutions.
def xa_air_opt_l_sr_with_rpo(blocks, valtbl, blkidx):
    nb = al_len(blocks)
    return xa_air_opt_l_sr_with_rpo_opt(blocks, valtbl, blkidx, (None if (nb <= 1) else xa_air_opt_has_handler_p(blocks, 0, nb)))

# Runs AIR-L strength reduction and algebraic simplification over raw block arrays, returning `(blocks . changed-p)`.
def xa_air_opt_l_sr_core(blocks, valtbl, blkidx):
    sr = xa_air_opt_l_sr_with_rpo(blocks, valtbl, blkidx)
    return cons(nth(0, sr), nth(1, sr))

# Standalone AIR-L strength-reduction and algebraic-simplification pass on a function.
def xa_air_opt_l_sr(fn):
    sr = xa_air_opt_l_sr_core(xa_air_fn_blocks(fn), xa_air_fn_valtbl(fn), xa_air_fn_blkidx(fn))
    if (tail(sr) is None):
        return fn
    else:
        return xa_air_opt_rebuild_fn(fn, head(sr))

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

