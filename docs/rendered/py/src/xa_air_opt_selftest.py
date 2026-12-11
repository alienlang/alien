# [Alien pure view (python) | 121 fns, 0 structs | 0 effectful]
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Self-test helper looking up an optimized function record by name in an AIR module.
def xa_air_opt_st_find_fn(mod, fname):
    return xa_air_opt_st_find_fn_loop(xa_air_mod_funcs(mod), fname)

# Tail-recursive function-list search backing xa-air-opt-st-find-fn.
def xa_air_opt_st_find_fn_loop(fns, fname):
    if (fns is None):
        return None
    elif al_equal(xa_air_fn_name(head(fns)), fname):
        return head(fns)
    else:
        return xa_air_opt_st_find_fn_loop(tail(fns), fname)

# Self-test helper counting instructions with a given opcode within a single block.
def xa_air_opt_st_count_op_insts(insts, i, n, opname, acc):
    if (i >= n):
        return acc
    else:
        ok = al_equal(str(xa_air_inst_op(al_vec_ref(insts, i))), opname)
        return xa_air_opt_st_count_op_insts(insts, al_wrap((i + 1)), n, opname, (al_wrap((acc + 1)) if al_truthy(ok) else acc))

# Self-test helper counting total occurrences of an opcode across an AIR function.
def xa_air_opt_st_count_op(fn, opname):
    return xa_air_opt_st_count_op_blks(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), opname, 0)

# Self-test helper: true when an instruction is a direct `call`/`call.u` to a specific symbolic callee.
def xa_air_opt_st_is_callee_ins_p(ins, callee):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    return (
        (al_equal(op, "call") or al_equal(op, "call.u")) and
        (
            pairp(args) and
            (
                al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) and
                al_equal(str(xa_air_v_op_arg1(head(args))), callee)
            )
        )
    )

# Self-test helper: true when a terminator is a `tailcall`/`tailcall.u` to a specific symbolic callee.
def xa_air_opt_st_is_callee_term_p(term, callee):
    if (term is None):
        return None
    else:
        op = str(xa_air_term_op(term))
        targs = xa_air_term_args(term)
        return (
            (al_equal(op, "tailcall") or al_equal(op, "tailcall.u")) and
            (
                pairp(targs) and
                (
                    al_eq(xa_air_v_op_tag(head(targs)), sym("imm-sym")) and
                    al_equal(str(xa_air_v_op_arg1(head(targs))), callee)
                )
            )
        )

# Self-test helper counting `(call|tailcall ... (sym <callee>) ...)` sites across one function.
def xa_air_opt_st_count_callee_insts(insts, i, n, callee, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_opt_st_count_callee_insts(insts, al_wrap((i + 1)), n, callee, (
            al_wrap((acc + 1))
            if al_truthy(xa_air_opt_st_is_callee_ins_p(al_vec_ref(insts, i), callee))
            else acc
        ))

# Tail-recursive block loop backing xa-air-opt-st-count-callee.
def xa_air_opt_st_count_callee_blks(blocks, b, nb, callee, acc):
    if (b >= nb):
        return acc
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        ic = xa_air_opt_st_count_callee_insts(insts, 0, al_len(insts), callee, acc)
        tc = (al_wrap((ic + 1)) if al_truthy(xa_air_opt_st_is_callee_term_p(term, callee)) else ic)
        return xa_air_opt_st_count_callee_blks(blocks, al_wrap((b + 1)), nb, callee, tc)

# Self-test helper counting `(call (sym <callee>) ...)` or tail `(tailcall (sym <callee>) ...)` sites across one function.
def xa_air_opt_st_count_callee(fn, callee):
    return xa_air_opt_st_count_callee_blks(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), callee, 0)

# Tail-recursive block loop backing xa-air-opt-st-count-op.
def xa_air_opt_st_count_op_blks(blocks, b, nb, opname, acc):
    if (b >= nb):
        return acc
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        return xa_air_opt_st_count_op_blks(blocks, al_wrap((b + 1)), nb, opname, xa_air_opt_st_count_op_insts(insts, 0, al_len(insts), opname, acc))

# Self-test helper returning the first instruction matching an opcode name in a block.
def xa_air_opt_st_find_inst_op_loop(insts, i, n, opname):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(insts, i)
        if al_equal(str(xa_air_inst_op(ins)), opname):
            return ins
        else:
            return xa_air_opt_st_find_inst_op_loop(insts, al_wrap((i + 1)), n, opname)

# Self-test helper returning the first instruction matching an opcode across a function.
def xa_air_opt_st_find_inst(fn, opname):
    return xa_air_opt_st_find_inst_blks(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), opname)

# Tail-recursive block loop backing xa-air-opt-st-find-inst.
def xa_air_opt_st_find_inst_blks(blocks, b, nb, opname):
    if (b >= nb):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        r = xa_air_opt_st_find_inst_op_loop(insts, 0, al_len(insts), opname)
        if (not (r is None)):
            return r
        else:
            return xa_air_opt_st_find_inst_blks(blocks, al_wrap((b + 1)), nb, opname)

# Self-test helper counting instructions in a block matching an opcode and (key . val) attribute.
def xa_air_opt_st_count_attr_insts(insts, i, n, opname, key, val, acc):
    if (i >= n):
        return acc
    else:
        ins = al_vec_ref(insts, i)
        ah = xa_air_v_get_attr(xa_air_inst_attrs(ins), key)
        ok = (
            al_equal(str(xa_air_inst_op(ins)), opname) and
            (al_bool((not (ah is None))) and al_equal(tail(ah), val))
        )
        return xa_air_opt_st_count_attr_insts(insts, al_wrap((i + 1)), n, opname, key, val, (al_wrap((acc + 1)) if al_truthy(ok) else acc))

# Self-test helper counting instructions in a function matching an opcode and attribute value (e.g., tag0, alloc-batch-*).
def xa_air_opt_st_count_attr(fn, opname, key, val):
    return xa_air_opt_st_count_attr_blks(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), opname, key, val, 0)

# Tail-recursive block loop backing xa-air-opt-st-count-attr.
def xa_air_opt_st_count_attr_blks(blocks, b, nb, opname, key, val, acc):
    if (b >= nb):
        return acc
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        return xa_air_opt_st_count_attr_blks(blocks, al_wrap((b + 1)), nb, opname, key, val, xa_air_opt_st_count_attr_insts(insts, 0, al_len(insts), opname, key, val, acc))

# Self-test predicate checking whether a function contains an (h.const (i val)) matching a target integer.
def xa_air_opt_st_has_const_i_p(fn, val):
    return xa_air_opt_st_has_const_blks(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), val)

# Tail-recursive block loop backing xa-air-opt-st-has-const-i-p.
def xa_air_opt_st_has_const_blks(blocks, b, nb, val):
    if (b >= nb):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        if al_truthy(xa_air_opt_st_has_const_insts(insts, 0, al_len(insts), val)):
            return True
        else:
            return xa_air_opt_st_has_const_blks(blocks, al_wrap((b + 1)), nb, val)

# Tail-recursive instruction scan checking for (h.const (i val)) inside a single block.
def xa_air_opt_st_has_const_insts(insts, i, n, val):
    if (i >= n):
        return None
    else:
        ins = al_vec_ref(insts, i)
        if (al_equal(str(xa_air_inst_op(ins)), "h.const") and
            pairp(xa_air_inst_args(ins)) and
            al_eq(xa_air_v_op_tag(head(xa_air_inst_args(ins))), sym("imm-i")) and
            al_num_eq(xa_air_v_op_arg1(head(xa_air_inst_args(ins))), val)):
            return True
        else:
            return xa_air_opt_st_has_const_insts(insts, al_wrap((i + 1)), n, val)

# Self-test predicate verifying that every h.eq instruction in a block folded to (h.eq nil nil).
def xa_air_opt_st_all_heq_true_p(insts, i, n):
    if (i >= n):
        return True
    else:
        ins = al_vec_ref(insts, i)
        if al_equal(str(xa_air_inst_op(ins)), "h.eq"):
            if al_equal(xa_air_inst_args(ins), [[sym("imm-nil")], [sym("imm-nil")]]):
                return xa_air_opt_st_all_heq_true_p(insts, al_wrap((i + 1)), n)
            else:
                return None
        else:
            return xa_air_opt_st_all_heq_true_p(insts, al_wrap((i + 1)), n)

# Self-test helper returning the target block name of a named block's `jump` terminator, or nil.
def xa_air_opt_st_jump_target(fn, bname):
    b = xa_air_fn_blkidx(fn).get(bname)
    if (b is None):
        return None
    else:
        term = xa_air_blk_term(al_vec_ref(xa_air_fn_blocks(fn), b))
        if ((not (term is None)) and
            al_equal(str(xa_air_term_op(term)), "jump") and
            al_eq(xa_air_v_op_tag(head(xa_air_term_args(term))), sym("blk-ref"))):
            return xa_air_v_op_arg1(head(xa_air_term_args(term)))
        else:
            return None

# Checks that a threaded false edge reaches its final target after the second AIR-H pass prunes the empty intermediary.
# local
def xa_air_opt_st_false_edge_bypassed_p(fn, from_, bypassed, target):
    if (fn is None):
        return None
    else:
        idx = xa_air_fn_blkidx(fn)
        b = idx.get(from_)
        return (
            (
                (
                    lambda term:
                        (
                            (
                                lambda edge:
                                    (al_eq(xa_air_v_op_tag(edge), sym("blk-ref")) and al_equal(xa_air_v_op_arg1(edge), target))
                            )(nth(2, xa_air_term_args(term)))
                            if al_equal(xa_air_term_op(term), "br")
                            else None
                        )
                )(xa_air_blk_term(al_vec_ref(xa_air_fn_blocks(fn), b)))
                if (not (bypassed in idx))
                else None
            )
            if (not (b is None))
            else None
        )

# Self-test: tagged constants beyond +-2^57 only prove tag 0, raw words beyond the fixnum range give nothing, and
# tag extraction and masking stay BigInt-safe.
def xa_air_opt_st_jt_bigint_p():
    return (
        al_equal(xa_air_opt_jt_imm_info([sym("imm-i"), 144115188075855872], None), cons(True, 0)) and
        (
            al_equal(xa_air_opt_jt_imm_info([sym("imm-i"), -144115188075855872], None), cons(sym("b"), -1152921504606846976)) and
            (
                al_bool((xa_air_opt_jt_imm_info([sym("imm-i"), 1152921504606846976], True) is None)) and
                (
                    al_bool(al_num_eq(xa_air_opt_jt_low3(-9223372036854775807), 1)) and
                    (
                        al_equal(xa_air_opt_jt_and_info(cons(sym("b"), 9223372036854775807), cons(sym("b"), 7)), cons(sym("b"), 7)) and
                        al_bool((xa_air_opt_jt_and_info(cons(sym("b"), 9223372036854775807), cons(sym("b"), 12)) is None))
                    )
                )
            )
        )
    )

# Self-test: `l.fix.word` clears the low three bits of an exact word and proves tag 0 otherwise.
def xa_air_opt_st_jt_fix_word_p():
    cst = cons({}, {})
    return (
        al_equal(xa_air_opt_jt_eval_op("l.fix.word", [[sym("imm-i"), 7]], None, cst, "val", None), cons(sym("b"), 0)) and
        (
            al_equal(xa_air_opt_jt_eval_op("l.fix.word", [[sym("imm-i"), 13]], None, cst, "val", None), cons(sym("b"), 8)) and
            al_equal(xa_air_opt_jt_eval_op(
                "l.fix.word",
                [[sym("var"), "w"]],
                [cons("w", cons(True, 5))],
                cst,
                "val",
                "i64"
            ), cons(True, 0))
        )
    )

# Self-test: raw arithmetic and ordered comparisons fold only at i64, never at a narrower wrapping width.
def xa_air_opt_st_jt_narrow_p():
    cst = cons({}, {})
    big = [[sym("imm-i"), 2147483647], [sym("imm-i"), 1]]
    cmp = [[sym("imm-i"), 2147483648], [sym("imm-i"), 0]]
    return (
        al_bool((xa_air_opt_jt_eval_op("l.add", big, None, cst, "i32", "i32") is None)) and
        (
            al_equal(xa_air_opt_jt_eval_op("l.add", big, None, cst, "i64", "i64"), cons(sym("b"), 2147483648)) and
            (
                al_bool((xa_air_opt_jt_eval_op("l.lt", cmp, None, cst, "b1", "i32") is None)) and
                (
                    al_equal(xa_air_opt_jt_eval_op("l.lt", cmp, None, cst, "b1", "i64"), cons(sym("b"), 0)) and
                    al_bool((xa_air_opt_jt_eval_op("l.eq", cmp, None, cst, "b1", "i8") is None))
                )
            )
        )
    )

# Builds the test-chain blocks of the wide-join self-test: block t<i> compares x with i and on a match jumps to the
# join with y, else falls through to t<i+1>; the last block passes nil, the only edge the join's null test decides.
def xa_air_opt_st_wide_blks(i: int, n: int, acc):
    if (i > n):
        return acc
    else:
        si = str(i)
        line = (
            ("    (block t" + si + " ()\n      (= (nv val) (h.const nil))\n      (jump (j nv)))\n")
            if al_num_eq(i, n)
            else ("    (block t" + si + " ()\n      (= (k" + si + " val) (h.const (i " + si + ")))\n      (= (c" + si + " b1) (h.eq x k" + si + "))\n      (br c" + si + " (j y) t" + str(al_wrap((i + 1))) + "))\n")
        )
        return xa_air_opt_st_wide_blks(al_wrap((i + 1)), n, (acc + line))

# Self-test helper running the jump-threading dominance check for bypassing join `bn` toward `sn` (other successor
# `on`, names used in block `un`) over a parsed function's own CFG; returns (ok . fuel-left).
def xa_air_opt_st_jt_dom(fn, bn, on, sn, un, fuel: int):
    blocks = xa_air_fn_blocks(fn)
    blkidx = xa_air_fn_blkidx(fn)
    rr = xa_air_opt_blks_rpo_opt(blocks, blkidx, None)
    pm = xa_air_opt_gvn_preds_opt(head(rr), blocks, blkidx, {}, True)
    idom = xa_air_opt_jt_idom(head(rr), pm, tail(rr), {}, 6)
    return cons(
        (
            xa_air_opt_jt_dom_ok_p(
                blkidx.get(bn),
                blkidx.get(on),
                blkidx.get(sn),
                [blkidx.get(un)],
                cons(idom, pm)
            )
            if (not (idom is None))
            else None
        ),
        fuel
    )

# Self-test: a join fed by a 600-deep test chain threads its decided nil edge (the unused entry test only makes the
# function big enough for GVN), and the dominance check behind that bypass walks only the other successor's own region
# (no fuel spent) instead of the whole dominator chain.
def xa_air_opt_st_jt_wide_join_p():
    n = 600
    src = ("(air-module jt_wide\n  (func w ((x val) (y val)) -> (val)\n    (attrs (effects trap))\n" + "    (block entry ((x val) (y val))\n      (= (q b1) (h.is (kind fix) x))\n      (jump t0))\n" + xa_air_opt_st_wide_blks(0, n, "") + "    (block j ((v val))\n      (= (z b1) (h.null? v))\n      (br z none some))\n" + "    (block none ()\n      (= (e val) (h.const (i 0)))\n      (ret e))\n" + "    (block some () (ret v))))\n")
    pr = xa_air_parse_str(src)
    fn0 = (None if al_truthy(xa_air_err_p(pr)) else xa_air_opt_st_find_fn(tail(pr), "w"))
    dr = (None if (fn0 is None) else xa_air_opt_st_jt_dom(fn0, "j", "some", "none", "some", 100))
    or1 = (pr if al_truthy(xa_air_err_p(pr)) else xa_air_opt_h_mod(tail(pr)))
    fn = (None if al_truthy(xa_air_err_p(or1)) else xa_air_opt_st_find_fn(tail(or1), "w"))
    return (
        (
            (
                xa_air_opt_st_false_edge_bypassed_p(fn, ("t" + str(al_wrap((n - 1)))), ("t" + str(n)), "none")
                if al_num_eq(tail(dr), 100)
                else None
            )
            if al_eq(head(dr), True)
            else None
        )
        if pairp(dr)
        else None
    )

# Self-test: a decided edge is not threaded past a join whose parameter is used where the other successor's path
# merges with the taken one, and a use behind a diamond inside the other successor's region still threads.
def xa_air_opt_st_jt_merge_use_p():
    src = ("(air-module jt_merge\n" + "  (func m ((x val) (y val)) -> (val)\n" + "    (attrs (effects read trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 isp notp))\n" + "    (block isp ()\n      (= (hd val) (h.car x))\n      (jump (join hd)))\n" + "    (block notp ()\n      (= (nv val) (h.const nil))\n      (jump (join nv)))\n" + "    (block join ((v val))\n      (= (z b1) (h.null? v))\n      (br z empty full))\n" + "    (block empty () (= (e0 val) (h.const (i 1))) (jump (tail e0)))\n" + "    (block full () (= (e1 val) (h.const (i 2))) (jump (tail e1)))\n" + "    (block tail ((k val)) (ret v)))\n" + "  (func d ((x val) (y val)) -> (val)\n" + "    (attrs (effects read trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 isp notp))\n" + "    (block isp ()\n      (= (hd val) (h.car x))\n      (jump (join hd)))\n" + "    (block notp ()\n      (= (nv val) (h.const nil))\n      (jump (join nv)))\n" + "    (block join ((v val))\n      (= (z b1) (h.null? v))\n      (br z empty full))\n" + "    (block empty ()\n      (= (e val) (h.const (i 0)))\n      (ret e))\n" + "    (block full ()\n      (= (c1 b1) (h.is (kind fix) y))\n      (br c1 fa fb))\n" + "    (block fa () (= (a0 val) (h.const (i 1))) (jump (fj a0)))\n" + "    (block fb () (= (b0 val) (h.const (i 2))) (jump (fj b0)))\n" + "    (block fj ((k val)) (ret v))))\n")
    pr = xa_air_parse_str(src)
    m0 = (None if al_truthy(xa_air_err_p(pr)) else xa_air_opt_st_find_fn(tail(pr), "m"))
    d0 = (None if al_truthy(xa_air_err_p(pr)) else xa_air_opt_st_find_fn(tail(pr), "d"))
    mr = (None if (m0 is None) else xa_air_opt_st_jt_dom(m0, "join", "full", "empty", "tail", 100))
    dr = (None if (d0 is None) else xa_air_opt_st_jt_dom(d0, "join", "full", "empty", "fj", 100))
    or1 = (pr if al_truthy(xa_air_err_p(pr)) else xa_air_opt_h_mod(tail(pr)))
    vr = ([None, None] if al_truthy(xa_air_err_p(or1)) else xa_air_verify_mod(tail(or1)))
    m1 = (None if al_truthy(xa_air_err_p(or1)) else xa_air_opt_st_find_fn(tail(or1), "m"))
    d1 = (None if al_truthy(xa_air_err_p(or1)) else xa_air_opt_st_find_fn(tail(or1), "d"))
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    xa_air_opt_st_false_edge_bypassed_p(d1, "entry", "notp", "empty")
                                    if al_equal(xa_air_opt_st_jump_target(m1, "notp"), "join")
                                    else None
                                )
                                if (not (d1 is None))
                                else None
                            )
                            if (not (m1 is None))
                            else None
                        )
                        if (not (head(vr) is None))
                        else None
                    )
                    if al_eq(head(dr), True)
                    else None
                )
                if pairp(dr)
                else None
            )
            if (head(mr) is None)
            else None
        )
        if pairp(mr)
        else None
    )

# Self-test: after jump threading leaves a join with one predecessor, the second fact round folds the type tests on
# its parameter, so AIR-L carries no header load on the now statically known pair for the verifier to reject.
def xa_air_opt_st_refold_e2e_p():
    h0 = xa_air_lower_str(
        "opt_refold",
        ("(def rf (x) (let ((v (if x nil (cons x x)))) (if (null v) 0 (list (i64-vecp v) (mapp v) (pairp v)))))" + " (rf 1)")
    )
    h1 = (h0 if al_truthy(xa_air_err_p(h0)) else xa_air_opt_h_mod(tail(h0)))
    hv = ([None, None] if al_truthy(xa_air_err_p(h1)) else xa_air_verify_mod(tail(h1)))
    l0 = (h1 if al_truthy(xa_air_err_p(h1)) else xa_air_h2l_mod(tail(h1)))
    l1 = (l0 if al_truthy(xa_air_err_p(l0)) else xa_air_opt_l_mod(tail(l0)))
    lv = ([None, None] if al_truthy(xa_air_err_p(l1)) else xa_air_verify_mod(tail(l1)))
    fn = (None if al_truthy(xa_air_err_p(h1)) else xa_air_opt_st_find_fn(tail(h1), "rf"))
    return (
        al_bool((not (head(hv) is None))) and
        (
            al_bool((not (head(lv) is None))) and
            (al_bool((not (fn is None))) and al_bool(al_num_eq(xa_air_opt_st_count_op(fn, "h.is"), 0)))
        )
    )

# Self-test helper: lowers `src` to AIR-H, optimizes it, and reports whether AIR-H and the optimized AIR-L both
# verify and function `fname` keeps no h.is type test.
def xa_air_opt_st_src_folds_p(mod_name, src, fname):
    h0 = xa_air_lower_str(mod_name, src)
    h1 = (h0 if al_truthy(xa_air_err_p(h0)) else xa_air_opt_h_mod(tail(h0)))
    hv = ([None, None] if al_truthy(xa_air_err_p(h1)) else xa_air_verify_mod(tail(h1)))
    l0 = (h1 if al_truthy(xa_air_err_p(h1)) else xa_air_h2l_mod(tail(h1)))
    l1 = (l0 if al_truthy(xa_air_err_p(l0)) else xa_air_opt_l_mod(tail(l0)))
    lv = ([None, None] if al_truthy(xa_air_err_p(l1)) else xa_air_verify_mod(tail(l1)))
    fn = (None if al_truthy(xa_air_err_p(h1)) else xa_air_opt_st_find_fn(tail(h1), fname))
    return (
        al_bool((not (head(hv) is None))) and
        (
            al_bool((not (head(lv) is None))) and
            (al_bool((not (fn is None))) and al_bool(al_num_eq(xa_air_opt_st_count_op(fn, "h.is"), 0)))
        )
    )

# Builds stages `i`..`n` of a refold cascade: stage i joins y with (cons v<i-1> z) on (i64-vecp v<i-1>), so its join
# keeps a single live predecessor only once the previous stage's test folds.
def xa_air_opt_st_cascade_lets(i: int, n: int, acc):
    if (i > n):
        return acc
    else:
        pv = ("v" + str(al_wrap((i - 1))))
        return xa_air_opt_st_cascade_lets(al_wrap((i + 1)), n, (acc + " (let ((v" + str(i) + " (if (i64-vecp " + pv + ") y (cons " + pv + " z))))"))

# Appends `k` copies of `s` to `acc` (the closing parentheses of a generated cascade).
def xa_air_opt_st_repeat_str(s, k: int, acc):
    if (k <= 0):
        return acc
    else:
        return xa_air_opt_st_repeat_str(s, al_wrap((k - 1)), (acc + s))

# Source of an `n`-stage refold cascade function `casc` (threading the nil edge of v0 starts it).
def xa_air_opt_st_cascade_src(n: int):
    vn = ("v" + str(n))
    return ("(def casc (x y z) (let ((v0 (if x nil (cons x x)))) (if (null v0) 0" + xa_air_opt_st_cascade_lets(1, n, "") + " (if (i64-vecp " + vn + ") 1 (if (pairp " + vn + ") (car " + vn + ") 3))" + xa_air_opt_st_repeat_str(")", n, "") + "))) (casc nil 1 2)")

# Self-test (rev-2 R21 HIGH-1): joins left with one predecessor in a cascade (the second only once the first one's
# type test folds and its dead arm goes) fold every type test, for the two-stage reproducer and a 24-stage chain, so
# AIR-L verifies instead of rejecting a header load on a statically known pair.
def xa_air_opt_st_refold_cascade_p():
    return (
        xa_air_opt_st_src_folds_p("opt_refold24", xa_air_opt_st_cascade_src(24), "casc")
        if al_truthy(xa_air_opt_st_src_folds_p("opt_refold2", ("(def worker (x y z) (let ((v1 (if x nil (cons x x)))) (if (null v1) 0" + " (let ((v2 (if (i64-vecp v1) y (cons v1 z)))) (if (i64-vecp v2) 1 (if (pairp v2) (car v2) 3))))))" + " (worker nil 1 2)"), "worker"))
        else None
    )

# Self-test: one fact pass folds a type test that only a dead edge kept open. Entry's test on the pair `p` folds
# false, so join `j` takes `v` only from `b` and folds its own test in the same pass, the two-block dead arm `a`/`a2`
# included; `j`'s check on `z` is elided to `z` itself, not to b's check result (which does not dominate `j` while
# `a2` still enters it), so the pass output verifies. In `g` the first test stays open and nothing folds.
def xa_air_opt_st_facts_dead_edge_p():
    src = ("(air-module dedge\n" + "  (func f ((x val) (y val) (z val)) -> (val)\n" + "    (attrs (effects read alloc move hp trap))\n" + "    (block entry ((x val) (y val) (z val))\n" + "      (= (p val) (h.cons x y))\n" + "      (= (c1 b1) (h.is (kind i64-vec) p))\n" + "      (br c1 a b))\n" + "    (block a () (jump a2))\n" + "    (block a2 () (jump (j y)))\n" + "    (block b ()\n" + "      (= (k val) (h.check (kind pair) z))\n" + "      (= (q val) (h.cons p k))\n" + "      (jump (j q)))\n" + "    (block j ((v val))\n" + "      (= (k2 val) (h.check (kind pair) z))\n" + "      (= (c2 b1) (h.is (kind i64-vec) v))\n" + "      (br c2 t2 f2))\n" + "    (block t2 () (ret k2))\n" + "    (block f2 () (ret v)))\n" + "  (func g ((x val) (y val) (z val)) -> (val)\n" + "    (attrs (effects read alloc move hp trap))\n" + "    (block entry ((x val) (y val) (z val))\n" + "      (= (c1 b1) (h.is (kind i64-vec) x))\n" + "      (br c1 a b))\n" + "    (block a () (jump (j y)))\n" + "    (block b ()\n" + "      (= (q val) (h.cons x z))\n" + "      (jump (j q)))\n" + "    (block j ((v val))\n" + "      (= (c2 b1) (h.is (kind i64-vec) v))\n" + "      (br c2 t2 f2))\n" + "    (block t2 () (ret y))\n" + "    (block f2 () (ret v))))\n")
    pr = xa_air_parse_str(src)
    m0 = (None if al_truthy(xa_air_err_p(pr)) else tail(pr))
    f0 = (None if (m0 is None) else xa_air_opt_st_find_fn(m0, "f"))
    g0 = (None if (m0 is None) else xa_air_opt_st_find_fn(m0, "g"))
    f1 = (None if (f0 is None) else xa_air_opt_h_facts(f0))
    g1 = (None if (g0 is None) else xa_air_opt_h_facts(g0))
    vr = (
        [None, None]
        if ((f1 is None) or (g1 is None))
        else xa_air_verify_mod(xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), [f1, g1], xa_air_mod_attrs(m0)))
    )
    return (
        al_bool((not (head(vr) is None))) and
        (
            al_bool(al_num_eq(xa_air_opt_st_count_op(f1, "h.is"), 0)) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(f1, "h.check"), 1)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(g1, "h.is"), 2))
            )
        )
    )

