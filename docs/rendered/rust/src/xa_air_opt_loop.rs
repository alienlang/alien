// [Alien pure view (rust) | 169 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// True when the function carries the `loop-opt` attribute that enables this pass.
pub fn xa_air_opt_loop_enabled_p(fn_: Val) -> Val {
    xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn_), "loop-opt")
}

/// True when an operand is a block reference.
pub fn xa_air_opt_loop_ref_p(a: Val) -> Val {
    (pairp(a) && al_eq(head(a), sym("blk-ref")))
}

/// Integer value of an `imm-i` operand, or nil.
pub fn xa_air_opt_loop_imm(a: Val) -> Val {
    if (pairp(a) &&
        al_eq(head(a), sym("imm-i")) &&
        pairp(tail(a)) &&
        numberp(nth(1, a)) &&
        (!(f64p(nth(1, a))))) {
        nth(1, a)
    } else {
        None
    }
}

/// Instruction defining SSA value `vn` (validated against the blocks), or nil for parameters and unknown names.
pub fn xa_air_opt_loop_def(vn: Val, fx: Val) -> Val {
    let site = xa_air_opt_licm_site(vn, fx[2], fx[0]);
    if site.is_none() {
        None
    } else {
        nth(1, site)
    }
}

/// Defining block id of SSA value `vn`, or nil.
pub fn xa_air_opt_loop_dblk(vn: Val, fx: Val) -> Val {
    let site = xa_air_opt_licm_site(vn, fx[2], fx[0]);
    if site.is_none() {
        None
    } else {
        nth(0, site)
    }
}

/// Opcode string of the instruction defining operand `a`, or nil.
pub fn xa_air_opt_loop_def_op(a: Val, fx: Val) -> Val {
    let ins = (if al_truthy(&(xa_air_opt_licm_var_p(a))) { xa_air_opt_loop_def(nth(1, a), fx) } else { None });
    if ins.is_none() {
        None
    } else {
        xa_air_opt_licm_opstr(xa_air_inst_op(ins))
    }
}

/// Operand list of the instruction defining operand `a`, or nil.
pub fn xa_air_opt_loop_def_args(a: Val, fx: Val) -> Val {
    let ins = (if al_truthy(&(xa_air_opt_licm_var_p(a))) { xa_air_opt_loop_def(nth(1, a), fx) } else { None });
    if ins.is_none() {
        None
    } else {
        xa_air_inst_args(ins)
    }
}

/// True when a fact list carries `(kind k)` for the kind string `k`.
pub fn xa_air_opt_loop_kind_p(facts: Val, k: Val) -> Val {
    if facts.is_none() {
        None
    } else if (pairp(head(facts)) &&
        (head(head(facts)).to_string() == "kind") &&
        pairp(tail(head(facts))) &&
        ((nth(1, head(facts))).to_string() == k)) {
        true
    } else {
        xa_air_opt_loop_kind_p(tail(facts), k)
    }
}

/// Index of the parameter named `vn` in a parameter list, or -1.
pub fn xa_air_opt_loop_param_idx(params: Val, vn: Val, k: i64) -> Val {
    if params.is_none() {
        -1
    } else if (nth(0, head(params)) == vn) {
        k
    } else {
        xa_air_opt_loop_param_idx(tail(params), vn, al_wrap((k + 1)))
    }
}

/// Fresh block name `base` + `sfx` + n not present in the block index or the `taken` map.
pub fn xa_air_opt_loop_fresh_blk(base: Val, sfx: Val, n: i64, blkidx: Val, taken: Val) -> Val {
    let cand = concat(base, concat(sfx, number_to_string(n)));
    if (blkidx.contains_key(cand) || taken.contains_key(cand)) {
        xa_air_opt_loop_fresh_blk(base, sfx, al_wrap((n + 1)), blkidx, taken)
    } else {
        cand
    }
}

/// Variable operands naming each parameter of a parameter list, in order.
pub fn xa_air_opt_loop_param_vars(params: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_loop_param_vars(tail(params), cons(vec![sym("var"), nth(0, head(params))], acc))
    }
}

/// Number of code-emitting instructions (free re-tags and constants excluded) of the blocks `bids`.
pub fn xa_air_opt_loop_ninsts(bids: Val, blocks: Val, acc: i64) -> Val {
    if bids.is_none() {
        acc
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, head(bids)));
        xa_air_opt_loop_ninsts(tail(bids), blocks, xa_air_opt_loop_ncost(insts, 0, insts.len(), acc))
    }
}

/// Adds the code-emitting instructions of insts[i..n) to a count.
pub fn xa_air_opt_loop_ncost(insts: Val, i: i64, n: i64, acc: i64) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_opt_loop_ncost(insts, al_wrap((i + 1)), n, if al_truthy(&(xa_air_opt_licm_free_op_p(xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i)))))) {
            acc
        } else {
            al_wrap((acc + 1))
        })
    }
}

/// Facts of a fact list without `len-of` entries (which would name values of another scope).
pub fn xa_air_opt_loop_local_facts(facts: Val, acc: Val) -> Val {
    if facts.is_none() {
        reverse(acc)
    } else if (pairp(head(facts)) && (head(head(facts)).to_string() == "len-of")) {
        xa_air_opt_loop_local_facts(tail(facts), acc)
    } else {
        xa_air_opt_loop_local_facts(tail(facts), cons(head(facts), acc))
    }
}

/// Block references of a terminator operand list (`blk-ref` operands and `sw-arm` targets), in order.
pub fn xa_air_opt_loop_refs(args: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let a = head(args);
        let r = (if al_truthy(&(xa_air_opt_loop_ref_p(a))) { a } else { (if (pairp(a) && al_eq(head(a), sym("sw-arm"))) { nth(2, a) } else { None }) });
        xa_air_opt_loop_refs(tail(args), (if al_truthy(&(xa_air_opt_loop_ref_p(r))) { cons(r, acc) } else { acc }))
    }
}

/// Block references of a block's terminator.
pub fn xa_air_opt_loop_blk_refs(blk: Val) -> Val {
    let term = xa_air_blk_term(blk);
    if term.is_none() {
        None
    } else {
        xa_air_opt_loop_refs(xa_air_term_args(term), None)
    }
}

/// Block references among `refs` that target block `name`.
pub fn xa_air_opt_loop_refs_to(refs: Val, name: Val, acc: Val) -> Val {
    if refs.is_none() {
        reverse(acc)
    } else if (nth(1, head(refs)) == name) {
        xa_air_opt_loop_refs_to(tail(refs), name, cons(head(refs), acc))
    } else {
        xa_air_opt_loop_refs_to(tail(refs), name, acc)
    }
}

/// Edge arguments of the single edge from block `blk` to block `name`, or 'no when there is not exactly one.
pub fn xa_air_opt_loop_edge_args(blk: Val, name: Val) -> Val {
    let rs = xa_air_opt_loop_refs_to(xa_air_opt_loop_blk_refs(blk), name, None);
    if (pairp(rs) && tail(rs).is_none()) {
        nth(2, head(rs))
    } else {
        sym("no")
    }
}

/// Rewrites one block reference: its target renamed through `bmap`, and `extra` appended to its arguments when it
/// targets `ext-name`.
pub fn xa_air_opt_loop_rt_ref(r: Val, bmap: Val, ext_name: Val, extra: Val) -> Val {
    let args = (if (nth(1, r) == ext_name) { append(nth(2, r), extra) } else { nth(2, r) });
    vec![
        sym("blk-ref"),
        (if bmap.contains_key(nth(1, r)) { bmap.get(nth(1, r)) } else { nth(1, r) }),
        args
    ]
}

/// Rewrites the block references of a terminator operand list (see xa-air-opt-loop-rt-ref).
pub fn xa_air_opt_loop_rt_args(args: Val, bmap: Val, ext_name: Val, extra: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let a = head(args);
        let na = (if al_truthy(&(xa_air_opt_loop_ref_p(a))) { xa_air_opt_loop_rt_ref(a, bmap, ext_name, extra) } else { (if (pairp(a) && al_eq(head(a), sym("sw-arm")) && al_truthy(&(xa_air_opt_loop_ref_p(nth(2, a))))) { vec![sym("sw-arm"), nth(1, a), xa_air_opt_loop_rt_ref(nth(2, a), bmap, ext_name, extra)] } else { a }) });
        xa_air_opt_loop_rt_args(tail(args), bmap, ext_name, extra, cons(na, acc))
    }
}

/// Terminator with its targets renamed through `bmap` and `extra` arguments appended on the edge to `ext-name`.
pub fn xa_air_opt_loop_rt_term(term: Val, bmap: Val, ext_name: Val, extra: Val) -> Val {
    if term.is_none() {
        term
    } else {
        xa_air_mk_term(
            xa_air_term_op(term),
            xa_air_opt_loop_rt_args(xa_air_term_args(term), bmap, ext_name, extra, None),
            xa_air_term_src(term),
            xa_air_term_attrs(term)
        )
    }
}

/// Block with a replaced instruction vector and terminator.
pub fn xa_air_opt_loop_with(blk: Val, insts: Val, term: Val) -> Val {
    xa_air_mk_blk(
        xa_air_blk_id(blk),
        xa_air_blk_name(blk),
        xa_air_blk_params(blk),
        insts,
        term,
        xa_air_blk_attrs(blk)
    )
}

/// Block whose terminator is renamed through `bmap` (see xa-air-opt-loop-rt-term).
pub fn xa_air_opt_loop_retarget(blk: Val, bmap: Val, ext_name: Val, extra: Val) -> Val {
    xa_air_opt_loop_with(blk, xa_air_blk_insts(blk), xa_air_opt_loop_rt_term(xa_air_blk_term(blk), bmap, ext_name, extra))
}

/// `jump` terminator along block reference `r`.
pub fn xa_air_opt_loop_jump(r: Val) -> Val {
    xa_air_mk_term("jump", vec![r], None, None)
}

/// True when every successor of the blocks `bids` other than the header lies in the loop body.
pub fn xa_air_opt_loop_closed_p(bids: Val, h: Val, body: Val, blocks: Val, blkidx: Val) -> Val {
    if bids.is_none() {
        true
    } else if (head(bids) == h) {
        xa_air_opt_loop_closed_p(tail(bids), h, body, blocks, blkidx)
    } else if al_truthy(&(xa_air_opt_loop_refs_in_p(xa_air_opt_loop_blk_refs(al_vec_ref(blocks, head(bids))), body, blkidx))) {
        xa_air_opt_loop_closed_p(tail(bids), h, body, blocks, blkidx)
    } else {
        None
    }
}

/// True when every block reference targets a body block.
pub fn xa_air_opt_loop_refs_in_p(refs: Val, body: Val, blkidx: Val) -> Val {
    if refs.is_none() {
        true
    } else if body.contains_key(blkidx.get(nth(1, head(refs)))) {
        xa_air_opt_loop_refs_in_p(tail(refs), body, blkidx)
    } else {
        None
    }
}

/// Function context #(blocks blkidx valtbl preds-m rpo idom hm rn), or nil when the function has no natural loop.
pub fn xa_air_opt_loop_fcx(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let blkidx = xa_air_fn_blkidx(fn_);
    let pri = xa_air_opt_blks_pri(blocks, blkidx);
    let rpo = nth(1, pri);
    let idom = nth(2, pri);
    let hm = xa_air_opt_licm_backedges(rpo, blocks, blkidx, idom, HashMap::new());
    if (hm.len() == 0) {
        None
    } else {
        vec![
            blocks,
            blkidx,
            xa_air_fn_valtbl(fn_),
            nth(0, pri),
            rpo,
            idom,
            hm,
            xa_air_opt_build_rpo_num(rpo, 0, HashMap::new())
        ]
    }
}

/// True when a non-header block of `bids` is itself a loop header (the loop is not innermost).
pub fn xa_air_opt_loop_nested_p(bids: Val, h: Val, hm: Val) -> Val {
    if bids.is_none() {
        None
    } else if ((!(head(bids) == h)) && hm.contains_key(head(bids))) {
        true
    } else {
        xa_air_opt_loop_nested_p(tail(bids), h, hm)
    }
}

/// Canonical innermost loop #(h body bids latch pre hname latch-args pre-args) for header `h`, or nil. `pre` is the
/// unique outside predecessor, or 'entry for an entry-block header (which needs a preheader before any rewrite).
pub fn xa_air_opt_loop_rec(h: Val, fx: Val) -> Val {
    let blocks = fx[0];
    let preds_m = fx[3];
    let latches = fx[6].get(h);
    let body = xa_air_opt_licm_body_wl(latches, map_put(HashMap::new(), h, true), preds_m, fx[7]);
    let bids = xa_air_opt_licm_body_order(fx[4], body, None);
    let outs = xa_air_opt_licm_outside_preds(preds_m.get(h), body, None);
    let hname = xa_air_blk_name(al_vec_ref(blocks, h));
    let pre = (if (h == 0) { (if outs.is_none() { sym("entry") } else { None }) } else { (if (pairp(outs) && tail(outs).is_none()) { head(outs) } else { None }) });
    let la = if (pairp(latches) && tail(latches).is_none()) {
        xa_air_opt_loop_edge_args(al_vec_ref(blocks, head(latches)), hname)
    } else {
        sym("no")
    };
    let pa = (if numberp(pre) { xa_air_opt_loop_edge_args(al_vec_ref(blocks, pre), hname) } else { None });
    if (pre.is_none() ||
        al_eq(la, sym("no")) ||
        al_eq(pa, sym("no")) ||
        (xa_list_len(bids) > 24) ||
        al_truthy(&(xa_air_opt_loop_nested_p(bids, h, fx[6])))) {
        None
    } else {
        vec![h, body, bids, head(latches), pre, hname, la, pa]
    }
}

/// True when header parameter `vn` (at index k) is passed back unchanged by the latch.
pub fn xa_air_opt_loop_inv_param_p(vn: Val, lp: Val, fx: Val) -> Val {
    let k = xa_air_opt_loop_param_idx(xa_air_blk_params(al_vec_ref(fx[0], lp[0])), vn, 0);
    ((k >= 0) && (nth(k, lp[6]) == vec![sym("var"), vn]))
}

/// Fresh materialization state over the `taken` name map.
pub fn xa_air_opt_loop_ms(taken: Val) -> Val {
    vec![None, taken, HashMap::new()]
}

/// Appends `(= (fresh dty) (op args...))` to the state: returns (operand . state).
pub fn xa_air_opt_loop_emit(ms: Val, base: Val, dty: Val, op: Val, args: Val, fx: Val) -> Val {
    let nn = xa_air_opt_licm_fresh(base, "_lv", 0, fx[2], ms[1]);
    cons(
        vec![sym("var"), nn],
        vec![
            cons(xa_air_mk_inst(vec![vec![nn, dty]], op, args, None, None, None), ms[0]),
            map_put(ms[1], nn, true),
            ms[2]
        ]
    )
}

/// Appends a two-destination instruction `(= (fresh1 dty1) (fresh2 dty2) (op args...))` to the state: returns
/// (list op1 op2 state).
pub fn xa_air_opt_loop_emit2(ms: Val, b1: Val, t1: Val, b2: Val, t2: Val, op: Val, args: Val, fx: Val) -> Val {
    let n1 = xa_air_opt_licm_fresh(b1, "_lv", 0, fx[2], ms[1]);
    let tk1 = map_put(ms[1], n1, true);
    let n2 = xa_air_opt_licm_fresh(b2, "_lv", 0, fx[2], tk1);
    vec![
        vec![sym("var"), n1],
        vec![sym("var"), n2],
        vec![
            cons(xa_air_mk_inst(vec![vec![n1, t1], vec![n2, t2]], op, args, None, None, None), ms[0]),
            map_put(tk1, n2, true),
            ms[2]
        ]
    ]
}

/// True when `b` is a `b1` value and emits `(= (notb b1) (l.eq (l.zext i64 b) 0))`: returns (operand . state).
pub fn xa_air_opt_loop_not_b1(b: Val, ms: Val, fx: Val) -> Val {
    let z = xa_air_opt_loop_emit(ms, "lv_ovz", "i64", "l.zext", vec![vec![sym("imm-type"), "i64"], b], fx);
    xa_air_opt_loop_emit(tail(z), "lv_no", "b1", "l.eq", vec![head(z), vec![sym("imm-i"), 0]], fx)
}

