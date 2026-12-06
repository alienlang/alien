// [Alien pure view (rust) | 91 fns, 0 structs | 0 effectful]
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

/// Normalizes an AIR opcode (string or symbol) to its string spelling.
pub fn xa_air_opt_licm_opstr(op: Val) -> Val {
    if stringp(op) {
        op
    } else {
        op.to_string()
    }
}

/// Linear string membership over a short constant list.
pub fn xa_air_opt_licm_str_in_p(s: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (s == head(xs)) {
        true
    } else {
        xa_air_opt_licm_str_in_p(s, tail(xs))
    }
}

/// Total, effect-free, non-trapping opcodes whose speculative execution in a preheader is always safe.
pub fn xa_air_opt_licm_pure_ops() -> Val {
    vec![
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
}

/// True when an AIR fact list proves a packed typed vector kind (whose +8 length word is immutable forever).
pub fn xa_air_opt_licm_pvec_kind_p(facts: Val) -> Val {
    if facts.is_none() {
        None
    } else if (pairp(head(facts)) && (head(head(facts)) == "kind") && pairp(tail(head(facts)))) {
        let k = nth(1, head(facts));
        if ((k == "i64-vec") ||
            (k == "f64-vec") ||
            (k == "i32-vec") ||
            (k == "f32-vec") ||
            (k == "u8-vec")) {
            true
        } else {
            xa_air_opt_licm_pvec_kind_p(tail(facts))
        }
    } else {
        xa_air_opt_licm_pvec_kind_p(tail(facts))
    }
}

/// True when `l.tc.load` reads the immutable process-wide `sandbox` slot.
pub fn xa_air_opt_licm_sandbox_tc_p(op: Val, args: Val) -> Val {
    (
        (op == "l.tc.load") &&
        (
            pairp(args) &&
            (
                pairp(tail(args)) &&
                (al_eq(head(nth(1, args)), sym("imm-sym")) && ((nth(1, nth(1, args))).to_string() == "sandbox"))
            )
        )
    )
}

/// True when `l.load` reads offset 3 (+8 untagged length word) of a `val` with proven packed-vector kind.
pub fn xa_air_opt_licm_vec_len_args_p(args: Val, valtbl: Val) -> Val {
    if pairp(args) {
        if pairp(tail(args)) {
            if pairp(tail(tail(args))) {
                if al_eq(head(nth(0, args)), sym("imm-type")) {
                    if ((nth(1, nth(0, args))).to_string() == "i64") {
                        if al_truthy(&(xa_air_opt_licm_var_p(nth(1, args)))) {
                            if al_eq(head(nth(2, args)), sym("imm-i")) {
                                if (nth(1, nth(2, args)) == 3) {
                                    xa_air_opt_licm_pvec_kind_p(xa_air_opt_licm_facts_of(nth(1, nth(1, args)), valtbl))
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
    }
}

/// Classifies an opcode as 'pure, 'div (traps only on a zero divisor), 'load (may fault), 'tc-load or nil.
pub fn xa_air_opt_licm_op_class(op: Val) -> Val {
    if al_truthy(&(xa_air_opt_licm_str_in_p(op, xa_air_opt_licm_pure_ops()))) {
        sym("pure")
    } else if ((op == "l.sdiv") || (op == "l.udiv") || (op == "l.srem") || (op == "l.urem")) {
        sym("div")
    } else if ((op == "l.load") || (op == "l.load.imm")) {
        sym("load")
    } else if (op == "l.tc.load") {
        sym("tc-load")
    } else {
        None
    }
}

/// Free re-tags that cost no machine work; like constants they move only to feed another hoisted instruction.
pub fn xa_air_opt_licm_free_op_p(op: Val) -> Val {
    ((op == "h.const") || ((op == "l.val.bits") || (op == "l.fix.word")))
}

/// True when an operand is an SSA variable reference.
pub fn xa_air_opt_licm_var_p(opnd: Val) -> Val {
    (pairp(opnd) && al_eq(head(opnd), sym("var")))
}

/// True when an operand list holds no SSA variable reference (an all-immediate constant computation).
pub fn xa_air_opt_licm_no_vars_p(args: Val) -> Val {
    if args.is_none() {
        true
    } else if al_truthy(&(xa_air_opt_licm_var_p(head(args)))) {
        None
    } else {
        xa_air_opt_licm_no_vars_p(tail(args))
    }
}

/// Bit mask of an integer type narrower than 64 bits, 0 for `i64` (full width) and -1 for any other type.
pub fn xa_air_opt_licm_width_mask(dty: Val) -> Val {
    if (dty == "i8") {
        255
    } else if (dty == "i16") {
        65535
    } else if (dty == "i32") {
        4294967295
    } else if (dty == "i64") {
        0
    } else {
        -1
    }
}

/// True when the divisor operand of a `dty` division is an integer immediate that stays non-zero after truncation
/// to the `dty` width (so `(i 256)` divides an `i8` by zero and is rejected). Non-integer types, float immediates
/// and narrow-type immediates outside +-2^32 are conservatively rejected.
pub fn xa_air_opt_licm_nonzero_imm_p(opnd: Val, dty: Val) -> Val {
    let mask = xa_air_opt_licm_width_mask(dty);
    let n = if (pairp(opnd) && al_eq(head(opnd), sym("imm-i")) && pairp(tail(opnd))) {
        nth(1, opnd)
    } else {
        None
    };
    if ((!numberp(n)) || f64p(n) || (mask == -1)) {
        None
    } else if (mask == 0) {
        (!(n == 0))
    } else if ((n < -4294967296) || (n > 4294967296)) {
        None
    } else {
        (!((n & mask) == 0))
    }
}

/// True when an item list (attributes, facts) contains a bare or keyed entry named `key`.
pub fn xa_air_opt_licm_tag_p(items: Val, key: Val) -> Val {
    if (!pairp(items)) {
        None
    } else if ((if pairp(head(items)) { head(head(items)) } else { head(items) }).to_string() == key) {
        true
    } else {
        xa_air_opt_licm_tag_p(tail(items), key)
    }
}

/// Fact list of an SSA value from the value table, or nil.
pub fn xa_air_opt_licm_facts_of(vn: Val, valtbl: Val) -> Val {
    let e = (if valtbl.is_none() { None } else { valtbl.get(vn) });
    if pairp(e) {
        nth(2, e)
    } else {
        None
    }
}

/// Type of an SSA value from the value table, or nil.
pub fn xa_air_opt_licm_type_of(vn: Val, valtbl: Val) -> Val {
    let e = (if valtbl.is_none() { None } else { valtbl.get(vn) });
    if pairp(e) {
        nth(1, e)
    } else {
        None
    }
}

/// True when every fact of `need` also appears in `have` (structural equality).
pub fn xa_air_opt_licm_facts_sub_p(need: Val, have: Val) -> Val {
    if need.is_none() {
        true
    } else if al_truthy(&(xa_air_opt_list_has_eq_p(have, head(need)))) {
        xa_air_opt_licm_facts_sub_p(tail(need), have)
    } else {
        None
    }
}

/// True when a fact list proves its value a non-pointer word (fixnum, or tag 0 / tag 7 immediate).
pub fn xa_air_opt_licm_nonptr_facts_p(facts: Val) -> Val {
    if facts.is_none() {
        None
    } else if (head(facts) == "fix") {
        true
    } else if (head(facts) == vec!["tag", 0]) {
        true
    } else if (head(facts) == vec!["tag", 7]) {
        true
    } else {
        xa_air_opt_licm_nonptr_facts_p(tail(facts))
    }
}

/// Fresh name `base` + `sfx` + n (n >= 0) not present in valtbl or the `taken` map.
pub fn xa_air_opt_licm_fresh(base: Val, sfx: Val, n: i64, valtbl: Val, taken: Val) -> Val {
    let cand = concat(base, concat(sfx, number_to_string(n)));
    if (valtbl.contains_key(cand) || taken.contains_key(cand)) {
        xa_air_opt_licm_fresh(base, sfx, al_wrap((n + 1)), valtbl, taken)
    } else {
        cand
    }
}

/// Fresh block name `pfx` + n not present in the block-name index.
pub fn xa_air_opt_licm_fresh_blk(pfx: Val, n: i64, blkidx: Val) -> Val {
    let cand = concat(pfx, number_to_string(n));
    if blkidx.contains_key(cand) {
        xa_air_opt_licm_fresh_blk(pfx, al_wrap((n + 1)), blkidx)
    } else {
        cand
    }
}

/// True when an instruction defines a word that is never a heap pointer: `l.fix.word`, or `h.const` of an integer
/// or nil immediate.
pub fn xa_air_opt_licm_nonptr_def_p(op: Val, args: Val) -> Val {
    if (op == "l.fix.word") {
        true
    } else if (op == "h.const") {
        let a = (if pairp(args) { head(args) } else { None });
        (pairp(a) && (al_eq(head(a), sym("imm-i")) || al_eq(head(a), sym("imm-nil"))))
    } else {
        None
    }
}

/// True when some id in a successor list is at or before block `b` (every CFG cycle has such an edge).
pub fn xa_air_opt_licm_any_le_p(ss: Val, b: i64) -> Val {
    if ss.is_none() {
        None
    } else if (head(ss) <= b) {
        true
    } else {
        xa_air_opt_licm_any_le_p(tail(ss), b)
    }
}

/// Cheap necessary condition for a natural loop: some terminator edge retreats in block order.
pub fn xa_air_opt_licm_has_retreat_p(blocks: Val, b: i64, nb: i64, blkidx: Val) -> Val {
    if (b >= nb) {
        None
    } else if al_truthy(&(xa_air_opt_licm_any_le_p(xa_air_opt_blk_succs_opt(al_vec_ref(blocks, b), blkidx, None), b))) {
        true
    } else {
        xa_air_opt_licm_has_retreat_p(blocks, al_wrap((b + 1)), nb, blkidx)
    }
}

/// Adds the backedges `b -> s` (s dominates b) of one block to the header -> latches map.
pub fn xa_air_opt_licm_be_succs(ss: Val, b: Val, idom: Val, hm: Val) -> Val {
    if ss.is_none() {
        hm
    } else if al_truthy(&(xa_air_v_dom_p(head(ss), b, idom))) {
        let h = head(ss);
        xa_air_opt_licm_be_succs(tail(ss), b, idom, map_put(hm, h, cons(b, hm.get(h))))
    } else {
        xa_air_opt_licm_be_succs(tail(ss), b, idom, hm)
    }
}

/// Collects the header -> latches map over all reachable blocks in RPO.
pub fn xa_air_opt_licm_backedges(rpo: Val, blocks: Val, blkidx: Val, idom: Val, hm: Val) -> Val {
    if rpo.is_none() {
        hm
    } else {
        let b = head(rpo);
        xa_air_opt_licm_backedges(tail(rpo), blocks, blkidx, idom, xa_air_opt_licm_be_succs(xa_air_opt_blk_succs_opt(al_vec_ref(blocks, b), blkidx, None), b, idom, hm))
    }
}

/// Loop headers in reverse RPO, so inner loops are processed before the loops that contain them.
pub fn xa_air_opt_licm_headers(rpo: Val, hm: Val, acc: Val) -> Val {
    if rpo.is_none() {
        acc
    } else if hm.contains_key(head(rpo)) {
        xa_air_opt_licm_headers(tail(rpo), hm, cons(head(rpo), acc))
    } else {
        xa_air_opt_licm_headers(tail(rpo), hm, acc)
    }
}

/// Pushes the reachable predecessors of a block onto a worklist.
pub fn xa_air_opt_licm_push_preds(ps: Val, rn: Val, wl: Val) -> Val {
    if ps.is_none() {
        wl
    } else if rn.contains_key(head(ps)) {
        xa_air_opt_licm_push_preds(tail(ps), rn, cons(head(ps), wl))
    } else {
        xa_air_opt_licm_push_preds(tail(ps), rn, wl)
    }
}

/// Grows a loop body backwards from its latches, stopping at blocks already in the body (the header first).
pub fn xa_air_opt_licm_body_wl(wl: Val, body: Val, preds_m: Val, rn: Val) -> Val {
    if wl.is_none() {
        body
    } else if body.contains_key(head(wl)) {
        xa_air_opt_licm_body_wl(tail(wl), body, preds_m, rn)
    } else {
        let b = head(wl);
        xa_air_opt_licm_body_wl(xa_air_opt_licm_push_preds(preds_m.get(b), rn, tail(wl)), map_put(body, b, true), preds_m, rn)
    }
}

/// Body blocks in RPO order.
pub fn xa_air_opt_licm_body_order(rpo: Val, body: Val, acc: Val) -> Val {
    if rpo.is_none() {
        reverse(acc)
    } else if body.contains_key(head(rpo)) {
        xa_air_opt_licm_body_order(tail(rpo), body, cons(head(rpo), acc))
    } else {
        xa_air_opt_licm_body_order(tail(rpo), body, acc)
    }
}

/// Predecessors of the header that lie outside the loop body (reachable or not).
pub fn xa_air_opt_licm_outside_preds(ps: Val, body: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else if body.contains_key(head(ps)) {
        xa_air_opt_licm_outside_preds(tail(ps), body, acc)
    } else {
        xa_air_opt_licm_outside_preds(tail(ps), body, cons(head(ps), acc))
    }
}

/// Folds one opcode into a loop summary `(sp mem bar)`: safepoint/alloc, memory write/call/volatile, region barrier.
pub fn xa_air_opt_licm_sum_op(op: Val, sum_2: Val) -> Val {
    let info = xa_air_op_info(op);
    if info.is_none() {
        vec![nth(0, sum_2), nth(1, sum_2), true]
    } else {
        let eff = nth(4, info);
        let fl = nth(5, info);
        let sp = ((!((fl & 1) == 0)) || (!((eff & 28) == 0)));
        let mem = ((!((eff & 130) == 0)) || (!((fl & 514) == 0)));
        let bar = (!((fl & 480) == 0));
        vec![
            (if al_truthy(&(sp)) { sp } else { nth(0, sum_2) }),
            (if al_truthy(&(mem)) { mem } else { nth(1, sum_2) }),
            (if al_truthy(&(bar)) { bar } else { nth(2, sum_2) })
        ]
    }
}

/// Folds every instruction of one block into a loop summary.
pub fn xa_air_opt_licm_sum_insts(insts: Val, i: i64, n: i64, sum_2: Val) -> Val {
    if (i >= n) {
        sum_2
    } else {
        xa_air_opt_licm_sum_insts(insts, al_wrap((i + 1)), n, xa_air_opt_licm_sum_op(xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i))), sum_2))
    }
}

/// Summary `(sp mem bar)` of all loop body blocks; a terminator with effects counts as a barrier.
pub fn xa_air_opt_licm_summary(bids: Val, bm: Val, blocks: Val, sum_2: Val) -> Val {
    if bids.is_none() {
        sum_2
    } else {
        let b = head(bids);
        let insts = bm.get(b);
        let term = xa_air_blk_term(al_vec_ref(blocks, b));
        let tinfo = if term.is_none() {
            None
        } else {
            xa_air_op_info(xa_air_opt_licm_opstr(xa_air_term_op(term)))
        };
        let tbar = (tinfo.is_none() || (!(nth(4, tinfo) == 0)));
        let s1 = xa_air_opt_licm_sum_insts(insts, 0, insts.len(), sum_2);
        xa_air_opt_licm_summary(tail(bids), bm, blocks, (if al_truthy(&(tbar)) { vec![nth(0, s1), nth(1, s1), true] } else { s1 }))
    }
}

/// Edge-argument lists of every `blk-ref` / `sw-arm` operand of a terminator that targets block `hname`.
pub fn xa_air_opt_licm_refs_to(args: Val, hname: Val, acc: Val) -> Val {
    if args.is_none() {
        acc
    } else {
        let a = head(args);
        let r = (if (pairp(a) && al_eq(head(a), sym("blk-ref"))) { a } else { (if (pairp(a) && al_eq(head(a), sym("sw-arm"))) { nth(2, a) } else { None }) });
        if (pairp(r) && al_eq(head(r), sym("blk-ref")) && (nth(1, r) == hname)) {
            xa_air_opt_licm_refs_to(tail(args), hname, cons(nth(2, r), acc))
        } else {
            xa_air_opt_licm_refs_to(tail(args), hname, acc)
        }
    }
}

/// Edge-argument lists of every edge from the blocks `bids` into the header `hname`.
pub fn xa_air_opt_licm_edge_args(bids: Val, blocks: Val, hname: Val, acc: Val) -> Val {
    if bids.is_none() {
        acc
    } else {
        let term = xa_air_blk_term(al_vec_ref(blocks, head(bids)));
        xa_air_opt_licm_edge_args(tail(bids), blocks, hname, (if term.is_none() { acc } else { xa_air_opt_licm_refs_to(xa_air_term_args(term), hname, acc) }))
    }
}

/// True when argument `k` of every edge-argument list is exactly the variable `pname`.
pub fn xa_air_opt_licm_all_pass_p(arg_lists: Val, k: i64, pname: Val) -> Val {
    if arg_lists.is_none() {
        true
    } else if (nth(k, head(arg_lists)) == vec![sym("var"), pname]) {
        xa_air_opt_licm_all_pass_p(tail(arg_lists), k, pname)
    } else {
        None
    }
}

/// True when argument `k` of every edge-argument list equals the operand `x`.
pub fn xa_air_opt_licm_all_same_p(arg_lists: Val, k: i64, x: Val) -> Val {
    if arg_lists.is_none() {
        true
    } else if (nth(k, head(arg_lists)) == x) {
        xa_air_opt_licm_all_same_p(tail(arg_lists), k, x)
    } else {
        None
    }
}

/// Maps each header parameter that every latch passes back unchanged to its preheader value: the variable on every
/// preheader edge (same type, facts covering the parameter's facts), or the parameter itself for a new entry preheader.
pub fn xa_air_opt_licm_inv_params(params: Val, k: i64, latch_args: Val, pre_args: Val, entry_p: Val, valtbl: Val, ps: Val) -> Val {
    if params.is_none() {
        ps
    } else {
        let p = head(params);
        let pn = nth(0, p);
        let pass = xa_air_opt_licm_all_pass_p(latch_args, k, pn);
        let x = (if (!al_truthy(&(pass))) { None } else { (if al_truthy(&(entry_p)) { vec![sym("var"), pn] } else { (if pre_args.is_none() { None } else { nth(k, head(pre_args)) }) }) });
        let ok = if (!x.is_none()) {
            if al_truthy(&(entry_p)) {
                entry_p
            } else {
                if al_truthy(&(xa_air_opt_licm_var_p(x))) {
                    if al_truthy(&(xa_air_opt_licm_all_same_p(pre_args, k, x))) {
                        if (xa_air_opt_licm_type_of(nth(1, x), valtbl) == nth(1, p)) {
                            xa_air_opt_licm_facts_sub_p(nth(2, p), xa_air_opt_licm_facts_of(nth(1, x), valtbl))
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
        } else {
            None
        };
        xa_air_opt_licm_inv_params(tail(params), al_wrap((k + 1)), latch_args, pre_args, entry_p, valtbl, (if al_truthy(&(ok)) { map_put(ps, pn, x) } else { ps }))
    }
}

/// Loop context: (vec body hoist-overrides param-subst valtbl blocks sp mem jump-p).
pub fn xa_air_opt_licm_mk_cx(body: Val, ovr: Val, ps: Val, valtbl: Val, blocks: Val, sp: Val, mem: Val, jump_p: Val) -> Val {
    vec![body, ovr, ps, valtbl, blocks, sp, mem, jump_p]
}

/// True when a block parameter list declares `vn`.
pub fn xa_air_opt_licm_param_has_p(params: Val, vn: Val) -> Val {
    if params.is_none() {
        None
    } else if (nth(0, head(params)) == vn) {
        true
    } else {
        xa_air_opt_licm_param_has_p(tail(params), vn)
    }
}

/// Validated definition site `(blk inst-or-nil)` of `vn`: the value-table coordinates, accepted only when the
/// parameter list or instruction found there in the original blocks really defines `vn`; nil otherwise.
pub fn xa_air_opt_licm_site(vn: Val, valtbl: Val, blocks: Val) -> Val {
    let e = (if valtbl.is_none() { None } else { valtbl.get(vn) });
    if (!(pairp(e) &&
        numberp(nth(3, e)) &&
        numberp(nth(4, e)) &&
        (nth(3, e) >= 0) &&
        (nth(3, e) < blocks.len()))) {
        None
    } else {
        let blk = al_vec_ref(blocks, nth(3, e));
        let i = nth(4, e);
        if (i < 0) {
            if al_truthy(&(xa_air_opt_licm_param_has_p(xa_air_blk_params(blk), vn))) {
                vec![nth(3, e), None]
            } else {
                None
            }
        } else if (i >= xa_air_blk_insts(blk).len()) {
            None
        } else {
            let ins = al_vec_ref(xa_air_blk_insts(blk), i);
            if al_truthy(&(xa_air_opt_licm_param_has_p(xa_air_inst_dsts(ins), vn))) {
                vec![nth(3, e), ins]
            } else {
                None
            }
        }
    }
}

/// Defining block of `vn`: the preheader it was hoisted into, else its validated site, else nil (loop variant).
pub fn xa_air_opt_licm_dblk(vn: Val, cx: Val) -> Val {
    if cx[1].contains_key(vn) {
        cx[1].get(vn)
    } else {
        let site = xa_air_opt_licm_site(vn, cx[3], cx[4]);
        if site.is_none() {
            None
        } else {
            nth(0, site)
        }
    }
}

/// True when `vn` is defined outside the loop body.
pub fn xa_air_opt_licm_outside_p(vn: Val, cx: Val) -> Val {
    let db = xa_air_opt_licm_dblk(vn, cx);
    (numberp(db) && (!cx[0].contains_key(db)))
}

/// True when the instruction defining `vn` yields a non-pointer word (see xa-air-opt-licm-nonptr-def-p).
pub fn xa_air_opt_licm_nonptr_vn_p(vn: Val, cx: Val) -> Val {
    let site = xa_air_opt_licm_site(vn, cx[3], cx[4]);
    let ins = (if site.is_none() { None } else { nth(1, site) });
    if (!ins.is_none()) {
        xa_air_opt_licm_nonptr_def_p(xa_air_opt_licm_opstr(xa_air_inst_op(ins)), xa_air_inst_args(ins))
    } else {
        None
    }
}

/// Rewrites one operand through the invariant-parameter map, or returns 'no when it is not loop invariant.
pub fn xa_air_opt_licm_map_opnd(a: Val, cx: Val, sel: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_licm_var_p(a)))) {
        a
    } else {
        let vn = nth(1, a);
        let ps = cx[2];
        if ps.contains_key(vn) {
            ps.get(vn)
        } else if sel.contains_key(vn) {
            a
        } else if al_truthy(&(xa_air_opt_licm_outside_p(vn, cx))) {
            a
        } else {
            sym("no")
        }
    }
}

/// Rewrites an operand list for the preheader, or returns 'no when any operand varies inside the loop.
pub fn xa_air_opt_licm_map_args(args: Val, cx: Val, sel: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let m = xa_air_opt_licm_map_opnd(head(args), cx, sel);
        if al_eq(m, sym("no")) {
            sym("no")
        } else {
            xa_air_opt_licm_map_args(tail(args), cx, sel, cons(m, acc))
        }
    }
}

/// True when every `len-of` fact names a value available in the preheader.
pub fn xa_air_opt_licm_facts_ok_p(facts: Val, cx: Val, sel: Val) -> Val {
    if facts.is_none() {
        true
    } else if (pairp(head(facts)) && (head(head(facts)) == "len-of")) {
        let vn = nth(1, head(facts));
        if (sel.contains_key(vn) ||
            (al_truthy(&(xa_air_opt_licm_outside_p(vn, cx))) && (!cx[2].contains_key(vn)))) {
            xa_air_opt_licm_facts_ok_p(tail(facts), cx, sel)
        } else {
            None
        }
    } else {
        xa_air_opt_licm_facts_ok_p(tail(facts), cx, sel)
    }
}

/// True when an operand of type `val` is a proven non-pointer, so its raw bits survive a moving GC.
pub fn xa_air_opt_licm_stable_p(orig: Val, mapped: Val, cx: Val) -> Val {
    let valtbl = cx[3];
    if (!al_truthy(&(xa_air_opt_licm_var_p(mapped)))) {
        true
    } else {
        if (!(xa_air_opt_licm_type_of(nth(1, mapped), valtbl) == "val")) {
            true
        } else {
            al_or(
                xa_air_opt_licm_nonptr_vn_p(nth(1, mapped), cx),
                || al_or(
                    xa_air_opt_licm_nonptr_vn_p(nth(1, orig), cx),
                    || al_or(
                        xa_air_opt_licm_nonptr_facts_p(xa_air_opt_licm_facts_of(nth(1, orig), valtbl)),
                        || xa_air_opt_licm_nonptr_facts_p(xa_air_opt_licm_facts_of(nth(1, mapped), valtbl))
                    )
                )
            )
        }
    }
}

/// True when every original/mapped operand pair is GC-stable (see xa-air-opt-licm-stable-p).
pub fn xa_air_opt_licm_all_stable_p(origs: Val, mapped: Val, cx: Val) -> Val {
    if origs.is_none() {
        true
    } else if al_truthy(&(xa_air_opt_licm_stable_p(head(origs), head(mapped), cx))) {
        xa_air_opt_licm_all_stable_p(tail(origs), tail(mapped), cx)
    } else {
        None
    }
}

/// True when the opcode class and loop summary allow executing the instruction once in the preheader.
pub fn xa_air_opt_licm_class_ok_p(cls: Val, args: Val, dty: Val, cx: Val, prefix_ok: Val) -> Val {
    if al_eq(cls, sym("pure")) {
        true
    } else if al_eq(cls, sym("div")) {
        if pairp(args) {
            (if pairp(tail(args)) { xa_air_opt_licm_nonzero_imm_p(nth(1, args), dty) } else { None })
        } else {
            None
        }
    } else if al_eq(cls, sym("load")) {
        if al_truthy(&(prefix_ok)) {
            (if al_truthy(&(cx[7])) { ((!al_truthy(&(cx[5]))) && (!al_truthy(&(cx[6])))) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// The preheader copy of a loop-invariant instruction (operands rewritten through invariant parameters), or nil.
/// The cheap destination test runs before the opcode classification.
pub fn xa_air_opt_licm_cand(ins: Val, cx: Val, sel: Val, prefix_ok: Val) -> Val {
    let dsts = xa_air_inst_dsts(ins);
    let d0 = (if (pairp(dsts) && tail(dsts).is_none()) { head(dsts) } else { None });
    let dty = (if pairp(d0) { nth(1, d0) } else { None });
    if ((!stringp(dty)) || (dty == "b1") || ((dty == "ptr") && al_truthy(&(cx[5])))) {
        None
    } else {
        xa_air_opt_licm_cand_op(ins, dsts, dty, xa_air_opt_licm_opstr(xa_air_inst_op(ins)), cx, sel, prefix_ok)
    }
}

/// Second half of xa-air-opt-licm-cand for a single-result, non-`b1` instruction with opcode string `op`.
/// Also hoists `(l.tc.load i64 sandbox)` when the loop has no non-nogc calls (so sandbox mode cannot toggle),
/// and immutable packed-vector lengths `(l.load i64 v 3)` when `prefix-ok` and `v` has a proven packed-vector kind.
pub fn xa_air_opt_licm_cand_op(ins: Val, dsts: Val, dty: Val, op: Val, cx: Val, sel: Val, prefix_ok: Val) -> Val {
    let cls = xa_air_opt_licm_op_class(op);
    let args = xa_air_inst_args(ins);
    let sb_p = if (!al_truthy(&(cx[5]))) {
        (if al_eq(cls, sym("tc-load")) { xa_air_opt_licm_sandbox_tc_p(op, args) } else { None })
    } else {
        None
    };
    let vl_p = if al_truthy(&(prefix_ok)) {
        if (op == "l.load") {
            (if (dty == "i64") { xa_air_opt_licm_vec_len_args_p(args, cx[3]) } else { None })
        } else {
            None
        }
    } else {
        None
    };
    if (cls.is_none() ||
        ((!al_truthy(&(sb_p))) &&
            (!al_truthy(&(vl_p))) &&
            (!(al_truthy(&(xa_air_opt_licm_class_ok_p(cls, args, dty, cx, prefix_ok)))))) ||
        (!(al_truthy(&(xa_air_opt_licm_facts_ok_p(xa_air_inst_facts(ins), cx, sel)))))) {
        None
    } else {
        let nargs = xa_air_opt_licm_map_args(args, cx, sel, None);
        if al_eq(nargs, sym("no")) {
            None
        } else if (al_truthy(&(vl_p)) && (!(al_truthy(&(xa_air_opt_licm_vec_len_args_p(nargs, cx[3])))))) {
            None
        } else if ((!al_truthy(&(sb_p))) &&
            (!al_truthy(&(vl_p))) &&
            al_truthy(&(cx[5])) &&
            (!(dty == "val")) &&
            (!(al_truthy(&(xa_air_opt_licm_all_stable_p(args, nargs, cx)))))) {
            None
        } else {
            xa_air_mk_inst(
                dsts,
                xa_air_inst_op(ins),
                nargs,
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            )
        }
    }
}

/// True when an instruction cannot fault or have effects, so a later header load may still be hoisted past it.
pub fn xa_air_opt_licm_prefix_safe_p(ins: Val) -> Val {
    let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    let info = xa_air_op_info(op);
    (
        (!info.is_none()) &&
        ((nth(4, info) == 0) && (!(al_eq(xa_air_opt_licm_op_class(op), sym("load")))))
    )
}

/// Walks one body block's instructions, collecting preheader copies of invariant instructions in order.
/// State `st` is (list sel-rev sel-set); `skip-p` marks a cold block (only constant computations considered).
pub fn xa_air_opt_licm_sel_insts(insts: Val, i: i64, n: i64, cx: Val, st: Val, prefix_ok: Val, skip_p: Val) -> Val {
    if (i >= n) {
        st
    } else {
        let ins = al_vec_ref(insts, i);
        let const_p = xa_air_opt_licm_no_vars_p(xa_air_inst_args(ins));
        let c = if (al_truthy(&(skip_p)) && (!al_truthy(&(const_p)))) {
            None
        } else {
            xa_air_opt_licm_cand(ins, cx, nth(1, st), prefix_ok)
        };
        let st1 = if c.is_none() {
            st
        } else {
            vec![cons(c, nth(0, st)), map_put(nth(1, st), nth(0, head(xa_air_inst_dsts(ins))), true)]
        };
        let pok = if al_truthy(&(prefix_ok)) {
            (if (!c.is_none()) { true } else { xa_air_opt_licm_prefix_safe_p(ins) })
        } else {
            None
        };
        xa_air_opt_licm_sel_insts(insts, al_wrap((i + 1)), n, cx, st1, pok, skip_p)
    }
}

/// Walks the loop body in RPO; only the header starts with an open load prefix.
pub fn xa_air_opt_licm_sel_blks(bids: Val, hdr: Val, bm: Val, blocks: Val, cx: Val, st: Val) -> Val {
    if bids.is_none() {
        st
    } else {
        let b = head(bids);
        let insts = bm.get(b);
        let cold = xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "cold");
        xa_air_opt_licm_sel_blks(tail(bids), hdr, bm, blocks, cx, xa_air_opt_licm_sel_insts(insts, 0, insts.len(), cx, st, (b == hdr), cold))
    }
}

/// Adds the variable operands of an instruction to a name set.
pub fn xa_air_opt_licm_add_uses(args: Val, need: Val) -> Val {
    if args.is_none() {
        need
    } else if al_truthy(&(xa_air_opt_licm_var_p(head(args)))) {
        xa_air_opt_licm_add_uses(tail(args), map_put(need, nth(1, head(args)), true))
    } else {
        xa_air_opt_licm_add_uses(tail(args), need)
    }
}

/// Adds the variables named by `len-of` facts to a name set (a hoisted fact must keep its referent dominating it).
pub fn xa_air_opt_licm_add_fact_uses(facts: Val, need: Val) -> Val {
    if facts.is_none() {
        need
    } else if (pairp(head(facts)) && (head(head(facts)) == "len-of") && pairp(tail(head(facts)))) {
        xa_air_opt_licm_add_fact_uses(tail(facts), map_put(need, nth(1, head(facts)), true))
    } else {
        xa_air_opt_licm_add_fact_uses(tail(facts), need)
    }
}

/// Cost filter over the selection in reverse order (users before defs): constants and free re-tags stay only when a
/// kept instruction uses them as an operand or `len-of` fact. Loads are never free, since dropping one would let a
/// later kept load move ahead of it. Returns the kept instructions in original order.
pub fn xa_air_opt_licm_keep(sel_rev: Val, need: Val, acc: Val) -> Val {
    if sel_rev.is_none() {
        acc
    } else {
        let ins = head(sel_rev);
        let args = xa_air_inst_args(ins);
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
        let dn = nth(0, head(xa_air_inst_dsts(ins)));
        let free = if (!(al_eq(xa_air_opt_licm_op_class(op), sym("load")))) {
            if (!(al_eq(xa_air_opt_licm_op_class(op), sym("tc-load")))) {
                al_or(xa_air_opt_licm_no_vars_p(args), || xa_air_opt_licm_free_op_p(op))
            } else {
                None
            }
        } else {
            None
        };
        if (al_truthy(&(free)) && (!need.contains_key(dn))) {
            xa_air_opt_licm_keep(tail(sel_rev), need, acc)
        } else {
            xa_air_opt_licm_keep(tail(sel_rev), xa_air_opt_licm_add_fact_uses(xa_air_inst_facts(ins), xa_air_opt_licm_add_uses(args, need)), cons(ins, acc))
        }
    }
}

/// Name set of the destinations of a list of instructions.
pub fn xa_air_opt_licm_dst_set(insts: Val, m: Val) -> Val {
    if insts.is_none() {
        m
    } else {
        xa_air_opt_licm_dst_set(tail(insts), map_put(m, nth(0, head(xa_air_inst_dsts(head(insts)))), true))
    }
}

/// Copies the instructions of a block whose single destination is not in the hoisted set.
pub fn xa_air_opt_licm_drop_insts(insts: Val, i: i64, n: i64, hs: Val, acc: Val, changed: Val) -> Val {
    if (i >= n) {
        if al_truthy(&(changed)) {
            xa_air_list_to_vec(reverse(acc))
        } else {
            insts
        }
    } else {
        let ins = al_vec_ref(insts, i);
        let dsts = xa_air_inst_dsts(ins);
        let hit = (pairp(dsts) && (tail(dsts).is_none() && hs.contains_key(nth(0, head(dsts)))));
        xa_air_opt_licm_drop_insts(insts, al_wrap((i + 1)), n, hs, (if al_truthy(&(hit)) { acc } else { cons(ins, acc) }), (if al_truthy(&(changed)) { changed } else { hit }))
    }
}

/// Removes hoisted instructions from every body block in the block -> instructions map.
pub fn xa_air_opt_licm_drop_blks(bids: Val, bm: Val, hs: Val) -> Val {
    if bids.is_none() {
        bm
    } else {
        let insts = bm.get(head(bids));
        xa_air_opt_licm_drop_blks(tail(bids), map_put(bm, head(bids), xa_air_opt_licm_drop_insts(insts, 0, insts.len(), hs, None, None)), hs)
    }
}

/// Points the def-block entries of hoisted destinations at the preheader.
pub fn xa_air_opt_licm_move_defs(kept: Val, pre: Val, dm: Val) -> Val {
    if kept.is_none() {
        dm
    } else {
        xa_air_opt_licm_move_defs(tail(kept), pre, map_put(dm, nth(0, head(xa_air_inst_dsts(head(kept)))), pre))
    }
}

/// Appends a list to the elements of a vector, returning a new vector.
pub fn xa_air_opt_licm_vec_append(v: Val, i: i64, n: i64, tail_2: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(xa_rev_prepend(acc, tail_2))
    } else {
        xa_air_opt_licm_vec_append(v, al_wrap((i + 1)), n, tail_2, cons(al_vec_ref(v, i), acc))
    }
}

/// Loop analysis for header `h`: `(bids pre ps sp mem bar)` with pre = preheader id, 'entry or nil (not transformable).
pub fn xa_air_opt_licm_loop_info(h: Val, hm: Val, preds_m: Val, rn: Val, rpo: Val, bm: Val, blocks: Val, blkidx: Val, valtbl: Val) -> Val {
    let body = xa_air_opt_licm_body_wl(hm.get(h), map_put(HashMap::new(), h, true), preds_m, rn);
    let bids = xa_air_opt_licm_body_order(rpo, body, None);
    let outs = xa_air_opt_licm_outside_preds(preds_m.get(h), body, None);
    let entry_p = (h == 0);
    let pre = (if al_truthy(&(entry_p)) { (if outs.is_none() { sym("entry") } else { None }) } else { (if (pairp(outs) && tail(outs).is_none()) { head(outs) } else { None }) });
    let sum_2 = xa_air_opt_licm_summary(bids, bm, blocks, vec![None, None, None]);
    let hblk = al_vec_ref(blocks, h);
    let hname = xa_air_blk_name(hblk);
    let latch_args = xa_air_opt_licm_edge_args(hm.get(h), blocks, hname, None);
    let pre_args = (if numberp(pre) { xa_air_opt_licm_edge_args(vec![pre], blocks, hname, None) } else { None });
    let ps = if (pre.is_none() || al_truthy(&(nth(2, sum_2)))) {
        HashMap::new()
    } else {
        xa_air_opt_licm_inv_params(xa_air_blk_params(hblk), 0, latch_args, pre_args, entry_p, valtbl, HashMap::new())
    };
    vec![
        body,
        bids,
        (if al_truthy(&(nth(2, sum_2))) { None } else { pre }),
        ps,
        nth(0, sum_2),
        nth(1, sum_2)
    ]
}

/// True when the preheader's terminator is an unconditional `jump` (so its only successor is the header).
pub fn xa_air_opt_licm_pre_jump_p(pre: Val, blocks: Val) -> Val {
    if al_eq(pre, sym("entry")) {
        true
    } else {
        let term = xa_air_blk_term(al_vec_ref(blocks, pre));
        ((!term.is_none()) && (xa_air_opt_licm_opstr(xa_air_term_op(term)) == "jump"))
    }
}

/// Processes one loop. State `gs` is (vec bm overrides entry-hoisted count); returns the updated state.
pub fn xa_air_opt_licm_one(h: Val, hm: Val, preds_m: Val, rn: Val, rpo: Val, blocks: Val, blkidx: Val, valtbl: Val, gs: Val) -> Val {
    let bm = gs[0];
    let dm = gs[1];
    let li = xa_air_opt_licm_loop_info(h, hm, preds_m, rn, rpo, bm, blocks, blkidx, valtbl);
    let pre = nth(2, li);
    if pre.is_none() {
        gs
    } else {
        let cx = xa_air_opt_licm_mk_cx(nth(0, li), dm, nth(3, li), valtbl, blocks, nth(4, li), nth(5, li), xa_air_opt_licm_pre_jump_p(pre, blocks));
        let st = xa_air_opt_licm_sel_blks(nth(1, li), h, bm, blocks, cx, vec![None, HashMap::new()]);
        let kept = xa_air_opt_licm_keep(nth(0, st), HashMap::new(), None);
        if kept.is_none() {
            gs
        } else {
            let hs = xa_air_opt_licm_dst_set(kept, HashMap::new());
            let bm1 = xa_air_opt_licm_drop_blks(nth(1, li), bm, hs);
            let cnt = al_wrap((gs[3] + xa_list_len(kept)));
            if al_eq(pre, sym("entry")) {
                vec![bm1, dm, kept, cnt]
            } else {
                let pv = bm1.get(pre);
                vec![
                    map_put(bm1, pre, xa_air_opt_licm_vec_append(pv, 0, pv.len(), kept, None)),
                    xa_air_opt_licm_move_defs(kept, pre, dm),
                    gs[2],
                    cnt
                ]
            }
        }
    }
}

/// Runs xa-air-opt-licm-one over the headers (inner loops first, the entry loop last).
pub fn xa_air_opt_licm_loops(hdrs: Val, hm: Val, preds_m: Val, rn: Val, rpo: Val, blocks: Val, blkidx: Val, valtbl: Val, gs: Val) -> Val {
    if hdrs.is_none() {
        gs
    } else {
        xa_air_opt_licm_loops(tail(hdrs), hm, preds_m, rn, rpo, blocks, blkidx, valtbl, xa_air_opt_licm_one(head(hdrs), hm, preds_m, rn, rpo, blocks, blkidx, valtbl, gs))
    }
}

/// Initial block -> instructions map.
pub fn xa_air_opt_licm_bm_init(blocks: Val, b: i64, nb: i64, bm: Val) -> Val {
    if (b >= nb) {
        bm
    } else {
        xa_air_opt_licm_bm_init(blocks, al_wrap((b + 1)), nb, map_put(bm, b, xa_air_blk_insts(al_vec_ref(blocks, b))))
    }
}

/// Rebuilds the block vector from the instruction map (blocks whose instructions did not change are reused).
pub fn xa_air_opt_licm_blks_from_bm(blocks: Val, b: i64, nb: i64, bm: Val, acc: Val) -> Val {
    if (b >= nb) {
        reverse(acc)
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = bm.get(b);
        let nblk = if al_eq(insts, xa_air_blk_insts(blk)) {
            blk
        } else {
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                insts,
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
        };
        xa_air_opt_licm_blks_from_bm(blocks, al_wrap((b + 1)), nb, bm, cons(nblk, acc))
    }
}

/// Renames the old entry parameters to fresh names: returns `(new-params subst taken)`.
pub fn xa_air_opt_licm_rename_params(params: Val, valtbl: Val, taken: Val, subst: Val, acc: Val) -> Val {
    if params.is_none() {
        vec![reverse(acc), subst, taken]
    } else {
        let p = head(params);
        let pn = nth(0, p);
        let nn = xa_air_opt_licm_fresh(pn, "_lh", 0, valtbl, taken);
        xa_air_opt_licm_rename_params(tail(params), valtbl, map_put(taken, nn, true), map_put(subst, pn, vec![sym("var"), nn]), cons(cons(nn, tail(p)), acc))
    }
}

/// Variable operands passing each entry parameter unchanged (the new preheader's jump arguments).
pub fn xa_air_opt_licm_param_vars(params: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_licm_param_vars(tail(params), cons(vec![sym("var"), nth(0, head(params))], acc))
    }
}

/// Creates the entry preheader holding `kept`: the new block 0 takes the function parameters and jumps to the old
/// entry, whose parameters (and every use of them) are renamed. Returns the new block list.
pub fn xa_air_opt_licm_entry_pre(blks: Val, kept: Val, blkidx: Val, valtbl: Val) -> Val {
    let old = head(blks);
    let params = xa_air_blk_params(old);
    let rn = xa_air_opt_licm_rename_params(params, valtbl, HashMap::new(), HashMap::new(), None);
    let renamed = xa_air_mk_blk(
        xa_air_blk_id(old),
        xa_air_blk_name(old),
        nth(0, rn),
        xa_air_blk_insts(old),
        xa_air_blk_term(old),
        xa_air_blk_attrs(old)
    );
    let bv = xa_air_list_to_vec(cons(renamed, tail(blks)));
    let sv = xa_air_opt_apply_subst_blks(bv, 0, bv.len(), nth(1, rn), None);
    let pname = xa_air_opt_licm_fresh_blk("licm_pre", 0, blkidx);
    let pterm = xa_air_mk_term(
        "jump",
        vec![vec![sym("blk-ref"), xa_air_blk_name(old), xa_air_opt_licm_param_vars(params, None)]],
        None,
        None
    );
    let pblk = xa_air_mk_blk(-1, pname, params, xa_air_list_to_vec(kept), pterm, None);
    cons(pblk, xa_air_opt_licm_vec_to_list(sv, al_wrap((sv.len() - 1)), None))
}

/// Converts a vector to a list.
pub fn xa_air_opt_licm_vec_to_list(v: Val, i: i64, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        xa_air_opt_licm_vec_to_list(v, al_wrap((i - 1)), cons(al_vec_ref(v, i), acc))
    }
}

/// Full analysis and rewrite of a multi-block function known to contain a retreating edge.
pub fn xa_air_opt_licm_run(fn_: Val, blocks: Val, blkidx: Val, valtbl: Val) -> Val {
    let nb = blocks.len();
    let pri = xa_air_opt_blks_pri(blocks, blkidx);
    let preds_m = nth(0, pri);
    let rpo = nth(1, pri);
    let idom = nth(2, pri);
    let hm = xa_air_opt_licm_backedges(rpo, blocks, blkidx, idom, HashMap::new());
    if (hm.len() == 0) {
        fn_
    } else {
        let rn = xa_air_opt_build_rpo_num(rpo, 0, HashMap::new());
        let gs = xa_air_opt_licm_loops(xa_air_opt_licm_headers(rpo, hm, None), hm, preds_m, rn, rpo, blocks, blkidx, valtbl, vec![xa_air_opt_licm_bm_init(blocks, 0, nb, HashMap::new()), HashMap::new(), None, 0]);
        if (gs[3] == 0) {
            fn_
        } else {
            let blks = xa_air_opt_licm_blks_from_bm(blocks, 0, nb, gs[0], None);
            let blks2 = (if gs[2].is_none() { blks } else { xa_air_opt_licm_entry_pre(blks, gs[2], blkidx, valtbl) });
            xa_air_opt_rebuild_fn(fn_, xa_air_list_to_vec(blks2))
        }
    }
}

/// Public AIR-L LICM entry point: hoists loop-invariant, speculation-safe instructions into loop preheaders.
/// Returns the input function unchanged when nothing moves; skips handler and `h.case` functions entirely.
pub fn xa_air_opt_licm_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = (if vecp(blocks) { blocks.len() } else { 0 });
    let blkidx = xa_air_fn_blkidx(fn_);
    if (nb <= 1) {
        fn_
    } else if blkidx.is_none() {
        fn_
    } else if (!(al_truthy(&(xa_air_opt_licm_has_retreat_p(blocks, 0, nb, blkidx))))) {
        fn_
    } else if al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb))) {
        fn_
    } else if al_truthy(&(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, nb, None), blocks))) {
        fn_
    } else {
        xa_air_opt_licm_run(fn_, blocks, blkidx, xa_air_fn_valtbl(fn_))
    }
}

