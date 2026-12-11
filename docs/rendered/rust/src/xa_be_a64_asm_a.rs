// [Alien pure view (rust) | 129 fns, 0 structs | 0 effectful]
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
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Peephole pass on lowered AArch64 IR list (tail-recursive, O(n)):
/// Prunes redundant mov-rr/add-i/sub-i/b->lbl, inverts branch-over-branch, folds cmp-i 0 + bcond -> cbz/cbnz,
/// folds add-i/sub-i + load offset, tracks copies/fp-slots (never xzr=31)/and-bm CSE across fallthrough labels.
/// Prunes redundant mov-rr/add-i/sub-i/b->lbl, forwards fp-slot store->load, cancels inverse mov-rr.
/// Identify algebraic no-op AArch64 IR instructions (`mov-rr r r`, `add-i/sub-i r r 0`) for pruning.
pub fn xa_be_a64_peep_nop_p(ins: Val) -> Val {
    if (!pairp(ins)) {
        None
    } else {
        let op = head(ins);
        if al_eq(op, sym("mov-rr")) {
            (nth(1, ins) == nth(2, ins))
        } else if (al_eq(op, sym("add-i")) || al_eq(op, sym("sub-i"))) {
            ((nth(1, ins) == nth(2, ins)) && (nth(3, ins) == 0))
        } else {
            None
        }
    }
}

/// Local 2-instruction peephole combiner: elides jump-to-next-label, forwards `[x29+off]` store->load
/// (excluding XZR=31), and drops redundant/inverse `mov-rr` pairs.
/// Tail-recursive linear pass running `peep-nop-p` and `peep-emit` over an AArch64 IR list.
pub fn xa_be_a64_peep_al_get(k: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if (head(head(al)) == k) {
        tail(head(al))
    } else {
        xa_be_a64_peep_al_get(k, tail(al))
    }
}

/// Read-only presence check for `r` in copy alist to avoid allocating when absent.
pub fn xa_be_a64_peep_al_has_copy_p(r: i64, al: XaBeA64RegPairList) -> bool {
    if al.is_none() {
        None
    } else if ((head(head(al)) == r) || (tail(head(al)) == r)) {
        true
    } else {
        xa_be_a64_peep_al_has_copy_p(r, tail(al))
    }
}

/// Remove all register-copy entries mentioning `r` as either destination or source (zero-alloc when absent).
pub fn xa_be_a64_peep_al_del_copy_loop(r: i64, al: XaBeA64RegPairList, acc: XaBeA64RegPairList) -> XaBeA64RegPairList {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        if ((head(p) == r) || (tail(p) == r)) {
            xa_be_a64_peep_al_del_copy_loop(r, tail(al), acc)
        } else {
            xa_be_a64_peep_al_del_copy_loop(r, tail(al), cons(p, acc))
        }
    }
}

/// Remove register-copy entries mentioning `r`, returning `al` unchanged without allocation when absent.
pub fn xa_be_a64_peep_al_del_copy(r: i64, al: XaBeA64RegPairList, acc: XaBeA64RegPairList) -> XaBeA64RegPairList {
    if (acc.is_none() && (!(al_truthy(&(xa_be_a64_peep_al_has_copy_p(r, al)))))) {
        al
    } else {
        xa_be_a64_peep_al_del_copy_loop(r, al, acc)
    }
}

/// Read-only presence check for `r` in CSE alist (including 2-reg `orr-r` entries) to avoid allocating when absent.
pub fn xa_be_a64_peep_al_has_and_p(r: i64, al: Val) -> bool {
    if al.is_none() {
        None
    } else if al_truthy(&({
        let p = head(al);
        (
            (head(p) == r) ||
            ((head(tail(p)) == r) || (al_eq(nth(1, tail(p)), sym("orr-r")) && (nth(2, tail(p)) == r)))
        )
    })) {
        true
    } else {
        xa_be_a64_peep_al_has_and_p(r, tail(al))
    }
}

/// Tail-recursive filter removing CSE entries mentioning `r` (including 2-reg `orr-r` entries).
pub fn xa_be_a64_peep_al_del_and_loop(r: i64, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        if ((head(p) == r) ||
            (head(tail(p)) == r) ||
            (al_eq(nth(1, tail(p)), sym("orr-r")) && (nth(2, tail(p)) == r))) {
            xa_be_a64_peep_al_del_and_loop(r, tail(al), acc)
        } else {
            xa_be_a64_peep_al_del_and_loop(r, tail(al), cons(p, acc))
        }
    }
}

/// Remove all bitmask-AND/CSE cache entries whose target or source register equals `r` (zero-alloc when absent).
pub fn xa_be_a64_peep_al_del_and(r: i64, al: Val, acc: Val) -> Val {
    if (acc.is_none() && (!(al_truthy(&(xa_be_a64_peep_al_has_and_p(r, al)))))) {
        al
    } else {
        xa_be_a64_peep_al_del_and_loop(r, al, acc)
    }
}

/// Read-only presence check for register `r` in slot cache alist.
pub fn xa_be_a64_peep_al_has_slot_reg_p(r: i64, al: XaBeA64RegPairList) -> bool {
    if al.is_none() {
        None
    } else if (tail(head(al)) == r) {
        true
    } else {
        xa_be_a64_peep_al_has_slot_reg_p(r, tail(al))
    }
}

/// Tail-recursive filter removing slot-cache entries holding register `r`.
pub fn xa_be_a64_peep_al_del_slot_reg_loop(r: i64, al: XaBeA64RegPairList, acc: XaBeA64RegPairList) -> XaBeA64RegPairList {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        if (tail(p) == r) {
            xa_be_a64_peep_al_del_slot_reg_loop(r, tail(al), acc)
        } else {
            xa_be_a64_peep_al_del_slot_reg_loop(r, tail(al), cons(p, acc))
        }
    }
}

/// Invalidate cached stack-slot entries holding register `r` (zero-alloc when absent).
pub fn xa_be_a64_peep_al_del_slot_reg(r: i64, al: XaBeA64RegPairList, acc: XaBeA64RegPairList) -> XaBeA64RegPairList {
    if (acc.is_none() && (!(al_truthy(&(xa_be_a64_peep_al_has_slot_reg_p(r, al)))))) {
        al
    } else {
        xa_be_a64_peep_al_del_slot_reg_loop(r, al, acc)
    }
}

/// Read-only presence check for offset `off` in slot cache alist.
pub fn xa_be_a64_peep_al_has_slot_off_p<V>(off: i64, al: XaBeA64Alist<i64, V>) -> bool {
    if al.is_none() {
        None
    } else if (head(head(al)) == off) {
        true
    } else {
        xa_be_a64_peep_al_has_slot_off_p(off, tail(al))
    }
}

/// Tail-recursive filter removing slot-cache entries for frame offset `off`.
pub fn xa_be_a64_peep_al_del_slot_off_loop<V>(off: i64, al: XaBeA64Alist<i64, V>, acc: XaBeA64Alist<i64, V>) -> XaBeA64Alist<i64, V> {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        if (head(p) == off) {
            xa_be_a64_peep_al_del_slot_off_loop(off, tail(al), acc)
        } else {
            xa_be_a64_peep_al_del_slot_off_loop(off, tail(al), cons(p, acc))
        }
    }
}

/// Invalidate cached stack-slot entries for frame offset `off` (zero-alloc when absent).
pub fn xa_be_a64_peep_al_del_slot_off<V>(off: i64, al: XaBeA64Alist<i64, V>, acc: XaBeA64Alist<i64, V>) -> XaBeA64Alist<i64, V> {
    if (acc.is_none() && (!(al_truthy(&(xa_be_a64_peep_al_has_slot_off_p(off, al)))))) {
        al
    } else {
        xa_be_a64_peep_al_del_slot_off_loop(off, al, acc)
    }
}

/// Invalidate cached stack-slot entries whose `[k, k+w)` byte range overlaps `[off, off+w)`.
pub fn xa_be_a64_peep_al_del_slot_overlap<V>(off: i64, w: i64, al: XaBeA64Alist<i64, V>, acc: XaBeA64Alist<i64, V>) -> XaBeA64Alist<i64, V> {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        let k = head(p);
        if ((al_wrap((k + w)) > off) && (k < al_wrap((off + w)))) {
            xa_be_a64_peep_al_del_slot_overlap(off, w, tail(al), acc)
        } else {
            xa_be_a64_peep_al_del_slot_overlap(off, w, tail(al), cons(p, acc))
        }
    }
}

/// Return true when `lbl` is a function-local numeric label or `.L*` string label.
pub fn xa_be_a64_peep_local_lbl_p(lbl: Val) -> Val {
    (
        numberp(lbl) ||
        (stringp(lbl) && ((lbl.len() >= 2) && ((al_at(lbl, 0) == 46) && (al_at(lbl, 1) == 76))))
    )
}

/// Collect the set of all labels referenced by branches, address loads, or jump-table entries in an AArch64 IR list.
pub fn xa_be_a64_peep_count_refs(xs: Val, ref_m: Val) -> Val {
    if xs.is_none() {
        ref_m
    } else {
        let ins = head(xs);
        let op = head(ins);
        let __xar_case_k = op;
        if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("u64-lbl") || __xar_case_k == sym("addr") {
            let l = nth(1, ins);
            xa_be_a64_peep_count_refs(tail(xs), (if ref_m.contains_key(l) { ref_m } else { map_put(ref_m, l, true) }))
        } else if __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") {
            let l = nth(2, ins);
            xa_be_a64_peep_count_refs(tail(xs), (if ref_m.contains_key(l) { ref_m } else { map_put(ref_m, l, true) }))
        } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("adr-str-x") {
            let l = nth(3, ins);
            xa_be_a64_peep_count_refs(tail(xs), (if ref_m.contains_key(l) { ref_m } else { map_put(ref_m, l, true) }))
        } else {
            xa_be_a64_peep_count_refs(tail(xs), ref_m)
        }
    }
}

/// Return the first non-label tail `(ins . after)` at or after the front of `xs`, or nil.
pub fn xa_be_a64_peep_first_nonlbl_tail(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_eq(head(head(xs)), sym("lbl")) {
        xa_be_a64_peep_first_nonlbl_tail(tail(xs))
    } else {
        xs
    }
}

/// Return the first non-label instruction at or after the front of `xs`, or nil.
pub fn xa_be_a64_peep_first_nonlbl(xs: Val) -> Val {
    let tl = xa_be_a64_peep_first_nonlbl_tail(xs);
    if tl.is_none() {
        None
    } else {
        head(tl)
    }
}

/// Map local labels whose first non-label instruction is `(b M)` to `M` in `jmp-m`, and local labels starting with
/// `cbz`/`cbnz`/`tbz`/`tbnz` to `(op r bit-or-nil tgt fall-lbl)` in `cond-m`, while tracking fallthrough `(b L)` in one pass.
pub fn xa_be_a64_peep_build_jmp_map_ex(xs: Val, jmp_m: Val, cond_m: Val, has_ft: Val) -> Val {
    if xs.is_none() {
        vec![jmp_m, cond_m, has_ft]
    } else {
        let ins = head(xs);
        let r1 = tail(xs);
        let op = head(ins);
        if (al_eq(op, sym("lbl")) && al_truthy(&(xa_be_a64_peep_local_lbl_p(nth(1, ins))))) {
            let l = nth(1, ins);
            let tl = xa_be_a64_peep_first_nonlbl_tail(r1);
            let nxt = (if tl.is_none() { None } else { head(tl) });
            let nop = (if nxt.is_none() { None } else { head(nxt) });
            if (pairp(r1) &&
                al_eq(head(head(r1)), sym("lbl")) &&
                al_truthy(&(xa_be_a64_peep_local_lbl_p(nth(1, head(r1))))) &&
                (!(nth(1, head(r1)) == l))) {
                xa_be_a64_peep_build_jmp_map_ex(r1, map_put(jmp_m, l, nth(1, head(r1))), cond_m, has_ft)
            } else if (al_eq(nop, sym("b")) &&
                al_truthy(&(xa_be_a64_peep_local_lbl_p(nth(1, nxt)))) &&
                (!(nth(1, nxt) == l))) {
                xa_be_a64_peep_build_jmp_map_ex(r1, map_put(jmp_m, l, nth(1, nxt)), cond_m, has_ft)
            } else if (al_eq(nop, sym("cbz")) || al_eq(nop, sym("cbnz"))) {
                let aft = tail(tl);
                let fl = if (pairp(aft) &&
                        al_eq(head(head(aft)), sym("lbl")) &&
                        al_truthy(&(xa_be_a64_peep_local_lbl_p(nth(1, head(aft)))))) {
                    nth(1, head(aft))
                } else {
                    None
                };
                xa_be_a64_peep_build_jmp_map_ex(r1, jmp_m, map_put(cond_m, l, vec![nop, nth(1, nxt), None, nth(2, nxt), fl]), has_ft)
            } else if (al_eq(nop, sym("tbz")) || al_eq(nop, sym("tbnz"))) {
                let aft = tail(tl);
                let fl = if (pairp(aft) &&
                        al_eq(head(head(aft)), sym("lbl")) &&
                        al_truthy(&(xa_be_a64_peep_local_lbl_p(nth(1, head(aft)))))) {
                    nth(1, head(aft))
                } else {
                    None
                };
                xa_be_a64_peep_build_jmp_map_ex(r1, jmp_m, map_put(cond_m, l, vec![nop, nth(1, nxt), nth(2, nxt), nth(3, nxt), fl]), has_ft)
            } else {
                xa_be_a64_peep_build_jmp_map_ex(r1, jmp_m, cond_m, has_ft)
            }
        } else if ((!al_truthy(&(has_ft))) &&
            al_eq(op, sym("b")) &&
            al_truthy(&(xa_be_a64_peep_leading_lbl_p(r1, nth(1, ins))))) {
            xa_be_a64_peep_build_jmp_map_ex(r1, jmp_m, cond_m, true)
        } else {
            xa_be_a64_peep_build_jmp_map_ex(r1, jmp_m, cond_m, has_ft)
        }
    }
}

/// Compatibility wrapper building `(jmp-m . has-ft)` for unconditional local jump threading.
pub fn xa_be_a64_peep_build_jmp_map(xs: Val, jmp_m: Val, has_ft: Val) -> Val {
    let r = xa_be_a64_peep_build_jmp_map_ex(xs, jmp_m, HashMap::new(), has_ft);
    cons(nth(0, r), nth(2, r))
}

/// Follow a local jump-threading chain up to `fuel` hops, stopping on cycles or non-threaded targets.
pub fn xa_be_a64_peep_resolve_jmp(lbl: Val, jmp_m: Val, fuel: Val) -> Val {
    if (fuel <= 0) {
        lbl
    } else {
        let nxt = jmp_m.get(lbl);
        if (nxt.is_none() || (nxt == lbl)) {
            lbl
        } else {
            xa_be_a64_peep_resolve_jmp(nxt, jmp_m, al_wrap((fuel - 1)))
        }
    }
}

/// Thread a `cbz`/`cbnz`/`tbz`/`tbnz` target past a known-condition branch at `l` using `cond-m` and `jmp-m`.
// local
fn xa_be_a64_peep_thread_cond_tgt(op: Val, r: Val, bit: Val, l: Val, jmp_m: Val, cond_m: Val, fuel: Val) -> Val {
    if ((fuel <= 0) || cond_m.is_none() || (!cond_m.contains_key(l))) {
        l
    } else {
        let ci = cond_m.get(l);
        let cop = nth(0, ci);
        let cr = nth(1, ci);
        let cbit = nth(2, ci);
        let ctgt = nth(3, ci);
        let cfl = nth(4, ci);
        if ((!(cr == r)) || (!(cbit == bit))) {
            l
        } else if (al_eq(op, cop) && al_truthy(&(xa_be_a64_peep_local_lbl_p(ctgt))) && (!(ctgt == l))) {
            let nl = if ((!jmp_m.is_none()) && jmp_m.contains_key(ctgt)) {
                xa_be_a64_peep_resolve_jmp(ctgt, jmp_m, 8)
            } else {
                ctgt
            };
            if (nl == l) {
                l
            } else {
                xa_be_a64_peep_thread_cond_tgt(op, r, bit, nl, jmp_m, cond_m, al_wrap((fuel - 1)))
            }
        } else if ((!cfl.is_none()) &&
            (!(cfl == l)) &&
            ((al_eq(op, sym("cbz")) && al_eq(cop, sym("cbnz"))) ||
                (al_eq(op, sym("cbnz")) && al_eq(cop, sym("cbz"))) ||
                (al_eq(op, sym("tbz")) && al_eq(cop, sym("tbnz"))) ||
                (al_eq(op, sym("tbnz")) && al_eq(cop, sym("tbz"))))) {
            let nl = if ((!jmp_m.is_none()) && jmp_m.contains_key(cfl)) {
                xa_be_a64_peep_resolve_jmp(cfl, jmp_m, 8)
            } else {
                cfl
            };
            if (nl == l) {
                l
            } else {
                xa_be_a64_peep_thread_cond_tgt(op, r, bit, nl, jmp_m, cond_m, al_wrap((fuel - 1)))
            }
        } else {
            l
        }
    }
}

/// Rewrite local branch targets through `jmp-m` and `cond-m` and drop fallthrough `(b L)` right before `(lbl L)`.
pub fn xa_be_a64_peep_rewrite_jmps_ex(xs: Val, jmp_m: Val, cond_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let r1 = tail(xs);
        let op = head(ins);
        let __xar_case_k = op;
        if __xar_case_k == sym("b") {
            let l = nth(1, ins);
            let nl = if ((!jmp_m.is_none()) && jmp_m.contains_key(l)) {
                xa_be_a64_peep_resolve_jmp(l, jmp_m, 8)
            } else {
                l
            };
            if al_truthy(&(xa_be_a64_peep_leading_lbl_p(r1, nl))) {
                xa_be_a64_peep_rewrite_jmps_ex(r1, jmp_m, cond_m, acc)
            } else {
                xa_be_a64_peep_rewrite_jmps_ex(r1, jmp_m, cond_m, cons((if (nl == l) { ins } else { vec![sym("b"), nl] }), acc))
            }
        } else if __xar_case_k == sym("bcond") {
            let l = nth(2, ins);
            let nl = if ((!jmp_m.is_none()) && jmp_m.contains_key(l)) {
                xa_be_a64_peep_resolve_jmp(l, jmp_m, 8)
            } else {
                l
            };
            let nins = (if (nl == l) { ins } else { vec![sym("bcond"), nth(1, ins), nl] });
            xa_be_a64_peep_rewrite_jmps_ex(r1, jmp_m, cond_m, cons(nins, acc))
        } else if __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") {
            let r = nth(1, ins);
            let l = nth(2, ins);
            let l1 = if ((!jmp_m.is_none()) && jmp_m.contains_key(l)) {
                xa_be_a64_peep_resolve_jmp(l, jmp_m, 8)
            } else {
                l
            };
            let nl = xa_be_a64_peep_thread_cond_tgt(op, r, None, l1, jmp_m, cond_m, 4);
            let nins = (if (nl == l) { ins } else { vec![op, r, nl] });
            xa_be_a64_peep_rewrite_jmps_ex(r1, jmp_m, cond_m, cons(nins, acc))
        } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
            let r = nth(1, ins);
            let bit = nth(2, ins);
            let l = nth(3, ins);
            let l1 = if ((!jmp_m.is_none()) && jmp_m.contains_key(l)) {
                xa_be_a64_peep_resolve_jmp(l, jmp_m, 8)
            } else {
                l
            };
            let nl = xa_be_a64_peep_thread_cond_tgt(op, r, bit, l1, jmp_m, cond_m, 4);
            let nins = (if (nl == l) { ins } else { vec![op, r, bit, nl] });
            xa_be_a64_peep_rewrite_jmps_ex(r1, jmp_m, cond_m, cons(nins, acc))
        } else {
            xa_be_a64_peep_rewrite_jmps_ex(r1, jmp_m, cond_m, cons(ins, acc))
        }
    }
}

/// Rewrite local branch targets through `jmp-m` and drop fallthrough `(b L)` right before `(lbl L)`.
pub fn xa_be_a64_peep_rewrite_jmps(xs: Val, jmp_m: Val, acc: Val) -> Val {
    xa_be_a64_peep_rewrite_jmps_ex(xs, jmp_m, None, acc)
}

/// Thread local `L: b M` chains, known-condition `cbz`/`cbnz`/`tbz`/`tbnz` targets, and prune fallthrough `(b L)`.
pub fn xa_be_a64_peep_thread_jmps(ir_list: Val) -> Val {
    let r = xa_be_a64_peep_build_jmp_map_ex(ir_list, HashMap::new(), HashMap::new(), None);
    let jm = nth(0, r);
    let cm = nth(1, r);
    let has_jm = (jm.len() > 0);
    let has_cm = (cm.len() > 0);
    if (al_truthy(&(has_jm)) || al_truthy(&(has_cm)) || al_truthy(&(nth(2, r)))) {
        xa_be_a64_peep_rewrite_jmps_ex(ir_list, (if al_truthy(&(has_jm)) { jm } else { None }), (if al_truthy(&(has_cm)) { cm } else { None }), None)
    } else {
        ir_list
    }
}

/// Remove unreferenced local `(lbl L)` definitions so adjacent instructions across fallthrough boundaries fuse.
pub fn xa_be_a64_peep_strip_unref_lbls_loop(xs: Val, ref_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        if (al_eq(head(ins), sym("lbl")) &&
            al_truthy(&(xa_be_a64_peep_local_lbl_p(nth(1, ins)))) &&
            (!(ref_m.contains_key(nth(1, ins))))) {
            xa_be_a64_peep_strip_unref_lbls_loop(tail(xs), ref_m, acc)
        } else {
            xa_be_a64_peep_strip_unref_lbls_loop(tail(xs), ref_m, cons(ins, acc))
        }
    }
}

/// Check whether `xs` contains any unreferenced local `(lbl L)` entry.
pub fn xa_be_a64_peep_has_unref_lbl_p(xs: Val, ref_m: Val) -> Val {
    if xs.is_none() {
        None
    } else if (al_eq(head(head(xs)), sym("lbl")) &&
        al_truthy(&(xa_be_a64_peep_local_lbl_p(nth(1, head(xs))))) &&
        (!(ref_m.contains_key(nth(1, head(xs)))))) {
        true
    } else {
        xa_be_a64_peep_has_unref_lbl_p(tail(xs), ref_m)
    }
}

