// [Alien pure view (rust) | 133 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Container kind of an inline FBIP slow-path routine (the cold callee of a fused update site), else nil.
pub fn xa_air_pwf_rt_kind(rtn: Val) -> Val {
    if (!stringp(rtn)) {
        None
    } else if (rtn == "rt_fbip_i64_vec_set") {
        sym("i64")
    } else if (rtn == "rt_fbip_f64_vec_set") {
        sym("f64")
    } else if (rtn == "rt_fbip_i32_vec_set") {
        sym("i32")
    } else if (rtn == "rt_fbip_f32_vec_set") {
        sym("f32")
    } else if (rtn == "rt_fbip_u8_vec_set") {
        sym("u8")
    } else if al_truthy(&(string_eq_at(rtn, 0, "rt_fbip_strbuf_push_"))) {
        sym("strbuf")
    } else {
        None
    }
}

/// Header subtag (`header & 248`) of a container kind.
pub fn xa_air_pwf_subtag(k: Val) -> Val {
    if al_eq(k, sym("f64")) {
        56
    } else if al_eq(k, sym("f32")) {
        88
    } else if al_eq(k, sym("i64")) {
        136
    } else if al_eq(k, sym("i32")) {
        184
    } else if al_eq(k, sym("u8")) {
        248
    } else if al_eq(k, sym("strbuf")) {
        208
    } else {
        -1
    }
}

/// Opcode string of an instruction (ops may be strings or symbols).
pub fn xa_air_pwf_op(ins: Val) -> Val {
    let o = xa_air_inst_op(ins);
    if stringp(o) {
        o
    } else {
        o.to_string()
    }
}

/// Single destination name of an instruction, else nil.
pub fn xa_air_pwf_dst(ins: Val) -> Val {
    let ds = xa_air_inst_dsts(ins);
    if (pairp(ds) && tail(ds).is_none()) {
        xa_air_v_dst_name(head(ds))
    } else {
        None
    }
}

/// SSA name of a `var` operand, else nil.
pub fn xa_air_pwf_var(op: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        xa_air_v_op_arg1(op)
    } else {
        None
    }
}

/// True when operand `op` is the immediate integer `k`.
pub fn xa_air_pwf_imm_p(op: Val, k: Val) -> Val {
    (al_eq(xa_air_v_op_tag(op), sym("imm-i")) && (xa_air_v_op_arg1(op) == k))
}