/// Block id list `[i, n)` in descending construction order (reversed back to ascending).
pub fn xa_air_opt_licm_iota(i: i64, n: i64, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_air_opt_licm_iota(al_wrap((i + 1)), n, cons(i, acc))
    }
}

/// Applies xa-air-opt-licm-fn to every function of an AIR-L module record (verification is the caller's job).
pub fn xa_air_opt_licm_mod(lmod: Val) -> Val {
    xa_air_mk_mod(
        xa_air_mod_name(lmod),
        xa_air_mod_data(lmod),
        xa_air_opt_licm_fns(xa_air_mod_funcs(lmod), None),
        xa_air_mod_attrs(lmod)
    )
}

/// Tail-recursive function-list loop backing xa-air-opt-licm-mod.
pub fn xa_air_opt_licm_fns(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_licm_fns(tail(fns), cons(xa_air_opt_licm_fn(head(fns)), acc))
    }
}

/// Self-test assertion: nil on pass, the check name on failure.
pub fn xa_air_opt_licm_st_check(ok: Val, name: Val) -> Val {
    if al_truthy(&(ok)) {
        None
    } else {
        name
    }
}

/// Failing check names of a self-test result list, in order.
pub fn xa_air_opt_licm_st_fails(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if head(xs).is_none() {
        xa_air_opt_licm_st_fails(tail(xs), acc)
    } else {
        xa_air_opt_licm_st_fails(tail(xs), cons(head(xs), acc))
    }
}