/// Strip unreferenced local labels from `xs` only when at least one exists (zero-alloc fast path).
pub fn xa_be_a64_peep_strip_unref_lbls(xs: Val, ref_m: Val) -> Val {
    if al_truthy(&(xa_be_a64_peep_has_unref_lbl_p(xs, ref_m))) {
        xa_be_a64_peep_strip_unref_lbls_loop(xs, ref_m, None)
    } else {
        xs
    }
}

/// Skip consecutive unreferenced local `(lbl ...)` entries at the front of `xs`.
pub fn xa_be_a64_peep_skip_unref_lbls(xs: Val, ref_m: Val) -> Val {
    if xs.is_none() {
        xs
    } else if (al_eq(head(head(xs)), sym("lbl")) &&
        al_truthy(&(xa_be_a64_peep_local_lbl_p(nth(1, head(xs))))) &&
        (!(ref_m.contains_key(nth(1, head(xs)))))) {
        xa_be_a64_peep_skip_unref_lbls(tail(xs), ref_m)
    } else {
        xs
    }
}

/// Identify instructions that unconditionally overwrite NZCV flags or transfer across a flag-clobbering ABI boundary.
pub fn xa_be_a64_peep_flag_sink_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmp-i12") || __xar_case_k == sym("cmn-i12") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("cmp-sp") || __xar_case_k == sym("cmp-r-asr63") || __xar_case_k == sym("cmp-r-lsl") || __xar_case_k == sym("cmp-r-lsr") || __xar_case_k == sym("cmp-r-asr") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("tst-bm0") || __xar_case_k == sym("tst-r") || __xar_case_k == sym("tst-r-lsl") || __xar_case_k == sym("tst-r-lsr") || __xar_case_k == sym("tst-r-asr") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("adds-i12") || __xar_case_k == sym("subs-i12") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fcmp-s") || __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("ret") || __xar_case_k == sym("svc") || __xar_case_k == sym("brk") {
        true
    } else {
        None
    }
}

/// Identify instructions that read NZCV condition flags.
pub fn xa_be_a64_peep_flag_reader_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cset") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") || __xar_case_k == sym("ccmp-i") || __xar_case_k == sym("fcsel-d") {
        true
    } else {
        None
    }
}

/// Look up to `fuel` flag-transparent instructions ahead (and across known-dead `b` targets) to prove NZCV flags dead.
pub fn xa_be_a64_peep_flags_dead_next_p(rest: Val, flag_m: Val, fuel: Val) -> Val {
    if rest.is_none() {
        true
    } else if (fuel <= 0) {
        None
    } else {
        let ins = head(rest);
        let op = head(ins);
        if al_truthy(&(xa_be_a64_peep_flag_sink_p(op))) {
            true
        } else if al_truthy(&(xa_be_a64_peep_flag_reader_p(op))) {
            None
        } else if al_eq(op, sym("b")) {
            (
                (!(al_truthy(&(xa_be_a64_peep_local_lbl_p(nth(1, ins)))))) ||
                ((!flag_m.is_none()) && flag_m.contains_key(nth(1, ins)))
            )
        } else if (al_eq(op, sym("cbz")) ||
            al_eq(op, sym("cbnz")) ||
            al_eq(op, sym("cbz-far")) ||
            al_eq(op, sym("cbnz-far"))) {
            if ((!(al_truthy(&(xa_be_a64_peep_local_lbl_p(nth(2, ins)))))) ||
                ((!flag_m.is_none()) && flag_m.contains_key(nth(2, ins)))) {
                xa_be_a64_peep_flags_dead_next_p(tail(rest), flag_m, al_wrap((fuel - 1)))
            } else {
                None
            }
        } else if (al_eq(op, sym("tbz")) ||
            al_eq(op, sym("tbnz")) ||
            al_eq(op, sym("tbz-far")) ||
            al_eq(op, sym("tbnz-far"))) {
            if ((!(al_truthy(&(xa_be_a64_peep_local_lbl_p(nth(3, ins)))))) ||
                ((!flag_m.is_none()) && flag_m.contains_key(nth(3, ins)))) {
                xa_be_a64_peep_flags_dead_next_p(tail(rest), flag_m, al_wrap((fuel - 1)))
            } else {
                None
            }
        } else if (al_eq(op, sym("b-far")) || al_eq(op, sym("br"))) {
            None
        } else {
            xa_be_a64_peep_flags_dead_next_p(tail(rest), flag_m, al_wrap((fuel - 1)))
        }
    }
}

/// Single-block lookahead (up to `fuel` steps) proving NZCV flags dead BEFORE falling out of the current block.
/// Unlike `flags-dead-next-p`, reaching `(null rest)` returns `nil` because a basic block may fall through to a flag reader.
pub fn xa_be_a64_peep_flags_dead_blk_p(rest: Val, flag_m: Val, fuel: Val) -> Val {
    if (rest.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(rest);
        let op = head(ins);
        if al_truthy(&(xa_be_a64_peep_flag_sink_p(op))) {
            true
        } else if al_truthy(&(xa_be_a64_peep_flag_reader_p(op))) {
            None
        } else if al_eq(op, sym("b")) {
            (
                (!(al_truthy(&(xa_be_a64_peep_local_lbl_p(nth(1, ins)))))) ||
                ((!flag_m.is_none()) && flag_m.contains_key(nth(1, ins)))
            )
        } else if (al_eq(op, sym("lbl")) ||
            al_eq(op, sym("cbz")) ||
            al_eq(op, sym("cbnz")) ||
            al_eq(op, sym("tbz")) ||
            al_eq(op, sym("tbnz")) ||
            al_eq(op, sym("cbz-far")) ||
            al_eq(op, sym("cbnz-far")) ||
            al_eq(op, sym("tbz-far")) ||
            al_eq(op, sym("tbnz-far")) ||
            al_eq(op, sym("b-far")) ||
            al_eq(op, sym("br"))) {
            None
        } else {
            xa_be_a64_peep_flags_dead_blk_p(tail(rest), flag_m, al_wrap((fuel - 1)))
        }
    }
}

/// Scan up to `fuel` straight-line flag-transparent ops at a label entry; return `'dead`, `'live`, or `(cons 'jmp tgt)`.
// local
fn xa_be_a64_peep_flags_dead_or_jmp(rest: Val, fuel: Val) -> Val {
    if rest.is_none() {
        sym("dead")
    } else if (fuel <= 0) {
        sym("live")
    } else {
        let ins = head(rest);
        let op = head(ins);
        if al_truthy(&(xa_be_a64_peep_flag_sink_p(op))) {
            sym("dead")
        } else if al_truthy(&(xa_be_a64_peep_flag_reader_p(op))) {
            sym("live")
        } else if al_eq(op, sym("b")) {
            let tgt = nth(1, ins);
            if al_truthy(&(xa_be_a64_peep_local_lbl_p(tgt))) {
                cons(sym("jmp"), tgt)
            } else {
                sym("dead")
            }
        } else if (al_eq(op, sym("cbz")) ||
            al_eq(op, sym("cbnz")) ||
            al_eq(op, sym("cbz-far")) ||
            al_eq(op, sym("cbnz-far")) ||
            al_eq(op, sym("tbz")) ||
            al_eq(op, sym("tbnz")) ||
            al_eq(op, sym("tbz-far")) ||
            al_eq(op, sym("tbnz-far")) ||
            al_eq(op, sym("b-far")) ||
            al_eq(op, sym("br"))) {
            sym("live")
        } else {
            xa_be_a64_peep_flags_dead_or_jmp(tail(rest), al_wrap((fuel - 1)))
        }
    }
}

/// Propagate `flag-m` across local unconditional jump stubs `(l . tgt)` until convergence (bounded at 3 passes).
// local
fn xa_be_a64_peep_flag_jmp_pass(fjmps: Val, flag_m: Val, rem: Val, changed: Val) -> Val {
    if fjmps.is_none() {
        cons(changed, cons(flag_m, rem))
    } else {
        let pr = head(fjmps);
        let l = head(pr);
        let tgt = tail(pr);
        if flag_m.contains_key(tgt) {
            xa_be_a64_peep_flag_jmp_pass(tail(fjmps), map_put(flag_m, l, true), rem, true)
        } else {
            xa_be_a64_peep_flag_jmp_pass(tail(fjmps), flag_m, cons(pr, rem), changed)
        }
    }
}

/// Resolve collected `(lbl . tgt)` flag-forwarding stubs against `flag-m` with up to `iters` fixed-point sweeps.
// local
fn xa_be_a64_peep_flag_jmp_resolve(fjmps: Val, flag_m: Val, iters: Val) -> Val {
    if (fjmps.is_none() || (iters <= 0)) {
        flag_m
    } else {
        let r = xa_be_a64_peep_flag_jmp_pass(fjmps, flag_m, None, None);
        if al_truthy(&(head(r))) {
            xa_be_a64_peep_flag_jmp_resolve(tail(tail(r)), head(tail(r)), al_wrap((iters - 1)))
        } else {
            head(tail(r))
        }
    }
}

/// Prove NZCV flags are dead on both the fallthrough path and the branch target `tgt`.
pub fn xa_be_a64_peep_flags_dead_both_p(rest: Val, tgt: Val, flag_m: Val) -> Val {
    if al_truthy(&(xa_be_a64_peep_flags_dead_next_p(rest, flag_m, 16))) {
        ((!al_truthy(&(xa_be_a64_peep_local_lbl_p(tgt)))) || flag_m.contains_key(tgt))
    } else {
        None
    }
}

/// Return true when a straight-line label body reaches single-GPR `ret` (`str-x 31 28 224` + epilogue + `ret`)
/// without reading any caller-saved GPR `x1..x17`.
pub fn xa_be_a64_peep_ret1_body_p(xs: Val, seen_clr: Val, fuel: Val) -> Val {
    if (xs.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        let __xar_case_k = op;
        if __xar_case_k == sym("ret") {
            seen_clr
        } else if __xar_case_k == sym("lbl") {
            xa_be_a64_peep_ret1_body_p(tail(xs), seen_clr, al_wrap((fuel - 1)))
        } else if __xar_case_k == sym("str-x") {
            if ((nth(1, ins) == 31) && (nth(2, ins) == 28) && (nth(3, ins) == 224)) {
                xa_be_a64_peep_ret1_body_p(tail(xs), true, al_wrap((fuel - 1)))
            } else {
                None
            }
        } else if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") {
            if (nth(1, ins) == 0) {
                xa_be_a64_peep_ret1_body_p(tail(xs), seen_clr, al_wrap((fuel - 1)))
            } else {
                None
            }
        } else if __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") {
            if (((nth(1, ins) == 0) && (nth(2, ins) == 0)) ||
                ((nth(2, ins) == 29) && (nth(1, ins) >= 19) && (nth(1, ins) <= 28))) {
                xa_be_a64_peep_ret1_body_p(tail(xs), seen_clr, al_wrap((fuel - 1)))
            } else {
                None
            }
        } else if __xar_case_k == sym("ldp-off") {
            if ((nth(3, ins) == 29) &&
                (nth(1, ins) >= 19) &&
                (nth(1, ins) <= 28) &&
                (nth(2, ins) >= 19) &&
                (nth(2, ins) <= 28)) {
                xa_be_a64_peep_ret1_body_p(tail(xs), seen_clr, al_wrap((fuel - 1)))
            } else {
                None
            }
        } else if __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldp-d-off") {
            if (nth((if al_eq(op, sym("ldp-d-off")) { 3 } else { 2 }), ins) == 29) {
                xa_be_a64_peep_ret1_body_p(tail(xs), seen_clr, al_wrap((fuel - 1)))
            } else {
                None
            }
        } else if __xar_case_k == sym("mov-rr") {
            if (((nth(1, ins) == 31) && (nth(2, ins) == 29)) ||
                ((nth(1, ins) == 0) && (nth(2, ins) >= 19) && (nth(2, ins) <= 28))) {
                xa_be_a64_peep_ret1_body_p(tail(xs), seen_clr, al_wrap((fuel - 1)))
            } else {
                None
            }
        } else if __xar_case_k == sym("ldp-post") {
            if ((nth(1, ins) == 29) && (nth(2, ins) == 30) && (nth(3, ins) == 31)) {
                xa_be_a64_peep_ret1_body_p(tail(xs), seen_clr, al_wrap((fuel - 1)))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Increment a label reference count in `ref-m`, saturating at 2 since consumers only distinguish 0, 1, or >=2.
pub fn xa_be_a64_peep_bump_ref(ref_m: Val, l: Val) -> Val {
    let c = ref_m.get(l);
    if c.is_none() {
        map_put(ref_m, l, 1)
    } else if (c == 1) {
        map_put(ref_m, l, 2)
    } else {
        ref_m
    }
}

/// Internal loop collecting label refs, flag-dead labels (+ forwarding jump stubs), single-return labels, and back-edge labels.
// local
fn xa_be_a64_peep_label_info_loop(xs: Val, ref_m: Val, flag_m: Val, fjmps: Val, ret1_m: Val, seen: Val, back_m: Val) -> Val {
    if xs.is_none() {
        vec![ref_m, xa_be_a64_peep_flag_jmp_resolve(fjmps, flag_m, 3), ret1_m, back_m]
    } else {
        let ins = head(xs);
        let rest = tail(xs);
        let op = head(ins);
        let __xar_case_k = op;
        if __xar_case_k == sym("lbl") {
            let l = head(tail(ins));
            let fd = xa_be_a64_peep_flags_dead_or_jmp(rest, 16);
            let fm1 = (if al_eq(fd, sym("dead")) { map_put(flag_m, l, true) } else { flag_m });
            let fj1 = (if pairp(fd) { cons(cons(l, tail(fd)), fjmps) } else { fjmps });
            let r1m = if al_truthy(&(xa_be_a64_peep_ret1_body_p(rest, None, 14))) {
                map_put(ret1_m, l, true)
            } else {
                ret1_m
            };
            xa_be_a64_peep_label_info_loop(rest, ref_m, fm1, fj1, r1m, map_put(seen, l, true), back_m)
        } else if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") {
            let l = head(tail(ins));
            xa_be_a64_peep_label_info_loop(rest, xa_be_a64_peep_bump_ref(ref_m, l), flag_m, fjmps, ret1_m, seen, if (seen.contains_key(l) && (!back_m.contains_key(l))) {
                map_put(back_m, l, true)
            } else {
                back_m
            })
        } else if __xar_case_k == sym("u64-lbl") || __xar_case_k == sym("addr") {
            let l = head(tail(ins));
            xa_be_a64_peep_label_info_loop(rest, xa_be_a64_peep_bump_ref(ref_m, l), flag_m, fjmps, ret1_m, seen, (if back_m.contains_key(l) { back_m } else { map_put(back_m, l, true) }))
        } else if __xar_case_k == sym("bl") {
            let l = head(tail(ins));
            if al_truthy(&(xa_be_a64_peep_local_lbl_p(l))) {
                xa_be_a64_peep_label_info_loop(rest, xa_be_a64_peep_bump_ref(ref_m, l), flag_m, fjmps, ret1_m, seen, (if back_m.contains_key(l) { back_m } else { map_put(back_m, l, true) }))
            } else {
                xa_be_a64_peep_label_info_loop(rest, ref_m, flag_m, fjmps, ret1_m, seen, back_m)
            }
        } else if __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") {
            let l = nth(2, ins);
            xa_be_a64_peep_label_info_loop(rest, xa_be_a64_peep_bump_ref(ref_m, l), flag_m, fjmps, ret1_m, seen, if (seen.contains_key(l) && (!back_m.contains_key(l))) {
                map_put(back_m, l, true)
            } else {
                back_m
            })
        } else if __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") {
            let l = nth(2, ins);
            xa_be_a64_peep_label_info_loop(rest, xa_be_a64_peep_bump_ref(ref_m, l), flag_m, fjmps, ret1_m, seen, (if back_m.contains_key(l) { back_m } else { map_put(back_m, l, true) }))
        } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") {
            let l = nth(3, ins);
            xa_be_a64_peep_label_info_loop(rest, xa_be_a64_peep_bump_ref(ref_m, l), flag_m, fjmps, ret1_m, seen, if (seen.contains_key(l) && (!back_m.contains_key(l))) {
                map_put(back_m, l, true)
            } else {
                back_m
            })
        } else if __xar_case_k == sym("adr-str-x") {
            let l = nth(3, ins);
            xa_be_a64_peep_label_info_loop(rest, xa_be_a64_peep_bump_ref(ref_m, l), flag_m, fjmps, ret1_m, seen, (if back_m.contains_key(l) { back_m } else { map_put(back_m, l, true) }))
        } else {
            xa_be_a64_peep_label_info_loop(rest, ref_m, flag_m, fjmps, ret1_m, seen, back_m)
        }
    }
}

/// Collect label reference counts (`ref-m`, saturated at 2), labels discarding NZCV flags (`flag-m`),
/// single-return labels (`ret1-m`), and back-edge/address-taken labels (`back-m`) in one linear pass.
pub fn xa_be_a64_peep_label_info_ex(xs: Val, ref_m: Val, flag_m: Val, ret1_m: Val, seen: Val, back_m: Val) -> Val {
    xa_be_a64_peep_label_info_loop(xs, ref_m, flag_m, None, ret1_m, seen, back_m)
}

/// Collect referenced labels (`ref-m`), labels discarding NZCV flags (`flag-m`), and single-return labels (`ret1-m`).
pub fn xa_be_a64_peep_label_info(xs: Val, ref_m: Val, flag_m: Val, ret1_m: Val) -> Val {
    let r = xa_be_a64_peep_label_info_ex(xs, ref_m, flag_m, ret1_m, HashMap::new(), HashMap::new());
    vec![nth(0, r), nth(1, r), nth(2, r)]
}

/// Map an unscaled/scaled GPR or FP/SIMD load opcode to its register-offset opcode and log2 scale `(op . lsl-shift)`.
pub fn xa_be_a64_peep_load_rx_info(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") {
        cons(sym("ldr-rx"), 3)
    } else if __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldr-w") {
        cons(sym("ldr-rw"), 2)
    } else if __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldrsw-x") {
        cons(sym("ldrsw-rx"), 2)
    } else if __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldr-h") {
        cons(sym("ldr-rh"), 1)
    } else if __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldrsh-x") {
        cons(sym("ldrsh-rx"), 1)
    } else if __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldr-b") {
        cons(sym("ldr-rb"), 0)
    } else if __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldrsb-x") {
        cons(sym("ldrsb-rx"), 0)
    } else if __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-d") {
        cons(sym("ldr-rd"), 3)
    } else if __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-s") {
        cons(sym("ldr-rs"), 2)
    } else if __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-q") {
        cons(sym("ldr-rq"), 4)
    } else {
        None
    }
}

/// Map an unscaled/scaled GPR or FP/SIMD store opcode to its register-offset opcode and log2 scale `(op . lsl-shift)`.
pub fn xa_be_a64_peep_store_rx_info(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") {
        cons(sym("str-rx"), 3)
    } else if __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-w") {
        cons(sym("str-rw"), 2)
    } else if __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-h") {
        cons(sym("str-rh"), 1)
    } else if __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-b") {
        cons(sym("str-rb"), 0)
    } else if __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-d") {
        cons(sym("str-rd"), 3)
    } else if __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-s") {
        cons(sym("str-rs"), 2)
    } else if __xar_case_k == sym("stur-q") || __xar_case_k == sym("str-q") {
        cons(sym("str-rq"), 4)
    } else {
        None
    }
}

/// Return true when a register-offset load/store targets an FP/SIMD register (destination/value is not a GPR).
pub fn xa_be_a64_peep_fp_rx_op_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("str-rq") {
        true
    } else {
        None
    }
}

/// Map an AArch64 integer load opcode to its width/signedness kind symbol (`x`/`w`/`sw`/`h`/`sh`/`b`/`sb`), or nil.
pub fn xa_be_a64_peep_load_wk(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") {
        sym("x")
    } else if __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") {
        sym("w")
    } else if __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") {
        sym("sw")
    } else if __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") {
        sym("h")
    } else if __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") {
        sym("sh")
    } else if __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") {
        sym("b")
    } else if __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") {
        sym("sb")
    } else {
        None
    }
}

/// Fold `add-i`/`sub-i rd, base, imm` into an immediately following load from `[rd + off]` into `rd`, or nil.
pub fn xa_be_a64_peep_fold_add_load(ins: Val, ins1: Val) -> Val {
    let op = head(ins);
    let rd = nth(1, ins);
    let base = nth(2, ins);
    let imm = nth(3, ins);
    let wk = xa_be_a64_peep_load_wk(head(ins1));
    if (wk.is_none() ||
        (!(rd < 31)) ||
        (!(base < 31)) ||
        (!(nth(1, ins1) == rd)) ||
        (!(nth(2, ins1) == rd))) {
        None
    } else {
        let delta = (if al_eq(op, sym("sub-i")) { (0 - imm) } else { imm });
        let sum_2 = (delta + nth(3, ins1));
        let sc = xa_be_a64_wk_scale(wk);
        if ((sum_2 >= 0) && (sum_2 <= al_wrap((4095 * sc))) && (al_mod(sum_2, sc) == 0)) {
            vec![xa_be_a64_ld_scaled_op(wk), rd, base, sum_2]
        } else if ((sum_2 >= -256) && (sum_2 <= 255)) {
            vec![xa_be_a64_ld_unscaled_op(wk), rd, base, sum_2]
        } else {
            None
        }
    }
}

/// Invert a conditional branch (`bcond`/`cbz`/`cbnz`/`tbz`/`tbnz`) to jump to `tgt`, or nil for unconditional `al`/`nv`.
pub fn xa_be_a64_peep_invert_br(ins: Val, tgt: Val) -> Val {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("bcond") {
        let cc = nth(1, ins);
        if (xa_be_a64_cc_code(cc) >= 14) {
            None
        } else {
            vec![sym("bcond"), xa_be_a64_invert_cc(cc), tgt]
        }
    } else if __xar_case_k == sym("cbz") {
        vec![sym("cbnz"), nth(1, ins), tgt]
    } else if __xar_case_k == sym("cbnz") {
        vec![sym("cbz"), nth(1, ins), tgt]
    } else if __xar_case_k == sym("tbz") {
        vec![sym("tbnz"), nth(1, ins), nth(2, ins), tgt]
    } else if __xar_case_k == sym("tbnz") {
        vec![sym("tbz"), nth(1, ins), nth(2, ins), tgt]
    } else {
        None
    }
}