/// Instructions that leave every proof intact: pure value computation, loads (including thread-context reads),
/// plain stores and the inline ownership probes. Nothing here calls, allocates, reaches a GC safepoint, changes the
/// thread context or an arena, or returns abnormally except by a noreturn trap.
pub fn xa_air_pwf_safe_op_p(op: Val) -> Val {
    (
        (op == "h.const") ||
        (
            (op == "h.refine") ||
            (
                (op == "l.add") ||
                (
                    (op == "l.sub") ||
                    (
                        (op == "l.mul") ||
                        (
                            (op == "l.and") ||
                            (
                                (op == "l.or") ||
                                (
                                    (op == "l.xor") ||
                                    (
                                        (op == "l.shl") ||
                                        (
                                            (op == "l.shr") ||
                                            (
                                                (op == "l.sar") ||
                                                (
                                                    (op == "l.neg") ||
                                                    (
                                                        (op == "l.not") ||
                                                        (
                                                            (op == "l.add.ovf") ||
                                                            (
                                                                (op == "l.sub.ovf") ||
                                                                (
                                                                    (op == "l.mul.ovf") ||
                                                                    (
                                                                        (op == "l.add.c") ||
                                                                        (
                                                                            (op == "l.sub.c") ||
                                                                            (
                                                                                (op == "l.mulh") ||
                                                                                (
                                                                                    (op == "l.umulh") ||
                                                                                    (
                                                                                        (op == "l.sdiv") ||
                                                                                        (
                                                                                            (op == "l.srem") ||
                                                                                            (
                                                                                                (op == "l.udiv") ||
                                                                                                (
                                                                                                    (op == "l.urem") ||
                                                                                                    (
                                                                                                        (op == "l.eq") ||
                                                                                                        (
                                                                                                            (op == "l.ne") ||
                                                                                                            (
                                                                                                                (op == "l.lt") ||
                                                                                                                (
                                                                                                                    (op == "l.le") ||
                                                                                                                    (
                                                                                                                        (op == "l.gt") ||
                                                                                                                        (
                                                                                                                            (op == "l.ge") ||
                                                                                                                            (
                                                                                                                                (op == "l.ult") ||
                                                                                                                                (
                                                                                                                                    (op == "l.ule") ||
                                                                                                                                    (
                                                                                                                                        (op == "l.ugt") ||
                                                                                                                                        (
                                                                                                                                            (op == "l.uge") ||
                                                                                                                                            (
                                                                                                                                                (op == "l.select") ||
                                                                                                                                                (
                                                                                                                                                    (op == "l.copy") ||
                                                                                                                                                    (
                                                                                                                                                        (op == "l.load") ||
                                                                                                                                                        (
                                                                                                                                                            (op == "l.loadx") ||
                                                                                                                                                            (
                                                                                                                                                                (op == "l.load.imm") ||
                                                                                                                                                                (
                                                                                                                                                                    (op == "l.tc.load") ||
                                                                                                                                                                    (
                                                                                                                                                                        (op == "l.store") ||
                                                                                                                                                                        (
                                                                                                                                                                            (op == "l.storex") ||
                                                                                                                                                                            (
                                                                                                                                                                                (op == "l.fix.word") ||
                                                                                                                                                                                (
                                                                                                                                                                                    (op == "l.val.bits") ||
                                                                                                                                                                                    (
                                                                                                                                                                                        (op == "l.tag") ||
                                                                                                                                                                                        (
                                                                                                                                                                                            (op == "l.untag") ||
                                                                                                                                                                                            (
                                                                                                                                                                                                (op == "l.i64.to.ptr") ||
                                                                                                                                                                                                (
                                                                                                                                                                                                    (op == "l.ptr.to.i64") ||
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (op == "l.ptr.add") ||
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (op == "l.trunc") ||
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (op == "l.zext") ||
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (op == "l.sext") ||
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (op == "l.fadd") ||
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            (op == "l.fsub") ||
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                (op == "l.fmul") ||
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    (op == "l.fdiv") ||
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        (op == "l.fsqrt") ||
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            (op == "l.fma") ||
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                (op == "l.fmsub") ||
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    (op == "l.fmin") ||
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        (op == "l.fmax") ||
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            (op == "l.fcmp") ||
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                (op == "l.cvt.i64.f64") ||
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    (op == "l.cvt.f64.i64") ||
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        (op == "l.cvt.f32.f64") ||
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            (op == "l.cvt.f64.f32") ||
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                (op == "l.bitcast") ||
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    (op == "l.bits.f64") ||
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        (op == "l.f64.bits") ||
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            (op == "l.clz") ||
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                (op == "l.ctz") ||
                                                                                                                                                                                                                                                                                                ((op == "l.popcnt") || ((op == "l.bswap") || ((op == "l.rotr32") || (op == "l.nop"))))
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
    )
}

/// True when instruction `ins` keeps every proof: an allowlisted op, or one of the inline TC-window probes.
pub fn xa_air_pwf_safe_inst_p(ins: Val) -> Val {
    let op = xa_air_pwf_op(ins);
    if (op == "call.rt") {
        let rtn = xa_air_v_callee_name(xa_air_inst_args(ins));
        (
            (xa_list_len(xa_air_inst_args(ins)) == 2) &&
            ((rtn == "rt_w1d_vec_writable") || (rtn == "rt_w1d_in_nursery"))
        )
    } else {
        xa_air_pwf_safe_op_p(op)
    }
}

/// Increment the use count of SSA name `n` in map `m`.
pub fn xa_air_pwf_bump(m: Val, n: Val) -> Val {
    let c = m.get(n);
    map_put(m, n, (if c.is_none() { 1 } else { al_wrap((c + 1)) }))
}

/// Count every `var` use in an operand worklist `stk` into map `m` (nested block-reference arguments, switch arms
/// and any other list form included, so a count is never low).
pub fn xa_air_pwf_use_stk(stk: Val, m: Val) -> Val {
    if stk.is_none() {
        m
    } else {
        let o = head(stk);
        if (!pairp(o)) {
            xa_air_pwf_use_stk(tail(stk), m)
        } else if (al_eq(head(o), sym("var")) && pairp(tail(o))) {
            xa_air_pwf_use_stk(tail(stk), xa_air_pwf_bump(m, nth(1, o)))
        } else {
            xa_air_pwf_use_stk(xa_append_fast(o, tail(stk)), m)
        }
    }
}

/// Use counts of the instructions `i..n-1` of one block into map `m`.
pub fn xa_air_pwf_use_insts(insts: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        xa_air_pwf_use_insts(insts, al_wrap((i + 1)), n, xa_air_pwf_use_stk(xa_air_inst_args(xa_air_v_inst_at(insts, i)), m))
    }
}

/// Use counts (instruction and terminator operands) of the blocks `b..nb-1` into map `m`.
pub fn xa_air_pwf_uses(blocks: Val, b: Val, nb: Val, m: Val) -> Val {
    if (b >= nb) {
        m
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let m1 = xa_air_pwf_use_insts(insts, 0, xa_air_v_ninsts(insts), m);
        let term = xa_air_blk_term(blk);
        xa_air_pwf_uses(blocks, al_wrap((b + 1)), nb, (if term.is_none() { m1 } else { xa_air_pwf_use_stk(xa_air_term_args(term), m1) }))
    }
}

/// Map every instruction destination of the blocks `b..nb-1` to `(block-index . instruction)`.
pub fn xa_air_pwf_defs(blocks: Val, b: Val, nb: Val, insts: Val, i: Val, m: Val) -> Val {
    if (i < xa_air_v_ninsts(insts)) {
        let ins = xa_air_v_inst_at(insts, i);
        let d = xa_air_pwf_dst(ins);
        xa_air_pwf_defs(blocks, b, nb, insts, al_wrap((i + 1)), (if d.is_none() { m } else { map_put(m, d, cons(al_wrap((b - 1)), ins)) }))
    } else if (b >= nb) {
        m
    } else {
        xa_air_pwf_defs(blocks, al_wrap((b + 1)), nb, xa_air_blk_insts(al_vec_ref(blocks, b)), 0, m)
    }
}

/// Defining instruction of the SSA name in operand `op` when its opcode is `want`, else nil.
pub fn xa_air_pwf_def_of(op: Val, want: Val, defs: Val) -> Val {
    let n = xa_air_pwf_var(op);
    let d = (if n.is_none() { None } else { defs.get(n) });
    if (pairp(d) && (xa_air_pwf_op(tail(d)) == want)) {
        tail(d)
    } else {
        None
    }
}

/// Record every `blk-ref` target named anywhere in operand worklist `stk` as irregular (reached by a transfer this
/// pass does not model, so it never carries a proof).
pub fn xa_air_pwf_irr_stk(stk: Val, blkidx: Val, m: Val) -> Val {
    if stk.is_none() {
        m
    } else {
        let o = head(stk);
        if (!pairp(o)) {
            xa_air_pwf_irr_stk(tail(stk), blkidx, m)
        } else if al_eq(head(o), sym("blk-ref")) {
            let t0 = blkidx.get(xa_air_v_op_arg1(o));
            xa_air_pwf_irr_stk(cons(nth(2, o), tail(stk)), blkidx, (if t0.is_none() { m } else { map_put(m, t0, true) }))
        } else {
            xa_air_pwf_irr_stk(xa_append_fast(o, tail(stk)), blkidx, m)
        }
    }
}

/// Regular `jump`/`br` edges of block `b` as `(target-index arm args)` (arm 0 = jump, 1/2 = br true/false), or nil.
pub fn xa_air_pwf_edges(term: Val, b: Val, blkidx: Val) -> Val {
    let top = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
    let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
    if ((top == "jump") &&
        pairp(targs) &&
        tail(targs).is_none() &&
        al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref"))) {
        vec![vec![blkidx.get(xa_air_v_op_arg1(head(targs))), 0, xa_air_v_op_arg2(head(targs))]]
    } else if ((top == "br") &&
        (xa_list_len(targs) == 3) &&
        al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) &&
        al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref"))) {
        vec![
            vec![blkidx.get(xa_air_v_op_arg1(nth(1, targs))), 1, xa_air_v_op_arg2(nth(1, targs))],
            vec![blkidx.get(xa_air_v_op_arg1(nth(2, targs))), 2, xa_air_v_op_arg2(nth(2, targs))]
        ]
    } else {
        None
    }
}

/// Add the regular in-edges of block `b` (`edges`) to predecessor map `pm` (target -> list of `(pred arm args)`).
pub fn xa_air_pwf_add_preds(edges: Val, b: Val, pm: Val) -> Val {
    if edges.is_none() {
        pm
    } else {
        let e = head(edges);
        let tg = nth(0, e);
        let old = pm.get(tg);
        xa_air_pwf_add_preds(tail(edges), b, if tg.is_none() {
            pm
        } else {
            map_put(pm, tg, cons(vec![b, nth(1, e), nth(2, e)], (if old.is_none() { None } else { old })))
        })
    }
}

/// Predecessor map and irregular-target set of the blocks `b..nb-1`: `(preds . irregular)`. Instruction operands that
/// name blocks (case dispatch, catch entry) and terminators other than `jump`/`br` make their targets irregular.
pub fn xa_air_pwf_cfg(blocks: Val, b: Val, nb: Val, blkidx: Val, pm: Val, irr: Val) -> Val {
    if (b >= nb) {
        cons(pm, irr)
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        let edges = xa_air_pwf_edges(term, b, blkidx);
        let irr1 = xa_air_pwf_irr_insts(insts, 0, xa_air_v_ninsts(insts), blkidx, irr);
        let irr2 = if (term.is_none() || pairp(edges)) {
            irr1
        } else {
            xa_air_pwf_irr_stk(xa_air_term_args(term), blkidx, irr1)
        };
        xa_air_pwf_cfg(blocks, al_wrap((b + 1)), nb, blkidx, xa_air_pwf_add_preds(edges, b, pm), irr2)
    }
}

/// Irregular targets named by the instruction operands `i..n-1` of one block.
pub fn xa_air_pwf_irr_insts(insts: Val, i: Val, n: Val, blkidx: Val, irr: Val) -> Val {
    if (i >= n) {
        irr
    } else {
        xa_air_pwf_irr_insts(insts, al_wrap((i + 1)), n, blkidx, xa_air_pwf_irr_stk(xa_air_inst_args(xa_air_v_inst_at(insts, i)), blkidx, irr))
    }
}

/// The only `(pred arm args)` in-edge of block `b`, else nil.
pub fn xa_air_pwf_sole_pred(preds: Val, b: Val) -> Val {
    let ps = preds.get(b);
    if (pairp(ps) && tail(ps).is_none()) {
        head(ps)
    } else {
        None
    }
}

/// Condition SSA name of block `blk`'s `br` when its true arm and its false arm (to block `fname`) carry no
/// arguments, else nil.
pub fn xa_air_pwf_br_cond(blk: Val, fname: Val) -> Val {
    let term = xa_air_blk_term(blk);
    let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
    if ((!term.is_none()) &&
        (xa_air_term_op(term).to_string() == "br") &&
        (xa_list_len(targs) == 3) &&
        al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) &&
        al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref")) &&
        (xa_air_v_op_arg2(nth(1, targs))).is_none() &&
        (xa_air_v_op_arg2(nth(2, targs))).is_none() &&
        (xa_air_v_op_arg1(nth(2, targs)) == fname)) {
        xa_air_pwf_var(nth(0, targs))
    } else {
        None
    }
}

/// True when block `blk` ends in the update's `sandbox != 2` check: `br (l.ne (l.tc.load sandbox) 2) _ FAIL`.
pub fn xa_air_pwf_sb_check_p(blk: Val, fname: Val, defs: Val) -> Val {
    let c = xa_air_pwf_br_cond(blk, fname);
    let ne = (if c.is_none() { None } else { xa_air_pwf_def_of(vec![sym("var"), c], "l.ne", defs) });
    let nargs = (if ne.is_none() { None } else { xa_air_inst_args(ne) });
    let ld = if ((xa_list_len(nargs) == 2) && al_truthy(&(xa_air_pwf_imm_p(nth(1, nargs), 2)))) {
        xa_air_pwf_def_of(nth(0, nargs), "l.tc.load", defs)
    } else {
        None
    };
    let largs = (if ld.is_none() { None } else { xa_air_inst_args(ld) });
    (
        (xa_list_len(largs) == 2) &&
        (
            al_eq(xa_air_v_op_tag(nth(0, largs)), sym("imm-type")) &&
            (
                ((xa_air_v_op_arg1(nth(0, largs))).to_string() == "i64") &&
                (
                    al_eq(xa_air_v_op_tag(nth(1, largs)), sym("imm-sym")) &&
                    ((xa_air_v_op_arg1(nth(1, largs))).to_string() == "sandbox")
                )
            )
        )
    )
}

/// True when block `blk` is one of the two subtag guards on `v` of `xa-air-h2l-emit-subtag-guard`, branching to FAIL
/// otherwise: `which` 'tag is `((l.val.bits v) & 7) == 5`, 'sub is `((l.load i64 v -5) & 248) == want`.
pub fn xa_air_pwf_guard_p(blk: Val, fname: Val, v: Val, which: Val, want: Val, defs: Val) -> Val {
    let c = xa_air_pwf_br_cond(blk, fname);
    let eq_ins = (if c.is_none() { None } else { xa_air_pwf_def_of(vec![sym("var"), c], "l.eq", defs) });
    let eargs = (if eq_ins.is_none() { None } else { xa_air_inst_args(eq_ins) });
    let and_ins = if ((xa_list_len(eargs) == 2) && al_truthy(&(xa_air_pwf_imm_p(nth(1, eargs), want)))) {
        xa_air_pwf_def_of(nth(0, eargs), "l.and", defs)
    } else {
        None
    };
    let aargs = (if and_ins.is_none() { None } else { xa_air_inst_args(and_ins) });
    let src = if ((xa_list_len(aargs) == 2) &&
            al_truthy(&(xa_air_pwf_imm_p(nth(1, aargs), (if al_eq(which, sym("tag")) { 7 } else { 248 }))))) {
        xa_air_pwf_def_of(nth(0, aargs), (if al_eq(which, sym("tag")) { "l.val.bits" } else { "l.load" }), defs)
    } else {
        None
    };
    let sargs = (if src.is_none() { None } else { xa_air_inst_args(src) });
    if src.is_none() {
        None
    } else if al_eq(which, sym("tag")) {
        (xa_air_pwf_var(nth(0, sargs)) == v)
    } else {
        if (xa_list_len(sargs) == 3) {
            (if (xa_air_pwf_var(nth(1, sargs)) == v) { xa_air_pwf_imm_p(nth(2, sargs), -5) } else { None })
        } else {
            None
        }
    }
}

/// Container kind of the update whose cold block `blk` calls an inline FBIP routine on `v`, else nil.
pub fn xa_air_pwf_fail_kind(insts: Val, i: Val, n: Val, v: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let args = xa_air_inst_args(ins);
        let k = if (xa_air_pwf_op(ins) == "call.rt") {
            xa_air_pwf_rt_kind(xa_air_v_callee_name(args))
        } else {
            None
        };
        if ((!k.is_none()) && pairp(tail(args)) && (xa_air_pwf_var(nth(1, args)) == v)) {
            k
        } else {
            xa_air_pwf_fail_kind(insts, al_wrap((i + 1)), n, v)
        }
    }
}

/// Pure guard computations the rewrite may skip (it never skips a store, call or trapping op).
pub fn xa_air_pwf_skip_op_p(ins: Val) -> Val {
    let op = xa_air_pwf_op(ins);
    (
        (op == "l.val.bits") ||
        (
            (op == "l.and") ||
            (
                (op == "l.eq") ||
                (
                    (op == "l.ne") ||
                    (
                        (op == "l.load") ||
                        (
                            (op == "l.sub") ||
                            (
                                (op == "h.const") ||
                                ((op == "call.rt") && (xa_air_v_callee_name(xa_air_inst_args(ins)) == "rt_w1d_vec_writable"))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// True when every instruction `i..n-1` of a skipped block is a pure guard computation whose value is used only
/// inside the skipped blocks (`uses` counts the whole function, `lu` the skipped blocks).
pub fn xa_air_pwf_skip_insts_ok_p(insts: Val, i: Val, n: Val, uses: Val, lu: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let d = xa_air_pwf_dst(ins);
        if al_truthy(&(xa_air_pwf_skip_op_p(ins))) {
            if (!d.is_none()) {
                if (uses.get(d) == lu.get(d)) {
                    xa_air_pwf_skip_insts_ok_p(insts, al_wrap((i + 1)), n, uses, lu)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Use counts restricted to the blocks `bs` (instructions and terminators).
pub fn xa_air_pwf_local_uses(blocks: Val, bs: Val, m: Val) -> Val {
    if bs.is_none() {
        m
    } else {
        let blk = al_vec_ref(blocks, head(bs));
        let insts = xa_air_blk_insts(blk);
        let m1 = xa_air_pwf_use_insts(insts, 0, xa_air_v_ninsts(insts), m);
        xa_air_pwf_local_uses(blocks, tail(bs), xa_air_pwf_use_stk(xa_air_term_args(xa_air_blk_term(blk)), m1))
    }
}

/// True when every block of `bs` passes `xa-air-pwf-skip-insts-ok-p`.
pub fn xa_air_pwf_skip_ok_p(blocks: Val, bs: Val, uses: Val, lu: Val) -> Val {
    if bs.is_none() {
        true
    } else if al_truthy(&({
        let insts = xa_air_blk_insts(al_vec_ref(blocks, head(bs)));
        xa_air_pwf_skip_insts_ok_p(insts, 0, xa_air_v_ninsts(insts), uses, lu)
    })) {
        xa_air_pwf_skip_ok_p(blocks, tail(bs), uses, lu)
    } else {
        None
    }
}

/// Walk back from the probe block W through its subtag guards on `v` (when present) to the block H whose `br` checks
/// `sandbox != 2`: every hop is a sole in-edge on a guard's true arm and every false arm reaches FAIL. Returns the
/// site `(h w p f v kind guards)` when the skipped blocks are clean, else nil.
pub fn xa_air_pwf_site_h(blocks: Val, w: Val, p: Val, f: Val, v: Val, kind: Val, preds: Val, defs: Val, uses: Val) -> Val {
    let fname = xa_air_blk_name(al_vec_ref(blocks, f));
    let e1 = xa_air_pwf_sole_pred(preds, w);
    let x = (if (pairp(e1) && (nth(1, e1) == 1)) { nth(0, e1) } else { None });
    let sub_p = if (!x.is_none()) {
        xa_air_pwf_guard_p(al_vec_ref(blocks, x), fname, v, sym("sub"), xa_air_pwf_subtag(kind), defs)
    } else {
        None
    };
    let e2 = (if al_truthy(&(sub_p)) { xa_air_pwf_sole_pred(preds, x) } else { None });
    let g1 = if (pairp(e2) &&
            (nth(1, e2) == 1) &&
            al_truthy(&(xa_air_pwf_guard_p(al_vec_ref(blocks, nth(0, e2)), fname, v, sym("tag"), 5, defs)))) {
        nth(0, e2)
    } else {
        None
    };
    let e3 = (if g1.is_none() { None } else { xa_air_pwf_sole_pred(preds, g1) });
    let h = (if x.is_none() { None } else { (if (!al_truthy(&(sub_p))) { (if al_truthy(&(xa_air_pwf_sb_check_p(al_vec_ref(blocks, x), fname, defs))) { x } else { None }) } else { (if (pairp(e3) &&
        (nth(1, e3) == 1) &&
        al_truthy(&(xa_air_pwf_sb_check_p(al_vec_ref(blocks, nth(0, e3)), fname, defs)))) { nth(0, e3) } else { None }) }) });
    let guards = (if al_truthy(&(sub_p)) { vec![g1, x] } else { None });
    let skip = cons(w, guards);
    if ((!h.is_none()) &&
        (!(h == w)) &&
        (!(h == p)) &&
        al_truthy(&(xa_air_pwf_skip_ok_p(blocks, skip, uses, xa_air_pwf_local_uses(blocks, skip, HashMap::new()))))) {
        vec![h, w, p, f, v, kind, guards]
    } else {
        None
    }
}

/// Update site whose ownership probe ends block `w`: its last two instructions are `own = rt_w1d_vec_writable(obj)`,
/// `c = own != 0` and its `br c P FAIL` reaches the in-place block P (W its sole predecessor) and the cold FAIL block
/// that calls the update's FBIP routine on the same container. Returns the site record, else nil.
pub fn xa_air_pwf_site(blocks: Val, w: Val, preds: Val, defs: Val, uses: Val, blkidx: Val) -> Val {
    let blk = al_vec_ref(blocks, w);
    let insts = xa_air_blk_insts(blk);
    let ni = xa_air_v_ninsts(insts);
    let term = xa_air_blk_term(blk);
    let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
    let br_p = (
        (ni >= 2) &&
        (
            (xa_air_term_op(term).to_string() == "br") &&
            (
                (xa_list_len(targs) == 3) &&
                (
                    al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) &&
                    al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref"))
                )
            )
        )
    );
    let own_ins = (if al_truthy(&(br_p)) { xa_air_v_inst_at(insts, al_wrap((ni - 2))) } else { None });
    let tst_ins = (if al_truthy(&(br_p)) { xa_air_v_inst_at(insts, al_wrap((ni - 1))) } else { None });
    let oargs = (if al_truthy(&(br_p)) { xa_air_inst_args(own_ins) } else { None });
    let targs2 = (if al_truthy(&(br_p)) { xa_air_inst_args(tst_ins) } else { None });
    let probe_p = if al_truthy(&(br_p)) {
        if (xa_air_pwf_op(own_ins) == "call.rt") {
            if (xa_list_len(oargs) == 2) {
                if (xa_air_v_callee_name(oargs) == "rt_w1d_vec_writable") {
                    if (xa_air_pwf_op(tst_ins) == "l.ne") {
                        if (xa_list_len(targs2) == 2) {
                            if (xa_air_pwf_var(nth(0, targs2)) == xa_air_pwf_dst(own_ins)) {
                                if al_truthy(&(xa_air_pwf_imm_p(nth(1, targs2), 0))) {
                                    (xa_air_pwf_var(nth(0, targs)) == xa_air_pwf_dst(tst_ins))
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let sub_ins = (if al_truthy(&(probe_p)) { xa_air_pwf_def_of(nth(1, oargs), "l.sub", defs) } else { None });
    let sargs = (if sub_ins.is_none() { None } else { xa_air_inst_args(sub_ins) });
    let vb_ins = if ((xa_list_len(sargs) == 2) && al_truthy(&(xa_air_pwf_imm_p(nth(1, sargs), 5)))) {
        xa_air_pwf_def_of(nth(0, sargs), "l.val.bits", defs)
    } else {
        None
    };
    let v = (if vb_ins.is_none() { None } else { xa_air_pwf_var(head(xa_air_inst_args(vb_ins))) });
    let p = (if v.is_none() { None } else { blkidx.get(xa_air_v_op_arg1(nth(1, targs))) });
    let f = (if v.is_none() { None } else { blkidx.get(xa_air_v_op_arg1(nth(2, targs))) });
    let fins = (if f.is_none() { None } else { xa_air_blk_insts(al_vec_ref(blocks, f)) });
    let kind = (if f.is_none() { None } else { xa_air_pwf_fail_kind(fins, 0, xa_air_v_ninsts(fins), v) });
    let pe = (if kind.is_none() { None } else { xa_air_pwf_sole_pred(preds, p) });
    if (pairp(pe) &&
        (nth(0, pe) == w) &&
        (!(p == f)) &&
        (xa_air_v_op_arg2(nth(1, targs))).is_none() &&
        (xa_air_v_op_arg2(nth(2, targs))).is_none() &&
        (xa_air_blk_params(al_vec_ref(blocks, p))).is_none()) {
        xa_air_pwf_site_h(blocks, w, p, f, v, kind, preds, defs, uses)
    } else {
        None
    }
}

/// Update sites of the blocks `b..nb-1` (see `xa-air-pwf-site`).
pub fn xa_air_pwf_sites(blocks: Val, b: Val, nb: Val, preds: Val, defs: Val, uses: Val, blkidx: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let s = xa_air_pwf_site(blocks, b, preds, defs, uses, blkidx);
        xa_air_pwf_sites(blocks, al_wrap((b + 1)), nb, preds, defs, uses, blkidx, (if s.is_none() { acc } else { cons(s, acc) }))
    }
}

/// True when some block of `b..nb-1` ends with an ownership probe and its test (the cheap pre-screen).
pub fn xa_air_pwf_any_probe_p(blocks: Val, b: Val, nb: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        let n = xa_air_v_ninsts(insts);
        let ins = (if (n >= 2) { xa_air_v_inst_at(insts, al_wrap((n - 2))) } else { None });
        if ((!ins.is_none()) &&
            (xa_air_pwf_op(ins) == "call.rt") &&
            (xa_air_v_callee_name(xa_air_inst_args(ins)) == "rt_w1d_vec_writable")) {
            true
        } else {
            xa_air_pwf_any_probe_p(blocks, al_wrap((b + 1)), nb)
        }
    }
}

/// Exit proofs of a block from its entry proofs: any instruction outside the allowlist drops them all (proofs are only
/// ever added on edges, so the walk can stop there), and an allowlisted one drops any proof of the name it defines.
pub fn xa_air_pwf_xfer(insts: Val, i: Val, n: Val, st: Val) -> Val {
    if (i >= n) {
        st
    } else if al_truthy(&(xa_air_pwf_safe_inst_p(xa_air_v_inst_at(insts, i)))) {
        xa_air_pwf_xfer(insts, al_wrap((i + 1)), n, xa_air_pwf_kill(st, xa_air_pwf_dst(xa_air_v_inst_at(insts, i))))
    } else {
        HashMap::new()
    }
}

/// Proofs `st` without any proof of the SSA name `k` (a name being bound anew).
pub fn xa_air_pwf_kill(st: Val, k: Val) -> Val {
    if ((!k.is_none()) && st.contains_key(k)) {
        map_del(st, k)
    } else {
        st
    }
}

/// Proofs on the in-edge `(pred arm args)`: the predecessor's exit proofs, plus the site container proven of its kind
/// on the in-place (true) arm of a site's probe block.
pub fn xa_air_pwf_edge_st(e: Val, exits: Val, wsite: Val) -> Val {
    let p = nth(0, e);
    let st = exits.get(p);
    let site = wsite.get(p);
    if st.is_none() {
        HashMap::new()
    } else if (pairp(site) && (nth(1, e) == 1)) {
        map_put(st, nth(4, site), cons(nth(5, site), true))
    } else {
        st
    }
}

/// Edge states of the in-edges `es`, in order.
pub fn xa_air_pwf_edge_sts(es: Val, exits: Val, wsite: Val, acc: Val) -> Val {
    if es.is_none() {
        reverse(acc)
    } else {
        xa_air_pwf_edge_sts(tail(es), exits, wsite, cons(xa_air_pwf_edge_st(head(es), exits, wsite), acc))
    }
}

/// True when every edge state of `sts` maps key `k` to proof `pv`.
pub fn xa_air_pwf_all_same_p(sts: Val, k: Val, pv: Val) -> Val {
    if sts.is_none() {
        true
    } else if (head(sts).get(k) == pv) {
        xa_air_pwf_all_same_p(tail(sts), k, pv)
    } else {
        None
    }
}

/// Keys of `ks` whose proof in `st0` is identical in every other edge state `sts`, added to `acc`.
pub fn xa_air_pwf_meet_keys(ks: Val, st0: Val, sts: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        xa_air_pwf_meet_keys(tail(ks), st0, sts, if al_truthy(&(xa_air_pwf_all_same_p(sts, k, st0.get(k)))) {
            map_put(acc, k, st0.get(k))
        } else {
            acc
        })
    }
}

/// Proof on in-edge `e` (edge state `st`) of the join value `j`: argument `j` of the edge for a parameter index (only
/// `var` arguments carry one), the value itself for an SSA name that flows into the join unchanged.
pub fn xa_air_pwf_arg_proof(e: Val, j: Val, st: Val) -> Val {
    if stringp(j) {
        st.get(j)
    } else {
        let a = nth(j, nth(2, e));
        if al_eq(xa_air_v_op_tag(a), sym("var")) {
            st.get(xa_air_v_op_arg1(a))
        } else {
            None
        }
    }
}

/// Mode of a join value (`xa-air-pwf-arg-proof`) from its per-edge proofs: `(yes kind)` when proven of one kind on every edge,
/// `(flag kind)` when proven or flagged of one kind on some edges, else nil.
pub fn xa_air_pwf_param_mode(es: Val, sts: Val, j: Val, kind: Val, all_yes: Val, any: Val) -> Val {
    if es.is_none() {
        if (al_truthy(&(any)) && al_truthy(&(all_yes))) {
            vec![sym("yes"), kind]
        } else if al_truthy(&(any)) {
            vec![sym("flag"), kind]
        } else {
            None
        }
    } else {
        let pf = xa_air_pwf_arg_proof(head(es), j, head(sts));
        if pf.is_none() {
            xa_air_pwf_param_mode(tail(es), tail(sts), j, kind, None, any)
        } else if (al_truthy(&(any)) && (!(al_eq(head(pf), kind)))) {
            None
        } else {
            xa_air_pwf_param_mode(tail(es), tail(sts), j, head(pf), (if al_truthy(&(all_yes)) { al_eq(tail(pf), true) } else { None }), true)
        }
    }
}

/// Edge arguments `((edge-key . operand) ...)` of a new flag for join value `j` of kind `kind`: 1 when the edge proves
/// the container, the incoming flag when it flags it, else 0.
pub fn xa_air_pwf_flag_args(es: Val, sts: Val, j: Val, kind: Val, acc: Val) -> Val {
    if es.is_none() {
        acc
    } else {
        let e = head(es);
        let pf = xa_air_pwf_arg_proof(e, j, head(sts));
        let op = (if (pf.is_none() || (!(al_eq(head(pf), kind)))) { vec![sym("imm-i"), 0] } else { (if al_eq(tail(pf), true) { vec![sym("imm-i"), 1] } else { vec![sym("var"), tail(pf)] }) });
        xa_air_pwf_flag_args(tail(es), tail(sts), j, kind, cons(cons(xa_air_pwf_ekey(nth(0, e), nth(1, e)), op), acc))
    }
}

/// Edge key of arm `arm` (0 jump, 1/2 br true/false) of block `p`.
pub fn xa_air_pwf_ekey(p: Val, arm: Val) -> Val {
    concat(p.to_string(), concat(":", arm.to_string()))
}

/// Fresh name `pfx<n>` unused by the function's value table and block index; `fl` is `(n flags valtbl blkidx memo)`.
/// Returns `(name . fl)`.
pub fn xa_air_pwf_fresh(pfx: Val, fl: Val) -> Val {
    let nm = concat(pfx, (nth(0, fl)).to_string());
    let fl1 = cons(al_wrap((nth(0, fl) + 1)), tail(fl));
    if ((!(nth(2, fl)).get(nm).is_none()) || (!(nth(3, fl)).get(nm).is_none())) {
        xa_air_pwf_fresh(pfx, fl1)
    } else {
        cons(nm, fl1)
    }
}

/// Mode `mode` of a join value at a cycle header (`hdr`), where every proof becomes a flag: `(yes kind)` turns into
/// `(flag kind)`, so xa-air-pwf-uncarry-fn can always revoke it.
pub fn xa_air_pwf_hdr_mode(mode: Val, hdr: Val) -> Val {
    if (al_truthy(&(hdr)) && pairp(mode) && al_eq(head(mode), sym("yes"))) {
        vec![sym("flag"), nth(1, mode)]
    } else {
        mode
    }
}

/// Proofs of the parameters `params` (from index `j`) of join `b` added to `st`, creating flags as needed: `(st . fl)`.
/// A parameter without a proof on every edge loses any proof of its name (it is bound anew here).
pub fn xa_air_pwf_join_params(b: Val, params: Val, j: Val, es: Val, sts: Val, st: Val, fl: Val, hdr: Val) -> Val {
    if params.is_none() {
        cons(st, fl)
    } else {
        let q = head(params);
        let mode = if (xa_air_v_param_type(q).to_string() == "val") {
            xa_air_pwf_hdr_mode(xa_air_pwf_param_mode(es, sts, j, None, true, None), hdr)
        } else {
            None
        };
        if mode.is_none() {
            xa_air_pwf_join_params(b, tail(params), al_wrap((j + 1)), es, sts, xa_air_pwf_kill(st, xa_air_v_param_name(q)), fl, hdr)
        } else if al_eq(head(mode), sym("yes")) {
            xa_air_pwf_join_params(b, tail(params), al_wrap((j + 1)), es, sts, map_put(st, xa_air_v_param_name(q), cons(nth(1, mode), true)), fl, hdr)
        } else {
            let nf = xa_air_pwf_new_flag(b, j, mode, es, sts, fl);
            xa_air_pwf_join_params(b, tail(params), al_wrap((j + 1)), es, sts, map_put(st, xa_air_v_param_name(q), cons(nth(1, mode), head(nf))), tail(nf), hdr)
        }
    }
}

/// New flag for join value `j` (parameter index or SSA name) of block `b` in mode `mode`: `(name . fl)`. The name is
/// memoized by block and join value, so both walks name the flag of one join alike.
pub fn xa_air_pwf_new_flag(b: Val, j: Val, mode: Val, es: Val, sts: Val, fl: Val) -> Val {
    let key = concat(b.to_string(), (if stringp(j) { concat(" v", j) } else { concat(" p", j.to_string()) }));
    let old = (nth(4, fl)).get(key);
    let nr = (if old.is_none() { xa_air_pwf_fresh("pwf_", fl) } else { cons(old, fl) });
    let fl1 = tail(nr);
    let rec = vec![head(nr), b, nth(1, mode), xa_air_pwf_flag_args(es, sts, j, nth(1, mode), None)];
    cons(
        head(nr),
        vec![
            nth(0, fl1),
            cons(rec, nth(1, fl1)),
            nth(2, fl1),
            nth(3, fl1),
            map_put(nth(4, fl1), key, head(nr))
        ]
    )
}

/// Proofs of the values `ks` that reach join `b` unchanged but with differing proofs on its edges (any proof at a
/// cycle header `hdr`), added to `st`: a value proven or flagged with one kind on some edges gets a fresh flag.
/// Returns `(st . fl)`.
pub fn xa_air_pwf_join_vals(b: Val, ks: Val, es: Val, sts: Val, st: Val, fl: Val, hdr: Val) -> Val {
    if ks.is_none() {
        cons(st, fl)
    } else {
        let mode = xa_air_pwf_hdr_mode(xa_air_pwf_param_mode(es, sts, head(ks), None, true, None), hdr);
        if (pairp(mode) && al_eq(head(mode), sym("flag"))) {
            let nf = xa_air_pwf_new_flag(b, head(ks), mode, es, sts, fl);
            xa_air_pwf_join_vals(b, tail(ks), es, sts, map_put(st, head(ks), cons(nth(1, mode), head(nf))), tail(nf), hdr)
        } else {
            xa_air_pwf_join_vals(b, tail(ks), es, sts, st, fl, hdr)
        }
    }
}

/// Keys of the edge states `sts` missing from `base` (the values whose proofs differ between the edges).
pub fn xa_air_pwf_cand_keys(sts: Val, base: Val, acc: Val) -> Val {
    if sts.is_none() {
        acc
    } else {
        xa_air_pwf_cand_keys(tail(sts), base, xa_air_pwf_cand_add(map_keys(head(sts)), base, acc))
    }
}

/// Add the keys of `ks` missing from `base` to the set `acc`.
pub fn xa_air_pwf_cand_add(ks: Val, base: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else if base.contains_key(head(ks)) {
        xa_air_pwf_cand_add(tail(ks), base, acc)
    } else {
        xa_air_pwf_cand_add(tail(ks), base, map_put(acc, head(ks), true))
    }
}

/// Entry proofs of the non-barrier join `b` (in-edges `es`) and the flags it creates: `(st . fl)`. A value proven
/// identically on every edge keeps its proof; one proven or flagged on only some edges, and every container
/// parameter with a proof on some edge, gets a flag instead. At a cycle header (`hdr`, the second walk's dominance
/// data) every proof is a flag, since a back edge's state is the first walk's exit state of its source block, and only
/// a value defined in a block that strictly dominates `b` keeps one: a parameter of `b` is bound anew by each edge and
/// a value defined inside the cycle is defined anew on each trip, so their back-edge proofs describe stale values.
pub fn xa_air_pwf_join(b: Val, params: Val, es: Val, exits: Val, wsite: Val, fl: Val, hdr: Val) -> Val {
    let sts = xa_air_pwf_edge_sts(es, exits, wsite, None);
    let st0 = head(sts);
    let base = if al_truthy(&(hdr)) {
        HashMap::new()
    } else {
        xa_air_pwf_meet_keys(map_keys(st0), st0, tail(sts), HashMap::new())
    };
    let ks = map_keys(xa_air_pwf_cand_keys(sts, base, HashMap::new()));
    let vr = xa_air_pwf_join_vals(b, (if al_truthy(&(hdr)) { xa_air_pwf_outer_keys(ks, b, hdr, None) } else { ks }), es, sts, base, fl, hdr);
    xa_air_pwf_join_params(b, params, 0, es, sts, head(vr), tail(vr), hdr)
}

/// The names of `ks` defined in a block that strictly dominates block `b` (`dom` = `(def-blocks . idom)`), consed onto
/// `acc`.
pub fn xa_air_pwf_outer_keys(ks: Val, b: Val, dom: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else if al_truthy(&({
        let db = head(dom).get(head(ks));
        if (!db.is_none()) {
            (if (!(db == b)) { xa_air_v_dom_p(db, b, tail(dom)) } else { None })
        } else {
            None
        }
    })) {
        xa_air_pwf_outer_keys(tail(ks), b, dom, cons(head(ks), acc))
    } else {
        xa_air_pwf_outer_keys(tail(ks), b, dom, acc)
    }
}

/// Map from every SSA name of the blocks `b..nb-1` (block parameters and instruction destinations) to its block.
pub fn xa_air_pwf_def_blks(blocks: Val, b: Val, nb: Val, m: Val) -> Val {
    if (b >= nb) {
        m
    } else {
        let blk = al_vec_ref(blocks, b);
        xa_air_pwf_def_blks(blocks, al_wrap((b + 1)), nb, xa_air_pwf_def_insts(xa_air_blk_insts(blk), 0, b, xa_air_pwf_def_params(xa_air_blk_params(blk), b, m)))
    }
}

/// Map `m` with each parameter name of `ps` mapped to block `b`.
pub fn xa_air_pwf_def_params(ps: Val, b: Val, m: Val) -> Val {
    if ps.is_none() {
        m
    } else {
        xa_air_pwf_def_params(tail(ps), b, map_put(m, xa_air_v_param_name(head(ps)), b))
    }
}

/// Map `m` with the destination of each instruction of `insts` (from index `i`) mapped to block `b`.
pub fn xa_air_pwf_def_insts(insts: Val, i: Val, b: Val, m: Val) -> Val {
    if (i >= xa_air_v_ninsts(insts)) {
        m
    } else {
        let d = xa_air_pwf_dst(xa_air_v_inst_at(insts, i));
        xa_air_pwf_def_insts(insts, al_wrap((i + 1)), b, (if d.is_none() { m } else { map_put(m, d, b) }))
    }
}

/// Map from block index to the list of its predecessor blocks, from the in-edge map `preds` over the blocks `ks`.
pub fn xa_air_pwf_pred_blks(ks: Val, preds: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        xa_air_pwf_pred_blks(tail(ks), preds, map_put(m, head(ks), xa_air_pwf_edge_srcs(preds.get(head(ks)), None)))
    }
}

/// Source blocks of the in-edges `es`, consed onto `acc`.
pub fn xa_air_pwf_edge_srcs(es: Val, acc: Val) -> Val {
    if es.is_none() {
        acc
    } else {
        xa_air_pwf_edge_srcs(tail(es), cons(nth(0, head(es)), acc))
    }
}

/// Dominance data of the second walk: `(def-blocks . idom)` over the reverse post-order `rr` (`(rpo . ranks)`).
pub fn xa_air_pwf_dom_info(rr: Val, blocks: Val, nb: Val, preds: Val) -> Val {
    cons(
        xa_air_pwf_def_blks(blocks, 0, nb, HashMap::new()),
        xa_air_v_compute_idom_loop(
            head(rr),
            xa_air_pwf_pred_blks(map_keys(preds), preds, HashMap::new()),
            map_put(HashMap::new(), 0, 0),
            xa_air_opt_rn_map(head(rr), tail(rr))
        )
    )
}

/// True when some in-edge of `es` comes from a block that is unreachable or not strictly earlier in reverse
/// post-order than the block of rank `rb` (a retreating edge into a cycle header).
pub fn xa_air_pwf_retreat_p(es: Val, rb: Val, rn: Val) -> Val {
    if es.is_none() {
        None
    } else if al_truthy(&({
        let rp = xa_air_opt_rn_get(rn, nth(0, head(es)));
        (rp.is_none() || (rb.is_none() || (rp >= rb)))
    })) {
        true
    } else {
        xa_air_pwf_retreat_p(tail(es), rb, rn)
    }
}

/// True when some in-edge of `es` comes from a block with no reverse post-order rank (unreachable from the entry).
pub fn xa_air_pwf_unreach_p(es: Val, rn: Val) -> Val {
    if es.is_none() {
        None
    } else if (xa_air_opt_rn_get(rn, nth(0, head(es)))).is_none() {
        true
    } else {
        xa_air_pwf_unreach_p(tail(es), rn)
    }
}

/// Barrier blocks start with no proofs: the entry, exception handlers, targets of unmodelled transfers and blocks
/// with an unreachable predecessor (cycle headers only in the first walk, see xa-air-pwf-walk).
pub fn xa_air_pwf_barrier_p(b: Val, blk: Val, es: Val, irr: Val, rn: Val) -> Val {
    if (b == 0) {
        true
    } else {
        if es.is_none() {
            true
        } else {
            if irr.contains_key(b) {
                true
            } else {
                al_or(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"), || xa_air_pwf_unreach_p(es, rn))
            }
        }
    }
}

/// True when the second walk may carry proofs into cycle header `blk`: at most 6 parameters. A flag is one more value
/// live around the whole loop, and in a loop that already carries more (bench/tsdb's 13-parameter Gorilla encoder,
/// whose appends run only every few iterations) the extra spill cost more than the skipped checks saved.
pub fn xa_air_pwf_carry_ok_p(blk: Val) -> Val {
    (xa_list_len(xa_air_blk_params(blk)) <= 6)
}

/// Forward proof walk over the blocks of `rpo` (reverse post-order): `(exits fl hdrs)`, `exits` mapping each walked
/// block to the proofs at the end of its instructions and `hdrs` the cycle headers that may carry proofs. The first
/// walk (`pass2` nil) starts every cycle header empty; the second (`pass2` its dominance data, see
/// xa-air-pwf-dom-info) joins those of `hdrs` (xa-air-pwf-carry-ok-p), with the first walk's exits seeded into `exits`
/// (every block's own entry is rewritten before a later block reads it, so only back edges see a seeded state).
pub fn xa_air_pwf_walk(rpo: Val, blocks: Val, preds: Val, irr: Val, rn: Val, wsite: Val, exits: Val, fl: Val, pass2: Val, hdrs: Val) -> Val {
    if rpo.is_none() {
        vec![exits, fl, hdrs]
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let es = preds.get(b);
        let hard = xa_air_pwf_barrier_p(b, blk, es, irr, rn);
        let cyc = if (!al_truthy(&(hard))) {
            xa_air_pwf_retreat_p(es, xa_air_opt_rn_get(rn, b), rn)
        } else {
            None
        };
        let carry = (if al_truthy(&(cyc)) { xa_air_pwf_carry_ok_p(blk) } else { None });
        let jr = if (al_truthy(&(hard)) || (al_truthy(&(cyc)) && (!(al_truthy(&(pass2)) && al_truthy(&(carry)))))) {
            cons(HashMap::new(), fl)
        } else {
            xa_air_pwf_join(b, xa_air_blk_params(blk), es, exits, wsite, fl, (if al_truthy(&(cyc)) { pass2 } else { None }))
        };
        let insts = xa_air_blk_insts(blk);
        let st = xa_air_pwf_xfer(insts, 0, xa_air_v_ninsts(insts), head(jr));
        xa_air_pwf_walk(tail(rpo), blocks, preds, irr, rn, wsite, map_put(exits, b, st), tail(jr), pass2, (if al_truthy(&(carry)) { map_put(hdrs, b, true) } else { hdrs }))
    }
}

/// Rewrite decisions `(site . proof)` of the sites whose container is proven of the site's kind at the end of their
/// check block H: proof t (H's checks are redundant) or the flag that proves it.
pub fn xa_air_pwf_decide(sites: Val, exits: Val, acc: Val) -> Val {
    if sites.is_none() {
        acc
    } else {
        let s = head(sites);
        let st = exits.get(nth(0, s));
        let pf = (if st.is_none() { None } else { st.get(nth(4, s)) });
        xa_air_pwf_decide(tail(sites), exits, (if (pairp(pf) && al_eq(head(pf), nth(5, s))) { cons(cons(s, tail(pf)), acc) } else { acc }))
    }
}

/// Map from probe block index to its site.
pub fn xa_air_pwf_wsite(sites: Val, m: Val) -> Val {
    if sites.is_none() {
        m
    } else {
        xa_air_pwf_wsite(tail(sites), map_put(m, nth(1, head(sites)), head(sites)))
    }
}

/// Map from flag name to its record `(name block kind edge-args)`.
pub fn xa_air_pwf_flag_map(recs: Val, m: Val) -> Val {
    if recs.is_none() {
        m
    } else {
        xa_air_pwf_flag_map(tail(recs), map_put(m, nth(0, head(recs)), head(recs)))
    }
}

/// Flag names the decisions test, consed onto `acc`.
pub fn xa_air_pwf_dec_flags(decs: Val, acc: Val) -> Val {
    if decs.is_none() {
        acc
    } else if stringp(tail(head(decs))) {
        xa_air_pwf_dec_flags(tail(decs), cons(tail(head(decs)), acc))
    } else {
        xa_air_pwf_dec_flags(tail(decs), acc)
    }
}

/// Incoming flags forwarded by the edge arguments `args`, consed onto `acc`.
pub fn xa_air_pwf_arg_flags(args: Val, acc: Val) -> Val {
    if args.is_none() {
        acc
    } else {
        let o = tail(head(args));
        xa_air_pwf_arg_flags(tail(args), (if al_eq(xa_air_v_op_tag(o), sym("var")) { cons(xa_air_v_op_arg1(o), acc) } else { acc }))
    }
}

/// Close the flags of `work` over the incoming flags their edge arguments forward: map name -> t.
pub fn xa_air_pwf_need(work: Val, fm: Val, need: Val) -> Val {
    if work.is_none() {
        need
    } else if need.contains_key(head(work)) {
        xa_air_pwf_need(tail(work), fm, need)
    } else {
        xa_air_pwf_need(xa_air_pwf_arg_flags(nth(3, fm.get(head(work))), tail(work)), fm, map_put(need, head(work), true))
    }
}

/// Needed flag records grouped by their join block: map block -> records (one fixed order for params and arguments).
pub fn xa_air_pwf_bflags(recs: Val, need: Val, m: Val) -> Val {
    if recs.is_none() {
        m
    } else if need.contains_key(nth(0, head(recs))) {
        let r = head(recs);
        let old = m.get(nth(1, r));
        xa_air_pwf_bflags(tail(recs), need, map_put(m, nth(1, r), cons(r, (if old.is_none() { None } else { old }))))
    } else {
        xa_air_pwf_bflags(tail(recs), need, m)
    }
}

/// Value of key `k` in association list `al` as its `(k . v)` cell, else nil.
pub fn xa_air_pwf_assoc(k: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if (head(head(al)) == k) {
        head(al)
    } else {
        xa_air_pwf_assoc(k, tail(al))
    }
}

/// Flag arguments of the records `recs` on the edge `key` (0 when the edge was not recorded).
pub fn xa_air_pwf_rec_args(recs: Val, key: Val, acc: Val) -> Val {
    if recs.is_none() {
        reverse(acc)
    } else {
        let a = xa_air_pwf_assoc(key, nth(3, head(recs)));
        xa_air_pwf_rec_args(tail(recs), key, cons((if a.is_none() { vec![sym("imm-i"), 0] } else { tail(a) }), acc))
    }
}

/// Block reference `ref` (arm `arm` of block `p`) with the flag arguments of its target appended.
pub fn xa_air_pwf_ref_args(ref_: Val, p: Val, arm: Val, blkidx: Val, bflags: Val) -> Val {
    let tg = blkidx.get(xa_air_v_op_arg1(ref_));
    let recs = (if tg.is_none() { None } else { bflags.get(tg) });
    if recs.is_none() {
        ref_
    } else {
        vec![
            sym("blk-ref"),
            xa_air_v_op_arg1(ref_),
            xa_append_fast(xa_air_v_op_arg2(ref_), xa_air_pwf_rec_args(recs, xa_air_pwf_ekey(p, arm), None))
        ]
    }
}

/// Block `p` with flag arguments on its `jump`/`br` edges and flag parameters for its own needed flags. A cycle
/// header of the second walk (`hdrs`) also names each of its flags in a `pwfc-<flag>` attribute for
/// xa-air-pwf-uncarry-fn.
pub fn xa_air_pwf_rw_block(blk: Val, p: Val, blkidx: Val, bflags: Val, hdrs: Val) -> Val {
    let term = xa_air_blk_term(blk);
    let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
    let top = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
    let reg_p = pairp(xa_air_pwf_edges(term, p, blkidx));
    let nargs = (if (!al_truthy(&(reg_p))) { targs } else { (if (top == "jump") { vec![xa_air_pwf_ref_args(head(targs), p, 0, blkidx, bflags)] } else { vec![
        head(targs),
        xa_air_pwf_ref_args(nth(1, targs), p, 1, blkidx, bflags),
        xa_air_pwf_ref_args(nth(2, targs), p, 2, blkidx, bflags)
    ] }) });
    let recs = bflags.get(p);
    let params = if recs.is_none() {
        xa_air_blk_params(blk)
    } else {
        xa_append_fast(xa_air_blk_params(blk), xa_air_pwf_flag_params(recs, None))
    };
    if (recs.is_none() && (nargs == targs)) {
        blk
    } else {
        xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            params,
            xa_air_blk_insts(blk),
            if al_truthy(&(reg_p)) {
                xa_air_mk_term(xa_air_term_op(term), nargs, xa_air_term_src(term), xa_air_term_attrs(term))
            } else {
                term
            },
            if hdrs.contains_key(p) {
                xa_air_pwf_carry_attrs(recs, xa_air_blk_attrs(blk))
            } else {
                xa_air_blk_attrs(blk)
            }
        )
    }
}

/// Block attributes `attrs` with a `pwfc-<flag>` entry for each flag record of `recs`.
pub fn xa_air_pwf_carry_attrs(recs: Val, attrs: Val) -> Val {
    if recs.is_none() {
        attrs
    } else {
        xa_air_pwf_carry_attrs(tail(recs), cons(concat("pwfc-", nth(0, head(recs))), attrs))
    }
}

/// i64 flag parameters of the records `recs`.
pub fn xa_air_pwf_flag_params(recs: Val, acc: Val) -> Val {
    if recs.is_none() {
        reverse(acc)
    } else {
        xa_air_pwf_flag_params(tail(recs), cons(vec![nth(0, head(recs)), "i64", None], acc))
    }
}

/// Rewrite the blocks `b..nb-1` (`xa-air-pwf-rw-block`) into a list.
pub fn xa_air_pwf_rw_blocks(blocks: Val, b: Val, nb: Val, blkidx: Val, bflags: Val, hdrs: Val, acc: Val) -> Val {
    if (b >= nb) {
        reverse(acc)
    } else {
        xa_air_pwf_rw_blocks(blocks, al_wrap((b + 1)), nb, blkidx, bflags, hdrs, cons(xa_air_pwf_rw_block(al_vec_ref(blocks, b), b, blkidx, bflags, hdrs), acc))
    }
}

/// Instructions `i..n-1` of `insts` followed by the list `tail`, as a vector.
pub fn xa_air_pwf_take(insts: Val, i: Val, n: Val, tail_2: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(xa_rev_prepend(acc, tail_2))
    } else {
        xa_air_pwf_take(insts, al_wrap((i + 1)), n, tail_2, cons(xa_air_v_inst_at(insts, i), acc))
    }
}

/// Number of trailing instructions of H that form its single-use sandbox check (`s = tc.load sandbox; c = s != 2`,
/// or just `c`): those move into the check block H2 (or die with H's checks).
pub fn xa_air_pwf_sb_tail(insts: Val, c: Val, uses: Val) -> Val {
    let n = xa_air_v_ninsts(insts);
    let last = (if (n > 0) { xa_air_v_inst_at(insts, al_wrap((n - 1))) } else { None });
    let c_p = ((!last.is_none()) && ((xa_air_pwf_dst(last) == c) && (uses.get(c) == 1)));
    let prev = (if (al_truthy(&(c_p)) && (n > 1)) { xa_air_v_inst_at(insts, al_wrap((n - 2))) } else { None });
    let s = (if prev.is_none() { None } else { xa_air_pwf_dst(prev) });
    if (!al_truthy(&(c_p))) {
        0
    } else if ((!s.is_none()) &&
        (xa_air_pwf_op(prev) == "l.tc.load") &&
        (uses.get(s) == 1) &&
        (xa_air_pwf_var(head(xa_air_inst_args(last))) == s)) {
        2
    } else {
        1
    }
}

/// Apply one decision to its check block H (read from the rewritten blocks `bv`): H's checks become
/// `br (flag == 0) H2 P` (P on the false arm, so the proven path is the fall-through) with the new block H2 (block
/// index `nid`) holding H's sandbox check and original terminator, or a plain `jump P` for a proof t. Returns
/// `(fl new-h h2-or-nil)`.
pub fn xa_air_pwf_rw_site(dec: Val, bv: Val, uses: Val, fl: Val, nid: Val) -> Val {
    let s = head(dec);
    let h = nth(0, s);
    let hb = al_vec_ref(bv, h);
    let insts = xa_air_blk_insts(hb);
    let n = xa_air_v_ninsts(insts);
    let term = xa_air_blk_term(hb);
    let k = xa_air_pwf_sb_tail(insts, xa_air_pwf_var(head(xa_air_term_args(term))), uses);
    let pref = vec![sym("blk-ref"), xa_air_blk_name(al_vec_ref(bv, nth(2, s))), None];
    if al_eq(tail(dec), true) {
        vec![
            fl,
            xa_air_mk_blk(
                h,
                xa_air_blk_name(hb),
                xa_air_blk_params(hb),
                xa_air_pwf_take(insts, 0, al_wrap((n - k)), None, None),
                xa_air_mk_term("jump", vec![pref], xa_air_term_src(term), None),
                xa_air_blk_attrs(hb)
            ),
            None
        ]
    } else {
        let tr = xa_air_pwf_fresh("pwt_", fl);
        let br = xa_air_pwf_fresh("pwfb_", tail(tr));
        let tst = xa_air_mk_inst(
            vec![vec![head(tr), "b1"]],
            "l.eq",
            vec![vec![sym("var"), tail(dec)], vec![sym("imm-i"), 0]],
            None,
            None,
            None
        );
        vec![
            tail(br),
            xa_air_mk_blk(
                h,
                xa_air_blk_name(hb),
                xa_air_blk_params(hb),
                xa_air_pwf_take(insts, 0, al_wrap((n - k)), vec![tst], None),
                xa_air_mk_term(
                    "br",
                    vec![vec![sym("var"), head(tr)], vec![sym("blk-ref"), head(br), None], pref],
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
    }
}

/// Apply every decision: `(fl hmap extra)` with `hmap` mapping each check block index to its new block and `extra`
/// the new H2 blocks (reverse order, indices from `nid`).
pub fn xa_air_pwf_rw_sites(decs: Val, bv: Val, uses: Val, fl: Val, hmap: Val, extra: Val, nid: Val) -> Val {
    if decs.is_none() {
        vec![fl, hmap, extra]
    } else {
        let r = xa_air_pwf_rw_site(head(decs), bv, uses, fl, nid);
        xa_air_pwf_rw_sites(tail(decs), bv, uses, nth(0, r), map_put(hmap, nth(0, head(head(decs))), nth(1, r)), (if (nth(2, r)).is_none() { extra } else { cons(nth(2, r), extra) }), (if (nth(2, r)).is_none() { nid } else { al_wrap((nid + 1)) }))
    }
}

/// Final block list: each block of `bv` (or its rewritten check block from `hmap`) followed by the new H2 blocks.
pub fn xa_air_pwf_assemble(bv: Val, i: Val, nb: Val, hmap: Val, extra: Val, acc: Val) -> Val {
    if (i >= nb) {
        xa_air_list_to_vec(xa_rev_prepend(acc, reverse(extra)))
    } else {
        let nbk = hmap.get(i);
        xa_air_pwf_assemble(bv, al_wrap((i + 1)), nb, hmap, extra, cons((if nbk.is_none() { al_vec_ref(bv, i) } else { nbk }), acc))
    }
}

/// Both proof walks: the first with cycle headers as barriers, then, when it met a cycle header that may carry proofs,
/// the second seeded with the first walk's exits and flag-name memo (its own flag records start empty) and given the
/// dominance data its header joins need. Returns `(exits fl hdrs)`.
pub fn xa_air_pwf_walks(rr: Val, blocks: Val, preds: Val, irr: Val, wsite: Val, fl0: Val) -> Val {
    let w1 = xa_air_pwf_walk(head(rr), blocks, preds, irr, tail(rr), wsite, HashMap::new(), fl0, None, HashMap::new());
    if ((nth(2, w1)).len() == 0) {
        w1
    } else {
        let fl1 = nth(1, w1);
        xa_air_pwf_walk(head(rr), blocks, preds, irr, tail(rr), wsite, nth(0, w1), vec![nth(0, fl1), None, nth(2, fl1), nth(3, fl1), nth(4, fl1)], xa_air_pwf_dom_info(rr, blocks, blocks.len(), preds), HashMap::new())
    }
}

/// Flag records `recs` with every forwarded incoming flag that no record of `names` defines replaced by 0 (a
/// first-walk flag that the second walk did not recreate; a 0 always runs the checks).
pub fn xa_air_pwf_sanitize(recs: Val, names: Val, acc: Val) -> Val {
    if recs.is_none() {
        reverse(acc)
    } else {
        let r = head(recs);
        xa_air_pwf_sanitize(tail(recs), names, cons(vec![nth(0, r), nth(1, r), nth(2, r), xa_air_pwf_sanitize_args(nth(3, r), names, None)], acc))
    }
}

/// Edge arguments `args` of one flag record with undefined incoming flags replaced by 0.
pub fn xa_air_pwf_sanitize_args(args: Val, names: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let o = tail(head(args));
        xa_air_pwf_sanitize_args(tail(args), names, cons(
            if (al_eq(xa_air_v_op_tag(o), sym("var")) && (!names.contains_key(xa_air_v_op_arg1(o)))) {
                cons(head(head(args)), vec![sym("imm-i"), 0])
            } else {
                head(args)
            },
            acc
        ))
    }
}

/// Run the pass on a function that has at least one ownership probe: sites, proof walks, decisions, needed flags and
/// the rewrite (followed by the CFG cleanup when a proof made a site's checks unreachable).
pub fn xa_air_pwf_run(fn_: Val, blocks: Val, nb: Val) -> Val {
    let blkidx = xa_air_fn_blkidx(fn_);
    let cfg = xa_air_pwf_cfg(blocks, 0, nb, blkidx, HashMap::new(), HashMap::new());
    let preds = head(cfg);
    let defs = xa_air_pwf_defs(blocks, 0, nb, None, 0, HashMap::new());
    let uses = xa_air_pwf_uses(blocks, 0, nb, HashMap::new());
    let sites = xa_air_pwf_sites(blocks, 0, nb, preds, defs, uses, blkidx, None);
    let rr = (if sites.is_none() { None } else { xa_air_opt_blks_rpo(blocks, blkidx) });
    let wr = if sites.is_none() {
        None
    } else {
        xa_air_pwf_walks(rr, blocks, preds, tail(cfg), xa_air_pwf_wsite(sites, HashMap::new()), vec![0, None, xa_air_fn_valtbl(fn_), blkidx, HashMap::new()])
    };
    let decs = (if wr.is_none() { None } else { xa_air_pwf_decide(sites, nth(0, wr), None) });
    if decs.is_none() {
        fn_
    } else {
        let fl = nth(1, wr);
        let fm = xa_air_pwf_flag_map(nth(1, fl), HashMap::new());
        let recs = xa_air_pwf_sanitize(nth(1, fl), fm, None);
        let need = xa_air_pwf_need(xa_air_pwf_dec_flags(decs, None), xa_air_pwf_flag_map(recs, HashMap::new()), HashMap::new());
        let bv = xa_air_list_to_vec(xa_air_pwf_rw_blocks(blocks, 0, nb, blkidx, xa_air_pwf_bflags(recs, need, HashMap::new()), nth(2, wr), None));
        let sr = xa_air_pwf_rw_sites(decs, bv, uses, fl, HashMap::new(), None, nb);
        let fn1 = xa_air_opt_rebuild_fn(fn_, xa_air_pwf_assemble(bv, 0, nb, nth(1, sr), nth(2, sr), None));
        if al_truthy(&(xa_air_pwf_any_elim_p(decs))) {
            xa_air_opt_l_cfg_dce(fn1)
        } else {
            fn1
        }
    }
}

/// True when some decision is a proof t (a site whose checks the rewrite bypasses entirely).
pub fn xa_air_pwf_any_elim_p(decs: Val) -> Val {
    if decs.is_none() {
        None
    } else if al_eq(tail(head(decs)), true) {
        true
    } else {
        xa_air_pwf_any_elim_p(tail(decs))
    }
}

/// Thread writable-container proofs between the chained inline FBIP updates of AIR-L function `fn` (see the module
/// header). A function without an ownership probe is returned unchanged after one cheap scan. When the entry block
/// heads a loop (a self tail call whose parameter guards all folded away), the walks run on a copy with a fresh
/// parameter-passing entry block in front (xa-air-opt-licm-entry-pre), so the old entry can take flag parameters;
/// the copy is kept only when the pass rewrote something.
pub fn xa_air_opt_pwf_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = (if vecp(blocks) { blocks.len() } else { 0 });
    if ((nb < 4) || (!(al_truthy(&(xa_air_pwf_any_probe_p(blocks, 0, nb)))))) {
        fn_
    } else if (!(al_truthy(&(xa_air_pwf_entry_loop_p(blocks, 0, nb, xa_air_blk_name(blocks[0])))))) {
        xa_air_pwf_run(fn_, blocks, nb)
    } else {
        let fn1 = xa_air_opt_rebuild_fn(
            fn_,
            xa_air_list_to_vec(
                xa_air_opt_licm_entry_pre(
                    xa_air_opt_licm_vec_to_list(blocks, al_wrap((nb - 1)), None),
                    None,
                    xa_air_fn_blkidx(fn_),
                    xa_air_fn_valtbl(fn_)
                )
            )
        );
        let b1 = xa_air_fn_blocks(fn1);
        let fn2 = xa_air_pwf_run(fn1, b1, b1.len());
        if al_eq(fn2, fn1) {
            fn_
        } else {
            fn2
        }
    }
}

/// True when the terminator of some block of `b..nb-1` names the entry block `ename` (a loop through the entry).
pub fn xa_air_pwf_entry_loop_p(blocks: Val, b: Val, nb: Val, ename: Val) -> Val {
    if (b >= nb) {
        None
    } else if al_truthy(&({
        let term = xa_air_blk_term(al_vec_ref(blocks, b));
        (if (!term.is_none()) { xa_air_pwf_names_blk_p(xa_air_term_args(term), ename) } else { None })
    })) {
        true
    } else {
        xa_air_pwf_entry_loop_p(blocks, al_wrap((b + 1)), nb, ename)
    }
}

/// True when some `blk-ref` operand of `ops` names the block `bname`.
pub fn xa_air_pwf_names_blk_p(ops: Val, bname: Val) -> Val {
    if ops.is_none() {
        None
    } else if (pairp(head(ops)) &&
        al_eq(xa_air_v_op_tag(head(ops)), sym("blk-ref")) &&
        (xa_air_v_op_arg1(head(ops)) == bname)) {
        true
    } else {
        xa_air_pwf_names_blk_p(tail(ops), bname)
    }
}

/// `(cm . dead)` over the blocks `b..nb-1`: `cm` maps each block name with `pwfc-` flags to the set of their parameter
/// indices, `dead` is the set of those flag names.
pub fn xa_air_pwf_carry_map(blocks: Val, b: Val, nb: Val, cm: Val, dead: Val) -> Val {
    if (b >= nb) {
        cons(cm, dead)
    } else {
        let blk = al_vec_ref(blocks, b);
        let names = xa_air_pwf_carry_names(xa_air_blk_attrs(blk), HashMap::new());
        if (names.len() == 0) {
            xa_air_pwf_carry_map(blocks, al_wrap((b + 1)), nb, cm, dead)
        } else {
            xa_air_pwf_carry_map(blocks, al_wrap((b + 1)), nb, map_put(cm, xa_air_blk_name(blk), xa_air_pwf_carry_idx(xa_air_blk_params(blk), 0, names, HashMap::new())), xa_air_pwf_carry_add(map_keys(names), dead))
        }
    }
}

/// Set `dead` with the names of `ns` added.
pub fn xa_air_pwf_carry_add(ns: Val, dead: Val) -> Val {
    if ns.is_none() {
        dead
    } else {
        xa_air_pwf_carry_add(tail(ns), map_put(dead, head(ns), true))
    }
}

/// Set of the flag names that the `pwfc-` attributes of `attrs` name.
pub fn xa_air_pwf_carry_names(attrs: Val, acc: Val) -> Val {
    if attrs.is_none() {
        acc
    } else if (stringp(head(attrs)) && al_truthy(&(string_eq_at(head(attrs), 0, "pwfc-")))) {
        xa_air_pwf_carry_names(tail(attrs), map_put(acc, (&head(attrs)[5..head(attrs).len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), true))
    } else {
        xa_air_pwf_carry_names(tail(attrs), acc)
    }
}

/// Set of the indices (from `j`) of the parameters of `params` named in `names`.
pub fn xa_air_pwf_carry_idx(params: Val, j: Val, names: Val, acc: Val) -> Val {
    if params.is_none() {
        acc
    } else {
        xa_air_pwf_carry_idx(tail(params), al_wrap((j + 1)), names, if names.contains_key(xa_air_v_param_name(head(params))) {
            map_put(acc, j, true)
        } else {
            acc
        })
    }
}

/// The elements of `xs` (from index `j`) whose indices are not in the set `ix`.
pub fn xa_air_pwf_drop_idx(xs: Val, j: Val, ix: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_pwf_drop_idx(tail(xs), al_wrap((j + 1)), ix, (if ix.contains_key(j) { acc } else { cons(head(xs), acc) }))
    }
}

/// Terminator operands `targs` with the flag arguments of every edge into a flagged header (`cm`) dropped.
pub fn xa_air_pwf_uncarry_targs(targs: Val, cm: Val, acc: Val) -> Val {
    if targs.is_none() {
        reverse(acc)
    } else {
        let o = head(targs);
        let ix = if (pairp(o) && al_eq(xa_air_v_op_tag(o), sym("blk-ref"))) {
            cm.get(xa_air_v_op_arg1(o))
        } else {
            None
        };
        xa_air_pwf_uncarry_targs(tail(targs), cm, cons(
            if ix.is_none() {
                o
            } else {
                vec![sym("blk-ref"), xa_air_v_op_arg1(o), xa_air_pwf_drop_idx(xa_air_v_op_arg2(o), 0, ix, None)]
            },
            acc
        ))
    }
}

/// Instructions of a block whose terminator `br c T F` tests `c = (l.eq 0 0)`, a revoked flag's site test: the
/// test's definition dropped when it is `c`'s only use, else unchanged (`(insts . jump-p)`).
pub fn xa_air_pwf_uncarry_test(insts: Val, term: Val, uses: Val) -> Val {
    let n = xa_air_v_ninsts(insts);
    let last = (if (n > 0) { xa_air_v_inst_at(insts, al_wrap((n - 1))) } else { None });
    let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
    let c = if ((!term.is_none()) && (xa_air_term_op(term).to_string() == "br") && (xa_list_len(targs) == 3)) {
        xa_air_pwf_var(head(targs))
    } else {
        None
    };
    let largs = (if last.is_none() { None } else { xa_air_inst_args(last) });
    if ((!c.is_none()) &&
        (xa_air_pwf_dst(last) == c) &&
        (xa_air_pwf_op(last) == "l.eq") &&
        (uses.get(c) == 1) &&
        (xa_list_len(largs) == 2) &&
        al_truthy(&(xa_air_pwf_imm_p(nth(0, largs), 0))) &&
        al_truthy(&(xa_air_pwf_imm_p(nth(1, largs), 0)))) {
        cons(xa_air_pwf_take(insts, 0, al_wrap((n - 1)), None, None), true)
    } else {
        cons(insts, None)
    }
}

/// The blocks `b..nb-1` of `bv` (flag substitution already applied) without the flag parameters of the headers in
/// `cm`, without their in-edge flag arguments, and with each site test on a revoked flag folded to a jump to its
/// check block, as a list.
pub fn xa_air_pwf_uncarry_blocks(bv: Val, b: Val, nb: Val, cm: Val, uses: Val, acc: Val) -> Val {
    if (b >= nb) {
        reverse(acc)
    } else {
        let blk = al_vec_ref(bv, b);
        let term = xa_air_blk_term(blk);
        let ix = cm.get(xa_air_blk_name(blk));
        let tr = xa_air_pwf_uncarry_test(xa_air_blk_insts(blk), term, uses);
        let nterm = (if term.is_none() { term } else { (if al_truthy(&(tail(tr))) { xa_air_mk_term("jump", vec![nth(1, xa_air_term_args(term))], xa_air_term_src(term), None) } else { xa_air_mk_term(
            xa_air_term_op(term),
            xa_air_pwf_uncarry_targs(xa_air_term_args(term), cm, None),
            xa_air_term_src(term),
            xa_air_term_attrs(term)
        ) }) });
        xa_air_pwf_uncarry_blocks(bv, al_wrap((b + 1)), nb, cm, uses, cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                if ix.is_none() {
                    xa_air_blk_params(blk)
                } else {
                    xa_air_pwf_drop_idx(xa_air_blk_params(blk), 0, ix, None)
                },
                head(tr),
                nterm,
                xa_air_blk_attrs(blk)
            ),
            acc
        ))
    }
}

/// Substitution map that replaces each flag name of `ns` by the immediate 0.
pub fn xa_air_pwf_zero_subst(ns: Val, m: Val) -> Val {
    if ns.is_none() {
        m
    } else {
        xa_air_pwf_zero_subst(tail(ns), map_put(m, head(ns), vec![sym("imm-i"), 0]))
    }
}

/// Revoke every loop-carried writable flag of AIR-L function `fn`: the `pwfc-` flag parameters of each cycle header
/// are removed with their edge arguments, every use becomes 0 and each site test on one jumps to its full checks,
/// which then run on every iteration. The ACR pass calls this before it puts a preemption poll, a GC safepoint that
/// may move or retire a container, at every cycle header.
pub fn xa_air_pwf_uncarry_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = (if vecp(blocks) { blocks.len() } else { 0 });
    let cd = xa_air_pwf_carry_map(blocks, 0, nb, HashMap::new(), HashMap::new());
    if (head(cd).len() == 0) {
        fn_
    } else {
        let bv = xa_air_opt_apply_subst_blks(
            blocks,
            0,
            nb,
            xa_air_pwf_zero_subst(map_keys(tail(cd)), HashMap::new()),
            None
        );
        let uses = xa_air_pwf_uses(bv, 0, nb, HashMap::new());
        xa_air_opt_rebuild_fn(
            fn_,
            xa_air_list_to_vec(xa_air_pwf_uncarry_blocks(bv, 0, nb, head(cd), uses, None))
        )
    }
}

/// True when AIR-H instruction `ins` is a freeze site (a call of `rt_fbip_strbuf_to_str` on one variable).
pub fn xa_air_sbf_site_p(ins: Val) -> Val {
    let args = xa_air_inst_args(ins);
    (
        (xa_air_pwf_op(ins) == "call.rt") &&
        (
            (xa_list_len(args) == 2) &&
            (
                (xa_air_v_callee_name(args) == "rt_fbip_strbuf_to_str") &&
                al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))
            )
        )
    )
}

/// True when some instruction of the blocks `b..nb-1` (from instruction `i` of block `b`) is a freeze site.
pub fn xa_air_sbf_any_p(blocks: Val, b: Val, nb: Val, i: Val) -> Val {
    if (b >= nb) {
        None
    } else if (i >= xa_air_v_ninsts(xa_air_blk_insts(al_vec_ref(blocks, b)))) {
        xa_air_sbf_any_p(blocks, al_wrap((b + 1)), nb, 0)
    } else if al_truthy(&(xa_air_sbf_site_p(xa_air_v_inst_at(xa_air_blk_insts(al_vec_ref(blocks, b)), i)))) {
        true
    } else {
        xa_air_sbf_any_p(blocks, b, nb, al_wrap((i + 1)))
    }
}

/// Operands whose value instruction `ins` may return: the operand of a check, a refinement or a copy, both arms of a
/// select, and the builder of a builder routine (an append or clear returns its builder when it reuses it in place;
/// `strbuf-new` takes a capacity, not a builder, and always returns a fresh one).
pub fn xa_air_sbf_alias_ops(ins: Val) -> Val {
    let op = xa_air_pwf_op(ins);
    let args = xa_air_inst_args(ins);
    let rtn = (if ((op == "call.rt") && pairp(tail(args))) { xa_air_v_callee_name(args) } else { None });
    if ((op == "h.check") || (op == "h.refine") || (op == "l.copy")) {
        args
    } else if ((op == "h.select") || (op == "l.select")) {
        tail(args)
    } else if ((!rtn.is_none()) && (!(rtn == "rt_b_strbuf_new")) && al_truthy(&(xa_word_strbuf_rt_p(rtn)))) {
        vec![nth(1, args)]
    } else {
        None
    }
}

/// True when the SSA name `m` is a variable operand of `ops` (at any depth).
pub fn xa_air_sbf_names_p(m: Val, ops: Val) -> Val {
    xa_air_sbf_in_p(m, xa_air_sbf_vars(ops, None))
}

/// True when `m` is an element of the list `xs`.
pub fn xa_air_sbf_in_p(m: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == m) {
        true
    } else {
        xa_air_sbf_in_p(m, tail(xs))
    }
}

/// Key of parameter `j` of block `b` in the incoming-argument map.
pub fn xa_air_sbf_pkey(b: Val, j: Val) -> Val {
    concat(b.to_string(), concat(" ", j.to_string()))
}

/// Map `m` with use record `u` added to the list of SSA name `n`.
pub fn xa_air_sbf_add(m: Val, n: Val, u: Val) -> Val {
    let old = m.get(n);
    map_put(m, n, cons(u, (if old.is_none() { None } else { old })))
}

/// True when operand worklist `stk` contains a block reference at any depth.
pub fn xa_air_sbf_blkref_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else if (!pairp(head(stk))) {
        xa_air_sbf_blkref_p(tail(stk))
    } else if al_eq(head(head(stk)), sym("blk-ref")) {
        true
    } else {
        xa_air_sbf_blkref_p(xa_append_fast(head(stk), tail(stk)))
    }
}

/// Use records `(b pos kind x)` of every `var` (at any depth) of operand worklist `stk` into map `m`.
pub fn xa_air_sbf_use_stk(stk: Val, b: Val, pos: Val, kind: Val, x: Val, m: Val) -> Val {
    if stk.is_none() {
        m
    } else {
        let o = head(stk);
        if (!pairp(o)) {
            xa_air_sbf_use_stk(tail(stk), b, pos, kind, x, m)
        } else if (al_eq(head(o), sym("var")) && pairp(tail(o))) {
            xa_air_sbf_use_stk(tail(stk), b, pos, kind, x, xa_air_sbf_add(m, nth(1, o), vec![b, pos, kind, x]))
        } else {
            xa_air_sbf_use_stk(xa_append_fast(o, tail(stk)), b, pos, kind, x, m)
        }
    }
}

/// Variable names (at any depth) of operand worklist `stk`, consed onto `acc`.
pub fn xa_air_sbf_vars(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let o = head(stk);
        if (!pairp(o)) {
            xa_air_sbf_vars(tail(stk), acc)
        } else if (al_eq(head(o), sym("var")) && pairp(tail(o))) {
            xa_air_sbf_vars(tail(stk), cons(nth(1, o), acc))
        } else {
            xa_air_sbf_vars(xa_append_fast(o, tail(stk)), acc)
        }
    }
}

/// Scan state `(defs uses pin)` with the arguments `args` (from index `j`) of an edge into block index `tg`: each
/// variable gets an 'arg use `(tg . j)` and joins the incoming list of that parameter.
pub fn xa_air_sbf_arg_uses(args: Val, j: Val, tg: Val, b: Val, pos: Val, sc: Val) -> Val {
    if args.is_none() {
        sc
    } else {
        let a = head(args);
        xa_air_sbf_arg_uses(tail(args), al_wrap((j + 1)), tg, b, pos, if al_eq(xa_air_v_op_tag(a), sym("var")) {
            vec![
                nth(0, sc),
                xa_air_sbf_add(nth(1, sc), xa_air_v_op_arg1(a), vec![b, pos, sym("arg"), cons(tg, j)]),
                xa_air_sbf_add(nth(2, sc), xa_air_sbf_pkey(tg, j), xa_air_v_op_arg1(a))
            ]
        } else {
            sc
        })
    }
}

/// Scan state with the terminator operands `targs` of block `b`: jump and br targets bind arguments, and any other
/// operand is an opaque use.
pub fn xa_air_sbf_term_uses(targs: Val, b: Val, pos: Val, blkidx: Val, sc: Val) -> Val {
    if targs.is_none() {
        sc
    } else {
        let o = head(targs);
        let tg = if (pairp(o) && al_eq(xa_air_v_op_tag(o), sym("blk-ref"))) {
            blkidx.get(xa_air_v_op_arg1(o))
        } else {
            None
        };
        xa_air_sbf_term_uses(tail(targs), b, pos, blkidx, if tg.is_none() {
            vec![nth(0, sc), xa_air_sbf_use_stk(vec![o], b, pos, sym("opaque"), None, nth(1, sc)), nth(2, sc)]
        } else {
            xa_air_sbf_arg_uses(xa_air_v_op_arg2(o), 0, tg, b, pos, sc)
        })
    }
}

/// Definition records `(b -1 nil j)` of the parameters `ps` (from index `j`) of block `b` into map `m`.
pub fn xa_air_sbf_param_defs(ps: Val, j: Val, b: Val, m: Val) -> Val {
    if ps.is_none() {
        m
    } else {
        xa_air_sbf_param_defs(tail(ps), al_wrap((j + 1)), b, map_put(m, xa_air_v_param_name(head(ps)), vec![b, -1, None, j]))
    }
}

/// Scan state with the instructions `i..n-1` of block `b`: definitions `(b i ins)` and their operand uses ('inst,
/// or 'opaque for an instruction that names a block).
pub fn xa_air_sbf_scan_insts(insts: Val, i: Val, n: Val, b: Val, sc: Val) -> Val {
    if (i >= n) {
        sc
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let args = xa_air_inst_args(ins);
        let d = xa_air_pwf_dst(ins);
        xa_air_sbf_scan_insts(insts, al_wrap((i + 1)), n, b, vec![
            (if d.is_none() { nth(0, sc) } else { map_put(nth(0, sc), d, vec![b, i, ins]) }),
            xa_air_sbf_use_stk(args, b, i, (if al_truthy(&(xa_air_sbf_blkref_p(args))) { sym("opaque") } else { sym("inst") }), ins, nth(1, sc)),
            nth(2, sc)
        ])
    }
}

/// Scan state `(defs uses pin)` of the blocks `b..nb-1`; terminator uses sit at position `ninsts`.
pub fn xa_air_sbf_scan(blocks: Val, b: Val, nb: Val, blkidx: Val, sc: Val) -> Val {
    if (b >= nb) {
        sc
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let n = xa_air_v_ninsts(insts);
        let sc1 = xa_air_sbf_scan_insts(insts, 0, n, b, vec![xa_air_sbf_param_defs(xa_air_blk_params(blk), 0, b, nth(0, sc)), nth(1, sc), nth(2, sc)]);
        let term = xa_air_blk_term(blk);
        xa_air_sbf_scan(blocks, al_wrap((b + 1)), nb, blkidx, if term.is_none() {
            sc1
        } else {
            xa_air_sbf_term_uses(xa_air_term_args(term), b, n, blkidx, sc1)
        })
    }
}

/// Names the definition record `d` aliases: the alias operands of its instruction (xa-air-sbf-alias-ops), or every
/// argument passed to a block parameter.
pub fn xa_air_sbf_def_links(d: Val, pin: Val) -> Val {
    if d.is_none() {
        None
    } else if (nth(1, d) == -1) {
        pin.get(xa_air_sbf_pkey(nth(0, d), nth(3, d)))
    } else {
        xa_air_sbf_vars(xa_air_sbf_alias_ops(nth(2, d)), None)
    }
}

/// Names the use records `us` of the SSA name `m` alias (the destination of an instruction that may return `m`, the
/// parameter a block argument binds), consed onto `acc`.
pub fn xa_air_sbf_use_links(m: Val, us: Val, blocks: Val, acc: Val) -> Val {
    if us.is_none() {
        acc
    } else {
        let u = head(us);
        let k = nth(2, u);
        let p = if al_eq(k, sym("arg")) {
            nth(tail(nth(3, u)), xa_air_blk_params(al_vec_ref(blocks, head(nth(3, u)))))
        } else {
            None
        };
        let nm = (if al_eq(k, sym("arg")) { (if p.is_none() { None } else { xa_air_v_param_name(p) }) } else { (if (al_eq(k, sym("inst")) && al_truthy(&(xa_air_sbf_names_p(m, xa_air_sbf_alias_ops(nth(3, u)))))) { xa_air_pwf_dst(nth(3, u)) } else { None }) });
        xa_air_sbf_use_links(m, tail(us), blocks, (if nm.is_none() { acc } else { cons(nm, acc) }))
    }
}

/// Class `cls` (name -> t) closed over the worklist `wl` (see xa-air-sbf-def-links and xa-air-sbf-use-links).
pub fn xa_air_sbf_class(wl: Val, cls: Val, defs: Val, uses: Val, pin: Val, blocks: Val) -> Val {
    if wl.is_none() {
        cls
    } else if cls.contains_key(head(wl)) {
        xa_air_sbf_class(tail(wl), cls, defs, uses, pin, blocks)
    } else {
        let m = head(wl);
        xa_air_sbf_class(xa_append_fast(
            xa_air_sbf_def_links(defs.get(m), pin),
            xa_air_sbf_use_links(m, uses.get(m), blocks, tail(wl))
        ), map_put(cls, m, true), defs, uses, pin, blocks)
    }
}

/// True when every occurrence of SSA name `m` among call arguments `xs` (starting at 0-based index `j`) sits in a
/// direct `(var m)` operand whose bit is set in borrow mask `bm` (guaranteed non-escaping by `xa_comp_borrow.aln`).
pub fn xa_air_sbf_borrow_args_ok_p(m: Val, xs: Val, j: Val, bm: Val) -> Val {
    if xs.is_none() {
        true
    } else {
        let a = head(xs);
        if (pairp(a) && al_eq(head(a), sym("var")) && pairp(tail(a)) && tail(tail(a)).is_none()) {
            if (nth(1, a) == m) {
                if (j < 60) {
                    if (!((bm & al_wrap((1 << (j & 63)))) == 0)) {
                        xa_air_sbf_borrow_args_ok_p(m, tail(xs), al_wrap((j + 1)), bm)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                xa_air_sbf_borrow_args_ok_p(m, tail(xs), al_wrap((j + 1)), bm)
            }
        } else if al_truthy(&(xa_air_sbf_names_p(m, vec![a]))) {
            None
        } else {
            xa_air_sbf_borrow_args_ok_p(m, tail(xs), al_wrap((j + 1)), bm)
        }
    }
}

/// True when `ins` is a direct `call` carrying a verified `(attr bmask B)` and every occurrence of `m` in its
/// operands is lent to a proven `&` borrow slot (never a non-borrowing sibling argument or callee).
pub fn xa_air_sbf_borrow_call_p(m: Val, ins: Val) -> Val {
    if (!(xa_air_pwf_op(ins) == "call")) {
        None
    } else {
        let bh = xa_air_v_get_attr(xa_air_inst_attrs(ins), "bmask");
        let args = xa_air_inst_args(ins);
        if pairp(bh) {
            if numberp(tail(bh)) {
                if (tail(bh) > 0) {
                    if pairp(args) {
                        if (!(al_truthy(&(xa_air_sbf_names_p(m, vec![head(args)]))))) {
                            xa_air_sbf_borrow_args_ok_p(m, tail(args), 0, tail(bh))
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// True when the use record `u` of the class member `m` neither extends the class (a block argument, an alias
/// operand) nor only reads its value (the builder length, predicate, both to-str calls, identity/nil tests, or a
/// verified `&` borrow slot of a direct `call`).
pub fn xa_air_sbf_escape_p(m: Val, u: Val) -> Val {
    let k = nth(2, u);
    if al_eq(k, sym("arg")) {
        None
    } else if (!(al_eq(k, sym("inst")))) {
        true
    } else {
        let ins = nth(3, u);
        let op = xa_air_pwf_op(ins);
        let rtn = (if (op == "call.rt") { xa_air_v_callee_name(xa_air_inst_args(ins)) } else { None });
        (!(al_truthy(&(xa_air_sbf_names_p(m, xa_air_sbf_alias_ops(ins)))) ||
            (op == "h.is") ||
            (op == "h.eq") ||
            (op == "h.null") ||
            (rtn == "rt_b_strbuf_len") ||
            (rtn == "rt_b_strbufp") ||
            (rtn == "rt_b_strbuf_to_str") ||
            (rtn == "rt_fbip_strbuf_to_str") ||
            al_truthy(&(xa_air_sbf_borrow_call_p(m, ins)))))
    }
}

/// True when some use record of `us` (the uses of class member `m`) escapes.
pub fn xa_air_sbf_any_escape_p(m: Val, us: Val) -> Val {
    if us.is_none() {
        None
    } else if al_truthy(&(xa_air_sbf_escape_p(m, head(us)))) {
        true
    } else {
        xa_air_sbf_any_escape_p(m, tail(us))
    }
}

/// True when some use record of `us` lies in block `x` after position `pos` (-2: anywhere in the block).
pub fn xa_air_sbf_use_in_p(us: Val, x: Val, pos: Val) -> Val {
    if us.is_none() {
        None
    } else if ((nth(0, head(us)) == x) && (nth(1, head(us)) > pos)) {
        true
    } else {
        xa_air_sbf_use_in_p(tail(us), x, pos)
    }
}

/// Block indices of `xs` not in the set `seen`, consed onto `acc`.
pub fn xa_air_sbf_unseen(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if seen.contains_key(head(xs)) {
        xa_air_sbf_unseen(tail(xs), seen, acc)
    } else {
        xa_air_sbf_unseen(tail(xs), map_put(seen, head(xs), true), cons(head(xs), acc))
    }
}

/// Set `seen` with the block indices of `xs` added.
pub fn xa_air_sbf_mark(xs: Val, seen: Val) -> Val {
    if xs.is_none() {
        seen
    } else {
        xa_air_sbf_mark(tail(xs), map_put(seen, head(xs), true))
    }
}

/// True when a use of `us` is reachable along the blocks of worklist `wl` before the path enters block `db` (the
/// value's definition block, nil when unknown); `seen` holds the blocks already queued.
pub fn xa_air_sbf_reach_p(wl: Val, db: Val, us: Val, succ: Val, seen: Val) -> Val {
    if wl.is_none() {
        None
    } else {
        let x = head(wl);
        if ((!db.is_none()) && (x == db)) {
            xa_air_sbf_reach_p(tail(wl), db, us, succ, seen)
        } else if al_truthy(&(xa_air_sbf_use_in_p(us, x, -2))) {
            true
        } else {
            let nx = xa_air_sbf_unseen(succ.get(x), seen, None);
            xa_air_sbf_reach_p(xa_append_fast(nx, tail(wl)), db, us, succ, xa_air_sbf_mark(nx, seen))
        }
    }
}

/// True when class member `m` may be used after the freeze site at instruction `si` of block `sb`: a later use in
/// that block (unless `m` is only defined there after the site), or a use reachable from the block's successors.
pub fn xa_air_sbf_live_after_p(m: Val, sb: Val, si: Val, defs: Val, uses: Val, succ: Val) -> Val {
    let d = defs.get(m);
    let db = (if d.is_none() { None } else { nth(0, d) });
    let us = uses.get(m);
    if ((!db.is_none()) && (db == sb) && (nth(1, d) > si)) {
        None
    } else if al_truthy(&(xa_air_sbf_use_in_p(us, sb, si))) {
        true
    } else {
        let s0 = succ.get(sb);
        xa_air_sbf_reach_p(s0, db, us, succ, xa_air_sbf_mark(s0, HashMap::new()))
    }
}

/// True when no member of `ms` escapes or is live after the freeze site at instruction `i` of block `b`.
pub fn xa_air_sbf_members_ok_p(ms: Val, b: Val, i: Val, defs: Val, uses: Val, succ: Val) -> Val {
    if ms.is_none() {
        true
    } else if al_truthy(&(xa_air_sbf_any_escape_p(head(ms), uses.get(head(ms))))) {
        None
    } else if al_truthy(&(xa_air_sbf_live_after_p(head(ms), b, i, defs, uses, succ))) {
        None
    } else {
        xa_air_sbf_members_ok_p(tail(ms), b, i, defs, uses, succ)
    }
}

/// Successor map (block index -> list) of the blocks `b..nb-1`: every block an instruction or the terminator names,
/// plus each handler block of `hl` (an exception may reach a handler from anywhere).
pub fn xa_air_sbf_succ(blocks: Val, b: Val, nb: Val, blkidx: Val, hl: Val, m: Val) -> Val {
    if (b >= nb) {
        m
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        let r0 = xa_air_pwf_irr_insts(insts, 0, xa_air_v_ninsts(insts), blkidx, HashMap::new());
        let r1 = (if term.is_none() { r0 } else { xa_air_pwf_irr_stk(xa_air_term_args(term), blkidx, r0) });
        xa_air_sbf_succ(blocks, al_wrap((b + 1)), nb, blkidx, hl, map_put(m, b, xa_append_fast(hl, map_keys(r1))))
    }
}

/// Indices of the handler blocks of `b..nb-1`, consed onto `acc`.
pub fn xa_air_sbf_handlers(blocks: Val, b: Val, nb: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "handler"))) {
        xa_air_sbf_handlers(blocks, al_wrap((b + 1)), nb, cons(b, acc))
    } else {
        xa_air_sbf_handlers(blocks, al_wrap((b + 1)), nb, acc)
    }
}

/// Demoted site set ("b i" -> t) of the freeze sites among the instructions of the blocks `b..nb-1` (from
/// instruction `i`) that fail xa-air-sbf-members-ok-p.
pub fn xa_air_sbf_demote(blocks: Val, b: Val, nb: Val, i: Val, sc: Val, succ: Val, dem: Val) -> Val {
    if (b >= nb) {
        dem
    } else if (i >= xa_air_v_ninsts(xa_air_blk_insts(al_vec_ref(blocks, b)))) {
        xa_air_sbf_demote(blocks, al_wrap((b + 1)), nb, 0, sc, succ, dem)
    } else {
        let ins = xa_air_v_inst_at(xa_air_blk_insts(al_vec_ref(blocks, b)), i);
        xa_air_sbf_demote(blocks, b, nb, al_wrap((i + 1)), sc, succ, if (al_truthy(&(xa_air_sbf_site_p(ins))) &&
                (!(al_truthy(&(xa_air_sbf_members_ok_p(map_keys(xa_air_sbf_class(vec![xa_air_v_op_arg1(nth(1, xa_air_inst_args(ins)))], HashMap::new(), nth(0, sc), nth(1, sc), nth(2, sc), blocks)), b, i, nth(0, sc), nth(1, sc), succ)))))) {
            map_put(dem, xa_air_sbf_pkey(b, i), true)
        } else {
            dem
        })
    }
}

/// The instructions `i..n-1` of block `b` (list `acc` reversed in front) with every demoted site calling the copying
/// `rt_b_strbuf_to_str`, as a vector.
pub fn xa_air_sbf_rw_insts(insts: Val, i: Val, n: Val, b: Val, dem: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        xa_air_sbf_rw_insts(insts, al_wrap((i + 1)), n, b, dem, cons(
            if dem.contains_key(xa_air_sbf_pkey(b, i)) {
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    xa_air_inst_op(ins),
                    cons(vec![sym("imm-sym"), "rt_b_strbuf_to_str"], tail(xa_air_inst_args(ins))),
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                )
            } else {
                ins
            },
            acc
        ))
    }
}

/// The blocks `b..nb-1` with their demoted sites rewritten (xa-air-sbf-rw-insts), as a list.
pub fn xa_air_sbf_rw_blocks(blocks: Val, b: Val, nb: Val, dem: Val, acc: Val) -> Val {
    if (b >= nb) {
        reverse(acc)
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        xa_air_sbf_rw_blocks(blocks, al_wrap((b + 1)), nb, dem, cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                xa_air_sbf_rw_insts(insts, 0, xa_air_v_ninsts(insts), b, dem, None),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            ),
            acc
        ))
    }
}

/// Check every freeze site of AIR-H function `fn` (see the section header): a site that fails calls the copying
/// `rt_b_strbuf_to_str` instead. A function without a site is returned unchanged after one scan.
pub fn xa_air_sbf_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = (if vecp(blocks) { blocks.len() } else { 0 });
    if (!(al_truthy(&(xa_air_sbf_any_p(blocks, 0, nb, 0))))) {
        fn_
    } else {
        let blkidx = xa_air_fn_blkidx(fn_);
        let sc = xa_air_sbf_scan(blocks, 0, nb, blkidx, vec![HashMap::new(), HashMap::new(), HashMap::new()]);
        let succ = xa_air_sbf_succ(blocks, 0, nb, blkidx, xa_air_sbf_handlers(blocks, 0, nb, None), HashMap::new());
        let dem = xa_air_sbf_demote(blocks, 0, nb, 0, sc, succ, HashMap::new());
        if (dem.len() == 0) {
            fn_
        } else {
            xa_air_opt_rebuild_fn(fn_, xa_air_list_to_vec(xa_air_sbf_rw_blocks(blocks, 0, nb, dem, None)))
        }
    }
}