/// Function record named `fname` in a module's function list, or nil.
pub fn xa_air_opt_licm_st_find_fn_loop(fns: Val, fname: Val) -> Val {
    if fns.is_none() {
        None
    } else if (xa_air_fn_name(head(fns)) == fname) {
        head(fns)
    } else {
        xa_air_opt_licm_st_find_fn_loop(tail(fns), fname)
    }
}

/// Function record named `fname` in an AIR module, or nil.
pub fn xa_air_opt_licm_st_find_fn(mod_: Val, fname: Val) -> Val {
    xa_air_opt_licm_st_find_fn_loop(xa_air_mod_funcs(mod_), fname)
}

/// True when an instruction vector defines `dn`.
pub fn xa_air_opt_licm_st_insts_def_p(insts: Val, i: i64, n: i64, dn: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_air_opt_licm_param_has_p(xa_air_inst_dsts(al_vec_ref(insts, i)), dn))) {
        true
    } else {
        xa_air_opt_licm_st_insts_def_p(insts, al_wrap((i + 1)), n, dn)
    }
}

/// Name of the block defining SSA value `dn` (parameter or instruction) among blocks `b..nb-1`, or nil.
pub fn xa_air_opt_licm_st_def_loop(blocks: Val, b: i64, nb: i64, dn: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        if (al_truthy(&(xa_air_opt_licm_param_has_p(xa_air_blk_params(blk), dn))) ||
            al_truthy(&(xa_air_opt_licm_st_insts_def_p(insts, 0, insts.len(), dn)))) {
            xa_air_blk_name(blk)
        } else {
            xa_air_opt_licm_st_def_loop(blocks, al_wrap((b + 1)), nb, dn)
        }
    }
}