# Self-test: refold repeats its round while one folds a branch. The entry branch on `(h.eq k1 k2)` of two distinct
# constants is left to cfold (the fact pass only folds `cp`), and only the round after that fold sees join `j` with
# one predecessor and folds its test on the pair `p`; a single round left that h.is for the AIR-L verifier.
def xa_air_opt_st_refold_repeat_p():
    src = ("(air-module rrep\n" + "  (func g ((x val) (y val)) -> (val)\n" + "    (attrs (effects read alloc move hp trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (p val) (h.cons x y))\n" + "      (= (cp b1) (h.is (kind pair) p))\n" + "      (= (k1 val) (h.const (i 1)))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c b1) (h.eq k1 k2))\n" + "      (br c a b))\n" + "    (block a () (jump (j y)))\n" + "    (block b () (jump (j p)))\n" + "    (block j ((v val))\n" + "      (= (c2 b1) (h.is (kind i64-vec) v))\n" + "      (br c2 t2 f2))\n" + "    (block t2 () (ret y))\n" + "    (block f2 () (ret v))))\n")
    pr = xa_air_parse_str(src)
    m0 = (None if al_truthy(xa_air_err_p(pr)) else tail(pr))
    f0 = (None if (m0 is None) else xa_air_opt_st_find_fn(m0, "g"))
    rf = (None if (f0 is None) else xa_air_opt_h_refold(xa_air_fn_blocks(f0), xa_air_fn_blkidx(f0)))
    f1 = (xa_air_opt_rebuild_fn(f0, head(rf)) if pairp(rf) else None)
    vr = (
        [None, None]
        if (f1 is None)
        else xa_air_verify_mod(xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), [f1], xa_air_mod_attrs(m0)))
    )
    return (
        pairp(rf) and
        (
            al_eq(tail(rf), True) and
            (
                al_bool((not (head(vr) is None))) and
                (
                    al_bool(al_num_eq(xa_air_opt_st_count_op(f1, "h.is"), 0)) and
                    al_bool((xa_air_fn_blkidx(f1).get("a") is None))
                )
            )
        )
    )

# Self-test (rev-2 R21 CRIT-1): a decided edge is not threaded past a join whose other successor is the entry block,
# here the target of a self-TCO jump from the join. The call enters it with no CFG edge, so it dominates the taken
# successor and every use, and threading `notp` to `s` would leave u's use of `v` undominated.
def xa_air_opt_st_jt_entry_other_p():
    src = ("(air-module ce1\n" + "  (func bad_entry ((x val) (y val)) -> (val)\n" + "    (attrs (effects read trap div))\n" + "    (block entry ((x val) (y val)) (= (c0 b1) (h.is (kind pair) x)) (br c0 isp notp))\n" + "    (block isp () (= (hd val) (h.car x)) (jump (join hd)))\n" + "    (block notp () (= (nv val) (h.const nil)) (jump (join nv)))\n" + "    (block join ((v val)) (= (k val) (h.car v)) (= (z b1) (h.null? v)) (br z s (entry v y)))\n" + "    (block s () (= (t0 val) (h.const (i 1))) (jump u))\n" + "    (block u () (ret k))))\n")
    pr = xa_air_parse_str(src)
    v0 = ([None, None] if al_truthy(xa_air_err_p(pr)) else xa_air_verify_mod(tail(pr)))
    f0 = (None if al_truthy(xa_air_err_p(pr)) else xa_air_opt_st_find_fn(tail(pr), "bad_entry"))
    dr = (None if (f0 is None) else xa_air_opt_st_jt_dom(f0, "join", "entry", "s", "u", 100))
    or1 = (pr if al_truthy(xa_air_err_p(pr)) else xa_air_opt_h_mod(tail(pr)))
    v1 = ([None, None] if al_truthy(xa_air_err_p(or1)) else xa_air_verify_mod(tail(or1)))
    f1 = (None if al_truthy(xa_air_err_p(or1)) else xa_air_opt_st_find_fn(tail(or1), "bad_entry"))
    return (
        al_bool((not (head(v0) is None))) and
        (
            pairp(dr) and
            (
                al_bool((head(dr) is None)) and
                (
                    al_bool((not (head(v1) is None))) and
                    (al_bool((not (f1 is None))) and al_equal(xa_air_opt_st_jump_target(f1, "notp"), "join"))
                )
            )
        )
    )

# Converts a self-test boolean assertion into nil on pass or the check's name string on failure.
def xa_air_opt_st_check(ok, name):
    if al_truthy(ok):
        return None
    else:
        return name

# Builds the body of an n-block trivial parameter chain to verify path-compressed subst resolution > 64 hops.
def xa_air_opt_st_chain_blks(i, n, acc):
    if (i > n):
        return acc
    else:
        si = str(i)
        sn = str(al_wrap((i + 1)))
        line = (
            ("    (block b" + si + " ((p" + si + " i64)) (ret p" + si + ")))\n")
            if al_num_eq(i, n)
            else ("    (block b" + si + " ((p" + si + " i64)) (jump (b" + sn + " p" + si + ")))\n")
        )
        return xa_air_opt_st_chain_blks(al_wrap((i + 1)), n, (acc + line))

# Verifies that a 68-block trivial block-param chain collapses to 1 block and passes AIR verification.
def xa_air_opt_st_long_chain_p():
    src = ("(air-module chain68\n  (func f ((x i64)) -> (i64)\n" + "    (block entry ((x i64)) (jump (b1 x)))\n" + xa_air_opt_st_chain_blks(1, 68, "") + ")\n")
    pr = xa_air_parse_str(src)
    or1 = (pr if al_truthy(xa_air_err_p(pr)) else xa_air_opt_l_mod(tail(pr)))
    vr = ([None, None] if al_truthy(xa_air_err_p(or1)) else xa_air_verify_mod(tail(or1)))
    fn = (None if al_truthy(xa_air_err_p(or1)) else xa_air_opt_st_find_fn(tail(or1), "f"))
    return (
        al_bool((not (head(vr) is None))) and
        (al_bool((not (fn is None))) and al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn)), 1)))
    )

# Exercises M4b static closure dispatch, scalar tail truncation, and dynamic-call fallbacks.
def xa_air_opt_st_call_specialization_p():
    r = xa_air_lower_str(
        "call-test",
        ("(def s (x) (+ 1 (funcall (lambda (a) (fx+ a 2)) x)))\n" + "(def tt (x) -> any (let ((f (lambda (a) (fx+ a 2)))) (funcall f x)))\n" + "(def gg (x) -> i64 (funcall (lambda (a) (fx+ a 2)) x))\n" + "(def cap (x) (funcall (lambda (a) (fx+ a x)) 1))\n" + "(def bad (x) (funcall (lambda (a) (fx+ a 2)) x x))\n" + "(def mv (x) (bind (a b c) (funcall (lambda (a) (values a 2)) x) (list a b c)))\n" + "(def keep (x) (let ((f (lambda (a) (fx+ a 2)))) (list (funcall f x) f)))\n")
    )
    fs = (None if al_truthy(xa_air_err_p(r)) else xa_air_mod_funcs(tail(r)))
    f1 = xa_air_opt_h_known_clo_local(fs)
    m = xa_air_mk_mod("call-test", None, f1, None)
    s = xa_air_opt_st_find_fn(m, "s")
    tt = xa_air_opt_st_find_fn(m, "tt")
    gg = xa_air_opt_st_find_fn(m, "gg")
    cap = xa_air_opt_st_find_fn(m, "cap")
    bad = xa_air_opt_st_find_fn(m, "bad")
    mv = xa_air_opt_st_find_fn(m, "mv")
    keep = xa_air_opt_st_find_fn(m, "keep")
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    al_bool(al_num_eq(xa_air_opt_st_count_op(s, "call"), 1)) and
                                    (
                                        al_bool(al_num_eq(xa_air_opt_st_count_op(s, "h.clo.new"), 0)) and
                                        (
                                            al_equal(xa_air_term_op(xa_air_blk_term(xa_air_fn_blocks(tt)[0])), "tailcall") and
                                            (
                                                al_bool((xa_air_term_attrs(xa_air_blk_term(xa_air_fn_blocks(tt)[0])) is None)) and
                                                (
                                                    al_equal(xa_air_term_attrs(xa_air_blk_term(xa_air_fn_blocks(gg)[0])), [["ret-guard", "fix"]]) and
                                                    (
                                                        al_bool(al_num_eq(xa_air_opt_st_count_op(cap, "h.clo.new"), 1)) and
                                                        (
                                                            al_bool(al_num_eq(xa_air_opt_st_count_op(bad, "h.clo.new"), 1)) and
                                                            (
                                                                al_bool(al_num_eq(xa_air_opt_st_count_op(mv, "h.clo.new"), 1)) and
                                                                al_bool(al_num_eq(xa_air_opt_st_count_op(keep, "h.clo.new"), 1))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                                if al_truthy(keep)
                                else None
                            )
                            if al_truthy(mv)
                            else None
                        )
                        if al_truthy(bad)
                        else None
                    )
                    if al_truthy(cap)
                    else None
                )
                if al_truthy(gg)
                else None
            )
            if al_truthy(tt)
            else None
        )
        if al_truthy(s)
        else None
    )

# Checks that DCE preserves untouched vectors and copies a retained suffix in order after a deletion.
def xa_air_opt_st_dce_vector_p():
    keep1 = xa_air_mk_inst([["v1", "i64"]], "l.add", [[sym("imm-i"), 1], [sym("imm-i"), 2]], None, None, None)
    dead = xa_air_mk_inst([["v2", "i64"]], "l.add", [[sym("imm-i"), 3], [sym("imm-i"), 4]], None, None, None)
    keep2 = xa_air_mk_inst([["v3", "i64"]], "l.add", [[sym("imm-i"), 5], [sym("imm-i"), 6]], None, None, None)
    keep3 = xa_air_mk_inst([["v4", "i64"]], "l.add", [[sym("imm-i"), 7], [sym("imm-i"), 8]], None, None, None)
    insts = [keep1, dead, keep2, keep3]
    uses = {"v1": 1, "v3": 1, "v4": 1}
    filtered = xa_air_opt_dce_filter_rev(insts, 3, uses, None, None)
    kept = xa_air_opt_dce_filter_rev(insts, 3, map_put(uses, "v2", 1), None, None)
    return (
        al_equal(head(filtered), [keep1, keep2, keep3]) and
        (al_eq(head(kept), insts) and al_bool((nth(2, kept) is None)))
    )

# Check every current shortcut member against the authoritative effects/flags, not the optimized path itself.
def xa_air_opt_st_shortcuts_p(ops):
    if (ops is None):
        return True
    else:
        op = head(ops)
        info = xa_air_op_info(op)
        pure = xa_air_opt_dce_pure_fast_p(op)
        return (
            (
                (
                    (
                        xa_air_opt_st_shortcuts_p(tail(ops))
                        if ((not al_truthy(pure)) or
                            (al_num_eq(nth(4, info), 0) and
                                al_num_eq(nth(5, info), 0) and
                                (not al_truthy(xa_air_opt_protected_op_p(op)))))
                        else None
                    )
                    if (not al_truthy(xa_air_opt_gvn_barrier_p(op, [sym("test-metadata")])))
                    else None
                )
                if al_truthy(xa_air_opt_gvn_nonbarrier_fast_p(op))
                else None
            )
            if (not (info is None))
            else None
        )

# Ensure shortcut opcodes keep their metadata contracts, including purity for the DCE subset.
def xa_air_opt_st_op_shortcuts_p():
    return xa_air_opt_st_shortcuts_p([
        "h.const",
        "h.car",
        "h.cdr",
        "h.eq",
        "h.fx.add",
        "h.fx.sub",
        "h.fx.mul",
        "h.fx.and",
        "h.fx.or",
        "h.fx.xor",
        "h.fx.shl",
        "h.fx.shr",
        "h.fx.eq",
        "h.fx.lt",
        "h.fx.gt",
        "h.fx.le",
        "h.fx.ge",
        "h.is",
        "h.null?",
        "h.refine",
        "h.str.len",
        "h.str.byte",
        "h.vec.len",
        "h.vec.ref",
        "l.add",
        "l.and",
        "l.add.ovf",
        "l.eq",
        "l.fix.word",
        "l.fadd",
        "l.fsub",
        "l.fmul",
        "l.fdiv",
        "l.fsqrt",
        "l.fma",
        "l.fcmp",
        "l.gt",
        "l.ge",
        "l.load",
        "l.loadx",
        "l.load.imm",
        "l.lt",
        "l.le",
        "l.mul",
        "l.mul.ovf",
        "l.ne",
        "l.neg",
        "l.not",
        "l.or",
        "l.sub",
        "l.sub.ovf",
        "l.shl",
        "l.shr",
        "l.sar",
        "l.select",
        "l.sext",
        "l.tag",
        "l.tc.load",
        "l.ult",
        "l.ule",
        "l.ugt",
        "l.uge",
        "l.val.bits",
        "l.xor",
        "l.zext"
    ])

# Exercise GVN's own branch fold, not the later jump threader, on both edges and at their merge.
def xa_air_opt_st_gvn_precomputed_complement_p():
    lt = "h.fxcmp.lt:vi:x:0"
    ge = "h.fxcmp.ge:vi:x:0"
    av = xa_air_opt_pmap_add(
        xa_air_opt_pmap_add(xa_air_opt_pmap_empty(), lt, ["lt", "b1", None]),
        ge,
        ["ge", "b1", None]
    )
    state = cons(av, [lt, "taken", "untaken"])
    tests = {"lt": lt, "ge": ge}
    term = xa_air_mk_term(
        "br",
        [
            [sym("var"), "ge"],
            [sym("blk-ref"), "yes", [[sym("var"), "x"]]],
            [sym("blk-ref"), "no", [[sym("var"), "y"]]]
        ],
        None,
        None
    )
    yes = xa_air_opt_gvn_in_edge(state, "untaken")
    no = xa_air_opt_gvn_in_edge(state, "taken")
    jyes = xa_air_opt_gvn_term(term, yes, tests)
    jno = xa_air_opt_gvn_term(term, no, tests)
    return (
        al_equal(xa_air_term_op(jyes), "jump") and
        (
            al_equal(xa_air_term_args(jyes), [[sym("blk-ref"), "yes", [[sym("var"), "x"]]]]) and
            (
                al_equal(xa_air_term_op(jno), "jump") and
                (
                    al_equal(xa_air_term_args(jno), [[sym("blk-ref"), "no", [[sym("var"), "y"]]]]) and
                    al_eq(term, xa_air_opt_gvn_term(term, xa_air_opt_pmap_inter(yes, no), tests))
                )
            )
        )
    )

# Verify that two successive fusions keep all three joins' edge values in SSA order.
def xa_air_opt_st_fd_chain_p():
    src = ("(air-module fd_chain\n" + "  (func f ((test b1) (x i64) (y i64)) -> (i64)\n" + "    (block entry ((test b1) (x i64) (y i64)) (br test h1 c1))\n" + "    (block h1 () (jump j1 x))\n" + "    (block c1 () (jump j1 y))\n" + "    (block j1 ((a i64)) (br test h2 c2))\n" + "    (block h2 () (= (xh i64) (l.add a x)) (jump j2 xh))\n" + "    (block c2 () (= (yc i64) (l.sub a x)) (jump j2 yc))\n" + "    (block j2 ((b i64)) (br test h3 c3))\n" + "    (block h3 () (= (rh i64) (l.add a b)) (jump j3 rh))\n" + "    (block c3 () (= (rc i64) (l.sub a b)) (jump j3 rc))\n" + "    (block j3 ((r i64)) (= (s i64) (l.add a b)) (= (v i64) (l.add s r)) (ret v))))")
    pr = xa_air_parse_str(src)
    m = (None if al_truthy(xa_air_err_p(pr)) else tail(pr))
    fn = (None if (m is None) else xa_air_opt_st_find_fn(m, "f"))
    return (
        (
            (
                lambda idx:
                    (
                        lambda fd:
                            (
                                lambda p:
                                    (
                                        lambda f:
                                            (
                                                lambda j:
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    head(xa_air_verify_mod(xa_air_mk_mod("fd_chain", None, [f], None)))
                                                                    if al_equal(xa_air_blk_params(al_vec_ref(xa_air_fn_blocks(f), j)), [["a", "i64", None], ["b", "i64", None], ["r", "i64", None]])
                                                                    else None
                                                                )
                                                                if (not (j is None))
                                                                else None
                                                            )
                                                            if al_num_eq(al_len(xa_air_fn_blocks(f)), 4)
                                                            else None
                                                        )
                                                        if al_truthy(tail(fd))
                                                        else None
                                                    )
                                            )(xa_air_fn_blkidx(f).get("j3"))
                                    )(xa_air_opt_rebuild_fn(fn, nth(0, p)))
                            )(xa_air_opt_prune_unreachable_core(head(fd), idx))
                    )(xa_air_opt_l_fuse_diamonds_core(xa_air_fn_blocks(fn), idx, None, None))
            )(xa_air_fn_blkidx(fn))
            if al_truthy(head(xa_air_verify_mod(m)))
            else None
        )
        if al_truthy(fn)
        else None
    )

# Supply AIR-H cases for propagation, branch-local refinements, and join threading.
# local
def xa_air_opt_st_h_flow_src():
    return ("  (func h_facts ((a val) (b val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((a val) (b val))\n" + "      (= (s val) (h.fx.add a b))\n" + "      (= (s2 val) (h.check (kind fix) s))\n" + "      (= (c0 b1) (h.is (kind fix) s2))\n" + "      (br c0 ok dead))\n" + "    (block ok ()\n" + "      (= (p val) (h.cons s2 b))\n" + "      (= (p2 val) (h.check (kind pair) p))\n" + "      (= (np b1) (h.null? p2))\n" + "      (br np dead ok2))\n" + "    (block ok2 ()\n" + "      (= (v val) (h.vec.new s2 b))\n" + "      (= (v2 val) (h.check (kind vec) v))\n" + "      (ret v2))\n" + "    (block dead ()\n" + "      (= (z val) (h.const (i 99)))\n" + "      (ret z)))\n" + "  (func h_refine_no_hoist ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 then_b else_b))\n" + "    (block then_b ()\n" + "      (= (xr val) (h.refine x (fact (kind pair))))\n" + "      (= (xc val) (h.check (kind pair) xr))\n" + "      (ret xc))\n" + "    (block else_b ()\n" + "      (= (xe val) (h.check (kind pair) x))\n" + "      (ret xe)))\n" + "  (func h_caret_names ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (^r b1) (h.null? x))\n" + "      (= (r val) (h.cdr x))\n" + "      (br ^r none some))\n" + "    (block none ()\n" + "      (= (e val) (h.const (i 0)))\n" + "      (ret e))\n" + "    (block some () (ret r)))\n" + "  (func h_jt_join ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 isp notp))\n" + "    (block isp ()\n" + "      (= (hd val) (h.car x))\n" + "      (jump (join hd)))\n" + "    (block notp ()\n" + "      (= (nv val) (h.const nil))\n" + "      (jump (join nv)))\n" + "    (block join ((v val))\n" + "      (= (z b1) (h.null? v))\n" + "      (br z empty full))\n" + "    (block empty ()\n" + "      (= (e val) (h.const (i 0)))\n" + "      (ret e))\n" + "    (block full () (ret v)))\n" + "  (func h_jt_loop ((x val)) -> (val)\n" + "    (attrs (effects alloc move hp trap div))\n" + "    (block entry ((x val))\n" + "      (= (z val) (h.const (i 0)))\n" + "      (= (one val) (h.const (i 1)))\n" + "      (= (empty val) (h.const nil))\n" + "      (= (start b1) (h.eq z z))\n" + "      (= (gate b1) (h.null? x))\n" + "      (br gate skip (head start empty z)))\n" + "    (block skip () (ret z))\n" + "    (block head ((prev b1) (v val) (n val))\n" + "      (= (next b1) (h.null? v))\n" + "      (br prev body (done n)))\n" + "    (block body ()\n" + "      (= (m val) (h.add n one))\n" + "      (jump (head next z m)))\n" + "    (block done ((total val)) (ret total)))\n" + "  (func h_cc_chain ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (r val) (h.cdr x))\n" + "      (= (z b1) (h.null? r))\n" + "      (br z none some))\n" + "    (block none ()\n" + "      (= (e val) (h.const (i 0)))\n" + "      (ret e))\n" + "    (block some ()\n" + "      (= (a val) (h.car x))\n" + "      (ret a)))\n")

# Supply AIR-H cases for value numbering, constant folding, and catch isolation.
# local
def xa_air_opt_st_h_fold_src():
    return ("  (func h_eq_facts ((x val) (y val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (p val) (h.cons y y))\n" + "      (= (e b1) (h.eq x p))\n" + "      (br e same diff))\n" + "    (block same ()\n" + "      (= (a val) (h.car x))\n" + "      (ret a))\n" + "    (block diff () (ret y)))\n" + "  (func h_gvn_diamond ((x val) (f b1)) -> (val val)\n" + "    (block entry ((x val) (f b1))\n" + "      (= (a val) (h.car x))\n" + "      (br f yes no))\n" + "    (block yes () (jump join))\n" + "    (block no () (jump join))\n" + "    (block join ()\n" + "      (= (b val) (h.car x))\n" + "      (ret a b)))\n" + "  (func h_gvn_false ((x val)) -> (b1)\n" + "    (block entry ((x val))\n" + "      (= (a b1) (h.is (kind pair) x))\n" + "      (br a yes no))\n" + "    (block yes () (ret a))\n" + "    (block no ()\n" + "      (= (b b1) (h.is (kind pair) x))\n" + "      (ret b)))\n" + "  (func h_cfold_wrap ((x val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((x val))\n" + "      (= (hi val) (h.const (i 1152921504606846975)))\n" + "      (= (one val) (h.const (i 1)))\n" + "      (= (w val) (h.fx.add hi one))\n" + "      (= (big val) (h.add hi one))\n" + "      (= (c0 b1) (h.fx.lt w one))\n" + "      (br c0 yes_b no_b))\n" + "    (block yes_b ()\n" + "      (= (s val) (h.fx.add w big))\n" + "      (ret s))\n" + "    (block no_b ()\n" + "      (ret big)))\n" + "  (func h_catch_keep () -> (val)\n" + "    (attrs (effects alloc move hp trap))\n" + "    (block entry ()\n" + "      (h.catch.enter (blk hnd))\n" + "      (= (c b1) (h.eq nil nil))\n" + "      (br c ok dead))\n" + "    (block ok ()\n" + "      (h.catch.exit)\n" + "      (= (r val) (h.const (i 7)))\n" + "      (ret r))\n" + "    (block dead ()\n" + "      (h.catch.exit)\n" + "      (= (d val) (h.const (i 8)))\n" + "      (ret d))\n" + "    (block hnd ((hv val)) (attrs handler)\n" + "      (ret hv)))\n" + "  (func catch_leak ((x val)) -> (val)\n" + "    (attrs (effects alloc move hp trap))\n" + "    (block entry ((x val))\n" + "      (h.catch.enter (blk hnd))\n" + "      (= (r val) (call may_throw))\n" + "      (= (xf val) (h.check (kind fix) x))\n" + "      (h.catch.exit)\n" + "      (ret xf))\n" + "    (block hnd ((hv val)) (attrs handler)\n" + "      (= (x2 val) (h.check (kind fix) x))\n" + "      (ret x2)))\n" + "  (func vec_subkind ((s val)) -> (b1)\n" + "    (attrs (effects trap))\n" + "    (block entry ((s val))\n" + "      (= (v val) (h.check (kind vec) s))\n" + "      (= (is_rf b1) (h.is (kind raw-f64-struct) v))\n" + "      (ret is_rf)))\n" + "  (func h_eq_t_sym () -> (b1 b1)\n" + "    (block entry ()\n" + "      (= (ct val) (h.const t))\n" + "      (= (cst val) (h.const (sym t)))\n" + "      (= (e1 b1) (h.eq ct cst))\n" + "      (= (cfoo_u val) (h.const (sym FOO)))\n" + "      (= (cfoo_l val) (h.const (sym foo)))\n" + "      (= (e2 b1) (h.eq cfoo_u cfoo_l))\n" + "      (ret e1 e2)))\n")

# Supply AIR-H caller and callee cases for inlining and runtime return facts.
# local
def xa_air_opt_st_h_inline_src():
    return ("  (func h_inl_leaf ((x val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((x val))\n" + "      (= (c1 val) (h.const (i 1)))\n" + "      (= (r val) (h.fx.add x c1))\n" + "      (ret r)))\n" + "  (func h_inl_ret_nil ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (ret nil)))\n" + "  (func h_inl_noinline ((x val)) -> (val)\n" + "    (attrs noinline)\n" + "    (block entry ((x val))\n" + "      (ret x)))\n" + "  (func h_inl_cap_io ((x val)) -> (val)\n" + "    (attrs (caps io))\n" + "    (block entry ((x val))\n" + "      (ret x)))\n" + "  (func h_inl_2blk ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (jump (done x)))\n" + "    (block done ((y val))\n" + "      (ret y)))\n" + "  (func h_inl_diamond ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (= (c b1) (h.null? x))\n" + "      (br c tb fb))\n" + "    (block tb ()\n" + "      (= (t0 val) (h.const (i 10)))\n" + "      (jump (join t0)))\n" + "    (block fb ()\n" + "      (= (f0 val) (h.const (i 20)))\n" + "      (jump (join f0)))\n" + "    (block join ((res val))\n" + "      (ret res)))\n" + "  (func h_inl_loop ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (jump (hdr x)))\n" + "    (block hdr ((v val))\n" + "      (= (c b1) (h.null? v))\n" + "      (br c done hdr_loop))\n" + "    (block hdr_loop ()\n" + "      (jump (hdr v)))\n" + "    (block done ()\n" + "      (ret x)))\n" + "  (func h_inl_mv ((x val)) -> (val val)\n" + "    (block entry ((x val))\n" + "      (jump (done x)))\n" + "    (block done ((y val))\n" + "      (ret y x)))\n" + "  (func h_inl_caller ((a val) (b val)) -> (val val)\n" + "    (attrs (effects read write alloc move hp trap) (caps))\n" + "    (block entry ((a val) (b val))\n" + "      (= (r1 val) (call (sym h_inl_leaf) a))\n" + "      (= (r2 val) (call (sym h_inl_ret_nil) nil))\n" + "      (= (r3 val) (call (sym h_inl_noinline) r1))\n" + "      (= (r4 val) (call (sym h_inl_2blk) r2))\n" + "      (= (r5 val) (call (sym h_inl_diamond) r4))\n" + "      (= (r6 val) (h.cons r3 r5))\n" + "      (ret r6 r1)))\n" + "  (func h_inl_rej_multi ((x val)) -> (val val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val))\n" + "      (= (a val) (call (sym h_inl_loop) x))\n" + "      (= ((b val) (c val)) (call (sym h_inl_mv) a))\n" + "      (ret b c)))\n" + "  (func h_fxshr_add_fix ((x val)) -> (val val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (xf val) (h.check (kind fix) x))\n" + "      (= (k1 val) (h.const (i 1)))\n" + "      (= (sh val) (h.fx.shr xf k1))\n" + "      (= (c1 val) (h.const (i 10)))\n" + "      (= (c5 val) (h.const (i 5)))\n" + "      (= (s1 val) (h.add sh c1))\n" + "      (= (s2 val) (h.sub c5 sh))\n" + "      (= (c2 val) (h.check (kind fix) s1))\n" + "      (= (c3 val) (h.check (kind fix) s2))\n" + "      (ret c2 c3)))\n" + "  (func h_inl_self ((n val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((n val))\n" + "      (= (r val) (call (sym h_inl_self) n))\n" + "      (ret r)))\n" + "  (func h_inl_cap_ok ((a val)) -> (val)\n" + "    (attrs (effects trap) (caps io))\n" + "    (block entry ((a val))\n" + "      (= (r val) (call (sym h_inl_cap_io) a))\n" + "      (ret r)))\n" + "  (func h_rt_facts ((a val) (b val)) -> (val val val val val)\n" + "    (attrs (effects read write alloc move hp trap div sync))\n" + "    (block entry ((a val) (b val))\n" + "      (= (f val) (call.rt (sym rt_b_f64_add) a b))\n" + "      (= (fc val) (h.check (kind f64) f))\n" + "      (= (s val) (call.rt (sym rt_b_f64_to_str) fc))\n" + "      (= (sc val) (h.check (kind string) s))\n" + "      (= (n val) (call.rt (sym rt_b_string_length) sc))\n" + "      (= (nc val) (h.check (kind fix) n))\n" + "      (= (m val) (call.rt (sym rt_b_make_map)))\n" + "      (= (mc val) (h.check (kind map) m))\n" + "      (= (y val) (call.rt (sym rt_b_sym) sc))\n" + "      (= (yc val) (h.check (kind symbol) y))\n" + "      (ret fc sc nc mc yc)))\n" + "  (func h_tc_cold ((n val)) -> (val)\n" + "    (block entry ((n val))\n" + "      (= (c val) (h.const (i 9)))\n" + "      (ret c)))\n" + "  (func h_tc_fast ((n val)) -> (val)\n" + "    (block entry ((n val))\n" + "      (= (c b1) (h.null? n))\n" + "      (br c cold fast))\n" + "    (block fast ()\n" + "      (= (r val) (h.const (i 7)))\n" + "      (ret r))\n" + "    (block cold ()\n" + "      (tailcall (sym h_tc_cold) n)))\n" + "  (func h_tc_caller ((n val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((n val))\n" + "      (= (r val) (call (sym h_tc_fast) n))\n" + "      (ret r)))\n" + "  (func h_tc_self ((n val)) -> (val)\n" + "    (attrs (effects div trap))\n" + "    (block entry ((n val))\n" + "      (= (c b1) (h.null? n))\n" + "      (br c done rec))\n" + "    (block rec ()\n" + "      (tailcall (sym h_tc_self) n))\n" + "    (block done ()\n" + "      (ret n)))\n" + "  (func h_tc_self_caller ((n val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((n val))\n" + "      (= (r val) (call (sym h_tc_self) n))\n" + "      (ret r)))")