/// True when `(l.load (type i64) V (i off))` reads the immutable length word of a packed vector (off 3) or string
/// (off 6) whose kind V's facts prove.
pub fn xa_air_opt_loop_len_load_p(op: Val, args: Val, fx: Val) -> Val {
    if (op == "l.load") {
        if (xa_list_len(args) == 3) {
            if pairp(nth(0, args)) {
                if al_eq(head(nth(0, args)), sym("imm-type")) {
                    if ((nth(1, nth(0, args))).to_string() == "i64") {
                        if al_truthy(&(xa_air_opt_licm_var_p(nth(1, args)))) {
                            {
                                let f = xa_air_opt_licm_facts_of(nth(1, nth(1, args)), fx[2]);
                                let off = xa_air_opt_loop_imm(nth(2, args));
                                al_or(
                                    (if (off == 3) { xa_air_opt_licm_pvec_kind_p(f) } else { None }),
                                    || (if (off == 6) { xa_air_opt_loop_kind_p(f, "string") } else { None })
                                )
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
}

/// True when a fact list carries `(len-of V)` where V is a proven packed vector or string that is loop invariant.
pub fn xa_air_opt_loop_len_fact_p(facts: Val, lp: Val, fx: Val) -> Val {
    if facts.is_none() {
        None
    } else if (pairp(head(facts)) && (head(head(facts)).to_string() == "len-of") && pairp(tail(head(facts)))) {
        let vn = nth(1, head(facts));
        let vf = xa_air_opt_licm_facts_of(vn, fx[2]);
        if ((al_truthy(&(xa_air_opt_licm_pvec_kind_p(vf))) ||
                al_truthy(&(xa_air_opt_loop_kind_p(vf, "string")))) &&
            al_truthy(&(xa_air_opt_loop_inv_p(vec![sym("var"), vn], lp, fx)))) {
            true
        } else {
            xa_air_opt_loop_len_fact_p(tail(facts), lp, fx)
        }
    } else {
        xa_air_opt_loop_len_fact_p(tail(facts), lp, fx)
    }
}

/// True when variable operand `n` is an immutable length word of a loop-invariant packed vector or string (either
/// directly loaded or carrying a propagated `(len-of V)` fact).
pub fn xa_air_opt_loop_len_p(n: Val, lp: Val, fx: Val) -> Val {
    if al_truthy(&(xa_air_opt_licm_var_p(n))) {
        if al_truthy(&({
                let ni = xa_air_opt_loop_def(nth(1, n), fx);
                al_or(
                    if (!ni.is_none()) {
                        xa_air_opt_loop_len_load_p(xa_air_opt_licm_opstr(xa_air_inst_op(ni)), xa_air_inst_args(ni), fx)
                    } else {
                        None
                    },
                    || xa_air_opt_loop_len_fact_p(xa_air_opt_licm_facts_of(nth(1, n), fx[2]), lp, fx)
                )
            })) {
            xa_air_opt_loop_inv_p(n, lp, fx)
        } else {
            None
        }
    } else {
        None
    }
}

/// Materializes operand `a` at the loop entry: (operand . state), or nil when `a` varies in the loop.
pub fn xa_air_opt_loop_mat(a: Val, lp: Val, fx: Val, am: Val, ms: Val, d: i64) -> Val {
    if (!al_truthy(&(xa_air_opt_licm_var_p(a)))) {
        cons(a, ms)
    } else if (d > 6) {
        None
    } else if ms[2].contains_key(nth(1, a)) {
        cons(ms[2].get(nth(1, a)), ms)
    } else {
        xa_air_opt_loop_mat_var(nth(1, a), lp, fx, am, ms, d)
    }
}

/// Variable case of xa-air-opt-loop-mat: outside values stay, invariant header parameters map through `am`, and pure
/// or length-word instructions of the body are re-emitted over materialized operands.
pub fn xa_air_opt_loop_mat_var(vn: Val, lp: Val, fx: Val, am: Val, ms: Val, d: Val) -> Val {
    let site = xa_air_opt_licm_site(vn, fx[2], fx[0]);
    if site.is_none() {
        None
    } else if (!(lp[1].contains_key(nth(0, site)))) {
        cons(vec![sym("var"), vn], ms)
    } else if (!(nth(1, site)).is_none()) {
        xa_air_opt_loop_mat_ins(nth(1, site), lp, fx, am, ms, d)
    } else if ((nth(0, site) == lp[0]) &&
        am.contains_key(vn) &&
        al_truthy(&(xa_air_opt_loop_inv_param_p(vn, lp, fx)))) {
        cons(am.get(vn), ms)
    } else {
        None
    }
}

/// True unless `(l.val.bits A)` reads a `val` not proven a non-pointer in a loop with a safepoint (or an unknown or
/// region op): the raw bits of a heap pointer taken at the loop entry go stale once the loop moves the object, the
/// same rule as LICM (xa-air-opt-licm-stable-p hoists raw `val` bits out of safepoint loops only for non-pointers).
pub fn xa_air_opt_loop_bits_ok_p(op: Val, args: Val, lp: Val, fx: Val) -> Val {
    if (!(op == "l.val.bits")) {
        true
    } else {
        al_or(
            if pairp(args) {
                if al_truthy(&(xa_air_opt_licm_var_p(head(args)))) {
                    xa_air_opt_licm_nonptr_facts_p(xa_air_opt_licm_facts_of(nth(1, head(args)), fx[2]))
                } else {
                    None
                }
            } else {
                None
            },
            || {
                let blocks = fx[0];
                let sum_2 = xa_air_opt_licm_summary(
                    lp[2],
                    xa_air_opt_licm_bm_init(blocks, 0, blocks.len(), HashMap::new()),
                    blocks,
                    vec![None, None, None]
                );
                (!(al_truthy(&(nth(0, sum_2))) || al_truthy(&(nth(2, sum_2)))))
            }
        )
    }
}

/// Instruction case of xa-air-opt-loop-mat (single non-`b1`, non-`ptr` result; total pure op or length word; raw
/// bits only of a proven non-pointer).
pub fn xa_air_opt_loop_mat_ins(ins: Val, lp: Val, fx: Val, am: Val, ms: Val, d: Val) -> Val {
    let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    let dsts = xa_air_inst_dsts(ins);
    let dty = (if (pairp(dsts) && tail(dsts).is_none()) { nth(1, head(dsts)) } else { None });
    let args = xa_air_inst_args(ins);
    if (!(stringp(dty) &&
        (!(dty == "b1")) &&
        (!(dty == "ptr")) &&
        al_truthy(&(xa_air_opt_loop_bits_ok_p(op, args, lp, fx))) &&
        (al_eq(xa_air_opt_licm_op_class(op), sym("pure")) ||
            al_truthy(&(xa_air_opt_loop_len_load_p(op, args, fx)))))) {
        None
    } else {
        let r = xa_air_opt_loop_mat_args(args, lp, fx, am, ms, al_wrap((d + 1)), None);
        if r.is_none() {
            None
        } else {
            let e = xa_air_opt_loop_emit(tail(r), nth(0, head(dsts)), dty, xa_air_inst_op(ins), head(r), fx);
            let ms2 = tail(e);
            cons(head(e), vec![ms2[0], ms2[1], map_put(ms2[2], nth(0, head(dsts)), head(e))])
        }
    }
}

/// Materializes an operand list: (operands . state), or nil when any operand varies.
pub fn xa_air_opt_loop_mat_args(args: Val, lp: Val, fx: Val, am: Val, ms: Val, d: Val, acc: Val) -> Val {
    if args.is_none() {
        cons(reverse(acc), ms)
    } else {
        let r = xa_air_opt_loop_mat(head(args), lp, fx, am, ms, d);
        if r.is_none() {
            None
        } else {
            xa_air_opt_loop_mat_args(tail(args), lp, fx, am, tail(r), d, cons(head(r), acc))
        }
    }
}

/// True when operand `a` is loop invariant (a dry materialization succeeds).
pub fn xa_air_opt_loop_inv_p(a: Val, lp: Val, fx: Val) -> Val {
    (!(xa_air_opt_loop_mat(a, lp, fx, xa_air_opt_loop_identity_am(lp, fx), xa_air_opt_loop_ms(HashMap::new()), 0)).is_none())
}

/// Parameter map sending each header parameter to itself (for invariance probes).
pub fn xa_air_opt_loop_identity_am(lp: Val, fx: Val) -> Val {
    xa_air_opt_loop_am_from(xa_air_blk_params(al_vec_ref(fx[0], lp[0])), xa_air_opt_loop_param_vars(xa_air_blk_params(al_vec_ref(fx[0], lp[0])), None), HashMap::new())
}

/// Map from each parameter name to the operand at the same position of `ops`.
pub fn xa_air_opt_loop_am_from(params: Val, ops: Val, m: Val) -> Val {
    if (params.is_none() || ops.is_none()) {
        m
    } else {
        xa_air_opt_loop_am_from(tail(params), tail(ops), map_put(m, nth(0, head(params)), head(ops)))
    }
}

/// Header guard (cname x-opnd l-opnd t-ref e-ref): `br c T E` ending the header with c = `l.lt X L` (or `l.gt L X`)
/// defined in the header, T in the body with the header as its only predecessor, E outside, L invariant; else nil.
pub fn xa_air_opt_loop_guard(lp: Val, fx: Val) -> Val {
    let h = lp[0];
    let term = xa_air_blk_term(al_vec_ref(fx[0], h));
    let args = (if term.is_none() { None } else { xa_air_term_args(term) });
    if (!((!term.is_none()) &&
        (xa_air_opt_licm_opstr(xa_air_term_op(term)) == "br") &&
        (xa_list_len(args) == 3) &&
        al_truthy(&(xa_air_opt_licm_var_p(nth(0, args)))) &&
        al_truthy(&(xa_air_opt_loop_ref_p(nth(1, args)))) &&
        al_truthy(&(xa_air_opt_loop_ref_p(nth(2, args)))))) {
        None
    } else {
        let blkidx = fx[1];
        let ti = blkidx.get(nth(1, nth(1, args)));
        let ei = blkidx.get(nth(1, nth(2, args)));
        let cn = nth(1, nth(0, args));
        let cop = if (xa_air_opt_loop_dblk(cn, fx) == h) {
            xa_air_opt_loop_def_op(nth(0, args), fx)
        } else {
            None
        };
        let ca = xa_air_opt_loop_def_args(nth(0, args), fx);
        let tps = (if numberp(ti) { fx[3].get(ti) } else { None });
        let xl = (if (cop == "l.lt") { vec![nth(0, ca), nth(1, ca)] } else { (if (cop == "l.gt") { vec![nth(1, ca), nth(0, ca)] } else { None }) });
        if ((!xl.is_none()) &&
            numberp(ti) &&
            numberp(ei) &&
            lp[1].contains_key(ti) &&
            (!lp[1].contains_key(ei)) &&
            pairp(tps) &&
            tail(tps).is_none() &&
            (head(tps) == h) &&
            al_truthy(&(xa_air_opt_loop_inv_p(nth(1, xl), lp, fx)))) {
            vec![cn, nth(0, xl), nth(1, xl), nth(1, args), nth(2, args)]
        } else {
            None
        }
    }
}

/// True when operand `a` is the IV value X of parameter `p`: `(l.val.bits p)` for a tagged p, p itself otherwise.
pub fn xa_air_opt_loop_x_p(a: Val, p: Val, pval: Val, fx: Val) -> Val {
    if al_truthy(&(pval)) {
        (
            (xa_air_opt_loop_def_op(a, fx) == "l.val.bits") &&
            (head(xa_air_opt_loop_def_args(a, fx)) == vec![sym("var"), p])
        )
    } else {
        (a == vec![sym("var"), p])
    }
}

/// Step c of `(l.add X (i c))` or `(l.add (i c) X)` over the IV value of `p`, or nil (c > 0, below 2^20, a
/// multiple of 8 when p is tagged).
pub fn xa_air_opt_loop_add_step(op: Val, args: Val, p: Val, pval: Val, fx: Val) -> Val {
    let c0 = (if (xa_list_len(args) == 2) { xa_air_opt_loop_imm(nth(1, args)) } else { None });
    let c1 = (if (xa_list_len(args) == 2) { xa_air_opt_loop_imm(nth(0, args)) } else { None });
    let c = (if (numberp(c0) && al_truthy(&(xa_air_opt_loop_x_p(nth(0, args), p, pval, fx)))) { c0 } else { (if (numberp(c1) && al_truthy(&(xa_air_opt_loop_x_p(nth(1, args), p, pval, fx)))) { c1 } else { None }) });
    if (((op == "l.add") || (op == "l.add.ovf")) &&
        numberp(c) &&
        (c > 0) &&
        (c < 1048576) &&
        ((!al_truthy(&(pval))) || ((c & 7) == 0))) {
        c
    } else {
        None
    }
}

/// Step of a plain-add latch value `u` of the IV `p`: `(l.add X (i c))`, or `(l.fix.word w)` of one for tagged p.
pub fn xa_air_opt_loop_plain_step(u: Val, p: Val, pval: Val, fx: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_licm_var_p(u)))) {
        None
    } else if (!al_truthy(&(pval))) {
        if (xa_air_opt_loop_def_op(u, fx) == "l.add") {
            xa_air_opt_loop_add_step("l.add", xa_air_opt_loop_def_args(u, fx), p, None, fx)
        } else {
            None
        }
    } else if (xa_air_opt_loop_def_op(u, fx) == "l.fix.word") {
        let w = head(xa_air_opt_loop_def_args(u, fx));
        if (xa_air_opt_loop_def_op(w, fx) == "l.add") {
            xa_air_opt_loop_add_step("l.add", xa_air_opt_loop_def_args(w, fx), p, true, fx)
        } else {
            None
        }
    } else {
        None
    }
}

/// Classifies one incoming edge `q -> M` of an overflow-merge latch value: ('fast c flag) for `(l.fix.word w)` of a
/// `l.add.ovf` result, ('slow r flag) when q is reached only from the true arm of `br flag` in block r, else nil.
pub fn xa_air_opt_loop_ovf_edge(q: Val, mname: Val, j: Val, lp: Val, p: Val, fx: Val) -> Val {
    let blocks = fx[0];
    let al = xa_air_opt_loop_edge_args(al_vec_ref(blocks, q), mname);
    let a = (if (al_eq(al, sym("no")) || (j >= xa_list_len(al))) { None } else { nth(j, al) });
    let w = if (xa_air_opt_loop_def_op(a, fx) == "l.fix.word") {
        head(xa_air_opt_loop_def_args(a, fx))
    } else {
        None
    };
    let wi = (if al_truthy(&(xa_air_opt_licm_var_p(w))) { xa_air_opt_loop_def(nth(1, w), fx) } else { None });
    let wds = (if wi.is_none() { None } else { xa_air_inst_dsts(wi) });
    let qps = fx[3].get(q);
    if ((!wi.is_none()) &&
        (xa_list_len(wds) == 2) &&
        (nth(0, head(wds)) == nth(1, w)) &&
        numberp(xa_air_opt_loop_add_step(xa_air_opt_licm_opstr(xa_air_inst_op(wi)), xa_air_inst_args(wi), p, true, fx)) &&
        (xa_air_opt_licm_opstr(xa_air_inst_op(wi)) == "l.add.ovf")) {
        vec![
            sym("fast"),
            xa_air_opt_loop_add_step("l.add.ovf", xa_air_inst_args(wi), p, true, fx),
            nth(0, nth(1, wds))
        ]
    } else if (pairp(qps) && tail(qps).is_none() && lp[1].contains_key(head(qps)) && (!(head(qps) == lp[0]))) {
        xa_air_opt_loop_slow_edge(q, head(qps), blocks)
    } else {
        None
    }
}

/// ('slow r flag) when block r ends in `br flag Q X` whose true arm is block q and false arm another block.
pub fn xa_air_opt_loop_slow_edge(q: Val, r: Val, blocks: Val) -> Val {
    let term = xa_air_blk_term(al_vec_ref(blocks, r));
    let args = (if term.is_none() { None } else { xa_air_term_args(term) });
    let qn = xa_air_blk_name(al_vec_ref(blocks, q));
    if ((!term.is_none()) &&
        (xa_air_opt_licm_opstr(xa_air_term_op(term)) == "br") &&
        (xa_list_len(args) == 3) &&
        al_truthy(&(xa_air_opt_licm_var_p(nth(0, args)))) &&
        al_truthy(&(xa_air_opt_loop_ref_p(nth(1, args)))) &&
        al_truthy(&(xa_air_opt_loop_ref_p(nth(2, args)))) &&
        (nth(1, nth(1, args)) == qn) &&
        (!(nth(1, nth(2, args)) == qn))) {
        vec![sym("slow"), r, nth(1, nth(0, args))]
    } else {
        None
    }
}

/// Folds the edge classes of an overflow-merge latch value into (c flag slow-rs), or nil when inconsistent.
pub fn xa_air_opt_loop_ovf_fold(qs: Val, mname: Val, j: Val, lp: Val, p: Val, fx: Val, c: Val, flag: Val, rs: Val) -> Val {
    if qs.is_none() {
        if (numberp(c) && (!flag.is_none())) {
            vec![c, flag, rs]
        } else {
            None
        }
    } else {
        let e = if lp[1].contains_key(head(qs)) {
            xa_air_opt_loop_ovf_edge(head(qs), mname, j, lp, p, fx)
        } else {
            None
        };
        if e.is_none() {
            None
        } else if al_eq(nth(0, e), sym("fast")) {
            if ((c.is_none() || (c == nth(1, e))) && (flag.is_none() || (flag == nth(2, e)))) {
                xa_air_opt_loop_ovf_fold(tail(qs), mname, j, lp, p, fx, nth(1, e), nth(2, e), rs)
            } else {
                None
            }
        } else if (flag.is_none() || (flag == nth(2, e))) {
            xa_air_opt_loop_ovf_fold(tail(qs), mname, j, lp, p, fx, c, nth(2, e), cons(nth(1, e), rs))
        } else {
            None
        }
    }
}

/// Overflow-merge step (c slow-rs) of a tagged latch value `u` that is a body block parameter, or nil.
pub fn xa_air_opt_loop_ovf_step(u: Val, lp: Val, p: Val, fx: Val) -> Val {
    let site = if al_truthy(&(xa_air_opt_licm_var_p(u))) {
        xa_air_opt_licm_site(nth(1, u), fx[2], fx[0])
    } else {
        None
    };
    let m = (if (pairp(site) && (nth(1, site)).is_none()) { nth(0, site) } else { None });
    if (m.is_none() || (m == lp[0]) || (!lp[1].contains_key(m))) {
        None
    } else {
        let mblk = al_vec_ref(fx[0], m);
        let j = xa_air_opt_loop_param_idx(xa_air_blk_params(mblk), nth(1, u), 0);
        let r = xa_air_opt_loop_ovf_fold(fx[3].get(m), xa_air_blk_name(mblk), j, lp, p, fx, None, None, None);
        if r.is_none() {
            None
        } else {
            vec![nth(0, r), nth(2, r)]
        }
    }
}

/// Induction record #(pidx pname pval x l c t-ref e-ref form slow-rs cname) of a canonical loop, or nil. A tagged IV
/// must carry the `fix` fact: its raw bits then never move under a GC, so every `(l.val.bits p)` agrees.
pub fn xa_air_opt_loop_iv(lp: Val, fx: Val) -> Val {
    let g = xa_air_opt_loop_guard(lp, fx);
    let h = lp[0];
    let hps = xa_air_blk_params(al_vec_ref(fx[0], h));
    let x = (if g.is_none() { None } else { nth(1, g) });
    let xop = xa_air_opt_loop_def_op(x, fx);
    let pv = (if (!al_truthy(&(xa_air_opt_licm_var_p(x)))) { None } else { (if (xop == "l.val.bits") { head(xa_air_opt_loop_def_args(x, fx)) } else { x }) });
    let pn = (if al_truthy(&(xa_air_opt_licm_var_p(pv))) { nth(1, pv) } else { None });
    let k = (if pn.is_none() { -1 } else { xa_air_opt_loop_param_idx(hps, pn, 0) });
    let pty = (if (k < 0) { None } else { nth(1, nth(k, hps)) });
    let pval = (pty == "val");
    if ((k < 0) ||
        (!(al_truthy(&(pval)) || (pty == "i64"))) ||
        (al_truthy(&(pval)) &&
            (!((xop == "l.val.bits") && al_truthy(&(xa_air_opt_licm_tag_p(nth(2, nth(k, hps)), "fix"))))))) {
        None
    } else {
        let u = nth(k, lp[6]);
        let c0 = xa_air_opt_loop_plain_step(u, pn, pval, fx);
        let ov = if (numberp(c0) || (!al_truthy(&(pval)))) {
            None
        } else {
            xa_air_opt_loop_ovf_step(u, lp, pn, fx)
        };
        if numberp(c0) {
            vec![k, pn, pval, x, nth(2, g), c0, nth(3, g), nth(4, g), sym("add"), None, nth(0, g)]
        } else if pairp(ov) {
            vec![k, pn, pval, x, nth(2, g), nth(0, ov), nth(3, g), nth(4, g), sym("ovf"), nth(1, ov), nth(0, g)]
        } else {
            None
        }
    }
}

/// Adds fresh names for the parameters or instruction destinations `ds` to the value map: returns (vmap . taken).
pub fn xa_air_opt_loop_name_vals(ds: Val, fx: Val, vmap: Val, taken: Val) -> Val {
    if ds.is_none() {
        cons(vmap, taken)
    } else {
        let nn = xa_air_opt_licm_fresh(nth(0, head(ds)), "_lc", 0, fx[2], taken);
        xa_air_opt_loop_name_vals(tail(ds), fx, map_put(vmap, nth(0, head(ds)), vec![sym("var"), nn]), map_put(taken, nn, true))
    }
}

/// Adds fresh names for the destinations of insts[i..n) to the value map: returns (vmap . taken).
pub fn xa_air_opt_loop_name_insts(insts: Val, i: i64, n: i64, fx: Val, vmap: Val, taken: Val) -> Val {
    if (i >= n) {
        cons(vmap, taken)
    } else {
        let r = xa_air_opt_loop_name_vals(xa_air_inst_dsts(al_vec_ref(insts, i)), fx, vmap, taken);
        xa_air_opt_loop_name_insts(insts, al_wrap((i + 1)), n, fx, head(r), tail(r))
    }
}

/// Fresh block and value names for a clone of `blks` (block records): returns #(bmap vmap taken).
pub fn xa_air_opt_loop_name_blks(blks: Val, fx: Val, sfx: Val, bmap: Val, vmap: Val, taken: Val) -> Val {
    if blks.is_none() {
        vec![bmap, vmap, taken]
    } else {
        let blk = head(blks);
        let bn = xa_air_opt_loop_fresh_blk(xa_air_blk_name(blk), sfx, 0, fx[1], taken);
        let r1 = xa_air_opt_loop_name_vals(xa_air_blk_params(blk), fx, vmap, map_put(taken, bn, true));
        let insts = xa_air_blk_insts(blk);
        let r2 = xa_air_opt_loop_name_insts(insts, 0, insts.len(), fx, head(r1), tail(r1));
        xa_air_opt_loop_name_blks(tail(blks), fx, sfx, map_put(bmap, xa_air_blk_name(blk), bn), head(r2), tail(r2))
    }
}

/// Destinations or parameters renamed through the value map.
pub fn xa_air_opt_loop_ren_ds(ds: Val, vmap: Val, acc: Val) -> Val {
    if ds.is_none() {
        reverse(acc)
    } else {
        let d = head(ds);
        xa_air_opt_loop_ren_ds(tail(ds), vmap, cons(
            (if vmap.contains_key(nth(0, d)) { cons(nth(1, vmap.get(nth(0, d))), tail(d)) } else { d }),
            acc
        ))
    }
}

/// Block parameters renamed through the value map, their `len-of` facts rewritten too.
pub fn xa_air_opt_loop_ren_params(ps: Val, vmap: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        let nn = (if vmap.contains_key(nth(0, p)) { nth(1, vmap.get(nth(0, p))) } else { nth(0, p) });
        xa_air_opt_loop_ren_params(tail(ps), vmap, cons(
            if pairp(tail(tail(p))) {
                vec![nn, nth(1, p), xa_air_opt_subst_facts(nth(2, p), vmap, None)]
            } else {
                cons(nn, tail(p))
            },
            acc
        ))
    }
}

/// Instructions of a cloned block: operands substituted and destinations renamed.
pub fn xa_air_opt_loop_ren_insts(insts: Val, i: i64, n: i64, vmap: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = xa_air_opt_subst_inst(al_vec_ref(insts, i), vmap);
        xa_air_opt_loop_ren_insts(insts, al_wrap((i + 1)), n, vmap, cons(
            xa_air_mk_inst(
                xa_air_opt_loop_ren_ds(xa_air_inst_dsts(ins), vmap, None),
                xa_air_inst_op(ins),
                xa_air_inst_args(ins),
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            ),
            acc
        ))
    }
}

/// Clone of one block under (bmap vmap): renamed parameters, instructions, edge arguments and in-loop targets.
pub fn xa_air_opt_loop_clone_blk(blk: Val, bmap: Val, vmap: Val) -> Val {
    let insts = xa_air_blk_insts(blk);
    xa_air_mk_blk(
        -1,
        bmap.get(xa_air_blk_name(blk)),
        xa_air_opt_loop_ren_params(xa_air_blk_params(blk), vmap, None),
        xa_air_opt_loop_ren_insts(insts, 0, insts.len(), vmap, None),
        xa_air_opt_loop_rt_term(xa_air_opt_subst_term(xa_air_blk_term(blk), vmap), bmap, None, None),
        xa_air_blk_attrs(blk)
    )
}

/// Clones the blocks `blks`: returns #(new-blocks bmap vmap taken), new blocks in the order of `blks`.
pub fn xa_air_opt_loop_clone(blks: Val, fx: Val, sfx: Val, taken: Val) -> Val {
    let nm = xa_air_opt_loop_name_blks(blks, fx, sfx, HashMap::new(), HashMap::new(), taken);
    vec![xa_air_opt_loop_clone_list(blks, nm[0], nm[1], None), nm[0], nm[1], nm[2]]
}

/// Tail-recursive list loop of xa-air-opt-loop-clone.
pub fn xa_air_opt_loop_clone_list(blks: Val, bmap: Val, vmap: Val, acc: Val) -> Val {
    if blks.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_loop_clone_list(tail(blks), bmap, vmap, cons(xa_air_opt_loop_clone_blk(head(blks), bmap, vmap), acc))
    }
}

/// Current block records of `bids` from the working replacement map `rm` (falling back to the original blocks).
pub fn xa_air_opt_loop_cur_blks(bids: Val, rm: Val, blocks: Val, acc: Val) -> Val {
    if bids.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_loop_cur_blks(tail(bids), rm, blocks, cons(
            (if rm.contains_key(head(bids)) { rm.get(head(bids)) } else { al_vec_ref(blocks, head(bids)) }),
            acc
        ))
    }
}