/// Name of the block defining SSA value `dn` in a function, or nil.
pub fn xa_air_opt_licm_st_def_blk(fn_: Val, dn: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    xa_air_opt_licm_st_def_loop(blocks, 0, blocks.len(), dn)
}

/// Positive fixtures: simple, entry-header, nested, constant-divisor, header-load and fixnum-bits hoisting.
pub fn xa_air_opt_licm_st_pos_src() -> Val {
    concat("  (func licm_simple ((n i64) (k i64)) -> (i64)\n", "    (attrs (effects trap div))\n", "    (block entry ((n i64) (k i64))\n", "      (= (k3 i64) (l.mul k (i 3)))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (kk i64) (l.mul k (i 7)))\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (t1 i64) (l.add kk k3))\n", "      (= (q5 i64) (l.sdiv t1 (i 5)))\n", "      (= (t2 i64) (l.add acc q5))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 t2)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func licm_entry ((i i64) (n i64) (a i64) (acc i64)) -> (i64)\n", "    (attrs (effects div))\n", "    (block entry ((i i64) (n i64) (a i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (a2 i64) (l.mul a a))\n", "      (= (a3 i64) (l.add a2 (i 5)))\n", "      (= (s i64) (l.add acc a3))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (entry i2 n a s)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func licm_nested ((n i64) (m i64) (k i64)) -> (i64)\n", "    (attrs (effects div))\n", "    (block entry ((n i64) (m i64) (k i64))\n", "      (jump (oh (i 0) (i 0))))\n", "    (block oh ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c opre done))\n", "    (block opre ()\n", "      (jump (ih (i 0) acc)))\n", "    (block ih ((j i64) (acc2 i64)) (attrs loop-header)\n", "      (= (c2 b1) (l.lt j m))\n", "      (br c2 ibody olatch))\n", "    (block ibody ()\n", "      (= (kk i64) (l.mul k (i 9)))\n", "      (= (ik i64) (l.mul i kk))\n", "      (= (s i64) (l.add acc2 ik))\n", "      (= (j2 i64) (l.add j (i 1)))\n", "      (jump (ih j2 s)))\n", "    (block olatch ()\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (oh i2 acc2)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func licm_load ((p ptr) (n i64)) -> (i64)\n", "    (attrs (effects read div))\n", "    (block entry ((p ptr) (n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (ln i64) (l.load (type i64) p (i 8)))\n", "      (= (q ptr) (l.ptr.add p (i 16)))\n", "      (= (c b1) (l.lt i ln))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (w i64) (l.load (type i64) q (i 0)))\n", "      (= (s i64) (l.add acc w))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 s)))\n", "    (block done ()\n", "      (ret acc)))\n")
}