# Assemble the shared AIR-H fixture as one module for optimization and verification.
# local
def xa_air_opt_st_h_src():
    return ("(air-module opt_h_test\n" + xa_air_opt_st_h_flow_src() + xa_air_opt_st_h_fold_src() + xa_air_opt_st_h_inline_src() + ")\n")

# Supply AIR-L cases for allocation coalescing and integer strength reduction.
# local
def xa_air_opt_st_l_strength_src():
    return ("  (func l_sr_tag0 ((x i64) (fv val fix)) -> (val val i64)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x i64) (fv val fix))\n" + "      (= (w0 i64) (l.val.bits fv))\n" + "      (= (w1 i64) (l.mul x (i 8)))\n" + "      (= (w2 i64) (l.add w0 w1))\n" + "      (= (w3 i64) (l.add w2 (i 0)))\n" + "      (= (fx0 val) (l.fix.word w3))\n" + "      (= (rt1 i64) (l.val.bits fx0))\n" + "      (= (rt2 val) (l.fix.word w0))\n" + "      (= (dead i64) (l.add (i 10) (i 20)))\n" + "      (= (cmp b1) (l.lt (i 3) (i 5)))\n" + "      (br cmp pt deadb))\n" + "    (block pt ()\n" + "      (jump (done fx0 rt2 rt1)))\n" + "    (block deadb ()\n" + "      (= (z i64) (l.sdiv x (i 0)))\n" + "      (ret fv fv x))\n" + "    (block done ((r0 val) (r1 val) (r2 i64))\n" + "      (ret r0 r1 r2)))\n" + "  (func l_coalesce_ok ((a val) (b val) (c val)) -> (val)\n" + "    (attrs (effects alloc move hp))\n" + "    (block entry ((a val) (b val) (c val))\n" + "      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p1 (i 8) a)\n" + "      (l.store (type val) p1 (i 16) b)\n" + "      (= (v1 val) (l.tag p1 (i 1)))\n" + "      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p2 (i 8) v1)\n" + "      (l.store (type val) p2 (i 16) c)\n" + "      (= (v2 val) (l.tag p2 (i 1)))\n" + "      (ret v2)))\n" + "  (func l_coalesce_barrier ((a val) (b val) (d i64) (d2 i64)) -> (val)\n" + "    (attrs (effects alloc move hp trap))\n" + "    (block entry ((a val) (b val) (d i64) (d2 i64))\n" + "      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p1 (i 8) a)\n" + "      (l.store (type val) p1 (i 16) b)\n" + "      (= (v1 val) (l.tag p1 (i 1)))\n" + "      (= (q i64) (l.sdiv d d2))\n" + "      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p2 (i 8) v1)\n" + "      (l.store (type val) p2 (i 16) b)\n" + "      (= (v2 val) (l.tag p2 (i 1)))\n" + "      (ret v2)))\n" + "  (func l_valbits_const ((x i64)) -> (i64)\n" + "    (block entry ((x i64))\n" + "      (= (c8 val) (h.const (i 8)))\n" + "      (= (w8 i64) (l.val.bits c8))\n" + "      (= (m i64) (l.mul x w8))\n" + "      (= (c0 val) (h.const (i 0)))\n" + "      (= (w0 i64) (l.val.bits c0))\n" + "      (= (r i64) (l.add m w0))\n" + "      (= (cn val) (h.const nil))\n" + "      (= (wn i64) (l.val.bits cn))\n" + "      (= (rn b1) (l.eq wn (i 7)))\n" + "      (br rn then_b else_b))\n" + "    (block then_b ()\n" + "      (ret r))\n" + "    (block else_b ()\n" + "      (ret x)))\n" + "  (func l_udivrem_sr ((x i64) (y i32)) -> (i64 i64 i64 i64 i64 i32)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x i64) (y i32))\n" + "      (= (q8 i64) (l.udiv x (i 8)))\n" + "      (= (r8 i64) (l.urem x (i 8)))\n" + "      (= (q3 i64) (l.udiv x (i 3)))\n" + "      (= (r7 i64) (l.urem x (i 7)))\n" + "      (= (q0 i64) (l.udiv x (i 0)))\n" + "      (= (q32 i32) (l.udiv y (i 3)))\n" + "      (ret q8 r8 q3 r7 q0 q32)))\n")

# Supply AIR-L cases for select/branch folding, tag extraction, and f64 forwarding.
# local
def xa_air_opt_st_l_select_box_src():
    return ("  (func l_cbr_select ((a f64) (b f64) (flag b1)) -> (i64)\n" + "    (block entry ((a f64) (b f64) (flag b1))\n" + "      (br flag fast slow))\n" + "    (block fast ()\n" + "      (= (c b1) (l.fcmp (sym ogt) a b))\n" + "      (= (vt val) (h.const t))\n" + "      (= (vn val) (h.const nil))\n" + "      (= (s val) (l.select c vt vn))\n" + "      (jump (join s)))\n" + "    (block slow ()\n" + "      (= (k b1) (l.fcmp (sym olt) a b))\n" + "      (= (vt2 val) (h.const t))\n" + "      (= (vn2 val) (h.const nil))\n" + "      (= (sv val) (l.select k vt2 vn2))\n" + "      (jump (join sv)))\n" + "    (block join ((r0 val))\n" + "      (= (bits i64) (l.val.bits r0))\n" + "      (= (is_nil b1) (l.eq bits (i 7)))\n" + "      (br is_nil f_blk t_blk))\n" + "    (block t_blk ()\n" + "      (ret (i 1)))\n" + "    (block f_blk ()\n" + "      (ret (i 0))))\n" + "  (func l_cbr_keep_multi ((a f64) (b f64)) -> (val)\n" + "    (block entry ((a f64) (b f64))\n" + "      (= (c b1) (l.fcmp (sym ogt) a b))\n" + "      (= (vt val) (h.const t))\n" + "      (= (vn val) (h.const nil))\n" + "      (= (s val) (l.select c vt vn))\n" + "      (jump (join s)))\n" + "    (block join ((r0 val))\n" + "      (= (bits i64) (l.val.bits r0))\n" + "      (= (is_nil b1) (l.eq bits (i 7)))\n" + "      (br is_nil f_blk t_blk))\n" + "    (block t_blk ()\n" + "      (ret r0))\n" + "    (block f_blk ()\n" + "      (ret r0)))\n" + "  (func l_tag_valbits_and7 () -> (i64)\n" + "    (attrs (effects alloc move hp))\n" + "    (block entry ()\n" + "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" + "      (= (v val) (l.tag p (i 5)))\n" + "      (= (b i64) (l.val.bits v))\n" + "      (= (tg i64) (l.and b (i 7)))\n" + "      (= (c b1) (l.eq tg (i 5)))\n" + "      (br c ok bad))\n" + "    (block ok ()\n" + "      (ret tg))\n" + "    (block bad ()\n" + "      (ret (i 0))))\n" + "  (func l_f64_box_fwd ((x f64)) -> (f64)\n" + "    (attrs (effects read write alloc move hp))\n" + "    (block entry ((x f64))\n" + "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type f64) p (i 8) x)\n" + "      (= (v val) (l.tag p (i 5)))\n" + "      (= (y f64) (l.load (type f64) v (i 3)))\n" + "      (= (z f64) (l.fadd y x))\n" + "      (ret z)))\n" + "  (func l_f64_box_barrier ((x f64) (k i64)) -> (f64 val)\n" + "    (attrs (effects read write alloc move hp))\n" + "    (block entry ((x f64) (k i64))\n" + "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type f64) p (i 8) x)\n" + "      (= (v val) (l.tag p (i 5)))\n" + "      (= (p2 ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type i64) p2 (i 8) k)\n" + "      (= (v2 val) (l.tag p2 (i 5)))\n" + "      (= (y f64) (l.load (type f64) v (i 3)))\n" + "      (ret y v2)))\n")

# Supply AIR-L cases for arithmetic rewrites, guarded reuse, and load barriers.
# local
def xa_air_opt_st_l_arith_gvn_src():
    return ("  (func l_sar_shl_61 ((b8 i8) (u i64)) -> (i64 i64)\n" + "    (block entry ((b8 i8) (u i64))\n" + "      (= (z i64) (l.zext (type i64) b8))\n" + "      (= (s1 i64) (l.shl z (i 3)))\n" + "      (= (r1 i64) (l.sar s1 (i 3)))\n" + "      (= (s2 i64) (l.shl u (i 3)))\n" + "      (= (r2 i64) (l.sar s2 (i 3)))\n" + "      (ret r1 r2)))\n" + "  (func l_masked_shifts ((x i64) (n i64) (w i32)) -> (i64 i32 i64)\n" + "    (block entry ((x i64) (n i64) (w i32))\n" + "      (= (m i64) (l.and (i 63) n))\n" + "      (jump (shift)))\n" + "    (block shift ()\n" + "      (= (a i64) (l.shr x m))\n" + "      (= (b i32) (l.sar w m))\n" + "      (ret a b m)))\n" + "  (func l_sdivrem_sr ((x i64) (fv val fix)) -> (i64 i64 i64 i64 i64 i64)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x i64) (fv val fix))\n" + "      (= (q2 i64) (l.sdiv x (i 2)))\n" + "      (= (r4 i64) (l.srem x (i 4)))\n" + "      (= (q3 i64) (l.sdiv x (i 3)))\n" + "      (= (r7 i64) (l.srem x (i 7)))\n" + "      (= (q1b i64) (l.sdiv x (i 1000000007)))\n" + "      (= (wb i64) (l.val.bits fv))\n" + "      (= (tg0 i64) (l.and wb (i 7)))\n" + "      (ret q2 r4 q3 r7 q1b tg0)))\n" + "  (func l_add_sub_reassoc ((x i64)) -> (i64 i64 i64 i64)\n" + "    (block entry ((x i64))\n" + "      (= (a1 i64) (l.add x (i 8)))\n" + "      (= (a2 i64) (l.add a1 (i 16)))\n" + "      (= (b1 i64) (l.add x (i 10)))\n" + "      (= (b2 i64) (l.sub b1 (i 10)))\n" + "      (= (c1 i64) (l.add x (i 5)))\n" + "      (= (c2 i64) (l.sub c1 (i 12)))\n" + "      (= (d1 i64) (l.add x (i 2000000000)))\n" + "      (= (d2 i64) (l.add d1 (i 2000000000)))\n" + "      (ret a2 b2 c2 d2)))\n" + "  (func l_gvn_guard ((x i64) (n i64)) -> (i64)\n" + "    (block entry ((x i64) (n i64))\n" + "      (= (a b1) (l.ult x n))\n" + "      (br a yes no))\n" + "    (block yes ()\n" + "      (= (yt b1) (l.ult x n))\n" + "      (br yt (out (i 1)) wrong))\n" + "    (block no ()\n" + "      (= (nt b1) (l.ult x n))\n" + "      (br nt wrong (out (i 2))))\n" + "    (block wrong () (ret (i 3)))\n" + "    (block out ((v i64)) (ret v)))\n" + "  (func l_gvn_valload ((v val)) -> (i64 i64)\n" + "    (block entry ((v val))\n" + "      (= (a i64) (l.load (type i64) v (i -5)))\n" + "      (= (b i64) (l.load (type i64) v (i -5)))\n" + "      (ret a b)))\n" + "  (func l_jt_noparam ((x i64) (z i64)) -> (i64)\n" + "    (block entry ((x i64) (z i64))\n" + "      (= (c b1) (l.eq x (i 7)))\n" + "      (br c pa j))\n" + "    (block pa ()\n" + "      (= (y i64) (l.add x (i 1)))\n" + "      (= (e b1) (l.eq z (i 9)))\n" + "      (br e out j))\n" + "    (block out () (ret y))\n" + "    (block j ()\n" + "      (= (d b1) (l.eq x (i 7)))\n" + "      (br d yes no))\n" + "    (block yes () (ret (i 1)))\n" + "    (block no () (ret (i 2))))\n" + "  (func l_gvn_store ((p ptr)) -> (i64 i64)\n" + "    (block entry ((p ptr))\n" + "      (= (a i64) (l.load (type i64) p (i 0)))\n" + "      (l.store (type i64) p (i 0) (i 42))\n" + "      (= (b i64) (l.load (type i64) p (i 0)))\n" + "      (ret a b)))\n" + "  (func l_gvn_safepoint ((v val) (flag b1)) -> (i64 i64)\n" + "    (block entry ((v val) (flag b1))\n" + "      (= (a i64) (l.val.bits v))\n" + "      (br flag call_arm join))\n" + "    (block call_arm ()\n" + "      (= (w val) (call.rt (sym rt_b_cons) v v))\n" + "      (jump join))\n" + "    (block join ()\n" + "      (= (b i64) (l.val.bits v))\n" + "      (ret a b)))\n" + "  (func l_gvn_immutable ((v val (immutable))) -> (i64 i64)\n" + "    (block entry ((v val (immutable)))\n" + "      (= (a i64) (l.load.imm (type i64) v (i 0)))\n" + "      (= (b i64) (l.load.imm (type i64) v (i 0)))\n" + "      (ret a b)))\n")

# Supply AIR-L cases for CFG cleanup and metadata preservation across block rewrites.
# local
def xa_air_opt_st_l_cfg_src():
    return ("  (func l_zext_cmp ((f b1)) -> (b1)\n" + "    (block entry ((f b1))\n" + "      (= (w i64) (l.zext (type i64) f))\n" + "      (= (p b1) (l.eq (i 1) w))\n" + "      (ret p)))\n" + "  (func l_tag_cse_spred ((v val) (flag b1)) -> (i64 i64)\n" + "    (block entry ((v val) (flag b1))\n" + "      (= (b0 i64) (l.val.bits v))\n" + "      (= (t0 i64) (l.and b0 (i 7)))\n" + "      (br flag single_p other_p))\n" + "    (block single_p ()\n" + "      (= (b1 i64) (l.val.bits v))\n" + "      (= (t1 i64) (l.and b1 (i 7)))\n" + "      (jump (join t1)))\n" + "    (block other_p ()\n" + "      (jump (join t0)))\n" + "    (block join ((jv i64))\n" + "      (= (b2 i64) (l.val.bits v))\n" + "      (ret jv b2)))\n" + "  (func l_inv_bparam ((x val) (n i64)) -> (val i64)\n" + "    (block entry ((x val) (n i64))\n" + "      (jump (hdr x n)))\n" + "    (block hdr ((px val) (pn i64)) (attrs loop-header)\n" + "      (= (c b1) (l.gt pn (i 0)))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (n1 i64) (l.sub pn (i 1)))\n" + "      (jump (hdr px n1)))\n" + "    (block done ()\n" + "      (ret px pn)))\n" + "  (func l_merge_chain ((x i64)) -> (i64)\n" + "    (block entry ((x i64))\n" + "      (= (a i64) (l.add x (i 1)))\n" + "      (jump (b1 a)))\n" + "    (block b1 ((p1 i64))\n" + "      (= (b i64) (l.add p1 (i 2)))\n" + "      (jump (b2 b)))\n" + "    (block b2 ((p2 i64))\n" + "      (ret p2)))\n" + "  (func l_merge_cold_split ((x i64) (f b1)) -> (i64)\n" + "    (block entry ((x i64) (f b1))\n" + "      (br f hot_b cold_pre))\n" + "    (block hot_b ()\n" + "      (jump cold_dst))\n" + "    (block cold_pre ()\n" + "      (ret x))\n" + "    (block cold_dst () (attrs cold)\n" + "      (ret (i 0))))\n" + "  (func l_sc_imm_keep ((x val (immutable)) (v val)) -> (val)\n" + "    (attrs (effects write) (caps))\n" + "    (block entry ((x val (immutable)) (v val))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val))\n" + "      (l.store.wb p (i 8) v)\n" + "      (ret p)))\n" + "  (func l_sc_const_keep ((v val)) -> (val)\n" + "    (attrs (effects write) (caps))\n" + "    (block entry ((v val))\n" + "      (= (c val) (h.const (i 0)))\n" + "      (jump (b1 c)))\n" + "    (block b1 ((p val))\n" + "      (l.store.wb p (i 8) v)\n" + "      (ret p)))\n" + "  (func l_sc_hrefine_keep ((x val)) -> (val i64)\n" + "    (attrs (effects) (caps))\n" + "    (block entry ((x val))\n" + "      (= (k i64) (l.val.bits x))\n" + "      (jump b1))\n" + "    (block b1 ()\n" + "      (= (rx val) (h.refine x (fact fix)))\n" + "      (ret rx k)))\n" + "  (func l_sc_hcase_keep ((x val) (a i64) (b i64)) -> (i64)\n" + "    (attrs (effects trap) (caps))\n" + "    (block entry ((x val) (a i64) (b i64))\n" + "      (h.case x (((i 1) (t1 b))) (default (t1 b)))\n" + "      (jump (t1 a)))\n" + "    (block t1 ((p i64))\n" + "      (ret p)))\n" + "  (func l_sc_lenof_rename ((x val) (base ptr)) -> (i64)\n" + "    (attrs (effects read) (caps))\n" + "    (block entry ((x val) (base ptr))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val))\n" + "      (= (n i64) (l.load (type i64) base (i 0)) (facts (len-of p)))\n" + "      (ret n)))\n" + "  (func l_sc_atomic_tag ((x val)) -> (i64)\n" + "    (attrs (effects read sync) (caps))\n" + "    (block entry ((x val))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val (tag 1)))\n" + "      (= (v i64) (l.load.acq (type i64) p (i 7)))\n" + "      (ret v)))\n" + "  (func l_sc_atomic_kind ((x val)) -> (i64)\n" + "    (attrs (effects read sync) (caps))\n" + "    (block entry ((x val))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val (kind pair)))\n" + "      (= (v i64) (l.load.acq (type i64) p (i 7)))\n" + "      (ret v)))")

# Assemble the shared AIR-L fixture as one module for optimization and verification.
# local
def xa_air_opt_st_l_src():
    return ("(air-module opt_l_test\n" + xa_air_opt_st_l_strength_src() + xa_air_opt_st_l_select_box_src() + xa_air_opt_st_l_arith_gvn_src() + xa_air_opt_st_l_cfg_src() + ")\n")

# Optimize the capability-rejected caller for the inlining check, or return nil on error.
# local
def xa_air_opt_st_cap_rej_fn():
    cap_src = ("(air-module cap_rej_test\n" + "  (func cap_callee ((x val)) -> (val)\n" + "    (attrs (caps io))\n" + "    (block entry ((x val))\n" + "      (ret x)))\n" + "  (func cap_caller ((a val)) -> (val)\n" + "    (attrs (effects trap) (caps))\n" + "    (block entry ((a val))\n" + "      (= (r val) (call (sym cap_callee) a))\n" + "      (ret r))))\n")
    cap_p = xa_air_parse_str(cap_src)
    cap_o = (cap_p if al_truthy(xa_air_err_p(cap_p)) else xa_air_opt_h_mod(tail(cap_p)))
    fn_cap_rej = (None if al_truthy(xa_air_err_p(cap_o)) else xa_air_opt_st_find_fn(tail(cap_o), "cap_caller"))
    return fn_cap_rej

# Capture the verifier result and optimized caller for the unprivileged effect check.
# local
def xa_air_opt_st_unpriv_eff_results():
    eff_src = ("(air-module unpriv_eff_test\n" + "  (func f ((a val) (b val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div) (caps))\n" + "    (block entry ((a val) (b val))\n" + "      (= (p val) (call.rt (sym rt_b_cons) a b) (eff read))\n" + "      (ret p))))\n")
    eff_p = xa_air_parse_str(eff_src)
    eff_o = (eff_p if al_truthy(xa_air_err_p(eff_p)) else xa_air_opt_l_mod(tail(eff_p)))
    eff_v = ([None, None] if al_truthy(xa_air_err_p(eff_o)) else xa_air_verify_mod(tail(eff_o)))
    fn_eff_unpriv = (None if al_truthy(xa_air_err_p(eff_o)) else xa_air_opt_st_find_fn(tail(eff_o), "f"))
    return cons(eff_v, fn_eff_unpriv)

# Check optimizer primitives and AIR-H facts, folding, and catch isolation in suite order.
# local
def xa_air_opt_st_h_checks(hver, fn_hf, fx_inst, cons_inst, vec_inst, fn_hn, fn_hc, fn_hk, fn_cl, cl_hnd_chk_kept, fn_vs, refined_flist, fn_eq, eq_insts):
    return [
        xa_air_opt_st_check(xa_air_opt_st_dce_vector_p(), "dce-vector-reuse"),
        xa_air_opt_st_check(xa_air_opt_st_op_shortcuts_p(), "op-shortcuts-match-metadata"),
        xa_air_opt_st_check(xa_air_opt_st_gvn_precomputed_complement_p(), "h-gvn-precomputed-complement"),
        xa_air_opt_st_check(xa_air_opt_st_fd_chain_p(), "l-fuse-diamond-chain"),
        xa_air_opt_st_check(al_bool((not (head(hver) is None))), "h-verify"),
        xa_air_opt_st_check((
            al_bool((not (fn_hf is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_hf, "h.check"), 0))
        ), "h-check-elided"),
        xa_air_opt_st_check((al_bool((not (fn_hf is None))) and al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn_hf)), 3))), "h-dead-blk-pruned"),
        xa_air_opt_st_check((xa_air_v_has_fact_p(xa_air_inst_facts(fx_inst), "fix") if (not (fx_inst is None)) else None), "h-fact-fix"),
        xa_air_opt_st_check((
            xa_air_opt_list_has_eq_p(xa_air_inst_facts(cons_inst), ["kind", "pair"])
            if (not (cons_inst is None))
            else None
        ), "h-fact-pair"),
        xa_air_opt_st_check((
            xa_air_opt_list_has_eq_p(xa_air_inst_facts(vec_inst), ["kind", "vec"])
            if (not (vec_inst is None))
            else None
        ), "h-fact-vec"),
        xa_air_opt_st_check((
            al_bool((not (fn_hn is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_hn, "h.check"), 1))
        ), "h-no-hoist-refine"),
        xa_air_opt_st_check((xa_air_opt_st_has_const_i_p(fn_hc, -1152921504606846976) if (not (fn_hc is None)) else None), "h-fx-wrap-fold"),
        xa_air_opt_st_check((
            al_bool((not (fn_hc is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_hc, "h.add"), 1))
        ), "h-bigint-kept"),
        xa_air_opt_st_check((al_bool((not (fn_hc is None))) and al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn_hc)), 2))), "h-br-folded"),
        xa_air_opt_st_check((al_bool((not (fn_hk is None))) and al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn_hk)), 3))), "h-catch-kept"),
        xa_air_opt_st_check((
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_cl, "h.check"), 2))
                if al_truthy(cl_hnd_chk_kept)
                else None
            )
            if (not (fn_cl is None))
            else None
        ), "h-catch-no-leak"),
        xa_air_opt_st_check((
            (
                (
                    (
                        (
                            xa_air_opt_h_facts_disjoint_p(refined_flist, "raw-i64-struct")
                            if al_truthy(xa_air_opt_h_facts_satisfy_p(refined_flist, "raw-f64-struct"))
                            else None
                        )
                        if al_truthy(xa_air_opt_h_facts_satisfy_p([["kind", "raw-f64-struct"]], "vec"))
                        else None
                    )
                    if (xa_air_opt_h_facts_disjoint_p([["kind", "vec"]], "raw-f64-struct") is None)
                    else None
                )
                if al_num_eq(xa_air_opt_st_count_op(fn_vs, "h.is"), 1)
                else None
            )
            if (not (fn_vs is None))
            else None
        ), "h-vec-subkind-sym"),
        xa_air_opt_st_check((
            (
                (
                    xa_air_opt_st_all_heq_true_p(eq_insts, 0, al_len(eq_insts))
                    if al_num_eq(xa_air_opt_st_count_op(fn_eq, "h.eq"), 2)
                    else None
                )
                if (not (eq_insts is None))
                else None
            )
            if (not (fn_eq is None))
            else None
        ), "h-eq-t-sym-fold")
    ]