/// Extract the target label of a conditional branch instruction, or nil.
pub fn xa_be_a64_peep_br_tgt(ins: Val) -> Val {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") {
        nth(2, ins)
    } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
        nth(3, ins)
    } else {
        None
    }
}

/// Test whether `target-lbl` appears among consecutive leading `(lbl ...)` forms at the front of `xs`.
pub fn xa_be_a64_peep_leading_lbl_p(xs: Val, target_lbl: Val) -> Val {
    if xs.is_none() {
        None
    } else if (!(al_eq(head(head(xs)), sym("lbl")))) {
        None
    } else if (nth(1, head(xs)) == target_lbl) {
        true
    } else {
        xa_be_a64_peep_leading_lbl_p(tail(xs), target_lbl)
    }
}

/// Test whether `ins` unconditionally overwrites all 64 bits of GPR `d` without reading `d`.
pub fn xa_be_a64_peep_kills_gpr_p(ins: Val, d: Val) -> Val {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("adr-ldr-w") || __xar_case_k == sym("adr-ldr-h") || __xar_case_k == sym("adr-ldr-b") || __xar_case_k == sym("adrp-lbl") || __xar_case_k == sym("adrp-add-lbl") || __xar_case_k == sym("adrp-ldr-lbl") || __xar_case_k == sym("cset") || __xar_case_k == sym("mrs-cntvct") || __xar_case_k == sym("mrs-tpidr") || __xar_case_k == sym("mrs-ctr-el0") || __xar_case_k == sym("mrs-sysreg") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("v-umov-d") || __xar_case_k == sym("v-smov-b") || __xar_case_k == sym("v-smov-h") || __xar_case_k == sym("v-smov-s") {
        (nth(1, ins) == d)
    } else if __xar_case_k == sym("mov-fp-sp") {
        (d == 29)
    } else if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("clz") || __xar_case_k == sym("rbit") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("adds-i12") || __xar_case_k == sym("subs-i12") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldrsb-x") {
        ((nth(1, ins) == d) && (!(nth(2, ins) == d)))
    } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("udiv32") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") {
        ((nth(1, ins) == d) && ((!(nth(2, ins) == d)) && (!(nth(3, ins) == d))))
    } else if __xar_case_k == sym("madd") || __xar_case_k == sym("msub") {
        (
            (nth(1, ins) == d) &&
            ((!(nth(2, ins) == d)) && ((!(nth(3, ins) == d)) && (!(nth(4, ins) == d))))
        )
    } else if __xar_case_k == sym("ldp-off") || __xar_case_k == sym("ldp-post") {
        (((nth(1, ins) == d) || (nth(2, ins) == d)) && (!(nth(3, ins) == d)))
    } else if __xar_case_k == sym("adr-str-x") || __xar_case_k == sym("adr-str-w") || __xar_case_k == sym("adr-str-h") || __xar_case_k == sym("adr-str-b") || __xar_case_k == sym("adrp-str-lbl") {
        ((nth(2, ins) == d) && (!(nth(1, ins) == d)))
    } else {
        None
    }
}

/// Fold `(mov-rr d s)` directly into a following instruction that unconditionally overwrites all 64 bits of `d`.
pub fn xa_be_a64_peep_fold_mov_op(d: Val, s: Val, ins1: Val) -> Val {
    let op1 = head(ins1);
    let __xar_case_k = op1;
    if __xar_case_k == sym("mvn-r") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("clz") || __xar_case_k == sym("rbit") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") {
        if ((nth(1, ins1) == d) && (nth(2, ins1) == d)) {
            vec![op1, d, s]
        } else {
            None
        }
    } else if __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("adds-i12") || __xar_case_k == sym("subs-i12") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldrsb-x") {
        if ((nth(1, ins1) == d) && (nth(2, ins1) == d)) {
            vec![op1, d, s, nth(3, ins1)]
        } else {
            None
        }
    } else if __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") {
        if ((nth(1, ins1) == d) && (nth(2, ins1) == d)) {
            vec![op1, d, s, nth(3, ins1), nth(4, ins1)]
        } else {
            None
        }
    } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("udiv32") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") {
        if ((nth(1, ins1) == d) && ((nth(2, ins1) == d) || (nth(3, ins1) == d))) {
            vec![
                op1,
                d,
                (if (nth(2, ins1) == d) { s } else { nth(2, ins1) }),
                (if (nth(3, ins1) == d) { s } else { nth(3, ins1) })
            ]
        } else {
            None
        }
    } else if __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") {
        if ((nth(1, ins1) == d) && ((nth(2, ins1) == d) || (nth(3, ins1) == d))) {
            vec![
                op1,
                d,
                (if (nth(2, ins1) == d) { s } else { nth(2, ins1) }),
                (if (nth(3, ins1) == d) { s } else { nth(3, ins1) }),
                nth(4, ins1)
            ]
        } else {
            None
        }
    } else if __xar_case_k == sym("madd") || __xar_case_k == sym("msub") {
        if ((nth(1, ins1) == d) && ((nth(2, ins1) == d) || (nth(3, ins1) == d) || (nth(4, ins1) == d))) {
            vec![
                op1,
                d,
                (if (nth(2, ins1) == d) { s } else { nth(2, ins1) }),
                (if (nth(3, ins1) == d) { s } else { nth(3, ins1) }),
                (if (nth(4, ins1) == d) { s } else { nth(4, ins1) })
            ]
        } else {
            None
        }
    } else {
        None
    }
}

/// Return true when straight-line instruction `ins` definitely does not read GPR `d`.
pub fn xa_be_a64_peep_not_reads_gpr_p(ins: Val, d: Val) -> Val {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("lbl") || __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("adr-ldr-w") || __xar_case_k == sym("adr-ldr-h") || __xar_case_k == sym("adr-ldr-b") || __xar_case_k == sym("adrp-lbl") || __xar_case_k == sym("adrp-add-lbl") || __xar_case_k == sym("adrp-ldr-lbl") || __xar_case_k == sym("cset") || __xar_case_k == sym("nop") || __xar_case_k == sym("yield") || __xar_case_k == sym("clrex") || __xar_case_k == sym("dmb-ish") || __xar_case_k == sym("dmb-osh") || __xar_case_k == sym("dmb-ishld") || __xar_case_k == sym("dmb-oshld") || __xar_case_k == sym("dsb-ish") || __xar_case_k == sym("dsb-ishst") || __xar_case_k == sym("dsb-sy") || __xar_case_k == sym("isb") || __xar_case_k == sym("mrs-cntvct") || __xar_case_k == sym("mrs-tpidr") || __xar_case_k == sym("mrs-ctr-el0") || __xar_case_k == sym("mrs-sysreg") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("v-umov-d") || __xar_case_k == sym("v-smov-b") || __xar_case_k == sym("v-smov-h") || __xar_case_k == sym("v-smov-s") || __xar_case_k == sym("fadd-d") || __xar_case_k == sym("fsub-d") || __xar_case_k == sym("fmul-d") || __xar_case_k == sym("fdiv-d") || __xar_case_k == sym("fsqrt-d") || __xar_case_k == sym("fmadd-d") || __xar_case_k == sym("fmsub-d") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fcsel-d") || __xar_case_k == sym("fmov-dd") || __xar_case_k == sym("fmov-di") || __xar_case_k == sym("fadd-s") || __xar_case_k == sym("fsub-s") || __xar_case_k == sym("fmul-s") || __xar_case_k == sym("fdiv-s") || __xar_case_k == sym("fsqrt-s") || __xar_case_k == sym("fmadd-s") || __xar_case_k == sym("fmsub-s") || __xar_case_k == sym("fcmp-s") || __xar_case_k == sym("fmov-ss") || __xar_case_k == sym("fcvt-ds") || __xar_case_k == sym("fcvt-sd") || __xar_case_k == sym("fcvt-sh") || __xar_case_k == sym("fcvt-hs") || __xar_case_k == sym("v-mov") || __xar_case_k == sym("v-movi0") || __xar_case_k == sym("v-add") || __xar_case_k == sym("v-sub") || __xar_case_k == sym("v-mul") || __xar_case_k == sym("v-mla") || __xar_case_k == sym("v-smin") || __xar_case_k == sym("v-smax") || __xar_case_k == sym("v-cmeq") || __xar_case_k == sym("v-cmgt") || __xar_case_k == sym("v-fadd") || __xar_case_k == sym("v-fsub") || __xar_case_k == sym("v-fmul") || __xar_case_k == sym("v-fdiv") || __xar_case_k == sym("v-fsqrt") || __xar_case_k == sym("v-fmla") || __xar_case_k == sym("v-fmls") || __xar_case_k == sym("v-fcmeq") || __xar_case_k == sym("v-fcmgt") || __xar_case_k == sym("v-orr") || __xar_case_k == sym("v-and") || __xar_case_k == sym("v-eor") || __xar_case_k == sym("v-bsl") || __xar_case_k == sym("v-ushr") || __xar_case_k == sym("v-usra") || __xar_case_k == sym("v-addv") || __xar_case_k == sym("v-sminv") || __xar_case_k == sym("v-smaxv") || __xar_case_k == sym("v-dup-elt") || __xar_case_k == sym("v-fcvtl") || __xar_case_k == sym("v-fcvtl2") || __xar_case_k == sym("v-fcvtl-h") || __xar_case_k == sym("v-fcvtl2-h") || __xar_case_k == sym("v-fcvtn-h") || __xar_case_k == sym("v-fcvtn2-h") || __xar_case_k == sym("v-sxtl") || __xar_case_k == sym("v-addp-d") || __xar_case_k == sym("v-faddp-d") || __xar_case_k == sym("v-dup-s") || __xar_case_k == sym("v-dup-d") || __xar_case_k == sym("cnt-8b") || __xar_case_k == sym("addv-8b") || __xar_case_k == sym("v-rev32") || __xar_case_k == sym("v-smull-h8") || __xar_case_k == sym("v-smull2-h8") || __xar_case_k == sym("v-smull-s4") || __xar_case_k == sym("v-smull2-s4") || __xar_case_k == sym("v-addp-s4") || __xar_case_k == sym("v-saddlp-s4") || __xar_case_k == sym("v-sdot-s4") {
        true
    } else if __xar_case_k == sym("mov-fp-sp") || __xar_case_k == sym("sub-sp") || __xar_case_k == sym("add-sp") {
        (!(d == 31))
    } else if __xar_case_k == sym("mov-sp-fp") {
        (!(d == 29))
    } else if __xar_case_k == sym("sub-sp-r") {
        ((!(d == 31)) && (!(nth(1, ins) == d)))
    } else if __xar_case_k == sym("movk") {
        (!(nth(1, ins) == d))
    } else if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("clz") || __xar_case_k == sym("rbit") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("adds-i12") || __xar_case_k == sym("subs-i12") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("fmov-sx") || __xar_case_k == sym("scvtf-dx") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldar-x") || __xar_case_k == sym("ldar-w") || __xar_case_k == sym("ldar-h") || __xar_case_k == sym("ldar-b") || __xar_case_k == sym("ldaxr-x") || __xar_case_k == sym("ldaxr-w") || __xar_case_k == sym("ldaxr-h") || __xar_case_k == sym("ldaxr-b") {
        (!(nth(2, ins) == d))
    } else if __xar_case_k == sym("v-dup-gpr") {
        (!(nth(3, ins) == d))
    } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("udiv32") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("str-rq") || __xar_case_k == sym("stlxr-x") || __xar_case_k == sym("stlxr-w") || __xar_case_k == sym("stlxr-h") || __xar_case_k == sym("stlxr-b") {
        ((!(nth(2, ins) == d)) && (!(nth(3, ins) == d)))
    } else if __xar_case_k == sym("madd") || __xar_case_k == sym("msub") {
        ((!(nth(2, ins) == d)) && ((!(nth(3, ins) == d)) && (!(nth(4, ins) == d))))
    } else if __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmp-i12") || __xar_case_k == sym("cmn-i12") || __xar_case_k == sym("ccmp-i") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("tst-bm0") || __xar_case_k == sym("adr-str-x") || __xar_case_k == sym("adr-str-w") || __xar_case_k == sym("adr-str-h") || __xar_case_k == sym("adr-str-b") || __xar_case_k == sym("adrp-str-lbl") {
        (!(nth(1, ins) == d))
    } else if __xar_case_k == sym("cmp-r") || __xar_case_k == sym("cmp-sp") || __xar_case_k == sym("cmp-r-asr63") || __xar_case_k == sym("cmp-r-lsl") || __xar_case_k == sym("cmp-r-lsr") || __xar_case_k == sym("cmp-r-asr") || __xar_case_k == sym("tst-r") || __xar_case_k == sym("tst-r-lsl") || __xar_case_k == sym("tst-r-lsr") || __xar_case_k == sym("tst-r-asr") {
        ((!(nth(1, ins) == d)) && (!(nth(2, ins) == d)))
    } else if __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stlr-x") || __xar_case_k == sym("stlr-w") || __xar_case_k == sym("stlr-h") || __xar_case_k == sym("stlr-b") {
        ((!(nth(1, ins) == d)) && (!(nth(2, ins) == d)))
    } else if __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") {
        ((!(nth(1, ins) == d)) && ((!(nth(2, ins) == d)) && (!(nth(3, ins) == d))))
    } else if __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("str-q") {
        (!(nth(2, ins) == d))
    } else if __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-pre") {
        ((!(nth(1, ins) == d)) && ((!(nth(2, ins) == d)) && (!(nth(3, ins) == d))))
    } else if __xar_case_k == sym("ldp-off") || __xar_case_k == sym("ldp-post") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("ldp-q-off") {
        (!(nth(3, ins) == d))
    } else {
        None
    }
}

/// Prove GPR `d` is dead before being read within `fuel` steps (overwritten, or caller-saved temp x12..x17 reaching bl/ret/tail-b).
pub fn xa_be_a64_peep_gpr_dead_in_p(xs: Val, d: Val, fuel: Val) -> Val {
    let tmp_p = ((d >= 12) && (d <= 17));
    if xs.is_none() {
        ((d == 16) || (d == 17))
    } else if (fuel <= 0) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if al_truthy(&(xa_be_a64_peep_kills_gpr_p(ins, d))) {
            true
        } else if (al_truthy(&(tmp_p)) &&
            (al_eq(op, sym("bl")) ||
                al_eq(op, sym("ret")) ||
                (al_eq(op, sym("b")) && (!(al_truthy(&(xa_be_a64_peep_local_lbl_p(nth(1, ins))))))))) {
            true
        } else if al_truthy(&(xa_be_a64_peep_not_reads_gpr_p(ins, d))) {
            xa_be_a64_peep_gpr_dead_in_p(tail(xs), d, al_wrap((fuel - 1)))
        } else {
            None
        }
    }
}

