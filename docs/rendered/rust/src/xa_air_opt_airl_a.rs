// [Alien pure view (rust) | 150 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Tag-0 & constant-i64 helpers
/// Checks whether an i64 operand is provably a multiple of 8 (low 3 tag bits == 0) for tag0/mask optimizations.
pub fn xa_air_opt_l_op_tag0_p(opnd: Val, tag0_m: Val) -> Val {
    if (!pairp(opnd)) {
        None
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("imm-i")) {
            (al_mod(nth(1, opnd), 8) == 0)
        } else if al_eq(tag, sym("var")) {
            tag0_m.contains_key(nth(1, opnd))
        } else {
            None
        }
    }
}

/// Tail-recursive helper searching for an unsigned 64-bit power-of-two exponent in 1..63, or -1.
pub fn xa_air_opt_u64_pow2_exp_loop(n: Val, p: Val, k: Val) -> Val {
    if (k > 63) {
        -1
    } else if (n == p) {
        k
    } else if (n < p) {
        -1
    } else {
        xa_air_opt_u64_pow2_exp_loop(n, (p * 2), al_wrap((k + 1)))
    }
}

/// Returns the base-2 exponent for powers of two in 2..2^63, or -1; used by constant div/rem strength reduction.
pub fn xa_air_opt_u64_pow2_exp(n: Val) -> Val {
    if ((!numberp(n)) || f64p(n) || (n < 2)) {
        -1
    } else {
        xa_air_opt_u64_pow2_exp_loop(n, 2, 1)
    }
}

/// Computes (ceil(log2(d)) . 2^ceil(log2(d))) for Granlund-Montgomery unsigned division magic synthesis.
pub fn xa_air_opt_ceil_log2_pair(d: Val, p: Val, k: Val) -> Val {
    if (d < p) {
        cons(k, p)
    } else {
        xa_air_opt_ceil_log2_pair(d, (p * 2), al_wrap((k + 1)))
    }
}

/// Reinterprets a signed 64-bit integer as its unsigned [0, 2^64-1] value for udiv/urem constant folding.
pub fn xa_air_opt_u64_wrap(n: Val) -> Val {
    if (n < 0) {
        (n + 18446744073709551616i128)
    } else {
        n
    }
}

/// Wraps an unsigned 64-bit value [0, 2^64-1] back into signed two's-complement 64-bit range.
pub fn xa_air_opt_i64_wrap(n: Val) -> Val {
    if (n >= 9223372036854775808i128) {
        (n - 18446744073709551616i128)
    } else {
        n
    }
}

/// Allocates a fresh suffixed SSA or block name that does not collide with existing keys in valtbl.
pub fn xa_air_opt_fresh_var(pfx: Val, id: Val, valtbl: Val) -> Val {
    let cand = concat(pfx, number_to_string(id));
    if ((!valtbl.is_none()) && valtbl.contains_key(cand)) {
        xa_air_opt_fresh_var(pfx, al_wrap((id + 1)), valtbl)
    } else {
        cons(cand, al_wrap((id + 1)))
    }
}

/// Classifies an AIR-L val operand as statically 'k-nil or 'k-non-nil to detect boolean l.select patterns.
pub fn xa_air_opt_val_kind(opnd: Val, def_m: Val) -> Val {
    if (!pairp(opnd)) {
        None
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("imm-nil")) {
            sym("k-nil")
        } else if (al_eq(tag, sym("imm-t")) ||
            al_eq(tag, sym("imm-sym")) ||
            al_eq(tag, sym("imm-i")) ||
            al_eq(tag, sym("imm-f")) ||
            al_eq(tag, sym("imm-str")) ||
            al_eq(tag, sym("imm-data"))) {
            sym("k-non-nil")
        } else if al_eq(tag, sym("var")) {
            let d = def_m.get(nth(1, opnd));
            if d.is_none() {
                None
            } else if al_eq(head(d), sym("const-nil")) {
                sym("k-nil")
            } else if (al_eq(head(d), sym("const-fix")) ||
                al_eq(head(d), sym("const-non-nil")) ||
                al_eq(head(d), sym("fix-word"))) {
                sym("k-non-nil")
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Matches (l.eq v 7) or (l.ne v 7) (either argument order) representing a runtime nil-tag test.
pub fn xa_air_opt_match_eq7_var(opstr: Val, args: Val) -> Val {
    if (((opstr == "l.eq") || (opstr == "l.ne")) &&
        pairp(args) &&
        pairp(tail(args)) &&
        tail(tail(args)).is_none()) {
        let a0 = nth(0, args);
        let a1 = nth(1, args);
        if (al_eq(xa_air_v_op_tag(a0), sym("var")) &&
            al_eq(xa_air_v_op_tag(a1), sym("imm-i")) &&
            (xa_air_v_op_arg1(a1) == 7)) {
            xa_air_v_op_arg1(a0)
        } else if (al_eq(xa_air_v_op_tag(a1), sym("var")) &&
            al_eq(xa_air_v_op_tag(a0), sym("imm-i")) &&
            (xa_air_v_op_arg1(a0) == 7)) {
            xa_air_v_op_arg1(a1)
        } else {
            None
        }
    } else {
        None
    }
}

/// Resolves an AIR-L i64 operand to a known integer constant from 'imm-i or the propagated ci64-m map.
pub fn xa_air_opt_l_op_const_i64(opnd: Val, ci64_m: Val) -> Val {
    if (!pairp(opnd)) {
        None
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("imm-i")) {
            cons(true, nth(1, opnd))
        } else if al_eq(tag, sym("var")) {
            xa_sb_get(nth(1, opnd), ci64_m)
        } else {
            None
        }
    }
}

/// Constant-folds AIR-L binary i64 arithmetic/bitwise/shift ops (61-bit fast path + full 64-bit bitwise/shift).
pub fn xa_air_opt_l_eval_bin(opstr: Val, a: Val, b: Val) -> Val {
    if (!(al_truthy(&(xa_air_l_fixnum_fits(a))) && al_truthy(&(xa_air_l_fixnum_fits(b))))) {
        xa_air_opt_l_eval_bin64(opstr, a, b)
    } else if (opstr == "l.add") {
        let r = (a + b);
        if al_truthy(&(xa_air_l_fixnum_fits(r))) {
            cons(true, r)
        } else {
            None
        }
    } else if (opstr == "l.sub") {
        let r = (a - b);
        if al_truthy(&(xa_air_l_fixnum_fits(r))) {
            cons(true, r)
        } else {
            None
        }
    } else if (opstr == "l.mul") {
        let r = (a * b);
        if al_truthy(&(xa_air_l_fixnum_fits(r))) {
            cons(true, r)
        } else {
            None
        }
    } else if (opstr == "l.and") {
        cons(true, (a & b))
    } else if (opstr == "l.or") {
        cons(true, (a | b))
    } else if (opstr == "l.xor") {
        cons(true, (a ^ b))
    } else if (opstr == "l.sar") {
        cons(true, (a >> ((b & 63) & 63)))
    } else if (opstr == "l.shr") {
        if (a >= 0) {
            cons(true, (a >> ((b & 63) & 63)))
        } else {
            xa_air_opt_l_eval_bin64(opstr, a, b)
        }
    } else if (opstr == "l.shl") {
        let s = (b & 63);
        if (s == 0) {
            cons(true, a)
        } else if (a == 0) {
            cons(true, 0)
        } else if (s > 60) {
            xa_air_opt_l_eval_bin64(opstr, a, b)
        } else {
            let r = (a * xa_air_opt_pow2_val(s, 1));
            if al_truthy(&(xa_air_l_fixnum_fits(r))) {
                cons(true, r)
            } else {
                xa_air_opt_l_eval_bin64(opstr, a, b)
            }
        }
    } else {
        None
    }
}

/// Constant-folds signed and unsigned AIR-L integer comparisons (l.eq..l.uge) on two integer constants.
pub fn xa_air_opt_l_eval_cmp(opstr: Val, a: Val, b: Val) -> Val {
    if (opstr == "l.eq") {
        cons(true, (a == b))
    } else if (opstr == "l.ne") {
        cons(true, (!(a == b)))
    } else if (opstr == "l.lt") {
        cons(true, (a < b))
    } else if (opstr == "l.le") {
        cons(true, (a <= b))
    } else if (opstr == "l.gt") {
        cons(true, (a > b))
    } else if (opstr == "l.ge") {
        cons(true, (a >= b))
    } else if (opstr == "l.ult") {
        cons(true, xa_air_opt_u64_lt(a, b))
    } else if (opstr == "l.ule") {
        cons(true, (if (a == b) { true } else { xa_air_opt_u64_lt(a, b) }))
    } else if (opstr == "l.ugt") {
        cons(true, xa_air_opt_u64_lt(b, a))
    } else if (opstr == "l.uge") {
        cons(true, (if (a == b) { true } else { xa_air_opt_u64_lt(b, a) }))
    } else {
        None
    }
}

/// Returns the static boolean truth value for reflexive integer comparisons (x op x).
pub fn xa_air_opt_l_same_cmp_truth(opstr: Val) -> Val {
    if ((opstr == "l.eq") ||
        (opstr == "l.le") ||
        (opstr == "l.ge") ||
        (opstr == "l.ule") ||
        (opstr == "l.uge")) {
        cons(true, true)
    } else if ((opstr == "l.ne") ||
        (opstr == "l.lt") ||
        (opstr == "l.gt") ||
        (opstr == "l.ult") ||
        (opstr == "l.ugt")) {
        cons(true, None)
    } else {
        None
    }
}

/// Materializes a folded AIR-L b1 constant as (l.eq 0 0) for true or (l.eq 0 1) for false.
pub fn xa_air_opt_l_b1_fold_inst(dsts: Val, src: Val, attrs: Val, truth_p: Val) -> Val {
    let rhs = if al_truthy(&(truth_p)) {
        vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]]
    } else {
        vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 1]]
    };
    xa_air_mk_inst(dsts, "l.eq", rhs, None, src, attrs)
}

/// Recognizes values that have a fixnum fact or are made by l.fix.word, which masks off the tag bits.
pub fn xa_air_opt_l_val_has_fix_p(opnd: Val, valtbl: Val, blocks: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(opnd), sym("var")))) {
        None
    } else {
        let vn = xa_air_v_op_arg1(opnd);
        let ent = xa_air_v_val_entry(vn, valtbl);
        if ent.is_none() {
            None
        } else if al_truthy(&(xa_air_v_has_fact_p(nth(2, ent), "fix"))) {
            true
        } else {
            let op0 = nth(5, ent);
            let op = (if stringp(op0) { op0 } else { op0.to_string() });
            if (op == "l.fix.word") {
                true
            } else {
                if ((op == "h.refine") || (op == "h.check")) {
                    xa_air_v_chain_has_fact_loop(vn, "fix", valtbl, blocks, HashMap::new(), 0)
                } else {
                    None
                }
            }
        }
    }
}

/// Predicate matching the AIR-L binary i64 arithmetic, bitwise, and shift opcodes handled by strength reduction.
pub fn xa_air_opt_l_bin_op_p(opstr: Val) -> Val {
    if ((opstr.len() < 3) || (!(al_at(opstr, 0) == 108))) {
        None
    } else {
        let c2 = al_at(opstr, 2);
        if (c2 == 97) {
            ((opstr == "l.add") || (opstr == "l.and"))
        } else if (c2 == 109) {
            (opstr == "l.mul")
        } else if (c2 == 111) {
            (opstr == "l.or")
        } else if (c2 == 115) {
            ((opstr == "l.sub") || ((opstr == "l.shl") || ((opstr == "l.sar") || (opstr == "l.shr"))))
        } else if (c2 == 120) {
            (opstr == "l.xor")
        } else {
            None
        }
    }
}

/// Predicate matching the ten signed and unsigned AIR-L integer comparison opcodes.
pub fn xa_air_opt_l_cmp_op_p(opstr: Val) -> Val {
    if ((opstr.len() < 3) || (!(al_at(opstr, 0) == 108))) {
        None
    } else {
        let c2 = al_at(opstr, 2);
        if (c2 == 101) {
            (opstr == "l.eq")
        } else if (c2 == 103) {
            ((opstr == "l.gt") || (opstr == "l.ge"))
        } else if (c2 == 108) {
            ((opstr == "l.lt") || (opstr == "l.le"))
        } else if (c2 == 110) {
            (opstr == "l.ne")
        } else if (c2 == 117) {
            ((opstr == "l.ult") || ((opstr == "l.ule") || ((opstr == "l.ugt") || (opstr == "l.uge"))))
        } else {
            None
        }
    }
}

/// Identify comparison results that the native backends already materialize as full-width 0 or 1.
pub fn xa_air_opt_l_cmp_result_p(op: Val, valtbl: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        {
            let def_op = (nth(5, xa_air_v_val_entry(xa_air_v_op_arg1(op), valtbl))).to_string();
            al_or(xa_air_opt_l_cmp_op_p(def_op), || (def_op == "l.fcmp"))
        }
    } else {
        None
    }
}

/// Bypass an SSA count mask at the shift use. AIR reduces every shift count modulo 64,
/// including shifts of narrow integers. Normal DCE handles an otherwise unused mask.
pub fn xa_air_opt_l_unmask_shift_count(op: Val, valtbl: Val, blocks: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(op), sym("var")))) {
        op
    } else {
        let ent = xa_air_v_val_entry(xa_air_v_op_arg1(op), valtbl);
        if (!((nth(5, ent)).to_string() == "l.and")) {
            op
        } else {
            let blk = xa_air_v_blk_at(blocks, nth(3, ent));
            let ins = xa_air_v_inst_at(xa_air_blk_insts(blk), nth(4, ent));
            let args = xa_air_inst_args(ins);
            let a = nth(0, args);
            let b = nth(1, args);
            if (a == vec![sym("imm-i"), 63]) {
                b
            } else if (b == vec![sym("imm-i"), 63]) {
                a
            } else {
                op
            }
        }
    }
}

/// Remove a nearby block from the remaining layout, rebuilding only the short prefix scanned.
pub fn xa_air_opt_remove_nearby_block(ord: Val, bid: Val, budget: Val, prefix: Val) -> Val {
    if (ord.is_none() || (budget == 0)) {
        None
    } else if (head(ord) == bid) {
        cons(true, xa_rev_prepend(prefix, tail(ord)))
    } else {
        xa_air_opt_remove_nearby_block(tail(ord), bid, al_wrap((budget - 1)), cons(head(ord), prefix))
    }
}

/// Recognize a hot single-block loop whose body can fall through to the condition.
/// Leave the exit immediately after the condition so the only loop branch is the backedge.
pub fn xa_air_opt_loop_layout_body(head_2: Val, ord: Val, blks: Val, bmap: Val) -> Val {
    let term = xa_air_blk_term(head_2);
    let args = xa_air_term_args(term);
    let take = nth(1, args);
    if ((xa_air_term_op(term).to_string() == "br") && xa_air_v_op_arg2(take).is_none()) {
        let body_id = bmap.get(xa_air_v_op_arg1(take));
        let exit_id = bmap.get(xa_air_v_op_arg1(nth(2, args)));
        let rest = if (body_id.is_none() || (body_id == 0)) {
            None
        } else {
            xa_air_opt_remove_nearby_block(ord, body_id, 8, None)
        };
        if (pairp(tail(rest)) && (head(tail(rest)) == exit_id)) {
            let body = xa_air_v_blk_at(blks, body_id);
            let attrs = xa_air_blk_attrs(body);
            let back = xa_air_blk_term(body);
            if (xa_air_blk_params(body).is_none() &&
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "cold"))))) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "handler"))))) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "loop-header"))))) &&
                (xa_air_term_op(back).to_string() == "jump") &&
                (xa_air_v_op_arg1(head(xa_air_term_args(back))) == xa_air_blk_name(head_2))) {
                cons(body_id, tail(rest))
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

/// Rotate native block layout while leaving every CFG edge and its copies in place.
/// Record new loop-body alignment in the returned map for the x86-64 emitter.
pub fn xa_air_opt_loop_layout(ord: Val, blks: Val, bmap: Val, acc: Val, align_m: Val) -> Val {
    if ord.is_none() {
        cons(reverse(acc), align_m)
    } else {
        let bid = head(ord);
        let blk = xa_air_v_blk_at(blks, bid);
        let attrs = xa_air_blk_attrs(blk);
        let rot = if ((bid > 0) &&
                pairp(attrs) &&
                al_truthy(&(xa_air_v_has_attr_p(attrs, "loop-header"))) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "cold"))))) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "handler")))))) {
            xa_air_opt_loop_layout_body(blk, tail(ord), blks, bmap)
        } else {
            None
        };
        if rot.is_none() {
            xa_air_opt_loop_layout(tail(ord), blks, bmap, cons(bid, acc), align_m)
        } else {
            let m = (if align_m.is_none() { HashMap::new() } else { align_m });
            xa_air_opt_loop_layout(tail(rot), blks, bmap, cons(bid, cons(head(rot), acc)), map_put(map_put(m, bid, sym("head")), head(rot), sym("body")))
        }
    }
}

/// Checks whether a single fact ("fix" or fixnum-bounded range) proves an i64 value fits in signed 61 bits.
pub fn xa_air_opt_l_fact_fit61_p(f: Val) -> Val {
    if (f == "fix") {
        true
    } else if (pairp(f) && (head(f) == "range") && pairp(tail(f)) && pairp(tail(tail(f)))) {
        if al_truthy(&(xa_air_l_fixnum_fits(nth(1, f)))) {
            xa_air_l_fixnum_fits(nth(2, f))
        } else {
            None
        }
    } else {
        None
    }
}

/// Checks whether any fact in a list proves an i64 value fits in signed 61 bits.
pub fn xa_air_opt_l_facts_fit61_p(flist: Val) -> Val {
    if flist.is_none() {
        None
    } else if al_truthy(&(xa_air_opt_l_fact_fit61_p(head(flist)))) {
        true
    } else {
        xa_air_opt_l_facts_fit61_p(tail(flist))
    }
}

/// Tests whether an i64 operand is provably signed 61-bit so (l.sar (l.shl x 3) 3) can safely fold to x.
pub fn xa_air_opt_l_op_fit61_p(opnd: Val, fit61_m: Val, valtbl: Val) -> Val {
    if (!pairp(opnd)) {
        None
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("imm-i")) {
            xa_air_l_fixnum_fits(nth(1, opnd))
        } else if al_eq(tag, sym("var")) {
            let vn = nth(1, opnd);
            if fit61_m.contains_key(vn) {
                true
            } else {
                xa_air_opt_l_facts_fit61_p(xa_air_v_val_facts(vn, valtbl))
            }
        } else {
            None
        }
    }
}