# Check AIR-L strength reduction, allocation batching, and select rewrites in suite order.
# local
def xa_air_opt_st_l_strength_checks(lver, fn_ls, fn_lc, fn_lb, fn_lvc, shl_lvc, fn_lms, fn_sum2, fn_lud, fn_cbr, fn_cbk):
    return [
        xa_air_opt_st_check(al_bool((not (head(lver) is None))), "l-verify"),
        xa_air_opt_st_check((
            al_bool((not (fn_ls is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ls, "l.mul"), 0))
        ), "l-sr-mul-to-shl"),
        xa_air_opt_st_check((
            al_bool((not (fn_ls is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ls, "l.shl"), 1))
        ), "l-sr-shl-emitted"),
        xa_air_opt_st_check((
            al_bool((not (fn_ls is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_attr(fn_ls, "l.fix.word", "tag0", True), 1))
        ), "l-tag0-fixword"),
        xa_air_opt_st_check((
            al_bool((not (fn_ls is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ls, "l.val.bits"), 1))
        ), "l-roundtrip-valbits"),
        xa_air_opt_st_check((
            al_bool((not (fn_ls is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ls, "l.fix.word"), 1))
        ), "l-roundtrip-fixword"),
        xa_air_opt_st_check((al_bool((not (fn_ls is None))) and al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn_ls)), 1))), "l-jump-thread-prune"),
        xa_air_opt_st_check((al_bool((not (fn_ls is None))) and al_bool(al_num_eq((xa_air_fn_effects(fn_ls) & 32), 0))), "l-fix-effects"),
        xa_air_opt_st_check((
            al_bool((not (fn_lc is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_attr(fn_lc, "l.alloc", "alloc-batch-total", 48), 1))
        ), "l-coalesce-leader"),
        xa_air_opt_st_check((
            al_bool((not (fn_lc is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_attr(fn_lc, "l.alloc", "alloc-batch-member", True), 1))
        ), "l-coalesce-member"),
        xa_air_opt_st_check((
            al_bool((not (fn_lb is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_attr(fn_lb, "l.alloc", "alloc-batch-member", True), 0))
        ), "l-coalesce-barrier"),
        xa_air_opt_st_check((
            al_bool((not (fn_lvc is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lvc, "l.val.bits"), 0)) and
                (
                    al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lvc, "l.mul"), 0)) and
                    al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lvc, "l.add"), 0))
                )
            )
        ), "l-valbits-const-fold"),
        xa_air_opt_st_check((
            al_bool((not (shl_lvc is None))) and
            al_equal(nth(1, xa_air_inst_args(shl_lvc)), [sym("imm-i"), 6])
        ), "l-valbits-const-shl6"),
        xa_air_opt_st_check((
            al_bool((not (fn_lms is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lms, "l.and"), 1)) and
                (
                    al_equal(nth(1, xa_air_inst_args(xa_air_opt_st_find_inst(fn_lms, "l.shr"))), [sym("var"), "n"]) and
                    al_equal(nth(1, xa_air_inst_args(xa_air_opt_st_find_inst(fn_lms, "l.sar"))), [sym("var"), "n"])
                )
            )
        ), "l-bypass-mod64-shift-count-only"),
        xa_air_opt_st_check((al_bool((not (fn_lvc is None))) and al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn_lvc)), 1))), "l-valbits-nil-prune"),
        xa_air_opt_st_check((
            al_bool((not (fn_sum2 is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_sum2, "l.val.bits"), 2))
        ), "e2e-sum2-const-valbits"),
        xa_air_opt_st_check((
            al_bool((not (fn_lud is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lud, "l.udiv"), 2)) and
                (
                    al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lud, "l.urem"), 0)) and
                    (
                        al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lud, "l.umulh"), 2)) and
                        al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lud, "l.and"), 1))
                    )
                )
            )
        ), "l-udivrem-sr"),
        xa_air_opt_st_check((
            al_bool((not (fn_cbr is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_cbr, "l.select"), 0)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_cbr, "l.val.bits"), 0))
            )
        ), "l-cbr-select-elim"),
        xa_air_opt_st_check((
            al_bool((not (fn_cbk is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_cbk, "l.select"), 1))
        ), "l-cbr-keep-multi-use")
    ]

# Check which AIR-H calls inline and which checks survive propagation in suite order.
# local
def xa_air_opt_st_h_inline_checks(fn_inlc, fn_inlrj, fn_fxshr, fn_inls, fn_inlio, fn_cap_rej, fn_rtf, fn_tcc, fn_tcs):
    return [
        xa_air_opt_st_check(xa_air_opt_st_call_specialization_p(), "h-known-call-specialization"),
        xa_air_opt_st_check((
            al_bool((not (fn_tcc is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_callee(fn_tcc, "h_tc_fast"), 0))
        ), "h-inline-cold-tailcall-helper"),
        xa_air_opt_st_check((
            al_bool((not (fn_tcs is None))) and
            al_bool((xa_air_opt_st_count_callee(fn_tcs, "h_tc_self") >= 1))
        ), "h-inline-no-self-tailcall"),
        xa_air_opt_st_check((
            al_bool((not (fn_inlc is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_inlc, "call"), 1)) and
                (
                    al_bool((al_len(xa_air_fn_blocks(fn_inlc)) >= 5)) and
                    al_bool(al_num_eq(xa_air_opt_st_count_op(fn_inlc, "h.fx.add"), 1))
                )
            )
        ), "h-inline-leaf-multiblk"),
        xa_air_opt_st_check((
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_inlrj, "call"), 1)) and
                al_equal(xa_air_v_op_arg1(head(xa_air_inst_args(xa_air_opt_st_find_inst(fn_inlrj, "call")))), "h_inl_loop")
            )
            if al_truthy(fn_inlrj)
            else None
        ), "h-inline-reject-loop-accept-mv"),
        xa_air_opt_st_check((
            al_bool((not (fn_fxshr is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_fxshr, "h.check"), 1))
        ), "h-fxshr-add-fix"),
        xa_air_opt_st_check((
            al_bool((not (fn_inls is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_inls, "call"), 1))
        ), "h-inline-no-self"),
        xa_air_opt_st_check((
            al_bool((not (fn_inlio is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_inlio, "call"), 0))
        ), "h-inline-caps-ok"),
        xa_air_opt_st_check((
            al_bool((not (fn_cap_rej is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_cap_rej, "call"), 1))
        ), "h-inline-caps-reject"),
        xa_air_opt_st_check((
            al_bool((not (fn_rtf is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_rtf, "h.check"), 0))
        ), "h-rt-proven-facts")
    ]

# Check AIR-L numeric and tagged-value rewrites in suite order.
# local
def xa_air_opt_st_l_numeric_checks(fn_ltg, fn_lff, fn_lfb, fn_lss, fn_lsd, fn_las, fn_ltc):
    return [
        xa_air_opt_st_check((
            al_bool((not (fn_ltg is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ltg, "l.and"), 0)) and
                al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn_ltg)), 1))
            )
        ), "l-tag-valbits-and7"),
        xa_air_opt_st_check((
            al_bool((not (fn_lff is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lff, "l.load"), 0))
        ), "l-f64-box-fwd"),
        xa_air_opt_st_check((
            al_bool((not (fn_lfb is None))) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lfb, "l.load"), 1))
        ), "l-f64-box-barrier"),
        xa_air_opt_st_check((
            al_bool((not (fn_lss is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lss, "l.sar"), 1)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lss, "l.shl"), 1))
            )
        ), "l-sar-shl-61"),
        xa_air_opt_st_check((
            al_bool((not (fn_lsd is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lsd, "l.sdiv"), 0)) and
                (
                    al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lsd, "l.srem"), 0)) and
                    (
                        al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lsd, "l.mulh"), 3)) and
                        al_bool(al_num_eq(xa_air_opt_st_count_op(fn_lsd, "l.and"), 0))
                    )
                )
            )
        ), "l-sdivrem-sr-tag0"),
        xa_air_opt_st_check((
            al_bool((not (fn_las is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_las, "l.add"), 3)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_las, "l.sub"), 1))
            )
        ), "l-add-sub-reassoc"),
        xa_air_opt_st_check((
            al_bool((not (fn_ltc is None))) and
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ltc, "l.val.bits"), 1)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ltc, "l.and"), 1))
            )
        ), "l-tag-cse-at-join")
    ]

# Check value numbering, edge facts, and jump threading across both IR levels in suite order.
# local
def xa_air_opt_st_edge_checks(fn_gvh, fn_gvf, fn_gvg, fn_gvs, fn_gva, fn_gvi, fn_jtj, fn_jtloop, fn_ccc, fn_eqf, fn_gvv, fn_jtl, fn_crt):
    return [
        xa_air_opt_st_check((al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gvh, "h.car"), 1)) if al_truthy(fn_gvh) else None), "h-gvn-diamond"),
        xa_air_opt_st_check((
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gvf, "h.is"), 1)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gvf, "h.eq"), 1))
            )
            if al_truthy(fn_gvf)
            else None
        ), "h-gvn-false-edge"),
        xa_air_opt_st_check((
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gvg, "l.ult"), 1)) and
                al_bool((xa_air_fn_blkidx(fn_gvg).get("wrong") is None))
            )
            if al_truthy(fn_gvg)
            else None
        ), "l-gvn-both-bounds-edges"),
        xa_air_opt_st_check((al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gvs, "l.load"), 2)) if al_truthy(fn_gvs) else None), "l-gvn-mutable-load"),
        xa_air_opt_st_check((
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gva, "l.val.bits"), 2))
            if al_truthy(fn_gva)
            else None
        ), "l-gvn-safepoint-arm"),
        xa_air_opt_st_check((
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gvi, "l.load.imm"), 1))
            if al_truthy(fn_gvi)
            else None
        ), "l-gvn-immutable-load"),
        xa_air_opt_st_check((
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn_jtj, "h.null?"), 1))
            if al_truthy(xa_air_opt_st_false_edge_bypassed_p(fn_jtj, "entry", "notp", "empty"))
            else None
        ), "h-jt-decided-nil-edge"),
        xa_air_opt_st_check((
            al_equal(xa_air_opt_st_jump_target(fn_jtloop, "body"), "head")
            if al_truthy(fn_jtloop)
            else None
        ), "h-jt-unannotated-loop"),
        xa_air_opt_st_check((
            al_bool(al_num_eq(xa_air_opt_st_count_attr(fn_ccc, "h.car", "k0", "pair"), 1))
            if al_truthy(fn_ccc)
            else None
        ), "h-cdr-non-nil-pair-src"),
        xa_air_opt_st_check((
            al_bool(al_num_eq(xa_air_opt_st_count_attr(fn_eqf, "h.car", "k0", "pair"), 1))
            if al_truthy(fn_eqf)
            else None
        ), "h-eq-edge-shares-facts"),
        xa_air_opt_st_check((al_bool(al_num_eq(xa_air_opt_st_count_op(fn_gvv, "l.load"), 1)) if al_truthy(fn_gvv) else None), "l-gvn-val-base-load"),
        xa_air_opt_st_check((
            (
                al_bool((xa_air_fn_blkidx(fn_jtl).get("j") is None)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_jtl, "l.eq"), 2))
            )
            if al_truthy(fn_jtl)
            else None
        ), "l-jt-paramless-join"),
        xa_air_opt_st_check((al_bool(al_num_eq(xa_air_opt_st_count_op(fn_crt, "h.cdr"), 1)) if al_truthy(fn_crt) else None), "h-caret-ssa-names"),
        xa_air_opt_st_check(xa_air_opt_st_jt_bigint_p(), "jt-bigint-words"),
        xa_air_opt_st_check(xa_air_opt_st_jt_fix_word_p(), "jt-fix-word-masks"),
        xa_air_opt_st_check(xa_air_opt_st_jt_narrow_p(), "jt-narrow-int-no-fold"),
        xa_air_opt_st_check(xa_air_opt_st_jt_wide_join_p(), "jt-wide-join-region-walk"),
        xa_air_opt_st_check(xa_air_opt_st_jt_merge_use_p(), "jt-merge-use-not-threaded"),
        xa_air_opt_st_check(xa_air_opt_st_refold_e2e_p(), "h-refold-single-pred-kind"),
        xa_air_opt_st_check(xa_air_opt_st_jt_entry_other_p(), "jt-entry-other-not-threaded"),
        xa_air_opt_st_check(xa_air_opt_st_refold_cascade_p(), "h-refold-cascade-fixpoint"),
        xa_air_opt_st_check(xa_air_opt_st_refold_repeat_p(), "h-refold-repeat-after-cfold"),
        xa_air_opt_st_check(xa_air_opt_st_facts_dead_edge_p(), "h-facts-dead-edge-joins")
    ]

# Check AIR-L block simplification and the diamond fusion safety gates in suite order.
# local
def xa_air_opt_st_cfg_checks(fn_zb, fn_invp, fn_mch, fn_mcs, lenof_ld):
    return [
        xa_air_opt_st_check((
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_zb, "l.zext"), 0)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_zb, "l.eq"), 0))
            )
            if al_truthy(fn_zb)
            else None
        ), "l-zext-b1-cmp"),
        xa_air_opt_st_check((
            al_bool(al_num_eq(xa_list_len(xa_air_blk_params(xa_air_fn_blocks(fn_invp)[1])), 1))
            if al_truthy(fn_invp)
            else None
        ), "l-inv-bparam-elim"),
        xa_air_opt_st_check((al_bool(al_num_eq(al_len(xa_air_fn_blocks(fn_mch)), 1)) if al_truthy(fn_mch) else None), "l-merge-chain-1blk"),
        xa_air_opt_st_check((
            al_bool((not (xa_air_fn_blkidx(fn_mcs).get("cold_dst") is None)))
            if al_truthy(fn_mcs)
            else None
        ), "l-merge-cold-kept"),
        xa_air_opt_st_check((
            xa_air_opt_list_has_eq_p(xa_air_inst_facts(lenof_ld), ["len-of", "x"])
            if al_truthy(lenof_ld)
            else None
        ), "l-sc-lenof-renamed"),
        xa_air_opt_st_check(xa_air_opt_st_long_chain_p(), "l-sc-chain68"),
        xa_air_opt_st_check(xa_air_opt_st_w8_opt_p(), "w8-h-jt-pre-nan-l-fuse-dia"),
        xa_air_opt_st_check(xa_air_opt_st_w8_fd_gates_p(), "w8-l-fuse-dia-safety-gates")
    ]

# Check end-to-end verification and optimizer boundary cases in suite order.
# local
def xa_air_opt_st_e2e_checks(e2e_hv, e2e_lv, eff_results):
    eff_v = head(eff_results)
    fn_eff_unpriv = tail(eff_results)
    return [
        xa_air_opt_st_check(al_bool((not (head(e2e_hv) is None))), "e2e-h-verify"),
        xa_air_opt_st_check(al_bool((not (head(e2e_lv) is None))), "e2e-l-verify"),
        xa_air_opt_st_check((
            al_bool((not (head(eff_v) is None))) and
            (
                al_bool((not (fn_eff_unpriv is None))) and
                al_bool(al_num_eq(xa_air_fn_effects(fn_eff_unpriv), 127))
            )
        ), "l-unpriv-callrt-no-eff-forge"),
        xa_air_opt_st_check((
            lambda er:
                (al_bool((head(er) is None)) and al_bool(al_num_eq(xa_air_opt_rn_count(tail(er)), 0)))
        )(xa_air_opt_blks_rpo_opt([], None, None)), "rpo-empty-blocks"),
        xa_air_opt_st_check(xa_air_opt_st_hcase_kept_p(), "h-l-hcase-targets-kept")
    ]

# Check that known runtime returns lose their guards without misclassifying byte strings or wide integers.
# local
def xa_air_opt_st_ffi_facts_p():
    p = xa_air_parse_str(("(air-module ffi_facts (func f ((p val) (q val) (n val)) -> (val val val val) " + "(attrs (effects read write alloc move hp trap div sync)) (block entry ((p val) (q val) (n val)) " + "(= (a val) (call.rt (sym rt_b_bytes_find_json_special) p q n)) (= (aa val) (h.check (kind fix) a)) " + "(= (b val) (call.rt (sym rt_ffi_read_u8) p q)) (= (bb val) (h.check (kind fix) b)) " + "(= (c val) (call.rt (sym rt_ffi_memcpy) p q n)) (= (cc val) (h.check (kind fix) c)) " + "(= (d val) (call.rt (sym rt_b_bytes_byte) n)) (= (dd val) (h.check (kind string) d)) " + "(ret aa bb cc dd))))"))
    r = (p if al_truthy(xa_air_err_p(p)) else xa_air_opt_h_mod(tail(p)))
    fn = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "f"))
    return (
        (
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn, "h.check"), 0)) and
            (
                al_equal(xa_air_opt_h_rt_proven_fact("rt_b_bytes_byte"), ["kind", "string"]) and
                (
                    al_bool((xa_air_opt_h_rt_proven_fact("rt_ffi_read_i64") is None)) and
                    (
                        al_bool((xa_air_opt_h_rt_proven_fact("rt_ffi_ptr_add") is None)) and
                        (
                            al_bool((xa_air_opt_h_rt_proven_fact("rt_ffi_read_cstr") is None)) and
                            (
                                al_bool((xa_air_opt_h_rt_proven_fact("rt_b_bytes_i64_at") is None)) and
                                al_bool((xa_air_opt_h_rt_proven_fact("rt_b_bytes_u64_at") is None))
                            )
                        )
                    )
                )
            )
        )
        if al_truthy(fn)
        else None
    )

# Test tag-mask and comparison elimination through bitwise operations and dynamic left shifts.
# local
def xa_air_opt_st_ffi_tag0_p():
    p = xa_air_parse_str(("(air-module tag0_bits (func f ((x i64) (y i64)) -> (i64) (block entry ((x i64) (y i64)) " + "(= (a i64) (l.shl x (i 3))) (= (b i64) (l.shl y (i 4))) " + "(= (c i64) (l.or a b)) (= (d i64) (l.xor c b)) " + "(= (e i64) (l.and d y)) (= (f0 i64) (l.mul e x)) (= (g i64) (l.shl f0 y)) " + "(= (mask i64) (l.and g (i 7))) (= (ok b1) (l.eq mask (i 0))) " + "(br ok good bad)) (block good () (ret g)) (block bad () (ret y))))"))
    r = (p if al_truthy(xa_air_err_p(p)) else xa_air_opt_l_mod(tail(p)))
    fn = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "f"))
    return (
        (
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn, "l.and"), 1)) and
            al_bool(al_num_eq(xa_air_opt_st_count_op(fn, "l.eq"), 0))
        )
        if al_truthy(fn)
        else None
    )

# Run the same guard diamond with or without an intervening effect on one arm.
# local
def xa_air_opt_st_ffi_sandbox_p(cmp, arm, loads):
    p = xa_air_parse_str(("(air-module sb_guard " + ("(attrs privileged) " if al_truthy(string_eq_at(arm, 0, "(l.tc.store")) else "") + "(func f ((x i64) (flag b1) (ptr0 ptr)) -> (i64) " + "(attrs (effects read write alloc move hp trap div sync)) (block entry ((x i64) (flag b1) (ptr0 ptr)) " + "(= (sb i64) (l.tc.load (type i64) (sym sandbox))) (= (s b1) (l.eq sb (i 2))) (br s cold fast)) " + "(block fast () (= (p b1) (" + cmp + " x (i 0))) (br p split cold)) " + "(block split () (br flag dirty clean)) (block dirty () " + arm + " (jump join)) " + "(block clean () (jump join)) (block join () " + "(= (p2 b1) (" + cmp + " x (i 0))) (br p2 check cold)) " + "(block check () (= (sb2 i64) (l.tc.load (type i64) (sym sandbox))) " + "(= (s2 b1) (l.eq sb2 (i 2))) (br s2 cold done)) " + "(block cold () (ret (i 0))) (block done () (ret (i 1)))))"))
    r = (p if al_truthy(xa_air_err_p(p)) else xa_air_opt_l_mod(tail(p)))
    fn = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "f"))
    return (
        (
            (
                (
                    head(xa_air_verify_mod_opts(tail(r), True))
                    if (al_num_eq(loads, 2) or al_num_eq(xa_air_opt_st_count_op(fn, cmp), 1))
                    else None
                )
                if al_num_eq(xa_air_opt_st_count_op(fn, "l.eq"), loads)
                else None
            )
            if al_num_eq(xa_air_opt_st_count_op(fn, "l.tc.load"), loads)
            else None
        )
        if al_truthy(fn)
        else None
    )

# A catch handler and a loop header reached after a call both need a fresh sandbox read.
# local
def xa_air_opt_st_ffi_sandbox_abnormal_p():
    p = xa_air_parse_str(("(air-module sb_paths " + "(func catches () -> (i64) (attrs (effects read write alloc move hp trap div sync)) " + "(block entry () (= (s i64) (l.tc.load (type i64) (sym sandbox))) " + "(h.catch.enter (blk handler0)) (call.rt (sym rt_sandbox_tick)) (h.catch.exit) (ret s)) " + "(block handler0 ((err val)) (attrs handler) " + "(= (s2 i64) (l.tc.load (type i64) (sym sandbox))) (ret s2))) " + "(func loops ((again b1)) -> (i64) (attrs (effects read write alloc move hp trap div sync)) " + "(block entry ((again b1)) (= (s i64) (l.tc.load (type i64) (sym sandbox))) " + "(= (c b1) (l.eq s (i 2))) (br c cold loop)) " + "(block loop () (= (s2 i64) (l.tc.load (type i64) (sym sandbox))) " + "(= (d b1) (l.eq s2 (i 2))) (br d cold go)) " + "(block go () (br again back done)) (block back () (call.rt (sym rt_sandbox_tick)) (jump loop)) " + "(block cold () (ret (i 2))) (block done () (ret (i 0)))))"))
    r = (p if al_truthy(xa_air_err_p(p)) else xa_air_opt_l_mod(tail(p)))
    h = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "catches"))
    l = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "loops"))
    return (
        (
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(h, "l.tc.load"), 2)) and
                al_bool(al_num_eq(xa_air_opt_st_count_op(l, "l.tc.load"), 2))
            )
            if al_truthy(l)
            else None
        )
        if al_truthy(h)
        else None
    )

# Only the canonical one-slot access can share the sandbox key, never an explicit base or another slot/type.
# local
def xa_air_opt_st_ffi_sandbox_key_p():
    return (
        (
            al_bool((xa_air_opt_gvn_sandbox_key(
                [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"], [sym("var"), "p"]],
                None
            ) is None)) and
            (
                al_bool((xa_air_opt_gvn_sandbox_key([[sym("imm-type"), "i32"], [sym("imm-sym"), "sandbox"]], None) is None)) and
                al_bool((xa_air_opt_gvn_sandbox_key([[sym("imm-type"), "i64"], [sym("imm-sym"), "fuel"]], None) is None))
            )
        )
        if al_truthy(xa_air_opt_gvn_sandbox_key([[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]], None))
        else None
    )

# Check full result binding for valid calls and defensive rejection of malformed guard/arity shapes.
# local
def xa_air_opt_st_mv_inline_p(rets, dests, guard, calls):
    p = xa_air_parse_str(("(air-module mv_inline (func callee ((c b1) (a val) (b val) (v val)) -> (" + rets + ") " + "(block entry ((c b1) (a val) (b val) (v val)) (br c lhs rhs)) " + "(block lhs () (ret a b" + ("" if al_equal(rets, "val val") else " v") + ")) " + "(block rhs () (ret b a" + ("" if al_equal(rets, "val val") else " a") + "))) " + "(func caller ((c b1) (a val) (b val) (v val)) -> (val val) " + "(attrs (effects read write alloc move hp trap div sync)) (block entry ((c b1) (a val) (b val) (v val)) " + "(= (" + dests + ") (call (sym callee) c a b v) " + guard + ") (ret r s))))"))
    r = (p if al_truthy(xa_air_err_p(p)) else xa_air_opt_h_mod(tail(p)))
    fn = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "caller"))
    return (
        (
            (True if al_num_eq(calls, 1) else head(xa_air_verify_mod(tail(r))))
            if al_num_eq(xa_air_opt_st_count_op(fn, "call"), calls)
            else None
        )
        if al_truthy(fn)
        else None
    )

# Verify AIR-H inliner refuses to inline an `!ffi` callee into a pure (`caps == 0`) caller, while inlining it
# into an `!ffi` caller (cap-subset soundness + real `(cap ffi)` call.rt acceptance).
# local
def xa_air_opt_st_ffi_cap_isolated_p():
    src = ("(air-module t (attrs)\n" + "  (func f_leaf ((p val) (lo val) (hi val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div) (caps ffi))\n" + "    (block entry ((p val) (lo val) (hi val))\n" + "      (= (r val) (call.rt (sym rt_ffi_find_json_special) p lo hi) (cap ffi))\n" + "      (ret r)))\n" + "  (func pure_caller ((p val) (lo val) (hi val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((p val) (lo val) (hi val))\n" + "      (= (r val) (call (sym f_leaf) p lo hi))\n" + "      (ret r)))\n" + "  (func ffi_caller ((p val) (lo val) (hi val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div) (caps ffi))\n" + "    (block entry ((p val) (lo val) (hi val))\n" + "      (= (r val) (call (sym f_leaf) p lo hi))\n" + "      (ret r))))\n")
    p = xa_air_parse_str(src)
    m = (None if al_truthy(xa_air_err_p(p)) else xa_air_opt_h_inline_mod(tail(p)))
    fp = (None if (m is None) else xa_air_opt_st_find_fn(m, "pure_caller"))
    ff = (None if (m is None) else xa_air_opt_st_find_fn(m, "ffi_caller"))
    return (
        (
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fp, "call"), 1)) and
                (
                    al_bool(al_num_eq(xa_air_opt_st_count_op(ff, "call"), 0)) and
                    al_bool(al_num_eq(xa_air_opt_st_count_op(ff, "call.rt"), 1))
                )
            )
            if al_truthy(ff)
            else None
        )
        if al_truthy(fp)
        else None
    )

# Backtrace-frame regression: `xa-air-opt-h-inline-mod` (the default, JIT, AArch64 and ACR pipelines) keeps a callee
# whose non-tail direct call keeps its frame live (`kf_wrap` stays called, so `kf_wrap` shows in backtraces raised
# under `kf_slow`), still splices a tailcall-only fast path (`kf_tc`), while the x86-64 `-O2` M4b path inlines both.
# local
def xa_air_opt_st_keep_frames_p():
    src = ("(air-module kf " + "(func kf_slow ((x val)) -> (val) (attrs noinline) (block entry ((x val)) (ret x))) " + "(func kf_wrap ((x val)) -> (val) (block entry ((x val)) " + "(= (r val) (call (sym kf_slow) x)) (= (c val) (h.cons x r)) (ret c))) " + "(func kf_tc ((x val)) -> (val) (block entry ((x val)) (= (n b1) (h.null? x)) (br n fast cold)) " + "(block fast () (ret x)) (block cold () (tailcall (sym kf_slow) x))) " + "(func kf_caller ((x val)) -> (val val) (attrs (effects read write alloc move hp trap div)) " + "(block entry ((x val)) (= (a val) (call (sym kf_wrap) x)) (= (b val) (call (sym kf_tc) x)) (ret a b))))")
    p = xa_air_parse_str(src)
    m1 = (None if al_truthy(xa_air_err_p(p)) else xa_air_opt_h_inline_mod(tail(p)))
    f1 = (None if (m1 is None) else xa_air_opt_st_find_fn(m1, "kf_caller"))
    fs2 = (
        None
        if al_truthy(xa_air_err_p(p))
        else xa_air_opt_h_inline_m4b_fns(
            xa_air_mod_funcs(tail(p)),
            xa_air_opt_h_inline_build_data_kinds(xa_air_mod_data(tail(p)), {})
        )
    )
    f2 = xa_air_opt_st_find_fn_loop(fs2, "kf_caller")
    return (
        (
            (
                al_bool(al_num_eq(xa_air_opt_st_count_callee(f1, "kf_wrap"), 1)) and
                (
                    al_bool(al_num_eq(xa_air_opt_st_count_callee(f1, "kf_tc"), 0)) and
                    (
                        al_bool(al_num_eq(xa_air_opt_st_count_callee(f2, "kf_wrap"), 0)) and
                        al_bool(al_num_eq(xa_air_opt_st_count_callee(f2, "kf_tc"), 0))
                    )
                )
            )
            if al_truthy(f2)
            else None
        )
        if al_truthy(f1)
        else None
    )