/// Fold `(mov-rr d s)` on scratch `x16`/`x17` into a following load/store mentioning `d` when `d` is proven dead.
pub fn xa_be_a64_peep_fold_mov_mem(d: Val, s: Val, ins1: Val, rest: Val) -> Val {
    if (!((d == 16) || (d == 17))) {
        None
    } else {
        let op1 = head(ins1);
        let __xar_case_k = op1;
        if __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("str-q") {
            if ((nth(2, ins1) == d) && al_truthy(&(xa_be_a64_peep_gpr_dead_in_p(rest, d, 4)))) {
                vec![op1, nth(1, ins1), s, nth(3, ins1)]
            } else {
                None
            }
        } else if __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-b") {
            if (((nth(1, ins1) == d) || (nth(2, ins1) == d)) &&
                al_truthy(&(xa_be_a64_peep_gpr_dead_in_p(rest, d, 4)))) {
                vec![
                    op1,
                    (if (nth(1, ins1) == d) { s } else { nth(1, ins1) }),
                    (if (nth(2, ins1) == d) { s } else { nth(2, ins1) }),
                    nth(3, ins1)
                ]
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Retarget a 3-address GPR-defining instruction directly to `rd2` when followed by `mov-rr rd2 rd; <kills rd>`.
pub fn xa_be_a64_peep_try_retarget(ins: Val, r1: Val) -> Val {
    if (!(pairp(r1) && al_eq(head(head(r1)), sym("mov-rr")) && pairp(tail(r1)))) {
        None
    } else {
        let rd = nth(1, ins);
        let mv = head(r1);
        let rd2 = nth(1, mv);
        let ms = nth(2, mv);
        if ((rd < 31) &&
            (!(rd == 29)) &&
            (ms == rd) &&
            (rd2 < 31) &&
            (!(rd2 == 29)) &&
            (!(rd2 == rd)) &&
            al_truthy(&(xa_be_a64_peep_kills_gpr_p(head(tail(r1)), rd)))) {
            cons(head(ins), cons(rd2, tail(tail(ins))))
        } else {
            None
        }
    }
}

/// Fold two consecutive `add-i`/`sub-i` instructions writing GPR `d < 29` when their combined delta fits in `[-4095, 4095]`.
pub fn xa_be_a64_peep_fold_add_add(ins: Val, ins1: Val) -> Val {
    let op2 = head(ins1);
    if (!(al_eq(op2, sym("add-i")) || al_eq(op2, sym("sub-i")))) {
        None
    } else {
        let d = nth(1, ins);
        let base = nth(2, ins);
        if ((!(d < 29)) || (!(base < 29)) || (!(nth(1, ins1) == d)) || (!(nth(2, ins1) == d))) {
            None
        } else {
            let d1 = (if al_eq(head(ins), sym("sub-i")) { al_wrap((0 - nth(3, ins))) } else { nth(3, ins) });
            let d2 = (if al_eq(op2, sym("sub-i")) { al_wrap((0 - nth(3, ins1))) } else { nth(3, ins1) });
            let tot = al_wrap((d1 + d2));
            if (tot == 0) {
                if (d == base) {
                    sym("nop")
                } else {
                    vec![sym("mov-rr"), d, base]
                }
            } else if ((tot > 0) && (tot <= 4095)) {
                vec![sym("add-i"), d, base, tot]
            } else if ((tot < 0) && (tot >= -4095)) {
                vec![sym("sub-i"), d, base, al_wrap((0 - tot))]
            } else {
                None
            }
        }
    }
}

/// Fold `(mul d rn rm)` + `(add-r/sub-r xd ...)` into single-instruction `madd`/`msub` when `d` is overwritten or dead in `rest`.
pub fn xa_be_a64_peep_fold_mul_add_ex(ins: Val, ins1: Val, rest: Val) -> Val {
    let d = nth(1, ins);
    let op1 = head(ins1);
    if ((!(d < 31)) || (d == 29) || (!(al_eq(op1, sym("add-r")) || al_eq(op1, sym("sub-r"))))) {
        None
    } else {
        let xd = nth(1, ins1);
        let a = nth(2, ins1);
        let b = nth(3, ins1);
        if ((!(xd < 31)) ||
            (xd == 29) ||
            (!((xd == d) || al_truthy(&(xa_be_a64_peep_gpr_dead_in_p(rest, d, 16)))))) {
            None
        } else if al_eq(op1, sym("add-r")) {
            if ((a == d) && (!(b == d)) && (b < 31)) {
                vec![sym("madd"), xd, nth(2, ins), nth(3, ins), b]
            } else if ((b == d) && (!(a == d)) && (a < 31)) {
                vec![sym("madd"), xd, nth(2, ins), nth(3, ins), a]
            } else {
                None
            }
        } else if ((b == d) && (!(a == d)) && (a < 31)) {
            vec![sym("msub"), xd, nth(2, ins), nth(3, ins), a]
        } else {
            None
        }
    }
}

/// Fold `(mul d rn rm)` + `(add-r/sub-r d ...)` overwriting `d` into single-instruction `madd`/`msub`.
pub fn xa_be_a64_peep_fold_mul_add(ins: Val, ins1: Val) -> Val {
    xa_be_a64_peep_fold_mul_add_ex(ins, ins1, None)
}

/// Map unshifted 3-reg ALU/logical op + shift kind (`lsl`/`lsr`/`asr`) to shifted-register mnemonic.
pub fn xa_be_a64_peep_sh_op(op1: Val, sk: Val) -> Val {
    let __xar_case_k = op1;
    if __xar_case_k == sym("add-r") {
        let __xar_case_k_2 = sk;
        if __xar_case_k_2 == sym("lsl") {
            sym("add-r-lsl")
        } else if __xar_case_k_2 == sym("lsr") {
            sym("add-r-lsr")
        } else {
            sym("add-r-asr")
        }
    } else if __xar_case_k == sym("sub-r") {
        let __xar_case_k_2 = sk;
        if __xar_case_k_2 == sym("lsl") {
            sym("sub-r-lsl")
        } else if __xar_case_k_2 == sym("lsr") {
            sym("sub-r-lsr")
        } else {
            sym("sub-r-asr")
        }
    } else if __xar_case_k == sym("and-r") {
        let __xar_case_k_2 = sk;
        if __xar_case_k_2 == sym("lsl") {
            sym("and-r-lsl")
        } else if __xar_case_k_2 == sym("lsr") {
            sym("and-r-lsr")
        } else {
            sym("and-r-asr")
        }
    } else if __xar_case_k == sym("orr-r") {
        let __xar_case_k_2 = sk;
        if __xar_case_k_2 == sym("lsl") {
            sym("orr-r-lsl")
        } else if __xar_case_k_2 == sym("lsr") {
            sym("orr-r-lsr")
        } else {
            sym("orr-r-asr")
        }
    } else if __xar_case_k == sym("eor-r") {
        let __xar_case_k_2 = sk;
        if __xar_case_k_2 == sym("lsl") {
            sym("eor-r-lsl")
        } else if __xar_case_k_2 == sym("lsr") {
            sym("eor-r-lsr")
        } else {
            sym("eor-r-asr")
        }
    } else {
        None
    }
}

/// Map unshifted 2-reg compare/test op + shift kind (`lsl`/`lsr`/`asr`) to shifted-register mnemonic.
pub fn xa_be_a64_peep_sh_cmp_op(op1: Val, sk: Val) -> Val {
    let __xar_case_k = op1;
    if __xar_case_k == sym("cmp-r") {
        let __xar_case_k_2 = sk;
        if __xar_case_k_2 == sym("lsl") {
            sym("cmp-r-lsl")
        } else if __xar_case_k_2 == sym("lsr") {
            sym("cmp-r-lsr")
        } else {
            sym("cmp-r-asr")
        }
    } else if __xar_case_k == sym("tst-r") {
        let __xar_case_k_2 = sk;
        if __xar_case_k_2 == sym("lsl") {
            sym("tst-r-lsl")
        } else if __xar_case_k_2 == sym("lsr") {
            sym("tst-r-lsr")
        } else {
            sym("tst-r-asr")
        }
    } else {
        None
    }
}

/// Fold constant shift (`ubfm`/`sbfm`) + 3-reg ALU/logical or `cmp-r`/`tst-r` into one shifted-register instruction
/// when the shifted temp `d` is overwritten by `ins1` or proven dead in `rest`, respecting SP/XZR operand rules.
pub fn xa_be_a64_peep_fold_shift_alu_ex(ins: Val, ins1: Val, rest: Val) -> Val {
    let op0 = head(ins);
    let d = nth(1, ins);
    let rn = nth(2, ins);
    let immr = nth(3, ins);
    let imms = nth(4, ins);
    let op1 = head(ins1);
    let sh_info = (if (al_eq(op0, sym("ubfm")) && (imms == 63)) { cons(sym("lsr"), immr) } else { (if (al_eq(op0, sym("sbfm")) && (imms == 63)) { cons(sym("asr"), immr) } else { (if (al_eq(op0, sym("ubfm")) && (immr >= 1) && (imms == al_wrap((immr - 1)))) { cons(sym("lsl"), al_wrap((64 - immr))) } else { None }) }) });
    if (sh_info.is_none() || (!(d < 31)) || (d == 29) || (!(rn < 31))) {
        None
    } else {
        let mop = xa_be_a64_peep_sh_op(op1, head(sh_info));
        if (!mop.is_none()) {
            let xd = nth(1, ins1);
            let a = nth(2, ins1);
            let b = nth(3, ins1);
            if ((xd < 31) &&
                (!(xd == 29)) &&
                ((xd == d) || al_truthy(&(xa_be_a64_peep_gpr_dead_in_p(rest, d, 16))))) {
                if ((b == d) && (!(a == d)) && (a < 31)) {
                    vec![mop, xd, a, rn, tail(sh_info)]
                } else if ((!(al_eq(op1, sym("sub-r")))) && (a == d) && (!(b == d)) && (b < 31)) {
                    vec![mop, xd, b, rn, tail(sh_info)]
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            let cop = xa_be_a64_peep_sh_cmp_op(op1, head(sh_info));
            if ((!cop.is_none()) && al_truthy(&(xa_be_a64_peep_gpr_dead_in_p(rest, d, 16)))) {
                let a = nth(1, ins1);
                let b = nth(2, ins1);
                if ((b == d) && (!(a == d)) && (a < 31)) {
                    vec![cop, a, rn, tail(sh_info)]
                } else if (al_eq(op1, sym("tst-r")) && (a == d) && (!(b == d)) && (b < 31)) {
                    vec![cop, b, rn, tail(sh_info)]
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Fold constant shift (`ubfm`/`sbfm`) + overwriting 3-reg ALU/logical op into one shifted-register instruction.
pub fn xa_be_a64_peep_fold_shift_alu(ins: Val, ins1: Val) -> Val {
    xa_be_a64_peep_fold_shift_alu_ex(ins, ins1, None)
}

/// Read-only presence check for register `r` in extension-knowledge alist.
pub fn xa_be_a64_peep_al_has_ext_p(r: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if (head(head(al)) == r) {
        true
    } else {
        xa_be_a64_peep_al_has_ext_p(r, tail(al))
    }
}

/// Tail-recursive filter removing extension-knowledge entries for register `r`.
pub fn xa_be_a64_peep_al_del_ext_loop(r: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        if (head(p) == r) {
            xa_be_a64_peep_al_del_ext_loop(r, tail(al), acc)
        } else {
            xa_be_a64_peep_al_del_ext_loop(r, tail(al), cons(p, acc))
        }
    }
}

/// Remove any extension-knowledge entry for register `r` from `ext-m` (zero-alloc when absent).
pub fn xa_be_a64_peep_al_del_ext(r: Val, al: Val, acc: Val) -> Val {
    if (acc.is_none() && (!(al_truthy(&(xa_be_a64_peep_al_has_ext_p(r, al)))))) {
        al
    } else {
        xa_be_a64_peep_al_del_ext_loop(r, al, acc)
    }
}

/// Return known sign/zero-extension tag for `(movz _ imm hw)` when `hw = 0`, or nil.
pub fn xa_be_a64_peep_movz_ext(imm: Val, hw: Val) -> Val {
    if (!(hw == 0)) {
        None
    } else if (imm <= 1) {
        cons(sym("zext"), 0)
    } else if (imm <= 127) {
        cons(sym("zext"), 6)
    } else if (imm <= 255) {
        cons(sym("zext"), 7)
    } else if (imm <= 32767) {
        cons(sym("zext"), 14)
    } else {
        cons(sym("zext"), 15)
    }
}

/// Return known sign-extension tag for `(movn _ imm hw)` when `hw = 0`, or nil.
pub fn xa_be_a64_peep_movn_ext(imm: Val, hw: Val) -> Val {
    if (!(hw == 0)) {
        None
    } else if (imm <= 127) {
        cons(sym("sext"), 7)
    } else if (imm <= 32767) {
        cons(sym("sext"), 15)
    } else {
        cons(sym("sext"), 31)
    }
}

/// Resolve a read GPR operand through `copy-m`, substituting an active canonical source `0..28` without extending scratch lifetimes.
pub fn xa_be_a64_peep_cp_reg(r: Val, copy_m: Val) -> Val {
    if (copy_m.is_none() || (!(r < 31)) || (r == 29)) {
        r
    } else {
        let s = xa_be_a64_peep_al_get(r, copy_m);
        if ((!s.is_none()) &&
            (s >= 0) &&
            (s <= 28) &&
            ((r == 16) || (r == 17) || ((!(s == 16)) && (!(s == 17))))) {
            s
        } else {
            r
        }
    }
}

/// Forward-propagate active register copies from `copy-m` into read-only GPR operands of `ins`.
pub fn xa_be_a64_peep_copy_prop(ins: Val, copy_m: Val) -> Val {
    if copy_m.is_none() {
        ins
    } else {
        let op = head(ins);
        let __xar_case_k = op;
        if __xar_case_k == sym("mov-rr") {
            let s = nth(2, ins);
            let ns = xa_be_a64_peep_cp_reg(s, copy_m);
            if (ns == s) {
                ins
            } else {
                vec![sym("mov-rr"), nth(1, ins), ns]
            }
        } else if __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmp-i12") || __xar_case_k == sym("cmn-i12") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") {
            let a = nth(1, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            if (na == a) {
                ins
            } else {
                vec![op, na, nth(2, ins)]
            }
        } else if __xar_case_k == sym("ccmp-i") {
            let a = nth(1, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            if (na == a) {
                ins
            } else {
                vec![sym("ccmp-i"), na, nth(2, ins), nth(3, ins), nth(4, ins)]
            }
        } else if __xar_case_k == sym("tst-bm") || __xar_case_k == sym("tst-bm0") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
            let a = nth(1, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            if (na == a) {
                ins
            } else {
                vec![op, na, nth(2, ins), nth(3, ins)]
            }
        } else if __xar_case_k == sym("cmp-r") || __xar_case_k == sym("cmp-r-asr63") || __xar_case_k == sym("tst-r") {
            let a = nth(1, ins);
            let b = nth(2, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            let nb = xa_be_a64_peep_cp_reg(b, copy_m);
            if ((na == a) && (nb == b)) {
                ins
            } else {
                vec![op, na, nb]
            }
        } else if __xar_case_k == sym("cmp-r-lsl") || __xar_case_k == sym("cmp-r-lsr") || __xar_case_k == sym("cmp-r-asr") || __xar_case_k == sym("tst-r-lsl") || __xar_case_k == sym("tst-r-lsr") || __xar_case_k == sym("tst-r-asr") {
            let a = nth(1, ins);
            let b = nth(2, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            let nb = xa_be_a64_peep_cp_reg(b, copy_m);
            if ((na == a) && (nb == b)) {
                ins
            } else {
                vec![op, na, nb, nth(3, ins)]
            }
        } else if __xar_case_k == sym("cmp-sp") {
            let b = nth(2, ins);
            let nb = xa_be_a64_peep_cp_reg(b, copy_m);
            if (nb == b) {
                ins
            } else {
                vec![sym("cmp-sp"), nth(1, ins), nb]
            }
        } else if __xar_case_k == sym("mvn-r") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("clz") || __xar_case_k == sym("rbit") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("fmov-sx") || __xar_case_k == sym("scvtf-dx") {
            let a = nth(2, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            if (na == a) {
                ins
            } else {
                vec![op, nth(1, ins), na]
            }
        } else if __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("adds-i12") || __xar_case_k == sym("subs-i12") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("str-q") {
            let a = nth(2, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            if (na == a) {
                ins
            } else {
                vec![op, nth(1, ins), na, nth(3, ins)]
            }
        } else if __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") {
            let a = nth(2, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            if (na == a) {
                ins
            } else {
                vec![op, nth(1, ins), na, nth(3, ins), nth(4, ins)]
            }
        } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("udiv32") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") {
            let a = nth(2, ins);
            let b = nth(3, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            let nb = xa_be_a64_peep_cp_reg(b, copy_m);
            if ((na == a) && (nb == b)) {
                ins
            } else {
                vec![op, nth(1, ins), na, nb]
            }
        } else if __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("str-rq") {
            let a = nth(2, ins);
            let b = nth(3, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            let nb = xa_be_a64_peep_cp_reg(b, copy_m);
            if ((na == a) && (nb == b)) {
                ins
            } else {
                vec![op, nth(1, ins), na, nb, nth(4, ins)]
            }
        } else if __xar_case_k == sym("madd") || __xar_case_k == sym("msub") {
            let a = nth(2, ins);
            let b = nth(3, ins);
            let c = nth(4, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            let nb = xa_be_a64_peep_cp_reg(b, copy_m);
            let nc = xa_be_a64_peep_cp_reg(c, copy_m);
            if ((na == a) && (nb == b) && (nc == c)) {
                ins
            } else {
                vec![op, nth(1, ins), na, nb, nc]
            }
        } else if __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-b") {
            let a = nth(1, ins);
            let b = nth(2, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            let nb = xa_be_a64_peep_cp_reg(b, copy_m);
            if ((na == a) && (nb == b)) {
                ins
            } else {
                vec![op, na, nb, nth(3, ins)]
            }
        } else if __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") {
            let a = nth(1, ins);
            let b = nth(2, ins);
            let c = nth(3, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            let nb = xa_be_a64_peep_cp_reg(b, copy_m);
            let nc = xa_be_a64_peep_cp_reg(c, copy_m);
            if ((na == a) && (nb == b) && (nc == c)) {
                ins
            } else {
                vec![op, na, nb, nc, nth(4, ins)]
            }
        } else if __xar_case_k == sym("adr-str-x") {
            let a = nth(1, ins);
            let rd = nth(2, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            if ((na == a) || (na == rd)) {
                ins
            } else {
                vec![sym("adr-str-x"), na, rd, nth(3, ins)]
            }
        } else if __xar_case_k == sym("stp-off") {
            let a = nth(1, ins);
            let b = nth(2, ins);
            let c = nth(3, ins);
            let na = xa_be_a64_peep_cp_reg(a, copy_m);
            let nb = xa_be_a64_peep_cp_reg(b, copy_m);
            let nc = xa_be_a64_peep_cp_reg(c, copy_m);
            if ((na == a) && (nb == b) && (nc == c)) {
                ins
            } else {
                vec![sym("stp-off"), na, nb, nc, nth(4, ins)]
            }
        } else if __xar_case_k == sym("ldp-off") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("ldp-q-off") {
            let c = nth(3, ins);
            let nc = xa_be_a64_peep_cp_reg(c, copy_m);
            if (nc == c) {
                ins
            } else {
                vec![op, nth(1, ins), nth(2, ins), nc, nth(4, ins)]
            }
        } else {
            ins
        }
    }
}

/// Join two `ext-m` extension tags `(sext|zext . top-bit)` for both arms of `csel`, or nil if unknown.
pub fn xa_be_a64_peep_join_ext(ea: Val, eb: Val) -> Val {
    if (ea.is_none() || eb.is_none()) {
        None
    } else {
        let ka = head(ea);
        let ba = tail(ea);
        let kb = head(eb);
        let bb = tail(eb);
        if (al_eq(ka, sym("zext")) && al_eq(kb, sym("zext"))) {
            cons(sym("zext"), (if (ba >= bb) { ba } else { bb }))
        } else if (al_eq(ka, sym("sext")) && al_eq(kb, sym("sext"))) {
            cons(sym("sext"), (if (ba >= bb) { ba } else { bb }))
        } else {
            let bz = (if al_eq(ka, sym("zext")) { ba } else { bb });
            let bs = (if al_eq(ka, sym("sext")) { ba } else { bb });
            let b1 = al_wrap((bz + 1));
            if (b1 <= 63) {
                cons(sym("sext"), (if (b1 >= bs) { b1 } else { bs }))
            } else {
                None
            }
        }
    }
}

/// Look up extension tag for GPR `r` (treating `xzr=31` as `(zext . 0)`).
pub fn xa_be_a64_peep_reg_ext(r: Val, ext_m: Val) -> Val {
    if (r == 31) {
        cons(sym("zext"), 0)
    } else if ext_m.is_none() {
        None
    } else {
        xa_be_a64_peep_al_get(r, ext_m)
    }
}

/// Return the known sign/zero-extension tag `(sext|zext . top-bit)` produced by a single-GPR-def opcode, or nil.
pub fn xa_be_a64_peep_op_ext(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("v-smov-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldrsb-rx") {
        cons(sym("sext"), 7)
    } else if __xar_case_k == sym("v-smov-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldrsh-rx") {
        cons(sym("sext"), 15)
    } else if __xar_case_k == sym("v-smov-s") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldrsw-rx") {
        cons(sym("sext"), 31)
    } else if __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldr-rb") {
        cons(sym("zext"), 7)
    } else if __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldr-rh") {
        cons(sym("zext"), 15)
    } else if __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("udiv32") {
        cons(sym("zext"), 31)
    } else if __xar_case_k == sym("clz") {
        cons(sym("zext"), 6)
    } else if __xar_case_k == sym("cset") {
        cons(sym("zext"), 0)
    } else {
        None
    }
}

/// Return true when `ext-entry` proves `(sbfm/ubfm _ rn 0 imms)` is a no-op (`sxt-p` selects sign- vs zero-extension).
pub fn xa_be_a64_peep_ext_redundant_p(ext_entry: Val, sxt_p: Val, imms: Val) -> Val {
    if ext_entry.is_none() {
        None
    } else {
        let ek = head(ext_entry);
        let eb = tail(ext_entry);
        if al_truthy(&(sxt_p)) {
            ((al_eq(ek, sym("sext")) && (eb <= imms)) || (al_eq(ek, sym("zext")) && (eb < imms)))
        } else {
            (al_eq(ek, sym("zext")) && (eb <= imms))
        }
    }
}

/// Extract `(kind is-ld rt rn off sz)` for a single 64-bit GPR, 64-bit FP, or 128-bit SIMD load/store, else nil.
pub fn xa_be_a64_peep_mem_info(ins: Val) -> Val {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") {
        vec![sym("x"), true, nth(1, ins), nth(2, ins), nth(3, ins), 8]
    } else if __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") {
        vec![sym("x"), None, nth(1, ins), nth(2, ins), nth(3, ins), 8]
    } else if __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") {
        vec![sym("d"), true, nth(1, ins), nth(2, ins), nth(3, ins), 8]
    } else if __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") {
        vec![sym("d"), None, nth(1, ins), nth(2, ins), nth(3, ins), 8]
    } else if __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") {
        vec![sym("q"), true, nth(1, ins), nth(2, ins), nth(3, ins), 16]
    } else if __xar_case_k == sym("str-q") || __xar_case_k == sym("stur-q") {
        vec![sym("q"), None, nth(1, ins), nth(2, ins), nth(3, ins), 16]
    } else {
        None
    }
}

/// Attempt to merge two adjacent loads or two adjacent stores into one `ldp-*`/`stp-*` pair instruction, or nil.
pub fn xa_be_a64_peep_try_pair_ldst(ins0: Val, ins1: Val) -> Val {
    let m0 = xa_be_a64_peep_mem_info(ins0);
    if m0.is_none() {
        None
    } else {
        let m1 = xa_be_a64_peep_mem_info(ins1);
        if m1.is_none() {
            None
        } else {
            let k0 = nth(0, m0);
            let ld0 = nth(1, m0);
            let rt0 = nth(2, m0);
            let rn0 = nth(3, m0);
            let o0 = nth(4, m0);
            let sz = nth(5, m0);
            let k1 = nth(0, m1);
            let ld1 = nth(1, m1);
            let rt1 = nth(2, m1);
            let rn1 = nth(3, m1);
            let o1 = nth(4, m1);
            if (!(al_eq(k0, k1) && al_eq(ld0, ld1) && (rn0 == rn1))) {
                None
            } else {
                let fwd = (o1 == al_wrap((o0 + sz)));
                let rev = ((!al_truthy(&(fwd))) && (o0 == al_wrap((o1 + sz))));
                if (!(al_truthy(&(fwd)) || al_truthy(&(rev)))) {
                    None
                } else {
                    let lo = (if al_truthy(&(fwd)) { o0 } else { o1 });
                    let rlo = (if al_truthy(&(fwd)) { rt0 } else { rt1 });
                    let rhi = (if al_truthy(&(fwd)) { rt1 } else { rt0 });
                    let ok_align = (al_mod(lo, sz) == 0);
                    let q = (if al_truthy(&(ok_align)) { al_div(lo, sz) } else { 999 });
                    let ok_range = if al_truthy(&(ok_align)) {
                        if (q >= -64) {
                            if (q <= 63) {
                                (if al_truthy(&(ld0)) { ld0 } else { ((!(rn0 == 28)) || (lo >= 232)) })
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    };
                    let ok_regs = if al_truthy(&(ld0)) {
                        (
                            (!(rt0 == rt1)) &&
                            ((!(al_eq(k0, sym("x")))) || ((rt0 < 31) && ((rt1 < 31) && (!(rt0 == rn0)))))
                        )
                    } else {
                        true
                    };
                    if (al_truthy(&(ok_range)) && al_truthy(&(ok_regs))) {
                        let pop = {
                            let __xar_case_k = k0;
                            if __xar_case_k == sym("x") {
                                if al_truthy(&(ld0)) {
                                    sym("ldp-off")
                                } else {
                                    sym("stp-off")
                                }
                            } else if __xar_case_k == sym("d") {
                                if al_truthy(&(ld0)) {
                                    sym("ldp-d-off")
                                } else {
                                    sym("stp-d-off")
                                }
                            } else {
                                if al_truthy(&(ld0)) {
                                    sym("ldp-q-off")
                                } else {
                                    sym("stp-q-off")
                                }
                            }
                        };
                        vec![pop, rlo, rhi, rn0, q]
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Check whether `mid` is a pure GPR-only non-branch non-flag non-memory instruction safe to slide across a load/store.
pub fn xa_be_a64_peep_pure_reg_mid_p(mid: Val) -> Val {
    let op = head(mid);
    let __xar_case_k = op;
    if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("movk") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("mul") || __xar_case_k == sym("madd") || __xar_case_k == sym("msub") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("clz") || __xar_case_k == sym("rbit") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") {
        ((nth(1, mid) < 31) && (!(nth(1, mid) == 29)))
    } else {
        None
    }
}

/// Check whether pure register op `mid` reads GPR `r`.
pub fn xa_be_a64_peep_mid_reads_p(mid: Val, r: Val) -> Val {
    let op = head(mid);
    let __xar_case_k = op;
    if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") {
        None
    } else if __xar_case_k == sym("movk") {
        (nth(1, mid) == r)
    } else if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("clz") || __xar_case_k == sym("rbit") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") {
        (nth(2, mid) == r)
    } else if __xar_case_k == sym("madd") || __xar_case_k == sym("msub") {
        ((nth(2, mid) == r) || ((nth(3, mid) == r) || (nth(4, mid) == r)))
    } else {
        ((nth(2, mid) == r) || (nth(3, mid) == r))
    }
}

/// A pure register instruction can cross a load/store only if it preserves the base and transferred value.
// local
fn xa_be_a64_peep_mem_cross_p(mem: Val, mid: Val) -> Val {
    let d = head(tail(mid));
    let r = nth(2, mem);
    (
        (!(d == nth(3, mem))) &&
        (
            (!(al_eq(head(mem), sym("x")))) ||
            (
                (!(d == r)) &&
                ((!(al_truthy(&(nth(1, mem))))) || (!(al_truthy(&(xa_be_a64_peep_mid_reads_p(mid, r))))))
            )
        )
    )
}

/// Describe an `x29`-based private frame load/store as `(is-ld off width r1 r2 rcls)`, or nil for other ops.
// local
fn xa_be_a64_peep_fp_mid_info(ins: Val) -> Val {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") {
        if (nth(2, ins) == 29) {
            vec![true, nth(3, ins), 8, nth(1, ins), -1, sym("x")]
        } else {
            None
        }
    } else if __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") {
        if (nth(2, ins) == 29) {
            vec![None, nth(3, ins), 8, nth(1, ins), -1, sym("x")]
        } else {
            None
        }
    } else if __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") {
        if (nth(2, ins) == 29) {
            vec![true, nth(3, ins), 4, nth(1, ins), -1, sym("x")]
        } else {
            None
        }
    } else if __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") {
        if (nth(2, ins) == 29) {
            vec![None, nth(3, ins), 4, nth(1, ins), -1, sym("x")]
        } else {
            None
        }
    } else if __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") {
        if (nth(2, ins) == 29) {
            vec![true, nth(3, ins), 2, nth(1, ins), -1, sym("x")]
        } else {
            None
        }
    } else if __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") {
        if (nth(2, ins) == 29) {
            vec![None, nth(3, ins), 2, nth(1, ins), -1, sym("x")]
        } else {
            None
        }
    } else if __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") {
        if (nth(2, ins) == 29) {
            vec![true, nth(3, ins), 1, nth(1, ins), -1, sym("x")]
        } else {
            None
        }
    } else if __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") {
        if (nth(2, ins) == 29) {
            vec![None, nth(3, ins), 1, nth(1, ins), -1, sym("x")]
        } else {
            None
        }
    } else if __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") {
        if (nth(2, ins) == 29) {
            vec![true, nth(3, ins), 8, nth(1, ins), -1, sym("f")]
        } else {
            None
        }
    } else if __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") {
        if (nth(2, ins) == 29) {
            vec![None, nth(3, ins), 8, nth(1, ins), -1, sym("f")]
        } else {
            None
        }
    } else if __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") {
        if (nth(2, ins) == 29) {
            vec![true, nth(3, ins), 4, nth(1, ins), -1, sym("f")]
        } else {
            None
        }
    } else if __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-s") {
        if (nth(2, ins) == 29) {
            vec![None, nth(3, ins), 4, nth(1, ins), -1, sym("f")]
        } else {
            None
        }
    } else if __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") {
        if (nth(2, ins) == 29) {
            vec![true, nth(3, ins), 16, nth(1, ins), -1, sym("f")]
        } else {
            None
        }
    } else if __xar_case_k == sym("str-q") || __xar_case_k == sym("stur-q") {
        if (nth(2, ins) == 29) {
            vec![None, nth(3, ins), 16, nth(1, ins), -1, sym("f")]
        } else {
            None
        }
    } else if __xar_case_k == sym("ldp-off") {
        if (nth(3, ins) == 29) {
            vec![true, al_wrap((nth(4, ins) * 8)), 16, nth(1, ins), nth(2, ins), sym("x")]
        } else {
            None
        }
    } else if __xar_case_k == sym("stp-off") {
        if (nth(3, ins) == 29) {
            vec![None, al_wrap((nth(4, ins) * 8)), 16, nth(1, ins), nth(2, ins), sym("x")]
        } else {
            None
        }
    } else if __xar_case_k == sym("ldp-d-off") {
        if (nth(3, ins) == 29) {
            vec![true, al_wrap((nth(4, ins) * 8)), 16, nth(1, ins), nth(2, ins), sym("f")]
        } else {
            None
        }
    } else if __xar_case_k == sym("stp-d-off") {
        if (nth(3, ins) == 29) {
            vec![None, al_wrap((nth(4, ins) * 8)), 16, nth(1, ins), nth(2, ins), sym("f")]
        } else {
            None
        }
    } else if __xar_case_k == sym("ldp-q-off") {
        if (nth(3, ins) == 29) {
            vec![true, al_wrap((nth(4, ins) * 16)), 32, nth(1, ins), nth(2, ins), sym("f")]
        } else {
            None
        }
    } else if __xar_case_k == sym("stp-q-off") {
        if (nth(3, ins) == 29) {
            vec![None, al_wrap((nth(4, ins) * 16)), 32, nth(1, ins), nth(2, ins), sym("f")]
        } else {
            None
        }
    } else {
        None
    }
}

/// True when `mid` is safe to slide across a load/store in `mem` (either a pure reg op or a strictly disjoint `[x29]` access).
// local
fn xa_be_a64_peep_mid_can_cross_p(mem: Val, mid: Val) -> Val {
    if al_truthy(&(xa_be_a64_peep_pure_reg_mid_p(mid))) {
        xa_be_a64_peep_mem_cross_p(mem, mid)
    } else if (nth(3, mem) == 29) {
        let fi = xa_be_a64_peep_fp_mid_info(mid);
        if fi.is_none() {
            None
        } else {
            let o0 = nth(4, mem);
            let sz0 = nth(5, mem);
            let mld = nth(0, fi);
            let mo = nth(1, fi);
            let mw = nth(2, fi);
            let mr1 = nth(3, fi);
            let mr2 = nth(4, fi);
            let mk = nth(5, fi);
            let k0 = (if al_eq(nth(0, mem), sym("x")) { sym("x") } else { sym("f") });
            let ld0 = nth(1, mem);
            let rt0 = nth(2, mem);
            if ((al_wrap((o0 + sz0)) <= mo) || (al_wrap((mo + mw)) <= o0)) {
                if ((!al_truthy(&(ld0))) || (!(al_eq(k0, sym("x")))) || (!(rt0 == 29))) {
                    if ((!al_truthy(&(mld))) || (!(al_eq(mk, sym("x")))) || ((!(mr1 == 29)) && (!(mr2 == 29)))) {
                        if (!(al_eq(k0, mk))) {
                            true
                        } else {
                            if al_truthy(&(ld0)) {
                                ((!(rt0 == mr1)) && (!(rt0 == mr2)))
                            } else {
                                ((!al_truthy(&(mld))) || ((!(rt0 == mr1)) && (!(rt0 == mr2))))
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
        }
    } else {
        None
    }
}

/// True when `mid` can potentially be crossed by `m0` (pure GPR op or disjoint `[x29]` access when `m0` is `[x29]`).
// local
fn xa_be_a64_peep_mid_cand_p(m0: Val, mid: Val) -> Val {
    al_or(
        xa_be_a64_peep_pure_reg_mid_p(mid),
        || ((nth(3, m0) == 29) && (!xa_be_a64_peep_fp_mid_info(mid).is_none()))
    )
}

/// Pair across one middle instruction, sinking the first op if possible. Return (suffix . replacement).
// local
fn xa_be_a64_peep_pair_over_one(i0: Val, m0: Val, r1: Val) -> Val {
    let mid = head(r1);
    let i2 = head(tail(r1));
    let p = xa_be_a64_peep_try_pair_ldst(i0, i2);
    if p.is_none() {
        None
    } else if al_truthy(&(xa_be_a64_peep_mid_can_cross_p(m0, mid))) {
        cons(tail(tail(r1)), vec![mid, p])
    } else if al_truthy(&(xa_be_a64_peep_mid_can_cross_p(xa_be_a64_peep_mem_info(i2), mid))) {
        cons(tail(tail(r1)), vec![p, mid])
    } else {
        None
    }
}

/// Pair across two middle instructions without swapping the two middle instructions.
// local
fn xa_be_a64_peep_pair_over_two(i0: Val, m0: Val, mid0: Val, r2: Val) -> Val {
    let mid1 = head(r2);
    let i3 = head(tail(r2));
    let p = xa_be_a64_peep_try_pair_ldst(i0, i3);
    if p.is_none() {
        None
    } else {
        let sink0 = xa_be_a64_peep_mid_can_cross_p(m0, mid0);
        let m3 = xa_be_a64_peep_mem_info(i3);
        if (al_truthy(&(sink0)) && al_truthy(&(xa_be_a64_peep_mid_can_cross_p(m0, mid1)))) {
            cons(tail(tail(r2)), vec![mid0, mid1, p])
        } else if (al_truthy(&(sink0)) && al_truthy(&(xa_be_a64_peep_mid_can_cross_p(m3, mid1)))) {
            cons(tail(tail(r2)), vec![mid0, p, mid1])
        } else if (al_truthy(&(xa_be_a64_peep_mid_can_cross_p(m3, mid0))) &&
            al_truthy(&(xa_be_a64_peep_mid_can_cross_p(m3, mid1)))) {
            cons(tail(tail(r2)), vec![p, mid0, mid1])
        } else {
            None
        }
    }
}

/// Pair across three middle instructions without reordering the middle instructions.
// local
fn xa_be_a64_peep_pair_over_three(i0: Val, m0: Val, mid0: Val, mid1: Val, r3: Val) -> Val {
    let mid2 = head(r3);
    let i4 = head(tail(r3));
    let p = xa_be_a64_peep_try_pair_ldst(i0, i4);
    if p.is_none() {
        None
    } else {
        let s0 = xa_be_a64_peep_mid_can_cross_p(m0, mid0);
        let s1 = (if al_truthy(&(s0)) { xa_be_a64_peep_mid_can_cross_p(m0, mid1) } else { None });
        let s2 = (if al_truthy(&(s1)) { xa_be_a64_peep_mid_can_cross_p(m0, mid2) } else { None });
        let m4 = xa_be_a64_peep_mem_info(i4);
        let h2 = xa_be_a64_peep_mid_can_cross_p(m4, mid2);
        let h1 = (if al_truthy(&(h2)) { xa_be_a64_peep_mid_can_cross_p(m4, mid1) } else { None });
        let h0 = (if al_truthy(&(h1)) { xa_be_a64_peep_mid_can_cross_p(m4, mid0) } else { None });
        if al_truthy(&(s2)) {
            cons(tail(tail(r3)), vec![mid0, mid1, mid2, p])
        } else if (al_truthy(&(s1)) && al_truthy(&(h2))) {
            cons(tail(tail(r3)), vec![mid0, mid1, p, mid2])
        } else if (al_truthy(&(s0)) && al_truthy(&(h1))) {
            cons(tail(tail(r3)), vec![mid0, p, mid1, mid2])
        } else if al_truthy(&(h0)) {
            cons(tail(tail(r3)), vec![p, mid0, mid1, mid2])
        } else {
            None
        }
    }
}

/// Detect a 4-instruction `x16` 16-byte copy between disjoint `x28`/`x29` bases (`ldr/ldur x16; str/stur x16` x2)
/// and fuse it into `ldp-off 16 17` + `stp-off 16 17` when `x17` is proven dead in the suffix.
// local
fn xa_be_a64_peep_pair_copy16(xs: Val, x17_ok: Val) -> Val {
    if ((!al_truthy(&(x17_ok))) ||
        (!(pairp(xs) && pairp(tail(xs)) && pairp(tail(tail(xs))) && pairp(tail(tail(tail(xs))))))) {
        None
    } else {
        let i0 = nth(0, xs);
        let i1 = nth(1, xs);
        let i2 = nth(2, xs);
        let i3 = nth(3, xs);
        let m0 = xa_be_a64_peep_mem_info(i0);
        let m1 = xa_be_a64_peep_mem_info(i1);
        let m2 = xa_be_a64_peep_mem_info(i2);
        let m3 = xa_be_a64_peep_mem_info(i3);
        if ((!m0.is_none()) &&
            (!m1.is_none()) &&
            (!m2.is_none()) &&
            (!m3.is_none()) &&
            al_eq(nth(0, m0), sym("x")) &&
            al_truthy(&(nth(1, m0))) &&
            (nth(2, m0) == 16) &&
            al_eq(nth(0, m1), sym("x")) &&
            (!(al_truthy(&(nth(1, m1))))) &&
            (nth(2, m1) == 16) &&
            al_eq(nth(0, m2), sym("x")) &&
            al_truthy(&(nth(1, m2))) &&
            (nth(2, m2) == 16) &&
            al_eq(nth(0, m3), sym("x")) &&
            (!(al_truthy(&(nth(1, m3))))) &&
            (nth(2, m3) == 16) &&
            (nth(3, m0) == nth(3, m2)) &&
            (nth(3, m1) == nth(3, m3)) &&
            (((nth(3, m0) == 28) && (nth(3, m1) == 29)) ||
                ((nth(3, m0) == 29) && (nth(3, m1) == 28)) ||
                ((nth(3, m0) == 29) &&
                    (nth(3, m1) == 29) &&
                    (!(nth(4, m0) == nth(4, m1))) &&
                    (!(nth(4, m0) == nth(4, m3))) &&
                    (!(nth(4, m2) == nth(4, m1))) &&
                    (!(nth(4, m2) == nth(4, m3)))))) {
            let s0 = nth(4, m0);
            let s1 = nth(4, m2);
            let d0 = nth(4, m1);
            let d1 = nth(4, m3);
            let sfwd = (s1 == al_wrap((s0 + 8)));
            let srev = ((!al_truthy(&(sfwd))) && (s0 == al_wrap((s1 + 8))));
            let dfwd = (d1 == al_wrap((d0 + 8)));
            let drev = ((!al_truthy(&(dfwd))) && (d0 == al_wrap((d1 + 8))));
            let tail_2 = tail(tail(tail(tail(xs))));
            if ((al_truthy(&(sfwd)) || al_truthy(&(srev))) &&
                (al_truthy(&(dfwd)) || al_truthy(&(drev))) &&
                al_truthy(&(xa_be_a64_peep_gpr_dead_in_p(tail_2, 16, 8))) &&
                al_truthy(&(xa_be_a64_peep_gpr_dead_in_p(tail_2, 17, 8)))) {
                let slo = (if al_truthy(&(sfwd)) { s0 } else { s1 });
                let dlo = (if al_truthy(&(dfwd)) { d0 } else { d1 });
                let sq = (if (al_mod(slo, 8) == 0) { al_div(slo, 8) } else { 999 });
                let dq = (if (al_mod(dlo, 8) == 0) { al_div(dlo, 8) } else { 999 });
                if ((sq >= -64) &&
                    (sq <= 63) &&
                    (dq >= -64) &&
                    (dq <= 63) &&
                    ((!(nth(3, m1) == 28)) || (dlo >= 232))) {
                    let lr0 = (if al_truthy(&(sfwd)) { 16 } else { 17 });
                    let lr1 = (if al_truthy(&(sfwd)) { 17 } else { 16 });
                    let sr0 = (if al_truthy(&(dfwd)) { 16 } else { 17 });
                    let sr1 = (if al_truthy(&(dfwd)) { 17 } else { 16 });
                    cons(
                        tail_2,
                        vec![vec![sym("ldp-off"), lr0, lr1, nth(3, m0), sq], vec![sym("stp-off"), sr0, sr1, nth(3, m1), dq]]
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
    }
}

/// Prefer the nearest pair; never cross a label, branch, flag op, or potentially aliasing memory access.
/// When `fp-only` is true (functions with volatile ops), pair only `x29` frame accesses so MMIO ops never merge.
// local
fn xa_be_a64_peep_pair_at(xs: Val, fp_only: Val, x17_ok: Val) -> Val {
    let i0 = head(xs);
    let m0 = xa_be_a64_peep_mem_info(i0);
    let r1 = tail(xs);
    if (m0.is_none() || r1.is_none() || (al_truthy(&(fp_only)) && (!(nth(3, m0) == 29)))) {
        None
    } else {
        let i1 = head(r1);
        let r2 = tail(r1);
        let p = xa_be_a64_peep_try_pair_ldst(i0, i1);
        if al_truthy(&(p)) {
            cons(r2, vec![p])
        } else if ((!al_truthy(&(fp_only))) && al_truthy(&(xa_be_a64_peep_pair_copy16(xs, x17_ok)))) {
            xa_be_a64_peep_pair_copy16(xs, x17_ok)
        } else if (pairp(r2) && al_truthy(&(xa_be_a64_peep_mid_cand_p(m0, i1)))) {
            al_or(
                xa_be_a64_peep_pair_over_one(i0, m0, r1),
                || if pairp(tail(r2)) {
                    if al_truthy(&(xa_be_a64_peep_mid_cand_p(m0, head(r2)))) {
                        al_or(
                            xa_be_a64_peep_pair_over_two(i0, m0, i1, r2),
                            || if pairp(tail(tail(r2))) {
                                if al_truthy(&(xa_be_a64_peep_mid_cand_p(m0, head(tail(r2))))) {
                                    xa_be_a64_peep_pair_over_three(i0, m0, i1, head(r2), tail(r2))
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        )
                    } else {
                        None
                    }
                } else {
                    None
                }
            )
        } else {
            None
        }
    }
}

/// Scan for the first pair so pair-free functions can retain their original list.
// local
fn xa_be_a64_peep_has_pair_p(xs: Val, fp_only: Val, x17_ok: Val) -> Val {
    if pairp(xs) {
        if pairp(tail(xs)) {
            al_or(
                xa_be_a64_peep_pair_at(xs, fp_only, x17_ok),
                || xa_be_a64_peep_has_pair_p(tail(xs), fp_only, x17_ok)
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// True when `xs` holds any register-offset 128-bit NEON load or store (`ldr-rq` / `str-rq`).
// local
fn xa_be_a64_peep_has_rq_p(xs: Val) -> Val {
    if pairp(xs) {
        if al_eq(head(head(xs)), sym("ldr-rq")) {
            true
        } else {
            (if al_eq(head(head(xs)), sym("str-rq")) { true } else { xa_be_a64_peep_has_rq_p(tail(xs)) })
        }
    } else {
        None
    }
}

/// Remove all entries of `add16-m` whose key or value equals overwritten GPR `r`.
// local
fn xa_be_a64_peep_a16_kill(ks: Val, r: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else if ((head(ks) == r) || (m.get(head(ks)) == r)) {
        xa_be_a64_peep_a16_kill(tail(ks), r, map_del(m, head(ks)))
    } else {
        xa_be_a64_peep_a16_kill(tail(ks), r, m)
    }
}

/// Advance the per-block `rd -> rn` (`rd == rn + 16`) map across one instruction `ins`.
// local
fn xa_be_a64_peep_a16_step(ins: Val, m: Val) -> Val {
    let op = head(ins);
    if (al_eq(op, sym("add-i")) && (nth(3, ins) == 16)) {
        let rd = nth(1, ins);
        let rn = nth(2, ins);
        let m1 = xa_be_a64_peep_a16_kill(map_keys(m), rd, m);
        if ((rd < 28) &&
            (rn < 28) &&
            (!(rd == rn)) &&
            (!(rd == 16)) &&
            (!(rn == 16)) &&
            (!(rd == 17)) &&
            (!(rn == 17))) {
            map_put(m1, rd, rn)
        } else {
            m1
        }
    } else if al_truthy(&(xa_be_a64_peep_single_gpr_def_p(op))) {
        xa_be_a64_peep_a16_kill(map_keys(m), nth(1, ins), m)
    } else if al_eq(op, sym("ldp-off")) {
        let m1 = xa_be_a64_peep_a16_kill(map_keys(m), nth(1, ins), m);
        xa_be_a64_peep_a16_kill(map_keys(m1), nth(2, ins), m1)
    } else if al_eq(op, sym("ldp-post")) {
        let m1 = xa_be_a64_peep_a16_kill(map_keys(m), nth(1, ins), m);
        let m2 = xa_be_a64_peep_a16_kill(map_keys(m1), nth(2, ins), m1);
        xa_be_a64_peep_a16_kill(map_keys(m2), nth(3, ins), m2)
    } else if al_eq(op, sym("stp-pre")) {
        xa_be_a64_peep_a16_kill(map_keys(m), nth(3, ins), m)
    } else if al_truthy(&({
        let __xar_case_k = op;
        if __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("ldp-q-off") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-q") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("str-rq") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("v-add") || __xar_case_k == sym("v-sub") || __xar_case_k == sym("v-mul") || __xar_case_k == sym("v-mla") || __xar_case_k == sym("v-smin") || __xar_case_k == sym("v-smax") || __xar_case_k == sym("v-cmeq") || __xar_case_k == sym("v-cmgt") || __xar_case_k == sym("v-fadd") || __xar_case_k == sym("v-fsub") || __xar_case_k == sym("v-fmul") || __xar_case_k == sym("v-fdiv") || __xar_case_k == sym("v-fsqrt") || __xar_case_k == sym("v-fmla") || __xar_case_k == sym("v-fmls") || __xar_case_k == sym("v-fcmeq") || __xar_case_k == sym("v-fcmgt") || __xar_case_k == sym("v-orr") || __xar_case_k == sym("v-and") || __xar_case_k == sym("v-eor") || __xar_case_k == sym("v-bsl") || __xar_case_k == sym("v-mov") || __xar_case_k == sym("v-movi0") || __xar_case_k == sym("v-dup-elt") || __xar_case_k == sym("v-dup-gpr") || __xar_case_k == sym("v-dup-s") || __xar_case_k == sym("v-dup-d") || __xar_case_k == sym("v-fcvtl") || __xar_case_k == sym("v-fcvtl2") || __xar_case_k == sym("v-sxtl") || __xar_case_k == sym("v-ushr") || __xar_case_k == sym("v-usra") || __xar_case_k == sym("v-addv") || __xar_case_k == sym("v-sminv") || __xar_case_k == sym("v-smaxv") || __xar_case_k == sym("v-addp-d") || __xar_case_k == sym("v-faddp-d") || __xar_case_k == sym("fadd-d") || __xar_case_k == sym("fsub-d") || __xar_case_k == sym("fmul-d") || __xar_case_k == sym("fdiv-d") || __xar_case_k == sym("fsqrt-d") || __xar_case_k == sym("fadd-s") || __xar_case_k == sym("fsub-s") || __xar_case_k == sym("fmul-s") || __xar_case_k == sym("fdiv-s") || __xar_case_k == sym("fsqrt-s") || __xar_case_k == sym("fmov-dd") || __xar_case_k == sym("fmov-ss") || __xar_case_k == sym("fcvt-ds") || __xar_case_k == sym("fcvt-sd") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmp-i12") || __xar_case_k == sym("cmn-i12") || __xar_case_k == sym("tst-r") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fcmp-s") {
            true
        } else {
            None
        }
    })) {
        m
    } else {
        HashMap::new()
    }
}

/// Pair adjacent `ldr-rq`/`str-rq` at `[rn, rm0]` and `[rn, rm0 + 16]` into `add-r x16, rn, rm0` + `ldp-q-off`/`stp-q-off`.
// local
fn xa_be_a64_peep_try_pair_rq(i0: Val, i1: Val, a16: Val) -> Val {
    let op0 = head(i0);
    let op1 = head(i1);
    if (!(al_eq(op0, op1) &&
        (al_eq(op0, sym("ldr-rq")) || al_eq(op0, sym("str-rq"))) &&
        (nth(4, i0) == 0) &&
        (nth(4, i1) == 0))) {
        None
    } else {
        let ld_p = al_eq(op0, sym("ldr-rq"));
        let rt0 = nth(1, i0);
        let rn0 = nth(2, i0);
        let rm0 = nth(3, i0);
        let rt1 = nth(1, i1);
        let rn1 = nth(2, i1);
        let rm1 = nth(3, i1);
        let fwd = (a16.contains_key(rm1) && (a16.get(rm1) == rm0));
        let rev = ((!al_truthy(&(fwd))) && (a16.contains_key(rm0) && (a16.get(rm0) == rm1)));
        let boff = (if al_truthy(&(fwd)) { rm0 } else { rm1 });
        let rlo = (if al_truthy(&(fwd)) { rt0 } else { rt1 });
        let rhi = (if al_truthy(&(fwd)) { rt1 } else { rt0 });
        if ((al_truthy(&(fwd)) || al_truthy(&(rev))) &&
            (rn0 == rn1) &&
            (rn0 < 28) &&
            (!(rn0 == 16)) &&
            (!(rn0 == 17)) &&
            (boff < 28) &&
            (!(boff == 16)) &&
            (!(boff == 17)) &&
            ((!al_truthy(&(ld_p))) || (!(rt0 == rt1)))) {
            vec![
                vec![sym("add-r"), 16, rn0, boff],
                vec![(if al_truthy(&(ld_p)) { sym("ldp-q-off") } else { sym("stp-q-off") }), rlo, rhi, 16, 0]
            ]
        } else {
            None
        }
    }
}

/// Linear peephole loop pairing contiguous `ldr-rq`/`str-rq` pairs via `a16` (`rd -> rn` for `rd = rn + 16`),
/// only when scratch `x16` is proven dead in the suffix (never clobbering live `x16`).
// local
fn xa_be_a64_peep_pair_rq_loop(xs: Val, a16: Val, x16_ok: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let i0 = head(xs);
        let r1 = tail(xs);
        let tail_2 = (if pairp(r1) { tail(r1) } else { None });
        let pr = if (pairp(r1) &&
                (al_truthy(&(xa_be_a64_peep_gpr_dead_in_p(tail_2, 16, 16))) ||
                    al_truthy(&(xa_be_a64_peep_x16_dead_tail_p(tail_2, x16_ok, 16))))) {
            xa_be_a64_peep_try_pair_rq(i0, head(r1), a16)
        } else {
            None
        };
        if (!pr.is_none()) {
            xa_be_a64_peep_pair_rq_loop(tail_2, a16, x16_ok, xa_rev_prepend(pr, acc))
        } else {
            xa_be_a64_peep_pair_rq_loop(r1, xa_be_a64_peep_a16_step(i0, a16), x16_ok, cons(i0, acc))
        }
    }
}

/// True when `ins` is safe to cross while scanning straight-line prologue stores for a dead-init `[x29, off]` overwrite.
// local
fn xa_be_a64_peep_fpinit_cross_p(ins: Val, off: Val) -> Val {
    let op = head(ins);
    if (al_eq(op, sym("lbl")) ||
        al_eq(op, sym("b")) ||
        al_eq(op, sym("b-far")) ||
        al_eq(op, sym("bcond")) ||
        al_eq(op, sym("bcond-far")) ||
        al_eq(op, sym("cbz")) ||
        al_eq(op, sym("cbnz")) ||
        al_eq(op, sym("cbz-far")) ||
        al_eq(op, sym("cbnz-far")) ||
        al_eq(op, sym("tbz")) ||
        al_eq(op, sym("tbnz")) ||
        al_eq(op, sym("tbz-far")) ||
        al_eq(op, sym("tbnz-far")) ||
        al_eq(op, sym("bl")) ||
        al_eq(op, sym("blr")) ||
        al_eq(op, sym("br")) ||
        al_eq(op, sym("ret")) ||
        al_eq(op, sym("brk")) ||
        al_eq(op, sym("svc"))) {
        None
    } else if al_eq(op, sym("stp-off")) {
        if (nth(3, ins) == 29) {
            {
                let o = al_wrap((nth(4, ins) * 8));
                ((al_wrap((o + 16)) <= off) || (al_wrap((off + 8)) <= o))
            }
        } else {
            None
        }
    } else if (al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) {
        if (nth(2, ins) == 29) {
            {
                let o = nth(3, ins);
                ((al_wrap((o + 8)) <= off) || (al_wrap((off + 8)) <= o))
            }
        } else {
            None
        }
    } else if (al_eq(op, sym("ldur-x")) || al_eq(op, sym("ldr-x"))) {
        if (nth(2, ins) == 29) {
            if (!(nth(1, ins) == 29)) {
                {
                    let o = nth(3, ins);
                    ((al_wrap((o + 8)) <= off) || (al_wrap((off + 8)) <= o))
                }
            } else {
                None
            }
        } else {
            None
        }
    } else if al_eq(op, sym("ldp-off")) {
        if (nth(3, ins) == 29) {
            if (!(nth(1, ins) == 29)) {
                if (!(nth(2, ins) == 29)) {
                    {
                        let o = al_wrap((nth(4, ins) * 8));
                        ((al_wrap((o + 16)) <= off) || (al_wrap((off + 8)) <= o))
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
    } else if al_truthy(&(xa_be_a64_peep_pure_reg_mid_p(ins))) {
        (!(nth(1, ins) == 29))
    } else {
        None
    }
}

/// Scan up to `fuel` straight-line instructions after a prologue `stp-off` for an overwriting `stur-x`/`str-x` at `[x29, off]`
/// whose stored reg `rv` was not written along the way; returns `(rv . rest-without-store)` or nil.
// local
fn xa_be_a64_peep_fpinit_find(xs: Val, off: Val, fuel: Val, written_m: Val, pref_rev: Val) -> Val {
    if (xs.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) &&
            (nth(2, ins) == 29) &&
            (nth(3, ins) == off) &&
            al_truthy(&({
                let rv = nth(1, ins);
                ((rv >= 0) && ((rv <= 31) && ((!(rv == 29)) && (!written_m.contains_key(rv)))))
            }))) {
            cons(nth(1, ins), xa_rev_prepend(pref_rev, tail(xs)))
        } else if al_truthy(&(xa_be_a64_peep_fpinit_cross_p(ins, off))) {
            let wm1 = (if al_eq(op, sym("ldp-off")) { map_put(map_put(written_m, nth(1, ins), true), nth(2, ins), true) } else { (if (al_eq(op, sym("ldur-x")) ||
                al_eq(op, sym("ldr-x")) ||
                al_truthy(&(xa_be_a64_peep_single_gpr_def_p(op)))) { map_put(written_m, nth(1, ins), true) } else { written_m }) });
            xa_be_a64_peep_fpinit_find(tail(xs), off, al_wrap((fuel - 1)), wm1, cons(ins, pref_rev))
        } else {
            None
        }
    }
}

/// Fold straight-line dead nil-init `stp-off` halves (`x16` at `[x29, off]`, `off < -8`) directly with a subsequent
/// `stur-x`/`str-x rv, [x29, off]`, eliminating redundant prologue argument-spill stores before the first branch/call.
// local
fn xa_be_a64_peep_fold_dead_fp_init(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        let r1 = tail(xs);
        if (((!acc.is_none()) && al_eq(op, sym("lbl"))) ||
            al_eq(op, sym("b")) ||
            al_eq(op, sym("b-far")) ||
            al_eq(op, sym("bcond")) ||
            al_eq(op, sym("bcond-far")) ||
            al_eq(op, sym("cbz")) ||
            al_eq(op, sym("cbnz")) ||
            al_eq(op, sym("cbz-far")) ||
            al_eq(op, sym("cbnz-far")) ||
            al_eq(op, sym("tbz")) ||
            al_eq(op, sym("tbnz")) ||
            al_eq(op, sym("tbz-far")) ||
            al_eq(op, sym("tbnz-far")) ||
            al_eq(op, sym("bl")) ||
            al_eq(op, sym("blr")) ||
            al_eq(op, sym("br")) ||
            al_eq(op, sym("ret")) ||
            al_eq(op, sym("brk")) ||
            al_eq(op, sym("svc"))) {
            xa_rev_prepend(acc, xs)
        } else if (al_eq(op, sym("stp-off")) &&
            (nth(3, ins) == 29) &&
            ((nth(1, ins) == 16) || (nth(2, ins) == 16))) {
            let rt1 = nth(1, ins);
            let rt2 = nth(2, ins);
            let q = nth(4, ins);
            let o1 = al_wrap((q * 8));
            let o2 = al_wrap((o1 + 8));
            let h1 = if ((rt1 == 16) && (o1 < -8)) {
                xa_be_a64_peep_fpinit_find(r1, o1, 16, HashMap::new(), None)
            } else {
                None
            };
            let rt1n = (if h1.is_none() { rt1 } else { head(h1) });
            let r1a = (if h1.is_none() { r1 } else { tail(h1) });
            let h2 = if ((rt2 == 16) && (o2 < -8)) {
                xa_be_a64_peep_fpinit_find(r1a, o2, 16, HashMap::new(), None)
            } else {
                None
            };
            let rt2n = (if h2.is_none() { rt2 } else { head(h2) });
            let r1b = (if h2.is_none() { r1a } else { tail(h2) });
            if (h1.is_none() && h2.is_none()) {
                xa_be_a64_peep_fold_dead_fp_init(r1, cons(ins, acc))
            } else {
                xa_be_a64_peep_fold_dead_fp_init(r1b, cons(vec![sym("stp-off"), rt1n, rt2n, 29, q], acc))
            }
        } else {
            xa_be_a64_peep_fold_dead_fp_init(r1, cons(ins, acc))
        }
    }
}

/// True when `ins` is a pure framed-epilogue instruction immediately preceding `(ret)` eligible for tail-merging.
// local
fn xa_be_a64_peep_epi_op_p(ins: Val) -> Val {
    let op = head(ins);
    (
        (ins == vec![sym("str-x"), 31, 28, 224]) ||
        (
            (ins == vec![sym("mov-rr"), 31, 29]) ||
            (
                (ins == vec![sym("ldp-post"), 29, 30, 31, 2]) ||
                (
                    ((al_eq(op, sym("ldp-off")) || al_eq(op, sym("ldp-d-off"))) && (nth(3, ins) == 29)) ||
                    (
                        (
                            (
                                al_eq(op, sym("ldur-x")) ||
                                (al_eq(op, sym("ldr-x")) || (al_eq(op, sym("ldur-d")) || al_eq(op, sym("ldr-d"))))
                            ) &&
                            (nth(2, ins) == 29)
                        ) ||
                        (al_eq(op, sym("add-i")) && ((nth(1, ins) == 31) && (nth(2, ins) == 31)))
                    )
                )
            )
        )
    )
}

/// Extract pure framed-epilogue prefix immediately before `(ret)` from reversed prefix `rev-pref` (must start with `ldp-post`).
// local
fn xa_be_a64_peep_epi_take(rev_pref: Val, acc: Val, n: Val) -> Val {
    if (rev_pref.is_none() || (n >= 12) || (!al_truthy(&(xa_be_a64_peep_epi_op_p(head(rev_pref)))))) {
        cons(n, acc)
    } else {
        xa_be_a64_peep_epi_take(tail(rev_pref), cons(head(rev_pref), acc), al_wrap((n + 1)))
    }
}

/// True when `ins` is a tail-mergeable return or external tail-call terminator.
// local
fn xa_be_a64_peep_epi_term_p(ins: Val) -> Val {
    let op = head(ins);
    (
        al_eq(op, sym("ret")) ||
        (
            al_eq(op, sym("b")) &&
            (stringp(nth(1, ins)) && (!(al_truthy(&(xa_be_a64_peep_local_lbl_p(nth(1, ins)))))))
        )
    )
}

/// Extract a mergeable epilogue prefix immediately before `term` from reversed prefix `rev-pref`:
/// either `>= 3` pure framed-epilogue insns ending in `(ldp-post 29 30 31 2)`, OR `(adr-ldr-x 0 "rt_val_t") (str-x 31 28 224)` before `(ret)`.
// local
fn xa_be_a64_peep_epi_match(term: Val, rev_pref: Val) -> Val {
    if (pairp(rev_pref) && (head(rev_pref) == vec![sym("ldp-post"), 29, 30, 31, 2])) {
        let tk = xa_be_a64_peep_epi_take(rev_pref, None, 0);
        if (head(tk) >= 3) {
            cons(head(tk), cons(term, tail(tk)))
        } else {
            None
        }
    } else if (al_eq(head(term), sym("ret")) &&
        pairp(rev_pref) &&
        (head(rev_pref) == vec![sym("str-x"), 31, 28, 224]) &&
        pairp(tail(rev_pref)) &&
        (head(tail(rev_pref)) == vec![sym("adr-ldr-x"), 0, "rt_val_t"])) {
        cons(2, vec![term, vec![sym("adr-ldr-x"), 0, "rt_val_t"], vec![sym("str-x"), 31, 28, 224]])
    } else {
        None
    }
}

/// Scan `xs` to collect existing label names, framed-call/restore indicator, and occurrence counts of mergeable epilogues.
// local
fn xa_be_a64_peep_epi_scan(xs: Val, rev_pref: Val, lbls_m: Val, cnt_m: Val, framed_p: Val) -> Val {
    if xs.is_none() {
        vec![lbls_m, cnt_m, framed_p]
    } else {
        let ins = head(xs);
        let op = head(ins);
        if al_eq(op, sym("lbl")) {
            xa_be_a64_peep_epi_scan(tail(xs), None, map_put(lbls_m, nth(1, ins), true), cnt_m, framed_p)
        } else if al_truthy(&(xa_be_a64_peep_epi_term_p(ins))) {
            let mt = xa_be_a64_peep_epi_match(ins, rev_pref);
            let cm1 = if mt.is_none() {
                cnt_m
            } else {
                {
                    let key = tail(mt);
                    map_put(cnt_m, key, al_wrap(({
                        let v = cnt_m.get(key);
                        if v.is_none() {
                            0
                        } else {
                            v
                        }
                    } + 1)))
                }
            };
            xa_be_a64_peep_epi_scan(tail(xs), None, lbls_m, cm1, framed_p)
        } else {
            let fp1 = if al_truthy(&(framed_p)) {
                framed_p
            } else {
                (
                    al_eq(op, sym("bl")) ||
                    (
                        al_eq(op, sym("blr")) ||
                        (
                            ((al_eq(op, sym("ldp-off")) || al_eq(op, sym("ldp-d-off"))) && (nth(3, ins) == 29)) ||
                            ((al_eq(op, sym("ldur-x")) || al_eq(op, sym("ldr-x"))) && (nth(2, ins) == 29))
                        )
                    )
                )
            };
            xa_be_a64_peep_epi_scan(tail(xs), cons(ins, rev_pref), lbls_m, cnt_m, fp1)
        }
    }
}

/// Pick a collision-free module-unique local `.Ltm_<fn>_<n>` label name absent from `lbls-m`.
// local
fn xa_be_a64_peep_epi_fresh_lbl(pfx: Val, lbls_m: Val, idx: Val) -> Val {
    let cand = concat(pfx, idx.to_string());
    if lbls_m.contains_key(cand) {
        xa_be_a64_peep_epi_fresh_lbl(pfx, lbls_m, al_wrap((idx + 1)))
    } else {
        cons(cand, al_wrap((idx + 1)))
    }
}

/// Drop `n` elements from the front of `xs`.
// local
fn xa_be_a64_peep_drop_n(xs: Val, n: Val) -> Val {
    if ((n <= 0) || xs.is_none()) {
        xs
    } else {
        xa_be_a64_peep_drop_n(tail(xs), al_wrap((n - 1)))
    }
}

/// Rewrite duplicate framed return/tail-call epilogues and `rt_val_t` return tails to branch to the first labeled occurrence.
// local
fn xa_be_a64_peep_epi_rw(xs: Val, pfx: Val, lbls_m: Val, cnt_m: Val, assigned_m: Val, idx: Val, acc: Val, chg: Val) -> Val {
    if xs.is_none() {
        cons(chg, reverse(acc))
    } else {
        let ins = head(xs);
        if al_truthy(&(xa_be_a64_peep_epi_term_p(ins))) {
            let mt = xa_be_a64_peep_epi_match(ins, acc);
            let cnt = (if mt.is_none() { None } else { cnt_m.get(tail(mt)) });
            if ((!cnt.is_none()) && (cnt >= 2)) {
                let n = head(mt);
                let key = tail(mt);
                let seq = tail(key);
                let base_acc = xa_be_a64_peep_drop_n(acc, n);
                let hit = assigned_m.get(key);
                if hit.is_none() {
                    let fr = xa_be_a64_peep_epi_fresh_lbl(pfx, lbls_m, idx);
                    let lbl = head(fr);
                    let acc1 = cons(ins, xa_rev_prepend(seq, cons(vec![sym("lbl"), lbl], base_acc)));
                    xa_be_a64_peep_epi_rw(tail(xs), pfx, map_put(lbls_m, lbl, true), cnt_m, map_put(assigned_m, key, lbl), tail(fr), acc1, true)
                } else {
                    xa_be_a64_peep_epi_rw(tail(xs), pfx, lbls_m, cnt_m, assigned_m, idx, cons(vec![sym("b"), hit], base_acc), true)
                }
            } else {
                xa_be_a64_peep_epi_rw(tail(xs), pfx, lbls_m, cnt_m, assigned_m, idx, cons(ins, acc), chg)
            }
        } else {
            xa_be_a64_peep_epi_rw(tail(xs), pfx, lbls_m, cnt_m, assigned_m, idx, cons(ins, acc), chg)
        }
    }
}

/// Tail-merge identical framed return/tail-call epilogues and `rt_val_t` return tails inside functions,
/// then thread jump stubs and strip orphaned unreachable `(lbl L) (b .Ltm_...)` stubs.
// local
fn xa_be_a64_peep_merge_epilogues(xs: Val) -> Val {
    if ((!(pairp(xs) && al_eq(head(head(xs)), sym("lbl")) && stringp(head(tail(head(xs)))))) ||
        al_truthy(&(xa_be_a64_str_pfx_p(head(tail(head(xs))), "__xat_")))) {
        xs
    } else {
        let sc = xa_be_a64_peep_epi_scan(xs, None, HashMap::new(), HashMap::new(), None);
        let lbls_m = nth(0, sc);
        let cnt_m = nth(1, sc);
        if (cnt_m.len() == 0) {
            xs
        } else {
            let pfx = concat(".Ltm_", concat(head(tail(head(xs))), "_"));
            let rw = xa_be_a64_peep_epi_rw(xs, pfx, lbls_m, cnt_m, HashMap::new(), 0, None, None);
            if al_truthy(&(head(rw))) {
                xa_be_a64_peep_strip_dead_blks(xa_be_a64_peep_thread_jmps(tail(rw)))
            } else {
                xs
            }
        }
    }
}

/// Linear post-peephole X/D/Q pairing across up to three pure-reg or disjoint `[x29]` ops (restricted to `x29` when `fp-only` is true).
/// Runs a second pass when pass 1 makes progress, folds dead prologue nil-init stores, and merges duplicate framed epilogues.
pub fn xa_be_a64_peep_pair_ldst_ex(xs: Val, acc: Val, fp_only: Val) -> Val {
    let x17_ok = ((!al_truthy(&(fp_only))) && (!(al_truthy(&(xa_be_a64_peep_reg_ue_p(xs, 17, None))))));
    let xs1 = if (acc.is_none() && (!(al_truthy(&(xa_be_a64_peep_has_pair_p(xs, fp_only, x17_ok)))))) {
        xs
    } else {
        xa_be_a64_peep_pair_ldst_loop(xs, acc, fp_only, x17_ok)
    };
    let xs2 = if ((!(al_eq(xs1, xs))) && al_truthy(&(xa_be_a64_peep_has_pair_p(xs1, fp_only, x17_ok)))) {
        xa_be_a64_peep_pair_ldst_loop(xs1, None, fp_only, x17_ok)
    } else {
        xs1
    };
    let xs3 = if ((!al_truthy(&(fp_only))) && al_truthy(&(xa_be_a64_peep_has_rq_p(xs2)))) {
        xa_be_a64_peep_pair_rq_loop(xs2, HashMap::new(), (!(al_truthy(&(xa_be_a64_peep_x16_ue_p(xs2, None))))), None)
    } else {
        xs2
    };
    let xs4 = if ((!al_truthy(&(fp_only))) && acc.is_none()) {
        xa_be_a64_peep_fold_dead_fp_init(xs3, None)
    } else {
        xs3
    };
    if ((!al_truthy(&(fp_only))) && acc.is_none()) {
        xa_be_a64_peep_merge_epilogues(xs4)
    } else {
        xs4
    }
}

/// Linear post-peephole X/D/Q pairing across up to two pure register ops.
pub fn xa_be_a64_peep_pair_ldst(xs: Val, acc: Val) -> Val {
    xa_be_a64_peep_pair_ldst_ex(xs, acc, None)
}

/// Emit each replacement in order and advance past its consumed instructions.
// local
fn xa_be_a64_peep_pair_ldst_loop(xs: Val, acc: Val, fp_only: Val, x17_ok: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let paired = xa_be_a64_peep_pair_at(xs, fp_only, x17_ok);
        if paired.is_none() {
            xa_be_a64_peep_pair_ldst_loop(tail(xs), cons(head(xs), acc), fp_only, x17_ok)
        } else {
            xa_be_a64_peep_pair_ldst_loop(head(paired), xa_rev_prepend(tail(paired), acc), fp_only, x17_ok)
        }
    }
}

/// Return true when opcode `op` defines a single GPR in operand slot 1.
pub fn xa_be_a64_peep_single_gpr_def_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("movk") || __xar_case_k == sym("add-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("adds-i12") || __xar_case_k == sym("subs-i12") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("udiv32") || __xar_case_k == sym("madd") || __xar_case_k == sym("msub") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("rbit") || __xar_case_k == sym("clz") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("cset") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("v-umov-d") || __xar_case_k == sym("v-smov-b") || __xar_case_k == sym("v-smov-h") || __xar_case_k == sym("v-smov-s") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") {
        true
    } else {
        None
    }
}

/// Clean up fallthrough b/cond-br or cond-br-over-b at the tail of acc immediately before label lbl.
pub fn xa_be_a64_peep_trim_acc_lbl(acc: Val, lbl: Val) -> Val {
    if acc.is_none() {
        acc
    } else {
        let p0 = head(acc);
        let op0 = head(p0);
        if (al_eq(op0, sym("b")) && (nth(1, p0) == lbl)) {
            xa_be_a64_peep_trim_acc_lbl(tail(acc), lbl)
        } else if ((al_eq(op0, sym("bcond")) ||
                al_eq(op0, sym("cbz")) ||
                al_eq(op0, sym("cbnz")) ||
                al_eq(op0, sym("tbz")) ||
                al_eq(op0, sym("tbnz"))) &&
            (xa_be_a64_peep_br_tgt(p0) == lbl)) {
            xa_be_a64_peep_trim_acc_lbl(tail(acc), lbl)
        } else if (al_eq(op0, sym("b")) &&
            pairp(tail(acc)) &&
            al_truthy(&({
                let p1 = head(tail(acc));
                let op1 = head(p1);
                (
                    (
                        al_eq(op1, sym("bcond")) ||
                        (
                            al_eq(op1, sym("cbz")) ||
                            (al_eq(op1, sym("cbnz")) || (al_eq(op1, sym("tbz")) || al_eq(op1, sym("tbnz"))))
                        )
                    ) &&
                    (xa_be_a64_peep_br_tgt(p1) == lbl)
                )
            }))) {
            let inv = xa_be_a64_peep_invert_br(head(tail(acc)), nth(1, p0));
            if (!inv.is_none()) {
                cons(inv, tail(tail(acc)))
            } else {
                acc
            }
        } else {
            acc
        }
    }
}

/// Fold `(add-r rd rn rm)` or `(add-r-lsl rd rn rm sh)` into a following `[rd, #0]` load (overwriting `rd`, or with `rd` dead for FP/SIMD)
/// or store (when `rd` is proven dead afterwards) using register-offset `ldr-r*` / `str-r*`.
pub fn xa_be_a64_peep_fold_addr_rx(ins: Val, ins1: Val, rest: Val) -> Val {
    let op = head(ins);
    let rd = nth(1, ins);
    let rn = nth(2, ins);
    let rm = nth(3, ins);
    let sh = (if al_eq(op, sym("add-r-lsl")) { nth(4, ins) } else { 0 });
    if (!((rd < 31) &&
        (rn < 31) &&
        (rm < 31) &&
        (!(rd == 29)) &&
        (nth(2, ins1) == rd) &&
        (nth(3, ins1) == 0))) {
        None
    } else {
        let li = xa_be_a64_peep_load_rx_info(head(ins1));
        if ((!li.is_none()) &&
            al_truthy(&(if al_truthy(&(xa_be_a64_peep_fp_rx_op_p(head(li)))) {
                xa_be_a64_peep_gpr_dead_in_p(rest, rd, 4)
            } else {
                (if (nth(1, ins1) == rd) { true } else { xa_be_a64_peep_gpr_dead_in_p(rest, rd, 4) })
            }))) {
            if (sh == 0) {
                vec![head(li), nth(1, ins1), rn, rm, 0]
            } else if ((tail(li) > 0) && (sh == tail(li))) {
                vec![head(li), nth(1, ins1), rn, rm, 1]
            } else {
                None
            }
        } else {
            let si = xa_be_a64_peep_store_rx_info(head(ins1));
            if ((!si.is_none()) &&
                (al_truthy(&(xa_be_a64_peep_fp_rx_op_p(head(si)))) || (!(nth(1, ins1) == rd))) &&
                al_truthy(&(xa_be_a64_peep_gpr_dead_in_p(rest, rd, 4)))) {
                if (sh == 0) {
                    vec![head(si), nth(1, ins1), rn, rm, 0]
                } else if ((tail(si) > 0) && (sh == tail(si))) {
                    vec![head(si), nth(1, ins1), rn, rm, 1]
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Fold `(mov-rr d s) (cmp-i/tst-bm d ...) (bcond cc tgt) <op overwriting d>` when `1 <= d <= 17` and `tgt` is in `ret1-m`.
pub fn xa_be_a64_peep_fold_mov_cmp_br(d: Val, s: Val, r1: Val, ret1_m: Val) -> Val {
    if (!((d >= 1) && (d <= 17) && pairp(r1) && pairp(tail(r1)) && pairp(tail(tail(r1))))) {
        None
    } else {
        let ins1 = head(r1);
        let op1 = head(ins1);
        let ins2 = head(tail(r1));
        let ins3 = head(tail(tail(r1)));
        if ((al_eq(op1, sym("cmp-i")) || al_eq(op1, sym("tst-bm")) || al_eq(op1, sym("tst-bm0"))) &&
            (nth(1, ins1) == d) &&
            al_eq(head(ins2), sym("bcond")) &&
            ret1_m.contains_key(nth(2, ins2))) {
            let f3 = xa_be_a64_peep_fold_mov_op(d, s, ins3);
            if f3.is_none() {
                None
            } else {
                let i1p = if al_eq(op1, sym("cmp-i")) {
                    vec![sym("cmp-i"), s, nth(2, ins1)]
                } else {
                    vec![op1, s, nth(2, ins1), nth(3, ins1)]
                };
                cons(i1p, cons(ins2, cons(f3, tail(tail(tail(r1))))))
            }
        } else {
            None
        }
    }
}

/// Return true for single-value AIR runtime helpers guaranteed to return with `[x28 + 224] == 0`.
pub fn xa_be_a64_peep_rt_sv_p(lbl: Val) -> Val {
    if stringp(lbl) {
        if (lbl.len() >= 6) {
            if (al_at(lbl, 0) == 114) {
                if (al_at(lbl, 1) == 116) {
                    if (al_at(lbl, 2) == 95) {
                        {
                            match al_at(lbl, 3) {
                                97 => {
                                    (
                                        (lbl == "rt_add2") ||
                                        ((lbl == "rt_add2_fold") || ((lbl == "rt_alloc") || (lbl == "rt_alloc_slow")))
                                    )
                                }
                                98 => {
                                    (
                                        (lbl == "rt_b_vec_ref") ||
                                        (
                                            (lbl == "rt_b_at") ||
                                            (
                                                (lbl == "rt_b_cons") ||
                                                (
                                                    (lbl == "rt_b_equal") ||
                                                    (
                                                        (lbl == "rt_b_bytes_skip_ws") ||
                                                        (
                                                            (lbl == "rt_b_bytes_find_html_special") ||
                                                            (
                                                                (lbl == "rt_b_bytes_scan_atom") ||
                                                                (
                                                                    (lbl == "rt_b_bytes_find_byte") ||
                                                                    (
                                                                        (lbl == "rt_b_map_get") ||
                                                                        (
                                                                            (lbl == "rt_b_map_put") ||
                                                                            (
                                                                                (lbl == "rt_b_map_get_raw") ||
                                                                                (
                                                                                    (lbl == "rt_b_map_get_sym_raw") ||
                                                                                    (
                                                                                        (lbl == "rt_b_map_has") ||
                                                                                        (
                                                                                            (lbl == "rt_b_map_del") ||
                                                                                            (
                                                                                                (lbl == "rt_b_map_keys") ||
                                                                                                (
                                                                                                    (lbl == "rt_b_make_map") ||
                                                                                                    (
                                                                                                        (lbl == "rt_b_reverse") ||
                                                                                                        (
                                                                                                            (lbl == "rt_b_substring") ||
                                                                                                            (
                                                                                                                (lbl == "rt_b_lt") ||
                                                                                                                (
                                                                                                                    (lbl == "rt_b_gt") ||
                                                                                                                    (
                                                                                                                        (lbl == "rt_b_le") ||
                                                                                                                        (
                                                                                                                            (lbl == "rt_b_ge") ||
                                                                                                                            (
                                                                                                                                (lbl == "rt_b_num_eq") ||
                                                                                                                                (
                                                                                                                                    (lbl == "rt_b_char_code_at") ||
                                                                                                                                    (
                                                                                                                                        (lbl == "rt_b_char_code") ||
                                                                                                                                        (
                                                                                                                                            (lbl == "rt_b_int") ||
                                                                                                                                            (
                                                                                                                                                (lbl == "rt_b_string_ref") ||
                                                                                                                                                (
                                                                                                                                                    (lbl == "rt_b_car") ||
                                                                                                                                                    (
                                                                                                                                                        (lbl == "rt_b_cdr") ||
                                                                                                                                                        (
                                                                                                                                                            (lbl == "rt_b_bytes_concat") ||
                                                                                                                                                            (
                                                                                                                                                                (lbl == "rt_b_string_append") ||
                                                                                                                                                                (
                                                                                                                                                                    (lbl == "rt_b_string_downcase") ||
                                                                                                                                                                    (
                                                                                                                                                                        (lbl == "rt_b_format_sexp") ||
                                                                                                                                                                        (
                                                                                                                                                                            (lbl == "rt_b_str") ||
                                                                                                                                                                            (
                                                                                                                                                                                (lbl == "rt_b_sym") ||
                                                                                                                                                                                (
                                                                                                                                                                                    (lbl == "rt_b_len") ||
                                                                                                                                                                                    (
                                                                                                                                                                                        (lbl == "rt_b_length") ||
                                                                                                                                                                                        (
                                                                                                                                                                                            (lbl == "rt_b_nth") ||
                                                                                                                                                                                            (
                                                                                                                                                                                                (lbl == "rt_b_elt") ||
                                                                                                                                                                                                (
                                                                                                                                                                                                    (lbl == "rt_b_member") ||
                                                                                                                                                                                                    ((lbl == "rt_b_append") || ((lbl == "rt_b_assoc") || (lbl == "rt_b_put")))
                                                                                                                                                                                                )
                                                                                                                                                                                            )
                                                                                                                                                                                        )
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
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
                                99 => {
                                    (lbl == "rt_cmp")
                                }
                                100 => {
                                    (lbl == "rt_div2")
                                }
                                101 => {
                                    (lbl == "rt_equal_bool")
                                }
                                102 => {
                                    ((lbl == "rt_fbip_reverse") || (lbl == "rt_fbip_map_put"))
                                }
                                109 => {
                                    ((lbl == "rt_mul2") || ((lbl == "rt_mod2") || (lbl == "rt_mul2_fold")))
                                }
                                110 => {
                                    (lbl == "rt_neg")
                                }
                                115 => {
                                    (
                                        (lbl == "rt_sub2") ||
                                        (
                                            (lbl == "rt_str_append2") ||
                                            ((lbl == "rt_sub2_fold") || ((lbl == "rt_str_range_to_sym") || (lbl == "rt_str_range_to_str")))
                                        )
                                    )
                                }
                                _ => {
                                    None
                                }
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
}

/// Clear cached `cmp-sig` when GPR `d` is overwritten (returning `cmp-sig` unchanged when unaffected).
pub fn xa_be_a64_peep_csig_kill(d: Val, cmp_sig: Val) -> Val {
    if (cmp_sig.is_none() || ((!(d == nth(1, cmp_sig))) && (!(d == nth(2, cmp_sig))))) {
        cmp_sig
    } else {
        None
    }
}

/// Sets (when `derived-p`) or clears GPR `d` in the mask `fpd` (x29, x30, SP and XZR are never tracked).
pub fn xa_be_a64_peep_fpd_set(d: Val, derived_p: Val, fpd: Val) -> Val {
    let bit = xa_be_a64_peep_gbit(d);
    if al_truthy(&(derived_p)) {
        (fpd | bit)
    } else {
        (fpd ^ (fpd & bit))
    }
}

/// True when GPR operand `r` is x29 itself or may hold an x29-derived frame address per `fpd`.
pub fn xa_be_a64_peep_fpd_src_p(r: Val, fpd: Val) -> Val {
    ((r == 29) || (!((fpd & xa_be_a64_peep_gbit(r)) == 0)))
}

/// True when the single-source ALU result of `ins` may be a frame address: its source is derived, or it is x29 and
/// the result is not provably `x29 + k` with `k < ssm` (an `l.alloca` buffer, outside the forwarded slot range).
pub fn xa_be_a64_peep_fpd_alu1_p(ins: Val, op: Val, fpd: Val, ssm: Val) -> Val {
    let s = nth(2, ins);
    if (!(s == 29)) {
        (!((fpd & xa_be_a64_peep_gbit(s)) == 0))
    } else if al_eq(op, sym("mov-rr")) {
        (0 >= ssm)
    } else if (al_eq(op, sym("add-i")) || al_eq(op, sym("adds-i"))) {
        (nth(3, ins) >= ssm)
    } else if (al_eq(op, sym("sub-i")) || al_eq(op, sym("subs-i"))) {
        (al_wrap((0 - nth(3, ins))) >= ssm)
    } else if (al_eq(op, sym("add-i12")) || al_eq(op, sym("adds-i12"))) {
        (al_wrap((nth(3, ins) * 4096)) >= ssm)
    } else if (al_eq(op, sym("sub-i12")) || al_eq(op, sym("subs-i12"))) {
        (al_wrap((0 - al_wrap((nth(3, ins) * 4096)))) >= ssm)
    } else {
        true
    }
}

/// Mask entering label `l` per tracker env `(vec in-m gbr gcall addr-m entry esc)`: direct-branch sources, `br` sources
/// at non-entry non-local or address-taken labels, and call sources (catch-handler entries) at address-taken labels.
pub fn xa_be_a64_peep_fpd_lbl_in(env: Val, l: Val) -> Val {
    let in0 = env[0].get(l);
    let in_ = (if in0.is_none() { 0 } else { in0 });
    let addr_p = env[3].contains_key(l);
    let in1 = if (al_truthy(&(addr_p)) || ((!al_truthy(&(xa_be_a64_peep_local_lbl_p(l)))) && (!(l == env[4])))) {
        (in_ | env[1])
    } else {
        in_
    };
    if al_truthy(&(addr_p)) {
        (in1 | env[2])
    } else {
        in1
    }
}

/// Advances `fpd` over one IR instruction: results computed from x29 or a derived register become derived, loads clear
/// theirs (unless `env` escaped), labels merge their entry mask, transfers end fallthrough, calls clobber x0..x17.
pub fn xa_be_a64_peep_fpd_step(ins: Val, fpd: Val, env: Val, ssm: Val) -> Val {
    let op = head(ins);
    let esc = env[5];
    let __xar_case_k = op;
    if __xar_case_k == sym("lbl") {
        if al_truthy(&(esc)) {
            536870911
        } else {
            (fpd | xa_be_a64_peep_fpd_lbl_in(env, nth(1, ins)))
        }
    } else if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("br") || __xar_case_k == sym("ret") || __xar_case_k == sym("brk") {
        0
    } else if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("clz") || __xar_case_k == sym("rbit") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("adds-i12") || __xar_case_k == sym("subs-i12") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") {
        xa_be_a64_peep_fpd_set(nth(1, ins), xa_be_a64_peep_fpd_alu1_p(ins, op, fpd, ssm), fpd)
    } else if __xar_case_k == sym("movk") {
        xa_be_a64_peep_fpd_set(nth(1, ins), xa_be_a64_peep_fpd_src_p(nth(1, ins), fpd), fpd)
    } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("add-ext") || __xar_case_k == sym("sub-ext") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("udiv32") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") {
        xa_be_a64_peep_fpd_set(nth(1, ins), al_or(xa_be_a64_peep_fpd_src_p(nth(2, ins), fpd), || xa_be_a64_peep_fpd_src_p(nth(3, ins), fpd)), fpd)
    } else if __xar_case_k == sym("madd") || __xar_case_k == sym("msub") {
        xa_be_a64_peep_fpd_set(nth(1, ins), al_or(
            xa_be_a64_peep_fpd_src_p(nth(2, ins), fpd),
            || al_or(xa_be_a64_peep_fpd_src_p(nth(3, ins), fpd), || xa_be_a64_peep_fpd_src_p(nth(4, ins), fpd))
        ), fpd)
    } else if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("cset") || __xar_case_k == sym("mrs-cntvct") || __xar_case_k == sym("mrs-tpidr") || __xar_case_k == sym("mrs-ctr-el0") || __xar_case_k == sym("mrs-sysreg") || __xar_case_k == sym("stlxr-x") || __xar_case_k == sym("stlxr-w") || __xar_case_k == sym("stlxr-h") || __xar_case_k == sym("stlxr-b") {
        xa_be_a64_peep_fpd_set(nth(1, ins), None, fpd)
    } else if __xar_case_k == sym("adr-str-x") {
        xa_be_a64_peep_fpd_set(nth(2, ins), None, fpd)
    } else if __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldar-x") || __xar_case_k == sym("ldar-w") || __xar_case_k == sym("ldar-h") || __xar_case_k == sym("ldar-b") || __xar_case_k == sym("ldaxr-x") || __xar_case_k == sym("ldaxr-w") || __xar_case_k == sym("ldaxr-h") || __xar_case_k == sym("ldaxr-b") || __xar_case_k == sym("casal-x") || __xar_case_k == sym("casal-w") || __xar_case_k == sym("casal-h") || __xar_case_k == sym("casal-b") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("v-umov-d") || __xar_case_k == sym("v-smov-b") || __xar_case_k == sym("v-smov-h") || __xar_case_k == sym("v-smov-s") {
        xa_be_a64_peep_fpd_set(nth(1, ins), esc, fpd)
    } else if __xar_case_k == sym("ldaddal-x") || __xar_case_k == sym("ldaddal-w") || __xar_case_k == sym("ldaddal-h") || __xar_case_k == sym("ldaddal-b") || __xar_case_k == sym("swpal-x") || __xar_case_k == sym("swpal-w") || __xar_case_k == sym("swpal-h") || __xar_case_k == sym("swpal-b") || __xar_case_k == sym("ldsetal-x") || __xar_case_k == sym("ldsetal-w") || __xar_case_k == sym("ldclral-x") || __xar_case_k == sym("ldclral-w") {
        xa_be_a64_peep_fpd_set(nth(2, ins), esc, fpd)
    } else if __xar_case_k == sym("ldp-off") || __xar_case_k == sym("ldp-post") {
        xa_be_a64_peep_fpd_set(nth(2, ins), esc, xa_be_a64_peep_fpd_set(nth(1, ins), esc, fpd))
    } else if __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("hvc") || __xar_case_k == sym("smc") {
        if al_truthy(&(esc)) {
            (fpd | 262143)
        } else {
            (fpd ^ (fpd & 262143))
        }
    } else if __xar_case_k == sym("svc") {
        xa_be_a64_peep_fpd_set(0, esc, fpd)
    } else if __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-q") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("stlr-x") || __xar_case_k == sym("stlr-w") || __xar_case_k == sym("stlr-h") || __xar_case_k == sym("stlr-b") || __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("str-rq") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-pre") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("nop") || __xar_case_k == sym("dmb-oshld") || __xar_case_k == sym("dmb-osh") || __xar_case_k == sym("dmb-ishld") || __xar_case_k == sym("dmb-ish") || __xar_case_k == sym("dsb-ish") || __xar_case_k == sym("dsb-ishst") || __xar_case_k == sym("dsb-sy") || __xar_case_k == sym("isb") || __xar_case_k == sym("wfi") || __xar_case_k == sym("yield") || __xar_case_k == sym("clrex") || __xar_case_k == sym("dc-cvau") || __xar_case_k == sym("dc-cvac") || __xar_case_k == sym("dc-civac") || __xar_case_k == sym("dc-ivac") || __xar_case_k == sym("ic-ivau") || __xar_case_k == sym("msr-tpidr") || __xar_case_k == sym("msr-sysreg") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("cmp-r-lsl") || __xar_case_k == sym("cmp-r-lsr") || __xar_case_k == sym("cmp-r-asr") || __xar_case_k == sym("cmp-r-asr63") || __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmp-i12") || __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmn-i12") || __xar_case_k == sym("ccmp-i") || __xar_case_k == sym("cmp-sp") || __xar_case_k == sym("tst-r") || __xar_case_k == sym("tst-r-lsl") || __xar_case_k == sym("tst-r-lsr") || __xar_case_k == sym("tst-r-asr") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("tst-bm0") || __xar_case_k == sym("fadd-d") || __xar_case_k == sym("fsub-d") || __xar_case_k == sym("fmul-d") || __xar_case_k == sym("fdiv-d") || __xar_case_k == sym("fsqrt-d") || __xar_case_k == sym("fmadd-d") || __xar_case_k == sym("fmsub-d") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fcsel-d") || __xar_case_k == sym("fmov-dd") || __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("scvtf-dx") || __xar_case_k == sym("fadd-s") || __xar_case_k == sym("fsub-s") || __xar_case_k == sym("fmul-s") || __xar_case_k == sym("fdiv-s") || __xar_case_k == sym("fsqrt-s") || __xar_case_k == sym("fmadd-s") || __xar_case_k == sym("fmsub-s") || __xar_case_k == sym("fcmp-s") || __xar_case_k == sym("fmov-ss") || __xar_case_k == sym("fmov-sx") || __xar_case_k == sym("fcvt-ds") || __xar_case_k == sym("fcvt-sd") || __xar_case_k == sym("fcvt-sh") || __xar_case_k == sym("fcvt-hs") || __xar_case_k == sym("v-fcvtl-h") || __xar_case_k == sym("v-fcvtl2-h") || __xar_case_k == sym("v-fcvtn-h") || __xar_case_k == sym("v-fcvtn2-h") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("ldp-q-off") || __xar_case_k == sym("cnt-8b") || __xar_case_k == sym("addv-8b") || __xar_case_k == sym("v-add") || __xar_case_k == sym("v-sub") || __xar_case_k == sym("v-mul") || __xar_case_k == sym("v-mla") || __xar_case_k == sym("v-smin") || __xar_case_k == sym("v-smax") || __xar_case_k == sym("v-cmeq") || __xar_case_k == sym("v-cmgt") || __xar_case_k == sym("v-fadd") || __xar_case_k == sym("v-fsub") || __xar_case_k == sym("v-fmul") || __xar_case_k == sym("v-fdiv") || __xar_case_k == sym("v-fsqrt") || __xar_case_k == sym("v-fmla") || __xar_case_k == sym("v-fmls") || __xar_case_k == sym("v-fcmeq") || __xar_case_k == sym("v-fcmgt") || __xar_case_k == sym("v-orr") || __xar_case_k == sym("v-and") || __xar_case_k == sym("v-eor") || __xar_case_k == sym("v-bsl") || __xar_case_k == sym("v-mov") || __xar_case_k == sym("v-fcvtl") || __xar_case_k == sym("v-fcvtl2") || __xar_case_k == sym("v-sxtl") || __xar_case_k == sym("v-rev32") || __xar_case_k == sym("v-sha1c") || __xar_case_k == sym("v-sha1p") || __xar_case_k == sym("v-sha1m") || __xar_case_k == sym("v-sha1su0") || __xar_case_k == sym("v-sha1h") || __xar_case_k == sym("v-sha1su1") || __xar_case_k == sym("v-sha256h") || __xar_case_k == sym("v-sha256h2") || __xar_case_k == sym("v-sha256su0") || __xar_case_k == sym("v-sha256su1") || __xar_case_k == sym("v-smull-h8") || __xar_case_k == sym("v-smull2-h8") || __xar_case_k == sym("v-smull-s4") || __xar_case_k == sym("v-smull2-s4") || __xar_case_k == sym("v-addp-s4") || __xar_case_k == sym("v-saddlp-s4") || __xar_case_k == sym("v-sdot-s4") || __xar_case_k == sym("v-ushr") || __xar_case_k == sym("v-usra") || __xar_case_k == sym("v-addv") || __xar_case_k == sym("v-sminv") || __xar_case_k == sym("v-smaxv") || __xar_case_k == sym("v-addp-d") || __xar_case_k == sym("v-faddp-d") || __xar_case_k == sym("v-dup-gpr") || __xar_case_k == sym("v-dup-elt") || __xar_case_k == sym("v-dup-s") || __xar_case_k == sym("v-dup-d") || __xar_case_k == sym("v-movi0") || __xar_case_k == sym("fmov-di") || __xar_case_k == sym("align8") || __xar_case_k == sym("align16") || __xar_case_k == sym("align32") || __xar_case_k == sym("zeros") || __xar_case_k == sym("bytes") || __xar_case_k == sym("u64") || __xar_case_k == sym("u64-lbl") || __xar_case_k == sym("addr") {
        fpd
    } else {
        536870911
    }
}

/// True when store `ins` addresses memory through a base or index register that may hold an x29-derived address.
pub fn xa_be_a64_peep_fpd_store_hit_p(ins: Val, fpd: Val) -> Val {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-q") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("stlr-x") || __xar_case_k == sym("stlr-w") || __xar_case_k == sym("stlr-h") || __xar_case_k == sym("stlr-b") {
        (!((fpd & xa_be_a64_peep_gbit(nth(2, ins))) == 0))
    } else if __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("str-rq") {
        (!((fpd & (xa_be_a64_peep_gbit(nth(2, ins)) | xa_be_a64_peep_gbit(nth(3, ins)))) == 0))
    } else if __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-pre") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("stlxr-x") || __xar_case_k == sym("stlxr-w") || __xar_case_k == sym("stlxr-h") || __xar_case_k == sym("stlxr-b") || __xar_case_k == sym("casal-x") || __xar_case_k == sym("casal-w") || __xar_case_k == sym("casal-h") || __xar_case_k == sym("casal-b") || __xar_case_k == sym("ldaddal-x") || __xar_case_k == sym("ldaddal-w") || __xar_case_k == sym("ldaddal-h") || __xar_case_k == sym("ldaddal-b") || __xar_case_k == sym("swpal-x") || __xar_case_k == sym("swpal-w") || __xar_case_k == sym("swpal-h") || __xar_case_k == sym("swpal-b") || __xar_case_k == sym("ldsetal-x") || __xar_case_k == sym("ldsetal-w") || __xar_case_k == sym("ldclral-x") || __xar_case_k == sym("ldclral-w") {
        (!((fpd & xa_be_a64_peep_gbit(nth(3, ins))) == 0))
    } else {
        None
    }
}

/// True when storing data register `r` through base `b` may let a frame address escape: a derived register anywhere, or
/// x29 itself into this frame (via x29, SP or a derived base). The runtime alone reloads x29 kept in TC/catch records.
pub fn xa_be_a64_peep_fpd_esc_data_p(r: Val, b: Val, fpd: Val) -> Val {
    if (!((fpd & xa_be_a64_peep_gbit(r)) == 0)) {
        true
    } else if (!(r == 29)) {
        None
    } else {
        ((b == 29) || ((b == 31) || (!((fpd & xa_be_a64_peep_gbit(b)) == 0))))
    }
}

/// True when `ins` lets a frame address escape to memory, FP/SIMD or TPIDR where a later load could return it; the
/// `stp x29, x30, [sp]` frame-record save is exempt (it holds the caller's frame pointer).
pub fn xa_be_a64_peep_fpd_escape_p(ins: Val, fpd: Val) -> Val {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("stlr-x") || __xar_case_k == sym("stlr-w") || __xar_case_k == sym("stlr-h") || __xar_case_k == sym("stlr-b") || __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") {
        xa_be_a64_peep_fpd_esc_data_p(nth(1, ins), nth(2, ins), fpd)
    } else if __xar_case_k == sym("stlxr-x") || __xar_case_k == sym("stlxr-w") || __xar_case_k == sym("stlxr-h") || __xar_case_k == sym("stlxr-b") || __xar_case_k == sym("casal-x") || __xar_case_k == sym("casal-w") || __xar_case_k == sym("casal-h") || __xar_case_k == sym("casal-b") {
        xa_be_a64_peep_fpd_esc_data_p(nth(2, ins), nth(3, ins), fpd)
    } else if __xar_case_k == sym("ldaddal-x") || __xar_case_k == sym("ldaddal-w") || __xar_case_k == sym("ldaddal-h") || __xar_case_k == sym("ldaddal-b") || __xar_case_k == sym("swpal-x") || __xar_case_k == sym("swpal-w") || __xar_case_k == sym("swpal-h") || __xar_case_k == sym("swpal-b") || __xar_case_k == sym("ldsetal-x") || __xar_case_k == sym("ldsetal-w") || __xar_case_k == sym("ldclral-x") || __xar_case_k == sym("ldclral-w") {
        xa_be_a64_peep_fpd_esc_data_p(nth(1, ins), nth(3, ins), fpd)
    } else if __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-pre") {
        if (!((nth(1, ins) == 29) && (nth(2, ins) == 30) && (nth(3, ins) == 31))) {
            al_or(
                xa_be_a64_peep_fpd_esc_data_p(nth(1, ins), nth(3, ins), fpd),
                || xa_be_a64_peep_fpd_esc_data_p(nth(2, ins), nth(3, ins), fpd)
            )
        } else {
            None
        }
    } else if __xar_case_k == sym("adr-str-x") || __xar_case_k == sym("msr-tpidr") || __xar_case_k == sym("msr-sysreg") {
        xa_be_a64_peep_fpd_src_p(nth(1, ins), fpd)
    } else if __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("fmov-sx") || __xar_case_k == sym("scvtf-dx") {
        xa_be_a64_peep_fpd_src_p(nth(2, ins), fpd)
    } else if __xar_case_k == sym("v-dup-gpr") {
        xa_be_a64_peep_fpd_src_p(nth(3, ins), fpd)
    } else {
        None
    }
}

/// Collects the labels whose address is taken (`adr-lbl`, `adr-lbl-add`, `u64-lbl`, `addr`): indirect-entry points.
pub fn xa_be_a64_peep_fpd_addr_lbls(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let ins = head(xs);
        xa_be_a64_peep_fpd_addr_lbls(tail(xs), {
            let __xar_case_k = head(ins);
            if __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") {
                map_put(acc, nth(2, ins), true)
            } else if __xar_case_k == sym("u64-lbl") || __xar_case_k == sym("addr") {
                map_put(acc, nth(1, ins), true)
            } else {
                acc
            }
        })
    }
}

/// Joins `fpd` into the entry mask of label `l` in `r` = `(vec in-m gbr gcall changed)`, flagging growth.
pub fn xa_be_a64_peep_fpd_join(r: Val, l: Val, fpd: Val) -> Val {
    let in_m = r[0];
    let old0 = in_m.get(l);
    let old = (if old0.is_none() { 0 } else { old0 });
    let new = (old | fpd);
    if (new == old) {
        r
    } else {
        vec![map_put(in_m, l, new), r[1], r[2], true]
    }
}

/// One linear pass of the tracker over `xs` under `env`: joins the mask at every branch into its target label (`br`
/// and calls into the indirect-entry masks); returns `(vec in-m gbr gcall changed)`, or nil when an address escapes.
pub fn xa_be_a64_peep_fpd_scan(xs: Val, fpd: Val, env: Val, ssm: Val, r: Val) -> Val {
    if xs.is_none() {
        r
    } else {
        let ins = head(xs);
        if al_truthy(&(xa_be_a64_peep_fpd_escape_p(ins, fpd))) {
            None
        } else {
            xa_be_a64_peep_fpd_scan(tail(xs), xa_be_a64_peep_fpd_step(ins, fpd, env, ssm), env, ssm, if (fpd == 0) {
                r
            } else {
                {
                    let __xar_case_k = head(ins);
                    if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") {
                        xa_be_a64_peep_fpd_join(r, nth(1, ins), fpd)
                    } else if __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") {
                        xa_be_a64_peep_fpd_join(r, nth(2, ins), fpd)
                    } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") {
                        xa_be_a64_peep_fpd_join(r, nth(3, ins), fpd)
                    } else if __xar_case_k == sym("br") {
                        if ((r[1] | fpd) == r[1]) {
                            r
                        } else {
                            vec![r[0], (r[1] | fpd), r[2], true]
                        }
                    } else if __xar_case_k == sym("bl") || __xar_case_k == sym("blr") {
                        if ((r[2] | fpd) == r[2]) {
                            r
                        } else {
                            vec![r[0], r[1], (r[2] | fpd), true]
                        }
                    } else {
                        r
                    }
                }
            })
        }
    }
}

/// Iterates the pre-scan until every label's entry mask is stable (masks only grow over 29 bits), returning the env
/// for `xa-be-a64-peep-run-loop`; an escape or the bound yields the escape env, where every register counts as derived.
pub fn xa_be_a64_peep_fpd_fix(xs: Val, env: Val, ssm: Val, iters: Val) -> Val {
    let r = xa_be_a64_peep_fpd_scan(xs, 0, env, ssm, vec![env[0], env[1], env[2], None]);
    if (r.is_none() || (al_truthy(&(r[3])) && (iters <= 0))) {
        vec![HashMap::new(), 536870911, 536870911, env[3], env[4], true]
    } else if (!al_truthy(&(r[3]))) {
        env
    } else {
        xa_be_a64_peep_fpd_fix(xs, vec![r[0], r[1], r[2], env[3], env[4], None], ssm, al_wrap((iters - 1)))
    }
}

/// Zero-alloc prescan checking whether any instruction in `xs` can derive or escape an `x29` frame address from `fpd == 0`.
// local
fn xa_be_a64_peep_fpd_may_derive_p(xs: Val, ssm: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        let __xar_case_k = op;
        if __xar_case_k == sym("lbl") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("br") || __xar_case_k == sym("ret") || __xar_case_k == sym("brk") || __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("movk") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("cset") || __xar_case_k == sym("mrs-cntvct") || __xar_case_k == sym("mrs-tpidr") || __xar_case_k == sym("mrs-ctr-el0") || __xar_case_k == sym("mrs-sysreg") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldar-x") || __xar_case_k == sym("ldar-w") || __xar_case_k == sym("ldar-h") || __xar_case_k == sym("ldar-b") || __xar_case_k == sym("ldaxr-x") || __xar_case_k == sym("ldaxr-w") || __xar_case_k == sym("ldaxr-h") || __xar_case_k == sym("ldaxr-b") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("v-umov-d") || __xar_case_k == sym("v-smov-b") || __xar_case_k == sym("v-smov-h") || __xar_case_k == sym("v-smov-s") || __xar_case_k == sym("ldp-off") || __xar_case_k == sym("ldp-post") || __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("svc") || __xar_case_k == sym("hvc") || __xar_case_k == sym("smc") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-q") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("str-rq") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("nop") || __xar_case_k == sym("dmb-oshld") || __xar_case_k == sym("dmb-osh") || __xar_case_k == sym("dmb-ishld") || __xar_case_k == sym("dmb-ish") || __xar_case_k == sym("dsb-ish") || __xar_case_k == sym("dsb-ishst") || __xar_case_k == sym("dsb-sy") || __xar_case_k == sym("isb") || __xar_case_k == sym("wfi") || __xar_case_k == sym("yield") || __xar_case_k == sym("clrex") || __xar_case_k == sym("dc-cvau") || __xar_case_k == sym("dc-cvac") || __xar_case_k == sym("dc-civac") || __xar_case_k == sym("dc-ivac") || __xar_case_k == sym("ic-ivau") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("cmp-r-lsl") || __xar_case_k == sym("cmp-r-lsr") || __xar_case_k == sym("cmp-r-asr") || __xar_case_k == sym("cmp-r-asr63") || __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmp-i12") || __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmn-i12") || __xar_case_k == sym("ccmp-i") || __xar_case_k == sym("cmp-sp") || __xar_case_k == sym("tst-r") || __xar_case_k == sym("tst-r-lsl") || __xar_case_k == sym("tst-r-lsr") || __xar_case_k == sym("tst-r-asr") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("tst-bm0") || __xar_case_k == sym("fadd-d") || __xar_case_k == sym("fsub-d") || __xar_case_k == sym("fmul-d") || __xar_case_k == sym("fdiv-d") || __xar_case_k == sym("fsqrt-d") || __xar_case_k == sym("fmadd-d") || __xar_case_k == sym("fmsub-d") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fcsel-d") || __xar_case_k == sym("fmov-dd") || __xar_case_k == sym("fadd-s") || __xar_case_k == sym("fsub-s") || __xar_case_k == sym("fmul-s") || __xar_case_k == sym("fdiv-s") || __xar_case_k == sym("fsqrt-s") || __xar_case_k == sym("fmadd-s") || __xar_case_k == sym("fmsub-s") || __xar_case_k == sym("fcmp-s") || __xar_case_k == sym("fmov-ss") || __xar_case_k == sym("fcvt-ds") || __xar_case_k == sym("fcvt-sd") || __xar_case_k == sym("fcvt-sh") || __xar_case_k == sym("fcvt-hs") || __xar_case_k == sym("v-fcvtl-h") || __xar_case_k == sym("v-fcvtl2-h") || __xar_case_k == sym("v-fcvtn-h") || __xar_case_k == sym("v-fcvtn2-h") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("ldp-q-off") || __xar_case_k == sym("cnt-8b") || __xar_case_k == sym("addv-8b") || __xar_case_k == sym("v-add") || __xar_case_k == sym("v-sub") || __xar_case_k == sym("v-mul") || __xar_case_k == sym("v-mla") || __xar_case_k == sym("v-smin") || __xar_case_k == sym("v-smax") || __xar_case_k == sym("v-cmeq") || __xar_case_k == sym("v-cmgt") || __xar_case_k == sym("v-fadd") || __xar_case_k == sym("v-fsub") || __xar_case_k == sym("v-fmul") || __xar_case_k == sym("v-fdiv") || __xar_case_k == sym("v-fsqrt") || __xar_case_k == sym("v-fmla") || __xar_case_k == sym("v-fmls") || __xar_case_k == sym("v-fcmeq") || __xar_case_k == sym("v-fcmgt") || __xar_case_k == sym("v-orr") || __xar_case_k == sym("v-and") || __xar_case_k == sym("v-eor") || __xar_case_k == sym("v-bsl") || __xar_case_k == sym("v-mov") || __xar_case_k == sym("v-fcvtl") || __xar_case_k == sym("v-fcvtl2") || __xar_case_k == sym("v-sxtl") || __xar_case_k == sym("v-rev32") || __xar_case_k == sym("v-sha1c") || __xar_case_k == sym("v-sha1p") || __xar_case_k == sym("v-sha1m") || __xar_case_k == sym("v-sha1su0") || __xar_case_k == sym("v-sha1h") || __xar_case_k == sym("v-sha1su1") || __xar_case_k == sym("v-sha256h") || __xar_case_k == sym("v-sha256h2") || __xar_case_k == sym("v-sha256su0") || __xar_case_k == sym("v-sha256su1") || __xar_case_k == sym("v-smull-h8") || __xar_case_k == sym("v-smull2-h8") || __xar_case_k == sym("v-smull-s4") || __xar_case_k == sym("v-smull2-s4") || __xar_case_k == sym("v-addp-s4") || __xar_case_k == sym("v-saddlp-s4") || __xar_case_k == sym("v-sdot-s4") || __xar_case_k == sym("v-ushr") || __xar_case_k == sym("v-usra") || __xar_case_k == sym("v-addv") || __xar_case_k == sym("v-sminv") || __xar_case_k == sym("v-smaxv") || __xar_case_k == sym("v-addp-d") || __xar_case_k == sym("v-faddp-d") || __xar_case_k == sym("v-dup-elt") || __xar_case_k == sym("v-dup-s") || __xar_case_k == sym("v-dup-d") || __xar_case_k == sym("v-movi0") || __xar_case_k == sym("fmov-di") || __xar_case_k == sym("align8") || __xar_case_k == sym("align16") || __xar_case_k == sym("align32") || __xar_case_k == sym("zeros") || __xar_case_k == sym("bytes") || __xar_case_k == sym("u64") || __xar_case_k == sym("u64-lbl") || __xar_case_k == sym("addr") {
            xa_be_a64_peep_fpd_may_derive_p(tail(xs), ssm)
        } else if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("clz") || __xar_case_k == sym("rbit") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("adds-i12") || __xar_case_k == sym("subs-i12") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") {
            if ((nth(2, ins) == 29) &&
                (head(tail(ins)) < 29) &&
                al_truthy(&(xa_be_a64_peep_fpd_alu1_p(ins, op, 0, ssm)))) {
                true
            } else {
                xa_be_a64_peep_fpd_may_derive_p(tail(xs), ssm)
            }
        } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("add-ext") || __xar_case_k == sym("sub-ext") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("udiv32") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") {
            if ((head(tail(ins)) < 29) && ((nth(2, ins) == 29) || (nth(3, ins) == 29))) {
                true
            } else {
                xa_be_a64_peep_fpd_may_derive_p(tail(xs), ssm)
            }
        } else if __xar_case_k == sym("madd") || __xar_case_k == sym("msub") {
            if ((head(tail(ins)) < 29) && ((nth(2, ins) == 29) || (nth(3, ins) == 29) || (nth(4, ins) == 29))) {
                true
            } else {
                xa_be_a64_peep_fpd_may_derive_p(tail(xs), ssm)
            }
        } else if __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("stlr-x") || __xar_case_k == sym("stlr-w") || __xar_case_k == sym("stlr-h") || __xar_case_k == sym("stlr-b") || __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") {
            if ((head(tail(ins)) == 29) && ((nth(2, ins) == 29) || (nth(2, ins) == 31))) {
                true
            } else {
                xa_be_a64_peep_fpd_may_derive_p(tail(xs), ssm)
            }
        } else if __xar_case_k == sym("stlxr-x") || __xar_case_k == sym("stlxr-w") || __xar_case_k == sym("stlxr-h") || __xar_case_k == sym("stlxr-b") || __xar_case_k == sym("casal-x") || __xar_case_k == sym("casal-w") || __xar_case_k == sym("casal-h") || __xar_case_k == sym("casal-b") {
            if ((nth(2, ins) == 29) && ((nth(3, ins) == 29) || (nth(3, ins) == 31))) {
                true
            } else {
                xa_be_a64_peep_fpd_may_derive_p(tail(xs), ssm)
            }
        } else if __xar_case_k == sym("ldaddal-x") || __xar_case_k == sym("ldaddal-w") || __xar_case_k == sym("ldaddal-h") || __xar_case_k == sym("ldaddal-b") || __xar_case_k == sym("swpal-x") || __xar_case_k == sym("swpal-w") || __xar_case_k == sym("swpal-h") || __xar_case_k == sym("swpal-b") || __xar_case_k == sym("ldsetal-x") || __xar_case_k == sym("ldsetal-w") || __xar_case_k == sym("ldclral-x") || __xar_case_k == sym("ldclral-w") {
            if ((nth(1, ins) == 29) && ((nth(3, ins) == 29) || (nth(3, ins) == 31))) {
                true
            } else {
                xa_be_a64_peep_fpd_may_derive_p(tail(xs), ssm)
            }
        } else if __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-pre") {
            if ((!((head(tail(ins)) == 29) && (nth(2, ins) == 30) && (nth(3, ins) == 31))) &&
                ((head(tail(ins)) == 29) || (nth(2, ins) == 29)) &&
                ((nth(3, ins) == 29) || (nth(3, ins) == 31))) {
                true
            } else {
                xa_be_a64_peep_fpd_may_derive_p(tail(xs), ssm)
            }
        } else if __xar_case_k == sym("adr-str-x") || __xar_case_k == sym("msr-tpidr") || __xar_case_k == sym("msr-sysreg") {
            if (head(tail(ins)) == 29) {
                true
            } else {
                xa_be_a64_peep_fpd_may_derive_p(tail(xs), ssm)
            }
        } else if __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("fmov-sx") || __xar_case_k == sym("scvtf-dx") {
            if (nth(2, ins) == 29) {
                true
            } else {
                xa_be_a64_peep_fpd_may_derive_p(tail(xs), ssm)
            }
        } else if __xar_case_k == sym("v-dup-gpr") {
            if (nth(3, ins) == 29) {
                true
            } else {
                xa_be_a64_peep_fpd_may_derive_p(tail(xs), ssm)
            }
        } else {
            true
        }
    }
}

/// Builds the frame-address tracker env for `xs` (nil when slot forwarding is off or no instruction can derive from `x29`).
pub fn xa_be_a64_peep_fpd_env(xs: Val, ssm: Val) -> Val {
    if ((ssm >= 0) || (!(al_truthy(&(xa_be_a64_peep_fpd_may_derive_p(xs, ssm)))))) {
        None
    } else {
        xa_be_a64_peep_fpd_fix(xs, vec![
            HashMap::new(),
            0,
            0,
            xa_be_a64_peep_fpd_addr_lbls(xs, HashMap::new()),
            (if (pairp(xs) && al_eq(head(head(xs)), sym("lbl"))) { nth(1, head(xs)) } else { None }),
            None
        ], ssm, 64)
    }
}