/// Identifies instructions that may mutate heap memory or trigger GC/calls, invalidating intra-block f64 forwarding.
pub fn xa_air_opt_l_sr_kills_mem_p(ins: Val) -> Val {
    let op = xa_air_inst_op(ins);
    let opstr = op.to_string();
    let info = xa_air_op_info(op);
    if info.is_none() {
        true
    } else {
        let eff = xa_air_opt_inst_eff_with_info(ins, info);
        al_or(
            xa_air_v_any_call_op_p(opstr),
            || (
                (opstr == "h.mv.call") ||
                (
                    (opstr == "l.alloc.fill") ||
                    (
                        (opstr == "l.store") ||
                        (
                            (opstr == "l.storex") ||
                            (
                                (opstr == "l.store.wb") ||
                                (
                                    (opstr == "l.store.rel") ||
                                    (
                                        (opstr == "l.store.sc") ||
                                        (
                                            (opstr == "l.memcpy") ||
                                            (
                                                (opstr == "l.memset") ||
                                                (
                                                    (opstr == "l.tc.store") ||
                                                    (
                                                        (opstr == "v.store") ||
                                                        (
                                                            (opstr == "l.cas") ||
                                                            (
                                                                (opstr == "l.xchg") ||
                                                                (
                                                                    (opstr == "l.xadd") ||
                                                                    (
                                                                        (opstr == "l.sys") ||
                                                                        (
                                                                            (opstr == "h.arena.enter") ||
                                                                            (
                                                                                (opstr == "h.arena.exit") ||
                                                                                (
                                                                                    (opstr == "h.catch.enter") ||
                                                                                    ((opstr == "h.catch.exit") || ((!(opstr == "l.alloc")) && (!((eff & 130) == 0))))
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
}

/// Matches (l.val.bits (l.tag p k)) via def-m and returns tag k so (l.and ... 7) folds to a constant.
pub fn xa_air_opt_l_match_tag_valbits(x_op: Val, def_m: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(x_op), sym("var")))) {
        None
    } else {
        let dx = def_m.get(xa_air_v_op_arg1(x_op));
        if ((!dx.is_none()) &&
            al_eq(head(dx), sym("val-bits")) &&
            al_eq(xa_air_v_op_tag(nth(1, dx)), sym("var"))) {
            let dv = def_m.get(xa_air_v_op_arg1(nth(1, dx)));
            if ((!dv.is_none()) && al_eq(head(dv), sym("tag"))) {
                cons(true, nth(2, dv))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Matches chained wrapping i64 l.add/l.sub with constants via def-m, returning (base-op combined-imm) when signed 32-bit.
pub fn xa_air_opt_l_match_add_imm(opstr: Val, a0: Val, a1: Val, ca: Val, cb: Val, def_m: Val) -> Val {
    if (((opstr == "l.add") || (opstr == "l.sub")) &&
        al_eq(xa_air_v_op_tag(a0), sym("var")) &&
        (!cb.is_none()) &&
        numberp(tail(cb)) &&
        (!f64p(tail(cb)))) {
        let da = def_m.get(xa_air_v_op_arg1(a0));
        if ((!da.is_none()) && al_eq(head(da), sym("add-imm"))) {
            let d1 = nth(2, da);
            let k2 = tail(cb);
            let comb = (if (opstr == "l.add") { (d1 + k2) } else { (d1 - k2) });
            if ((comb >= -2147483648) && (comb <= 2147483647)) {
                vec![nth(1, da), comb]
            } else {
                None
            }
        } else {
            None
        }
    } else if ((opstr == "l.add") &&
        al_eq(xa_air_v_op_tag(a1), sym("var")) &&
        (!ca.is_none()) &&
        numberp(tail(ca)) &&
        (!f64p(tail(ca)))) {
        let db = def_m.get(xa_air_v_op_arg1(a1));
        if ((!db.is_none()) && al_eq(head(db), sym("add-imm"))) {
            let comb = (nth(2, db) + tail(ca));
            if ((comb >= -2147483648) && (comb <= 2147483647)) {
                vec![nth(1, db), comb]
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

/// Matches an f64 l.load against a tracked f64 store to a fresh l.alloc (directly or via l.tag) for box forwarding.
pub fn xa_air_opt_l_match_f64_load(args: Val, valtbl: Val, def_m: Val, fstore_m: Val) -> Val {
    let mops = xa_air_v_mem_operands(args);
    let mty = nth(0, mops);
    let base_op = nth(1, mops);
    let off_op = nth(2, mops);
    if ((mty.is_none() || (mty.to_string() == "f64")) &&
        al_eq(xa_air_v_op_tag(base_op), sym("var")) &&
        al_eq(xa_air_v_op_tag(off_op), sym("imm-i"))) {
        let bname = xa_air_v_op_arg1(base_op);
        let loff = xa_air_v_op_arg1(off_op);
        let dh = fstore_m.get(bname);
        if ((!dh.is_none()) && (loff == head(dh))) {
            tail(dh)
        } else {
            let dv = def_m.get(bname);
            if ((!dv.is_none()) &&
                al_eq(head(dv), sym("tag")) &&
                al_eq(xa_air_v_op_tag(nth(1, dv)), sym("var"))) {
                let th = fstore_m.get(xa_air_v_op_arg1(nth(1, dv)));
                if ((!th.is_none()) && ((loff + nth(2, dv)) == head(th))) {
                    tail(th)
                } else {
                    None
                }
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Tracks a single-entry f64 store to a freshly allocated l.alloc base at a constant offset for load forwarding.
pub fn xa_air_opt_l_update_fstore(args: Val, valtbl: Val, alloc_m: Val) -> Val {
    if alloc_m.is_none() {
        None
    } else {
        let mops = xa_air_v_mem_operands(args);
        let mty = nth(0, mops);
        let base_op = nth(1, mops);
        let off_op = nth(2, mops);
        let val_op = nth(3, mops);
        if ((mty.is_none() || (mty.to_string() == "f64")) &&
            (!val_op.is_none()) &&
            ((xa_air_v_op_type(val_op, valtbl)).to_string() == "f64") &&
            al_eq(xa_air_v_op_tag(base_op), sym("var")) &&
            al_eq(xa_air_v_op_tag(off_op), sym("imm-i")) &&
            alloc_m.contains_key(xa_air_v_op_arg1(base_op))) {
            map_put(HashMap::new(), xa_air_v_op_arg1(base_op), cons(xa_air_v_op_arg1(off_op), val_op))
        } else {
            None
        }
    }
}

/// Records a type-safe copy/immediate replacement in subst and propagates tag0, ci64, def, and fit61 metadata.
pub fn xa_air_opt_l_copy_to_op(d0: Val, rep_op: Val, d0ty: Val, valtbl: Val, tag0_m: Val, ci64_m: Val, def_m: Val, fit61_m: Val, subst: Val) -> Val {
    let is_var = al_eq(xa_air_v_op_tag(rep_op), sym("var"));
    let same_ty = if al_truthy(&(is_var)) {
        ((xa_air_v_op_type(rep_op, valtbl)).to_string() == d0ty)
    } else {
        None
    };
    let is_i64_imm = ((d0ty == "i64") && al_eq(xa_air_v_op_tag(rep_op), sym("imm-i")));
    let is_f64_imm = ((d0ty == "f64") && al_eq(xa_air_v_op_tag(rep_op), sym("imm-f")));
    let can_subst = if al_truthy(&(same_ty)) {
        same_ty
    } else {
        (if al_truthy(&(is_i64_imm)) { is_i64_imm } else { is_f64_imm })
    };
    let nsubst = (if al_truthy(&(can_subst)) { map_put(subst, d0, rep_op) } else { subst });
    let ntag0 = if ((d0ty == "i64") && al_truthy(&(xa_air_opt_l_op_tag0_p(rep_op, tag0_m)))) {
        map_put(tag0_m, d0, true)
    } else {
        tag0_m
    };
    let rc = xa_air_opt_l_op_const_i64(rep_op, ci64_m);
    let nci64 = (if ((d0ty == "i64") && (!rc.is_none())) { map_put(ci64_m, d0, tail(rc)) } else { ci64_m });
    let ndef = if al_truthy(&(is_var)) {
        {
            let d = def_m.get(xa_air_v_op_arg1(rep_op));
            if d.is_none() {
                def_m
            } else {
                map_put(def_m, d0, d)
            }
        }
    } else {
        def_m
    };
    let nfit = if ((d0ty == "i64") && al_truthy(&(xa_air_opt_l_op_fit61_p(rep_op, fit61_m, valtbl)))) {
        map_put(fit61_m, d0, true)
    } else {
        fit61_m
    };
    vec![nsubst, ntag0, nci64, ndef, nfit]
}

/// Strength-reduces unsigned l.udiv/l.urem by constant d>1 into shift/mask (pow2) or Granlund-Montgomery
/// l.umulh multiply-shift sequences (with a - q*d subtraction for remainder).
pub fn xa_air_opt_l_emit_udivrem_sr(is_rem: Val, dsts: Val, a0: Val, d: Val, facts: Val, src: Val, attrs: Val, valtbl: Val, tmp_id: Val, acc: Val) -> Val {
    let p2k = xa_air_opt_u64_pow2_exp(d);
    if (p2k >= 1) {
        let nins = if al_truthy(&(is_rem)) {
            xa_air_mk_inst(dsts, "l.and", vec![a0, vec![sym("imm-i"), (d - 1)]], facts, src, attrs)
        } else {
            xa_air_mk_inst(dsts, "l.shr", vec![a0, vec![sym("imm-i"), p2k]], facts, src, attrs)
        };
        cons(cons(nins, acc), tmp_id)
    } else {
        let lp = xa_air_opt_ceil_log2_pair(d, 2, 1);
        let l = head(lp);
        let p_l = tail(lp);
        let s = al_wrap((l - 1));
        let p_s = al_div(p_l, 2);
        let w64 = 18446744073709551616i128;
        let p64s = (w64 * p_s);
        let r2 = (d - al_mod(p64s, d));
        let nworst = ((w64 - 1) - al_mod(w64, d));
        let use_2op = ((nworst * r2) < p64s);
        let qr = if al_truthy(&(is_rem)) {
            xa_air_opt_fresh_var("_sr_q_", tmp_id, valtbl)
        } else {
            cons(None, tmp_id)
        };
        let qv = head(qr);
        let id1 = tail(qr);
        let q_dsts = (if al_truthy(&(is_rem)) { vec![vec![qv, "i64"]] } else { dsts });
        let q_facts = (if al_truthy(&(is_rem)) { None } else { facts });
        let q_attrs = (if al_truthy(&(is_rem)) { None } else { attrs });
        let qres = if al_truthy(&(use_2op)) {
            {
                let m2 = (al_div(p64s, d) + 1);
                let tr1 = xa_air_opt_fresh_var("_sr_t_", id1, valtbl);
                let t1 = head(tr1);
                let id2 = tail(tr1);
                let i1 = xa_air_mk_inst(vec![vec![t1, "i64"]], "l.umulh", vec![a0, vec![sym("imm-i"), m2]], None, src, None);
                let i2 = xa_air_mk_inst(
                    q_dsts,
                    "l.shr",
                    vec![vec![sym("var"), t1], vec![sym("imm-i"), s]],
                    q_facts,
                    src,
                    q_attrs
                );
                cons(cons(i2, cons(i1, acc)), id2)
            }
        } else {
            {
                let m1 = (al_div((w64 * (p_l - d)), d) + 1);
                let tr1 = xa_air_opt_fresh_var("_sr_t_", id1, valtbl);
                let t1 = head(tr1);
                let tr2 = xa_air_opt_fresh_var("_sr_t_", tail(tr1), valtbl);
                let t2 = head(tr2);
                let tr3 = xa_air_opt_fresh_var("_sr_t_", tail(tr2), valtbl);
                let t3 = head(tr3);
                let tr4 = xa_air_opt_fresh_var("_sr_t_", tail(tr3), valtbl);
                let t4 = head(tr4);
                let id2 = tail(tr4);
                let i1 = xa_air_mk_inst(vec![vec![t1, "i64"]], "l.umulh", vec![a0, vec![sym("imm-i"), m1]], None, src, None);
                let i2 = xa_air_mk_inst(vec![vec![t2, "i64"]], "l.sub", vec![a0, vec![sym("var"), t1]], None, src, None);
                let i3 = xa_air_mk_inst(
                    vec![vec![t3, "i64"]],
                    "l.shr",
                    vec![vec![sym("var"), t2], vec![sym("imm-i"), 1]],
                    None,
                    src,
                    None
                );
                let i4 = xa_air_mk_inst(
                    vec![vec![t4, "i64"]],
                    "l.add",
                    vec![vec![sym("var"), t1], vec![sym("var"), t3]],
                    None,
                    src,
                    None
                );
                let i5 = xa_air_mk_inst(
                    q_dsts,
                    "l.shr",
                    vec![vec![sym("var"), t4], vec![sym("imm-i"), s]],
                    q_facts,
                    src,
                    q_attrs
                );
                cons(cons(i5, cons(i4, cons(i3, cons(i2, cons(i1, acc))))), id2)
            }
        };
        if (!al_truthy(&(is_rem))) {
            qres
        } else {
            let qdr = xa_air_opt_fresh_var("_sr_qd_", tail(qres), valtbl);
            let qd = head(qdr);
            let ir1 = xa_air_mk_inst(
                vec![vec![qd, "i64"]],
                "l.mul",
                vec![vec![sym("var"), qv], vec![sym("imm-i"), d]],
                None,
                src,
                None
            );
            let ir2 = xa_air_mk_inst(dsts, "l.sub", vec![a0, vec![sym("var"), qd]], facts, src, attrs);
            cons(cons(ir2, cons(ir1, head(qres))), tail(qdr))
        }
    }
}

/// Searches for the minimal shift and magic multiplier (s . m) for signed 64-bit division by constant d.
pub fn xa_air_opt_sdiv_magic_loop(d: Val, anc: Val, p: Val, p2: Val) -> Val {
    let r = al_mod(p2, d);
    let e = (d - r);
    if ((p >= 127) || ((e * anc) < p2)) {
        cons(al_wrap((p - 64)), al_div((p2 + e), d))
    } else {
        xa_air_opt_sdiv_magic_loop(d, anc, al_wrap((p + 1)), (p2 * 2))
    }
}

/// Computes Hacker's Delight signed 64-bit division magic parameters for a positive constant divisor.
pub fn xa_air_opt_sdiv_magic(d: Val) -> Val {
    let h = 9223372036854775808i128;
    let anc = ((h - 1) - al_mod(h, d));
    xa_air_opt_sdiv_magic_loop(d, anc, 64, 18446744073709551616i128)
}

/// Truncate-toward-zero signed integer division matching x86-64 idiv semantics for l.sdiv constant folding.
pub fn xa_air_opt_trunc_sdiv(a: Val, d: Val) -> Val {
    if (a >= 0) {
        al_div(a, d)
    } else {
        (0 - al_div((0 - a), d))
    }
}

/// Truncate-toward-zero signed remainder matching x86-64 idiv semantics for l.srem constant folding.
pub fn xa_air_opt_trunc_srem(a: Val, d: Val) -> Val {
    if (a >= 0) {
        al_mod(a, d)
    } else {
        (0 - al_mod((0 - a), d))
    }
}

/// Strength-reduces signed l.sdiv/l.srem by constant d>1 into sign-biased shifts (pow2) or l.mulh plus
/// sign-correction sequences (with a - q*d subtraction for remainder).
pub fn xa_air_opt_l_emit_sdivrem_sr(is_rem: Val, dsts: Val, a0: Val, d: Val, facts: Val, src: Val, attrs: Val, valtbl: Val, tmp_id: Val, acc: Val) -> Val {
    let p2k = xa_air_opt_u64_pow2_exp(d);
    let qr = if al_truthy(&(is_rem)) {
        xa_air_opt_fresh_var("_sr_sq_", tmp_id, valtbl)
    } else {
        cons(None, tmp_id)
    };
    let qv = head(qr);
    let id1 = tail(qr);
    let q_dsts = (if al_truthy(&(is_rem)) { vec![vec![qv, "i64"]] } else { dsts });
    let q_facts = (if al_truthy(&(is_rem)) { None } else { facts });
    let q_attrs = (if al_truthy(&(is_rem)) { None } else { attrs });
    if (p2k >= 1) {
        let qres = if (p2k == 1) {
            {
                let tr1 = xa_air_opt_fresh_var("_sr_st_", id1, valtbl);
                let t1 = head(tr1);
                let tr2 = xa_air_opt_fresh_var("_sr_st_", tail(tr1), valtbl);
                let t2 = head(tr2);
                let id2 = tail(tr2);
                let i1 = xa_air_mk_inst(vec![vec![t1, "i64"]], "l.shr", vec![a0, vec![sym("imm-i"), 63]], None, src, None);
                let i2 = xa_air_mk_inst(vec![vec![t2, "i64"]], "l.add", vec![a0, vec![sym("var"), t1]], None, src, None);
                let i3 = xa_air_mk_inst(
                    q_dsts,
                    "l.sar",
                    vec![vec![sym("var"), t2], vec![sym("imm-i"), 1]],
                    q_facts,
                    src,
                    q_attrs
                );
                cons(cons(i3, cons(i2, cons(i1, acc))), id2)
            }
        } else {
            {
                let tr1 = xa_air_opt_fresh_var("_sr_st_", id1, valtbl);
                let t1 = head(tr1);
                let tr2 = xa_air_opt_fresh_var("_sr_st_", tail(tr1), valtbl);
                let t2 = head(tr2);
                let tr3 = xa_air_opt_fresh_var("_sr_st_", tail(tr2), valtbl);
                let t3 = head(tr3);
                let id2 = tail(tr3);
                let i1 = xa_air_mk_inst(vec![vec![t1, "i64"]], "l.sar", vec![a0, vec![sym("imm-i"), 63]], None, src, None);
                let i2 = xa_air_mk_inst(
                    vec![vec![t2, "i64"]],
                    "l.shr",
                    vec![vec![sym("var"), t1], vec![sym("imm-i"), al_wrap((64 - p2k))]],
                    None,
                    src,
                    None
                );
                let i3 = xa_air_mk_inst(vec![vec![t3, "i64"]], "l.add", vec![a0, vec![sym("var"), t2]], None, src, None);
                let i4 = xa_air_mk_inst(
                    q_dsts,
                    "l.sar",
                    vec![vec![sym("var"), t3], vec![sym("imm-i"), p2k]],
                    q_facts,
                    src,
                    q_attrs
                );
                cons(cons(i4, cons(i3, cons(i2, cons(i1, acc)))), id2)
            }
        };
        if (!al_truthy(&(is_rem))) {
            qres
        } else {
            let qdr = xa_air_opt_fresh_var("_sr_sqd_", tail(qres), valtbl);
            let qd = head(qdr);
            let ir1 = xa_air_mk_inst(
                vec![vec![qd, "i64"]],
                "l.shl",
                vec![vec![sym("var"), qv], vec![sym("imm-i"), p2k]],
                None,
                src,
                None
            );
            let ir2 = xa_air_mk_inst(dsts, "l.sub", vec![a0, vec![sym("var"), qd]], facts, src, attrs);
            cons(cons(ir2, cons(ir1, head(qres))), tail(qdr))
        }
    } else {
        let mg = xa_air_opt_sdiv_magic(d);
        let s = head(mg);
        let ms = xa_air_opt_i64_wrap(tail(mg));
        let tr0 = xa_air_opt_fresh_var("_sr_sm_", id1, valtbl);
        let t0 = head(tr0);
        let id2 = tail(tr0);
        let i0 = xa_air_mk_inst(vec![vec![t0, "i64"]], "l.mulh", vec![a0, vec![sym("imm-i"), ms]], None, src, None);
        let acc0 = cons(i0, acc);
        let fix_pair = if (ms < 0) {
            {
                let tr1 = xa_air_opt_fresh_var("_sr_sm_", id2, valtbl);
                let t1 = head(tr1);
                let ia = xa_air_mk_inst(vec![vec![t1, "i64"]], "l.add", vec![vec![sym("var"), t0], a0], None, src, None);
                vec![t1, cons(ia, acc0), tail(tr1)]
            }
        } else {
            vec![t0, acc0, id2]
        };
        let v1 = nth(0, fix_pair);
        let acc1 = nth(1, fix_pair);
        let id3 = nth(2, fix_pair);
        let sh_pair = if (s > 0) {
            {
                let tr2 = xa_air_opt_fresh_var("_sr_sm_", id3, valtbl);
                let t2 = head(tr2);
                let ish = xa_air_mk_inst(
                    vec![vec![t2, "i64"]],
                    "l.sar",
                    vec![vec![sym("var"), v1], vec![sym("imm-i"), s]],
                    None,
                    src,
                    None
                );
                vec![t2, cons(ish, acc1), tail(tr2)]
            }
        } else {
            vec![v1, acc1, id3]
        };
        let v2 = nth(0, sh_pair);
        let acc2 = nth(1, sh_pair);
        let id4 = nth(2, sh_pair);
        let trs = xa_air_opt_fresh_var("_sr_ss_", id4, valtbl);
        let ts = head(trs);
        let id5 = tail(trs);
        let isgn = xa_air_mk_inst(vec![vec![ts, "i64"]], "l.shr", vec![a0, vec![sym("imm-i"), 63]], None, src, None);
        let iq = xa_air_mk_inst(
            q_dsts,
            "l.add",
            vec![vec![sym("var"), v2], vec![sym("var"), ts]],
            q_facts,
            src,
            q_attrs
        );
        let qres = cons(cons(iq, cons(isgn, acc2)), id5);
        if (!al_truthy(&(is_rem))) {
            qres
        } else {
            let qdr = xa_air_opt_fresh_var("_sr_sqd_", tail(qres), valtbl);
            let qd = head(qdr);
            let ir1 = xa_air_mk_inst(
                vec![vec![qd, "i64"]],
                "l.mul",
                vec![vec![sym("var"), qv], vec![sym("imm-i"), d]],
                None,
                src,
                None
            );
            let ir2 = xa_air_mk_inst(dsts, "l.sub", vec![a0, vec![sym("var"), qd]], facts, src, attrs);
            cons(cons(ir2, cons(ir1, head(qres))), tail(qdr))
        }
    }
}

/// Finds the b1 underlying an i64 zero-extension tested against a bit constant.
pub fn xa_air_opt_l_match_zext_b1(op: Val, a: Val, b: Val, ca: Val, cb: Val, def_m: Val) -> Val {
    if ((op == "l.eq") || (op == "l.ne")) {
        let rhs_const = ((!cb.is_none()) && al_eq(xa_air_v_op_tag(a), sym("var")));
        let lhs_const = ((!ca.is_none()) && al_eq(xa_air_v_op_tag(b), sym("var")));
        let d = (if al_truthy(&(rhs_const)) { def_m.get(xa_air_v_op_arg1(a)) } else { (if al_truthy(&(lhs_const)) { def_m.get(xa_air_v_op_arg1(b)) } else { None }) });
        let k = (if al_truthy(&(rhs_const)) { cb } else { ca });
        if (pairp(d) &&
            al_eq(head(d), sym("zext-b1")) &&
            (!k.is_none()) &&
            ((tail(k) == 0) || (tail(k) == 1))) {
            cons(nth(1, d), al_eq((op == "l.eq"), (tail(k) == 1)))
        } else {
            None
        }
    } else {
        None
    }
}

/// Appends an instruction into the lazy-copied block accumulator, materializing the prefix only on first edit.
pub fn xa_air_opt_l_sr_acc(insts: Val, i: Val, ins: Val, acc: Val, chg: Val, new_chg: Val) -> Val {
    if al_truthy(&(chg)) {
        cons(ins, acc)
    } else if al_truthy(&(new_chg)) {
        cons(ins, xa_air_opt_gvn_prefix(insts, 0, i, None))
    } else {
        None
    }
}

/// Carries tag0 through overflow arithmetic without rewriting the instruction.
// local
fn xa_air_opt_l_sr_overflow(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc_keep: Val, nchg_keep: Val, opstr: Val, args: Val, d0: Val) -> Val {
    let t0_a = xa_air_opt_l_op_tag0_p(nth(0, args), tag0_m);
    let t0_b = xa_air_opt_l_op_tag0_p(nth(1, args), tag0_m);
    let is_t0 = if (opstr == "l.mul.ovf") {
        (if al_truthy(&(t0_a)) { t0_a } else { t0_b })
    } else {
        (if al_truthy(&(t0_a)) { t0_b } else { None })
    };
    let ntag0 = (if al_truthy(&(is_t0)) { map_put(tag0_m, d0, true) } else { tag0_m });
    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
}

/// Intra-block AIR-L strength reduction and simplification: constant folding, algebraic identities, tag0/fit61
/// tracking, val.bits/fix.word and sar/shl round-trips, add/sub reassociation, f64 box forwarding, and div/rem lowering.
pub fn xa_air_opt_l_sr_insts(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext: Val, tmp_id: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![
            (if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }),
            tag0_m,
            ci64_m,
            cb1_m,
            not_b1_m,
            def_m,
            subst,
            nth(0, ext),
            tmp_id,
            chg,
            ((!(nth(1, ext)).is_none()) && (nth(1, ext)).contains_key("__hcase__"))
        ]
    } else {
        let orig = al_vec_ref(insts, i);
        let ins = (if (subst.len() == 0) { orig } else { xa_air_opt_subst_inst(orig, subst) });
        let sub_chg = (!(al_eq(ins, orig)));
        let dsts = xa_air_inst_dsts(ins);
        let iop = xa_air_inst_op(ins);
        let iargs = xa_air_inst_args(ins);
        let ifacts = xa_air_inst_facts(ins);
        let isrc = xa_air_inst_src(ins);
        let iattrs = xa_air_inst_attrs(ins);
        let d0 = (if pairp(dsts) { xa_air_v_dst_name(head(dsts)) } else { None });
        let fit61_m = nth(0, ext);
        let alloc_m = nth(1, ext);
        let fstore_m = nth(2, ext);
        if (!stringp(d0)) {
            xa_air_opt_l_sr_void_inst(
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
        } else {
            let op = iop;
            let opstr = (if stringp(op) { op } else { op.to_string() });
            let olen = opstr.len();
            let c0 = (if (olen >= 3) { al_at(opstr, 0) } else { 0 });
            let c2 = (if (olen >= 3) { al_at(opstr, 2) } else { 0 });
            let args0 = iargs;
            let count0 = if ((c0 == 108) && (c2 == 115) && ((opstr == "l.shl") || (opstr == "l.shr") || (opstr == "l.sar"))) {
                nth(1, args0)
            } else {
                None
            };
            let count1 = (if count0.is_none() { None } else { xa_air_opt_l_unmask_shift_count(count0, valtbl, blocks) });
            let args = if al_eq(count0, count1) {
                args0
            } else {
                vec![head(args0), xa_air_opt_subst_op(count1, subst)]
            };
            let facts = ifacts;
            let attrs = iattrs;
            let sub_chg_2 = (if al_truthy(&(sub_chg)) { sub_chg } else { (!(al_eq(args, args0))) });
            let ins_2 = (if al_eq(args, args0) { ins } else { xa_air_mk_inst(dsts, op, args, facts, isrc, attrs) });
            let fstore1 = if ((!fstore_m.is_none()) && al_truthy(&(xa_air_opt_l_sr_kills_mem_p(ins_2)))) {
                None
            } else {
                fstore_m
            };
            let ext1 = (if al_eq(fstore1, fstore_m) { ext } else { vec![fit61_m, alloc_m, fstore1] });
            let acc_keep = xa_air_opt_l_sr_acc(insts, i, ins_2, acc, chg, sub_chg_2);
            let nchg_keep = (if al_truthy(&(chg)) { chg } else { sub_chg_2 });
            if (c0 == 104) {
                xa_air_opt_l_sr_high(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, op, opstr, c2, args, facts, isrc, attrs, ins_2, sub_chg_2, fit61_m, alloc_m, fstore1)
            } else if (!(c0 == 108)) {
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
            } else if ((c2 == 118) && (opstr == "l.val.bits") && pairp(args)) {
                xa_air_opt_l_sr_val_bits(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, args, facts, isrc, attrs, ins_2, fit61_m, alloc_m, fstore1)
            } else if ((c2 == 102) && (opstr == "l.fix.word") && pairp(args)) {
                xa_air_opt_l_sr_fix_word(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, op, args, facts, isrc, attrs, ins_2, sub_chg_2, fit61_m)
            } else if ((c2 == 97) && (opstr == "l.alloc")) {
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, vec![
                    fit61_m,
                    map_put((if alloc_m.is_none() { HashMap::new() } else { alloc_m }), d0, true),
                    fstore1
                ], tmp_id, acc_keep, nchg_keep)
            } else if ((c2 == 116) &&
                (opstr == "l.tag") &&
                pairp(args) &&
                pairp(tail(args)) &&
                al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))) {
                let ndef = map_put(def_m, d0, vec![sym("tag"), nth(0, args), xa_air_v_op_arg1(nth(1, args))]);
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
            } else if ((c2 == 108) &&
                (opstr == "l.load") &&
                (!fstore1.is_none()) &&
                (xa_air_v_dst_type(head(dsts)).to_string() == "f64") &&
                pairp(args)) {
                xa_air_opt_l_sr_f64_load(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, args, ins_2, fit61_m, fstore1)
            } else if ((c2 == 108) &&
                (opstr == "l.load") &&
                al_truthy(&(xa_air_v_type_is_p(xa_air_v_dst_type(head(dsts)), "i64"))) &&
                pairp(tail(tail(args))) &&
                al_truthy(&(xa_air_opt_l_sr_len_load_fit61_p(args, valtbl)))) {
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, vec![map_put(fit61_m, d0, true), alloc_m, fstore1], tmp_id, acc_keep, nchg_keep)
            } else if ((c2 == 108) && (opstr == "l.loadx") && pairp(args)) {
                let lxf = xa_air_opt_l_fold_loadx_inst(dsts, args, facts, isrc, attrs, ci64_m);
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, (if lxf.is_none() { acc_keep } else { xa_air_opt_l_sr_acc(insts, i, lxf, acc, chg, true) }), (if al_truthy(&(nchg_keep)) { nchg_keep } else { (!lxf.is_none()) }))
            } else if ((c2 == 117) &&
                (xa_air_v_dst_type(head(dsts)).to_string() == "i64") &&
                ((opstr == "l.udiv") || (opstr == "l.urem")) &&
                pairp(args) &&
                pairp(tail(args)) &&
                ((xa_air_v_op_type(nth(0, args), valtbl)).to_string() == "i64")) {
                xa_air_opt_l_sr_unsigned_divrem(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, args, facts, isrc, attrs, fit61_m, alloc_m, fstore1)
            } else if ((c2 == 115) &&
                (xa_air_v_dst_type(head(dsts)).to_string() == "i64") &&
                ((opstr == "l.sdiv") || (opstr == "l.srem")) &&
                pairp(args) &&
                pairp(tail(args)) &&
                ((xa_air_v_op_type(nth(0, args), valtbl)).to_string() == "i64")) {
                xa_air_opt_l_sr_signed_divrem(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, args, facts, isrc, attrs, fit61_m, alloc_m, fstore1)
            } else if ((xa_air_v_dst_type(head(dsts)).to_string() == "i64") &&
                pairp(args) &&
                pairp(tail(args)) &&
                al_truthy(&(xa_air_opt_l_bin_op_p(opstr)))) {
                xa_air_opt_l_sr_binop(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, args, facts, isrc, attrs, ins_2, fit61_m, alloc_m, fstore1)
            } else if (((opstr == "l.add.ovf") || (opstr == "l.sub.ovf") || (opstr == "l.mul.ovf")) &&
                pairp(args) &&
                pairp(tail(args))) {
                xa_air_opt_l_sr_overflow(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep, opstr, args, d0)
            } else if (pairp(args) && pairp(tail(args)) && al_truthy(&(xa_air_opt_l_cmp_op_p(opstr)))) {
                xa_air_opt_l_sr_compare(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, args, isrc, attrs, ins_2, fit61_m)
            } else if ((c2 == 115) &&
                (opstr == "l.select") &&
                pairp(args) &&
                pairp(tail(args)) &&
                pairp(tail(tail(args)))) {
                xa_air_opt_l_sr_select(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, args, ins_2, fit61_m, alloc_m, fstore1)
            } else if ((c2 == 122) &&
                (opstr == "l.zext") &&
                (xa_air_v_dst_type(head(dsts)).to_string() == "i64") &&
                pairp(args)) {
                xa_air_opt_l_sr_zext(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, args, facts, isrc, attrs, fit61_m, alloc_m, fstore1)
            } else if ((c2 == 115) &&
                (opstr == "l.sext") &&
                (xa_air_v_dst_type(head(dsts)).to_string() == "i64") &&
                pairp(args)) {
                xa_air_opt_l_sr_sext(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep, d0, args, fit61_m, alloc_m, fstore1)
            } else if ((xa_air_v_dst_type(head(dsts)).to_string() == "i64") &&
                pairp(args) &&
                ((opstr == "l.ctz") || (opstr == "l.not"))) {
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, map_put(def_m, d0, vec![(if (opstr == "l.ctz") { sym("ctz") } else { sym("not") }), nth(0, args)]), subst, ext1, tmp_id, acc_keep, nchg_keep)
            } else {
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
            }
        }
    }
}

/// Records high-level constant definitions and marks blocks containing h.case.
// local
fn xa_air_opt_l_sr_high(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc: Val, chg: Val, acc_keep: Val, nchg_keep: Val, d0: Val, dsts: Val, op: Val, opstr: Val, c2: Val, args: Val, facts: Val, isrc: Val, attrs: Val, ins: Val, sub_chg: Val, fit61_m: Val, alloc_m: Val, fstore1: Val) -> Val {
    if ((c2 == 99) && (opstr == "h.const") && pairp(args)) {
        let a0 = nth(0, args);
        let atag = xa_air_v_op_tag(a0);
        if (al_eq(atag, sym("imm-i")) && al_truthy(&(xa_air_l_fixnum_fits(xa_air_v_op_arg1(a0))))) {
            let nval = xa_air_v_op_arg1(a0);
            let nfacts = xa_air_opt_facts_add(facts, "fix");
            let fchg = (!(nfacts == facts));
            let nins = (if al_truthy(&(fchg)) { xa_air_mk_inst(dsts, op, args, nfacts, isrc, attrs) } else { ins });
            let ndef = map_put(def_m, d0, vec![sym("const-fix"), nval]);
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, (if al_truthy(&(sub_chg)) { sub_chg } else { fchg })), (if al_truthy(&(nchg_keep)) { nchg_keep } else { fchg }))
        } else if al_eq(atag, sym("imm-nil")) {
            let ndef = map_put(def_m, d0, vec![sym("const-nil")]);
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
        } else if (al_eq(atag, sym("imm-t")) ||
            al_eq(atag, sym("imm-sym")) ||
            al_eq(atag, sym("imm-i")) ||
            al_eq(atag, sym("imm-f")) ||
            al_eq(atag, sym("imm-str")) ||
            al_eq(atag, sym("imm-data"))) {
            let ndef = map_put(def_m, d0, vec![sym("const-non-nil")]);
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
        } else {
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
        }
    } else if ((c2 == 99) && (opstr == "h.case")) {
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, vec![
            fit61_m,
            map_put((if alloc_m.is_none() { HashMap::new() } else { alloc_m }), "__hcase__", true),
            fstore1
        ], tmp_id, acc_keep, nchg_keep)
    } else {
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
    }
}

/// Folds fixnum and nil bit patterns and records facts for remaining l.val.bits.
// local
fn xa_air_opt_l_sr_val_bits(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc: Val, chg: Val, acc_keep: Val, nchg_keep: Val, d0: Val, dsts: Val, args: Val, facts: Val, isrc: Val, attrs: Val, ins: Val, fit61_m: Val, alloc_m: Val, fstore1: Val) -> Val {
    let a0 = nth(0, args);
    let a0_is_var = al_eq(xa_air_v_op_tag(a0), sym("var"));
    let d = (if al_truthy(&(a0_is_var)) { def_m.get(xa_air_v_op_arg1(a0)) } else { None });
    if ((!d.is_none()) && al_eq(head(d), sym("fix-word"))) {
        let w_op = nth(1, d);
        if al_truthy(&(xa_air_opt_l_op_tag0_p(w_op, tag0_m))) {
            let cr = xa_air_opt_l_copy_to_op(d0, w_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
            let next = vec![nth(4, cr), alloc_m, fstore1];
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), next, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true), true)
        } else {
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, map_put(tag0_m, d0, true), ci64_m, cb1_m, not_b1_m, map_put(def_m, d0, vec![sym("val-bits"), a0]), subst, ext1, tmp_id, acc_keep, nchg_keep)
        }
    } else if ((!d.is_none()) && al_eq(head(d), sym("const-fix"))) {
        let w = (nth(1, d) * 8);
        let nins = xa_air_mk_inst(
            dsts,
            "l.add",
            vec![vec![sym("imm-i"), w], vec![sym("imm-i"), 0]],
            facts,
            isrc,
            attrs
        );
        let nsubst = map_put(subst, d0, vec![sym("imm-i"), w]);
        let nci64 = map_put(ci64_m, d0, w);
        let ntag0 = map_put(tag0_m, d0, true);
        let nfit = (if al_truthy(&(xa_air_l_fixnum_fits(w))) { map_put(fit61_m, d0, true) } else { fit61_m });
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
    } else if (al_eq(xa_air_v_op_tag(a0), sym("imm-nil")) ||
        ((!d.is_none()) && al_eq(head(d), sym("const-nil")))) {
        let nins = xa_air_mk_inst(
            dsts,
            "l.add",
            vec![vec![sym("imm-i"), 7], vec![sym("imm-i"), 0]],
            facts,
            isrc,
            attrs
        );
        let nsubst = map_put(subst, d0, vec![sym("imm-i"), 7]);
        let nci64 = map_put(ci64_m, d0, 7);
        let nfit = map_put(fit61_m, d0, true);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
    } else if al_truthy(&(xa_air_opt_l_val_has_fix_p(a0, valtbl, blocks))) {
        let ntag0 = map_put(tag0_m, d0, true);
        let ndef = map_put(def_m, d0, vec![sym("val-bits"), a0]);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
    } else {
        let ndef = map_put(def_m, d0, vec![sym("val-bits"), a0]);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
    }
}

/// Cancels a proven fixnum bit round-trip or records the l.fix.word definition.
// local
fn xa_air_opt_l_sr_fix_word(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc: Val, chg: Val, acc_keep: Val, nchg_keep: Val, d0: Val, dsts: Val, op: Val, args: Val, facts: Val, isrc: Val, attrs: Val, ins: Val, sub_chg: Val, fit61_m: Val) -> Val {
    let a0 = nth(0, args);
    let a0_is_var = al_eq(xa_air_v_op_tag(a0), sym("var"));
    let d = (if al_truthy(&(a0_is_var)) { def_m.get(xa_air_v_op_arg1(a0)) } else { None });
    if ((!d.is_none()) &&
        al_eq(head(d), sym("val-bits")) &&
        al_truthy(&(xa_air_opt_l_val_has_fix_p(nth(1, d), valtbl, blocks)))) {
        let x_op = nth(1, d);
        let cr = xa_air_opt_l_copy_to_op(d0, x_op, "val", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true), true)
    } else if al_truthy(&(xa_air_opt_l_op_tag0_p(a0, tag0_m))) {
        let has_t0 = xa_air_opt_tags_has_p(attrs, "tag0");
        let nattrs = (if al_truthy(&(has_t0)) { attrs } else { xa_air_opt_attrs_set(attrs, "tag0", true) });
        let nins = (if al_truthy(&(has_t0)) { ins } else { xa_air_mk_inst(dsts, op, args, facts, isrc, nattrs) });
        let ndef = map_put(def_m, d0, vec![sym("fix-word"), a0]);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, (if al_truthy(&(sub_chg)) { sub_chg } else { (!al_truthy(&(has_t0))) })), (if al_truthy(&(nchg_keep)) { nchg_keep } else { (!al_truthy(&(has_t0))) }))
    } else {
        let ndef = map_put(def_m, d0, vec![sym("fix-word"), a0]);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, acc_keep, nchg_keep)
    }
}

/// Forwards a tracked f64 box store to a matching load when available.
// local
fn xa_air_opt_l_sr_f64_load(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc: Val, chg: Val, acc_keep: Val, nchg_keep: Val, d0: Val, args: Val, ins: Val, fit61_m: Val, fstore1: Val) -> Val {
    let fwd = xa_air_opt_l_match_f64_load(args, valtbl, def_m, fstore1);
    if fwd.is_none() {
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
    } else {
        let cr = xa_air_opt_l_copy_to_op(d0, fwd, "f64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true), true)
    }
}

/// Folds or lowers unsigned division and remainder by supported positive constants.
// local
fn xa_air_opt_l_sr_unsigned_divrem(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc: Val, chg: Val, acc_keep: Val, nchg_keep: Val, d0: Val, dsts: Val, opstr: Val, args: Val, facts: Val, isrc: Val, attrs: Val, fit61_m: Val, alloc_m: Val, fstore1: Val) -> Val {
    let a0 = nth(0, args);
    let a1 = nth(1, args);
    let ca = xa_air_opt_l_op_const_i64(a0, ci64_m);
    let cb = xa_air_opt_l_op_const_i64(a1, ci64_m);
    let d = (if cb.is_none() { None } else { tail(cb) });
    let d_ok = ((!d.is_none()) && (numberp(d) && ((!f64p(d)) && ((d > 0) && (d < 18446744073709551616i128)))));
    let is_rem = (opstr == "l.urem");
    if (!al_truthy(&(d_ok))) {
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
    } else if ((!ca.is_none()) &&
        numberp(tail(ca)) &&
        (!f64p(tail(ca))) &&
        (xa_air_opt_u64_wrap(tail(ca)) >= 0) &&
        (xa_air_opt_u64_wrap(tail(ca)) < 18446744073709551616i128)) {
        let ua = xa_air_opt_u64_wrap(tail(ca));
        let urv = (if al_truthy(&(is_rem)) { al_mod(ua, d) } else { al_div(ua, d) });
        let rv = xa_air_opt_i64_wrap(urv);
        let nins = xa_air_mk_inst(
            dsts,
            "l.add",
            vec![vec![sym("imm-i"), rv], vec![sym("imm-i"), 0]],
            facts,
            isrc,
            attrs
        );
        let nsubst = map_put(subst, d0, vec![sym("imm-i"), rv]);
        let nci64 = map_put(ci64_m, d0, rv);
        let ntag0 = (if (al_mod(rv, 8) == 0) { map_put(tag0_m, d0, true) } else { tag0_m });
        let nfit = (if al_truthy(&(xa_air_l_fixnum_fits(rv))) { map_put(fit61_m, d0, true) } else { fit61_m });
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
    } else if (d == 1) {
        if al_truthy(&(is_rem)) {
            let nins = xa_air_mk_inst(
                dsts,
                "l.add",
                vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]],
                facts,
                isrc,
                attrs
            );
            let nsubst = map_put(subst, d0, vec![sym("imm-i"), 0]);
            let nci64 = map_put(ci64_m, d0, 0);
            let ntag0 = map_put(tag0_m, d0, true);
            let nfit = map_put(fit61_m, d0, true);
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
        } else {
            let nins = xa_air_mk_inst(dsts, "l.add", vec![a0, vec![sym("imm-i"), 0]], facts, isrc, attrs);
            let cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
        }
    } else {
        let acc0 = (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) });
        let sr = xa_air_opt_l_emit_udivrem_sr(is_rem, dsts, a0, d, facts, isrc, attrs, valtbl, tmp_id, acc0);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tail(sr), head(sr), true)
    }
}

/// Folds or lowers signed division and remainder by supported positive constants.
// local
fn xa_air_opt_l_sr_signed_divrem(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc: Val, chg: Val, acc_keep: Val, nchg_keep: Val, d0: Val, dsts: Val, opstr: Val, args: Val, facts: Val, isrc: Val, attrs: Val, fit61_m: Val, alloc_m: Val, fstore1: Val) -> Val {
    let a0 = nth(0, args);
    let a1 = nth(1, args);
    let ca = xa_air_opt_l_op_const_i64(a0, ci64_m);
    let cb = xa_air_opt_l_op_const_i64(a1, ci64_m);
    let d = (if cb.is_none() { None } else { xa_air_opt_i64_wrap(tail(cb)) });
    let d_ok = ((!d.is_none()) && (numberp(d) && ((!f64p(d)) && ((d > 0) && (d < 9223372036854775808i128)))));
    let is_rem = (opstr == "l.srem");
    if (!al_truthy(&(d_ok))) {
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
    } else if ((!ca.is_none()) && numberp(tail(ca)) && (!f64p(tail(ca)))) {
        let sa = xa_air_opt_i64_wrap(tail(ca));
        let rv = (if al_truthy(&(is_rem)) { xa_air_opt_trunc_srem(sa, d) } else { xa_air_opt_trunc_sdiv(sa, d) });
        let nins = xa_air_mk_inst(
            dsts,
            "l.add",
            vec![vec![sym("imm-i"), rv], vec![sym("imm-i"), 0]],
            facts,
            isrc,
            attrs
        );
        let nsubst = map_put(subst, d0, vec![sym("imm-i"), rv]);
        let nci64 = map_put(ci64_m, d0, rv);
        let ntag0 = (if (al_mod(rv, 8) == 0) { map_put(tag0_m, d0, true) } else { tag0_m });
        let nfit = (if al_truthy(&(xa_air_l_fixnum_fits(rv))) { map_put(fit61_m, d0, true) } else { fit61_m });
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
    } else if (d == 1) {
        if al_truthy(&(is_rem)) {
            let nins = xa_air_mk_inst(
                dsts,
                "l.add",
                vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]],
                facts,
                isrc,
                attrs
            );
            let nsubst = map_put(subst, d0, vec![sym("imm-i"), 0]);
            let nci64 = map_put(ci64_m, d0, 0);
            let ntag0 = map_put(tag0_m, d0, true);
            let nfit = map_put(fit61_m, d0, true);
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
        } else {
            let nins = xa_air_mk_inst(dsts, "l.add", vec![a0, vec![sym("imm-i"), 0]], facts, isrc, attrs);
            let cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
        }
    } else {
        let acc0 = (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) });
        let sr = xa_air_opt_l_emit_sdivrem_sr(is_rem, dsts, a0, d, facts, isrc, attrs, valtbl, tmp_id, acc0);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tail(sr), head(sr), true)
    }
}

/// Tracks tag0, defining operations, and fit61 on binops left unchanged.
// local
fn xa_air_opt_l_sr_binop_facts(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc_keep: Val, nchg_keep: Val, d0: Val, opstr: Val, fit61_m: Val, alloc_m: Val, fstore1: Val, a0: Val, a1: Val, ca: Val, cb: Val) -> Val {
    let is_t0 = (if (opstr == "l.shl") { al_or(
        if (!cb.is_none()) {
            (if al_truthy(&(xa_air_l_fixnum_fits(tail(cb)))) { ((tail(cb) & 63) >= 3) } else { None })
        } else {
            None
        },
        || xa_air_opt_l_op_tag0_p(a0, tag0_m)
    ) } else { (if ((opstr == "l.mul") || (opstr == "l.and")) { al_or(
        xa_air_opt_l_op_tag0_p(a0, tag0_m),
        || al_or(
            xa_air_opt_l_op_tag0_p(a1, tag0_m),
            || (
                ((!ca.is_none()) && (al_mod(tail(ca), 8) == 0)) ||
                ((!cb.is_none()) && (al_mod(tail(cb), 8) == 0))
            )
        )
    ) } else { (if ((opstr == "l.add") || (opstr == "l.sub") || (opstr == "l.or") || (opstr == "l.xor")) { if al_truthy(&(xa_air_opt_l_op_tag0_p(a0, tag0_m))) {
        xa_air_opt_l_op_tag0_p(a1, tag0_m)
    } else {
        None
    } } else { None }) }) });
    let ntag0 = (if al_truthy(&(is_t0)) { map_put(tag0_m, d0, true) } else { tag0_m });
    let ndef = (if ((opstr == "l.shl") && (!cb.is_none()) && al_truthy(&(xa_air_l_fixnum_fits(tail(cb))))) { {
        let sh = (tail(cb) & 63);
        if (sh == 3) {
            map_put(map_put(def_m, d0, vec![sym("shl"), a0, sh]), "!s3!", true)
        } else {
            map_put(def_m, d0, vec![sym("shl"), a0, sh])
        }
    } } else { (if ((opstr == "l.add") &&
        al_eq(xa_air_v_op_tag(a0), sym("var")) &&
        (!cb.is_none()) &&
        numberp(tail(cb)) &&
        (!f64p(tail(cb))) &&
        ((xa_air_v_op_type(a0, valtbl)).to_string() == "i64")) { map_put(def_m, d0, vec![sym("add-imm"), a0, tail(cb)]) } else { (if ((opstr == "l.add") &&
        al_eq(xa_air_v_op_tag(a1), sym("var")) &&
        (!ca.is_none()) &&
        numberp(tail(ca)) &&
        (!f64p(tail(ca))) &&
        ((xa_air_v_op_type(a1, valtbl)).to_string() == "i64")) { map_put(def_m, d0, vec![sym("add-imm"), a1, tail(ca)]) } else { (if ((opstr == "l.sub") &&
        al_eq(xa_air_v_op_tag(a0), sym("var")) &&
        (!cb.is_none()) &&
        numberp(tail(cb)) &&
        (!f64p(tail(cb))) &&
        ((xa_air_v_op_type(a0, valtbl)).to_string() == "i64")) { map_put(def_m, d0, vec![sym("add-imm"), a0, (0 - tail(cb))]) } else { xa_air_opt_l_sr_record_bit_def(def_m, d0, opstr, a0, a1, ca, cb, valtbl) }) }) }) });
    let is_f61 = (if (opstr == "l.sar") { if (!cb.is_none()) {
        (if al_truthy(&(xa_air_l_fixnum_fits(tail(cb)))) { ((tail(cb) & 63) >= 3) } else { None })
    } else {
        None
    } } else { (if (opstr == "l.shr") { if (!cb.is_none()) {
        (if al_truthy(&(xa_air_l_fixnum_fits(tail(cb)))) { ((tail(cb) & 63) >= 4) } else { None })
    } else {
        None
    } } else { (if (opstr == "l.and") { if ((!ca.is_none()) && (tail(ca) >= 0) && (tail(ca) <= 1152921504606846975)) {
        true
    } else {
        if ((!cb.is_none()) && (tail(cb) >= 0) && (tail(cb) <= 1152921504606846975)) {
            true
        } else {
            if al_truthy(&(xa_air_opt_l_op_fit61_p(a0, fit61_m, valtbl))) {
                xa_air_opt_l_op_fit61_p(a1, fit61_m, valtbl)
            } else {
                None
            }
        }
    } } else { (if ((opstr == "l.or") || (opstr == "l.xor")) { if al_truthy(&(xa_air_opt_l_op_fit61_p(a0, fit61_m, valtbl))) {
        xa_air_opt_l_op_fit61_p(a1, fit61_m, valtbl)
    } else {
        None
    } } else { None }) }) }) });
    let nfit = (if al_truthy(&(is_f61)) { map_put(fit61_m, d0, true) } else { fit61_m });
    let next = (if al_eq(nfit, fit61_m) { ext1 } else { vec![nfit, alloc_m, fstore1] });
    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, next, tmp_id, acc_keep, nchg_keep)
}

/// Applies tag and shift rewrites before falling back to binop fact tracking.
// local
fn xa_air_opt_l_sr_binop_bits(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc: Val, chg: Val, acc_keep: Val, nchg_keep: Val, d0: Val, dsts: Val, opstr: Val, facts: Val, isrc: Val, attrs: Val, ins: Val, fit61_m: Val, alloc_m: Val, fstore1: Val, a0: Val, a1: Val, ca: Val, cb: Val) -> Val {
    if ((opstr == "l.and") &&
        (((!cb.is_none()) && (tail(cb) == 7) && (!(xa_air_opt_l_match_tag_valbits(a0, def_m)).is_none())) ||
            ((!ca.is_none()) && (tail(ca) == 7) && (!(xa_air_opt_l_match_tag_valbits(a1, def_m)).is_none())))) {
        let tv = if ((!cb.is_none()) && (tail(cb) == 7)) {
            xa_air_opt_l_match_tag_valbits(a0, def_m)
        } else {
            xa_air_opt_l_match_tag_valbits(a1, def_m)
        };
        let rv = tail(tv);
        let nins = xa_air_mk_inst(
            dsts,
            "l.add",
            vec![vec![sym("imm-i"), rv], vec![sym("imm-i"), 0]],
            facts,
            isrc,
            attrs
        );
        let nsubst = map_put(subst, d0, vec![sym("imm-i"), rv]);
        let nci64 = map_put(ci64_m, d0, rv);
        let nfit = map_put(fit61_m, d0, true);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
    } else if ((opstr == "l.and") &&
        (((!cb.is_none()) &&
                (tail(cb) >= 0) &&
                (tail(cb) <= 7) &&
                al_truthy(&(xa_air_opt_l_op_tag0_p(a0, tag0_m)))) ||
            ((!ca.is_none()) &&
                (tail(ca) >= 0) &&
                (tail(ca) <= 7) &&
                al_truthy(&(xa_air_opt_l_op_tag0_p(a1, tag0_m)))))) {
        let nins = xa_air_mk_inst(
            dsts,
            "l.add",
            vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]],
            facts,
            isrc,
            attrs
        );
        let nsubst = map_put(subst, d0, vec![sym("imm-i"), 0]);
        let nci64 = map_put(ci64_m, d0, 0);
        let ntag0 = map_put(tag0_m, d0, true);
        let nfit = map_put(fit61_m, d0, true);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
    } else if ((opstr == "l.sar") &&
        (!cb.is_none()) &&
        (tail(cb) == 3) &&
        al_eq(xa_air_v_op_tag(a0), sym("var")) &&
        al_truthy(&({
            let da0 = def_m.get(xa_air_v_op_arg1(a0));
            if (!da0.is_none()) {
                if al_eq(head(da0), sym("shl")) {
                    (if (nth(2, da0) == 3) { xa_air_opt_l_op_fit61_p(nth(1, da0), fit61_m, valtbl) } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        }))) {
        let x_op = nth(1, def_m.get(xa_air_v_op_arg1(a0)));
        let cr = xa_air_opt_l_copy_to_op(d0, x_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true), true)
    } else if ((opstr == "l.mul") &&
        (((!cb.is_none()) && (xa_air_opt_pow2_exp(tail(cb)) >= 1)) ||
            ((!ca.is_none()) && (xa_air_opt_pow2_exp(tail(ca)) >= 1)))) {
        let right_p = ((!cb.is_none()) && (xa_air_opt_pow2_exp(tail(cb)) >= 1));
        let x_op = (if al_truthy(&(right_p)) { a0 } else { a1 });
        let k = xa_air_opt_pow2_exp((if al_truthy(&(right_p)) { tail(cb) } else { tail(ca) }));
        let nins = xa_air_mk_inst(dsts, "l.shl", vec![x_op, vec![sym("imm-i"), k]], facts, isrc, attrs);
        let is_t0 = (if (k >= 3) { true } else { xa_air_opt_l_op_tag0_p(x_op, tag0_m) });
        let ntag0 = (if al_truthy(&(is_t0)) { map_put(tag0_m, d0, true) } else { tag0_m });
        let ndef = map_put(def_m, d0, vec![sym("shl"), x_op, k]);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
    } else if (!(xa_air_opt_l_match_mul_k(opstr, a0, a1, ca, cb, def_m, tag0_m)).is_none()) {
        xa_air_opt_l_sr_mul_k(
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
    } else if (!(xa_air_opt_l_match_bit_reassoc(opstr, a0, a1, ca, cb, def_m, tag0_m)).is_none()) {
        let br = xa_air_opt_l_match_bit_reassoc(opstr, a0, a1, ca, cb, def_m, tag0_m);
        let bk = head(br);
        let bx = nth(1, br);
        let bv = nth(2, br);
        if al_eq(bk, sym("const")) {
            let nins = xa_air_mk_inst(
                dsts,
                "l.add",
                vec![vec![sym("imm-i"), bv], vec![sym("imm-i"), 0]],
                facts,
                isrc,
                attrs
            );
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, (if (al_mod(bv, 8) == 0) { map_put(tag0_m, d0, true) } else { tag0_m }), map_put(ci64_m, d0, bv), cb1_m, not_b1_m, def_m, map_put(subst, d0, vec![sym("imm-i"), bv]), vec![
                (if al_truthy(&(xa_air_l_fixnum_fits(bv))) { map_put(fit61_m, d0, true) } else { fit61_m }),
                alloc_m,
                fstore1
            ], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
        } else if al_eq(bk, sym("copy")) {
            let cr = xa_air_opt_l_copy_to_op(d0, bx, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true), true)
        } else {
            let nins = xa_air_mk_inst(dsts, opstr, vec![bx, vec![sym("imm-i"), bv]], facts, isrc, attrs);
            let ndef = xa_air_opt_l_sr_record_bit_def(
                def_m,
                d0,
                opstr,
                bx,
                vec![sym("imm-i"), bv],
                None,
                cons(true, bv),
                valtbl
            );
            let nt0 = if (((opstr == "l.shl") && (bv >= 3)) || ((opstr == "l.and") && (al_mod(bv, 8) == 0))) {
                map_put(tag0_m, d0, true)
            } else {
                tag0_m
            };
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nt0, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
        }
    } else if (!(xa_air_opt_l_match_ctz_bit(opstr, a0, a1, def_m, valtbl)).is_none()) {
        let cm = xa_air_opt_l_match_ctz_bit(opstr, a0, a1, def_m, valtbl);
        let w_op = tail(cm);
        let tr = xa_air_opt_fresh_var("_sr_bt_", tmp_id, valtbl);
        let tv = head(tr);
        let i1 = xa_air_mk_inst(
            vec![vec![tv, "i64"]],
            (if al_eq(head(cm), sym("set-low0")) { "l.add" } else { "l.sub" }),
            vec![w_op, vec![sym("imm-i"), 1]],
            None,
            isrc,
            None
        );
        let i2 = xa_air_mk_inst(dsts, opstr, vec![w_op, vec![sym("var"), tv]], facts, isrc, attrs);
        let acc0 = (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) });
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tail(tr), cons(i2, cons(i1, acc0)), true)
    } else {
        xa_air_opt_l_sr_binop_facts(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc_keep, nchg_keep, d0, opstr, fit61_m, alloc_m, fstore1, a0, a1, ca, cb)
    }
}