# W8A regression: `xa-air-opt-h-fn-slot-fix-build` proves every slot fix for a mv helper whose only `ret`
# returns fixnum-fitting `imm-i` operands (soundness positive); a mixed-ret helper where one slot returns
# `nil` leaves that slot unproven (soundness negative).
# local
def xa_air_opt_st_w8a_fn_fix_map_p():
    src = ("(air-module w8a_fix " + "(func mv_fix ((x i64)) -> (val val) " + "(block entry ((x i64)) (ret (i 1) (i 2)))) " + "(func mv_mix ((x i64)) -> (val val) " + "(block entry ((x i64)) (= (c b1) (l.eq x (i 0))) (br c t0 f0)) " + "(block t0 () (ret (i 3) (i 4))) " + "(block f0 () (ret (i 5) nil))))")
    p = xa_air_parse_str(src)
    mod = (None if al_truthy(xa_air_err_p(p)) else tail(p))
    funcs = (None if (mod is None) else xa_air_mod_funcs(mod))
    fm = ({} if (funcs is None) else xa_air_opt_h_fn_slot_fix_build(funcs))
    fix_bs = fm.get("mv_fix")
    mix_bs = fm.get("mv_mix")
    csrc = ("(air-module w8a_chain " + "(func f0 ((x i64)) -> (val val) (block e ((x i64)) (= (c b1) (l.eq x (i 0))) (br c t0 f0b)) (block t0 () (ret (i 1) (i 2))) (block f0b () (tailcall (sym f1) x))) " + "(func f1 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f2) x))) " + "(func f2 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f3) x))) " + "(func f3 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f4) x))) " + "(func f4 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f5) x))) " + "(func f5 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f6) x))) " + "(func f6 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f7) x))) " + "(func f7 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f8) x))) " + "(func f8 ((x i64)) -> (val val) (block e ((x i64)) (tailcall (sym f9) x))) " + "(func f9 ((x i64)) -> (val val) (block e ((x i64)) (ret (i 1) nil))))")
    cp = xa_air_parse_str(csrc)
    cfm = (
        None
        if al_truthy(xa_air_err_p(cp))
        else xa_air_opt_h_fn_slot_fix_build(xa_air_mod_funcs(tail(cp)))
    )
    f0_bs = ([True, True] if (cfm is None) else cfm.get("f0"))
    return (
        al_bool((not (fix_bs is None))) and
        (
            al_bool((not (mix_bs is None))) and
            (
                al_equal(fix_bs, [True, True]) and
                (
                    al_equal(mix_bs, [True, None]) and
                    (al_bool((f0_bs is None)) or al_bool((not al_truthy(nth(1, f0_bs)))))
                )
            )
        )
    )

# W8A regression: `xa-air-opt-l-sbpos-init-fix-v-params` seeds entry fix-v from (facts fix) params.
# local
def xa_air_opt_st_w8a_init_fix_v_p():
    m = xa_air_opt_l_sbpos_init_fix_v_params(
        [["p", sym("i64"), ["fix"]], ["q", sym("i64")], ["r", sym("val"), ["kind", "vec"]]],
        {}
    )
    return (al_bool(al_num_eq(al_len(m), 1)) and al_bool(("p" in m)))

# W8A regression: new FFI builtins (`rt_ffi_scan_copy_json_str`, `rt_ffi_parse_i64_to`,
# `rt_ffi_parse_f64_to`) propagate nz facts on their pointer slots (slots 0 and 3).
# local
def xa_air_opt_st_w8a_rt_nz_args_p():
    args = [
        [sym("imm-sym"), "rt_ffi_scan_copy_json_str"],
        [sym("var"), "p"],
        [sym("var"), "i"],
        [sym("var"), "n"],
        [sym("var"), "dst"],
        [sym("var"), "cap"],
        [sym("var"), "pos"]
    ]
    m = xa_air_opt_l_sbpos_rt_nz_args("rt_ffi_scan_copy_json_str", args, {}, {})
    args2 = [
        [sym("imm-sym"), "rt_ffi_parse_i64_to"],
        [sym("var"), "src"],
        [sym("var"), "i"],
        [sym("var"), "n"],
        [sym("var"), "out"],
        [sym("var"), "neg"]
    ]
    m2 = xa_air_opt_l_sbpos_rt_nz_args("rt_ffi_parse_i64_to", args2, {}, {})
    args3 = [
        [sym("imm-sym"), "rt_ffi_parse_f64_to"],
        [sym("var"), "src"],
        [sym("var"), "i"],
        [sym("var"), "n"],
        [sym("var"), "out"],
        [sym("var"), "neg"]
    ]
    m3 = xa_air_opt_l_sbpos_rt_nz_args("rt_ffi_parse_f64_to", args3, {}, {})
    return (
        al_bool(("p" in m)) and
        (
            al_bool(("dst" in m)) and
            (
                al_bool(al_num_eq(al_len(m), 2)) and
                (
                    al_bool(("src" in m2)) and
                    (
                        al_bool(("out" in m2)) and
                        (
                            al_bool(al_num_eq(al_len(m2), 2)) and
                            (al_bool(("src" in m3)) and (al_bool(("out" in m3)) and al_bool(al_num_eq(al_len(m3), 2))))
                        )
                    )
                )
            )
        )
    )

# W8A regression: the `l.gt > 0` guard on a `(p i64)` param with `(facts fix)` folds to a b1 constant after
# a gated FFI runtime call, because init-fix-v is now seeded from parameter facts.
# local
def xa_air_opt_st_w8a_sbpos_param_fold_p():
    src = ("(air-module w8a_fold " + "(func f ((p i64 fix) (lo i64) (hi i64)) -> (i64) " + "(attrs (effects read write alloc move hp trap div sync) (caps ffi)) " + "(block entry ((p i64 fix) (lo i64) (hi i64)) " + "(= (sb i64) (l.tc.load (type i64) (sym sandbox))) " + "(= (s b1) (l.eq sb (i 2))) (br s cold fast)) " + "(block fast () (= (r0 val) (call.rt (sym rt_ffi_skip_json_ws) p lo hi) (cap ffi)) " + "(= (pb i64) (l.val.bits p)) (= (gt b1) (l.gt pb (i 0))) (br gt use cold)) " + "(block use () (ret (i 1))) (block cold () (ret (i 0)))))")
    p = xa_air_parse_str(src)
    r = (p if al_truthy(xa_air_err_p(p)) else xa_air_opt_l_mod(tail(p)))
    fn = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "f"))
    return (
        (
            head(xa_air_verify_mod_opts(tail(r), True))
            if al_num_eq(xa_air_opt_st_count_op(fn, "l.gt"), 0)
            else None
        )
        if al_truthy(fn)
        else None
    )

# W9A: `l.store` + gated `call.rt` preserves both `sb-not2` and `nz`, folding second guards.
# local
def xa_air_opt_st_w9a_store_preserves_sb_p():
    return xa_air_opt_st_ffi_sandbox_p("l.gt", "(l.store (type i64) ptr0 (i 0) x) (= (q val) (call.rt (sym rt_ffi_write_i64) x x x))", 1)

# W9A negative: `l.tc.store` STILL kills `sb-not2` (delegates to existing ffi-guard-tc-store-diamond).
# local
def xa_air_opt_st_w9a_tc_store_kills_sb_p():
    return xa_air_opt_st_ffi_sandbox_p("l.gt", "(l.tc.store (type i64) (sym sandbox) x)", 2)

# W9A: `rt_ffi_write_i64` with non-zero offset unconditionally marks `p1` as `nz`.
# local
def xa_air_opt_st_w9a_nz_unconditional_p():
    args = [[sym("imm-sym"), "rt_ffi_write_i64"], [sym("var"), "p"], [sym("var"), "off"], [sym("var"), "v"]]
    m = xa_air_opt_l_sbpos_rt_nz_args("rt_ffi_write_i64", args, {}, {})
    args2 = [[sym("imm-sym"), "rt_ffi_ptr_add"], [sym("var"), "q"], [sym("var"), "d"]]
    m2 = xa_air_opt_l_sbpos_rt_nz_args("rt_ffi_ptr_add", args2, {}, {})
    return (
        al_bool(("p" in m)) and
        (
            al_bool(al_num_eq(al_len(m), 1)) and
            (al_bool(("q" in m2)) and al_bool(al_num_eq(al_len(m2), 1)))
        )
    )

# W9A positive: `(facts fix)` param and `rt_ffi_scan_copy_json_str` return fold `(l.eq (l.and (l.val.bits v) 7) 0)` to true.
# local
def xa_air_opt_st_w9a_fix_tag_fold_p():
    src = "(air-module w9a_fixtag (func f ((p i64 fix)) -> (i64) (attrs (effects read trap)) (block entry ((p i64 fix)) (= (vb i64) (l.val.bits p)) (= (a7 i64) (l.and vb (i 7))) (= (tg b1) (l.eq a7 (i 0))) (br tg ok cold)) (block ok () (ret (i 1))) (block cold () (ret (i 0)))) (func g ((a val) (b val) (c val) (d val) (e val) (h val)) -> (i64) (attrs (effects read write trap)) (block entry ((a val) (b val) (c val) (d val) (e val) (h val)) (= (rv val) (call.rt (sym rt_ffi_scan_copy_json_str) a b c d e h)) (jump (join rv))) (block join ((jv val fix)) (= (rb i64) (l.val.bits jv)) (= (a7 i64) (l.and rb (i 7))) (= (tg b1) (l.eq a7 (i 0))) (br tg ok cold)) (block ok () (ret (i 1))) (block cold () (ret (i 0)))))"
    p = xa_air_parse_str(src)
    r = (p if al_truthy(xa_air_err_p(p)) else xa_air_opt_l_mod(tail(p)))
    fn = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "f"))
    gn = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "g"))
    return (
        (
            (
                (
                    head(xa_air_verify_mod_opts(tail(r), True))
                    if al_num_eq(xa_air_opt_st_count_op(gn, "l.and"), 0)
                    else None
                )
                if al_num_eq(xa_air_opt_st_count_op(fn, "l.and"), 0)
                else None
            )
            if al_truthy(gn)
            else None
        )
        if al_truthy(fn)
        else None
    )

# W9A: `(l.ne (l.and (l.val.bits v) 7) 0)` folds to false when v is known fix.
# local
def xa_air_opt_st_w9a_nfix_tag_fold_p():
    src = "(air-module w9a_nfix (func f ((p i64 fix)) -> (i64) (attrs (effects read trap)) (block entry ((p i64 fix)) (= (pb i64) (l.val.bits p)) (= (a7 i64) (l.and pb (i 7))) (= (tg b1) (l.ne a7 (i 0))) (br tg cold done)) (block done () (ret (i 1))) (block cold () (ret (i 0)))))"
    p = xa_air_parse_str(src)
    r = (p if al_truthy(xa_air_err_p(p)) else xa_air_opt_l_mod(tail(p)))
    fn = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "f"))
    return (
        (
            head(xa_air_verify_mod_opts(tail(r), True))
            if al_num_eq(xa_air_opt_st_count_op(fn, "l.ne"), 0)
            else None
        )
        if al_truthy(fn)
        else None
    )

# W9A negative: an unknown `val` param does NOT fold fixnum tag checks.
# local
def xa_air_opt_st_w9a_unknown_no_fold_p():
    src = "(air-module w9a_unk (func f ((v val)) -> (i64) (attrs (effects read trap)) (block entry ((v val)) (= (vb i64) (l.val.bits v)) (= (a7 i64) (l.and vb (i 7))) (= (tg b1) (l.eq a7 (i 0))) (br tg done cold)) (block done () (ret (i 1))) (block cold () (ret (i 0)))))"
    p = xa_air_parse_str(src)
    r = (p if al_truthy(xa_air_err_p(p)) else xa_air_opt_l_mod(tail(p)))
    fn = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "f"))
    return (
        (
            head(xa_air_verify_mod_opts(tail(r), True))
            if al_num_eq(xa_air_opt_st_count_op(fn, "l.eq"), 1)
            else None
        )
        if al_truthy(fn)
        else None
    )

# W10B positive: diamond join where one arm refines an unknown `val` via a fixnum branch guard and the other
# passes a fixnum constant folds the join param's redundant fixnum tag check to true.
# local
def xa_air_opt_st_w10b_join_diamond_p():
    src = ("(air-module w10b_dia (func f ((x val)) -> (i64) (attrs (effects read trap)) " + "(block entry ((x val)) (= (xb i64) (l.val.bits x)) (= (xa i64) (l.and xb (i 7))) " + "(= (isx b1) (l.eq xa (i 0))) (br isx (join x) armf)) " + "(block armf () (= (c0 val) (h.const (i 42))) (jump (join c0))) " + "(block join ((p val)) (= (pb i64) (l.val.bits p)) (= (pa i64) (l.and pb (i 7))) " + "(= (tg b1) (l.eq pa (i 0))) (br tg ok cold)) " + "(block ok () (ret (i 1))) (block cold () (ret (i 0)))))")
    p = xa_air_parse_str(src)
    r = (p if al_truthy(xa_air_err_p(p)) else xa_air_opt_l_mod(tail(p)))
    fn = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "f"))
    return (
        (
            head(xa_air_verify_mod_opts(tail(r), True))
            if al_num_eq(xa_air_opt_st_count_op(fn, "l.eq"), 1)
            else None
        )
        if al_truthy(fn)
        else None
    )

# W10B positive: loop header whose preheader passes a fixnum and whose backedges pass self-param or l.fix.word
# folds the loop param's fixnum tag test to true.
# local
def xa_air_opt_st_w10b_join_loop_p():
    src = ("(air-module w10b_lp (func f ((n i64)) -> (i64) (attrs (effects read trap)) " + "(block entry ((n i64)) (= (z val) (l.fix.word (i 0))) (jump (hdr n z))) " + "(block hdr ((k i64) (p val)) (= (pb i64) (l.val.bits p)) (= (pa i64) (l.and pb (i 7))) " + "(= (tg b1) (l.eq pa (i 0))) (br tg body cold)) " + "(block body () (= (d b1) (l.le k (i 0))) (br d done step)) " + "(block step () (= (k1 i64) (l.sub k (i 1))) (= (e b1) (l.eq k1 (i 1))) " + "(= (p1 val) (l.fix.word (i 8))) (br e (hdr k1 p) (hdr k1 p1))) " + "(block done () (ret (i 1))) (block cold () (ret (i 0)))))")
    p = xa_air_parse_str(src)
    r = (p if al_truthy(xa_air_err_p(p)) else xa_air_opt_l_mod(tail(p)))
    fn = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "f"))
    return (
        (
            head(xa_air_verify_mod_opts(tail(r), True))
            if al_num_eq(xa_air_opt_st_count_op(fn, "l.and"), 0)
            else None
        )
        if al_truthy(fn)
        else None
    )

# W10B negative: a loop header with a fixnum preheader but an unproven backedge MUST keep its fixnum tag check
# (verifying stale loop-header facts from sweep 1 are cleared on non-fix backedges).
# local
def xa_air_opt_st_w10b_bad_backedge_p():
    src = ("(air-module w10b_neg1 (func f ((n i64) (u val)) -> (i64) (attrs (effects read trap)) " + "(block entry ((n i64) (u val)) (= (z val) (l.fix.word (i 0))) (jump (hdr n z))) " + "(block hdr ((k i64) (p val)) (= (pb i64) (l.val.bits p)) (= (pa i64) (l.and pb (i 7))) " + "(= (tg b1) (l.eq pa (i 0))) (br tg body cold)) " + "(block body () (= (d b1) (l.le k (i 0))) (br d done step)) " + "(block step () (= (k1 i64) (l.sub k (i 1))) (jump (hdr k1 u))) " + "(block done () (ret (i 1))) (block cold () (ret (i 0)))))")
    p = xa_air_parse_str(src)
    r = (p if al_truthy(xa_air_err_p(p)) else xa_air_opt_l_mod(tail(p)))
    fn = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "f"))
    return (
        (
            head(xa_air_verify_mod_opts(tail(r), True))
            if al_num_eq(xa_air_opt_st_count_op(fn, "l.eq"), 1)
            else None
        )
        if al_truthy(fn)
        else None
    )

# W10B negative: a loop header with swapped params (p1, p0) from (fix, unknown) MUST keep its fixnum tag check.
# local
def xa_air_opt_st_w10b_swap_params_p():
    src = ("(air-module w10b_neg2 (func f ((n i64) (u val)) -> (i64) (attrs (effects read trap)) " + "(block entry ((n i64) (u val)) (= (z val) (l.fix.word (i 0))) (jump (hdr n z u))) " + "(block hdr ((k i64) (p0 val) (p1 val)) (= (pb i64) (l.val.bits p0)) (= (pa i64) (l.and pb (i 7))) " + "(= (tg b1) (l.eq pa (i 0))) (br tg body cold)) " + "(block body () (= (d b1) (l.le k (i 0))) (br d done step)) " + "(block step () (= (k1 i64) (l.sub k (i 1))) (jump (hdr k1 p1 p0))) " + "(block done () (ret (i 1))) (block cold () (ret (i 0)))))")
    p = xa_air_parse_str(src)
    r = (p if al_truthy(xa_air_err_p(p)) else xa_air_opt_l_mod(tail(p)))
    fn = (None if al_truthy(xa_air_err_p(r)) else xa_air_opt_st_find_fn(tail(r), "f"))
    return (
        (
            head(xa_air_verify_mod_opts(tail(r), True))
            if al_num_eq(xa_air_opt_st_count_op(fn, "l.eq"), 1)
            else None
        )
        if al_truthy(fn)
        else None
    )

# Collect optimizer regressions for correctly classified runtime returns, FFI guards, and multi-value calls.
# local
def xa_air_opt_st_ffi_mv_checks():
    return [
        xa_air_opt_st_check(xa_air_opt_st_ffi_facts_p(), "ffi-rt-facts"),
        xa_air_opt_st_check(xa_air_opt_st_ffi_tag0_p(), "ffi-bitwise-tag0"),
        xa_air_opt_st_check(xa_air_opt_st_ffi_sandbox_p("l.gt", "", 1), "ffi-guards-clean-diamond"),
        xa_air_opt_st_check(xa_air_opt_st_ffi_sandbox_p("l.ge", "", 1), "ffi-guards-nonnegative"),
        xa_air_opt_st_check(xa_air_opt_st_ffi_sandbox_p("l.gt", "(call.rt (sym rt_sandbox_tick))", 2), "ffi-guard-call-diamond"),
        xa_air_opt_st_check(xa_air_opt_st_ffi_sandbox_p("l.gt", "(call.rt (sym rt_ffi_find_json_special) x x x)", 2), "ffi-guard-leaf-rt-call-diamond"),
        xa_air_opt_st_check(xa_air_opt_gvn_key_mem_p("l.load:var:0:i64:p"), "gvn-mem-l-load"),
        xa_air_opt_st_check(xa_air_opt_gvn_key_mem_p("l.loadx:var:0:i64:p"), "gvn-mem-l-loadx"),
        xa_air_opt_st_check(xa_air_opt_gvn_key_mem_p("l.tc.load:sandbox"), "gvn-mem-tc-load"),
        xa_air_opt_st_check(al_bool((not al_truthy(xa_air_opt_gvn_key_mem_p("l.gt:i0:wp")))), "gvn-pure-l-gt"),
        xa_air_opt_st_check(al_bool((not al_truthy(xa_air_opt_gvn_key_mem_p("l.and:7:wp")))), "gvn-pure-l-and"),
        xa_air_opt_st_check(al_bool((not al_truthy(xa_air_opt_gvn_key_mem_p("l.load.imm:data:0:val:cst")))), "gvn-pure-l-load-imm"),
        xa_air_opt_st_check(xa_air_opt_st_ffi_cap_isolated_p(), "ffi-inline-cap-isolated"),
        xa_air_opt_st_check(xa_air_opt_st_keep_frames_p(), "h-inline-keep-frames"),
        xa_air_opt_st_check(xa_air_opt_h_inline_leaf_rt_p("rt_ffi_find_json_special"), "h-inline-leaf-rt-ffi"),
        xa_air_opt_st_check(al_bool((not al_truthy(xa_air_opt_h_inline_leaf_rt_p("rt_sandbox_tick")))), "h-inline-leaf-rt-not-tick"),
        xa_air_opt_st_check(al_bool((not al_truthy(xa_air_opt_h_inline_leaf_rt_p("rt_b_char_code_at")))), "h-inline-leaf-rt-not-non-ffi"),
        xa_air_opt_st_check(xa_air_opt_st_ffi_sandbox_p("l.gt", "(l.store (type i64) ptr0 (i 0) x)", 1), "ffi-guard-store-diamond"),
        xa_air_opt_st_check(xa_air_opt_st_ffi_sandbox_p("l.gt", "(l.tc.store (type i64) (sym sandbox) x)", 2), "ffi-guard-tc-store-diamond"),
        xa_air_opt_st_check(xa_air_opt_st_ffi_sandbox_abnormal_p(), "ffi-guard-handler-loop"),
        xa_air_opt_st_check(xa_air_opt_st_ffi_sandbox_key_p(), "ffi-guard-canonical-key"),
        xa_air_opt_st_check(xa_air_opt_st_mv_inline_p("val val", "(r val) (s val)", "", 0), "inline-two-results"),
        xa_air_opt_st_check(xa_air_opt_st_mv_inline_p("val val val", "(r val) (s val) (t0 val)", "", 0), "inline-three-results"),
        xa_air_opt_st_check(xa_air_opt_st_mv_inline_p("val val", "(r val) (s val)", "(attr ret-guard fix)", 1), "inline-ret-guard-kept"),
        xa_air_opt_st_check(xa_air_opt_st_mv_inline_p("val val val", "(r val) (s val)", "", 1), "inline-arity-mismatch"),
        xa_air_opt_st_check(xa_air_opt_st_w8a_fn_fix_map_p(), "w8a-fn-slot-fix-map"),
        xa_air_opt_st_check(xa_air_opt_st_w8a_init_fix_v_p(), "w8a-init-fix-v-params"),
        xa_air_opt_st_check(xa_air_opt_st_w8a_rt_nz_args_p(), "w8a-rt-nz-args-new-ffi"),
        xa_air_opt_st_check(xa_air_opt_st_w8a_sbpos_param_fold_p(), "w8a-sbpos-param-fix-fold"),
        xa_air_opt_st_check(xa_air_opt_st_w9a_store_preserves_sb_p(), "w9a-store-preserves-sb"),
        xa_air_opt_st_check(xa_air_opt_st_w9a_tc_store_kills_sb_p(), "w9a-tc-store-kills-sb"),
        xa_air_opt_st_check(xa_air_opt_st_w9a_nz_unconditional_p(), "w9a-nz-unconditional"),
        xa_air_opt_st_check(xa_air_opt_st_w9a_fix_tag_fold_p(), "w9a-fix-tag-fold"),
        xa_air_opt_st_check(xa_air_opt_st_w9a_nfix_tag_fold_p(), "w9a-nfix-tag-fold"),
        xa_air_opt_st_check(xa_air_opt_st_w9a_unknown_no_fold_p(), "w9a-unknown-no-fold"),
        xa_air_opt_st_check(xa_air_opt_st_w10b_join_diamond_p(), "w10b-join-diamond-fix"),
        xa_air_opt_st_check(xa_air_opt_st_w10b_join_loop_p(), "w10b-join-loop-fix"),
        xa_air_opt_st_check(xa_air_opt_st_w10b_bad_backedge_p(), "w10b-bad-backedge-kept"),
        xa_air_opt_st_check(xa_air_opt_st_w10b_swap_params_p(), "w10b-swap-params-kept"),
        xa_air_opt_st_check(al_bool((xa_air_wproof_selftest() is None)), "w13c-wproof"),
        xa_air_opt_st_check(xa_word_loop_post_selftest(), "word-loop-post-sound")
    ]