/// Replaces, in a block list, the block named `name` by the block record `nblk`.
pub fn xa_air_opt_loop_replace_named(blks: Val, name: Val, nblk: Val, acc: Val) -> Val {
    if blks.is_none() {
        reverse(acc)
    } else if (xa_air_blk_name(head(blks)) == name) {
        xa_air_opt_loop_replace_named(tail(blks), name, nblk, cons(nblk, acc))
    } else {
        xa_air_opt_loop_replace_named(tail(blks), name, nblk, cons(head(blks), acc))
    }
}

/// Block named `name` in a block list, or nil.
pub fn xa_air_opt_loop_find_named(blks: Val, name: Val) -> Val {
    if blks.is_none() {
        None
    } else if (xa_air_blk_name(head(blks)) == name) {
        head(blks)
    } else {
        xa_air_opt_loop_find_named(tail(blks), name)
    }
}

/// Dispatch skeleton #(dname dparams am taken): fresh copies of the header parameters (facts kept) mapping each header
/// parameter name to its copy.
pub fn xa_air_opt_loop_disp(lp: Val, fx: Val, taken: Val) -> Val {
    let hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]));
    let dn = xa_air_opt_loop_fresh_blk(lp[5], "_lvd", 0, fx[1], taken);
    let r = xa_air_opt_loop_name_vals(hps, fx, HashMap::new(), map_put(taken, dn, true));
    let dps = xa_air_opt_loop_ren_params(hps, head(r), None);
    vec![
        dn,
        dps,
        xa_air_opt_loop_am_from(hps, xa_air_opt_loop_param_vars(dps, None), HashMap::new()),
        tail(r)
    ]
}

/// New function from the original blocks with replacements `rm` (id -> block) and appended blocks `extra`; the
/// preheader's edge to the header is redirected to the block named `dname`.
pub fn xa_air_opt_loop_assemble(fn_: Val, fx: Val, lp: Val, rm: Val, extra: Val, dname: Val) -> Val {
    let pre = lp[4];
    let pblk = (if rm.contains_key(pre) { rm.get(pre) } else { al_vec_ref(fx[0], pre) });
    let rm2 = map_put(rm, pre, xa_air_opt_loop_retarget(pblk, map_put(HashMap::new(), lp[5], dname), None, None));
    xa_air_opt_rebuild_fn(
        fn_,
        xa_air_list_to_vec(xa_air_opt_loop_blk_list(fx[0], 0, fx[0].len(), rm2, extra, None))
    )
}

/// Tail-recursive block list builder of xa-air-opt-loop-assemble.
pub fn xa_air_opt_loop_blk_list(blocks: Val, i: i64, n: i64, rm: Val, extra: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_rev_prepend(acc, extra)
    } else {
        xa_air_opt_loop_blk_list(blocks, al_wrap((i + 1)), n, rm, extra, cons((if rm.contains_key(i) { rm.get(i) } else { al_vec_ref(blocks, i) }), acc))
    }
}

/// Dispatch block from a skeleton, the materialization state's instructions and a terminator.
pub fn xa_air_opt_loop_disp_blk(dk: Val, ms: Val, term: Val) -> Val {
    xa_air_mk_blk(-1, dk[0], dk[1], xa_air_list_to_vec(reverse(ms[0])), term, None)
}

/// Entry IV value B0 at the dispatch block: the raw bits of the entry operand of a tagged IV, the operand otherwise.
pub fn xa_air_opt_loop_b0(iv: Val, dk: Val, ms: Val, fx: Val) -> Val {
    let a0 = dk[2].get(iv[1]);
    if al_truthy(&(iv[2])) {
        xa_air_opt_loop_emit(ms, "lv_b0", "i64", "l.val.bits", vec![a0], fx)
    } else {
        cons(a0, ms)
    }
}

/// Conjunction of `b1` operands as one `b1` value: zero-extended, and-ed, compared with 0. Returns (operand . state).
pub fn xa_air_opt_loop_all(cs: Val, ms: Val, fx: Val) -> Val {
    if tail(cs).is_none() {
        cons(head(cs), ms)
    } else {
        let z = xa_air_opt_loop_zexts(cs, ms, fx, None);
        let a = xa_air_opt_loop_ands(tail(head(z)), head(head(z)), tail(z), fx);
        xa_air_opt_loop_emit(tail(a), "lv_ok", "b1", "l.ne", vec![head(a), vec![sym("imm-i"), 0]], fx)
    }
}

/// Zero-extends each `b1` operand to `i64`: returns (operands . state).
pub fn xa_air_opt_loop_zexts(cs: Val, ms: Val, fx: Val, acc: Val) -> Val {
    if cs.is_none() {
        cons(reverse(acc), ms)
    } else {
        let e = xa_air_opt_loop_emit(ms, "lv_z", "i64", "l.zext", vec![vec![sym("imm-type"), "i64"], head(cs)], fx);
        xa_air_opt_loop_zexts(tail(cs), tail(e), fx, cons(head(e), acc))
    }
}

/// Bitwise and of `i64` operands onto an accumulator operand: returns (operand . state).
pub fn xa_air_opt_loop_ands(zs: Val, acc: Val, ms: Val, fx: Val) -> Val {
    if zs.is_none() {
        cons(acc, ms)
    } else {
        let e = xa_air_opt_loop_emit(ms, "lv_a", "i64", "l.and", vec![acc, head(zs)], fx);
        xa_air_opt_loop_ands(tail(zs), head(e), tail(e), fx)
    }
}

/// True when every latch block in `latches` passes `(var pname)` unchanged at parameter index `k` of header `hname`.
pub fn xa_air_opt_loop_all_latches_inv_p(latches: Val, hname: Val, pname: Val, k: i64, blocks: Val) -> Val {
    if latches.is_none() {
        true
    } else {
        let al = xa_air_opt_loop_edge_args(al_vec_ref(blocks, head(latches)), hname);
        if ((!(al_eq(al, sym("no")))) && (k < xa_list_len(al)) && (nth(k, al) == vec![sym("var"), pname])) {
            xa_air_opt_loop_all_latches_inv_p(tail(latches), hname, pname, k, blocks)
        } else {
            None
        }
    }
}

/// Common variable name passed at parameter index `k` by all outside predecessors `outs` into `hname`, or nil.
pub fn xa_air_opt_loop_outs_same_var(outs: Val, hname: Val, k: i64, blocks: Val, cur: Val) -> Val {
    if outs.is_none() {
        cur
    } else {
        let al = xa_air_opt_loop_edge_args(al_vec_ref(blocks, head(outs)), hname);
        let a = (if ((!(al_eq(al, sym("no")))) && (k < xa_list_len(al))) { nth(k, al) } else { None });
        if (al_truthy(&(xa_air_opt_licm_var_p(a))) && (cur.is_none() || (cur == nth(1, a)))) {
            xa_air_opt_loop_outs_same_var(tail(outs), hname, k, blocks, nth(1, a))
        } else {
            None
        }
    }
}

/// True when fact `f` is already present in `facts`.
pub fn xa_air_opt_loop_fact_mem_p(f: Val, facts: Val) -> Val {
    if facts.is_none() {
        None
    } else if (head(facts) == f) {
        true
    } else {
        xa_air_opt_loop_fact_mem_p(f, tail(facts))
    }
}

/// Merges propagatable facts (`fix`, `kind`, and dominating `len-of`) from `src-facts` into `dst-facts`.
pub fn xa_air_opt_loop_merge_facts(src_facts: Val, dst_facts: Val, pty: Val, h: Val, fx: Val, changed: Val) -> Val {
    if src_facts.is_none() {
        cons(dst_facts, changed)
    } else {
        let f = head(src_facts);
        let ok = (if al_truthy(&(xa_air_opt_loop_fact_mem_p(f, dst_facts))) { None } else { (if ((pty == "val") && (f.to_string() == "fix")) { true } else { (if ((pty == "val") && pairp(f) && (head(f).to_string() == "kind")) { true } else { (if ((pty == "i64") && pairp(f) && (head(f).to_string() == "len-of") && pairp(tail(f))) { {
            let vb = xa_air_opt_loop_dblk(nth(1, f), fx);
            (if numberp(vb) { xa_air_v_dom_p(vb, h, fx[5]) } else { None })
        } } else { None }) }) }) });
        xa_air_opt_loop_merge_facts(tail(src_facts), (if al_truthy(&(ok)) { cons(f, dst_facts) } else { dst_facts }), pty, h, fx, (if al_truthy(&(changed)) { changed } else { ok }))
    }
}

/// Propagates invariant facts into the parameters of one loop header `h`: returns (new-params extra-fm changed-p).
pub fn xa_air_opt_loop_prop_params(ps: Val, k: i64, h: Val, hname: Val, latches: Val, outs: Val, fx: Val, fm: Val, acc: Val, changed: Val) -> Val {
    if ps.is_none() {
        vec![reverse(acc), fm, changed]
    } else {
        let p = head(ps);
        let pn = nth(0, p);
        let pty = nth(1, p);
        let pfs = (if pairp(tail(tail(p))) { nth(2, p) } else { None });
        let src = if (((pty == "val") || (pty == "i64")) &&
                al_truthy(&(xa_air_opt_loop_all_latches_inv_p(latches, hname, pn, k, fx[0])))) {
            xa_air_opt_loop_outs_same_var(outs, hname, k, fx[0], None)
        } else {
            None
        };
        let sfs = (if src.is_none() { None } else { (if fm.contains_key(src) { fm.get(src) } else { xa_air_opt_licm_facts_of(src, fx[2]) }) });
        let mg = if sfs.is_none() {
            cons(pfs, None)
        } else {
            xa_air_opt_loop_merge_facts(sfs, pfs, pty, h, fx, None)
        };
        let np = (if al_truthy(&(tail(mg))) { vec![pn, pty, head(mg)] } else { p });
        let fm2 = (if al_truthy(&(tail(mg))) { map_put(fm, pn, head(mg)) } else { fm });
        xa_air_opt_loop_prop_params(tail(ps), al_wrap((k + 1)), h, hname, latches, outs, fx, fm2, cons(np, acc), (if al_truthy(&(changed)) { changed } else { tail(mg) }))
    }
}

/// Walks RPO headers (outer before inner) propagating invariant `kind`, `fix` and `len-of` facts across nested loops.
pub fn xa_air_opt_loop_prop_hdrs(rpo: Val, fx: Val, rm: Val, fm: Val, changed: Val) -> Val {
    if rpo.is_none() {
        cons(rm, changed)
    } else {
        let h = head(rpo);
        if (!fx[6].contains_key(h)) {
            xa_air_opt_loop_prop_hdrs(tail(rpo), fx, rm, fm, changed)
        } else {
            let blocks = fx[0];
            let latches = fx[6].get(h);
            let body = xa_air_opt_licm_body_wl(latches, map_put(HashMap::new(), h, true), fx[3], fx[7]);
            let outs = xa_air_opt_licm_outside_preds(fx[3].get(h), body, None);
            let hblk = al_vec_ref(blocks, h);
            let res = if outs.is_none() {
                None
            } else {
                xa_air_opt_loop_prop_params(xa_air_blk_params(hblk), 0, h, xa_air_blk_name(hblk), latches, outs, fx, fm, None, None)
            };
            if ((!res.is_none()) && al_truthy(&(nth(2, res)))) {
                let h2 = xa_air_mk_blk(
                    h,
                    xa_air_blk_name(hblk),
                    nth(0, res),
                    xa_air_blk_insts(hblk),
                    xa_air_blk_term(hblk),
                    xa_air_blk_attrs(hblk)
                );
                xa_air_opt_loop_prop_hdrs(tail(rpo), fx, map_put(rm, h, h2), nth(1, res), true)
            } else {
                xa_air_opt_loop_prop_hdrs(tail(rpo), fx, rm, (if res.is_none() { fm } else { nth(1, res) }), changed)
            }
        }
    }
}