/// Negative fixtures: guarded/zero division, loads across a store or call, missing preheader, GC-moved pointer bits.
pub fn xa_air_opt_licm_st_neg_src() -> Val {
    concat("  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps))\n", "    (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n", "  (func licm_div ((n i64) (d i64)) -> (i64)\n", "    (attrs (effects trap div))\n", "    (block entry ((n i64) (d i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c chk done))\n", "    (block chk ()\n", "      (= (nz b1) (l.ne d (i 0)))\n", "      (br nz dv skip))\n", "    (block dv ()\n", "      (= (qd i64) (l.sdiv n d))\n", "      (= (q0 i64) (l.sdiv n (i 0)))\n", "      (= (s i64) (l.add qd q0))\n", "      (jump (lt s)))\n", "    (block skip ()\n", "      (jump (lt acc)))\n", "    (block lt ((a2 i64))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 a2)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func licm_store ((p ptr) (n i64)) -> (i64)\n", "    (attrs (effects read write div))\n", "    (block entry ((p ptr) (n i64))\n", "      (jump (hdr (i 0))))\n", "    (block hdr ((i i64)) (attrs loop-header)\n", "      (= (ln i64) (l.load (type i64) p (i 8)))\n", "      (= (c b1) (l.lt i ln))\n", "      (br c body done))\n", "    (block body ()\n", "      (l.store (type i64) p (i 8) i)\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2)))\n", "    (block done ()\n", "      (ret i)))\n", "  (func licm_call ((x val) (fx val (fix)) (n i64)) -> (i64)\n", "    (attrs (effects read alloc move hp trap div))\n", "    (block entry ((x val) (fx val (fix)) (n i64))\n", "      (jump (hdr (i 0) (i 0))))\n", "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n", "      (= (ln i64) (l.load (type i64) x (i 7)))\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (xb i64) (l.val.bits x))\n", "      (= (xm i64) (l.and xb (i 4095)))\n", "      (= (fb i64) (l.val.bits fx))\n", "      (= (fm i64) (l.sar fb (i 3)))\n", "      (= (r val) (call helper x))\n", "      (= (s1 i64) (l.add acc xm))\n", "      (= (s2 i64) (l.add s1 fm))\n", "      (= (s i64) (l.add s2 ln))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2 s)))\n", "    (block done ()\n", "      (ret acc)))\n", "  (func licm_nopre ((n i64) (k i64) (f b1)) -> (i64)\n", "    (attrs (effects div))\n", "    (block entry ((n i64) (k i64) (f b1))\n", "      (br f a b))\n", "    (block a ()\n", "      (jump (hdr (i 0))))\n", "    (block b ()\n", "      (jump (hdr (i 1))))\n", "    (block hdr ((i i64)) (attrs loop-header)\n", "      (= (kk i64) (l.mul k (i 7)))\n", "      (= (i2 i64) (l.add i kk))\n", "      (= (c b1) (l.lt i2 n))\n", "      (br c (hdr i2) done))\n", "    (block done ()\n", "      (ret i)))\n")
}