# Run the AIR-H, AIR-L, and H-to-L optimizer regressions and report the count or failed labels.
def xa_air_opt_selftest():
    h_src = xa_air_opt_st_h_src()
    hp = xa_air_parse_str(h_src)
    hr = (hp if al_truthy(xa_air_err_p(hp)) else xa_air_opt_h_mod(tail(hp)))
    hmod = (None if al_truthy(xa_air_err_p(hr)) else tail(hr))
    hver = ([None, ["parse/opt error"]] if (hmod is None) else xa_air_verify_mod(hmod))
    fn_hf = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_facts"))
    fn_hn = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_refine_no_hoist"))
    fn_hc = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_cfold_wrap"))
    fn_hk = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_catch_keep"))
    fn_cl = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "catch_leak"))
    fn_vs = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "vec_subkind"))
    fn_eq = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_eq_t_sym"))
    fn_inlc = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_inl_caller"))
    fn_inls = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_inl_self"))
    fn_inlio = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_inl_cap_ok"))
    fn_inlrj = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_inl_rej_multi"))
    fn_tc_caller = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_tc_caller"))
    fn_tc_selfc = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_tc_self_caller"))
    fn_fxshr = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_fxshr_add_fix"))
    fn_rtf = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_rt_facts"))
    cl_hnd_insts = (
        xa_air_blk_insts(xa_air_fn_blocks(fn_cl)[1])
        if ((not (fn_cl is None)) and (al_len(xa_air_fn_blocks(fn_cl)) >= 2))
        else None
    )
    cl_hnd_chk_kept = (
        al_bool((not (cl_hnd_insts is None))) and
        al_bool(al_num_eq(xa_air_opt_st_count_op_insts(cl_hnd_insts, 0, al_len(cl_hnd_insts), "h.check", 0), 1))
    )
    eq_insts = (
        xa_air_blk_insts(xa_air_fn_blocks(fn_eq)[0])
        if ((not (fn_eq is None)) and (al_len(xa_air_fn_blocks(fn_eq)) >= 1))
        else None
    )
    refined_flist = [["kind", "vec"], ["kind", "raw-f64-struct"]]
    fx_inst = (None if (fn_hf is None) else xa_air_opt_st_find_inst(fn_hf, "h.fx.add"))
    cons_inst = (None if (fn_hf is None) else xa_air_opt_st_find_inst(fn_hf, "h.cons"))
    vec_inst = (None if (fn_hf is None) else xa_air_opt_st_find_inst(fn_hf, "h.vec.new"))
    l_src = xa_air_opt_st_l_src()
    lp = xa_air_parse_str(l_src)
    lr = (lp if al_truthy(xa_air_err_p(lp)) else xa_air_opt_l_mod(tail(lp)))
    lmod = (None if al_truthy(xa_air_err_p(lr)) else tail(lr))
    lver = ([None, ["parse/opt error"]] if (lmod is None) else xa_air_verify_mod(lmod))
    fn_ls = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_sr_tag0"))
    fn_lc = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_coalesce_ok"))
    fn_lb = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_coalesce_barrier"))
    fn_lvc = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_valbits_const"))
    fn_lud = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_udivrem_sr"))
    fn_cbr = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_cbr_select"))
    fn_cbk = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_cbr_keep_multi"))
    fn_ltg = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_tag_valbits_and7"))
    fn_lff = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_f64_box_fwd"))
    fn_lfb = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_f64_box_barrier"))
    fn_lss = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_sar_shl_61"))
    fn_lsd = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_sdivrem_sr"))
    fn_lms = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_masked_shifts"))
    fn_las = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_add_sub_reassoc"))
    fn_ltc = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_tag_cse_spred"))
    fn_gvh = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_gvn_diamond"))
    fn_gvf = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_gvn_false"))
    fn_gvg = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_gvn_guard"))
    fn_gvs = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_gvn_store"))
    fn_gva = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_gvn_safepoint"))
    fn_gvi = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_gvn_immutable"))
    fn_jtj = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_jt_join"))
    fn_jtloop = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_jt_loop"))
    fn_crt = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_caret_names"))
    fn_ccc = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_cc_chain"))
    fn_eqf = (None if (hmod is None) else xa_air_opt_st_find_fn(hmod, "h_eq_facts"))
    fn_gvv = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_gvn_valload"))
    fn_jtl = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_jt_noparam"))
    fn_zb = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_zext_cmp"))
    fn_invp = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_inv_bparam"))
    fn_mch = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_merge_chain"))
    fn_mcs = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_merge_cold_split"))
    fn_lenof = (None if (lmod is None) else xa_air_opt_st_find_fn(lmod, "l_sc_lenof_rename"))
    lenof_ld = (None if (fn_lenof is None) else xa_air_opt_st_find_inst(fn_lenof, "l.load"))
    shl_lvc = (None if (fn_lvc is None) else xa_air_opt_st_find_inst(fn_lvc, "l.shl"))
    e2e_src = "(def sum2 ((x fixnum)) (+ (fx+ x 10) 0)) (sum2 32)"
    e2e_h0 = xa_air_lower_str("opt_e2e", e2e_src)
    e2e_h1 = (e2e_h0 if al_truthy(xa_air_err_p(e2e_h0)) else xa_air_opt_h_mod(tail(e2e_h0)))
    e2e_hv = ([None, None] if al_truthy(xa_air_err_p(e2e_h1)) else xa_air_verify_mod(tail(e2e_h1)))
    e2e_l0 = (e2e_h1 if al_truthy(xa_air_err_p(e2e_h1)) else xa_air_h2l_mod(tail(e2e_h1)))
    e2e_l1 = (e2e_l0 if al_truthy(xa_air_err_p(e2e_l0)) else xa_air_opt_l_mod(tail(e2e_l0)))
    e2e_lv = ([None, None] if al_truthy(xa_air_err_p(e2e_l1)) else xa_air_verify_mod(tail(e2e_l1)))
    fn_sum2 = (None if al_truthy(xa_air_err_p(e2e_l1)) else xa_air_opt_st_find_fn(tail(e2e_l1), "sum2"))
    fn_cap_rej = xa_air_opt_st_cap_rej_fn()
    eff_results = xa_air_opt_st_unpriv_eff_results()
    h_checks = xa_air_opt_st_h_checks(hver, fn_hf, fx_inst, cons_inst, vec_inst, fn_hn, fn_hc, fn_hk, fn_cl, cl_hnd_chk_kept, fn_vs, refined_flist, fn_eq, eq_insts)
    l_checks = xa_air_opt_st_l_strength_checks(lver, fn_ls, fn_lc, fn_lb, fn_lvc, shl_lvc, fn_lms, fn_sum2, fn_lud, fn_cbr, fn_cbk)
    inline_checks = xa_air_opt_st_h_inline_checks(fn_inlc, fn_inlrj, fn_fxshr, fn_inls, fn_inlio, fn_cap_rej, fn_rtf, fn_tc_caller, fn_tc_selfc)
    numeric_checks = xa_air_opt_st_l_numeric_checks(fn_ltg, fn_lff, fn_lfb, fn_lss, fn_lsd, fn_las, fn_ltc)
    edge_checks = xa_air_opt_st_edge_checks(fn_gvh, fn_gvf, fn_gvg, fn_gvs, fn_gva, fn_gvi, fn_jtj, fn_jtloop, fn_ccc, fn_eqf, fn_gvv, fn_jtl, fn_crt)
    cfg_checks = xa_air_opt_st_cfg_checks(fn_zb, fn_invp, fn_mch, fn_mcs, lenof_ld)
    e2e_checks = xa_air_opt_st_e2e_checks(e2e_hv, e2e_lv, eff_results)
    checks = append(
        h_checks,
        append(
            l_checks,
            append(
                inline_checks,
                append(
                    numeric_checks,
                    append(edge_checks, append(cfg_checks, append(e2e_checks, xa_air_opt_st_ffi_mv_checks())))
                )
            )
        )
    )
    fails = append(
        xa_air_opt_st_collect_fails(append(checks, append(xa_air_opt_st_loop_rp8c3_checks(), xa_air_opt_st_w6c_checks())), None),
        append(
            xa_air_opt_licm_selftest(),
            append(
                xa_air_opt_kb_selftest(),
                append(
                    xa_air_opt_loop_selftest(),
                    append(
                        xa_air_opt_lv_selftest(),
                        append(xa_air_sroa_selftest(), append(xa_air_ipa_selftest(), xa_air_opt_st_scan_iv_selftest()))
                    )
                )
            )
        )
    )
    if (fails is None):
        return [True, "xa-air-opt-selftest", al_wrap((xa_list_len(checks) + 2))]
    else:
        return [None, "xa-air-opt-selftest", fails]

# Self-test: both AIR-H and AIR-L optimizers preserve h.case arm target blocks and stay verifier-clean.
# local
def xa_air_opt_st_hcase_kept_p():
    src = "(air-module st_hcase (func f ((x val)) -> (val) (attrs (effects trap) (caps)) (block entry ((x val)) (= (r val) (h.case x (foo (b1)) (default (b2)))) (ret r)) (block b1 () (ret x)) (block b2 () (ret x))))"
    pr = xa_air_parse_str(src)
    ho = (pr if al_truthy(xa_air_err_p(pr)) else xa_air_opt_h_mod(tail(pr)))
    hv = ([None, None] if al_truthy(xa_air_err_p(ho)) else xa_air_verify_mod(tail(ho)))
    hfn = (None if al_truthy(xa_air_err_p(ho)) else xa_air_opt_st_find_fn(tail(ho), "f"))
    lo = (pr if al_truthy(xa_air_err_p(pr)) else xa_air_opt_l_mod(tail(pr)))
    lv = ([None, None] if al_truthy(xa_air_err_p(lo)) else xa_air_verify_mod(tail(lo)))
    lfn = (None if al_truthy(xa_air_err_p(lo)) else xa_air_opt_st_find_fn(tail(lo), "f"))
    return (
        (
            (
                (
                    (
                        (xa_air_ipa2_soundness_st_p() if al_num_eq(al_len(xa_air_fn_blocks(lfn)), 3) else None)
                        if (not (lfn is None))
                        else None
                    )
                    if (not (head(lv) is None))
                    else None
                )
                if al_num_eq(al_len(xa_air_fn_blocks(hfn)), 3)
                else None
            )
            if (not (hfn is None))
            else None
        )
        if (not (head(hv) is None))
        else None
    )