/// Propagates invariant vector/string `kind`, `fix`, and dominating `len-of` facts across nested loop headers.
pub fn xa_air_opt_loop_prop_facts(fn_: Val) -> Val {
    let fx = xa_air_opt_loop_fcx(fn_);
    if fx.is_none() {
        fn_
    } else {
        let r = xa_air_opt_loop_prop_hdrs(fx[4], fx, HashMap::new(), HashMap::new(), None);
        if (!al_truthy(&(tail(r)))) {
            fn_
        } else {
            xa_air_opt_rebuild_fn(
                fn_,
                xa_air_list_to_vec(xa_air_opt_loop_blk_list(fx[0], 0, fx[0].len(), head(r), None, None))
            )
        }
    }
}

/// True when operand `a` is the untagged IV `u`: `(l.sar X 3)` for a tagged IV, `(var pn)` otherwise.
pub fn xa_air_opt_loop_u_p(a: Val, pn: Val, pval: Val, fx: Val) -> Val {
    if al_truthy(&(pval)) {
        if (xa_air_opt_loop_def_op(a, fx) == "l.sar") {
            if (nth(1, xa_air_opt_loop_def_args(a, fx)) == vec![sym("imm-i"), 3]) {
                xa_air_opt_loop_x_p(nth(0, xa_air_opt_loop_def_args(a, fx)), pn, true, fx)
            } else {
                None
            }
        } else {
            None
        }
    } else {
        (a == vec![sym("var"), pn])
    }
}

/// True when operand `k` is a loop-invariant `i64` constant or variable.
pub fn xa_air_opt_loop_inv_i64_p(k: Val, lp: Val, fx: Val) -> Val {
    if numberp(xa_air_opt_loop_imm(k)) {
        true
    } else {
        if al_truthy(&(xa_air_opt_licm_var_p(k))) {
            if (xa_air_opt_licm_type_of(nth(1, k), fx[2]) == "i64") {
                xa_air_opt_loop_inv_p(k, lp, fx)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Constant stride `s` in 2..16 of an untagged product `u * s` or `u << sh`, or nil.
pub fn xa_air_opt_loop_affine_mul(a: Val, pn: Val, pval: Val, fx: Val) -> Val {
    let op = xa_air_opt_loop_def_op(a, fx);
    let args = xa_air_opt_loop_def_args(a, fx);
    if ((op == "l.mul") && (xa_list_len(args) == 2)) {
        let c0 = xa_air_opt_loop_imm(nth(1, args));
        let c1 = xa_air_opt_loop_imm(nth(0, args));
        if (numberp(c0) &&
            (c0 >= 2) &&
            (c0 <= 16) &&
            al_truthy(&(xa_air_opt_loop_u_p(nth(0, args), pn, pval, fx)))) {
            c0
        } else if (numberp(c1) &&
            (c1 >= 2) &&
            (c1 <= 16) &&
            al_truthy(&(xa_air_opt_loop_u_p(nth(1, args), pn, pval, fx)))) {
            c1
        } else {
            None
        }
    } else if ((op == "l.shl") && (xa_list_len(args) == 2)) {
        let sh = xa_air_opt_loop_imm(nth(1, args));
        if (numberp(sh) &&
            (sh >= 1) &&
            (sh <= 4) &&
            al_truthy(&(xa_air_opt_loop_u_p(nth(0, args), pn, pval, fx)))) {
            al_wrap((1 << (sh & 63)))
        } else {
            None
        }
    } else {
        None
    }
}

/// Constant stride `s` in 2..16 of a tagged product `X * s`, `u * (8*s)` or `X << sh`, or nil.
pub fn xa_air_opt_loop_affine_tmul(a: Val, pn: Val, fx: Val) -> Val {
    let op = xa_air_opt_loop_def_op(a, fx);
    let args = xa_air_opt_loop_def_args(a, fx);
    if ((op == "l.mul") && (xa_list_len(args) == 2)) {
        let c0 = xa_air_opt_loop_imm(nth(1, args));
        let c1 = xa_air_opt_loop_imm(nth(0, args));
        if (numberp(c0) &&
            (c0 >= 2) &&
            (c0 <= 16) &&
            al_truthy(&(xa_air_opt_loop_x_p(nth(0, args), pn, true, fx)))) {
            c0
        } else if (numberp(c1) &&
            (c1 >= 2) &&
            (c1 <= 16) &&
            al_truthy(&(xa_air_opt_loop_x_p(nth(1, args), pn, true, fx)))) {
            c1
        } else if (numberp(c0) &&
            (c0 >= 16) &&
            (c0 <= 128) &&
            ((c0 & 7) == 0) &&
            al_truthy(&(xa_air_opt_loop_u_p(nth(0, args), pn, true, fx)))) {
            al_wrap(al_div(c0, 8))
        } else if (numberp(c1) &&
            (c1 >= 16) &&
            (c1 <= 128) &&
            ((c1 & 7) == 0) &&
            al_truthy(&(xa_air_opt_loop_u_p(nth(1, args), pn, true, fx)))) {
            al_wrap(al_div(c1, 8))
        } else {
            None
        }
    } else if ((op == "l.shl") && (xa_list_len(args) == 2)) {
        let sh = xa_air_opt_loop_imm(nth(1, args));
        if (numberp(sh) &&
            (sh >= 1) &&
            (sh <= 4) &&
            al_truthy(&(xa_air_opt_loop_x_p(nth(0, args), pn, true, fx)))) {
            al_wrap((1 << (sh & 63)))
        } else if (numberp(sh) &&
            (sh >= 4) &&
            (sh <= 7) &&
            al_truthy(&(xa_air_opt_loop_u_p(nth(0, args), pn, true, fx)))) {
            al_wrap((1 << (al_wrap((sh - 3)) & 63)))
        } else {
            None
        }
    } else {
        None
    }
}

/// Matches an untagged affine expression of `u`: `(tag stride k-opnd nil)`, or nil.
pub fn xa_air_opt_loop_affine_untagged(i: Val, lp: Val, pn: Val, pval: Val, fx: Val) -> Val {
    let op = xa_air_opt_loop_def_op(i, fx);
    let args = xa_air_opt_loop_def_args(i, fx);
    if al_truthy(&(xa_air_opt_loop_u_p(i, pn, pval, fx))) {
        vec![sym("id"), 1, vec![sym("imm-i"), 0], None]
    } else if ((op == "l.add") && (xa_list_len(args) == 2)) {
        let a = nth(0, args);
        let b = nth(1, args);
        if (al_truthy(&(xa_air_opt_loop_u_p(a, pn, pval, fx))) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(b, lp, fx)))) {
            vec![sym("add"), 1, b, None]
        } else if (al_truthy(&(xa_air_opt_loop_u_p(b, pn, pval, fx))) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(a, lp, fx)))) {
            vec![sym("add"), 1, a, None]
        } else if (numberp(xa_air_opt_loop_affine_mul(a, pn, pval, fx)) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(b, lp, fx)))) {
            vec![sym("mul-add"), xa_air_opt_loop_affine_mul(a, pn, pval, fx), b, None]
        } else if (numberp(xa_air_opt_loop_affine_mul(b, pn, pval, fx)) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(a, lp, fx)))) {
            vec![sym("mul-add"), xa_air_opt_loop_affine_mul(b, pn, pval, fx), a, None]
        } else {
            None
        }
    } else if ((op == "l.sub") && (xa_list_len(args) == 2)) {
        let a = nth(0, args);
        let b = nth(1, args);
        if (al_truthy(&(xa_air_opt_loop_u_p(a, pn, pval, fx))) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(b, lp, fx)))) {
            vec![sym("sub"), 1, b, None]
        } else if (al_truthy(&(xa_air_opt_loop_inv_i64_p(a, lp, fx))) &&
            al_truthy(&(xa_air_opt_loop_u_p(b, pn, pval, fx)))) {
            vec![sym("rsub"), 1, a, None]
        } else if (numberp(xa_air_opt_loop_affine_mul(a, pn, pval, fx)) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(b, lp, fx)))) {
            vec![sym("mul-sub"), xa_air_opt_loop_affine_mul(a, pn, pval, fx), b, None]
        } else {
            None
        }
    } else if numberp(xa_air_opt_loop_affine_mul(i, pn, pval, fx)) {
        vec![sym("mul"), xa_air_opt_loop_affine_mul(i, pn, pval, fx), vec![sym("imm-i"), 0], None]
    } else {
        None
    }
}

/// Matches a tagged affine expression `W` inside `(l.sar W 3)`: `(tag stride k-opnd t)`, or nil.
pub fn xa_air_opt_loop_affine_tagged(w: Val, lp: Val, pn: Val, fx: Val) -> Val {
    let op = xa_air_opt_loop_def_op(w, fx);
    let args = xa_air_opt_loop_def_args(w, fx);
    if ((op == "l.add") && (xa_list_len(args) == 2)) {
        let a = nth(0, args);
        let b = nth(1, args);
        if (al_truthy(&(xa_air_opt_loop_x_p(a, pn, true, fx))) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(b, lp, fx)))) {
            vec![sym("add"), 1, b, true]
        } else if (al_truthy(&(xa_air_opt_loop_x_p(b, pn, true, fx))) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(a, lp, fx)))) {
            vec![sym("add"), 1, a, true]
        } else if (numberp(xa_air_opt_loop_affine_tmul(a, pn, fx)) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(b, lp, fx)))) {
            vec![sym("mul-add"), xa_air_opt_loop_affine_tmul(a, pn, fx), b, true]
        } else if (numberp(xa_air_opt_loop_affine_tmul(b, pn, fx)) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(a, lp, fx)))) {
            vec![sym("mul-add"), xa_air_opt_loop_affine_tmul(b, pn, fx), a, true]
        } else {
            None
        }
    } else if ((op == "l.sub") && (xa_list_len(args) == 2)) {
        let a = nth(0, args);
        let b = nth(1, args);
        if (al_truthy(&(xa_air_opt_loop_x_p(a, pn, true, fx))) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(b, lp, fx)))) {
            vec![sym("sub"), 1, b, true]
        } else if (al_truthy(&(xa_air_opt_loop_inv_i64_p(a, lp, fx))) &&
            al_truthy(&(xa_air_opt_loop_x_p(b, pn, true, fx)))) {
            vec![sym("rsub"), 1, a, true]
        } else if (numberp(xa_air_opt_loop_affine_tmul(a, pn, fx)) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(b, lp, fx)))) {
            vec![sym("mul-sub"), xa_air_opt_loop_affine_tmul(a, pn, fx), b, true]
        } else {
            None
        }
    } else if numberp(xa_air_opt_loop_affine_tmul(w, pn, fx)) {
        vec![sym("mul"), xa_air_opt_loop_affine_tmul(w, pn, fx), vec![sym("imm-i"), 0], true]
    } else {
        None
    }
}

/// Classifies bounds-check index `i` as an affine function of the IV: `(tag stride k-opnd tagged-p)`, or nil.
pub fn xa_air_opt_loop_affine_idx(i: Val, lp: Val, iv: Val, fx: Val) -> Val {
    let pn = iv[1];
    let pval = iv[2];
    let u0 = xa_air_opt_loop_affine_untagged(i, lp, pn, pval, fx);
    if (!u0.is_none()) {
        u0
    } else if (al_truthy(&(pval)) &&
        (xa_air_opt_loop_def_op(i, fx) == "l.sar") &&
        (nth(1, xa_air_opt_loop_def_args(i, fx)) == vec![sym("imm-i"), 3])) {
        xa_air_opt_loop_affine_tagged(nth(0, xa_air_opt_loop_def_args(i, fx)), lp, pn, fx)
    } else {
        None
    }
}

/// Bounds check `(bid cname n-opnd spec)` of body block `b`: it ends in `br (l.ult I N) ...` defined in b, with I an
/// affine expression of the IV and N an invariant length word; else nil.
pub fn xa_air_opt_loop_check(b: Val, lp: Val, iv: Val, fx: Val) -> Val {
    let term = xa_air_blk_term(al_vec_ref(fx[0], b));
    let args = (if term.is_none() { None } else { xa_air_term_args(term) });
    let c = if ((!term.is_none()) &&
            (xa_air_opt_licm_opstr(xa_air_term_op(term)) == "br") &&
            (xa_list_len(args) == 3) &&
            al_truthy(&(xa_air_opt_licm_var_p(nth(0, args))))) {
        nth(0, args)
    } else {
        None
    };
    let ca = if ((!c.is_none()) &&
            (xa_air_opt_loop_dblk(nth(1, c), fx) == b) &&
            (xa_air_opt_loop_def_op(c, fx) == "l.ult")) {
        xa_air_opt_loop_def_args(c, fx)
    } else {
        None
    };
    let i = (if pairp(ca) { nth(0, ca) } else { None });
    let n = (if pairp(ca) { nth(1, ca) } else { None });
    let sp = (if pairp(ca) { xa_air_opt_loop_affine_idx(i, lp, iv, fx) } else { None });
    if ((!sp.is_none()) && al_truthy(&(xa_air_opt_loop_len_p(n, lp, fx)))) {
        vec![b, nth(1, c), n, sp]
    } else {
        None
    }
}

/// Bounds checks of the non-header, non-cold body blocks `bids` (at most 8). Cold negative-index wraparound blocks
/// (e.g. `i + len <u len`) are skipped so they never pollute the fast-path dispatch conjunction.
pub fn xa_air_opt_loop_checks(bids: Val, lp: Val, iv: Val, fx: Val, acc: Val) -> Val {
    if (bids.is_none() || (xa_list_len(acc) >= 8)) {
        reverse(acc)
    } else if ((head(bids) == lp[0]) ||
        al_truthy(&(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(fx[0], head(bids))), "cold")))) {
        xa_air_opt_loop_checks(tail(bids), lp, iv, fx, acc)
    } else {
        let ck = xa_air_opt_loop_check(head(bids), lp, iv, fx);
        xa_air_opt_loop_checks(tail(bids), lp, iv, fx, (if ck.is_none() { acc } else { cons(ck, acc) }))
    }
}

/// Emits `(l.sar v 3)` when `tagged-p` is true, else returns `v` unchanged: `(operand . state)`.
pub fn xa_air_opt_loop_untag_if(v: Val, tagged_p: Val, ms: Val, fx: Val) -> Val {
    if al_truthy(&(tagged_p)) {
        xa_air_opt_loop_emit(ms, "lv_ix", "i64", "l.sar", vec![v, vec![sym("imm-i"), 3]], fx)
    } else {
        cons(v, ms)
    }
}

/// Emits overflow-safe range check for `(op a1 b1)` and `(op a2 b2)` (op = `l.add.ovf`/`l.sub.ovf`) against `[0, mn)`:
/// returns `(conds . state)`.
pub fn xa_air_opt_loop_ovf_bounds(op: Val, a1: Val, b1: Val, a2: Val, b2: Val, tagged_p: Val, mn: Val, ms: Val, fx: Val, acc: Val) -> Val {
    let e1 = xa_air_opt_loop_emit2(ms, "lv_lo", "i64", "lv_o1", "b1", op, vec![a1, b1], fx);
    let e2 = xa_air_opt_loop_emit2(nth(2, e1), "lv_hi", "i64", "lv_o2", "b1", op, vec![a2, b2], fx);
    let no1 = xa_air_opt_loop_not_b1(nth(1, e1), nth(2, e2), fx);
    let no2 = xa_air_opt_loop_not_b1(nth(1, e2), tail(no1), fx);
    let ilo = xa_air_opt_loop_untag_if(nth(0, e1), tagged_p, tail(no2), fx);
    let ihi = xa_air_opt_loop_untag_if(nth(0, e2), tagged_p, tail(ilo), fx);
    let c_ge = xa_air_opt_loop_emit(tail(ihi), "lv_ge", "b1", "l.ge", vec![head(ilo), vec![sym("imm-i"), 0]], fx);
    let c_lt = xa_air_opt_loop_emit(tail(c_ge), "lv_lt", "b1", "l.lt", vec![head(ihi), mn], fx);
    cons(cons(head(no1), cons(head(no2), cons(head(c_ge), cons(head(c_lt), acc)))), tail(c_lt))
}

/// Emits dispatch condition terms for one affine check `(bid cname n-opnd spec)` given endpoints `#(b0 xhi ulo uhi)`:
/// returns `(conds . state)` or nil.
pub fn xa_air_opt_loop_one_cond(ck: Val, lp: Val, fx: Val, am: Val, ep: Val, ms: Val, acc: Val) -> Val {
    let rn = xa_air_opt_loop_mat(nth(2, ck), lp, fx, am, ms, 0);
    let sp = nth(3, ck);
    let tag = nth(0, sp);
    let s = nth(1, sp);
    let kop = nth(2, sp);
    let tp = nth(3, sp);
    let lo = (if al_truthy(&(tp)) { ep[0] } else { ep[2] });
    let hi = (if al_truthy(&(tp)) { ep[1] } else { ep[3] });
    if rn.is_none() {
        None
    } else if al_eq(tag, sym("id")) {
        let c_ge = xa_air_opt_loop_emit(tail(rn), "lv_ge", "b1", "l.ge", vec![ep[2], vec![sym("imm-i"), 0]], fx);
        let c_lt = xa_air_opt_loop_emit(tail(c_ge), "lv_ck", "b1", "l.lt", vec![ep[3], head(rn)], fx);
        cons(cons(head(c_ge), cons(head(c_lt), acc)), tail(c_lt))
    } else if al_eq(tag, sym("mul")) {
        let c_ge = xa_air_opt_loop_emit(tail(rn), "lv_ge", "b1", "l.ge", vec![ep[2], vec![sym("imm-i"), 0]], fx);
        let c_sm = xa_air_opt_loop_emit(tail(c_ge), "lv_sm", "b1", "l.lt", vec![ep[3], vec![sym("imm-i"), 36028797018963968]], fx);
        let phi = xa_air_opt_loop_emit(tail(c_sm), "lv_ph", "i64", "l.mul", vec![ep[3], vec![sym("imm-i"), s]], fx);
        let c_lt = xa_air_opt_loop_emit(tail(phi), "lv_ck", "b1", "l.lt", vec![head(phi), head(rn)], fx);
        cons(cons(head(c_ge), cons(head(c_sm), cons(head(c_lt), acc))), tail(c_lt))
    } else {
        let rk = xa_air_opt_loop_mat(kop, lp, fx, am, tail(rn), 0);
        if rk.is_none() {
            None
        } else if al_eq(tag, sym("add")) {
            xa_air_opt_loop_ovf_bounds("l.add.ovf", lo, head(rk), hi, head(rk), tp, head(rn), tail(rk), fx, acc)
        } else if al_eq(tag, sym("sub")) {
            xa_air_opt_loop_ovf_bounds("l.sub.ovf", lo, head(rk), hi, head(rk), tp, head(rn), tail(rk), fx, acc)
        } else if al_eq(tag, sym("rsub")) {
            xa_air_opt_loop_ovf_bounds("l.sub.ovf", head(rk), hi, head(rk), lo, tp, head(rn), tail(rk), fx, acc)
        } else {
            let c_ge = xa_air_opt_loop_emit(tail(rk), "lv_ge", "b1", "l.ge", vec![ep[2], vec![sym("imm-i"), 0]], fx);
            let c_sm = xa_air_opt_loop_emit(tail(c_ge), "lv_sm", "b1", "l.lt", vec![ep[3], vec![sym("imm-i"), 36028797018963968]], fx);
            let ms0 = (if al_truthy(&(tp)) { al_wrap((s * 8)) } else { s });
            let plo = xa_air_opt_loop_emit(tail(c_sm), "lv_pl", "i64", "l.mul", vec![ep[2], vec![sym("imm-i"), ms0]], fx);
            let phi = xa_air_opt_loop_emit(tail(plo), "lv_ph", "i64", "l.mul", vec![ep[3], vec![sym("imm-i"), ms0]], fx);
            let oop = (if al_eq(tag, sym("mul-add")) { "l.add.ovf" } else { "l.sub.ovf" });
            xa_air_opt_loop_ovf_bounds(oop, head(plo), head(rk), head(phi), head(rk), tp, head(rn), tail(phi), fx, cons(head(c_ge), cons(head(c_sm), acc)))
        }
    }
}