/// Round-2 regression fixtures: narrow divisors that truncate to zero, a hoisted `len-of` fact whose referent is a
/// free re-tag, and an all-immediate header load ahead of a variable header load.
pub fn xa_air_opt_licm_st_r2_src() -> Val {
    concat("  (func licm_divw ((x8 i8) (x16 i16) (x32 i32) (x64 i64) (n i64)) -> (i64)\n", "    (attrs (effects trap div))\n", "    (block entry ((x8 i8) (x16 i16) (x32 i32) (x64 i64) (n i64))\n", "      (jump (hdr (i 0))))\n", "    (block hdr ((i i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (q8 i8) (l.sdiv x8 (i 256)))\n", "      (= (q16 i16) (l.udiv x16 (i 65536)))\n", "      (= (q32 i32) (l.srem x32 (i 4294967296)))\n", "      (= (q8n i8) (l.urem x8 (i -256)))\n", "      (= (q8ok i8) (l.sdiv x8 (i 3)))\n", "      (= (q64ok i64) (l.sdiv x64 (i 4294967296)))\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2)))\n", "    (block done ()\n", "      (ret i)))\n", "  (func licm_lenof ((x val) (k i64) (n i64)) -> (i64)\n", "    (attrs (effects div))\n", "    (block entry ((x val) (k i64) (n i64))\n", "      (jump (hdr (i 0))))\n", "    (block hdr ((i i64)) (attrs loop-header)\n", "      (= (c b1) (l.lt i n))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (xb i64) (l.val.bits x))\n", "      (= (y i64) (l.and k (i 7)) (facts (len-of xb)))\n", "      (= (i2 i64) (l.add i y))\n", "      (jump (hdr i2)))\n", "    (block done ()\n", "      (ret i)))\n", "  (func licm_ldimm ((p ptr) (n i64)) -> (i64)\n", "    (attrs (effects read div))\n", "    (block entry ((p ptr) (n i64))\n", "      (jump (hdr (i 0))))\n", "    (block hdr ((i i64)) (attrs loop-header)\n", "      (= (g i64) (l.load (type i64) (data licm_d) (i 0)))\n", "      (= (ln i64) (l.load (type i64) p (i 8)))\n", "      (= (c b1) (l.lt i ln))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (i2 i64) (l.add i (i 1)))\n", "      (jump (hdr i2)))\n", "    (block done ()\n", "      (ret i)))\n")
}