# Tests AIR-H fixnum-cmp complement + passthrough threading + first-inst read-only PRE, NaN safety for non-fixnum
# comparisons, and AIR-L consecutive same-condition diamond fusion (all verified by xa-air-verify-mod).
def xa_air_opt_st_w8_opt_p():
    hsrc = ("(air-module w8_h\n" + "  (func jt_pre ((s val ((kind string))) (i0 val (fix)) (n val (fix))) -> (val)\n" + "    (attrs (effects read trap))\n" + "    (block entry ((s val ((kind string))) (i0 val (fix)) (n val (fix)))\n" + "      (= (c1 b1) (h.lt i0 n))\n" + "      (br c1 and_2 els_1))\n" + "    (block and_2 ()\n" + "      (= (v2 val) (h.str.byte s i0))\n" + "      (= (v3 val) (h.const (i 59)))\n" + "      (= (c4 b1) (h.num.eq v2 v3))\n" + "      (br c4 thn_0 els_1))\n" + "    (block thn_0 ()\n" + "      (= (v5 val) (h.const (i 1)))\n" + "      (= (r5 val) (h.fx.add i0 v5))\n" + "      (jump ifj_3 r5))\n" + "    (block els_1 ()\n" + "      (jump ifj_3 i0))\n" + "    (block ifj_3 ((mr val))\n" + "      (= (c7 b1) (h.ge mr n))\n" + "      (br c7 thn_4 els_5))\n" + "    (block thn_4 ()\n" + "      (= (z val) (h.const (i 0)))\n" + "      (ret z))\n" + "    (block els_5 ()\n" + "      (= (v9 val) (h.str.byte s mr))\n" + "      (ret v9)))\n" + "  (func lift_chain ((flag b1) (x val (fix)) (y val (fix)) (n val (fix))) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((flag b1) (x val (fix)) (y val (fix)) (n val (fix)))\n" + "      (br flag e1 p3))\n" + "    (block p3 () (jump b2 y))\n" + "    (block e1 ()\n" + "      (= (c0 b1) (h.lt x n))\n" + "      (br c0 p1 p2))\n" + "    (block p1 () (jump b x))\n" + "    (block p2 () (jump b y))\n" + "    (block b ((mr val))\n" + "      (= (cb b1) (h.ge mr n))\n" + "      (br cb (b2 mr) s))\n" + "    (block s () (ret mr))\n" + "    (block b2 ((k val))\n" + "      (= (c2 b1) (h.lt k n))\n" + "      (br c2 t2 (o2 k)))\n" + "    (block t2 () (ret x))\n" + "    (block o2 ((r val)) (ret r)))\n" + "  (func nan_safe ((a val) (b val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((a val) (b val))\n" + "      (= (c1 b1) (h.lt a b))\n" + "      (br c1 t1 f1))\n" + "    (block t1 ()\n" + "      (= (r1 val) (h.const (i 1)))\n" + "      (ret r1))\n" + "    (block f1 ()\n" + "      (= (c2 b1) (h.ge a b))\n" + "      (br c2 t2 f2))\n" + "    (block t2 ()\n" + "      (= (r2 val) (h.const (i 2)))\n" + "      (ret r2))\n" + "    (block f2 ()\n" + "      (= (r3 val) (h.const (i 3)))\n" + "      (ret r3))))")
    hp = xa_air_parse_str(hsrc)
    ho = (hp if al_truthy(xa_air_err_p(hp)) else xa_air_opt_h_mod_opts(tail(hp), True))
    hv = ([None, None] if al_truthy(xa_air_err_p(ho)) else xa_air_verify_mod(tail(ho)))
    f_pre = (None if al_truthy(xa_air_err_p(ho)) else xa_air_opt_st_find_fn(tail(ho), "jt_pre"))
    f_nan = (None if al_truthy(xa_air_err_p(ho)) else xa_air_opt_st_find_fn(tail(ho), "nan_safe"))
    lsrc = ("(air-module w8_l\n" + "  (func fuse_dia ((x val) (k i64)) -> (val)\n" + "    (attrs (effects read))\n" + "    (block entry ((x val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 val) (l.load (type val) x (i 19)))\n" + "      (jump j1 a1))\n" + "    (block c1b () (attrs cold)\n" + "      (= (b1 val) (l.load (type val) x (i 11)))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (a2 val) (l.load (type val) x (i 27)))\n" + "      (jump j2 a2))\n" + "    (block c2b () (attrs cold)\n" + "      (= (b2 val) (l.load (type val) k2 (i 0)))\n" + "      (jump j2 b2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p1))))")
    lp = xa_air_parse_str(lsrc)
    lo = (lp if al_truthy(xa_air_err_p(lp)) else xa_air_opt_l_mod(tail(lp)))
    lv = ([None, None] if al_truthy(xa_air_err_p(lo)) else xa_air_verify_mod(tail(lo)))
    f_fd = (None if al_truthy(xa_air_err_p(lo)) else xa_air_opt_st_find_fn(tail(lo), "fuse_dia"))
    return (
        al_bool((not (hv is None))) and
        (
            al_bool((not (head(hv) is None))) and
            (
                al_bool((not (f_pre is None))) and
                (
                    al_bool((xa_air_fn_blkidx(f_pre).get("els_1") is None)) and
                    (
                        al_bool(al_num_eq(xa_list_len(xa_air_blk_params(al_vec_ref(xa_air_fn_blocks(f_pre), xa_air_fn_blkidx(f_pre).get("els_5")))), 2)) and
                        (
                            al_bool((not (f_nan is None))) and
                            (
                                al_bool(al_num_eq(xa_air_opt_st_count_op(f_nan, "h.lt"), 1)) and
                                (
                                    al_bool(al_num_eq(xa_air_opt_st_count_op(f_nan, "h.ge"), 1)) and
                                    (
                                        al_bool((not (lv is None))) and
                                        (
                                            al_bool((not (head(lv) is None))) and
                                            (
                                                al_bool((not (f_fd is None))) and
                                                (
                                                    al_bool((xa_air_fn_blkidx(f_fd).get("j1") is None)) and
                                                    al_bool(al_num_eq(xa_air_opt_st_count_op(f_fd, "l.eq"), 1))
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

# Regression gate for AIR-L diamond fusion safety: every join parameter that is `ptr`-typed or carries a
# non-droppable fact (`unique`, `young`), every arm that kills carried values (`h.arena.exit`, consuming
# reuse), and every arm whose leading instruction is pinned (`h.refine`) must block fusion, keeping `j1`
# alive and `xa-air-verify-mod` clean after `xa-air-opt-l-mod`.
def xa_air_opt_st_w8_fd_gates_p():
    src = ("(air-module w8_fd_gates\n" + "  (func fd_arena ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (h.arena.enter)\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 val) (call.rt (sym rt_b_cons) x y))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (b1 val) (call.rt (sym rt_b_cons) y x))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (v1 val) (l.load (type val) p1 (i 7)))\n" + "      (= (r1 val) (h.arena.exit v1))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (v2 val) (l.load (type val) p1 (i 15)))\n" + "      (= (r2 val) (h.arena.exit k2))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2)))\n" + "  (func fd_ptr ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 ptr) (l.addr x))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (b1 ptr) (l.addr y))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 ptr))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (v1 val) (l.load (type val) p1 (i 8)))\n" + "      (= (r1 val) (call.rt (sym rt_b_cons) v1 x))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (v2 val) (l.load (type val) p1 (i 8)))\n" + "      (= (r2 val) (call.rt (sym rt_b_cons) v2 k2))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2)))\n" + "  (func fd_unique ((x val) (idx val (fix)) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (idx val (fix)) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (p0 ptr) (l.alloc (i 32) (i 8296)))\n" + "      (l.store (type i64) p0 (i 8) (i 2))\n" + "      (l.store (type val) p0 (i 16) x)\n" + "      (l.store (type val) p0 (i 24) x)\n" + "      (= (a1 val) (l.tag p0 (i 5)) (facts unique))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (p0b ptr) (l.alloc (i 32) (i 8296)))\n" + "      (l.store (type i64) p0b (i 8) (i 2))\n" + "      (l.store (type val) p0b (i 16) x)\n" + "      (l.store (type val) p0b (i 24) idx)\n" + "      (= (b1 val) (l.tag p0b (i 5)) (facts unique))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val (unique)))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (r1 val) (call.rt (sym rt_fbip_vec_set) p1 idx x) (reuse t))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (r2 val) (l.load (type val) k2 (i 0)))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2)))\n" + "  (func fd_young ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p0 (i 8) x)\n" + "      (l.store (type val) p0 (i 16) y)\n" + "      (= (a1 val) (l.tag p0 (i 1)) (facts young))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (p0b ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p0b (i 8) y)\n" + "      (l.store (type val) p0b (i 16) x)\n" + "      (= (b1 val) (l.tag p0b (i 1)) (facts young))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val (young)))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (r1 val) (call.rt (sym rt_b_cons) p1 x))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (r2 val) (call.rt (sym rt_b_cons) p1 k2))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p1)))\n" + "  (func fd_refine ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 val) (l.load (type val) x (i 19)))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (b1 val) (l.load (type val) y (i 11)))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (r1 val) (h.refine p1 (tag 0)))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (r2 val) (l.load (type val) k2 (i 0)))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2))))")
    pr = xa_air_parse_str(src)
    pv = ([None, None] if al_truthy(xa_air_err_p(pr)) else xa_air_verify_mod(tail(pr)))
    lo = (pr if al_truthy(xa_air_err_p(pr)) else xa_air_opt_l_mod(tail(pr)))
    lv = ([None, None] if al_truthy(xa_air_err_p(lo)) else xa_air_verify_mod(tail(lo)))
    names = ["fd_arena", "fd_ptr", "fd_unique", "fd_young", "fd_refine"]
    return (
        (
            (xa_air_opt_st_w8_fd_joins_kept_p(tail(lo), names) if (not (head(lv) is None)) else None)
            if (not al_truthy(xa_air_err_p(lo)))
            else None
        )
        if (not (head(pv) is None))
        else None
    )

# Confirms each named function still owns its unfused `j1` join block after the AIR-L pipeline ran.
def xa_air_opt_st_w8_fd_joins_kept_p(m, names):
    if (names is None):
        return True
    else:
        fn = xa_air_opt_st_find_fn(m, head(names))
        if ((fn is None) or (xa_air_fn_blkidx(fn).get("j1") is None)):
            return None
        else:
            return xa_air_opt_st_w8_fd_joins_kept_p(m, tail(names))

# Filters a list of self-test check outcomes to collect only non-nil failure names.
def xa_air_opt_st_collect_fails(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_air_opt_st_collect_fails(tail(xs), (acc if (head(xs) is None) else cons(head(xs), acc)))

# rp8c3 loop-pass fixture: a tagged-IV vector loop with a safepoint (`rt_b_cons`) whose limit `n` is `(fix)` when
# `nfix` holds and an unproven `val` (possibly a heap pointer) otherwise.
def xa_air_opt_st_lp_gcb_src(fname, nfix):
    return ("  (func " + fname + " ((v val ((kind i64-vec))) (i val (fix)) (n val" + (" (fix)" if al_truthy(nfix) else "") + ") (acc val (fix))) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (i val (fix)) (n val" + (" (fix)" if al_truthy(nfix) else "") + ") (acc val (fix)))\n" + "      (jump (hdr i acc)))\n" + "    (block hdr ((bi val (fix)) (ba val (fix))) (attrs loop-header)\n" + "      (= (x i64) (l.val.bits bi))\n" + "      (= (lim i64) (l.val.bits n))\n" + "      (= (c b1) (l.lt x lim))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (x8 i64) (l.add x (i 8)))\n" + "      (= (nx val) (l.fix.word x8) (attr tag0 t))\n" + "      (= (ix i64) (l.sar x (i 3)))\n" + "      (= (ln i64) (l.load (type i64) v (i 3)))\n" + "      (= (ok b1) (l.ult ix ln))\n" + "      (br ok rd oob))\n" + "    (block rd ()\n" + "      (= (w i64) (l.loadx (type i64) v ix (i 8) (i 11)))\n" + "      (= (cc val) (call.rt (sym rt_b_cons) ba ba))\n" + "      (= (ws i64) (l.shl w (i 3)))\n" + "      (= (ab i64) (l.val.bits ba))\n" + "      (= (s i64) (l.add ab ws))\n" + "      (= (na val) (l.fix.word s) (attr tag0 t))\n" + "      (jump (hdr nx na)))\n" + "    (block oob () (attrs cold)\n" + "      (trap (sym bounds)))\n" + "    (block done ()\n" + "      (ret ba)))\n")

# rp8c3 loop-pass fixture: the header carries the vector `hv` and its length `hl` with a `(len-of hv)` fact, both
# loop invariant, so the versioning dispatch block copies a `len-of` parameter fact.
def xa_air_opt_st_lp_lenof_src():
    return ("  (func lp_lenof ((v val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc val (fix))) -> (val)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc val (fix)))\n" + "      (= (l0 i64) (l.load (type i64) v (i 3)) (facts (len-of v)))\n" + "      (jump (hdr i acc v l0)))\n" + "    (block hdr ((bi val (fix)) (ba val (fix)) (hv val ((kind i64-vec))) (hl i64 ((len-of hv))))\n" + "      (attrs loop-header)\n" + "      (= (x i64) (l.val.bits bi))\n" + "      (= (lim i64) (l.val.bits n))\n" + "      (= (c b1) (l.lt x lim))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (x8 i64) (l.add x (i 8)))\n" + "      (= (nx val) (l.fix.word x8) (attr tag0 t))\n" + "      (= (ix i64) (l.sar x (i 3)))\n" + "      (= (ln i64) (l.load (type i64) hv (i 3)))\n" + "      (= (ok b1) (l.ult ix ln))\n" + "      (br ok rd oob))\n" + "    (block rd ()\n" + "      (= (w i64) (l.loadx (type i64) hv ix (i 8) (i 11)))\n" + "      (= (ws i64) (l.shl w (i 3)))\n" + "      (= (ab i64) (l.val.bits ba))\n" + "      (= (s i64) (l.add ab ws))\n" + "      (= (na val) (l.fix.word s) (attr tag0 t))\n" + "      (jump (hdr nx na hv hl)))\n" + "    (block oob () (attrs cold)\n" + "      (trap (sym bounds)))\n" + "    (block done ()\n" + "      (ret ba)))\n")

# First block of `fn` whose name contains `part`, or nil.
def xa_air_opt_st_blk_named_like(fn, part):
    return xa_air_opt_st_blk_like_loop(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), part)

# Tail-recursive block loop backing xa-air-opt-st-blk-named-like.
def xa_air_opt_st_blk_like_loop(blocks, i, n, part):
    if (i >= n):
        return None
    elif (string_find(str(xa_air_blk_name(al_vec_ref(blocks, i))), part, 0) >= 0):
        return al_vec_ref(blocks, i)
    else:
        return xa_air_opt_st_blk_like_loop(blocks, al_wrap((i + 1)), n, part)

# True when the BCE phase versions `lp_lenof` (before any cleanup) with a dispatch block whose length parameter's
# `len-of` fact names the dispatch block's own vector parameter, not the header's `hv`.
def xa_air_opt_st_lp_lenof_disp_p(fn0):
    f1 = (None if (fn0 is None) else nth(0, xa_air_opt_loop_phase(sym("bce"), fn0, {}, 0, 6)))
    d = (None if (f1 is None) else xa_air_opt_st_blk_named_like(f1, "_lvd"))
    ps = (None if (d is None) else xa_air_blk_params(d))
    return (
        al_bool(al_num_eq(xa_list_len(ps), 4)) and
        (
            al_bool((not al_equal(nth(0, nth(2, ps)), "hv"))) and
            al_equal(nth(2, nth(3, ps)), [["len-of", nth(0, nth(2, ps))]])
        )
    )

# True when every block-parameter `len-of` fact of `fn` names a value of its value table (no dangling referent).
def xa_air_opt_st_param_lenof_ok_p(fn):
    return xa_air_opt_st_param_lenof_blks(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), xa_air_fn_valtbl(fn))

# Tail-recursive block loop backing xa-air-opt-st-param-lenof-ok-p.
def xa_air_opt_st_param_lenof_blks(blocks, i, n, vt):
    if (i >= n):
        return True
    elif (not al_truthy(xa_air_opt_st_param_lenof_ps(xa_air_blk_params(al_vec_ref(blocks, i)), vt))):
        return None
    else:
        return xa_air_opt_st_param_lenof_blks(blocks, al_wrap((i + 1)), n, vt)

# True when no parameter of the list has a `len-of` fact naming a value missing from `vt`.
def xa_air_opt_st_param_lenof_ps(ps, vt):
    if (ps is None):
        return True
    elif al_truthy(xa_air_opt_st_dangling_lenof_p(nth(2, head(ps)), vt)):
        return None
    else:
        return xa_air_opt_st_param_lenof_ps(tail(ps), vt)

# True when a fact list holds a `len-of` fact naming a value missing from `vt`.
def xa_air_opt_st_dangling_lenof_p(facts, vt):
    if (not pairp(facts)):
        return None
    elif (pairp(head(facts)) and
        al_equal(head(head(facts)), "len-of") and
        (not pairp(vt.get(nth(1, head(facts)))))):
        return True
    else:
        return xa_air_opt_st_dangling_lenof_p(tail(facts), vt)

# rp8c3 regressions for the loop pass: no stale pre-GC pointer bits materialized at the loop entry across a loop
# safepoint (with a `(fix)` positive control), and dispatch parameter `len-of` facts renamed to dispatch names and
# never left dangling after the cleanup, with the transformed module verifier clean.
def xa_air_opt_st_loop_rp8c3_checks():
    src = ("(air-module loop_rp8c3 (attrs privileged)\n" + xa_air_opt_st_lp_gcb_src("lp_gcb_ptr", None) + xa_air_opt_st_lp_gcb_src("lp_gcb_fix", True) + xa_air_opt_st_lp_lenof_src() + ")\n")
    pr = xa_air_parse_str(src)
    m0 = (None if al_truthy(xa_air_err_p(pr)) else tail(pr))
    m = (None if (m0 is None) else xa_air_opt_loop_mod(m0))
    fp = (None if (m is None) else xa_air_opt_st_find_fn(m, "lp_gcb_ptr"))
    ff = (None if (m is None) else xa_air_opt_st_find_fn(m, "lp_gcb_fix"))
    fl = (None if (m is None) else xa_air_opt_st_find_fn(m, "lp_lenof"))
    return [
        xa_air_opt_st_check((head(xa_air_verify_mod_opts(m0, True)) if al_truthy(m0) else None), "loop-rp8c3-fixture-verify"),
        xa_air_opt_st_check((head(xa_air_verify_mod_opts(m, True)) if al_truthy(m) else None), "loop-rp8c3-out-verify"),
        xa_air_opt_st_check((al_eq(fp, xa_air_opt_st_find_fn(m0, "lp_gcb_ptr")) if al_truthy(fp) else None), "loop-valbits-ptr-not-materialized"),
        xa_air_opt_st_check((al_bool((not (xa_air_opt_st_blk_named_like(ff, "_lf") is None))) if al_truthy(ff) else None), "loop-valbits-fix-versioned"),
        xa_air_opt_st_check((
            xa_air_opt_st_lp_lenof_disp_p(xa_air_opt_st_find_fn(m0, "lp_lenof"))
            if al_truthy(m0)
            else None
        ), "loop-disp-lenof-renamed"),
        xa_air_opt_st_check((
            (
                xa_air_opt_st_param_lenof_ok_p(fl)
                if (not (xa_air_opt_st_blk_named_like(fl, "_lf") is None))
                else None
            )
            if al_truthy(fl)
            else None
        ), "loop-lenof-versioned-no-dangling")
    ]

# Returns the target block name of arm `arm-i` (1=true, 2=false) of a `br` terminator in `bname`, or nil.
# local
def xa_air_opt_st_br_arm_target(fn, bname, arm_i: int):
    b = xa_air_fn_blkidx(fn).get(bname)
    if (b is None):
        return None
    else:
        term = xa_air_blk_term(al_vec_ref(xa_air_fn_blocks(fn), b))
        if ((not (term is None)) and
            al_equal(str(xa_air_term_op(term)), "br") and
            al_eq(xa_air_v_op_tag(nth(arm_i, xa_air_term_args(term))), sym("blk-ref"))):
            return xa_air_v_op_arg1(nth(arm_i, xa_air_term_args(term)))
        else:
            return None

# Regression tests for W6-C soundness fixes: signed-negative unsigned-cmp edge bounds and AIR-L jump-threading
# purity (`l.load.vol`, `l.store`, `l.sdiv`) and join-parameter dominance checks.
# local
def xa_air_opt_st_w6c_checks():
    src = ("(air-module w6c_sound (attrs privileged)\n" + "  (func l_dp_ult_neg_no ((a i64) (b i64)) -> (i64)\n" + "    (block entry ((a i64) (b i64))\n" + "      (= (c1 b1) (l.ge b (i -5)))\n" + "      (br c1 chk_hi bad))\n" + "    (block chk_hi () (= (c2 b1) (l.le b (i 10))) (br c2 chk_u bad))\n" + "    (block chk_u () (= (cu b1) (l.ult a b)) (br cu inner bad))\n" + "    (block inner () (= (ca b1) (l.lt a (i 10))) (br ca ok bad))\n" + "    (block ok () (ret (i 1))) (block bad () (ret (i 0))))\n" + "  (func l_jt_vol_no ((p ptr) (x i64) (f2 b1)) -> (i64)\n" + "    (attrs (effects read sync))\n" + "    (block entry ((p ptr) (x i64) (f2 b1)) (= (f1 b1) (l.ge x (i 10))) (br f1 pa pb))\n" + "    (block pa () (br f2 out1 (j (i 0))))\n" + "    (block pb () (br f2 out2 (j (i -1))))\n" + "    (block out1 () (ret (i 10))) (block out2 () (ret (i 20)))\n" + "    (block j ((r i64)) (= (v i64) (l.load.vol (type i64) p (i 0))) (= (c b1) (l.ge r (i 0))) (br c pos neg))\n" + "    (block neg () (ret (i -1))) (block pos () (ret (i 1))))\n" + "  (func l_jt_store_no ((p ptr) (x i64) (f2 b1)) -> (i64)\n" + "    (attrs (effects write))\n" + "    (block entry ((p ptr) (x i64) (f2 b1)) (= (f1 b1) (l.ge x (i 10))) (br f1 pa pb))\n" + "    (block pa () (br f2 out1 (j (i 0))))\n" + "    (block pb () (br f2 out2 (j (i -1))))\n" + "    (block out1 () (ret (i 10))) (block out2 () (ret (i 20)))\n" + "    (block j ((r i64)) (l.store (type i64) p (i 0) (i 9)) (= (c b1) (l.ge r (i 0))) (br c pos neg))\n" + "    (block neg () (ret (i -1))) (block pos () (ret (i 1))))\n" + "  (func l_jt_trap_no ((x i64) (f2 b1)) -> (i64)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x i64) (f2 b1)) (= (f1 b1) (l.ge x (i 10))) (br f1 pa pb))\n" + "    (block pa () (br f2 out1 (j (i 0))))\n" + "    (block pb () (br f2 out2 (j (i -1))))\n" + "    (block out1 () (ret (i 10))) (block out2 () (ret (i 20)))\n" + "    (block j ((r i64)) (= (q i64) (l.sdiv x r)) (= (c b1) (l.ge r (i 0))) (br c pos neg))\n" + "    (block neg () (ret (i -1))) (block pos () (ret (i 1))))\n" + "  (func l_jt_param_use_no ((x i64) (f2 b1)) -> (i64)\n" + "    (block entry ((x i64) (f2 b1)) (= (f1 b1) (l.ge x (i 10))) (br f1 pa pb))\n" + "    (block pa () (br f2 out1 (j (i 0))))\n" + "    (block pb () (br f2 out2 (j x)))\n" + "    (block out1 () (ret (i 10))) (block out2 () (ret (i 20)))\n" + "    (block j ((r i64)) (= (c b1) (l.ge r (i 0))) (br c pos neg))\n" + "    (block neg () (ret (i -1))) (block pos () (ret r)))\n" + "  (func l_jt_param_ok ((p ptr) (x i64) (f2 b1)) -> (i64)\n" + "    (attrs (effects write))\n" + "    (block entry ((p ptr) (x i64) (f2 b1)) (= (f1 b1) (l.ge x (i 10))) (br f1 pa pb))\n" + "    (block pa () (br f2 out1 (j (i 0))))\n" + "    (block pb () (br f2 out2 (j x)))\n" + "    (block out1 () (ret (i 10))) (block out2 () (ret (i 20)))\n" + "    (block j ((r i64)) (= (c b1) (l.ge r (i 0))) (br c pos neg))\n" + "    (block neg () (ret (i -1))) (block pos () (l.store (type i64) p (i 0) (i 7)) (ret (i 7)))))\n")
    pr = xa_air_parse_str(src)
    m0 = (None if al_truthy(xa_air_err_p(pr)) else tail(pr))
    r = (None if (m0 is None) else xa_air_opt_l_mod(m0))
    m = (None if ((r is None) or al_truthy(xa_air_err_p(r))) else tail(r))
    fn_ult = (None if (m is None) else xa_air_opt_st_find_fn(m, "l_dp_ult_neg_no"))
    fn_vol = (None if (m is None) else xa_air_opt_st_find_fn(m, "l_jt_vol_no"))
    fn_st = (None if (m is None) else xa_air_opt_st_find_fn(m, "l_jt_store_no"))
    fn_tr = (None if (m is None) else xa_air_opt_st_find_fn(m, "l_jt_trap_no"))
    fn_pu = (None if (m is None) else xa_air_opt_st_find_fn(m, "l_jt_param_use_no"))
    fn_ok = (None if (m is None) else xa_air_opt_st_find_fn(m, "l_jt_param_ok"))
    return [
        xa_air_opt_st_check((head(xa_air_verify_mod_opts(m, True)) if al_truthy(m) else None), "w6c-sound-verify"),
        xa_air_opt_st_check((al_bool(al_num_eq(xa_air_opt_st_count_op(fn_ult, "l.lt"), 1)) if al_truthy(fn_ult) else None), "w6c-dp-ult-neg-no-fold"),
        xa_air_opt_st_check((
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_vol, "l.load.vol"), 1)) and
                al_equal(xa_air_opt_st_br_arm_target(fn_vol, "pa", 2), "j")
            )
            if al_truthy(fn_vol)
            else None
        ), "w6c-jt-vol-no-bypass"),
        xa_air_opt_st_check((
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_st, "l.store"), 1)) and
                al_equal(xa_air_opt_st_br_arm_target(fn_st, "pa", 2), "j")
            )
            if al_truthy(fn_st)
            else None
        ), "w6c-jt-store-no-bypass"),
        xa_air_opt_st_check((
            (
                al_bool(al_num_eq(xa_air_opt_st_count_op(fn_tr, "l.sdiv"), 1)) and
                al_equal(xa_air_opt_st_br_arm_target(fn_tr, "pa", 2), "j")
            )
            if al_truthy(fn_tr)
            else None
        ), "w6c-jt-trap-no-bypass"),
        xa_air_opt_st_check((al_equal(xa_air_opt_st_br_arm_target(fn_pu, "pa", 2), "j") if al_truthy(fn_pu) else None), "w6c-jt-param-use-no-bypass"),
        xa_air_opt_st_check((al_equal(xa_air_opt_st_br_arm_target(fn_ok, "pa", 2), "pos") if al_truthy(fn_ok) else None), "w6c-jt-param-ok-threaded")
    ]

# Box-forwarding fixtures, part 1: unboxes of a raw parameter's box in two blocks (forwarded, box deleted), a
# value-only re-box of a proven `f64` join parameter (replaced), the same re-box returned, consed or `eq`-compared
# (kept), and a re-box of a parameter not proven `f64` (kept with its unbox). Each re-boxed value is a parameter of a
# block the entry jumps to, so only the identity and proof rules can keep its box.
def xa_air_sroa_st_bx_src_a():
    hd = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
    rb = "      (= (u f64) (h.f64.unbox v))\n      (= (b val) (h.f64.box u) (facts (kind f64)))\n"
    e1 = ("    (block entry ((v0 val ((kind f64))))\n      (jump k v0))\n    (block k ((v val ((kind f64))))\n" + rb)
    e2 = "      (jump k v0))\n    (block k ((v val"
    return ("  (func bx_fwd ((x f64) (c b1)) -> (f64)\n" + hd + "    (block entry ((x f64) (c b1))\n" + "      (= (b val) (h.f64.box x) (facts (kind f64)))\n      (br c l r))\n" + "    (block l ()\n      (= (u f64) (h.f64.unbox b))\n      (ret u))\n" + "    (block r ()\n      (= (u2 f64) (h.f64.unbox b))\n      (ret u2)))\n" + "  (func bx_rebox ((v0 val ((kind f64))) (w val ((kind f64)))) -> (val)\n" + hd + "    (block entry ((v0 val ((kind f64))) (w val ((kind f64))))\n" + e2 + " ((kind f64))))\n" + rb + "      (= (r val) (call.rt (sym rt_b_f64_add) b w))\n      (ret r)))\n" + "  (func bx_ret ((v0 val ((kind f64)))) -> (val)\n" + hd + e1 + "      (ret b)))\n" + "  (func bx_cons ((v0 val ((kind f64)))) -> (val)\n" + hd + e1 + "      (= (p val) (h.cons b v))\n      (ret p)))\n" + "  (func bx_eq ((v0 val ((kind f64)))) -> (val)\n" + hd + e1 + "      (= (e b1) (h.eq b v))\n      (br e y n))\n" + "    (block y ()\n      (= (t1 val) (h.const t))\n      (ret t1))\n" + "    (block n ()\n      (= (n1 val) (h.const nil))\n      (ret n1)))\n" + "  (func bx_unproven ((v0 val) (w val ((kind f64)))) -> (val)\n" + hd + "    (block entry ((v0 val) (w val ((kind f64))))\n" + e2 + "))\n" + rb + "      (= (r val) (call.rt (sym rt_b_f64_add) b w))\n      (ret r)))\n")

# Box-forwarding fixtures, part 2: re-boxes merged at a join whose parameter only feeds an `f64` multiply (replaced)
# or is returned (kept), an unbox through an `h.check` alias (forwarded), a two-level box chain (forwarded to the raw
# value), an unbox of a re-box re-targeted to the boxed source in its own block, the re-box of a checked field read
# (not raw-available: kept, its unbox not re-targeted), and the same chain without `loop-opt` (untouched).
def xa_air_sroa_st_bx_src_b():
    hd = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
    arms = ("    (block entry ((v0 val ((kind f64))) (w0 val ((kind f64))) (c b1))\n      (jump k v0 w0))\n" + "    (block k ((v val ((kind f64))) (w val ((kind f64))))\n      (br c l r))\n" + "    (block l ()\n      (= (u1 f64) (h.f64.unbox v))\n      (= (b1 val) (h.f64.box u1))\n      (jump j b1))\n" + "    (block r ()\n      (= (u2 f64) (h.f64.unbox w))\n      (= (b2 val) (h.f64.box u2))\n      (jump j b2))\n")
    chain = ("    (block entry ((x f64))\n      (= (b1 val) (h.f64.box x))\n      (= (u1 f64) (h.f64.unbox b1))\n" + "      (= (b2 val) (h.f64.box u1))\n      (jump j))\n" + "    (block j ()\n      (= (u2 f64) (h.f64.unbox b2))\n      (ret u2)))\n")
    return ("  (func bx_join ((v0 val ((kind f64))) (w0 val ((kind f64))) (c b1)) -> (f64)\n" + hd + arms + "    (block j ((p val))\n      (= (s val) (call.rt (sym rt_b_f64_mul) p p))\n      (= (o f64) (h.f64.unbox s))\n" + "      (ret o)))\n" + "  (func bx_join_ret ((v0 val ((kind f64))) (w0 val ((kind f64))) (c b1)) -> (val)\n" + hd + arms + "    (block j ((p val))\n      (ret p)))\n" + "  (func bx_alias ((x f64)) -> (f64)\n" + hd + "    (block entry ((x f64))\n" + "      (= (b val) (h.f64.box x) (facts (kind f64)))\n      (= (c val) (h.check (kind f64) b))\n" + "      (= (u f64) (h.f64.unbox c))\n      (ret u)))\n" + "  (func bx_chain ((x f64)) -> (f64)\n" + hd + chain + "  (func bx_retarget ((v0 val) (c b1)) -> (f64)\n" + hd + "    (block entry ((v0 val) (c b1))\n      (jump k v0))\n" + "    (block k ((v val))\n      (= (u f64) (h.f64.unbox v))\n      (= (b val) (h.f64.box u))\n      (br c l r))\n" + "    (block l ()\n      (= (u2 f64) (h.f64.unbox b))\n      (ret u2))\n    (block r ()\n      (ret u)))\n" + "  (func bx_loaded ((p val) (w val ((kind f64))) (c b1)) -> (f64)\n" + hd + "    (block entry ((p val) (w val ((kind f64))) (c b1))\n" + "      (= (f val) (l.load (type val) p (i 19)))\n      (= (g val) (h.check (kind f64) f))\n" + "      (= (u f64) (h.f64.unbox g))\n      (= (b val) (h.f64.box u) (facts (kind f64)))\n      (br c l r))\n" + "    (block l ()\n      (= (s val) (call.rt (sym rt_b_f64_add) b w))\n      (= (o f64) (h.f64.unbox s))\n      (ret o))\n" + "    (block r ()\n      (= (u2 f64) (h.f64.unbox b))\n      (ret u2)))\n" + "  (func bx_noattr ((x f64)) -> (f64)\n    (attrs (effects read write alloc move hp trap div))\n" + chain)

# Text of the chained value-only re-boxes `u_i = unbox b_(i-1)`, `b_i = box u_i` for `i` from `i` to `n`.
def xa_air_sroa_st_bx_chain(i, n, acc):
    if (i > n):
        return acc
    else:
        return xa_air_sroa_st_bx_chain(al_wrap((i + 1)), n, (acc + "      (= (u" + str(i) + " f64) (h.f64.unbox b" + str(al_wrap((i - 1))) + "))\n      (= (b" + str(i) + " val) (h.f64.box u" + str(i) + ") (facts (kind f64)))\n"))

# Box-forwarding fixtures, part 3: a chain of 65 value-only re-boxes (every use resolves to the chain's root, not to a
# deleted link), and `unique` re-boxes merged into a `unique` join parameter (kept: the parameter's edges must stay
# unique).
def xa_air_sroa_st_bx_src_c():
    hd = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
    return ("  (func bx_deep ((v0 val ((kind f64))) (w val ((kind f64)))) -> (val)\n" + hd + "    (block entry ((v0 val ((kind f64))) (w val ((kind f64))))\n      (jump k v0))\n    (block k ((b0 val ((kind f64))))\n" + xa_air_sroa_st_bx_chain(1, 65, "") + "      (= (r val) (call.rt (sym rt_b_f64_add) b65 w))\n      (ret r)))\n" + "  (func bx_unique ((v0 val ((kind f64))) (c b1)) -> (val)\n" + hd + "    (block entry ((v0 val ((kind f64))) (c b1))\n      (jump k v0))\n    (block k ((v val ((kind f64))))\n      (br c l r))\n" + "    (block l ()\n      (= (u1 f64) (h.f64.unbox v))\n      (= (b1 val) (h.f64.box u1) (facts (kind f64) unique))\n      (jump j b1))\n" + "    (block r ()\n      (= (u2 f64) (h.f64.unbox v))\n      (= (b2 val) (h.f64.box u2) (facts (kind f64) unique))\n      (jump j b2))\n" + "    (block j ((p val ((kind f64) unique)))\n      (= (s val) (call.rt (sym rt_b_f64_add) p p))\n      (ret s)))\n")

# Instruction `op` of function `fname` reads variable `vn` in some operand.
def xa_air_sroa_st_reads_p(m, fname, op, vn):
    fn = xa_air_opt_licm_st_find_fn(m, fname)
    return (
        xa_air_sroa_st_reads_blks(xa_air_fn_blocks(fn), 0, al_len(xa_air_fn_blocks(fn)), op, vn)
        if (not (fn is None))
        else None
    )

# Block walk of `xa-air-sroa-st-reads-p`.
def xa_air_sroa_st_reads_blks(blocks, b, nb, op, vn):
    if (b >= nb):
        return None
    elif al_truthy(xa_air_sroa_st_reads_insts(xa_air_blk_insts(al_vec_ref(blocks, b)), 0, op, vn)):
        return True
    else:
        return xa_air_sroa_st_reads_blks(blocks, al_wrap((b + 1)), nb, op, vn)

# Instruction walk of `xa-air-sroa-st-reads-p`.
def xa_air_sroa_st_reads_insts(insts, i, op, vn):
    if (i >= al_len(insts)):
        return None
    elif (al_equal(str(xa_air_inst_op(al_vec_ref(insts, i))), op) and
        al_truthy(xa_air_v_in_list_p([sym("var"), vn], xa_air_inst_args(al_vec_ref(insts, i))))):
        return True
    else:
        return xa_air_sroa_st_reads_insts(insts, al_wrap((i + 1)), op, vn)

# Box-forwarding fixtures, part 4: unreachable block and unreachable cycle with non-f64 facts (excluded from
# xa-air-opt-edge-fed-params), reachable contradicting h.refine and block-param facts (kept for l.load offset window),
# and a reachable all-f64 loop feeding rt_b_f64_vec_set (forwarded).
# local
def xa_air_sroa_st_bx_src_d():
    hd = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
    return ("  (func bx_dead_efp ((v0 val ((kind f64)))) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))))\n      (= (u0 f64) (h.f64.unbox v0))\n      (ret u0))\n" + "    (block dead ((p val ((kind pair) (tag 0))))\n      (= (u1 f64) (h.f64.unbox p))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (= (ld f64) (l.load (type f64) b1 (i 3)))\n      (ret ld)))\n" + "  (func bx_dead_cyc_efp ((v0 val ((kind f64)))) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))))\n      (= (u0 f64) (h.f64.unbox v0))\n      (ret u0))\n" + "    (block dead1 ((p1 val ((kind pair) (tag 0))))\n      (= (u1 f64) (h.f64.unbox p1))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (= (ld f64) (l.load (type f64) b1 (i 3)))\n      (jump dead2 p1))\n" + "    (block dead2 ((p2 val ((kind pair) (tag 0))))\n      (jump dead1 p2)))\n" + "  (func bx_refine_win ((v0 val ((kind f64))) (c b1)) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))) (c b1))\n      (br c (k v0) (exit v0)))\n" + "    (block k ((p val))\n      (= (p1 val) (h.refine p (fact (kind pair))))\n" + "      (= (pr val) (h.refine p1 (fact (tag 0))))\n      (= (u1 f64) (h.f64.unbox pr))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (= (ld f64) (l.load (type f64) b1 (i 3)))\n      (ret ld))\n" + "    (block exit ((z val ((kind f64))))\n      (= (u0 f64) (h.f64.unbox z))\n      (ret u0)))\n" + "  (func bx_param_win ((v0 val ((kind f64))) (c b1)) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))) (c b1))\n      (br c (k v0) (exit v0)))\n" + "    (block k ((p val ((kind pair) (tag 0))))\n      (= (u1 f64) (h.f64.unbox p))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (= (ld f64) (l.load (type f64) b1 (i 3)))\n      (ret ld))\n" + "    (block exit ((z val ((kind f64))))\n      (= (u0 f64) (h.f64.unbox z))\n      (ret u0)))\n" + "  (func bx_efp_fset ((v0 val ((kind f64))) (fv val) (ix val) (c b1)) -> (val)\n" + hd + "    (block entry ((v0 val ((kind f64))) (fv val) (ix val) (c b1))\n      (jump lp v0 fv))\n" + "    (block lp ((p val) (cur val))\n      (= (u1 f64) (h.f64.unbox p))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n" + "      (= (nv val) (call.rt (sym rt_b_f64_vec_set) cur ix b1))\n      (br c (lp p nv) (done nv)))\n" + "    (block done ((r val))\n      (ret r)))\n")

# Box-forwarding fixtures, part 5: payload loads through `h.refine` alias chains of forwarded boxes (F1 alias kind over
# tag-0 parent, F2 pair parent under tag-5 alias, F3 fact-free box under tag-2 alias, F4 transitive two-box chain where
# only the outer box can forward), plus a load-free `h.refine` alias feeding `rt_b_f64_vec_set` (forwarded).
# local
def xa_air_sroa_st_bx_src_e():
    hd = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n"
    ex = "    (block exit ((z val ((kind f64))))\n      (= (u9 f64) (h.f64.unbox z))\n      (ret u9)))\n"
    return ("  (func bx_f1_alias_kind ((v0 val ((kind f64))) (c b1)) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))) (c b1))\n      (br c (k v0) (exit v0)))\n" + "    (block k ((p val))\n      (= (pr val) (h.refine p (fact (tag 0))))\n      (= (u1 f64) (h.f64.unbox pr))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (jump m))\n" + "    (block m ()\n      (= (b2 val) (h.refine b1 (fact (kind f64))))\n" + "      (= (ld f64) (l.load (type f64) b2 (i 3)))\n      (ret ld))\n" + ex + "  (func bx_f2_pair_tag5 ((v0 val ((kind f64))) (c b1)) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))) (c b1))\n      (br c (k v0) (exit v0)))\n" + "    (block k ((p val))\n      (= (pk val) (h.refine p (fact (kind pair))))\n      (= (u1 f64) (h.f64.unbox pk))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (jump m))\n" + "    (block m ()\n      (= (b2 val) (h.refine b1 (fact (tag 5))))\n" + "      (= (ld f64) (l.load (type f64) b2 (i 3)))\n      (ret ld))\n" + ex + "  (func bx_f3_nofacts_tag2 ((v0 val ((kind f64))) (c b1)) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))) (c b1))\n      (br c (k v0) (exit v0)))\n" + "    (block k ((p val ((kind f64))))\n      (= (u1 f64) (h.f64.unbox p))\n" + "      (= (b1 val) (h.f64.box u1))\n      (jump m))\n" + "    (block m ()\n      (= (b2 val) (h.refine b1 (fact (tag 2))))\n" + "      (= (ld f64) (l.load (type f64) b2 (i 3)))\n      (ret ld))\n" + ex + "  (func bx_f4_trans ((v0 val ((kind f64))) (c b1)) -> (f64)\n" + hd + "    (block entry ((v0 val ((kind f64))) (c b1))\n      (br c (k v0) (exit v0)))\n" + "    (block k ((p val))\n      (= (pr val) (h.refine p (fact (tag 0))))\n      (= (u0 f64) (h.f64.unbox pr))\n" + "      (= (b0 val) (h.f64.box u0) (facts (kind f64)))\n      (jump m))\n" + "    (block m ()\n      (= (w val) (h.refine b0 (fact (kind f64))))\n      (= (u1 f64) (h.f64.unbox w))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (= (ld f64) (l.load (type f64) b1 (i 3)))\n      (ret ld))\n" + ex + "  (func bx_f6_lane_alias ((v0 val ((kind f64))) (fv val) (ix val) (c b1)) -> (val)\n" + hd + "    (block entry ((v0 val ((kind f64))) (fv val) (ix val) (c b1))\n      (br c (k v0) (exit fv)))\n" + "    (block k ((p val))\n      (= (pr val) (h.refine p (fact (tag 0))))\n      (= (u1 f64) (h.f64.unbox pr))\n" + "      (= (b1 val) (h.f64.box u1) (facts (kind f64)))\n      (jump m))\n" + "    (block m ()\n      (= (b2 val) (h.refine b1 (fact (kind f64))))\n" + "      (= (nv val) (call.rt (sym rt_b_f64_vec_set) fv ix b2))\n      (ret nv))\n" + "    (block exit ((z val))\n      (ret z)))\n")

# Runs the box-forwarding self-test over the five fixture parts. Returns the failing check names.
def xa_air_sroa_bx_selftest():
    pr = xa_air_parse_str(("(air-module st_bx\n" + xa_air_sroa_st_bx_src_a() + xa_air_sroa_st_bx_src_b() + xa_air_sroa_st_bx_src_c() + xa_air_sroa_st_bx_src_d() + xa_air_sroa_st_bx_src_e() + ")\n"))
    if al_truthy(xa_air_err_p(pr)):
        return [("bx-parse: " + str(tail(pr)))]
    else:
        m0 = tail(pr)
        m = xa_air_mk_mod(
            xa_air_mod_name(m0),
            xa_air_mod_data(m0),
            xa_air_sroa_st_map(xa_air_mod_funcs(m0), None),
            xa_air_mod_attrs(m0)
        )
        v0 = xa_air_verify_mod(m0)
        v1 = xa_air_verify_mod(m)
        return xa_air_opt_licm_st_fails(
            [
                xa_air_opt_licm_st_check(al_bool((not (head(v0) is None))), "bx-fixture-verify"),
                xa_air_opt_licm_st_check(al_bool((not (head(v1) is None))), "bx-out-verify"),
                xa_air_opt_licm_st_check(
                    (
                        al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_fwd", "h.f64.box"), 0)) and
                        al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_fwd", "h.f64.unbox"), 0))
                    ),
                    "bx-unbox-forwarded"
                ),
                xa_air_opt_licm_st_check(
                    (
                        (
                            xa_air_sroa_st_reads_p(m, "bx_rebox", "call.rt", "v")
                            if al_num_eq(xa_air_sroa_st_n(m, "bx_rebox", "h.f64.unbox"), 0)
                            else None
                        )
                        if al_num_eq(xa_air_sroa_st_n(m, "bx_rebox", "h.f64.box"), 0)
                        else None
                    ),
                    "bx-rebox-replaced"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_ret", "h.f64.box"), 1)),
                    "bx-returned-kept"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_cons", "h.f64.box"), 1)),
                    "bx-consed-kept"
                ),
                xa_air_opt_licm_st_check(
                    (
                        xa_air_sroa_st_reads_p(m, "bx_eq", "h.eq", "b")
                        if al_num_eq(xa_air_sroa_st_n(m, "bx_eq", "h.f64.box"), 1)
                        else None
                    ),
                    "bx-identity-kept"
                ),
                xa_air_opt_licm_st_check(
                    (
                        al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_unproven", "h.f64.box"), 1)) and
                        al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_unproven", "h.f64.unbox"), 1))
                    ),
                    "bx-unproven-kept"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_join", "h.f64.box"), 0)),
                    "bx-join-replaced"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_join_ret", "h.f64.box"), 2)),
                    "bx-join-escape-kept"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_alias", "h.f64.unbox"), 0)),
                    "bx-alias-forwarded"
                ),
                xa_air_opt_licm_st_check(
                    (
                        al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_chain", "h.f64.box"), 0)) and
                        al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_chain", "h.f64.unbox"), 0))
                    ),
                    "bx-chain-forwarded"
                ),
                xa_air_opt_licm_st_check(
                    (
                        al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_retarget", "h.f64.box"), 0)) and
                        (
                            al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_retarget", "h.f64.unbox"), 2)) and
                            al_bool((not al_truthy(xa_air_sroa_st_reads_p(m, "bx_retarget", "h.f64.unbox", "b"))))
                        )
                    ),
                    "bx-unbox-retargeted"
                ),
                xa_air_opt_licm_st_check(
                    (
                        (
                            xa_air_sroa_st_reads_p(m, "bx_loaded", "call.rt", "b")
                            if al_truthy(xa_air_sroa_st_reads_p(m, "bx_loaded", "h.f64.unbox", "b"))
                            else None
                        )
                        if al_num_eq(xa_air_sroa_st_n(m, "bx_loaded", "h.f64.box"), 1)
                        else None
                    ),
                    "bx-loaded-rebox-kept"
                ),
                xa_air_opt_licm_st_check(
                    (
                        xa_air_sroa_st_reads_p(m, "bx_deep", "call.rt", "b0")
                        if al_num_eq(xa_air_sroa_st_n(m, "bx_deep", "h.f64.box"), 0)
                        else None
                    ),
                    "bx-deep-chain-resolved"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_unique", "h.f64.box"), 2)),
                    "bx-unique-param-kept"
                ),
                xa_air_opt_licm_st_check(
                    al_eq(xa_air_opt_licm_st_find_fn(m, "bx_noattr"), xa_air_opt_licm_st_find_fn(m0, "bx_noattr")),
                    "bx-no-attr-untouched"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_dead_efp", "h.f64.box"), 1)),
                    "bx-dead-efp-kept"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_dead_cyc_efp", "h.f64.box"), 1)),
                    "bx-dead-cyc-efp-kept"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_refine_win", "h.f64.box"), 1)),
                    "bx-refine-win-kept"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_param_win", "h.f64.box"), 1)),
                    "bx-param-win-kept"
                ),
                xa_air_opt_licm_st_check(
                    (
                        xa_air_sroa_st_reads_p(m, "bx_efp_fset", "call.rt", "p")
                        if al_num_eq(xa_air_sroa_st_n(m, "bx_efp_fset", "h.f64.box"), 0)
                        else None
                    ),
                    "bx-efp-fset-forwarded"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_f1_alias_kind", "h.f64.box"), 1)),
                    "bx-f1-alias-kind-kept"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_f2_pair_tag5", "h.f64.box"), 1)),
                    "bx-f2-pair-tag5-kept"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_f3_nofacts_tag2", "h.f64.box"), 1)),
                    "bx-f3-nofacts-tag2-kept"
                ),
                xa_air_opt_licm_st_check(
                    (
                        xa_air_sroa_st_reads_p(m, "bx_f4_trans", "l.load", "w")
                        if al_num_eq(xa_air_sroa_st_n(m, "bx_f4_trans", "h.f64.box"), 1)
                        else None
                    ),
                    "bx-f4-trans-inner-kept"
                ),
                xa_air_opt_licm_st_check(
                    al_bool(al_num_eq(xa_air_sroa_st_n(m, "bx_f6_lane_alias", "h.f64.box"), 0)),
                    "bx-f6-lane-alias-forwarded"
                )
            ],
            None
        )

# Fixtures for l.i64.to.ptr CSE, GVN l.le threading, loop-IV Tarski interval prover, and 4x scan-loop unrolling.
# local
def xa_air_opt_st_scan_iv_src():
    return ("(air-module st_scan_iv (attrs privileged)\n" + "  (func si_i2p_cse ((b i64)) -> (i64) (attrs (effects read write) noguard no-tc)\n" + "    (block entry ((b i64)) (= (p1 ptr) (l.i64.to.ptr b)) (l.store (type i64) p1 (i 0) (i 7))\n" + "      (= (p2 ptr) (l.i64.to.ptr b)) (= (v i64) (l.load (type i64) p2 (i 8))) (ret v)))\n" + "  (func si_i2p_sp ((b i64) (x val)) -> (i64) (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((b i64) (x val)) (= (p1 ptr) (l.i64.to.ptr b)) (= (v1 i64) (l.load (type i64) p1 (i 0)))\n" + "      (= (r val) (call.rt (sym rt_b_cons) x x)) (= (p2 ptr) (l.i64.to.ptr b))\n" + "      (= (v2 i64) (l.load (type i64) p2 (i 8))) (= (s i64) (l.add v1 v2)) (ret s)))\n" + "  (func si_iv_bce ((b i64) (n i64)) -> (i64) (attrs (effects read trap div noreturn) noguard no-tc)\n" + "    (block entry ((b i64) (n i64)) (= (p ptr) (l.i64.to.ptr b)) (= (bad b1) (l.lt n (i 4168)))\n" + "      (br bad er ok))\n" + "    (block er () (ret (i -1)))\n" + "    (block ok () (= (lm i64) (l.sub n (i 8))) (jump (lp (i 0) (i 0))))\n" + "    (block lp ((i i64) (acc i64)) (attrs loop-header) (= (oob b1) (l.ugt i lm)) (br oob trp rd))\n" + "    (block trp () (attrs cold) (trap (sym bounds)))\n" + "    (block rd () (= (w i64) (l.load (type i64) p i)) (= (a2 i64) (l.add acc w))\n" + "      (= (i2 i64) (l.add i (i 8))) (= (go b1) (l.le i2 (i 4088))) (br go (lp i2 a2) (dn a2)))\n" + "    (block dn ((res i64)) (ret res)))\n" + "  (func si_iv_neg_keep ((b i64) (n i64) (i0 i64)) -> (i64) (attrs (effects read trap div noreturn) noguard no-tc)\n" + "    (block entry ((b i64) (n i64) (i0 i64)) (= (p ptr) (l.i64.to.ptr b)) (= (bad b1) (l.lt n (i 4168)))\n" + "      (br bad er ok))\n" + "    (block er () (ret (i -1)))\n" + "    (block ok () (= (lm i64) (l.sub n (i 8))) (jump (lp i0 (i 0))))\n" + "    (block lp ((i i64) (acc i64)) (attrs loop-header) (= (oob b1) (l.ugt i lm)) (br oob trp rd))\n" + "    (block trp () (attrs cold) (trap (sym bounds)))\n" + "    (block rd () (= (w i64) (l.load (type i64) p i)) (= (a2 i64) (l.add acc w))\n" + "      (= (i2 i64) (l.add i (i 8))) (= (go b1) (l.le i2 (i 4088))) (br go (lp i2 a2) (dn a2)))\n" + "    (block dn ((res i64)) (ret res)))\n" + "  (func si_ctz_nn ((b i64)) -> (i64) (attrs (effects read div) noguard no-tc)\n" + "    (block entry ((b i64)) (= (p ptr) (l.i64.to.ptr b)) (jump (lp (i 0))))\n" + "    (block lp ((off i64)) (attrs loop-header) (= (w i64) (l.load (type i64) p off))\n" + "      (= (ne b1) (l.ne w (i -1))) (br ne hit nxt))\n" + "    (block hit () (= (sh i64) (l.shl off (i 3))) (= (nw i64) (l.xor w (i -1)))\n" + "      (= (tz i64) (l.ctz nw)) (= (r i64) (l.add sh tz)) (jump (chk r)))\n" + "    (block nxt () (= (o2 i64) (l.add off (i 8))) (= (go b1) (l.le o2 (i 1016))) (br go (lp o2) miss))\n" + "    (block miss () (ret (i -3)))\n" + "    (block chk ((v i64)) (= (neg b1) (l.lt v (i 0))) (br neg miss (ok v)))\n" + "    (block ok ((v2 i64)) (ret v2)))\n" + "  (func si_gvn_le_jt ((x i64) (y i64)) -> (i64) (attrs (effects) noguard no-tc)\n" + "    (block entry ((x i64) (y i64)) (= (c0 b1) (l.le x (i 4064))) (br c0 b1 jn))\n" + "    (block b1 () (= (c1 b1) (l.eq y (i 0))) (br c1 ret0 jn))\n" + "    (block ret0 () (ret (i 0)))\n" + "    (block jn () (= (c2 b1) (l.le x (i 4064))) (br c2 t2 f2))\n" + "    (block t2 () (ret (i 1)))\n" + "    (block f2 () (ret (i 2))))\n" + "  (func si_scan_u4 ((b i64)) -> (i64) (attrs (effects read div) noguard no-tc)\n" + "    (block entry ((b i64)) (= (p ptr) (l.i64.to.ptr b)) (jump (hdr (i 0))))\n" + "    (block hdr ((g i64)) (attrs loop-header) (= (c b1) (l.le g (i 4064))) (br c body (dn (i -1))))\n" + "    (block body () (= (w0 i64) (l.load (type i64) p g)) (= (g1 i64) (l.add g (i 8)))\n" + "      (= (w1 i64) (l.load (type i64) p g1)) (= (o0 i64) (l.or w0 w1))\n" + "      (= (z b1) (l.eq o0 (i 0))) (br z lat hit))\n" + "    (block lat () (= (g2 i64) (l.add g (i 32))) (jump (hdr g2)))\n" + "    (block hit () (= (r1 i64) (l.add g (i 1))) (jump (dn r1)))\n" + "    (block dn ((r i64)) (ret r)))\n" + "  (func si_scan_vol_keep ((b i64)) -> (i64) (attrs (effects read div) noguard no-tc)\n" + "    (block entry ((b i64)) (= (p ptr) (l.i64.to.ptr b)) (jump (hdr (i 0))))\n" + "    (block hdr ((g i64)) (attrs loop-header) (= (c b1) (l.le g (i 4064))) (br c body (dn (i -1))))\n" + "    (block body () (= (w0 i64) (l.load (type i64) p g) (attr volatile t))\n" + "      (= (z b1) (l.eq w0 (i 0))) (br z lat hit))\n" + "    (block lat () (= (g2 i64) (l.add g (i 32))) (jump (hdr g2)))\n" + "    (block hit () (= (r1 i64) (l.add g (i 1))) (jump (dn r1)))\n" + "    (block dn ((r i64)) (ret r)))\n" + "  (func si_irred_keep ((b i64) (n i64) (f i64)) -> (i64) (attrs (effects read trap div noreturn) noguard no-tc)\n" + "    (block entry ((b i64) (n i64) (f i64)) (= (p ptr) (l.i64.to.ptr b)) (= (bad b1) (l.lt n (i 100)))\n" + "      (br bad er ok))\n" + "    (block er () (ret (i -1)))\n" + "    (block ok () (= (lm i64) (l.sub n (i 8))) (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header) (= (oob b1) (l.ugt i lm)) (br oob trp disp))\n" + "    (block trp () (attrs cold) (trap (sym bounds)))\n" + "    (block disp () (= (cf b1) (l.eq f (i 0))) (br cf (ba i) (bb (i 200))))\n" + "    (block ba ((x i64)) (= (lt10 b1) (l.lt x (i 10))) (br lt10 (bb (i 500)) (hdr x)))\n" + "    (block bb ((y i64)) (= (gt300 b1) (l.gt y (i 300))) (br gt300 (ba y) (dn y)))\n" + "    (block dn ((r i64)) (ret r)))\n" + "  (func si_same_tgt_keep ((c i64)) -> (i64) (attrs (effects) noguard no-tc)\n" + "    (block entry ((c i64)) (= (b b1) (l.eq c (i 0))) (br b (jn (i 0)) (jn (i 100))))\n" + "    (block jn ((x i64)) (= (lt b1) (l.lt x (i 10))) (br lt t1 f1))\n" + "    (block t1 () (ret (i 1)))\n" + "    (block f1 () (ret (i 2))))\n" + "  (func si_gvn_attr_keep ((x i64)) -> (i64) (attrs (effects) noguard no-tc)\n" + "    (block entry ((x i64)) (= (c1 b1) (l.le x (i 10)) (attr ct secret))\n" + "      (= (c2 b1) (l.le x (i 10)) (attr ct secret)) (br c1 b1 b2))\n" + "    (block b1 () (br c2 t1 f1))\n" + "    (block b2 () (ret (i 0)))\n" + "    (block t1 () (ret (i 1)))\n" + "    (block f1 () (ret (i 2)))))\n")

# Unit checks for signed 64-bit interval arithmetic overflow guards at +-2^62 and INT64_MIN/MAX.
# local
def xa_air_opt_st_srng_binop_checks():
    p62 = 4611686018427387904
    n62 = -4611686018427387904
    imax = 9223372036854775807
    imin = -9223372036854775808
    return [
        xa_air_opt_licm_st_check(
            al_equal(xa_air_opt_l_dp_srng_binop(None, cons(0, p62), cons(0, (p62 - 1))), cons(0, imax)),
            "srng-add-2p62-ok"
        ),
        xa_air_opt_licm_st_check(
            al_bool((xa_air_opt_l_dp_srng_binop(None, cons(0, p62), cons(0, p62)) is None)),
            "srng-add-2p62-ovf"
        ),
        xa_air_opt_licm_st_check(
            al_equal(xa_air_opt_l_dp_srng_binop(None, cons(n62, 0), cons(n62, 0)), cons(imin, 0)),
            "srng-add-n2p62-ok"
        ),
        xa_air_opt_licm_st_check(
            al_bool((xa_air_opt_l_dp_srng_binop(None, cons(imin, 0), cons(-1, 0)) is None)),
            "srng-add-imin-ovf"
        ),
        xa_air_opt_licm_st_check(
            al_equal(xa_air_opt_l_dp_srng_binop(True, cons(-1, -1), cons(imin, imin)), cons(imax, imax)),
            "srng-sub-imin-ok"
        ),
        xa_air_opt_licm_st_check(
            al_bool((xa_air_opt_l_dp_srng_binop(True, cons(0, 0), cons(imin, imin)) is None)),
            "srng-sub-imin-ovf"
        ),
        xa_air_opt_licm_st_check(
            al_bool((xa_air_opt_l_dp_srng_binop(True, cons(-2, 0), cons(0, imax)) is None)),
            "srng-sub-imax-ovf"
        ),
        xa_air_opt_licm_st_check(
            al_bool((xa_air_opt_l_dp_srng_binop(None, cons(10, 5), cons(0, 1)) is None)),
            "srng-inv-lo-hi-reject"
        )
    ]

# Regression checks for l.i64.to.ptr CSE, GVN l.le threading, loop-IV BCE/ctz proofs, and 4x scan unrolling.
def xa_air_opt_st_scan_iv_selftest():
    pr = xa_air_parse_str(xa_air_opt_st_scan_iv_src())
    if al_truthy(xa_air_err_p(pr)):
        return [("scan-iv-parse: " + str(tail(pr)))]
    else:
        m0 = tail(pr)
        v0 = xa_air_verify_mod_opts(m0, True)
        lo = xa_air_opt_l_mod(m0)
        m = (None if al_truthy(xa_air_err_p(lo)) else tail(lo))
        v1 = ([None, None] if (m is None) else xa_air_verify_mod_opts(m, True))
        f_cse = (None if (m is None) else xa_air_opt_st_find_fn(m, "si_i2p_cse"))
        f_sp = (None if (m is None) else xa_air_opt_st_find_fn(m, "si_i2p_sp"))
        f_bce = (None if (m is None) else xa_air_opt_st_find_fn(m, "si_iv_bce"))
        f_neg = (None if (m is None) else xa_air_opt_st_find_fn(m, "si_iv_neg_keep"))
        f_ctz = (None if (m is None) else xa_air_opt_st_find_fn(m, "si_ctz_nn"))
        f_gjt = (None if (m is None) else xa_air_opt_st_find_fn(m, "si_gvn_le_jt"))
        f_u4 = (None if (m is None) else xa_air_opt_st_find_fn(m, "si_scan_u4"))
        f_vol = (None if (m is None) else xa_air_opt_st_find_fn(m, "si_scan_vol_keep"))
        f_irr = (None if (m is None) else xa_air_opt_st_find_fn(m, "si_irred_keep"))
        f_same = (None if (m is None) else xa_air_opt_st_find_fn(m, "si_same_tgt_keep"))
        f_attr = (None if (m is None) else xa_air_opt_st_find_fn(m, "si_gvn_attr_keep"))
        return xa_air_opt_licm_st_fails(
            append(
                [
                    xa_air_opt_licm_st_check(al_bool((not (head(v0) is None))), "scan-iv-in-verify"),
                    xa_air_opt_licm_st_check(al_bool((not (head(v1) is None))), "scan-iv-out-verify"),
                    xa_air_opt_licm_st_check(
                        (
                            al_bool(al_num_eq(xa_air_opt_st_count_op(f_cse, "l.i64.to.ptr"), 1))
                            if al_truthy(f_cse)
                            else None
                        ),
                        "scan-iv-i2p-cse"
                    ),
                    xa_air_opt_licm_st_check(
                        (
                            al_bool(al_num_eq(xa_air_opt_st_count_op(f_sp, "l.i64.to.ptr"), 2))
                            if al_truthy(f_sp)
                            else None
                        ),
                        "scan-iv-i2p-sp-kept"
                    ),
                    xa_air_opt_licm_st_check(
                        (al_bool(al_num_eq(xa_air_opt_st_count_op(f_bce, "l.ugt"), 0)) if al_truthy(f_bce) else None),
                        "scan-iv-bce-folded"
                    ),
                    xa_air_opt_licm_st_check(
                        (al_bool(al_num_eq(xa_air_opt_st_count_op(f_neg, "l.ugt"), 1)) if al_truthy(f_neg) else None),
                        "scan-iv-neg-kept"
                    ),
                    xa_air_opt_licm_st_check(
                        (al_bool(al_num_eq(xa_air_opt_st_count_op(f_ctz, "l.lt"), 0)) if al_truthy(f_ctz) else None),
                        "scan-iv-ctz-nn-folded"
                    ),
                    xa_air_opt_licm_st_check(
                        (al_bool(al_num_eq(xa_air_opt_st_count_op(f_gjt, "l.le"), 1)) if al_truthy(f_gjt) else None),
                        "scan-iv-gvn-le-jt"
                    ),
                    xa_air_opt_licm_st_check(
                        (al_bool(al_num_eq(xa_air_opt_st_count_op(f_u4, "l.load"), 10)) if al_truthy(f_u4) else None),
                        "scan-iv-unroll4"
                    ),
                    xa_air_opt_licm_st_check(
                        (al_bool(al_num_eq(xa_air_opt_st_count_op(f_vol, "l.load"), 1)) if al_truthy(f_vol) else None),
                        "scan-iv-vol-kept"
                    ),
                    xa_air_opt_licm_st_check(
                        (al_bool(al_num_eq(xa_air_opt_st_count_op(f_irr, "l.ugt"), 1)) if al_truthy(f_irr) else None),
                        "scan-iv-irred-kept"
                    ),
                    xa_air_opt_licm_st_check(
                        (al_bool(al_num_eq(xa_air_opt_st_count_op(f_same, "l.lt"), 1)) if al_truthy(f_same) else None),
                        "scan-iv-same-tgt-kept"
                    ),
                    xa_air_opt_licm_st_check(
                        (al_bool(al_num_eq(xa_air_opt_st_count_op(f_attr, "l.le"), 2)) if al_truthy(f_attr) else None),
                        "scan-iv-gvn-attr-kept"
                    ),
                    xa_air_opt_licm_st_check(
                        al_equal(xa_be_x64_drop_dead_blks(
                            [[0, "fn"], [5, "e", 10], [4, 0, 1], [21], [4, 0, 99], [21], [0, 10], [4, 0, 2], [21]],
                            None
                        ), [[0, "fn"], [5, "e", 10], [4, 0, 1], [21], [0, 10], [4, 0, 2], [21]]),
                        "x64-ddb-unlabeled-bs"
                    ),
                    xa_air_opt_licm_st_check(
                        al_equal(xa_be_x64_drop_dead_blks(
                            [
                                [0, "fn"],
                                [5, "e", 100000],
                                [0, 1],
                                [4, 0, 1],
                                [21],
                                [4, 0, 99],
                                [21],
                                [0, 100000],
                                [4, 0, 2],
                                [21]
                            ],
                            None
                        ), [[0, "fn"], [5, "e", 100000], [0, 1], [4, 0, 1], [21], [0, 100000], [4, 0, 2], [21]]),
                        "x64-ddb-unlabeled-map"
                    ),
                    xa_air_opt_licm_st_check(
                        al_equal(xa_be_x64_drop_dead_blks(
                            [[0, "fn"], [4, 0, 1], [21], [0, 70000], [4, 0, 7], [21]],
                            map_put({}, 70000, True)
                        ), [[0, "fn"], [4, 0, 1], [21], [0, 70000], [4, 0, 7], [21]]),
                        "x64-ddb-ref0-kept"
                    ),
                    xa_air_opt_licm_st_check(
                        (
                            lambda p:
                                (
                                    lambda hm:
                                        (
                                            lambda fs:
                                                (
                                                    lambda fc:
                                                        (
                                                            lambda vr:
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                al_bool(al_num_eq(xa_air_opt_st_count_callee(fc, "m"), 0)) and
                                                                                al_bool(al_num_eq(xa_air_opt_st_count_callee(fc, "l"), 0))
                                                                            )
                                                                            if al_truthy(head(vr))
                                                                            else None
                                                                        )
                                                                        if (not (vr is None))
                                                                        else None
                                                                    )
                                                                    if (not (fc is None))
                                                                    else None
                                                                )
                                                        )((None if (fs is None) else xa_air_verify_mod(xa_air_mk_mod("o2fold", None, fs, None))))
                                                )((None if (fs is None) else xa_air_opt_st_find_fn_loop(fs, "c")))
                                        )((None if (hm is None) else xa_air_opt_h_inline_local_fns(xa_air_mod_funcs(hm), {})))
                                )((None if (head(p) is None) else tail(p)))
                        )(xa_air_parse_str(("(air-module o2fold " + "(func l ((a val) (b val)) -> (val) (attrs (effects trap) loop-opt) " + "(block e ((a val) (b val)) (= (a1 val) (h.check (kind fix) a)) (= (b1 val) (h.check (kind fix) b)) (jump b0 a1 b1)) " + "(block b0 ((p0 val) (p1 val)) (= (r val) (h.fx.add p0 p1)) (ret r))) " + "(func m ((x val) (y val)) -> (val) (attrs (effects trap) loop-opt) " + "(block e ((x val) (y val)) (= (x1 val) (h.check (kind fix) x)) (= (y1 val) (h.check (kind fix) y)) (jump b0 x1 y1)) " + "(block b0 ((q0 val) (q1 val)) (= (r val) (call (sym l) q0 q1)) (ret r))) " + "(func c ((z val)) -> (val) (attrs (effects trap) loop-opt) " + "(block e ((z val)) (= (k val) (h.const (i 7))) (jump b1)) " + "(block b1 () (= (k2 val) (h.refine k (fact fix))) (= (z2 val) (h.refine z (fact fix))) (= (r val) (call (sym m) k2 z2)) (ret r))))"))),
                        "o2-interpass-fold-3hop-verified"
                    )
                ],
                xa_air_opt_st_srng_binop_checks()
            ),
            append(xa_air_opt_su_selftest(), xa_air_opt_kd_selftest())
        )