/// Dispatch condition terms for all affine checks: returns `(conds . state)` or nil.
pub fn xa_air_opt_loop_check_conds(cks: Val, lp: Val, fx: Val, am: Val, ep: Val, ms: Val, acc: Val) -> Val {
    if cks.is_none() {
        cons(acc, ms)
    } else {
        let r = xa_air_opt_loop_one_cond(head(cks), lp, fx, am, ep, ms, acc);
        if r.is_none() {
            None
        } else {
            xa_air_opt_loop_check_conds(tail(cks), lp, fx, am, ep, tail(r), head(r))
        }
    }
}

/// Builds the BCE dispatch state: `B0 < L`, `L + c > L` and the per-check affine endpoint bounds, conjoined. Returns
/// (cond-operand . state) or nil.
pub fn xa_air_opt_loop_bce_cond(cks: Val, lp: Val, iv: Val, fx: Val, dk: Val) -> Val {
    let am = dk[2];
    let pval = iv[2];
    let b0 = xa_air_opt_loop_b0(iv, dk, xa_air_opt_loop_ms(dk[3]), fx);
    let ml = xa_air_opt_loop_mat(iv[4], lp, fx, am, tail(b0), 0);
    if ml.is_none() {
        None
    } else {
        let c_tr = xa_air_opt_loop_emit(tail(ml), "lv_tr", "b1", "l.lt", vec![head(b0), head(ml)], fx);
        let lc = xa_air_opt_loop_emit(tail(c_tr), "lv_lc", "i64", "l.add", vec![head(ml), vec![sym("imm-i"), iv[5]]], fx);
        let c_nw = xa_air_opt_loop_emit(tail(lc), "lv_nw", "b1", "l.gt", vec![head(lc), head(ml)], fx);
        let lm1 = xa_air_opt_loop_emit(tail(c_nw), "lv_lm1", "i64", "l.sub", vec![head(ml), vec![sym("imm-i"), 1]], fx);
        let xhi = if al_truthy(&(pval)) {
            xa_air_opt_loop_emit(tail(lm1), "lv_xh", "i64", "l.and", vec![head(lm1), vec![sym("imm-i"), -8]], fx)
        } else {
            lm1
        };
        let ulo = if al_truthy(&(pval)) {
            xa_air_opt_loop_emit(tail(xhi), "lv_ul", "i64", "l.sar", vec![head(b0), vec![sym("imm-i"), 3]], fx)
        } else {
            cons(head(b0), tail(xhi))
        };
        let uhi = if al_truthy(&(pval)) {
            xa_air_opt_loop_emit(tail(ulo), "lv_uh", "i64", "l.sar", vec![head(lm1), vec![sym("imm-i"), 3]], fx)
        } else {
            cons(head(lm1), tail(ulo))
        };
        let ep = vec![head(b0), head(xhi), head(ulo), head(uhi)];
        let cc = xa_air_opt_loop_check_conds(cks, lp, fx, am, ep, tail(uhi), None);
        if cc.is_none() {
            None
        } else {
            xa_air_opt_loop_all(cons(head(c_tr), cons(head(c_nw), head(cc))), tail(cc), fx)
        }
    }
}

/// Names of the values defined in the blocks `bids` (parameters and instruction destinations) as a set.
pub fn xa_air_opt_loop_defs(bids: Val, blocks: Val, m: Val) -> Val {
    if bids.is_none() {
        m
    } else {
        let blk = al_vec_ref(blocks, head(bids));
        xa_air_opt_loop_defs(tail(bids), blocks, xa_air_opt_loop_dset_insts(xa_air_blk_insts(blk), 0, xa_air_blk_insts(blk).len(), xa_air_opt_loop_dset(xa_air_blk_params(blk), m)))
    }
}

/// Adds the destination names of insts[i..n) to a set.
pub fn xa_air_opt_loop_dset_insts(insts: Val, i: i64, n: i64, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        xa_air_opt_loop_dset_insts(insts, al_wrap((i + 1)), n, xa_air_opt_loop_dset(xa_air_inst_dsts(al_vec_ref(insts, i)), m))
    }
}

/// Adds the names of parameters or destinations to a set.
pub fn xa_air_opt_loop_dset(ds: Val, m: Val) -> Val {
    if ds.is_none() {
        m
    } else {
        xa_air_opt_loop_dset(tail(ds), map_put(m, nth(0, head(ds)), true))
    }
}

/// Adds to `acc` (a set) the names of `defs` read by the operands, edge arguments or `len-of` facts in `ops`.
pub fn xa_air_opt_loop_uses_ops(ops: Val, defs: Val, acc: Val) -> Val {
    if ops.is_none() {
        acc
    } else {
        let a = head(ops);
        if al_truthy(&(xa_air_opt_loop_ref_p(a))) {
            xa_air_opt_loop_uses_ops(append(nth(2, a), tail(ops)), defs, acc)
        } else if (pairp(a) && al_eq(head(a), sym("sw-arm"))) {
            xa_air_opt_loop_uses_ops(cons(nth(2, a), tail(ops)), defs, acc)
        } else if (al_truthy(&(xa_air_opt_licm_var_p(a))) && defs.contains_key(nth(1, a))) {
            xa_air_opt_loop_uses_ops(tail(ops), defs, map_put(acc, nth(1, a), true))
        } else if (pairp(a) &&
            (head(a).to_string() == "len-of") &&
            pairp(tail(a)) &&
            defs.contains_key(nth(1, a))) {
            xa_air_opt_loop_uses_ops(tail(ops), defs, map_put(acc, nth(1, a), true))
        } else {
            xa_air_opt_loop_uses_ops(tail(ops), defs, acc)
        }
    }
}

/// Adds the uses of `defs` by insts[i..n) to a set.
pub fn xa_air_opt_loop_uses_insts(insts: Val, i: i64, n: i64, defs: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let ins = al_vec_ref(insts, i);
        xa_air_opt_loop_uses_insts(insts, al_wrap((i + 1)), n, defs, xa_air_opt_loop_uses_ops(xa_air_inst_facts(ins), defs, xa_air_opt_loop_uses_ops(xa_air_inst_args(ins), defs, acc)))
    }
}

/// Set of loop-defined names used by blocks outside the loop body (blocks b..nb-1).
pub fn xa_air_opt_loop_out_uses(blocks: Val, b: i64, nb: i64, body: Val, defs: Val, acc: Val) -> Val {
    if (b >= nb) {
        acc
    } else {
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let acc1 = if body.contains_key(b) {
            acc
        } else {
            xa_air_opt_loop_uses_ops((if term.is_none() { None } else { xa_air_term_args(term) }), defs, xa_air_opt_loop_uses_insts(xa_air_blk_insts(blk), 0, xa_air_blk_insts(blk).len(), defs, xa_air_opt_loop_uses_params(xa_air_blk_params(blk), defs, acc)))
        };
        xa_air_opt_loop_out_uses(blocks, al_wrap((b + 1)), nb, body, defs, acc1)
    }
}

/// Adds the uses of `defs` by the `len-of` facts of block parameters to a set.
pub fn xa_air_opt_loop_uses_params(ps: Val, defs: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else {
        xa_air_opt_loop_uses_params(tail(ps), defs, if pairp(tail(tail(head(ps)))) {
            xa_air_opt_loop_uses_ops(nth(2, head(ps)), defs, acc)
        } else {
            acc
        })
    }
}

/// Exit parameters for the loop values `us` used after the loop: returns (params subst taken) with fresh names, the
/// values' types and their facts minus `len-of`.
pub fn xa_air_opt_loop_exit_params(us: Val, fx: Val, taken: Val, ps: Val, subst: Val) -> Val {
    if us.is_none() {
        vec![reverse(ps), subst, taken]
    } else {
        let u = head(us);
        let nn = xa_air_opt_licm_fresh(u, "_lx", 0, fx[2], taken);
        let fs = xa_air_opt_loop_local_facts(xa_air_opt_licm_facts_of(u, fx[2]), None);
        xa_air_opt_loop_exit_params(tail(us), fx, map_put(taken, nn, true), cons(vec![nn, xa_air_opt_licm_type_of(u, fx[2]), fs], ps), map_put(subst, u, vec![sym("var"), nn]))
    }
}

/// Rewrites every block outside the loop body through `subst`, into the replacement map.
pub fn xa_air_opt_loop_subst_out(blocks: Val, b: i64, nb: i64, body: Val, subst: Val, rm: Val) -> Val {
    if (b >= nb) {
        rm
    } else {
        let blk = (if rm.contains_key(b) { rm.get(b) } else { al_vec_ref(blocks, b) });
        let one = xa_air_opt_apply_subst_blks(vec![blk], 0, 1, subst, None);
        xa_air_opt_loop_subst_out(blocks, al_wrap((b + 1)), nb, body, subst, (if body.contains_key(b) { rm } else { map_put(rm, b, one[0]) }))
    }
}

/// Exit SSA repair for versioning region `rg` = (set . ids): loop values used outside it become new parameters of the
/// header-only exit E passed by both copies. Returns (replacements . taken), or 'no for other exits or E predecessors.
pub fn xa_air_opt_loop_lcssa(lp: Val, iv: Val, fx: Val, rg: Val, taken: Val) -> Val {
    let blocks = fx[0];
    let h = lp[0];
    let defs = xa_air_opt_loop_defs(tail(rg), blocks, HashMap::new());
    let us = map_keys(xa_air_opt_loop_out_uses(blocks, 0, blocks.len(), head(rg), defs, HashMap::new()));
    let en = nth(1, iv[7]);
    let ei = fx[1].get(en);
    let eps = fx[3].get(ei);
    if us.is_none() {
        cons(HashMap::new(), taken)
    } else if (!(pairp(eps) &&
        tail(eps).is_none() &&
        (head(eps) == h) &&
        al_truthy(&(xa_air_opt_loop_closed_p(tail(rg), h, head(rg), blocks, fx[1]))) &&
        al_truthy(&(xa_air_opt_loop_all_in_p(us, h, fx))))) {
        sym("no")
    } else {
        let ep = xa_air_opt_loop_exit_params(us, fx, taken, None, HashMap::new());
        let eblk = al_vec_ref(blocks, ei);
        let rm0 = xa_air_opt_loop_subst_out(blocks, 0, blocks.len(), head(rg), nth(1, ep), HashMap::new());
        let e2 = rm0.get(ei);
        let hblk = al_vec_ref(blocks, h);
        cons(
            map_put(map_put(rm0, ei, xa_air_mk_blk(
                xa_air_blk_id(eblk),
                en,
                append(xa_air_blk_params(eblk), nth(0, ep)),
                xa_air_blk_insts(e2),
                xa_air_blk_term(e2),
                xa_air_blk_attrs(eblk)
            )), h, xa_air_opt_loop_retarget(hblk, HashMap::new(), en, xa_air_opt_loop_name_vars(us, None))),
            nth(2, ep)
        )
    }
}

/// Variable operands of a name list.
pub fn xa_air_opt_loop_name_vars(ns: Val, acc: Val) -> Val {
    if ns.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_loop_name_vars(tail(ns), cons(vec![sym("var"), head(ns)], acc))
    }
}

/// True when every name is defined in block `h`.
pub fn xa_air_opt_loop_all_in_p(ns: Val, h: Val, fx: Val) -> Val {
    if ns.is_none() {
        true
    } else if (xa_air_opt_loop_dblk(head(ns), fx) == h) {
        xa_air_opt_loop_all_in_p(tail(ns), h, fx)
    } else {
        None
    }
}

/// Turns, in the cloned blocks, the terminator of the clone of each block id in `bids` from `br c A B` into a jump
/// along arm `arm` (1 = true arm, 2 = false arm).
pub fn xa_air_opt_loop_force(cblks: Val, bids: Val, blocks: Val, bmap: Val, arm: Val) -> Val {
    if bids.is_none() {
        cblks
    } else {
        let cn = bmap.get(xa_air_blk_name(al_vec_ref(blocks, head(bids))));
        let cb = xa_air_opt_loop_find_named(cblks, cn);
        let term = xa_air_blk_term(cb);
        let br_p = ((!term.is_none()) && (xa_air_opt_licm_opstr(xa_air_term_op(term)) == "br"));
        xa_air_opt_loop_force(if al_truthy(&(br_p)) {
            xa_air_opt_loop_replace_named(cblks, cn, xa_air_opt_loop_with(cb, xa_air_blk_insts(cb), xa_air_opt_loop_jump(nth(arm, xa_air_term_args(term)))), None)
        } else {
            cblks
        }, tail(bids), blocks, bmap, arm)
    }
}

/// Block ids of a check list.
pub fn xa_air_opt_loop_ck_bids(cks: Val, acc: Val) -> Val {
    if cks.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_loop_ck_bids(tail(cks), cons(nth(0, head(cks)), acc))
    }
}

/// Loop BCE versioning of one canonical loop: returns (new-fn . header-names) or nil.
pub fn xa_air_opt_loop_bce(fn_: Val, fx: Val, lp: Val, iv: Val) -> Val {
    let cks = xa_air_opt_loop_checks(lp[2], lp, iv, fx, None);
    if cks.is_none() {
        None
    } else {
        let rg = xa_air_opt_loop_region(lp, fx);
        let lc = xa_air_opt_loop_lcssa(lp, iv, fx, rg, HashMap::new());
        if al_eq(lc, sym("no")) {
            None
        } else {
            let dk = xa_air_opt_loop_disp(lp, fx, tail(lc));
            let cr = xa_air_opt_loop_bce_cond(cks, lp, iv, fx, dk);
            if cr.is_none() {
                None
            } else {
                xa_air_opt_loop_bce_apply(fn_, fx, lp, iv, cks, head(lc), dk, cr, tail(rg))
            }
        }
    }
}

/// Versioned region (set . ids): every block the header dominates when that subtree is small (its values are used
/// nowhere else, so cloning it needs no SSA repair), else the loop body plus the terminal exits entered only from it.
pub fn xa_air_opt_loop_region(lp: Val, fx: Val) -> Val {
    let dt = xa_air_opt_loop_domtree(fx[4], lp[0], fx, HashMap::new(), None, 0);
    if pairp(dt) {
        dt
    } else {
        xa_air_opt_loop_sinks(lp[2], lp, fx, lp[1], reverse(lp[2]))
    }
}

/// Blocks of `rpo` dominated by `h` as (set . ids), or nil above 40 blocks or 400 instructions.
pub fn xa_air_opt_loop_domtree(rpo: Val, h: Val, fx: Val, set_2: Val, rev: Val, ni: i64) -> Val {
    if ((xa_list_len(rev) > 40) || (ni > 400)) {
        None
    } else if rpo.is_none() {
        cons(set_2, reverse(rev))
    } else if al_truthy(&(xa_air_v_dom_p(h, head(rpo), fx[5]))) {
        xa_air_opt_loop_domtree(tail(rpo), h, fx, map_put(set_2, head(rpo), true), cons(head(rpo), rev), al_wrap((ni + (xa_air_blk_insts(al_vec_ref(fx[0], head(rpo)))).len())))
    } else {
        xa_air_opt_loop_domtree(tail(rpo), h, fx, set_2, rev, ni)
    }
}

/// Tail-recursive scan of xa-air-opt-loop-region over the body ids.
pub fn xa_air_opt_loop_sinks(bids: Val, lp: Val, fx: Val, set_2: Val, rev: Val) -> Val {
    if bids.is_none() {
        cons(set_2, reverse(rev))
    } else {
        let r = xa_air_opt_loop_sinks_refs(xa_air_opt_loop_blk_refs(al_vec_ref(fx[0], head(bids))), lp, fx, set_2, rev);
        xa_air_opt_loop_sinks(tail(bids), lp, fx, head(r), tail(r))
    }
}

/// Adds the terminal targets among `refs` whose predecessors all lie in the body to the region: returns (set . ids-rev).
/// A sink also reached from outside the body would stay reachable from the clone through that path.
pub fn xa_air_opt_loop_sinks_refs(refs: Val, lp: Val, fx: Val, set_2: Val, rev: Val) -> Val {
    if refs.is_none() {
        cons(set_2, rev)
    } else {
        let s = fx[1].get(nth(1, head(refs)));
        if (numberp(s) &&
            (!set_2.contains_key(s)) &&
            (xa_list_len(rev) < 32) &&
            (xa_air_opt_loop_blk_refs(al_vec_ref(fx[0], s))).is_none() &&
            al_truthy(&(xa_air_opt_loop_all_in_set_p(fx[3].get(s), lp[1])))) {
            xa_air_opt_loop_sinks_refs(tail(refs), lp, fx, map_put(set_2, s, true), cons(s, rev))
        } else {
            xa_air_opt_loop_sinks_refs(tail(refs), lp, fx, set_2, rev)
        }
    }
}