/// Parses, hoists and verifies the privileged fixture module, returning `(fn-or-nil verify-ok)` lookups by name.
pub fn xa_air_opt_licm_st_mod() -> Val {
    let src = concat("(air-module licm_st (attrs privileged) (data licm_d string \"abcdefgh\")\n", concat(xa_air_opt_licm_st_pos_src(), concat(xa_air_opt_licm_st_neg_src(), concat(xa_air_opt_licm_st_r2_src(), ")\n"))));
    let pr = xa_air_parse_str(src);
    if al_truthy(&(xa_air_err_p(pr))) {
        None
    } else {
        let m = xa_air_opt_licm_mod(tail(pr));
        let v0 = xa_air_verify_mod_opts(tail(pr), true);
        let v1 = xa_air_verify_mod_opts(m, true);
        vec![m, (!head(v0).is_none()), (!head(v1).is_none())]
    }
}

/// True when SSA value `dn` of function `fname` is defined in a block named `bname` (nil `bname`: any block 0).
pub fn xa_air_opt_licm_st_at_p(m: Val, fname: Val, dn: Val, bname: Val) -> Val {
    let fn_ = xa_air_opt_licm_st_find_fn(m, fname);
    (
        (!fn_.is_none()) &&
        (xa_air_opt_licm_st_def_blk(fn_, dn) == (if bname.is_none() { xa_air_blk_name(xa_air_fn_blocks(fn_)[0]) } else { bname }))
    )
}