/// Folds raw integer binops and applies algebraic identities and reassociation first.
// local
fn xa_air_opt_l_sr_binop(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc: Val, chg: Val, acc_keep: Val, nchg_keep: Val, d0: Val, dsts: Val, opstr: Val, args: Val, facts: Val, isrc: Val, attrs: Val, ins: Val, fit61_m: Val, alloc_m: Val, fstore1: Val) -> Val {
    let a0 = nth(0, args);
    let a1 = nth(1, args);
    let ca = xa_air_opt_l_op_const_i64(a0, ci64_m);
    let cb = xa_air_opt_l_op_const_i64(a1, ci64_m);
    let cfold = if ((!ca.is_none()) && (!cb.is_none())) {
        xa_air_opt_l_eval_bin(opstr, tail(ca), tail(cb))
    } else {
        None
    };
    let add_re = if (cfold.is_none() && ((opstr == "l.add") || (opstr == "l.sub"))) {
        xa_air_opt_l_match_add_imm(opstr, a0, a1, ca, cb, def_m)
    } else {
        None
    };
    if (!cfold.is_none()) {
        let rv = tail(cfold);
        let nins = xa_air_mk_inst(
            dsts,
            "l.add",
            vec![vec![sym("imm-i"), rv], vec![sym("imm-i"), 0]],
            facts,
            isrc,
            attrs
        );
        let nsubst = map_put(subst, d0, vec![sym("imm-i"), rv]);
        let nci64 = map_put(ci64_m, d0, rv);
        let ntag0 = (if (al_mod(rv, 8) == 0) { map_put(tag0_m, d0, true) } else { tag0_m });
        let nfit = (if al_truthy(&(xa_air_l_fixnum_fits(rv))) { map_put(fit61_m, d0, true) } else { fit61_m });
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
    } else if (((opstr == "l.mul") &&
            (((!ca.is_none()) && (tail(ca) == 0)) || ((!cb.is_none()) && (tail(cb) == 0)))) ||
        ((opstr == "l.and") &&
            (((!ca.is_none()) && (tail(ca) == 0)) || ((!cb.is_none()) && (tail(cb) == 0)))) ||
        (((opstr == "l.sub") || (opstr == "l.xor")) &&
            al_eq(xa_air_v_op_tag(a0), sym("var")) &&
            al_eq(xa_air_v_op_tag(a1), sym("var")) &&
            (xa_air_v_op_arg1(a0) == xa_air_v_op_arg1(a1)))) {
        let nins = xa_air_mk_inst(
            dsts,
            "l.add",
            vec![vec![sym("imm-i"), 0], vec![sym("imm-i"), 0]],
            facts,
            isrc,
            attrs
        );
        let nsubst = map_put(subst, d0, vec![sym("imm-i"), 0]);
        let nci64 = map_put(ci64_m, d0, 0);
        let ntag0 = map_put(tag0_m, d0, true);
        let nfit = map_put(fit61_m, d0, true);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
    } else if ((((opstr == "l.add") || (opstr == "l.sub") || (opstr == "l.or") || (opstr == "l.xor")) &&
            (!cb.is_none()) &&
            (tail(cb) == 0)) ||
        (((opstr == "l.shl") || (opstr == "l.sar") || (opstr == "l.shr")) &&
            (!cb.is_none()) &&
            al_truthy(&(xa_air_l_fixnum_fits(tail(cb)))) &&
            ((tail(cb) & 63) == 0)) ||
        ((opstr == "l.mul") && (!cb.is_none()) && (tail(cb) == 1)) ||
        ((opstr == "l.and") && (!cb.is_none()) && (tail(cb) == -1)) ||
        (((opstr == "l.and") || (opstr == "l.or")) &&
            al_eq(xa_air_v_op_tag(a0), sym("var")) &&
            al_eq(xa_air_v_op_tag(a1), sym("var")) &&
            (xa_air_v_op_arg1(a0) == xa_air_v_op_arg1(a1)))) {
        let cr = xa_air_opt_l_copy_to_op(d0, a0, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true), true)
    } else if ((((opstr == "l.add") || (opstr == "l.or") || (opstr == "l.xor")) &&
            (!ca.is_none()) &&
            (tail(ca) == 0)) ||
        ((opstr == "l.mul") && (!ca.is_none()) && (tail(ca) == 1)) ||
        ((opstr == "l.and") && (!ca.is_none()) && (tail(ca) == -1))) {
        let cr = xa_air_opt_l_copy_to_op(d0, a1, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true), true)
    } else if (!add_re.is_none()) {
        let x_op = nth(0, add_re);
        let comb = nth(1, add_re);
        if (comb == 0) {
            let cr = xa_air_opt_l_copy_to_op(d0, x_op, "i64", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true), true)
        } else {
            let use_sub = ((comb < 0) && (comb >= -2147483647));
            let nins = if al_truthy(&(use_sub)) {
                xa_air_mk_inst(dsts, "l.sub", vec![x_op, vec![sym("imm-i"), (0 - comb)]], facts, isrc, attrs)
            } else {
                xa_air_mk_inst(dsts, "l.add", vec![x_op, vec![sym("imm-i"), comb]], facts, isrc, attrs)
            };
            let is_t0 = (if al_truthy(&(xa_air_opt_l_op_tag0_p(x_op, tag0_m))) { (al_mod(comb, 8) == 0) } else { None });
            let ntag0 = (if al_truthy(&(is_t0)) { map_put(tag0_m, d0, true) } else { tag0_m });
            let ndef = map_put(def_m, d0, vec![sym("add-imm"), x_op, comb]);
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, ntag0, ci64_m, cb1_m, not_b1_m, ndef, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
        }
    } else {
        xa_air_opt_l_sr_binop_bits(insts, i, n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, ext1, tmp_id, acc, chg, acc_keep, nchg_keep, d0, dsts, opstr, facts, isrc, attrs, ins, fit61_m, alloc_m, fstore1, a0, a1, ca, cb)
    }
}

