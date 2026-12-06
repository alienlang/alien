# [Alien pure view (python) | 72 fns, 0 structs | 0 effectful]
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

# Container kind of an inline FBIP slow-path routine (the cold callee of a fused update site), else nil.
def xa_air_pwf_rt_kind(rtn):
    if (not stringp(rtn)):
        return None
    elif al_equal(rtn, "rt_fbip_i64_vec_set"):
        return sym("i64")
    elif al_equal(rtn, "rt_fbip_f64_vec_set"):
        return sym("f64")
    elif al_equal(rtn, "rt_fbip_i32_vec_set"):
        return sym("i32")
    elif al_equal(rtn, "rt_fbip_f32_vec_set"):
        return sym("f32")
    elif al_equal(rtn, "rt_fbip_u8_vec_set"):
        return sym("u8")
    elif al_truthy(string_eq_at(rtn, 0, "rt_fbip_strbuf_push_")):
        return sym("strbuf")
    else:
        return None

# Header subtag (`header & 248`) of a container kind.
def xa_air_pwf_subtag(k):
    if al_eq(k, sym("f64")):
        return 56
    elif al_eq(k, sym("f32")):
        return 88
    elif al_eq(k, sym("i64")):
        return 136
    elif al_eq(k, sym("i32")):
        return 184
    elif al_eq(k, sym("u8")):
        return 248
    elif al_eq(k, sym("strbuf")):
        return 208
    else:
        return -1

# Opcode string of an instruction (ops may be strings or symbols).
def xa_air_pwf_op(ins):
    o = xa_air_inst_op(ins)
    if stringp(o):
        return o
    else:
        return str(o)

# Single destination name of an instruction, else nil.
def xa_air_pwf_dst(ins):
    ds = xa_air_inst_dsts(ins)
    if (pairp(ds) and (tail(ds) is None)):
        return xa_air_v_dst_name(head(ds))
    else:
        return None

# SSA name of a `var` operand, else nil.
def xa_air_pwf_var(op):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        return xa_air_v_op_arg1(op)
    else:
        return None

# True when operand `op` is the immediate integer `k`.
def xa_air_pwf_imm_p(op, k):
    return (al_eq(xa_air_v_op_tag(op), sym("imm-i")) and al_equal(xa_air_v_op_arg1(op), k))