/// Round-2 checks over the transformed module `m`: truncated-zero divisors stay, non-zero ones move, a `len-of`
/// referent moves with its user, and an immediate header load stays ordered before the variable load it precedes.
pub fn xa_air_opt_licm_st_r2_checks(m: Val) -> Val {
    vec![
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
}

/// Runs the LICM self-test: positive hoists land in the expected preheaders, every negative stays put, and the
/// transformed module passes the privileged AIR verifier. Returns nil on success or a list of failing check names.
pub fn xa_air_opt_licm_selftest() -> Val {
    let r = xa_air_opt_licm_st_mod();
    if r.is_none() {
        vec!["licm-parse"]
    } else {
        let m = nth(0, r);
        let entry_fn = xa_air_opt_licm_st_find_fn(m, "licm_entry");
        let checks = vec![
            xa_air_opt_licm_st_check(nth(1, r), "licm-fixture-verify"),
            xa_air_opt_licm_st_check(nth(2, r), "licm-out-verify"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_simple", "kk", "entry"), "licm-simple-kk"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_simple", "t1", "entry"), "licm-simple-t1"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_simple", "q5", "entry"), "licm-simple-div5"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_simple", "c", "hdr"), "licm-simple-b1-stays"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_simple", "i2", "body"), "licm-simple-iv-stays"),
            xa_air_opt_licm_st_check(xa_air_opt_licm_st_at_p(m, "licm_entry", "a3", None), "licm-entry-a3"),
            xa_air_opt_licm_st_check(((!entry_fn.is_none()) && (!(xa_air_blk_name(xa_air_fn_blocks(entry_fn)[0]) == "entry"))), "licm-entry-preheader"),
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
        ];
        xa_air_opt_licm_st_fails(append(checks, xa_air_opt_licm_st_r2_checks(m)), None)
    }
}