/// Folds integer comparisons and tracks direct or negated b1 equivalents.
// local
fn xa_air_opt_l_sr_compare(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc: Val, chg: Val, acc_keep: Val, nchg_keep: Val, d0: Val, dsts: Val, opstr: Val, args: Val, isrc: Val, attrs: Val, ins: Val, fit61_m: Val) -> Val {
    let a0 = nth(0, args);
    let a1 = nth(1, args);
    let ca = xa_air_opt_l_op_const_i64(a0, ci64_m);
    let cb = xa_air_opt_l_op_const_i64(a1, ci64_m);
    let res = (if (al_eq(xa_air_v_op_tag(a0), sym("var")) &&
        al_eq(xa_air_v_op_tag(a1), sym("var")) &&
        (xa_air_v_op_arg1(a0) == xa_air_v_op_arg1(a1))) { xa_air_opt_l_same_cmp_truth(opstr) } else { (if ((!ca.is_none()) &&
        (!cb.is_none()) &&
        al_truthy(&(xa_air_l_fixnum_fits(tail(ca)))) &&
        al_truthy(&(xa_air_l_fixnum_fits(tail(cb))))) { xa_air_opt_l_eval_cmp(opstr, tail(ca), tail(cb)) } else { None }) });
    if (!res.is_none()) {
        let truth = tail(res);
        let nins = xa_air_opt_l_b1_fold_inst(dsts, isrc, attrs, truth);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, map_put(cb1_m, d0, (if al_truthy(&(truth)) { sym("true") } else { sym("false") })), not_b1_m, def_m, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
    } else {
        let zb = xa_air_opt_l_match_zext_b1(opstr, a0, a1, ca, cb, def_m);
        let eq7v = (if zb.is_none() { xa_air_opt_match_eq7_var(opstr, args) } else { None });
        let vb = (if eq7v.is_none() { None } else { def_m.get(eq7v) });
        let sel_op = if ((!vb.is_none()) &&
                al_eq(head(vb), sym("val-bits")) &&
                al_eq(xa_air_v_op_tag(nth(1, vb)), sym("var"))) {
            def_m.get(xa_air_v_op_arg1(nth(1, vb)))
        } else {
            None
        };
        let shl3_r = if (zb.is_none() && sel_op.is_none() && (opstr.len() == 4) && def_m.contains_key("!s3!")) {
            xa_air_opt_l_sr_cmp_shl3(opstr, a0, a1, ca, cb, attrs, def_m, fit61_m, valtbl, blocks)
        } else {
            None
        };
        let def_m1 = (if pairp(shl3_r) { head(shl3_r) } else { def_m });
        let shl3 = (if pairp(shl3_r) { tail(shl3_r) } else { None });
        if (pairp(zb) && al_truthy(&(tail(zb)))) {
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, map_put(subst, d0, head(zb)), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true), true)
        } else if pairp(zb) {
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, map_put(not_b1_m, d0, head(zb)), def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
        } else if ((!sel_op.is_none()) &&
            al_eq(head(sel_op), sym("select-bool")) &&
            al_eq(xa_air_v_op_tag(nth(1, sel_op)), sym("var"))) {
            let flag_op = nth(1, sel_op);
            let t_is_nil = nth(2, sel_op);
            let is_eq = (opstr == "l.eq");
            if al_eq(is_eq, t_is_nil) {
                let cr = xa_air_opt_l_copy_to_op(d0, flag_op, "b1", valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true), true)
            } else {
                xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, map_put(not_b1_m, d0, flag_op), def_m, subst, ext1, tmp_id, acc_keep, nchg_keep)
            }
        } else if (pairp(shl3) && al_eq(head(shl3), sym("const"))) {
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, map_put(cb1_m, d0, (if al_truthy(&(tail(shl3))) { sym("true") } else { sym("false") })), not_b1_m, def_m1, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, xa_air_opt_l_b1_fold_inst(dsts, isrc, None, tail(shl3)), acc, chg, true), true)
        } else if (pairp(shl3) && al_eq(head(shl3), sym("cmp"))) {
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m1, subst, ext1, tmp_id, xa_air_opt_l_sr_acc(insts, i, xa_air_mk_inst(dsts, nth(1, shl3), vec![nth(2, shl3), nth(3, shl3)], None, isrc, None), acc, chg, true), true)
        } else {
            xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m1, subst, ext1, tmp_id, acc_keep, nchg_keep)
        }
    }
}

/// Eliminates constant selects or records boolean and fit61 facts about their arms.
// local
fn xa_air_opt_l_sr_select(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc: Val, chg: Val, acc_keep: Val, nchg_keep: Val, d0: Val, dsts: Val, args: Val, ins: Val, fit61_m: Val, alloc_m: Val, fstore1: Val) -> Val {
    let c_op = nth(0, args);
    let cv = if al_eq(xa_air_v_op_tag(c_op), sym("var")) {
        cb1_m.get(xa_air_v_op_arg1(c_op))
    } else {
        None
    };
    if (!cv.is_none()) {
        let arm = (if al_eq(cv, sym("true")) { nth(1, args) } else { nth(2, args) });
        let cr = xa_air_opt_l_copy_to_op(d0, arm, xa_air_v_dst_type(head(dsts)).to_string(), valtbl, tag0_m, ci64_m, def_m, fit61_m, subst);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nth(1, cr), nth(2, cr), cb1_m, not_b1_m, nth(3, cr), nth(0, cr), vec![nth(4, cr), alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, ins, acc, chg, true), true)
    } else {
        let tk = xa_air_opt_val_kind(nth(1, args), def_m);
        let fk = xa_air_opt_val_kind(nth(2, args), def_m);
        let ndef = if ((!tk.is_none()) && (!fk.is_none()) && (!(al_eq(tk, fk)))) {
            map_put(def_m, d0, vec![sym("select-bool"), c_op, al_eq(tk, sym("k-nil"))])
        } else {
            def_m
        };
        let nfit = if ((xa_air_v_dst_type(head(dsts)).to_string() == "i64") &&
                al_truthy(&(xa_air_opt_l_op_fit61_p(nth(1, args), fit61_m, valtbl))) &&
                al_truthy(&(xa_air_opt_l_op_fit61_p(nth(2, args), fit61_m, valtbl)))) {
            map_put(fit61_m, d0, true)
        } else {
            fit61_m
        };
        let next = (if al_eq(nfit, fit61_m) { ext1 } else { vec![nfit, alloc_m, fstore1] });
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, next, tmp_id, acc_keep, nchg_keep)
    }
}

/// Folds zero-extended b1 constants and tracks the width of narrow extensions.
// local
fn xa_air_opt_l_sr_zext(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc: Val, chg: Val, acc_keep: Val, nchg_keep: Val, d0: Val, dsts: Val, args: Val, facts: Val, isrc: Val, attrs: Val, fit61_m: Val, alloc_m: Val, fstore1: Val) -> Val {
    let s_op = (if al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) { nth(1, args) } else { head(args) });
    let cv = if ((!s_op.is_none()) && al_eq(xa_air_v_op_tag(s_op), sym("var"))) {
        cb1_m.get(xa_air_v_op_arg1(s_op))
    } else {
        None
    };
    if cv.is_none() {
        let sty = (if s_op.is_none() { None } else { (xa_air_v_op_type(s_op, valtbl)).to_string() });
        let is_small = ((sty == "b1") || ((sty == "i8") || ((sty == "i16") || (sty == "i32"))));
        let nfit = (if al_truthy(&(is_small)) { map_put(fit61_m, d0, true) } else { fit61_m });
        let ndef = if ((sty == "b1") && al_eq(xa_air_v_op_tag(s_op), sym("var"))) {
            map_put(def_m, d0, vec![sym("zext-b1"), s_op])
        } else {
            def_m
        };
        let next = (if al_eq(nfit, fit61_m) { ext1 } else { vec![nfit, alloc_m, fstore1] });
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, ndef, subst, next, tmp_id, acc_keep, nchg_keep)
    } else {
        let rv = (if al_eq(cv, sym("true")) { 1 } else { 0 });
        let nins = xa_air_mk_inst(
            dsts,
            "l.add",
            vec![vec![sym("imm-i"), rv], vec![sym("imm-i"), 0]],
            facts,
            isrc,
            attrs
        );
        let nsubst = map_put(subst, d0, vec![sym("imm-i"), rv]);
        let nci64 = map_put(ci64_m, d0, rv);
        let nfit = map_put(fit61_m, d0, true);
        xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, nci64, cb1_m, not_b1_m, def_m, nsubst, vec![nfit, alloc_m, fstore1], tmp_id, xa_air_opt_l_sr_acc(insts, i, nins, acc, chg, true), true)
    }
}

/// Marks narrow sign extensions as fitting within a signed fixnum.
// local
fn xa_air_opt_l_sr_sext(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, blocks: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, subst: Val, ext1: Val, tmp_id: Val, acc_keep: Val, nchg_keep: Val, d0: Val, args: Val, fit61_m: Val, alloc_m: Val, fstore1: Val) -> Val {
    let s_op = (if al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) { nth(1, args) } else { head(args) });
    let sty = (if s_op.is_none() { None } else { (xa_air_v_op_type(s_op, valtbl)).to_string() });
    let is_small = ((sty == "i8") || ((sty == "i16") || (sty == "i32")));
    let nfit = (if al_truthy(&(is_small)) { map_put(fit61_m, d0, true) } else { fit61_m });
    let next = (if al_eq(nfit, fit61_m) { ext1 } else { vec![nfit, alloc_m, fstore1] });
    xa_air_opt_l_sr_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, next, tmp_id, acc_keep, nchg_keep)
}

/// Inverts br targets when branching on a tracked negated b1, then folds constant branches into jumps.
pub fn xa_air_opt_l_sr_term(term: Val, not_b1_m: Val, cb1_m: Val) -> Val {
    let t1 = if ((!term.is_none()) && (xa_air_term_op(term).to_string() == "br") && (not_b1_m.len() > 0)) {
        {
            let args = xa_air_term_args(term);
            let c_op = nth(0, args);
            if al_eq(xa_air_v_op_tag(c_op), sym("var")) {
                let orig_c = not_b1_m.get(xa_air_v_op_arg1(c_op));
                if orig_c.is_none() {
                    term
                } else {
                    xa_air_mk_term(
                        "br",
                        vec![orig_c, nth(2, args), nth(1, args)],
                        xa_air_term_src(term),
                        xa_air_term_attrs(term)
                    )
                }
            } else {
                term
            }
        }
    } else {
        term
    };
    xa_air_opt_cfold_term(t1, cb1_m)
}

/// Drives AIR-L strength reduction across blocks in RPO order while keeping alloc/fstore tracking block-local.
pub fn xa_air_opt_l_sr_rpo_loop(rpo: Val, blocks: Val, valtbl: Val, tag0_m: Val, ci64_m: Val, cb1_m: Val, not_b1_m: Val, def_m: Val, fit61_m: Val, subst: Val, tmp_id: Val, blks_m: Val, cfg_chg: Val, has_hcase: Val) -> Val {
    if rpo.is_none() {
        vec![subst, blks_m, cfg_chg, has_hcase]
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let bname = xa_air_blk_name(blk);
        let bparams = xa_air_blk_params(blk);
        let insts = xa_air_blk_insts(blk);
        let orig_term = xa_air_blk_term(blk);
        let battrs = xa_air_blk_attrs(blk);
        let ir = xa_air_opt_l_sr_insts(insts, 0, insts.len(), valtbl, blocks, tag0_m, ci64_m, cb1_m, not_b1_m, def_m, subst, vec![fit61_m, None, None], tmp_id, None, None);
        let ir1 = tail(ir);
        let nt0 = head(ir1);
        let ir2 = tail(ir1);
        let nci = head(ir2);
        let ir3 = tail(ir2);
        let ncb1 = head(ir3);
        let ir4 = tail(ir3);
        let nnotb1 = head(ir4);
        let ir5 = tail(ir4);
        let ndef = head(ir5);
        let ir6 = tail(ir5);
        let nsubst = head(ir6);
        let ir7 = tail(ir6);
        let nfit = head(ir7);
        let ir8 = tail(ir7);
        let ntmp = head(ir8);
        let ir9 = tail(ir8);
        let ichg = head(ir9);
        let nhcase = (if al_truthy(&(has_hcase)) { has_hcase } else { head(tail(ir9)) });
        let term0 = (if (nsubst.len() == 0) { orig_term } else { xa_air_opt_subst_term(orig_term, nsubst) });
        let nterm = xa_air_opt_l_sr_term(term0, nnotb1, ncb1);
        let tchg = (!(al_eq(nterm, term0)));
        let bchg = (if al_truthy(&(ichg)) { ichg } else { (!(al_eq(nterm, orig_term))) });
        let nblks_m = if al_truthy(&(bchg)) {
            map_put(blks_m, b, xa_air_mk_blk(b, bname, bparams, nth(0, ir), nterm, battrs))
        } else {
            blks_m
        };
        xa_air_opt_l_sr_rpo_loop(tail(rpo), blocks, valtbl, nt0, nci, ncb1, nnotb1, ndef, nfit, nsubst, ntmp, nblks_m, (if al_truthy(&(cfg_chg)) { cfg_chg } else { tchg }), nhcase)
    }
}

/// Runs AIR-L strength reduction with a precomputed has-hnd flag so RPO avoids re-scanning handler attrs.
/// Returns (blocks changed rpo-pair has-hcase).
pub fn xa_air_opt_l_sr_with_rpo_opt(blocks: Val, valtbl: Val, blkidx: Val, has_hnd: Val) -> Val {
    let nb = blocks.len();
    if (nb <= 0) {
        vec![blocks, None, None, None]
    } else {
        let rpo_pair = if (nb == 1) {
            cons(vec![0], map_put(HashMap::new(), 0, 0))
        } else {
            xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd)
        };
        let rpo = head(rpo_pair);
        let rr = xa_air_opt_l_sr_rpo_loop(rpo, blocks, valtbl, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), 0, HashMap::new(), None, None);
        let subst = nth(0, rr);
        let blks_m = nth(1, rr);
        let cfg_chg = nth(2, rr);
        let has_hcase = nth(3, rr);
        if ((blks_m.len() == 0) && (subst.len() == 0)) {
            vec![blocks, None, rpo_pair, has_hcase]
        } else {
            let blks0 = if (blks_m.len() == 0) {
                blocks
            } else {
                xa_air_opt_h_merge_blks(blocks, 0, nb, blks_m, None)
            };
            let all_vis = (xa_air_opt_rn_count(tail(rpo_pair)) == nb);
            let blks1 = if ((subst.len() == 0) || al_truthy(&(all_vis))) {
                blks0
            } else {
                xa_air_opt_apply_subst_blks(blks0, 0, blks0.len(), subst, None)
            };
            vec![blks1, true, (if al_truthy(&(cfg_chg)) { None } else { rpo_pair }), has_hcase]
        }
    }
}

/// Runs AIR-L strength reduction over a block vector, merges edited blocks, and applies deferred substitutions.
pub fn xa_air_opt_l_sr_with_rpo(blocks: Val, valtbl: Val, blkidx: Val) -> Val {
    let nb = blocks.len();
    xa_air_opt_l_sr_with_rpo_opt(blocks, valtbl, blkidx, (if (nb <= 1) { None } else { xa_air_opt_has_handler_p(blocks, 0, nb) }))
}

/// Runs AIR-L strength reduction and algebraic simplification over raw block arrays, returning `(blocks . changed-p)`.
pub fn xa_air_opt_l_sr_core(blocks: Val, valtbl: Val, blkidx: Val) -> Val {
    let sr = xa_air_opt_l_sr_with_rpo(blocks, valtbl, blkidx);
    cons(nth(0, sr), nth(1, sr))
}

/// Standalone AIR-L strength-reduction and algebraic-simplification pass on a function.
pub fn xa_air_opt_l_sr(fn_: Val) -> Val {
    let sr = xa_air_opt_l_sr_core(xa_air_fn_blocks(fn_), xa_air_fn_valtbl(fn_), xa_air_fn_blkidx(fn_));
    if tail(sr).is_none() {
        fn_
    } else {
        xa_air_opt_rebuild_fn(fn_, head(sr))
    }
}

/// Allocation Coalescing (straight-line barrier-free runs, total <= YOUNG_MAX=32768)
/// Extracts the constant 8-byte-aligned size (8..YOUNG_MAX) of an l.alloc eligible for coalescing, or -1.
pub fn xa_air_opt_l_const_alloc_size(ins: Val) -> Val {
    let op = xa_air_inst_op(ins);
    if ((if stringp(op) { op } else { op.to_string() }) == "l.alloc") {
        let args = xa_air_inst_args(ins);
        if (pairp(args) &&
            pairp(tail(args)) &&
            al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-i")) &&
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))) {
            let sz = xa_air_v_op_arg1(nth(0, args));
            if ((sz >= 8) && (sz <= xa_air_young_max()) && (al_mod(sz, 8) == 0)) {
                sz
            } else {
                -1
            }
        } else {
            -1
        }
    } else {
        -1
    }
}