/// True when every id of a list is in the set.
pub fn xa_air_opt_loop_all_in_set_p(ids: Val, set_2: Val) -> Val {
    if ids.is_none() {
        true
    } else if set_2.contains_key(head(ids)) {
        xa_air_opt_loop_all_in_set_p(tail(ids), set_2)
    } else {
        None
    }
}

/// Rewriting half of xa-air-opt-loop-bce: clones the loop (after the exit repair `rm`), forces the checks and the IV
/// overflow branches of the clone, and routes the preheader through the dispatch block.
pub fn xa_air_opt_loop_bce_apply(fn_: Val, fx: Val, lp: Val, iv: Val, cks: Val, rm: Val, dk: Val, cr: Val, rids: Val) -> Val {
    let blocks = fx[0];
    let cl = xa_air_opt_loop_clone(xa_air_opt_loop_cur_blks(rids, rm, blocks, None), fx, "_lf", tail(cr)[1]);
    let bmap = cl[1];
    let cb1 = xa_air_opt_loop_force(cl[0], xa_air_opt_loop_ck_bids(cks, None), blocks, bmap, 1);
    let cb2 = xa_air_opt_loop_force(cb1, iv[9], blocks, bmap, 2);
    let hn = lp[5];
    let fh = bmap.get(hn);
    let dps = xa_air_opt_loop_param_vars(dk[1], None);
    let dterm = xa_air_mk_term(
        "br",
        vec![head(cr), vec![sym("blk-ref"), fh, dps], vec![sym("blk-ref"), hn, dps]],
        None,
        None
    );
    let dblk = xa_air_opt_loop_disp_blk(dk, tail(cr), dterm);
    cons(xa_air_opt_loop_assemble(fn_, fx, lp, rm, cons(dblk, cb2), dk[0]), vec![hn, fh])
}

/// Strength-reduction spec of an instruction, or nil: ('b K) for X * K or X << s (K = 2^s, or an invariant `i64` K),
/// ('s K) for (l.sar X 3) * K with K an integer multiple of 8 (tagged fixnum IV).
pub fn xa_air_opt_loop_sr_spec(ins: Val, lp: Val, iv: Val, fx: Val) -> Val {
    let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    let args = xa_air_inst_args(ins);
    let ds = xa_air_inst_dsts(ins);
    if (!(pairp(ds) && tail(ds).is_none() && (nth(1, head(ds)) == "i64") && (xa_list_len(args) == 2))) {
        None
    } else if (op == "l.mul") {
        let r = xa_air_opt_loop_sr_mul(nth(0, args), nth(1, args), lp, iv, fx);
        if r.is_none() {
            xa_air_opt_loop_sr_mul(nth(1, args), nth(0, args), lp, iv, fx)
        } else {
            r
        }
    } else if (op == "l.shl") {
        let s = xa_air_opt_loop_imm(nth(1, args));
        if (numberp(s) && (s >= 1) && (s <= 30)) {
            xa_air_opt_loop_sr_mul(nth(0, args), vec![sym("imm-i"), xa_air_opt_pow2_val(s, 1)], lp, iv, fx)
        } else {
            None
        }
    } else {
        None
    }
}

/// Multiplier spec of `x * k` (see xa-air-opt-loop-sr-spec), or nil.
pub fn xa_air_opt_loop_sr_mul(x: Val, k: Val, lp: Val, iv: Val, fx: Val) -> Val {
    let pn = iv[1];
    let pval = iv[2];
    let kc = xa_air_opt_loop_imm(k);
    let kok = (numberp(kc) && ((kc < 2147483648) && ((kc > -2147483648) && ((!(kc == 0)) && (!(kc == 1))))));
    let xa = xa_air_opt_loop_def_args(x, fx);
    if al_truthy(&(xa_air_opt_loop_x_p(x, pn, pval, fx))) {
        if al_truthy(&(kok)) {
            vec![sym("b"), kc]
        } else if (al_truthy(&(xa_air_opt_licm_var_p(k))) &&
            (xa_air_opt_licm_type_of(nth(1, k), fx[2]) == "i64") &&
            al_truthy(&(xa_air_opt_loop_inv_p(k, lp, fx)))) {
            vec![sym("b"), k]
        } else {
            None
        }
    } else if (al_truthy(&(pval)) &&
        al_truthy(&(kok)) &&
        ((kc & 7) == 0) &&
        (xa_air_opt_loop_def_op(x, fx) == "l.sar") &&
        (nth(1, xa) == vec![sym("imm-i"), 3]) &&
        al_truthy(&(xa_air_opt_loop_x_p(nth(0, xa), pn, true, fx))) &&
        al_truthy(&(xa_air_opt_loop_fix_param_p(pn, lp, fx)))) {
        vec![sym("s"), kc]
    } else {
        None
    }
}

/// True when header parameter `pn` carries the `fix` fact (every value a tagged fixnum, raw bits a multiple of 8).
pub fn xa_air_opt_loop_fix_param_p(pn: Val, lp: Val, fx: Val) -> Val {
    let hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]));
    let k = xa_air_opt_loop_param_idx(hps, pn, 0);
    (if (k >= 0) { xa_air_opt_licm_tag_p(nth(2, nth(k, hps)), "fix") } else { None })
}

/// Strength-reduction candidates (dst-name spec) of the loop blocks, at most `room`.
pub fn xa_air_opt_loop_sr_cands(bids: Val, lp: Val, iv: Val, fx: Val, room: i64, acc: Val) -> Val {
    if (bids.is_none() || (room <= xa_list_len(acc))) {
        acc
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(fx[0], head(bids)));
        xa_air_opt_loop_sr_cands(tail(bids), lp, iv, fx, room, xa_air_opt_loop_sr_cands_insts(insts, 0, insts.len(), lp, iv, fx, room, acc))
    }
}

/// Candidate scan over insts[i..n) of one block.
pub fn xa_air_opt_loop_sr_cands_insts(insts: Val, i: i64, n: i64, lp: Val, iv: Val, fx: Val, room: i64, acc: Val) -> Val {
    if ((i >= n) || (room <= xa_list_len(acc))) {
        acc
    } else {
        let ins = al_vec_ref(insts, i);
        let sp = xa_air_opt_loop_sr_spec(ins, lp, iv, fx);
        xa_air_opt_loop_sr_cands_insts(insts, al_wrap((i + 1)), n, lp, iv, fx, room, (if sp.is_none() { acc } else { cons(vec![nth(0, head(xa_air_inst_dsts(ins))), sp], acc) }))
    }
}

/// Emits the entry value Q0 and the step S of one candidate at the dispatch block: returns ((q0 s) . state).
pub fn xa_air_opt_loop_sr_init(cand: Val, b0: Val, lp: Val, iv: Val, fx: Val, am: Val, ms: Val) -> Val {
    let sp = nth(1, cand);
    let k = nth(1, sp);
    let c = iv[5];
    let x0 = if al_eq(nth(0, sp), sym("s")) {
        xa_air_opt_loop_emit(ms, "lv_x0", "i64", "l.sar", vec![b0, vec![sym("imm-i"), 3]], fx)
    } else {
        cons(b0, ms)
    };
    let km = if numberp(k) {
        cons(vec![sym("imm-i"), k], tail(x0))
    } else {
        xa_air_opt_loop_mat(k, lp, fx, am, tail(x0), 0)
    };
    let q0 = xa_air_opt_loop_emit(tail(km), "lv_q0", "i64", "l.mul", vec![head(x0), head(km)], fx);
    let cs = (if al_eq(nth(0, sp), sym("s")) { al_wrap(al_div(c, 8)) } else { c });
    let st = if numberp(k) {
        cons(vec![sym("imm-i"), al_wrap((cs * k))], tail(q0))
    } else {
        xa_air_opt_loop_emit(tail(q0), "lv_qs", "i64", "l.mul", vec![head(km), vec![sym("imm-i"), cs]], fx)
    };
    cons(vec![head(q0), head(st)], tail(st))
}

/// Emits Q0 and S for every candidate: returns (((q0 s) ...) . state).
pub fn xa_air_opt_loop_sr_inits(cands: Val, b0: Val, lp: Val, iv: Val, fx: Val, am: Val, ms: Val, acc: Val) -> Val {
    if cands.is_none() {
        cons(reverse(acc), ms)
    } else {
        let r = xa_air_opt_loop_sr_init(head(cands), b0, lp, iv, fx, am, ms);
        xa_air_opt_loop_sr_inits(tail(cands), b0, lp, iv, fx, am, tail(r), cons(head(r), acc))
    }
}

/// New header parameters (q i64), latch increments `(= (qn i64) (l.add q s))`, the latch's extra edge arguments and
/// the substitution candidate-dst -> q, as (params incs latch-args subst taken).
pub fn xa_air_opt_loop_sr_names(cands: Val, qs: Val, fx: Val, taken: Val, ps: Val, incs: Val, las: Val, subst: Val) -> Val {
    if cands.is_none() {
        vec![reverse(ps), reverse(incs), reverse(las), subst, taken]
    } else {
        let q = xa_air_opt_licm_fresh("lv_q", "_", 0, fx[2], taken);
        let qn = xa_air_opt_licm_fresh("lv_qn", "_", 0, fx[2], map_put(taken, q, true));
        xa_air_opt_loop_sr_names(tail(cands), tail(qs), fx, map_put(map_put(taken, q, true), qn, true), cons(vec![q, "i64"], ps), cons(
            xa_air_mk_inst(
                vec![vec![qn, "i64"]],
                "l.add",
                vec![vec![sym("var"), q], nth(1, head(qs))],
                None,
                None,
                None
            ),
            incs
        ), cons(vec![sym("var"), qn], las), map_put(subst, nth(0, head(cands)), vec![sym("var"), q]))
    }
}

/// Removes the instructions whose single destination is in `dead` from insts[i..n).
pub fn xa_air_opt_loop_drop(insts: Val, i: i64, n: i64, dead: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let ins = al_vec_ref(insts, i);
        let ds = xa_air_inst_dsts(ins);
        let hit = (pairp(ds) && (tail(ds).is_none() && dead.contains_key(nth(0, head(ds)))));
        xa_air_opt_loop_drop(insts, al_wrap((i + 1)), n, dead, (if al_truthy(&(hit)) { acc } else { cons(ins, acc) }))
    }
}

/// Strength reduction of one canonical plain-add loop: returns (new-fn . header-names) or nil.
pub fn xa_air_opt_loop_lsr(fn_: Val, fx: Val, lp: Val, iv: Val) -> Val {
    let hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]));
    let room = if al_eq(iv[8], sym("add")) {
        (if (xa_list_len(hps) < 8) { 2 } else { al_wrap((10 - xa_list_len(hps))) })
    } else {
        0
    };
    let cands = if (room > 0) {
        reverse(xa_air_opt_loop_sr_cands(lp[2], lp, iv, fx, room, None))
    } else {
        None
    };
    if cands.is_none() {
        None
    } else {
        let dk = xa_air_opt_loop_disp(lp, fx, HashMap::new());
        let b0 = xa_air_opt_loop_b0(iv, dk, xa_air_opt_loop_ms(dk[3]), fx);
        let ir = xa_air_opt_loop_sr_inits(cands, head(b0), lp, iv, fx, dk[2], tail(b0), None);
        xa_air_opt_loop_lsr_apply(fn_, fx, lp, cands, dk, ir)
    }
}

/// Rewriting half of xa-air-opt-loop-lsr: adds the Q header parameters and latch increments, drops the candidates,
/// substitutes their uses by Q, and enters through a dispatch block that jumps to the header with Q0.
pub fn xa_air_opt_loop_lsr_apply(fn_: Val, fx: Val, lp: Val, cands: Val, dk: Val, ir: Val) -> Val {
    let blocks = fx[0];
    let h = lp[0];
    let la = lp[3];
    let ms = tail(ir);
    let nm = xa_air_opt_loop_sr_names(cands, head(ir), fx, ms[1], None, None, None, HashMap::new());
    let dead = xa_air_opt_loop_cand_set(cands, HashMap::new());
    let hblk = al_vec_ref(blocks, h);
    let lblk = al_vec_ref(blocks, la);
    let lins = xa_air_blk_insts(lblk);
    let h2 = xa_air_mk_blk(
        h,
        xa_air_blk_name(hblk),
        append(xa_air_blk_params(hblk), nth(0, nm)),
        xa_air_blk_insts(hblk),
        xa_air_blk_term(hblk),
        xa_air_blk_attrs(hblk)
    );
    let l2 = xa_air_opt_loop_with(lblk, xa_air_list_to_vec(append(xa_air_opt_loop_drop(lins, 0, lins.len(), dead, None), nth(1, nm))), xa_air_opt_loop_rt_term(xa_air_blk_term(lblk), HashMap::new(), lp[5], nth(2, nm)));
    let rm = xa_air_opt_loop_drop_blks(lp[2], blocks, dead, map_put(map_put(HashMap::new(), la, l2), h, h2));
    let dterm = xa_air_opt_loop_jump(vec![
        sym("blk-ref"),
        lp[5],
        append(xa_air_opt_loop_param_vars(dk[1], None), xa_air_opt_loop_q0s(head(ir), None))
    ]);
    let dblk = xa_air_opt_loop_disp_blk(dk, vec![ms[0], nth(4, nm), ms[2]], dterm);
    let f1 = xa_air_opt_loop_assemble(fn_, fx, lp, rm, vec![dblk], dk[0]);
    let bs = xa_air_fn_blocks(f1);
    cons(
        xa_air_opt_rebuild_fn(f1, xa_air_opt_apply_subst_blks(bs, 0, bs.len(), nth(3, nm), None)),
        vec![lp[5]]
    )
}

/// Entry values Q0 of the candidate inits.
pub fn xa_air_opt_loop_q0s(inits: Val, acc: Val) -> Val {
    if inits.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_loop_q0s(tail(inits), cons(nth(0, head(inits)), acc))
    }
}

/// Set of candidate destination names.
pub fn xa_air_opt_loop_cand_set(cands: Val, m: Val) -> Val {
    if cands.is_none() {
        m
    } else {
        xa_air_opt_loop_cand_set(tail(cands), map_put(m, nth(0, head(cands)), true))
    }
}

/// Drops the candidate instructions from every loop block into the replacement map (keeping prior replacements).
pub fn xa_air_opt_loop_drop_blks(bids: Val, blocks: Val, dead: Val, rm: Val) -> Val {
    if bids.is_none() {
        rm
    } else {
        let blk = (if rm.contains_key(head(bids)) { rm.get(head(bids)) } else { al_vec_ref(blocks, head(bids)) });
        let insts = xa_air_blk_insts(blk);
        xa_air_opt_loop_drop_blks(tail(bids), blocks, dead, map_put(rm, head(bids), xa_air_opt_loop_with(blk, xa_air_list_to_vec(xa_air_opt_loop_drop(insts, 0, insts.len(), dead, None)), xa_air_blk_term(blk))))
    }
}

/// True when no loop block is `cold` (tiny hot loops only).
pub fn xa_air_opt_loop_no_cold_p(bids: Val, blocks: Val) -> Val {
    if bids.is_none() {
        true
    } else if al_truthy(&(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(blocks, head(bids))), "cold"))) {
        None
    } else {
        xa_air_opt_loop_no_cold_p(tail(bids), blocks)
    }
}

/// Unroll factor of a canonical loop with induction record `iv`: 4, 2, or 0 when the loop is not a tiny pure loop.
pub fn xa_air_opt_loop_factor(lp: Val, iv: Val, fx: Val) -> Val {
    let blocks = fx[0];
    let bids = lp[2];
    let n = xa_air_opt_loop_ninsts(bids, blocks, 0);
    let sum_2 = xa_air_opt_licm_summary(
        bids,
        xa_air_opt_licm_bm_init(blocks, 0, blocks.len(), HashMap::new()),
        blocks,
        vec![None, None, None]
    );
    if ((xa_list_len(bids) > 4) ||
        (n > 16) ||
        al_truthy(&(nth(0, sum_2))) ||
        al_truthy(&(nth(1, sum_2))) ||
        al_truthy(&(nth(2, sum_2)))) {
        0
    } else if (!(al_truthy(&(xa_air_opt_loop_no_cold_p(bids, blocks))))) {
        0
    } else if (!(al_truthy(&(xa_air_opt_loop_closed_p(bids, lp[0], lp[1], blocks, fx[1]))))) {
        0
    } else if (n <= 10) {
        4
    } else {
        2
    }
}

/// Clones the loop `f` times: returns (copies . taken) with copies a list of #(blocks bmap vmap).
pub fn xa_air_opt_loop_copies(blks: Val, fx: Val, f: i64, taken: Val, acc: Val) -> Val {
    if (f <= 0) {
        cons(reverse(acc), taken)
    } else {
        let cl = xa_air_opt_loop_clone(blks, fx, "_lu", taken);
        xa_air_opt_loop_copies(blks, fx, al_wrap((f - 1)), cl[3], cons(cl, acc))
    }
}

/// Rewrites copy j of the unrolled body: its header ends in `br (l.lt X_j Lm) T_j H` for j = 0 and in a jump to T_j
/// otherwise, and its latch edge enters the header of the next copy (copy 0 after the last).
pub fn xa_air_opt_loop_unroll_copy(cl: Val, next_hn: Val, lp: Val, iv: Val, fx: Val, lm: Val, cu: Val) -> Val {
    let bmap = cl[1];
    let vmap = cl[2];
    let hn = bmap.get(lp[5]);
    let ln = bmap.get(xa_air_blk_name(al_vec_ref(fx[0], lp[3])));
    let hb = xa_air_opt_loop_find_named(cl[0], hn);
    let tref = nth(1, xa_air_term_args(xa_air_blk_term(hb)));
    let hb2 = if cu.is_none() {
        xa_air_opt_loop_with(hb, xa_air_blk_insts(hb), xa_air_opt_loop_jump(tref))
    } else {
        xa_air_opt_loop_unroll_head(hb, tref, lp, iv, vmap, lm, cu)
    };
    let b0 = xa_air_opt_loop_replace_named(cl[0], hn, hb2, None);
    let b1 = (if cu.is_none() { b0 } else { xa_air_opt_loop_move_tick(b0, hn, nth(1, tref)) });
    let lb = xa_air_opt_loop_find_named(b1, ln);
    xa_air_opt_loop_replace_named(b1, ln, xa_air_opt_loop_retarget(lb, map_put(HashMap::new(), hn, next_hn), None, None), None)
}