# W13-C `wproof` revalidation regressions on in-memory AIR-L (clauses cannot be parsed): the certified site stays on
# its twin, and every weakening (another compared value, opposite polarity, another constant or peer, operand
# substitution, a kill or a hoist above the guard, a W3 clause outside a twin or with a wrong fact, a clause-less or
# address-taken worker) is demoted to the checked same-rep partner and rejected by the strict backstop; the AIR-L
# peer drop removes stale `len-of` facts. Returns the failing labels (nil when all pass).
def xa_air_wproof_selftest():
    site = "      (tailcall (sym __air_u_f) a b d))"
    w1 = [[0, "w12", cons(1, [cons(1, 1)])]]
    w2 = [[0, "w12", cons(2, [cons(1, 1)])]]
    tw = [cons(0, cons(1, [cons(1, 1)]))]
    f_ok = xa_air_wproof_st_fn(xa_air_wproof_st_src("s", "ok bad", "", site))
    f3 = xa_air_wproof_st_fn(xa_air_wproof_st_src("r1", "ok bad", "", site))
    w3 = [[0, "w3", cons(1, [cons(1, 1)])]]
    cs = [
        cons("pos", xa_air_wproof_st_case_p(f_ok, w1, None, True, None)),
        cons(
            "other-value",
            xa_air_wproof_st_case_p(
                xa_air_wproof_st_fn(xa_air_wproof_st_src("r1", "ok bad", "", site)),
                w1,
                None,
                None,
                "f"
            )
        ),
        cons(
            "polarity",
            xa_air_wproof_st_case_p(
                xa_air_wproof_st_fn(xa_air_wproof_st_src("s", "bad ok", "", site)),
                w1,
                None,
                None,
                "f"
            )
        ),
        cons("constant", xa_air_wproof_st_case_p(f_ok, w2, None, None, "f")),
        cons(
            "substitution",
            xa_air_wproof_st_case_p(
                xa_air_wproof_st_fn(xa_air_wproof_st_src("s", "ok bad", "", "      (tailcall (sym __air_u_f) b a d))")),
                w1,
                None,
                None,
                "f"
            )
        ),
        cons(
            "kill",
            xa_air_wproof_st_case_p(
                xa_air_wproof_st_fn(xa_air_wproof_st_src("s", "ok bad", "      (= (k val) (call (sym g) a))\n", site)),
                w1,
                None,
                None,
                "f"
            )
        ),
        cons(
            "no-clause",
            xa_air_wproof_st_case_p(
                xa_air_wproof_st_strip(xa_air_wproof_st_attach(f_ok, w1)),
                None,
                True,
                None,
                "f"
            )
        ),
        cons(
            "user-name",
            (
                lambda l:
                    (
                        al_equal(xa_air_wproof_st_callee(l, "ok"), "__air_u_f") and
                        al_bool((xa_air_wproof_verify_mod([f_ok], None) is None))
                    )
            )(xa_air_wproof_l_check(f_ok))
        ),
        cons("w3-twin", xa_air_wproof_st_case_p(xa_air_wproof_st_twin(f3, tw), w3, None, True, None)),
        cons("w3-checked", xa_air_wproof_st_case_p(f3, w3, None, None, "f")),
        cons("w3-constant", xa_air_wproof_st_case_p(xa_air_wproof_st_twin(f3, tw), w2, None, None, "f")),
        cons(
            "w3-peer",
            xa_air_wproof_st_case_p(
                xa_air_wproof_st_twin(f3, [cons(0, cons(1, [cons(2, 1)]))]),
                w3,
                None,
                None,
                "f"
            )
        ),
        cons(
            "partners",
            (
                al_equal(xa_air_wproof_partner("__air_u_f"), "f") and
                al_equal(xa_air_wproof_partner("__air_lamu_f_f64"), "__air_lam_f_f64")
            )
        ),
        cons(
            "u2",
            pairp(
                xa_air_wproof_verify_mod(
                    [
                        xa_air_wproof_st_fn(
                            xa_air_wproof_st_src(
                                "s",
                                "ok bad",
                                "      (= (k val) (l.sym.addr (sym __air_u_f)))\n",
                                "      (ret k))"
                            )
                        ),
                        xa_air_wproof_st_callee_twin()
                    ],
                    None
                )
            )
        ),
        cons(
            "cert-parse",
            al_bool((head(xa_air_parse_str(
                xa_air_wproof_st_src(
                    "s",
                    "ok bad",
                    "      (= (k val) (h.const (i 0)) (facts (cert (len-lin 1))))\n",
                    "      (ret k))"
                )
            )) is None))
        ),
        cons("bounds", xa_air_wproof_st_bounds_p()),
        cons("peer-drop", xa_air_wproof_st_peer_drop_p()),
        cons("ipa-partner", xa_air_wproof_ipa_st_p())
    ]
    return xa_air_wproof_st_fails(cs, None)

# Labels of the failing `(label . ok)` cases of `cs`.
def xa_air_wproof_st_fails(cs, acc):
    if (cs is None):
        return reverse(acc)
    elif al_truthy(tail(head(cs))):
        return xa_air_wproof_st_fails(tail(cs), acc)
    else:
        return xa_air_wproof_st_fails(tail(cs), cons(head(head(cs)), acc))