/// Identifies instructions that may GC, trap, call, or write-barrier, terminating an allocation-coalescing run.
pub fn xa_air_opt_l_coalesce_barrier_p(ins: Val) -> Val {
    let op = xa_air_inst_op(ins);
    let opstr = op.to_string();
    let info = xa_air_op_info(op);
    if info.is_none() {
        true
    } else {
        let flags = xa_air_v_op_flags(info);
        let eff = xa_air_opt_inst_eff_with_info(ins, info);
        if (!((eff & 508) == 0)) {
            true
        } else {
            if (!((flags & 1001) == 0)) {
                true
            } else {
                al_or(
                    xa_air_v_any_call_op_p(opstr),
                    || (
                        (opstr == "h.mv.call") ||
                        (
                            (opstr == "l.alloc") ||
                            (
                                (opstr == "l.alloc.fill") ||
                                (
                                    (opstr == "l.store.wb") ||
                                    (
                                        (opstr == "l.memcpy") ||
                                        (
                                            (opstr == "l.memset") ||
                                            (
                                                (opstr == "l.tc.store") ||
                                                (
                                                    (opstr == "l.sys") ||
                                                    (
                                                        (opstr == "h.arena.enter") ||
                                                        (
                                                            (opstr == "h.arena.exit") ||
                                                            ((opstr == "h.catch.enter") || ((opstr == "h.catch.exit") || (opstr == "h.fuel")))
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
        }
    }
}

/// Strips prior alloc-batch-total and alloc-batch-member attributes so coalescing annotation stays idempotent.
pub fn xa_air_opt_l_strip_batch_attrs(attrs: Val) -> Val {
    xa_air_opt_attrs_del(xa_air_opt_attrs_del(attrs, "alloc-batch-total"), "alloc-batch-member")
}

/// Clears stale allocation-coalescing attributes from an l.alloc instruction before re-marking.
pub fn xa_air_opt_l_clear_batch_inst(ins: Val) -> Val {
    if (xa_air_inst_op(ins).to_string() == "l.alloc") {
        xa_air_mk_inst(
            xa_air_inst_dsts(ins),
            xa_air_inst_op(ins),
            xa_air_inst_args(ins),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_opt_l_strip_batch_attrs(xa_air_inst_attrs(ins))
        )
    } else {
        ins
    }
}

/// Rewrites a block's instructions to stamp coalesced l.alloc leaders with alloc-batch-total and followers with alloc-batch-member.
pub fn xa_air_opt_l_mark_batch_insts(insts: Val, i: Val, n: Val, batch_map: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = xa_air_opt_l_clear_batch_inst(al_vec_ref(insts, i));
        let bval = batch_map.get(i);
        let nins = if bval.is_none() {
            ins
        } else {
            {
                let nattrs = if al_eq(bval, sym("member")) {
                    xa_air_opt_attrs_set(xa_air_inst_attrs(ins), "alloc-batch-member", true)
                } else {
                    xa_air_opt_attrs_set(xa_air_inst_attrs(ins), "alloc-batch-total", bval)
                };
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    xa_air_inst_op(ins),
                    xa_air_inst_args(ins),
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    nattrs
                )
            }
        };
        xa_air_opt_l_mark_batch_insts(insts, al_wrap((i + 1)), n, batch_map, cons(nins, acc))
    }
}

/// Records a completed run of 2+ barrier-free l.alloc instructions into the batch-annotation map.
pub fn xa_air_opt_l_flush_batch(leader_idx: Val, members: Val, total: Val, batch_map: Val) -> Val {
    if ((leader_idx < 0) || members.is_none()) {
        batch_map
    } else {
        xa_air_opt_l_flush_members(members, map_put((if batch_map.is_none() { HashMap::new() } else { batch_map }), leader_idx, total))
    }
}

/// Marks every follower instruction index of a coalesced allocation batch as 'member.
pub fn xa_air_opt_l_flush_members(members: Val, batch_map: Val) -> Val {
    if members.is_none() {
        batch_map
    } else {
        xa_air_opt_l_flush_members(tail(members), map_put(batch_map, head(members), sym("member")))
    }
}

/// Scans a block linearly to partition barrier-free constant l.alloc runs whose total size fits in YOUNG_MAX.
pub fn xa_air_opt_l_scan_coalesce(insts: Val, i: Val, n: Val, leader_idx: Val, members: Val, total: Val, batch_map: Val) -> Val {
    if (i >= n) {
        xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map)
    } else {
        let ins = al_vec_ref(insts, i);
        let sz = xa_air_opt_l_const_alloc_size(ins);
        if (sz > 0) {
            if ((leader_idx >= 0) && ((total + sz) <= xa_air_young_max())) {
                xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, leader_idx, cons(i, members), (total + sz), batch_map)
            } else {
                let bm1 = xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map);
                xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, i, None, sz, bm1)
            }
        } else if ((leader_idx >= 0) && al_truthy(&(xa_air_opt_l_coalesce_barrier_p(ins)))) {
            let bm1 = xa_air_opt_l_flush_batch(leader_idx, members, total, batch_map);
            xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, -1, None, 0, bm1)
        } else {
            xa_air_opt_l_scan_coalesce(insts, al_wrap((i + 1)), n, leader_idx, members, total, batch_map)
        }
    }
}

/// Annotates coalesced allocation batches within a single basic block.
pub fn xa_air_opt_l_coalesce_blk(blk: Val) -> Val {
    let insts = xa_air_blk_insts(blk);
    let n = insts.len();
    if (n < 2) {
        cons(blk, None)
    } else {
        let bm = xa_air_opt_l_scan_coalesce(insts, 0, n, -1, None, 0, None);
        if bm.is_none() {
            cons(blk, None)
        } else {
            let ninsts = xa_air_opt_l_mark_batch_insts(insts, 0, n, bm, None);
            cons(
                xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    ninsts,
                    xa_air_blk_term(blk),
                    xa_air_blk_attrs(blk)
                ),
                true
            )
        }
    }
}

/// Runs allocation-coalescing batch annotation across every block in a block vector.
pub fn xa_air_opt_l_coalesce_blks(blocks: Val, b: Val, nb: Val, acc: Val, changed: Val) -> Val {
    if (b >= nb) {
        if changed.is_none() {
            cons(blocks, None)
        } else {
            cons(xa_air_list_to_vec(reverse(acc)), true)
        }
    } else {
        let br = xa_air_opt_l_coalesce_blk(al_vec_ref(blocks, b));
        xa_air_opt_l_coalesce_blks(blocks, al_wrap((b + 1)), nb, cons(head(br), acc), (if al_truthy(&(changed)) { changed } else { tail(br) }))
    }
}

/// Standalone AIR-L allocation-coalescing pass on a function (preserves valtbl/valord/blkidx).
pub fn xa_air_opt_l_coalesce(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let cr = xa_air_opt_l_coalesce_blks(blocks, 0, blocks.len(), None, None);
    if tail(cr).is_none() {
        fn_
    } else {
        xa_air_mk_fn(
            xa_air_fn_name(fn_),
            xa_air_fn_params(fn_),
            xa_air_fn_rets(fn_),
            xa_air_fn_effects(fn_),
            xa_air_fn_caps(fn_),
            head(cr),
            xa_air_fn_valtbl(fn_),
            xa_air_fn_valord(fn_),
            xa_air_fn_blkidx(fn_),
            xa_air_fn_attrs(fn_)
        )
    }
}

/// L-level Jump Threading, Unreachable Block Pruning & Effect-Safe DCE
/// Detects an empty, parameterless, non-entry/non-handler/non-loop-header jump-only block and returns its target 'blk-ref.
pub fn xa_air_opt_l_passthru_target(blk: Val) -> Val {
    let bparams = xa_air_blk_params(blk);
    let binsts = xa_air_blk_insts(blk);
    if ((xa_air_blk_id(blk) == 0) || pairp(bparams) || (!(binsts.len() == 0))) {
        None
    } else {
        let term = xa_air_blk_term(blk);
        let battrs = xa_air_blk_attrs(blk);
        let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
        if ((!term.is_none()) &&
            al_truthy(&({
                let top = xa_air_term_op(term);
                ((if stringp(top) { top } else { top.to_string() }) == "jump")
            })) &&
            pairp(targs) &&
            (!(al_truthy(&(xa_air_opt_tags_has_p(battrs, "handler"))))) &&
            (!(al_truthy(&(xa_air_opt_tags_has_p(battrs, "loop-header")))))) {
            let tgt = head(targs);
            if (al_eq(xa_air_v_op_tag(tgt), sym("blk-ref")) &&
                (!(xa_air_v_op_arg1(tgt) == xa_air_blk_name(blk)))) {
                tgt
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Finds a branch-join shape and its required single-use names before scanning any uses.
pub fn xa_air_opt_l_cbr_candidate(blk: Val) -> Val {
    let bparams = xa_air_blk_params(blk);
    let insts = xa_air_blk_insts(blk);
    if ((xa_air_blk_id(blk) == 0) || (!pairp(bparams)) || pairp(tail(bparams)) || (insts.len() > 2)) {
        None
    } else {
        let bname = xa_air_blk_name(blk);
        let battrs = xa_air_blk_attrs(blk);
        let term = xa_air_blk_term(blk);
        if ((!term.is_none()) &&
            al_truthy(&({
                let top = xa_air_term_op(term);
                ((if stringp(top) { top } else { top.to_string() }) == "br")
            })) &&
            pairp(xa_air_term_args(term)) &&
            pairp(tail(xa_air_term_args(term))) &&
            pairp(tail(tail(xa_air_term_args(term)))) &&
            (!(al_truthy(&(xa_air_opt_tags_has_p(battrs, "handler"))))) &&
            (!(al_truthy(&(xa_air_opt_tags_has_p(battrs, "loop-header")))))) {
            let targs = xa_air_term_args(term);
            let c_op = nth(0, targs);
            let t_ref = nth(1, targs);
            let f_ref = nth(2, targs);
            if (al_eq(xa_air_v_op_tag(c_op), sym("var")) &&
                al_eq(xa_air_v_op_tag(t_ref), sym("blk-ref")) &&
                al_eq(xa_air_v_op_tag(f_ref), sym("blk-ref")) &&
                (!(xa_air_v_op_arg1(t_ref) == bname)) &&
                (!(xa_air_v_op_arg1(f_ref) == bname))) {
                let p = xa_air_v_param_name(head(bparams));
                let pty = xa_air_v_param_type(head(bparams)).to_string();
                let cname = xa_air_v_op_arg1(c_op);
                let ni = insts.len();
                if ((ni == 0) && (pty == "b1") && (cname == p)) {
                    cons(vec![sym("b1-direct"), t_ref, f_ref], vec![p])
                } else if ((ni == 2) && (pty == "val")) {
                    let i0 = insts[0];
                    let i1 = insts[1];
                    let d0s = xa_air_inst_dsts(i0);
                    let d1s = xa_air_inst_dsts(i1);
                    if ((xa_air_inst_op(i0).to_string() == "l.val.bits") &&
                        pairp(d0s) &&
                        tail(d0s).is_none() &&
                        (xa_air_v_dst_type(head(d0s)).to_string() == "i64") &&
                        (xa_air_inst_args(i0) == vec![vec![sym("var"), p]]) &&
                        pairp(d1s) &&
                        tail(d1s).is_none() &&
                        (xa_air_v_dst_name(head(d1s)) == cname)) {
                        let v1 = xa_air_v_dst_name(head(d0s));
                        let op1 = xa_air_inst_op(i1).to_string();
                        let eq7v = xa_air_opt_match_eq7_var(op1, xa_air_inst_args(i1));
                        if (eq7v == v1) {
                            cons(
                                vec![(if (op1 == "l.eq") { sym("val-is-nil") } else { sym("val-not-nil") }), t_ref, f_ref],
                                vec![p, v1, cname]
                            )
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

/// Tests only the SSA names whose single-use status matters for a threading candidate.
pub fn xa_air_opt_l_cbr_single_uses_p(names: Val, uses_m: Val) -> Val {
    if names.is_none() {
        true
    } else {
        if (uses_m.get(head(names)) == 1) {
            xa_air_opt_l_cbr_single_uses_p(tail(names), uses_m)
        } else {
            None
        }
    }
}

/// Shares a whole-function use count lazily across the structurally eligible branch joins.
pub fn xa_air_opt_l_build_pt_cbr_maps(blocks: Val, b: Val, nb: Val, uses_m: Val, pt_m: Val, cbr_m: Val) -> Val {
    if (b >= nb) {
        cons(pt_m, cbr_m)
    } else {
        let blk = al_vec_ref(blocks, b);
        let bname = xa_air_blk_name(blk);
        let pt = xa_air_opt_l_passthru_target(blk);
        let npt = (if pt.is_none() { pt_m } else { map_put(pt_m, bname, pt) });
        let cand = (if pt.is_none() { xa_air_opt_l_cbr_candidate(blk) } else { None });
        let nu = if ((!cand.is_none()) && uses_m.is_none()) {
            xa_air_opt_count_uses_blks(blocks, 0, nb, HashMap::new())
        } else {
            uses_m
        };
        let ncbr = if ((!cand.is_none()) && al_truthy(&(xa_air_opt_l_cbr_single_uses_p(tail(cand), nu)))) {
            map_put(cbr_m, bname, head(cand))
        } else {
            cbr_m
        };
        xa_air_opt_l_build_pt_cbr_maps(blocks, al_wrap((b + 1)), nb, nu, npt, ncbr)
    }
}

/// First pass of xa-air-opt-l-pt-cbr-maps: the passthrough map plus the threading candidates in block order, each
/// `(bname shape . names)`, with `want` giving every candidate name a distinct counter slot below `nw`.
/// Returns `(pt-m cands-rev want nw)`.
pub fn xa_air_opt_l_pt_cbr_scan(blocks: Val, b: Val, nb: Val, pt_m: Val, cands: Val, want: Val, nw: i64) -> Val {
    if (b >= nb) {
        vec![pt_m, cands, want, nw]
    } else {
        let blk = al_vec_ref(blocks, b);
        let bname = xa_air_blk_name(blk);
        let pt = xa_air_opt_l_passthru_target(blk);
        let cand = (if pt.is_none() { xa_air_opt_l_cbr_candidate(blk) } else { None });
        if (!pt.is_none()) {
            xa_air_opt_l_pt_cbr_scan(blocks, al_wrap((b + 1)), nb, map_put(pt_m, bname, pt), cands, want, nw)
        } else if cand.is_none() {
            xa_air_opt_l_pt_cbr_scan(blocks, al_wrap((b + 1)), nb, pt_m, cands, want, nw)
        } else {
            let wr = xa_air_opt_l_cbr_want_names(tail(cand), want, nw);
            xa_air_opt_l_pt_cbr_scan(blocks, al_wrap((b + 1)), nb, pt_m, cons(cons(bname, cand), cands), head(wr), tail(wr))
        }
    }
}

/// Gives each not yet wanted name a fresh counter slot; returns `(want . nw)`.
pub fn xa_air_opt_l_cbr_want_names(names: Val, want: Val, nw: i64) -> Val {
    if names.is_none() {
        cons(want, nw)
    } else if want.contains_key(head(names)) {
        xa_air_opt_l_cbr_want_names(tail(names), want, nw)
    } else {
        xa_air_opt_l_cbr_want_names(tail(names), map_put(want, head(names), nw), al_wrap((nw + 1)))
    }
}

/// Counts the uses of wanted names into their slots of `cnt` in place, walking operands exactly like
/// xa-air-opt-count-uses-ops (edge arguments of `blk-ref` and `sw-arm` operands included).
// local
// !unique: cnt: !i64-vec, -> !i64-vec
fn xa_air_opt_l_cbr_count_ops(wl: Val, want: Val, cnt: Vec<i64>) -> Vec<i64> {
    if wl.is_none() {
        cnt
    } else {
        let op = head(wl);
        let rem = tail(wl);
        if (!pairp(op)) {
            xa_air_opt_l_cbr_count_ops(rem, want, cnt)
        } else {
            let tag = head(op);
            if al_eq(tag, sym("var")) {
                let k = want.get(head(tail(op)));
                if k.is_none() {
                    xa_air_opt_l_cbr_count_ops(rem, want, cnt)
                } else {
                    xa_air_opt_l_cbr_count_ops(rem, want, i64_vec_set(cnt, k, al_wrap((al_vec_ref(cnt, k) + 1))))
                }
            } else if al_eq(tag, sym("blk-ref")) {
                let args = nth(2, op);
                xa_air_opt_l_cbr_count_ops((if rem.is_none() { args } else { xa_rev_prepend(args, rem) }), want, cnt)
            } else if al_eq(tag, sym("sw-arm")) {
                let bref = nth(2, op);
                if (pairp(bref) && al_eq(head(bref), sym("blk-ref"))) {
                    let args = nth(2, bref);
                    xa_air_opt_l_cbr_count_ops((if rem.is_none() { args } else { xa_rev_prepend(args, rem) }), want, cnt)
                } else {
                    xa_air_opt_l_cbr_count_ops(rem, want, cnt)
                }
            } else {
                xa_air_opt_l_cbr_count_ops(rem, want, cnt)
            }
        }
    }
}

/// Counts wanted-name uses over one block's instruction arguments.
// local
// !unique: cnt: !i64-vec, -> !i64-vec
fn xa_air_opt_l_cbr_count_insts(insts: Val, i: i64, n: i64, want: Val, cnt: Vec<i64>) -> Vec<i64> {
    if (i >= n) {
        cnt
    } else {
        xa_air_opt_l_cbr_count_insts(insts, al_wrap((i + 1)), n, want, xa_air_opt_l_cbr_count_ops(xa_air_inst_args(al_vec_ref(insts, i)), want, cnt))
    }
}

/// Counts wanted-name uses over every block's instructions and terminator, like xa-air-opt-count-uses-blks.
// local
// !unique: cnt: !i64-vec, -> !i64-vec
fn xa_air_opt_l_cbr_count_blks(blocks: Val, b: i64, nb: i64, want: Val, cnt: Vec<i64>) -> Vec<i64> {
    if (b >= nb) {
        cnt
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        xa_air_opt_l_cbr_count_blks(blocks, al_wrap((b + 1)), nb, want, xa_air_opt_l_cbr_count_ops((if term.is_none() { None } else { xa_air_term_args(term) }), want, xa_air_opt_l_cbr_count_insts(insts, 0, insts.len(), want, cnt)))
    }
}

/// True when every name of a candidate has exactly one use in the counter slots.
pub fn xa_air_opt_l_cbr_single_slots_p(names: Val, want: Val, cnt: Val) -> Val {
    if names.is_none() {
        true
    } else {
        if (al_vec_ref(cnt, want.get(head(names))) == 1) {
            xa_air_opt_l_cbr_single_slots_p(tail(names), want, cnt)
        } else {
            None
        }
    }
}

/// Records each candidate whose names are all single-use (one candidate per block, so the visiting order is free).
pub fn xa_air_opt_l_cbr_collect(cands_rev: Val, want: Val, cnt: Val, cbr_m: Val) -> Val {
    if cands_rev.is_none() {
        cbr_m
    } else {
        let c = head(cands_rev);
        xa_air_opt_l_cbr_collect(tail(cands_rev), want, cnt, if al_truthy(&(xa_air_opt_l_cbr_single_slots_p(tail(tail(c)), want, cnt))) {
            map_put(cbr_m, head(c), head(tail(c)))
        } else {
            cbr_m
        })
    }
}

/// Passthrough and boolean-select threading maps `(pt-m . cbr-m)`, equal to xa-air-opt-l-build-pt-cbr-maps' but counting
/// only the uses of the candidates' single-use names (in a dense counter vector) instead of every SSA name.
pub fn xa_air_opt_l_pt_cbr_maps(blocks: Val, nb: i64) -> Val {
    let sc = xa_air_opt_l_pt_cbr_scan(blocks, 0, nb, HashMap::new(), None, HashMap::new(), 0);
    let cands = nth(1, sc);
    let nw = nth(3, sc);
    if cands.is_none() {
        cons(nth(0, sc), HashMap::new())
    } else if (nw > xa_air_opt_dense_cap()) {
        xa_air_opt_l_build_pt_cbr_maps(blocks, 0, nb, None, HashMap::new(), HashMap::new())
    } else {
        let cnt = xa_air_opt_l_cbr_count_blks(blocks, 0, nb, nth(2, sc), vec![0; ((if (nw == 0) { 1 } else { nw })) as usize]);
        cons(nth(0, sc), xa_air_opt_l_cbr_collect(cands, nth(2, sc), cnt, HashMap::new()))
    }
}

/// Scans a predecessor for selected booleans and local constants; resolves the truth of the given edge argument.
pub fn xa_air_opt_l_scan_pred_selects(insts: Val, i: Val, n: Val, def_m: Val, sel_m: Val, arg_op: Val) -> Val {
    if (i >= n) {
        let kind = xa_air_opt_val_kind(arg_op, def_m);
        if al_eq(kind, sym("k-nil")) {
            sym("nil-val")
        } else if al_eq(kind, sym("k-non-nil")) {
            sym("non-nil-val")
        } else {
            sel_m.get(xa_air_v_op_arg1(arg_op))
        }
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins);
        let opstr = (if stringp(op) { op } else { op.to_string() });
        let dsts = xa_air_inst_dsts(ins);
        let args = xa_air_inst_args(ins);
        let d0 = (if pairp(dsts) { xa_air_v_dst_name(head(dsts)) } else { None });
        if (!stringp(d0)) {
            xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, sel_m, arg_op)
        } else if ((opstr == "h.const") && pairp(args)) {
            let atag = xa_air_v_op_tag(nth(0, args));
            if al_eq(atag, sym("imm-nil")) {
                xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, map_put(def_m, d0, vec![sym("const-nil")]), sel_m, arg_op)
            } else if (al_eq(atag, sym("imm-t")) ||
                al_eq(atag, sym("imm-sym")) ||
                al_eq(atag, sym("imm-i")) ||
                al_eq(atag, sym("imm-f")) ||
                al_eq(atag, sym("imm-str")) ||
                al_eq(atag, sym("imm-data"))) {
                xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, map_put(def_m, d0, vec![sym("const-non-nil")]), sel_m, arg_op)
            } else {
                xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, sel_m, arg_op)
            }
        } else if (opstr == "l.tag") {
            xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, map_put(def_m, d0, vec![sym("const-non-nil")]), sel_m, arg_op)
        } else if ((opstr == "l.select") && pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
            let c_op = nth(0, args);
            let tk = xa_air_opt_val_kind(nth(1, args), def_m);
            let fk = xa_air_opt_val_kind(nth(2, args), def_m);
            let nsel = if (al_eq(xa_air_v_op_tag(c_op), sym("var")) &&
                    (!tk.is_none()) &&
                    (!fk.is_none()) &&
                    (!(al_eq(tk, fk)))) {
                map_put(sel_m, d0, vec![c_op, al_eq(tk, sym("k-non-nil"))])
            } else {
                sel_m
            };
            xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, nsel, arg_op)
        } else {
            xa_air_opt_l_scan_pred_selects(insts, al_wrap((i + 1)), n, def_m, sel_m, arg_op)
        }
    }
}

/// Follows chains of parameterless passthrough-jump blocks (up to 32 hops, cycle-guarded) to the final 'blk-ref.
pub fn xa_air_opt_l_resolve_blkref(bref: Val, pt_m: Val, visited: Val, steps: Val) -> Val {
    if ((steps >= 32) || (!(pairp(bref) && al_eq(head(bref), sym("blk-ref"))))) {
        bref
    } else {
        let bname = nth(1, bref);
        let bargs = nth(2, bref);
        if ((!bargs.is_none()) || visited.contains_key(bname)) {
            bref
        } else {
            let tgt = pt_m.get(bname);
            if tgt.is_none() {
                bref
            } else {
                xa_air_opt_l_resolve_blkref(tgt, pt_m, map_put(visited, bname, true), al_wrap((steps + 1)))
            }
        }
    }
}

/// Threads passthrough targets inside a single 'blk-ref or 'sw-arm operand.
pub fn xa_air_opt_l_thread_op(opnd: Val, pt_m: Val) -> Val {
    if (!pairp(opnd)) {
        cons(opnd, None)
    } else {
        let tag = head(opnd);
        if al_eq(tag, sym("blk-ref")) {
            let res = xa_air_opt_l_resolve_blkref(opnd, pt_m, HashMap::new(), 0);
            cons(res, (!(al_eq(res, opnd))))
        } else if al_eq(tag, sym("sw-arm")) {
            let bref = nth(2, opnd);
            let res = xa_air_opt_l_resolve_blkref(bref, pt_m, HashMap::new(), 0);
            if al_eq(res, bref) {
                cons(opnd, None)
            } else {
                cons(vec![sym("sw-arm"), nth(1, opnd), res], true)
            }
        } else {
            cons(opnd, None)
        }
    }
}

/// Threads passthrough targets across an operand list for terminators or h.case instructions.
pub fn xa_air_opt_l_thread_ops(ops: Val, pt_m: Val, acc: Val, chg: Val) -> Val {
    if ops.is_none() {
        cons(reverse(acc), chg)
    } else {
        let r = xa_air_opt_l_thread_op(head(ops), pt_m);
        xa_air_opt_l_thread_ops(tail(ops), pt_m, cons(head(r), acc), (if al_truthy(&(chg)) { chg } else { tail(r) }))
    }
}

/// Threads one `br` arm passing branch condition `cname` (known `truth-p` on this arm) into a `b1-direct` cbr block.
pub fn xa_air_opt_l_thread_br_arm(bref: Val, cname: Val, truth_p: Val, pt_m: Val, cbr_m: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(bref), sym("blk-ref")))) {
        cons(bref, None)
    } else {
        let bname = xa_air_v_op_arg1(bref);
        let bargs = xa_air_v_op_arg2(bref);
        if (pairp(bargs) &&
            tail(bargs).is_none() &&
            al_eq(xa_air_v_op_tag(head(bargs)), sym("var")) &&
            (xa_air_v_op_arg1(head(bargs)) == cname)) {
            let cbr = cbr_m.get(bname);
            if ((!cbr.is_none()) && al_eq(nth(0, cbr), sym("b1-direct"))) {
                let raw = (if al_truthy(&(truth_p)) { nth(1, cbr) } else { nth(2, cbr) });
                let res = if (pt_m.len() == 0) {
                    raw
                } else {
                    xa_air_opt_l_resolve_blkref(raw, pt_m, HashMap::new(), 0)
                };
                cons(res, true)
            } else {
                cons(bref, None)
            }
        } else {
            cons(bref, None)
        }
    }
}

/// Rewrites a jump passing a b1 or boolean-selected val, or a br arm passing its own condition, into a cbr-m join block.
pub fn xa_air_opt_l_thread_cbr_term(term: Val, insts: Val, pt_m: Val, cbr_m: Val) -> Val {
    if (term.is_none() || (cbr_m.len() == 0)) {
        cons(term, None)
    } else {
        let top = xa_air_term_op(term).to_string();
        let targs = xa_air_term_args(term);
        if ((top == "br") &&
            pairp(targs) &&
            pairp(tail(targs)) &&
            pairp(tail(tail(targs))) &&
            al_eq(xa_air_v_op_tag(nth(0, targs)), sym("var"))) {
            let cname = xa_air_v_op_arg1(nth(0, targs));
            let tr = xa_air_opt_l_thread_br_arm(nth(1, targs), cname, true, pt_m, cbr_m);
            let fr = xa_air_opt_l_thread_br_arm(nth(2, targs), cname, None, pt_m, cbr_m);
            if (al_truthy(&(tail(tr))) || al_truthy(&(tail(fr)))) {
                cons(
                    xa_air_mk_term(
                        "br",
                        vec![nth(0, targs), head(tr), head(fr)],
                        xa_air_term_src(term),
                        xa_air_term_attrs(term)
                    ),
                    true
                )
            } else {
                cons(term, None)
            }
        } else if (!((top == "jump") &&
            pairp(targs) &&
            tail(targs).is_none() &&
            al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")))) {
            cons(term, None)
        } else {
            let bref = head(targs);
            let bname = xa_air_v_op_arg1(bref);
            let bargs = xa_air_v_op_arg2(bref);
            let cbr = (if (pairp(bargs) && tail(bargs).is_none()) { cbr_m.get(bname) } else { None });
            if cbr.is_none() {
                cons(term, None)
            } else {
                let arg_op = head(bargs);
                let ckind = nth(0, cbr);
                let t_ref0 = nth(1, cbr);
                let f_ref0 = nth(2, cbr);
                let t_ref = if (pt_m.len() == 0) {
                    t_ref0
                } else {
                    xa_air_opt_l_resolve_blkref(t_ref0, pt_m, HashMap::new(), 0)
                };
                let f_ref = if (pt_m.len() == 0) {
                    f_ref0
                } else {
                    xa_air_opt_l_resolve_blkref(f_ref0, pt_m, HashMap::new(), 0)
                };
                if (!(al_eq(xa_air_v_op_tag(arg_op), sym("var")))) {
                    cons(term, None)
                } else if al_eq(ckind, sym("b1-direct")) {
                    cons(
                        xa_air_mk_term("br", vec![arg_op, t_ref, f_ref], xa_air_term_src(term), xa_air_term_attrs(term)),
                        true
                    )
                } else {
                    let si = xa_air_opt_l_scan_pred_selects(insts, 0, insts.len(), HashMap::new(), HashMap::new(), arg_op);
                    let want_non_nil_for_t = al_eq(ckind, sym("val-not-nil"));
                    if si.is_none() {
                        cons(term, None)
                    } else if (al_eq(si, sym("nil-val")) || al_eq(si, sym("non-nil-val"))) {
                        let target = (if al_eq(al_eq(si, sym("non-nil-val")), want_non_nil_for_t) { t_ref } else { f_ref });
                        cons(xa_air_mk_term("jump", vec![target], xa_air_term_src(term), xa_air_term_attrs(term)), true)
                    } else {
                        let flag_op = nth(0, si);
                        let flag_to_t = al_eq(nth(1, si), want_non_nil_for_t);
                        cons(
                            xa_air_mk_term(
                                "br",
                                vec![
                                    flag_op,
                                    (if al_truthy(&(flag_to_t)) { t_ref } else { f_ref }),
                                    (if al_truthy(&(flag_to_t)) { f_ref } else { t_ref })
                                ],
                                xa_air_term_src(term),
                                xa_air_term_attrs(term)
                            ),
                            true
                        )
                    }
                }
            }
        }
    }
}

/// Applies conditional-branch threading first and falls back to passthrough threading on jump/br/switch terminators.
pub fn xa_air_opt_l_thread_term(term: Val, insts: Val, pt_m: Val, cbr_m: Val) -> Val {
    if term.is_none() {
        cons(None, None)
    } else {
        let cr = xa_air_opt_l_thread_cbr_term(term, insts, pt_m, cbr_m);
        let t1 = head(cr);
        let cchg = tail(cr);
        if (!cchg.is_none()) {
            cons(xa_air_opt_collapse_same_br(t1), true)
        } else {
            let opstr = xa_air_term_op(t1).to_string();
            if ((pt_m.len() > 0) && ((opstr == "jump") || (opstr == "br") || (opstr == "switch"))) {
                let r = xa_air_opt_l_thread_ops(xa_air_term_args(t1), pt_m, None, None);
                if tail(r).is_none() {
                    cons(t1, None)
                } else {
                    let nt = xa_air_mk_term(xa_air_term_op(t1), head(r), xa_air_term_src(t1), xa_air_term_attrs(t1));
                    cons((if (opstr == "br") { xa_air_opt_collapse_same_br(nt) } else { nt }), true)
                }
            } else {
                cons(t1, None)
            }
        }
    }
}

/// Threads passthrough block references embedded inside h.case instructions within a block.
pub fn xa_air_opt_l_thread_insts(insts: Val, i: Val, n: Val, pt_m: Val, acc: Val, chg: Val) -> Val {
    if ((i >= n) || (pt_m.len() == 0)) {
        if (chg.is_none() || (pt_m.len() == 0)) {
            cons(insts, None)
        } else {
            cons(xa_air_list_to_vec(reverse(acc)), chg)
        }
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins);
        let ir = if ((op == "h.case") || al_eq(op, sym("h.case"))) {
            {
                let r = xa_air_opt_l_thread_ops(xa_air_inst_args(ins), pt_m, None, None);
                if tail(r).is_none() {
                    cons(ins, None)
                } else {
                    cons(
                        xa_air_mk_inst(
                            xa_air_inst_dsts(ins),
                            op,
                            head(r),
                            xa_air_inst_facts(ins),
                            xa_air_inst_src(ins),
                            xa_air_inst_attrs(ins)
                        ),
                        true
                    )
                }
            }
        } else {
            cons(ins, None)
        };
        xa_air_opt_l_thread_insts(insts, al_wrap((i + 1)), n, pt_m, cons(head(ir), acc), (if al_truthy(&(chg)) { chg } else { tail(ir) }))
    }
}

/// Applies instruction (optional h.case scan) and terminator jump threading across every block in a function.
pub fn xa_air_opt_l_thread_blks_opt(blocks: Val, b: Val, nb: Val, pt_m: Val, cbr_m: Val, scan_insts_p: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        cons(xa_air_list_to_vec(reverse(acc)), chg)
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let ir = if al_truthy(&(scan_insts_p)) {
            xa_air_opt_l_thread_insts(insts, 0, insts.len(), pt_m, None, None)
        } else {
            cons(insts, None)
        };
        let tr = xa_air_opt_l_thread_term(xa_air_blk_term(blk), insts, pt_m, cbr_m);
        let bchg = al_or(tail(ir), || tail(tr));
        let nblk = if bchg.is_none() {
            blk
        } else {
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                head(ir),
                head(tr),
                xa_air_blk_attrs(blk)
            )
        };
        xa_air_opt_l_thread_blks_opt(blocks, al_wrap((b + 1)), nb, pt_m, cbr_m, scan_insts_p, cons(nblk, acc), (if al_truthy(&(chg)) { chg } else { bchg }))
    }
}

/// Applies instruction and terminator jump threading across every block in a function.
pub fn xa_air_opt_l_thread_blks(blocks: Val, b: Val, nb: Val, pt_m: Val, cbr_m: Val, acc: Val, chg: Val) -> Val {
    xa_air_opt_l_thread_blks_opt(blocks, b, nb, pt_m, cbr_m, true, acc, chg)
}

/// Orchestrates AIR-L passthrough and boolean-select conditional jump threading, optionally skipping h.case scans.
pub fn xa_air_opt_l_jump_thread_core_opt(blocks: Val, scan_insts_p: Val) -> Val {
    let nb = blocks.len();
    let maps = xa_air_opt_l_pt_cbr_maps(blocks, nb);
    let pt_m = head(maps);
    let cbr_m = tail(maps);
    if ((pt_m.len() == 0) && (cbr_m.len() == 0)) {
        cons(blocks, None)
    } else {
        xa_air_opt_l_thread_blks_opt(blocks, 0, nb, pt_m, cbr_m, scan_insts_p, None, None)
    }
}

/// Orchestrates AIR-L passthrough and boolean-select conditional jump threading over a block vector.
pub fn xa_air_opt_l_jump_thread_core(blocks: Val) -> Val {
    xa_air_opt_l_jump_thread_core_opt(blocks, true)
}

/// Standalone AIR-L jump-threading pass on a function.
pub fn xa_air_opt_l_jump_thread(fn_: Val) -> Val {
    let tr = xa_air_opt_l_jump_thread_core(xa_air_fn_blocks(fn_));
    if tail(tr).is_none() {
        fn_
    } else {
        xa_air_opt_rebuild_fn(fn_, head(tr))
    }
}

/// Combined AIR-L CFG cleanup pass: jump threading -> unreachable block pruning -> reverse-RPO DCE.
pub fn xa_air_opt_l_cfg_dce(fn_: Val) -> Val {
    let blocks0 = xa_air_fn_blocks(fn_);
    let blkidx0 = xa_air_fn_blkidx(fn_);
    let tr = xa_air_opt_l_jump_thread_core(blocks0);
    let pr = xa_air_opt_prune_unreachable_core(head(tr), blkidx0);
    let dr = xa_air_opt_dce_core(nth(0, pr), nth(1, pr));
    if (al_truthy(&(tail(tr))) || al_truthy(&(nth(2, pr))) || al_truthy(&(tail(dr)))) {
        xa_air_opt_rebuild_fn(fn_, head(dr))
    } else {
        fn_
    }
}

/// True for FFI runtime calls that enforce the Tier-1 `sandbox == 2` trap on entry and never mutate TC[sandbox].
pub fn xa_air_opt_l_sbpos_rt_gated_p(rtn: Val) -> Val {
    (
        (rtn == "rt_ffi_find_json_special") ||
        (
            (rtn == "rt_ffi_skip_json_ws") ||
            (
                (rtn == "rt_ffi_span_eq") ||
                (
                    (rtn == "rt_ffi_memeq") ||
                    (
                        (rtn == "rt_ffi_copy_at") ||
                        (
                            (rtn == "rt_ffi_memcpy") ||
                            (
                                (rtn == "rt_ffi_memset") ||
                                (
                                    (rtn == "rt_ffi_read_u8") ||
                                    (
                                        (rtn == "rt_ffi_write_u8") ||
                                        (
                                            (rtn == "rt_ffi_read_i64") ||
                                            (
                                                (rtn == "rt_ffi_read_i64_fx") ||
                                                (
                                                    (rtn == "rt_ffi_write_i64") ||
                                                    (
                                                        (rtn == "rt_ffi_read_i32") ||
                                                        (
                                                            (rtn == "rt_ffi_read_u32") ||
                                                            (
                                                                (rtn == "rt_ffi_write_i32") ||
                                                                (
                                                                    (rtn == "rt_ffi_read_u32_be") ||
                                                                    (
                                                                        (rtn == "rt_ffi_write_u32_be") ||
                                                                        (
                                                                            (rtn == "rt_ffi_read_u64_be") ||
                                                                            (
                                                                                (rtn == "rt_ffi_write_u64_be") ||
                                                                                (
                                                                                    (rtn == "rt_ffi_read_f64") ||
                                                                                    (
                                                                                        (rtn == "rt_ffi_write_f64") ||
                                                                                        (
                                                                                            (rtn == "rt_ffi_read_f32") ||
                                                                                            (
                                                                                                (rtn == "rt_ffi_write_f32") ||
                                                                                                (
                                                                                                    (rtn == "rt_ffi_f64_dot_ptr_u") ||
                                                                                                    (
                                                                                                        (rtn == "rt_ffi_parse_f64_to") ||
                                                                                                        (
                                                                                                            (rtn == "rt_ffi_scan_copy_json_str") ||
                                                                                                            (
                                                                                                                (rtn == "rt_ffi_parse_i64_to") ||
                                                                                                                (
                                                                                                                    (rtn == "rt_ffi_read_leb128_to") ||
                                                                                                                    (
                                                                                                                        (rtn == "rt_ffi_read_zigzag_to") ||
                                                                                                                        (
                                                                                                                            (rtn == "rt_ffi_read_zigzag_array") ||
                                                                                                                            (
                                                                                                                                (rtn == "rt_ffi_write_leb128") ||
                                                                                                                                (
                                                                                                                                    (rtn == "rt_ffi_write_zigzag") ||
                                                                                                                                    (
                                                                                                                                        (rtn == "rt_ffi_write_zigzag_from") ||
                                                                                                                                        (
                                                                                                                                            (rtn == "rt_ffi_write_zigzag_array") ||
                                                                                                                                            ((rtn == "rt_ffi_write_bytes") || (rtn == "rt_ffi_write_i64_dec"))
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

/// True for verified call.rt targets that cannot mutate TC[sandbox] (Tier-1 FFI, read-only scan/string, pure numeric).
pub fn xa_air_opt_l_sbpos_rt_pure_p(rtn: Val) -> Val {
    al_or(
        xa_air_opt_l_sbpos_rt_gated_p(rtn),
        || (
            (rtn == "rt_b_bytes_find_json_special") ||
            (
                (rtn == "rt_b_bytes_skip_json_ws") ||
                (
                    (rtn == "rt_b_bytes_find_byte") ||
                    (
                        (rtn == "rt_b_bytes_find_byte_in") ||
                        (
                            (rtn == "rt_b_bytes_find_html_special") ||
                            (
                                (rtn == "rt_b_bytes_u32_at") ||
                                (
                                    (rtn == "rt_b_string_eq_at") ||
                                    (
                                        (rtn == "rt_b_char_code_at") ||
                                        (
                                            (rtn == "rt_add2") ||
                                            (
                                                (rtn == "rt_sub2") ||
                                                (
                                                    (rtn == "rt_mul2") ||
                                                    (
                                                        (rtn == "rt_add2_fold") ||
                                                        (
                                                            (rtn == "rt_sub2_fold") ||
                                                            (
                                                                (rtn == "rt_mul2_fold") ||
                                                                (
                                                                    (rtn == "rt_b_lt") ||
                                                                    (
                                                                        (rtn == "rt_b_le") ||
                                                                        ((rtn == "rt_b_gt") || ((rtn == "rt_b_ge") || ((rtn == "rt_b_eq") || (rtn == "rt_f64_unbox"))))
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

/// Allowlist of non-call AIR-L/AIR-H instructions that cannot mutate TC[sandbox] (all stores/calls clear by default).
pub fn xa_air_opt_l_sbpos_safe_op_p(op: Val) -> Val {
    if (op.len() < 3) {
        None
    } else {
        let c0 = al_at(op, 0);
        let c2 = al_at(op, 2);
        if (c0 == 104) {
            (
                (op == "h.const") ||
                ((op == "h.refine") || ((op == "h.check") || ((op == "h.is") || (op == "h.copy"))))
            )
        } else if (!(c0 == 108)) {
            None
        } else if (c2 == 97) {
            ((op == "l.add") || ((op == "l.add.ovf") || (op == "l.and")))
        } else if (c2 == 98) {
            ((op == "l.bits.f64") || ((op == "l.bitcast") || (op == "l.bswap")))
        } else if (c2 == 99) {
            (
                (op == "l.copy") ||
                (
                    (op == "l.clz") ||
                    (
                        (op == "l.ctz") ||
                        (
                            (op == "l.cvt.f64.f32") ||
                            ((op == "l.cvt.f32.f64") || ((op == "l.cvt.f64.i64") || (op == "l.cvt.i64.f64")))
                        )
                    )
                )
            )
        } else if (c2 == 101) {
            (op == "l.eq")
        } else if (c2 == 102) {
            (
                (op == "l.fix.word") ||
                (
                    (op == "l.fadd") ||
                    (
                        (op == "l.fsub") ||
                        (
                            (op == "l.fmul") ||
                            (
                                (op == "l.fdiv") ||
                                (
                                    (op == "l.feq") ||
                                    (
                                        (op == "l.flt") ||
                                        (
                                            (op == "l.fle") ||
                                            (
                                                (op == "l.fgt") ||
                                                (
                                                    (op == "l.fge") ||
                                                    (
                                                        (op == "l.fne") ||
                                                        (
                                                            (op == "l.f64.to.i64") ||
                                                            (
                                                                (op == "l.f64.bits") ||
                                                                (
                                                                    (op == "l.fmin") ||
                                                                    (
                                                                        (op == "l.fmax") ||
                                                                        ((op == "l.fcmp") || ((op == "l.fsqrt") || ((op == "l.fma") || (op == "l.fmsub"))))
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
        } else if (c2 == 103) {
            ((op == "l.gt") || (op == "l.ge"))
        } else if (c2 == 105) {
            ((op == "l.i64.to.ptr") || (op == "l.i64.to.f64"))
        } else if (c2 == 108) {
            (
                (op == "l.load") ||
                ((op == "l.loadx") || ((op == "l.load.imm") || ((op == "l.lt") || (op == "l.le"))))
            )
        } else if (c2 == 109) {
            ((op == "l.mul") || ((op == "l.mul.ovf") || (op == "l.memcpy")))
        } else if (c2 == 110) {
            ((op == "l.ne") || ((op == "l.neg") || ((op == "l.not") || (op == "l.nop"))))
        } else if (c2 == 111) {
            (op == "l.or")
        } else if (c2 == 112) {
            ((op == "l.ptr.to.i64") || (op == "l.popcnt"))
        } else if (c2 == 115) {
            (
                (op == "l.sub") ||
                (
                    (op == "l.sub.ovf") ||
                    (
                        (op == "l.shl") ||
                        (
                            (op == "l.shr") ||
                            (
                                (op == "l.sar") ||
                                ((op == "l.select") || ((op == "l.sext") || ((op == "l.store") || (op == "l.storex"))))
                            )
                        )
                    )
                )
            )
        } else if (c2 == 116) {
            ((op == "l.tag") || ((op == "l.tc.load") || (op == "l.trunc")))
        } else if (c2 == 117) {
            (
                (op == "l.untag") ||
                ((op == "l.ult") || ((op == "l.ule") || ((op == "l.ugt") || (op == "l.uge"))))
            )
        } else if (c2 == 118) {
            (op == "l.val.bits")
        } else if (c2 == 120) {
            (op == "l.xor")
        } else if (c2 == 122) {
            (op == "l.zext")
        } else {
            None
        }
    }
}

/// True when an instruction is a canonical unindexed `(l.tc.load (type i64) (sym sandbox))` with no special attrs.
pub fn xa_air_opt_l_sbpos_tc_sb_p(op: Val, args: Val, attrs: Val) -> Val {
    (
        (op == "l.tc.load") &&
        (
            attrs.is_none() &&
            (
                pairp(args) &&
                (
                    pairp(tail(args)) &&
                    (
                        tail(tail(args)).is_none() &&
                        (
                            al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) &&
                            (
                                (xa_air_v_op_arg1(head(args)).to_string() == "i64") &&
                                (
                                    al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-sym")) &&
                                    ((xa_air_v_op_arg1(nth(1, args))).to_string() == "sandbox")
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Returns the SSA var name when `args` holds one `'var` and one `(imm-i want)` in either order, else nil.
pub fn xa_air_opt_l_sbpos_var_imm(args: Val, want: Val) -> Val {
    if (pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
        let a = head(args);
        let b = nth(1, args);
        if (al_eq(xa_air_v_op_tag(a), sym("var")) &&
            al_eq(xa_air_v_op_tag(b), sym("imm-i")) &&
            (xa_air_v_op_arg1(b) == want)) {
            xa_air_v_op_arg1(a)
        } else if (al_eq(xa_air_v_op_tag(b), sym("var")) &&
            al_eq(xa_air_v_op_tag(a), sym("imm-i")) &&
            (xa_air_v_op_arg1(a) == want)) {
            xa_air_v_op_arg1(b)
        } else {
            None
        }
    } else {
        None
    }
}

/// Returns the SSA var name `v` for `(l.gt v (i 0))` or `(l.lt (i 0) v)`, else nil.
pub fn xa_air_opt_l_sbpos_gt0_var(op: Val, args: Val) -> Val {
    if (pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
        let a = head(args);
        let b = nth(1, args);
        if ((op == "l.gt") &&
            al_eq(xa_air_v_op_tag(a), sym("var")) &&
            al_eq(xa_air_v_op_tag(b), sym("imm-i")) &&
            (xa_air_v_op_arg1(b) == 0)) {
            xa_air_v_op_arg1(a)
        } else if ((op == "l.lt") &&
            al_eq(xa_air_v_op_tag(a), sym("imm-i")) &&
            (xa_air_v_op_arg1(a) == 0) &&
            al_eq(xa_air_v_op_tag(b), sym("var"))) {
            xa_air_v_op_arg1(b)
        } else {
            None
        }
    } else {
        None
    }
}

/// Extracts an SSA var name from `(nth k args)` when the operand is `'var`, else nil. Used to record proven
/// non-null pointer slots on return from verified FFI runtime calls.
pub fn xa_air_opt_l_sbpos_nth_var_name(args: Val, k: Val) -> Val {
    let n = xa_list_len(args);
    if (k < n) {
        let a = nth(k, args);
        if ((!a.is_none()) && al_eq(xa_air_v_op_tag(a), sym("var"))) {
            xa_air_v_op_arg1(a)
        } else {
            None
        }
    } else {
        None
    }
}

/// Puts `v` into `m` when `v` is non-nil; returns `m` unchanged otherwise.
pub fn xa_air_opt_l_sbpos_maybe_put(m: Val, v: Val) -> Val {
    if v.is_none() {
        m
    } else {
        map_put(m, v, true)
    }
}

/// Records proven (val.bits p) > 0 on canonical user-space platforms (< 2^63); never populate with weaker !=0 facts pointer arguments guaranteed on normal return from verified FFI runtime calls.
pub fn xa_air_opt_l_sbpos_rt_nz_args(rtn: Val, args: Val, zero_m: Val, nz_m: Val) -> Val {
    let a1 = (if pairp(tail(args)) { nth(1, args) } else { None });
    let p1 = if ((!a1.is_none()) && al_eq(xa_air_v_op_tag(a1), sym("var"))) {
        xa_air_v_op_arg1(a1)
    } else {
        None
    };
    if p1.is_none() {
        nz_m
    } else if ((rtn == "rt_ffi_find_json_special") ||
        (rtn == "rt_ffi_skip_json_ws") ||
        (rtn == "rt_ffi_span_eq") ||
        (rtn == "rt_ffi_memset")) {
        map_put(nz_m, p1, true)
    } else if (rtn == "rt_ffi_memcpy") {
        let m1 = map_put(nz_m, p1, true);
        let a2 = (if pairp(tail(tail(args))) { nth(2, args) } else { None });
        if ((!a2.is_none()) && al_eq(xa_air_v_op_tag(a2), sym("var"))) {
            map_put(m1, xa_air_v_op_arg1(a2), true)
        } else {
            m1
        }
    } else if ((rtn == "rt_ffi_copy_at") ||
        (rtn == "rt_ffi_memeq") ||
        (rtn == "rt_ffi_write_zigzag_from") ||
        (rtn == "rt_ffi_write_zigzag_array")) {
        let m1 = map_put(nz_m, p1, true);
        let a3 = (if (pairp(tail(tail(args))) && pairp(tail(tail(tail(args))))) { nth(3, args) } else { None });
        if ((!a3.is_none()) && al_eq(xa_air_v_op_tag(a3), sym("var"))) {
            map_put(m1, xa_air_v_op_arg1(a3), true)
        } else {
            m1
        }
    } else if ((rtn == "rt_ffi_scan_copy_json_str") ||
        (rtn == "rt_ffi_parse_i64_to") ||
        (rtn == "rt_ffi_parse_f64_to") ||
        (rtn == "rt_ffi_read_leb128_to") ||
        (rtn == "rt_ffi_read_zigzag_to") ||
        (rtn == "rt_ffi_read_zigzag_array")) {
        let m1 = map_put(nz_m, p1, true);
        xa_air_opt_l_sbpos_maybe_put(m1, xa_air_opt_l_sbpos_nth_var_name(args, 4))
    } else if ((rtn == "rt_ffi_read_u8") ||
        (rtn == "rt_ffi_write_u8") ||
        (rtn == "rt_ffi_read_i64") ||
        (rtn == "rt_ffi_read_i64_fx") ||
        (rtn == "rt_ffi_write_i64") ||
        (rtn == "rt_ffi_read_i32") ||
        (rtn == "rt_ffi_read_u32") ||
        (rtn == "rt_ffi_write_i32") ||
        (rtn == "rt_ffi_read_u32_be") ||
        (rtn == "rt_ffi_write_u32_be") ||
        (rtn == "rt_ffi_read_u64_be") ||
        (rtn == "rt_ffi_write_u64_be") ||
        (rtn == "rt_ffi_read_f64") ||
        (rtn == "rt_ffi_write_f64") ||
        (rtn == "rt_ffi_read_f32") ||
        (rtn == "rt_ffi_write_f32") ||
        (rtn == "rt_ffi_write_leb128") ||
        (rtn == "rt_ffi_write_zigzag") ||
        (rtn == "rt_ffi_write_bytes") ||
        (rtn == "rt_ffi_write_i64_dec") ||
        (rtn == "rt_ffi_ptr_add")) {
        map_put(nz_m, p1, true)
    } else {
        nz_m
    }
}

/// True when a `call.rt` target is verified to return a tagged fixnum on every normal-return path.
pub fn xa_air_opt_l_sbpos_rt_fix_ret_p(rtn: Val) -> Val {
    (
        (rtn == "rt_ffi_read_u8") ||
        (
            (rtn == "rt_ffi_read_i64_fx") ||
            (
                (rtn == "rt_ffi_read_i32") ||
                (
                    (rtn == "rt_ffi_read_u32") ||
                    (
                        (rtn == "rt_ffi_read_u32_be") ||
                        (
                            (rtn == "rt_ffi_scan_copy_json_str") ||
                            (
                                (rtn == "rt_ffi_parse_i64_to") ||
                                (
                                    (rtn == "rt_ffi_parse_f64_to") ||
                                    (
                                        (rtn == "rt_ffi_read_leb128_to") ||
                                        (
                                            (rtn == "rt_ffi_read_zigzag_to") ||
                                            (
                                                (rtn == "rt_ffi_read_zigzag_array") ||
                                                (
                                                    (rtn == "rt_ffi_write_leb128") ||
                                                    (
                                                        (rtn == "rt_ffi_write_zigzag") ||
                                                        (
                                                            (rtn == "rt_ffi_write_zigzag_from") ||
                                                            (
                                                                (rtn == "rt_ffi_write_zigzag_array") ||
                                                                (
                                                                    (rtn == "rt_ffi_write_bytes") ||
                                                                    (
                                                                        (rtn == "rt_ffi_write_i64_dec") ||
                                                                        ((rtn == "rt_ffi_find_json_special") || (rtn == "rt_ffi_skip_json_ws"))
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

/// True when operand `opnd` is a proven fixnum SSA variable under `fix-v` (raw `'imm-i` immediates are never
/// treated as tagged `val` fixnums, preventing any unboxed-immediate confusion on `l.select` or block edges).
pub fn xa_air_opt_l_sbpos_op_is_fix_p(opnd: Val, ptype: Val, fix_v: Val) -> Val {
    (al_eq(xa_air_v_op_tag(opnd), sym("var")) && fix_v.contains_key(xa_air_v_op_arg1(opnd)))
}

/// True for instruction forms that introduce a fresh provably-fix-tagged value: `l.fix.word`, any
/// instruction whose refinement facts already carry the "fix" bit, fixnum `h.const` / copy / refine / select,
/// or single-dst `call.rt` to a runtime routine proven to always return a tagged fixnum on normal return.
pub fn xa_air_opt_l_sbpos_def_adds_fix_p(op: Val, ins: Val, fix_v: Val) -> Val {
    if (op == "l.fix.word") {
        true
    } else if al_truthy(&(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "fix"))) {
        true
    } else if (op == "h.const") {
        let dsts = xa_air_inst_dsts(ins);
        let args = xa_air_inst_args(ins);
        if pairp(dsts) {
            if tail(dsts).is_none() {
                if pairp(args) {
                    if tail(args).is_none() {
                        if (xa_air_v_dst_type(head(dsts)).to_string() == "val") {
                            if al_eq(xa_air_v_op_tag(head(args)), sym("imm-i")) {
                                xa_air_l_fixnum_fits(xa_air_v_op_arg1(head(args)))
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
    } else if ((op == "h.refine") || (op == "h.copy") || (op == "l.copy")) {
        let args = xa_air_inst_args(ins);
        (
            pairp(args) &&
            (
                al_eq(xa_air_v_op_tag(head(args)), sym("var")) &&
                fix_v.contains_key(xa_air_v_op_arg1(head(args)))
            )
        )
    } else if (op == "l.select") {
        let dsts = xa_air_inst_dsts(ins);
        let args = xa_air_inst_args(ins);
        if pairp(dsts) {
            if tail(dsts).is_none() {
                if pairp(args) {
                    if pairp(tail(args)) {
                        if pairp(tail(tail(args))) {
                            {
                                let dty = xa_air_v_dst_type(head(dsts));
                                if (dty.to_string() == "val") {
                                    if al_truthy(&(xa_air_opt_l_sbpos_op_is_fix_p(nth(1, args), dty, fix_v))) {
                                        xa_air_opt_l_sbpos_op_is_fix_p(nth(2, args), dty, fix_v)
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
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
    } else if (op == "call.rt") {
        let args = xa_air_inst_args(ins);
        let a0 = (if pairp(args) { head(args) } else { None });
        if (!a0.is_none()) {
            if al_eq(xa_air_v_op_tag(a0), sym("imm-sym")) {
                xa_air_opt_l_sbpos_rt_fix_ret_p(xa_air_v_op_arg1(a0).to_string())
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

/// Seeds the entry fix-v set from function parameters (block 0's params) that carry the "fix" refinement fact,
/// so closed-world guard-elided `i64`/fixnum params participate in the `(l.gt (l.val.bits p) 0)` fold.
pub fn xa_air_opt_l_sbpos_init_fix_v_params(params: Val, acc: Val) -> Val {
    if params.is_none() {
        acc
    } else {
        let p = head(params);
        xa_air_opt_l_sbpos_init_fix_v_params(tail(params), if al_truthy(&(xa_air_v_has_fact_p(xa_air_v_param_facts(p), "fix"))) {
            map_put(acc, xa_air_v_param_name(p), true)
        } else {
            acc
        })
    }
}

/// Unified in-place `!map` prescan over reachable blocks in RPO order, tracking `has-cand` and `has-sb` (`l.tc.load sandbox`).
// local
// !unique: zero_m: !map, vb_m: !map, a7_m: !map, fix_m: !map, nfix_m: !map, gt0_m: !map
fn xa_air_opt_l_sbpos_prescan_u(rpo: Val, blocks: Vec<Val>, insts: Val, i: i64, ni: i64, has_cand: Val, has_sb: Val, zero_m: HashMap<Val, Val>, vb_m: HashMap<Val, Val>, a7_m: HashMap<Val, Val>, fix_m: HashMap<Val, Val>, nfix_m: HashMap<Val, Val>, gt0_m: HashMap<Val, Val>) -> Val {
    if (i < ni) {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let c0 = (if (op.len() > 2) { al_at(op, 0) } else { 0 });
        let c2 = (if (op.len() > 2) { al_at(op, 2) } else { 0 });
        if (!(((c0 == 104) && (c2 == 99)) ||
            ((c0 == 108) &&
                ((c2 == 118) ||
                    (c2 == 97) ||
                    (c2 == 101) ||
                    (c2 == 110) ||
                    (c2 == 103) ||
                    (c2 == 108) ||
                    (c2 == 116))))) {
            xa_air_opt_l_sbpos_prescan_u(rpo, blocks, insts, al_wrap((i + 1)), ni, has_cand, has_sb, zero_m, vb_m, a7_m, fix_m, nfix_m, gt0_m)
        } else {
            let dsts = xa_air_inst_dsts(ins);
            let d0 = (if (pairp(dsts) && tail(dsts).is_none()) { xa_air_v_dst_name(head(dsts)) } else { None });
            let args = xa_air_inst_args(ins);
            let z_hit = (
                (!d0.is_none()) &&
                (
                    (c0 == 104) &&
                    (
                        (op == "h.const") &&
                        (
                            pairp(args) &&
                            (
                                tail(args).is_none() &&
                                (al_eq(xa_air_v_op_tag(head(args)), sym("imm-i")) && (xa_air_v_op_arg1(head(args)) == 0))
                            )
                        )
                    )
                )
            );
            let vb_hit = (
                (!d0.is_none()) &&
                (
                    (c2 == 118) &&
                    (
                        (op == "l.val.bits") &&
                        (pairp(args) && (tail(args).is_none() && al_eq(xa_air_v_op_tag(head(args)), sym("var"))))
                    )
                )
            );
            let vb1: HashMap<Val, Val> = (if al_truthy(&(vb_hit)) { map_put(vb_m, d0, xa_air_v_op_arg1(head(args))) } else { vb_m }); // !unique
            let a7v = if ((!d0.is_none()) && (c2 == 97) && (op == "l.and")) {
                xa_air_opt_l_sbpos_var_imm(args, 7)
            } else {
                None
            };
            let a71: HashMap<Val, Val> = if ((!a7v.is_none()) && vb1.contains_key(a7v)) {
                map_put(a7_m, d0, vb1.get(a7v))
            } else {
                a7_m
            }; // !unique
            let eq0v = if ((!d0.is_none()) && (c2 == 101) && (op == "l.eq")) {
                xa_air_opt_l_sbpos_var_imm(args, 0)
            } else {
                None
            };
            let fix_val = (if (!eq0v.is_none()) { a71.get(eq0v) } else { None });
            let fix_hit = (!fix_val.is_none());
            let ne0v = if ((!d0.is_none()) && (c2 == 110) && (op == "l.ne")) {
                xa_air_opt_l_sbpos_var_imm(args, 0)
            } else {
                None
            };
            let nfix_val = (if (!ne0v.is_none()) { a71.get(ne0v) } else { None });
            let nfix_hit = (!nfix_val.is_none());
            let gtv = if (((c2 == 103) || (c2 == 108)) && (!d0.is_none())) {
                xa_air_opt_l_sbpos_gt0_var(op, args)
            } else {
                None
            };
            let sb_hit = (if (c2 == 116) { xa_air_opt_l_sbpos_tc_sb_p(op, args, xa_air_inst_attrs(ins)) } else { None });
            xa_air_opt_l_sbpos_prescan_u(rpo, blocks, insts, al_wrap((i + 1)), ni, if al_truthy(&(has_cand)) {
                has_cand
            } else {
                if al_truthy(&(sb_hit)) {
                    sb_hit
                } else {
                    (if (!gtv.is_none()) { true } else { (if al_truthy(&(fix_hit)) { fix_hit } else { nfix_hit }) })
                }
            }, (if al_truthy(&(has_sb)) { has_sb } else { sb_hit }), (if al_truthy(&(z_hit)) { map_put(zero_m, d0, true) } else { zero_m }), vb1, a71, (if al_truthy(&(fix_hit)) { map_put(fix_m, d0, fix_val) } else { fix_m }), (if al_truthy(&(nfix_hit)) { map_put(nfix_m, d0, nfix_val) } else { nfix_m }), (if (!gtv.is_none()) { map_put(gt0_m, d0, gtv) } else { gt0_m }))
        }
    } else if rpo.is_none() {
        vec![has_cand, zero_m, vb_m, fix_m, nfix_m, gt0_m, has_sb]
    } else {
        let nis = xa_air_blk_insts(al_vec_ref(blocks, head(rpo)));
        xa_air_opt_l_sbpos_prescan_u(tail(rpo), blocks, nis, 0, nis.len(), has_cand, has_sb, zero_m, vb_m, a7_m, fix_m, nfix_m, gt0_m)
    }
}

/// Prescans all reachable blocks in RPO order using in-place `!map`s so every SSA def is seen before its uses.
pub fn xa_air_opt_l_sbpos_prescan_rpo(rpo: Val, blocks: Val, has_cand: Val, zero_m: Val, vb_m: Val, a7_m: Val, fix_m: Val, nfix_m: Val, gt0_m: Val) -> Val {
    xa_air_opt_l_sbpos_prescan_u(rpo, blocks, None, 0, 0, has_cand, None, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new())
}

/// Intersects keys of `ks` against `other`, accumulating matching entries into `acc`.
pub fn xa_air_opt_l_sbpos_map_inter_loop(ks: Val, other: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        xa_air_opt_l_sbpos_map_inter_loop(tail(ks), other, (if other.contains_key(k) { map_put(acc, k, true) } else { acc }))
    }
}

/// True when every key of the boolean fact map `m1` is in `m2`: one native unsorted merge, no sorted `map-keys`.
pub fn xa_air_opt_l_sbpos_sub_p(m1: Val, m2: Val) -> Val {
    (al_eq(m1, m2) || ((map_merge(m2, m1)).len() == m2.len()))
}

/// Computes the key intersection of two boolean fact maps (every value is `t`): an operand contained in the other is
/// the result as is; otherwise the smaller map's keys are scanned.
pub fn xa_air_opt_l_sbpos_map_inter(m1: Val, m2: Val) -> Val {
    let n1 = m1.len();
    let n2 = m2.len();
    if al_eq(m1, m2) {
        m1
    } else if ((n1 == 0) || (n2 == 0)) {
        HashMap::new()
    } else if (n1 <= n2) {
        if al_truthy(&(xa_air_opt_l_sbpos_sub_p(m1, m2))) {
            m1
        } else {
            xa_air_opt_l_sbpos_map_inter_loop(map_keys(m1), m2, HashMap::new())
        }
    } else if al_truthy(&(xa_air_opt_l_sbpos_sub_p(m2, m1))) {
        m2
    } else {
        xa_air_opt_l_sbpos_map_inter_loop(map_keys(m2), m1, HashMap::new())
    }
}

/// True when two boolean fact maps contain the exact same key set.
pub fn xa_air_opt_l_sbpos_map_eq_p(m1: Val, m2: Val) -> Val {
    (if (m1.len() == m2.len()) { xa_air_opt_l_sbpos_sub_p(m1, m2) } else { None })
}

/// Lattice bottom state: nothing known about TC[sandbox] or positive/fixnum SSA values.
pub fn xa_air_opt_l_sbpos_bot() -> Val {
    vec![None, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new()]
}

/// Lattice meet of two dataflow states (`'top` is the identity element).
pub fn xa_air_opt_l_sbpos_meet(s1: Val, s2: Val) -> Val {
    if (al_eq(s1, sym("top")) || al_eq(s1, s2)) {
        s2
    } else if al_eq(s2, sym("top")) {
        s1
    } else {
        vec![
            (if al_truthy(&(nth(0, s1))) { nth(0, s2) } else { None }),
            xa_air_opt_l_sbpos_map_inter(nth(1, s1), nth(1, s2)),
            xa_air_opt_l_sbpos_map_inter(nth(2, s1), nth(2, s2)),
            xa_air_opt_l_sbpos_map_inter(nth(3, s1), nth(3, s2)),
            xa_air_opt_l_sbpos_map_inter(nth(4, s1), nth(4, s2))
        ]
    }
}

/// Exact structural equality on two concrete dataflow states (for fixpoint convergence).
pub fn xa_air_opt_l_sbpos_state_eq_p(s1: Val, s2: Val) -> Val {
    if al_eq(s1, s2) {
        true
    } else if (al_eq(s1, sym("top")) || al_eq(s2, sym("top"))) {
        None
    } else {
        if al_eq(nth(0, s1), nth(0, s2)) {
            if al_truthy(&(xa_air_opt_l_sbpos_map_eq_p(nth(1, s1), nth(1, s2)))) {
                if al_truthy(&(xa_air_opt_l_sbpos_map_eq_p(nth(2, s1), nth(2, s2)))) {
                    if al_truthy(&(xa_air_opt_l_sbpos_map_eq_p(nth(3, s1), nth(3, s2)))) {
                        xa_air_opt_l_sbpos_map_eq_p(nth(4, s1), nth(4, s2))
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

/// Transfers `(sb-not2 pos-m pos-v nz-v fix-v)` plus intra-block `sb-loads`/`sb-eq2s` across one block's instructions.
pub fn xa_air_opt_l_sbpos_xfer_insts(insts: Val, i: Val, n: Val, sb: Val, pos_m: Val, pos_v: Val, nz_v: Val, fix_v: Val, sb_loads: Val, sb_eq2s: Val, zero_m: Val) -> Val {
    if (i >= n) {
        cons(vec![sb, pos_m, pos_v, nz_v, fix_v], sb_eq2s)
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let dsts = xa_air_inst_dsts(ins);
        let d0 = (if (pairp(dsts) && tail(dsts).is_none()) { xa_air_v_dst_name(head(dsts)) } else { None });
        let args = xa_air_inst_args(ins);
        let attrs = xa_air_inst_attrs(ins);
        let fix_v_2 = if ((!d0.is_none()) && al_truthy(&(xa_air_opt_l_sbpos_def_adds_fix_p(op, ins, fix_v)))) {
            map_put(fix_v, d0, true)
        } else {
            fix_v
        };
        if ((!d0.is_none()) &&
            (op == "call.rt") &&
            pairp(args) &&
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
            let rtn = xa_air_v_op_arg1(head(args)).to_string();
            let nz1 = xa_air_opt_l_sbpos_rt_nz_args(rtn, args, zero_m, nz_v);
            if al_truthy(&(xa_air_opt_l_sbpos_rt_gated_p(rtn))) {
                xa_air_opt_l_sbpos_xfer_insts(insts, al_wrap((i + 1)), n, true, pos_m, pos_v, nz1, fix_v_2, sb_loads, sb_eq2s, zero_m)
            } else if al_truthy(&(xa_air_opt_l_sbpos_rt_pure_p(rtn))) {
                xa_air_opt_l_sbpos_xfer_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz1, fix_v_2, sb_loads, sb_eq2s, zero_m)
            } else {
                xa_air_opt_l_sbpos_xfer_insts(insts, al_wrap((i + 1)), n, None, pos_m, pos_v, nz1, fix_v_2, HashMap::new(), HashMap::new(), zero_m)
            }
        } else if ((!d0.is_none()) && al_truthy(&(xa_air_opt_l_sbpos_tc_sb_p(op, args, attrs)))) {
            xa_air_opt_l_sbpos_xfer_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, map_put(sb_loads, d0, true), sb_eq2s, zero_m)
        } else if ((!d0.is_none()) && (op == "l.eq")) {
            let sbm = xa_air_opt_l_sbpos_var_imm(args, 2);
            let eq1 = if ((!sbm.is_none()) && sb_loads.contains_key(sbm)) {
                map_put(sb_eq2s, d0, true)
            } else {
                sb_eq2s
            };
            xa_air_opt_l_sbpos_xfer_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, sb_loads, eq1, zero_m)
        } else if al_truthy(&(xa_air_opt_l_sbpos_safe_op_p(op))) {
            xa_air_opt_l_sbpos_xfer_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, sb_loads, sb_eq2s, zero_m)
        } else {
            xa_air_opt_l_sbpos_xfer_insts(insts, al_wrap((i + 1)), n, None, pos_m, pos_v, nz_v, fix_v_2, HashMap::new(), HashMap::new(), zero_m)
        }
    }
}

/// Removes all block-parameter names in `params` from `fix-v` (conservative fallback for unmatched/mismatched edges).
pub fn xa_air_opt_l_sbpos_del_params(params: Val, fix_v: Val) -> Val {
    if params.is_none() {
        fix_v
    } else {
        let pn = xa_air_v_param_name(head(params));
        xa_air_opt_l_sbpos_del_params(tail(params), (if fix_v.contains_key(pn) { map_del(fix_v, pn) } else { fix_v }))
    }
}

/// Simultaneously binds `params` from incoming `eargs` against snapshot `old-fix`, setting proven-fix params and
/// clearing non-fix params so backedges cannot retain stale loop-header facts from prior fixpoint iterations.
pub fn xa_air_opt_l_sbpos_bind_params_loop(params: Val, eargs: Val, old_fix: Val, cur_fix: Val) -> Val {
    if params.is_none() {
        cur_fix
    } else {
        let p = head(params);
        let pn = xa_air_v_param_name(p);
        let pt = xa_air_v_param_type(p);
        let ok = al_or(
            xa_air_v_has_fact_p(xa_air_v_param_facts(p), "fix"),
            || xa_air_opt_l_sbpos_op_is_fix_p(head(eargs), pt, old_fix)
        );
        let nf = (if al_truthy(&(ok)) { map_put(cur_fix, pn, true) } else { (if cur_fix.contains_key(pn) { map_del(cur_fix, pn) } else { cur_fix }) });
        xa_air_opt_l_sbpos_bind_params_loop(tail(params), tail(eargs), old_fix, nf)
    }
}

/// Applies incoming edge argument list `eargs` to target block parameters `bparams` on state `st`.
pub fn xa_air_opt_l_sbpos_with_edge_params(st: Val, bparams: Val, eargs: Val) -> Val {
    if bparams.is_none() {
        st
    } else {
        let old_fx = nth(4, st);
        let new_fx = if (xa_list_len(bparams) == xa_list_len(eargs)) {
            xa_air_opt_l_sbpos_bind_params_loop(bparams, eargs, old_fx, old_fx)
        } else {
            xa_air_opt_l_sbpos_del_params(bparams, old_fx)
        };
        vec![nth(0, st), nth(1, st), nth(2, st), nth(3, st), new_fx]
    }
}

/// Conservatively clears all `bparams` from `st`'s `fix-v` when no matching edge-argument list is available.
pub fn xa_air_opt_l_sbpos_clear_edge_params(st: Val, bparams: Val) -> Val {
    if bparams.is_none() {
        st
    } else {
        vec![
            nth(0, st),
            nth(1, st),
            nth(2, st),
            nth(3, st),
            xa_air_opt_l_sbpos_del_params(bparams, nth(4, st))
        ]
    }
}

/// Refines a `br` predecessor's exit state for its true (`is-true-p=t`) or false arm when `bt != bf`.
pub fn xa_air_opt_l_sbpos_br_arm_state(out_pair: Val, c_op: Val, is_true_p: Val, bt: Val, bf: Val, info: Val) -> Val {
    let st = head(out_pair);
    let sb_eq2s = tail(out_pair);
    if ((!(al_eq(xa_air_v_op_tag(c_op), sym("var")))) || bt.is_none() || bf.is_none() || (bt == bf)) {
        st
    } else {
        let cn = xa_air_v_op_arg1(c_op);
        let sb = nth(0, st);
        let pos_m = nth(1, st);
        let pos_v = nth(2, st);
        let nz_v = nth(3, st);
        let fix_v = nth(4, st);
        let vb_m = nth(2, info);
        let fix_m = nth(3, info);
        let gt0_m = nth(5, info);
        if (!al_truthy(&(is_true_p))) {
            if sb_eq2s.contains_key(cn) {
                vec![true, pos_m, pos_v, nz_v, fix_v]
            } else {
                st
            }
        } else {
            let gv = gt0_m.get(cn);
            let gp = (if gv.is_none() { None } else { vb_m.get(gv) });
            let pos1 = (if gv.is_none() { pos_m } else { map_put(pos_m, gv, true) });
            let pv1 = (if gp.is_none() { pos_v } else { map_put(pos_v, gp, true) });
            let nz1 = (if gp.is_none() { nz_v } else { map_put(nz_v, gp, true) });
            let fp = fix_m.get(cn);
            let fx1 = (if fp.is_none() { fix_v } else { map_put(fix_v, fp, true) });
            vec![sb, pos1, pv1, nz1, fx1]
        }
    }
}

/// Meets all `switch` outgoing arms targeting `dst-b` (with their edge argument lists) into `acc`, returning `(cons acc hit-p)`.
pub fn xa_air_opt_l_sbpos_meet_sw_edges(sargs: Val, st: Val, blkidx: Val, dst_b: Val, bparams: Val, acc: Val, hit_p: Val) -> Val {
    if sargs.is_none() {
        cons(acc, hit_p)
    } else {
        let a = head(sargs);
        let tag = xa_air_v_op_tag(a);
        let bref = (if al_eq(tag, sym("blk-ref")) { a } else { (if al_eq(tag, sym("sw-arm")) { xa_air_v_op_arg2(a) } else { None }) });
        if ((!bref.is_none()) &&
            al_eq(xa_air_v_op_tag(bref), sym("blk-ref")) &&
            (blkidx.get(xa_air_v_op_arg1(bref)) == dst_b)) {
            xa_air_opt_l_sbpos_meet_sw_edges(tail(sargs), st, blkidx, dst_b, bparams, xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_with_edge_params(st, bparams, xa_air_v_op_arg2(bref))), true)
        } else {
            xa_air_opt_l_sbpos_meet_sw_edges(tail(sargs), st, blkidx, dst_b, bparams, acc, hit_p)
        }
    }
}

/// Meets every outgoing CFG edge from one predecessor `term` targeting `dst-b`, refining branch guards before
/// binding `bparams` from each edge's argument list (handling multi-edge `br`/`switch` joins soundly).
pub fn xa_air_opt_l_sbpos_meet_pred_edges(out_pair: Val, term: Val, blkidx: Val, info: Val, dst_b: Val, bparams: Val, acc: Val) -> Val {
    let st = head(out_pair);
    let top = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
    let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
    if ((top == "jump") &&
        pairp(targs) &&
        al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")) &&
        (blkidx.get(xa_air_v_op_arg1(head(targs))) == dst_b)) {
        xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_with_edge_params(st, bparams, xa_air_v_op_arg2(head(targs))))
    } else if ((top == "br") && pairp(targs) && pairp(tail(targs)) && pairp(tail(tail(targs)))) {
        let c_op = nth(0, targs);
        let bt_op = nth(1, targs);
        let bf_op = nth(2, targs);
        let bt = if al_eq(xa_air_v_op_tag(bt_op), sym("blk-ref")) {
            blkidx.get(xa_air_v_op_arg1(bt_op))
        } else {
            None
        };
        let bf = if al_eq(xa_air_v_op_tag(bf_op), sym("blk-ref")) {
            blkidx.get(xa_air_v_op_arg1(bf_op))
        } else {
            None
        };
        let hit_t = (bt == dst_b);
        let hit_f = (bf == dst_b);
        let acc1 = if al_truthy(&(hit_t)) {
            xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_with_edge_params(xa_air_opt_l_sbpos_br_arm_state(out_pair, c_op, true, bt, bf, info), bparams, xa_air_v_op_arg2(bt_op)))
        } else {
            acc
        };
        let acc2 = if al_truthy(&(hit_f)) {
            xa_air_opt_l_sbpos_meet(acc1, xa_air_opt_l_sbpos_with_edge_params(xa_air_opt_l_sbpos_br_arm_state(out_pair, c_op, None, bt, bf, info), bparams, xa_air_v_op_arg2(bf_op)))
        } else {
            acc1
        };
        if (al_truthy(&(hit_t)) || al_truthy(&(hit_f))) {
            acc2
        } else {
            xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_clear_edge_params(st, bparams))
        }
    } else if ((top == "switch") && pairp(targs)) {
        let r = xa_air_opt_l_sbpos_meet_sw_edges(tail(targs), st, blkidx, dst_b, bparams, acc, None);
        if al_truthy(&(tail(r))) {
            head(r)
        } else {
            xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_clear_edge_params(st, bparams))
        }
    } else {
        xa_air_opt_l_sbpos_meet(acc, xa_air_opt_l_sbpos_clear_edge_params(st, bparams))
    }
}

/// Meets incoming edge states from predecessor list `ps` into accumulator `acc` (`'top` until a visited pred is seen).
pub fn xa_air_opt_l_sbpos_meet_preds(ps: Val, dst_b: Val, bparams: Val, blocks: Val, out_m: Val, blkidx: Val, info: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else {
        let p = head(ps);
        let op = out_m.get(p);
        if op.is_none() {
            xa_air_opt_l_sbpos_meet_preds(tail(ps), dst_b, bparams, blocks, out_m, blkidx, info, acc)
        } else {
            xa_air_opt_l_sbpos_meet_preds(tail(ps), dst_b, bparams, blocks, out_m, blkidx, info, xa_air_opt_l_sbpos_meet_pred_edges(op, xa_air_blk_term(al_vec_ref(blocks, p)), blkidx, info, dst_b, bparams, acc))
        }
    }
}

/// Entry/handler/unreachable fallback: carries the per-fn `init-fix-v` seeded from (facts fix) params so
/// immutable parameter facts hold on every reachable block including handlers.
pub fn xa_air_opt_l_sbpos_bot_init(init_fix_v: Val) -> Val {
    vec![None, HashMap::new(), HashMap::new(), HashMap::new(), init_fix_v]
}

/// Fast transfer over one block when `has-sb == nil` and `gt0-m` is empty: only tracks `fix-v` additions (zero map allocs).
// local
fn xa_air_opt_l_sbpos_xfer_fix_only(insts: Val, i: i64, n: i64, fix_v: Val) -> Val {
    if (i >= n) {
        fix_v
    } else {
        let ins = al_vec_ref(insts, i);
        let dsts = xa_air_inst_dsts(ins);
        let d0 = (if (pairp(dsts) && tail(dsts).is_none()) { xa_air_v_dst_name(head(dsts)) } else { None });
        if d0.is_none() {
            xa_air_opt_l_sbpos_xfer_fix_only(insts, al_wrap((i + 1)), n, fix_v)
        } else {
            let op0 = xa_air_inst_op(ins);
            let op = (if stringp(op0) { op0 } else { op0.to_string() });
            xa_air_opt_l_sbpos_xfer_fix_only(insts, al_wrap((i + 1)), n, if al_truthy(&(xa_air_opt_l_sbpos_def_adds_fix_p(op, ins, fix_v))) {
                map_put(fix_v, d0, true)
            } else {
                fix_v
            })
        }
    }
}

/// Fused `!map` (`in-m`) bounded optimistic fixpoint solver (up to `max-iter` RPO sweeps).
// local
// !unique: in_m: !map
fn xa_air_opt_l_sbpos_fix_u(iter: Val, max_iter: Val, full_rpo: Val, rpo: Val, blocks: Val, preds: Val, blkidx: Val, info: Val, init_bot: Val, in_m: HashMap<Val, Val>, out_m: Val, chg: Val) -> Val {
    if rpo.is_none() {
        if (!al_truthy(&(chg))) {
            cons(in_m, out_m)
        } else if (al_wrap((iter + 1)) >= max_iter) {
            None
        } else {
            xa_air_opt_l_sbpos_fix_u(al_wrap((iter + 1)), max_iter, full_rpo, full_rpo, blocks, preds, blkidx, info, init_bot, in_m, out_m, None)
        }
    } else {
        let b = head(rpo);
        let ps = preds.get(b);
        let bparams = (if (b == 0) { None } else { xa_air_blk_params(al_vec_ref(blocks, b)) });
        let st_in0 = (if ((b == 0) || al_eq(ps, sym("handler")) || ps.is_none()) { init_bot } else { {
            let m = xa_air_opt_l_sbpos_meet_preds(ps, b, bparams, blocks, out_m, blkidx, info, sym("top"));
            if al_eq(m, sym("top")) {
                init_bot
            } else {
                m
            }
        } });
        let st_in = if bparams.is_none() {
            st_in0
        } else {
            vec![
                nth(0, st_in0),
                nth(1, st_in0),
                nth(2, st_in0),
                nth(3, st_in0),
                xa_air_opt_l_sbpos_init_fix_v_params(bparams, nth(4, st_in0))
            ]
        };
        let prev_in = in_m.get(b);
        let bchg = (prev_in.is_none() || (!(al_truthy(&(xa_air_opt_l_sbpos_state_eq_p(prev_in, st_in))))));
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        let fix_only = ((!(al_truthy(&(nth(6, info))))) && ((nth(5, info)).len() == 0));
        let out_pair = if (al_truthy(&(bchg)) || out_m.get(b).is_none()) {
            if al_truthy(&(fix_only)) {
                {
                    let fx1 = xa_air_opt_l_sbpos_xfer_fix_only(insts, 0, insts.len(), nth(4, st_in));
                    cons(
                        if al_eq(fx1, nth(4, st_in)) {
                            st_in
                        } else {
                            vec![None, nth(1, st_in), nth(2, st_in), nth(3, st_in), fx1]
                        },
                        HashMap::new()
                    )
                }
            } else {
                xa_air_opt_l_sbpos_xfer_insts(insts, 0, insts.len(), nth(0, st_in), nth(1, st_in), nth(2, st_in), nth(3, st_in), nth(4, st_in), HashMap::new(), HashMap::new(), nth(1, info))
            }
        } else {
            out_m.get(b)
        };
        xa_air_opt_l_sbpos_fix_u(iter, max_iter, full_rpo, tail(rpo), blocks, preds, blkidx, info, init_bot, (if al_truthy(&(bchg)) { map_put(in_m, b, st_in) } else { in_m }), (if al_truthy(&(bchg)) { map_put(out_m, b, out_pair) } else { out_m }), (if al_truthy(&(chg)) { chg } else { bchg }))
    }
}

/// Bounded optimistic fixpoint solver (up to `max-iter` RPO sweeps); returns `(cons in-m out-m)` or nil.
pub fn xa_air_opt_l_sbpos_fixpoint(iter: Val, max_iter: Val, rpo: Val, blocks: Val, preds: Val, blkidx: Val, info: Val, init_bot: Val, in_m: Val, out_m: Val) -> Val {
    if (iter >= max_iter) {
        None
    } else {
        xa_air_opt_l_sbpos_fix_u(iter, max_iter, rpo, rpo, blocks, preds, blkidx, info, init_bot, if (in_m.len() == 0) {
            HashMap::new()
        } else {
            xa_air_copy_to_umap(map_keys(in_m), in_m, HashMap::new())
        }, out_m, None)
    }
}

/// True when `(signed-i64 v) > 0` is guaranteed by `pos-m`, `pos-v`, or `nz-v` + `fix-v`.
pub fn xa_air_opt_l_sbpos_pos_proven_p(v: Val, pos_m: Val, pos_v: Val, nz_v: Val, fix_v: Val, vb_m: Val) -> Val {
    if pos_m.contains_key(v) {
        true
    } else {
        let p = vb_m.get(v);
        if p.is_none() {
            None
        } else {
            (pos_v.contains_key(p) || (nz_v.contains_key(p) && fix_v.contains_key(p)))
        }
    }
}

/// Rewrites one block's instructions using the converged entry state, folding proven `sandbox == 2` and `v > 0` tests.
pub fn xa_air_opt_l_sbpos_rw_insts(insts: Val, i: Val, n: Val, sb: Val, pos_m: Val, pos_v: Val, nz_v: Val, fix_v: Val, sb_loads: Val, info: Val, folded_b1: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![(if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }), folded_b1, chg]
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let dsts = xa_air_inst_dsts(ins);
        let d0 = (if (pairp(dsts) && tail(dsts).is_none()) { xa_air_v_dst_name(head(dsts)) } else { None });
        let args = xa_air_inst_args(ins);
        let attrs = xa_air_inst_attrs(ins);
        let zero_m = nth(1, info);
        let vb_m = nth(2, info);
        let fix_v_2 = if ((!d0.is_none()) && al_truthy(&(xa_air_opt_l_sbpos_def_adds_fix_p(op, ins, fix_v)))) {
            map_put(fix_v, d0, true)
        } else {
            fix_v
        };
        if ((!d0.is_none()) &&
            al_truthy(&(sb)) &&
            (op == "l.eq") &&
            al_truthy(&({
                let sbm = xa_air_opt_l_sbpos_var_imm(args, 2);
                ((!sbm.is_none()) && sb_loads.contains_key(sbm))
            }))) {
            let acc0 = (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) });
            let nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, None);
            xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, sb_loads, info, map_put(folded_b1, d0, sym("false")), cons(nins, acc0), true)
        } else if ((!d0.is_none()) &&
            al_truthy(&({
                let gv = xa_air_opt_l_sbpos_gt0_var(op, args);
                if (!gv.is_none()) {
                    xa_air_opt_l_sbpos_pos_proven_p(gv, pos_m, pos_v, nz_v, fix_v_2, vb_m)
                } else {
                    None
                }
            }))) {
            let acc0 = (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) });
            let nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, true);
            xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, sb_loads, info, map_put(folded_b1, d0, sym("true")), cons(nins, acc0), true)
        } else if ((!d0.is_none()) &&
            al_truthy(&({
                let fix_m = nth(3, info);
                let fv = fix_m.get(d0);
                ((!fv.is_none()) && fix_v_2.contains_key(fv))
            }))) {
            let acc0 = (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) });
            let nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, true);
            xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, sb_loads, info, map_put(folded_b1, d0, sym("true")), cons(nins, acc0), true)
        } else if ((!d0.is_none()) &&
            al_truthy(&({
                let nfix_m = nth(4, info);
                let nfv = nfix_m.get(d0);
                ((!nfv.is_none()) && fix_v_2.contains_key(nfv))
            }))) {
            let acc0 = (if al_truthy(&(chg)) { acc } else { xa_air_opt_gvn_prefix(insts, 0, i, None) });
            let nins = xa_air_opt_l_b1_fold_inst(dsts, xa_air_inst_src(ins), attrs, None);
            xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, sb_loads, info, map_put(folded_b1, d0, sym("false")), cons(nins, acc0), true)
        } else if ((!d0.is_none()) &&
            (op == "call.rt") &&
            pairp(args) &&
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
            let rtn = xa_air_v_op_arg1(head(args)).to_string();
            let nz1 = xa_air_opt_l_sbpos_rt_nz_args(rtn, args, zero_m, nz_v);
            let sb1 = (if al_truthy(&(xa_air_opt_l_sbpos_rt_gated_p(rtn))) { true } else { (if al_truthy(&(xa_air_opt_l_sbpos_rt_pure_p(rtn))) { sb } else { None }) });
            let sl1 = (if al_truthy(&(xa_air_opt_l_sbpos_rt_pure_p(rtn))) { sb_loads } else { HashMap::new() });
            xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, sb1, pos_m, pos_v, nz1, fix_v_2, sl1, info, folded_b1, (if al_truthy(&(chg)) { cons(ins, acc) } else { acc }), chg)
        } else if ((!d0.is_none()) && al_truthy(&(xa_air_opt_l_sbpos_tc_sb_p(op, args, attrs)))) {
            xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, map_put(sb_loads, d0, true), info, folded_b1, (if al_truthy(&(chg)) { cons(ins, acc) } else { acc }), chg)
        } else if al_truthy(&(xa_air_opt_l_sbpos_safe_op_p(op))) {
            xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, sb, pos_m, pos_v, nz_v, fix_v_2, sb_loads, info, folded_b1, (if al_truthy(&(chg)) { cons(ins, acc) } else { acc }), chg)
        } else {
            xa_air_opt_l_sbpos_rw_insts(insts, al_wrap((i + 1)), n, None, pos_m, pos_v, nz_v, fix_v_2, HashMap::new(), info, folded_b1, (if al_truthy(&(chg)) { cons(ins, acc) } else { acc }), chg)
        }
    }
}

/// Rewrites all reachable blocks in RPO order using the converged dataflow states and folds `br` on folded b1s.
pub fn xa_air_opt_l_sbpos_rw_rpo(rpo: Val, blocks: Val, in_m: Val, info: Val, folded_b1: Val, blks_m: Val) -> Val {
    if rpo.is_none() {
        blks_m
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let st = in_m.get(b);
        let insts = xa_air_blk_insts(blk);
        let rr = xa_air_opt_l_sbpos_rw_insts(insts, 0, insts.len(), nth(0, st), nth(1, st), nth(2, st), nth(3, st), nth(4, st), HashMap::new(), info, folded_b1, None, None);
        let ninsts = nth(0, rr);
        let fb1 = nth(1, rr);
        let ichg = nth(2, rr);
        let term = xa_air_blk_term(blk);
        let nterm = (if (fb1.len() == 0) { term } else { xa_air_opt_cfold_term(term, fb1) });
        let tchg = (!(al_eq(nterm, term)));
        let bm1 = if (al_truthy(&(ichg)) || al_truthy(&(tchg))) {
            map_put(blks_m, b, xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                ninsts,
                nterm,
                xa_air_blk_attrs(blk)
            ))
        } else {
            blks_m
        };
        xa_air_opt_l_sbpos_rw_rpo(tail(rpo), blocks, in_m, info, fb1, bm1)
    }
}

/// Builds a block-name -> block-index map across `blocks[i..n)`.
pub fn xa_air_opt_l_build_blkidx(blocks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_opt_l_build_blkidx(blocks, al_wrap((i + 1)), n, map_put(acc, xa_air_blk_name(al_vec_ref(blocks, i)), i))
    }
}

/// Copies `blocks[0..nb)` into a list with `extra` appended.
pub fn xa_air_opt_l_append_blks(blocks: Val, i: Val, nb: Val, extra: Val, acc: Val) -> Val {
    if (i >= nb) {
        xa_air_list_to_vec(xa_append_fast(reverse(acc), extra))
    } else {
        xa_air_opt_l_append_blks(blocks, al_wrap((i + 1)), nb, extra, cons(al_vec_ref(blocks, i), acc))
    }
}

/// True when operand list `ops` references SSA name `v1` or `v2` (strictly tail-recursive worklist).
pub fn xa_air_opt_l_sbpos_ops_use2_p(ops: Val, v1: Val, v2: Val) -> Val {
    if ops.is_none() {
        None
    } else {
        let o = head(ops);
        let tg = xa_air_v_op_tag(o);
        if (al_eq(tg, sym("var")) &&
            al_truthy(&({
                let nm = xa_air_v_op_arg1(o);
                ((nm == v1) || (nm == v2))
            }))) {
            true
        } else if al_eq(tg, sym("blk-ref")) {
            xa_air_opt_l_sbpos_ops_use2_p(xa_append_fast(xa_air_v_op_arg2(o), tail(ops)), v1, v2)
        } else if al_eq(tg, sym("sw-arm")) {
            xa_air_opt_l_sbpos_ops_use2_p(cons(xa_air_v_op_arg2(o), tail(ops)), v1, v2)
        } else {
            xa_air_opt_l_sbpos_ops_use2_p(tail(ops), v1, v2)
        }
    }
}

/// True when any instruction in `insts[i..n)` references SSA name `v1` or `v2`.
// local
fn xa_air_opt_l_sbpos_insts_use2_p(insts: Val, i: Val, n: Val, v1: Val, v2: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_air_opt_l_sbpos_ops_use2_p(xa_air_inst_args(al_vec_ref(insts, i)), v1, v2))) {
        true
    } else {
        xa_air_opt_l_sbpos_insts_use2_p(insts, al_wrap((i + 1)), n, v1, v2)
    }
}

/// True when any name in `(name ...)` entry list `es` starts with `pfx` or equals `v1` or `v2` (allocation-free prefix
/// test: this scan runs over every SSA definition once per sandbox-peeling candidate header).
// local
fn xa_air_opt_l_sbpos_entries_hit_p(es: Val, pfx: Val, pn: Val, v1: Val, v2: Val) -> Val {
    if es.is_none() {
        None
    } else {
        let nm = head(head(es));
        if ((nm == v1) ||
            (nm == v2) ||
            (stringp(nm) && (nm.len() >= pn) && al_truthy(&(string_eq_at(nm, 0, pfx))))) {
            true
        } else {
            xa_air_opt_l_sbpos_entries_hit_p(tail(es), pfx, pn, v1, v2)
        }
    }
}

/// True when any instruction in `insts[i..n)` defines a name hitting `pfx`/`v1`/`v2`.
// local
fn xa_air_opt_l_sbpos_insts_def_hit_p(insts: Val, i: Val, n: Val, pfx: Val, pn: Val, v1: Val, v2: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_air_opt_l_sbpos_entries_hit_p(xa_air_inst_dsts(al_vec_ref(insts, i)), pfx, pn, v1, v2))) {
        true
    } else {
        xa_air_opt_l_sbpos_insts_def_hit_p(insts, al_wrap((i + 1)), n, pfx, pn, v1, v2)
    }
}

/// True when any block in `blocks[i..nb)` defines an SSA param/dst colliding with `pfx`/`v1`/`v2`.
pub fn xa_air_opt_l_sbpos_ssa_clash_p(blocks: Val, i: Val, nb: Val, pfx: Val, pn: Val, v1: Val, v2: Val) -> Val {
    if (i >= nb) {
        None
    } else {
        let blk = al_vec_ref(blocks, i);
        let insts = xa_air_blk_insts(blk);
        if (al_truthy(&(xa_air_opt_l_sbpos_entries_hit_p(xa_air_blk_params(blk), pfx, pn, v1, v2))) ||
            al_truthy(&(xa_air_opt_l_sbpos_insts_def_hit_p(insts, 0, insts.len(), pfx, pn, v1, v2)))) {
            true
        } else {
            xa_air_opt_l_sbpos_ssa_clash_p(blocks, al_wrap((i + 1)), nb, pfx, pn, v1, v2)
        }
    }
}

/// True when any block other than `skip-b` references `v1` or `v2`.
pub fn xa_air_opt_l_sbpos_used_other_p(blocks: Val, i: Val, nb: Val, skip_b: Val, v1: Val, v2: Val) -> Val {
    if (i >= nb) {
        None
    } else if (i == skip_b) {
        xa_air_opt_l_sbpos_used_other_p(blocks, al_wrap((i + 1)), nb, skip_b, v1, v2)
    } else {
        let blk = al_vec_ref(blocks, i);
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        if (al_truthy(&(xa_air_opt_l_sbpos_insts_use2_p(insts, 0, insts.len(), v1, v2))) ||
            ((!term.is_none()) &&
                al_truthy(&(xa_air_opt_l_sbpos_ops_use2_p(xa_air_term_args(term), v1, v2))))) {
            true
        } else {
            xa_air_opt_l_sbpos_used_other_p(blocks, al_wrap((i + 1)), nb, skip_b, v1, v2)
        }
    }
}

/// Scans `insts[i..n)` skipping pure ops (`xa-air-opt-l-sbpos-safe-op-p`) for a leading sandbox-gated `call.rt`.
// local
fn xa_air_opt_l_sbpos_lead_gated_call_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        if (((op == "call.rt") || (op == "tailcall.rt")) &&
            pairp(args) &&
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) {
            xa_air_opt_l_sbpos_rt_gated_p(xa_air_v_op_arg1(head(args)).to_string())
        } else if al_truthy(&(xa_air_opt_l_sbpos_safe_op_p(op))) {
            xa_air_opt_l_sbpos_lead_gated_call_p(insts, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// True when block `lt-idx` unconditionally raises a Tier-1 sandbox capability trap when `sandbox == 2`.
pub fn xa_air_opt_l_sbpos_is_sbtrap_blk_p(blocks: Val, lt_idx: Val) -> Val {
    if lt_idx.is_none() {
        None
    } else {
        let blk = al_vec_ref(blocks, lt_idx);
        let insts = xa_air_blk_insts(blk);
        let n = insts.len();
        let term = xa_air_blk_term(blk);
        if ((n == 0) &&
            (!term.is_none()) &&
            (xa_air_term_op(term).to_string() == "trap") &&
            pairp(xa_air_term_args(term)) &&
            al_eq(xa_air_v_op_tag(head(xa_air_term_args(term))), sym("imm-sym")) &&
            (xa_air_v_op_arg1(head(xa_air_term_args(term))).to_string() == "cap")) {
            true
        } else if (n >= 1) {
            xa_air_opt_l_sbpos_lead_gated_call_p(insts, 0, n)
        } else {
            None
        }
    }
}

/// Inspects all incoming edges from `ps` into `dst-b`: returns `(cons has-t has-nil)` if every edge is `jump`/`br`
/// with computed exit state, else `nil`.
pub fn xa_air_opt_l_sbpos_pred_sb_mix(ps: Val, dst_b: Val, blocks: Val, out_m: Val, blkidx: Val, info: Val, has_t: Val, has_nil: Val) -> Val {
    if ps.is_none() {
        if (al_truthy(&(has_t)) && al_truthy(&(has_nil))) {
            cons(has_t, has_nil)
        } else {
            None
        }
    } else {
        let p = head(ps);
        let op = out_m.get(p);
        let term = xa_air_blk_term(al_vec_ref(blocks, p));
        let top = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
        let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
        if op.is_none() {
            None
        } else if ((top == "jump") &&
            pairp(targs) &&
            al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")) &&
            (blkidx.get(xa_air_v_op_arg1(head(targs))) == dst_b)) {
            let sb = nth(0, head(op));
            xa_air_opt_l_sbpos_pred_sb_mix(tail(ps), dst_b, blocks, out_m, blkidx, info, (if al_truthy(&(has_t)) { has_t } else { sb }), (if al_truthy(&(has_nil)) { has_nil } else { (!al_truthy(&(sb))) }))
        } else if ((top == "br") && pairp(targs) && pairp(tail(targs)) && pairp(tail(tail(targs)))) {
            let c_op = nth(0, targs);
            let bt = if al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) {
                blkidx.get(xa_air_v_op_arg1(nth(1, targs)))
            } else {
                None
            };
            let bf = if al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref")) {
                blkidx.get(xa_air_v_op_arg1(nth(2, targs)))
            } else {
                None
            };
            let ht = (bt == dst_b);
            let hf = (bf == dst_b);
            let sbt = if al_truthy(&(ht)) {
                nth(0, xa_air_opt_l_sbpos_br_arm_state(op, c_op, true, bt, bf, info))
            } else {
                None
            };
            let sbf = if al_truthy(&(hf)) {
                nth(0, xa_air_opt_l_sbpos_br_arm_state(op, c_op, None, bt, bf, info))
            } else {
                None
            };
            if (!(al_truthy(&(ht)) || al_truthy(&(hf)))) {
                None
            } else {
                xa_air_opt_l_sbpos_pred_sb_mix(tail(ps), dst_b, blocks, out_m, blkidx, info, if al_truthy(&(has_t)) {
                    has_t
                } else {
                    al_or(
                        (if al_truthy(&(ht)) { sbt } else { None }),
                        || (if al_truthy(&(hf)) { sbf } else { None })
                    )
                }, if al_truthy(&(has_nil)) {
                    has_nil
                } else {
                    al_or(
                        (if al_truthy(&(ht)) { (!al_truthy(&(sbt))) } else { None }),
                        || (if al_truthy(&(hf)) { (!al_truthy(&(sbf))) } else { None })
                    )
                })
            }
        } else {
            None
        }
    }
}

/// Builds fresh pre-check block params and forwarding var args mirroring `bparams`.
pub fn xa_air_opt_l_sbpos_mk_pre_params(bparams: Val, pfx: Val, k: Val, pacc: Val, aacc: Val) -> Val {
    if bparams.is_none() {
        cons(reverse(pacc), reverse(aacc))
    } else {
        let p = head(bparams);
        let qnm = concat(pfx, k.to_string());
        let pt = xa_air_v_param_type(p);
        let pf = xa_air_v_param_facts(p);
        let qp = (if pf.is_none() { vec![qnm, pt] } else { vec![qnm, pt, pf] });
        xa_air_opt_l_sbpos_mk_pre_params(tail(bparams), pfx, al_wrap((k + 1)), cons(qp, pacc), cons(vec![sym("var"), qnm], aacc))
    }
}

/// Redirects `sb == nil` edges targeting `dst-b` inside predecessor `p` to `pre-name`.
pub fn xa_air_opt_l_sbpos_redir_preds(ps: Val, dst_b: Val, pre_name: Val, blocks: Val, out_m: Val, blkidx: Val, info: Val, blks_m: Val) -> Val {
    if ps.is_none() {
        blks_m
    } else {
        let p = head(ps);
        let blk = {
            let m = blks_m.get(p);
            if m.is_none() {
                al_vec_ref(blocks, p)
            } else {
                m
            }
        };
        let op = out_m.get(p);
        let term = xa_air_blk_term(blk);
        let top = xa_air_term_op(term).to_string();
        let targs = xa_air_term_args(term);
        let nterm = (if (top == "jump") { if (al_truthy(&(nth(0, head(op)))) ||
                (!(pairp(targs) &&
                    al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref")) &&
                    (blkidx.get(xa_air_v_op_arg1(head(targs))) == dst_b)))) {
            term
        } else {
            xa_air_mk_term(
                "jump",
                vec![vec![sym("blk-ref"), pre_name, xa_air_v_op_arg2(head(targs))]],
                xa_air_term_src(term),
                xa_air_term_attrs(term)
            )
        } } else { (if (top == "br") { {
            let c_op = nth(0, targs);
            let bt_op = nth(1, targs);
            let bf_op = nth(2, targs);
            let bt = blkidx.get(xa_air_v_op_arg1(bt_op));
            let bf = blkidx.get(xa_air_v_op_arg1(bf_op));
            let rt = (
                (bt == dst_b) &&
                (!(al_truthy(&(nth(0, xa_air_opt_l_sbpos_br_arm_state(op, c_op, true, bt, bf, info))))))
            );
            let rf = (
                (bf == dst_b) &&
                (!(al_truthy(&(nth(0, xa_air_opt_l_sbpos_br_arm_state(op, c_op, None, bt, bf, info))))))
            );
            if (al_truthy(&(rt)) || al_truthy(&(rf))) {
                xa_air_mk_term(
                    "br",
                    vec![
                        c_op,
                        (if al_truthy(&(rt)) { vec![sym("blk-ref"), pre_name, xa_air_v_op_arg2(bt_op)] } else { bt_op }),
                        (if al_truthy(&(rf)) { vec![sym("blk-ref"), pre_name, xa_air_v_op_arg2(bf_op)] } else { bf_op })
                    ],
                    xa_air_term_src(term),
                    xa_air_term_attrs(term)
                )
            } else {
                term
            }
        } } else { term }) });
        xa_air_opt_l_sbpos_redir_preds(tail(ps), dst_b, pre_name, blocks, out_m, blkidx, info, if al_eq(nterm, term) {
            blks_m
        } else {
            map_put(blks_m, p, xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                xa_air_blk_insts(blk),
                nterm,
                xa_air_blk_attrs(blk)
            ))
        })
    }
}

/// Finds the first loop-header sandbox-check block with mixed `sb == nil` (entry) and `sb == t` (back-edge)
/// predecessors and peels a pre-check block on entry edges so back-edges skip `tc.load sandbox` (W12C).
// local
fn xa_air_opt_l_sbpos_try_split_loop(rpo: Val, blocks: Val, preds: Val, in_m: Val, out_m: Val, blkidx: Val, info: Val, nb: Val) -> Val {
    if rpo.is_none() {
        None
    } else {
        let b = head(rpo);
        let st = in_m.get(b);
        let ps = preds.get(b);
        if ((b == 0) ||
            st.is_none() ||
            al_truthy(&(nth(0, st))) ||
            al_eq(ps, sym("handler")) ||
            (!pairp(ps)) ||
            (!pairp(tail(ps)))) {
            xa_air_opt_l_sbpos_try_split_loop(tail(rpo), blocks, preds, in_m, out_m, blkidx, info, nb)
        } else {
            let blk = al_vec_ref(blocks, b);
            let bn = xa_air_blk_name(blk);
            let insts = xa_air_blk_insts(blk);
            let term = xa_air_blk_term(blk);
            let pre_name = concat("__sbpre_", nb.to_string());
            let trp_name = concat("__sbtrp_", nb.to_string());
            let ppfx = concat("__sbp_", nb.to_string(), "_");
            let v_sb2 = concat("__sbv_", nb.to_string());
            let v_eq2 = concat("__sbe_", nb.to_string());
            if ((!(insts.len() == 2)) ||
                term.is_none() ||
                (!(xa_air_term_op(term).to_string() == "br")) ||
                blkidx.contains_key(pre_name) ||
                blkidx.contains_key(trp_name)) {
                xa_air_opt_l_sbpos_try_split_loop(tail(rpo), blocks, preds, in_m, out_m, blkidx, info, nb)
            } else {
                let i0 = insts[0];
                let i1 = insts[1];
                let d0s = xa_air_inst_dsts(i0);
                let d1s = xa_air_inst_dsts(i1);
                let vsb = (if (pairp(d0s) && tail(d0s).is_none()) { xa_air_v_dst_name(head(d0s)) } else { None });
                let veq = (if (pairp(d1s) && tail(d1s).is_none()) { xa_air_v_dst_name(head(d1s)) } else { None });
                let targs = xa_air_term_args(term);
                let c_op = nth(0, targs);
                let bt_op = nth(1, targs);
                let bf_op = nth(2, targs);
                if ((!vsb.is_none()) &&
                    (!veq.is_none()) &&
                    al_truthy(&(xa_air_opt_l_sbpos_tc_sb_p(xa_air_inst_op(i0).to_string(), xa_air_inst_args(i0), xa_air_inst_attrs(i0)))) &&
                    (xa_air_inst_op(i1).to_string() == "l.eq") &&
                    (xa_air_opt_l_sbpos_var_imm(xa_air_inst_args(i1), 2) == vsb) &&
                    al_eq(xa_air_v_op_tag(c_op), sym("var")) &&
                    (xa_air_v_op_arg1(c_op) == veq) &&
                    al_eq(xa_air_v_op_tag(bt_op), sym("blk-ref")) &&
                    al_eq(xa_air_v_op_tag(bf_op), sym("blk-ref")) &&
                    (!(xa_air_v_op_arg1(bt_op) == bn)) &&
                    (!(xa_air_v_op_arg1(bf_op) == bn)) &&
                    (!(xa_air_v_op_arg1(bt_op) == xa_air_v_op_arg1(bf_op))) &&
                    al_truthy(&(xa_air_opt_l_sbpos_is_sbtrap_blk_p(blocks, blkidx.get(xa_air_v_op_arg1(bt_op))))) &&
                    (!(al_truthy(&(xa_air_opt_l_sbpos_ops_use2_p(xa_air_v_op_arg2(bt_op), vsb, veq))))) &&
                    (!(al_truthy(&(xa_air_opt_l_sbpos_ops_use2_p(xa_air_v_op_arg2(bf_op), vsb, veq))))) &&
                    (!(al_truthy(&(xa_air_opt_l_sbpos_used_other_p(blocks, 0, nb, b, vsb, veq))))) &&
                    (!(xa_air_opt_l_sbpos_pred_sb_mix(ps, b, blocks, out_m, blkidx, info, None, None)).is_none()) &&
                    (!(al_truthy(&(xa_air_opt_l_sbpos_ssa_clash_p(blocks, 0, nb, ppfx, ppfx.len(), v_sb2, v_eq2)))))) {
                    let pp = xa_air_opt_l_sbpos_mk_pre_params(xa_air_blk_params(blk), ppfx, 0, None, None);
                    let pi0 = xa_air_mk_inst(
                        vec![vec![v_sb2, "i64"]],
                        "l.tc.load",
                        vec![vec![sym("imm-type"), "i64"], vec![sym("imm-sym"), "sandbox"]],
                        None,
                        None,
                        None
                    );
                    let pi1 = xa_air_mk_inst(
                        vec![vec![v_eq2, "b1"]],
                        "l.eq",
                        vec![vec![sym("var"), v_sb2], vec![sym("imm-i"), 2]],
                        None,
                        None,
                        None
                    );
                    let pterm = xa_air_mk_term(
                        "br",
                        vec![
                            vec![sym("var"), v_eq2],
                            vec![sym("blk-ref"), trp_name, None],
                            vec![sym("blk-ref"), bn, tail(pp)]
                        ],
                        None,
                        None
                    );
                    let b_pre = xa_air_mk_blk(nb, pre_name, head(pp), xa_air_list_to_vec(vec![pi0, pi1]), pterm, None);
                    let b_trp = xa_air_mk_blk(
                        al_wrap((nb + 1)),
                        trp_name,
                        None,
                        xa_air_list_to_vec(None),
                        xa_air_mk_term("trap", vec![vec![sym("imm-sym"), "cap"]], None, None),
                        vec!["cold"]
                    );
                    let b_new = xa_air_mk_blk(
                        xa_air_blk_id(blk),
                        bn,
                        xa_air_blk_params(blk),
                        xa_air_list_to_vec(None),
                        xa_air_mk_term("jump", vec![bf_op], xa_air_term_src(term), xa_air_term_attrs(term)),
                        xa_air_blk_attrs(blk)
                    );
                    let bm0 = xa_air_opt_l_sbpos_redir_preds(ps, b, pre_name, blocks, out_m, blkidx, info, map_put(HashMap::new(), b, b_new));
                    let merged = xa_air_opt_h_merge_blks(blocks, 0, nb, bm0, None);
                    xa_air_opt_l_append_blks(merged, 0, nb, vec![b_pre, b_trp], None)
                } else {
                    xa_air_opt_l_sbpos_try_split_loop(tail(rpo), blocks, preds, in_m, out_m, blkidx, info, nb)
                }
            }
        }
    }
}

/// Forward dataflow pass folding dominated `sandbox == 2` and `wp > 0` guards to compile-time b1 constants,
/// plus W12C loop-header sandbox pre-check peeling when entry has `sb=nil` and back-edges prove `sb=t`.
pub fn xa_air_opt_l_sb_pos_core(blocks: Val, blkidx: Val, rr_opt: Val, has_hnd: Val, has_hcase: Val) -> Val {
    let nb = blocks.len();
    if ((nb <= 1) || al_truthy(&(has_hcase))) {
        cons(blocks, None)
    } else {
        let rr = (if rr_opt.is_none() { xa_air_opt_blks_rpo_opt(blocks, blkidx, has_hnd) } else { rr_opt });
        let rpo = head(rr);
        let info = xa_air_opt_l_sbpos_prescan_rpo(rpo, blocks, None, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
        if (!(al_truthy(&(nth(0, info))))) {
            cons(blocks, None)
        } else {
            let preds = xa_air_opt_gvn_preds_opt(
                rpo,
                blocks,
                blkidx,
                HashMap::new(),
                (if al_truthy(&(has_hnd)) { has_hnd } else { has_hcase })
            );
            if preds.is_none() {
                cons(blocks, None)
            } else {
                let init_fix_v = xa_air_opt_l_sbpos_init_fix_v_params(xa_air_blk_params(blocks[0]), HashMap::new());
                let init_bot = xa_air_opt_l_sbpos_bot_init(init_fix_v);
                let fxp = xa_air_opt_l_sbpos_fixpoint(0, 12, rpo, blocks, preds, blkidx, info, init_bot, HashMap::new(), HashMap::new());
                if fxp.is_none() {
                    cons(blocks, None)
                } else {
                    let in_m = head(fxp);
                    let out_m = tail(fxp);
                    let blks_m = xa_air_opt_l_sbpos_rw_rpo(rpo, blocks, in_m, info, HashMap::new(), HashMap::new());
                    if (blks_m.len() > 0) {
                        cons(xa_air_opt_h_merge_blks(blocks, 0, nb, blks_m, None), true)
                    } else if (!(al_truthy(&(nth(6, info))))) {
                        cons(blocks, None)
                    } else {
                        let cands = xa_air_opt_l_sbpos_split_cands(rpo, blocks, preds, in_m, out_m, blkidx, info, None);
                        let s1 = if cands.is_none() {
                            None
                        } else {
                            xa_air_opt_l_sbpos_try_split_loop(cands, blocks, preds, in_m, out_m, blkidx, info, nb)
                        };
                        let sblks = if (al_truthy(&(s1)) || cands.is_none()) {
                            s1
                        } else {
                            xa_air_opt_l_sbpos_try_split_hdr(cands, blocks, preds, in_m, out_m, blkidx, info, nb)
                        };
                        if sblks.is_none() {
                            cons(blocks, None)
                        } else {
                            cons(sblks, true)
                        }
                    }
                }
            }
        }
    }
}