/// Attribute list without `loop-header` items.
pub fn xa_air_opt_loop_no_lh(attrs: Val, acc: Val) -> Val {
    if attrs.is_none() {
        reverse(acc)
    } else if (head(attrs).to_string() == "loop-header") {
        xa_air_opt_loop_no_lh(tail(attrs), acc)
    } else {
        xa_air_opt_loop_no_lh(tail(attrs), cons(head(attrs), acc))
    }
}

/// Moves the `loop-header` mark of copy 0 from its header `hn` to its guard's true block `tn`: the sandbox fuel tick then runs
/// once per iteration, and a failing guard reaches the original header (which ticks) without a second tick. A header
/// without the mark leaves `blks` unchanged.
pub fn xa_air_opt_loop_move_tick(blks: Val, hn: Val, tn: Val) -> Val {
    let hb = xa_air_opt_loop_find_named(blks, hn);
    let tb = xa_air_opt_loop_find_named(blks, tn);
    if (!(al_truthy(&(xa_air_opt_licm_tag_p(xa_air_blk_attrs(hb), "loop-header"))))) {
        blks
    } else {
        let h2 = xa_air_mk_blk(
            -1,
            xa_air_blk_name(hb),
            xa_air_blk_params(hb),
            xa_air_blk_insts(hb),
            xa_air_blk_term(hb),
            xa_air_opt_loop_no_lh(xa_air_blk_attrs(hb), None)
        );
        let t2 = xa_air_mk_blk(
            -1,
            tn,
            xa_air_blk_params(tb),
            xa_air_blk_insts(tb),
            xa_air_blk_term(tb),
            cons("loop-header", xa_air_opt_loop_no_lh(xa_air_blk_attrs(tb), None))
        );
        xa_air_opt_loop_replace_named(xa_air_opt_loop_replace_named(blks, hn, h2, None), tn, t2, None)
    }
}

/// Header of copy 0: appends `(= (cu b1) (l.lt X_0 Lm))` and branches to T_0 or to the original header.
pub fn xa_air_opt_loop_unroll_head(hb: Val, tref: Val, lp: Val, iv: Val, vmap: Val, lm: Val, cu: Val) -> Val {
    let x = iv[3];
    let x0 = (if vmap.contains_key(nth(1, x)) { vmap.get(nth(1, x)) } else { x });
    let ci = xa_air_mk_inst(vec![vec![cu, "b1"]], "l.lt", vec![x0, lm], None, None, None);
    let insts = xa_air_blk_insts(hb);
    xa_air_opt_loop_with(hb, xa_air_opt_licm_vec_append(insts, 0, insts.len(), vec![ci], None), xa_air_mk_term(
        "br",
        vec![
            vec![sym("var"), cu],
            tref,
            vec![sym("blk-ref"), lp[5], xa_air_opt_loop_param_vars(xa_air_blk_params(hb), None)]
        ],
        None,
        None
    ))
}

/// Rewrites every copy (j = 0..f-1, `hs` the headers from copy j on, `h0` the header of copy 0) and concatenates
/// their blocks.
pub fn xa_air_opt_loop_unroll_all(cls: Val, hs: Val, h0: Val, lp: Val, iv: Val, fx: Val, lm: Val, cu: Val, j: i64, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else {
        let next = (if tail(hs).is_none() { h0 } else { nth(1, hs) });
        xa_air_opt_loop_unroll_all(tail(cls), tail(hs), h0, lp, iv, fx, lm, cu, al_wrap((j + 1)), append(
            acc,
            xa_air_opt_loop_unroll_copy(head(cls), next, lp, iv, fx, lm, (if (j == 0) { cu } else { None }))
        ))
    }
}

/// Copy header names of the clone list.
pub fn xa_air_opt_loop_copy_hns(cls: Val, hn: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_loop_copy_hns(tail(cls), hn, cons(head(cls)[1].get(hn), acc))
    }
}

/// Unrolling of one tiny canonical loop: returns (new-fn . header-names) or nil.
pub fn xa_air_opt_loop_unroll(fn_: Val, fx: Val, lp: Val, iv: Val) -> Val {
    let f = xa_air_opt_loop_factor(lp, iv, fx);
    let k = al_wrap((al_wrap((f - 1)) * iv[5]));
    if ((f == 0) || (k >= 1048576)) {
        None
    } else {
        let dk = xa_air_opt_loop_disp(lp, fx, HashMap::new());
        let ml = xa_air_opt_loop_mat(iv[4], lp, fx, dk[2], xa_air_opt_loop_ms(dk[3]), 0);
        if ml.is_none() {
            None
        } else {
            let lm = xa_air_opt_loop_emit(tail(ml), "lv_lm", "i64", "l.sub", vec![head(ml), vec![sym("imm-i"), k]], fx);
            let ok = xa_air_opt_loop_emit(tail(lm), "lv_uk", "b1", "l.lt", vec![head(lm), head(ml)], fx);
            xa_air_opt_loop_unroll_apply(fn_, fx, lp, iv, f, dk, head(lm), ok)
        }
    }
}

/// Rewriting half of xa-air-opt-loop-unroll: builds the copies, chains them, and dispatches on the wrap test.
pub fn xa_air_opt_loop_unroll_apply(fn_: Val, fx: Val, lp: Val, iv: Val, f: Val, dk: Val, lm: Val, ok: Val) -> Val {
    let blocks = fx[0];
    let ms = tail(ok);
    let cp = xa_air_opt_loop_copies(xa_air_opt_loop_cur_blks(lp[2], HashMap::new(), blocks, None), fx, f, ms[1], None);
    let cu = xa_air_opt_licm_fresh("lv_cu", "_", 0, fx[2], tail(cp));
    let hns = xa_air_opt_loop_copy_hns(head(cp), lp[5], None);
    let cblks = xa_air_opt_loop_unroll_all(head(cp), hns, head(hns), lp, iv, fx, lm, cu, 0, None);
    let dps = xa_air_opt_loop_param_vars(dk[1], None);
    let dterm = xa_air_mk_term(
        "br",
        vec![head(ok), vec![sym("blk-ref"), head(hns), dps], vec![sym("blk-ref"), lp[5], dps]],
        None,
        None
    );
    let dblk = xa_air_opt_loop_disp_blk(dk, ms, dterm);
    cons(
        xa_air_opt_loop_assemble(fn_, fx, lp, HashMap::new(), cons(dblk, cblks), dk[0]),
        cons(lp[5], hns)
    )
}

/// True when operand `a` (a variable, edge reference or switch arm, recursively) only reads values that dominate
/// position `i` of reachable block `b` (block parameters sit at position -1) and every edge matches its target's arity.
pub fn xa_air_opt_loop_dom_ops_p(ops: Val, b: Val, i: i64, fx: Val) -> Val {
    if ops.is_none() {
        true
    } else {
        let a = head(ops);
        if al_truthy(&(xa_air_opt_loop_ref_p(a))) {
            if al_truthy(&(xa_air_opt_loop_arity_p(a, fx))) {
                xa_air_opt_loop_dom_ops_p(append(nth(2, a), tail(ops)), b, i, fx)
            } else {
                None
            }
        } else if (pairp(a) && al_eq(head(a), sym("sw-arm"))) {
            xa_air_opt_loop_dom_ops_p(cons(nth(2, a), tail(ops)), b, i, fx)
        } else if (!al_truthy(&(xa_air_opt_licm_var_p(a)))) {
            xa_air_opt_loop_dom_ops_p(tail(ops), b, i, fx)
        } else if al_truthy(&(xa_air_opt_loop_dom_use_p(fx[2].get(nth(1, a)), b, i, fx))) {
            xa_air_opt_loop_dom_ops_p(tail(ops), b, i, fx)
        } else {
            None
        }
    }
}

/// True when block reference `r` names an existing block and passes one argument of the right type per parameter.
pub fn xa_air_opt_loop_arity_p(r: Val, fx: Val) -> Val {
    let t0 = fx[1].get(nth(1, r));
    if numberp(t0) {
        if (xa_list_len(nth(2, r)) == xa_list_len(xa_air_blk_params(al_vec_ref(fx[0], t0)))) {
            xa_air_opt_loop_arg_types_p(nth(2, r), xa_air_blk_params(al_vec_ref(fx[0], t0)), fx)
        } else {
            None
        }
    } else {
        None
    }
}

/// True when every variable edge argument has its target parameter's type (immediates are not checked).
pub fn xa_air_opt_loop_arg_types_p(args: Val, ps: Val, fx: Val) -> Val {
    if (args.is_none() || ps.is_none()) {
        true
    } else if (al_truthy(&(xa_air_opt_licm_var_p(head(args)))) &&
        (!(xa_air_opt_licm_type_of(nth(1, head(args)), fx[2]) == nth(1, head(ps))))) {
        None
    } else {
        xa_air_opt_loop_arg_types_p(tail(args), tail(ps), fx)
    }
}

/// True when the value-table entry `e` of a used value defines it before position `i` of block `b` or in a dominator.
pub fn xa_air_opt_loop_dom_use_p(e: Val, b: Val, i: i64, fx: Val) -> Val {
    if pairp(e) {
        if numberp(nth(3, e)) {
            if numberp(nth(4, e)) {
                (if (nth(3, e) == b) { (nth(4, e) < i) } else { xa_air_v_dom_p(nth(3, e), b, fx[5]) })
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

/// True when every instruction and the terminator of reachable block `b` read only dominating values.
pub fn xa_air_opt_loop_dom_insts_p(insts: Val, i: i64, n: i64, b: Val, fx: Val) -> Val {
    if (i >= n) {
        true
    } else {
        if al_truthy(&(xa_air_opt_loop_dom_ops_p(xa_air_inst_args(al_vec_ref(insts, i)), b, i, fx))) {
            xa_air_opt_loop_dom_insts_p(insts, al_wrap((i + 1)), n, b, fx)
        } else {
            None
        }
    }
}

/// SSA safety net over the reachable blocks `rpo` of a rewritten function: every use is dominated by its definition.
pub fn xa_air_opt_loop_ssa_ok_p(rpo: Val, fx: Val) -> Val {
    if rpo.is_none() {
        true
    } else {
        let blk = al_vec_ref(fx[0], head(rpo));
        let insts = xa_air_blk_insts(blk);
        let n = insts.len();
        let term = xa_air_blk_term(blk);
        if al_truthy(&(xa_air_opt_loop_dom_insts_p(insts, 0, n, head(rpo), fx))) {
            if al_truthy(&(xa_air_opt_loop_dom_ops_p((if term.is_none() { None } else { xa_air_term_args(term) }), head(rpo), n, fx))) {
                xa_air_opt_loop_ssa_ok_p(tail(rpo), fx)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// True when a rewritten function keeps SSA dominance on its reachable blocks (checked before it is accepted).
pub fn xa_air_opt_loop_fn_ok_p(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let blkidx = xa_air_fn_blkidx(fn_);
    let pri = xa_air_opt_blks_pri(blocks, blkidx);
    let fx = vec![blocks, blkidx, xa_air_fn_valtbl(fn_), nth(0, pri), nth(1, pri), nth(2, pri), None, None];
    xa_air_opt_loop_ssa_ok_p(nth(1, pri), fx)
}

/// Applies transformation `kind` ('bce, 'lsr or 'unroll) to a canonical loop: (new-fn . header-names) or nil.
pub fn xa_air_opt_loop_apply(kind: Val, fn_: Val, fx: Val, lp: Val, iv: Val) -> Val {
    if al_eq(kind, sym("bce")) {
        xa_air_opt_loop_bce(fn_, fx, lp, iv)
    } else if al_eq(kind, sym("lsr")) {
        xa_air_opt_loop_lsr(fn_, fx, lp, iv)
    } else {
        xa_air_opt_loop_unroll(fn_, fx, lp, iv)
    }
}

/// Marks `kind` done for every header name.
pub fn xa_air_opt_loop_mark(kind: Val, names: Val, done: Val) -> Val {
    if names.is_none() {
        done
    } else {
        xa_air_opt_loop_mark(kind, tail(names), map_put(done, concat(kind.to_string(), concat(":", head(names))), true))
    }
}

/// Gives an entry-block loop header a fresh empty preheader so the header has a unique outside predecessor.
pub fn xa_air_opt_loop_canon_entry(fn_: Val, fx: Val) -> Val {
    let blks = xa_air_opt_licm_vec_to_list(fx[0], al_wrap((fx[0].len() - 1)), None);
    xa_air_opt_rebuild_fn(fn_, xa_air_list_to_vec(xa_air_opt_licm_entry_pre(blks, None, fx[1], fx[2])))
}

/// Tries `kind` on the headers `hdrs` (inner loops first): returns (fn done real-p), or nil when no header is left.
pub fn xa_air_opt_loop_try(kind: Val, hdrs: Val, fn_: Val, fx: Val, done: Val) -> Val {
    if hdrs.is_none() {
        None
    } else {
        let h = head(hdrs);
        let hn = xa_air_blk_name(al_vec_ref(fx[0], h));
        let key = concat(kind.to_string(), concat(":", hn));
        let lp = (if done.contains_key(key) { None } else { xa_air_opt_loop_rec(h, fx) });
        let iv = (if lp.is_none() { None } else { xa_air_opt_loop_iv(lp, fx) });
        if done.contains_key(key) {
            xa_air_opt_loop_try(kind, tail(hdrs), fn_, fx, done)
        } else if iv.is_none() {
            xa_air_opt_loop_try(kind, tail(hdrs), fn_, fx, map_put(done, key, true))
        } else if al_eq(lp[4], sym("entry")) {
            vec![xa_air_opt_loop_canon_entry(fn_, fx), done, None]
        } else {
            let r = xa_air_opt_loop_apply(kind, fn_, fx, lp, iv);
            if (r.is_none() || (!al_truthy(&(xa_air_opt_loop_fn_ok_p(head(r)))))) {
                xa_air_opt_loop_try(kind, tail(hdrs), fn_, fx, map_put(done, key, true))
            } else {
                vec![head(r), xa_air_opt_loop_mark(kind, tail(r), map_put(done, key, true)), true]
            }
        }
    }
}

/// Runs `kind` until no loop is left, the budget is spent or the function has grown past 600 blocks: (fn done count).
pub fn xa_air_opt_loop_phase(kind: Val, fn_: Val, done: Val, cnt: i64, left: i64) -> Val {
    let fx = if ((left <= 0) || (xa_air_fn_blocks(fn_).len() > 600)) {
        None
    } else {
        xa_air_opt_loop_fcx(fn_)
    };
    if fx.is_none() {
        vec![fn_, done, cnt]
    } else {
        let r = xa_air_opt_loop_try(kind, xa_air_opt_licm_headers(fx[4], fx[6], None), fn_, fx, done);
        if r.is_none() {
            vec![fn_, done, cnt]
        } else {
            xa_air_opt_loop_phase(kind, nth(0, r), nth(1, r), (if al_truthy(&(nth(2, r))) { al_wrap((cnt + 1)) } else { cnt }), al_wrap((left - 1)))
        }
    }
}

/// Runs nested fact propagation, BCE, 128-bit SIMD vectorization (skipped on targets without 128-bit SIMD such as
/// wasm32, marked `no-loop-vec`), strength-reduction and unrolling phases: returns (fn count).
pub fn xa_air_opt_loop_phases(fn_: Val) -> Val {
    let f0 = xa_air_opt_loop_prop_facts(fn_);
    let p1 = xa_air_opt_loop_phase(sym("bce"), f0, HashMap::new(), 0, 6);
    let f1 = (if (nth(2, p1) > 0) { xa_air_opt_l_fn_core(nth(0, p1)) } else { nth(0, p1) });
    let no_vec = xa_air_opt_licm_tag_p(xa_air_fn_attrs(f1), "no-loop-vec");
    let pv = if al_truthy(&(no_vec)) {
        vec![f1, nth(1, p1), nth(2, p1)]
    } else {
        xa_air_opt_loop_vec_phase(f1, nth(1, p1), nth(2, p1), 4)
    };
    let f2 = (if (nth(2, pv) > nth(2, p1)) { xa_air_opt_l_fn_core(nth(0, pv)) } else { nth(0, pv) });
    let p2 = xa_air_opt_loop_phase(sym("lsr"), f2, nth(1, pv), nth(2, pv), 6);
    let p3 = xa_air_opt_loop_phase(sym("unroll"), nth(0, p2), nth(1, p2), nth(2, p2), 6);
    vec![nth(0, p3), nth(2, p3)]
}

/// Public AIR-L loop pass: loop BCE versioning, IV strength reduction and selective unrolling on `loop-opt`
/// functions, followed by the AIR-L core cleanup and LICM. Returns the input function unchanged when nothing applies.
pub fn xa_air_opt_loop_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = (if vecp(blocks) { blocks.len() } else { 0 });
    let blkidx = xa_air_fn_blkidx(fn_);
    if ((nb <= 1) || (nb > 400) || blkidx.is_none()) {
        fn_
    } else if (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) {
        fn_
    } else if (!(al_truthy(&(xa_air_opt_licm_has_retreat_p(blocks, 0, nb, blkidx))))) {
        fn_
    } else if al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb))) {
        fn_
    } else if al_truthy(&(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, nb, None), blocks))) {
        fn_
    } else {
        let r = xa_air_opt_loop_phases(fn_);
        if (nth(1, r) == 0) {
            fn_
        } else {
            xa_air_opt_licm_fn(xa_air_opt_l_fn_core(nth(0, r)))
        }
    }
}

/// Applies xa-air-opt-loop-fn to every function of an AIR-L module record.
pub fn xa_air_opt_loop_mod(lmod: Val) -> Val {
    xa_air_mk_mod(
        xa_air_mod_name(lmod),
        xa_air_mod_data(lmod),
        xa_air_opt_loop_fns(xa_air_mod_funcs(lmod), None),
        xa_air_mod_attrs(lmod)
    )
}

/// Tail-recursive function-list loop backing xa-air-opt-loop-mod.
pub fn xa_air_opt_loop_fns(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_loop_fns(tail(fns), cons(xa_air_opt_loop_fn(head(fns)), acc))
    }
}

/// Loop BCE fixtures: a tagged-IV vector loop (versioned), a loop-varying vector (kept), a long exit continuation
/// reading header values (exit repair), and a shared exit path (cloned with the header's dominator subtree).
pub fn xa_air_opt_loop_st_bce_src() -> Val {
    concat("  (func lp_bce ((v val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc val (fix))) -> (val)\n", "    (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((v val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc val (fix)))\n", "      (jump (hdr i acc)))\n", "    (block hdr ((bi val (fix)) (ba val (fix))) (attrs loop-header)\n", "      (= (x i64) (l.val.bits bi))\n", "      (= (lim i64) (l.val.bits n))\n", "      (= (c b1) (l.lt x lim))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (x8 i64) (l.add x (i 8)))\n", "      (= (nx val) (l.fix.word x8) (attr tag0 t))\n", "      (= (ix i64) (l.sar x (i 3)))\n", "      (= (ln i64) (l.load (type i64) v (i 3)))\n", "      (= (ok b1) (l.ult ix ln))\n", "      (br ok rd oob))\n", "    (block rd ()\n", "      (= (w i64) (l.loadx (type i64) v ix (i 8) (i 11)))\n", "      (= (ws i64) (l.shl w (i 3)))\n", "      (= (ab i64) (l.val.bits ba))\n", "      (= (s i64) (l.add ab ws))\n", "      (= (na val) (l.fix.word s) (attr tag0 t))\n", "      (jump (hdr nx na)))\n", "    (block oob () (attrs cold)\n", "      (trap (sym bounds)))\n", "    (block done ()\n", "      (ret ba)))\n", "  (func lp_var ((v val ((kind i64-vec))) (w val ((kind i64-vec))) (n i64)) -> (i64)\n", "    (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((v val ((kind i64-vec))) (w val ((kind i64-vec))) (n i64))\n", "      (jump (hdr (i 0) (i 0) v)))\n", "    (block hdr ((i i64) (acc i64) (cv val ((kind i64-vec)))) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (ln i64) (l.load (type i64) cv (i 3)))\n", "      (= (ok b1) (l.ult i ln))\n", "      (br ok rd oob))\n", "    (block rd ()\n", "      (= (e i64) (l.loadx (type i64) cv i (i 8) (i 11)))\n", "      (= (a2 i64) (l.add acc e))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2 w)))\n", "    (block oob () (attrs cold)\n", "      (trap (sym bounds)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func lp_exit ((v val ((kind i64-vec))) (n i64)) -> (i64)\n", "    (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((v val ((kind i64-vec))) (n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (ln i64) (l.load (type i64) v (i 3)))\n", "      (= (ok b1) (l.ult i ln))\n", "      (br ok rd oob))\n", "    (block rd ()\n", "      (= (e i64) (l.loadx (type i64) v i (i 8) (i 11)))\n", "      (= (a2 i64) (l.add acc e))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2)))\n", "    (block oob () (attrs cold)\n", "      (trap (sym bounds)))\n", "    (block done ()\n", "      (= (r i64) (l.add acc i))\n", "      (jump (lc0 r)))\n", xa_air_opt_loop_st_chain(0, 44, ""), "    (block fin ((r2 i64))\n", "      (ret r2)))\n", "  (func lp_pass ((v val ((kind i64-vec))) (n i64)) -> (i64)\n", "    (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((v val ((kind i64-vec))) (n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (ln i64) (l.load (type i64) v (i 3)))\n", "      (= (ok b1) (l.ult i ln))\n", "      (br ok rd oob))\n", "    (block rd ()\n", "      (= (e i64) (l.loadx (type i64) v i (i 8) (i 11)))\n", "      (= (z b1) (l.eq e (i 0)))\n", "      (br z pass cont))\n", "    (block pass ()\n", "      (jump done))\n", "    (block cont ()\n", "      (= (a2 i64) (l.add acc e))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2)))\n", "    (block oob () (attrs cold)\n", "      (trap (sym bounds)))\n", "    (block done ()\n", "      (ret acc)))\n")
}

/// A chain of `n` pass-through blocks `lc<k>` forwarding one `i64` to `fin`, so the exit continuation of `lp_exit` is
/// too large to clone and the exit-parameter repair runs instead.
pub fn xa_air_opt_loop_st_chain(k: i64, n: i64, acc: Val) -> Val {
    if (k >= n) {
        acc
    } else {
        let nxt = (if (al_wrap((k + 1)) == n) { "fin" } else { concat("lc", number_to_string(al_wrap((k + 1)))) });
        xa_air_opt_loop_st_chain(al_wrap((k + 1)), n, concat(acc, concat("    (block lc", concat(number_to_string(k), concat(" ((x", concat(number_to_string(k), concat(" i64))\n      (jump (", concat(nxt, concat(" x", concat(number_to_string(k), ")))\n"))))))))))
    }
}

/// Strength-reduction and unrolling fixtures: `i * 24` beside a store (reduced, not unrolled), the variant `i * i`
/// beside a store (kept), a tiny pure loop (unrolled 4x), and a zero-step loop (untouched).
pub fn xa_air_opt_loop_st_sr_src() -> Val {
    concat("  (func lp_lsr ((p ptr) (n i64)) -> (i64)\n", "    (attrs (effects read write trap div noreturn) loop-opt)\n", "    (block entry ((p ptr) (n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (tm i64) (l.mul i (i 24)))\n", "      (= (a2 i64) (l.add acc tm))\n", "      (l.store (type i64) p (i 0) a2)\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func lp_sqr ((p ptr) (n i64)) -> (i64)\n", "    (attrs (effects read write trap div noreturn) loop-opt)\n", "    (block entry ((p ptr) (n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (tm i64) (l.mul i i))\n", "      (= (a2 i64) (l.add acc tm))\n", "      (l.store (type i64) p (i 0) a2)\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func lp_unroll ((n i64)) -> (i64)\n", "    (attrs (effects div) loop-opt)\n", "    (block entry ((n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (sq i64) (l.mul i i))\n", "      (= (a2 i64) (l.add acc sq))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func lp_step0 ((n i64)) -> (i64)\n", "    (attrs (effects div) loop-opt)\n", "    (block entry ((n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (sq i64) (l.mul i i))\n", "      (= (a2 i64) (l.add acc sq))\n", "      (= (i2 i64) (l.add i (i 0)))\n", "      (jump (hdr i2 a2)))\n", "    (block done ()\n", "      (ret acc)))\n")
}

/// Number of instructions with opcode `op` in insts[i..n).
pub fn xa_air_opt_loop_st_nop_insts(insts: Val, i: i64, n: i64, op: Val, acc: i64) -> Val {
    if (i >= n) {
        acc
    } else if (xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i))) == op) {
        xa_air_opt_loop_st_nop_insts(insts, al_wrap((i + 1)), n, op, al_wrap((acc + 1)))
    } else {
        xa_air_opt_loop_st_nop_insts(insts, al_wrap((i + 1)), n, op, acc)
    }
}