# Instructions that leave every proof intact: pure value computation, loads (including thread-context reads),
# plain stores and the inline ownership probes. Nothing here calls, allocates, reaches a GC safepoint, changes the
# thread context or an arena, or returns abnormally except by a noreturn trap.
def xa_air_pwf_safe_op_p(op):
    return (
        al_equal(op, "h.const") or
        (
            al_equal(op, "h.refine") or
            (
                al_equal(op, "l.add") or
                (
                    al_equal(op, "l.sub") or
                    (
                        al_equal(op, "l.mul") or
                        (
                            al_equal(op, "l.and") or
                            (
                                al_equal(op, "l.or") or
                                (
                                    al_equal(op, "l.xor") or
                                    (
                                        al_equal(op, "l.shl") or
                                        (
                                            al_equal(op, "l.shr") or
                                            (
                                                al_equal(op, "l.sar") or
                                                (
                                                    al_equal(op, "l.neg") or
                                                    (
                                                        al_equal(op, "l.not") or
                                                        (
                                                            al_equal(op, "l.add.ovf") or
                                                            (
                                                                al_equal(op, "l.sub.ovf") or
                                                                (
                                                                    al_equal(op, "l.mul.ovf") or
                                                                    (
                                                                        al_equal(op, "l.add.c") or
                                                                        (
                                                                            al_equal(op, "l.sub.c") or
                                                                            (
                                                                                al_equal(op, "l.mulh") or
                                                                                (
                                                                                    al_equal(op, "l.umulh") or
                                                                                    (
                                                                                        al_equal(op, "l.sdiv") or
                                                                                        (
                                                                                            al_equal(op, "l.srem") or
                                                                                            (
                                                                                                al_equal(op, "l.udiv") or
                                                                                                (
                                                                                                    al_equal(op, "l.urem") or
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
                                                                                                                                        (
                                                                                                                                            al_equal(op, "l.uge") or
                                                                                                                                            (
                                                                                                                                                al_equal(op, "l.select") or
                                                                                                                                                (
                                                                                                                                                    al_equal(op, "l.copy") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(op, "l.load") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(op, "l.loadx") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(op, "l.load.imm") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(op, "l.tc.load") or
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(op, "l.store") or
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(op, "l.storex") or
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(op, "l.fix.word") or
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(op, "l.val.bits") or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(op, "l.tag") or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(op, "l.untag") or
                                                                                                                                                                                            (
                                                                                                                                                                                                al_equal(op, "l.i64.to.ptr") or
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(op, "l.ptr.to.i64") or
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_equal(op, "l.ptr.add") or
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_equal(op, "l.trunc") or
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_equal(op, "l.zext") or
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    al_equal(op, "l.sext") or
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        al_equal(op, "l.fadd") or
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            al_equal(op, "l.fsub") or
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                al_equal(op, "l.fmul") or
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    al_equal(op, "l.fdiv") or
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        al_equal(op, "l.fsqrt") or
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            al_equal(op, "l.fma") or
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                al_equal(op, "l.fmsub") or
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    al_equal(op, "l.fcmp") or
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        al_equal(op, "l.cvt.i64.f64") or
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            al_equal(op, "l.cvt.f64.i64") or
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                al_equal(op, "l.cvt.f32.f64") or
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    al_equal(op, "l.cvt.f64.f32") or
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        al_equal(op, "l.bitcast") or
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            al_equal(op, "l.bits.f64") or
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                al_equal(op, "l.f64.bits") or
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    al_equal(op, "l.clz") or
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        al_equal(op, "l.ctz") or
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            al_equal(op, "l.popcnt") or
                                                                                                                                                                                                                                                                                            (al_equal(op, "l.bswap") or (al_equal(op, "l.rotr32") or al_equal(op, "l.nop")))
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
        )
    )

# True when instruction `ins` keeps every proof: an allowlisted op, or one of the inline TC-window probes.
def xa_air_pwf_safe_inst_p(ins):
    op = xa_air_pwf_op(ins)
    if al_equal(op, "call.rt"):
        rtn = xa_air_v_callee_name(xa_air_inst_args(ins))
        return (
            al_bool(al_num_eq(xa_list_len(xa_air_inst_args(ins)), 2)) and
            (al_equal(rtn, "rt_w1d_vec_writable") or al_equal(rtn, "rt_w1d_in_nursery"))
        )
    else:
        return xa_air_pwf_safe_op_p(op)

# Increment the use count of SSA name `n` in map `m`.
def xa_air_pwf_bump(m, n):
    c = m.get(n)
    return map_put(m, n, (1 if (c is None) else al_wrap((c + 1))))

# Count every `var` use in an operand worklist `stk` into map `m` (nested block-reference arguments, switch arms
# and any other list form included, so a count is never low).
def xa_air_pwf_use_stk(stk, m):
    if (stk is None):
        return m
    else:
        o = head(stk)
        if (not pairp(o)):
            return xa_air_pwf_use_stk(tail(stk), m)
        elif (al_eq(head(o), sym("var")) and pairp(tail(o))):
            return xa_air_pwf_use_stk(tail(stk), xa_air_pwf_bump(m, nth(1, o)))
        else:
            return xa_air_pwf_use_stk(xa_append_fast(o, tail(stk)), m)

# Use counts of the instructions `i..n-1` of one block into map `m`.
def xa_air_pwf_use_insts(insts, i, n, m):
    if (i >= n):
        return m
    else:
        return xa_air_pwf_use_insts(insts, al_wrap((i + 1)), n, xa_air_pwf_use_stk(xa_air_inst_args(xa_air_v_inst_at(insts, i)), m))

# Use counts (instruction and terminator operands) of the blocks `b..nb-1` into map `m`.
def xa_air_pwf_uses(blocks, b, nb, m):
    if (b >= nb):
        return m
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        m1 = xa_air_pwf_use_insts(insts, 0, xa_air_v_ninsts(insts), m)
        term = xa_air_blk_term(blk)
        return xa_air_pwf_uses(blocks, al_wrap((b + 1)), nb, (m1 if (term is None) else xa_air_pwf_use_stk(xa_air_term_args(term), m1)))

# Map every instruction destination of the blocks `b..nb-1` to `(block-index . instruction)`.
def xa_air_pwf_defs(blocks, b, nb, insts, i, m):
    if (i < xa_air_v_ninsts(insts)):
        ins = xa_air_v_inst_at(insts, i)
        d = xa_air_pwf_dst(ins)
        return xa_air_pwf_defs(blocks, b, nb, insts, al_wrap((i + 1)), (m if (d is None) else map_put(m, d, cons(al_wrap((b - 1)), ins))))
    elif (b >= nb):
        return m
    else:
        return xa_air_pwf_defs(blocks, al_wrap((b + 1)), nb, xa_air_blk_insts(al_vec_ref(blocks, b)), 0, m)

# Defining instruction of the SSA name in operand `op` when its opcode is `want`, else nil.
def xa_air_pwf_def_of(op, want, defs):
    n = xa_air_pwf_var(op)
    d = (None if (n is None) else defs.get(n))
    if (pairp(d) and al_equal(xa_air_pwf_op(tail(d)), want)):
        return tail(d)
    else:
        return None

# Record every `blk-ref` target named anywhere in operand worklist `stk` as irregular (reached by a transfer this
# pass does not model, so it never carries a proof).
def xa_air_pwf_irr_stk(stk, blkidx, m):
    if (stk is None):
        return m
    else:
        o = head(stk)
        if (not pairp(o)):
            return xa_air_pwf_irr_stk(tail(stk), blkidx, m)
        elif al_eq(head(o), sym("blk-ref")):
            t0 = blkidx.get(xa_air_v_op_arg1(o))
            return xa_air_pwf_irr_stk(cons(nth(2, o), tail(stk)), blkidx, (m if (t0 is None) else map_put(m, t0, True)))
        else:
            return xa_air_pwf_irr_stk(xa_append_fast(o, tail(stk)), blkidx, m)

# Regular `jump`/`br` edges of block `b` as `(target-index arm args)` (arm 0 = jump, 1/2 = br true/false), or nil.
def xa_air_pwf_edges(term, b, blkidx):
    top = ("" if (term is None) else str(xa_air_term_op(term)))
    targs = (None if (term is None) else xa_air_term_args(term))
    if (al_equal(top, "jump") and
        pairp(targs) and
        (tail(targs) is None) and
        al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref"))):
        return [[blkidx.get(xa_air_v_op_arg1(head(targs))), 0, xa_air_v_op_arg2(head(targs))]]
    elif (al_equal(top, "br") and
        al_num_eq(xa_list_len(targs), 3) and
        al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) and
        al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref"))):
        return [
            [blkidx.get(xa_air_v_op_arg1(nth(1, targs))), 1, xa_air_v_op_arg2(nth(1, targs))],
            [blkidx.get(xa_air_v_op_arg1(nth(2, targs))), 2, xa_air_v_op_arg2(nth(2, targs))]
        ]
    else:
        return None

# Add the regular in-edges of block `b` (`edges`) to predecessor map `pm` (target -> list of `(pred arm args)`).
def xa_air_pwf_add_preds(edges, b, pm):
    if (edges is None):
        return pm
    else:
        e = head(edges)
        tg = nth(0, e)
        old = pm.get(tg)
        return xa_air_pwf_add_preds(tail(edges), b, (
            pm
            if (tg is None)
            else map_put(pm, tg, cons([b, nth(1, e), nth(2, e)], (None if (old is None) else old)))
        ))

# Predecessor map and irregular-target set of the blocks `b..nb-1`: `(preds . irregular)`. Instruction operands that
# name blocks (case dispatch, catch entry) and terminators other than `jump`/`br` make their targets irregular.
def xa_air_pwf_cfg(blocks, b, nb, blkidx, pm, irr):
    if (b >= nb):
        return cons(pm, irr)
    else:
        blk = al_vec_ref(blocks, b)
        insts = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        edges = xa_air_pwf_edges(term, b, blkidx)
        irr1 = xa_air_pwf_irr_insts(insts, 0, xa_air_v_ninsts(insts), blkidx, irr)
        irr2 = (
            irr1
            if ((term is None) or pairp(edges))
            else xa_air_pwf_irr_stk(xa_air_term_args(term), blkidx, irr1)
        )
        return xa_air_pwf_cfg(blocks, al_wrap((b + 1)), nb, blkidx, xa_air_pwf_add_preds(edges, b, pm), irr2)

# Irregular targets named by the instruction operands `i..n-1` of one block.
def xa_air_pwf_irr_insts(insts, i, n, blkidx, irr):
    if (i >= n):
        return irr
    else:
        return xa_air_pwf_irr_insts(insts, al_wrap((i + 1)), n, blkidx, xa_air_pwf_irr_stk(xa_air_inst_args(xa_air_v_inst_at(insts, i)), blkidx, irr))

# The only `(pred arm args)` in-edge of block `b`, else nil.
def xa_air_pwf_sole_pred(preds, b):
    ps = preds.get(b)
    if (pairp(ps) and (tail(ps) is None)):
        return head(ps)
    else:
        return None

# Condition SSA name of block `blk`'s `br` when its true arm and its false arm (to block `fname`) carry no
# arguments, else nil.
def xa_air_pwf_br_cond(blk, fname):
    term = xa_air_blk_term(blk)
    targs = (None if (term is None) else xa_air_term_args(term))
    if ((not (term is None)) and
        al_equal(str(xa_air_term_op(term)), "br") and
        al_num_eq(xa_list_len(targs), 3) and
        al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) and
        al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref")) and
        (xa_air_v_op_arg2(nth(1, targs)) is None) and
        (xa_air_v_op_arg2(nth(2, targs)) is None) and
        al_equal(xa_air_v_op_arg1(nth(2, targs)), fname)):
        return xa_air_pwf_var(nth(0, targs))
    else:
        return None

# True when block `blk` ends in the update's `sandbox != 2` check: `br (l.ne (l.tc.load sandbox) 2) _ FAIL`.
def xa_air_pwf_sb_check_p(blk, fname, defs):
    c = xa_air_pwf_br_cond(blk, fname)
    ne = (None if (c is None) else xa_air_pwf_def_of([sym("var"), c], "l.ne", defs))
    nargs = (None if (ne is None) else xa_air_inst_args(ne))
    ld = (
        xa_air_pwf_def_of(nth(0, nargs), "l.tc.load", defs)
        if (al_num_eq(xa_list_len(nargs), 2) and al_truthy(xa_air_pwf_imm_p(nth(1, nargs), 2)))
        else None
    )
    largs = (None if (ld is None) else xa_air_inst_args(ld))
    return (
        al_bool(al_num_eq(xa_list_len(largs), 2)) and
        (
            al_eq(xa_air_v_op_tag(nth(0, largs)), sym("imm-type")) and
            (
                al_equal(str(xa_air_v_op_arg1(nth(0, largs))), "i64") and
                (
                    al_eq(xa_air_v_op_tag(nth(1, largs)), sym("imm-sym")) and
                    al_equal(str(xa_air_v_op_arg1(nth(1, largs))), "sandbox")
                )
            )
        )
    )

# True when block `blk` is one of the two subtag guards on `v` of `xa-air-h2l-emit-subtag-guard`, branching to FAIL
# otherwise: `which` 'tag is `((l.val.bits v) & 7) == 5`, 'sub is `((l.load i64 v -5) & 248) == want`.
def xa_air_pwf_guard_p(blk, fname, v, which, want, defs):
    c = xa_air_pwf_br_cond(blk, fname)
    eq_ins = (None if (c is None) else xa_air_pwf_def_of([sym("var"), c], "l.eq", defs))
    eargs = (None if (eq_ins is None) else xa_air_inst_args(eq_ins))
    and_ins = (
        xa_air_pwf_def_of(nth(0, eargs), "l.and", defs)
        if (al_num_eq(xa_list_len(eargs), 2) and al_truthy(xa_air_pwf_imm_p(nth(1, eargs), want)))
        else None
    )
    aargs = (None if (and_ins is None) else xa_air_inst_args(and_ins))
    src = (
        xa_air_pwf_def_of(nth(0, aargs), ("l.val.bits" if al_eq(which, sym("tag")) else "l.load"), defs)
        if (al_num_eq(xa_list_len(aargs), 2) and
            al_truthy(xa_air_pwf_imm_p(nth(1, aargs), (7 if al_eq(which, sym("tag")) else 248))))
        else None
    )
    sargs = (None if (src is None) else xa_air_inst_args(src))
    if (src is None):
        return None
    elif al_eq(which, sym("tag")):
        return al_equal(xa_air_pwf_var(nth(0, sargs)), v)
    else:
        return (
            (xa_air_pwf_imm_p(nth(2, sargs), -5) if al_equal(xa_air_pwf_var(nth(1, sargs)), v) else None)
            if al_num_eq(xa_list_len(sargs), 3)
            else None
        )

# Container kind of the update whose cold block `blk` calls an inline FBIP routine on `v`, else nil.
def xa_air_pwf_fail_kind(insts, i, n, v):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        args = xa_air_inst_args(ins)
        k = (
            xa_air_pwf_rt_kind(xa_air_v_callee_name(args))
            if al_equal(xa_air_pwf_op(ins), "call.rt")
            else None
        )
        if ((not (k is None)) and pairp(tail(args)) and al_equal(xa_air_pwf_var(nth(1, args)), v)):
            return k
        else:
            return xa_air_pwf_fail_kind(insts, al_wrap((i + 1)), n, v)

# Pure guard computations the rewrite may skip (it never skips a store, call or trapping op).
def xa_air_pwf_skip_op_p(ins):
    op = xa_air_pwf_op(ins)
    return (
        al_equal(op, "l.val.bits") or
        (
            al_equal(op, "l.and") or
            (
                al_equal(op, "l.eq") or
                (
                    al_equal(op, "l.ne") or
                    (
                        al_equal(op, "l.load") or
                        (
                            al_equal(op, "l.sub") or
                            (
                                al_equal(op, "h.const") or
                                (
                                    al_equal(op, "call.rt") and
                                    al_equal(xa_air_v_callee_name(xa_air_inst_args(ins)), "rt_w1d_vec_writable")
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# True when every instruction `i..n-1` of a skipped block is a pure guard computation whose value is used only
# inside the skipped blocks (`uses` counts the whole function, `lu` the skipped blocks).
def xa_air_pwf_skip_insts_ok_p(insts, i, n, uses, lu):
    if (i >= n):
        return True
    else:
        ins = xa_air_v_inst_at(insts, i)
        d = xa_air_pwf_dst(ins)
        return (
            (
                (
                    xa_air_pwf_skip_insts_ok_p(insts, al_wrap((i + 1)), n, uses, lu)
                    if al_equal(uses.get(d), lu.get(d))
                    else None
                )
                if (not (d is None))
                else None
            )
            if al_truthy(xa_air_pwf_skip_op_p(ins))
            else None
        )

# Use counts restricted to the blocks `bs` (instructions and terminators).
def xa_air_pwf_local_uses(blocks, bs, m):
    if (bs is None):
        return m
    else:
        blk = al_vec_ref(blocks, head(bs))
        insts = xa_air_blk_insts(blk)
        m1 = xa_air_pwf_use_insts(insts, 0, xa_air_v_ninsts(insts), m)
        return xa_air_pwf_local_uses(blocks, tail(bs), xa_air_pwf_use_stk(xa_air_term_args(xa_air_blk_term(blk)), m1))

# True when every block of `bs` passes `xa-air-pwf-skip-insts-ok-p`.
def xa_air_pwf_skip_ok_p(blocks, bs, uses, lu):
    if (bs is None):
        return True
    elif al_truthy((
        lambda insts:
            xa_air_pwf_skip_insts_ok_p(insts, 0, xa_air_v_ninsts(insts), uses, lu)
    )(xa_air_blk_insts(al_vec_ref(blocks, head(bs))))):
        return xa_air_pwf_skip_ok_p(blocks, tail(bs), uses, lu)
    else:
        return None

# Walk back from the probe block W through its subtag guards on `v` (when present) to the block H whose `br` checks
# `sandbox != 2`: every hop is a sole in-edge on a guard's true arm and every false arm reaches FAIL. Returns the
# site `(h w p f v kind guards)` when the skipped blocks are clean, else nil.
def xa_air_pwf_site_h(blocks, w, p, f, v, kind, preds, defs, uses):
    fname = xa_air_blk_name(al_vec_ref(blocks, f))
    e1 = xa_air_pwf_sole_pred(preds, w)
    x = (nth(0, e1) if (pairp(e1) and al_num_eq(nth(1, e1), 1)) else None)
    sub_p = (
        xa_air_pwf_guard_p(al_vec_ref(blocks, x), fname, v, sym("sub"), xa_air_pwf_subtag(kind), defs)
        if (not (x is None))
        else None
    )
    e2 = (xa_air_pwf_sole_pred(preds, x) if al_truthy(sub_p) else None)
    g1 = (
        nth(0, e2)
        if (pairp(e2) and
            al_num_eq(nth(1, e2), 1) and
            al_truthy(xa_air_pwf_guard_p(al_vec_ref(blocks, nth(0, e2)), fname, v, sym("tag"), 5, defs)))
        else None
    )
    e3 = (None if (g1 is None) else xa_air_pwf_sole_pred(preds, g1))
    h = (None if (x is None) else ((x if al_truthy(xa_air_pwf_sb_check_p(al_vec_ref(blocks, x), fname, defs)) else None) if (not al_truthy(sub_p)) else (nth(0, e3) if (pairp(e3) and
        al_num_eq(nth(1, e3), 1) and
        al_truthy(xa_air_pwf_sb_check_p(al_vec_ref(blocks, nth(0, e3)), fname, defs))) else None)))
    guards = ([g1, x] if al_truthy(sub_p) else None)
    skip = cons(w, guards)
    if ((not (h is None)) and
        (not al_num_eq(h, w)) and
        (not al_num_eq(h, p)) and
        al_truthy(xa_air_pwf_skip_ok_p(blocks, skip, uses, xa_air_pwf_local_uses(blocks, skip, {})))):
        return [h, w, p, f, v, kind, guards]
    else:
        return None

# Update site whose ownership probe ends block `w`: its last two instructions are `own = rt_w1d_vec_writable(obj)`,
# `c = own != 0` and its `br c P FAIL` reaches the in-place block P (W its sole predecessor) and the cold FAIL block
# that calls the update's FBIP routine on the same container. Returns the site record, else nil.
def xa_air_pwf_site(blocks, w, preds, defs, uses, blkidx):
    blk = al_vec_ref(blocks, w)
    insts = xa_air_blk_insts(blk)
    ni = xa_air_v_ninsts(insts)
    term = xa_air_blk_term(blk)
    targs = (None if (term is None) else xa_air_term_args(term))
    br_p = (
        al_bool((ni >= 2)) and
        (
            al_equal(str(xa_air_term_op(term)), "br") and
            (
                al_bool(al_num_eq(xa_list_len(targs), 3)) and
                (
                    al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) and
                    al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref"))
                )
            )
        )
    )
    own_ins = (xa_air_v_inst_at(insts, al_wrap((ni - 2))) if al_truthy(br_p) else None)
    tst_ins = (xa_air_v_inst_at(insts, al_wrap((ni - 1))) if al_truthy(br_p) else None)
    oargs = (xa_air_inst_args(own_ins) if al_truthy(br_p) else None)
    targs2 = (xa_air_inst_args(tst_ins) if al_truthy(br_p) else None)
    probe_p = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    al_equal(xa_air_pwf_var(nth(0, targs)), xa_air_pwf_dst(tst_ins))
                                    if al_truthy(xa_air_pwf_imm_p(nth(1, targs2), 0))
                                    else None
                                )
                                if al_equal(xa_air_pwf_var(nth(0, targs2)), xa_air_pwf_dst(own_ins))
                                else None
                            )
                            if al_num_eq(xa_list_len(targs2), 2)
                            else None
                        )
                        if al_equal(xa_air_pwf_op(tst_ins), "l.ne")
                        else None
                    )
                    if al_equal(xa_air_v_callee_name(oargs), "rt_w1d_vec_writable")
                    else None
                )
                if al_num_eq(xa_list_len(oargs), 2)
                else None
            )
            if al_equal(xa_air_pwf_op(own_ins), "call.rt")
            else None
        )
        if al_truthy(br_p)
        else None
    )
    sub_ins = (xa_air_pwf_def_of(nth(1, oargs), "l.sub", defs) if al_truthy(probe_p) else None)
    sargs = (None if (sub_ins is None) else xa_air_inst_args(sub_ins))
    vb_ins = (
        xa_air_pwf_def_of(nth(0, sargs), "l.val.bits", defs)
        if (al_num_eq(xa_list_len(sargs), 2) and al_truthy(xa_air_pwf_imm_p(nth(1, sargs), 5)))
        else None
    )
    v = (None if (vb_ins is None) else xa_air_pwf_var(head(xa_air_inst_args(vb_ins))))
    p = (None if (v is None) else blkidx.get(xa_air_v_op_arg1(nth(1, targs))))
    f = (None if (v is None) else blkidx.get(xa_air_v_op_arg1(nth(2, targs))))
    fins = (None if (f is None) else xa_air_blk_insts(al_vec_ref(blocks, f)))
    kind = (None if (f is None) else xa_air_pwf_fail_kind(fins, 0, xa_air_v_ninsts(fins), v))
    pe = (None if (kind is None) else xa_air_pwf_sole_pred(preds, p))
    if (pairp(pe) and
        al_num_eq(nth(0, pe), w) and
        (not al_num_eq(p, f)) and
        (xa_air_v_op_arg2(nth(1, targs)) is None) and
        (xa_air_v_op_arg2(nth(2, targs)) is None) and
        (xa_air_blk_params(al_vec_ref(blocks, p)) is None)):
        return xa_air_pwf_site_h(blocks, w, p, f, v, kind, preds, defs, uses)
    else:
        return None

# Update sites of the blocks `b..nb-1` (see `xa-air-pwf-site`).
def xa_air_pwf_sites(blocks, b, nb, preds, defs, uses, blkidx, acc):
    if (b >= nb):
        return acc
    else:
        s = xa_air_pwf_site(blocks, b, preds, defs, uses, blkidx)
        return xa_air_pwf_sites(blocks, al_wrap((b + 1)), nb, preds, defs, uses, blkidx, (acc if (s is None) else cons(s, acc)))

# True when some block of `b..nb-1` ends with an ownership probe and its test (the cheap pre-screen).
def xa_air_pwf_any_probe_p(blocks, b, nb):
    if (b >= nb):
        return None
    else:
        insts = xa_air_blk_insts(al_vec_ref(blocks, b))
        n = xa_air_v_ninsts(insts)
        ins = (xa_air_v_inst_at(insts, al_wrap((n - 2))) if (n >= 2) else None)
        if ((not (ins is None)) and
            al_equal(xa_air_pwf_op(ins), "call.rt") and
            al_equal(xa_air_v_callee_name(xa_air_inst_args(ins)), "rt_w1d_vec_writable")):
            return True
        else:
            return xa_air_pwf_any_probe_p(blocks, al_wrap((b + 1)), nb)

# Exit proofs of a block from its entry proofs: any instruction outside the allowlist drops them all (proofs are only
# ever added on edges, so the walk can stop there).
def xa_air_pwf_xfer(insts, i, n, st):
    if (i >= n):
        return st
    elif al_truthy(xa_air_pwf_safe_inst_p(xa_air_v_inst_at(insts, i))):
        return xa_air_pwf_xfer(insts, al_wrap((i + 1)), n, st)
    else:
        return {}

# Proofs on the in-edge `(pred arm args)`: the predecessor's exit proofs, plus the site container proven of its kind
# on the in-place (true) arm of a site's probe block.
def xa_air_pwf_edge_st(e, exits, wsite):
    p = nth(0, e)
    st = exits.get(p)
    site = wsite.get(p)
    if (st is None):
        return {}
    elif (pairp(site) and al_num_eq(nth(1, e), 1)):
        return map_put(st, nth(4, site), cons(nth(5, site), True))
    else:
        return st

# Edge states of the in-edges `es`, in order.
def xa_air_pwf_edge_sts(es, exits, wsite, acc):
    if (es is None):
        return reverse(acc)
    else:
        return xa_air_pwf_edge_sts(tail(es), exits, wsite, cons(xa_air_pwf_edge_st(head(es), exits, wsite), acc))

# True when every edge state of `sts` maps key `k` to proof `pv`.
def xa_air_pwf_all_same_p(sts, k, pv):
    if (sts is None):
        return True
    elif al_equal(head(sts).get(k), pv):
        return xa_air_pwf_all_same_p(tail(sts), k, pv)
    else:
        return None

# Keys of `ks` whose proof in `st0` is identical in every other edge state `sts`, added to `acc`.
def xa_air_pwf_meet_keys(ks, st0, sts, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        return xa_air_pwf_meet_keys(tail(ks), st0, sts, (map_put(acc, k, st0.get(k)) if al_truthy(xa_air_pwf_all_same_p(sts, k, st0.get(k))) else acc))

# Proof on in-edge `e` (edge state `st`) of the join value `j`: argument `j` of the edge for a parameter index (only
# `var` arguments carry one), the value itself for an SSA name that flows into the join unchanged.
def xa_air_pwf_arg_proof(e, j, st):
    if stringp(j):
        return st.get(j)
    else:
        a = nth(j, nth(2, e))
        if al_eq(xa_air_v_op_tag(a), sym("var")):
            return st.get(xa_air_v_op_arg1(a))
        else:
            return None

# Mode of a join value (`xa-air-pwf-arg-proof`) from its per-edge proofs: `(yes kind)` when proven of one kind on every edge,
# `(flag kind)` when proven or flagged of one kind on some edges, else nil.
def xa_air_pwf_param_mode(es, sts, j, kind, all_yes, any):
    if (es is None):
        if (al_truthy(any) and al_truthy(all_yes)):
            return [sym("yes"), kind]
        elif al_truthy(any):
            return [sym("flag"), kind]
        else:
            return None
    else:
        pf = xa_air_pwf_arg_proof(head(es), j, head(sts))
        if (pf is None):
            return xa_air_pwf_param_mode(tail(es), tail(sts), j, kind, None, any)
        elif (al_truthy(any) and (not al_eq(head(pf), kind))):
            return None
        else:
            return xa_air_pwf_param_mode(tail(es), tail(sts), j, head(pf), (al_eq(tail(pf), True) if al_truthy(all_yes) else None), True)

# Edge arguments `((edge-key . operand) ...)` of a new flag for join value `j` of kind `kind`: 1 when the edge proves
# the container, the incoming flag when it flags it, else 0.
def xa_air_pwf_flag_args(es, sts, j, kind, acc):
    if (es is None):
        return acc
    else:
        e = head(es)
        pf = xa_air_pwf_arg_proof(e, j, head(sts))
        op = ([sym("imm-i"), 0] if ((pf is None) or (not al_eq(head(pf), kind))) else ([sym("imm-i"), 1] if al_eq(tail(pf), True) else [sym("var"), tail(pf)]))
        return xa_air_pwf_flag_args(tail(es), tail(sts), j, kind, cons(cons(xa_air_pwf_ekey(nth(0, e), nth(1, e)), op), acc))

# Edge key of arm `arm` (0 jump, 1/2 br true/false) of block `p`.
def xa_air_pwf_ekey(p, arm):
    return (str(p) + (":" + str(arm)))

# Fresh name `pfx<n>` unused by the function's value table and block index; `fl` is `(n flags valtbl blkidx)`.
# Returns `(name . fl)`.
def xa_air_pwf_fresh(pfx, fl):
    nm = (pfx + str(nth(0, fl)))
    fl1 = [al_wrap((nth(0, fl) + 1)), nth(1, fl), nth(2, fl), nth(3, fl)]
    if ((not ((nth(2, fl)).get(nm) is None)) or (not ((nth(3, fl)).get(nm) is None))):
        return xa_air_pwf_fresh(pfx, fl1)
    else:
        return cons(nm, fl1)

# Proofs of the parameters `params` (from index `j`) of join `b` added to `st`, creating flags as needed: `(st . fl)`.
def xa_air_pwf_join_params(b, params, j, es, sts, st, fl):
    if (params is None):
        return cons(st, fl)
    else:
        q = head(params)
        mode = (
            xa_air_pwf_param_mode(es, sts, j, None, True, None)
            if al_equal(str(xa_air_v_param_type(q)), "val")
            else None
        )
        if (mode is None):
            return xa_air_pwf_join_params(b, tail(params), al_wrap((j + 1)), es, sts, st, fl)
        elif al_eq(head(mode), sym("yes")):
            return xa_air_pwf_join_params(b, tail(params), al_wrap((j + 1)), es, sts, map_put(st, xa_air_v_param_name(q), cons(nth(1, mode), True)), fl)
        else:
            nf = xa_air_pwf_new_flag(b, j, mode, es, sts, fl)
            return xa_air_pwf_join_params(b, tail(params), al_wrap((j + 1)), es, sts, map_put(st, xa_air_v_param_name(q), cons(nth(1, mode), head(nf))), tail(nf))

# New flag for join value `j` (parameter index or SSA name) of block `b` in mode `mode`: `(name . fl)`.
def xa_air_pwf_new_flag(b, j, mode, es, sts, fl):
    nr = xa_air_pwf_fresh("pwf_", fl)
    fl1 = tail(nr)
    rec = [head(nr), b, nth(1, mode), xa_air_pwf_flag_args(es, sts, j, nth(1, mode), None)]
    return cons(head(nr), [nth(0, fl1), cons(rec, nth(1, fl1)), nth(2, fl1), nth(3, fl1)])

# Proofs of the values `ks` that reach join `b` unchanged but with differing proofs on its edges, added to `st`: a
# value proven or flagged with one kind on some edges gets a fresh flag. Returns `(st . fl)`.
def xa_air_pwf_join_vals(b, ks, es, sts, st, fl):
    if (ks is None):
        return cons(st, fl)
    else:
        mode = xa_air_pwf_param_mode(es, sts, head(ks), None, True, None)
        if (pairp(mode) and al_eq(head(mode), sym("flag"))):
            nf = xa_air_pwf_new_flag(b, head(ks), mode, es, sts, fl)
            return xa_air_pwf_join_vals(b, tail(ks), es, sts, map_put(st, head(ks), cons(nth(1, mode), head(nf))), tail(nf))
        else:
            return xa_air_pwf_join_vals(b, tail(ks), es, sts, st, fl)

# Keys of the edge states `sts` missing from `base` (the values whose proofs differ between the edges).
def xa_air_pwf_cand_keys(sts, base, acc):
    if (sts is None):
        return acc
    else:
        return xa_air_pwf_cand_keys(tail(sts), base, xa_air_pwf_cand_add(map_keys(head(sts)), base, acc))

# Add the keys of `ks` missing from `base` to the set `acc`.
def xa_air_pwf_cand_add(ks, base, acc):
    if (ks is None):
        return acc
    elif (head(ks) in base):
        return xa_air_pwf_cand_add(tail(ks), base, acc)
    else:
        return xa_air_pwf_cand_add(tail(ks), base, map_put(acc, head(ks), True))

# Entry proofs of the non-barrier join `b` (in-edges `es`) and the flags it creates: `(st . fl)`. A value proven
# identically on every edge keeps its proof; one proven or flagged on only some edges, and every container
# parameter with a proof on some edge, gets a flag instead.
def xa_air_pwf_join(b, params, es, exits, wsite, fl):
    sts = xa_air_pwf_edge_sts(es, exits, wsite, None)
    st0 = head(sts)
    base = xa_air_pwf_meet_keys(map_keys(st0), st0, tail(sts), {})
    vr = xa_air_pwf_join_vals(b, map_keys(xa_air_pwf_cand_keys(sts, base, {})), es, sts, base, fl)
    return xa_air_pwf_join_params(b, params, 0, es, sts, head(vr), tail(vr))

# True when some in-edge of `es` comes from a block that is unreachable or not strictly earlier in reverse
# post-order than the block of rank `rb` (a retreating edge into a cycle header).
def xa_air_pwf_retreat_p(es, rb, rn):
    if (es is None):
        return None
    elif al_truthy((
        lambda rp:
            (al_bool((rp is None)) or (al_bool((rb is None)) or al_bool((rp >= rb))))
    )(xa_air_opt_rn_get(rn, nth(0, head(es))))):
        return True
    else:
        return xa_air_pwf_retreat_p(tail(es), rb, rn)

# Barrier blocks start with no proofs: the entry, exception handlers, targets of unmodelled transfers and cycle
# headers (where the ACR preemption pass later inserts its GC-safepoint poll).
def xa_air_pwf_barrier_p(b, blk, es, irr, rn):
    return (
        True
        if al_num_eq(b, 0)
        else (
            True
            if (es is None)
            else (
                True
                if (b in irr)
                else al_or(
                    xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"),
                    lambda: xa_air_pwf_retreat_p(es, xa_air_opt_rn_get(rn, b), rn)
                )
            )
        )
    )

# Forward proof walk over the blocks of `rpo` (reverse post-order): `(exits . fl)`, `exits` mapping each walked
# block to the proofs at the end of its instructions.
def xa_air_pwf_walk(rpo, blocks, preds, irr, rn, wsite, exits, fl):
    if (rpo is None):
        return cons(exits, fl)
    else:
        b = head(rpo)
        blk = al_vec_ref(blocks, b)
        es = preds.get(b)
        jr = (
            cons({}, fl)
            if al_truthy(xa_air_pwf_barrier_p(b, blk, es, irr, rn))
            else xa_air_pwf_join(b, xa_air_blk_params(blk), es, exits, wsite, fl)
        )
        insts = xa_air_blk_insts(blk)
        st = xa_air_pwf_xfer(insts, 0, xa_air_v_ninsts(insts), head(jr))
        return xa_air_pwf_walk(tail(rpo), blocks, preds, irr, rn, wsite, map_put(exits, b, st), tail(jr))

# Rewrite decisions `(site . proof)` of the sites whose container is proven of the site's kind at the end of their
# check block H: proof t (H's checks are redundant) or the flag that proves it.
def xa_air_pwf_decide(sites, exits, acc):
    if (sites is None):
        return acc
    else:
        s = head(sites)
        st = exits.get(nth(0, s))
        pf = (None if (st is None) else st.get(nth(4, s)))
        return xa_air_pwf_decide(tail(sites), exits, (cons(cons(s, tail(pf)), acc) if (pairp(pf) and al_eq(head(pf), nth(5, s))) else acc))

# Map from probe block index to its site.
def xa_air_pwf_wsite(sites, m):
    if (sites is None):
        return m
    else:
        return xa_air_pwf_wsite(tail(sites), map_put(m, nth(1, head(sites)), head(sites)))

# Map from flag name to its record `(name block kind edge-args)`.
def xa_air_pwf_flag_map(recs, m):
    if (recs is None):
        return m
    else:
        return xa_air_pwf_flag_map(tail(recs), map_put(m, nth(0, head(recs)), head(recs)))

# Flag names the decisions test, consed onto `acc`.
def xa_air_pwf_dec_flags(decs, acc):
    if (decs is None):
        return acc
    elif stringp(tail(head(decs))):
        return xa_air_pwf_dec_flags(tail(decs), cons(tail(head(decs)), acc))
    else:
        return xa_air_pwf_dec_flags(tail(decs), acc)

# Incoming flags forwarded by the edge arguments `args`, consed onto `acc`.
def xa_air_pwf_arg_flags(args, acc):
    if (args is None):
        return acc
    else:
        o = tail(head(args))
        return xa_air_pwf_arg_flags(tail(args), (cons(xa_air_v_op_arg1(o), acc) if al_eq(xa_air_v_op_tag(o), sym("var")) else acc))

# Close the flags of `work` over the incoming flags their edge arguments forward: map name -> t.
def xa_air_pwf_need(work, fm, need):
    if (work is None):
        return need
    elif (head(work) in need):
        return xa_air_pwf_need(tail(work), fm, need)
    else:
        return xa_air_pwf_need(xa_air_pwf_arg_flags(nth(3, fm.get(head(work))), tail(work)), fm, map_put(need, head(work), True))

# Needed flag records grouped by their join block: map block -> records (one fixed order for params and arguments).
def xa_air_pwf_bflags(recs, need, m):
    if (recs is None):
        return m
    elif (nth(0, head(recs)) in need):
        r = head(recs)
        old = m.get(nth(1, r))
        return xa_air_pwf_bflags(tail(recs), need, map_put(m, nth(1, r), cons(r, (None if (old is None) else old))))
    else:
        return xa_air_pwf_bflags(tail(recs), need, m)

# Value of key `k` in association list `al` as its `(k . v)` cell, else nil.
def xa_air_pwf_assoc(k, al):
    if (al is None):
        return None
    elif al_equal(head(head(al)), k):
        return head(al)
    else:
        return xa_air_pwf_assoc(k, tail(al))

# Flag arguments of the records `recs` on the edge `key` (0 when the edge was not recorded).
def xa_air_pwf_rec_args(recs, key, acc):
    if (recs is None):
        return reverse(acc)
    else:
        a = xa_air_pwf_assoc(key, nth(3, head(recs)))
        return xa_air_pwf_rec_args(tail(recs), key, cons(([sym("imm-i"), 0] if (a is None) else tail(a)), acc))

# Block reference `ref` (arm `arm` of block `p`) with the flag arguments of its target appended.
def xa_air_pwf_ref_args(ref, p, arm, blkidx, bflags):
    tg = blkidx.get(xa_air_v_op_arg1(ref))
    recs = (None if (tg is None) else bflags.get(tg))
    if (recs is None):
        return ref
    else:
        return [
            sym("blk-ref"),
            xa_air_v_op_arg1(ref),
            xa_append_fast(xa_air_v_op_arg2(ref), xa_air_pwf_rec_args(recs, xa_air_pwf_ekey(p, arm), None))
        ]

# Block `p` with flag arguments on its `jump`/`br` edges and flag parameters for its own needed flags.
def xa_air_pwf_rw_block(blk, p, blkidx, bflags):
    term = xa_air_blk_term(blk)
    targs = (None if (term is None) else xa_air_term_args(term))
    top = ("" if (term is None) else str(xa_air_term_op(term)))
    reg_p = pairp(xa_air_pwf_edges(term, p, blkidx))
    nargs = (targs if (not al_truthy(reg_p)) else ([xa_air_pwf_ref_args(head(targs), p, 0, blkidx, bflags)] if al_equal(top, "jump") else [
        head(targs),
        xa_air_pwf_ref_args(nth(1, targs), p, 1, blkidx, bflags),
        xa_air_pwf_ref_args(nth(2, targs), p, 2, blkidx, bflags)
    ]))
    recs = bflags.get(p)
    params = (
        xa_air_blk_params(blk)
        if (recs is None)
        else xa_append_fast(xa_air_blk_params(blk), xa_air_pwf_flag_params(recs, None))
    )
    if ((recs is None) and al_equal(nargs, targs)):
        return blk
    else:
        return xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            params,
            xa_air_blk_insts(blk),
            (
                xa_air_mk_term(xa_air_term_op(term), nargs, xa_air_term_src(term), xa_air_term_attrs(term))
                if al_truthy(reg_p)
                else term
            ),
            xa_air_blk_attrs(blk)
        )

# i64 flag parameters of the records `recs`.
def xa_air_pwf_flag_params(recs, acc):
    if (recs is None):
        return reverse(acc)
    else:
        return xa_air_pwf_flag_params(tail(recs), cons([nth(0, head(recs)), "i64", None], acc))

# Rewrite the blocks `b..nb-1` (`xa-air-pwf-rw-block`) into a list.
def xa_air_pwf_rw_blocks(blocks, b, nb, blkidx, bflags, acc):
    if (b >= nb):
        return reverse(acc)
    else:
        return xa_air_pwf_rw_blocks(blocks, al_wrap((b + 1)), nb, blkidx, bflags, cons(xa_air_pwf_rw_block(al_vec_ref(blocks, b), b, blkidx, bflags), acc))

# Instructions `i..n-1` of `insts` followed by the list `tail`, as a vector.
def xa_air_pwf_take(insts, i, n, tail_2, acc):
    if (i >= n):
        return xa_air_list_to_vec(xa_rev_prepend(acc, tail_2))
    else:
        return xa_air_pwf_take(insts, al_wrap((i + 1)), n, tail_2, cons(xa_air_v_inst_at(insts, i), acc))

# Number of trailing instructions of H that form its single-use sandbox check (`s = tc.load sandbox; c = s != 2`,
# or just `c`): those move into the check block H2 (or die with H's checks).
def xa_air_pwf_sb_tail(insts, c, uses):
    n = xa_air_v_ninsts(insts)
    last = (xa_air_v_inst_at(insts, al_wrap((n - 1))) if (n > 0) else None)
    c_p = (
        al_bool((not (last is None))) and
        (al_equal(xa_air_pwf_dst(last), c) and al_equal(uses.get(c), 1))
    )
    prev = (xa_air_v_inst_at(insts, al_wrap((n - 2))) if (al_truthy(c_p) and (n > 1)) else None)
    s = (None if (prev is None) else xa_air_pwf_dst(prev))
    if (not al_truthy(c_p)):
        return 0
    elif ((not (s is None)) and
        al_equal(xa_air_pwf_op(prev), "l.tc.load") and
        al_equal(uses.get(s), 1) and
        al_equal(xa_air_pwf_var(head(xa_air_inst_args(last))), s)):
        return 2
    else:
        return 1

# Apply one decision to its check block H (read from the rewritten blocks `bv`): H's checks become
# `br (flag == 0) H2 P` (P on the false arm, so the proven path is the fall-through) with the new block H2 (block
# index `nid`) holding H's sandbox check and original terminator, or a plain `jump P` for a proof t. Returns
# `(fl new-h h2-or-nil)`.
def xa_air_pwf_rw_site(dec, bv, uses, fl, nid):
    s = head(dec)
    h = nth(0, s)
    hb = al_vec_ref(bv, h)
    insts = xa_air_blk_insts(hb)
    n = xa_air_v_ninsts(insts)
    term = xa_air_blk_term(hb)
    k = xa_air_pwf_sb_tail(insts, xa_air_pwf_var(head(xa_air_term_args(term))), uses)
    pref = [sym("blk-ref"), xa_air_blk_name(al_vec_ref(bv, nth(2, s))), None]
    if al_eq(tail(dec), True):
        return [
            fl,
            xa_air_mk_blk(
                h,
                xa_air_blk_name(hb),
                xa_air_blk_params(hb),
                xa_air_pwf_take(insts, 0, al_wrap((n - k)), None, None),
                xa_air_mk_term("jump", [pref], xa_air_term_src(term), None),
                xa_air_blk_attrs(hb)
            ),
            None
        ]
    else:
        tr = xa_air_pwf_fresh("pwt_", fl)
        br = xa_air_pwf_fresh("pwfb_", tail(tr))
        tst = xa_air_mk_inst(
            [[head(tr), "b1"]],
            "l.eq",
            [[sym("var"), tail(dec)], [sym("imm-i"), 0]],
            None,
            None,
            None
        )
        return [
            tail(br),
            xa_air_mk_blk(
                h,
                xa_air_blk_name(hb),
                xa_air_blk_params(hb),
                xa_air_pwf_take(insts, 0, al_wrap((n - k)), [tst], None),
                xa_air_mk_term(
                    "br",
                    [[sym("var"), head(tr)], [sym("blk-ref"), head(br), None], pref],
                    xa_air_term_src(term),
                    None
                ),
                xa_air_blk_attrs(hb)
            ),
            xa_air_mk_blk(
                nid,
                head(br),
                None,
                xa_air_pwf_take(insts, al_wrap((n - k)), n, None, None),
                term,
                None
            )
        ]

# Apply every decision: `(fl hmap extra)` with `hmap` mapping each check block index to its new block and `extra`
# the new H2 blocks (reverse order, indices from `nid`).
def xa_air_pwf_rw_sites(decs, bv, uses, fl, hmap, extra, nid):
    if (decs is None):
        return [fl, hmap, extra]
    else:
        r = xa_air_pwf_rw_site(head(decs), bv, uses, fl, nid)
        return xa_air_pwf_rw_sites(tail(decs), bv, uses, nth(0, r), map_put(hmap, nth(0, head(head(decs))), nth(1, r)), (extra if (nth(2, r) is None) else cons(nth(2, r), extra)), (nid if (nth(2, r) is None) else al_wrap((nid + 1))))

# Final block list: each block of `bv` (or its rewritten check block from `hmap`) followed by the new H2 blocks.
def xa_air_pwf_assemble(bv, i, nb, hmap, extra, acc):
    if (i >= nb):
        return xa_air_list_to_vec(xa_rev_prepend(acc, reverse(extra)))
    else:
        nbk = hmap.get(i)
        return xa_air_pwf_assemble(bv, al_wrap((i + 1)), nb, hmap, extra, cons((al_vec_ref(bv, i) if (nbk is None) else nbk), acc))

# Run the pass on a function that has at least one ownership probe: sites, proof walk, decisions, needed flags and
# the rewrite (followed by the CFG cleanup when a proof made a site's checks unreachable).
def xa_air_pwf_run(fn, blocks, nb):
    blkidx = xa_air_fn_blkidx(fn)
    cfg = xa_air_pwf_cfg(blocks, 0, nb, blkidx, {}, {})
    preds = head(cfg)
    defs = xa_air_pwf_defs(blocks, 0, nb, None, 0, {})
    uses = xa_air_pwf_uses(blocks, 0, nb, {})
    sites = xa_air_pwf_sites(blocks, 0, nb, preds, defs, uses, blkidx, None)
    rr = (None if (sites is None) else xa_air_opt_blks_rpo(blocks, blkidx))
    wr = (
        None
        if (sites is None)
        else xa_air_pwf_walk(head(rr), blocks, preds, tail(cfg), tail(rr), xa_air_pwf_wsite(sites, {}), {}, [0, None, xa_air_fn_valtbl(fn), blkidx])
    )
    decs = (None if (wr is None) else xa_air_pwf_decide(sites, head(wr), None))
    if (decs is None):
        return fn
    else:
        fl = tail(wr)
        need = xa_air_pwf_need(xa_air_pwf_dec_flags(decs, None), xa_air_pwf_flag_map(nth(1, fl), {}), {})
        bv = xa_air_list_to_vec(xa_air_pwf_rw_blocks(blocks, 0, nb, blkidx, xa_air_pwf_bflags(nth(1, fl), need, {}), None))
        sr = xa_air_pwf_rw_sites(decs, bv, uses, fl, {}, None, nb)
        fn1 = xa_air_opt_rebuild_fn(fn, xa_air_pwf_assemble(bv, 0, nb, nth(1, sr), nth(2, sr), None))
        if al_truthy(xa_air_pwf_any_elim_p(decs)):
            return xa_air_opt_l_cfg_dce(fn1)
        else:
            return fn1

# True when some decision is a proof t (a site whose checks the rewrite bypasses entirely).
def xa_air_pwf_any_elim_p(decs):
    if (decs is None):
        return None
    elif al_eq(tail(head(decs)), True):
        return True
    else:
        return xa_air_pwf_any_elim_p(tail(decs))

# Thread writable-container proofs between the chained inline FBIP updates of AIR-L function `fn` (see the module
# header). A function without an ownership probe is returned unchanged after one cheap scan.
def xa_air_opt_pwf_fn(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = (al_len(blocks) if vecp(blocks) else 0)
    if ((nb < 4) or (not al_truthy(xa_air_pwf_any_probe_p(blocks, 0, nb)))):
        return fn
    else:
        return xa_air_pwf_run(fn, blocks, nb)