/// Number of instructions with opcode `op` (a string) or blocks with attribute `op` (a symbol) in blocks b..nb-1.
pub fn xa_air_opt_loop_st_count(blocks: Val, b: i64, nb: i64, op: Val, acc: i64) -> Val {
    if (b >= nb) {
        acc
    } else {
        xa_air_opt_loop_st_count(blocks, al_wrap((b + 1)), nb, op, xa_air_opt_loop_st_blk_count(al_vec_ref(blocks, b), op, acc))
    }
}

/// Adds one block's share of xa-air-opt-loop-st-count to a count.
pub fn xa_air_opt_loop_st_blk_count(blk: Val, op: Val, acc: i64) -> Val {
    if stringp(op) {
        xa_air_opt_loop_st_nop_insts(xa_air_blk_insts(blk), 0, xa_air_blk_insts(blk).len(), op, acc)
    } else if al_truthy(&(xa_air_opt_licm_tag_p(xa_air_blk_attrs(blk), op.to_string()))) {
        al_wrap((acc + 1))
    } else {
        acc
    }
}

/// Count of `op` (see xa-air-opt-loop-st-count) in function `fname` of module `m`, or -1 when it is missing.
pub fn xa_air_opt_loop_st_n(m: Val, fname: Val, op: Val) -> Val {
    let fn_ = xa_air_opt_licm_st_find_fn(m, fname);
    if fn_.is_none() {
        -1
    } else {
        xa_air_opt_loop_st_count(xa_air_fn_blocks(fn_), 0, xa_air_fn_blocks(fn_).len(), op, 0)
    }
}

/// P9 loop-v2 fixtures: nested loop `kind`+`len-of` propagation, affine reverse scan `n-1-i`, and direct `f64-vec` sub map.
pub fn xa_air_opt_loop_st_v2_src() -> Val {
    concat("  (func lp_nested ((v val ((kind i64-vec))) (rows i64) (cols i64)) -> (i64)\n", "    (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((v val ((kind i64-vec))) (rows i64) (cols i64))\n", "      (= (ln0 i64) (l.load (type i64) v (i 3)) (facts (len-of v)))\n", "      (jump (ohdr (i 0) (i 0) v ln0)))\n", "    (block ohdr ((r i64) (acc i64) (ov val) (oln i64)) (attrs loop-header)\n", "      (= (oc b1) (l.lt r rows))\n", "      (br oc op_in odone))\n", "    (block op_in ()\n", "      (= (base i64) (l.mul r cols))\n", "      (jump (ihdr (i 0) acc ov oln)))\n", "    (block ihdr ((c i64) (iacc i64) (iv val) (iln i64)) (attrs loop-header)\n", "      (= (ic b1) (l.lt c cols))\n", "      (br ic ibody idon))\n", "    (block ibody ()\n", "      (= (idx i64) (l.add base c))\n", "      (= (ok b1) (l.ult idx iln))\n", "      (br ok ird ioob))\n", "    (block ird ()\n", "      (= (e i64) (l.loadx (type i64) iv idx (i 8) (i 11)))\n", "      (= (ia2 i64) (l.add iacc e))\n", "      (= (c2 i64) (l.add c (i 1)))\n", "      (jump (ihdr c2 ia2 iv iln)))\n", "    (block ioob () (attrs cold)\n", "      (trap (sym bounds)))\n", "    (block idon ()\n", "      (= (r2 i64) (l.add r (i 1)))\n", "      (jump (ohdr r2 iacc ov oln)))\n", "    (block odone ()\n", "      (ret acc)))\n", "  (func lp_rev ((v val ((kind i64-vec))) (n i64)) -> (i64)\n", "    (attrs (effects read trap div noreturn) loop-opt)\n", "    (block entry ((v val ((kind i64-vec))) (n i64))\n", "      (= (nm1 i64) (l.sub n (i 1)))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (ri i64) (l.sub nm1 i))\n", "      (= (ln i64) (l.load (type i64) v (i 3)))\n", "      (= (ok b1) (l.ult ri ln))\n", "      (br ok rd oob))\n", "    (block rd ()\n", "      (= (e i64) (l.loadx (type i64) v ri (i 8) (i 11)))\n", "      (= (a2 i64) (l.add acc e))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2)))\n", "    (block oob () (attrs cold)\n", "      (trap (sym bounds)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func lp_fsub ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write trap div noreturn) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n", "      (jump (hdr (i 0))))\n", "    (block hdr ((i i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (xa f64) (l.loadx (type f64) a i (i 8) (i 11)))\n", "      (= (xb f64) (l.loadx (type f64) b i (i 8) (i 11)))\n", "      (= (df f64) (l.fsub xa xb))\n", "      (l.storex (type f64) d i (i 8) (i 11) df)\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2)))\n", "    (block done ()\n", "      (ret d)))\n")
}

/// Parses the fixtures, runs the loop pass and verifies both modules: returns (m0 m verify-in verify-out), or the
/// parse error message.
pub fn xa_air_opt_loop_st_mod() -> Val {
    let src = concat("(air-module loop_st (attrs privileged)\n", concat(xa_air_opt_loop_st_bce_src(), concat(xa_air_opt_loop_st_sr_src(), concat(xa_air_opt_loop_st_v2_src(), ")\n"))));
    let pr = xa_air_parse_str(src);
    if al_truthy(&(xa_air_err_p(pr))) {
        tail(pr)
    } else {
        let m = xa_air_opt_loop_mod(tail(pr));
        let v0 = xa_air_verify_mod_opts(tail(pr), true);
        let v1 = xa_air_verify_mod_opts(m, true);
        vec![tail(pr), m, (!head(v0).is_none()), (!head(v1).is_none())]
    }
}

/// The `lp_bce` fixture without its `loop-opt` attribute is returned unchanged.
pub fn xa_air_opt_loop_st_noattr(m0: Val) -> Val {
    let fn_ = xa_air_opt_licm_st_find_fn(m0, "lp_bce");
    let bare = if fn_.is_none() {
        None
    } else {
        xa_air_mk_fn(
            xa_air_fn_name(fn_),
            xa_air_fn_params(fn_),
            xa_air_fn_rets(fn_),
            xa_air_fn_effects(fn_),
            xa_air_fn_caps(fn_),
            xa_air_fn_blocks(fn_),
            xa_air_fn_valtbl(fn_),
            xa_air_fn_valord(fn_),
            xa_air_fn_blkidx(fn_),
            None
        )
    };
    ((!bare.is_none()) && al_eq(xa_air_opt_loop_fn(bare), bare))
}

/// True when adding `extra-attr` to fixture `fname` prevents `xa-air-opt-loop-fn` from emitting `op`.
pub fn xa_air_opt_loop_st_attr_novec(m0: Val, fname: Val, extra_attr: Val, op: Val) -> Val {
    let fn_ = xa_air_opt_licm_st_find_fn(m0, fname);
    let fn1 = if fn_.is_none() {
        None
    } else {
        xa_air_mk_fn(
            xa_air_fn_name(fn_),
            xa_air_fn_params(fn_),
            xa_air_fn_rets(fn_),
            xa_air_fn_effects(fn_),
            xa_air_fn_caps(fn_),
            xa_air_fn_blocks(fn_),
            xa_air_fn_valtbl(fn_),
            xa_air_fn_valord(fn_),
            xa_air_fn_blkidx(fn_),
            cons(extra_attr, xa_air_fn_attrs(fn_))
        )
    };
    let out = (if fn1.is_none() { None } else { xa_air_opt_loop_fn(fn1) });
    (
        (!out.is_none()) &&
        (xa_air_opt_loop_st_count(xa_air_fn_blocks(out), 0, xa_air_fn_blocks(out).len(), op, 0) == 0)
    )
}

/// Runs the loop-pass self-test: versioned, reduced and unrolled fixtures change as expected, the negative ones stay,
/// and the transformed module passes the privileged AIR verifier. Returns nil on success or the failing check names.
pub fn xa_air_opt_loop_selftest() -> Val {
    let r = xa_air_opt_loop_st_mod();
    if (!pairp(r)) {
        vec![concat("loop-parse: ", r.to_string())]
    } else {
        let m0 = nth(0, r);
        let m = nth(1, r);
        xa_air_opt_licm_st_fails(
            vec![
                xa_air_opt_licm_st_check(nth(2, r), "loop-fixture-verify"),
                xa_air_opt_licm_st_check(nth(3, r), "loop-out-verify"),
                xa_air_opt_licm_st_check((xa_air_opt_loop_st_n(m, "lp_bce", "l.ult") == 1), "loop-bce-check-gone"),
                xa_air_opt_licm_st_check(
                    (xa_air_opt_loop_st_n(m, "lp_bce", sym("loop-header")) == 3),
                    "loop-bce-versioned-unrolled"
                ),
                xa_air_opt_licm_st_check((xa_air_opt_loop_st_n(m, "lp_bce", "v.add") == 1), "loop-bce-vec-add"),
                xa_air_opt_licm_st_check(
                    (xa_air_opt_loop_st_n(m, "lp_var", sym("loop-header")) == 1),
                    "loop-bce-variant-vec"
                ),
                xa_air_opt_licm_st_check((xa_air_opt_loop_st_n(m, "lp_exit", "l.ult") == 1), "loop-bce-exit-repair"),
                xa_air_opt_licm_st_check(
                    (xa_air_opt_loop_st_n(m, "lp_exit", sym("loop-header")) == 3),
                    "loop-bce-exit-versioned"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_opt_loop_st_n(m, "lp_exit", "v.add") == 1),
                    "loop-bce-exit-vec-add"
                ),
                xa_air_opt_licm_st_check(xa_air_opt_loop_st_noattr(m0), "loop-no-attr"),
                xa_air_opt_licm_st_check(
                    (xa_air_opt_loop_st_n(m, "lp_pass", sym("loop-header")) == 2),
                    "loop-bce-shared-exit-cloned"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_opt_loop_st_n(m, "lp_pass", "l.ult") == 1),
                    "loop-bce-shared-exit-check-gone"
                ),
                xa_air_opt_licm_st_check((xa_air_opt_loop_st_n(m, "lp_lsr", "l.mul") == 1), "loop-lsr-mul-reduced"),
                xa_air_opt_licm_st_check(
                    (xa_air_opt_loop_st_n(m, "lp_lsr", sym("loop-header")) == 1),
                    "loop-lsr-no-unroll"
                ),
                xa_air_opt_licm_st_check((xa_air_opt_loop_st_n(m, "lp_sqr", "l.mul") == 1), "loop-lsr-variant-kept"),
                xa_air_opt_licm_st_check(
                    (xa_air_opt_loop_st_n(m, "lp_unroll", sym("loop-header")) == 5),
                    "loop-unroll-4x"
                ),
                xa_air_opt_licm_st_check((xa_air_opt_loop_st_n(m, "lp_unroll", "l.mul") == 5), "loop-unroll-body"),
                xa_air_opt_licm_st_check(
                    al_eq(xa_air_opt_licm_st_find_fn(m, "lp_step0"), xa_air_opt_licm_st_find_fn(m0, "lp_step0")),
                    "loop-step0-untouched"
                ),
                xa_air_opt_licm_st_check(
                    (xa_air_opt_loop_st_n(m, "lp_nested", "l.ult") == 1),
                    "loop-nested-len-prop-bce"
                ),
                xa_air_opt_licm_st_check((xa_air_opt_loop_st_n(m, "lp_rev", "l.ult") == 1), "loop-affine-rev-bce"),
                xa_air_opt_licm_st_check((xa_air_opt_loop_st_n(m, "lp_fsub", "v.sub") == 1), "loop-vec-fsub"),
                xa_air_opt_licm_st_check(
                    xa_air_opt_loop_st_attr_novec(m0, "lp_bce", "no-loop-vec", "v.add"),
                    "loop-novec-red"
                ),
                xa_air_opt_licm_st_check(
                    xa_air_opt_loop_st_attr_novec(m0, "lp_fsub", "no-loop-vec", "v.sub"),
                    "loop-novec-map"
                ),
                xa_air_opt_licm_st_check(
                    xa_air_opt_loop_st_attr_novec(m0, "lp_fsub", "acr-preempt", "v.sub"),
                    "loop-acr-nomap"
                )
            ],
            None
        )
    }
}

